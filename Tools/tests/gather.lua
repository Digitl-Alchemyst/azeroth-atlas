-- Gathering nodes and the GatherMate2 import (2026-11-25): GatherMate2
-- 1.52.7 is one build for retail and WoW Forever, ships without
-- GatherMate2_Data, adds Forever-only nodes and names nodes by variant.
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end

local R = AzerothAtlas.Modules.Map.GatherRecorder
local Info = AzerothAtlasGatherNodeInfo

-- Node table: the Forever-only nodes, with bundled icons.
check("Heavy Thorium Vein is 4201", Info.Mine[4201] and Info.Mine[4201].name == "Heavy Thorium Vein")
check("Demonsage is 4401", Info.Herb[4401] and Info.Herb[4401].name == "Demonsage")
check("Marefoil is 4402", Info.Herb[4402] and Info.Herb[4402].name == "Marefoil")
for kind, list in pairs(Info) do
    for id, info in pairs(list) do
        if info.tex then
            local file = info.tex:match("Gfx\\Gather\\(.+)$")
            local f = file and io.open(ROOT_DIR .. "/Gfx/Gather/" .. file:gsub("\\", "/"), "rb")
            if f then f:close() end
            if not f then check("icon bundled for " .. kind .. " " .. id, false, info.tex) end
        end
    end
end

