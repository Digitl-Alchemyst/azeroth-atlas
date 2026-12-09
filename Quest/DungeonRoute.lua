-- Azeroth Atlas | Quest / DungeonRoute
-- The Fastest order for the focused dungeon while gathering (tracker's
-- "Fast" button, option DungeonFastest), so you don't run back to the
-- same NPC twice. Every chain still to do is laid out as its stops, in the
-- order the game makes you do them:
--   pick up a step -> its objectives -> turn it in -> pick up the next ...
--   -> pick up the dungeon quest
-- A step two chains share (Sunken Temple's Into the Depths and Secret of
-- the Circle both start with The Sunken Temple and The Stone Circle) is
-- one stop. A small beam search then picks the order of all the stops,
-- each chain's in its own order, that walks the least: yards on a
-- continent, a flat CROSS_YARDS for a trip to the other one, and the walk
-- from the last stop to the dungeon's entrance. The tracker lists it
-- (DungeonPanel.lua) and the arrow takes the first stop it can point at
-- (QuestRouting.lua).
--
-- Positions are the map engine's world space (as QuestRouting); a stop
-- with no known place keeps its turn and costs nothing.

local AzerothAtlas = _G.AzerothAtlas
local Q = AzerothAtlas.Modules.Quest

local Route = {}
Q.DungeonRoute = Route

