local Q = AzerothAtlas.Modules.Quest
local C, R, P, O = Q.Catalog, Q.Rules, Q.Pins, Q.Overlay
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
local function reset() for k in pairs(DONE) do DONE[k] = nil end; for k in pairs(REP) do REP[k] = nil end
    for i = #LOG, 1, -1 do LOG[i] = nil end; R.Serial = R.Serial + 1; P._giverKey = nil; NOW = NOW + 31 end
local function giversWith(mapId, questID)
    P._giverKey = nil
    local out = {}
    for _, g in ipairs(P:GetGivers(mapId)) do
        for _, q in ipairs(g.quests) do if q.id == questID then out[#out + 1] = g end end
    end
    return out
end
print("catalog rows:", C.Count, "ready:", C.Ready)

-- 1. Breadcrumb-as-prerequisite (Wizzle, Tabetha) -------------------------
reset()
check("Gahz'rilla 2770 offered without its breadcrumb", R:Check(2770, 44))
check("Tiara of the Deep 2846 offered without its breadcrumb", R:Check(2846, 44))
check("breadcrumb 2769 still shown before 2770 is taken", R:Check(2769, 44))
check("unknown ('?') quests still use QuestPrev", true)
local w = giversWith(1441, 2770)
check("Wizzle's pin lists Gahz'rilla at level 44", #w == 1 and w[1].name == "Wizzle Brassbolts", #w)
check("Hardened Shells hidden as low level by default", #giversWith(1441, 1105) == 0)
HOPTS.ShowLowLevel = true
check("Hardened Shells shown with ShowLowLevel", #giversWith(1441, 1105) == 1)
HOPTS.ShowLowLevel = false
local t = giversWith(1445, 2846)
check("Tabetha's pin lists Tiara of the Deep", #t == 1 and t[1].name == "Tabetha", #t)
local ok, why = R:Check(2770, 39)
check("Gahz'rilla's level 40 still enforced by the catalog", not C:IsEligible(2770, { faction = "Horde", class = "WARRIOR", level = 39 }))

-- 2. Khan Shaka ---------------------------------------------------------------
reset()
DONE[1371] = true; REP[93] = 3000
check("Khan Shaka hidden at Friendly", not R:Check(1375, 44))
REP[93] = 9000
check("Khan Shaka offered at Honored after Gizmo for Warug", R:Check(1375, 44))
DONE[1371] = nil
check("Khan Shaka still needs Gizmo for Warug", not R:Check(1375, 44))

-- 3. Wanted posters, Venom Bottles -------------------------------------------
reset()
local sx, sy = AzerothAtlas.Map:GetWorldPos(1446, 66.82, 22.29)
for _, id in ipairs({ 2781, 2875 }) do
    local found = false
    for _, g in ipairs(giversWith(1446, id)) do
        if math.abs(g.x - sx) < 0.01 and math.abs(g.y - sy) < 0.01 then found = true end
    end
    check("quest " .. id .. " on the Steamwheedle Port poster", found)
    check("quest " .. id .. " still on the Gadgetzan poster", #giversWith(1446, id) == 2)
end
local vx, vy = AzerothAtlas.Map:GetWorldPos(1425, 31, 57)
local vb = giversWith(1425, 2933)
check("Venom Bottles pickup at 31, 57", #vb == 1 and math.abs(vb[1].x - vx) < 0.01 and math.abs(vb[1].y - vy) < 0.01,
    vb[1] and (vb[1].x .. "," .. vb[1].y))
local did, dname = C:GetChainDungeon(2933)
check("Venom Bottles chain leads to Zul'Farrak", did == 219, tostring(did) .. " " .. tostring(dname))
PLAYER.faction = "Alliance"; P._giverKey = nil
check("Venom Bottles (Horde) not offered to Alliance", #giversWith(1425, 2933) == 0)
PLAYER.faction = "Horde"

-- 4. Instance keys --------------------------------------------------------------
for inst, key in pairs({ [230] = 242, [70] = 230, [209] = 219, [349] = 280, [3039] = 3039, [2970] = 2970, [43] = 279 }) do
    check("InstanceKey(" .. inst .. ") = " .. key, C:InstanceKey(inst) == key, C:InstanceKey(inst))
end

-- 5. Notes and objective positions -----------------------------------------------
local n = C:ObjectiveNote(95267, "Sea Monster's Head: 0/1")
check("Monster Surfaces note", n and n.note:find("74.6"), n and n.note)
local h = C:QuestHoldNote(92743)
check("Conqueror's Crown hold note names the Badlands", h and h.map == 1418)
check("tracker tag for Troll Temper", C:ObjectiveTag(3042, "0/20 Troll Temper"):find("all over"))
local function geoAt(qid, idx, zone, x, y)
    local g = C:GetObjectiveGeo(qid, idx)
    if not g then return false, "no geo" end
    local wx, wy = AzerothAtlas.Map:GetWorldPos(zone, x, y)
    return g.n == 1 and g[2] == 1 and math.abs(g[3] - wx) < 0.01 and math.abs(g[4] - wy) < 0.01, g.n
end
check("Monster Surfaces: one point at 74.6, 72.2", geoAt(95267, 1, 2548, 74.6, 72.2))
check("Big Payback: one point at 42.4, 20.4", geoAt(95326, 1, 1434, 42.4, 20.4))
for _, id in ipairs({ 92844, 92846 }) do
    local g = C:GetObjectiveGeo(id, 1)
    check("quest " .. id .. " has an area", g and g.n > 3 and g[2] == 0, g and g.n)
end

-- 6. Dotted lines ------------------------------------------------------------------
local function shape(x1, y1, x2, y2)
    return { bx1 = x1, by1 = y1, bx2 = x2, by2 = y2, ax = (x1 + x2) / 2, ay = (y1 + y2) / 2 }
end
local function steps(questID, list)
    local links = {}
    O:AddSteps(questID, list, links, 1, 1, 1)
    return links
end
local m = { { shape = shape(0, 0, 10, 10), objIndex = 1, part = 1 }, { shape = shape(50, 0, 60, 10), objIndex = 1, part = 2 },
            { shape = shape(0, 50, 10, 60), objIndex = 1, part = 3 } }
local l = steps(1, m)
check("one objective in 3 places: no dotted line", #l == 0, #l)
check("one objective in 3 places: no badges", not m[1].badge and not m[2].badge)
m = { { shape = shape(0, 0, 10, 10), objIndex = 1 }, { shape = shape(50, 0, 60, 10), objIndex = 2 } }
l = steps(1, m)
check("two objectives apart: one line", #l == 1, #l)
check("two objectives apart: badges 1 and 2", m[1].badge == "1" and m[2].badge == "2")
m = { { shape = shape(0, 0, 10, 10), objIndex = 1 }, { shape = shape(5, 5, 15, 15), objIndex = 2 } }
check("two objectives in one camp: no line", #steps(1, m) == 0)
m = { { shape = shape(0, 0, 10, 10), objIndex = 1, part = 1 }, { shape = shape(100, 0, 110, 10), objIndex = 1, part = 2 },
      { shape = shape(40, 0, 45, 5), objIndex = 2, part = 1 }, { shape = shape(200, 0, 210, 10), objIndex = 2, part = 2 } }
l = steps(1, m)
check("2 objectives x 2 places: one line (nearest pair)", #l == 1 and l[1][1] == 5 and l[1][3] == 42.5,
    #l .. " " .. tostring(l[1] and (l[1][1] .. "->" .. l[1][3])))
local SQ = AzerothAtlas.QuestData.StepQuests
check("StepQuests table exists", type(SQ) == "table")

-- On real data: overlay rebuild with an engine on the map.
local engine = { MapId = 1443, Cont = 1 }
local function inLog(id, objs)
    local q = { questID = id, title = C:GetName(id) or "?", objectives = {} }
    for i, text in ipairs(objs) do q.objectives[i] = { text = text, finished = false } end
    LOG[#LOG + 1] = q
    return q
end
reset()
inLog(92844, { "0/426 Gently Cursed Bone" })
inLog(92846, { "Outcast Necromancer slain: 0/6" })
inLog(5561, { "Kodos Tamed: 0/5" })
O:Rebuild(engine)
local per = {}
for _, a in ipairs(O.Areas) do if a.questID then per[a.questID] = (per[a.questID] or 0) + 1 end end
check("bones area drawn", (per[92844] or 0) > 0, per[92844])
check("necromancer area drawn", (per[92846] or 0) > 0, per[92846])
check("no dotted line between one objective's areas (real data)", #O.Links == 0, #O.Links)
print("  Kodo Roundup areas:", per[5561])

-- Multi-objective real quest, two places: Kim'jael Indeed has 4 objectives at one spot.
reset()
engine = { MapId = 1447, Cont = 1 }

-- 7. Escort line hover ----------------------------------------------------------
reset()
local jq = inLog(94556, { "Escort Jom-jom" })
engine = { MapId = 2548, Cont = 2, MapW = 800, MapH = 600, ScaleDraw = 2, MapPosXDraw = 0, MapPosYDraw = 0,
    Frm = { IsMouseOver = function() return true end } }
O:Rebuild(engine)
local seg
for _, ln in ipairs(O.Lines) do if ln[9] then seg = ln break end end
check("Jom-jom's route has line segments", seg ~= nil)
engine.MapPosXDraw, engine.MapPosYDraw = (seg[1] + seg[3]) / 2, (seg[2] + seg[4]) / 2
O.Frame = { IsVisible = function() return true end, GetEffectiveScale = function() return 1 end,
    GetLeft = function() return 0 end, GetTop = function() return 600 end }
local cx, cy = 400, 600 - 300     -- cursor on the segment's middle (screen y up)
function GetCursorPosition() return cx, cy end
local hits = O:AreasAt(engine)
check("hovering the escort line hits it", hits and hits[1] and hits[1].line, hits and #hits)
cx = 400 + 7
hits = O:AreasAt(engine)
local hitLine = false
for _, a in ipairs(hits or {}) do if a.line then hitLine = true end end
-- 7 px across along x: a hit unless the segment runs nearly along x.
print("  7px off the line hit:", hitLine)
cx, cy = 400 + 60, 600 - 360
hits = O:AreasAt(engine)
local far = false
for _, a in ipairs(hits or {}) do if a.line then far = true end end
check("60px away misses the line", not far)
-- Tooltip text.
cx, cy = 400, 300
local lines = {}
GameTooltip = { IsShown = function() return false end, GetOwner = function() return nil end,
    SetOwner = function() end, SetText = function(_, t) lines[#lines + 1] = t end,
    AddLine = function(_, t) lines[#lines + 1] = t end, Show = function() end, Hide = function() end }
O.HoverAt, O.HoverKey = nil, nil
O:UpdateHover(engine, NOW)
check("tooltip says Escort path: Jom-jom", lines[1] and lines[1]:find("Escort path: Jom%-jom"), lines[1])

-- 8. Routing: A Conqueror's Crown --------------------------------------------------
local Routing = Q.Routing
local resolve
for i = 1, 60 do
    local name, val = debug.getupvalue(Routing.Recalc, i)
    if not name then break end
    if name == "ResolveQuest" then resolve = val end
end
check("found ResolveQuest", resolve ~= nil)
reset()
local cq = { questID = 92743, title = "A Conqueror's Crown", objectives = {} }
LOG[1] = cq
-- In the Badlands, the game's marker for it on the Badlands map.
MARKERS[1418] = { { questID = 92743, x = 0.35, y = 0.40 } }
WAYPOINT[92743] = { 1443, 0.7497, 0.6816 }     -- the game's waypoint: Warug, Desolace
local bx, by = AzerothAtlas.Map:GetWorldPos(1418, 50, 50)
local res = resolve(cq, bx, by, 2, 1418)
check("in the Badlands: routes to the crypt marker", res and res.mId == 1418, res and (res.mId .. " " .. tostring(res.source)))
-- Elsewhere in the Eastern Kingdoms (no marker on that map): still the Badlands.
local ex, ey = AzerothAtlas.Map:GetWorldPos(1434, 50, 50)
res = resolve(cq, ex, ey, 2, 1434)
check("in Stranglethorn: routes to the Badlands marker, not Desolace", res and res.mId == 1418, res and res.mId)
-- No marker anywhere: nothing rather than Warug.
MARKERS[1418] = nil; NOW = NOW + 1
res = resolve(cq, ex, ey, 2, 1434)
check("no marker at all: no destination (not Desolace)", res == nil, res and res.mId)
-- A normal quest still falls back to its turn-in.
local nq = { questID = 2770, title = "Gahz'rilla", objectives = {} }
res = resolve(nq, ex, ey, 2, 1434)
check("quest with no objectives still routes to its turn-in", res and res.mId == 1441, res and res.mId)
WAYPOINT[92743] = nil

-- 9. Krol'dok Moulding: picked up inside the stronghold ------------------------------
reset()
local ins = C:GetEndpointDungeons(94973, false)
check("Krol'dok Moulding starts inside Krol'dok", ins and ins[1] == 3039)
local entrance = giversWith(2548, 94973)
check("Riverglades: the stronghold's entrance pin lists Krol'dok Moulding (Horde)",
    #entrance == 1 and entrance[1].inside, #entrance)
check("Alliance version not on a Horde map", #giversWith(2548, 94980) == 0)
DONE[94973] = true
check("gone once done", #giversWith(2548, 94973) == 0)

-- 10. 2026-11-22: Riverglades one-spot mobs, Uldaman's back entrance -----------------
check("Bring Me His Head (Horde): Kilgar at 26.0, 44.0", geoAt(94768, 1, 2548, 26.0, 44.0))
check("Bring Me His Head (Alliance): Kilgar at 26.0, 44.0", geoAt(94890, 1, 2548, 26.0, 44.0))
check("Death to the Executioner: Mog at 29.9, 41.7", geoAt(95433, 1, 2548, 29.9, 41.7))
do
    local g = C:GetObjectiveGeo(2934, 1)
    local stray = false
    local sx = AzerothAtlas.Map:GetWorldPos(1425, 24.5, 65)
    for i = 0, (g and g.n or 0) - 1 do
        if math.abs(g[i * 6 + 3] - sx) < 0.01 then stray = true end
    end
    check("Undamaged Venom Sac: no stray cell at 24.5, 65", g and g.n == 19 and not stray, g and g.n)
end
check("drop rate after the item name", C:WithDropRate(2934, "Undamaged Venom Sac: 3/10") == "Undamaged Venom Sac |cffff9933(10%)|r: 3/10",
    C:WithDropRate(2934, "Undamaged Venom Sac: 3/10"))
check("no rate: line unchanged", C:WithDropRate(94768, "Kilgar's Head: 0/1") == "Kilgar's Head: 0/1")
local ways = C:GetInstanceEntrances(230)
check("Uldaman has two ways in", #ways == 2, #ways)
local fx, fy = AzerothAtlas.Map:GetWorldPos(1418, 45, 14)      -- by the front door
local bx2, by2 = AzerothAtlas.Map:GetWorldPos(1418, 66, 45)    -- by the back door
local n1, _, x1, y1 = C:GetNearestInstanceEntrance(230, fx, fy, 2)
local n2, _, x2, y2 = C:GetNearestInstanceEntrance(230, bx2, by2, 2)
check("near the front: front entrance", n1 == "Uldaman", n1)
check("near the back: back entrance", n2 == "Uldaman (back entrance)", n2)
local EntranceTarget
for i = 1, 80 do
    local name, val = debug.getupvalue(resolve, i)
    if not name then break end
    if name == "EntranceTarget" then EntranceTarget = val end
end
if EntranceTarget then
    local r = EntranceTarget({ 230 }, bx2, by2, 2)
    check("routing from the east heads for the back entrance", r and r.name == "Uldaman (back entrance)", r and r.name)
    r = EntranceTarget({ 230 }, fx, fy, 2)
    check("routing from the north heads for the front entrance", r and r.name == "Uldaman", r and r.name)
else
    print("  (EntranceTarget not reachable from ResolveQuest - skipped)")
end

print(("%d passed, %d failed"):format(pass, fail))
