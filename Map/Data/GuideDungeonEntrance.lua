---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/Data/GuideDungeonEntrance.lua
--
-- Dungeon and raid entrance icons (one category, one filter row:
-- "DungeonEntrance"). Source: Carbonite/Data/camelot/Zones.lua's Nx.Zones,
-- keyed by INSTANCE mapID, "name|minLvl|maxLvl|faction|typ|entryId|ex|ey|
-- numPlayers": entryId/ex/ey (the owner zone's mapID and the entrance's
-- position in it, 0-100) are only filled for instance rows. Every dungeon
-- and raid with an entrance, classic and WoW Forever's own, is copied here
-- into a LOCAL table (so it never collides with Carbonite's own Nx.Zones
-- if that addon is loaded). The source's faction for these is always 3
-- ("instance"), not a side, so every entry is faction 0 (both).
--
-- The conversion loop at the bottom turns it into the
-- "[ownerMapId] = 'fac,x,y|fac,x,y'" shape every Guide file uses, so
-- RefreshServiceIcons needs no parsing of its own.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local Map = AzerothAtlas.Map

-- { instanceName, ownerMapId, ex, ey }; instanceName is also the hover
-- label. Ten entrances are moved from Zones.lua's places (made for older
-- zone maps) to where Forever Dungeon Routes and Dungeon Crawler Forever
-- agree: see ENTRANCE_FIXES in Tools/one_off_imports/gen_quest_data.py.
local RAW_INSTANCES = {
    { "Ragefire Chasm",               1454, 53.2, 48.7 },
    -- The portal itself, checked in game.
    { "Zul'Farrak",                   1446, 38.7,  20.1 },
    { "The Temple of Atal'Hakkar",    1435, 69.83, 54.14 },
    { "The Stockade",                 1453, 51.4,  68.3 },
    { "Gnomeregan",                   1426, 24.38, 39.8 },
    { "Blackfathom Deeps",            1440, 14.15, 13.9 },
    { "Uldaman",                      1418, 44.44, 12.19 },
    -- The back entrance, checked in game. Also a hand fix (more_entrances,
    -- Tools/quest_db/fixes/dungeons/uldaman.toml), for routing.
    { "Uldaman (back entrance)",      1418, 67.8,  44.2 },
    { "Dire Maul",                    1444, 62.0, 33.3 },
    { "Blackrock Depths",             1428, 32.5, 30.0 },
    { "Blackrock Spire",              1428, 36.5, 25.4 },
    { "Maraudon",                     1443, 29.48, 62.53 },
    { "The Deadmines",                1436, 42.56, 71.72 },
    { "Wailing Caverns",              1413, 46.0, 36.3 },
    { "Razorfen Downs",               1413, 50.9, 92.9 },
    { "Razorfen Kraul",               1413, 43.59, 90.16 },
    { "Scholomance",                  1422, 69.77, 73.51 },
    { "Shadowfang Keep",              1421, 44.86, 67.86 },
    { "Stratholme",                   1423, 27.09, 12.6 },
    { "Scarlet Monastery",            1420, 85.1, 31.4 },
    { "Naxxramas",                    1423, 40.0,  25.8 },
    { "Molten Core",                  1428, 32.5, 30.0 },
    { "Ruins of Ahn'Qiraj",           1451, 29.1,  93.8 },
    -- Carbonite's Zones.lua lists this one under owner map 70, which isn't
    -- a zone id on this client (every other row is 14xx), so the flag
    -- never showed. 52.41, 76.39 is the lair's entrance in Dustwallow
    -- Marsh, 1445 here. Tools/one_off_imports/gen_quest_data.py applies the same fix to
    -- QuestData.Instances and checks the two lists stay identical.
    { "Onyxia's Lair",                1445, 52.41, 76.39 },
    { "Blackwing Lair",               1428, 36.5, 25.4 },
    { "Temple of Ahn'Qiraj",          1451, 29.1,  93.8 },
    { "Zul'Gurub",                    1434, 53.9, 17.6 },
    { "City of Dalaran",              1416, 9.8,   60.6 },
    { "Excavation Site: Wetlands",    1437, 52.3,  66.4 },
    { "Ruins of Lordaeron",           1458, 72.9,  11.3 },
    { "The Hall of Thanes",           1455, 46.8,  52.3 },
    { "The Drowned City",             1434, 21.5,  27.8 },
    { "Blackmaw Hold",                1447, 39.6,  32.7 },
    { "Alcaz Prison",                 1445, 75.3,  14.1 },   -- FDJ's portal (Zones.lua has 77.5, 17.2)
    { "The Shaper's Terrace",         1449, 49.1,  1.0 },
    { "Krol'dok Stronghold",          2548, 37.5,  37.4 },
    -- Forever's raids, opened 2026-12-10 (Quest/Data/RaidData.lua). Hyjal
    -- Summit: Forever Dungeon Journal 3.0.4's entrance (QuestieDB's quest
    -- spot at the entrance, Gathering Storm, is 84.0, 33.5). The Barrow
    -- Deeps' two outdoor ways in, from the user: up the ramp at the north
    -- end of the Tainted Foothills, and in the ruins south of Lake
    -- Kel'Theril in Winterspring (the third is inside Blackmaw Hold: Map/
    -- Data/DungeonExtraPins.lua). Not routed to: no quest is done inside
    -- them yet, so they aren't in QuestData.Instances.
    { "Hyjal Summit",                 2482, 85.0,  33.0 },
    { "The Barrow Deeps",             2482, 68.87, 62.47 },
    { "The Barrow Deeps",             1452, 49.79, 47.16 },
}

-- Names may not contain "," or "|", which the Guide format can't carry.
local byZone = {}
for _, inst in ipairs(RAW_INSTANCES) do
    local name, ownerMapId, ex, ey = inst[1], inst[2], inst[3], inst[4]
    local entry = ("0,%g,%g,%s"):format(ex, ey, name)
    byZone[ownerMapId] = byZone[ownerMapId] and (byZone[ownerMapId] .. "|" .. entry) or entry
end

Map.GuideData = Map.GuideData or {}
Map.GuideData["DungeonEntrance"] = byZone
Map.GuideData["DungeonEntrance"].Mode = 32
