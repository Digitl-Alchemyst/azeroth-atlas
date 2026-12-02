-- Quest/QuestParty.lua: the quest list and objective progress other
-- Azeroth Atlas users in the group send. Progress is "O"; "P" on a group
-- channel is still read as progress (builds before 2.0.0 sent that), and
-- "P" anywhere else is PlayerBlips' position message, not ours.
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
local Party = AzerothAtlas.Modules.Quest.Party
local function hear(msg, channel, sender)
    ON_EVENT(nil, "CHAT_MSG_ADDON", "AzerothAtlas1", msg, channel, sender or "Tri-Realm")
end
local function triProgress(questID)
    local list = Party:GetMembers(questID)
    local m = list and list[1]
    return m and m.progress
end

-- The shared group channel (Util/Group.lua).
check("group channel: party", AzerothAtlas.GroupChannel() == "PARTY", AzerothAtlas.GroupChannel())
local realRaid = IsInRaid
IsInRaid = function() return true end
check("group channel: a raid wins over a party", AzerothAtlas.GroupChannel() == "RAID")
IsInRaid = realRaid

-- What we send.
AzerothAtlas.Modules.Quest.State = { Quests = {
    { questID = 100, objectives = { { numRequired = 10, numFulfilled = 4 } } },
    { questID = 200, ready = true },
} }
ON_EVENT(nil, "PLAYER_ENTERING_WORLD")
local kinds = {}
for _, s in ipairs(SENT) do kinds[#kinds + 1] = s.msg:sub(1, 1) end
local progressMsg
for _, s in ipairs(SENT) do if s.msg:sub(1, 1) == "O" then progressMsg = s.msg end end
check("progress is sent as O", progressMsg == "O|1|1|100:4/10;200:r", table.concat(kinds, ","))
check("no P sent on the group channel", not table.concat(kinds):find("P"), table.concat(kinds, ","))
check("sent on PARTY", SENT[1] and SENT[1].channel == "PARTY")

-- What we read.
hear("Q|1|1|100,200", "PARTY")
hear("O|1|1|100:7/10", "PARTY")
local p = triProgress(100)
check("O read as progress", p and p.obj[1][1] == 7 and p.obj[1][2] == 10)
hear("P|1|1|100:9/10", "PARTY")
p = triProgress(100)
check("old P on party still read as progress", p and p.obj[1][1] == 9)
hear("P|1443|0.50|0.50|WARRIOR|44|Player-1-0001|Tri", "GUILD")
p = triProgress(100)
check("P on guild (a position) left alone", p and p.obj[1][1] == 9)
hear("O|1|1|100:10/10", "WHISPER")
p = triProgress(100)
check("O off the group channels ignored", p and p.obj[1][1] == 9)
print(("%d passed, %d failed"):format(pass, fail))
