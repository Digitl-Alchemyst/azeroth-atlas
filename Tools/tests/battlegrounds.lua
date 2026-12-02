-- Battleground maps (2026-11-24): classic battlegrounds are drawn on the
-- instance canvas from their own map, with the player placed on it.
local E = AzerothAtlas.Map
REAL_DISPLAYABLE = E.GetDisplayableMapForPlayer
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
E.MapInfo = E.MapInfo or {}; E.MapWorldInfo = E.MapWorldInfo or {}; E.MapZones = E.MapZones or {}
C_Map.GetMapWorldSize = nil
C_Map.GetMapArtLayerTextures = nil

local INST = { false, "none", 0 }
function IsInInstance() return INST[1], INST[2] end
function GetInstanceInfo() return "BG", INST[2], 0, "", 0, 0, false, INST[3] end

-- Outside an instance nothing is registered.
check("outdoors: WSG map not registered", E:RegisterInstanceMap(1460) == nil)
check("WSG not on any continent before", E:FindContinent(1460) == nil)

-- In Warsong Gulch.
INST = { true, "pvp", 489 }
local catalogScale = E.MapWorldInfo[1460] and E.MapWorldInfo[1460].Scale
check("WSG has a catalog row", catalogScale ~= nil)
check("pvp: not treated as a dungeon", E:ResolveDungeonMap(1460) == nil and E.DungeonFloors == nil)
check("pvp: registered on the instance canvas", E:RegisterInstanceMap(1460) == E.DUNGEON_CONT)
check("WSG now found", E:FindContinent(1460) == E.DUNGEON_CONT)
local w = E.MapWorldInfo[1460]
check("WSG keeps the catalog's size", w.Scale == catalogScale, w.Scale)
check("WSG flagged battleground and drawn as an area map", w.Battleground and E:GetAreaMapKind(1460) == "Dungeon")
check("WSG fallback tiles", w.FallbackTiles and w.FallbackTiles[1] == "Interface\\WorldMap\\WarsongGulch\\WarsongGulch1"
    and w.FallbackTiles[12] == "Interface\\WorldMap\\WarsongGulch\\WarsongGulch12", w.FallbackTiles and w.FallbackTiles[1])
local wx, wy = E:GetWorldPos(1460, 50, 50)
local info = E.MapInfo[E.DUNGEON_CONT]
check("WSG centre in world space", wx and math.abs(wx - (info.X + 50 * catalogScale)) < 1e-6, wx)
check("position map is the battleground's own", E:GetPositionMap(1460) == 1460)
E:RegisterInstanceMap(1460)
local n = 0
for _, id in ipairs(E.MapZones[E.DUNGEON_CONT]) do if id == 1460 then n = n + 1 end end
check("registering twice keeps one entry", n == 1, n)
check("size stays the catalog's on a second visit", E.MapWorldInfo[1460].Scale == catalogScale)

-- No art from the client: the old tiles after a few tries.
local drawn
E.DrawCustomFloor = function(_, mapId, winfo) drawn = { mapId, winfo } end
E.HideZoneTileFrames = function() end
E.Cont, E.MapId, E.ViewFloor, E.DungeonFloors = E.DUNGEON_CONT, 1460, nil, nil
E.AreaArtMapId, E.AreaArtRetryMapId = nil, nil
for _ = 1, 5 do
    if drawn then break end
    NOW = NOW + 2
    E:UpdateAreaMap()
end
check("no client art: old world-map tiles drawn", drawn and drawn[1] == 1460 and drawn[2].CustomArt
    and drawn[2].CustomArt.tiles == w.FallbackTiles)
check("tile floor still reads position from WSG's map", E:GetPositionMap(1460) == 1460)

-- Arena with a map the catalog doesn't have: default size, no tiles.
INST = { true, "arena", 9999 }
check("arena: registered", E:RegisterInstanceMap(424242) == E.DUNGEON_CONT)
check("arena: no fallback tiles", E.MapWorldInfo[424242].FallbackTiles == nil)

-- Map named before the game says "in an instance": a later tick retries.
for _, k in ipairs({ "RefreshServiceIcons", "RefreshQuestIcons", "RefreshGatherIcons", "IsBrowsing" }) do
    E[k] = function() return nil end
end
E.GetDisplayableMapForPlayer = function() return 1461 end
INST = { false, "none", 0 }
E.MapId, E.Cont = nil, nil
E:RefreshCurrentZone()
check("AB before instance info: no home yet", E.MapId == 1461 and E.Cont == nil, tostring(E.Cont))
INST = { true, "pvp", 529 }
E:RefreshCurrentZone()
check("AB once in the instance: on the canvas", E.MapId == 1461 and E.Cont == E.DUNGEON_CONT, tostring(E.Cont))

