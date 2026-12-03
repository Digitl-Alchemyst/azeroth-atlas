-- Azeroth Atlas | Map/GatherRecorder.lua
---------------------------------------------------------------------------------------
-- Recording the nodes you gather (as Carbonite does): every herb, ore or
-- treasure you pick builds your own database beside the shipped one; each
-- kind can be cleared separately.
--
-- How a gather is seen (as GatherMate2 does it): casting Herb Gathering,
-- Mining or Opening fires UNIT_SPELLCAST_SENT with the node's name as the
-- target ("Peacebloom", "Copper Vein", "Battered Chest"); when that cast
-- succeeds, the node is stored where you stand. Fishing pools aren't
-- recorded (a fishing cast names no target). Opening is also cast on doors
-- and quest objects, so a treasure is kept only when GatherNodeInfo knows
-- its name.
--
-- Stored account-wide, in the shipped data's own shape and coordinates:
--   db.global.GatheredNodes[kind][mapId][coord] = nodeID
-- kind "Herb" / "Mine" / "Treasure" / "Other", nodeID from GatherNodeInfo
-- by name (or the name itself when unknown). A node within 10 yards of one already
-- recorded of the same kind replaces it. MinimapEngine's
-- CollectGatherZoneNodes draws these with the shipped ones ("You gathered
-- here" in the tooltip). Settings > Map, "Gathered nodes": record on / off
-- (profile.RecordGathering) and a clear button per kind.
--
-- Importing (Recorder:Import): a one-off copy, so GatherMate2 needn't stay
-- enabled (it caused a taint popup). Takes GatherMate2_Data's tables when
-- that load-on-demand addon is installed, plus the nodes GatherMate2 has
-- recorded itself, into db.global.GatherImport (the shipped
-- Map/Data/Gather* shape). Drawn alongside the shipped tables; import again
-- to pick up newer data; "Remove" goes back to the shipped data alone.
--
-- Neither is where the database lives: the shipped tables are. Both are a
-- player's own top-up between releases, and
-- Tools/one_off_imports/merge_gathermate_data.py builds them into the
-- shipped tables (it reads these saved tables) for everyone.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local Recorder = {}
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}
AzerothAtlas.Modules.Map.GatherRecorder = Recorder

local SAME_NODE_YARDS = 10
-- The gathering spells' base IDs; their names (any rank) are compared.
-- "Opening" is Treasure's spell and Other's too (a Bloodpetal Sprout is
-- opened like a chest): the node's name decides which (Record).
local SPELL_KIND = { [2366] = "Herb", [2575] = "Mine", [3365] = "Treasure" }
Recorder.KINDS = { "Herb", "Mine", "Treasure", "Other" }
Recorder.KIND_LABEL = { Herb = "herbs", Mine = "mining nodes", Treasure = "treasure", Other = "other gathering nodes" }

-- Saved data from before Other was split from Treasure (2026-12-02) keeps
-- Other's ids under Treasure: move them, once per session (cheap, and a
-- file restored from an older backup gets the same treatment).
local function OtherIDs()
    local info = _G.AzerothAtlasGatherNodeInfo
    return info and info.Other or {}
end

local function splitOther(byKind)
    local from = byKind and byKind.Treasure
    if type(from) ~= "table" then return 0 end
    local other, moved = OtherIDs(), 0
    for mapId, nodes in pairs(from) do
        if type(nodes) == "table" then
            for coord, nodeID in pairs(nodes) do
                if other[nodeID] then
                    byKind.Other = byKind.Other or {}
                    byKind.Other[mapId] = byKind.Other[mapId] or {}
                    byKind.Other[mapId][coord] = nodeID
                    nodes[coord] = nil
                    moved = moved + 1
                end
            end
            if next(nodes) == nil then from[mapId] = nil end
        end
    end
    return moved
end

local migrated = false
local function migrate()
    if migrated then return end
    local db = AzerothAtlas.db
    if not (db and db.global) then return end
    migrated = true
    splitOther(db.global.GatheredNodes)
    local imp = db.global.GatherImport
    if imp and imp.nodes then
        local n = splitOther(imp.nodes)
        if n > 0 and imp.counts then
            imp.counts.Treasure = math.max(0, (imp.counts.Treasure or 0) - n)
            imp.counts.Other = (imp.counts.Other or 0) + n
        end
    end
end
Recorder.SplitOther = splitOther

local kindBySpellName

local function spellName(id)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
end

local function kindFor(spellID)
    if not kindBySpellName then
        kindBySpellName = {}
        for id, kind in pairs(SPELL_KIND) do
            local n = spellName(id)
            if n then kindBySpellName[n] = kind end
        end
    end
    local n = spellID and spellName(spellID)
    return n and kindBySpellName[n]
end

function Recorder:Store()
    local db = AzerothAtlas.db
    if not db then return nil end
    migrate()
    db.global.GatheredNodes = db.global.GatheredNodes or {}
    return db.global.GatheredNodes
end

