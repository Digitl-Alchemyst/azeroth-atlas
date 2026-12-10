-- Azeroth Atlas | Quest / QuestRouting
-- Answers one question for everything else in the Quest module: where
-- should the player go next? No UI of its own - the arrow (HUDArrow.lua),
-- the tracker's distance column and sort order (QuestTracker.lua) and the
-- map window's route trail (Map/MinimapEngine.lua) all read from here.
--
--   Routing.Target      the current destination, or nil:
--                       { kind="quest"|"point", questID, objIndex,
--                         x, y (world), mId, cont, name, detail,
--                         inside, entrance, source, auto }
--   Routing.QuestInfo   [questID] = { res=, objIndex=, dist=, yards=, far= }
--                       for every tracked quest, refreshed about once a second
--   "QUEST_ROUTE_CHANGED" on the EventBus when the destination itself
--                       changes (not on every small position update)
--
-- Ported from Carbonite.Quests/Tracking.lua:
--   ResolveTrackTarget (:424)   the catalog-objective -> live -> catalog-
--                               endpoint fallback chain, and the swap to a
--                               dungeon's entrance for objectives inside an
--                               instance the player isn't in
--   LiveQuestPos (:278)         Blizzard's own waypoint/POI for a quest
--   CalcAutoTrack (:468)        "closest tracked objective wins"
-- and from Nx.Map:Update's player-speed sampling (MapEngine.lua:6553-6569).
--
-- Not ported, on purpose:
--   - Carbonite's Map:SetTarget pipeline and its zone-to-zone path
--     planner. A destination here is one world point; one on another
--     continent is reported as "far". Flights, boats and portals toward
--     it are Map/Travel.lua's job (the arrow asks it), not this file's.
--   - RefineLiveMapId / the phased-map projection: both exist to feed
--     that path planner the right map id.
--   - Carbonite's quest-area "blob" drawing (UpdateQuestBlob): quest areas
--     are QuestOverlay.lua's, drawn differently.
--
-- Positions are in the map engine's own world space (Map:GetWorldPos),
-- shared across a whole continent; one world unit is 4.575 yards.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest
local Map = AzerothAtlas.Map
local Api = Q.Api
local Catalog = Q.Catalog

local Routing = {}
Q.Routing = Routing

Routing.QuestInfo = {}
Routing.PlyrSpeed = 0

local YARDS_PER_WORLDUNIT = 4.575
Routing.YARDS_PER_WORLDUNIT = YARDS_PER_WORLDUNIT

local POS_TTL = 0.04            -- player position is re-read at most this often
local MAP_TTL = 0.5             -- ... and the player's map id this often
local LIVE_CACHE_TTL = 0.5      -- Carbonite's own value for LiveQuestPos
local TICK = 0.25               -- active target refresh
local FULL_EVERY = 4            -- every Nth tick re-resolves all tracked quests
local POINT_ARRIVAL_YARDS = 7   -- same radius the map's own goto uses

