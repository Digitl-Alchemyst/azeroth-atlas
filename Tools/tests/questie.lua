-- Quest/QuestieComms.lua: Questie's party messages. The fixtures below are
-- what Questie 12.17's own QuestieSerializer wrote for these packets
-- (checked byte for byte against it under lupa, 2026-12-02), so a change
-- here that still passes still talks to Questie.
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
local Q = AzerothAtlas.Modules.Quest
local QC, Party = Q.QuestieComms, Q.Party

local function unhex(h) return (h:gsub("%x%x", function(x) return string.char(tonumber(x, 16)) end)) end

-- msgId 1 from "Questie": quest 93404, objective 1 an item 8/8 done,
-- objective 2 a mob 3/10.
local FIX_UPDATE = unhex("210a0407037665720705302e302e3007056d7367496421070571756573740a020702696402ee016cdc070a6f626a6563746976657314020a05070366756c28070366696e110702696402ee03f0f807037479700701690703726571280a040702696402ee03e2d2070374797007016d070366756c2307037265712a07066d736756657225")
-- msgId 12: two quests, 93404 (8/8, 3/10) and 7 (an explore objective 0/1).
local FIX_LOG = unhex("210a0407037665720705302e302e302114112202ee016cdc2202ee03f0f889282802ee03e2d28d232a2721208f202107056d736749642c07066d736756657225")
-- A packet with a string sent twice: the second time by hash (type 9).
local FIX_HASH = unhex("210a040703766572070731322e31372e3107056d7367496421070571756573740a030702696402ee016cdc07046e6f7465070b68656c6c6f20776f726c64070a6f626a6563746976657314020a040702696421070374797007076d6f6e73746572070366756c210703726571220a05070366756c200702696422070374797009c9c9733507037478740923f8e89f07037265712107066d736756657225")

-- The codec.
local okDecode, p = pcall(QC.Decode, FIX_UPDATE)
if not okDecode then p = nil end
check("decode: Questie's quest update", p and p.msgId == 1 and p.quest.id == 93404
    and p.quest.objectives[2].ful == 3 and p.quest.objectives[2].req == 10
    and p.quest.objectives[1].typ == "i" and p.quest.objectives[1].id == 258296)
-- Byte for byte only up to the order pairs() walks a table's keys in.
local function sortedBytes(t)
    local b = { t:byte(1, -1) }
    table.sort(b)
    return table.concat(b, ",")
end
check("encode: the bytes Questie writes", p and sortedBytes(QC.Encode(p)) == sortedBytes(FIX_UPDATE))
local okHash, h = pcall(QC.Decode, FIX_HASH)
if not okHash then h = nil end
check("decode: a repeated string read by its hash", h and h.quest.objectives[2].txt == "hello world")
local big = { ver = "0.0.0", msgVer = 5, msgId = 1, quest = { id = 70000, objectives = {
    { id = 300, typ = "m", ful = 237, req = 238 }, { id = 65535, typ = "m", ful = 0, req = 70000 } } } }
local okBack, back = pcall(QC.Decode, QC.Encode(big))
check("round trip: escaped bytes 237 / 238, shorts and ints", okBack and back
    and back.quest.objectives[1].ful == 237 and back.quest.objectives[1].req == 238
    and back.quest.objectives[2].id == 65535 and back.quest.objectives[2].req == 70000)
check("encode: no zero byte in the text", not QC.Encode(big):find("\000"))
check("decode: rubbish errors (callers pcall it)", not pcall(QC.Decode, "\033\010\001\099"))

