-- The Collector (Companion/AzerothAtlas_Collector), 2026-11-25: the one
-- quest data recorder since 2026-12-02. Loaded on its own - no Azeroth
-- Atlas files - on the setup's stubs; tests/collector.lua runs it beside
-- the addon.
local K = AzerothAtlasCollector
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
local function fire(event, ...) FRAME_SCRIPT(FRAME, event, ...) end
local function npc(id, n) return ("Creature-0-1-2-3-%d-%08d"):format(id, n or 1) end
local function scan() fire("QUEST_LOG_UPDATE"); RUN_TIMERS() end
local function cellsOf(rec) local n = 0; for _, c in pairs(rec.cells or {}) do n = n + c end; return n end

check("global table", K ~= nil)
check("slash command", SlashCmdList.AZEROTHATLASCOLLECTOR ~= nil)

-- It records beside Azeroth Atlas too (the addon only uses what it records),
-- quietly: the addon's /aatlas collect speaks for it.
local heard = {}
K:Listen(function(what, id) heard[#heard + 1] = what .. ":" .. tostring(id) end)
local function heardOf(entry) for _, h in ipairs(heard) do if h == entry then return true end end return false end
LOADED.AzerothAtlas = true
fire("PLAYER_LOGIN")
RUN_TIMERS()
check("on beside the full addon", K.Active == true)
check("no login line beside it", #SAID == 0, SAID[1])
local store = AzerothAtlasCollectorDB.QuestCollect
check("store made, with an id", type(store) == "table" and type(store.id) == "string" and store.instRaw == true)

-- A giver.
UNITS.npc = { guid = npc(4321), name = "Test Giver" }
QUEST_ID = 5001
fire("QUEST_DETAIL")
local g = store.quests[5001] and store.quests[5001].start and store.quests[5001].start["npc:4321"]
check("giver recorded", g and g.map == 1443 and math.abs(g.x - 40) < 0.01, g and g.map)
check("giver named", store.names["npc:4321"] == "Test Giver")
check("listener told of the giver and the faction", heardOf("quest:5001") and heardOf("side:5001"))

-- Objective ticks, with a dip that comes back.
QLOG = { { questID = 5001, title = "Bones", level = 42,
           objectives = { { text = "Bone: 0/5", type = "item", numFulfilled = 0, finished = false } } } }
scan()
check("quest name kept", store.quests[5001].name == "Bones" and store.quests[5001].level == 42)
for _, n in ipairs({ 1, 2, 0, 2, 3 }) do
    QLOG[1].objectives[1].numFulfilled = n
    QLOG[1].objectives[1].text = ("Bone: %d/5"):format(n)
    scan()
end
check("ticks counted once through a dip", cellsOf(store.quests[5001].obj[1]) == 3, cellsOf(store.quests[5001].obj[1]))

-- Loot: drop rate, and the tick put down to the corpse.
LOOT = { { name = "Bone", id = 9001, guids = { npc(777, 1) } } }
fire("LOOT_OPENED")
LOOT = { { name = "Linen Cloth", id = 2589, guids = { npc(777, 2) } } }
fire("LOOT_READY")
local d = store.drops.Bone
check("drop counted", d and d.m[777] and d.m[777].k == 2 and d.m[777].d == 1 and d.id == 9001)
check("listener told of the drop", heardOf("drops:5001"))
QLOG[1].objectives[1].numFulfilled, QLOG[1].objectives[1].text = 4, "Bone: 4/5"
scan()
check("tick from the looted corpse", store.quests[5001].obj[1].src["npc:777"] == 1)

-- A continent map is skipped; a cave goes up to its zone.
MAPTYPE[1443] = 2
QLOG[1].objectives[1].numFulfilled, QLOG[1].objectives[1].text = 5, "Bone: 5/5"
scan()
check("no spot on a continent map", cellsOf(store.quests[5001].obj[1]) == 4, cellsOf(store.quests[5001].obj[1]))
MAPTYPE[1443] = 3
PLAYER.map = 9999
MAPTYPE[9999], PARENT[9999] = 5, 1443
QLOG[2] = { questID = 5002, title = "Cave", level = 40,
            objectives = { { text = "Crystal: 0/2", type = "item", numFulfilled = 0 } } }
scan()
QLOG[2].objectives[1].numFulfilled, QLOG[2].objectives[1].text = 1, "Crystal: 1/2"
scan()
local key = next(store.quests[5002].obj[1].cells)
check("cave spot on its zone", key and math.floor(key / 1000000) == 1443, key)
-- With Azeroth Atlas's map lent: the cave map itself (the addon draws caves).
K.MapForPlayer = function() return 9999 end
QLOG[2].objectives[1].numFulfilled, QLOG[2].objectives[1].text = 2, "Crystal: 2/2"
heard = {}
scan()
local onCave = false
for k in pairs(store.quests[5002].obj[1].cells) do if math.floor(k / 1000000) == 9999 then onCave = true end end
check("lent map used as it is", onCave)
check("listener told of the tick", heardOf("quest:5002"))
K.MapForPlayer = function() return 1443 end
MAPTYPE[1443] = 2
QLOG[2].objectives[2] = { text = "Shard: 0/2", type = "item", numFulfilled = 0 }
scan()
QLOG[2].objectives[2].numFulfilled, QLOG[2].objectives[2].text = 1, "Shard: 1/2"
scan()
local shard = store.quests[5002].obj[2]
check("lent map: still no spot on a continent", shard and next(shard.cells) == nil)
QLOG[2].objectives[2] = nil
MAPTYPE[1443] = 3
K.MapForPlayer = nil
PLAYER.map = 1443

-- Inside a dungeon: the game's instance id and the room.
INSTANCE = 349
SUBZONE = "Foulspore Cavern"
QLOG[3] = { questID = 5003, title = "Moss", level = 45,
            objectives = { { text = "Moss: 0/1", type = "item", numFulfilled = 0 } } }
scan()
QLOG[3].objectives[1].numFulfilled, QLOG[3].objectives[1].text = 1, "Moss: 1/1"
scan()
local r = store.quests[5003].obj[1]
check("dungeon: instance id kept", r.inst and r.inst[349] == 1)
check("dungeon: room kept", r.rooms and r.rooms["349|Foulspore Cavern"] == 1)
check("dungeon: no outdoor spot", next(r.cells) == nil)
INSTANCE, SUBZONE = nil, ""

-- Kill credit after the target moved on.
QLOG[4] = { questID = 5004, title = "Roses", level = 43,
            objectives = { { text = "Rowdy Rose slain: 0/1", type = "monster", numFulfilled = 0 } } }
scan()
UNITS.target = { guid = npc(254001), name = "Rowdy Rose" }
fire("PLAYER_TARGET_CHANGED")
UNITS.target = { guid = npc(254002), name = "Thornling" }
fire("PLAYER_TARGET_CHANGED")
QLOG[4].objectives[1].numFulfilled, QLOG[4].objectives[1].text = 1, "Rowdy Rose slain: 1/1"
scan()
check("kill put down to the mob named", store.quests[5004].obj[1].src["npc:254001"] == 1)

-- Paused, cleared.
SlashCmdList.AZEROTHATLASCOLLECTOR("off")
QLOG[4].objectives[1].numFulfilled, QLOG[4].objectives[1].text = 2, "Rowdy Rose slain: 2/2"
scan()
check("paused: nothing recorded", store.quests[5004].obj[1].src["npc:254001"] == 1)
check("paused: says so", K:IsRecording() == false)
SlashCmdList.AZEROTHATLASCOLLECTOR("on")
heard = {}
SlashCmdList.AZEROTHATLASCOLLECTOR("clear yes")
check("cleared", next(AzerothAtlasCollectorDB.QuestCollect.quests) == nil)
check("listener told of the clearing", heardOf("cleared:nil"))
SlashCmdList.AZEROTHATLASCOLLECTOR("")
check("status says how to send it", SAID[#SAID]:find("AzerothAtlas_Collector.lua", 1, true) ~= nil, SAID[#SAID])

print(("%d passed, %d failed"):format(pass, fail))
