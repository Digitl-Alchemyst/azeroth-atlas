-- Azeroth Atlas | Quest / QuestCatalog
-- Accessors over the bundled quest database (Quest/Data/*.lua - a
-- generated port of Carbonite.Quests' own Questie-merged "camelot"
-- data, see Tools/gen_quest_data.py). This is static knowledge: where
-- a quest starts and ends, where its objectives are found, what it
-- requires. Live state - what is in the log, what is finished - is
-- QuestState.lua's job, and the two are never merged; that split is
-- Carbonite's own (QuestCatalog.lua's header: "Blizzard is the
-- authority for mutable runtime quest state... the two stores are
-- intentionally separate").
--
-- Row shape, exactly as Carbonite ships it:
--   Quest      = "name|side|level|minLevel|nextId|category|xp"
--   Start, End = "giverId|mapId|32|x|y"         (x/y: 0-100 zone percent)
--   Objectives = { [n] = { "name|mapId|typ|x|y|w|h", ... } }
--                typ 32 = a point; typ 35 = a rectangle whose w/h are in
--                1002x668 zone-pixel units.
-- mapId is this client's own uiMapID - the same ids Map/Data/
-- NxMapData.lua's MapWorldInfo is keyed by - so Map:GetWorldPos
-- converts these positions with no id translation.
--
-- Ported from Carbonite.Quests/DataAndComm.lua: Unpack (:39),
-- _pickAltSE/ResolveStart/ResolveEnd (:168-208), UnpackSE (:210),
-- IsUsableLocation (:513), GetClosestObjectivePos' table branch
-- (:583-644). What differs, and why:
--   - Objective lists are parsed once into flat world-space arrays
--     (GetObjectiveGeo) instead of being re-split on every distance
--     check. Same numbers, without the per-tick string garbage.
--   - GetClosestObjectivePos' single-string branch isn't ported: every
--     objective in this data set is a list.
--   - Instance maps have no world position here (Map:GetWorldPos only
--     knows continent zones), so an objective inside a dungeon is
--     reported in geo.dungeons and resolved to an entrance by
--     QuestRouting.lua, from QuestData.Instances - the same instances,
--     at the same places, as the map's own entrance flags
--     (Map/Data/GuideDungeonEntrance.lua).
--   - The data writes a dungeon objective a second way that Carbonite
--     itself ignores: the outdoor zone the dungeon is entered from,
--     with the coordinates zeroed ("Garrett Family Treasure|1418|32|0|0"
--     - Uldaman, by way of the Badlands). Carbonite's IsUsableLocation
--     rejects those rows and its tracking falls through to the turn-in
--     NPC, which sends the player back to the quest giver. Such a row
--     doesn't say which dungeon either, and a zone can lead to several.
--     QuestData.ObjectiveDungeons carries the answer for each of them,
--     worked out per objective when the data is generated; the rows
--     themselves are skipped here just as Carbonite skips them.
--   - An objective can be found in more than one dungeon (an item
--     several bosses drop), so geo.dungeons is a list.
--   - GetObjectiveClusters and the giver index are new; Carbonite has
--     no at-a-distance giver pins and draws objective areas a
--     different way.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest
local Map = AzerothAtlas.Map

local Catalog = {}
Q.Catalog = Catalog

local QuestData = AzerothAtlas.QuestData or {}
local Names = QuestData.Names or {}
local Prev = QuestData.Prev or {}
local RequiredClasses = QuestData.RequiredClasses or {}
local StartAlts = QuestData.StartAlts or {}
-- 2026-11-19: escort routes (QuestDBRoutes.lua, generated) and hand-traced
-- ones (QuestDBManual.lua's ManualRoutes, which win).
local RouteData = QuestData.Routes or {}
for questID, route in pairs(QuestData.ManualRoutes or {}) do RouteData[questID] = route end
-- 2026-11-19: more givers from QuestDBManual.lua's ManualStartAlts, added
-- to the generated ones.
for questID, packed in pairs(QuestData.ManualStartAlts or {}) do
    StartAlts[questID] = StartAlts[questID] and (StartAlts[questID] .. ";" .. packed) or packed
end
local EndAlts = QuestData.EndAlts or {}
local Instances = QuestData.Instances or {}
local ObjectiveDungeons = QuestData.ObjectiveDungeons or {}
local EndpointDungeons = QuestData.EndpointDungeons or {}
-- Hand-maintained (Quest/Data/QuestDBManual.lua): quests whose work is
-- done inside a dungeon that no generated table can say, and Start /
-- End positions the generated rows lack.
local QuestDungeons = QuestData.QuestDungeons or {}
local ManualStart = QuestData.ManualStart or {}
local ManualEnd = QuestData.ManualEnd or {}
local ManualObjectives = QuestData.ManualObjectives or {}
-- 2026-11-18: class quests no source marks (Ground to Keep, rogue).
for questID, mask in pairs(QuestData.ManualRequiredClasses or {}) do
    RequiredClasses[questID] = mask
end
-- 2026-11-18: items the player brings (QuestDBRules' ProvidedItems, plus
-- QuestDBManual's ManualProvidedItems) and hand-written objective notes.
local ProvidedItems = QuestData.ProvidedItems or {}
for questID, packed in pairs(QuestData.ManualProvidedItems or {}) do
    ProvidedItems[questID] = packed
end
local ManualObjectiveNotes = QuestData.ObjectiveNotes or {}
local EMPTY = {}

Catalog.Quests = {}
Catalog.Count = 0
Catalog.Ready = false
Catalog.GiversByMap = {}
Catalog.GiversByDungeon = {}    -- [instanceId] = { questID, ... } picked up inside it
Catalog.DungeonsByOwner = {}    -- [outdoor mapId] = { instanceId, ... } entered from it

local strsplit = strsplit
local tonumber = tonumber
local floor = math.floor
local huge = math.huge

-- Carbonite's own list of event categories (Data/Shared/QuestCats.lua,
-- Nx.QuestCategoryHoliday): Children's Week, Darkmoon Faire, Lunar
-- Festival, Midsummer, Love is in the Air, Hallow's End, Harvest
-- Festival, Winter Veil and the rest. These quests exist only while
-- their event runs, which this addon can't tell, so pickup pins leave
-- them out unless asked.
local HOLIDAY_CATEGORY = {
    [3] = true, [15] = true, [24] = true, [29] = true, [32] = true, [33] = true,
    [37] = true, [39] = true, [40] = true, [41] = true, [89] = true, [118] = true,
    [131] = true, [169] = true, [185] = true, [186] = true,
}

-- 2026-11-29 (user: "in cities we have a bunch of pvp related quest and rep
-- turn in quest for trade items, lets have those off by default then be
-- able to turn them on in our settings"). Known by name - the data gives
-- them no category of their own:
--   pvp     battleground quests and mark turn-ins, Alterac Valley's,
--           A Call to Arms: The Plaguelands!
--   turnin  repeatable reputation hand-ins of trade goods: the cloth
--           donations, the war effort's "The Horde / Alliance Needs ...!",
--           commendation signets, signets for war supplies
local PVP_QUEST_NAMES = { "Warsong Gulch", "Arathi Basin", "Alterac Valley" }
local PVP_QUESTS = {
    ["In Defense of Frostwolf"] = true, ["A Call to Arms: The Plaguelands!"] = true,
    ["Concerted Efforts"] = true, ["For Great Honor"] = true, ["Towers and Bunkers"] = true,
    ["Capture a Mine"] = true, ["The Battle for Alterac"] = true, ["Mark of Honor"] = true,
    ["Quell the Silverwing Usurpers"] = true, ["Hero of the Stormpike"] = true, ["Hero of the Frostwolf"] = true,
}
local TURNIN_QUEST_PATTERNS = { "^A Donation of ", "^Additional Runecloth$", "^The Alliance Needs ", "^The Horde Needs ",
    "Commendation Signet", "Signets for War Supplies$" }

-- Questie's requiredClasses bit for each class token.
local CLASS_BIT = {
    WARRIOR = 1, PALADIN = 2, HUNTER = 4, ROGUE = 8, PRIEST = 16,
    DEATHKNIGHT = 32, SHAMAN = 64, MAGE = 128, WARLOCK = 256,
    MONK = 512, DRUID = 1024,
}

---------------------------------------------------------------------------------------
-- Loading
---------------------------------------------------------------------------------------

-- The data files only define builder functions; the rows are created
-- here, one file's worth per timer tick, so login doesn't pay for all
-- of it in one frame (Carbonite staggers its own load the same way,
-- SuperTrack.lua's LoadQuestDB). Each builder is dropped once run so
-- its compiled body can be collected.
function Catalog:Start()
    self:StartLearning()
    if self.Ready or self.Loading then return end
    local chunks = QuestData.Chunks
    if type(chunks) ~= "table" or #chunks == 0 then
        self:FinishLoad()
        return
    end

    self.Loading = true
    local index = 0
    local function step()
        index = index + 1
        local build = chunks[index]
        if not build then
            QuestData.Chunks = nil
            self:FinishLoad()
            return
        end
        chunks[index] = false
        local ok, rows = pcall(build)
        if ok and type(rows) == "table" then
            local quests, count = self.Quests, self.Count
            for id, row in pairs(rows) do
                quests[id] = row
                count = count + 1
            end
            self.Count = count
        else
            Q.Core.log:error("quest data file %d failed to load: %s", index, tostring(rows))
        end
        Q.Core:After(0.15, step)
    end
    Q.Core:After(0.5, step)
end

function Catalog:FinishLoad()
    self:ApplyManual()
    -- 2026-11-22: what has been recorded while questing (QuestCollector.lua),
    -- before Learned, which only fills what is still missing.
    if Q.Collector then
        local ok, err = pcall(Q.Collector.ApplyAll, Q.Collector)
        if not ok then Q.Core.log:error("collected quest data failed to apply: %s", tostring(err)) end
    end
    self:ApplyLearned()
    self:BuildGiverIndex()
    self.Loading = false
    self.Ready = true
    EventBus:Fire("QUEST_CATALOG_READY")
end

---------------------------------------------------------------------------------------
-- The quest blacklist
---------------------------------------------------------------------------------------

-- Questie's blacklist as it applies on this server (generated into
-- Quest/Data/QuestDBImported.lua): duplicates, quests not in the game,
-- quests from another expansion. Never offered on the map.
local blacklist
function Catalog:IsBlacklisted(questID)
    if not blacklist then
        blacklist = {}
        for id in tostring(QuestData.Blacklist or ""):gmatch("%d+") do blacklist[tonumber(id)] = true end
        -- 2026-11-28: quests Questie drops that this server has after all
        -- (QuestDBManual's BlacklistKeep).
        for id in pairs(QuestData.BlacklistKeep or EMPTY) do blacklist[id] = nil end
    end
    return blacklist[questID] == true
end

---------------------------------------------------------------------------------------
-- Learned positions
--
-- Some quests have no giver or turn-in position in any data the addon
-- ships (this server's own quests especially: QuestieDB knows "Big, No,
-- MASSIVE Iron Axes" and its giver Grolkar, but not where Grolkar
-- stands). When the player is offered such a quest, or hands one in,
-- the NPC they're talking to is right there: its id and the player's
-- position are saved (per profile, so every character benefits) and
-- used as the quest's Start / End from then on.
---------------------------------------------------------------------------------------

local function hasPosition(se)
    if type(se) ~= "string" then return false end
    local _, zone, _, x, y = strsplit("|", se)
    return (tonumber(zone) or 0) ~= 0 and ((tonumber(x) or 0) > 0 or (tonumber(y) or 0) > 0)
end

-- Fills the rows' missing Start / End from Quest/Data/QuestDBManual.lua.
-- Runs before ApplyLearned, which only fills what is still missing.
function Catalog:ApplyManual()
    -- 2026-11-18: whole rows no source has (A New Need for Shadow Protection).
    for questID, row in pairs(QuestData.ManualRows or EMPTY) do
        if not self.Quests[questID] then
            self.Quests[questID] = row
            self.Count = self.Count + 1
        end
    end
    -- 2026-12-02: Wowhead Forever's faction for the quest
    -- (QuestDBWowhead.lua), then the hand-set ones below, which win.
    for questID, side in pairs(QuestData.WowheadSide or EMPTY) do
        local row = self.Quests[questID]
        if row and type(row.Quest) == "string" and not (QuestData.ManualSide or EMPTY)[questID] then
            row.Quest = row.Quest:gsub("^([^|]*)|[^|]*", "%1|" .. (side == 0 and "" or side), 1)
        end
    end
    -- 2026-11-19: a row's faction, when its source has it wrong (Not My
    -- Circus). The side is the header's second field.
    for questID, side in pairs(QuestData.ManualSide or EMPTY) do
        local row = self.Quests[questID]
        if row and type(row.Quest) == "string" then
            row.Quest = row.Quest:gsub("^([^|]*)|[^|]*", "%1|" .. side, 1)
        end
    end
    for questID, se in pairs(ManualStart) do
        local row = self.Quests[questID]
        if row and not hasPosition(row.Start) then row.Start = se end
    end
    for questID, se in pairs(ManualEnd) do
        local row = self.Quests[questID]
        if row and not hasPosition(row.End) then row.End = se end
    end
    -- 2026-12-01: an NPC the rows place wrongly on all their quests
    -- (Ketharas: Moonglade in the data, Mount Hyjal in game) - moved
    -- wherever a Start or End names them. Before the per-quest overrides,
    -- which still win.
    local npcPos = QuestData.ManualNpcPositions or EMPTY
    if next(npcPos) then
        for _, row in pairs(self.Quests) do
            for _, key in ipairs({ "Start", "End" }) do
                local se = row[key]
                local id = type(se) == "string" and se:match("^(%d+)|")
                local pos = id and npcPos[tonumber(id)]
                if pos then
                    local m, x, y = pos:match("^(%d+)|([%d.]+)|([%d.]+)$")
                    if m then
                        row[key] = ("%s|%s|32|%s|%s"):format(id, m, x, y)
                        if key == "Start" then row._startDungeons = nil else row._endDungeons = nil end
                    end
                end
            end
        end
    end
    -- 2026-11-20: a pickup the row places wrongly (checked in game) -
    -- replaced, unlike ManualStart (Venom Bottles' table, Hinterlands).
    for questID, se in pairs(QuestData.ManualStartOverride or EMPTY) do
        local row = self.Quests[questID]
        if row then
            row.Start = se
            row._startDungeons = nil
        end
    end
    -- 2026-12-01: the same for a turn-in (Oasis: handed in to Tooga at the
    -- pond on the escort, not where he stands).
    for questID, se in pairs(QuestData.ManualEndOverride or EMPTY) do
        local row = self.Quests[questID]
        if row then
            row.End = se
            row._endDungeons = nil
        end
    end
    -- 2026-11-18: unlike Start / End, these replace what the row has.
    for questID, objs in pairs(ManualObjectives) do
        local row = self.Quests[questID]
        if row then
            row.Objectives = row.Objectives or {}
            for index, list in pairs(objs) do row.Objectives[index] = list end
            row._geo = nil
        end
    end
end

-- Fills the rows' missing Start / End from the saved positions.
function Catalog:ApplyLearned()
    local learned = Q.Core:ProfileTable("Learned")
    for questID, entry in pairs(learned) do
        local row = self.Quests[questID]
        if row and type(entry) == "table" then
            if entry.s and not hasPosition(row.Start) then row.Start = entry.s end
            if entry.e and not hasPosition(row.End) then row.End = entry.e end
        end
    end
end

-- The NPC the player is talking to: id, name (nil for an object, an
-- item or no one).
local function talkingTo()
    local guid = UnitGUID("npc")
    -- 2026-11-22: the game can hand back a "secret" GUID / name (error
    -- log: "string conversion on a secret string value" here); nothing
    -- to learn from those.
    if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind ~= "Creature" then return nil end
    local name = UnitName("npc")
    if issecretvalue and issecretvalue(name) then name = nil end
    return tonumber(id), name
end

function Catalog:LearnPosition(questID, useEnd)
    local row = questID and self.Quests[questID]
    if not row then return end
    local learned = Q.Core:ProfileTable("Learned")
    local entry = learned[questID] or {}
    -- A guessed giver (see below) gives way to the real one.
    local guessed = not useEnd and entry.guess
    if hasPosition(useEnd and row.End or row.Start) and not guessed then return end
    local npcId, name = talkingTo()
    if not npcId then return end
    local mapId = Map:GetDisplayableMapForPlayer()
    if not mapId or mapId == 0 or not C_Map or not C_Map.GetPlayerMapPosition then return end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapId, "player")
    local px, py
    if ok and pos then px, py = pos:GetXY() end
    if not px or (px == 0 and py == 0) then return end

    local se = ("%d|%d|32|%.2f|%.2f"):format(npcId, mapId, px * 100, py * 100)
    if name and not Names[npcId] then Names[npcId] = name end
    learned[questID] = entry
    if useEnd then
        entry.e = se
        row.End = se
        -- Nothing anywhere says who gives this quest: the one who takes
        -- it back is the best guess (it usually is the same NPC, and is
        -- for the repeatable reputation quests these mostly are). Kept
        -- only until the quest is seen being offered.
        if not hasPosition(row.Start) and not (Q.Rules and Q.Rules:GetStartItem(questID)) then
            entry.s, entry.guess = se, true
            row.Start = se
        end
    else
        entry.s, entry.guess = se, nil
        row.Start = se
    end
    if name then entry.n = name end
    self.Version = (self.Version or 0) + 1
    row._startDungeons, row._endDungeons = nil, nil
    self:BuildGiverIndex()
    Q.Core.log:info("learned where %s %s quest %d", name or "?", useEnd and "takes" or "gives", questID)
    EventBus:Fire("QUEST_CATALOG_READY")
end

function Catalog:StartLearning()
    if self.LearnFrame then return end
    local frame = CreateFrame("Frame")
    self.LearnFrame = frame
    for _, event in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
        Q.Core:SafeRegisterEvent(frame, event)
    end
    frame:SetScript("OnEvent", function(_, event)
        if not self.Ready or not GetQuestID then return end
        local questID = GetQuestID()
        if not questID or questID == 0 then return end
        self:LearnPosition(questID, event ~= "QUEST_DETAIL")
    end)
end

---------------------------------------------------------------------------------------
-- Zones
---------------------------------------------------------------------------------------

local contCache = {}

-- Continent index for a map id, or nil if Map:GetWorldPos can't place
-- it (an instance, a battleground, an id this client's catalog lacks).
function Catalog:GetContinent(zone)
    if not zone or zone == 0 then return nil end
    local cont = contCache[zone]
    if cont == nil then
        cont = Map:FindContinent(zone)
        -- Only hits are cached: a dungeon floor joins the map's catalog
        -- when the player first enters it (MinimapEngine
        -- :ResolveDungeonMap), after it may already have been asked about.
        if cont then contCache[zone] = cont end
    end
    return cont
end

-- The instance id the player is inside right now (GetInstanceInfo's
-- eighth return - the same ids QuestData.Instances is keyed by), or nil.
function Catalog:CurrentInstance()
    if not IsInInstance or not IsInInstance() then return nil end
    local id = GetInstanceInfo and select(8, GetInstanceInfo())
    return self:InstanceKey(tonumber(id))
end

-- QuestData.Instances key for an instance id. WoW Forever's own dungeons
-- are keyed by instance id; the classic ones by their first map's
-- uiMapID (Wailing Caverns: instance 43, key 279) - found through the
-- room data's map list (Map/Data/DungeonRoomData.lua). 2026-11-16.
-- 2026-11-20 (user: "there are 2 uldaman dungeons listed one is actually
-- blackrock depths"): the room data's map list is asked first. An
-- instance id can equal another dungeon's key - Blackrock Depths is
-- instance 230, and 230 is also Uldaman's first map, Uldaman's key - so
-- `Instances[id]` alone named BRD "Uldaman" (in the big map's dungeon
-- list, and for "already inside it" in routing).
-- 2026-11-28: dungeons whose quests and entrance are filed under an old
-- zone id none of their floors use (Carbonite's): Scarlet Monastery's floors
-- are 302-305, its key 435; Dire Maul's 234.
local INSTANCE_ALIAS = { [189] = 435, [429] = 234 }

function Catalog:InstanceKey(id)
    if not id then return nil end
    if INSTANCE_ALIAS[id] and Instances[INSTANCE_ALIAS[id]] then return INSTANCE_ALIAS[id] end
    local data = AzerothAtlas.DungeonRoomData
    local maps = data and data.ClientFloors and data.ClientFloors[id]
    for _, mapId in ipairs(maps or {}) do
        if Instances[mapId] then return mapId end
    end
    if maps and maps[1] then return nil end
    if Instances[id] then return id end
    return nil
end

function Catalog:IsInstanceZone(zone)
    return zone ~= nil and Instances[zone] ~= nil
end

-- Where an instance's entrance sits outdoors:
-- name, ownerMapId, worldX, worldY (nil if unknown or unplaceable).
function Catalog:GetInstanceEntrance(zone)
    local packed = zone and Instances[zone]
    if not packed then return nil end
    local name, owner, x, y = strsplit("|", packed)
    owner = tonumber(owner)
    local wx, wy = Map:GetWorldPos(owner, tonumber(x), tonumber(y))
    if not wx then return nil end
    return name, owner, wx, wy
end

-- 2026-11-22 (user: "uldaman has a second portal a back entrance"). Every
-- way into an instance: { { name, owner, wx, wy }, ... } - the main
-- entrance first, then QuestDBManual's ExtraEntrances. Empty if unknown.
local entranceLists = {}
function Catalog:GetInstanceEntrances(zone)
    local list = zone and entranceLists[zone]
    if list then return list end
    list = {}
    local name, owner, wx, wy = self:GetInstanceEntrance(zone)
    if wx then list[1] = { name, owner, wx, wy } end
    local extra = zone and QuestData.ExtraEntrances and QuestData.ExtraEntrances[zone]
    for _, packed in ipairs(extra or EMPTY) do
        local label, o, x, y = strsplit("|", packed)
        o = tonumber(o)
        local ex, ey = Map:GetWorldPos(o, tonumber(x), tonumber(y))
        if ex then list[#list + 1] = { label, o, ex, ey } end
    end
    if zone and wx then entranceLists[zone] = list end
    return list
end

-- The way into an instance nearest a world point (any entrance when no
-- point is given, or none is on its continent): name, owner, wx, wy.
function Catalog:GetNearestInstanceEntrance(zone, px, py, cont)
    local list = self:GetInstanceEntrances(zone)
    local best, bestD
    if px and py then
        for _, e in ipairs(list) do
            if not cont or self:GetContinent(e[2]) == cont then
                local d = (e[3] - px) ^ 2 + (e[4] - py) ^ 2
                if not bestD or d < bestD then best, bestD = e, d end
            end
        end
    end
    best = best or list[1]
    if not best then return nil end
    return best[1], best[2], best[3], best[4]
end

---------------------------------------------------------------------------------------
-- Row unpacking
---------------------------------------------------------------------------------------

-- { name, side, level, minLevel, nextId, category } for a quest, parsed
-- once and cached on the row. side: 1 = Alliance only, 2 = Horde only,
-- anything else = both (ProcessQuestDB's own reading of it).
function Catalog:GetHeader(questID)
    local row = self.Quests[questID]
    if not row then return nil end
    local h = row._h
    if not h then
        local name, side, level, minLevel, nextId, category, xp = strsplit("|", row.Quest or "")
        h = {
            name = name or "?",
            side = tonumber(side) or 0,
            level = tonumber(level) or 0,
            minLevel = tonumber(minLevel) or 0,
            nextId = tonumber(nextId) or 0,
            category = tonumber(category) or 0,
            xp = tonumber(xp) or 0,     -- 2026-11-18: QuestieDB's XP, the details panel's fallback
        }
        row._h = h
    end
    return h
end

function Catalog:GetName(questID)
    local h = self:GetHeader(questID)
    return h and h.name or nil
end

-- name, mapId, x, y, giverId for a Start/End string. A non-numeric
-- first field is the name itself (Carbonite writes those for rows it
-- synthesizes from live data).
function Catalog:UnpackSE(str)
    if type(str) ~= "string" then return nil end
    local first, zone, _, x, y = strsplit("|", str)
    local id = tonumber(first)
    local name
    if id then
        name = Names[id]
    elseif first and first ~= "" then
        name = first
    end
    return name or "?", tonumber(zone) or 0, tonumber(x) or 0, tonumber(y) or 0, id
end

-- Every place a quest can be picked up (useEnd false) or turned in
-- (useEnd true): the row's own string first, then its alternates.
function Catalog:GetEndpoints(questID, useEnd)
    local row = self.Quests[questID]
    if not row then return nil end
    local primary = useEnd and row.End or row.Start
    local alts = (useEnd and EndAlts or StartAlts)[questID]
    if not alts then
        return primary and { primary } or nil
    end
    local list = {}
    if primary then list[1] = primary end
    for entry in alts:gmatch("[^;]+") do
        if entry ~= primary then list[#list + 1] = entry end
    end
    return #list > 0 and list or nil
end

-- A quest's route (2026-11-19): the way an escort walks, or the walk of a
-- target that wanders. { kind = "escort" | "caravan" | "patrol", obj = objective
-- index, approx = true when it's only start -> destination, paths = {
-- { mapId=, n=, x, y, ... }, ... }, ambush = { { mapId=, x=, y= }, ... }
-- (2026-11-20: where mobs jump the escort, in the order it meets them),
-- who = who walks it (for the line's tooltip) }
-- or nil.
local routes = {}
function Catalog:GetRoute(questID)
    local route = routes[questID]
    if route == nil then
        route = false
        local d = RouteData[questID]
        if type(d) == "table" and type(d[3]) == "string" then
            route = { kind = d[1] or "escort", obj = tonumber(d[2]) or 1, approx = d.approx and true or nil, paths = {},
                      who = type(d.who) == "string" and d.who or nil }
            for part in d[3]:gmatch("[^|]+") do
                local mapId, points = part:match("^(%d+):(.*)$")
                if mapId then
                    local path = { mapId = tonumber(mapId), n = 0 }
                    for x, y in points:gmatch("([%d.]+),([%d.]+)") do
                        path[#path + 1], path[#path + 2] = tonumber(x), tonumber(y)
                        path.n = path.n + 1
                    end
                    if path.n >= 2 then route.paths[#route.paths + 1] = path end
                end
            end
            if type(d.ambush) == "string" then
                for part in d.ambush:gmatch("[^|]+") do
                    local mapId, points = part:match("^(%d+):(.*)$")
                    if mapId then
                        for x, y in points:gmatch("([%d.]+),([%d.]+)") do
                            route.ambush = route.ambush or {}
                            route.ambush[#route.ambush + 1] = { mapId = tonumber(mapId), x = tonumber(x), y = tonumber(y) }
                        end
                    end
                end
            end
            if #route.paths == 0 then route = false end
        end
        routes[questID] = route
    end
    return route or nil
end

-- Appends id to list unless it is already there; creates the list.
local function addUnique(list, id)
    if not list then return { id } end
    for i = 1, #list do
        if list[i] == id then return list end
    end
    list[#list + 1] = id
    return list
end

-- The instances a quest is picked up inside (useEnd false) or turned in
-- inside (useEnd true): { instanceId, ... } or nil, cached on the row.
-- Two sources - a Start/End string that names an instance's own map id,
-- and QuestData.EndpointDungeons for the rows that have no Start/End
-- at all (most of Blackrock Depths).
function Catalog:GetEndpointDungeons(questID, useEnd)
    local row = self.Quests[questID]
    if not row then return nil end
    local key = useEnd and "_endDungeons" or "_startDungeons"
    local list = row[key]
    if list == nil then
        local found
        local endpoints = self:GetEndpoints(questID, useEnd)
        if endpoints then
            for i = 1, #endpoints do
                local _, zone = strsplit("|", endpoints[i])
                zone = tonumber(zone)
                if zone and Instances[zone] then found = addUnique(found, zone) end
            end
        end
        local packed = EndpointDungeons[questID]
        if packed then
            local starts, ends = strsplit("|", packed)
            for id in ((useEnd and ends or starts) or ""):gmatch("%d+") do
                id = tonumber(id)
                if Instances[id] then found = addUnique(found, id) end
            end
        end
        list = found or false
        row[key] = list
    end
    return list or nil
end

-- A Start/End position is usable when it names a continent zone and
-- isn't the 0,0 "no coordinates" placeholder.
local function usableWorldPoint(zone, x, y)
    return Catalog:GetContinent(zone) ~= nil and (x > 0 or y > 0)
end

---------------------------------------------------------------------------------------
-- Objective geometry
---------------------------------------------------------------------------------------

local GEO_STRIDE = 6    -- zone, isPoint(1/0), wx1, wy1, wx2, wy2

-- { [objIndex] = { instanceId, ... } } out of a quest's
-- ObjectiveDungeons string ("1=230;2=242,250"), parsed once and cached
-- on the row. false when the quest has none.
local function objectiveDungeons(questID, row)
    local parsed = row._dungeons
    if parsed == nil then
        parsed = false
        local packed = ObjectiveDungeons[questID]
        if packed then
            parsed = {}
            for index, ids in packed:gmatch("(%d+)=([%d,]+)") do
                local list = {}
                for id in ids:gmatch("%d+") do list[#list + 1] = tonumber(id) end
                parsed[tonumber(index)] = list
            end
        end
        row._dungeons = parsed
    end
    return parsed
end

-- World-space locations for one objective of a quest, parsed once and
-- cached on the row:
--   geo.name      what the objective is ("Kobold Vermin")
--   geo.n         number of placeable locations
--   geo[...]      n * GEO_STRIDE numbers (see GEO_STRIDE)
--   geo.dungeons  { instanceId, ... } when it is found inside dungeons;
--                 each id is one GetInstanceEntrance knows
-- 2026-11-24: hand-placed objectives matched by the objective's text in
-- the quest log (QuestDBManual's ManualObjectivesByText), for quests
-- whose objective order no source gives (Powering the Pylons, Corrupting
-- Tears). Only for quests in the log: the text comes from there.
local ManualObjectivesByText = QuestData.ManualObjectivesByText or {}

-- The live objective's text, lower case, without a leading "0/1 ".
local function liveObjectiveText(o)
    local text = o and o.text
    if type(text) ~= "string" or text == "" then return nil end
    if issecretvalue and issecretvalue(text) then return nil end
    return (text:lower():gsub("^%d+%s*/%s*%d+%s+", ""))
end

-- 2026-11-25: an entry can also depend on the bags - `withoutItem = id`
-- (only while it isn't in them) and `withItem = id` (only once it is).
-- Khan Hratha: the War Horn Mouthpiece comes off the Maraudine centaurs
-- first, then it calls Khan Hratha out on the peak. The log has only
-- the key fragment, so both steps hang off that one objective.
local function bagCount(itemID)
    local fn = (C_Item and C_Item.GetItemCount) or GetItemCount
    if type(fn) ~= "function" then return 0 end
    local ok, n = pcall(fn, itemID)
    return ok and tonumber(n) or 0
end

-- 2026-11-29: how many of the item count as "in the bags". Default 1.
-- `itemCount = n`: a fixed number. `itemPerNeeded = n`: n for each one
-- the objective still needs (o = the live objective). Used by A Sample of
-- Slime (4293) and ... and a Batch of Ooze (4294): a raw slime sample
-- tests good only about 30% of the time (warcraft.wiki.gg), so keep
-- gathering until about 4 raw samples per good one still needed.
local function itemThreshold(e, o)
    local per = e.itemPerNeeded
    if per and o and tonumber(o.numRequired) then
        local left = tonumber(o.numRequired) - (tonumber(o.numFulfilled) or 0)
        return math.max(1, math.ceil(left * per))
    end
    return e.itemCount or 1
end

-- True once a `withoutItem` step is done (enough of its item in the bags).
-- A counted item latches: once the count is reached it stays "enough"
-- until the last one leaves the bags. Testing the slime samples uses
-- them up one at a time, and without the latch the first test would
-- send the player back to Felwood. The latch is kept per character
-- (Core:Char), so a reload at the Testing Equipment doesn't lose it.
local sessionLatch = {}
local function haveEnough(itemID, e, o)
    local n, need = bagCount(itemID), itemThreshold(e, o)
    if need <= 1 then return n >= need end
    local latch = (Q.Core and Q.Core.Char and Q.Core:Char("ItemLatch")) or sessionLatch
    if n == 0 then
        latch[itemID] = nil
        return false
    end
    if n >= need then
        latch[itemID] = true
        return true
    end
    return latch[itemID] == true
end

local function itemConditionMet(e, o)
    if e.withItem and not haveEnough(e.withItem, e, o) then return false end
    if e.withoutItem and haveEnough(e.withoutItem, e, o) then return false end
    return true
end

-- For other data with the same conditions (2026-11-27: the dungeon map's
-- quest rooms, DungeonRooms.lua).
function Catalog:ItemConditionMet(e, o)
    return itemConditionMet(e, o)
end

-- The ids those conditions name, and whether each was in the bags last
-- time; Catalog:CheckItemConditions compares on BAG_UPDATE.
local conditionItems, conditionHad

-- True when one of those items came into or left the bags since the last
-- call (QuestItems.lua calls it after BAG_UPDATE); the map and routing
-- are then told the quest state changed. An item a step counts
-- (itemCount / itemPerNeeded) is compared by its count instead, so the
-- step moves on when the count crosses the line.
function Catalog:CheckItemConditions()
    if not conditionItems then
        conditionItems, conditionHad = {}, {}
        for _, entries in pairs(ManualObjectivesByText) do
            for _, e in ipairs(entries) do
                local counted = (e.itemCount or e.itemPerNeeded) and "count" or true
                if e.withItem and conditionItems[e.withItem] ~= "count" then conditionItems[e.withItem] = counted end
                if e.withoutItem and conditionItems[e.withoutItem] ~= "count" then conditionItems[e.withoutItem] = counted end
            end
        end
    end
    local changed = false
    for id, how in pairs(conditionItems) do
        local has = bagCount(id)
        if how ~= "count" then has = has > 0 end
        if conditionHad[id] ~= nil and conditionHad[id] ~= has then changed = true end
        conditionHad[id] = has
    end
    -- Counted steps of quests in the log: look now, so the latch is set
    -- the moment the count is reached (not only when routing next asks).
    if changed and Q.State then
        for questID, entries in pairs(ManualObjectivesByText) do
            local q = Q.State:GetQuest(questID)
            for _, e in ipairs(q and entries or EMPTY) do
                local id = (e.itemCount or e.itemPerNeeded) and (e.withoutItem or e.withItem)
                if id then
                    for _, o in ipairs(q.objectives or EMPTY) do
                        local t = liveObjectiveText(o)
                        if t and t:sub(1, #e.match) == e.match then haveEnough(id, e, o) end
                    end
                end
            end
        end
    end
    if changed then EventBus:Fire("QUEST_STATE_CHANGED") end
    return changed
end

-- The ManualObjectivesByText entry for one live objective, or nil. An
-- entry's `after` (lower-case objective texts) keeps it off the map until
-- those objectives are finished: the pylons are no use before the sieve.
-- The first entry that matches and whose item condition holds wins.
--
-- 2026-11-25, ahead (the map, for a StepQuests quest): every step still to
-- come, so the map shows them all, joined by the dotted line - a
-- `withItem` step counts before the item is in the bags (it's next), a
-- `withoutItem` step stops counting once it is (it's done). Several make
-- one combined entry, cached so the geo cache keeps it (Khan Hratha: the
-- mouthpiece area "1a", then the Khan's peak "1b").
local combinedCache = {}

local function waitsOnAfter(e, objectives)
    for _, wait in ipairs(e.after or EMPTY) do
        for _, o in ipairs(objectives) do
            local t = liveObjectiveText(o)
            if not o.finished and t and t:sub(1, #wait) == wait then return true end
        end
    end
    return false
end

local function textObjective(questID, objIndex, ahead)
    local entries = ManualObjectivesByText[questID]
    if not entries then return nil end
    local q = Q.State and Q.State:GetQuest(questID)
    local objectives = q and q.objectives
    local lower = objectives and liveObjectiveText(objectives[objIndex])
    if not lower then return nil end
    if not ahead then
        for _, e in ipairs(entries) do
            if lower:sub(1, #e.match) == e.match and itemConditionMet(e, objectives[objIndex]) then
                if waitsOnAfter(e, objectives) then return nil end
                return e
            end
        end
        return nil
    end
    local picked, key = {}, ""
    for i, e in ipairs(entries) do
        if lower:sub(1, #e.match) == e.match
            and not (e.withoutItem and haveEnough(e.withoutItem, e, objectives[objIndex]))
            and not waitsOnAfter(e, objectives) then
            picked[#picked + 1] = e
            key = key .. i .. ","
        end
    end
    if #picked <= 1 then return picked[1] end
    local byQuest = combinedCache[questID]
    if not byQuest then
        byQuest = {}
        combinedCache[questID] = byQuest
    end
    key = objIndex .. ":" .. key
    local c = byQuest[key]
    if not c then
        c = { combined = true, only = true, labels = {} }
        for _, e in ipairs(picked) do
            if not e.only then c.only = false end
            for k = 1, #e do
                c[#c + 1] = e[k]
                c.labels[#c] = e.label
            end
        end
        byQuest[key] = c
    end
    return c
end

-- True when another unfinished objective of the quest has a `first`
-- entry: it has to be done before this one, so this one stays off the
-- map and out of routing (Rot and Regret: the vial in Maraudon before
-- Woodwyrd, who is also the quest giver).
local function waitsForFirst(questID, objIndex)
    local entries = ManualObjectivesByText[questID]
    if not entries then return false end
    local q = Q.State and Q.State:GetQuest(questID)
    for i, o in ipairs(q and q.objectives or EMPTY) do
        local t = i ~= objIndex and not o.finished and liveObjectiveText(o)
        if t then
            for _, e in ipairs(entries) do
                if e.first and t:sub(1, #e.match) == e.match then return true end
            end
        end
    end
    return false
end

-- ahead: also when a `first` objective is still open (the map's lettered
-- steps show every step from the start - QuestOverlay, StepQuests).
function Catalog:GetObjectiveGeo(questID, objIndex, ahead)
    local row = self.Quests[questID]
    if row and not ahead and waitsForFirst(questID, objIndex) then return nil end
    local list = row and row.Objectives and row.Objectives[objIndex]
    local byText = row and textObjective(questID, objIndex, ahead)
    if byText then
        -- `only`: the database's line for this index is wrong (Rot and
        -- Regret's objective 1 is the vial, but its row placed Woodwyrd
        -- there) - replace it rather than add to it.
        if type(list) == "table" and not byText.only then
            local merged = {}
            for i = 1, #byText do merged[#merged + 1] = byText[i] end
            for i = 1, #list do merged[#merged + 1] = list[i] end
            list = merged
        else
            list = byText
        end
    end
    -- A quest QuestDBManual.lua says is done inside a dungeon gets a
    -- location-less geo naming that dungeon, so routing and the pins
    -- send the player to its entrance instead of back to the giver.
    local inside = row and QuestDungeons[questID]
    if type(list) ~= "table" then
        if not inside then return nil end
        list = EMPTY
    end

    local cache = row._geo
    if not cache then
        cache = {}
        row._geo = cache
    end
    -- A combined entry (the map's steps ahead) keeps its own slot, so the
    -- map and routing don't rebuild each other's geo on every call.
    local slot = (byText and byText.combined) and (objIndex .. "+") or objIndex
    local geo = cache[slot]
    -- Built with a different text entry (or none, before the quest was in
    -- the log or its `after` objectives were done): build it again.
    if geo and geo.byText == byText then return geo end

    geo = { n = 0, byText = byText }
    local n = 0
    -- 2026-11-25: each place's own label (a step's `label`), by geo slot,
    -- for the map's tooltip (QuestOverlay names "1a" and "1b" apart).
    -- The text entry's places come first in `list`.
    for i = 1, #list do
        local name, zone, typ, x, y, w, h = strsplit("|", list[i])
        local label = byText and i <= #byText
            and ((byText.labels and byText.labels[i]) or byText.label) or nil
        zone = tonumber(zone) or 0
        x, y = tonumber(x), tonumber(y)
        if not geo.name and name and name ~= "" then geo.name = name end
        if x and y and zone ~= 0 then
            if usableWorldPoint(zone, x, y) then
                local isPoint = (tonumber(typ) or 35) <= 33
                local wx1, wy1 = Map:GetWorldPos(zone, x, y)
                local wx2, wy2 = wx1, wy1
                if not isPoint then
                    w = (tonumber(w) or 0) / 1002 * 100
                    h = (tonumber(h) or 0) / 668 * 100
                    wx2, wy2 = Map:GetWorldPos(zone, x + w, y + h)
                end
                local b = n * GEO_STRIDE
                geo[b + 1] = zone
                geo[b + 2] = isPoint and 1 or 0
                geo[b + 3] = wx1
                geo[b + 4] = wy1
                geo[b + 5] = wx2
                geo[b + 6] = wy2
                if label then
                    geo.labels = geo.labels or {}
                    geo.labels[n] = label
                end
                n = n + 1
            elseif Instances[zone] then
                geo.dungeons = addUnique(geo.dungeons, zone)
            end
        end
    end
    -- The dungeons meant by this objective's zeroed rows on outdoor zones.
    local extra = objectiveDungeons(questID, row)
    extra = extra and extra[objIndex]
    if extra then
        for i = 1, #extra do
            if Instances[extra[i]] then geo.dungeons = addUnique(geo.dungeons, extra[i]) end
        end
    end
    if inside then
        for id in tostring(inside):gmatch("%d+") do
            id = tonumber(id)
            if Instances[id] then geo.dungeons = addUnique(geo.dungeons, id) end
        end
    end
    geo.n = n
    cache[slot] = geo
    return geo
end

-- 2026-11-25: the items a quest in the log wants dropped by an NPC, from
-- its hand-placed steps (ManualObjectivesByText `drops`), for the mob
-- tooltips (QuestTooltips.lua): { {npcs = {[id] = true}, name =, item =}, ... }
-- for the steps that are still to do. Khan Hratha: the Maraudine
-- centaurs drop the War Horn Mouthpiece, the Khan the key fragment.
function Catalog:ManualDrops(questID)
    local entries = ManualObjectivesByText[questID]
    if not entries then return nil end
    -- 2026-11-27: only while the objective it's for is still open (10/10
    -- Shadowshard Fragments: the elementals stop saying so).
    local q = Q.State and Q.State:GetQuest(questID)
    local open, openObj = {}, {}
    for _, o in ipairs(q and q.objectives or EMPTY) do
        local t = not o.finished and liveObjectiveText(o)
        if t then
            open[#open + 1] = t
            openObj[#open] = o
        end
    end
    -- The open objective the text starts, or nil.
    local function isOpen(match)
        for i, t in ipairs(open) do
            if t:sub(1, #match) == match then return openObj[i] end
        end
        return nil
    end
    local out
    for _, e in ipairs(entries) do
        local d = e.drops
        local o = d and isOpen(e.match)
        if o and not (e.withoutItem and haveEnough(e.withoutItem, e, o)) then
            if not d.set then
                d.set = {}
                for _, id in ipairs(d.npcs or EMPTY) do d.set[id] = true end
            end
            out = out or {}
            out[#out + 1] = d
        end
    end
    return out
end

-- Number of objective slots the database has for a quest: the highest
-- one with data (2026-11-20: a hand-placed objective 2 with no objective 1,
-- It Takes Guts' mushrooms, counted 0 when this stopped at the first gap).
function Catalog:GetNumObjectives(questID)
    local row = self.Quests[questID]
    local objs = row and row.Objectives
    if not objs then return 0 end
    local n = 0
    for index in pairs(objs) do
        if type(index) == "number" and index > n then n = index end
    end
    return n
end

-- The point of an objective nearest the player: x, y, mapId, inside.
-- A rectangle contributes its nearest edge point, or the player's own
-- position with inside=true when the player is standing in it.
-- Locations on the player's continent always win over ones elsewhere;
-- a distance across continents means nothing.
function Catalog:ClosestPoint(geo, px, py, cont)
    local bestD, bestX, bestY, bestZone = huge, nil, nil, nil
    local farX, farY, farZone
    for i = 0, geo.n - 1 do
        local b = i * GEO_STRIDE
        local zone = geo[b + 1]
        if cont and self:GetContinent(zone) ~= cont then
            if not farX then
                farX = (geo[b + 3] + geo[b + 5]) * .5
                farY = (geo[b + 4] + geo[b + 6]) * .5
                farZone = zone
            end
        else
            local x, y = geo[b + 3], geo[b + 4]
            if geo[b + 2] == 0 then
                local wx2, wy2 = geo[b + 5], geo[b + 6]
                local insideX = px >= x and px <= wx2
                local insideY = py >= y and py <= wy2
                if insideX and insideY then
                    return px, py, zone, true
                end
                if insideX then x = px elseif px > wx2 then x = wx2 end
                if insideY then y = py elseif py > wy2 then y = wy2 end
            end
            local d = (x - px) ^ 2 + (y - py) ^ 2
            if d < bestD then
                bestD, bestX, bestY, bestZone = d, x, y, zone
            end
        end
    end
    if bestX then return bestX, bestY, bestZone, false end
    return farX, farY, farZone, false
end

-- Locations within this many world units of each other (about 180
-- yards) are drawn as one map pin.
local CLUSTER_LINK = 40
local CLUSTER_LINK_SQ = CLUSTER_LINK * CLUSTER_LINK
local MAX_CLUSTERS = 6

-- An objective's locations grouped into pin-sized clusters:
-- { {x=, y=, zone=, count=}, ... }, largest first, at most
-- MAX_CLUSTERS. A "kill 10 kobolds" objective is typically dozens of
-- small spawn rectangles; one pin per camp reads far better than one
-- per rectangle, or one in the empty middle of them all. Each pin sits
-- on the member location nearest its cluster's centre, so it is always
-- on a real spawn. Cached on the geo table.
function Catalog:GetObjectiveClusters(questID, objIndex)
    local geo = self:GetObjectiveGeo(questID, objIndex)
    if not geo then return nil end
    if geo.clusters then return geo.clusters end

    local n = geo.n
    local cx, cy, parent = {}, {}, {}
    for i = 1, n do
        local b = (i - 1) * GEO_STRIDE
        cx[i] = (geo[b + 3] + geo[b + 5]) * .5
        cy[i] = (geo[b + 4] + geo[b + 6]) * .5
        parent[i] = i
    end

    local function find(i)
        while parent[i] ~= i do
            parent[i] = parent[parent[i]]
            i = parent[i]
        end
        return i
    end

    -- Bucket by a grid of CLUSTER_LINK cells: anything within link
    -- range of a point is in its cell or one of the eight around it.
    local cells = {}
    for i = 1, n do
        local gx, gy = floor(cx[i] / CLUSTER_LINK), floor(cy[i] / CLUSTER_LINK)
        for ox = -1, 1 do
            for oy = -1, 1 do
                local cell = cells[(gx + ox) * 100000 + (gy + oy)]
                if cell then
                    for k = 1, #cell do
                        local j = cell[k]
                        if (cx[i] - cx[j]) ^ 2 + (cy[i] - cy[j]) ^ 2 <= CLUSTER_LINK_SQ then
                            local ri, rj = find(i), find(j)
                            if ri ~= rj then parent[ri] = rj end
                        end
                    end
                end
            end
        end
        local key = gx * 100000 + gy
        local own = cells[key]
        if not own then
            own = {}
            cells[key] = own
        end
        own[#own + 1] = i
    end

    local groups, order = {}, {}
    for i = 1, n do
        local r = find(i)
        local g = groups[r]
        if not g then
            g = { sx = 0, sy = 0, count = 0, members = {} }
            groups[r] = g
            order[#order + 1] = g
        end
        g.sx, g.sy, g.count = g.sx + cx[i], g.sy + cy[i], g.count + 1
        g.members[g.count] = i
    end

    local clusters = {}
    for _, g in ipairs(order) do
        local mx, my = g.sx / g.count, g.sy / g.count
        local best, bestD = g.members[1], huge
        for _, i in ipairs(g.members) do
            local d = (cx[i] - mx) ^ 2 + (cy[i] - my) ^ 2
            if d < bestD then best, bestD = i, d end
        end
        clusters[#clusters + 1] = {
            x = cx[best], y = cy[best],
            zone = geo[(best - 1) * GEO_STRIDE + 1],
            count = g.count,
        }
    end
    table.sort(clusters, function(a, b)
        if a.count ~= b.count then return a.count > b.count end
        if a.x ~= b.x then return a.x < b.x end
        return a.y < b.y
    end)
    for i = #clusters, MAX_CLUSTERS + 1, -1 do clusters[i] = nil end

    geo.clusters = clusters
    return clusters
end

---------------------------------------------------------------------------------------
-- Quest givers
---------------------------------------------------------------------------------------

-- GiversByMap[mapId] = { questID, startString, questID, startString, ... }
-- for every giver position (a row's own Start plus its alternates).
function Catalog:BuildGiverIndex()
    local byMap = {}
    local function add(questID, se)
        local _, zone = strsplit("|", se)
        zone = tonumber(zone)
        if zone and zone ~= 0 then
            local list = byMap[zone]
            if not list then
                list = {}
                byMap[zone] = list
            end
            list[#list + 1] = questID
            list[#list + 1] = se
        end
    end
    for questID, row in pairs(self.Quests) do
        local start = row.Start
        if start then add(questID, start) end
        local alts = StartAlts[questID]
        if alts then
            for entry in alts:gmatch("[^;]+") do
                if entry ~= start then add(questID, entry) end
            end
        end
    end
    self.GiversByMap = byMap

    -- Quests picked up inside a dungeon, by instance, and which instances
    -- each outdoor zone leads to - so QuestPins.lua can list them at the
    -- entrance. Sorted so the pins come out the same every time.
    local byDungeon = {}
    for questID in pairs(self.Quests) do
        local inside = self:GetEndpointDungeons(questID, false)
        if inside then
            for i = 1, #inside do
                local list = byDungeon[inside[i]]
                if not list then
                    list = {}
                    byDungeon[inside[i]] = list
                end
                list[#list + 1] = questID
            end
        end
    end
    for _, list in pairs(byDungeon) do table.sort(list) end
    self.GiversByDungeon = byDungeon

    local byOwner = {}
    for id, packed in pairs(Instances) do
        local _, owner = strsplit("|", packed)
        owner = tonumber(owner)
        if owner then
            byOwner[owner] = byOwner[owner] or {}
            byOwner[owner][#byOwner[owner] + 1] = id
        end
    end
    for _, list in pairs(byOwner) do table.sort(list) end
    self.DungeonsByOwner = byOwner
end

-- "pvp", "turnin" or nil (PVP_QUESTS above).
function Catalog:QuestKind(questID)
    local h = self:GetHeader(questID)
    if not h then return nil end
    if h.kind == nil then
        local name, kind = h.name or "", false
        if PVP_QUESTS[name] then kind = "pvp" end
        for _, s in ipairs(PVP_QUEST_NAMES) do
            if not kind and name:find(s, 1, true) then kind = "pvp" end
        end
        for _, p in ipairs(TURNIN_QUEST_PATTERNS) do
            if not kind and name:find(p) then kind = "turnin" end
        end
        h.kind = kind
    end
    return h.kind or nil
end

-- Static eligibility: can this character ever be offered this quest at
-- its current level? (Faction, class, level, event category. Whether
-- it is already done or in the log is live state - QuestPins.lua.)
-- Returns ok, trivial.
function Catalog:IsEligible(questID, opts)
    local h = self:GetHeader(questID)
    if not h then return false end

    local faction = opts.faction
    if (h.side == 1 and faction == "Horde") or (h.side == 2 and faction == "Alliance") then
        -- 2026-12-02: unless the quest recordings show this faction doing it
        -- (or a quest it leads to) - Carbonite's faction field is wrong for
        -- some Forever quests (Outcast Necromancers, Tattered Journal).
        if not (Q.Rules and Q.Rules.RecordedForFaction and Q.Rules:RecordedForFaction(questID, faction)) then
            return false
        end
    end

    local mask = RequiredClasses[questID]
    if mask then
        local bit = CLASS_BIT[opts.class or ""]
        -- No bit library call needed: a single-bit test by arithmetic.
        if not bit or floor(mask / bit) % 2 == 0 then return false end
    end

    -- QuestieDB's level requirement where it differs from the row's.
    local minLevel = (Q.Rules and Q.Rules:GetMinLevel(questID)) or h.minLevel
    if minLevel > opts.level then return false end
    if HOLIDAY_CATEGORY[h.category] and not opts.showEvents then return false end
    local kind = self:QuestKind(questID)
    if kind == "pvp" and not opts.showPvP then return false end
    if kind == "turnin" and not opts.showTurnins then return false end

    local _, _, _, trivial = Q.Core:Difficulty(h.level, questID)
    if trivial and not opts.showLowLevel then return false, true end
    return true, trivial
end

-- 2026-11-28 (Dungeon Journal): "could this character pick the quest up
-- right now?" - moved here from QuestPins.lua's giver pins so the pins and
-- the dungeon planner (DungeonPlan.lua) never disagree. ok, trivial, why.
-- opts: Catalog:IsEligible's (faction, class, level, showLowLevel,
-- showEvents, showPvP, showTurnins); opts.ignoreHidden skips the player's
-- hidden-quests list.
function Catalog:IsAvailableNow(questID, opts)
    local Core, State, Api, Rules = Q.Core, Q.State, Q.Api, Q.Rules
    if not opts.ignoreHidden and Core and Core:ProfileTable("HiddenQuests")[questID] then
        return false, nil, "hidden"
    end
    if self:IsBlacklisted(questID) then return false, nil, "not offered" end
    local ok, trivial = self:IsEligible(questID, opts)
    if not ok then return false, trivial, "not eligible" end
    if State and State:IsInLog(questID) then return false, trivial, "in log" end
    if Api and Api:IsFlaggedCompleted(questID) then return false, trivial, "done" end
    if Rules then
        local okRule, why = Rules:Check(questID, opts.level)
        if not okRule then return false, trivial, why end
    else
        local prereq = self:GetPrerequisite(questID)
        if prereq and not (Api and Api:IsFlaggedCompleted(prereq)) then return false, trivial, "needs quest " .. prereq end
    end
    return true, trivial
end

-- The IsEligible / IsAvailableNow options for this character.
function Catalog:PlayerOpts(showLowLevel)
    local _, classToken = UnitClass("player")
    return {
        faction = UnitFactionGroup("player"),
        class = classToken,
        level = UnitLevel("player") or 1,
        showLowLevel = showLowLevel,
        showEvents = Q.Core and Q.Core:Opt("ShowEventQuests"),
        showPvP = Catalog.ShowPvP(),
        showTurnins = Q.Core and Q.Core:Opt("ShowTurninQuests"),
    }
end

-- PvP quests: the setting, or always inside a battleground.
function Catalog.ShowPvP()
    if Q.Core and Q.Core:Opt("ShowPvPQuests") then return true end
    if IsInInstance then
        local inside, kind = IsInInstance()
        if inside and kind == "pvp" then return true end
    end
    return false
end

-- 2026-11-18 (user: the Magram / Gelkis quests - "highlight those items
-- as player provided not a drop" and "not route back to the quest giver
-- until we have them"). What to say about one of a quest's objectives,
-- matched by name in the objective's text ("Advanced Target Dummy: 0/1"):
--   note     short text for the tracker / list ("craft or AH", "vendor",
--            or a hand-written hint from QuestDBManual's ObjectiveNotes)
--   hold     true: while it's unfinished, routing doesn't fall back to
--            the quest giver - there's nothing there to go back for
-- nil when nothing is known about it.
local notesCache = {}
local function objectiveNotes(questID)
    local list = notesCache[questID]
    if list then return list end
    list = {}
    local packed = ProvidedItems[questID]
    if packed then
        for entry in packed:gmatch("[^,]+") do
            local id, vendor, name = entry:match("^(%d+):(%d):(.+)$")
            if name then
                list[#list + 1] = {
                    match = name:lower(), itemID = tonumber(id), hold = true,
                    note = vendor == "1" and "vendor" or "craft or AH",
                    tip = vendor == "1" and "Bought from a vendor - not a drop"
                        or "Player provided - crafted or bought (Auction House), not a drop",
                }
            end
        end
    end
    for _, n in ipairs(ManualObjectiveNotes[questID] or EMPTY) do list[#list + 1] = n end
    notesCache[questID] = list
    return list
end

-- The objective's text has to START with the name (after any "0/1 "
-- count, which newer clients put first): "Craftsman's Writ: Azure Silk
-- Hood" is not the Azure Silk Hood.
-- 2026-11-27 (user, The Pariah's Instructions: "still cant find kahns 3
-- and 4"): an objective done in labelled steps (ManualObjectivesByText,
-- by the bags) gets the step it's on as its note - "Gem of the Third Kahn
-- - Magra, ..." - with the quest's own tip kept for the hover.
local stepNotes = setmetatable({}, { __mode = "k" })

function Catalog:ObjectiveNote(questID, text)
    if not questID or type(text) ~= "string" or text == "" then return nil end
    local lower = text:lower():gsub("^%d+%s*/%s*%d+%s+", "")
    local base
    for _, n in ipairs(objectiveNotes(questID)) do
        if lower:sub(1, #n.match) == n.match then base = n break end
    end
    for _, e in ipairs(ManualObjectivesByText[questID] or EMPTY) do
        if e.label and lower:sub(1, #e.match) == e.match and itemConditionMet(e) then
            local n = stepNotes[e]
            if not n or n.base ~= base then
                n = { match = e.match, note = e.label, tip = base and base.tip, base = base }
                stepNotes[e] = n
            end
            return n
        end
    end
    return base
end

-- 2026-11-29: turned in inside a dungeon? The instance ids its turn-in is
-- in (Catalog:GetEndpointDungeons), and where in there in words
-- (QuestDBManual.lua's TurnInNotes) - nil when it's turned in outside.
function Catalog:TurnInInside(questID, key)
    local list = questID and self:GetEndpointDungeons(questID, true)
    if not (list and list[1]) then return nil end
    if key then
        local hit = false
        for _, k in ipairs(list) do if k == key then hit = true end end
        if not hit then return nil end
    end
    return list, (QuestData.TurnInNotes or EMPTY)[questID]
end

function Catalog:TurnInNote(questID)
    return (QuestData.TurnInNotes or EMPTY)[questID]
end

-- 2026-12-01 (user, Gahz'ridian and Tanaris Field Sampling: "both of them
-- still put a single point on the map near where ever i am ... get rid of
-- that so there is no full zone quest clutter on the map", and "dont route
-- on auto unless the only quest are full zone"). True when every
-- unfinished objective has a `zone` note (QuestDBManual's ObjectiveNotes):
-- found all over a zone, so the game's marker for it is just the nearest
-- bit of the zone. The map then draws no pin for it, and auto-routing
-- takes it only when no other quest has somewhere to go.
function Catalog:IsZoneWide(questID, objectives)
    local any = false
    for _, o in ipairs(objectives or EMPTY) do
        if not o.finished then
            local n = self:ObjectiveNote(questID, o.text)
            if not (n and n.zone) then return false end
            any = true
        end
    end
    return any
end

-- 2026-11-20: the quest's first `hold` note, for a quest whose log lists
-- no objectives (QuestRouting.lua holds it the same way). nil if none.
function Catalog:QuestHoldNote(questID)
    if not questID then return nil end
    for _, n in ipairs(objectiveNotes(questID)) do
        if n.hold then return n end
    end
    return nil
end

-- " (craft or AH)" for an objective line, or "".
-- 2026-11-22 (user: "on the quest tracker can you include the drop rate
-- for quest items that drop from mobs (#%) after the item name in a
-- different color"). An objective line with its item's drop rate put
-- right after the item's name ("Undamaged Venom Sac (10%): 3/10"), or
-- the line unchanged when there's no rate. Rates: QuestDBDropRates.lua
-- (QuestieDB's Wowhead drop tables, median over the mobs that drop it).
local DROP_COLOR = "|cffff9933"
local dropCache = {}
-- 2026-11-22 (user: "if the drop rate is 100% like boss drop items and
-- stuff and unique ones dont show the drop rate %"): a sure drop says
-- nothing worth reading, so no rate is shown for it (shipped or recorded).
local SURE_DROP = 99.5
local TRUSTED_LOOTS, TRUSTED_RATIO = 20, 1.5
local function sureDrop(rate)
    local n = tonumber((tostring(rate):gsub("^~", "")))
    return n ~= nil and n >= SURE_DROP
end
function Catalog:WithDropRate(questID, text)
    if type(text) ~= "string" or text == "" then return text end
    local list = dropCache[questID]
    if list == nil then
        list = false
        local packed = QuestData.DropRates and QuestData.DropRates[questID]
        if packed then
            list = {}
            for name, rate in packed:gmatch("([^=;]+)=([^;]+)") do list[#list + 1] = { name, rate } end
        end
        dropCache[questID] = list
    end
    for _, e in ipairs(list or EMPTY) do
        local s, en = text:find(e[1], 1, true)
        if s then
            local rate = e[2]
            -- 2026-12-02 (QuestDataSuggestions.md item 7, option b): Forever
            -- often drops quest items far more than Wowhead says (Theradric
            -- Crystal Carving 78% in 32 corpses, Wowhead 6%). A recorded rate
            -- from TRUSTED_LOOTS corpses or more that's 1.5x off wins, "~".
            if Q.Collector and Q.Collector.DropRateFor then
                local seen, _, _, raw, loots = Q.Collector:DropRateFor(questID, text)
                local shipped = tonumber(rate)
                if seen and loots and loots >= TRUSTED_LOOTS and shipped and shipped > 0 and raw > 0
                   and (raw / shipped >= TRUSTED_RATIO or shipped / raw >= TRUSTED_RATIO) then
                    rate = seen
                end
            end
            if sureDrop(rate) then return text end
            return text:sub(1, en) .. " " .. DROP_COLOR .. "(" .. rate .. "%)|r" .. text:sub(en + 1)
        end
    end
    -- 2026-11-22: no shipped rate - the one recorded while questing
    -- (QuestCollector.lua), marked "~".
    local rate, at, en
    if Q.Collector then rate, at, en = Q.Collector:DropRateFor(questID, text) end
    if rate and not sureDrop(rate) then
        return text:sub(1, en) .. " " .. DROP_COLOR .. "(" .. rate .. "%)|r" .. text:sub(en + 1)
    end
    return text
end

-- 2026-12-01 (user, Tanaris Field Sampling: "lets track how many of the
-- unprocessed samples we have in our bags in the tracker"): a note with
-- `bagItem = id` (and `bagLabel`, "untested") also counts that item in
-- the bags: "(basilisks all over Tanaris, 5 untested)". The tracker draws
-- again on BAG_UPDATE (QuestItems.lua), so the count keeps up.
function Catalog:ObjectiveTag(questID, text)
    local n = self:ObjectiveNote(questID, text)
    if not n then return "" end
    local note = n.note
    if n.bagItem then
        note = ("%s, %d %s"):format(note, bagCount(n.bagItem), n.bagLabel or "in bags")
    end
    return (" |cff66ccff(%s)|r"):format(note)
end

-- 2026-11-18: the class a quest is meant for, when that isn't the
-- player's - a class quest someone shared with you (Ground to Keep, a
-- rogue quest). "Rogue", "Warrior or Paladin", ...; nil when the quest
-- is for every class or includes yours.
local CLASS_LABEL = {
    WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue",
    PRIEST = "Priest", DEATHKNIGHT = "Death Knight", SHAMAN = "Shaman", MAGE = "Mage",
    WARLOCK = "Warlock", MONK = "Monk", DRUID = "Druid",
}
function Catalog:OtherClassQuest(questID)
    local mask = RequiredClasses[questID]
    if not mask then return nil end
    local _, class = UnitClass("player")
    local mine = CLASS_BIT[class or ""]
    if mine and floor(mask / mine) % 2 == 1 then return nil end
    local names = {}
    for token, bit in pairs(CLASS_BIT) do
        if floor(mask / bit) % 2 == 1 then names[#names + 1] = CLASS_LABEL[token] or token end
    end
    if #names == 0 then return nil end
    table.sort(names)
    return table.concat(names, " or ")
end

-- The quest that must be turned in before this one is offered, if any,
-- as Carbonite's QuestPrev has it. Quest/QuestRules.lua is what decides
-- availability; it falls back to this for quests it has no rule for.
function Catalog:GetPrerequisite(questID)
    return Prev[questID]
end

-- 2026-11-18 (user request, from Carbonite: "Part 2 of 4" for chains).
-- part, total for a quest in a chain of two or more, else nil. Back
-- through the prerequisites (Prev), forward through the header's next
-- quest. Cached; a loop in the data can't run away (50 steps at most).
local chainCache = {}

-- 2026-11-19: hand-written chains (QuestDBManual.lua's ManualChains) come
-- first - the generated links miss most of WoW Forever's new chains
-- (Encroaching Twilight showed no part). A quest in two chains keeps the
-- first one's numbers.
local manualChain
local function manualChainPart(questID)
    if not manualChain then
        manualChain = {}
        for _, chain in ipairs(QuestData.ManualChains or EMPTY) do
            local steps = chain.steps or EMPTY
            for part, step in ipairs(steps) do
                local ids = type(step) == "table" and step or { step }
                for _, id in ipairs(ids) do
                    -- { part, total, chain } - the chain for GetChainDungeon.
                    if not manualChain[id] then manualChain[id] = { part, #steps, chain } end
                end
            end
        end
    end
    return manualChain[questID]
end

-- 2026-11-19 (user: "a lot of the riverglades quest that are part of
-- chains are not being flagged"): Tools/gen_quest_chains.py's chains from
-- QuestieDB's links (QuestDBChains.lua), counted per faction: "part/total",
-- or "A part/total|H part/total" where the factions' branches differ, an
-- "A" / "H" alone meaning one faction only.
local ChainData = QuestData.Chains or {}
local ChainNext = QuestData.ChainNext or {}
local function generatedChainPart(questID)
    local v = ChainData[questID]
    if not v then return nil end
    local horde = UnitFactionGroup and UnitFactionGroup("player") == "Horde"
    local want = horde and "H" or "A"
    for side, part, total in v:gmatch("([AH]?)(%d+)/(%d+)") do
        if side == "" or side == want then return tonumber(part), tonumber(total) end
    end
    return nil
end

function Catalog:GetChainPart(questID)
    local hit = chainCache[questID]
    if hit ~= nil then
        if hit == false then return nil end
        return hit[1], hit[2]
    end
    local manual = manualChainPart(questID)
    if manual then
        chainCache[questID] = manual
        return manual[1], manual[2]
    end
    if ChainData[questID] then
        local part, total = generatedChainPart(questID)
        chainCache[questID] = part and { part, total } or false
        return part, total
    end
    local before, id, seen = 0, questID, { [questID] = true }
    while Prev[id] and not seen[Prev[id]] and before < 50 do
        id = Prev[id]
        seen[id] = true
        before = before + 1
    end
    local after = 0
    id = questID
    while after < 50 do
        local h = self:GetHeader(id)
        local nextId = h and h.nextId
        if not nextId or nextId == 0 or seen[nextId] or not self.Quests[nextId] then break end
        id = nextId
        seen[id] = true
        after = after + 1
    end
    local total = before + 1 + after
    if total < 2 then
        chainCache[questID] = false
        return nil
    end
    chainCache[questID] = { before + 1, total }
    return before + 1, total
end

-- 2026-11-19 (user: "flag them as dungeon chains and the dungeon they go
-- to, treat all dungeon quests like this so they are easy to visually pick
-- out"). The dungeon a quest is done in: instance id, name - or nil. Found
-- from QuestDBManual's QuestDungeons, objectives inside an instance
-- (ObjectiveDungeons, or an objective row on the instance's own map), and
-- a pick-up or turn-in inside one.
local function instanceName(id)
    local packed = id and Instances[id]
    return packed and (strsplit("|", packed)) or nil
end

-- 2026-11-22 (user: the dungeon flag "shows different for different quest
-- on different loads"). Two causes, both fixed: answers were cached from
-- the first time a quest was drawn - often before the catalog had finished
-- loading - and kept for the session; and a quest with objectives in
-- several dungeons took whichever pairs() met first, which isn't the same
-- every load. Now nothing is cached until the catalog is ready, the caches
-- are emptied whenever it changes (QUEST_CATALOG_READY), and objectives
-- are looked at in index order.
local questDungeonCache, chainDungeonCache = {}, {}
EventBus:Subscribe("QUEST_CATALOG_READY", function()
    for k in pairs(questDungeonCache) do questDungeonCache[k] = nil end
    for k in pairs(chainDungeonCache) do chainDungeonCache[k] = nil end
end)

local function sortedIndexes(t)
    local list = {}
    for index in pairs(t or EMPTY) do
        if type(index) == "number" then list[#list + 1] = index end
    end
    table.sort(list)
    return list
end

function Catalog:GetQuestDungeon(questID)
    local hit = questDungeonCache[questID]
    if hit == nil then
        local found
        local inside = QuestDungeons[questID]
        if inside then found = tonumber(tostring(inside):match("%d+")) end
        local row = self.Quests[questID]
        if not found and row then
            local byIndex = objectiveDungeons(questID, row) or EMPTY
            for _, index in ipairs(sortedIndexes(byIndex)) do
                local list = byIndex[index]
                if list[1] then found = list[1]; break end
            end
        end
        if not found and row and type(row.Objectives) == "table" then
            for _, index in ipairs(sortedIndexes(row.Objectives)) do
                local geo = self:GetObjectiveGeo(questID, index)
                if geo and geo.dungeons and geo.dungeons[1] then found = geo.dungeons[1]; break end
            end
        end
        if not found and row then
            local ends = self:GetEndpointDungeons(questID, true) or self:GetEndpointDungeons(questID, false)
            found = ends and ends[1]
        end
        if found and not Instances[found] then found = nil end
        hit = found or false
        if self.Ready then questDungeonCache[questID] = hit end
    end
    if not hit then return nil end
    return hit, instanceName(hit)
end

-- The dungeon a quest's chain leads to, for a quest that isn't done in it
-- itself: instance id, name - or nil. The first dungeon quest further on
-- in its chain: QuestDBManual's ManualChains, else the rows' next quests.
function Catalog:GetChainDungeon(questID)
    local hit = chainDungeonCache[questID]
    if hit == nil then
        hit = false
        if not self:GetQuestDungeon(questID) then
            local manual = manualChainPart(questID)
            if manual then
                local steps = manual[3].steps or EMPTY
                for part = manual[1] + 1, #steps do
                    local step = steps[part]
                    for _, id in ipairs(type(step) == "table" and step or { step }) do
                        local d = self:GetQuestDungeon(id)
                        if d then hit = d; break end
                    end
                    if hit then break end
                end
            elseif ChainNext[questID] then
                -- The quests the chain leads on to, nearest first, on this
                -- faction's side (QuestDBChains.lua's ChainNext).
                local faction = UnitFactionGroup and UnitFactionGroup("player")
                local queue, seen, head = { questID }, { [questID] = true }, 1
                while queue[head] and head <= 200 and not hit do
                    for id in (ChainNext[queue[head]] or ""):gmatch("%d+") do
                        id = tonumber(id)
                        local h = not seen[id] and self:GetHeader(id)
                        if h and not ((h.side == 1 and faction == "Horde") or (h.side == 2 and faction == "Alliance")) then
                            seen[id] = true
                            local d = self:GetQuestDungeon(id)
                            if d then hit = d; break end
                            queue[#queue + 1] = id
                        end
                    end
                    head = head + 1
                end
            else
                local id, seen, n = questID, { [questID] = true }, 0
                while n < 50 do
                    local h = self:GetHeader(id)
                    local nextId = h and h.nextId
                    if not nextId or nextId == 0 or seen[nextId] or not self.Quests[nextId] then break end
                    id, n = nextId, n + 1
                    seen[id] = true
                    local d = self:GetQuestDungeon(id)
                    if d then hit = d; break end
                end
            end
        end
        if self.Ready then chainDungeonCache[questID] = hit end
    end
    if not hit then return nil end
    return hit, instanceName(hit)
end

-- 2026-11-28 (user: "after (part 3/3) add (part # in dungeon or #-# in
-- dungeon) ... the quest a lot of times have many steps after dungeon and can
-- seem more daunting than they are"): first, last - the parts of a quest's
-- chain, in GetChainPart's numbering, done inside a dungeon - or nil.
local dungeonPartsCache = {}
EventBus:Subscribe("QUEST_CATALOG_READY", function()
    for k in pairs(dungeonPartsCache) do dungeonPartsCache[k] = nil end
end)

function Catalog:GetChainDungeonParts(questID)
    local hit = dungeonPartsCache[questID]
    if hit == nil then
        hit = false
        local part, total = self:GetChainPart(questID)
        if part then
            local first, last
            local function mark(p, id)
                if p >= 1 and p <= total and self:GetQuestDungeon(id) then
                    if not first or p < first then first = p end
                    if not last or p > last then last = p end
                    return true
                end
            end
            local manual = manualChainPart(questID)
            if manual then
                for p, step in ipairs(manual[3].steps or EMPTY) do
                    for _, id in ipairs(type(step) == "table" and step or { step }) do
                        if mark(p, id) then break end
                    end
                end
            else
                -- Forward from this quest, this faction's way (ChainNext, else
                -- the header's next quest); only later parts matter here.
                local faction = UnitFactionGroup and UnitFactionGroup("player")
                local id, p, seen = questID, part, { [questID] = true }
                mark(p, id)
                while p < total do
                    local nextId
                    for n in (ChainNext[id] or ""):gmatch("%d+") do
                        n = tonumber(n)
                        local h = not seen[n] and self:GetHeader(n)
                        if h and not ((h.side == 1 and faction == "Horde") or (h.side == 2 and faction == "Alliance")) then
                            nextId = n
                            break
                        end
                    end
                    if not nextId then
                        local h = self:GetHeader(id)
                        local n = h and h.nextId
                        if n and n ~= 0 and not seen[n] and self.Quests[n] then nextId = n end
                    end
                    if not nextId then break end
                    id, p = nextId, p + 1
                    seen[id] = true
                    mark(p, id)
                end
            end
            if first then hit = { first, last } end
        end
        if self.Ready then dungeonPartsCache[questID] = hit end
    end
    if not hit then return nil end
    return hit[1], hit[2]
end
