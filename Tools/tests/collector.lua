-- Quest data collection, 2026-11-22: the Collector addon records
-- (Companion/AzerothAtlas_Collector, loaded first as in game), and
-- Quest/QuestCollector.lua puts what it recorded on the map.
local Q = AzerothAtlas.Modules.Quest
local C, K = Q.Catalog, Q.Collector
local R = AzerothAtlasCollector
local QD = AzerothAtlas.QuestData
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end

-- Game stubs the collector reads.
POS = { x = 0.40, y = 0.50 }
C_Map.GetPlayerMapPosition = function(map, unit)
    return { GetXY = function() return POS.x, POS.y end }
end
UNITS = {}          -- [unit] = { guid=, name=, dead= }
function UnitGUID(u) return UNITS[u] and UNITS[u].guid end
function UnitName(u) return UNITS[u] and UNITS[u].name end
function UnitIsDead(u) return UNITS[u] and UNITS[u].dead or false end
function GetTitleText() return UNITS.title end
LOOT = {}           -- { { name=, id=, guids={...} } }
function GetNumLootItems() return #LOOT end
function GetLootSlotInfo(i) return "tex", LOOT[i].name, 1 end
function GetLootSlotLink(i) return LOOT[i].id and ("|Hitem:" .. LOOT[i].id .. ":::|h[x]|h") or nil end
function GetLootSourceInfo(i)
    local out = {}
    for _, g in ipairs(LOOT[i].guids) do out[#out + 1] = g; out[#out + 1] = 1 end
    return unpack(out)
end
-- The quest log the Collector reads: the harness's LOG.
C_QuestLog = {
    GetNumQuestLogEntries = function() return #LOG end,
    GetInfo = function(i) local q = LOG[i]; return q and { questID = q.questID, title = q.title, level = q.level } end,
    GetQuestObjectives = function(id) for _, q in ipairs(LOG) do if q.questID == id then return q.objectives end end end,
}
AzerothAtlas.db = { global = {}, profile = {} }
SAID = {}
Q.Core.Say = function(fmt, ...) SAID[#SAID + 1] = string.format(fmt, ...) end
Q.Core.SetOpt = function(_, k, v) HOPTS[k] = v end
-- Turned off before 2026-12-02 (this addon's own switch then): stays off.
HOPTS.CollectData = false
R:Start()
K:Start()
check("the old switch carried over", R:IsRecording() == false and HOPTS.CollectData == nil)
R:SetRecording(true)
check("recording through the Collector", K:Recording() and K:OffReason() == nil)
-- Everyone's recordings are only loaded while the database is built
-- (QD.Collected); if a test set them, they stay out of the way.
local SHIPPED = QD.Collected
QD.Collected = nil
K:Reapply()
local function npc(id, n) return ("Creature-0-1-2-3-%d-%08d"):format(id, n or 1) end
local function flush() K.Pending = K.Pending; K:Flush() end
local function setLog(list) for i = #LOG, 1, -1 do LOG[i] = nil end; for i, q in ipairs(list) do LOG[i] = q end end

-- 1. Helpers ------------------------------------------------------------------
local key = R.CellKey(1443, 47.3, 61.9)
local m, x, y = K.DecodeCell(key)
check("cell key round trip (Collector -> addon)", m == 1443 and x == 47 and y == 61.5, ("%d %s %s"):format(m, x, y))
check("clean 'name: 3/10'", K.CleanText("Kobold Vermin slain: 3/10") == "Kobold Vermin slain")
check("clean '3/10 name'", K.CleanText("3/10 Painted Gnoll Armband") == "Painted Gnoll Armband")
check("clean '(Complete)'", K.CleanText("Scout the mine (Complete)") == "Scout the mine")
local same = true
for _, t in ipairs({ "Kobold Vermin slain: 3/10", "3/10 Painted Gnoll Armband", "Scout the mine (Complete)",
                     "Bone: 0/5", "  12 / 15 Thing  ", "Plain text", "" }) do
    if K.CleanText(t) ~= R.CleanText(t) then same = false end
end
check("the addon cleans text as the Collector did", same)
check("GUID creature", select(2, R.ParseGUID(npc(1234))) == 1234)
check("GUID player ignored", R.ParseGUID("Player-1-0000ABCD") == nil)

-- 2. A quest no source has ------------------------------------------------------
local NEW = 999001
check("test quest not in the catalog", C.Quests[NEW] == nil)
setLog({ { questID = NEW, title = "A Brand New Quest", level = 31,
           objectives = { { text = "Mystery Bloom: 0/5", type = "item", numFulfilled = 0, finished = false } } } })
R:Scan()
check("first sight records nothing", next(K:Store().quests[NEW].obj or {}) == nil)
check("the Collector's own file", K:Store() == AzerothAtlasCollectorDB.QuestCollect and K:Store().instRaw == true)
LOOT = { { name = "Mystery Bloom", id = 70001, guids = { "GameObject-0-1-2-3-55501-0001" } } }
UNITS.title = "A Brand New Quest"
R:NoteCast("Mystery Bloom")
R:OnLoot()
LOG[1].objectives[1].numFulfilled = 1
LOG[1].objectives[1].text = "Mystery Bloom: 1/5"
R:Scan()
local e = K:Store().quests[NEW]
check("name and level kept", e.name == "A Brand New Quest" and e.level == 31, tostring(e.name) .. " " .. tostring(e.level))
check("tick recorded with its spot", e.obj and e.obj[1] and next(e.obj[1].cells) ~= nil)
check("tick put down to the object", e.obj[1].src["obj:55501"] == 1)
check("object named from the cast", K:Store().names["obj:55501"] == "Mystery Bloom")
UNITS.npc = { guid = npc(9994567), name = "Wanderer Test" }
R:RecordEndpoint(NEW, false)
flush()
local row = C.Quests[NEW]
check("row made for the new quest", row and row._collected, row and row.Quest)
check("its giver placed", row and row.Start == "9994567|1443|32|40.00|50.00", row and row.Start)
check("giver named", QD.Names[9994567] == "Wanderer Test")
local geo = row and C:GetObjectiveGeo(NEW, 1)
check("objective placed", geo and geo.n == 1 and geo.name == "Mystery Bloom", geo and geo.n)
check("side from the faction that did it", C:GetHeader(NEW).side == 2)

-- 3. A giver somewhere the data doesn't have -------------------------------------
local Q1
for id, r in pairs(C.Quests) do
    if not Q1 and type(r.Start) == "string" and r.Start:find("^%d+|1443|32|") and not QD.StartAlts[id] then
        local _, _, _, sx, sy = strsplit("|", r.Start)
        if tonumber(sx) < 60 and tonumber(sy) < 60 then Q1 = id end
    end
end
check("found a Desolace quest to test with", Q1 ~= nil, Q1)
local _, _, _, sx, sy = strsplit("|", C.Quests[Q1].Start)
sx, sy = tonumber(sx), tonumber(sy)
local before = #C:GetEndpoints(Q1, false)
POS.x, POS.y = (sx + 0.2) / 100, (sy + 0.1) / 100          -- same spot as the data
UNITS.npc = { guid = npc(8001), name = "Same Giver" }
R:RecordEndpoint(Q1, false)
flush()
check("giver where the data has it: nothing added", #C:GetEndpoints(Q1, false) == before)
POS.x, POS.y = (sx + 30) / 100, (sy + 30) / 100            -- far away
UNITS.npc = { guid = npc(8002), name = "Moved Giver" }
R:RecordEndpoint(Q1, false)
flush()
check("giver far away: one more pickup place", #C:GetEndpoints(Q1, false) == before + 1, #C:GetEndpoints(Q1, false))
local found = false
for _, g in ipairs(C.GiversByMap[1443] or {}) do if g == Q1 then found = true end end
check("giver index still has the quest", found)

-- 4. Objective spots next to the data's own ----------------------------------------
local Q2, IDX
for id, r in pairs(C.Quests) do
    if not Q2 and not r._collected and r.Objectives then
        for i, list in pairs(r.Objectives) do
            if not Q2 and type(list) == "table" and #list >= 1 and #list <= 4 and list[1]:find("^[^|]+|1443|") then
                local g = C:GetObjectiveGeo(id, i)
                if g and g.n == #list then Q2, IDX = id, i end
            end
        end
    end
end
check("found a Desolace objective to test with", Q2 ~= nil, Q2)
local orig = #C.Quests[Q2].Objectives[IDX]
local _, _, _, ox, oy = strsplit("|", C.Quests[Q2].Objectives[IDX][1])
ox, oy = tonumber(ox), tonumber(oy)
local objs = {}
for i = 1, IDX do objs[i] = { text = "Thing " .. i .. ": 0/9", type = "monster", numFulfilled = 0 } end
setLog({ { questID = Q2, title = "x", level = 30, objectives = objs } })
R:Scan()
POS.x, POS.y = (ox + 0.3) / 100, (oy + 0.3) / 100
UNITS.target = { guid = npc(3003), name = "Thing", dead = true }
objs[IDX].numFulfilled = 1
R:Scan()
flush()
check("tick on the data's spot: nothing added", #C.Quests[Q2].Objectives[IDX] == orig)
check("kill put down to the dead target", K:Store().quests[Q2].obj[IDX].src["npc:3003"] == 1)
POS.x, POS.y = ((ox + 40) % 95) / 100, ((oy + 35) % 95) / 100
objs[IDX].numFulfilled = 2
R:Scan()
flush()
check("tick far from the data: one more area", #C.Quests[Q2].Objectives[IDX] == orig + 1, #C.Quests[Q2].Objectives[IDX])
check("geo rebuilt", C:GetObjectiveGeo(Q2, IDX).n == orig + 1)

-- 5. Drop rates ----------------------------------------------------------------------
local DQ = 999002
setLog({ { questID = DQ, title = "Fangs", level = 30,
           objectives = { { text = "Test Fang: 0/5", type = "item", numFulfilled = 0 } } } })
R:Scan()
for n = 1, 10 do
    local guid = npc(1111, n)
    LOOT = { { name = "Linen Cloth", id = 2589, guids = { guid } } }
    if n <= 3 then LOOT[2] = { name = "Test Fang", id = 70002, guids = { guid } } end
    R:OnLoot()
end
LOOT = { { name = "Test Fang", id = 70002, guids = { npc(1111, 1) } } }
R:OnLoot()      -- the same corpse again
LOOT = { { name = "Linen Cloth", id = 2589, guids = { npc(2222, 1) } } }
R:OnLoot()      -- a mob that doesn't drop it
local rates = K:DropRates(DQ)
check("drop rate from 10 corpses, 3 drops", rates and math.abs(rates[1].rate - 30) < 0.01 and rates[1].loots == 10,
    rates and (rates[1].rate .. " " .. rates[1].loots))
check("item id kept", K:Store().drops["Test Fang"].id == 70002)
check("non-dropping mob counted apart", K:Store().drops["Test Fang"].m[2222].d == 0)
-- An item nothing ships a rate for: one from 5 corpses, none from 4.
local OQ = 999009
setLog({ { questID = OQ, title = "Organs", level = 50,
           objectives = { { text = "Test Organ: 0/8", type = "item", numFulfilled = 0 } } } })
R:Scan()
for n = 1, 4 do
    local guid = npc(8959, n)
    LOOT = { { name = "Linen Cloth", id = 2589, guids = { guid } } }
    if n <= 2 then LOOT[2] = { name = "Test Organ", id = 70005, guids = { guid } } end
    R:OnLoot()
end
check("4 corpses: no rate yet", K:DropRates(OQ) == nil)
LOOT = { { name = "Linen Cloth", id = 2589, guids = { npc(8959, 5) } } }
R:OnLoot()
local organ = K:DropRates(OQ)
check("5 corpses, 2 drops: ~40%", organ and math.abs(organ[1].rate - 40) < 0.01 and organ[1].loots == 5,
    organ and organ[1].rate)
check("on the tracker line", C:WithDropRate(OQ, "Test Organ: 2/8"):find("(~40%)", 1, true) ~= nil,
    C:WithDropRate(OQ, "Test Organ: 2/8"))
-- "Use what was recorded" off hides recorded quest spots, not drop rates.
HOPTS.UseCollected = false
K:Reapply()
check("rate kept with the switch off", C:WithDropRate(OQ, "Test Organ: 2/8"):find("(~40%)", 1, true) ~= nil)
HOPTS.UseCollected = nil
K:Reapply()
LOOT = {}
check("tracker line gets ~30%", C:WithDropRate(DQ, "Test Fang: 1/5"):find("(~30%)", 1, true) ~= nil, C:WithDropRate(DQ, "Test Fang: 1/5"))
local shippedQ, shippedItem
for id, packed in pairs(QD.DropRates) do
    if not shippedQ then shippedQ, shippedItem = id, packed:match("^([^=;]+)=") end
end
local s1 = C:WithDropRate(shippedQ, shippedItem .. ": 0/5")
check("shipped rate still wins", not s1:find("~", 1, true), s1)

-- 5b. The export (QuestExport.lua) -------------------------------------------------------
local X = Q.Export
local store = K:Store()
check("store has an id", type(store.id) == "string" and #store.id == 16, store.id)
local exp = X:Build(store)
check("export summary counts quests", exp.summary.quests >= 3, exp.summary.quests)
check("export flags the quest not in the database", exp.summary.notInDatabase >= 1)
local newQ
for _, q in ipairs(exp.quests) do if q.id == NEW then newQ = q end end
check("readable giver line", newQ and newQ.givers and newQ.givers[1]:find("Wanderer Test (npc 9994567)", 1, true),
    newQ and newQ.givers and newQ.givers[1])
check("readable objective spot", newQ and newQ.objectives[1].spots[1]:find("x1", 1, true), newQ and newQ.objectives[1].spots[1])
check("readable source", newQ and newQ.objectives[1].from[1]:find("Mystery Bloom (object 55501) x1", 1, true))
local fang
for _, d in ipairs(exp.drops) do if d.item == "Test Fang" then fang = d end end
check("readable drop rate", fang and fang.rate:find("^30.0%%"), fang and fang.rate)
check("quests in id order", exp.quests[1].id < exp.quests[#exp.quests].id)
check("raw is a copy", exp.raw ~= store and exp.raw.id == store.id and exp.raw.quests[NEW] ~= store.quests[NEW])
EXPORT_SAMPLE = exp
local ok, msg = X:Run()
check("run without the companion: into the main file", ok and AzerothAtlas.db.global.Export ~= nil
    and AzerothAtlas.db.global.ExportPending.file == "AzerothAtlas.lua", msg)

-- 5c. Fixes from the first real export (2026-11-25) -------------------------------------
-- A count that dips and comes back is not counted twice.
local HW = 999003
local hwObj = { text = "Gently Cursed Bone: 0/10", type = "item", numFulfilled = 0 }
setLog({ { questID = HW, title = "Bones", level = 42, objectives = { hwObj } } })
R:Scan()
for _, n in ipairs({ 1, 2, 0, 2, 3, 0, 3 }) do
    hwObj.numFulfilled = n
    hwObj.text = ("Gently Cursed Bone: %d/10"):format(n)
    R:Scan()
end
local hwTicks = 0
for _, n in pairs(K:Store().quests[HW].obj[1].cells) do hwTicks = hwTicks + n end
check("dip and recovery not counted again", hwTicks == 3, hwTicks)
-- Objectives that change part-way start afresh.
hwObj.text, hwObj.numFulfilled = "Return to Orgrul: 0/1", 0
R:Scan()
hwObj.text, hwObj.numFulfilled = "Return to Orgrul: 1/1", 1
R:Scan()
check("new objective text: counted from its own start", K:Store().quests[HW].obj[1].text == "Return to Orgrul")

-- A kill credited after the target moved on goes to the mob you left.
local KQ = 999004
local kObj = { text = "Rowdy Rose slain: 0/1", type = "monster", numFulfilled = 0 }
setLog({ { questID = KQ, title = "Peonies", level = 43, objectives = { kObj } } })
R:Scan()
UNITS.target = { guid = npc(254001), name = "Rowdy Rose", dead = false }
R:NoteTarget()
UNITS.target = { guid = npc(254002), name = "Thornling", dead = false }
R:NoteTarget()
kObj.numFulfilled, kObj.text = 1, "Rowdy Rose slain: 1/1"
R:Scan()
local kSrc = K:Store().quests[KQ].obj[1].src
check("kill put down to the mob named in the objective", kSrc["npc:254001"] == 1 and not kSrc["npc:254002"],
    next(kSrc))
UNITS.target = nil
R:NoteTarget()

-- A continent map is no place to record.
local mapInfo = C_Map.GetMapInfo
C_Map.GetMapInfo = function() return { mapType = 2 } end
local CQ = 999005
local cObj = { text = "Shard: 0/3", type = "item", numFulfilled = 0 }
setLog({ { questID = CQ, title = "Shards", level = 40, objectives = { cObj } } })
R:Scan()
cObj.numFulfilled, cObj.text = 1, "Shard: 1/3"
R:Scan()
check("tick on a continent map: no spot", next(K:Store().quests[CQ].obj[1].cells) == nil)
C_Map.GetMapInfo = mapInfo

-- A full mob list makes room by forgetting a mob that never dropped it.
local EQ = 999006
setLog({ { questID = EQ, title = "Carvings", level = 45,
           objectives = { { text = "Evict Carving: 0/15", type = "item", numFulfilled = 0 } } } })
R:Scan()
for n = 1, 40 do
    LOOT = { { name = "Linen Cloth", id = 2589, guids = { npc(5000 + n, 1) } } }
    R:OnLoot()
end
LOOT = { { name = "Evict Carving", id = 70003, guids = { npc(6001, 1) } } }
R:OnLoot()
local evict = K:Store().drops["Evict Carving"].m
local mobs = 0
for _ in pairs(evict) do mobs = mobs + 1 end
check("full mob list: the dropper still gets in", evict[6001] and evict[6001].d == 1 and mobs == 40, mobs)

-- A dungeon ObjectiveDungeons already names isn't added again.
local Q3042 = C.Quests[3042]
if Q3042 and (QD.ObjectiveDungeons or {})[3042] then
    AzerothAtlas.db.global.QuestCollect = { version = 1, drops = {}, names = {}, quests = {
        [3042] = { obj = { [1] = { text = "Troll Temper", type = "item", cells = {}, src = {}, inst = { [219] = 4 } } } } } }
    K:Apply(3042)
    local added = false
    for _, s in ipairs(C.Quests[3042].Objectives[1] or {}) do
        if s:find("|219|32|", 1, true) then added = true end
    end
    check("dungeon the data already has: not added again", not added)
    check("the addon's old recordings still read", (K:Combined(3042).obj[1].inst or {})[219] == 4)
    AzerothAtlas.db.global.QuestCollect = nil
    K:Apply(3042)
else
    check("Troll Temper (3042) in the data with its dungeon", false)
end
-- Inside a dungeon: the room is kept, it shades that room on the dungeon
-- map, and the mob the item came from is found by id.
local inInstance, instanceInfo, subZone = IsInInstance, GetInstanceInfo, GetSubZoneText
IsInInstance = function() return true end
GetInstanceInfo = function() return "Maraudon", "party", 1, "", 5, 0, false, 349 end
GetSubZoneText = function() return "Foulspore Cavern" end
local DQ2 = 999007
local dObj = { text = "Glowing Moss: 0/2", type = "item", numFulfilled = 0 }
setLog({ { questID = DQ2, title = "Moss", level = 45, objectives = { dObj } } })
R:Scan()
UNITS.target = { guid = npc(12258), name = nil, dead = true }
R:NoteTarget()
LOOT = { { name = "Glowing Moss", id = 70004, guids = { npc(12258, 7) } } }
R:OnLoot()
dObj.numFulfilled, dObj.text = 1, "Glowing Moss: 1/2"
R:Scan()
local drec = K:Store().quests[DQ2].obj[1]
check("dungeon tick: room kept", drec.rooms and drec.rooms["349|Foulspore Cavern"] == 1, drec.rooms and next(drec.rooms))
check("dungeon tick: no outdoor spot", next(drec.cells) == nil)
flush()
local shaded
for _, d in ipairs(QD.DungeonObjectiveRooms[349] or {}) do
    if d._collected == DQ2 and d.room == "Foulspore Cavern" and ("glowing moss: 1/2"):find(d.match, 1, true) then shaded = d end
end
check("recorded room shaded on the dungeon map", shaded ~= nil)
check("source boss found by id", (K:SourceNpcs(DQ2, "Glowing Moss: 1/2") or {})[12258] == true)
check("the Collector keeps the game's instance id", drec.inst and drec.inst[349] == 1)
local wantKey = C:InstanceKey(349) or 349
check("merged under the catalog's key", (K:Combined(DQ2).obj[1].inst or {})[wantKey] == 1, wantKey)
-- Wailing Caverns: the game's instance 43 is the catalog's 279.
K:Store().quests[999008] = { obj = { [1] = { text = "x", cells = {}, src = {}, inst = { [43] = 2 } } } }
check("instance 43 merged as Wailing Caverns' 279", C:InstanceKey(43) == 279
    and (K:Combined(999008).obj[1].inst or {})[279] == 2)
K:Store().quests[999008] = nil
-- A room a hand-made entry already gives isn't added again.
local vylestem
K:Store().quests[DQ2].obj[1].text = "Vylestem Vines"
K:Apply(DQ2)
for _, d in ipairs(QD.DungeonObjectiveRooms[349] or {}) do
    if d._collected == DQ2 then vylestem = d end
end
check("hand-made room entry wins", vylestem == nil)
-- Everyone's recorded rooms (the build's _recorded) don't hold yours off:
-- yours are folded in with them, a room already shaded isn't added twice.
K:Store().quests[DQ2].obj[1].text = "Glowing Moss"
K:Store().quests[DQ2].obj[1].rooms = { ["349|Foulspore Cavern"] = 1, ["349|The Wicked Grotto"] = 2 }
QD.DungeonObjectiveRooms[349] = QD.DungeonObjectiveRooms[349] or {}
local baked = { _recorded = DQ2, match = "glowing moss", room = "Foulspore Cavern", text = "Recorded in Foulspore Cavern by players (3)" }
table.insert(QD.DungeonObjectiveRooms[349], baked)
K:Apply(DQ2)
local mine, again = {}, 0
for _, d in ipairs(QD.DungeonObjectiveRooms[349]) do
    if d._collected == DQ2 then mine[d.room] = true end
    if d.room == "Foulspore Cavern" and d.match == "glowing moss" then again = again + 1 end
end
check("your room is added beside everyone's recorded one", mine["The Wicked Grotto"] == true)
check("a room everyone's recordings shade isn't added twice", again == 1 and not mine["Foulspore Cavern"], again)
for i = #QD.DungeonObjectiveRooms[349], 1, -1 do
    if QD.DungeonObjectiveRooms[349][i] == baked then table.remove(QD.DungeonObjectiveRooms[349], i) end
end
K:Store().quests[DQ2] = nil
K:Apply(DQ2)
IsInInstance, GetInstanceInfo, GetSubZoneText = inInstance, instanceInfo, subZone
UNITS.target = nil
LOOT = {}
setLog({})
R:Scan()

-- 6. Turning it off, clearing it --------------------------------------------------------
HOPTS.UseCollected = false
K:Reapply()
check("off: new quest's row gone", C.Quests[NEW] == nil)
check("off: extra pickup gone", #C:GetEndpoints(Q1, false) == before)
check("off: extra area gone", #C.Quests[Q2].Objectives[IDX] == orig)
check("off: recorded drop rate kept", C:WithDropRate(DQ, "Test Fang: 1/5"):find("~", 1, true) ~= nil)
HOPTS.UseCollected = nil
K:Reapply()
check("on again: all back", C.Quests[NEW] ~= nil and #C:GetEndpoints(Q1, false) == before + 1
    and #C.Quests[Q2].Objectives[IDX] == orig + 1)
local ticks = K:Store().quests[Q2].obj[IDX].src["npc:3003"]
K:SetRecording(false)
POS.x = 0.9
objs[IDX].numFulfilled = 3
R:Scan()
check("recording off: tick not kept", K:Store().quests[Q2].obj[IDX].src["npc:3003"] == ticks)
check("off: the status says paused", K:OffReason() == "Recording is paused.")
K:SetRecording(true)
K:Clear()
check("cleared: store empty", next(K:Store().quests) == nil and AzerothAtlasCollectorDB.QuestCollect == K:Store())
check("cleared: exports gone too", AzerothAtlas.db.global.Export == nil and AzerothAtlas.db.global.ExportPending == nil
    and _G.AzerothAtlasExport == nil)
check("cleared: data back to the shipped one", C.Quests[NEW] == nil and #C:GetEndpoints(Q1, false) == before
    and #C.Quests[Q2].Objectives[IDX] == orig)

-- 6b. Without the Collector -------------------------------------------------------------
_G.AzerothAtlasCollector = nil
check("no Collector: not recording, and says why", not K:Recording() and (K:OffReason() or ""):find("AddOns list", 1, true))
local okRun, why = Q.Export:Run()
check("no Collector, nothing recorded: the export says why", not okRun and why == K:OffReason(), why)
_G.AzerothAtlasCollector = R

-- 7. The shipped layer ---------------------------------------------------------------------
QD.Collected = { version = 1, names = {}, drops = {}, quests = {
    [NEW] = { name = "Shipped Quest", level = 20, side = { A = true },
              start = { ["npc:777"] = { map = 1443, x = 10, y = 20, n = 3 } } } } }
K:Reapply()
check("shipped data makes rows too", C.Quests[NEW] and C.Quests[NEW].Start == "777|1443|32|10.00|20.00")
check("shipped side Alliance", C:GetHeader(NEW).side == 1)
QD.Collected = SHIPPED
K:Reapply()

print(("%d passed, %d failed"):format(pass, fail))
