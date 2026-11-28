-- Azeroth Atlas | Map/GatherRecorder.lua
---------------------------------------------------------------------------------------
-- Recording the nodes you gather (2026-11-18, user request, from
-- Carbonite: "Saves every herb, ore or other node you pick, building
-- your own database alongside the shipped one. You can delete each
-- type separately").
--
-- How a gather is seen (the way GatherMate2 does it): casting Herb
-- Gathering, Mining or Opening fires UNIT_SPELLCAST_SENT with the
-- node's name as the target ("Peacebloom", "Copper Vein", "Battered
-- Chest"); when that same cast succeeds, the node is stored where you
-- stand. Fishing pools aren't recorded - a fishing cast names no target.
-- Opening is also cast on doors and quest objects, so a treasure is
-- only kept when its name is one GatherNodeInfo knows.
--
-- Stored account-wide (every character adds to the same map), in the
-- shipped data's own shape and coordinate encoding:
--   db.global.GatheredNodes[kind][mapId][coord] = nodeID
-- kind "Herb" / "Mine" / "Treasure", nodeID from GatherNodeInfo by name
-- (or the name itself when the shipped list doesn't know it). A node
-- within 10 yards of one you already recorded of the same kind
-- replaces it rather than adding another. MinimapEngine's
-- CollectGatherZoneNodes draws these alongside the shipped ones, with
-- "You gathered here" in the tooltip.
-- Settings > Map, "Gathered nodes": record on / off (profile.
-- RecordGathering) and a clear button per kind.
--
-- Importing from GatherMate2_Data (2026-11-18, user request, from
-- Carbonite): GatherMate2_Data is a load-on-demand addon that only
-- loads alongside GatherMate2 - the addon we stopped depending on
-- because of its taint popup. So the import is one-off: with both
-- enabled, Settings > Map > "Import from GatherMate2_Data" loads it and
-- copies its herb / mining / fishing / treasure tables into
-- db.global.GatherImport (same shape as the shipped Map/Data/Gather*
-- files, which came from it). From then on those are drawn with the
-- shipped tables (they replaced them until 2026-11-25) - GatherMate2 can be disabled again, and a newer
-- GatherMate2_Data is picked up by importing again. "Remove" goes back
-- to the shipped data.
--
-- 2026-11-25: GatherMate2 is now Nevcairiel's 1.52.7, one build for
-- retail and WoW Forever (replacing the classic one). GatherMate2_Data no
-- longer comes with it, so the import also takes GatherMate2's own
-- recorded nodes (Recorder:Import), and node names now match GatherMate2's
-- variants and its Forever-only nodes (GatherNodeInfo.lua).
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local Recorder = {}
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}
AzerothAtlas.Modules.Map.GatherRecorder = Recorder

local SAME_NODE_YARDS = 10
-- The gathering spells' base IDs; their names (any rank) are compared.
local SPELL_KIND = { [2366] = "Herb", [2575] = "Mine", [3365] = "Treasure" }
Recorder.KINDS = { "Herb", "Mine", "Treasure" }
Recorder.KIND_LABEL = { Herb = "herbs", Mine = "mining nodes", Treasure = "treasure" }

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
    db.global.GatheredNodes = db.global.GatheredNodes or {}
    return db.global.GatheredNodes
end

-- The recorded nodes of one kind on one map (nil when none).
function Recorder:Nodes(kind, mapId)
    local db = AzerothAtlas.db
    local all = db and db.global.GatheredNodes
    return all and all[kind] and all[kind][mapId]
end

function Recorder:Count(kind)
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
                -- 2026-11-25: other names it's gathered under ("Wilted
                -- Peacebloom"), as GatherMate2 1.52.7 counts them.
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
    -- "Opening" is also cast on doors, quest objects and lockboxes: a
    -- treasure is only kept when it's one the shipped list knows.
    if kind == "Treasure" and type(id) ~= "number" then return end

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
    local db = AzerothAtlas.db
    local imp = db and db.global.GatherImport
    return imp and imp.nodes and imp.nodes[kind]
end

function Recorder:ImportInfo()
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

-- Returns true, or false and a message to show.
-- 2026-11-25: GatherMate2 1.52.7 (one build for retail and WoW Forever)
-- comes without GatherMate2_Data, which is a separate download. The
-- import now takes GatherMate2_Data's nodes when it's installed, plus
-- the nodes GatherMate2 has recorded itself (its own SavedVariables,
-- which win on the same spot), so it works with either.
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
    return true, ("Imported %d herbs, %d mining nodes, %d fishing pools and %d treasures from %s. "
        .. "You can disable GatherMate2 now."):format(counts.Herb or 0, counts.Mine or 0, counts.Fish or 0,
        counts.Treasure or 0, from)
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
    -- 2026-11-22: "secret" values can't be compared or used as keys (error
    -- log: "attempt to compare local 'a2' (a secret string value)").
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
