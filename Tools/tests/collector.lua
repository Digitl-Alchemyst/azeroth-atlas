-- Quest data collection (Quest/QuestCollector.lua), 2026-11-22.
local Q = AzerothAtlas.Modules.Quest
local C, K = Q.Catalog, Q.Collector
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
AzerothAtlas.db = { global = {}, profile = {} }
SAID = {}
Q.Core.Say = function(fmt, ...) SAID[#SAID + 1] = string.format(fmt, ...) end
-- Whatever Quest/Data/QuestDBCollected.lua ships with stays out of the way.
local SHIPPED = QD.Collected
QD.Collected = nil
K:Reapply()
local function npc(id, n) return ("Creature-0-1-2-3-%d-%08d"):format(id, n or 1) end
local function flush() K.Pending = K.Pending; K:Flush() end
local function setLog(list) for i = #LOG, 1, -1 do LOG[i] = nil end; for i, q in ipairs(list) do LOG[i] = q end end

-- 1. Helpers ------------------------------------------------------------------
local key = K.CellKey(1443, 47.3, 61.9)
local m, x, y = K.DecodeCell(key)
check("cell key round trip", m == 1443 and x == 47 and y == 61.5, ("%d %s %s"):format(m, x, y))
check("clean 'name: 3/10'", K.CleanText("Kobold Vermin slain: 3/10") == "Kobold Vermin slain")
check("clean '3/10 name'", K.CleanText("3/10 Painted Gnoll Armband") == "Painted Gnoll Armband")
check("clean '(Complete)'", K.CleanText("Scout the mine (Complete)") == "Scout the mine")
check("GUID creature", select(2, K.ParseGUID(npc(1234))) == 1234)
check("GUID player ignored", K.ParseGUID("Player-1-0000ABCD") == nil)

-- 2. A quest no source has ------------------------------------------------------
local NEW = 999001
check("test quest not in the catalog", C.Quests[NEW] == nil)
setLog({ { questID = NEW, title = "A Brand New Quest", level = 31,
           objectives = { { text = "Mystery Bloom: 0/5", type = "item", numFulfilled = 0, finished = false } } } })
K:OnQuestState()
check("first sight records nothing", next(K:Store().quests[NEW].obj or {}) == nil)
LOOT = { { name = "Mystery Bloom", id = 70001, guids = { "GameObject-0-1-2-3-55501-0001" } } }
UNITS.title = "A Brand New Quest"
K:NoteCast("Mystery Bloom")
K:OnLoot()
LOG[1].objectives[1].numFulfilled = 1
LOG[1].objectives[1].text = "Mystery Bloom: 1/5"
K:OnQuestState()
local e = K:Store().quests[NEW]
check("name and level kept", e.name == "A Brand New Quest" and e.level == 31, tostring(e.name) .. " " .. tostring(e.level))
check("tick recorded with its spot", e.obj and e.obj[1] and next(e.obj[1].cells) ~= nil)
check("tick put down to the object", e.obj[1].src["obj:55501"] == 1)
check("object named from the cast", K:Store().names["obj:55501"] == "Mystery Bloom")
UNITS.npc = { guid = npc(9994567), name = "Wanderer Test" }
K:RecordEndpoint(NEW, false)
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
K:RecordEndpoint(Q1, false)
flush()
check("giver where the data has it: nothing added", #C:GetEndpoints(Q1, false) == before)
POS.x, POS.y = (sx + 30) / 100, (sy + 30) / 100            -- far away
UNITS.npc = { guid = npc(8002), name = "Moved Giver" }
K:RecordEndpoint(Q1, false)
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
K:OnQuestState()
POS.x, POS.y = (ox + 0.3) / 100, (oy + 0.3) / 100
UNITS.target = { guid = npc(3003), name = "Thing", dead = true }
objs[IDX].numFulfilled = 1
K:OnQuestState()
flush()
check("tick on the data's spot: nothing added", #C.Quests[Q2].Objectives[IDX] == orig)
check("kill put down to the dead target", K:Store().quests[Q2].obj[IDX].src["npc:3003"] == 1)
POS.x, POS.y = ((ox + 40) % 95) / 100, ((oy + 35) % 95) / 100
objs[IDX].numFulfilled = 2
K:OnQuestState()
flush()
check("tick far from the data: one more area", #C.Quests[Q2].Objectives[IDX] == orig + 1, #C.Quests[Q2].Objectives[IDX])
check("geo rebuilt", C:GetObjectiveGeo(Q2, IDX).n == orig + 1)

-- 5. Drop rates ----------------------------------------------------------------------
local DQ = 999002
setLog({ { questID = DQ, title = "Fangs", level = 30,
           objectives = { { text = "Test Fang: 0/5", type = "item", numFulfilled = 0 } } } })
K:OnQuestState()
for n = 1, 10 do
    local guid = npc(1111, n)
    LOOT = { { name = "Linen Cloth", id = 2589, guids = { guid } } }
    if n <= 3 then LOOT[2] = { name = "Test Fang", id = 70002, guids = { guid } } end
    K:OnLoot()
end
LOOT = { { name = "Test Fang", id = 70002, guids = { npc(1111, 1) } } }
K:OnLoot()      -- the same corpse again
LOOT = { { name = "Linen Cloth", id = 2589, guids = { npc(2222, 1) } } }
K:OnLoot()      -- a mob that doesn't drop it
local rates = K:DropRates(DQ)
check("drop rate from 10 corpses, 3 drops", rates and math.abs(rates[1].rate - 30) < 0.01 and rates[1].loots == 10,
    rates and (rates[1].rate .. " " .. rates[1].loots))
check("item id kept", K:Store().drops["Test Fang"].id == 70002)
check("non-dropping mob counted apart", K:Store().drops["Test Fang"].m[2222].d == 0)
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

-- 6. Turning it off, clearing it --------------------------------------------------------
HOPTS.UseCollected = false
K:Reapply()
check("off: new quest's row gone", C.Quests[NEW] == nil)
check("off: extra pickup gone", #C:GetEndpoints(Q1, false) == before)
check("off: extra area gone", #C.Quests[Q2].Objectives[IDX] == orig)
check("off: no recorded drop rate", not C:WithDropRate(DQ, "Test Fang: 1/5"):find("~", 1, true))
HOPTS.UseCollected = nil
K:Reapply()
check("on again: all back", C.Quests[NEW] ~= nil and #C:GetEndpoints(Q1, false) == before + 1
    and #C.Quests[Q2].Objectives[IDX] == orig + 1)
local ticks = K:Store().quests[Q2].obj[IDX].src["npc:3003"]
HOPTS.CollectData = false
POS.x = 0.9
objs[IDX].numFulfilled = 3
K:OnQuestState()
check("recording off: tick not kept", K:Store().quests[Q2].obj[IDX].src["npc:3003"] == ticks)
HOPTS.CollectData = nil
K:Clear()
check("cleared: store empty", next(K:Store().quests) == nil)
check("cleared: data back to the shipped one", C.Quests[NEW] == nil and #C:GetEndpoints(Q1, false) == before
    and #C.Quests[Q2].Objectives[IDX] == orig)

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
