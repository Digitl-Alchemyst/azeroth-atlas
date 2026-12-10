---------------------------------------------------------------------------------------
-- Azeroth Atlas | Quest/Data/RaidData.lua
--
-- HAND-KEPT - nothing generates this file. WoW Forever's raids, for the
-- Dungeon Journal's Raids tab (Quest/DungeonIndex.lua Index:Raids). Each
-- record has the shape Quest/Data/DungeonLootData.lua gives a dungeon, so
-- the journal's pages draw it the same way, plus:
--   id        the journal's id: the game's group-finder activity where it
--             has one (Onyxia's Lair), else the instance id
--   activity  that activity id (for the game's own level suggestion), or nil
--   inst      the instance id (GetInstanceInfo's 8th value)
--   size      players
--   attunement  the quest chain page that lets you in ("chain:<name>")
--   entrances { { map, x, y (0-100), where }, ... }, or { dungeon, where }
--             for one inside a dungeon
--   bosses    { name, npc, aliases, level, portrait = { d = displayID } },
--             in the order the raid takes them. No loot yet: no addon or
--             game table has the new raids' loot (2026-12-10).
--
-- Sources (2026-12-10, the day Hyjal Summit, the Barrow Deeps and Onyxia's
-- Lair opened on Forever):
--   * The game's Map table (wago.tools wowf 1.60.1.71346): instances 2981
--     Hyjal Summit and 3052 The Barrow Deeps, both raids; Onyxia's Lair 249
--     (group-finder activity 838, 40 players).
--   * Forever Dungeon Journal 3.0.4 (by Exehn), Systems/Raids.lua: sizes,
--     the boss lists, the Hyjal Summit entrance (Mount Hyjal 85.0, 33.0;
--     QuestieDB 1.1.12's "entrance to Hyjal Summit" quest spot, Gathering
--     Storm, is 84.0, 33.5).
--   * The Barrow Deeps' three ways in: the user, 2026-12-10.
--   * Onyxia: npc 10184, display 8570 (Leatrix Maps' boss pin); entrance
--     as the world map's (Map/Data/GuideDungeonEntrance.lua).
-- The Barrow Deeps' list is FDJ's. LoreForever 1.31.0 names a "Deepscar
-- Matriarch" where FDJ has "Well of Sorrow": the boss is Well of Sorrow
-- (the user, 2026-12-10).
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas

AzerothAtlas.RaidData = {
    {
        id = 838, activity = 838, inst = 249, name = "Onyxia's Lair", min = 60, max = 60, size = 40,
        level = "60",
        location = "Wyrmbog, Dustwallow Marsh",
        description = "Onyxia, broodmother of the black dragonflight, in her cave under the Wyrmbog. "
            .. "You need the Drakefire Amulet to go in: the Onyxia Attunement chain.",
        attunement = "chain:Onyxia Attunement",
        entrances = {
            { 1445, 52.41, 76.39, "The Wyrmbog, Dustwallow Marsh" },
        },
        bosses = {
            { name = "Onyxia", npc = 10184, aliases = { "Onyxia" }, portrait = { d = 8570 } },
        },
        quests = {},
    },
    {
        id = 3052, inst = 3052, name = "The Barrow Deeps", min = 60, max = 60, size = 10,
        level = "60",
        location = "Mount Hyjal and Winterspring",
        description = "The barrow dens deep under Mount Hyjal, where the Druids of the Claw once slept. "
            .. "The Watchers keep a camp outside, with their quartermaster, Nelanna Keeneye.",
        entrances = {
            { 2482, 68.87, 62.47, "Tainted Foothills, up the ramp at the north end (nearest flight path: Tainted Foothills)" },
            { 1452, 49.79, 47.16, "In the ruins south of Lake Kel'Theril (nearest flight path: Everlook)" },
            { dungeon = "Blackmaw Hold", where = "Inside Blackmaw Hold, right behind its last boss, Varrox Bleakhoof" },
        },
        bosses = {
            { name = "Chillhowl", aliases = { "Chillhowl" } },
            { name = "Khalith the Dreadspinner", aliases = { "Khalith the Dreadspinner", "Khalith" } },
            { name = "Amethrax", aliases = { "Amethrax" } },
            { name = "Ravus and Darlissa", aliases = { "Ravus and Darlissa", "Ravus", "Darlissa" } },
            { name = "Elder Tangleclaw", aliases = { "Elder Tangleclaw", "Tangleclaw" } },
            { name = "Well of Sorrow", aliases = { "Well of Sorrow" } },
            { name = "Del'lynar Songwood", aliases = { "Del'lynar Songwood", "Del'lynar" } },
            { name = "Sonya Darkhallow", aliases = { "Sonya Darkhallow", "Sonya" } },
        },
        quests = {},
    },
    {
        id = 2981, inst = 2981, name = "Hyjal Summit", min = 60, max = 60, size = 20,
        level = "60",
        location = "Summit of Eternity, Mount Hyjal",
        description = "The top of Mount Hyjal, held by the Wild King and his Blackthorne Pact of apostate druids.",
        entrances = {
            { 2482, 85.0, 33.0, "Summit of Eternity, Mount Hyjal" },
        },
        bosses = {
            { name = "Bandalar", aliases = { "Bandalar" } },
            { name = "Time-Lost Battalion", aliases = { "Time-Lost Battalion" } },
            { name = "Old Gloomlurker", aliases = { "Old Gloomlurker", "Gloomlurker" } },
            { name = "Kathris the Haunted", aliases = { "Kathris the Haunted", "Kathris" } },
            { name = "Elder Minderel", aliases = { "Elder Minderel", "Minderel" } },
            { name = "Council of Thorns", aliases = { "Council of Thorns" } },
            { name = "The Wild King", aliases = { "The Wild King", "Wild King" } },
            { name = "Ancient of Decay", aliases = { "Ancient of Decay" } },
            { name = "Sylvestris Dusksong", aliases = { "Sylvestris Dusksong", "Sylvestris" } },
            { name = "Gharalis the Abyssal", aliases = { "Gharalis the Abyssal", "Gharalis" } },
            { name = "Anara Chillwind", aliases = { "Anara Chillwind", "Anara" } },
            { name = "Tracker Stillwind", aliases = { "Tracker Stillwind", "Stillwind" } },
            { name = "Nythus the Dreambound", aliases = { "Nythus the Dreambound", "Nythus" } },
        },
        quests = {},
    },
}
