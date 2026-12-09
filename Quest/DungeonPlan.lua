-- Azeroth Atlas | Quest / DungeonPlan
-- Where the character stands with each of a dungeon's quests, and so
-- where the whole dungeon stands: gather the quests and chains first, then
-- the journal and tracker switch to the dungeon's own quests. Logic only;
-- the journal, tracker and map read it.
--
-- A quest's state is that of the first step of its chain not yet done:
--   done      turned in
--   packed    the dungeon quest itself is in the log (ready for the dungeon)
--   ready     ... and its objectives are done: turn it in
--   chain     an earlier quest of the chain is in the log: do it
--   turnin    an earlier quest is done: turn it in
--   pickup    the next quest can be picked up now (step = which one)
--   inside    the next quest is picked up inside the dungeon
--   collect   never picked up (hand fix turn_in_only: the Scourgestone
--             turn-ins): collect its items and hand them in, as often
--             as you like; not gathering, and never holds back Ready
--   level     the next quest needs a higher level, and nothing else
--             (detail = the level)
--   rep       it needs more reputation, and maybe a higher level, nothing
--             else (detail = { faction, need = standing value, level })
--   blocked   never for this character: another race, class, faction or
--             profession, it or a quest before it (barred), or it can't be
--             offered now for another reason (detail = why); the journal
--             leaves these out
--
-- The dungeon's phase:
--   run       you're inside it
--   gather    some quest can still be picked up or advanced outside
--   ready     nothing left to gather (or the player said so: manual Ready)
--   handin    outside, everything for it done but turning in
-- Quests at "level", "rep" or "blocked" never hold back Ready: the player
-- may not want every quest.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Plan = {}
Q.DungeonPlan = Plan

local EMPTY = {}

-- What the tracker / journal say for each state.
Plan.LABELS = {
    done = "Done", packed = "In your log", ready = "Turn in", chain = "In your log",
    turnin = "Turn in first", pickup = "Pick up", inside = "Pick up inside", collect = "Collect",
    level = "Level", rep = "Reputation", blocked = "Not available",
}
-- Journal order: what you can act on first.
Plan.ORDER = { pickup = 1, turnin = 2, chain = 3, inside = 4, packed = 5, ready = 6, collect = 7, level = 8, rep = 9,
    blocked = 10, done = 11 }

-- Turned in, or behind a quest that is: a later quest of its chain done
-- or in the log (opts.implied, built by Evaluate).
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

-- Is that all that keeps it from being offered? Asked again as if the
-- character had the level it needs (need), and with ignoreRep as if it had
-- the reputation too (what can never come, barred() has ruled out). why.
local function onlyThat(questID, need, opts, ignoreRep)
    local at = {}
    for k, v in pairs(opts) do at[k] = v end
    at.level = need or opts.level
    at.ignoreRep = ignoreRep
    local ok, _, why = Q.Catalog:IsAvailableNow(questID, at)
    if ok or (type(why) == "string" and why:find("^needs quest")) then return true end
    return false, why
end

