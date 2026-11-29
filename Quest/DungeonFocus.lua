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
    if q.ready then return "Turn in" end
    -- Objectives still to do outside the dungeon, or inside it.
    for i, o in ipairs(q.objectives) do
        if not o.finished then
            local geo = Catalog:GetObjectiveGeo(q.questID, i)
            if geo and geo.n and geo.n > 0 and not (geo.dungeons and geo.dungeons[1]) then
                return "Outside " .. e.name
            end
        end
    end
    return "Inside " .. e.name
end

local GROUP_ORDER = { ["Turn in"] = 9 }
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
        if name:find("^Outside") then return 2 end
        return 3
    end
    table.sort(groups, function(a, b) return rank(a.name) < rank(b.name) end)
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
        end)
    end
    EventBus:Subscribe("QUEST_STATE_CHANGED", soon)
    EventBus:Subscribe("QUEST_CATALOG_READY", soon)
end