-- Names, as gathered (any case, and GatherMate2's variants).
check("Peacebloom", R.NodeIDFor("Herb", "Peacebloom") == 401)
check("Wilted Peacebloom -> Peacebloom", R.NodeIDFor("Herb", "Wilted Peacebloom") == 401)
check("Stunted Silverleaf -> Silverleaf", R.NodeIDFor("Herb", "Stunted Silverleaf") == 402)
check("Poor Copper Vein -> Copper Vein", R.NodeIDFor("Mine", "Poor Copper Vein") == 201)
check("Marefoil, lower case", R.NodeIDFor("Herb", "marefoil") == 4402)
check("Heavy Thorium Vein", R.NodeIDFor("Mine", "Heavy Thorium Vein") == 4201)
check("Spectral Iron Deposit has our own id", R.NodeIDFor("Mine", "Spectral Iron Deposit") == 9201)
check("unknown name kept as the name", R.NodeIDFor("Mine", "Glimmering Geode") == "Glimmering Geode")

-- Other (2026-12-02): split from Treasure, in the node list and the data.
check("Other: Bloodpetal Sprout is 512", R.NodeIDFor("Other", "Bloodpetal Sprout") == 512)
check("Other: Un'Goro Dirt Pile is 511", R.NodeIDFor("Other", "Un'Goro Dirt Pile") == 511)
check("Other's are no longer treasure", R.NodeIDFor("Treasure", "Bloodpetal Sprout") == "Bloodpetal Sprout")
check("chests stay treasure", R.NodeIDFor("Treasure", "Battered Chest") == 502)
local nOther, inTreasure = 0, 0
for _, nodes in pairs(AzerothAtlasOtherDB) do
    for _, id in pairs(nodes) do
        nOther = nOther + 1
        if not Info.Other[id] then inTreasure = inTreasure + 1 end
    end
end
for _, nodes in pairs(AzerothAtlasTreasureDB) do
    for _, id in pairs(nodes) do
        if Info.Other[id] then inTreasure = inTreasure + 1 end
    end
end
check("GatherOther.lua has the dirt piles, sprouts and Blood of Heroes", nOther > 400, nOther)
check("no Other id in Treasure, no treasure in Other", inTreasure == 0, inTreasure)
check("the groups' kinds", #R.KINDS == 4 and R.KINDS[4] == "Other" and R.KIND_LABEL.Other ~= nil)

-- Saved data from before the split: Other's ids move out of Treasure.
local saved = { Treasure = { [1449] = { [100] = 512, [200] = 502 }, [1446] = { [300] = 513 } }, Herb = { [1] = { [1] = 401 } } }
local moved = R.SplitOther(saved)
check("split: two moved", moved == 2, moved)
check("split: the sprout is Other now", saved.Other[1449][100] == 512 and saved.Treasure[1449][100] == nil)
check("split: the chest stays", saved.Treasure[1449][200] == 502)
check("split: an emptied map is dropped", saved.Treasure[1446] == nil and saved.Other[1446][300] == 513)
check("split: other kinds untouched", saved.Herb[1][1] == 401)
check("split: again moves nothing", R.SplitOther(saved) == 0)

-- Import.
LOADED, LOADABLE = {}, {}
C_AddOns = {
    IsAddOnLoaded = function(n) return LOADED[n] or false end,
    LoadAddOn = function(n)
        if LOADABLE[n] then LOADED[n] = true; LOADABLE[n](); return true end
        return false, "MISSING"
    end,
}
LibStub = nil
function time() return 1700000000 end
AzerothAtlas.db = { global = {}, profile = {} }
local changed = 0
R.Changed = function() changed = changed + 1 end

local ok, msg = R:Import()
check("no GatherMate2: refused", ok == false and msg:find("isn't running"), msg)

-- GatherMate2 1.52.7 alone, no GatherMate2_Data, nothing recorded.
LOADED.GatherMate2 = true
GatherMate2HerbDB, GatherMate2MineDB, GatherMate2FishDB, GatherMate2TreasureDB = {}, {}, {}, {}
ok, msg = R:Import()
check("nothing anywhere: refused, says Data is separate", ok == false and msg:find("separate download"), msg)
check("nothing stored", AzerothAtlas.db.global.GatherImport == nil)

-- Its own recordings only.
GatherMate2HerbDB[2652] = { [4730057600] = 408, [4750057400] = 4402 }
GatherMate2MineDB[2652] = { [3120631300] = 4201 }
GatherMate2HerbDB.someFlag = true                     -- not a map: skipped
ok, msg = R:Import()
local imp = AzerothAtlas.db.global.GatherImport
check("own recordings only: imported", ok == true and imp ~= nil, msg)
check("own: says Data isn't installed", msg:find("isn't installed"), msg)
check("own: 2 herbs, 1 mine", imp.counts.Herb == 2 and imp.counts.Mine == 1, imp.counts.Herb)
check("own: Marefoil kept", imp.nodes.Herb[2652][4750057400] == 4402)
check("own: non-map key skipped", imp.nodes.Herb.someFlag == nil)
check("own: no fish -> shipped fish kept", imp.nodes.Fish == nil)
check("own: sources", imp.sources.own == 3 and imp.sources.data == nil)
check("map refreshed", changed > 0)

-- With GatherMate2_Data too: both, GatherMate2's own wins on one spot.
LOADABLE.GatherMate2_Data = function()
    GatherMateData2HerbDB = { [2652] = { [4730057600] = 410, [5280053700] = 408 }, [1443] = { [1000010000] = 410 } }
    GatherMateData2MineDB = { [2652] = { [3080058000] = 206 } }
    GatherMateData2FishDB = {}
    GatherMateData2TreasureDB = {}
end
ok, msg = R:Import()
imp = AzerothAtlas.db.global.GatherImport
check("with Data: imported", ok == true, msg)
check("with Data: says both", msg:find("GatherMate2_Data and GatherMate2's own"), msg)
check("with Data: herbs merged (4 spots)", imp.counts.Herb == 4, imp.counts.Herb)
check("with Data: own wins on the same spot", imp.nodes.Herb[2652][4730057600] == 408)
check("with Data: Data's other zone kept", imp.nodes.Herb[1443][1000010000] == 410)
check("with Data: mines merged", imp.counts.Mine == 2, imp.counts.Mine)

-- GatherMate2 keeps sprouts with its treasure: the import splits them out.
GatherMate2TreasureDB[1449] = { [4470425300] = 512, [5282558400] = 502 }
ok, msg = R:Import()
imp = AzerothAtlas.db.global.GatherImport
check("import: sprout to Other", ok and imp.nodes.Other and imp.nodes.Other[1449][4470425300] == 512, msg)
check("import: chest stays treasure", imp.nodes.Treasure[1449][5282558400] == 502)
check("import: counts split", imp.counts.Treasure == 1 and imp.counts.Other == 1, imp.counts.Other)
check("import: says other", msg:find("1 other nodes"), msg)

print(pass .. " passed, " .. fail .. " failed")