-- Why this character can never do the quest, or nil: the other faction's,
-- another class's, or barred by Rules:Barred (race, profession, ...), it or
-- a quest that has to be turned in before it (all of them; of "any one of
-- these", every one). Only what more levels, reputation and quests can't
-- change: the journal leaves these quests out (the user, 2026-12-04:
-- "things like race class faction or profession should be hidden from the
-- gather list entirely"). Cached in opts for one Evaluate.
local function barred(questID, opts, depth)
    local cache = opts.barred
    if not cache then cache = {}; opts.barred = cache end
    local hit = cache[questID]
    if hit ~= nil then return hit or nil end
    cache[questID] = false -- (a loop in the data: not barred on that)
    local Catalog, Rules, State = Q.Catalog, Q.Rules, Q.State
    local why
    local h = Catalog:GetHeader(questID)
    if h then
        local f = opts.faction
        if (h.side == 1 and f == "Horde") or (h.side == 2 and f == "Alliance") then
            if not (Rules and Rules.RecordedForFaction and Rules:RecordedForFaction(questID, f)) then
                why = "the other faction's"
            end
        end
        local classes = not why and Catalog:OtherClassQuest(questID)
        if classes then why = "for " .. classes end
    end
    if not why and Rules then why = Rules:Barred(questID, opts.level) end
    if not why and Rules and (depth or 0) < 30 then
        local function open(id)
            return done(id, opts) or Rules:IsMet(id) or (State and State:IsInLog(id)) or not barred(id, opts, (depth or 0) + 1)
        end
        local all, any = Rules:Prereqs(questID)
        for _, id in ipairs(all or EMPTY) do
            if not open(id) then why = barred(id, opts, (depth or 0) + 1); break end
        end
        if not why and any and #any > 0 then
            local one = false
            for _, id in ipairs(any) do
                if open(id) then one = true; break end
            end
            if not one then why = barred(any[1], opts, (depth or 0) + 1) end
        end
    end
    cache[questID] = why or false
    return why
end

-- state, detail for one quest on its own (not walking its chain).
-- needsPrev: it isn't offered because an earlier quest isn't done.
local function stateOf(questID, isGoal, key, opts)
    -- Never picked up (hand fix turn_in_only: the Scourgestone turn-ins):
    -- bring the items and the giver hands it in at once; a repeatable one
    -- as often as you like, so it's never done.
    local turnInOnly = Q.Catalog:TurnInOnly(questID)
    local data = AzerothAtlas.QuestData or EMPTY
    local again = turnInOnly and (data.Repeatable or EMPTY)[questID] == true
    if not again and done(questID, opts) then return "done" end
    local State = Q.State
    local q = State and State:GetQuest(questID)
    if q then
        if isGoal then return q.ready and "ready" or "packed" end
        return q.ready and "turnin" or "chain"
    end
    local ok, _, why = Q.Catalog:IsAvailableNow(questID, opts)
    if not ok and again and why == "done" then ok = true end
    if ok then
        if turnInOnly then return "collect" end
        return insideKey(questID, false, key) and "inside" or "pickup"
    end
    -- Never for this character (race, class, faction, profession, ...),
    -- it or what has to come before it.
    local bar = barred(questID, opts)
    if bar then return "blocked", bar end
    -- Too high, or the reputation isn't there yet, and nothing else: kept,
    -- with what it takes.
    local need = minLevel(questID)
    if need <= (opts.level or 1) then
        need = type(why) == "string" and tonumber(why:match("^needs level (%d+)")) or nil
    end
    local faction, value
    if Q.Rules then faction, value = Q.Rules:RepMissing(questID) end
    if need or faction then
        local only, whyAt = onlyThat(questID, need, opts, faction ~= nil)
        if not only then return "blocked", whyAt end
        if faction then return "rep", { faction = faction, need = value, level = need } end
        return "level", need
    end
    if type(why) == "string" and why:find("^needs quest") then return nil, why, true end
    return "blocked", why
end

-- state, step questID, detail for a dungeon quest: its own state, or that
-- of the first unfinished step before it.
function Plan:StepFor(goal, key, opts)
    opts = opts or self:Opts()
    local st, detail, needsPrev = stateOf(goal, true, key, opts)
    local Rules = Q.Rules
    if not needsPrev then
        -- Too high, or the reputation for it, and its card is the quest
        -- its chain starts with (hand fix journal_start; only Breastplate
        -- of the Chromatic Flight and Legplates of the Chromatic Defier:
        -- The Matron Protectorate, from Awbee inside Upper Blackrock Spire,
        -- the user, 2026-12-04): that step; one in the log, its own state.
        -- A chain whose path here isn't this character's (another class's
        -- step) names the quest itself.
        if (st == "level" or st == "rep") and Q.Catalog:JournalStart(goal) then
            for _, step in ipairs(Q.DungeonIndex:Chain(goal)) do
                if not (done(step, opts) or (Rules and Rules.IsMet and Rules:IsMet(step))) then
                    if Q.State and Q.State:IsInLog(step) then
                        local s, d = stateOf(step, false, key, opts)
                        return s, step, d
                    end
                    if barred(step, opts) then break end
                    return st, step, detail
                end
            end
        end
        return st, goal, detail
    end
    -- A step in your log is where the chain stands: the steps before it are
    -- behind you, flagged done or not (Egg Freezing needs no quest before it,
    -- so you can hold it without Broodling Essence's line; the journal then
    -- said "pick up Broodling Essence" instead of Egg Freezing, inside).
    local chain = Q.DungeonIndex:Chain(goal)
    local from = 1
    local State = Q.State
    if State then
        for i = #chain, 1, -1 do
            if State:IsInLog(chain[i]) then from = i break end
        end
    end
    for i = from, #chain do
        local step = chain[i]
        local met = done(step, opts) or (Rules and Rules.IsMet and Rules:IsMet(step))
        if not met then
            local s, d, prev = stateOf(step, false, key, opts)
            if not prev then return s, step, d end
        end
    end
    return "blocked", goal, detail
end

-- A quest in the log with work left outside the dungeon (an unfinished
-- objective the data places on an outdoor map).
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
-- { entry, phase, quests = { {id, state, step, detail, inLog, turnInInside,
--   workInside, pickInside, outside, leadsTo, startCard, leadsToAll, dupOf,
--   dupHeld, waitsIn, stepState, stepDetail}, ... } (journal order), counts =
--   { [state] = n, insideTurnin, insideSteps, pickupSteps, waitGather }, gatherLeft,
--   allow = { [questID] = true } (quests in the log the tracker shows),
--   pickups = { [questID] = goal }, chainSet }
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
        Q.Rules and Q.Rules.Serial or 0,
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
    -- A quest of this dungeon that is an earlier step of another of its
    -- quests is that one's chain, not a row of its own (so finished early
    -- steps don't show), unless it's in the log.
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
            -- Its card is the quest its chain starts with (hand fix
            -- journal_start: the Chromatic armour only).
            if step ~= id and Catalog:JournalStart(id) then row.startCard = true end
            -- Turned in inside the dungeon (the journal's "Turn in inside" section,
            -- the tracker's group).
            if st == "packed" and row.inLog then row.outside = Plan.WorkOutside(State:GetQuest(id)) end
            if (st == "ready" or st == "packed") and Catalog:TurnInInside(id, e.key) then
                row.turnInInside = true
                if st == "ready" then res.counts.insideTurnin = (res.counts.insideTurnin or 0) + 1 end
            end
            -- The step of its chain in your log is handed in inside the
            -- dungeon (Operative Bijou, to Bijou in Lower Blackrock Spire):
            -- ready, it's a turn-in inside (row.turnInInside); still to do,
            -- with its work inside too, an inside quest (row.workInside).
            -- Either way it needs the dungeon, not more gathering, and the
            -- tracker keeps it in there (the user, 2026-12-04).
            if (st == "chain" or st == "turnin") and step ~= id and Catalog:TurnInInside(step, e.key) then
                if st == "turnin" then
                    row.turnInInside = true
                elseif not Plan.WorkOutside(State:GetQuest(step)) then
                    row.workInside = true
                end
                if row.turnInInside or row.workInside then
                    res.counts.insideSteps = (res.counts.insideSteps or 0) + 1
                    res.allow[step] = true
                end
            end
            -- The step of its chain in your log is done inside another
            -- dungeon (hand fix chain_waits: Egg Freezing, in Upper
            -- Blackrock Spire, for Dawn's Gambit in Scholomance): the chain
            -- waits for it, not gathering and no Fast order stops; the
            -- tracker keeps it under Leads to, with a note on where it's
            -- done (row.waitsIn = where; the user, 2026-12-07: "do not
            -- making a requirement for the fast gathering tracker part",
            -- "doing egg freezing should stay in the leads to scholo
            -- category").
            -- The same step on the dungeon it's done in (Egg Freezing, for
            -- Egg Collection in Upper Blackrock Spire) is work inside, like
            -- Operative Bijou's: the tracker's and journal's Inside, not
            -- gathering (the user, 2026-12-09: "move egg freezing from leads
            -- to upper black spire to inside upper black rock spire").
            if st == "chain" and step ~= id then
                local place = Catalog:ChainWaits(step)
                if place and place ~= e.name then
                    row.waitsIn = place
                    res.counts.waitGather = (res.counts.waitGather or 0) + 1
                elseif place and not row.workInside and not Plan.WorkOutside(State:GetQuest(step)) then
                    row.workInside = true
                    res.counts.insideSteps = (res.counts.insideSteps or 0) + 1
                    res.allow[step] = true
                end
            end
            -- Too high, or the reputation isn't there, for a quest picked up
            -- inside the dungeon (Seal of Ascension, from Vaelan in Lower
            -- Blackrock Spire): it's listed, greyed, with the inside pickups
            -- rather than the quests to gather (the user, 2026-12-04).
            if (st == "level" or st == "rep") and insideKey(step, false, e.key) then row.pickInside = true end
            -- The step its chain starts with may be open already, or need
            -- less than the dungeon quest (Doctor Theolen Krastinov at 55,
            -- for Menethil's Gift at 57): its own state, for the card.
            if (st == "level" or st == "rep") and row.startCard then
                row.stepState, row.stepDetail = stateOf(step, false, e.key, opts)
            end
            res.quests[#res.quests + 1] = row
            res.counts[st] = (res.counts[st] or 0) + 1
            if row.inLog then res.allow[id] = true end
            if st == "pickup" or st == "inside" then res.pickups[step] = res.pickups[step] or id end
            -- Quests picked up inside, and where: kept in every phase, Ready and
            -- the run too.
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
    -- A dungeon quest in your log that's also an earlier step of another of
    -- its quests (Operative Bijou, step 1 of Bijou's Reconnaissance
    -- Report): one card, its own, showing the chain it leads to
    -- (row.leadsTo); the other quest's row, at that step, would show it
    -- again: row.dupOf, and the journal doesn't list it (the user,
    -- 2026-12-04: "we have operative bijou twice keep the one that shows
    -- the chain on expand").
    local byId = {}
    for _, row in ipairs(res.quests) do byId[row.id] = row end
    for _, row in ipairs(res.quests) do
        local held = row.step and row.step ~= row.id and byId[row.step]
        if held and held.inLog then
            row.dupOf = held.id
            row.dupHeld = true
            held.leadsTo = held.leadsTo or row.id
            -- The rest of its chain waits until that quest is handed in:
            -- not gathering, no Fast order stops (DungeonRoute). For The
            -- Horde! (kill Rend, in here) in the log of a level 56: Ready,
            -- then its turn-in, then the steps on to Blood of the Black
            -- Dragon Champion (the user, 2026-12-05: "at my current state
            -- do quest inside dungeon hide rest of chain from the fast
            -- tracker steps, once the quest is done move it to the turn in
            -- state, after the quest is turned in, show all the next
            -- steps").
            if (row.state == "pickup" or row.state == "chain" or row.state == "turnin")
                and not (row.turnInInside or row.workInside or row.waitsIn) then
                res.counts.dupGather = (res.counts.dupGather or 0) + 1
            end
        end
    end
    -- Quests whose card is the quest their chain starts with (hand fix
    -- journal_start), waiting on the same step: one card, for that step,
    -- leading to all of them (row.leadsToAll on the first, row.dupOf on
    -- the rest; the user, 2026-12-04: "it should show the quest that
    -- starts the chain not these 2", the Chromatic armour only).
    local byStep = {}
    for _, row in ipairs(res.quests) do
        if row.startCard and not row.dupOf and row.state ~= "blocked" and row.state ~= "done" then
            local d = row.detail
            local dk = type(d) == "table" and (tostring(d.faction) .. ":" .. tostring(d.need) .. ":" .. tostring(d.level))
                or tostring(d)
            local k = table.concat({ row.step, row.state, dk, tostring(row.pickInside), tostring(row.turnInInside),
                tostring(row.workInside) }, "|")
            local first = byStep[k]
            if first then
                first.leadsToAll = first.leadsToAll or { first.id }
                first.leadsToAll[#first.leadsToAll + 1] = row.id
                row.dupOf = first.id
                -- (One card: counted once in what's left to gather, and
                -- in what's for later.)
                if (row.state == "pickup" or row.state == "chain" or row.state == "turnin")
                    and not (row.turnInInside or row.workInside) then
                    res.counts.dupGather = (res.counts.dupGather or 0) + 1
                end
                if row.state == "level" or row.state == "rep" then
                    res.counts.dupLater = (res.counts.dupLater or 0) + 1
                end
            else
                byStep[k] = row
            end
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
    -- (A chain step done inside the dungeon isn't gathering, nor one done
    -- inside another that its chain waits for.)
    local gatherLeft = (c.pickup or 0) + (c.chain or 0) + (c.turnin or 0) - (c.insideSteps or 0) - (c.dupGather or 0)
        - (c.waitGather or 0)
    res.gatherLeft = gatherLeft
    -- A quest handed in inside still needs the dungeon.
    local unfinished = (c.packed or 0) + (c.insideTurnin or 0) + (c.insideSteps or 0)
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
    -- A step a chain waits on, done in another dungeon, stays on the
    -- tracker under Leads to (row.waitsIn), gathering or not.
    if res.phase ~= "run" then
        for _, row in ipairs(res.quests) do
            if row.waitsIn then res.allow[row.step] = true end
        end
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
    -- Cards for later (too high, or the reputation): one per step.
    res.later = (c.level or 0) + (c.rep or 0) - (c.dupLater or 0)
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
