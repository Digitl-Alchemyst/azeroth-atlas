---------------------------------------------------------------------------------------
-- Azeroth Atlas | Quest/QuestNotify.lua
--
-- Telling you (and your group) when quests progress. Watches the quest
-- log on every QUEST_STATE_CHANGED and compares it with the last look.
--
-- Quest-complete sound (2026-11-18, user request, from Carbonite: "Plays
-- a sound when a quest completes, chosen from 8 (peon "work complete",
-- dwarf "well done", and so on)"): Carbonite's own list (OptionsEngine
-- .lua's OptsDataSounds / OptsDataSoundsIDs) - its chime, shipped here
-- as Snd\QuestComplete.ogg, and seven of the game's own voice lines by
-- sound-file ID. Settings > Quests: off, one of them, or a random one.
-- Only a quest that was in the log before and has just become ready to
-- turn in - not one picked up already complete ("go and talk to...").
--
-- Progress messages to the group (2026-11-18, user request, from
-- Carbonite: "Says in party or raid chat when you finish objectives,
-- after a set number of changes" - its TellPartyOfChanges): when an
-- objective's count crosses a multiple of N ("Kobold Vermin slain:
-- 5/10" with N = 5), when an objective is finished, and when the whole
-- quest is ready to turn in, a line goes to party / raid / instance
-- chat. Everyone in the group sees these, addon or not, so it's OFF
-- until switched on (Settings > Quests; three switches since
-- 2026-11-23, see OnProgress). Sent at most one every 1.5 seconds.
--
-- Auto-watch (2026-11-18, user request, from Carbonite's "Auto-watch
-- changes" - "use this to make general improvements to our own
-- routing"): a quest you'd untracked is tracked again as soon as it
-- progresses (AutoWatchProgress, on), and optionally untracked once
-- it's ready to hand in (AutoUnwatchDone, off - the arrow then won't
-- lead you to the turn-in). Every progress also goes to the router
-- (Routing:NoteProgress), which keeps the arrow on the quest you're
-- working on rather than hopping to one slightly closer.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Notify = {}
Q.Notify = Notify

Notify.SOUNDS = {
    { label = "Quest complete chime",        file = "Interface\\AddOns\\AzerothAtlas\\Snd\\QuestComplete.ogg" },
    { label = "Peon: \"Work complete\"",     file = 558132 },
    { label = "Undead: \"Congratulations\"", file = 542775 },
    { label = "Human: \"Congratulations\"",  file = 540654 },
    { label = "Dwarf: \"Well done\"",        file = 540042 },
    { label = "Gnome: \"Congratulations\"",  file = 540512 },
    { label = "Tauren: \"Yes\"",             file = 561484 },
    { label = "Undead warrior greeting",     file = 563198 },
}

-- The chosen sound: 0 = none, 1-8, or "random". Default: the chime.
function Notify:SoundChoice()
    local v = Q.Core:Opt("CompleteSound")
    if v == nil then return 1 end
    return v
end

function Notify:SoundLabel(choice)
    if choice == 0 then return "No sound" end
    if choice == "random" then return "A random one of these" end
    local s = self.SOUNDS[choice]
    return s and s.label or "?"
end

function Notify:PlaySound(choice)
    choice = choice or self:SoundChoice()
    if choice == 0 then return end
    if choice == "random" then choice = math.random(1, #self.SOUNDS) end
    local s = self.SOUNDS[choice]
    if s then pcall(PlaySoundFile, s.file, "Master") end
end

-- [questID] = { ready = bool, objectives = { [i] = text } } from the last look.
local last

local function snapshot()
    local snap = {}
    for _, q in ipairs(Q.State.Quests or {}) do
      -- Debug mode's simulated quests (QuestDebug.lua) make no sound or message.
      if not q.simulated then
        local objs = {}
        for i, o in ipairs(q.objectives or {}) do objs[i] = { text = o.text, finished = o.finished } end
        snap[q.questID] = { ready = q.ready and true or false, objectives = objs, title = q.title }
      end
    end
    return snap
end

local function counts(text)
    local have, need = (text or ""):match("(%d+)%s*/%s*(%d+)")
    return tonumber(have), tonumber(need)
end

-- Quests that moved forward between two looks: an objective's count
-- went up, an objective finished, or the quest became ready.
local function progressed(before, now)
    local out = {}
    for questID, cur in pairs(now) do
        local old = before[questID]
        if old then
            local moved = cur.ready and not old.ready
            for i, o in ipairs(cur.objectives) do
                local was = old.objectives[i]
                if was and o.text ~= was.text then
                    local have, oldHave = counts(o.text), counts(was.text)
                    if (o.finished and not was.finished) or (have and oldHave and have > oldHave) then
                        moved = true
                    end
                end
            end
            if moved then out[#out + 1] = questID end
        end
    end
    return out
end

function Notify:OnStateChanged()
    local State = Q.State
    if not State or not State.Scanned then return end
    local now = snapshot()
    -- Saved first: tracking a quest below fires QUEST_STATE_CHANGED
    -- again, and that pass must see nothing new.
    local before = last
    last = now
    if not before then return end

    local completed = {}
    for _, q in ipairs(State.Quests) do
        local old = not q.simulated and before[q.questID]
        if old and q.ready and not old.ready then completed[#completed + 1] = q.questID end
    end
    if #completed > 0 then self:PlaySound() end
    if self.OnProgress then pcall(self.OnProgress, self, before, now) end

    local Routing = Q.Routing
    for _, questID in ipairs(progressed(before, now)) do
        if Routing and Routing.NoteProgress then Routing:NoteProgress(questID) end
        if Q.Core:Opt("AutoWatchProgress") ~= false and not State:IsWatched(questID) then
            State:SetWatched(questID, true)
        end
    end
    if Q.Core:Opt("AutoUnwatchDone") then
        for _, questID in ipairs(completed) do
            if State:IsWatched(questID) then State:SetWatched(questID, false) end
        end
    end
end

---------------------------------------------------------------------------------------
-- Progress messages
---------------------------------------------------------------------------------------

local SEND_GAP = 1.5
local queue, sending = {}, false

local function groupChannel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid() then return "RAID" end
    if IsInGroup() then return "PARTY" end
    return nil
end

local function sendNext()
    local msg = table.remove(queue, 1)
    if not msg then
        sending = false
        return
    end
    local channel = groupChannel()
    if channel then pcall(SendChatMessage, msg, channel) end
    C_Timer.After(SEND_GAP, sendNext)
end

-- 2026-11-23 (user: "when questie reports to chat it puts its icon, can
-- we put the icon we made in chat like questie does?"). Questie's way
-- (Modules/QuestieAnnounce.lua): a chat line can't carry a picture, so
-- each line starts with a raid marker and the addon's name - "{rt1}
-- Azeroth Atlas: ..." - which everyone sees as a star and the name. A
-- chat filter on the receiving end, in everyone running Azeroth Atlas,
-- swaps that start for our compass (Gfx/ChatIcon.tga, made from the logo
-- by Tools/make_chat_icon.py). Questie's own filter looks for "Questie:"
-- after its star, so the two never touch each other's lines.
local CHAT_TAG = "{rt1} Azeroth Atlas: "
local CHAT_ICON = "|TInterface\\AddOns\\AzerothAtlas\\Gfx\\ChatIcon:0|t "

local function chatIconFilter(_, _, msg, ...)
    if type(msg) ~= "string" or (issecretvalue and issecretvalue(msg)) then return false end
    local at = msg:find(CHAT_TAG, 1, true)
    if not at then return false end
    return false, msg:sub(1, at - 1) .. CHAT_ICON .. msg:sub(at + #CHAT_TAG), ...
end

local CHAT_EVENTS = {
    "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER", "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER",
    "CHAT_MSG_INSTANCE_CHAT", "CHAT_MSG_INSTANCE_CHAT_LEADER",
}

local function addChatFilters(tries)
    local add = (ChatFrameUtil and ChatFrameUtil.AddMessageEventFilter) or ChatFrame_AddMessageEventFilter
    if not add then return end
    for i = #CHAT_EVENTS, 1, -1 do
        -- Like Questie: a filter added too early can fail; try again shortly.
        if pcall(add, CHAT_EVENTS[i], chatIconFilter) then table.remove(CHAT_EVENTS, i) end
    end
    if #CHAT_EVENTS > 0 and (tries or 0) < 20 then
        C_Timer.After(0.5, function() addChatFilters((tries or 0) + 1) end)
    end
end

local function say(msg)
    -- Chat refuses some characters; colour codes and links don't belong.
    msg = msg:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    queue[#queue + 1] = CHAT_TAG .. msg
    if not sending then
        sending = true
        sendNext()
    end
end

-- 2026-11-23 (user: "we want to be able to turn on and off 2 settings
-- separately ... the completion of an objective and the completion of
-- the entire quest. Separately ... progress announcement and set the
-- threshold from 1-30 ... high item count quests ... Mountain of Bones
-- wants 426 bones, some pick ups give 10+ so it will announce on a
-- setting of 10 every pick up ... by default override progress
-- reporting on anything over 30 and just report the completion").
-- The one switch (GroupProgressMsg) became three:
--   GroupMsgObjective  an objective finished
--   GroupMsgQuest      the whole quest is ready to turn in
--   GroupMsgCounts     counts, every GroupProgressEvery (1-30)
-- and GroupMsgBigQuiet (on): an objective needing more than BIG_COUNT
-- never has its counts said, only its finish. The three switches start
-- as whatever the old one was, so someone who had it on keeps all three.
Notify.BIG_COUNT = 30

function Notify:GroupOpt(key)
    local v = Q.Core:Opt(key)
    if v == nil then return Q.Core:Opt("GroupProgressMsg") == true end
    return v == true
end

function Notify:OnProgress(before, now)
    if not groupChannel() then return end
    local sayObjective = self:GroupOpt("GroupMsgObjective")
    local sayQuest = self:GroupOpt("GroupMsgQuest")
    local sayCounts = self:GroupOpt("GroupMsgCounts")
    if not (sayObjective or sayQuest or sayCounts) then return end
    local every = math.max(1, Q.Core:Opt("GroupProgressEvery") or 1)
    local bigQuiet = Q.Core:Opt("GroupMsgBigQuiet") ~= false
    for questID, cur in pairs(now) do
        local old = before[questID]
        if old then
            for i, o in ipairs(cur.objectives) do
                local was = old.objectives[i]
                if was and o.text ~= was.text and o.text ~= "" then
                    local have, need = counts(o.text)
                    local oldHave = counts(was.text)
                    local finished = (o.finished and not was.finished)
                        or (have and need and oldHave and have >= need and oldHave < need)
                    local send
                    if finished then
                        send = sayObjective
                    elseif sayCounts and have and oldHave and have > oldHave
                        and not (bigQuiet and need and need > self.BIG_COUNT) then
                        send = math.floor(have / every) ~= math.floor(oldHave / every)
                    end
                    if send then say(("%s: %s"):format(cur.title or "?", o.text)) end
                end
            end
            if sayQuest and cur.ready and not old.ready then
                say(("%s: ready to turn in"):format(cur.title or "?"))
            end
        end
    end
end

function Notify:Start()
    addChatFilters()
    EventBus:Subscribe("QUEST_STATE_CHANGED", function() self:OnStateChanged() end)
    self:OnStateChanged()
end
