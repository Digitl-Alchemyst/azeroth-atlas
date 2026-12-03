-- Azeroth Atlas | Quest / QuestOverlay
-- What the map shows under the quest pins:
--
--   areas    where a tracked quest's unfinished objectives are found,
--            shaded in that quest's colour. Drawn at the data's own
--            resolution: Carbonite.Quests stores spawn areas as strips half
--            a percent of the zone tall (its "35" rows); neighbouring strips
--            are joined, and lone spawn points ("32" rows) get a small
--            round patch.
--   steps    a quest whose objectives are in separate places gets a
--            numbered badge per objective and a dotted line in its colour
--            from one objective's area to the next. One objective found in
--            several places is not a step and gets neither, except the
--            quests QuestData.StepQuests names ("1a", "1b"). See AddSteps.
--   drops    the same shading, in orange, where an item that starts a
--            quest drops (QuestPins.lua's "dropped item" pins).
--   patrols  a bright line along the path a wandering giver or turn-in NPC
--            walks (Quest/Data/QuestDBRules.lua's Patrols).
--   routes   an escort's way (or a wandering target's walk), drawn as that
--            quest's objective: a solid neon line, red-orange for an
--            escort, cyan for a walk; straight from start to destination
--            where the path isn't known; a patch where an escort ends
--            (Catalog:GetRoute); numbered spots where mobs jump the escort.
--
-- Where areas overlap, the smaller is drawn over the larger. Everything
-- here is one frame level under the map's icons, so no area covers a pin.
-- Hovering an area lists every quest whose area is under the cursor,
-- smallest first.
--
-- Ours, not a port. The engine calls Draw every tick (MinimapEngine's
-- Update); shapes are rebuilt only when quest state, the zone shown or an
-- option changes, and re-placed only when the map panned or zoomed.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest
local Catalog = Q.Catalog

local Overlay = {}
Q.Overlay = Overlay

local MAX_RECTS = 6000      -- area strips considered at once (only those in view get a texture)
local MAX_SEGMENTS = 600    -- patrol line pieces drawn at once
local AREA_ALPHA = 0.26
local FOCUS_ALPHA = 0.5     -- areas of the quest hovered in the quest list
local DIM_ALPHA = 0.06      -- every other area meanwhile
local DROP_COLOR = { 1, 0.6, 0.2 }
local PATROL_COLOR = { 0.2, 1, 1 }
-- Escorts in neon red-orange, apart from wandering NPCs' paths.
local ESCORT_COLOR = { 1, 0.3, 0.08 }
local REBUILD_EVERY = 2     -- seconds; pickup pins can change without an event
local HOVER_EVERY = 0.05
local LINE_HOVER_PX = 8     -- a route line answers the cursor this close (screen pixels; its glow is 6 wide)

-- In percent of the zone's width.
local POINT_RADIUS = 0.9    -- patch around a lone spawn point
local DROP_RADIUS = 1.2     -- patch around an item drop position
local CLUSTER_GAP = 2.5     -- strips closer than this belong to one area

local DASH, DASH_GAP = 7, 5 -- dotted step line, screen pixels

-- Draw slots, bottom to top: biggest area lowest.
local LAYERS = { "BACKGROUND", "BORDER", "ARTWORK" }
local SLOTS = #LAYERS * 16

local floor, min, max, sqrt = math.floor, math.min, math.max, math.sqrt
local GEO_STRIDE = 6        -- QuestCatalog.lua's geo layout: zone, isPoint, x1, y1, x2, y2

local function isFilterOn(key)
    local filters = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.MapFilters
    return not filters or filters[key] ~= false
end

---------------------------------------------------------------------------------------
-- Building shapes (world coordinates)
--
-- A shape is one area: { rects = {x1, y1, x2, y2, ...}, n = rect count,
-- bx1, by1, bx2, by2 = bounds, size = covered area, ax, ay = a point
-- inside it for the badge }.
---------------------------------------------------------------------------------------

-- World units per percent of a zone's width.
local unitCache = {}
local function zoneUnit(zone)
    local u = unitCache[zone]
    if u == nil then
        local Map = AzerothAtlas.Map
        local x1 = Map:GetWorldPos(zone, 0, 0)
        local x2 = Map:GetWorldPos(zone, 100, 0)
        u = (x1 and x2 and x2 > x1) and (x2 - x1) / 100 or false
        unitCache[zone] = u
    end
    return u or nil
end

-- A round-ish patch of radius r: three strips.
local function addDisc(list, cx, cy, r)
    local n = #list
    list[n + 1], list[n + 2], list[n + 3], list[n + 4] = cx - r, cy - r * 0.4, cx + r, cy + r * 0.4
    list[n + 5], list[n + 6], list[n + 7], list[n + 8] = cx - r * 0.7, cy - r * 0.75, cx + r * 0.7, cy - r * 0.4
    list[n + 9], list[n + 10], list[n + 11], list[n + 12] = cx - r * 0.7, cy + r * 0.4, cx + r * 0.7, cy + r * 0.75
end

-- Strips are drawn see-through, so where two overlap the colour doubles
-- up. This turns a list of strips into the same ground covered by strips
-- that don't overlap: cut at every strip's top and bottom edge, and in
-- each band between two cuts, join the strips' x ranges.
local function unionRects(flat)
    if #flat < 8 then return flat end
    local ys = {}
    for i = 1, #flat, 4 do
        ys[#ys + 1] = flat[i + 1]
        ys[#ys + 1] = flat[i + 3]
    end
    table.sort(ys)
    local out, eps = {}, 1e-9
    local prev
    for _, y in ipairs(ys) do
        if prev and y - prev > eps then
            local mid = (prev + y) * 0.5
            local spans = {}
            for i = 1, #flat, 4 do
                if flat[i + 1] <= mid and flat[i + 3] >= mid then
                    spans[#spans + 1] = { flat[i], flat[i + 2] }
                end
            end
            table.sort(spans, function(a, b) return a[1] < b[1] end)
            local x1, x2
            for _, s in ipairs(spans) do
                if x2 and s[1] <= x2 + eps then
                    if s[2] > x2 then x2 = s[2] end
                else
                    if x1 then
                        local n = #out
                        out[n + 1], out[n + 2], out[n + 3], out[n + 4] = x1, prev, x2, y
                    end
                    x1, x2 = s[1], s[2]
                end
            end
            if x1 then
                local n = #out
                out[n + 1], out[n + 2], out[n + 3], out[n + 4] = x1, prev, x2, y
            end
        end
        if not prev or y - prev > eps then prev = y end
    end
    return out
end

-- Joins strips stacked exactly on top of each other with the same
-- width into one taller strip: same picture, far fewer textures.
local function mergeColumns(flat)
    local list = {}
    for i = 1, #flat, 4 do
        list[#list + 1] = { flat[i], flat[i + 1], flat[i + 2], flat[i + 3] }
    end
    table.sort(list, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        if a[3] ~= b[3] then return a[3] < b[3] end
        return a[2] < b[2]
    end)
    local out, cur = {}, nil
    local eps = 1e-6
    for _, r in ipairs(list) do
        if cur and math.abs(cur[1] - r[1]) < eps and math.abs(cur[3] - r[3]) < eps and r[2] <= cur[4] + eps then
            if r[4] > cur[4] then cur[4] = r[4] end
        else
            cur = { r[1], r[2], r[3], r[4] }
            out[#out + 1] = cur
        end
    end
    return out
end

-- Strips -> separate areas (strips within `gap` of each other share one).
local function cluster(list, gap)
    local n = #list
    local parent = {}
    for i = 1, n do parent[i] = i end
    local function find(i)
        while parent[i] ~= i do
            parent[i] = parent[parent[i]]
            i = parent[i]
        end
        return i
    end
    for i = 1, n do
        local a = list[i]
        for j = i + 1, n do
            local b = list[j]
            if a[1] <= b[3] + gap and b[1] <= a[3] + gap and a[2] <= b[4] + gap and b[2] <= a[4] + gap then
                local ri, rj = find(i), find(j)
                if ri ~= rj then parent[ri] = rj end
            end
        end
    end

    local shapes, byRoot = {}, {}
    for i = 1, n do
        local root = find(i)
        local shape = byRoot[root]
        if not shape then
            shape = { rects = {}, n = 0, size = 0, bx1 = math.huge, by1 = math.huge, bx2 = -math.huge, by2 = -math.huge }
            byRoot[root] = shape
            shapes[#shapes + 1] = shape
        end
        local r = list[i]
        local k = shape.n * 4
        shape.rects[k + 1], shape.rects[k + 2], shape.rects[k + 3], shape.rects[k + 4] = r[1], r[2], r[3], r[4]
        shape.n = shape.n + 1
        shape.size = shape.size + (r[3] - r[1]) * (r[4] - r[2])
        shape.bx1, shape.by1 = min(shape.bx1, r[1]), min(shape.by1, r[2])
        shape.bx2, shape.by2 = max(shape.bx2, r[3]), max(shape.by2, r[4])
    end

    -- Badge point: the middle of the strip nearest the area's centre of
    -- mass, so it always lands on the area itself.
    for _, shape in ipairs(shapes) do
        local sx, sy, w = 0, 0, 0
        local rects = shape.rects
        for i = 0, shape.n - 1 do
            local k = i * 4
            local a = (rects[k + 3] - rects[k + 1]) * (rects[k + 4] - rects[k + 2])
            sx = sx + (rects[k + 1] + rects[k + 3]) * 0.5 * a
            sy = sy + (rects[k + 2] + rects[k + 4]) * 0.5 * a
            w = w + a
        end
        local mx, my = sx / max(w, 1e-9), sy / max(w, 1e-9)
        local best
        for i = 0, shape.n - 1 do
            local k = i * 4
            local px = min(max(mx, rects[k + 1]), rects[k + 3])
            local py = min(max(my, rects[k + 2]), rects[k + 4])
            local d = (px - mx) ^ 2 + (py - my) ^ 2
            if not best or d < best then best, shape.ax, shape.ay = d, px, py end
        end
    end
    table.sort(shapes, function(a, b) return a.size > b.size end)
    return shapes
end

-- The areas of one objective on one continent, cached on its geo table.
local function objectiveShapes(geo, cont)
    geo.shapes = geo.shapes or {}
    local shapes = geo.shapes[cont]
    if shapes then return shapes end

    -- The places whose label is `want` (all of them when nil), as
    -- clustered areas.
    local function build(want)
        local flat, unit = {}, nil
        for i = 0, geo.n - 1 do
            local b = i * GEO_STRIDE
            local zone = geo[b + 1]
            -- A closed cave's doorway (Catalog:FoldGeo) is a pin, not an area.
            if Catalog:GetContinent(zone) == cont and (want == nil or (geo.labels[i] or "") == want)
                and not (geo.caves and geo.caves[i]) then
                local u = zoneUnit(zone)
                unit = unit or u
                if geo[b + 2] == 1 then
                    if u then addDisc(flat, geo[b + 3], geo[b + 4], POINT_RADIUS * u) end
                else
                    local n = #flat
                    flat[n + 1], flat[n + 2], flat[n + 3], flat[n + 4] = geo[b + 3], geo[b + 4], geo[b + 5], geo[b + 6]
                end
            end
        end
        return (#flat > 0 and unit) and cluster(mergeColumns(unionRects(flat)), CLUSTER_GAP * unit) or {}
    end

    if not geo.labels then
        shapes = build(nil)
    else
        -- Places with their own label (a hand-placed step's `label`,
        -- QuestCatalog) are areas of their own, named by it, in the
        -- steps' order ("1a" first) instead of by size, and never
        -- merged with a neighbouring step, however close.
        shapes = {}
        local order, firstOf = {}, {}
        for i = 0, geo.n - 1 do
            local key = geo.labels[i] or ""
            if not firstOf[key] then
                firstOf[key] = i
                order[#order + 1] = key
            end
        end
        for _, key in ipairs(order) do
            for _, shape in ipairs(build(key)) do
                shape.label = key ~= "" and key or nil
                shape.first = firstOf[key]
                shapes[#shapes + 1] = shape
            end
        end
    end
    geo.shapes[cont] = shapes
    return shapes
end

-- For the tests (Tools/tests/quests.lua).
Overlay.ObjectiveShapes = objectiveShapes

-- The areas an item drops in (zone-percent positions), cached on the list.
-- A spot inside a cave we built a map for (Map/Data/CaveMapsBuilt.lua) is
-- shaded on the cave's own footprint within the same radius, not as a
-- round patch over the rock round it (user, 2026-12-03, the Blood Red Key
-- in Shadow Hold: "refine its shade area to closer match the cave").
local function dropShapes(area)
    if area.shapes then return area.shapes end
    local Map = AzerothAtlas.Map
    local unit = zoneUnit(area.mapId)
    local flat = {}
    if unit then
        local caves, inCave = {}, {}
        for i = 0, area.n - 1 do
            local wx, wy = Map:GetWorldPos(area.mapId, area[i * 2 + 1], area[i * 2 + 2])
            local cave = wx and Map.BuiltCaveAt and Map:BuiltCaveAt(area.mapId, wx, wy)
            if cave then
                local pts = inCave[cave]
                if not pts then
                    pts = {}
                    inCave[cave] = pts
                    caves[#caves + 1] = cave
                end
                pts[#pts + 1], pts[#pts + 2] = wx, wy
            elseif wx then
                addDisc(flat, wx, wy, DROP_RADIUS * unit)
            end
        end
        for _, cave in ipairs(caves) do
            Map:CaveFootprintStrips(flat, cave, inCave[cave], DROP_RADIUS * unit)
        end
    end
    area.shapes = (#flat > 0) and cluster(mergeColumns(unionRects(flat)), CLUSTER_GAP * unit) or {}
    return area.shapes
end
Overlay.DropShapes = dropShapes

-- A patrol path as world coordinates { wx, wy, wx, wy, ... }, cached.
local function pathWorld(path)
    if path.world then return path.world end
    local Map = AzerothAtlas.Map
    local world = {}
    for i = 0, path.n - 1 do
        local wx, wy = Map:GetWorldPos(path.mapId, path[i * 2 + 1], path[i * 2 + 2])
        if wx then
            world[#world + 1] = wx
            world[#world + 1] = wy
        end
    end
    path.world = world
    return world
end

-- A point's disc patch (a pin's size), as shapes.
local function worldPointShapes(mapId, wx, wy)
    local unit = zoneUnit(mapId)
    local flat = {}
    if unit and wx then addDisc(flat, wx, wy, POINT_RADIUS * unit) end
    return (#flat > 0) and cluster(mergeColumns(flat), CLUSTER_GAP * unit) or {}
end

local function pointShapes(mapId, x, y)
    local unit = zoneUnit(mapId)
    local wx, wy = AzerothAtlas.Map:GetWorldPos(mapId, x, y)
    local flat = {}
    if unit and wx then addDisc(flat, wx, wy, POINT_RADIUS * unit) end
    return (#flat > 0) and cluster(mergeColumns(flat), CLUSTER_GAP * unit) or {}
end

-- The patch where an escort ends (the last point of a route path).
local function routeEndShapes(path)
    if not path.endShapes then
        path.endShapes = pointShapes(path.mapId, path[path.n * 2 - 1], path[path.n * 2])
    end
    return path.endShapes
end

---------------------------------------------------------------------------------------
-- Steps: badges and dotted lines
--
-- The dotted line is only for doing something in one place, then
-- something else in another. One objective in several places (mobs that
-- spawn, a drop found, in a few spots) is one thing to do: no line, no
-- badge. Different objectives in different places are steps: each
-- objective's areas get its number, and a dotted line joins one objective
-- to the next where they lie apart (the nearest two of their areas; none
-- where they touch or overlap). QuestData.StepQuests (hand fix map_steps)
-- marks the few quests whose one objective is two places in turn (Kodo
-- Roundup: tame a kodo here, lead it there): "1a" -> "1b".
---------------------------------------------------------------------------------------

local StepQuests = (AzerothAtlas.QuestData or {}).StepQuests or {}
-- Quests whose objectives are exact spots: pins, no shaded areas (hand fix
-- no_shading; Dousing the Flames of Protection, 2026-12-03).
local UnshadedQuests = (AzerothAtlas.QuestData or {}).UnshadedQuests or {}

-- A lettered step done inside a dungeon (Rot and Regret's vial, in
-- Maraudon) is shaded at the dungeon's entrance, so the dotted line has
-- somewhere to start. Per instance key; nil off `cont`.
local entranceShapeCache = {}
local function entranceShapes(key, cont)
    local c = entranceShapeCache[key]
    if c == nil then
        local _, owner, wx, wy = Catalog:GetInstanceEntrance(key)
        c = wx and { cont = Catalog:GetContinent(owner), shapes = worldPointShapes(owner, wx, wy) } or false
        entranceShapeCache[key] = c
    end
    return c and c.cont == cont and c.shapes or nil
end

-- Gap between two shapes' bounding boxes (0 when they touch or overlap).
local function boundsGap(s1, s2)
    local dx = max(0, max(s1.bx1, s2.bx1) - min(s1.bx2, s2.bx2))
    local dy = max(0, max(s1.by1, s2.by1) - min(s1.by2, s2.by2))
    return sqrt(dx * dx + dy * dy)
end

-- The closest pair of areas between two lists, and their distance.
local function closestPair(list1, list2)
    local bestA, bestB, bestD
    for _, a in ipairs(list1) do
        for _, o in ipairs(list2) do
            local d = (a.shape.ax - o.shape.ax) ^ 2 + (a.shape.ay - o.shape.ay) ^ 2
            if not bestD or d < bestD then bestA, bestB, bestD = a, o, d end
        end
    end
    return bestA, bestB
end

-- mine: the quest's areas (objIndex, part set). Fills in badges and adds
-- the dotted lines to links.
function Overlay:AddSteps(questID, mine, links, r, g, b)
    -- Lettered steps (StepQuests "letters"): "a", "b", ... by objective,
    -- even once only one is left.
    local letters = StepQuests[questID] == "letters"
    if letters then
        for _, a in ipairs(mine) do a.badge = string.char(96 + min(a.objIndex, 26)) end
    end
    if #mine < 2 then return end
    local byObj, order = {}, {}
    for _, a in ipairs(mine) do
        local list = byObj[a.objIndex]
        if not list then
            list = {}
            byObj[a.objIndex] = list
            order[#order + 1] = a.objIndex
        end
        list[#list + 1] = a
    end
    table.sort(order)
    local function link(a, o)
        links[#links + 1] = { o.shape.ax, o.shape.ay, a.shape.ax, a.shape.ay, r, g, b, questID }
    end

    if #order >= 2 then
        if not letters then
            for _, a in ipairs(mine) do a.badge = tostring(a.objIndex) end
        end
        for k = 2, #order do
            local a, o = closestPair(byObj[order[k]], byObj[order[k - 1]])
            if a and boundsGap(a.shape, o.shape) > 0 then link(a, o) end
        end
    end
    if StepQuests[questID] == true then
        for _, idx in ipairs(order) do
            local list = byObj[idx]
            if #list > 1 then
                for _, a in ipairs(list) do
                    a.badge = tostring(idx) .. (a.part and string.char(96 + min(a.part, 26)) or "")
                end
                if list[1].label then
                    -- Labelled steps (hand-placed, in order):
                    -- a chain, each step to the next.
                    for k = 2, #list do link(list[k], list[k - 1]) end
                else
                    -- Join each part to the nearest part already joined.
                    local joined = { list[1] }
                    for k = 2, #list do
                        local a = list[k]
                        local _, best = closestPair({ a }, joined)
                        link(a, best)
                        joined[#joined + 1] = a
                    end
                end
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- What to show
---------------------------------------------------------------------------------------

-- self.Areas: { {shape=, r=, g=, b=, questID=, objIndex=, badge=, drop=, slot=}, ... }
-- self.Links: { {x1, y1, x2, y2, r, g, b}, ... }   dotted step lines
-- self.Lines: { {x1, y1, x2, y2 [, r, g, b, questID, route]}, ... }   patrol
--             paths, and quests' routes (questID: faded when another is
--             focused; route: the tooltip when the line is hovered)
function Overlay:Rebuild(engine)
    local areas, links, lines = {}, {}, {}
    self.Areas, self.Links, self.Lines = areas, links, lines
    self.Version = (self.Version or 0) + 1

    local State, Core, Pins, Rules = Q.State, Q.Core, Q.Pins, Q.Rules
    local mapId, cont = engine.MapId, engine.Cont
    if not State or not State.Scanned or not mapId or not cont or not Catalog.Ready then return end

    local budget = MAX_RECTS
    local showAreas = Core:Opt("ShowQuestAreas")
    -- The quest hovered in the quest list (Pins:SetFocus) is shaded whatever
    -- the options and tracking say.
    local focus = Pins and Pins.FocusQuest
    self.FocusBuilt = focus
    local areasOn = showAreas and isFilterOn("QuestObjective")
    if areasOn or focus then
        -- The quest the arrow is on first, so it is never the one cut
        -- off by MAX_RECTS.
        local target = Q.Routing and Q.Routing.Target
        local activeQuest = target and target.kind == "quest" and target.questID or nil
        local quests = areasOn and State:GetWatchedQuests() or {}
        if focus then
            local have = false
            for _, q in ipairs(quests) do
                if q.questID == focus then have = true break end
            end
            local fq = not have and State:GetQuest(focus)
            if fq then quests[#quests + 1] = fq end
        end
        table.sort(quests, function(a, b)
            if (a.questID == focus) ~= (b.questID == focus) then
                return a.questID == focus
            end
            if (a.questID == activeQuest) ~= (b.questID == activeQuest) then
                return a.questID == activeQuest
            end
            return a.questID < b.questID
        end)
        for _, q in ipairs(quests) do
            if not q.ready and budget > 0 then
                local r, g, b = Pins:QuestColor(q.questID)
                local mine = {}
                local letters = StepQuests[q.questID] == "letters"
                -- Every step still to come, for any step quest.
                local ahead = StepQuests[q.questID] ~= nil
                local unshaded = UnshadedQuests[q.questID]
                for i, o in ipairs(q.objectives) do
                    if not o.finished and not unshaded then
                        -- Its places inside a cave whose map isn't open
                        -- aren't shaded; the pin sits at the doorway.
                        local geo = Catalog:FoldGeo(Catalog:GetObjectiveGeo(q.questID, i, ahead), q.questID, i, Catalog.OnMap)
                        local shapes = (geo and geo.n > 0) and objectiveShapes(geo, cont) or nil
                        if not shapes and letters and geo and geo.dungeons then
                            shapes = entranceShapes(geo.dungeons[1], cont)
                        end
                        for n, shape in ipairs(shapes or {}) do
                            if budget <= 0 then break end
                            budget = budget - shape.n
                            local a = {
                                shape = shape, r = r, g = g, b = b, questID = q.questID, objIndex = i,
                                part = (#shapes > 1) and n or nil, label = shape.label,
                            }
                            areas[#areas + 1] = a
                            mine[#mine + 1] = a
                        end
                    end
                end
                -- Its route, while the objective it belongs to is open.
                local route = Catalog:GetRoute(q.questID)
                local ro = route and q.objectives[route.obj]
                if route and not (ro and ro.finished) then
                    local hasArea = false
                    for _, a in ipairs(mine) do
                        if a.objIndex == route.obj then hasArea = true break end
                    end
                    -- Escorts (and caravans) in neon red-orange; a
                    -- target's walk in the patrols' cyan.
                    local lc = (route.kind == "escort" or route.kind == "caravan") and ESCORT_COLOR or PATROL_COLOR
                    for _, path in ipairs(route.paths) do
                        if Catalog:GetContinent(path.mapId) == cont then
                            local w = pathWorld(path)
                            for i = 1, #w - 3, 2 do
                                if #lines < MAX_SEGMENTS then
                                    lines[#lines + 1] = { w[i], w[i + 1], w[i + 2], w[i + 3], lc[1], lc[2], lc[3], q.questID, route }
                                end
                            end
                            -- Where the escort ends, when no area says so already.
                            if route.kind == "escort" and not hasArea then
                                for _, shape in ipairs(routeEndShapes(path)) do
                                    areas[#areas + 1] = {
                                        shape = shape, r = r, g = g, b = b, questID = q.questID,
                                        objIndex = route.obj, route = route,
                                    }
                                end
                            end
                        end
                    end
                    -- Where mobs jump the escort, numbered in the
                    -- order it meets them, in the line's red-orange.
                    for k, p in ipairs(route.ambush or {}) do
                        if Catalog:GetContinent(p.mapId) == cont then
                            p.shapes = p.shapes or pointShapes(p.mapId, p.x, p.y)
                            for _, shape in ipairs(p.shapes) do
                                areas[#areas + 1] = {
                                    shape = shape, r = lc[1], g = lc[2], b = lc[3], questID = q.questID,
                                    objIndex = route.obj, ambush = k, ambushOf = #route.ambush,
                                    badge = tostring(k),
                                }
                            end
                        end
                    end
                end
                self:AddSteps(q.questID, mine, links, r, g, b)
            end
        end
    end

    local givers = isFilterOn("QuestGiver") and Pins and Pins:GetGivers(mapId) or nil
    if givers and showAreas then
        for _, g in ipairs(givers) do
            if g.area and budget > 0 then
                for _, shape in ipairs(dropShapes(g.area)) do
                    if budget <= 0 then break end
                    budget = budget - shape.n
                    areas[#areas + 1] = {
                        shape = shape, r = DROP_COLOR[1], g = DROP_COLOR[2], b = DROP_COLOR[3],
                        drop = g.drop, quests = g.quests,
                    }
                end
            end
        end
    end

    -- Bigger areas lower, smaller ones over them.
    table.sort(areas, function(a, b) return a.shape.size > b.shape.size end)
    local count = #areas
    for rank, a in ipairs(areas) do
        a.slot = (count <= SLOTS) and (rank - 1) or floor((rank - 1) * SLOTS / count)
    end
    -- The focused quest's areas over everything else.
    if focus then
        for _, a in ipairs(areas) do
            if a.questID == focus then a.slot = SLOTS - 1 end
        end
    end

    if Core:Opt("ShowPatrolPaths") and Rules then
        local seen = {}
        local function addPatrol(npcId)
            if not npcId or seen[npcId] then return end
            seen[npcId] = true
            local paths = Rules:GetPatrol(npcId)
            if not paths then return end
            for _, path in ipairs(paths) do
                if Catalog:GetContinent(path.mapId) == cont then
                    local w = pathWorld(path)
                    for i = 1, #w - 3, 2 do
                        if #lines >= MAX_SEGMENTS then return end
                        lines[#lines + 1] = { w[i], w[i + 1], w[i + 2], w[i + 3] }
                    end
                end
            end
        end
        for _, g in ipairs(givers or {}) do
            if g.patrol then addPatrol(g.id) end
        end
        -- Turn-ins wander too: a quest ready to hand in to a walker.
        if isFilterOn("QuestTurnIn") then
            for _, q in ipairs(State.Quests) do
                if q.ready then
                    local ends = Catalog:GetEndpoints(q.questID, true)
                    for i = 1, ends and #ends or 0 do
                        local _, _, _, _, npcId = Catalog:UnpackSE(ends[i])
                        addPatrol(npcId)
                    end
                end
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- Drawing (canvas pixels)
---------------------------------------------------------------------------------------

function Overlay:GetFrame(engine)
    local f = self.Frame
    if not f or f:GetParent() ~= engine.Frm then
        f = CreateFrame("Frame", nil, engine.Frm)
        f.rects, f.cores, f.glows, f.dashes, f.badges = {}, {}, {}, {}, {}
        self.Frame = f
        self.Drawn = nil
    end
    return f
end

-- Clips the segment (x1,y1)-(x2,y2) to the w-by-h canvas (Liang-Barsky).
-- Returns the clipped ends, or nil when it lies wholly outside.
local function clipSegment(x1, y1, x2, y2, w, h)
    local dx, dy = x2 - x1, y2 - y1
    local t0, t1 = 0, 1
    local function edge(p, q)
        if p == 0 then return q >= 0 end
        local t = q / p
        if p < 0 then
            if t > t1 then return false end
            if t > t0 then t0 = t end
        else
            if t < t0 then return false end
            if t < t1 then t1 = t end
        end
        return true
    end
    if edge(-dx, x1) and edge(dx, w - x1) and edge(-dy, y1) and edge(dy, h - y1) then
        return x1 + t0 * dx, y1 + t0 * dy, x1 + t1 * dx, y1 + t1 * dy
    end
    return nil
end

local function newLine(f, layer, sub, thickness)
    local line = f:CreateLine(nil, layer, nil, sub)
    line:SetThickness(thickness)
    return line
end

function Overlay:Draw(engine)
    if not engine.Frm or not engine.ScaleDraw or not engine.MapW then return end

    local now = GetTime()
    -- A cave's map opened or closed shows or folds the quests inside it.
    local caves = engine.CaveDrawnKey or ""
    if self.Dirty or self.MapId ~= engine.MapId or not self.RebuildAt or now >= self.RebuildAt
        or self.CaveKey ~= caves then
        self.Dirty, self.MapId, self.RebuildAt, self.CaveKey = false, engine.MapId, now + REBUILD_EVERY, caves
        self:Rebuild(engine)
    end

    local f = self:GetFrame(engine)
    -- A level of their own (MinimapEngine.lua's QUEST_AREA_LEVEL_OFFSET,
    -- 5): over the city, dungeon and cave maps (4), under the map's icons
    -- (7), re-checked every tick so no area ends up over a pin.
    local want = (engine.Frm:GetFrameLevel() or 1) + (engine.QUEST_AREA_LEVEL_OFFSET or 5)
    if f:GetFrameLevel() ~= want then f:SetFrameLevel(want) end

    self:UpdateHover(engine, now)

    local scale, mapW, mapH = engine.ScaleDraw, engine.MapW, engine.MapH
    local posX, posY = engine.MapPosXDraw, engine.MapPosYDraw
    local last = self.Drawn
    if last and last[1] == self.Version and last[2] == scale and last[3] == mapW and last[4] == mapH
        and last[5] == posX and last[6] == posY and last[7] == f then
        return
    end
    self.Drawn = { self.Version, scale, mapW, mapH, posX, posY, f }

    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", engine.Frm, "TOPLEFT", 0, -(engine.TitleH or 0))
    f:SetSize(mapW, mapH)

    local halfW, halfH = mapW * .5, mapH * .5
    local function sx(wx) return (wx - posX) * scale + halfW end
    local function sy(wy) return (wy - posY) * scale + halfH end

    -- Areas.
    local focus = self.FocusBuilt
    local used = 0
    for _, a in ipairs(self.Areas or {}) do
        local shape = a.shape
        if sx(shape.bx2) > 0 and sy(shape.by2) > 0 and sx(shape.bx1) < mapW and sy(shape.by1) < mapH then
            local layer = LAYERS[floor(a.slot / 16) + 1] or "ARTWORK"
            local sub = a.slot % 16 - 8
            local rects = shape.rects
            for i = 0, shape.n - 1 do
                local k = i * 4
                local x1, y1, x2, y2 = sx(rects[k + 1]), sy(rects[k + 2]), sx(rects[k + 3]), sy(rects[k + 4])
                if x2 > 0 and y2 > 0 and x1 < mapW and y1 < mapH then
                    x1, y1, x2, y2 = max(x1, 0), max(y1, 0), min(x2, mapW), min(y2, mapH)
                    if x2 - x1 >= 0.5 and y2 - y1 >= 0.5 then
                        used = used + 1
                        local t = f.rects[used]
                        if not t then
                            t = f:CreateTexture(nil, "BACKGROUND")
                            f.rects[used] = t
                        end
                        t:SetDrawLayer(layer, sub)
                        local alpha = AREA_ALPHA
                        if focus then alpha = (a.questID == focus) and FOCUS_ALPHA or DIM_ALPHA end
                        -- The map menu's "Quest areas" slider.
                        alpha = math.min(1, alpha * (engine.QuestAreaOpacity or 1))
                        t:SetColorTexture(a.r, a.g, a.b, alpha)
                        t:ClearAllPoints()
                        t:SetPoint("TOPLEFT", f, "TOPLEFT", x1, -y1)
                        t:SetSize(x2 - x1, y2 - y1)
                        t:Show()
                    end
                end
            end
        end
    end
    for i = used + 1, #f.rects do f.rects[i]:Hide() end

    local canLine = f.CreateLine ~= nil

    -- Dotted lines joining one quest's areas.
    used = 0
    if canLine then
        for _, l in ipairs(self.Links or {}) do
            local x1, y1, x2, y2 = clipSegment(sx(l[1]), sy(l[2]), sx(l[3]), sy(l[4]), mapW, mapH)
            if x1 then
                local dx, dy = x2 - x1, y2 - y1
                local len = sqrt(dx * dx + dy * dy)
                if len > 1 then
                    local ux, uy = dx / len, dy / len
                    local d = 0
                    while d < len and used < 400 do
                        local e = min(d + DASH, len)
                        used = used + 1
                        local dash = f.dashes[used]
                        if not dash then
                            dash = newLine(f, "OVERLAY", 1, 2)
                            f.dashes[used] = dash
                        end
                        dash:SetColorTexture(l[5], l[6], l[7], (focus and l[8] ~= focus) and 0.15 or 0.9)
                        dash:SetStartPoint("TOPLEFT", f, x1 + ux * d, -(y1 + uy * d))
                        dash:SetEndPoint("TOPLEFT", f, x1 + ux * e, -(y1 + uy * e))
                        dash:Show()
                        d = e + DASH_GAP
                    end
                end
            end
        end
    end
    for i = used + 1, #f.dashes do f.dashes[i]:Hide() end

    -- Step badges.
    used = 0
    for _, a in ipairs(self.Areas or {}) do
        if a.badge then
            local x, y = sx(a.shape.ax), sy(a.shape.ay)
            if x > 4 and y > 4 and x < mapW - 4 and y < mapH - 4 then
                used = used + 1
                local fs = f.badges[used]
                if not fs then
                    fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                    fs:SetDrawLayer("OVERLAY", 7)
                    local font, size = fs:GetFont()
                    if font then fs:SetFont(font, size or 10, "OUTLINE") end
                    f.badges[used] = fs
                end
                fs:SetText(a.badge)
                fs:SetTextColor(a.r, a.g, a.b)
                fs:ClearAllPoints()
                fs:SetPoint("CENTER", f, "TOPLEFT", x, -y)
                fs:Show()
            end
        end
    end
    for i = used + 1, #f.badges do f.badges[i]:Hide() end

    -- Patrol paths.
    used = 0
    local cr, cg, cb = PATROL_COLOR[1], PATROL_COLOR[2], PATROL_COLOR[3]
    for _, l in ipairs(self.Lines or {}) do
        local x1, y1, x2, y2 = clipSegment(sx(l[1]), sy(l[2]), sx(l[3]), sy(l[4]), mapW, mapH)
        if x1 and ((x2 - x1) ^ 2 + (y2 - y1) ^ 2) > 0.25 then
            used = used + 1
            local core, glow = f.cores[used], f.glows[used]
            if not core then
                if canLine then
                    -- A wide faint line under a thin bright one: neon.
                    glow = newLine(f, "OVERLAY", 2, 6)
                    core = newLine(f, "OVERLAY", 3, 2)
                else
                    -- No line objects on this client: a dot per waypoint.
                    core = f:CreateTexture(nil, "OVERLAY")
                    core:SetSize(3, 3)
                end
                f.cores[used], f.glows[used] = core, glow
            end
            -- Patrols in cyan, escorts red-orange; a quest's route fades
            -- while another quest is hovered in the quest list.
            local lr, lg, lb = l[5] or cr, l[6] or cg, l[7] or cb
            local dim = focus and l[8] and l[8] ~= focus
            core:SetColorTexture(lr, lg, lb, dim and 0.2 or 0.95)
            if glow then glow:SetColorTexture(lr, lg, lb, dim and 0.05 or 0.22) end
            if canLine then
                glow:SetStartPoint("TOPLEFT", f, x1, -y1)
                glow:SetEndPoint("TOPLEFT", f, x2, -y2)
                glow:Show()
                core:SetStartPoint("TOPLEFT", f, x1, -y1)
                core:SetEndPoint("TOPLEFT", f, x2, -y2)
            else
                core:ClearAllPoints()
                core:SetPoint("CENTER", f, "TOPLEFT", x1, -y1)
            end
            core:Show()
        end
    end
    for i = used + 1, #f.cores do
        f.cores[i]:Hide()
        if f.glows[i] then f.glows[i]:Hide() end
    end
end

---------------------------------------------------------------------------------------
-- Hover
---------------------------------------------------------------------------------------

local function contains(shape, wx, wy)
    if wx < shape.bx1 or wx > shape.bx2 or wy < shape.by1 or wy > shape.by2 then return false end
    local rects = shape.rects
    for i = 0, shape.n - 1 do
        local k = i * 4
        if wx >= rects[k + 1] and wx <= rects[k + 3] and wy >= rects[k + 2] and wy <= rects[k + 4] then
            return true
        end
    end
    return false
end

-- Areas under the cursor, smallest first, or nil when the cursor isn't
-- over the map.
function Overlay:AreasAt(engine)
    local f = self.Frame
    if not f or not f:IsVisible() or not engine.Frm:IsMouseOver() or engine.Scrolling then return nil end
    local cx, cy = GetCursorPosition()
    local eff = f:GetEffectiveScale()
    local left, top = f:GetLeft(), f:GetTop()
    if not left or not top or not eff or eff == 0 then return nil end
    local lx, ly = cx / eff - left, top - cy / eff
    if lx < 0 or ly < 0 or lx > engine.MapW or ly > engine.MapH then return nil end
    local wx = engine.MapPosXDraw + (lx - engine.MapW * .5) / engine.ScaleDraw
    local wy = engine.MapPosYDraw + (ly - engine.MapH * .5) / engine.ScaleDraw

    local hits
    for _, a in ipairs(self.Areas or {}) do
        if contains(a.shape, wx, wy) then
            hits = hits or {}
            hits[#hits + 1] = a
        end
    end
    if hits then table.sort(hits, function(a, b) return a.shape.size < b.shape.size end) end
    -- A quest's route line within a few pixels of the cursor (one per quest,
    -- before the areas): hovering it says whose path it is.
    local reach = LINE_HOVER_PX / engine.ScaleDraw
    local seen
    for _, l in ipairs(self.Lines or {}) do
        local route = l[9]
        if route and not (seen and seen[l[8]]) then
            local x1, y1, x2, y2 = l[1], l[2], l[3], l[4]
            local dx, dy = x2 - x1, y2 - y1
            local len2 = dx * dx + dy * dy
            local t = len2 > 0 and math.max(0, math.min(1, ((wx - x1) * dx + (wy - y1) * dy) / len2)) or 0
            local px, py = x1 + t * dx - wx, y1 + t * dy - wy
            if px * px + py * py <= reach * reach then
                seen = seen or {}
                seen[l[8]] = true
                hits = hits or {}
                table.insert(hits, 1, { line = true, route = route, questID = l[8], r = l[5], g = l[6], b = l[7] })
            end
        end
    end
    return hits
end

local function hex(r, g, b)
    return ("|cff%02x%02x%02x"):format(floor(r * 255 + .5), floor(g * 255 + .5), floor(b * 255 + .5))
end

function Overlay:UpdateHover(engine, now)
    if (self.HoverAt or 0) > now then return end
    self.HoverAt = now + HOVER_EVERY

    local f = self.Frame
    local owned = GameTooltip:IsShown() and GameTooltip:GetOwner() == f
    -- A pin (or anything else) already has the tooltip: leave it be.
    if GameTooltip:IsShown() and not owned then
        self.HoverKey = nil
        return
    end

    local hits = self:AreasAt(engine)
    if not hits then
        if owned then GameTooltip:Hide() end
        self.HoverKey = nil
        return
    end

    -- Only rebuild the tooltip when what's under the cursor changes.
    local parts = {}
    for _, a in ipairs(hits) do
        parts[#parts + 1] = tostring(a.questID or (a.drop and a.drop.itemId)) .. ":" .. tostring(a.objIndex)
            .. (a.ambush and ("!" .. a.ambush) or "") .. (a.line and "~" or "")
    end
    local key = table.concat(parts, ",") .. ":" .. (Q.State.Serial or 0)
    if owned and key == self.HoverKey then return end
    self.HoverKey = key

    GameTooltip:SetOwner(f, "ANCHOR_CURSOR")
    local first, seen = true, {}
    local function head(text, r, g, b)
        if first then GameTooltip:SetText(text, r, g, b) else GameTooltip:AddLine(text, r, g, b) end
        first = false
    end
    for _, a in ipairs(hits) do
        if a.line then
            -- A route line: what the line is first, then whose and which quest.
            local route, who = a.route, a.route.who
            local what = (route.kind == "patrol" and "Patrol path")
                or (route.kind == "caravan" and "Caravan route") or "Escort path"
            head(hex(a.r, a.g, a.b) .. what .. (who and (": " .. who) or "") .. "|r", 1, 1, 1)
            local q = Q.State:GetQuest(a.questID)
            if q then GameTooltip:AddLine("  " .. q.title, 1, 1, 1) end
            seen[a.questID] = true
            local how
            if route.kind == "patrol" then
                how = "The way it walks - catch it along here."
            elseif route.approx then
                how = "Straight from the start to the end - the way it walks isn't known yet."
            else
                how = (who or "The escort") .. " walks this way - stay close."
            end
            GameTooltip:AddLine("  " .. how, 0.7, 0.7, 0.7, true)
        elseif a.drop then
            local id = "drop:" .. a.drop.itemId
            if not seen[id] then
                seen[id] = true
                head("Drop area: " .. a.drop.name, DROP_COLOR[1], DROP_COLOR[2], DROP_COLOR[3])
                for _, quest in ipairs(a.quests or {}) do
                    GameTooltip:AddLine("  starts " .. quest.title, 1, 1, 1)
                end
                if a.drop.droppers then GameTooltip:AddLine("  from " .. a.drop.droppers, 0.7, 0.7, 0.7, true) end
            end
        else
            local q = Q.State:GetQuest(a.questID)
            if q then
                if not seen[a.questID] then
                    seen[a.questID] = true
                    head(hex(a.r, a.g, a.b) .. q.title .. "|r", 1, 1, 1)
                end
                local o = q.objectives[a.objIndex]
                local text = a.label or (o and o.text ~= "" and o.text) or ("Objective " .. a.objIndex)
                if a.badge and not a.ambush then text = "[" .. a.badge .. "] " .. text end
                GameTooltip:AddLine("  " .. text, 1, 1, 1, true)
                if a.ambush then
                    GameTooltip:AddLine(("  Ambush %d of %d: mobs jump the escort here - be ready."):format(a.ambush, a.ambushOf),
                        a.r, a.g, a.b, true)
                end
                if a.route and not seen["route:" .. a.questID] then
                    seen["route:" .. a.questID] = true
                    GameTooltip:AddLine(a.route.approx
                        and "  The escort ends here. The line runs straight from the start - the way it walks isn't known yet."
                        or "  The escort ends here. The line is the way it walks.", 0.7, 0.7, 0.7, true)
                end
            end
        end
    end
    GameTooltip:Show()
end

function Overlay:Start()
    local function dirty() self.Dirty = true end
    EventBus:Subscribe("QUEST_STATE_CHANGED", dirty)
    EventBus:Subscribe("QUEST_ROUTE_CHANGED", dirty)
    EventBus:Subscribe("QUEST_CATALOG_READY", dirty)
    EventBus:Subscribe("QUEST_OPTION_CHANGED", dirty)
end