-- No position from the game: the game's own unit frame draws us, laid
-- over Arathi Basin's rectangle on the canvas.
local calls = {}
local function fakeFrame(kind)
    local f = { kind = kind, shown = true, strata = "MEDIUM" }
    local mt = { __index = function(_, k)
        if k:sub(1, 2) == "Nx" then return nil end
        return function(self, ...)
            calls[#calls + 1] = { kind, k, ... }
            if k == "GetFrameStrata" then return self.strata end
            if k == "SetFrameStrata" then self.strata = ... end
            if k == "GetFrameLevel" then return 5 end
            if k == "IsShown" then return self.shown end
            if k == "Show" then self.shown = true end
            if k == "Hide" then self.shown = false end
            if k == "SetPoint" then self.point = { ... } end
            if k == "SetSize" then self.size = { ... } end
            if k == "SetUiMapID" then self.mapId = ... end
            if k == "SetScale" then self.scale = ... end
            if k == "SetScript" then local name, fn = ...; local t = rawget(self, "scripts") or {}; rawset(self, "scripts", t); t[name] = fn end
            if k == "SetPinSize" then local unit, size = ...; local t = rawget(self, "pins") or {}; rawset(self, "pins", t); t[unit] = size end
        end
    end }
    return setmetatable(f, mt)
end
function CreateFrame(kind) return fakeFrame(kind) end
E.Frm = fakeFrame("content")
E.PlyrPosUnknown, E.PlyrCont, E.PlyrMapId = true, E.DUNGEON_CONT, 1461
E.ViewFloor, E.DungeonFloors = nil, nil
E.ScaleDraw, E.MapPosXDraw, E.MapPosYDraw, E.MapW, E.MapH = 2, 0, 0, 400, 300
E.UnitPosFrm = nil
E:UpdateUnitPositions()
local upf = E.UnitPosFrm
check("unit frame made", upf and upf.kind == "UnitPositionFrame")
check("set to Arathi Basin's map", upf and upf.mapId == 1461, upf and upf.mapId)
local _, zx, zy, zw, zh = E:GetWorldZoneInfo(E.DUNGEON_CONT, 1461)
local sc = upf and upf.scale
local function near(a, b) return a and b and math.abs(a - b) < 1e-6 end
check("fixed size, zoomed by scale", upf and upf.size and upf.size[1] == 1000 and near(upf.size[2], zh * 1000 / zw)
    and near(sc, 2 * zw / 1000), sc)
check("laid over AB's rectangle on screen", upf and upf.point and near(upf.point[4] * sc, zx * 2 + 200)
    and near(upf.point[5] * sc, -(zy * 2 + 150)), upf and upf.point and (upf.point[4] * sc .. "," .. upf.point[5] * sc))
local pinT = upf and rawget(upf, "pins")
check("dots stay 28 / 12 px on screen", pinT and near(pinT.player * sc, 28) and near(pinT.raid * sc, 12))
local sc2 = rawget(E.UnitPosClip, "scripts"); local onUpdate = sc2 and sc2.OnUpdate
local before = #calls
if onUpdate then onUpdate() end
local pins
for i = before + 1, #calls do if calls[i][1] == "UnitPositionFrame" and calls[i][2] == "UpdatePlayerPins" then pins = true end end
check("dots redrawn every frame", onUpdate and pins)
local nCalls = #calls
E:UpdateUnitPositions()
local resized
for i = nCalls + 1, #calls do
    local c = calls[i]
    if c[1] == "UnitPositionFrame" and (c[2] == "SetSize" or c[2] == "SetScale" or c[2] == "SetPoint" or c[2] == "SetPinSize") then resized = c[2] end
end
check("nothing changed: frame left alone", not resized, resized)
E.ScaleDraw = 3
E:UpdateUnitPositions()
check("zoom: scale follows, size doesn't", upf.size[1] == 1000 and near(upf.scale, 3 * zw / 1000))
check("clip frame shown", E.UnitPosClip.shown)
E.PlyrPosUnknown = nil
E:UpdateUnitPositions()
check("our own position known: game frame hidden", not E.UnitPosClip.shown and E.UnitPosShowing == nil)

-- 2026-11-24: Maraudon's outer caves - open world, and the game reports
-- the continent (/aatlas where: best map 1414 Kalimdor, 38.4, 58.0).
INST = { false, "none", 0 }
local function vec(x, y) return { GetXY = function() return x, y end } end
local saved = {}
for _, k in ipairs({ "GetBestMapForUnit", "GetMapInfo", "GetPlayerMapPosition", "GetMapInfoAtPosition",
    "GetWorldPosFromMapPos", "GetMapPosFromWorldPos" }) do saved[k] = C_Map[k] end
C_Map.GetBestMapForUnit = function() return 1414 end
C_Map.GetMapInfo = function(id) return id == 1414 and { mapType = 2 } or { mapType = 3 } end
C_Map.GetPlayerMapPosition = function(id) if id == 1414 then return vec(0.384, 0.58) end end
C_Map.GetMapInfoAtPosition = function(id, x, y) if id == 1414 then return { mapID = 1443 } end end
C_Map.GetWorldPosFromMapPos = function(id, p) return 1, vec(-1425, 2920) end
C_Map.GetMapPosFromWorldPos = function(inst, w, zone) if zone == 1443 then return 1443, vec(0.292, 0.626) end end
local MU = MapUtil
E.GetDisplayableMapForPlayer = REAL_DISPLAYABLE   -- stubbed by the Arathi Basin checks above
MapUtil = nil
-- The harness skips the engine's start-up, which fills the continents'
-- zone lists from NxMapData (Desolace is in Kalimdor's).
if not E:FindContinent(1443) then
    E.ContCnt = math.max(E.ContCnt or 0, 1)
    E.MapZones[1] = E.MapZones[1] or {}
    table.insert(E.MapZones[1], 1443)
end
check("continent reported: Desolace shown instead", E:GetDisplayableMapForPlayer() == 1443, E:GetDisplayableMapForPlayer())
local zp = E:PositionViaContinent(1443)
local zx, zy
if zp then zx, zy = zp:GetXY() end
check("continent reported: placed on Desolace from the continent", zx == 0.292 and zy == 0.626, zx)
INST = { true, "party", 349 }
check("in an instance: no stand-in", E:GetDisplayableMapForPlayer() ~= 1443)
INST = { false, "none", 0 }
C_Map.GetBestMapForUnit = function() return 1443 end
check("a zone reported: left alone", E:GetDisplayableMapForPlayer() == 1443 and E.ContinentZone == nil)
for k, v in pairs(saved) do C_Map[k] = v end
MapUtil = MU

-- 2026-11-29 (user: "how dungeon maps zoom in a little when you go in,
-- make that happen when we enter a city"): into a city zooms in from the
-- zoom you had; out of it gives that zoom back.
do
    -- (this suite doesn't load ZoomController: a stand-in)
    AzerothAtlas.Modules.Map.ZoomController = AzerothAtlas.Modules.Map.ZoomController or {}
    local ZC = AzerothAtlas.Modules.Map.ZoomController
    AzerothAtlas.db = AzerothAtlas.db or { profile = {} }
    AzerothAtlas.db.profile = AzerothAtlas.db.profile or {}
    local realMove = ZC and ZC.Move
    local moved
    ZC.Move = function(_, x, y, scale) moved = scale end
    INST = { false, "none", 0 }
    for _, k in ipairs({ "RefreshServiceIcons", "RefreshQuestIcons", "RefreshGatherIcons", "IsBrowsing" }) do
        E[k] = function() return nil end
    end
    E.MapW, E.MapH, E.Scale = 313, 161, 2.86
    E.ScaleBeforeCity, E.ScaleBeforeDungeon = nil, nil
    E.GetDisplayableMapForPlayer = function() return 1412 end   -- Mulgore
    E.MapId = nil
    E:RefreshCurrentZone()
    E.GetDisplayableMapForPlayer = function() return 1456 end   -- Thunder Bluff
    E:RefreshCurrentZone()
    check("into a city: zoomed in", moved and moved > 2.86, moved)
    check("into a city: two clicks by default", moved and math.abs(moved - E.CityOpenScale(2.86, 2)) < 1e-6, moved)
    E.Scale = moved
    E.GetDisplayableMapForPlayer = function() return 1412 end
    E:RefreshCurrentZone()
    check("out of the city: the zoom you had", moved == 2.86, moved)
    AzerothAtlas.db.profile.CityMapZoom = 0
    moved = "unset"
    E.GetDisplayableMapForPlayer = function() return 1456 end
    E:RefreshCurrentZone()
    check("city zoom off: left alone", moved == nil, tostring(moved))
    AzerothAtlas.db.profile.CityMapZoom = nil
    ZC.Move = realMove
end

print(("%d passed, %d failed"):format(pass, fail))