-- An auto-tracked quest keeps the arrow until another is closer by
-- this factor, so two objectives at similar distances don't trade the
-- arrow back and forth as the player moves.
local AUTO_SWITCH_FACTOR = 0.85
-- For a while after one of its objectives moves, a quest counts as this
-- much nearer when picking the closest (Carbonite's auto-watch idea): the
-- arrow stays on what you're doing.
local WORKING_FACTOR = 0.5
local WORKING_SECONDS = 180

local huge = math.huge

---------------------------------------------------------------------------------------
-- Player position
---------------------------------------------------------------------------------------

-- worldX, worldY, continent, mapId - or nil when the player is somewhere
-- the map engine can't place (inside an instance, mostly). Independent
-- of the map window: that engine only tracks the player while its
-- window is open, and the arrow has to work with it closed.
function Routing:GetPlayerPos()
    local now = GetTime()
    if self._posAt and now - self._posAt < POS_TTL then
        return self.PlyrX, self.PlyrY, self.PlyrCont, self.PlyrMapId
    end
    self._posAt = now

    if not self._mapAt or now - self._mapAt > MAP_TTL then
        self._mapAt = now
        local mapId = Map:GetDisplayableMapForPlayer()
        if mapId == 0 then mapId = nil end
        self.PlyrMapId = mapId
        self.PlyrCont = Catalog:GetContinent(mapId)
    end

    local x, y
    local mapId, cont = self.PlyrMapId, self.PlyrCont
    if cont and C_Map and C_Map.GetPlayerMapPosition then
        local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapId, "player")
        if ok and pos then
            local px, py = pos:GetXY()
            if px and py and (px ~= 0 or py ~= 0) then
                x, y = Map:GetWorldPos(mapId, px * 100, py * 100)
            end
        end
    end

    if x then
        if x == self.PlyrX and y == self.PlyrY then
            self.PlyrSpeed = 0
            self._speedAt, self._speedX, self._speedY = now, x, y
        elseif self._speedAt then
            local dt = now - self._speedAt
            if dt > .5 then
                self.PlyrSpeed = ((x - self._speedX) ^ 2 + (y - self._speedY) ^ 2) ^ .5
                    * YARDS_PER_WORLDUNIT / dt
                self._speedAt, self._speedX, self._speedY = now, x, y
            end
        else
            self._speedAt, self._speedX, self._speedY = now, x, y
        end
    else
        self.PlyrSpeed = 0
        self._speedAt = nil
        cont = nil
    end

    self.PlyrX, self.PlyrY = x, y
    if not x then return nil end
    return x, y, cont, mapId
end

---------------------------------------------------------------------------------------
-- Resolving a quest to a destination
---------------------------------------------------------------------------------------

local liveCache = {}

local function LiveQuestPos(questID, playerMapId)
    local now = GetTime()
    local hit = liveCache[questID]
    if hit and now - hit.t < LIVE_CACHE_TTL then
        return hit.mapID, hit.x, hit.y
    end

    -- The quest's marker on the map the player is on comes first; the game's
    -- next-waypoint, which points across zones, only when there is none.
    local mapID, x, y
    if playerMapId then
        local list = Api:GetQuestsOnMap(playerMapId)
        if list then
            for _, e in ipairs(list) do
                if e.questID == questID and type(e.x) == "number" and type(e.y) == "number" then
                    mapID, x, y = playerMapId, e.x, e.y
                    break
                end
            end
        end
    end
    if not mapID then mapID, x, y = Api:GetNextWaypoint(questID) end

    if not hit then
        hit = {}
        liveCache[questID] = hit
    end
    hit.t, hit.mapID, hit.x, hit.y = now, mapID, x, y
    return mapID, x, y
end

local function LiveTarget(questID, playerMapId)
    local mapID, lx, ly = LiveQuestPos(questID, playerMapId)
    if not mapID then return nil end
    mapID = Map:CanonicalizeMapID(mapID)
    local cont = Catalog:GetContinent(mapID)
    if not cont then return nil end
    local wx, wy = Map:GetWorldPos(mapID, lx * 100, ly * 100)
    if not wx or (wx == 0 and wy == 0) then return nil end
    return { mId = mapID, cont = cont, x = wx, y = wy, source = "live" }
end

-- Blizzard's marker for a quest this server added can sit on the NPC who
-- gave it rather than on the next step (the Riverglades breadcrumbs). True
-- when the live point is within GIVER_YARDS of one of the quest's pickup
-- points while the database has a turn-in elsewhere: then the turn-in is
-- the better guess.
local GIVER_YARDS = 30

