-- Azeroth Atlas | Quest / DungeonPlan
-- 2026-11-28 (user: "pre dungeon it should show all the quest to gather,
-- starting out it should guide us to the quest to pick up then through any
-- chains leading to the dungeon ... once we complete all chains the dungeon
-- journal and tracker should swap to dungeon quest only mode"). Where the
-- character stands with each of a dungeon's quests, and so where the whole
-- dungeon stands. Logic only - the journal, tracker and map read it.
--
-- A quest's state is that of the first step of its chain not yet done:
--   done      turned in
--   packed    the dungeon quest itself is in the log (ready for the dungeon)
--   ready     ... and its objectives are done: turn it in
--   chain     an earlier quest of the chain is in the log: do it
--   turnin    an earlier quest is done: turn it in
--   pickup    the next quest can be picked up now (step = which one)
--   inside    the next quest is picked up inside the dungeon
--   level     the next quest needs a higher level (detail = the level)
--   blocked   it can't be offered to this character now (detail = why)
--
-- The dungeon's phase:
--   run       you're inside it
--   gather    some quest can still be picked up or advanced outside
--   ready     nothing left to gather (or the player said so: manual Ready)
--   handin    outside, everything for it done but turning in
-- Quests at "level" or "blocked" never hold back Ready (user: "if we dont
-- want to get all the quest").

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Plan = {}
Q.DungeonPlan = Plan

local EMPTY = {}

-- What the tracker / journal say for each state.
Plan.LABELS = {
    done = "Done", packed = "In your log", ready = "Turn in", chain = "In your log",
    turnin = "Turn in first", pickup = "Pick up", inside = "Pick up inside",
    level = "Level", blocked = "Not available",
}
-- Journal order: what you can act on first.
Plan.ORDER = { pickup = 1, turnin = 2, chain = 3, inside = 4, packed = 5, ready = 6, level = 7, blocked = 8, done = 9 }

-- Turned in - or, 2026-11-28 (user: "it doesnt show the sm quest ive
-- already done as completed"), behind a quest that is: a later quest of its
-- chain done or in the log (opts.implied, built by Evaluate).
local function done(id, opts)
    local Api = Q.Api
    if Api and Api:IsFlaggedCompleted(id) then return true end
    if opts and opts.implied and opts.implied[id] then return true end
    return false
end

-- Never for this character: the other faction's, another class's.
function Plan:NotForMe(questID)
    local Catalog = Q.Catalog
    local h = Catalog:GetHeader(questID)
    if not h then return true end
    local f = UnitFactionGroup and UnitFactionGroup("player")
    if (h.side == 1 and f == "Horde") or (h.side == 2 and f == "Alliance") then return true end
    if Catalog:OtherClassQuest(questID) then return true end
    return false
end

local function insideKey(questID, useEnd, key)
    if not key then return false end
    local list = Q.Catalog:GetEndpointDungeons(questID, useEnd)
    for _, k in ipairs(list or EMPTY) do
        if k == key then return true end
    end
    return false
end

local function minLevel(questID)
    local Rules, Catalog = Q.Rules, Q.Catalog
    local h = Catalog:GetHeader(questID)
    return (Rules and Rules:GetMinLevel(questID)) or (h and h.minLevel) or 0
end

-- state, detail for one quest on its own (not walking its chain).
-- needsPrev: it isn't offered because an earlier quest isn't done.
local function stateOf(questID, isGoal, key, opts)
    if done(questID, opts) then return "done" end
    local State = Q.State
    local q = State and State:GetQuest(questID)
    if q then
        if isGoal then return q.ready and "ready" or "packed" end
        return q.ready and "turnin" or "chain"
    end
    local ok, _, why = Q.Catalog:IsAvailableNow(questID, opts)
    if ok then
        return insideKey(questID, false, key) and "inside" or "pickup"
    end
    local need = minLevel(questID)
    if need > (opts.level or 1) then return "level", need end
    if type(why) == "string" then
        local lv = tonumber(why:match("^needs level (%d+)"))
        if lv then return "level", lv end
        if why:find("^needs quest") then return nil, why, true end
    end
    return "blocked", why
end

-- state, step questID, detail for a dungeon quest: its own state, or that
-- of the first unfinished step before it.
function Plan:StepFor(goal, key, opts)
    opts = opts or self:Opts()
    local st, detail, needsPrev = stateOf(goal, true, key, opts)
    if not needsPrev then return st, goal, detail end
    local Rules = Q.Rules
    for _, step in ipairs(Q.DungeonIndex:Chain(goal)) do
        local met = done(step, opts) or (Rules and Rules.IsMet and Rules:IsMet(step))
        if not met then
            local s, d, prev = stateOf(step, false, key, opts)
            if not prev then return s, step, d end
        end
    end
    return "blocked", goal, detail
end

-- 2026-11-29: a quest in the log with work left outside the dungeon (an
-- unfinished objective the data places on an outdoor map).
function Plan.WorkOutside(q)
    if not q then return false end
    for i, o in ipairs(q.objectives or EMPTY) do
        if not o.finished then
            local geo = Q.Catalog:GetObjectiveGeo(q.questID, i)
            if geo and geo.n and geo.n > 0 and not (geo.dungeons and geo.dungeons[1]) then return true end
        end
    end
    return false
end

function Plan:Opts()
    local opts = Q.Catalog:PlayerOpts(true)
    opts.ignoreHidden = true
    return opts
end

-- Everything about one dungeon entry, cached until something changes:
-- { entry, phase, quests = { {id, state, step, detail, inLog}, ... } (journal
--   order), counts = { [state] = n }, allow = { [questID] = true } (quests in the
--   log the tracker shows), pickups = { [questID] = goal }, chainSet }
local cache = {}
EventBus:Subscribe("QUEST_CATALOG_READY", function() for k in pairs(cache) do cache[k] = nil end end)

function Plan:Serial()
    return self._serial or 0
end

function Plan:Evaluate(e)
    if not e then return nil end
    local Catalog, State = Q.Catalog, Q.State
    if not (Catalog and Catalog.Ready) then return nil end
    local Focus = Q.DungeonFocus
    local manual = Focus and Focus:IsManualReady(e.id) or false
    local here = Catalog:CurrentInstance()
    local stamp = table.concat({
        State and State.Serial or 0, UnitLevel("player") or 0, Catalog.Count, tostring(manual),
        tostring(here), math.floor(GetTime() / 15), Q.Debug and Q.Debug.Serial or 0,
    }, ":")
    local hit = cache[e.id]
    if hit and hit.stamp == stamp then return hit end

    local opts = self:Opts()
    local goals = Q.DungeonIndex:Goals(e)
    -- Done by implication: whatever comes before a quest that's done or held.
    local implied = {}
    for _, id in ipairs(goals) do
        if done(id) or State:IsInLog(id) then
            for _, step in ipairs(Q.DungeonIndex:Chain(id)) do implied[step] = true end
        end
    end
    opts.implied = implied
    local res = { entry = e, stamp = stamp, quests = {}, counts = {}, allow = {}, pickups = {}, chainSet = {}, folded = {},
        insidePickups = {} }
    local insideSeen = {}
    -- 2026-11-28 (user: "it shows cenarion aid as done, we want to just hide
    -- the first parts of the chains that are done"): a quest of this dungeon
    -- that is an earlier step of another of its quests is that one's chain,
    -- not a row of its own - unless it's in the log.
    local before = {}
    for _, id in ipairs(goals) do
        if not self:NotForMe(id) then
            for _, step in ipairs(Q.DungeonIndex:Chain(id)) do
                if step ~= id then before[step] = id end
            end
        end
    end
    for _, id in ipairs(goals) do
        if before[id] and not State:IsInLog(id) then
            res.folded[id] = before[id]
        elseif not self:NotForMe(id) then
            local st, step, detail = self:StepFor(id, e.key, opts)
            -- A step that is itself one of this dungeon's quests is listed
            -- under its own name; this one just waits for it.
            local row = { id = id, state = st, step = step, detail = detail, inLog = State:IsInLog(id) }
            -- 2026-11-29: turned in inside the dungeon (the journal's "Turn in
            -- inside" section, the tracker's group).
            if st == "packed" and row.inLog then row.outside = Plan.WorkOutside(State:GetQuest(id)) end
            if (st == "ready" or st == "packed") and Catalog:TurnInInside(id, e.key) then
                row.turnInInside = true
                if st == "ready" then res.counts.insideTurnin = (res.counts.insideTurnin or 0) + 1 end
            end
            res.quests[#res.quests + 1] = row
            res.counts[st] = (res.counts[st] or 0) + 1
            if row.inLog then res.allow[id] = true end
            if st == "pickup" or st == "inside" then res.pickups[step] = res.pickups[step] or id end
            -- 2026-11-28 (user: "when we are ready ... show quest to pick up and
            -- tell where they are on the inside in a new section"): kept in
            -- every phase, Ready and the run too.
            if st == "inside" and not insideSeen[step] then
                insideSeen[step] = true
                res.insidePickups[#res.insidePickups + 1] = { step = step, goal = id }
            end
            for _, c in ipairs(Q.DungeonIndex:Chain(id)) do res.chainSet[c] = true end
        end
    end
    -- The same step can open several dungeon quests: count it once.
    local steps = {}
    res.counts.pickupSteps = 0
    for step, goal in pairs(res.pickups) do
        if not steps[step] then
            steps[step] = true
            local r
            for _, row in ipairs(res.quests) do if row.id == goal then r = row break end end
            if r and r.state == "pickup" then res.counts.pickupSteps = res.counts.pickupSteps + 1 end
        end
    end
    table.sort(res.quests, function(a, b)
        local oa, ob = Plan.ORDER[a.state] or 99, Plan.ORDER[b.state] or 99
        if oa ~= ob then return oa < ob end
        local ha, hb = Catalog:GetHeader(a.id), Catalog:GetHeader(b.id)
        if ha.level ~= hb.level then return ha.level < hb.level end
        return a.id < b.id
    end)

    local c = res.counts
    local gatherLeft = (c.pickup or 0) + (c.chain or 0) + (c.turnin or 0)
    -- A quest handed in inside still needs the dungeon (2026-11-29).
    local unfinished = (c.packed or 0) + (c.insideTurnin or 0)
    local outsideReady = (c.ready or 0) - (c.insideTurnin or 0)
    local inside = here ~= nil and e.key ~= nil and here == e.key
    if inside then
        res.phase = "run"
    elseif manual then
        res.phase = (unfinished == 0 and outsideReady > 0) and "handin" or "ready"
    elseif gatherLeft > 0 then
        res.phase = "gather"
    elseif unfinished == 0 and outsideReady > 0 then
        res.phase = "handin"
    else
        res.phase = "ready"
    end
    -- Gathering, the chain quests in the log count as this dungeon's too.
    if res.phase == "gather" then
        for id in pairs(res.chainSet) do
            if State:IsInLog(id) then res.allow[id] = true end
        end
    else
        res.pickups = {}
    end
    -- How many of the dungeon's quests you hold, for the journal's summary.
    res.held = (c.packed or 0) + (c.ready or 0)
    res.total = #res.quests - (c.done or 0)
    cache[e.id] = res
    self._serial = (self._serial or 0) + 1
    return res
end

-- How many of a dungeon's quests are in the log (for the drop-down), cheap.
function Plan:HeldCount(e)
    local State = Q.State
    local n = 0
    local _, set = Q.DungeonIndex:Goals(e)
    for id in pairs(set or EMPTY) do
        if State:IsInLog(id) then n = n + 1 end
    end
    return n
end

-- The lowest level this character can pick up one of the dungeon's quests
-- at (for "quests too high" in the drop-down), or nil when it has none.
function Plan:LowestPickup(e)
    local low
    for _, id in ipairs((Q.DungeonIndex:Goals(e))) do
        if not self:NotForMe(id) then
            local lv = minLevel(id)
            for _, step in ipairs(Q.DungeonIndex:Chain(id)) do
                local s = minLevel(step)
                if s < lv then lv = s end
            end
            if not low or lv < low then low = lv end
        end
    end
    return low
end

function Plan:Start() end
