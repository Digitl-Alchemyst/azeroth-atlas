-- Azeroth Atlas | Quest / DungeonFocus
-- 2026-11-28 (user: "in the tracker list we can switch to dungeon journal
-- mode and then it will guide us to quest we dont have and also stop
-- tracking regular quest keeping the map and tracker clean with only the
-- proper dungeon chains in them - not if we are still looking at the
-- regular quest tracker and quest journal it should still show all quest
-- in the manner it does now").
--
-- One switch the rest of the addon reads: the tracker's mode ("quests" or
-- "dungeon") and the dungeon it follows. While the tracker is in Dungeon
-- mode with a dungeon picked (IsActive), the planner's answer for that
-- dungeon (DungeonPlan:Evaluate) decides what shows:
--   AllowSet()    quests in the log the tracker, routing, quest areas, item
--                 buttons and map pins show (QuestState:GetWatchedQuests and
--                 QuestPins:Collect ask)
--   PickupSet()   the quests whose givers the map shows (QuestPins:GetGivers)
--                 and the arrow can take you to (QuestRouting)
-- In Quests mode none of this applies and nothing changes.
--
-- Saved per character in Quest.DungeonFocus: dungeon (activity id), mode,
-- ready[id] (manual Ready), journal (the dungeon the journal shows),
-- auto (set when entering a dungeon focused it: what to go back to).

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Focus = {}
Q.DungeonFocus = Focus

local serial = 0

local function db()
    return Q.Core:Char("DungeonFocus")
end

local function say(fmt, ...)
    if Q.Core and Q.Core.Say then Q.Core.Say(fmt, ...) end
end

function Focus:Serial() return serial end

-- Everything that shows quests redraws (pins and routing key their caches
-- on State.Serial).
local function changed()
    serial = serial + 1
    local State = Q.State
    if State then State.Serial = (State.Serial or 0) + 1 end
    EventBus:Fire("DUNGEON_FOCUS_CHANGED")
    EventBus:Fire("QUEST_STATE_CHANGED")
    if Q.Routing then Q.Routing:RequestRecalc() end
end
Focus.Changed = changed

function Focus:Dungeon() return db().dungeon end
function Focus:Entry() return Q.DungeonIndex and Q.DungeonIndex:Get(db().dungeon) or nil end
function Focus:Mode() return db().mode == "dungeon" and "dungeon" or "quests" end

function Focus:IsActive()
    return db().mode == "dungeon" and self:Entry() ~= nil
end

function Focus:SetDungeon(id, quiet)
    local d = db()
    if d.dungeon == id then return end
    d.dungeon = id
    d.auto = nil
    if not quiet then
        local e = self:Entry()
        if e then say("Dungeon focus: %s", e.name) else say("Dungeon focus cleared") end
    end
    changed()
end

function Focus:SetMode(mode)
    local d = db()
    mode = (mode == "dungeon") and "dungeon" or "quests"
    if (d.mode or "quests") == mode then return end
    d.mode = mode
    d.auto = nil
    changed()
end

function Focus:ToggleMode()
    if self:Mode() == "dungeon" then
        self:SetMode("quests")
    else
        if not self:Entry() then
            -- Nothing picked yet: the dungeon you're in, else the journal's.
            local e = Q.DungeonIndex:ForInstance() or Q.DungeonIndex:Get(db().journal)
            if e then
                db().dungeon = e.id
            else
                say("Pick a dungeon in the Dungeon Journal first (Quest Journal, Dungeon Journal tab).")
                if Q.DungeonJournal then Q.DungeonJournal:Open() end
                return
            end
        end
        self:SetMode("dungeon")
    end
end

function Focus:IsManualReady(id)
    local r = db().ready
    return r and r[id] or false
end

function Focus:SetManualReady(id, on)
    local d = db()
    d.ready = d.ready or {}
    d.ready[id] = on and true or nil
    changed()
end

-- The planner's answer for the focused dungeon (nil when there's none).
function Focus:Plan()
    local e = self:Entry()
    return e and Q.DungeonPlan:Evaluate(e) or nil
end

function Focus:Phase()
    local p = self:Plan()
    return p and p.phase or nil
end

