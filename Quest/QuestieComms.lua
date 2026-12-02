-- Azeroth Atlas | Quest / QuestieComms
-- Questie's party quest messages, read and (opt-in) written, so group
-- members running Questie and Azeroth Atlas users see each other's
-- objective progress without anyone running both addons.
-- Docs/Architecture/11-Addon-Messages.md, "Questie".
--
-- Questie's protocol (Questie 12.17, Modules/Network/QuestieComms.lua),
-- prefix "questie": a packet is a Lua table
--   { ver = "x.y.z", msgVer = 5, msgId = n, ... }
-- written by QuestieSerializer in its "1short" byte stream (the codec below)
-- and sent through AceComm, which cuts anything over 255 bytes into parts.
--   msgId 1   a quest changed: quest = { id, objectives = { [i] = { id, typ,
--             fin, ful, req } } }   (id: the objective's mob / item / object)
--   msgId 2   a quest left the log: id
--   msgId 11  "send me your quest log": sent by whoever joins a group
--   msgId 12  part of a quest log, whispered back: [1] = { count, then per
--             quest: questID, n, then per objective: id, type byte, ful, req }
--
-- Reading (option QuestieRead, on): 1, 2 and 12 from group members go to
-- Party (QuestParty.lua) beside our own "O" messages. On joining a group we
-- send one 11, as Questie does, so members whisper their logs to us.
-- Writing (option QuestieShare, OFF until the player turns it on): a 1 when
-- a quest's counts change, a 2 when it leaves the log, our log as 12 to
-- whoever sends an 11, and once to the group on joining it. The objective
-- ids come from Quest/Data/QuestieObjectiveIds.lua (Questie files a party
-- member's progress under "m_<mob id>" and the like, for its tooltips).
--
-- Courtesy, as Questie itself: nothing to the group in a raid over 15 or a
-- battleground, at most one message a second, and our version sent as
-- "0.0.0" so no Questie user is ever told to update. Everything received is
-- parsed inside pcall and checked; anything odd is dropped.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local QC = {}
Q.QuestieComms = QC

local PREFIX = "questie"
local MSG_VER = 5            -- Questie's commMessageVersion; it reads only the same whole number
local VERSION = "0.0.0"      -- below every Questie, so none of them shows "update Questie"
local SEND_GAP = 1           -- seconds between two of our messages
local QUEUE_MAX = 40         -- parts waiting to go; past this, new updates wait for the next change
local UPDATE_DELAY = 2       -- seconds a changed quest waits, so a burst of kills is one message
local BLOCK_BYTES = 200      -- a msgId 12 block's size before AceComm's split, as Questie's
local MAX_RECEIVED = 6000    -- bytes of one (reassembled) message we'll read
local BIG_GROUP = 15
local REQUEST_EVERY = 60     -- our "send me your log": at most this often
local ANSWER_EVERY = 30      -- answering one requester: at most this often

local MSG_UPDATE, MSG_REMOVE, MSG_REQUEST, MSG_LOG = 1, 2, 11, 12

local groupChannel = AzerothAtlas.GroupChannel   -- Util/Group.lua
local GROUP_CHANNELS = AzerothAtlas.GROUP_CHANNELS

local function opt(key) return Q.Core:Opt(key) end

---------------------------------------------------------------------------------------
-- The codec: QuestieSerializer over QuestieStreamLib's "1short" stream
---------------------------------------------------------------------------------------
-- Every byte is written so none is 0 (the chat channel can't carry 0):
-- 0 -> 238, 237 -> 237 1, 238 -> 237 2. A value starts with a type byte;
-- 32 and up is itself a whole number 0-221.
--   1 nil   2/3 +/- int32   4/5 +/- int64   6 float32   7 string (byte length)
--   8 string (short length)   9 a string sent before in this message, by hash
--   10/11 map (byte/short count) of key, value   12/13 +/- byte   14/15 +/- short
--   16 false   17 true   20/21/22 array (byte/short/int count)
-- A message is the map { [1] = packet }.

local ZERO, CTRL = 238, 237
local TWO32 = 4294967296

local function putByte(out, b)
    if b == 0 then
        out[#out + 1] = ZERO
    elseif b == CTRL or b == ZERO then
        out[#out + 1] = CTRL
        out[#out + 1] = b == CTRL and 1 or 2
    else
        out[#out + 1] = b
    end
end

local function putShort(out, v)
    putByte(out, math.floor(v / 256) % 256)
    putByte(out, v % 256)
end

local function putInt(out, v)
    putByte(out, math.floor(v / 16777216) % 256)
    putByte(out, math.floor(v / 65536) % 256)
    putByte(out, math.floor(v / 256) % 256)
    putByte(out, v % 256)
end

local writeValue

local function writeNumber(out, v)
    v = math.floor(v)                -- we send whole numbers only
    local sign = 0
    if v < 0 then v, sign = -v, 1 end
    if v > 2147483646 then error("number out of range") end
    if v < 222 and sign == 0 then
        putByte(out, 32 + v)
    elseif v < 255 then
        putByte(out, 12 + sign); putByte(out, v)
    elseif v < 65530 then
        putByte(out, 14 + sign); putShort(out, v)
    else
        putByte(out, 2 + sign); putInt(out, v)
    end
end

local function writeString(out, s)
    if #s > 254 then error("string too long") end
    putByte(out, 7)
    putByte(out, #s)
    for i = 1, #s do putByte(out, s:byte(i)) end
end

-- An array is keys 1..n and nothing else. false values are skipped, as
-- Questie's writer skips them in maps (so never put false in an array).
local function arrayLength(t)
    local n = 0
    for _ in pairs(t) do n = n + 1 end
    for i = 1, n do
        if t[i] == nil then return nil end
    end
    return n
end

local function writeTable(out, t, depth)
    if depth > 20 then error("table too deep") end
    local n = arrayLength(t)
    if n then
        if n > 254 then putByte(out, 21); putShort(out, n) else putByte(out, 20); putByte(out, n) end
        for i = 1, n do writeValue(out, t[i], depth + 1) end
        return
    end
    local count = 0
    for _, v in pairs(t) do if v then count = count + 1 end end
    if count > 254 then putByte(out, 11); putShort(out, count) else putByte(out, 10); putByte(out, count) end
    for k, v in pairs(t) do
        if v then
            writeValue(out, k, depth + 1)
            writeValue(out, v, depth + 1)
        end
    end
end

function writeValue(out, v, depth)
    local t = type(v)
    if t == "number" then writeNumber(out, v)
    elseif t == "string" then writeString(out, v)
    elseif t == "boolean" then putByte(out, v and 17 or 16)
    elseif t == "table" then writeTable(out, v, depth or 0)
    else error("can't send a " .. t) end
end

-- A packet table -> the message text.
function QC.Encode(packet)
    local out = {}
    writeNumber(out, 1)
    writeValue(out, packet, 0)
    local chars = {}
    for i = 1, #out do chars[i] = string.char(out[i]) end
    return table.concat(chars)
end

local function hashOf(s)
    local h = 5381
    for i = 1, #s do h = (31 * h + s:byte(i)) % TWO32 end
    return h
end

-- Message text -> the packet table. Errors on anything malformed (callers
-- run it in pcall).
function QC.Decode(text)
    -- Undo the 1short escaping first: every value is read from plain bytes.
    local b, n = {}, 0
    local i, len = 1, #text
    while i <= len do
        local c = text:byte(i)
        if c == ZERO then
            c = 0
        elseif c == CTRL then
            i = i + 1
            local x = text:byte(i)
            c = (x == 1 and CTRL) or (x == 2 and ZERO) or error("bad escape")
        end
        n = n + 1
        b[n] = c
        i = i + 1
    end
    local pos = 1
    local hashes = {}
    local function byte()
        local v = b[pos]
        if not v then error("message ends early") end
        pos = pos + 1
        return v
    end
    local function short() return byte() * 256 + byte() end
    local function int() return byte() * 16777216 + byte() * 65536 + byte() * 256 + byte() end
    local function long() return int() * TWO32 + int() end
    local function remember(s)
        if type(s) == "string" then
            local h = hashOf(s)
            if hashes[h] == nil then hashes[h] = s end
        end
    end
    local function str(count)
        local c = {}
        for k = 1, count do c[k] = string.char(byte()) end
        return table.concat(c)
    end
    local function float(v)
        local b1 = math.floor(v / 16777216)
        local b2 = math.floor(v / 65536) % 256
        local sign = b1 > 127 and -1 or 1
        local expo = (b1 % 128) * 2 + math.floor(b2 / 128)
        local mant = v % 8388608
        if expo == 0 and mant == 0 then return 0 end
        if expo == 255 then return mant == 0 and sign * math.huge or 0 end
        return sign * math.ldexp(1 + mant / 8388608, expo - 127)
    end
    local read
    local function map(count, depth)
        local t = {}
        for _ = 1, count do
            local k = read(depth + 1)
            remember(k)
            local v = read(depth + 1)
            remember(v)
            if k ~= nil then t[k] = v end
        end
        return t
    end
    local function array(count, depth)
        local t = {}
        for k = 1, count do
            local v = read(depth + 1)
            remember(v)
            t[k] = v
        end
        return t
    end
    function read(depth)
        if depth > 20 then error("too deep") end
        local typ = byte()
        if typ > 31 then return typ - 32 end
        if typ == 1 or typ == 18 or typ == 19 then return nil end
        if typ == 2 then return int() end
        if typ == 3 then return -int() end
        if typ == 4 then return long() end
        if typ == 5 then return -long() end
        if typ == 6 then return float(int()) end
        if typ == 7 then return str(byte()) end
        if typ == 8 then return str(short()) end
        if typ == 9 then return hashes[int()] end
        if typ == 10 then return map(byte(), depth) end
        if typ == 11 then return map(short(), depth) end
        if typ == 12 then return byte() end
        if typ == 13 then return -byte() end
        if typ == 14 then return short() end
        if typ == 15 then return -short() end
        if typ == 16 then return false end
        if typ == 17 then return true end
        if typ == 20 then return array(byte(), depth) end
        if typ == 21 then return array(short(), depth) end
        if typ == 22 then return array(int(), depth) end
        error("unknown type " .. typ)
    end
    local top = map(1, 0)
    return top[1]
end

---------------------------------------------------------------------------------------
-- AceComm's parts: one message up to 255 bytes as it is; longer ones as
-- 254-byte parts marked \001 (first), \002 (next), \003 (last). A message
-- starting with a byte 1-9 gets a \004 in front.
---------------------------------------------------------------------------------------

local PART = 254

function QC.Split(text)
    if #text <= 255 and not text:find("^[\001-\009]") then return { text } end
    if #text <= 254 then return { "\004" .. text } end
    local parts = { "\001" .. text:sub(1, PART) }
    local pos = PART + 1
    while pos + PART <= #text do
        parts[#parts + 1] = "\002" .. text:sub(pos, pos + PART - 1)
        pos = pos + PART
    end
    parts[#parts + 1] = "\003" .. text:sub(pos)
    return parts
end

local spool = {}   -- [channel .. "\t" .. sender] = the parts so far

-- One received addon message -> a whole message text, or nil while parts
-- are still coming.
local function reassemble(msg, channel, sender)
    local key = channel .. "\t" .. sender
    local c = msg:byte(1)
    if c and c >= 1 and c <= 9 then
        local rest = msg:sub(2)
        if c == 1 then
            spool[key] = { rest, n = #rest }
        elseif c == 2 or c == 3 then
            local s = spool[key]
            if not s then return nil end
            s[#s + 1] = rest
            s.n = s.n + #rest
            if s.n > MAX_RECEIVED then spool[key] = nil return nil end
            if c == 3 then
                spool[key] = nil
                return table.concat(s)
            end
        elseif c == 4 then
            return rest
        end
        return nil
    end
    return msg
end

---------------------------------------------------------------------------------------
-- Sending: a queue, one message a second
---------------------------------------------------------------------------------------

local queue, pumping = {}, false
QC.Sent = {}   -- tests read what went out: { { text, channel, target }, ... }

local function pump()
    local m = table.remove(queue, 1)
    if not m then
        pumping = false
        return
    end
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        pcall(C_ChatInfo.SendAddonMessage, PREFIX, m[1], m[2], m[3])
    end
    if QC.Testing then QC.Sent[#QC.Sent + 1] = m end
    C_Timer.After(SEND_GAP, pump)
end

local function bigGroup()
    if UnitInBattleground and UnitInBattleground("player") then return true end
    return (GetNumGroupMembers and GetNumGroupMembers() or 0) > BIG_GROUP
end

-- One packet to a channel (and a target, for a whisper). Group broadcasts
-- stop in big raids and battlegrounds, as Questie's do.
local function send(packet, channel, target)
    if not channel then return false end
    if channel ~= "WHISPER" and bigGroup() then return false end
    local ok, text = pcall(QC.Encode, packet)
    if not ok then return false end
    local parts = QC.Split(text)
    if #queue + #parts > QUEUE_MAX then return false end
    for _, p in ipairs(parts) do queue[#queue + 1] = { p, channel, target } end
    if not pumping then
        pumping = true
        C_Timer.After(0, pump)
    end
    return true
end

local function packet(msgId)
    return { ver = VERSION, msgVer = MSG_VER, msgId = msgId }
end

---------------------------------------------------------------------------------------
-- Our quests, in Questie's shapes
---------------------------------------------------------------------------------------

local idCache = {}
local function objectiveIds(questID)
    local hit = idCache[questID]
    if hit then return hit end
    local ids = {}
    local raw = AzerothAtlas.QuestData.QuestieObjectiveIds
    raw = raw and raw[questID]
    if raw then
        for v in raw:gmatch("%d+") do ids[#ids + 1] = tonumber(v) end
    end
    idCache[questID] = ids
    return ids
end

-- { { id, typ, fin, ful, req }, ... } for one of our quests, or nil when
-- there's nothing to say (no objectives; a debug-mode fake).
local function objectivesOf(q)
    if not q or q.simulated or not q.objectives or #q.objectives == 0 then return nil end
    local ids = objectiveIds(q.questID)
    local list = {}
    for i, o in ipairs(q.objectives) do
        local req = tonumber(o.numRequired)
        local ful = tonumber(o.numFulfilled)
        if not req or req <= 0 then
            req, ful = 1, o.finished and 1 or 0
        end
        ful = math.max(0, math.min(ful or 0, 65000))
        req = math.min(req, 65000)
        local typ = type(o.type) == "string" and o.type:sub(1, 1) or "m"
        list[i] = { id = ids[i] ~= 0 and ids[i] or nil, typ = typ, fin = (o.finished or ful >= req) or nil,
            ful = ful, req = req }
    end
    return list
end

local function signature(list)
    local s = {}
    for i, o in ipairs(list) do s[i] = o.ful .. "/" .. o.req end
    return table.concat(s, ",")
end

-- Our log as msgId 12 blocks: flat arrays of at most BLOCK_BYTES encoded.
local function logBlocks()
    local blocks, cur, count = {}, { 0 }, 0
    for _, q in ipairs(Q.State and Q.State.Quests or {}) do
        local list = objectivesOf(q)
        if list then
            local entry = { q.questID, #list }
            for _, o in ipairs(list) do
                entry[#entry + 1] = o.id or 0
                entry[#entry + 1] = o.typ:byte(1)
                entry[#entry + 1] = o.ful
                entry[#entry + 1] = o.req
            end
            local try = {}
            for k = 1, #cur do try[k] = cur[k] end
            for _, v in ipairs(entry) do try[#try + 1] = v end
            try[1] = count + 1
            if count > 0 and #QC.Encode(try) > BLOCK_BYTES then
                cur[1] = count
                blocks[#blocks + 1] = cur
                cur, count = { 0 }, 0
                for _, v in ipairs(entry) do cur[#cur + 1] = v end
                count = 1
            else
                cur, count = try, count + 1
            end
        end
    end
    if count > 0 then
        cur[1] = count
        blocks[#blocks + 1] = cur
    end
    return blocks
end

local function sendLog(channel, target)
    for _, block in ipairs(logBlocks()) do
        local p = packet(MSG_LOG)
        p[1] = block
        send(p, channel, target)
    end
end

---------------------------------------------------------------------------------------
-- Writing: changes as they happen (QuestieShare)
---------------------------------------------------------------------------------------

local lastSig = {}       -- [questID] = what we last told the group
local pending = {}       -- [questID] = true: changed, not sent yet
local flushQueued = false

local function sharing() return opt("QuestieShare") == true and groupChannel() ~= nil end

local function flush()
    flushQueued = false
    local channel = groupChannel()
    if not sharing() or not channel then
        wipe(pending)
        return
    end
    for questID in pairs(pending) do
        pending[questID] = nil
        local q = Q.State:GetQuest(questID)
        local list = q and objectivesOf(q)
        if list then
            local p = packet(MSG_UPDATE)
            p.quest = { id = questID, objectives = list }
            if send(p, channel) then lastSig[questID] = signature(list) end
        elseif lastSig[questID] then
            local p = packet(MSG_REMOVE)
            p.id = questID
            if send(p, channel) then lastSig[questID] = nil end
        end
    end
end

-- Compare the log with what we last told the group.
function QC:CheckLog()
    if not sharing() then return end
    local seen = {}
    for _, q in ipairs(Q.State and Q.State.Quests or {}) do
        local list = objectivesOf(q)
        if list then
            seen[q.questID] = true
            if lastSig[q.questID] ~= signature(list) then pending[q.questID] = true end
        end
    end
    for questID in pairs(lastSig) do
        if not seen[questID] then pending[questID] = true end
    end
    if next(pending) and not flushQueued then
        flushQueued = true
        C_Timer.After(UPDATE_DELAY, flush)
    end
end

-- Joining a group, or turning sharing on in one: the whole log once, so
-- members already there have it.
local function announce()
    if not sharing() then return end
    wipe(lastSig)
    for _, q in ipairs(Q.State and Q.State.Quests or {}) do
        local list = objectivesOf(q)
        if list then lastSig[q.questID] = signature(list) end
    end
    sendLog(groupChannel())
end

---------------------------------------------------------------------------------------
-- Reading (QuestieRead)
---------------------------------------------------------------------------------------

local lastRequest = -REQUEST_EVERY
local answered = {}      -- [sender] = GetTime() we last whispered them our log

local function request()
    if opt("QuestieRead") == false then return end
    local channel = groupChannel()
    if not channel or GetTime() - lastRequest < REQUEST_EVERY then return end
    lastRequest = GetTime()
    send(packet(MSG_REQUEST), channel)
end

local function num(v, lo, hi)
    v = tonumber(v)
    if not v or v ~= v or v < lo or v > hi or v ~= math.floor(v) then return nil end
    return v
end

-- A Questie objective list -> our progress record { ready, obj = { {have, need} } }.
local function recordOf(objectives)
    local rec = { obj = {} }
    local done = true
    for i = 1, 40 do
        local o = objectives[i]
        if o == nil then break end
        local have, need = num(o.ful, 0, 65535), num(o.req, 0, 65535)
        if not have or not need then return nil end
        rec.obj[i] = { have, need }
        if not (o.fin or have >= need) then done = false end
    end
    rec.ready = #rec.obj > 0 and done or nil
    return rec
end

local function readLog(base, flat)
    if type(flat) ~= "table" then return end
    local count = num(flat[1], 0, 200)
    if not count then return end
    local i = 2
    for _ = 1, count do
        local questID, n = num(flat[i], 1, 9999999), num(flat[i + 1], 0, 40)
        if not questID or not n then return end
        i = i + 2
        local rec = { obj = {} }
        local done = n > 0
        for k = 1, n do
            local have, need = num(flat[i + 2], 0, 65535), num(flat[i + 3], 0, 65535)
            if not have or not need then return end
            rec.obj[k] = { have, need }
            if have < need then done = false end
            i = i + 4
        end
        rec.ready = done or nil
        Q.Party:SetQuestie(base, questID, rec)
    end
end

-- One whole message from a group member.
local function handle(text, channel, sender)
    local p = QC.Decode(text)
    if type(p) ~= "table" or tonumber(p.msgVer) == nil or math.floor(p.msgVer) ~= MSG_VER then return end
    local base = Q.Party.MemberOf(sender)
    if not base then return end
    local id = p.msgId
    if id == MSG_REQUEST then
        if opt("QuestieShare") ~= true or channel == "WHISPER" then return end
        local last = answered[sender]
        if last and GetTime() - last < ANSWER_EVERY then return end
        answered[sender] = GetTime()
        -- Spread the answers, as Questie does, so a group doesn't all reply
        -- at once. The name as AceComm gives it to Questie (realm dropped).
        local target = Ambiguate and Ambiguate(sender, "none") or sender
        C_Timer.After(math.random() * 3, function() pcall(sendLog, "WHISPER", target) end)
        return
    end
    if opt("QuestieRead") == false then return end
    if id == MSG_UPDATE then
        local quest = type(p.quest) == "table" and p.quest
        local questID = quest and num(quest.id, 1, 9999999)
        if not questID or type(quest.objectives) ~= "table" then return end
        local rec = recordOf(quest.objectives)
        if rec then Q.Party:SetQuestie(base, questID, rec) end
    elseif id == MSG_REMOVE then
        local questID = num(p.id, 1, 9999999)
        if questID then Q.Party:DropQuestie(base, questID) end
    elseif id == MSG_LOG then
        readLog(base, p[1])
    end
end

-- CHAT_MSG_ADDON with our prefix. Group channels, and whispers from group
-- members (the answers to our 11); everything else is ignored.
function QC:OnMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX then return end
    if issecretvalue and (issecretvalue(msg) or issecretvalue(sender)) then return end
    if type(msg) ~= "string" or type(sender) ~= "string" then return end
    if not GROUP_CHANNELS[channel] and channel ~= "WHISPER" then return end
    if #msg > 255 then return end
    local text = reassemble(msg, channel, sender)
    if text then handle(text, channel, sender) end
end

---------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------

local frame = CreateFrame("Frame")
for _, ev in ipairs({ "CHAT_MSG_ADDON", "GROUP_JOINED", "GROUP_LEFT", "PLAYER_ENTERING_WORLD" }) do
    pcall(frame.RegisterEvent, frame, ev)
end
frame:SetScript("OnEvent", function(_, event, ...)
    if event == "CHAT_MSG_ADDON" then
        pcall(QC.OnMessage, QC, ...)
    elseif event == "GROUP_LEFT" then
        wipe(lastSig)
        wipe(pending)
        wipe(spool)
        wipe(answered)
    else
        -- GROUP_JOINED, or logging in / reloading while grouped (not every
        -- loading screen). The roster takes a moment to fill in.
        if event == "PLAYER_ENTERING_WORLD" then
            local login, reload = ...
            if not (login or reload) or not (IsInGroup and IsInGroup()) then return end
        end
        C_Timer.After(3, function()
            pcall(request)
            pcall(announce)
        end)
    end
end)
EventBus:Subscribe("QUEST_STATE_CHANGED", function() pcall(QC.CheckLog, QC) end)
EventBus:Subscribe("QUEST_OPTION_CHANGED", function(_, key, value)
    if key == "QuestieShare" and value == true then pcall(announce) end
    if key == "QuestieRead" and value == true then lastRequest = -REQUEST_EVERY; pcall(request) end
end)

if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
    C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
end
