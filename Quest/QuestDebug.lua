-- Azeroth Atlas | Quest / QuestDebug
---------------------------------------------------------------------------------------
-- Quest debug mode (2026-11-22, user: "a new quest debug mode that will let
-- me select quest sorted by zone grouped by chain ... I should toggle quest
-- on and that will put my map and tracker window in a state that looks like
-- have the quest and shows what the map will show. This will help me look
-- at quest i have completed or quest I dont have to improve the addon").
--
-- While it's on:
--   * the quest list window (QuestList.lua, List:RenderDebug) browses the
--     whole database instead of the log: pick a zone or dungeon, and every
--     quest started there is listed by level, chains kept together;
--   * a quest ticked on is "simulated": QuestState.lua adds it to the live
--     quest list as if it were in the log (Debug:Inject), so the tracker,
--     map pins, shaded areas and arrow all show what they would for it.
--     Right-click makes its objectives done, to see the turn-in.
-- Simulated quests are left out of everything that would reach the game or
-- other players, or record data: party sharing (QuestParty), Blizzard's
-- super-tracking (SuperTrack), quest-complete sounds and progress messages
-- (QuestNotify), the collector (QuestCollector), share / abandon (QuestMenu).
--
-- Saved per character: Char("Debug") = { on =, zone =, both = },
-- Char("DebugSim")[questID] = { zone = heading, ready = bool }.
-- A real quest in the log always wins over its simulated copy.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest
local QuestData = AzerothAtlas.QuestData or {}

local Debug = {}
Q.Debug = Debug

local strsplit, tonumber, pairs, ipairs, type = strsplit, tonumber, pairs, ipairs, type

local DUNGEONS = "Dungeons and raids"
local OTHER = "Other"
local NOWHERE = "No location in the data"

function Debug:Settings() return Q.Core:Char("Debug") end
function Debug:Sims() return Q.Core:Char("DebugSim") end

function Debug:IsOn()
    return self:Settings().on == true
end

function Debug:IsSimulated(questID)
    if not self:IsOn() or not questID then return false end
    local q = Q.State and Q.State.ById[questID]
    return q ~= nil and q.simulated == true
end

local function changed()
    if Q.State and Q.State.MarkDirty then Q.State:MarkDirty() end
    EventBus:Fire("QUEST_DEBUG_CHANGED")
end

function Debug:SetOn(on)
    self:Settings().on = on and true or nil
    changed()
    if on and Q.List then
        local win = Q.List:Create()
        if not win:IsShown() then Q.List:Toggle() end
    end
end

function Debug:Toggle()
    self:SetOn(not self:IsOn())
    return self:IsOn()
end

-- Turns one quest's simulation on / off (zone: the heading it's filed under).
function Debug:SetSimulated(questID, on, zone)
    local sims = self:Sims()
    if on then
        sims[questID] = sims[questID] or {}
        sims[questID].zone = zone or sims[questID].zone
    else
        sims[questID] = nil
    end
    changed()
end

function Debug:IsTicked(questID)
    return self:Sims()[questID] ~= nil
end

function Debug:SetReady(questID, ready)
    local s = self:Sims()[questID]
    if not s then return end
    s.ready = ready and true or nil
    changed()
end

function Debug:IsReady(questID)
    local s = self:Sims()[questID]
    return s ~= nil and s.ready == true
end

function Debug:ClearAll()
    local sims = self:Sims()
    for id in pairs(sims) do sims[id] = nil end
    changed()
end

function Debug:NumTicked()
    local n = 0
    for _ in pairs(self:Sims()) do n = n + 1 end
    return n
end

---------------------------------------------------------------------------------------
-- Simulated log records (called from State:Scan)
---------------------------------------------------------------------------------------

-- A quest record shaped like QuestState's, from the database alone.
function Debug:Record(questID, entry)
    local Catalog = Q.Catalog
    local h = Catalog and Catalog:GetHeader(questID)
    if not h then return nil end
    local n = Catalog:GetNumObjectives(questID)
    local collected = Q.Collector and Q.Collector:Combined(questID)
    for index in pairs(collected and collected.obj or {}) do
        if type(index) == "number" and index > n then n = index end
    end
    local ready = entry.ready == true
    local objectives = {}
    for i = 1, n do
        local geo = Catalog:GetObjectiveGeo(questID, i)
        local name = (geo and geo.name) or (collected and collected.obj[i] and collected.obj[i].text)
        if not name or name == "" then name = "Objective " .. i end
        objectives[i] = { text = name, finished = ready, numFulfilled = ready and 1 or 0, numRequired = 1 }
    end
    local heading = entry.zone or self:ZoneNameOf(questID) or OTHER
    return {
        questID = questID,
        title = h.name,
        level = h.level,
        header = heading,
        group = heading,
        logIndex = 0,
        isComplete = ready,
        isFailed = false,
        objectives = objectives,
        -- A quest with no objectives in the data is a delivery: ready at once.
        ready = ready or n == 0,
        simulated = true,
    }