function Focus:AllowSet()
    local p = self:IsActive() and self:Plan()
    return p and p.allow or nil
end

function Focus:PickupSet()
    local p = self:IsActive() and self:Plan()
    return p and p.pickups or nil
end

function Focus:Allows(questID)
    local allow = self:AllowSet()
    return not allow or allow[questID] == true
end

-- The tracker's heading for a quest in Dungeon mode: what it's for.
function Focus:GroupFor(q, plan)
    plan = plan or self:Plan()
    local e = plan and plan.entry
    if not e then return q.group end
    local Catalog = Q.Catalog
    local _, set = Q.DungeonIndex:Goals(e)
    if not set[q.questID] then return "Leads to " .. e.name end
    -- 2026-11-29: handed in inside the dungeon - its own heading, so it isn't
    -- missed on the way out.
    if q.ready and Catalog:TurnInInside(q.questID, e.key) then return "Turn in inside " .. e.name end
    if q.ready then return "Turn in elsewhere" end
    -- Objectives still to do outside the dungeon, or inside it.
    if Q.DungeonPlan.WorkOutside(q) then return "Outside " .. e.name end
    return "Inside " .. e.name
end

-- 2026-11-29 (user): leads to, outside, [picked up inside], inside, turn in
-- inside, turn in elsewhere, [wanted loot].
local GROUP_ORDER = { ["Turn in elsewhere"] = 6 }
function Focus:GroupQuests(quests)
    local plan = self:Plan()
    local groups, byName = {}, {}
    for _, q in ipairs(quests) do
        local name = self:GroupFor(q, plan) or "Other"
        local g = byName[name]
        if not g then
            g = { name = name, quests = {} }
            byName[name] = g
            groups[#groups + 1] = g
        end
        g.quests[#g.quests + 1] = q
    end
    local function rank(name)
        if GROUP_ORDER[name] then return GROUP_ORDER[name] end
        if name:find("^Leads to") then return 1 end
        if name:find("^Turn in inside") then return 5 end
        if name:find("^Outside") then return 2 end
        return 3
    end
    for _, g in ipairs(groups) do g.rank = rank(g.name) end
    table.sort(groups, function(a, b) return a.rank < b.rank end)
    return groups
end

---------------------------------------------------------------------------------------
-- Watching for changes: Gather -> Ready, entering and leaving the dungeon
---------------------------------------------------------------------------------------

local lastPhase = {}

function Focus:CheckPhase()
    local e = self:Entry()
    if not e then return end
    local p = Q.DungeonPlan:Evaluate(e)
    if not p then return end
    local was = lastPhase[e.id]
    lastPhase[e.id] = p.phase
    if was and was ~= p.phase then
        if self:IsActive() then
            if p.phase == "ready" and was == "gather" then
                say("Ready for %s: the tracker now shows only %s's quests.", e.name, e.name)
                if PlaySound and SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then
                    pcall(PlaySound, SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01)
                end
            elseif p.phase == "handin" then
                say("%s: everything is done - time to turn in.", e.name)
            end
        end
        -- The map, pins and routing follow the new phase.
        changed()
    end
    -- Back from a dungeon the tracker switched to by itself, and nothing
    -- left to turn in: put it back.
    local d = db()
    if d.auto and not IsInInstance() and p.phase ~= "handin" then
        local back = d.auto
        d.auto = nil
        d.mode = back.mode
        d.dungeon = back.dungeon
        changed()
    end
end

function Focus:OnZone()
    if not (Q.Core:Opt("DungeonAutoFocus") ~= false) then return end
    local e = Q.DungeonIndex and Q.DungeonIndex:ForInstance()
    if not e then return end
    local d = db()
    if d.mode == "dungeon" and d.dungeon == e.id then return end
    if d.mode == "dungeon" and self:Entry() and self:Entry().inst == e.inst then return end
    d.auto = d.auto or { mode = d.mode or "quests", dungeon = d.dungeon }
    d.dungeon, d.mode = e.id, "dungeon"
    say("Dungeon mode: %s (the tracker shows its quests and the run; click Quests on it to go back).", e.name)
    changed()
end

---------------------------------------------------------------------------------------
-- 2026-11-29 (user: "when they complete the final one announce to the chat
-- all dungeon quests have been completed and let the group know if they
-- missed something now is their time to get it before the group disbands").
-- Inside a dungeon, the dungeon's own quests you hold whose work is in there
-- (not "Outside <dungeon>") are watched for the run. Quests you don't hold -
-- another class's, the other faction's, the level 60 one you skip - never
-- count. When the last of them is done (objectives complete, or turned in
-- inside), once a run: a line to the group, and a note to you.
---------------------------------------------------------------------------------------

local function questDone(id, key)
    local q = Q.State:GetQuest(id)
    -- Handed in inside the dungeon: done when it's handed in, not before.
    if q and Q.Catalog:TurnInInside(id, key) then return false end
    if q then return q.ready == true end
    return Q.Api:IsFlaggedCompleted(id) and true or false
end
Focus.QuestDone = questDone

-- This visit's watch: { inst, watch = { [questID] = true }, open, announced }.
-- Leaving the dungeon ends it (a run back after a wipe starts a new one, but
-- with everything already done there's nothing to say again).
local doneWatch

function Focus:CheckQuestsDone()
    if Q.Core:Opt("DungeonQuestsDoneAnnounce") == false then return end
    local Run = Q.DungeonRun
    local e = Run and Run:IsInside() and Q.DungeonIndex:ForInstance()
    if not e then doneWatch = nil return end
    local plan = Q.DungeonPlan:Evaluate(e)
    if not plan then return end
    if not doneWatch or doneWatch.inst ~= e.inst then doneWatch = { inst = e.inst, watch = {} } end
    local run = doneWatch
    local watch = run.watch
    -- The ones you hold now (picked up inside too).
    for _, r in ipairs(plan.quests) do
        local q = r.inLog and Q.State:GetQuest(r.id)
        if q and not watch[r.id] and (r.state == "packed" or r.state == "ready") then
            local group = self:GroupFor(q, plan) or ""
            if not group:find("^Outside") then watch[r.id] = true end
        end
    end
    local n, open = 0, false
    for id in pairs(watch) do
        if not Q.State:IsInLog(id) and not Q.Api:IsFlaggedCompleted(id) then
            watch[id] = nil                         -- abandoned
        else
            n = n + 1
            if not questDone(id, e.key) then open = true end
        end
    end
    if open then run.open = true return end
    -- All done - and one was still to do while you were in here.
    if n == 0 or not run.open or run.announced then return end
    run.announced = true
    local cur = Run:Current()
    local name = (cur and cur.name) or e.name
    local inGroup = IsInGroup and IsInGroup()
    if inGroup and Q.Menu and Q.Menu.ShareText then
        Q.Menu:ShareText(("All my %s quests are done! If you still need a quest kill or item in here, now's the time - before the group heads out."):format(name))
        say("All your %s quests are done (%d) - the group's been told, in case anyone still needs something.", name, n)
    else
        say("All your %s quests are done (%d).", name, n)
    end
    if PlaySound and SOUNDKIT and SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 then
        pcall(PlaySound, SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01)
    end
end

function Focus:SetJournal(id) db().journal = id end
function Focus:Journal() return db().journal end

function Focus:Start()
    local frame = CreateFrame("Frame")
    for _, ev in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA" }) do
        Q.Core:SafeRegisterEvent(frame, ev)
    end
    frame:SetScript("OnEvent", function()
        Q.Core:After(1, function()
            local ok, err = pcall(self.OnZone, self)
            if not ok and Q.Core.log then Q.Core.log:error("DungeonFocus: %s", tostring(err)) end
            pcall(self.CheckPhase, self)
        end)
    end)
    local pending = false
    local function soon()
        if pending then return end
        pending = true
        Q.Core:After(0.5, function()
            pending = false
            local ok, err = pcall(self.CheckPhase, self)
            if not ok and Q.Core.log then Q.Core.log:error("DungeonFocus: %s", tostring(err)) end
            ok, err = pcall(self.CheckQuestsDone, self)
            if not ok and Q.Core.log then Q.Core.log:error("DungeonFocus quests done: %s", tostring(err)) end
        end)
    end
    EventBus:Subscribe("QUEST_STATE_CHANGED", soon)
    EventBus:Subscribe("QUEST_CATALOG_READY", soon)
end
