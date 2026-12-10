-- Azeroth Atlas | Quest / QuestPins
-- Decides which quest pins belong on the map window. The map engine
-- (MinimapEngine's RefreshQuestIcons/UpdateQuestIcons) owns the frames and
-- draws them through the same pool as every other icon; this file only
-- fills its point list. Three roles, as in Carbonite's QuestPin.lua:
--
--   turnin     a quest ready to hand in: the database's turn-in point,
--              else Blizzard's live POI.
--   objective  something still to do for a tracked quest. One pin per
--              cluster of the database's locations for each unfinished
--              objective, anywhere on the continent; the dungeon's
--              entrance for objectives only found inside one; Blizzard's
--              live POI for a quest the database has no place for.
--   giver      a quest this character could pick up, in the zone shown.
--              One pin per giver, listing every quest they offer; quests
--              picked up inside a dungeon are listed on one pin at its
--              entrance. A quest begun by a dropped item gets pins with
--              the item's icon where it drops instead. Only quests this
--              character could take right now are listed
--              (Catalog:IsAvailableNow, QuestRules.lua); a pin offering
--              only low-level quests is grey.
--
-- The giver role is ours: Carbonite never draws givers at a distance. It
-- works because every row's Start carries the giver's map and coordinates.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest
local Api = Q.Api
local Catalog = Q.Catalog

local Pins = {}
Q.Pins = Pins

-- Pin sizes are fixed on screen (not zoom-scaled), like every other
-- icon the map draws. Icons themselves are Style-tab categories
-- (UI/StyleOptions.lua: QuestIcon, QuestObjectiveIcon, QuestGiverIcon).
local OBJECTIVE_SIZE = 14
local ACTIVE_SCALE = 1.35       -- pins of the quest the arrow is on
local FOCUS_SCALE = 1.7         -- pins of the quest hovered in the quest list

-- A colour per quest, so its objective pins and map areas read as one set
-- and match the swatch on its tracker row.
--
-- The log holds up to 40 quests, so there are 40 colours: 20 hues round
-- the wheel, each in a light and a slightly deeper pastel. They're handed
-- out so quests picked up close together are far apart on the wheel (hue
-- steps of 7/20 of a turn, alternating light and deep), and each quest
-- keeps its colour until it leaves the log: no two share one, and a quest
-- doesn't change colour when another is turned in.
local PALETTE_SIZE = 40
local PALETTE = {}
do
    local function hsv(h, s, v)
        local i = math.floor(h * 6)
        local f = h * 6 - i
        local p, q, t = v * (1 - s), v * (1 - f * s), v * (1 - (1 - f) * s)
        i = i % 6
        if i == 0 then return v, t, p elseif i == 1 then return q, v, p
        elseif i == 2 then return p, v, t elseif i == 3 then return p, q, v
        elseif i == 4 then return t, p, v end
        return v, p, q
    end
    for n = 0, PALETTE_SIZE - 1 do
        local hue = ((n * 7) % 20) / 20
        -- Light and deep alternate, and the second pass round the 20
        -- hues takes the other one of each pair: 40 different colours.
        local deep = ((n + math.floor(n / 20)) % 2 == 1)
        local r, g, b
        if deep then
            r, g, b = hsv(hue, 0.62, 0.90)
        else
            r, g, b = hsv(hue, 0.42, 1.00)
        end
        PALETTE[n + 1] = { r, g, b }
    end
end
Pins.PALETTE = PALETTE

-- Slot of a quest in the log, assigned on first use: the lowest one no
-- other quest in the log holds. Kept per character, so colours survive
-- a reload; QuestState.lua drops slots of quests that left the log.
local function colorSlot(questID)
    local State = Q.State
    if not State or not State:IsInLog(questID) then return nil end
    local slots = Q.Core:Char("ColorSlots")
    local slot = slots[questID]
    if slot and slot >= 1 and slot <= PALETTE_SIZE then return slot end
    local taken = {}
    for id, n in pairs(slots) do
        if id ~= questID and State:IsInLog(id) then taken[n] = true end
    end
    for n = 1, PALETTE_SIZE do
        if not taken[n] then
            slots[questID] = n
            return n
        end
    end
    return nil
end

function Pins:QuestColor(questID)
    local slot = colorSlot(questID) or (questID % PALETTE_SIZE + 1)
    local c = PALETTE[slot]
    return c[1], c[2], c[3]
end

local function isFilterOn(key)
    local filters = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.MapFilters
    return not filters or filters[key] ~= false
end

local function hex(r, g, b)
    return ("|cff%02x%02x%02x"):format(
        math.floor(r * 255 + .5), math.floor(g * 255 + .5), math.floor(b * 255 + .5))
end

---------------------------------------------------------------------------------------
-- Quest givers
---------------------------------------------------------------------------------------

-- Positions (zone percent, flat x,y list with .n) grouped into at most
-- `max` clusters: { {x=, y=, count=}, ... }, largest first. Each sits on
-- the member nearest its centre, so it is always on a real position.
local DROP_LINK = 7     -- zone percent
local function clusterPoints(area, max)
    local clusters = {}
    for i = 0, area.n - 1 do
        local x, y = area[i * 2 + 1], area[i * 2 + 2]
        local home
        for _, c in ipairs(clusters) do
            if math.abs(c.sx / c.count - x) <= DROP_LINK and math.abs(c.sy / c.count - y) <= DROP_LINK then
                home = c
                break
            end
        end
        if not home then
            home = { sx = 0, sy = 0, count = 0 }
            clusters[#clusters + 1] = home
        end
        home.sx, home.sy, home.count = home.sx + x, home.sy + y, home.count + 1
        home[home.count * 2 - 1], home[home.count * 2] = x, y
    end
    table.sort(clusters, function(c1, c2) return c1.count > c2.count end)
    for i = #clusters, max + 1, -1 do clusters[i] = nil end
    for _, c in ipairs(clusters) do
        local mx, my, bestD = c.sx / c.count, c.sy / c.count, nil
        for i = 1, c.count do
            local d = (c[i * 2 - 1] - mx) ^ 2 + (c[i * 2] - my) ^ 2
            if not bestD or d < bestD then bestD, c.x, c.y = d, c[i * 2 - 1], c[i * 2] end
        end
    end
    return clusters
end

-- The pin for an item that starts a quest shows the item's own icon. A
-- giver whose quests can all be done again (QuestData.Repeatable, from
-- QuestieDB's flags) gets a blue "?": our IconQuestion recoloured.
local REPEATABLE_SPEC = { tex = "Interface\AddOns\AzerothAtlas\Gfx\Map\IconQuestionBlue" }
local Repeatable = AzerothAtlas.QuestData and AzerothAtlas.QuestData.Repeatable or {}

function Pins:IsRepeatable(questID)
    return Repeatable[questID] == true
end

-- Items a giver wants before the quest can be taken (QuestData.PickupNeeds:
-- the Egg-O-Matic's Hippogryph Egg). By map: the spots, unpacked once, and
-- the quests each serves.
local PickupNeeds = AzerothAtlas.QuestData and AzerothAtlas.QuestData.PickupNeeds or {}
local needsByMap
local function needAreas(mapId)
    if not needsByMap then
        needsByMap = {}
        for questID, need in pairs(PickupNeeds) do
            for part in tostring(need.spots or ""):gmatch("[^|]+") do
                local m, coords = part:match("^(%d+):(.+)$")
                m = tonumber(m)
                if m then
                    local area = { mapId = m, n = 0 }
                    for x, y in coords:gmatch("([%d.]+),([%d.]+)") do
                        area[area.n * 2 + 1], area[area.n * 2 + 2] = tonumber(x), tonumber(y)
                        area.n = area.n + 1
                    end
                    local list = needsByMap[m] or {}
                    needsByMap[m] = list
                    list[#list + 1] = { questID = questID, need = need, area = area }
                end
            end
        end
    end
    return needsByMap[mapId]
end

local function bagHas(itemID)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if type(fn) ~= "function" then return false end
    local ok, n = pcall(fn, itemID)
    return ok and (tonumber(n) or 0) > 0
end

function Pins:PickupNeed(questID)
    return PickupNeeds[questID]
end

local dropSpecs = {}
local function dropSpec(itemId)
    local spec = dropSpecs[itemId]
    if not spec then
        local icon
        local getIcon = (_G.C_Item and _G.C_Item.GetItemIconByID) or _G.GetItemIcon
        if getIcon then
            local ok, v = pcall(getIcon, itemId)
            if ok then icon = v end
        end
        spec = { tex = icon or "Interface\\Icons\\INV_Misc_Bag_08", coords = { 0.07, 0.93, 0.07, 0.93 } }
        dropSpecs[itemId] = spec
    end
    return spec
end

-- Pickup pins for one zone:
--   { {x=, y=, mId=, name=, quests={ {id=, title=, level=, trivial=}, ... },
--      id=       giver id (for its patrol path), on an ordinary giver
--      inside=   true on the one pin listing quests picked up in a dungeon
--      drop=     the Rules start-item record, on a "this item drops here" pin
--      area=     that item's drop positions in this zone (first pin only)
--   }, ... }
-- A quest is listed only if this character could take it right now
-- (Quest/QuestRules.lua). Depends only on the zone, the log, the
-- character's level and a few options, so it is rebuilt when one of
-- those changes rather than on the map's own refresh timer.
function Pins:GetGivers(mapId)
    local State, Core, Rules = Q.State, Q.Core, Q.Rules
    local key = table.concat({
        mapId, State.Serial, UnitLevel("player") or 0, Catalog.Count, Catalog.Version or 0,
        tostring(Core:Opt("ShowLowLevel")), tostring(Core:Opt("ShowEventQuests")),
        tostring(Catalog.ShowPvP and Catalog.ShowPvP()), tostring(Core:Opt("ShowTurninQuests")),
        Rules and Rules.Serial or 0, Core.HiddenSerial or 0,
        Q.DungeonFocus and Q.DungeonFocus:Serial() or 0,
        -- A cave's map opened or closed moves the givers inside it.
        AzerothAtlas.Map.CaveDrawnKey or "",
        -- "Already turned in" is asked of the client, which can still be
        -- filling that in just after login: don't trust one answer forever.
        math.floor(GetTime() / 30),
    }, ":")
    -- A wanted item (PickupNeeds) picked up or handed over moves its pins.
    for _, e in ipairs(needAreas(mapId) or {}) do
        key = key .. (bagHas(e.need.item) and "+" or "-")
    end
    if self._giverKey == key then return self._givers end

    local givers, byGiver = {}, {}
    local list = Catalog.GiversByMap[mapId]
    local dungeons = Catalog.DungeonsByOwner[mapId]
    local dropQuests = Rules and Rules:GetStartItemQuests(mapId)
    local needs = needAreas(mapId)
    if list or dungeons or dropQuests or needs then
        local _, classToken = UnitClass("player")
        local opts = {
            faction = UnitFactionGroup("player"),
            class = classToken,
            level = UnitLevel("player") or 1,
            showLowLevel = Core:Opt("ShowLowLevel"),
            showEvents = Core:Opt("ShowEventQuests"),
            -- PvP quests and reputation turn-ins, off by default.
            showPvP = Catalog.ShowPvP and Catalog.ShowPvP(),
            showTurnins = Core:Opt("ShowTurninQuests"),
        }
        local Map = AzerothAtlas.Map

        -- The tracker's Dungeon mode (Quest/DungeonFocus.lua) keeps only the
        -- givers of the focused dungeon's next pickups.
        local Focus = Q.DungeonFocus
        local onlyThese = Focus and Focus:IsActive() and Focus:PickupSet() or nil
        local optsAll = setmetatable({ showLowLevel = true }, { __index = opts })

        -- ok, trivial: could this character pick the quest up right now?
        -- (Catalog:IsAvailableNow; the dungeon planner asks the same.)
        local function available(questID)
            if onlyThese and not onlyThese[questID] then return false end
            -- A dungeon chain step shows even when it's grey to you.
            local ok, trivial = Catalog:IsAvailableNow(questID, onlyThese and optsAll or opts)
            if not ok then return false end
            return true, trivial
        end

        local function addQuest(g, questID, trivial)
            g.has = g.has or {}
            if g.has[questID] then return end
            g.has[questID] = true
            local h = Catalog:GetHeader(questID)
            g.quests[#g.quests + 1] = {
                id = questID, title = h.name, level = h.level, trivial = trivial,
                repeatable = Repeatable[questID] == true or nil,
            }
        end

        for i = 1, list and #list or 0, 2 do
            local questID, se = list[i], list[i + 1]
            local ok, trivial = available(questID)
            local item = ok and Rules and Rules:GetStartItem(questID)
            -- An item-started quest whose drop positions are known is
            -- drawn from those below, not from the row's single point;
            -- one whose item drops all over the world isn't drawn at all
            -- (the row's point is just one of hundreds of creatures).
            if ok and not (item and (item.world or #item.areas > 0)) then
                local name, zone, x, y, giverId = Catalog:UnpackSE(se)
                -- One with no fixed spot (Catalog:WanderPaths): on its
                -- road, where the blue line shows the rest.
                if Catalog:WanderPaths(giverId) then
                    local wx, wy = Catalog:WanderPinPoint(giverId, zone)
                    x, y = wx or 0, wy or 0
                end
                if x > 0 or y > 0 then
                    -- Inside a cave whose map isn't open: at its doorway.
                    local wx, wy = Map:GetWorldPos(zone, x, y)
                    local cave, doorZone
                    wx, wy, cave, doorZone = Catalog:FoldPoint(questID, "s", wx, wy, Catalog.OnMap)
                    local slot = cave and ("cave:" .. cave .. ":" .. (giverId or name))
                        or ((giverId or name) .. ":" .. x .. ":" .. y)
                    local g = byGiver[slot]
                    if not g and wx then
                        g = { x = wx, y = wy, mId = doorZone or zone, name = name, id = giverId, quests = {}, cave = cave }
                        byGiver[slot] = g
                        givers[#givers + 1] = g
                    end
                    if g then
                        if item then g.itemName = item.name end
                        addQuest(g, questID, trivial)
                    end
                end
            end
        end

        -- Quests begun by an item that drops: a pin on each cluster of
        -- places the things that drop it are found, and the whole spread
        -- handed to QuestOverlay.lua to shade.
        for _, questID in ipairs(dropQuests or {}) do
            local ok, trivial = available(questID)
            local item = ok and Rules:GetStartItem(questID)
            if item then
                for _, whole in ipairs(item.areas) do
                    if whole.mapId == mapId then
                        -- Where it drops inside a cave whose map isn't open:
                        -- one pin at the doorway, no shading.
                        local area, doors, cave = Catalog:FoldDropArea(questID, whole, Catalog.OnMap)
                        for n, d in ipairs(doors or {}) do
                            local slot = "dropcave:" .. item.itemId .. ":" .. n
                            local g = byGiver[slot]
                            if not g then
                                g = { x = d[1], y = d[2], mId = d[3], name = item.name, quests = {}, drop = item, cave = cave }
                                byGiver[slot] = g
                                givers[#givers + 1] = g
                            end
                            addQuest(g, questID, trivial)
                        end
                        for n, c in ipairs(clusterPoints(area, 3)) do
                            local slot = "drop:" .. item.itemId .. ":" .. n
                            local g = byGiver[slot]
                            if not g then
                                local wx, wy = Map:GetWorldPos(mapId, c.x, c.y)
                                if wx then
                                    g = {
                                        x = wx, y = wy, mId = mapId, name = item.name, quests = {},
                                        drop = item, area = (n == 1) and area or nil,
                                    }
                                    byGiver[slot] = g
                                    givers[#givers + 1] = g
                                end
                            end
                            if g then addQuest(g, questID, trivial) end
                        end
                    end
                end
            end
        end

        -- Where to get the item a giver wants first: the item's pin on its
        -- spots, while the quest can be taken and the item isn't in the
        -- bags. The giver's own pin stays where it is.
        for _, e in ipairs(needs or {}) do
            local ok, trivial = available(e.questID)
            if ok and not bagHas(e.need.item) then
                for n, c in ipairs(clusterPoints(e.area, 3)) do
                    local slot = "need:" .. e.need.item .. ":" .. n
                    local g = byGiver[slot]
                    if not g then
                        local wx, wy = Map:GetWorldPos(mapId, c.x, c.y)
                        if wx then
                            g = { x = wx, y = wy, mId = mapId, name = e.need.name, quests = {}, need = e.need }
                            byGiver[slot] = g
                            givers[#givers + 1] = g
                        end
                    end
                    if g then addQuest(g, e.questID, trivial) end
                end
            end
        end

        -- Quests picked up inside a dungeon entered from this zone: one
        -- pin at the entrance - where the map's own entrance flag is -
        -- listing them. Instances that share an entrance (the two
        -- Ahn'Qiraj raids) share the pin.
        for _, instanceId in ipairs(dungeons or {}) do
            local quests = Catalog.GiversByDungeon[instanceId]
            local name, owner, wx, wy
            if quests then name, owner, wx, wy = Catalog:GetInstanceEntrance(instanceId) end
            if wx then
                local slot = "dungeon:" .. wx .. ":" .. wy
                for _, questID in ipairs(quests) do
                    local ok, trivial = available(questID)
                    if ok then
                        local g = byGiver[slot]
                        if not g then
                            g = {
                                x = wx, y = wy, mId = owner, name = name, quests = {},
                                inside = true, names = { [name] = true },
                            }
                            byGiver[slot] = g
                            givers[#givers + 1] = g
                        elseif not g.names[name] then
                            g.names[name] = true
                            g.name = g.name .. " / " .. name
                        end
                        addQuest(g, questID, trivial)
                    end
                end
            end
        end

        for _, g in ipairs(givers) do
            table.sort(g.quests, function(q1, q2)
                if q1.level ~= q2.level then return q1.level < q2.level end
                return q1.id < q2.id
            end)
            -- Gray pin only when everything on it is a low-level quest.
            g.trivial = true
            for _, quest in ipairs(g.quests) do
                if not quest.trivial then g.trivial = false; break end
            end
            -- Blue "?" only when everything on it can be done again: one
            -- new quest there keeps the usual "!".
            g.repeatable = #g.quests > 0 or nil
            for _, quest in ipairs(g.quests) do
                if not quest.repeatable then g.repeatable = nil; break end
            end
            g.patrol = (g.id and Rules and Rules:GetPatrol(g.id)) and true or nil
        end
    end

    self._giverKey, self._givers = key, givers
    return givers
end

---------------------------------------------------------------------------------------
-- Collecting everything for the map
---------------------------------------------------------------------------------------

local function questLines(q, onlyIndex)
    local lines = {}
    for i, o in ipairs(q.objectives) do
        if (not onlyIndex or onlyIndex == i) and o.text ~= "" then
            if o.finished then
                lines[#lines + 1] = { o.text, 0.5, 0.75, 0.5 }
            else
                lines[#lines + 1] = { o.text, 1, 1, 1 }
            end
        end
    end
    return lines
end

-- Appends quest points for the engine's current zone/continent to pts.
-- Point: { x, y (world), role, iconSpec, size, r, g, b, label, lines,
--          questID, giver }
function Pins:Collect(engine, pts)
    local State = Q.State
    if not State or not State.Scanned then return end

    local StyleOptions = AzerothAtlas.UI.StyleOptions
    local Map = AzerothAtlas.Map
    local mapId, cont = engine.MapId, engine.Cont
    local target = Q.Routing and Q.Routing.Target
    local activeQuest = target and target.kind == "quest" and target.questID or nil
    -- The quest hovered in the quest list (Pins:SetFocus) is shown whatever
    -- the filters and tracking say; everything else fades.
    local focus = self.FocusQuest

    local live = Api:GetQuestsOnMap(mapId)
    local liveById
    if live then
        liveById = {}
        for _, e in ipairs(live) do
            if e.questID and type(e.x) == "number" and type(e.y) == "number" then
                liveById[e.questID] = e
            end
        end
    end

    local showTurnIn = isFilterOn("QuestTurnIn")
    local showObjective = isFilterOn("QuestObjective")
    local turnInSpec = StyleOptions:GetOption("QuestIcon")
    local objectiveSpec = StyleOptions:GetOption("QuestObjectiveIcon")

    -- Dungeon mode shows only the focused dungeon's quests.
    local DFocus = Q.DungeonFocus
    local allow = DFocus and DFocus:IsActive() and DFocus:AllowSet() or nil

    for _, q in ipairs(State.Quests) do
        local questID = q.questID
        local scale = (questID == focus and FOCUS_SCALE) or (questID == activeQuest and ACTIVE_SCALE) or 1
        if allow and not allow[questID] and questID ~= focus then
            -- not this dungeon's
        else

        if q.ready then
            if showTurnIn or questID == focus then
                local lines = { { "Ready to turn in", 0.4, 1, 0.4 } }
                local placed = false
                local endpoints = Catalog:GetEndpoints(questID, true)
                -- The database's turn-in comes first, as in routing.
                -- Blizzard's marker is only a fallback: on this server it
                -- can point back at the giver (Twice Misplaced Trust 97332,
                -- taken in Booty Bay, handed in in the Riverglades).
                local dbKnown = Catalog:GetEndpointDungeons(questID, true) ~= nil
                for i = 1, endpoints and #endpoints or 0 do
                    if dbKnown then break end
                    local _, zone, x, y = Catalog:UnpackSE(endpoints[i])
                    dbKnown = (x > 0 or y > 0) and Catalog:GetContinent(zone) ~= nil
                end
                local e = not dbKnown and liveById and liveById[questID]
                if e then
                    local wx, wy = Map:GetWorldPos(mapId, e.x * 100, e.y * 100)
                    if wx then
                        pts[#pts + 1] = {
                            x = wx, y = wy, role = "turnin", iconSpec = turnInSpec,
                            size = 16 * scale, label = q.title, lines = lines, questID = questID,
                        }
                        placed = true
                    end
                end
                if endpoints then
                    for i = 1, #endpoints do
                        local name, zone, x, y, npcId = Catalog:UnpackSE(endpoints[i])
                        -- The row's own turn-in point anywhere on this
                        -- continent; an alternate only in the zone shown.
                        -- Skipped in this zone when Blizzard already
                        -- placed the quest here. None for one with no
                        -- fixed spot (Catalog:WanderPaths): the blue line
                        -- it walks is the marker.
                        local wanted = (i == 1 or zone == mapId) and not (placed and zone == mapId)
                            and not Catalog:WanderPaths(npcId)
                        if wanted and (x > 0 or y > 0) and Catalog:GetContinent(zone) == cont then
                            local wx, wy = Map:GetWorldPos(zone, x, y)
                            local cave
                            -- Inside a cave whose map isn't open: at its doorway.
                            wx, wy, cave = Catalog:FoldPoint(questID, "e", wx, wy, Catalog.OnMap)
                            if wx then
                                pts[#pts + 1] = {
                                    x = wx, y = wy, role = "turnin", iconSpec = turnInSpec,
                                    size = 16 * scale, label = q.title, questID = questID,
                                    lines = { { "Turn in: " .. name .. (cave and (" (inside " .. cave .. ")") or ""), 0.4, 1, 0.4 } },
                                }
                            end
                        end
                    end
                end
                -- Turned in inside a dungeon: a pin at its entrance.
                local inside = Catalog:GetEndpointDungeons(questID, true)
                if inside then
                    for i = 1, #inside do
                        local name, owner, wx, wy = Catalog:GetInstanceEntrance(inside[i])
                        if wx and Catalog:GetContinent(owner) == cont
                            and not (placed and owner == mapId) then
                            pts[#pts + 1] = {
                                x = wx, y = wy, role = "turnin", iconSpec = turnInSpec,
                                size = 16 * scale, label = q.title, questID = questID,
                                lines = { { "Turn in inside " .. name, 0.4, 1, 0.4 } },
                            }
                        end
                    end
                end
            end
        elseif (showObjective and State:IsWatched(questID)) or questID == focus then
            local r, g, b = self:QuestColor(questID)
            local placed = false
            local dungeons    -- [instanceId] = tooltip lines of the objectives inside it
            local doorPins = {}   -- [cave:x:y] = the quest's one pin at a cave's doorway
            for i, o in ipairs(q.objectives) do
                if not o.finished then
                    -- A cave it's done in whose map isn't open is one pin
                    -- at each of its doorways (Catalog:FoldGeo), one for
                    -- all the quest's objectives in there (the user: "the
                    -- quest should just sit at a point on the entrance").
                    local clusters = Catalog:GetObjectiveClusters(questID, i, Catalog.OnMap)
                    if clusters then
                        local lines = questLines(q, i)
                        for _, c in ipairs(clusters) do
                            if Catalog:GetContinent(c.zone) == cont then
                                local door = c.cave and (c.cave .. ":" .. math.floor(c.x) .. ":" .. math.floor(c.y))
                                local pin = door and doorPins[door]
                                if pin then
                                    for _, l in ipairs(lines) do pin.lines[#pin.lines + 1] = l end
                                else
                                    local mine = lines
                                    if c.cave then
                                        mine = { { "Inside " .. c.cave .. " (open its map to see where)", 0.5, 0.75, 1 } }
                                        for _, l in ipairs(lines) do mine[#mine + 1] = l end
                                    end
                                    pin = {
                                        x = c.x, y = c.y, role = "objective", iconSpec = objectiveSpec,
                                        size = OBJECTIVE_SIZE * scale, r = r, g = g, b = b,
                                        label = q.title, lines = mine, questID = questID,
                                    }
                                    pts[#pts + 1] = pin
                                    if door then doorPins[door] = pin end
                                end
                                placed = true
                            end
                        end
                    end
                    local geo = Catalog:GetObjectiveGeo(questID, i)
                    if geo and geo.n == 0 and geo.dungeons then
                        dungeons = dungeons or {}
                        for _, id in ipairs(geo.dungeons) do
                            local lines = dungeons[id]
                            if not lines then
                                lines = {}
                                dungeons[id] = lines
                            end
                            if o.text ~= "" then lines[#lines + 1] = { o.text, 1, 1, 1 } end
                        end
                    end
                end
            end
            -- Objectives that are only found inside a dungeon: one pin at
            -- the entrance of each dungeon they can be done in. Knowing
            -- that much also rules out Blizzard's POI below, the same
            -- order QuestRouting.lua resolves in.
            if dungeons then
                placed = true
                for id, lines in pairs(dungeons) do
                    -- At each way in (Uldaman has a back entrance).
                    local first = true
                    for _, e in ipairs(Catalog:GetInstanceEntrances(id)) do
                        local name, owner, wx, wy = e[1], e[2], e[3], e[4]
                        if Catalog:GetContinent(owner) == cont then
                            if first then
                                table.insert(lines, 1, { "Inside " .. name, 0.5, 0.75, 1 })
                                first = false
                            end
                            pts[#pts + 1] = {
                                x = wx, y = wy, role = "objective", iconSpec = objectiveSpec,
                                size = OBJECTIVE_SIZE * scale, r = r, g = g, b = b,
                                label = q.title, lines = lines, questID = questID,
                            }
                        end
                    end
                end
            end
            local e = not placed and liveById and liveById[questID]
            -- Not for a quest found all over the zone: the game's
            -- marker is only the nearest bit of it (the tracker and
            -- journal say where instead).
            if e and Catalog:IsZoneWide(questID, q.objectives) then e = nil end
            if e then
                local wx, wy = Map:GetWorldPos(mapId, e.x * 100, e.y * 100)
                if wx then
                    pts[#pts + 1] = {
                        x = wx, y = wy, role = "objective", iconSpec = objectiveSpec,
                        size = OBJECTIVE_SIZE * scale, r = r, g = g, b = b,
                        label = q.title, lines = questLines(q), questID = questID,
                    }
                end
            end
        end
        end -- not filtered out by Dungeon mode
    end

    if cont and Catalog.Ready and isFilterOn("QuestGiver") then
        local giverSpec = StyleOptions:GetOption("QuestGiverIcon")
        local core = Q.Core
        local showPatrols = core:Opt("ShowPatrolPaths")
        for _, g in ipairs(self:GetGivers(mapId)) do
            local lines = {}
            if g.inside then
                lines[1] = { "Picked up inside the dungeon", 0.5, 0.75, 1 }
            elseif g.drop then
                lines[1] = { "Dropped item - starts a quest", 1, 0.6, 0.2 }
                if g.drop.droppers then
                    lines[2] = { "Drops from: " .. g.drop.droppers, 0.8, 0.8, 0.8, true }
                end
            elseif g.need then
                lines[1] = { "Pick this up - a quest wants it", 1, 0.6, 0.2 }
                lines[2] = { "Bring it to " .. tostring(g.need.bring), 0.8, 0.8, 0.8, true }
            elseif g.itemName then
                lines[1] = { "Starts from the item: " .. g.itemName, 1, 0.6, 0.2 }
            end
            -- Folded to a cave's doorway (Catalog:FoldPoint / FoldDropArea).
            if g.cave then
                table.insert(lines, 1, { "Inside " .. g.cave .. " (open its map to see where)", 0.5, 0.75, 1 })
            end
            if g.patrol then
                lines[#lines + 1] = {
                    showPatrols and "Wanders - the line is the route walked"
                        or "Wanders (patrol paths are switched off)", 0.3, 1, 1,
                }
            end
            for _, quest in ipairs(g.quests) do
                local r, gg, b = core:Difficulty(quest.level, quest.id)
                lines[#lines + 1] = { ("[%d] %s"):format(quest.level, quest.title)
                    .. (quest.repeatable and " (repeatable)" or ""), r, gg, b }
                -- What this giver wants first, and where it's found.
                local need = not g.need and PickupNeeds[quest.id]
                if need then
                    lines[#lines + 1] = { ("Bring a %s - %s"):format(need.name, need.where), 1, 0.6, 0.2, true }
                end
            end
            local pt = {
                x = g.x, y = g.y, role = "giver", size = 16,
                iconSpec = (g.drop and dropSpec(g.drop.itemId)) or (g.need and dropSpec(g.need.item))
                    or (g.repeatable and REPEATABLE_SPEC) or giverSpec,
                label = (g.drop or g.need) and ("Item: " .. g.name) or g.name, lines = lines, giver = g,
            }
            if g.trivial then
                -- Low-level quests only: a gray marker, so it reads as
                -- optional at a glance.
                pt.desat, pt.r, pt.g, pt.b = true, 0.7, 0.7, 0.7
            end
            pts[#pts + 1] = pt
        end
    end

    -- Focus: that quest's pins stand out (drawn on top, with a glow -
    -- MinimapEngine:UpdateQuestIcons), every other pin is faded.
    self.FocusCount = 0
    if focus then
        local n = 0
        for _, pt in ipairs(pts) do
            if pt.questID == focus then
                pt.focus = true
                n = n + 1
            else
                pt.dim = true
            end
        end
        self.FocusCount = n
    end
end

-- Lights one quest up on the map (nil: back to normal), while it's hovered
-- in the quest list. objIndex: one objective hovered; the dungeon map
-- lights only what that objective needs (FocusObjective "questID:index";
-- Map/DungeonPins.lua).
function Pins:SetFocus(questID, objIndex)
    local objective = questID and objIndex and (questID .. ":" .. objIndex) or nil
    if self.FocusQuest == questID and self.FocusObjective == objective then return end
    self.FocusQuest, self.FocusObjective = questID, objective
    local E = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.MinimapEngine
    if E and E.Frm and E.MapId then
        E:RefreshQuestIcons()
        E:UpdateQuestIcons()
    end
    if Q.Overlay then Q.Overlay.Dirty = true end
end

-- Whether the map is up to show a focused quest on.
function Pins:MapShown()
    local E = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.MinimapEngine
    return E and E.Frm and E.Frm:IsVisible() and true or false
end

---------------------------------------------------------------------------------------
-- Interaction (called by the map engine's pin frames)
---------------------------------------------------------------------------------------

function Pins:ShowTooltip(frame, pt)
    GameTooltip:SetOwner(frame, "ANCHOR_CURSOR")
    GameTooltip:SetText(pt.label or "?")
    if pt.lines then
        for _, line in ipairs(pt.lines) do
            GameTooltip:AddLine(line[1], line[2], line[3], line[4], line[5])
        end
    end
    if pt.role == "giver" then
        GameTooltip:AddLine("Click: point the arrow here", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Right-click: hide a quest from the map", 0.6, 0.6, 0.6)
    elseif pt.questID then
        GameTooltip:AddLine("Click: route to this quest", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
end

function Pins:OnClick(pt)
    local Routing = Q.Routing
    if not Routing then return end
    if pt.role == "giver" then
        local g = pt.giver
        local n = #g.quests
        Routing:ToggleManualPoint({
            x = g.x, y = g.y, mId = g.mId, name = g.name,
            detail = (n == 1) and g.quests[1].title or (n .. " quests available"),
        })
    elseif pt.questID then
        Routing:ToggleManualQuest(pt.questID)
    end
end

---------------------------------------------------------------------------------------
-- Hiding quests
--
-- A quest the player never wants offered on the map (one that is bugged
-- on the server, or that they will never do) can be hidden: right-click
-- a pickup pin and pick it. Hidden quests are per profile, brought back
-- from the Settings window or /aatlas quest unhide.
---------------------------------------------------------------------------------------

function Pins:SetHidden(questID, hide)
    local Core = Q.Core
    Core:ProfileTable("HiddenQuests")[questID] = hide and true or nil
    Core.HiddenSerial = (Core.HiddenSerial or 0) + 1
    -- Through the option message, so the map and overlay refresh.
    EventBus:Fire("QUEST_OPTION_CHANGED", "HiddenQuests")
end

function Pins:UnhideAll()
    local hidden = Q.Core:ProfileTable("HiddenQuests")
    for id in pairs(hidden) do hidden[id] = nil end
    self:SetHidden(0, false)
end

function Pins:NumHidden()
    local n = 0
    for _ in pairs(Q.Core:ProfileTable("HiddenQuests")) do n = n + 1 end
    return n
end

-- A small menu at the cursor: one row per quest on the pin; click one
-- to hide it.
function Pins:OnRightClick(frm, pt)
    if pt.role ~= "giver" or not pt.giver or #pt.giver.quests == 0 then return end
    local menu = self.HideMenu
    if not menu then
        menu = CreateFrame("Frame", "AzerothAtlasQuestHideMenu", UIParent, "BackdropTemplate")
        -- Above the map (which is DIALOG strata).
        menu:SetFrameStrata("TOOLTIP")
        menu:SetClampedToScreen(true)
        menu:EnableMouse(true)
        if menu.SetBackdrop then
            menu:SetBackdrop({
                bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                tile = true, tileSize = 16, edgeSize = 12,
                insets = { left = 3, right = 3, top = 3, bottom = 3 },
            })
            menu:SetBackdropColor(0, 0, 0, 0.92)
        end
        menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        menu.title:SetPoint("TOPLEFT", 10, -8)
        menu.title:SetText("Hide from the map:")
        menu.rows = {}
        -- Closes on a click elsewhere, or when the cursor wanders off.
        menu:SetScript("OnUpdate", function(m, elapsed)
            if m:IsMouseOver(8, -8, -8, 8) then
                m.away = 0
            else
                m.away = (m.away or 0) + elapsed
                if m.away > 1.5 or IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton") then
                    m:Hide()
                end
            end
        end)
        tinsert(UISpecialFrames, "AzerothAtlasQuestHideMenu")
        self.HideMenu = menu
    end

    local quests = pt.giver.quests
    local width = 160
    for i, quest in ipairs(quests) do
        local row = menu.rows[i]
        if not row then
            row = CreateFrame("Button", nil, menu)
            row:SetHeight(16)
            local hl = row:CreateTexture(nil, "HIGHLIGHT")
            hl:SetAllPoints()
            hl:SetColorTexture(1, 1, 1, 0.12)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("LEFT", 4, 0)
            row.text:SetJustifyH("LEFT")
            menu.rows[i] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 6, -8 - 14 - (i - 1) * 16)
        row.text:SetText(self:ColoredTitle(quest.level, quest.title, quest.id))
        width = math.max(width, (row.text:GetStringWidth() or 100) + 20)
        row:SetScript("OnClick", function()
            menu:Hide()
            self:SetHidden(quest.id, true)
            Q.Core.Say("hidden from the map: %s (quest %d). /aatlas quest unhide %d brings it back.",
                quest.title, quest.id, quest.id)
        end)
        row:Show()
    end
    for i = #quests + 1, #menu.rows do menu.rows[i]:Hide() end
    for i = 1, #quests do menu.rows[i]:SetWidth(width - 12) end
    menu:SetSize(width, 14 + 14 + #quests * 16)

    local cx, cy = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", cx / scale - 6, cy / scale + 6)
    menu.away = 0
    menu:Show()
end

-- Coloured "[level] title" for a quest, shared with the tracker and the
-- quest list. Give the quest id where there is one: the client grades
-- quests individually, and that is what its own log colours by.
function Pins:ColoredTitle(level, title, questID)
    local r, g, b = Q.Core:Difficulty(level, questID)
    if level and level > 0 then
        return ("%s[%d] %s|r"):format(hex(r, g, b), level, title)
    end
    return ("%s%s|r"):format(hex(r, g, b), title)
end

function Pins:Start()
    -- Quest state, the route, and the database finishing its load all
    -- change what should be on the map; ask the engine for a refresh on
    -- its next tick rather than waiting out its two-second timer.
    local function refreshSoon()
        local engine = AzerothAtlas.Map
        if engine then engine.QuestRefreshAt = 0 end
    end
    EventBus:Subscribe("QUEST_STATE_CHANGED", refreshSoon)
    EventBus:Subscribe("QUEST_ROUTE_CHANGED", refreshSoon)
    EventBus:Subscribe("QUEST_CATALOG_READY", refreshSoon)
    EventBus:Subscribe("QUEST_OPTION_CHANGED", refreshSoon)
end
