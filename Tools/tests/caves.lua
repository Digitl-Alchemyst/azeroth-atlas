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

-- Drawing.
local function fake()
    local f = { shown = true }
    f.texture = { SetTexture = function(t, p) t.path = p end, SetVertexColor = function(t, r, g, b) t.rgb = { r, g, b } end,
        GetTexCoord = function() return 0, 0, 0, 1, 1, 0, 1, 1 end, SetTexCoord = function() end }
    for _, k in ipairs({ "SetFrameLevel", "EnableMouse", "SetScript" }) do f[k] = function() end end
    f.Hide = function(s) s.shown = false end
    return f
end
E.CreateMiniFrame = function() return fake() end
E.Frm = { GetFrameLevel = function() return 1 end }
local placed = {}
E.ClipFrameTL = function(_, frm, x, y, w, h) frm.shown = true; placed[#placed + 1] = { x, y, w, h }; return true end
local pins = {}
E.ClipFrameW = function(_, frm, x, y) frm.shown = true; pins[#pins + 1] = { frm, x, y }; return true end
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
E.HideDungeonArt = true
E:UpdateCaveMap()
check("dungeon maps off: cave hidden", not t[1].shown and not E.CavePortalFrms[1].shown)
E.HideDungeonArt = nil
E.IsBrowsing = function() return true end
E:UpdateCaveMap()
check("browsing another map: cave hidden", not t[1].shown)

print(("%d passed, %d failed"):format(pass, fail))