end

-- Adds the simulated quests to a scan's results.
function Debug:Inject(quests, byId)
    if not self:IsOn() or not (Q.Catalog and Q.Catalog.Ready) then return end
    for questID, entry in pairs(self:Sims()) do
        if not byId[questID] then
            local ok, q = pcall(self.Record, self, questID, entry)
            if ok and q then
                quests[#quests + 1] = q
                byId[questID] = q
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- The browser's index: zones -> quests, chains
---------------------------------------------------------------------------------------

local nameCache, regionCache = {}, {}

local function mapName(map)
    local name = nameCache[map]
    if not name then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        name = info and info.name or ("Map " .. map)
        nameCache[map] = name
    end
    return name
end

-- The continent a map belongs to, by name.
local function findRegion(map)
    if not (C_Map and C_Map.GetMapInfo) then return OTHER end
    local continentType = (Enum and Enum.UIMapType and Enum.UIMapType.Continent) or 2
    local id, steps = map, 0
    while id and id ~= 0 and steps < 8 do
        local info = C_Map.GetMapInfo(id)
        if not info then break end
        if info.mapType == continentType then return info.name end
        id, steps = info.parentMapID, steps + 1
    end
    return OTHER
end

local function regionOf(map)
    local r = regionCache[map]
    if not r then
        r = findRegion(map)
        regionCache[map] = r
    end
    return r
end

-- Where a quest is listed: key, name, region.
local function placeOf(questID, row)
    local Catalog = Q.Catalog
    local inst, iname = Catalog:GetQuestDungeon(questID)
    if inst then return "d" .. inst, iname or ("Dungeon " .. inst), DUNGEONS end
    local zone = 0
    for _, se in ipairs({ row.Start, row.End }) do
        if zone == 0 and type(se) == "string" then
            local _, z = strsplit("|", se)
            zone = tonumber(z) or 0
        end
    end
    if zone == 0 and type(row.Objectives) == "table" then
        for _, list in pairs(row.Objectives) do
            if zone == 0 and type(list) == "table" and list[1] then
                local _, z = strsplit("|", list[1])
                zone = tonumber(z) or 0
            end
        end
    end
    if zone == 0 then return "none", NOWHERE, OTHER end
    local instances = QuestData.Instances or {}
    if instances[zone] then
        return "d" .. zone, (strsplit("|", instances[zone])), DUNGEONS
    end
    return "m" .. zone, mapName(zone), regionOf(zone)
end

-- Quests linked into chains: [questID] = chain root, from the prerequisites,
-- the headers' next quest, QuestDBChains' ChainNext and the manual chains.
local function buildChains(quests)
    local parent = {}
    local function find(i)
        local p = parent[i]
        if not p then return i end
        local root = i
        while parent[root] do root = parent[root] end
        while parent[i] and parent[i] ~= root do
            local nxt = parent[i]
            parent[i] = root
            i = nxt
        end
        return root
    end
    local function link(a, b)
        if not a or not b or a == b or not quests[a] or not quests[b] then return end
        local ra, rb = find(a), find(b)
        if ra ~= rb then parent[ra] = rb end
    end
    local Catalog = Q.Catalog
    for id in pairs(quests) do
        link(id, Catalog:GetPrerequisite(id))
        local h = Catalog:GetHeader(id)
        if h and h.nextId ~= 0 then link(id, h.nextId) end
    end
    for id, nexts in pairs(QuestData.ChainNext or {}) do
        for n in tostring(nexts):gmatch("%d+") do link(id, tonumber(n)) end
    end
    for _, chain in ipairs(QuestData.ManualChains or {}) do
        local prev
        for _, step in ipairs(chain.steps or {}) do
            for _, id in ipairs(type(step) == "table" and step or { step }) do
                link(prev, id)
                prev = id
            end
        end
    end
    local root, size = {}, {}
    for id in pairs(quests) do
        local r = find(id)
        root[id] = r
        size[r] = (size[r] or 0) + 1
    end
    return root, size
end

-- { zones = { [key] = { key, name, region, quests = { id, ... } } },
--   regions = { name, ... }, byQuest = { [id] = key }, chain = { [id] = root },
--   chainSize = { [root] = n } }. Built once per catalog size.
function Debug:Index()
    local Catalog = Q.Catalog
    if not (Catalog and Catalog.Ready) then return nil end
    if self.index and self.indexCount == Catalog.Count then return self.index end
    local zones, byQuest, regionSet = {}, {}, {}
    local quests = {}
    for id, row in pairs(Catalog.Quests) do
        if not Catalog:IsBlacklisted(id) then
            quests[id] = true
            local ok, key, name, region = pcall(placeOf, id, row)
            if not ok then key, name, region = "none", NOWHERE, OTHER end
            local z = zones[key]
            if not z then
                z = { key = key, name = name, region = region, quests = {} }
                zones[key] = z
                regionSet[region] = true
            end
            z.quests[#z.quests + 1] = id
            byQuest[id] = key
        end
    end
    local regions = {}
    for r in pairs(regionSet) do regions[#regions + 1] = r end
    table.sort(regions, function(a, b)
        -- Continents first, then dungeons, then the rest.
        local ra = (a == DUNGEONS and 1) or (a == OTHER and 2) or 0
        local rb = (b == DUNGEONS and 1) or (b == OTHER and 2) or 0
        if ra ~= rb then return ra < rb end
        return a < b
    end)
    local chain, chainSize = buildChains(quests)
    self.index = { zones = zones, regions = regions, byQuest = byQuest, chain = chain, chainSize = chainSize }
    self.indexCount = Catalog.Count
    return self.index
end

function Debug:ZoneNameOf(questID)
    local index = self:Index()
    local key = index and index.byQuest[questID]
    return key and index.zones[key] and index.zones[key].name or nil
end

-- Shown to this character? (both = every faction's quests.)
local function factionOK(questID, both)
    if both then return true end
    local h = Q.Catalog:GetHeader(questID)
    local f = UnitFactionGroup and UnitFactionGroup("player")
    if not h then return false end
    if h.side == 1 and f == "Horde" then return false end
    if h.side == 2 and f == "Alliance" then return false end
    return true
end

-- Zones in a region: { { key, name, count }, ... } sorted by name.
function Debug:ZonesIn(region, both)
    local index = self:Index()
    local out = {}
    if not index then return out end
    for key, z in pairs(index.zones) do
        if z.region == region then
            local n = 0
            for _, id in ipairs(z.quests) do
                if factionOK(id, both) then n = n + 1 end
            end
            if n > 0 then out[#out + 1] = { key = key, name = z.name, count = n } end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- The quests of one zone, grouped by chain, by level:
-- { { root =, size = chain size overall, quests = { id, ... } }, ... }.
function Debug:ZoneGroups(key, both, search)
    local index = self:Index()
    local z = index and index.zones[key]
    if not z then return {}, 0 end
    local Catalog = Q.Catalog
    local groups, byRoot, total = {}, {}, 0
    for _, id in ipairs(z.quests) do
        local h = Catalog:GetHeader(id)
        local okSearch = not search or (h and h.name:lower():find(search, 1, true)) or tostring(id) == search
        if h and factionOK(id, both) and okSearch then
            total = total + 1
            local root = index.chain[id] or id
            local size = index.chainSize[root] or 1
            if size < 2 then root = "q" .. id end
            local g = byRoot[root]
            if not g then
                g = { root = root, size = size, quests = {}, minLevel = math.huge }
                byRoot[root] = g
                groups[#groups + 1] = g
            end
            g.quests[#g.quests + 1] = id
            if h.level < g.minLevel then g.minLevel = h.level end
        end
    end
    local function lvl(id) return Catalog:GetHeader(id).level end
    for _, g in ipairs(groups) do
        table.sort(g.quests, function(a, b)
            local pa, pb = Catalog:GetChainPart(a), Catalog:GetChainPart(b)
            if pa and pb and pa ~= pb then return pa < pb end
            if lvl(a) ~= lvl(b) then return lvl(a) < lvl(b) end
            return a < b
        end)
    end
    table.sort(groups, function(a, b)
        if a.minLevel ~= b.minLevel then return a.minLevel < b.minLevel end
        return a.quests[1] < b.quests[1]
    end)
    return groups, total
end

function Debug:ZoneName(key)
    local index = self:Index()
    local z = index and index.zones[key]
    return z and z.name or nil
end

function Debug:RegionOfZone(key)
    local index = self:Index()
    local z = index and index.zones[key]
    return z and z.region or nil
end

-- The zone to show first: the saved one, else where the player is.
function Debug:CurrentZone()
    local s = self:Settings()
    local index = self:Index()
    if not index then return nil end
    if s.zone and index.zones[s.zone] then return s.zone end
    local Map = AzerothAtlas.Map
    local here = Map and Map.GetDisplayableMapForPlayer and Map:GetDisplayableMapForPlayer()
    if here and index.zones["m" .. here] then return "m" .. here end
    return nil
end

function Debug:SetZone(key)
    self:Settings().zone = key
    EventBus:Fire("QUEST_DEBUG_CHANGED")
end

function Debug:Start()
    EventBus:Subscribe("QUEST_CATALOG_READY", function()
        -- The catalog grew (a collected row): rebuild on next look.
        if self.index and Q.Catalog and self.indexCount ~= Q.Catalog.Count then self.index = nil end
        if self:IsOn() and self:NumTicked() > 0 and Q.State and Q.State.MarkDirty then Q.State:MarkDirty() end
    end)
end

Debug.DUNGEONS, Debug.OTHER = DUNGEONS, OTHER
