local E = AzerothAtlas.Map
local C = AzerothAtlas.Modules.Quest.Catalog
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
E.MapInfo = E.MapInfo or {}; E.MapWorldInfo = E.MapWorldInfo or {}; E.MapZones = E.MapZones or {}
C_Map.GetMapWorldSize = nil

-- Floors -------------------------------------------------------------------
local zf = E:BuildDungeonFloors(209, nil)
check("ZF: one floor", zf and #zf == 1, zf and #zf)
local s = zf and zf[1].spec
check("ZF: drawn from FDJ's ZulFarrakMap picture", s and s.path and s.path:find("ZulFarrakMap"), s and (s.path or (s.tiles and "tiles")))
check("ZF: keeps the game's map id for rooms / Leatrix", s and s.clientMap == 219, s and s.clientMap)
check("ZF: FDJ name for its boss pins", s and s.fdjName == "Zul'Farrak" and s.fdjFloor == 1)
for _, d in ipairs({ { 349, "Maraudon", 2 }, { 70, "Uldaman", 2 } }) do
    local f = E:BuildDungeonFloors(d[1], nil)
    check(d[2] .. ": " .. d[3] .. " tile floors", f and #f == d[3] and f[1].spec.tiles and f[2].spec.tiles, f and #f)
    check(d[2] .. ": level 1 tiles path", f and f[1].spec.tiles[1]:find(d[2] .. "\\" .. d[2] .. "1_1", 1, true), f and f[1].spec.tiles[1])
end
local kd = E:BuildDungeonFloors(3039, nil)
check("Krol'dok: FDJ picture", kd and kd[1].spec.path and kd[1].spec.path:find("KroldokMap"))

-- Level switching while browsing (2 -> 1 used to show nothing) --------------
local moves = {}
AzerothAtlas.Modules.Map.ZoomController = { Move = function(_, x, y, sc) moves[#moves + 1] = { x, y, sc } end }
E.MapW, E.MapH = 800, 600
E.PlyrX, E.PlyrY, E.PlyrPosUnknown = 123456, 654321, nil     -- outdoors, far away
E.BrowseInstance = 349
function IsInInstance() return false end
E.DungeonKey = nil
E:ResolveDungeonMap(nil)
E.Cont = E.DUNGEON_CONT
check("browse Maraudon: 2 floors", E.DungeonFloors and #E.DungeonFloors == 2)
E:SetViewFloor(2)
local m2 = moves[#moves]
E:SetViewFloor(1)
local m1 = moves[#moves]
local _, x1, y1, w1, h1 = E:GetWorldZoneInfo(E.DUNGEON_CONT, E.DungeonFloors[1].mapId)
check("2 -> 1: moved again", #moves == 2, #moves)
check("2 -> 1: centred on level 1, not the player outdoors",
    m1 and math.abs(m1[1] - (x1 + w1 / 2)) < 1e-6 and math.abs(m1[2] - (y1 + h1 / 2)) < 1e-6,
    m1 and (m1[1] .. "," .. m1[2]))
check("2 -> 1: zoomed to fit", m1 and m1[3] ~= nil)
check("level 1 shown", E:GetViewFloorIndex() == 1 and E:GetViewMapId() == E.DungeonFloors[1].mapId)
E:SetViewFloor(2); E:SetViewFloor(1); E:SetViewFloor(2); E:SetViewFloor(1)
check("1/2 back and forth: always level centres", moves[#moves][1] == m1[1] and moves[#moves - 1][1] == m2[1])
E.BrowseInstance = nil

-- Inside, on a known level, going back to it still follows the player.
E.DungeonFloors = { { mapId = 280 }, { mapId = 281 } }
E.MapWorldInfo[280] = { X = 0, Y = 0, Scale = 1 }; E.MapWorldInfo[281] = { X = 0, Y = 0, Scale = 1 }
E.MapInfo[E.DUNGEON_CONT] = E.MapInfo[E.DUNGEON_CONT] or { X = 0, Y = 0 }
E.PlayerFloor, E.ViewFloor, E.PlyrX, E.PlyrY = 1, nil, 42, 43
E:SetViewFloor(2); E:SetViewFloor(nil)
check("inside on level 1: back to level 1 follows the player", moves[#moves][1] == 42 and moves[#moves][2] == 43)
E.PlayerFloor = nil

-- Browse list ------------------------------------------------------------------
local list = E:GetBrowseDungeons()
local names, byId = {}, {}
for _, d in ipairs(list) do names[d.name] = (names[d.name] or 0) + 1; byId[d.id] = d.name end
check("one Uldaman in the dungeon list", names["Uldaman"] == 1, names["Uldaman"])
check("instance 230 is Blackrock Depths", byId[230] == "Blackrock Depths", byId[230])
check("instance 70 is Uldaman", byId[70] == "Uldaman", byId[70])
local dupes = {}
for n, c in pairs(names) do if c > 1 then dupes[#dupes + 1] = n .. " x" .. c end end
check("no duplicate names", #dupes == 0, table.concat(dupes, ", "))

-- 2026-12-07 (user: "seperate on the map system lower and upper black rock
-- spire too, keep the bosses and quest respective to each one. but have it
-- on the map dungeon select as blackrock spire (upper) or (lower) so they
-- are together on the list").
do
    local at = {}
    for n, d in ipairs(list) do at[d.name] = { n = n, d = d } end
    local lo, up = at["Blackrock Spire (Lower)"], at["Blackrock Spire (Upper)"]
    check("Blackrock Spire: (Lower) and (Upper) in the dungeon list, side by side", lo and up and up.n == lo.n + 1
        and lo.d.id == 229 and up.d.id == 229 and lo.d.wing == 1 and up.d.wing == 2)
    check("Blackrock Spire: no plain entry for it", names["Blackrock Spire"] == nil and byId[229] ~= "Blackrock Spire")
    local function open(wing)
        E:BrowseTo("dungeon", 229, wing == 2 and "Blackrock Spire (Upper)" or "Blackrock Spire (Lower)", wing)
        E:ResolveDungeonMap(nil)
        E.Cont = E.DUNGEON_CONT
        return E:GetViewFloorIndex()
    end
    local i = open(2)
    local wing, a, b = E:FloorWing(i)
    local f = E.DungeonFloors[i]
    check("Blackrock Spire (Upper): opens on its first level, a tile level", wing == 2 and i == a and f and f.tile,
        tostring(i) .. " " .. tostring(a) .. "-" .. tostring(b))
    check("...three levels", b and a and b - a + 1 == 3, tostring(a) .. "-" .. tostring(b))
    E:StepViewFloor(-1)
    check("...the arrows don't go back into Lower", E:GetViewFloorIndex() == i, E:GetViewFloorIndex())
    E:StepViewFloor(1)
    check("...but on through its own", E:GetViewFloorIndex() == i + 1, E:GetViewFloorIndex())
    i = open(1)
    wing, a, b = E:FloorWing(i)
    check("Blackrock Spire (Lower): opens on level 1, the game's six levels", i == 1 and wing == 1 and a == 1 and b == 6
        and not E.DungeonFloors[b].tile and E.DungeonFloors[b + 1].tile, tostring(a) .. "-" .. tostring(b))
    E.ViewFloor = b
    E:StepViewFloor(1)
    check("...the arrows stop at its last level", E:GetViewFloorIndex() == b, E:GetViewFloorIndex())
    local _, sa, sb = (function() E:BrowseTo("dungeon", 230, "Blackrock Depths"); E:ResolveDungeonMap(nil)
        E.Cont = E.DUNGEON_CONT; return E:FloorWing() end)()
    check("Blackrock Depths: not split, all its levels", sa == 1 and sb == #E.DungeonFloors and E.BrowseWing == nil)
    E:StopBrowse()
end

-- 2026-11-29 (user: "default zoom on dungeon maps should be + 3 ticks of
-- our button in"): the user's Sunken Temple window fit at 7.00; three "+"
-- clicks (6 scroll steps of x1.3) in is ~33.8.
do
    local fit = 7.0
    local zw = 313.5555 / (fit / .9)
    local sc = E.DungeonOpenScale(313.5555, 1000, zw, zw)
    check("dungeon opens 3 clicks in from fit", math.abs(sc - fit * 1.3 ^ 6) < 0.01, tostring(sc))
end

print(("%d passed, %d failed"):format(pass, fail))
