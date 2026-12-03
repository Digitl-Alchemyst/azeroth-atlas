-- Rare spawns on the zone maps (Map/RarePins.lua, 2026-11-28).
local E = AzerothAtlas.Map
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end

-- 2026-12-03: the real TomTom's pins on the big map (Map/AddonPins.lua):
-- its automatic quest waypoint hidden by default, the rest shown; all off;
-- only in the player's zone.
do
    AzerothAtlas.db = AzerothAtlas.db or { profile = {} }
    local p = AzerothAtlas.db.profile
    local quest = { uid = { 1451, 0.51, 0.38, title = "Turn in: Taking Back Silithus", from = "TomTom/poi" } }
    local mine = { uid = { 1451, 0.6, 0.4, title = "Mine", from = "TomTom/AWTCZ" } }
    check("TomTom: its quest waypoint hidden by default", E:TomTomPinShown(quest, 1451, 1448) == false)
    check("TomTom: a waypoint you set shows", E:TomTomPinShown(mine, 1451, 1448) == true)
    p.TomTomHideQuestPin = false
    check("TomTom: quest waypoint shown when allowed", E:TomTomPinShown(quest, 1451, 1448) == true)
    p.TomTomPinsHereOnly = true
    check("TomTom: only in your zone hides another zone's", E:TomTomPinShown(mine, 1451, 1448) == false)
    check("TomTom: ... and keeps your zone's", E:TomTomPinShown(mine, 1451, 1451) == true)
    p.TomTomPins = false
    check("TomTom: all off", E:TomTomPinShown(mine, 1451, 1451) == false)
    p.TomTomPins, p.TomTomHideQuestPin, p.TomTomPinsHereOnly = nil, nil, nil
end
E.MapId, E.Cont = 1429, 2
E.MapZones = { [2] = { 1429, 1436 } }
E.GetWorldPos = function(self, map, x, y) return map * 1000 + x, y end
E:RefreshRareIcons()
local n, thuros = #(E.RarePts or {}), false
for _, p in ipairs(E.RarePts or {}) do if p.key == 61 and p.zone == 1429 then thuros = true end end
check("Elwynn and Westfall's rare spawns listed", n > 10, n)
check("Thuros Lightfingers among them", thuros)
-- Drawn: one frame per point in view.
local made = 0
E.Frm = { GetFrameLevel = function() return 1 end }
E.CreateMiniFrame = function()
    made = made + 1
    local tex = setmetatable({}, { __index = function() return function() end end })
    return setmetatable({ texture = tex }, { __index = function() return function() return tex end end })
end
E.ClipFrameW = function() return true end
E.MapWorldInfo = { [1429] = { Scale = 10 } }
E.ScaleDraw = 0.1        -- zoomed out: only your zone
local ok, err = pcall(E.UpdateRareIcons, E)
check("drawn zoomed out", ok, err)
local mine = 0
for _, p in ipairs(E.RarePts) do if p.zone == 1429 then mine = mine + 1 end end
check("zoomed out: only your zone's", made == mine, made .. " vs " .. mine)
E.ScaleDraw = 10         -- zoomed in: the neighbours too
pcall(E.UpdateRareIcons, E)
check("zoomed in: every zone's", made == n, made .. " vs " .. n)
print(("%d passed, %d failed"):format(pass, fail))