local function endpointPoints(questID, useEnd)
    local list = Catalog:GetEndpoints(questID, useEnd)
    local out = {}
    for i = 1, list and #list or 0 do
        local _, zone, x, y = Catalog:UnpackSE(list[i])
        if zone and (x > 0 or y > 0) then
            local wx, wy = Map:GetWorldPos(zone, x, y)
            if wx then out[#out + 1] = { wx, wy, Catalog:GetContinent(zone) } end
        end
    end
    return out
end

local function nearAny(points, x, y, cont)
    local limit = (GIVER_YARDS / YARDS_PER_WORLDUNIT) ^ 2
    for _, p in ipairs(points) do
        if p[3] == cont and (p[1] - x) ^ 2 + (p[2] - y) ^ 2 < limit then return true end
    end
    return false
end

-- True when a live point sits on one of the quest's pickup or turn-in
-- points: for a quest held by an objective note, a marker there says
-- nothing about where the thing is.
local function NearEndpoint(questID, res)
    return nearAny(endpointPoints(questID, false), res.x, res.y, res.cont)
        or nearAny(endpointPoints(questID, true), res.x, res.y, res.cont)
end

-- The game's marker for a quest on one given map, as a target, or nil.
local function MarkerOnMap(questID, mapId)
    local list = mapId and Api:GetQuestsOnMap(mapId)
    for _, e in ipairs(list or {}) do
        if e.questID == questID and type(e.x) == "number" and type(e.y) == "number" then
            local cont = Catalog:GetContinent(mapId)
            local wx, wy = Map:GetWorldPos(mapId, e.x * 100, e.y * 100)
            if cont and wx then return { mId = mapId, cont = cont, x = wx, y = wy, source = "live" } end
        end
    end
    return nil
end

local function PointsBackAtGiver(questID, res)
    local starts = endpointPoints(questID, false)
    if not nearAny(starts, res.x, res.y, res.cont) then return false end
    for _, e in ipairs(endpointPoints(questID, true)) do
        if not nearAny(starts, e[1], e[2], e[3]) then return true end
    end
    return false
end

-- The entrance to head for, out of a list of instances something is
-- found inside: the nearest on the player's continent, otherwise the
-- first one the map can place. Returns res, squared distance (huge
-- when it is on another continent).
local function EntranceTarget(dungeons, px, py, cont)
    if not dungeons then return nil end
    -- Already inside one of them: the destination is "here", not the
    -- entrance on the outdoor continent the player just left.
    local here = Catalog:CurrentInstance()
    if here then
        for i = 1, #dungeons do
            if dungeons[i] == here then
                local name = Catalog:GetInstanceEntrance(here) or "the dungeon"
                return {
                    mId = Routing.PlyrMapId, cont = cont, x = px, y = py,
                    inside = true, name = name, instance = here, source = "here",
                }, 0
            end
        end
    end
    local res, bestD
    -- Every way in (Uldaman has a back entrance); the nearest wins.
    for i = 1, #dungeons do
        for _, e in ipairs(Catalog:GetInstanceEntrances(dungeons[i])) do
            local name, owner, wx, wy = e[1], e[2], e[3], e[4]
            local ownerCont = Catalog:GetContinent(owner)
            local d = (ownerCont == cont) and ((wx - px) ^ 2 + (wy - py) ^ 2) or huge
            if not bestD or d < bestD then
                bestD = d
                res = res or { entrance = true, source = "db-instance" }
                res.mId, res.cont, res.x, res.y = owner, ownerCont, wx, wy
                res.name, res.instance = name, dungeons[i]
            end
        end
    end
    return res, bestD
end

-- A quest's pickup (useEnd false) or turn-in (useEnd true) point: the
-- nearest of its listed positions on the player's continent, otherwise
-- the first usable one. Second return is the list of instances it
-- happens inside, when it happens inside a dungeon. One inside a cave the
-- player isn't in is its doorway (Catalog:FoldPoint).
local function EndpointTarget(questID, useEnd, px, py, cont)
    local inside = Catalog:GetEndpointDungeons(questID, useEnd)
    local list = Catalog:GetEndpoints(questID, useEnd)
    if not list then return nil, inside end

    local best, bestD, first
    local function consider(wx, wy, zone, zoneCont, name, patrol)
        local c = { mId = zone, cont = zoneCont, x = wx, y = wy, name = name, source = "db-se", patrol = patrol }
        first = first or c
        if zoneCont == cont then
            local d = (wx - px) ^ 2 + (wy - py) ^ 2
            if not bestD or d < bestD then best, bestD = c, d end
        end
    end
    for i = 1, #list do
        local name, zone, x, y, npcId = Catalog:UnpackSE(list[i])
        -- One with no fixed spot (Catalog:WanderPaths): the nearest point
        -- of the line it walks, not the data's spot.
        local wander = Catalog:WanderPaths(npcId)
        if wander then
            for _, path in ipairs(wander) do
                local pathCont = Catalog:GetContinent(path.mapId)
                for k = 1, pathCont and path.n or 0 do
                    local wx, wy = Map:GetWorldPos(path.mapId, path[k * 2 - 1], path[k * 2])
                    if wx then consider(wx, wy, path.mapId, pathCont, name, true) end
                end
            end
        else
            local zoneCont = Catalog:GetContinent(zone)
            if zoneCont and (x > 0 or y > 0) then
                local wx, wy = Map:GetWorldPos(zone, x, y)
                local cave, doorZone
                wx, wy, cave, doorZone = Catalog:FoldPoint(questID, useEnd and "e" or "s", wx, wy, Catalog.InCave, px, py)
                if cave then zone, name = doorZone, name .. " (in " .. cave .. ")" end
                if wx then consider(wx, wy, zone, zoneCont, name) end
            end
        end
    end

    if best or first then return best or first, inside end
    return nil, inside
end

-- Second return: the instances the objective is found inside, if any.
-- Its places inside a cave the player isn't in are the cave's doorways
-- (Catalog:FoldGeo; the user, 2026-12-03: "fold the routing into the
-- cave entrance until the map opens").
local function ObjectiveTarget(questID, objIndex, px, py, cont)
    local geo = Catalog:GetObjectiveGeo(questID, objIndex)
    if not geo then return nil end
    if geo.n == 0 then return nil, geo.dungeons end
    geo = Catalog:FoldGeo(geo, questID, objIndex, Catalog.InCave)
    local x, y, zone, inside, slot = Catalog:ClosestPoint(geo, px, py, cont)
    if not x then return nil, geo.dungeons end
    local cave = geo.caves and slot and geo.caves[slot]
    return {
        mId = zone, cont = Catalog:GetContinent(zone), x = x, y = y,
        name = cave and ((geo.name or "?") .. " (in " .. cave .. ")") or geo.name,
        inside = inside or nil, source = "db", cave = cave,
    }, geo.dungeons
end

-- Where to go for one quest in the log, given where the player is.
-- Returns res, objIndex (0 = the quest as a whole), or nil.
--
-- Ready to turn in: the turn-in point; else, when that is inside a
-- dungeon, the dungeon's entrance; else Blizzard's own POI.
-- In progress: the nearest unfinished objective the database can
-- place; else - when the database says an objective is inside a
-- dungeon - that dungeon's entrance; else Blizzard's POI; else the
-- turn-in point, which is Carbonite's own last resort for a quest it
-- has no objective data for.
--
-- An objective can be found in several dungeons, and a quest's
-- objectives can be spread over several; the entrance chosen is the
-- nearest of all of them, so it changes as the player travels and as
-- objectives are finished.
--
-- What the database knows comes before Blizzard's POI throughout, as
-- in ResolveTrackTarget: there a position inside an instance counts as
-- a catalog hit, beats the live POI, and is then swapped for the
-- entrance.
local function ResolveQuest(q, px, py, cont, playerMapId)
    local questID = q.questID

    if q.ready then
        local res, inside = EndpointTarget(questID, true, px, py, cont)
        if not res then res = EntranceTarget(inside, px, py, cont) end
        res = res or LiveTarget(questID, playerMapId)
        if res then res.turnin = true end
        return res, 0
    end

    local best, bestD, bestIndex
    local entrance, entranceD
    for i, o in ipairs(q.objectives) do
        if not o.finished then
            local res, inside = ObjectiveTarget(questID, i, px, py, cont)
            if not res and inside then
                local e, d = EntranceTarget(inside, px, py, cont)
                if e and (not entranceD or d < entranceD) then entrance, entranceD = e, d end
            end
            if res then
                local d
                if res.inside then
                    d = 0
                elseif res.cont == cont then
                    d = (res.x - px) ^ 2 + (res.y - py) ^ 2
                else
                    d = huge
                end
                if not bestD or d < bestD then best, bestD, bestIndex = res, d, i end
            end
        end
    end
    if best then return best, bestIndex end

    if entrance then return entrance, 0 end

    -- An unfinished objective the player has to bring (crafted, bought, or
    -- looted somewhere no data places: Catalog:ObjectiveNote "hold") means
    -- there's nothing at the quest giver yet: no destination, rather than
    -- "go back to the giver", where Blizzard's POI points too. Unless the
    -- game's marker is somewhere else: then it marks the thing. A note can
    -- name the zone to look for that marker in (`map`), and holds a quest
    -- whose log lists no objectives (its only line is its description).
    local hold
    for _, o in ipairs(q.objectives) do
        if not o.finished then
            local note = Catalog:ObjectiveNote(questID, o.text)
            if note and note.hold then hold = note break end
        end
    end
    if not hold and #q.objectives == 0 then hold = Catalog:QuestHoldNote(questID) end
    if hold then
        local live = LiveTarget(questID, playerMapId)
        if (not live or NearEndpoint(questID, live)) and hold.map then
            live = MarkerOnMap(questID, hold.map)
        end
        if live and not NearEndpoint(questID, live) then
            -- A quest found all over a zone (Catalog:IsZoneWide): the marker
            -- is just the nearest bit of it. Recalc auto-routes to it only
            -- when nothing else has a destination.
            if Catalog:IsZoneWide(questID, q.objectives) then live.zone = true end
            return live, 0
        end
        return nil
    end

    local res = LiveTarget(questID, playerMapId)
    if res and not PointsBackAtGiver(questID, res) then return res, 0 end

    local inside
    res, inside = EndpointTarget(questID, true, px, py, cont)
    if not res then res = EntranceTarget(inside, px, py, cont) end
    return res, 0
end

-- The two caption lines for a quest destination: the quest's title,
-- and what to do there.
local function Describe(q, res, objIndex)
    local detail
    if res.entrance and res.turnin then
        detail = "Turn in inside " .. tostring(res.name)
    elseif res.entrance then
        detail = "Dungeon entrance: " .. tostring(res.name)
    elseif objIndex > 0 then
        local o = q.objectives[objIndex]
        detail = (o and o.text ~= "" and o.text) or res.name
    elseif q.ready then
        detail = (res.name and res.name ~= "?") and ("Turn in: " .. res.name) or "Turn in"
        if res.patrol then detail = detail .. " - follow the blue line, it's the road walked" end
    else
        for _, o in ipairs(q.objectives) do
            if not o.finished and o.text ~= "" then
                detail = o.text
                break
            end
        end
    end
    return q.title, detail
end

---------------------------------------------------------------------------------------
-- Choosing the destination
---------------------------------------------------------------------------------------

local function targetKey(t)
    if not t then return "" end
    return table.concat({
        t.kind, tostring(t.questID), tostring(t.objIndex), tostring(t.source),
        tostring(t.name), tostring(t.detail), tostring(t.entrance), tostring(t.mId),
    }, "|")
end

function Routing:SetTarget(target)
    local oldKey = targetKey(self.Target)
    self.Target = target
    if targetKey(target) ~= oldKey then
        EventBus:Fire("QUEST_ROUTE_CHANGED", target)
    end
end

local function questTarget(q, entry, auto)
    local res = entry.res
    local name, detail = Describe(q, res, entry.objIndex)
    return {
        kind = "quest", questID = q.questID, objIndex = entry.objIndex,
        x = res.x, y = res.y, mId = res.mId, cont = res.cont,
        name = name, detail = detail,
        inside = res.inside, entrance = res.entrance, turnin = res.turnin,
        source = res.source, auto = auto or nil,
        -- Who / what is there, for the arrow's click-to-target
        -- (the turn-in NPC, the mob or object of an objective).
        npc = (res.source == "db-se" or res.source == "db") and not res.entrance
            and res.name ~= "?" and res.name or nil,
    }
end

-- Re-resolves every tracked quest and picks the destination:
-- a point the player set by hand, else the quest they pinned, else
-- (with auto-track on) whichever tracked quest is closest.
function Routing:Recalc()
    local State = Q.State
    local px, py, cont, mapId = self:GetPlayerPos()
    local info = {}
    local closest, closestD
    local closestZone, closestZoneD     -- zone-wide quests: the fallback
    local now = GetTime()
    local recent = self.Progress or {}

    if px and State then
        for _, q in ipairs(State:GetWatchedQuests()) do
            local res, objIndex = ResolveQuest(q, px, py, cont, mapId)
            local entry = { res = res, objIndex = objIndex or 0 }
            if res then
                if res.cont == cont then
                    local d = res.inside and 0 or ((res.x - px) ^ 2 + (res.y - py) ^ 2) ^ .5
                    entry.dist = d
                    entry.yards = d * YARDS_PER_WORLDUNIT
                    -- What's compared: nearer while you're working on it.
                    local t = recent[q.questID]
                    entry.eff = (t and now - t < WORKING_SECONDS) and d * WORKING_FACTOR or d
                    if res.zone then
                        -- No real distance to a whole zone: none shown.
                        entry.zone, entry.yards = true, nil
                        if not closestZoneD or entry.eff < closestZoneD then closestZone, closestZoneD = q, entry.eff end
                    elseif not closestD or entry.eff < closestD then
                        closest, closestD = q, entry.eff
                    end
                else
                    entry.far = true
                end
            end
            info[q.questID] = entry
        end
    end
    self.QuestInfo = info

    -- The tracker's Dungeon mode (DungeonFocus.lua): quests to pick up for the
    -- focused dungeon are destinations too, nearest first with the rest.
    -- Routing.PickupInfo[questID] is their distance column.
    local pickupInfo, closestPickup = {}, nil
    local Focus = Q.DungeonFocus
    local focusOn = px and Focus and Focus:IsActive()
    if focusOn then
        for step in pairs(Focus:PickupSet() or {}) do
            local res = self.PickupRes(step, px, py, cont)
            if res then
                local entry = { res = res, objIndex = 0, pickup = true }
                if res.cont == cont then
                    local d = res.inside and 0 or ((res.x - px) ^ 2 + (res.y - py) ^ 2) ^ .5
                    entry.dist, entry.yards = d, d * YARDS_PER_WORLDUNIT
                    if not closestD or d < closestD then closest, closestD, closestPickup = nil, d, step end
                else
                    entry.far = true
                end
                pickupInfo[step] = entry
            end
        end
    end
    self.PickupInfo = pickupInfo
    -- Only zone-wide quests have somewhere to go: auto-routing takes one.
    if not closestD and closestZone then closest, closestD = closestZone, closestZoneD end

    local target

    local point = self.ManualPoint
    if point then
        if px and point.cont == cont then
            local yards = ((point.x - px) ^ 2 + (point.y - py) ^ 2) ^ .5 * YARDS_PER_WORLDUNIT
            if yards < POINT_ARRIVAL_YARDS then
                self.ManualPoint = nil
                point = nil
                if UIErrorsFrame then
                    UIErrorsFrame:AddMessage("Arrived", 1, 1, 1, 1)
                end
            end
        end
        if point then
            target = {
                kind = "point", x = point.x, y = point.y, mId = point.mId, cont = point.cont,
                name = point.name, detail = point.detail, source = "manual",
            }
        end
    end

    if not target and px and State then
        local questID = self.ManualQuestID
        if questID and not State:IsInLog(questID) then
            -- Turned in or abandoned: the pin goes with it.
            self.ManualQuestID = nil
            questID = nil
        end

        local auto = false
        -- Dungeon mode's Fastest order (DungeonRoute.lua): the arrow takes the
        -- first stop it can point at, unless you pinned something yourself.
        -- A quest to pick up with no known place is passed over, and so are
        -- its later steps (not in the log yet); the tracker still lists them.
        local Route = Q.DungeonRoute
        local route = not questID and focusOn and Route and Route:IsOn() and Route:Get()
        for _, stop in ipairs(route and route.stops or {}) do
            local id = stop.questID
            if State:IsInLog(id) then
                local entry, q = info[id], State:GetQuest(id)
                if (entry and entry.res) or (not entry and q and ResolveQuest(q, px, py, cont, mapId)) then
                    questID, auto = id, true
                    break
                end
            elseif stop.kind == "pickup" then
                local res = self.PickupRes(id, px, py, cont)
                target = res and self:PickupTarget(id, { res = res })
                if target then
                    target.route = true
                    break
                end
            end
        end
        if not questID and not target and closest and Q.Core:Opt("AutoTrack") then
            questID = closest.questID
            auto = true
            local cur = self.Target
            if cur and cur.kind == "quest" and cur.auto and cur.questID ~= questID then
                local curEntry = info[cur.questID]
                if curEntry and curEntry.eff and not curEntry.zone and closestD > curEntry.eff * AUTO_SWITCH_FACTOR then
                    questID = cur.questID
                end
            end
        end

        if not questID and not target and closestPickup and Q.Core:Opt("AutoTrack") then
            target = self:PickupTarget(closestPickup, pickupInfo[closestPickup])
        end

        if questID then
            local q = State:GetQuest(questID)
            local entry = info[questID]
            if q and not entry then
                -- A pinned quest that isn't on the tracker.
                local res, objIndex = ResolveQuest(q, px, py, cont, mapId)
                entry = { res = res, objIndex = objIndex or 0 }
            end
            if q and entry and entry.res then
                target = questTarget(q, entry, auto)
            end
        end
    end

    -- Dungeon mode with nothing else to do: the way in.
    if not target and focusOn and Q.Core:Opt("AutoTrack") then
        local e = Focus:Entry()
        local phase = Focus:Phase()
        if e and e.key and (phase == "ready" or phase == "gather") then
            local res = EntranceTarget({ e.key }, px, py, cont)
            if res and not res.inside then
                target = {
                    kind = "entrance", x = res.x, y = res.y, mId = res.mId, cont = res.cont,
                    name = e.name, detail = "Dungeon entrance", entrance = true, source = res.source, auto = true,
                }
            end
        end
    end

    self:SetTarget(target)
end

-- Where to pick a quest up, for Dungeon mode: our data's giver, else
-- Dungeon Questie's pin for it (DungeonIndex:PickupPin), else the entrance
-- when it's picked up inside. res, inside.
local function PickupRes(questID, px, py, cont)
    local res, inside = EndpointTarget(questID, false, px, py, cont)
    if not res and Q.DungeonIndex then
        local m, x, y, giver = Q.DungeonIndex:PickupPin(questID)
        local wx, wy = m and Map:GetWorldPos(m, x, y)
        if wx then
            res = { mId = m, cont = Catalog:GetContinent(m), x = wx, y = wy, name = giver ~= "" and giver or "?", source = "dgf" }
        end
    end
    if not res and inside then res = EntranceTarget(inside, px, py, cont) end
    return res, inside
end
Routing.PickupRes = PickupRes
-- For the Fastest order (DungeonRoute.lua).
Routing.EndpointRes = EndpointTarget
Routing.ObjectiveRes = ObjectiveTarget
Routing.EntranceRes = EntranceTarget

-- What to do at a pickup destination, for its caption.
local function pickupDetail(res)
    if res.entrance then return "Pick up inside " .. tostring(res.name) end
    local detail = (res.name and res.name ~= "?") and ("Pick up: " .. res.name) or "Pick up"
    if res.patrol then detail = detail .. " - follow the blue line, it's the road walked" end
    return detail
end

-- A quest to pick up (Dungeon mode) as a destination.
function Routing:PickupTarget(questID, entry)
    local res = entry and entry.res
    if not res then return nil end
    return {
        kind = "pickup", questID = questID, objIndex = 0,
        x = res.x, y = res.y, mId = res.mId, cont = res.cont,
        name = Catalog:GetName(questID) or "Quest", detail = pickupDetail(res),
        inside = res.inside, entrance = res.entrance, source = res.source, auto = true,
        npc = (res.source == "db-se") and res.name ~= "?" and res.name or nil,
    }
end

-- Where to go to pick a quest up (or a dungeon's entrance), as a manual
-- point for Routing:SetManualPoint - the tracker's and journal's clicks.
function Routing:PickupPoint(questID)
    local px, py, cont = self:GetPlayerPos()
    local res = PickupRes(questID, px or 0, py or 0, cont)
    if not res or res.inside then return nil end
    return { x = res.x, y = res.y, mId = res.mId, name = Catalog:GetName(questID) or "Quest",
        detail = pickupDetail(res) }
end

function Routing:EntrancePoint(key, label)
    local px, py, cont = self:GetPlayerPos()
    local res = EntranceTarget({ key }, px or 0, py or 0, cont)
    if not res or res.inside then return nil end
    return { x = res.x, y = res.y, mId = res.mId, name = label or res.name, detail = "Dungeon entrance" }
end

-- Between full passes, keep just the active quest destination fresh:
-- the nearest point of an objective area moves as the player does.
function Routing:RefreshActive()
    local t = self.Target
    if not t or t.kind ~= "quest" then return end
    local q = Q.State and Q.State:GetQuest(t.questID)
    local px, py, cont, mapId = self:GetPlayerPos()
    if not q or not px then
        self:Recalc()
        return
    end
    local res, objIndex = ResolveQuest(q, px, py, cont, mapId)
    if not res or (objIndex or 0) ~= t.objIndex or res.source ~= t.source or res.mId ~= t.mId then
        self:Recalc()
        return
    end
    t.x, t.y, t.cont, t.inside = res.x, res.y, res.cont, res.inside
end

---------------------------------------------------------------------------------------
-- Manual control
---------------------------------------------------------------------------------------

-- One of this quest's objectives just moved (QuestNotify.lua); see
-- WORKING_FACTOR.
function Routing:NoteProgress(questID)
    self.Progress = self.Progress or {}
    self.Progress[questID] = GetTime()
    self:RequestRecalc()
end

function Routing:RequestRecalc()
    self._tick = FULL_EVERY
    self._elapsed = TICK
end

function Routing:SetManualQuest(questID)
    self.ManualPoint = nil
    self.ManualQuestID = questID
    self:Recalc()
end

function Routing:ClearManual()
    self.ManualPoint = nil
    self.ManualQuestID = nil
    self:Recalc()
end

function Routing:IsManualQuest(questID)
    return self.ManualQuestID == questID and not self.ManualPoint
end

-- Click behaviour for a quest (tracker row, map pin): pin it; clicking
-- the pinned quest again unpins it and hands the arrow back to
-- auto-track (or to nothing, with auto-track off).
function Routing:ToggleManualQuest(questID)
    if self:IsManualQuest(questID) then
        self:ClearManual()
    else
        self:SetManualQuest(questID)
    end
end

-- point: { x, y (world), mId, name, detail }
function Routing:SetManualPoint(point)
    self.ManualPoint = {
        x = point.x, y = point.y, mId = point.mId,
        cont = Catalog:GetContinent(point.mId),
        name = point.name, detail = point.detail,
    }
    self:Recalc()
end

function Routing:ToggleManualPoint(point)
    local cur = self.ManualPoint
    if cur and cur.x == point.x and cur.y == point.y then
        self.ManualPoint = nil
        self:Recalc()
    else
        self:SetManualPoint(point)
    end
end

---------------------------------------------------------------------------------------
-- Driving it
---------------------------------------------------------------------------------------

-- Nothing reads routing state with the tracker and arrow both off and
-- the map window closed, so nothing needs computing either.
local function hasConsumers()
    if Q.Core:Opt("TrackerShown") or Q.Core:Opt("ArrowShown") then return true end
    local frm = Map.Frm
    return frm ~= nil and frm:IsVisible()
end

function Routing:Start()
    if self.Frame then return end
    local frame = CreateFrame("Frame")
    self.Frame = frame
    self._elapsed, self._tick = 0, FULL_EVERY

    frame:SetScript("OnUpdate", function(_, elapsed)
        self._elapsed = self._elapsed + elapsed
        if self._elapsed < TICK then return end
        self._elapsed = 0
        if not hasConsumers() then
            if self.Target then self:SetTarget(nil) end
            return
        end
        self._tick = self._tick + 1
        if self._tick >= FULL_EVERY then
            self._tick = 0
            self:Recalc()
        else
            self:RefreshActive()
        end
    end)

    local function soon() self:RequestRecalc() end
    EventBus:Subscribe("QUEST_STATE_CHANGED", soon)
    EventBus:Subscribe("QUEST_CATALOG_READY", soon)
    EventBus:Subscribe("QUEST_OPTION_CHANGED", soon)
end