local EMPTY = {}
local YARDS = 4.575            -- per world unit (QuestRouting's YARDS_PER_WORLDUNIT)
-- A boat / zeppelin trip, counted as this walk. It must outweigh any walk
-- on one continent (Ratchet to Tanaris included), or hopping continents
-- twice looks cheaper than crossing the Barrens: all of one continent's
-- stops, then all of the other's.
local CROSS_YARDS = 20000
local SAME_YARDS = 60          -- stops this close are one visit
local BEAM = 16                -- orders kept at each step of the search
local MAX_STOPS = 80
local STALE = 30               -- seconds: rebuilt this often anyway (you moved)
-- Stops this close to where you are come before any farther one: what's by
-- the flight path you land at is picked up first, not left for a pass back
-- later that walks no farther (Blackmaw Hold: Jediga at Valormok, Ogtinc a
-- hundred yards from Ekkal; the user, 2026-12-05: "right by the flight path
-- where you land ... picking that one up step 1").
local NEAR_YARDS = 150

function Route:IsOn()
    return Q.Core:Opt("DungeonFastest") == true
end

function Route:SetOn(on)
    Q.Core:SetOpt("DungeonFastest", on and true or false)
    self.cache = nil
    if Q.Routing then Q.Routing:RequestRecalc() end
end

local function completed(id)
    return Q.Api and Q.Api:IsFlaggedCompleted(id) or false
end

local function minLevel(id)
    local Rules, Catalog = Q.Rules, Q.Catalog
    local h = Catalog:GetHeader(id)
    return (Rules and Rules.GetMinLevel and Rules:GetMinLevel(id)) or (h and h.minLevel) or 0
end

local function sortedIndexes(t)
    local list = {}
    for k in pairs(t or EMPTY) do if type(k) == "number" then list[#list + 1] = k end end
    table.sort(list)
    return list
end

-- One chain's stops: { {key, kind, questID, objIndex, res}, ... }.
local function chainStops(r, px, py, cont, key, name)
    local Index, State, Catalog, Routing = Q.DungeonIndex, Q.State, Q.Catalog, Q.Routing
    local chain = Index:Chain(r.id)
    -- Everything before the last step done or held counts as done.
    local last = 0
    for i, id in ipairs(chain) do
        if completed(id) or State:IsInLog(id) then last = i end
    end
    local steps = {}
    for i, id in ipairs(chain) do
        if i >= last and not completed(id) then steps[#steps + 1] = id end
    end
    steps[#steps + 1] = r.id
    local level = UnitLevel and UnitLevel("player") or 1
    local stops = {}
    local ax, ay, acont = px, py, cont
    local function add(s)
        stops[#stops + 1] = s
        if s.res then ax, ay, acont = s.res.x, s.res.y, s.res.cont end
    end
    for _, id in ipairs(steps) do
        local isGoal = id == r.id
        local q = State:GetQuest(id)
        if not q then
            if minLevel(id) > level then break end          -- can't go on yet
            local res = Routing.PickupRes(id, ax or 0, ay or 0, acont)
            if res and (res.inside or res.entrance) then break end
            add({ key = "p:" .. id, kind = "pickup", questID = id, res = res })
        end
        if isGoal then break end
        -- Done inside another dungeon, and the chain waits for it there
        -- (hand fix chain_waits: Egg Freezing, in Upper Blackrock Spire, for
        -- Dawn's Gambit): picked up, and nothing more of the chain till it's
        -- done (the user, 2026-12-07: "do not making a requirement for the
        -- fast gathering tracker part").
        local elsewhere = Catalog:ChainWaits(id)
        if not (q and q.ready) and elsewhere and elsewhere ~= name then break end
        -- Its work is inside this dungeon (Blackmaw Pouches, For The
        -- Horde!): picked up now, handed in after the run, and the rest of
        -- the chain waits till then (the user, 2026-12-05: "turn in black
        -- maw pouches ... i would need to go to dungeon and do quest to turn
        -- it in").
        -- So is a chain step done in this dungeon (hand fix chain_waits: Egg
        -- Freezing, on Upper Blackrock Spire).
        local waits = key and not (q and q.ready)
            and (Catalog:GetQuestDungeon(id) == key or (elsewhere ~= nil and elsewhere == name))
        if not (q and q.ready) then
            local idxs = {}
            if q then
                for i, o in ipairs(q.objectives or EMPTY) do
                    if not o.finished then idxs[#idxs + 1] = i end
                end
            else
                local row = Catalog.Quests[id]
                idxs = sortedIndexes(row and row.Objectives)
            end
            for _, i in ipairs(idxs) do
                local res = Routing.ObjectiveRes(id, i, ax or 0, ay or 0, acont)
                if res and not res.inside then
                    add({ key = "o:" .. id .. ":" .. i, kind = "obj", questID = id, objIndex = i, res = res })
                end
            end
        end
        if waits then break end
        local res = Routing.EndpointRes(id, true, ax or 0, ay or 0, acont)
        -- Handed in inside the dungeon (Operative Bijou, to Bijou somewhere
        -- in Blackrock Spire: no spot to point at): done in the run, with
        -- the rest of the chain after it.
        if (res and res.inside) or (key and Catalog:TurnInInside(id, key)) then break end
        add({ key = "t:" .. id, kind = "turnin", questID = id, res = res })
    end
    return stops
end

local function legCost(x, y, c, s)
    local res = s.res
    if not res or not x then return 0 end
    if res.cont ~= c then return CROSS_YARDS end
    return ((res.x - x) ^ 2 + (res.y - y) ^ 2) ^ 0.5 * YARDS
end

-- The stops of all chains, one per key, each with the stops before it.
local function graph(plan, px, py, cont)
    local nodes, byKey = {}, {}
    for _, r in ipairs(plan.quests or EMPTY) do
        -- (Not a quest whose chain waits on a dungeon quest you hold: For
        -- The Horde!, Blood of the Black Dragon Champion's step 4, until
        -- it's handed in. DungeonPlan's row.dupHeld. Nor one waiting on a
        -- step done in another dungeon: Egg Freezing, for Dawn's Gambit;
        -- row.waitsIn.)
        if (r.state == "pickup" or r.state == "chain" or r.state == "turnin") and not r.dupHeld and not r.waitsIn then
            local prev
            for _, s in ipairs(chainStops(r, px, py, cont, plan.entry and plan.entry.key, plan.entry and plan.entry.name)) do
                local i = byKey[s.key]
                if not i then
                    if #nodes >= MAX_STOPS then break end
                    s.pre, s.goals = {}, {}
                    nodes[#nodes + 1] = s
                    i = #nodes
                    byKey[s.key] = i
                end
                nodes[i].goals[r.id] = true
                if prev and prev ~= i then nodes[i].pre[prev] = true end
                prev = i
            end
        end
    end
    return nodes
end

-- The cheapest order of the nodes (each after its `pre`): a beam search.
local function order(nodes, px, py, cont, finish)
    local n = #nodes
    if n == 0 then return {}, 0 end
    local beam = { { vis = {}, seq = {}, cost = 0, x = px, y = py, c = cont } }
    for _ = 1, n do
        local nextBeam, best = {}, {}
        for _, st in ipairs(beam) do
            -- The stops it can go to next; only the near ones while there
            -- are any (NEAR_YARDS), and those with no place.
            local open, near = {}, false
            for i = 1, n do
                if not st.vis[i] then
                    local ok = true
                    for p in pairs(nodes[i].pre) do
                        if not st.vis[p] then ok = false break end
                    end
                    if ok then
                        local res = nodes[i].res
                        local d = res and st.x and res.cont == st.c and legCost(st.x, st.y, st.c, nodes[i]) or nil
                        open[i] = res and (d or math.huge) or false
                        if d and d <= NEAR_YARDS then near = true end
                    end
                end
            end
            for i = 1, n do
                local d = open[i]
                if d ~= nil and not (near and d and d > NEAR_YARDS) then
                    local s = nodes[i]
                    local cost = st.cost + legCost(st.x, st.y, st.c, s)
                    local vis, seq = {}, {}
                    for k, v in pairs(st.vis) do vis[k] = v end
                    vis[i] = true
                    for k = 1, #st.seq do seq[k] = st.seq[k] end
                    seq[#seq + 1] = i
                    local x, y, c = st.x, st.y, st.c
                    if s.res then x, y, c = s.res.x, s.res.y, s.res.cont end
                    -- Same stops done, ending at the same one: keep the cheaper.
                    local parts = {}
                    for k = 1, n do parts[k] = vis[k] and "1" or "0" end
                    local sig = table.concat(parts) .. ":" .. i
                    local cand = { vis = vis, seq = seq, cost = cost, x = x, y = y, c = c }
                    if not best[sig] or best[sig].cost > cost then best[sig] = cand end
                end
            end
        end
        for _, cand in pairs(best) do nextBeam[#nextBeam + 1] = cand end
        if #nextBeam == 0 then break end      -- a loop in the data: stop here
        table.sort(nextBeam, function(a, b) return a.cost < b.cost end)
        for k = BEAM + 1, #nextBeam do nextBeam[k] = nil end
        beam = nextBeam
    end
    -- The walk on to the dungeon counts too.
    local win, winCost
    for _, st in ipairs(beam) do
        local c = st.cost + (finish and legCost(st.x, st.y, st.c, { res = finish }) or 0)
        if not winCost or c < winCost then win, winCost = st, c end
    end
    local seq = {}
    for _, i in ipairs(win.seq) do seq[#seq + 1] = nodes[i] end
    -- Anything a loop in the data left out, at the end in its own order.
    local seen = {}
    for _, i in ipairs(win.seq) do seen[i] = true end
    for i = 1, n do if not seen[i] then seq[#seq + 1] = nodes[i] end end
    return seq, winCost
end

local function stopText(s)
    local Catalog, State = Q.Catalog, Q.State
    local name = (Q.Menu and Q.Menu.QuestTitle and Q.Menu.QuestTitle(s.questID)) or Catalog:GetName(s.questID) or "?"
    if s.kind == "pickup" then return "Pick up " .. name end
    if s.kind == "turnin" then return "Turn in " .. name end
    local q = State:GetQuest(s.questID)
    local o = q and q.objectives and q.objectives[s.objIndex]
    local what = (o and o.text ~= "" and o.text) or (s.res and s.res.name) or "objective"
    return name .. ": " .. what
end
Route.StopText = stopText

-- Stops one after another at the same place make one visit.
local function visits(seq)
    local out = {}
    for _, s in ipairs(seq) do
        local v = out[#out]
        local same = v and v.res and s.res and v.res.cont == s.res.cont
            and ((v.res.x - s.res.x) ^ 2 + (v.res.y - s.res.y) ^ 2) ^ 0.5 * YARDS <= SAME_YARDS
        if same or (v and not s.res) then
            v.stops[#v.stops + 1] = s
        else
            out[#out + 1] = { res = s.res, stops = { s } }
        end
    end
    local Map, Index = AzerothAtlas.Map, Q.DungeonIndex
    for _, v in ipairs(out) do
        local bits = {}
        for _, s in ipairs(v.stops) do bits[#bits + 1] = stopText(s) end
        v.text = table.concat(bits, "; ")
        local res = v.res
        if res and res.mId and Map and Map.WorldToZone then
            local ok, zx, zy = pcall(Map.WorldToZone, Map, res.mId, res.x, res.y)
            if ok and zx then v.where = Index.PlaceName(res.mId, zx, zy) end
        end
        -- Who's there: the giver / turn-in NPC.
        for _, s in ipairs(v.stops) do
            if s.kind ~= "obj" and s.res and s.res.name and s.res.name ~= "?" then v.who = s.res.name break end
        end
    end
    return out
end

-- The order for the focused dungeon: { stops, visits, yards, crossings }, or
-- nil when it isn't gathering (or there's nothing to do).
function Route:Get()
    local Focus, Routing = Q.DungeonFocus, Q.Routing
    if not (Focus and Focus:IsActive() and Routing) then return nil end
    local plan = Focus:Plan()
    if not plan or plan.phase ~= "gather" then return nil end
    local c = self.cache
    local now = GetTime()
    if c and c.stamp == plan.stamp and c.entry == plan.entry and now - c.at < STALE then return c.route end
    local px, py, cont = Routing:GetPlayerPos()
    local route
    local ok, err = pcall(function()
        local nodes = graph(plan, px, py, cont)
        if #nodes == 0 then return end
        local e = plan.entry
        local finish = e and e.key and Routing.EntranceRes and Routing.EntranceRes({ e.key }, px or 0, py or 0, cont) or nil
        if finish and finish.inside then finish = nil end
        local seq, cost = order(nodes, px, py, cont, finish)
        -- What the tracker says: the walking on each continent and the sea
        -- trips, apart (the search's cost counts a trip as CROSS_YARDS).
        local crossings, walk, lx, ly, lc = 0, 0, px, py, cont
        for _, s in ipairs(seq) do
            if s.res then
                if lc and s.res.cont ~= lc then
                    crossings = crossings + 1
                elseif lx then
                    walk = walk + legCost(lx, ly, lc, s)
                end
                lx, ly, lc = s.res.x, s.res.y, s.res.cont
            end
        end
        route = { stops = seq, visits = visits(seq), yards = walk, cost = cost, crossings = crossings }
    end)
    if not ok and Q.Core.log then Q.Core.log:error("DungeonRoute: %s", tostring(err)) end
    self.cache = { stamp = plan.stamp, entry = plan.entry, at = now, route = route }
    return route
end

-- The first stop of the order, or nil.
function Route:Next()
    local r = self:Get()
    return r and r.stops[1] or nil
end

-- For the tests.
Route._order, Route._visits = order, visits

function Route:Start() end
