-- Cave and mine maps (2026-11-24, issue #3): Blizzard's microdungeon maps
-- laid over the zone when the player is inside one.
local E = AzerothAtlas.Map
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end

-- The generated data.
local caves = AzerothAtlas.CaveMaps
check("cave data loaded", type(caves) == "table" and #caves >= 35, caves and #caves)
local byId, badShape, noZone = {}, nil, nil
for _, c in ipairs(caves or {}) do
    byId[c.id] = c
    if not (c.l < c.r and c.t < c.b and c.art:match("%d$")) then badShape = c.id end
    if not (E.MapWorldInfo and E.MapWorldInfo[c.zone]) then noZone = c.id end
    -- Blizzard sizes these to the 1002x668 art: 3:2 in yards.
end
check("every cave has a rectangle and an art path", badShape == nil, badShape)
check("every cave's zone is in the map catalog", noZone == nil, noZone)
local orange, purple = byId[67], byId[68]
check("Maraudon's two outer maps, in Desolace", orange and purple and orange.zone == 1443 and purple.zone == 1443)
local function inside(c, x, y) return c and x >= c.l and x <= c.r and y >= c.t and y <= c.b end
-- /aatlas where in game: the cave entrance 29.2, 62.6; outside the purple portal 30.1, 54.6.
check("entrance reading is in both", inside(orange, 29.2, 62.6) and inside(purple, 29.2, 62.6))
check("purple-portal reading only in the purple side", inside(purple, 30.1, 54.6) and not inside(orange, 30.1, 54.6))
local pp = purple and purple.portals and purple.portals[1]
check("purple portal marked where the user stood", pp and math.abs(pp[2] - 30.1) < 0.3 and math.abs(pp[3] - 54.6) < 0.3
    and pp[1]:find("purple"), pp and (pp[2] .. "," .. pp[3]))
local op = orange and orange.portals and orange.portals[1]
check("orange portal marked, tinted orange", op and op[1]:find("orange") and op[4] == 1 and op[5] == 0.6)
local wc
for _, c in ipairs(caves) do if c.name == "Wailing Caverns" then wc = c end end
check("Wailing Caverns in the Barrens, around its entrance", wc and wc.zone == 1413 and inside(wc, 46.0, 36.3))
local dm
for _, c in ipairs(caves) do if c.name == "The Deadmines" then dm = c end end
check("Deadmines cave around its Westfall entrance", dm and inside(dm, 42.56, 71.72))

-- Picking the cave. Desolace as the only zone, 1002 x 668 engine units.
local INDOORS, INST = true, false
function IsIndoors() return INDOORS end
function IsInInstance() return INST, INST and "party" or "none" end
E.FindContinent = function(_, z) return z == 1443 and 1 or nil end
E.GetWorldZoneInfo = function(_, c, z) if c == 1 and z == 1443 then return 1443, 0, 0, 1002, 668 end return nil, 0, 0, 1002, 668 end
E.CaveRectCache, E.CaveList, E.CaveShown, E.CaveView, E.ContinentZone = nil, nil, nil, nil, nil
local function at(x, y) E.PlyrCont, E.PlyrX, E.PlyrY, E.PlyrPosUnknown = 1, x * 10.02, y * 6.68, nil end
local function shown() local r = E:UpdateCaveState(); return r and r.cave.id end

at(30.1, 54.6)
check("outside the purple portal: the purple side", shown() == 68 and #E.CaveList == 1, shown())
at(29.2, 62.6)
check("walk back to the entrance: both here, the purple side kept", shown() == 68 and #E.CaveList == 2, shown())
E:StepViewFloor(-1)
check("level bar back: the orange side", E.CaveShown.cave.id == 67 and E.CaveView == 67)
check("the choice holds next tick", shown() == 67)
E:StepCaveView(-1)
check("no further back than the first", E.CaveShown.cave.id == 67)
E:SetViewFloor(nil)
check("name click clears the choice", E.CaveView == nil)
E.CaveShown = nil
check("arriving at the entrance: the smaller map", shown() == 68)
INDOORS = false
NOW = NOW + 1
check("IsIndoors blinks off at the mouth: kept a moment", shown() == 68)
NOW = NOW + 3
check("outdoors: no cave", shown() == nil and E.CaveList == nil)
E.ContinentZone = 1443
check("the game reporting the continent counts as inside", shown() == 68)
E.ContinentZone, INDOORS = nil, true
INST = true
check("in an instance: no cave", shown() == nil)
INST = false
at(50, 50)
check("elsewhere in Desolace: no cave", shown() == nil)

-- The game's own doorways (Map/Data/CaveDoors.lua) are tested at the end;
-- these are about the recorded and hand-placed mouths.
local shippedDoors = AzerothAtlas.CaveDoors
AzerothAtlas.CaveDoors = {}

-- 2026-12-01: cave mouths recorded where IsIndoors() flips and stays flipped.
local store = E:CaveExitStore()
local rec = store[1443] and store[1443][1]
check("indoors flag off at Maraudon's mouth (held 4s): recorded", rec and math.abs(rec[1] - 29.2) < 0.01
    and math.abs(rec[2] - 62.6) < 0.01, rec and (rec[1] .. "," .. rec[2]))
store[1443] = nil
E.CaveRawIndoor, E.CaveSettled, E.CaveFlip = nil, nil, nil
at(29.6, 62.2)
INDOORS = true; E:UpdateCaveState()
NOW = NOW + 5; E:UpdateCaveState()
INDOORS = false; E:UpdateCaveState()
NOW = NOW + 1; INDOORS = true; E:UpdateCaveState()
NOW = NOW + 5; E:UpdateCaveState()
check("a 1-second blink isn't a mouth", #(store[1443] or {}) == 0, #(store[1443] or {}))
E:AddCaveExit(1443, 29.2, 62.6)
E:AddCaveExit(1443, 29.6, 62.2)
check("a second reading nearby merges", #store[1443] == 1 and store[1443][1][3] == 2, #store[1443])
check("merged spot is the average", math.abs(store[1443][1][1] - 29.4) < 0.01, store[1443][1][1])
E:AddCaveExit(1443, 80, 80)
check("far from any cave: kept, but not this cave's", #E:CaveExitsFor(purple) == 1 and #store[1443] == 2)
AzerothAtlas.CaveExits[1443] = { { 29.45, 62.4 } }
local ex = E:CaveExitsFor(purple)
check("shipped mouth wins over the same recorded one", #ex == 1 and ex[1][3] == false, #ex)
AzerothAtlas.CaveExits[1443] = nil
store[1443] = nil

-- Drawing.
local function fake()
    local f = { shown = true }
    f.texture = { SetTexture = function(t, p) t.path = p end, SetVertexColor = function(t, r, g, b) t.rgb = { r, g, b } end,
        GetTexCoord = function() return 0, 0, 0, 1, 1, 0, 1, 1 end, SetTexCoord = function() end }
    for _, k in ipairs({ "SetFrameLevel", "EnableMouse", "SetAlpha" }) do f[k] = function() end end
    f.scripts = {}
    f.SetScript = function(s, k, fn) s.scripts[k] = fn end
    f.SetFrameLevel = function(s, l) s.level = l end
    f.Hide = function(s) s.shown = false end
    return f
end
E.CreateMiniFrame = function() return fake() end
E.Frm = { GetFrameLevel = function() return 1 end }
local placed = {}
E.ClipFrameTL = function(_, frm, x, y, w, h) frm.shown = true; placed[#placed + 1] = { x, y, w, h }; return true end
local pins = {}
E.ClipFrameW = function(_, frm, x, y) frm.shown = true; pins[#pins + 1] = { frm, x, y }; return true end
local realIsBrowsing = E.IsBrowsing
E.IsBrowsing = function() return false end
E.Cont, E.MapId, E.HideDungeonArt = 1, 1443, nil
E.CaveTileFrms, E.CavePortalFrms, E.CaveShown = nil, nil, nil
at(29.2, 62.6)
E:UpdateCaveMap()
local t = E.CaveTileFrms
check("12 tiles of the purple side's art", t and #t == 12 and t[1].texture.path == purple.art .. "_1"
    and t[12].texture.path == purple.art .. "_12", t and t[1] and t[1].texture.path)
check("first tile at the cave's corner", placed[1] and math.abs(placed[1][1] - purple.l * 10.02) < 1e-6
    and math.abs(placed[1][2] - purple.t * 6.68) < 1e-6)
check("both portals marked", #pins == 2, #pins)
local purplePin
for _, p in ipairs(pins) do if p[1].caveLabel:find("purple") then purplePin = p end end
check("purple portal tinted purple", purplePin and purplePin[1].texture.rgb[1] == 0.8 and purplePin[1].texture.rgb[3] == 1)
check("cave drawn by name (its world pin steps aside)", E.CaveDrawn and E.CaveDrawn["Maraudon"])
pins = {}
E:AddCaveExit(1443, 29.2, 62.6)
E:UpdateCaveMap()
local exitPin
for _, p in ipairs(pins) do if p[1].texture.path and p[1].texture.path:find("IconCaveExit") then exitPin = p end end
check("the recorded mouth drawn on the cave map", #pins == 3 and exitPin
    and math.abs(exitPin[2] - 29.2 * 10.02) < 1e-6 and exitPin[1].caveExitRecorded == true, #pins)
E:CaveExitStore()[1443] = nil
E.HideDungeonArt = true
E:UpdateCaveMap()
check("dungeon maps off: cave hidden", not t[1].shown and not E.CavePortalFrms[1].shown)
E.HideDungeonArt = nil
E.IsBrowsing = function() return true end
E:UpdateCaveMap()
check("browsing another map: cave hidden", not t[1].shown)

-- 2026-12-01: open a cave from its world-map pin (BrowseTo "cave").
E.IsBrowsing = realIsBrowsing
E.BrowseSavedScale, E.Scale = nil, 1
E:BrowseTo("cave", 67)
check("BrowseTo cave: its zone, the cave kept", E.BrowseCave == 67 and E.BrowseMapId == 1443
    and E.BrowseName == orange.floor, E.BrowseName)
E.MapId, E.Cont = 1443, 1
at(50, 50)
INDOORS = false
placed = {}
E:UpdateCaveMap()
check("browsed cave drawn though you're nowhere near it", t[1].shown and t[1].texture.path == orange.art .. "_1"
    and E.CaveDrawn and E.CaveDrawn["Maraudon"])
E.MapId = 1446
E:UpdateCaveMap()
check("browsed cave hidden once another zone is up", not t[1].shown)
E:StopBrowse()
check("StopBrowse forgets the cave", E.BrowseCave == nil)
E:BrowseTo("map", 1443)
check("browsing a zone isn't a cave", E.BrowseCave == nil)
E:StopBrowse()

-- 2026-12-01: the cave's X (CloseCave) goes back to what was up before.
E:BrowseTo("map", 1443, "Desolace")
E.MapPosX, E.MapPosY, E.Scale = 123, 456, 2.5
E:BrowseTo("cave", 68)
E.MapPosX, E.MapPosY, E.Scale = 300, 360, 9
E:BrowseTo("cave", 67)
E:CloseCave()
check("X: back to the zone that was being looked at", E.BrowseCave == nil and E.BrowseMapId == 1443
    and E.BrowseName == "Desolace")
check("X: its zoom and spot from before the first cave", E.CaveRestore and E.CaveRestore.x == 123
    and E.CaveRestore.y == 456 and E.CaveRestore.scale == 2.5)
E.CaveRestore = nil
E:StopBrowse()
E:BrowseTo("cave", 67)
E:CloseCave()
check("X with nothing browsed before: back to your own map", not E:IsBrowsing() and E.CaveReturn == nil)
E:BrowseTo("cave", 67)
E:BrowseTo("map", 1446)
check("browsing elsewhere drops the cave's way back", E.CaveReturn == nil and E.BrowseCave == nil)
E:StopBrowse()

-- Cave pins on the zone map: one per cave (Maraudon's two maps share one).
E.GetWorldPos = function(_, m, x, y) if m == 1443 then return x * 10.02, y * 6.68 end end
E.MapId, E.WideView, E.GuideData = 1443, nil, {}
E:RefreshServiceIcons()
local cavePins = {}
for _, pt in ipairs(E.SvcPts or {}) do if pt.caves then cavePins[#cavePins + 1] = pt end end
local mar
for _, pt in ipairs(cavePins) do if pt.caveName == "Maraudon" then mar = pt end end
check("Maraudon's pin lists both maps", mar and #mar.caves == 2, mar and #mar.caves)
local nM = 0
for _, pt in ipairs(cavePins) do if pt.caveName == "Maraudon" then nM = nM + 1 end end
check("one pin for Maraudon", nM == 1, nM)
check("no known mouth: the pin in the middle of the map", mar and math.abs(mar.x - (orange.l + orange.r) / 2 * 10.02) < 1e-6)
AzerothAtlas.CaveExits[1443] = { { 29.2, 62.6 } }
E:RefreshServiceIcons()
for _, pt in ipairs(E.SvcPts or {}) do if pt.caveName == "Maraudon" then mar = pt end end
check("a known mouth: the pin there", mar and math.abs(mar.x - 29.2 * 10.02) < 1e-6)
AzerothAtlas.CaveExits[1443] = nil
E.WideView = true
E:RefreshServiceIcons()
local wide = 0
for _, pt in ipairs(E.SvcPts or {}) do if pt.caves then wide = wide + 1 end end
check("no cave pins on a continent view", wide == 0, wide)
E.WideView = nil

AzerothAtlas.CaveDoors = shippedDoors

-- 2026-12-03: a cave Blizzard drew no map for, built from the game's indoor
-- minimap pictures (Map/Data/CaveMapsBuilt.lua, gen_wmo_cave_maps.py):
-- Shadow Hold in Felwood. Felwood sits at engine x 2000 here, clear of Desolace.
local sh
for _, c in ipairs(caves) do if c.id == "ShadowHold" then sh = c end end
check("Shadow Hold built, in Felwood", sh and sh.zone == 1448 and sh.name == "Shadow Hold" and sh.cols and sh.rows
    and type(sh.mask) == "table")
check("... its art is ours", sh and sh.art:find("^Interface.AddOns.AzerothAtlas.Gfx.Caves.ShadowHold.shadowhold1$") ~= nil, sh and sh.art)
local even = sh and #sh.mask > 0
for _, row in ipairs(sh and sh.mask or {}) do if #row ~= #sh.mask[1] then even = false end end
check("... its footprint rows all the same width", even)
E.FindContinent = function(_, z) return (z == 1443 or z == 1448) and 1 or nil end
E.GetWorldZoneInfo = function(_, c, z)
    if c == 1 and z == 1448 then return 1448, 2000, 0, 1002, 668 end
    if c == 1 and z == 1443 then return 1443, 0, 0, 1002, 668 end
    return nil, 0, 0, 1002, 668
end
E.CaveRectCache, E.CaveList, E.CaveShown, E.CaveView, E.BrowseCave = nil, nil, nil, nil, nil
INDOORS, INST = true, false
local function atF(x, y) E.PlyrCont, E.PlyrX, E.PlyrY, E.PlyrPosUnknown = 1, 2000 + x * 10.02, y * 6.68, nil end
-- The quest spots down there (QuestieDB; AzerothCore's spawns at the same
-- spots stand on the cave's floors) and the doorway the user stood in.
local spots = {
    { "the doorway", 35.37, 58.44 }, { "Brazier of Pain", 36.26, 56.3 }, { "Brazier of Malice", 37.67, 52.68 },
    { "Brazier of Suffering", 36.73, 53.26 }, { "Brazier of Hatred", 36.48, 55.19 },
    { "Arko'narin's cell", 36.21, 55.47 }, { "Lord Banehollow", 35.93, 44.42 },
}
for _, s in ipairs(spots) do
    atF(s[2], s[3])
    check("Shadow Hold: " .. s[1] .. " is in the cave", shown() == "ShadowHold", shown())
end
atF(41.1, 42.9)
check("Shadow Hold: indoors in its rectangle but off the cave: no cave", shown() == nil, shown())
local shr
for _, r in ipairs(E:CaveRects(1)) do if r.cave == sh then shr = r end end
check("its tiles: cols x rows, the empty ones left out", shr and #shr.tiles == sh.cols * sh.rows
    and shr.tiles[sh.empty[1]] == false and shr.tiles[1] == sh.art .. "_1", shr and #shr.tiles)
check("... art filling the rectangle", shr and shr.artW == sh.cols * 256 and shr.artH == sh.rows * 256)
E.Cont, E.MapId, E.HideDungeonArt = 1, 1448, nil
E.CaveTileFrms, E.CavePortalFrms, E.CaveExitFrms = nil, nil, nil
placed = {}
atF(36.26, 56.3)
E:UpdateCaveMap()
t = E.CaveTileFrms
local firstEmpty = sh.empty[1]
check("drawn: a frame per tile, the empty ones hidden", t and #t == sh.cols * sh.rows and not t[firstEmpty].shown
    and t[1].shown and t[1].texture.path == sh.art .. "_1", t and #t)
check("... first tile at the cave's corner, a 256th of the art wide", placed[1]
    and math.abs(placed[1][1] - (2000 + sh.l * 10.02)) < 1e-6 and math.abs(placed[1][2] - sh.t * 6.68) < 1e-6
    and math.abs(placed[1][3] - 256 / (sh.cols * 256) * (sh.r - sh.l) * 10.02) < 1e-6)
local exitShown
for _, f in ipairs(E.CaveExitFrms or {}) do if f.shown then exitShown = true end end
check("... its doorway marked", exitShown)
-- The user, 2026-12-03: "also put the quest shading above the new cave map
-- texture". Map frame at level 1: cave art 5, quest areas 6, icons 8.
local ql = 1 + (E.QUEST_AREA_LEVEL_OFFSET or 0)
check("quest shading over the cave art, under its pins", t[1].level == 5 and ql == 6
    and E.CaveExitFrms[1].level == 1 + E.SERVICE_LEVEL_OFFSET and ql < E.CaveExitFrms[1].level,
    tostring(t[1].level) .. " " .. ql .. " " .. tostring(E.CaveExitFrms[1].level))
at(29.2, 62.6)
E.MapId = 1443
E:UpdateCaveMap()
check("then Maraudon: its 12 tiles, Shadow Hold's extra frames hidden", E.CaveShown and E.CaveShown.cave.id ~= "ShadowHold"
    and t[12].shown and not t[13].shown and not t[sh.cols * sh.rows].shown)
E:HideCaveMap()
local anyShown
for i = 1, #t do if t[i].shown then anyShown = i end end
check("hiding the cave hides every frame", anyShown == nil, anyShown)
E.GetWorldPos = function(_, m, x, y)
    if m == 1443 then return x * 10.02, y * 6.68 end
    if m == 1448 then return 2000 + x * 10.02, y * 6.68 end
end
E.MapId = 1448
E:RefreshServiceIcons()
local shPin
for _, pt in ipairs(E.SvcPts or {}) do if pt.caveName == "Shadow Hold" then shPin = pt end end
check("Felwood's map: Shadow Hold's pin at its doorway", shPin and math.abs(shPin.x - (2000 + 35.37 * 10.02)) < 1e-6
    and shPin.caves[1] == sh)

-- 2026-12-03: the footprint is the cave art's own 4-yard cells; inside
-- counts give or take 2 cells.
local function felwood(x, y) return 2000 + x * 10.02, y * 6.68 end
local function cellOf(r, x, y)
    local j = math.floor((y - r.y) / r.h * #sh.mask) + 1
    local i = math.floor((x - r.x) / r.w * #sh.mask[1]) + 1
    return sh.mask[j] and sh.mask[j]:sub(i, i)
end
check("footprint in 4-yard cells", math.abs((sh.r - sh.l) / 100 * 5750 / #sh.mask[1] - 4) < 0.01, #sh.mask[1])
check("the doorway you stood in is in the cave", E:BuiltCaveAt(1448, felwood(35.37, 58.44)) == shr)
check("BuiltCaveAt: a brazier is in Shadow Hold", E:BuiltCaveAt(1448, felwood(37.67, 52.68)) == shr)
check("... a spot in its rectangle off the cave isn't", E:BuiltCaveAt(1448, felwood(41.1, 42.9)) == nil)
check("... nor anywhere in Desolace (a Blizzard cave has no footprint)", E:BuiltCaveAt(1443, 29.2 * 10.02, 62.6 * 6.68) == nil)

-- The user, 2026-12-03: "the item drop blood red key, refine its shade
-- area to closer match the cave". Its 16 drop spots are all in Shadow Hold,
-- so the shading is the cave's own cells near them, not round patches.
local Overlay = AzerothAtlas.Modules.Quest.Overlay
local Rules = AzerothAtlas.Modules.Quest.Rules
local key = Rules:GetStartItem(5202)
local area = key and key.areas[1]
check("Blood Red Key: 16 drop spots in Felwood", area and area.mapId == 1448 and area.n == 16, area and area.n)
local shapes = area and Overlay.DropShapes(area) or {}
local strips, offCave, outside = 0, 0, 0
for _, s in ipairs(shapes) do
    for k = 0, s.n - 1 do
        local x1, y1, x2, y2 = s.rects[k * 4 + 1], s.rects[k * 4 + 2], s.rects[k * 4 + 3], s.rects[k * 4 + 4]
        strips = strips + 1
        if x1 < shr.x - 1e-6 or x2 > shr.x + shr.w + 1e-6 or y1 < shr.y - 1e-6 or y2 > shr.y + shr.h + 1e-6 then
            outside = outside + 1
        end
        -- every cell the strip covers is cave
        local cw = shr.w / #sh.mask[1]
        for x = x1 + cw / 2, x2, cw do
            if cellOf(shr, x, (y1 + y2) / 2) ~= "#" then offCave = offCave + 1 end
        end
    end
end
check("... shaded in strips on the cave's own cells", strips > 20 and offCave == 0 and outside == 0,
    strips .. " strips, " .. offCave .. " cells off the cave, " .. outside .. " outside it")
check("... one area (the cave joins it up)", #shapes == 1, #shapes)
local byDisc = Overlay.DropShapes({ mapId = 1443, n = 1, 50, 50 })
check("a drop spot outside any built cave keeps its round patch", #byDisc == 1 and byDisc[1].n == 3,
    #byDisc .. " " .. tostring(byDisc[1] and byDisc[1].n))

-- 2026-12-03: every cave's doorways from its own model (CaveDoors.lua,
-- gen_cave_insides.py: where its indoor parts open onto outdoor ones).
local nDoors = 0
for _ in pairs(shippedDoors or {}) do nDoors = nDoors + 1 end
check("doorways for 30+ cave maps", nDoors >= 30, nDoors)
local md = shippedDoors and shippedDoors[67] and shippedDoors[67][1]
check("Maraudon's doorway from its model, by where the user stood (29.2, 62.6)", md
    and math.abs(md[1] - 29.2) < 0.5 and math.abs(md[2] - 62.6) < 0.5, md and (md[1] .. "," .. md[2]))
E:CaveExitStore()[1443], E:CaveExitStore()[1448] = nil, nil
local ex2 = E:CaveExitsFor(orange)
check("no mouth recorded or placed: the model's doorway", #ex2 == 1 and ex2[1][1] == md[1], #ex2)
AzerothAtlas.CaveExits[1443] = { { 29.2, 62.6 } }
ex2 = E:CaveExitsFor(orange)
check("... a hand-placed one wins (the model's merged into it)", #ex2 == 1 and ex2[1][1] == 29.2, #ex2)
AzerothAtlas.CaveExits[1443] = nil
local shrine
for _, c in ipairs(caves) do if c.id == "ShrineOfTheDeceiver" then shrine = c end end
check("Shrine of the Deceiver built, beside Shadow Hold", shrine and shrine.zone == 1448 and type(shrine.mask) == "table")
local se = shrine and E:CaveExitsFor(shrine) or {}
-- The user, 2026-12-03: "enterance for shrine of deciever is at 39.1 59.3",
-- then "maybe more 39.1 59.6". The model's doorway is between the two.
check("... its doorway the model's, between the user's two readings", #se == 1 and math.abs(se[1][1] - 39.1) < 0.1
    and se[1][2] > 59.3 and se[1][2] < 59.6, se[1] and (se[1][1] .. "," .. se[1][2]))
check("Shadow Hold's mouth is tagged, so the Shrine (rectangles overlapping) doesn't take it",
    AzerothAtlas.CaveExits[1448][1].cave == "ShadowHold")
E:AddCaveExit(1448, 36.0, 58.5, "ShadowHold")
E:AddCaveExit(1448, 36.2, 58.6, "ShrineOfTheDeceiver")
check("recorded mouths keep their cave apart", #E:CaveExitStore()[1448] == 2, #E:CaveExitStore()[1448])
E:CaveExitStore()[1448] = nil

-- The user, 2026-12-03: "for quest like these that happen in a cave can you
-- fold the routing into the cave entrance until the map opens either by
-- entering or by clicking it open then show the quest otherwise the quest
-- should just sit at a point on the entrance". Which parts are inside:
-- QuestDBCaves.lua (gen_cave_insides.py) through the build.
local Catalog = AzerothAtlas.Modules.Quest.Catalog
local parts = AzerothAtlas.QuestData.CaveParts or {}
check("Dousing the Flames: all four braziers inside Shadow Hold", parts[5165] and parts[5165][1] == "ShadowHold"
    and parts[5165][4] == "ShadowHold")
check("A Strange Red Key: the key drops and Arko'narin are inside", parts[5202] and parts[5202].s == "ShadowHold"
    and parts[5202].e == "ShadowHold")
check("Forces of Jaedenar's Guardians aren't Shadow Hold's", not (parts[5155] and parts[5155][1]))
E.CaveDrawn, E.CaveList = nil, nil
local function geoOf(pts)
    local g = { n = #pts, name = "test" }
    for i, p in ipairs(pts) do
        local x, y = E:GetWorldPos(1448, p[1], p[2])
        local b = (i - 1) * 6
        g[b + 1], g[b + 2], g[b + 3], g[b + 4], g[b + 5], g[b + 6] = 1448, 1, x, y, x, y
    end
    return g
end
local doorX, doorY = felwood(35.37, 58.44)
local geo = geoOf({ { 36.48, 55.19 }, { 41.1, 42.9 } })   -- the Brazier of Hatred, and a spot off the cave
local f = Catalog:FoldGeo(geo, 5165, 1, Catalog.OnMap)
local keptOut, door
for i = 0, (f and f.n or 0) - 1 do
    if f.caves[i] then door = i elseif math.abs(f[i * 6 + 3] - felwood(41.1, 42.9)) < 1e-6 then keptOut = true end
end
check("map closed: the brazier is the doorway, the spot off the cave kept", f and f.n == 2 and keptOut and door
    and f.caves[door] == "Shadow Hold" and f.caveCount[door] == 1
    and math.abs(f[door * 6 + 3] - doorX) < 1e-6 and math.abs(f[door * 6 + 4] - doorY) < 1e-6, f and f.n)
E.CaveDrawn = { ["Shadow Hold"] = true }
check("map open (inside, or opened from its pin): where they really are", Catalog:FoldGeo(geo, 5165, 1, Catalog.OnMap) == geo)
E.CaveDrawn = nil
check("routing: folded while you're outside", Catalog:FoldGeo(geo, 5165, 1, Catalog.InCave) ~= geo)
E.CaveList = { { cave = sh } }
check("... the real spot once you're inside", Catalog:FoldGeo(geo, 5165, 1, Catalog.InCave) == geo)
check("inside with cave maps switched off (nothing drawn): the map shows them too",
    E.CaveDrawn == nil and Catalog:FoldGeo(geo, 5165, 1, Catalog.OnMap) == geo)
E.CaveList = nil
check("a quest not done in a cave never folds", Catalog:FoldGeo(geo, 5155, 1, Catalog.OnMap) == geo)
local realGeo = Catalog.GetObjectiveGeo
Catalog.GetObjectiveGeo = function() return geoOf({ { 36.48, 55.19 }, { 36.26, 56.3 }, { 41.1, 42.9 } }) end
local cl = Catalog:GetObjectiveClusters(5165, 1, Catalog.OnMap) or {}
local caveCl
for _, c in ipairs(cl) do if c.cave then caveCl = c end end
check("pins: one at the doorway for both braziers, saying which cave", #cl == 2 and caveCl
    and caveCl.cave == "Shadow Hold" and caveCl.count == 2 and math.abs(caveCl.x - doorX) < 1e-6, #cl)
Catalog.GetObjectiveGeo = realGeo
local cx, cy = felwood(36.21, 55.47)
local fx, fy, fname, fzone = Catalog:FoldPoint(5202, "e", cx, cy, Catalog.OnMap)
check("turn-in in Arko'narin's cell: at the doorway", fname == "Shadow Hold" and fzone == 1448
    and math.abs(fx - doorX) < 1e-6 and math.abs(fy - doorY) < 1e-6, fname)
E.CaveDrawn = { ["Shadow Hold"] = true }
fx, fy, fname = Catalog:FoldPoint(5202, "e", cx, cy, Catalog.OnMap)
check("... in the cell when the map is open", fx == cx and fy == cy and fname == nil)
E.CaveDrawn = nil
local da, dd, dname = Catalog:FoldDropArea(5202, key.areas[1], Catalog.OnMap)
check("Blood Red Key: no drop area outside, one pin at the doorway", da and da.n == 0 and dd and #dd == 1
    and dname == "Shadow Hold" and math.abs(dd[1][1] - doorX) < 1e-6, da and da.n)
-- A Blizzard cave: Maraudon's giver of Legends of Maraudon, at its model's doorway.
local mx, my = E:GetWorldPos(1443, (orange.l + orange.r) / 2, (orange.t + orange.b) / 2)
fx, fy, fname = Catalog:FoldPoint(7044, "s", mx, my, Catalog.OnMap)
check("Blizzard caves too: Legends of Maraudon's giver at Maraudon's doorway", fname == "Maraudon"
    and math.abs(fx - md[1] * 10.02) < 1e-6 and math.abs(fy - md[2] * 6.68) < 1e-6, fname)

-- The user, 2026-12-03: "FOR FELWOOD RUN CAV MAPPING FOR IRON TREE CAVERN".
-- Found by its area (Irontree Cavern -> model id 1552), its mouth the
-- model's one doorway; Cleansing Felwood's Blood Amber is all inside.
local it
for _, c in ipairs(caves) do if c.id == "IrontreeCavern" then it = c end end
check("Irontree Cavern built, in Felwood", it and it.zone == 1448 and it.name == "Irontree Cavern" and type(it.mask) == "table")
local ie = it and E:CaveExitsFor(it) or {}
check("... its way in the model's doorway (56.27, 17.37)", #ie == 1 and ie[1][1] == 56.27 and ie[1][2] == 17.37, #ie)
check("... Cleansing Felwood (both sides) done inside it", parts[4101] and parts[4101][1] == "IrontreeCavern"
    and parts[4102] and parts[4102][1] == "IrontreeCavern")

-- The user, 2026-12-03: "Shrine of the Deceiver does not have a cave icon on
-- the map". Their Shadow Hold mouth (saved data: 35.44, 58.66, read twice),
-- recorded before mouths were tagged, counted for the Shrine too, so the
-- Shrine's pin sat under Shadow Hold's. One mouth, one cave now.
local st = E:CaveExitStore()
st[1448] = { { 35.44, 58.66, 2 } }
check("their untagged mouth at Shadow Hold's doorway is Shadow Hold's", E:CaveExitOwner(1448, st[1448][1]) == "Shadow Hold",
    E:CaveExitOwner(1448, st[1448][1]))
local se2 = E:CaveExitsFor(shrine)
check("... not the Shrine's: the Shrine's own doorway is its first", #se2 == 1 and math.abs(se2[1][1] - 39.12) < 1e-6,
    se2[1] and se2[1][1])
check("an untagged one at the Shrine's way in is the Shrine's", E:CaveExitOwner(1448, { 39.1, 59.3 }) == "Shrine of the Deceiver")
check("an untagged one far from any cave is nobody's", E:CaveExitOwner(1448, { 80, 20 }) == nil)
E.MapId, E.Cont, E.WideView = 1448, 1, nil
E:RefreshServiceIcons()
local pinOf = {}
for _, pt in ipairs(E.SvcPts or {}) do if pt.caveName then pinOf[pt.caveName] = pt end end
check("Felwood's map: the Shrine's pin at its own way in", pinOf["Shrine of the Deceiver"]
    and math.abs(pinOf["Shrine of the Deceiver"].x - (2000 + 39.12 * 10.02)) < 1e-6)
check("... and Shadow Hold's at its own", pinOf["Shadow Hold"] and math.abs(pinOf["Shadow Hold"].x - (2000 + 35.37 * 10.02)) < 1e-6)
E:AddCaveExit(1448, 35.5, 58.6, "ShadowHold")
check("a new reading of the same mouth merges into it and tags it", #st[1448] == 1 and st[1448][1].cave == "ShadowHold"
    and st[1448][1][3] == 3, #st[1448])
st[1448] = nil

-- The user, 2026-12-03: "make clicking the cave icon when its open close the
-- cave on the ones we build". A built cave opened from its pin keeps the
-- pin (over its doorway's mark), and clicking it closes the cave.
E.SvcFrms = E.SvcFrms or {}
local mapMod = AzerothAtlas.Modules.Map
local savedBig = mapMod.BigMap
mapMod.BigMap = { IsBig = function() return true end }
local SO = AzerothAtlas.UI.StyleOptions
local savedApply = rawget(SO, "ApplyIconSpec")
SO.ApplyIconSpec = function() end
INDOORS = false
at(50, 50)
local function pinFrame(name)
    E:UpdateCaveMap(); E:RefreshServiceIcons(); E:UpdateServiceIcons()
    for i, pt in ipairs(E.SvcPts or {}) do if pt.caveName == name then return E.SvcFrms[i], pt end end
end
E:BrowseTo("cave", "ShadowHold")
E.MapId, E.Cont = 1448, 1
local shFrm, shPt = pinFrame("Shadow Hold")
check("Shadow Hold opened from its pin: drawn, its pin still there", E.CaveDrawn and E.CaveDrawn["Shadow Hold"]
    and shFrm and shFrm.shown, shFrm and tostring(shFrm.shown))
check("... a level over the doorway's mark, saying a click closes it", shFrm and shFrm.level == 1 + E.SERVICE_LEVEL_OFFSET + 1
    and E:CavePinCloses(shPt), shFrm and shFrm.level)
if shFrm then shFrm.scripts.OnMouseUp(shFrm, "LeftButton") end
check("... clicking it closes the cave", E.BrowseCave == nil)
E.MapId = 1448      -- back to your own map is Desolace here; look at Felwood again
local shFrm2 = pinFrame("Shadow Hold")
check("... and its pin opens it again", shFrm2 and shFrm2.shown and not E:CavePinCloses(shPt))
E:BrowseTo("cave", 67)
E.MapId = 1443
local mFrm = pinFrame("Maraudon")
check("Blizzard's caves as before: Maraudon's pin steps aside while its map is open", mFrm and not mFrm.shown)
E:StopBrowse()
mapMod.BigMap = savedBig
SO.ApplyIconSpec = savedApply

print(("%d passed, %d failed"):format(pass, fail))