-- The recorded nodes of one kind on one map (nil when none).
function Recorder:Nodes(kind, mapId)
    local db = AzerothAtlas.db
    migrate()
    local all = db and db.global.GatheredNodes
    return all and all[kind] and all[kind][mapId]
end

function Recorder:Count(kind)
    migrate()
    local db = AzerothAtlas.db
    local t = db and db.global.GatheredNodes and db.global.GatheredNodes[kind]
    local n = 0
    for _, nodes in pairs(t or {}) do
        for _ in pairs(nodes) do n = n + 1 end
    end
    return n
end

function Recorder:Clear(kind)
    local all = self:Store()
    if all then all[kind] = nil end
    self:Changed()
end

function Recorder:Changed()
    local E = AzerothAtlas.Modules.Map.MinimapEngine
    if E and E.RefreshGatherIcons then E:RefreshGatherIcons() end
end

local function encode(x, y)
    return math.floor(x * 10000 + .5) * 1000000 + math.floor(y * 10000 + .5) * 100
end

local function decode(coord)
    return math.floor(coord / 1000000) / 10000, math.floor(coord % 1000000 / 100) / 10000
end

local nameToID

local function nodeIDFor(kind, name)
    if not nameToID then
        nameToID = {}
        for k, list in pairs(_G.AzerothAtlasGatherNodeInfo or {}) do
            nameToID[k] = {}
            for id, info in pairs(list) do
                if info.name then nameToID[k][info.name:lower()] = id end
                -- Other names it's gathered under ("Wilted Peacebloom"), as
                -- GatherMate2 counts them.
                for _, v in ipairs(info.variants or {}) do nameToID[k][v:lower()] = id end
            end
        end
    end
    return (nameToID[kind] and nameToID[kind][name:lower()]) or name
end
Recorder.NodeIDFor = nodeIDFor

function Recorder:Record(kind, name)
    local db = AzerothAtlas.db
    if not db or db.profile.RecordGathering == false then return end
    local E = AzerothAtlas.Modules.Map.MinimapEngine
    local map = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not map or not E then return end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or not pos then return end
    local x, y = pos:GetXY()
    if not x or (x == 0 and y == 0) then return end
    map = E:CanonicalizeMapID(map) or map
    local id = nodeIDFor(kind, name)
    -- "Opening" is also cast on doors, quest objects and lockboxes: it's
    -- only kept when the node list knows the name, as a treasure or as
    -- one of Other's.
    if kind == "Treasure" and type(id) ~= "number" then
        id = nodeIDFor("Other", name)
        if type(id) ~= "number" then return end
        kind = "Other"
    end

    local all = self:Store()
    all[kind] = all[kind] or {}
    local nodes = all[kind][map] or {}
    all[kind][map] = nodes

    -- The same node gathered again (it respawns in about the same spot):
    -- move it rather than add a second.
    local wx, wy = E:GetWorldPos(map, x * 100, y * 100)
    if wx then
        local range = (SAME_NODE_YARDS / 4.575) ^ 2
        for coord in pairs(nodes) do
            local ox, oy = decode(coord)
            local ax, ay = E:GetWorldPos(map, ox * 100, oy * 100)
            if ax and (ax - wx) ^ 2 + (ay - wy) ^ 2 <= range then
                nodes[coord] = nil
            end
        end
    end
    nodes[encode(x, y)] = id
    if E.MapId == map then self:Changed() end
end

---------------------------------------------------------------------------------------
-- Import from GatherMate2_Data
---------------------------------------------------------------------------------------

local IMPORT_TABLES = {
    Herb = "GatherMateData2HerbDB",
    Mine = "GatherMateData2MineDB",
    Fish = "GatherMateData2FishDB",
    Treasure = "GatherMateData2TreasureDB",
}

-- GatherMate2's own recorded nodes (its SavedVariables). 1.52.7 keeps
-- every WoW Forever zone in these base tables: its per-expansion
-- storage addons (GatherMate2Storage_*) only load on retail.
local OWN_TABLES = {
    Herb = "GatherMate2HerbDB",
    Mine = "GatherMate2MineDB",
    Fish = "GatherMate2FishDB",
    Treasure = "GatherMate2TreasureDB",
}

-- Adds every node of src ({ [mapId] = { [coord] = nodeID } }) to into;
-- returns how many. Only plain map ids and numeric coords are copied, so
-- nothing GatherMate2 keeps alongside (metadata) comes along.
local function copyNodes(src, into)
    local n = 0
    if type(src) ~= "table" then return 0 end
    for mapId, list in pairs(src) do
        if type(mapId) == "number" and type(list) == "table" then
            local t = into[mapId] or {}
            for coord, nodeID in pairs(list) do
                if type(coord) == "number" and nodeID ~= nil then
                    if t[coord] == nil then n = n + 1 end
                    t[coord] = nodeID
                end
            end
            if next(t) then into[mapId] = t end
        end
    end
    return n
end

