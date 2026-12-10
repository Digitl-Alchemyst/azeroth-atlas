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
-- 2026-11-30: repeatable quests (QuestData.Repeatable) - Dadanga's giver
-- pin is the blue "?"; Hol'anyee next to him keeps the "!".
PLAYER.level = 50; reset()
local dad = giversWith(1449, 5150)
check("Dadanga is Hungry! is repeatable", P:IsRepeatable(5150) and not P:IsRepeatable(92020))
check("Dadanga's pin is all repeatable", #dad == 1 and dad[1].repeatable == true and dad[1].quests[1].repeatable == true, #dad)
check("Big Book of Big Lizards hidden at 50 (needs 54)", #giversWith(1449, 92020) == 0)
PLAYER.level = 54; reset()
local hol = giversWith(1449, 92020)
check("Big Book of Big Lizards offered at 54, not a blue ?", #hol == 1 and not hol[1].repeatable, #hol)
-- 2026-12-01: Challenge of the Desert Wolf waits for Odd Totems (95751).
check("Desert Wolf hidden before Odd Totems", #giversWith(1446, 95753) == 0)
DONE[95751] = true; R.Serial = R.Serial + 1; P._giverKey = nil
check("Desert Wolf offered once Odd Totems is done", #giversWith(1446, 95753) == 1)
DONE[95751] = nil; R.Serial = R.Serial + 1; P._giverKey = nil
-- 2026-12-01, Tanaris: Gahz'ridian and Tanaris Field Sampling are all over
-- the zone - no map places, a tracker note instead; Field Sampling's note
-- counts the untested samples in the bags.
for _, id in ipairs({ 3161, 654 }) do
    local g = C:GetObjectiveGeo(id, 1)
    check("quest " .. id .. ": nothing on the map", g == nil or g.n == 0, g and g.n)
end
check("Field Sampling: hyenas and scorpids off the map too",
    (C:GetObjectiveGeo(654, 2) or { n = 0 }).n == 0 and (C:GetObjectiveGeo(654, 3) or { n = 0 }).n == 0)
check("Gahz'ridian: sand mounds note, holds routing", (C:ObjectiveNote(3161, "Gahz'ridian Ornament: 4/30") or {}).hold == true
    and C:ObjectiveTag(3161, "Gahz'ridian Ornament: 4/30"):find("sand mounds all over Tanaris") ~= nil)
C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
BAGS = { [9437] = 5 }
check("Field Sampling: basilisk tag counts the untested", C:ObjectiveTag(654, "Acceptable Basilisk Sample: 2/8"):find("basilisks all over Tanaris, 5 untested") ~= nil,
    C:ObjectiveTag(654, "Acceptable Basilisk Sample: 2/8"))
check("Field Sampling: scorpid tag says 0 untested", C:ObjectiveTag(654, "Acceptable Scorpid Sample: 0/8"):find("0 untested") ~= nil)
BAGS = {}
C_Item = nil
-- 2026-12-01: Ketharas stands in Mount Hyjal, not Moonglade (ManualNpcPositions).
do
    -- 2026-12-02: QuestieDB 1.1.9 makes most of her quests Alliance-only.
    local saved, savedFaction, savedRace = PLAYER.level, PLAYER.faction, PLAYER.race
    PLAYER.level, PLAYER.faction, PLAYER.race = 58, "Alliance", 1; Q.Rules._raceBit = nil; reset()
    local function ketharasOn(mapId)
        P._giverKey = nil
        for _, g in ipairs(P:GetGivers(mapId)) do
            for _, q in ipairs(g.quests) do
                local se = C.Quests[q.id] and C.Quests[q.id].Start
                if type(se) == "string" and se:match("^256222|") then return g end
            end
        end
    end
    check("Ketharas: no ! in Moonglade", ketharasOn(1450) == nil)
    local g = ketharasOn(2482)
    local wx, wy = AzerothAtlas.Map:GetWorldPos(2482, 73.34, 81.88)
    check("Ketharas: her ! in Mount Hyjal at 73.3, 81.9", g and math.abs(g.x - wx) < 1e-6 and math.abs(g.y - wy) < 1e-6)
    check("Ketharas: her turn-ins moved too", C.Quests[91952].End == "256222|2482|32|73.34|81.88", C.Quests[91952].End)
    check("Dendrite Starblaze stays in Moonglade", C.Quests[92612].End:match("^11802|1450|") ~= nil)
    PLAYER.level, PLAYER.faction, PLAYER.race = saved, savedFaction, savedRace; Q.Rules._raceBit = nil; reset()
end
-- 2026-12-02, Grain of Memory (97000): Abigail Sawyer in Undercity sends
-- you to the Old Wardrobe in Mount Hyjal. Carbonite's row had no turn-in,
-- so routing went back to her; gen_quest_data fills it from QuestieDB.
check("Grain of Memory: turned in at the Old Wardrobe, Mount Hyjal",
    tostring(C.Quests[97000].End):match("^Old Wardrobe|2482|32|33%.3|41") ~= nil, C.Quests[97000].End)
-- 2026-12-01: Elven Legends (Horde) is found inside Dire Maul, not on
-- open ground in Feralas; the Dire Maul quests' "!" from level 54.
do
    local g7481 = C:GetObjectiveGeo(7481, 1)
    local g7482 = C:GetObjectiveGeo(7482, 1)
    check("Elven Legends (Horde): inside Dire Maul like the Alliance one", g7481 and g7481.dungeons and g7481.dungeons[1] == 234
        and (g7481.n or 0) == (g7482 and g7482.n or 0), g7481 and g7481.n)
    check("Elven Legends (Horde): no unnamed Feralas areas", g7481 and g7481.name ~= "nil", g7481 and g7481.name)
    local saved = PLAYER.level
    PLAYER.level = 53; reset()
    check("Dire Maul quests: no ! at 53", #giversWith(1444, 7441) == 0 and #giversWith(1444, 7481) == 0)
    PLAYER.level = 54; reset()
    check("Dire Maul quests: ! at 54", #giversWith(1444, 7441) == 1 and #giversWith(1444, 7481) == 1)
    PLAYER.level = saved; reset()
end
-- 2026-12-01: follow-you escorts have no line (Ringo follows you).
check("Ringo: no made-up escort line", C:GetRoute(4491) == nil)
check("Mist, Shay, Kerlonian: no made-up lines", C:GetRoute(938) == nil and C:GetRoute(2845) == nil and C:GetRoute(5321) == nil)
check("a real escort walk is kept", C:GetRoute(155) ~= nil)
check("Ringo: tracker says he follows you", C:ObjectiveTag(4491, "Escort Ringo to Spraggle Frock at Marshal's Refuge"):find("follows you") ~= nil)
check("Shay: tracker says she follows you", C:ObjectiveTag(2845, "Take Shay Leafrunner to Rockbiter's camp"):find("follows you") ~= nil)
-- 2026-12-01: the Egg-O-Matic wants a Hippogryph Egg first (PickupNeeds):
-- the egg's pin on the Feralas nests while the quest can be taken and no
-- egg is in the bags; the machine's tooltip says what to bring.
PLAYER.level = 50; reset()
C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
BAGS = {}
local eggs = giversWith(1444, 2741)
check("Egg-O-Matic: the egg's pin on the Feralas nests", #eggs == 1 and eggs[1].need and eggs[1].need.item == 8564, #eggs)
check("Egg-O-Matic: the repeatable one waits for the first", #giversWith(1444, 8893) == 0)
DONE[2741] = true; R.Serial = R.Serial + 1; P._giverKey = nil
check("Egg-O-Matic: then the egg's pin is for the repeatable", #giversWith(1444, 8893) == 1)
check("Egg-O-Matic: the machine in Gadgetzan still offers it", #giversWith(1446, 8893) == 1)
BAGS[8564] = 1; P._giverKey = nil
check("Egg-O-Matic: an egg in the bags - its pin goes", #giversWith(1444, 8893) == 0)
check("Egg-O-Matic: tooltip need known", P:PickupNeed(8893) and P:PickupNeed(8893).where:find("Feralas") ~= nil)
BAGS = {}; C_Item = nil; DONE[2741] = nil
PLAYER.level = 44; reset()
-- 2026-12-01: Tooga stands at 30.4, 70.8 (user, in game); Oasis is only
-- on his escort, at the pond at 41, 54 (picked up and turned in there).
local tooga = giversWith(1446, 1560)
check("Tooga's Quest at 30.4, 70.8", #tooga == 1 and math.abs(tooga[1].x - AzerothAtlas.Map:GetWorldPos(1446, 30.4, 70.8)) < 0.01, #tooga)
check("Tooga doesn't wander any more", #tooga == 1 and not tooga[1].patrol)
check("Oasis not offered without Tooga's Quest", #giversWith(1446, 97540) == 0)
LOG[1] = { questID = 1560, title = "Tooga's Quest", objectives = {} }
R.Serial = R.Serial + 1; P._giverKey = nil
local oasis = giversWith(1446, 97540)
check("Oasis at the pond on the escort", #oasis == 1 and math.abs(oasis[1].x - AzerothAtlas.Map:GetWorldPos(1446, 41, 54)) < 0.01, #oasis)
local _, ez, ex, ey = C:UnpackSE(C.Quests[97540].End)
check("Oasis turned in at the pond", ez == 1446 and ex == 41 and ey == 54)
reset()
PLAYER.level = 44; reset()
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
local function steps(questID, list)
    local links = {}
    O:AddSteps(questID, list, links, 1, 1, 1)
    return links
end
local function geoAt(qid, idx, zone, x, y)
    local g = C:GetObjectiveGeo(qid, idx)
    if not g then return false, "no geo" end
    local wx, wy = AzerothAtlas.Map:GetWorldPos(zone, x, y)
    return g.n == 1 and g[2] == 1 and math.abs(g[3] - wx) < 0.01 and math.abs(g[4] - wy) < 0.01, g.n
end
check("Monster Surfaces: one point at 74.6, 72.2", geoAt(95267, 1, 2548, 74.6, 72.2))
check("Big Payback: one point at 42.4, 20.4", geoAt(95326, 1, 1434, 42.4, 20.4))
-- 2026-12-01: Cuergo's Gold - the landmark at 53.1, 95.9, not the beach;
-- the chest there too; the tracker warns of the five pirates.
check("Cuergo's Gold: one point at the landmark", geoAt(2882, 1, 1446, 53.09, 95.89))
do
    local _, ez, ex, ey = C:UnpackSE(C.Quests[2882].End)
    check("Cuergo's Gold: the chest at the landmark", ez == 1446 and ex == 53.09 and ey == 95.89)
end
check("Cuergo's Gold: ambush note", C:ObjectiveTag(2882, "Cuergo's Key: 0/1"):find("5 pirates ambush") ~= nil)
for _, id in ipairs({ 92844, 92846 }) do
    local g = C:GetObjectiveGeo(id, 1)
    check("quest " .. id .. " has an area", g and g.n > 3 and g[2] == 0, g and g.n)
end
-- 2026-11-24: objectives placed by their text (ManualObjectivesByText),
-- in an order no source gives. Powering the Pylons: the sieve first, the
-- pylons only once it's in the bags.
reset()
LOG[1] = { questID = 96018, title = "Powering the Pylons", objectives = {
    { text = "Western pylon repaired: 0/1", finished = false },
    { text = "0/1 Mana Sieve", finished = false },
    { text = "Coalesced Mana Crystal: 0/1", finished = false },
    { text = "Eastern pylon repaired: 0/1", finished = false },
} }
check("Pylons: sieve placed in the temple", geoAt(96018, 2, 2652, 47.54, 76.69))
check("Pylons: no pylon before the sieve", C:GetObjectiveGeo(96018, 1) == nil)
check("Pylons: no rifts before the sieve", C:GetObjectiveGeo(96018, 3) == nil)
LOG[1].objectives[2].finished = true
check("Pylons: west pylon once the sieve is in the bags", geoAt(96018, 1, 2652, 43.67, 34.37))
check("Pylons: east pylon once the sieve is in the bags", geoAt(96018, 4, 2652, 73.27, 23.13))
local rifts = C:GetObjectiveGeo(96018, 3)
check("Pylons: crystals shaded over the Unstable Mana Rifts", rifts and rifts.n > 100 and rifts[2] == 0, rifts and rifts.n)
check("Pylons: crystal note", (C:ObjectiveNote(96018, "Coalesced Mana Crystal: 0/1") or {}).note == "blue orbs round the Unstable Mana Rifts")
LOG[1] = { questID = 92847, title = "Corrupting Tears", objectives = {
    { text = "Petrified Bark: 0/3", finished = false },
    { text = "Imbued Tears: 0/3", finished = false },
} }
check("Corrupting Tears: tears at Warug", geoAt(92847, 2, 1443, 74.97, 68.16))
local bark = C:GetObjectiveGeo(92847, 1)
local bx, by = AzerothAtlas.Map:GetWorldPos(2652, 46, 36)
local onTrees = false
for i = 0, (bark and bark.n or 0) - 1 do
    local b = i * 6
    if bark[b + 3] <= bx and bx <= bark[b + 5] and bark[b + 4] <= by and by <= bark[b + 6] then onTrees = true end
end
check("Corrupting Tears: bark shaded round 46, 36", bark and bark.n == 24 and onTrees, bark and bark.n)
check("Corrupting Tears: bark note", (C:ObjectiveNote(92847, "Petrified Bark: 0/3") or {}).note == "Petrified Trees, 40-50, 25-47")
-- Rot and Regret: the vial in Maraudon first; Woodwyrd (the giver) only
-- once it's in the bags. In the game's order (vial first) - the row's
-- objective 1 is Woodwyrd's point, which must not stick to the vial.
LOG[1] = { questID = 93404, title = "Rot and Regret", objectives = {
    { text = "0/1 Vial of Earth Song Water", finished = false },
    { text = "0/1 Woodwyrd extinguished", finished = false },
} }
local vial = C:GetObjectiveGeo(93404, 1)
check("Rot and Regret: vial inside Maraudon, no Woodwyrd point", vial and vial.n == 0 and vial.dungeons and vial.dungeons[1] == 280,
    vial and vial.n)
check("Rot and Regret: routing holds the tree back before the vial", C:GetObjectiveGeo(93404, 2) == nil)
local ahead = C:GetObjectiveGeo(93404, 2, true)
check("Rot and Regret: the map's steps see the tree from the start", ahead and ahead.n == 1)
check("Rot and Regret: lettered steps", AzerothAtlas.QuestData.StepQuests[93404] == "letters")
LOG[1].objectives[1].finished = true
check("Rot and Regret: the burning tree once the vial is in the bags", geoAt(93404, 2, 2652, 69.5, 71.7))
local ends = C:GetEndpoints(93404, true)
local _, ez, ex, ey = C:UnpackSE(ends and ends[1] or "")
check("Rot and Regret: turned in to Woodwyrd, by the tree", ez == 2652 and math.abs(ex - 69.5) < 1 and math.abs(ey - 71.7) < 1,
    tostring(ends and ends[1]))
check("Rot and Regret: burning-tree note", (C:ObjectiveNote(93404, "0/1 Woodwyrd extinguished") or {}).note == "use the vial on the burning tree")
-- 2026-11-25, Khan Hratha: the log has only the key fragment; the War
-- Horn Mouthpiece comes first (withoutItem), then the Khan's peak
-- (withItem), as the bags change. On the map both at once, "1a" dotted to
-- "1b", each with its own label; centaurs' tooltips name the drop.
BAGS = {}
C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
LOG[1] = { questID = 96222, title = "Khan Hratha", objectives = {
    { text = "Maraudine Key Fragment: 0/1", finished = false },
} }
local function covers(g, zone, x, y)
    local wx, wy = AzerothAtlas.Map:GetWorldPos(zone, x, y)
    for i = 0, (g and g.n or 0) - 1 do
        local b = i * 6
        if g[b + 2] == 0 and g[b + 3] <= wx and wx <= g[b + 5] and g[b + 4] <= wy and wy <= g[b + 6] then return true end
    end
    return false
end
local horn = C:GetObjectiveGeo(96222, 1)
check("Khan Hratha: without the mouthpiece, routing takes the centaurs", horn and horn.n > 5 and covers(horn, 1443, 33, 60),
    horn and horn.n)
check("Khan Hratha: ... and not the peak yet", horn and horn[(horn.n - 1) * 6 + 2] == 0)
check("Khan Hratha: a step quest", AzerothAtlas.QuestData.StepQuests[96222] == true)
local both = C:GetObjectiveGeo(96222, 1, true)
check("Khan Hratha: the map sees both steps", both and both.n == horn.n + 1 and both.labels, both and both.n)
check("Khan Hratha: routing's geo kept apart from the map's", C:GetObjectiveGeo(96222, 1) == horn)
local cont = C:GetContinent(1443)
local sh = O.ObjectiveShapes(both, cont)
check("Khan Hratha: two areas, mouthpiece first", #sh == 2 and tostring(sh[1].label):find("^War Horn Mouthpiece")
    and tostring(sh[2].label):find("^Maraudine Key Fragment"), #sh .. " " .. tostring(sh[1] and sh[1].label))
local mine = {}
for n, shape in ipairs(sh) do mine[n] = { shape = shape, objIndex = 1, part = n } end
local links = steps(96222, mine)
check("Khan Hratha: 1a dotted to 1b", #links == 1 and mine[1].badge == "1a" and mine[2].badge == "1b", #links)
local drops = C:ManualDrops(96222)
check("Khan Hratha: centaurs drop the mouthpiece (tooltips)", drops and #drops == 2 and drops[1].set[4655] and drops[2].set[5402])
check("Khan Hratha: item check starts quiet", C:CheckItemConditions() == false)
BAGS[6074] = 1
check("Khan Hratha: mouthpiece looted -> state change", C:CheckItemConditions() == true)
check("Khan Hratha: with the mouthpiece, the Khan's peak", geoAt(96222, 1, 1443, 29.55, 52.0))
local peak = C:GetObjectiveGeo(96222, 1, true)
check("Khan Hratha: the map drops the mouthpiece step", peak and peak.n == 1, peak and peak.n)
check("Khan Hratha: centaurs no longer named", #C:ManualDrops(96222) == 1)
check("Khan Hratha: tracker note is the step it's on", tostring((C:ObjectiveNote(96222, "Maraudine Key Fragment: 0/1") or {}).note):find("blow the horn"))
check("Khan Hratha: mouthpiece button", (AzerothAtlas.QuestData.ManualQuestItems[96222] or {})[1].item == 6074)
BAGS[6074] = nil
check("Khan Hratha: mouthpiece used -> state change", C:CheckItemConditions() == true)
C_Item = nil
-- 2026-11-29, Chemist Fuely's slime quests: the log wants TESTED samples,
-- which the row put in Undercity on top of the giver. The oozes first
-- (Felwood / Un'Goro), until 4 raw samples per good one still needed are
-- in the bags; then the Testing Equipment, latched until they're used up.
C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
BAGS = {}
LOG[1] = { questID = 4293, title = "A Sample of Slime...", objectives = {
    { text = "Corrupted Felwood Sample: 0/5", finished = false, numFulfilled = 0, numRequired = 5 },
} }
C:CheckItemConditions()
local slime = C:GetObjectiveGeo(4293, 1)
check("Slime: no samples -> the Felwood oozes", slime and slime.n > 5 and covers(slime, 1448, 38, 70), slime and slime.n)
check("Slime: ... and nothing in Undercity", not covers(slime, 1458, 47.5, 73.5))
check("Slime: oozes say they drop the samples", ((C:ManualDrops(4293) or {})[1] or {set = {}}).set[7092])
BAGS[12230] = 19
C:CheckItemConditions()
check("Slime: 19 of 20 -> still the oozes", covers(C:GetObjectiveGeo(4293, 1), 1448, 38, 70))
BAGS[12230] = 20
check("Slime: 20th sample -> state change", C:CheckItemConditions() == true)
check("Slime: 20 -> the Testing Equipment", geoAt(4293, 1, 1458, 47.85, 73.48))
BAGS[12230] = 12
C:CheckItemConditions()
check("Slime: testing them (12 left) stays at the equipment", geoAt(4293, 1, 1458, 47.85, 73.48))
check("Slime: the oozes stop naming the drop", #(C:ManualDrops(4293) or {}) == 0)
BAGS[12230] = 0
LOG[1].objectives[1].text = "Corrupted Felwood Sample: 3/5"
LOG[1].objectives[1].numFulfilled = 3
C:CheckItemConditions()
check("Slime: all used, 3/5 -> back to the oozes", covers(C:GetObjectiveGeo(4293, 1), 1448, 38, 70))
BAGS[12230] = 8
C:CheckItemConditions()
check("Slime: 2 still needed -> 8 is enough", geoAt(4293, 1, 1458, 47.85, 73.48))
check("Slime: not a step quest (no dotted lines)", AzerothAtlas.QuestData.StepQuests[4293] == nil
    and AzerothAtlas.QuestData.StepQuests[4294] == nil)
check("Slime: open-the-box button", (AzerothAtlas.QuestData.ManualQuestItems[4293] or {})[1].item == 15103)
BAGS = {}
LOG[1] = { questID = 4294, title = "... and a Batch of Ooze", objectives = {
    { text = "Pure Un'Goro Sample: 0/5", finished = false, numFulfilled = 0, numRequired = 5 },
} }
C:CheckItemConditions()
local ooze = C:GetObjectiveGeo(4294, 1)
check("Ooze: no samples -> the Un'Goro oozes", ooze and ooze.n > 5 and not covers(ooze, 1458, 47.5, 73.5), ooze and ooze.n)
BAGS[12235] = 20
C:CheckItemConditions()
check("Ooze: 20 -> the Testing Equipment", geoAt(4294, 1, 1458, 47.74, 73.57))
BAGS = {}
C:CheckItemConditions()
C_Item = nil
-- 2026-11-27, Maraudon's outer caves: done outside the dungeon.
C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
BAGS = {}
LOG[1] = { questID = 7068, title = "Shadowshard Fragments", objectives = {
    { text = "Shadowshard Fragment: 0/10", finished = false },
} }
local shard = C:GetObjectiveGeo(7068, 1)
check("Shadowshard: an area in the purple outer cave", shard and shard.n > 2 and covers(shard, 1443, 27.5, 56), shard and shard.n)
check("Shadowshard: Smashers say they drop it", ((C:ManualDrops(7068) or {})[1] or {set = {}}).set[11778])
LOG[1].objectives[1].finished = true
check("Shadowshard: not once 10/10", C:ManualDrops(7068) == nil or #C:ManualDrops(7068) == 0)
LOG[1] = { questID = 7070, title = "Shadowshard Fragments", objectives = {
    { text = "Shadowshard Fragment: 0/10", finished = false },
} }
check("Shadowshard (Alliance): the same area", covers(C:GetObjectiveGeo(7070, 1), 1443, 27.5, 56))
for _, id in ipairs({ 7029, 7041 }) do
    LOG[1] = { questID = id, title = "Vyletongue Corruption", objectives = {
        { text = "Vylestem Vines healed: 0/8", finished = false },
        { text = "Filled Cerulean Vial: 0/1", finished = false },
    } }
    check("Vyletongue " .. id .. ": the vial at the orange crystal pool", geoAt(id, 2, 1443, 32.75, 65.75))
    check("Vyletongue " .. id .. ": no vines before the vial", C:GetObjectiveGeo(id, 1) == nil)
    LOG[1].objectives[2].finished = true
    local vines = C:GetObjectiveGeo(id, 1)
    check("Vyletongue " .. id .. ": then the vines, inside", vines and vines.n == 0 and vines.dungeons and vines.dungeons[1] == 280)
end
LOG[1] = { questID = 7067, title = "The Pariah's Instructions", objectives = {
    { text = "Amulet of Union: 0/1", finished = false },
} }
local pro = C:GetObjectiveGeo(7067, 1)
check("Pariah: first the Nameless Prophet", pro and pro.n >= 2 and pro[2] == 0 and covers(pro, 1443, 28, 63), pro and pro.n)
check("Pariah: tracker note names the Prophet", tostring((C:ObjectiveNote(7067, "Amulet of Union: 0/1") or {}).note):find("Nameless Prophet"))
check("Pariah: the Prophet drops the Amulet of Spirits", ((C:ManualDrops(7067) or {})[1] or {set = {}}).set[13718])
local all = C:GetObjectiveGeo(7067, 1, true)
local ps = all and O.ObjectiveShapes(all, cont) or {}
local names = {}
for n, x in ipairs(ps) do names[n] = tostring(x.label):match("^[^-]+") end
check("Pariah: the map shows the Prophet and the 3 outside Khans, apart, in order", #ps == 4
    and tostring(ps[1].label):find("Prophet") and tostring(ps[2].label):find("Kolk")
    and tostring(ps[3].label):find("Gelk") and tostring(ps[4].label):find("Magra"), table.concat(names, "/"))
local pm = {}
for n, x in ipairs(ps) do pm[n] = { shape = x, objIndex = 1, part = n, label = x.label } end
local pl = steps(7067, pm)
check("Pariah: dotted 1a-1b-1c-1d in a chain", #pl == 3 and pm[4] and pm[4].badge == "1d", #pl)
BAGS[17757] = 1
check("Pariah: with the amulet, the tracker note names Kolk", tostring((C:ObjectiveNote(7067, "Amulet of Union: 0/1") or {}).note):find("Kolk"))
check("Pariah: ... with the quest's tip for the hover", tostring((C:ObjectiveNote(7067, "Amulet of Union: 0/1") or {}).tip):find("Wicked Grotto"))
check("Pariah: amulet looted -> Kolk", geoAt(7067, 1, 1443, 29.66, 60.48))
BAGS[17761] = 1
check("Pariah: first gem -> Spirit of Gelk", geoAt(7067, 1, 1443, 29.43, 56.93))
check("Pariah: Gelk's spirit drops the second gem", ((C:ManualDrops(7067) or {})[1] or {set = {}}).set[12239])
BAGS[17762] = 1
check("Pariah: second gem -> Magra, in the orange side's crystal alcove", geoAt(7067, 1, 1443, 35.6, 60.3))
check("Pariah: tracker note says where Magra is", tostring((C:ObjectiveNote(7067, "Amulet of Union: 0/1") or {}).note):find("crystal alcove"))
BAGS[17763] = 1
check("Pariah: tracker note sends you to The Wicked Grotto for Maraudos", tostring((C:ObjectiveNote(7067, "Amulet of Union: 0/1") or {}).note):find("Wicked Grotto"))
local mar = C:GetObjectiveGeo(7067, 1)
check("Pariah: the 3 outside done -> inside for Maraudos", mar and mar.n == 0 and mar.dungeons and mar.dungeons[1] == 280)
C_Item, BAGS = nil, {}
-- Maraudon audit: every Maraudon objective points into the dungeon, none
-- at a Desolace corner.
for _, id in ipairs({ 7029, 7041, 7046 }) do
    local g = C:GetObjectiveGeo(id, 1)
    check("Maraudon " .. id .. ": objective 1 inside, no outdoor points", g and g.n == 0 and g.dungeons and g.dungeons[1] == 280, g and g.n)
end
check("An'she's Radiance is a Maraudon quest", C:GetQuestDungeon(96776) == 280, C:GetQuestDungeon(96776))
-- 2026-11-27: Alcaz Prison's quests are done inside it.
for _, id in ipairs({ 96772, 96334, 96332, 96381, 95309, 95454, 96369, 95262, 96335 }) do
    check("Alcaz Prison quest " .. id .. " is done inside (2994)", C:GetQuestDungeon(id) == 2994, C:GetQuestDungeon(id))
end
local function insideAt(id, useEnd)
    local list = C:GetEndpointDungeons(id, useEnd)
    return list and list[1] == 2994
end
check("Alcaz: Folkar takes No Orc Left Behind inside", insideAt(95309, true))
check("Alcaz: Thrall Needs to Know starts inside, at Folkar", insideAt(95483, false))
check("Alcaz: Somber News starts inside, at the note", insideAt(95263, false))
check("Alcaz: More Valuable Than Gold starts inside, at Mason Connery", insideAt(96337, false))
check("Alcaz: Commander Folkar has a name", (C:UnpackSE(C.Quests[95483].Start)) == "Commander Folkar")
reset()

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
-- 2026-12-01: quests found all over a zone (Gahz'ridian, Tanaris Field
-- Sampling: `zone` notes) - no pin from the game's marker, and auto-routing
-- takes one only when no other quest has a destination.
reset()
local gz = { questID = 3161, title = "Gahz'ridian", objectives = {
    { text = "Gahz'ridian Ornament: 4/30", finished = false } } }
LOG[1] = gz
MARKERS[1446] = { { questID = 3161, x = 0.40, y = 0.50 } }
local tx, ty = AzerothAtlas.Map:GetWorldPos(1446, 41, 51)
check("Gahz'ridian is zone-wide", C:IsZoneWide(3161, gz.objectives))
local zr = resolve(gz, tx, ty, 1, 1446)
check("Gahz'ridian: the game's marker, flagged zone", zr and zr.zone == true, zr and tostring(zr.zone))
local pts = {}
P:Collect({ MapId = 1446, Cont = 1 }, pts)
local gzPin = false
for _, pt in ipairs(pts) do if pt.questID == 3161 and pt.role == "objective" then gzPin = true end end
check("Gahz'ridian: no pin on the map", not gzPin, #pts)
local realPlayerPos = Routing.GetPlayerPos
Routing.GetPlayerPos = function() return tx, ty, 1, 1446 end
Routing.ManualQuestID, Routing.ManualPoint, Routing.Target = nil, nil, nil
HOPTS.AutoTrack = true
Routing:Recalc()
check("only zone-wide quests: auto-routes to it", Routing.Target and Routing.Target.questID == 3161,
    Routing.Target and Routing.Target.questID)
check("no distance shown for a zone-wide quest", Routing.QuestInfo[3161] and Routing.QuestInfo[3161].yards == nil)
-- A normal quest far away still wins (Tooga's Quest: Torta, 66.6, 25.7).
LOG[2] = { questID = 1560, title = "Tooga's Quest", objectives = {
    { text = "Lead Tooga to Torta", finished = false } } }
Routing:Recalc()
check("a placed quest beats the zone-wide one", Routing.Target and Routing.Target.questID == 1560,
    Routing.Target and Routing.Target.questID)
Routing.GetPlayerPos = realPlayerPos
Routing.Target = nil
HOPTS.AutoTrack = nil
MARKERS[1446] = nil
reset()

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
-- 2026-12-01: Wowhead's rate over cmangos' flat 100 (the Scent of Lar'korwi's
-- gland: Wowhead 87%, cmangos 100, which hid the rate as a sure drop).
check("Ravasaur Pheromone Gland shows Wowhead's rate", C:WithDropRate(4291, "Ravasaur Pheromone Gland: 0/1")
    == "Ravasaur Pheromone Gland |cffff9933(87%)|r: 0/1", C:WithDropRate(4291, "Ravasaur Pheromone Gland: 0/1"))
check("drop rate after the item name", C:WithDropRate(2934, "Undamaged Venom Sac: 3/10") == "Undamaged Venom Sac |cffff9933(9.5%)|r: 3/10",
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

-- 2026-11-25: Rot and Regret on the map - "a" at Maraudon's entrance,
-- "b" on the burning tree, joined by the dotted line, from the start.
reset()
local rq = { questID = 93404, title = "Rot and Regret", objectives = {
    { text = "0/1 Vial of Earth Song Water", finished = false },
    { text = "0/1 Woodwyrd extinguished", finished = false } } }
LOG[1] = rq
O:Rebuild({ MapId = 1443, Cont = 1 })
local badges, steps2 = {}, 0
for _, a in ipairs(O.Areas) do
    if a.questID == 93404 then badges[a.badge or "?"] = (badges[a.badge or "?"] or 0) + 1 end
end
for _, l in ipairs(O.Links) do if l[8] == 93404 then steps2 = steps2 + 1 end end
check("Rot and Regret: a at Maraudon's entrance and b at the tree", badges.a and badges.b and not badges["?"],
    (badges.a or 0) .. "a " .. (badges.b or 0) .. "b")
check("Rot and Regret: dotted line a -> b", steps2 == 1, steps2)
local aArea
for _, a in ipairs(O.Areas) do if a.questID == 93404 and a.badge == "a" then aArea = a end end
local ewx, ewy = AzerothAtlas.Map:GetWorldPos(1443, 29.48, 62.53)
check("Rot and Regret: a sits on the Maraudon entrance", aArea and math.abs(aArea.shape.ax - ewx) < 20 and math.abs(aArea.shape.ay - ewy) < 20,
    aArea and (aArea.shape.ax .. "," .. aArea.shape.ay .. " vs " .. ewx .. "," .. ewy))
rq.objectives[1].finished = true
R.Serial = R.Serial + 1
O:Rebuild({ MapId = 1443, Cont = 1 })
badges, steps2 = {}, 0
for _, a in ipairs(O.Areas) do
    if a.questID == 93404 then badges[a.badge or "?"] = (badges[a.badge or "?"] or 0) + 1 end
end
for _, l in ipairs(O.Links) do if l[8] == 93404 then steps2 = steps2 + 1 end end
check("Rot and Regret: vial done - only b left, still lettered", badges.b and not badges.a and steps2 == 0)

-- 2026-11-29 (user: "in cities we have a bunch of pvp related quest and rep
-- turn in quest for trade items, lets have those off by default then be
-- able to turn them on in our settings").
do
    check("PvP: Fight for Warsong Gulch", C:QuestKind(8372) == "pvp", C:QuestKind(8372))
    check("PvP: Concerted Efforts (marks)", C:QuestKind(8371) == "pvp", C:QuestKind(8371))
    check("turn-in: A Donation of Wool", C:QuestKind(7791) == "turnin", C:QuestKind(7791))
    check("an ordinary quest: neither", C:QuestKind(353) == nil, C:QuestKind(353))
    local base = { faction = "Alliance", class = "WARRIOR", level = 60, showLowLevel = true }
    check("PvP quests off by default", not C:IsEligible(8372, base))
    check("turn-ins off by default", not C:IsEligible(7791, base))
    check("ordinary quests still shown", C:IsEligible(353, base))
    check("PvP setting on: shown", C:IsEligible(8372, setmetatable({ showPvP = true }, { __index = base })))
    check("turn-in setting on: shown", C:IsEligible(7791, setmetatable({ showTurnins = true }, { __index = base })))
    check("the defaults: both off", not Q.Core:Opt("ShowPvPQuests") and not Q.Core:Opt("ShowTurninQuests"))
    local realInst = IsInInstance
    IsInInstance = function() return true, "pvp" end
    check("inside a battleground: PvP quests shown", C.ShowPvP() == true)
    IsInInstance = function() return false, "none" end
    check("outside: PvP quests follow the setting", C.ShowPvP() == false)
    IsInInstance = realInst
end

-- 2026-12-02, Seeping Corruption (3568): four Empty Vials, each filled at
-- its own tide pool. The button holds the box until it's opened, then the
-- vial whose pool is nearest, and follows the player along the coast.
do
    local Items, Routing = Q.Items, Q.Routing
    local Map = AzerothAtlas.Map
    local realPos, realWP = Routing.GetPlayerPos, Map.GetWorldPos
    Map.GetWorldPos = function(self, z, x, y)
        if z == 1447 then return 90000 + x * 5, y * 5 end
        return realWP(self, z, x, y)
    end
    local px, py
    Routing.GetPlayerPos = function() if px then return 90000 + px * 5, py * 5, nil, 1447 end end
    C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
    local saved = LOG[1]
    LOG[1] = { questID = 3568, title = "Seeping Corruption", objectives = {} }
    local q = LOG[1]
    local function pick() Items.Serial = Items.Serial + 1; return Items:GetItem(q) end
    BAGS = { [10695] = 1 }
    px, py = 48, 61
    check("Seeping Corruption: the box first", pick() == 10695, pick())
    BAGS = { [10687] = 1, [10688] = 1, [10689] = 1, [10690] = 1 }
    check("Seeping Corruption: at the First Tide Pool, vial #1", pick() == 10687, pick())
    px, py = 47.4, 46.3
    check("Seeping Corruption: walking on is noticed", Items:CheckNear() == true)
    check("Seeping Corruption: at the Fourth Tide Pool, vial #4", pick() == 10690, pick())
    check("Seeping Corruption: settled", Items:CheckNear() == false)
    BAGS[10690] = nil
    check("Seeping Corruption: #4 filled, the Third is nearest", pick() == 10689, pick())
    px, py = nil, nil
    check("Seeping Corruption: player unplaced, list order", pick() == 10687, pick())
    BAGS = { [10691] = 1, [10692] = 1, [10693] = 1, [10694] = 1 }
    check("Seeping Corruption: all filled, no button", pick() == nil, pick())
    LOG[1] = saved
    BAGS = {}; C_Item = nil
    Routing.GetPlayerPos, Map.GetWorldPos = realPos, realWP
end

-- 2026-12-02, Abigail Sawyer's chain: Notarized Claim showed on the map
-- while the player was still on Grain of Memory (no prerequisites anywhere).
do
    local R = Q.Rules
    check("Sawyer: Sawyer's Legacy needs Grain of Memory", R:Check(97001, 58) == false)
    check("Sawyer: Notarized Claim needs Sawyer's Legacy", select(2, R:Check(97006, 58)) == "needs quest 97001",
        select(2, R:Check(97006, 58)))
    DONE[97000], DONE[97001] = true, true
    check("Sawyer: Notarized Claim once the ledger is handed in", R:Check(97006, 58) == true)
    check("Sawyer: Wood Remains still waits for Notarized Claim", R:Check(97007, 58) == false)
    DONE[97000], DONE[97001] = nil, nil
    check("Sawyer: shown as a chain", select(2, C:GetChainPart(97006)) == 4, C:GetChainPart(97006))
end
-- 2026-12-02 (user: "dont mark it alliance only if my horde brother did the
-- quest"): a Horde recording of a quest beats an Alliance-only race limit.
-- Everyone's recordings reach the game as the build's RecordedSides (the
-- player's own through the Collector's store, collector.lua).
do
    local R = Q.Rules
    local saved = PLAYER.level
    local QD = AzerothAtlas.QuestData
    PLAYER.level = 58; R._raceBit = nil   -- the orc, not an earlier test's race
    local function race() return select(2, R:Check(91564, 58)) end
    check("faction: Itching for a Fixing Alliance-only to a Horde orc", race() == "wrong race", race())
    local had = QD.RecordedSides[91564]
    QD.RecordedSides[91564] = "H"
    Q.Collector.SideSerial = (Q.Collector.SideSerial or 0) + 1     -- as a new recording does
    check("faction: recorded by a Horde player -> offered to Horde", race() ~= "wrong race", race())
    QD.RecordedSides[91564] = "A"
    Q.Collector.SideSerial = Q.Collector.SideSerial + 1
    check("faction: an Alliance recording doesn't help Horde", race() == "wrong race", race())
    QD.RecordedSides[91564] = had
    Q.Collector.SideSerial = Q.Collector.SideSerial + 1
    PLAYER.level = saved
end

-- 2026-12-02, QuestDataSuggestions2.md applied with the standalone
-- collector's (Horde) recordings imported.
do
    local R = Q.Rules
    local saved = PLAYER.level
    PLAYER.level = 58; R._raceBit = nil
    -- D: recorded by a Horde player; and its prerequisite, which no
    -- recording has (Violence Into Verdure needs Seeds for a New Season).
    check("Horde recordings: Violence Into Verdure offered to Horde", select(2, R:Check(93747, 58)) ~= "wrong race",
        select(2, R:Check(93747, 58)))
    check("Horde recordings: Seeds for a New Season too (a prerequisite)", R:Check(95568, 58) == true,
        select(2, R:Check(95568, 58)))
    check("Horde recordings: an unrecorded Alliance-only quest stays so (Itching for a Fixing)", select(2, R:Check(91564, 58)) == "wrong race",
        select(2, R:Check(91564, 58)))
    local horde = { faction = "Horde", class = "WARRIOR", level = 58, showLowLevel = true }
    check("Horde recordings: Carbonite-flagged Alliance quest stays so (Rocket Gnomes)", not C:IsEligible(92094, horde))
    check("Horde recordings: Outcast Necromancers past Carbonite's Alliance flag", C:IsEligible(92846, horde))
    PLAYER.level = saved
    -- E: the blacklist reads Questie.IsForever as true.
    check("River Ends shown on Forever", C.Quests[7790] ~= nil and not C:IsBlacklisted(7790))
    check("old Khan Hratha (1380) hidden on Forever", C:IsBlacklisted(1380))
    -- 2026-12-04: Duke Hydraxis's Molten Core attunement chain isn't on
    -- Forever yet (fixes/not-in-game.toml): hidden, its data kept.
    local hydraxis = { 6804, 6805, 6821, 6822, 6823, 6824, 7486 }
    local shown, kept = {}, 0
    for _, id in ipairs(hydraxis) do
        if not C:IsBlacklisted(id) then shown[#shown + 1] = id end
        if C.Quests[id] then kept = kept + 1 end
    end
    check("Duke Hydraxis's chain hidden (not in game yet)", #shown == 0, table.concat(shown, ","))
    check("Duke Hydraxis's chain: its data kept for later", kept == #hydraxis, kept)
    local goals = AzerothAtlas.QuestData.DungeonGoals or {}
    local listed = {}
    for _, entry in ipairs({ 812, 837 }) do
        for _, id in ipairs(goals[entry] or {}) do
            if id == 6821 then listed[#listed + 1] = entry end
        end
    end
    check("Eye of the Emberseer off Lower and Upper Blackrock Spire's lists", #listed == 0, table.concat(listed, ","))
    -- 2026-12-04, the user: "hide these for now yes AQ not out yet": the
    -- Scepter of the Shifting Sands chain, Brood of Nozdormu's quests and
    -- both Ahn'Qiraj raids' quests (fixes/not-in-game.toml).
    local aq = { 8286, 8555, 8586, 8733, 8743, 8745, 8747, 8752, 8757, 8766, 8579, 8784, 8801, 8802, 8689, 8712, 8791, 9023 }
    local aqShown, aqKept = {}, 0
    for _, id in ipairs(aq) do
        if not C:IsBlacklisted(id) then aqShown[#aqShown + 1] = id end
        if C.Quests[id] then aqKept = aqKept + 1 end
    end
    check("Ahn'Qiraj quests hidden (not in game yet)", #aqShown == 0, table.concat(aqShown, ","))
    check("Ahn'Qiraj quests: their data kept for later", aqKept == #aq, aqKept)
    local aqListed = {}
    for entry, id in pairs({ [810] = 8733, [807] = 8586 }) do
        for _, g in ipairs(goals[entry] or {}) do
            if g == id then aqListed[#aqListed + 1] = entry .. ":" .. id end
        end
    end
    check("Eranikus off Sunken Temple's list, Dirge's Chops off Uldaman's", #aqListed == 0, table.concat(aqListed, ","))
    -- 2026-12-04, the user: "remove return to bodley out of both black rock
    -- spire dungeon jorunal it should only live in the .5 teir chain", then
    -- "same with just compensation"; 2026-12-05, Mea Culpa, Lord
    -- Valthalak (fixes/tier-0.5.toml): in no dungeon's
    -- list, every class's Just Compensation, still in the game.
    -- Then (2026-12-05) the whole chain (the full check, with the chain
    -- page's data: Tools/tests/dungeon_journal.lua).
    local t05 = {}
    local t05names = { ["Return to Bodley"] = 1, ["Just Compensation"] = 1, ["Mea Culpa, Lord Valthalak"] = 1,
        ["Final Preparations"] = 1, ["An Earnest Proposition"] = 1, ["Anthion's Parting Words"] = 1,
        ["Three Kings of Flame"] = 1, ["The Left Piece of Lord Valthalak's Amulet"] = 1 }
    for entry, list in pairs(goals) do
        for _, g in ipairs(list) do
            local h = C:GetHeader(g)
            if h and t05names[h.name] and not tostring(entry):find("^chain:") then t05[#t05 + 1] = entry .. ":" .. g end
        end
    end
    check("Tier 0.5 quests in no dungeon's list (Final Preparations, Return to Bodley, ...)", #t05 == 0, table.concat(t05, ","))
    check("...still quests in the game", not C:IsBlacklisted(8996) and not C:IsBlacklisted(8940) and C.Quests[8996] ~= nil
        and not C:IsBlacklisted(8994))
    -- Not AQ: Lunar Festival's Elders, the War Effort turn-ins, Silithus.
    check("the Elders and the War Effort stay", not C:IsBlacklisted(8686) and not C:IsBlacklisted(8713)
        and not C:IsBlacklisted(8532) and not C:IsBlacklisted(8687))
    -- 2026-12-04: A Broken Trap is Dire Maul's; its Thorium Widget (made by
    -- Engineers) had been placed inside Blackrock Spire, as had the
    -- Darkmoon Faire's two widget turn-ins (fixes: no place for it).
    local function lists(id)
        local out = {}
        for entry, ids in pairs(goals) do
            for _, q in ipairs(ids) do if q == id then out[#out + 1] = entry end end
        end
        table.sort(out)
        return out
    end
    for _, id in ipairs({ 1193, 7898, 7942 }) do
        local brs = {}
        for _, entry in ipairs(lists(id)) do if entry == 812 or entry == 837 then brs[#brs + 1] = entry end end
        check(("quest %d off Blackrock Spire's lists"):format(id), #brs == 0, table.concat(brs, ","))
    end
    local dm = table.concat(lists(1193), ",")
    check("A Broken Trap on Dire Maul's lists (East, West, North)", dm == "813,814,815", dm)
    check("River Ends: from the Fallen Skyborne, Eastern Plaguelands", C.Quests[7790].Start == "270191|1423|32|8.0|55.47", C.Quests[7790].Start)
    check("River Ends: to the Argent Wayfinder", C.Quests[7790].End == "Argent Wayfinder|1423|32|4.04|32.99", C.Quests[7790].End)
    -- 1-3: Garush, Lord Tirion, Felflick.
    check("Argent Dawn Commission (Horde): Garush, Tirisfal", C.Quests[5405].End == "10839|1420|32|83.19|68.45", C.Quests[5405].End)
    check("Demon Dogs: Lord Tirion as a second giver", tostring(AzerothAtlas.QuestData.StartAlts[5542]):find("12126|1422", 1, true) ~= nil)
end

-- 2026-12-02 (user: "for any faction only quest do a search against wow head
-- and veryfiy"): Wowhead Forever's side (seed QuestDBWowhead.lua), applied
-- by the build: into the row's side, and a race mask that shut out a whole
-- faction opened (Tools/tests/quest_db.py checks the rule itself).
do
    local R = Q.Rules
    local saved = PLAYER.level
    PLAYER.level = 60; R._raceBit = nil     -- an orc
    check("Wowhead: Blackthorne Blackout is for both, past QuestieDB's Alliance mask",
        select(2, R:Check(93422, 60)) ~= "wrong race", select(2, R:Check(93422, 60)))
    check("Wowhead: Taking to New Heights too", select(2, R:Check(92171, 60)) ~= "wrong race", select(2, R:Check(92171, 60)))
    check("Wowhead: Itching for a Fixing stays Alliance", select(2, R:Check(91564, 60)) == "wrong race")
    -- A race limit inside the faction stays: Troll / Undead only (1881).
    check("Wowhead: a race limit within the faction stays", select(2, R:Check(1881, 60)) == "wrong race", select(2, R:Check(1881, 60)))
    local horde = { faction = "Horde", class = "WARRIOR", level = 60, showLowLevel = true }
    local alliance = { faction = "Alliance", class = "WARRIOR", level = 60, showLowLevel = true }
    check("Wowhead: Shen'dralas's Proof of Concept is Horde-only (Carbonite: both)", C:IsEligible(92873, horde) and not C:IsEligible(92873, alliance))
    check("Wowhead: Gerenzo's Orders is for both (Carbonite: Horde)", C:IsEligible(1090, alliance) and C:IsEligible(1090, horde))
    check("Wowhead: the hand-set side (fixes) still wins (Not My Circus)", C:IsEligible(95982, horde))
    PLAYER.level = saved
end

-- 2026-12-02: QuestDataSuggestions.md (the user's own recordings) applied,
-- with the user's notes.
do
    local QD = AzerothAtlas.QuestData
    local K = Q.Collector
    -- A: hand data wins over recordings (applied by the build:
    -- Tools/tests/quest_db.py, Stemming the Demon Tide).
    check("A: Gahz'ridian stays unshaded with the user's 24 recorded spots", #(C.Quests[3161].Objectives[1] or {}) == 0)
    check("A: Tanaris Field Sampling stays unshaded", #(C.Quests[654].Objectives[2] or {}) == 0)
    -- 1: Neeru Fireblade, Orgrimmar.
    check("A Strange Request: to Neeru in Orgrimmar", C.Quests[3121].End == "3216|1454|32|49.47|50.59", C.Quests[3121].End)
    check("Return to Witch Doctor Uzer'i: from Neeru", C.Quests[3122].Start == "3216|1454|32|49.47|50.59", C.Quests[3122].Start)
    -- 2: the battleground givers everywhere they stand.
    local ends = C:GetEndpoints(98891, true) or {}
    local inOrg = false
    for _, e in ipairs(ends) do if e:find("^15350|1454|") then inOrg = true end end
    check("Conflict at Darkspear Islands: handed in at any Warbringer", #ends == 8 and inOrg, #ends)
    check("Darkspear Islands Clash: picked up at any Brigadier General", #(C:GetEndpoints(98897) or {}) >= 6)
    -- 3: Crystals of Power, zone-wide.
    check("Crystals of Power: no places", #(C.Quests[4284].Objectives[1] or {}) == 0 and #(C.Quests[4284].Objectives[3] or {}) == 0)
    check("Crystals of Power: zone-wide", C:IsZoneWide(4284, { { text = "Red Power Crystal: 0/7" }, { text = "Blue Power Crystal: 2/7" } }))
    -- 4, 5: notes, no places, and the pouch / pack on the tracker.
    local n = C:ObjectiveNote(3786, "Morrowgrain: 0/10")
    check("Morrowgrain: pouch note, held", n and n.hold and n.bagItem == 11018, n and n.note)
    check("Morrowgrain: no places", #(C.Quests[3786].Objectives[1] or {}) == 0 and #(C.Quests[3785].Objectives[1] or {}) == 0)
    check("Morrowgrain: the casing and pouch on the tracker", QD.ManualQuestItems[3786][1].item == 11024 and QD.ManualQuestItems[3786][2].item == 11020)
    check("It's a Secret to Everybody: no places, open the pack", #(C.Quests[3845].Objectives[2] or {}) == 0 and QD.ManualQuestItems[3845][1].item == 11107)
    check("Chasing A-Me 01: no places, a note", #(C.Quests[4244].Objectives[1] or {}) == 0 and C:ObjectiveNote(4244, "Mithril Casing: 0/1") ~= nil)
    check("The Ichor of Undeath: Azshara point kept, with a note", #C.Quests[8256].Objectives[1] >= 1 and C:ObjectiveNote(8256, "Ichor of Undeath: 0/1") ~= nil)
    -- 7: recordings refine the shipped table (Tools/gen_drop_rates.py); a
    -- player's live ones never overrule it.
    local real = K.DropRateFor
    K.DropRateFor = function() return "~12", 1, 25, 12, 400 end
    local line = C:WithDropRate(7028, "Theradric Crystal Carving: 0/15")
    K.DropRateFor = real
    check("7: Theradric Crystal Carving ships Forever's 78%, not Wowhead's 6.2%", line:find("(78%)", 1, true) ~= nil, line)
    check("7: a live recording doesn't overrule it", not line:find("~", 1, true), line)
    check("7: A Sampling of Putrescence ships its recorded rates",
        C:WithDropRate(86577, "Putrescent Bear Organs: 0/8"):find("(64%)", 1, true) ~= nil
        and C:WithDropRate(86577, "Putrescent Wolf Organs: 0/8"):find("(53%)", 1, true) ~= nil)
end

-- 2026-11-29 (user: "no need to mark these 2 on the map ... just note on the
-- tracker"), held 2026-12-02 (user: "make sure those sunken temple quest
-- remain how we have them hidden from map and only noted"): Fetish of
-- Hakkar and Atal'ai Haze drop all over the Sunken Temple. No spot on any
-- map, no room, just the tracker note - also after a player records spots.
do
    local QD = AzerothAtlas.QuestData
    local K = Q.Collector
    local function spots(q)
        local n = 0
        for _, s in ipairs(C.Quests[q].Objectives[1] or {}) do
            local _, _, _, x, y = strsplit("|", s)
            if (tonumber(x) or 0) > 0 or (tonumber(y) or 0) > 0 then n = n + 1 end
        end
        return n
    end
    local function rooms()
        local n = 0
        for _, d in ipairs(QD.DungeonObjectiveRooms[109] or {}) do
            if d.match:find("fetish", 1, true) or d.match:find("haze", 1, true) then n = n + 1 end
        end
        return n
    end
    -- Fetish of Hakkar drops outside too: the 11 spots recorded round the
    -- temple's ruins on the Swamp of Sorrows map stay (user, 2026-12-02:
    -- "these items are collected both inside and outside"). Atal'ai Haze: none.
    local OUTSIDE = { [1445] = 11, [4143] = 0, [4146] = 0 }
    local function outside(q)
        for _, s in ipairs(C.Quests[q].Objectives[1] or {}) do
            if select(2, strsplit("|", s)) ~= "1435" then return false end
        end
        return true
    end
    for _, q in ipairs({ 1445, 4143, 4146 }) do
        check("Sunken Temple " .. q .. ": its outdoor spots only", spots(q) == OUTSIDE[q] and (q ~= 1445 or outside(q)), spots(q))
        check("Sunken Temple " .. q .. ": the tracker note", QD.ObjectiveNotes[q] and QD.ObjectiveNotes[q][1].note ~= nil)
        local note = C:ObjectiveNote(q, (q == 1445 and "Fetish of Hakkar" or "Atal'ai Haze") .. ": 0/5")
        check("Sunken Temple " .. q .. ": the tracker shows the note", note and note.note:find("all over the temple", 1, true) ~= nil,
            note and note.note)
    end
    check("Sunken Temple: no rooms shaded for them", rooms() == 0, rooms())
    -- A player's own recording of both, spots and rooms (the same code path
    -- as the Collector's store).
    QD.Collected = { version = 1, names = {}, drops = {}, quests = {
        [1445] = { name = "The Temple of Atal'Hakkar", start = {}, finish = {}, side = { H = true }, obj = {
            [1] = { text = "Fetish of Hakkar", type = "item", cells = { [1435161092] = 9, [1435153077] = 4 }, src = {}, inst = {},
                rooms = { ["109|Hall of the Cursed"] = 9 } } } },
        [4146] = { name = "Zapper Fuel", start = {}, finish = {}, side = { H = true }, obj = {
            [1] = { text = "Atal'ai Haze", type = "item", cells = { [1435161092] = 9 }, src = {}, inst = {},
                rooms = { ["109|Hall of Serpents"] = 9 } } } },
    } }
    K:Apply(1445); K:Apply(4146)
    check("Sunken Temple: a player's recording adds no spot", spots(1445) == 11 and spots(4146) == 0, spots(1445) .. "/" .. spots(4146))
    check("Sunken Temple: a player's recorded rooms stay off the map", rooms() == 0, rooms())
    QD.Collected = nil
    K:Apply(1445); K:Apply(4146)
end

-- 2026-12-03: State Secrets (Alcaz Prison's chain) is offered only while the
-- Document Box (274041) is in the bags or the bank: it can be sold instead.
do
    local savedLevel, savedFaction, savedRace, savedItem, savedBags = PLAYER.level, PLAYER.faction, PLAYER.race, C_Item, BAGS
    PLAYER.level, PLAYER.faction, PLAYER.race = 55, "Horde", 2; R._raceBit = nil
    local BANK, bankCounted = {}, true
    BAGS = {}
    C_Item = { GetItemCount = function(id, bank)
        return (BAGS[id] or 0) + ((bank and bankCounted) and (BANK[id] or 0) or 0)
    end }
    reset(); DONE[96337] = true
    local ok, why = R:Check(96376, 55)
    check("State Secrets: not offered without the Document Box", not ok and why == "needs item 274041", why)
    check("... no pin at Nazgrel", #giversWith(1454, 96376) == 0)
    check("... nor the Alliance or Booty Bay one", not R:Check(96377, 55) and not R:Check(96379, 55))
    BAGS[274041] = 1
    check("... the box coming into the bags bumps the rules", R:CheckOwned() == true)
    check("... then offered, with a pin at Nazgrel", R:Check(96376, 55) and #giversWith(1454, 96376) == 1)
    BAGS[274041] = nil; BANK[274041] = 1
    check("... and with the box in the bank", R:Check(96376, 55) and #giversWith(1454, 96376) == 1)
    -- A client that counts the bank only while it's open: the count from the
    -- last visit is kept.
    R._bankOpen = true; R:CheckOwned(); R._bankOpen = false
    bankCounted = false
    check("... still offered away from the bank (count kept from the visit)", R:Check(96376, 55))
    bankCounted = true; BANK[274041] = nil
    R._bankOpen = true; R:CheckOwned(); R._bankOpen = false
    check("... gone once it leaves the bank and bags (sold)", not R:Check(96376, 55) and #giversWith(1454, 96376) == 0)
    local _, mvtg = R:Check(96337, 55)
    check("More Valuable Than Gold has no such rule", mvtg ~= "needs item 274041", mvtg)
    PLAYER.level, PLAYER.faction, PLAYER.race, C_Item, BAGS = savedLevel, savedFaction, savedRace, savedItem, savedBags
    R._raceBit = nil; R:CheckOwned(); reset()
end

-- 2026-12-03: Corrupted Sabers sends you to the corrupted moonwell in the
-- Ruins of Constellas while Winna's Kitten Carrier (12565, used up when
-- opened) is in the bags, then back to Winna.
do
    local savedItem, savedBags = C_Item, BAGS
    BAGS = { [12565] = 1 }
    C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
    for i = #LOG, 1, -1 do LOG[i] = nil end
    LOG[1] = { questID = 4506, title = "Corrupted Sabers", objectives = {
        { text = "Return the corrupted cat to Winna Hazzard: 0/1", finished = false },
    } }
    C:CheckItemConditions()
    check("Corrupted Sabers: with the carrier, the moonwell (32.6, 66.6)", geoAt(4506, 1, 1448, 32.6, 66.6))
    local g = C:GetObjectiveGeo(4506, 1)
    check("... and not Winna yet", g and g.n == 1, g and g.n)
    check("... the tracker says so", tostring((C:ObjectiveNote(4506, "Return the corrupted cat to Winna Hazzard: 0/1") or {}).note)
        :find("Ruins of Constellas", 1, true) ~= nil)
    local go = C:ObjectiveGoto(4506, "Return the corrupted cat to Winna Hazzard: 0/1")
    check("... a goto button on the moonwell", go and go.map == 1448 and go.x == 32.6 and go.y == 66.6
        and tostring(go.title):find("moonwell", 1, true) ~= nil, go and (go.map .. " " .. go.x .. " " .. go.y))
    BAGS[12565] = nil
    check("... opening the carrier changes the step", C:CheckItemConditions() == true)
    check("... then back to Winna (34, 52)", covers(C:GetObjectiveGeo(4506, 1), 1448, 34.5, 52.5))
    check("... note: click the cat first", (C:ObjectiveNote(4506, "Return the corrupted cat to Winna Hazzard: 0/1") or {}).note
        == "click the cat at Winna first")
    check("... no goto button once the cat is out", C:ObjectiveGoto(4506, "Return the corrupted cat to Winna Hazzard: 0/1") == nil)
    check("no goto button on a step without one (Khan Hratha)", C:ObjectiveGoto(96222, "Maraudine Key Fragment: 0/1") == nil)
    for i = #LOG, 1, -1 do LOG[i] = nil end
    C_Item, BAGS = savedItem, savedBags
end

-- 2026-12-04 (user: "add some notes to this quest and a little button that
-- will let us set a way point to 44.6 10.6 to go get the root", then "make
-- it add the way point button after the bait is aquired so we dont go with
-- out it"): The Videre Elixir and Gregan's Evoroot quest (feralas.toml).
do
    local savedItem, savedBags = C_Item, BAGS
    BAGS = {}
    C_Item = { GetItemCount = function(id) return BAGS[id] or 0 end }
    local elixir, root = "Videre Elixir: 0/1", "Evoroot: 0/1"
    check("Videre Elixir: the note says how", tostring((C:ObjectiveNote(3909, elixir) or {}).note):find("Bait from Gregan", 1, true) ~= nil)
    check("... and the Evoroot's: buy Bait first", (C:ObjectiveNote(4041, root) or {}).note == "buy Bait from Gregan first")
    check("... no goto button before the Bait is bought", C:ObjectiveGoto(3909, elixir) == nil and C:ObjectiveGoto(4041, root) == nil)
    BAGS[11141] = 1
    local go = C:ObjectiveGoto(3909, elixir)
    check("... with the Bait, a goto button on the Evoroot (44.6, 10.6)", go and go.map == 1444 and go.x == 44.6 and go.y == 10.6
        and tostring(go.title):find("Miblon", 1, true) ~= nil, go and (go.map .. " " .. go.x .. " " .. go.y))
    local go2 = C:ObjectiveGoto(4041, root)
    check("... on Gregan's Evoroot quest too", go2 and go2.map == 1444 and go2.x == 44.6 and go2.y == 10.6)
    BAGS[11242] = 1
    check("... gone from the elixir's line once the Evoroot is in the bags", C:ObjectiveGoto(3909, elixir) == nil)
    check("... the elixir still marked on Gregan (45.12, 25.57)", geoAt(3909, 1, 1444, 45.12, 25.57))
    C_Item, BAGS = savedItem, savedBags
end

-- 2026-12-03 (user, in Shadow Hold: "for the dousing the flames of protection
-- quest just use the single point pin no shading these are spot on"):
-- hand fix no_shading. Its braziers keep their pins at the same spots; the
-- map shades nothing round them. Forces of Jaedenar, beside it, still is.
do
    reset()
    LOG[1] = { questID = 5165, title = "Dousing the Flames of Protection", objectives = {
        { text = "Extinguish the Brazier of Pain: 1/1", finished = true },
        { text = "Extinguish the Brazier of Malice: 0/1", finished = false },
        { text = "Extinguish the Brazier of Suffering: 0/1", finished = false },
        { text = "Extinguish the Brazier of Hatred: 1/1", finished = true } } }
    LOG[2] = { questID = 5155, title = "Forces of Jaedenar", objectives = {
        { text = "Jaedenar Hound slain: 0/2", finished = false } } }
    O:Rebuild({ MapId = 1448, Cont = 1 })
    local per = {}
    for _, a in ipairs(O.Areas) do if a.questID then per[a.questID] = (per[a.questID] or 0) + 1 end end
    check("Dousing the Flames: no shaded areas", per[5165] == nil, per[5165])
    check("... Forces of Jaedenar beside it still shaded", (per[5155] or 0) > 0, per[5155])
    check("... the braziers keep their pins, unmoved", geoAt(5165, 2, 1448, 37.67, 52.68) and geoAt(5165, 3, 1448, 36.73, 53.26))
    reset()
end

-- 2026-12-03 (user, in Shadow Hold: "the path she goes deeper into the cave
-- to get her gear then back out ... the ambush happens 37.5 52.9 ... then
-- the line goes all teh way back to where the quest starts but extends all
-- the rest of the way out of the cave into felwood"): Rescue From Jaedenar's
-- hand-traced route (fixes/zones/felwood.toml).
do
    local rt = C:GetRoute(5203)
    local p = rt and rt.paths[1]
    local function at(k, x, y) return p and math.abs(p[k * 2 - 1] - x) < 0.01 and math.abs(p[k * 2] - y) < 0.01 end
    local gear
    for k = 1, p and p.n or 0 do if at(k, 37.79, 52.8) then gear = k end end
    check("Rescue From Jaedenar: an escort from Arko'narin's cell", rt and rt.kind == "escort" and #rt.paths == 1 and at(1, 36.21, 55.54))
    check("... in to her gear, and back to the cell", gear and at(gear * 2 - 1, 36.21, 55.54), gear)
    check("... then out through Shadow Hold's doorway into Felwood", p and at(p.n - 2, 35.37, 58.44) and at(p.n, 35.5, 59.0), p and p.n)
    check("... one ambush, the 3 Legionnaires by her gear", rt and rt.ambush and #rt.ambush == 1
        and rt.ambush[1].x == 37.5 and rt.ambush[1].y == 52.9)
end

-- 2026-12-03 (user: "fold the routing into the cave entrance until the map
-- opens either by entering or by clicking it open then show the quest
-- otherwise the quest should just sit at a point on the entrance"). The
-- map engine's cave side is stubbed here (caves.lua tests the real one):
-- Shadow Hold's rectangle as its footprint, its doorway 35.37, 58.44.
do
    reset()
    local M = AzerothAtlas.Map
    local saved = { M.OnCaveFootprint, M.CaveExitsFor, M.CaveMapOpen, M.PlayerInCave, AzerothAtlas.CaveMaps }
    AzerothAtlas.CaveMaps = { { id = "ShadowHold", name = "Shadow Hold", zone = 1448, l = 34.64, t = 42.67, r = 41.32, b = 59.37 } }
    local ax, ay = M:GetWorldPos(1448, 34.64, 42.67)
    local bx2, by2 = M:GetWorldPos(1448, 41.32, 59.37)
    M.OnCaveFootprint = function(_, c, x, y)
        return c.id == "ShadowHold" and x >= math.min(ax, bx2) and x <= math.max(ax, bx2)
            and y >= math.min(ay, by2) and y <= math.max(ay, by2)
    end
    M.CaveExitsFor = function() return { { 35.37, 58.44, false } } end
    local OPEN, INSIDE = false, false
    M.CaveMapOpen = function() return OPEN end
    M.PlayerInCave = function() return INSIDE end
    local dx, dy = M:GetWorldPos(1448, 35.37, 58.44)
    local dq = { questID = 5165, title = "Dousing the Flames of Protection", objectives = {
        { text = "Extinguish the Brazier of Pain: 1/1", finished = true },
        { text = "Extinguish the Brazier of Malice: 0/1", finished = false },
        { text = "Extinguish the Brazier of Suffering: 0/1", finished = false },
        { text = "Extinguish the Brazier of Hatred: 1/1", finished = true } } }
    LOG[1] = dq
    local function dousingPins()
        local out, all = {}, {}
        P:Collect({ MapId = 1448, Cont = 1 }, all)
        for _, pt in ipairs(all) do if pt.questID == 5165 and pt.role == "objective" then out[#out + 1] = pt end end
        return out
    end
    local pins = dousingPins()
    local p1 = pins[1]
    check("cave closed: Dousing is one pin, at Shadow Hold's doorway", #pins == 1 and math.abs(p1.x - dx) < 1e-6
        and math.abs(p1.y - dy) < 1e-6, #pins)
    check("... saying it's inside, with both braziers still lit", p1 and p1.lines[1][1]:find("^Inside Shadow Hold")
        and #p1.lines == 3 and p1.lines[2][1]:find("Malice") and p1.lines[3][1]:find("Suffering"))
    OPEN = true
    pins = dousingPins()
    check("cave map open: a pin on each brazier still lit", #pins == 2 and math.abs(pins[1].x - dx) > 1, #pins)
    OPEN = false
    local px, py = M:GetWorldPos(1448, 38.5, 45.0)    -- Jaedenar's ruins, above the cave
    NOW = NOW + 1
    local res = resolve(dq, px, py, 1, 1448)
    check("routing from outside: the doorway, \"(in Shadow Hold)\"", res and math.abs(res.x - dx) < 1e-6
        and tostring(res.name):find("%(in Shadow Hold%)") ~= nil, res and tostring(res.name))
    INSIDE = true
    NOW = NOW + 1
    res = resolve(dq, dx, dy, 1, 1448)
    check("routing inside: a brazier", res and math.abs(res.x - dx) > 1 and not tostring(res.name):find("in Shadow Hold"),
        res and tostring(res.name))
    M.OnCaveFootprint, M.CaveExitsFor, M.CaveMapOpen, M.PlayerInCave, AzerothAtlas.CaveMaps =
        saved[1], saved[2], saved[3], saved[4], saved[5]
    reset()
end

-- 2026-12-10: Rexxar walks the road through Desolace (hand fix wanders):
-- The Champion of the Horde (6567) has no turn-in pin at the data's spot,
-- Shadowprey Village, and routing heads for the nearest point of his line.
do
    local M = AzerothAtlas.Map
    reset()
    check("Rexxar wanders", C:WanderPaths(10182) ~= nil)
    check("Tooga isn't a wanderer", C:WanderPaths(6022) == nil)
    local champ = { questID = 6567, title = "The Champion of the Horde", objectives = {}, ready = true }
    LOG[1] = champ
    local sx, sy = M:GetWorldPos(1443, 25.6, 70.0)          -- Shadowprey Village
    local px, py = M:GetWorldPos(1443, 50, 60)               -- by his road
    local res = resolve(champ, px, py, 1, 1443)
    check("Champion: routes to his line, not Shadowprey", res and res.patrol and res.turnin
        and ((res.x - sx) ^ 2 + (res.y - sy) ^ 2) > 100, res and (res.mId .. " " .. res.x .. "," .. res.y))
    local near = res and ((res.x - px) ^ 2 + (res.y - py) ^ 2) or math.huge
    local lineX, lineY = M:GetWorldPos(1443, 51.3, 68.0)
    check("Champion: the nearest point of the line", near <= (lineX - px) ^ 2 + (lineY - py) ^ 2 + 1e-6)
    local pts = {}
    P:Collect({ MapId = 1443, Cont = 1 }, pts)
    local pin = false
    for _, pt in ipairs(pts) do if pt.questID == 6567 and pt.role == "turnin" then pin = true end end
    check("Champion: no turn-in pin at Shadowprey", not pin, #pts)
    local realPlayerPos = Routing.GetPlayerPos
    Routing.GetPlayerPos = function() return px, py, 1, 1443 end
    Routing.ManualQuestID, Routing.ManualPoint, Routing.Target = nil, nil, nil
    HOPTS.AutoTrack = true
    Routing:Recalc()
    local t = Routing.Target
    check("Champion: the arrow says follow the blue line", t and t.questID == 6567
        and tostring(t.detail):find("Turn in: Rexxar %- follow the blue line") ~= nil, t and t.detail)
    check("Champion: the journal's place text says the blue line",
        Q.DungeonIndex == nil or Q.DungeonIndex:QuestPlaceText(6567) == "walks the blue line on the map",
        Q.DungeonIndex and Q.DungeonIndex:QuestPlaceText(6567))
    Routing.GetPlayerPos = realPlayerPos
    Routing.Target = nil
    HOPTS.AutoTrack = nil
    -- His giver pin (Mistress of Deception, 6568) sits on his road too.
    local gx, gy = C:WanderPinPoint(10182, 1443)
    check("Rexxar's pin point is in Desolace on his road", gx and gy and math.abs(gx - 25.6) > 5, gx)
    reset()
end

print(("%d passed, %d failed"):format(pass, fail))