-- AceComm's parts.
local long = string.rep("x", 600)
local parts = QC.Split(long)
check("split: 600 bytes in three parts", #parts == 3 and parts[1]:byte(1) == 1 and parts[2]:byte(1) == 2
    and parts[3]:byte(1) == 3 and #parts[1] == 255, #parts)
check("split: short and plain goes as it is", #QC.Split("abc") == 1 and QC.Split("abc")[1] == "abc")
check("split: a leading control byte is escaped", QC.Split("\002ab")[1] == "\004\002ab")

-- Receiving.
local function hear(msg, channel, sender)
    QC:OnMessage("questie", msg, channel or "PARTY", sender or "Varok Saurfang")
end
local function triProgress(questID)
    local list = Party:GetMembers(questID)
    return list and list[1] and list[1].progress
end
hear(FIX_UPDATE)
local tp = triProgress(93404)
check("update: their progress shown", tp and tp.obj[2][1] == 3 and tp.obj[2][2] == 10 and not tp.ready,
    tp and #tp.obj)
local stranger = Party.MemberOf("Some Stranger")
check("not from a stranger", stranger == nil)
hear(FIX_LOG, "WHISPER")
tp = triProgress(7)
check("whispered log read (quest 7, 0/1)", tp and tp.obj[1][1] == 0 and tp.obj[1][2] == 1)
hear(QC.Encode({ ver = "12.17.1", msgVer = 5, msgId = 2, id = 7 }))
check("remove: quest dropped", triProgress(7) == nil)
hear(QC.Encode({ ver = "12.17.1", msgVer = 4, msgId = 2, id = 93404 }))
check("another message version ignored", triProgress(93404) ~= nil)
hear(QC.Encode({ ver = "12.17.1", msgVer = 5, msgId = 1, quest = { id = 321, objectives = {
    { id = 1, typ = "m", ful = 1, req = 2 } } } }), "GUILD")
check("guild channel ignored", triProgress(321) == nil)
-- In parts, as AceComm sends a long one.
local many = { ver = "12.17.1", msgVer = 5, msgId = 1, quest = { id = 500, objectives = {} } }
for i = 1, 30 do many.quest.objectives[i] = { id = 100000 + i, typ = "m", ful = 1, req = 5 } end
for _, part in ipairs(QC.Split(QC.Encode(many))) do hear(part) end
tp = triProgress(500)
check("a long message in parts reassembled", tp and #tp.obj == 30, tp and #tp.obj)

-- Sending: nothing until switched on.
Q.State = { Quests = {
    { questID = 100, objectives = { { type = "monster", numRequired = 10, numFulfilled = 4 },
        { type = "item", numRequired = 1, numFulfilled = 0 } } },
    { questID = 200, simulated = true, objectives = { { numRequired = 1, numFulfilled = 0 } } },
} }
Q.State.GetQuest = function(_, id) for _, q in ipairs(Q.State.Quests) do if q.questID == id then return q end end end
AzerothAtlas.QuestData.QuestieObjectiveIds = { [100] = "5001,6002" }
QC.Testing = true
wipe(QC.Sent)
QC:CheckLog()
check("off by default: nothing sent", #QC.Sent == 0, #QC.Sent)
QOPTS.QuestieShare = true
QC:CheckLog()
local sent = QC.Sent[1]
local pk = sent and QC.Decode(sent[1])
check("on: our update sent to the party", sent and sent[2] == "PARTY" and pk and pk.msgId == 1)
check("as version 0.0.0 (no 'update Questie' nag)", pk and pk.ver == "0.0.0" and pk.msgVer == 5)
local o = pk and pk.quest.objectives
check("ids, types and counts as Questie files them", o and o[1].id == 5001 and o[1].typ == "m"
    and o[1].ful == 4 and o[1].req == 10 and o[2].id == 6002 and o[2].typ == "i")
check("debug-mode quests never sent", #QC.Sent == 1, #QC.Sent)
wipe(QC.Sent)
QC:CheckLog()
check("unchanged: not sent again", #QC.Sent == 0, #QC.Sent)
Q.State.Quests[1].objectives[1].numFulfilled = 5
QC:CheckLog()
check("a count changed: sent again", #QC.Sent == 1)
wipe(QC.Sent)
table.remove(Q.State.Quests, 1)
QC:CheckLog()
pk = QC.Sent[1] and QC.Decode(QC.Sent[1][1])
check("left the log: remove sent", pk and pk.msgId == 2 and pk.id == 100)
-- Their request: our log whispered back.
table.insert(Q.State.Quests, 1, { questID = 100, objectives = { { type = "monster", numRequired = 10, numFulfilled = 5 } } })
wipe(QC.Sent)
hear(QC.Encode({ ver = "12.17.1", msgVer = 5, msgId = 11 }))
pk = QC.Sent[1] and QC.Decode(QC.Sent[1][1])
check("request answered by whisper with our log", pk and pk.msgId == 12 and QC.Sent[1][2] == "WHISPER"
    and QC.Sent[1][3] == "Varok Saurfang" and pk[1][1] == 1 and pk[1][2] == 100 and pk[1][5] == 109)
wipe(QC.Sent)
hear(QC.Encode({ ver = "12.17.1", msgVer = 5, msgId = 11 }))
check("a second request soon after: not answered again", #QC.Sent == 0)
-- Big raids: quiet.
local realCount = GetNumGroupMembers
GetNumGroupMembers = function() return 20 end
Q.State.Quests[1].objectives[1].numFulfilled = 6
wipe(QC.Sent)
QC:CheckLog()
check("raid over 15: nothing to the group", #QC.Sent == 0)
GetNumGroupMembers = realCount
QOPTS.QuestieShare = nil
print(("%d passed, %d failed"):format(pass, fail))