-- The imported table for one kind (nil = use the shipped data).
function Recorder:Imported(kind)
    migrate()
    local db = AzerothAtlas.db
    local imp = db and db.global.GatherImport
    return imp and imp.nodes and imp.nodes[kind]
end

function Recorder:ImportInfo()
    migrate()
    local db = AzerothAtlas.db
    return db and db.global.GatherImport
end

local function addonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
    return IsAddOnLoaded and IsAddOnLoaded(name)
end

local function loadAddon(name)
    if C_AddOns and C_AddOns.LoadAddOn then return C_AddOns.LoadAddOn(name) end
    return LoadAddOn(name)
end

-- Returns true, or false and a message to show. Takes GatherMate2_Data's
-- nodes when it's installed (a separate download), plus GatherMate2's own
-- recorded nodes (its SavedVariables, which win on the same spot).
function Recorder:Import()
    if not addonLoaded("GatherMate2") then
        return false, "GatherMate2 isn't running. Enable GatherMate2 (and GatherMate2_Data, if you have it) "
            .. "in the AddOns list, reload, and import again - afterwards you can disable them."
    end
    local haveData = addonLoaded("GatherMate2_Data")
    if not haveData then haveData = loadAddon("GatherMate2_Data") and true or false end

    local nodes, counts, total = {}, {}, 0
    local fromData, fromOwn = 0, 0
    for kind in pairs(IMPORT_TABLES) do
        local copy = {}
        local a = haveData and copyNodes(_G[IMPORT_TABLES[kind]], copy) or 0
        local b = copyNodes(_G[OWN_TABLES[kind]], copy)
        local n = 0
        for _, list in pairs(copy) do
            for _ in pairs(list) do n = n + 1 end
        end
        -- A kind neither has anything for (GatherMate2_Data's fishing
        -- list is empty) keeps the shipped data.
        if n > 0 then nodes[kind] = copy end
        counts[kind] = n
        total = total + n
        fromData, fromOwn = fromData + a, fromOwn + b
    end
    -- GatherMate2 keeps Other's nodes with its treasure.
    local moved = splitOther(nodes)
    if moved > 0 then
        counts.Treasure = counts.Treasure - moved
        counts.Other = moved
        if next(nodes.Treasure) == nil then nodes.Treasure = nil end
    end
    if total == 0 then
        if haveData then
            return false, "GatherMate2 and GatherMate2_Data had no nodes in them."
        end
        return false, "GatherMate2 hasn't recorded any nodes yet, and GatherMate2_Data isn't installed "
            .. "(it's a separate download from GatherMate2). Install it, or gather with GatherMate2 running, then import again."
    end

    local version
    local AceAddon = LibStub and LibStub("AceAddon-3.0", true)
    local data = haveData and AceAddon and AceAddon:GetAddon("GatherMate2_Data", true)
    version = data and data.generatedVersion
    AzerothAtlas.db.global.GatherImport = {
        nodes = nodes, counts = counts, version = version, when = time(),
        sources = { data = haveData and fromData or nil, own = fromOwn },
    }
    self:Changed()
    local from = haveData and "GatherMate2_Data and GatherMate2's own recordings"
        or "GatherMate2's own recordings (GatherMate2_Data isn't installed - it's a separate download with far more nodes)"
    return true, ("Imported %d herbs, %d mining nodes, %d fishing pools, %d treasures and %d other nodes from %s. "
        .. "You can disable GatherMate2 now."):format(counts.Herb or 0, counts.Mine or 0, counts.Fish or 0,
        counts.Treasure or 0, counts.Other or 0, from)
end

function Recorder:RemoveImport()
    local db = AzerothAtlas.db
    if db then db.global.GatherImport = nil end
    self:Changed()
end

---------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------

local pending = {}   -- [castGUID] = { kind, name }

local events = CreateFrame("Frame")
events:RegisterEvent("UNIT_SPELLCAST_SENT")
events:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
events:RegisterEvent("UNIT_SPELLCAST_FAILED")
events:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
events:SetScript("OnEvent", function(_, event, unit, a2, a3, a4)
    -- Secret values can't be compared or used as keys.
    if issecretvalue and (issecretvalue(unit) or issecretvalue(a2) or issecretvalue(a3) or issecretvalue(a4)) then
        return
    end
    if unit ~= "player" then return end
    if event == "UNIT_SPELLCAST_SENT" then
        -- (unit, target, castGUID, spellID)
        local kind = kindFor(a4)
        if kind and type(a2) == "string" and a2 ~= "" and a3 then
            pending[a3] = { kind = kind, name = a2 }
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        -- (unit, castGUID, spellID)
        local p = a2 and pending[a2]
        if p then
            pending[a2] = nil
            local ok, err = pcall(Recorder.Record, Recorder, p.kind, p.name)
            if not ok then AzerothAtlas.Core.Logger:Get("Map"):error("recording a node failed: %s", tostring(err)) end
        end
    elseif a2 then
        pending[a2] = nil
    end
end)
