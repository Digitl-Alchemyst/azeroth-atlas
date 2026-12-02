---------------------------------------------------------------------------------------
-- Azeroth Atlas | Quest/Data/QuestDBManual.lua
--
-- HAND-MAINTAINED - unlike the other files in this folder, nothing
-- generates this one. It holds what the generated data can't know:
-- this server's newest content, where QuestieDB has the quests but not
-- where their objectives, givers or turn-ins are.
--
-- Read by QuestCatalog.lua (loaded after this file):
--   QuestDungeons  quest id -> instance ids (comma-separated) the quest's
--                  objectives are done inside. Routing and the quest
--                  pins then point at the dungeon's entrance - without
--                  this they fell back to the quest giver.
--   ManualStart /  Start / End in the rows' packed shape
--   ManualEnd      ("giverId|mapId|32|x|y", 0-100 zone percent). Only
--                  fill a row that has no position of its own.
--   ManualStartOverride  quest id -> Start, REPLACING the row's own (a
--                  pickup the data places wrongly; checked in game).
--   ManualEndOverride    the same for End (a turn-in placed wrongly).
--   ManualRequiredClasses  quest id -> class bit mask (WARRIOR=1 PALADIN=2
--                  HUNTER=4 ROGUE=8 PRIEST=16 SHAMAN=64 MAGE=128
--                  WARLOCK=256 DRUID=1024), for class quests no source
--                  marks as one. Added to QuestDBExtras' RequiredClasses:
--                  the pickup is hidden from other classes, and a shared
--                  copy in another class's log is flagged.
--   ManualObjectives  quest id -> { [objective index] = { "name|mapId|32|x|y", ... } }.
--                  REPLACES that objective's generated locations - for
--                  rows the source data places wrongly (checked in game).
--   ManualProvidedItems  quest id -> "itemId:vendor:name,..." - items the
--                  player crafts, buys or brings, for quests the generated
--                  ProvidedItems (QuestDBRules.lua) misses.
--   ManualRows     quest id -> a whole row, for quests no source has.
--   ManualRules    quest id -> pickup rule, replacing QuestDBRules' one.
--   ManualSide     quest id -> 0 both / 1 Alliance / 2 Horde, replacing
--                  a row's wrong faction.
--   ObjectiveNotes  quest id -> notes on objectives no data places; with
--                  `hold`, routing won't send you back to the giver
--                  while that objective is unfinished; with `map` too, it
--                  takes the game's marker for the quest on that map.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.QuestData = AzerothAtlas.QuestData or {}
local QuestData = AzerothAtlas.QuestData

QuestData.Names = QuestData.Names or {}
QuestData.Names[252019] = QuestData.Names[252019] or "Abra Cadabra"
-- Riverglades dock, 79.45, 52.71: turn-in for Twice Misplaced Trust (97332)
-- and giver of the Riverglades coast quests (95118-95123).
QuestData.Names[259961] = QuestData.Names[259961] or "Wharfmaster Whizzbuzz"
-- Steamwheedle Port's Wanted Poster (QuestieDB object 142122), 66.82, 22.29.
QuestData.Names[142122] = QuestData.Names[142122] or "Wanted Poster"
-- Tunk, the ogre blacksmith in Krol'dok Stronghold (QuestieDB NPC 259256).
QuestData.Names[259256] = QuestData.Names[259256] or "Tunk"
-- Commander Folkar, chained up inside Alcaz Prison (FDJ 2.1.7: NPC 260386).
QuestData.Names[260386] = QuestData.Names[260386] or "Commander Folkar"

---------------------------------------------------------------------------------------
-- The Drowned City (instance 2970), new to WoW Forever. Entrance:
-- underwater in Sunken Hollow, Stranglethorn Vale, about 21.5, 27.8
-- (QuestData.Instances). QuestieDB names every objective (the four
-- Tablets of I'lalai, Var'Taka, Captain Dreadrise, the fetish and idol
-- droppers) but has no spawn for any of them. Quest list and givers:
-- ForeverDungeonJournal (Data/Dungeons.lua, Data/QuestUpdates.lua).
---------------------------------------------------------------------------------------

QuestData.QuestDungeons = {
    -- 2026-11-24 (user's screenshot: An'she's Radiance 1.6k yd away while
    -- the other Maraudon quests showed the entrance): no source linked it
    -- to Maraudon (280) - the row has no objectives at all.
    [96776] = "280",    -- An'she's Radiance (Horde, Olana Brighthoof, Mulgore)
    -- 2026-11-28: the three rows added from Dungeon Questie (ManualRows).
    [3366] = "279",     -- The Glowing Shard, Wailing Caverns
    [3911] = "242",     -- The Last Element, Blackrock Depths
    [95056] = "3039",   -- Krol'dok No More!, Krol'dok Stronghold
    -- 2026-11-25, from the first collected-data export (Docs/
    -- CollectedReport.md): objectives recorded inside a dungeon no source
    -- named. Neither row has an objective line at all.
    [93450] = "280",    -- Phantasmal Problems (Vindael, Shen'dralas): Phantasmal Blade
    [96775] = "219",    -- Zum'rah's Head (Horde, Mazu'kon): Zum'rah drops it in Zul'Farrak
    [95775] = "2970",   -- The Drowned City (Horde): rubbings of the four tablets
    [95776] = "2970",   -- The Only Good Brinescale...: kill Var'Taka
    [96774] = "2970",   -- Ancient Gurubashi Idol (Horde)
    [95787] = "2970",   -- Take Two With Water (Alliance): rubbings of the four tablets
    [95788] = "2970",   -- Magics of the Drowned City: 5 I'lalai Fetishes
    [97130] = "2970",   -- Ancient Gurubashi Secrets (Alliance)
    [95789] = "2970",   -- Shady Saltseers: 10 Voodoo-Infused Artifacts
    [95791] = "2970",   -- The Saltseer Captain: Captain Dreadrise + 3 Saltseer Coroners

    -- Krol'dok Stronghold (instance 3039), new to WoW Forever. Entrance:
    -- Riverglades, 37.5, 37.4 (QuestData.Instances). Quest list from
    -- ForeverDungeonJournal (Data/Dungeons.lua, "Wowhead Forever's list for
    -- the dungeon"). QuestieDB names the items but places none of them.
    [94968] = "3039",   -- Eye of Mugg (Horde): Overlord Mugg, last boss
    [94982] = "3039",   -- Eye of Mugg (Alliance)
    [94972] = "3039",   -- Tome of Twilight (Horde): from Nar'gurk
    [94984] = "3039",   -- Tome of Twilight (Alliance): kill Nar'gurk
    [94975] = "3039",   -- A Token of Vengeance (Horde): 15 Cultist Ears
    [94983] = "3039",   -- Twilight Mementos (Alliance): 8 Twilight Bangles
    [96771] = "3039",   -- Vengeance of the Highborne (Alliance): Zalfan Moonshadow

    -- 2026-11-20: The Spider God (2936) - read the Tablet of Theka inside
    -- Zul'Farrak (key 219). Its row only has a point by the entrance, so
    -- the Venom Bottles chain (Hinterlands) wasn't flagged as leading to
    -- ZF (user: "it begins a quest chain that leads to a dungeon quest
    -- for zul farrak").
    [2936] = "219",

    -- 2026-11-27 (user: "quest are not showing properly in the dungeon map
    -- for alcaz prison"). Alcaz Prison (instance 2994), new to WoW Forever.
    -- No row has an objective line, so nothing tied these to the prison:
    -- the map sent them back to their givers. Quest list, givers and
    -- chains: Forever Dungeon Journal 2.1.7 (Data/QuestUpdates.lua,
    -- alcazquests2) and DungeonGuideForever's quest records.
    [96772] = "2994",   -- The Dragon's Journal (Alliance): Zarla's Journal, from Blazeroar
    [96334] = "2994",   -- Blood Red Bandanas (Horde): from the Defias guards
    [96332] = "2994",   -- A Little Payback (Horde): Strashaz naga, Ca'zass's Head
    [96381] = "2994",   -- A Bit of Wet Work (Alliance): the same
    [95309] = "2994",   -- No Orc Left Behind (Horde): find Commander Folkar
    [95454] = "2994",   -- The Honor of the Kor'kron (Horde): the note past Blazeroar
    [96369] = "2994",   -- Bad News for Folkar (Horde): back to Folkar
    [95262] = "2994",   -- The Secret Prison (Alliance): the note past Blazeroar
    [96335] = "2994",   -- The Man in the Iron Chains: Ornate Shackle Key, The Questioner
}

-- Quest id -> the boss that drops what the quest needs, for objectives
-- whose text names the item, not the boss (Map/DungeonPins.lua marks
-- that boss on the dungeon map). Var'Taka and Captain Dreadrise are
-- named in their own objectives.
QuestData.DungeonQuestBosses = {
    [96774] = "Deathless Marrow",   -- Ancient Gurubashi Idol (Horde)
    [97130] = "Deathless Marrow",   -- Ancient Gurubashi Secrets (Alliance)
    [94968] = "Overlord Mugg",      -- Eye of Mugg (Horde): "their leader"
    [94982] = "Overlord Mugg",      -- Eye of Mugg (Alliance)
    [94972] = "Nar'gurk",           -- Tome of Twilight (Horde): the item, not the boss
    [94984] = "Nar'gurk",           -- Tome of Twilight (Alliance)
    -- 2026-11-27, Alcaz Prison (FDJ 2.1.7's loot lists): neither objective
    -- names its boss.
    [96772] = "Blazeroar",          -- The Dragon's Journal: Zarla's Journal
    [96335] = "The Questioner",     -- The Man in the Iron Chains: Ornate Shackle Key
}

-- [instanceID] = objectives no database has a position for, tied to
-- the boss they are found near (Map/DungeonPins.lua: the boss pin turns
-- gold and its tooltip says so while the objective is unfinished).
-- `match` is lower-case text of the objective. Source: forg.gg's
-- Drowned City guide (2026-11-16) - approximate by its own account.
-- The first tablet: next to the first boss (user, in-game, 2026-11-16).
QuestData.DungeonObjectiveHints = {
    [2970] = {
        { match = "first tablet", boss = "Zul'Alai", text = "The First Tablet is next to Zul'Alai, the first boss" },
        { match = "second tablet", boss = "Var'Taka", text = "The Second Tablet is near Var'Taka (guide, approximate)" },
        { match = "third tablet", boss = "Captain Dreadrise", text = "The Third Tablet sits in a skull's mouth near Captain Dreadrise (guide)" },
        { match = "fourth tablet", boss = "Min'loth", text = "The Fourth Tablet is behind Min'loth (guide)" },
        { match = "saltseer coroner", boss = "Captain Dreadrise", text = "The Saltseer Coroners are with Captain Dreadrise (guide)" },
    },
    -- 2026-11-20 (user: "for the 4 dungeons in my level range ... make sure
    -- the map shows where each quest is done"). Keyed by instance id (as
    -- above). Which boss drops what: QuestieDB's item drop lists; where
    -- the rest is: Forever Dungeon Journal's boss notes. Objectives named
    -- after their boss (Gahz'rilla's Electrified Scale, Nekrum's
    -- Medallion, Zum'rah's Head, Princess Theradras) find it on their own.
    -- Uldaman (instance 70).
    [70] = {
        { match = "necklace sapphire", boss = "Grimlok", text = "Grimlok drops the sapphire" },
        { match = "necklace power source", boss = "Archaedas", text = "Archaedas drops the power source" },
        { match = "obsidian power source", boss = "Ironaya",
          text = "From the Obsidian Sentinel, just past Ironaya toward the back entrance (journal)" },
    },
    -- 2026-11-29 (user: in Sunken Temple none of the inside quests were
    -- flagged on the map). Sunken Temple (instance 109): the egg is filled
    -- in the Avatar of Hakkar's room (the quest's journal note: "Fill the
    -- Egg of Hakkar from the Hakkari Bloodkeepers to summon the Avatar of
    -- Hakkar"); Jammal'an's barrier (DungeonLootData's note).
    [109] = {
        { match = "filled egg of hakkar", boss = "Avatar of Hakkar",
          text = "Fill the Egg of Hakkar in his room from the Hakkari Bloodkeepers - that summons the Avatar" },
        { match = "head of jammal'an", boss = "Jammal'an the Prophet",
          text = "Kill the six troll guardians on the balconies first - that drops his barrier" },
    },
    -- Zul'Farrak (instance 209).
    [209] = {
        { match = "tiara of the deep", boss = "Hydromancer Velratha",
          text = "Hydromancer Velratha drops it - she patrols by the pool and the Gong" },
        { match = "divino-matic rod", boss = "Sergeant Bly", text = "Sergeant Bly drops it, after the pyramid event" },
        { match = "nekrum's medallion", boss = "Nekrum Gutchewer", text = "Nekrum Gutchewer drops it, in the pyramid event" },
        { match = "first mosh'aru", boss = "Theka the Martyr", text = "Theka the Martyr drops the First Tablet" },
        { match = "second mosh'aru", boss = "Hydromancer Velratha", text = "Hydromancer Velratha drops the Second Tablet" },
        { match = "spider god", boss = "Theka the Martyr", text = "Read the Tablet of Theka, in Theka the Martyr's room" },
        { match = "farraki papyrus", boss = "Witch Doctor Zum'rah",
          text = "From the Zul'Farrak Zombies and Shallow Graves in Zum'rah's graveyard" },
    },
    -- Maraudon (instance 349).
    [349] = {
        { match = "celebrian diamond", boss = "Lord Vyletongue", text = "Lord Vyletongue drops the Celebrian Diamond" },
        { match = "celebrian rod", boss = "Noxxion", text = "Noxxion drops the Celebrian Rod" },
        { match = "scepter of celebras", boss = "Celebras the Cursed",
          text = "Celebras the Redeemed makes it here, where Celebras the Cursed falls" },
    },
    -- Krol'dok Stronghold (instance 3039): the ears and bangles drop from
    -- every Twilight's Hammer cultist, Commander Zarmok among them
    -- (QuestieDB); the rest of the cultists have no positions.
    [3039] = {
        { match = "cultist ear", boss = "Twilight Commander Zarmok",
          text = "Zarmok drops them - so does every Twilight's Hammer cultist in the stronghold" },
        { match = "twilight bangle", boss = "Twilight Commander Zarmok",
          text = "Zarmok drops them - so does every Twilight's Hammer cultist in the stronghold" },
    },
}

-- [instanceID] = objectives found in a room rather than on a boss: the
-- room (Map/Data/DungeonRoomData.lua's name for it) is shaded in the
-- quest's colour on the dungeon map while the objective is unfinished
-- (Map/DungeonRooms.lua GetQuestRoomPins). `match` is lower-case text
-- of the objective.
QuestData.DungeonObjectiveRooms = {
    [2970] = {
        -- Shady Saltseers (95789): the Voodoo-Infused Artifacts drop from
        -- the Saltseer mobs in the Altar of the Serpent, Captain
        -- Dreadrise's room on the north side (user, in game, 2026-11-19).
        { match = "infused artifact", room = "Altar of the Serpent",
          text = "Drop from the Saltseers in the Altar of the Serpent" },
    },
    -- 2026-11-20: Maraudon. Rot and Regret (93404): the Vial of Earth Song
    -- Water. 2026-11-24, Wowhead (via the user's group): "In the waters
    -- below the last boss Princess Theradras, swims the another boss
    -- Rotgrip. In the eastern part of this pool, under the stone bridge,
    -- is a round water geyser above the surface. Interact with this to
    -- loot Vial of Earth Song Water".
    [349] = {
        { match = "vial of earth song", room = "Earth Song Falls",
          text = "Click the round water geyser in the east of Rotgrip's pool, under the stone bridge, below Princess Theradras" },
        -- Vyletongue Corruption (7029 / 7041): the vines are in the orange
        -- wing (warcraft.wiki.gg: "Find the Vylestem vines inside the
        -- orange caverns"; FDJ: "inside (orange side)").
        { match = "vylestem vines", room = "Foulspore Cavern",
          text = "Use the Filled Cerulean Vial by a Vylestem Vine, then kill the Noxxious Scion" },
        -- An'she's Radiance (96776): "past the earth song falls", a chamber
        -- "filled with brilliant white crystals and guarded by mighty
        -- giants", the crystal "At the highest part of this chamber"
        -- (Wowhead Forever quest text; FDJ the same). Our room data has
        -- no such chamber, so Earth Song Falls is the nearest named room.
        -- The Pariah's Instructions (7067): the Spirit of Veng (user,
        -- 2026-11-27: "the kahn veng is in the naxious hollow inside the
        -- dungeon"), while the amulet is in the bags and his gem isn't.
        { match = "amulet of union", room = "The Noxious Hollow",
          withItem = 17757, withoutItem = 17765,
          text = "Veng - the Gem of the Fifth Kahn" },
        -- Maraudos: "roaming the Wicked Grotto" (warcraft.wiki.gg).
        { match = "amulet of union", room = "The Wicked Grotto",
          withItem = 17757, withoutItem = 17764,
          text = "Maraudos roams here - the Gem of the Fourth Kahn" },
        { match = "an'she", room = "Earth Song Falls",
          text = "Go on past Earth Song Falls to the chamber of white crystals guarded by giants - the crystal is at its highest part" },
    },
}

-- 2026-11-22 (user, Zul'Farrak). [instanceID] = objectives found across an
-- area of a dungeon our room data doesn't cover (Zul'Farrak is open air:
-- no rooms). Each is an ellipse on the game map `map`: centre x, y and
-- size w, h, all 0-1 of that map, shaded in the quest's colour while the
-- objective is unfinished (Map/DungeonPins.lua). hover = true: it covers
-- most of the dungeon, so it shows only while the quest is hovered in the
-- Quest Journal. `match` is lower-case text of the objective.
QuestData.DungeonObjectiveAreas = {
    [209] = {
        -- Troll Temper (3042): "trolls everywhere" - the whole walkable
        -- part of the map, the entry path up to the temples.
        { match = "troll temper", hover = true, map = 219, x = 0.45, y = 0.42, w = 0.60, h = 0.76,
          text = "Drops from nearly every Sandfury troll in Zul'Farrak" },
        -- Scarab Shells (2865): the Scarabs round Theka the Martyr's room.
        { match = "uncracked scarab", map = 219, x = 0.533, y = 0.255, w = 0.12, h = 0.12,
          text = "The Scarabs round Theka the Martyr's room" },
    },
    -- 2026-11-27: Alcaz Prison (instance 2994). Its levels are Forever
    -- Dungeon Journal's own pictures, no game map: `floor` = FDJ's level,
    -- x, y, w, h 0-1 on it. Our room data has nothing on its first level.
    -- Where the mobs are: Warcraft Tavern's guide - from the entrance
    -- "head straight ahead ... You'll mostly be fighting assorted Strashaz
    -- Nagas there", to Tidemistress Ca'zass at the end (two Enchantresses
    -- with her); "head left ... That direction is crawling with Defias
    -- personnel", to Overseer Wrex's room and its cells.
    -- Sunken Temple (109): the Fetish of Hakkar and the Atal'ai Haze aren't
    -- marked on the map - 2026-11-29 (user: "both zapper fuel and fetishes
    -- of hakkar drop from mobs all over ST, no need to mark these 2 on the
    -- map, it confused, just note on the tracker"). See ObjectiveNotes.
    [2994] = {
        { match = "strashaz", floor = 1, x = 0.355, y = 0.58, w = 0.30, h = 0.66,
          text = "The Strashaz naga hold the corridor south from the entrance, down to Tidemistress Ca'zass" },
        { match = "blood red bandana", floor = 1, x = 0.60, y = 0.33, w = 0.38, h = 0.46,
          text = "From the Defias guards - the east wing, round Overseer Wrex and his cells" },
    },
}

-- 2026-11-29 (user: "my blizzard map shows all statues on the map and the
-- order"): numbered spots for a quest in the log, on a dungeon level
-- (Map/DungeonPins.lua questMarks). Secret of the Circle: the six Atal'ai
-- statues round the ring, in the order they're lit - the game's own map of
-- Sunken Temple (220) numbers them: 1 south, 2 north, 3 south-west, 4
-- south-east, 5 north-west, 6 north-east. Spots: Forever Dungeon Journal's
-- statue markers (DUNGEON_MAPS["Sunken Temple"].markers).
QuestData.DungeonQuestMarks = {
    [109] = {
        { quest = 3447, map = 220, title = "Statue",
          text = "Click the statues in this order, then the Idol of Hakkar in the middle answers",
          marks = {
            { 0.4985, 0.5908, "south" }, { 0.4985, 0.3094, "north" },
            { 0.4207, 0.5234, "south-west" }, { 0.5763, 0.5234, "south-east" },
            { 0.4207, 0.3887, "north-west" }, { 0.5763, 0.3887, "north-east" },
          } },
    },
}

local DIBBS = "2277|1424|32|50.6|57.1"      -- Loremaster Dibbs, Southshore

-- 2026-11-27: inside Alcaz Prison (instance 2994: "|2994|" puts a
-- giver inside it, as Krol'dok's Tunk). x, y: FDJ's Maximum Security
-- level, approximate (Map/DungeonPins.lua EXTRA_QUEST_PINS has the
-- sources). Commander Folkar behind Katerina the Cleaner, Mason Connery
-- in a cell of Zarla's room, the Perfumed Note past Blazeroar.
local FOLKAR = "260386|2994|32|37.5|78.5"
local CONNERY = "Mason Connery|2994|32|66.1|60.0"
local NOTE = "Perfumed Note|2994|32|74.5|71.4"

QuestData.ManualStart = {
    [96078] = "2519|1434|32|32.3|27.7",     -- Kin'weelay, Grom'gol
    [95787] = DIBBS,
    [95788] = DIBBS,
    [95799] = DIBBS,
    [95798] = DIBBS,
    -- 2026-11-20: Krol'dok Moulding (94973 Horde, 94980 Alliance) starts
    -- from the Krol'dok Moulding Tunk drops inside Krol'dok Stronghold
    -- (QuestieDB: the item; position, Forever Dungeon Journal 2.1.1: at
    -- his forge east of War Handler Ashka). Neither row had a pickup, so
    -- the map never offered them; now the stronghold's entrance pin lists
    -- them ("Picked up inside the dungeon") and Tunk's pin on the
    -- dungeon map says he drops it (Map/DungeonPins.lua).
    [94973] = "259256|3039|32|69.1|49.3",
    [94980] = "259256|3039|32|69.1|49.3",
    -- 2026-11-27: Alcaz Prison.
    [95454] = FOLKAR,       -- The Honor of the Kor'kron
    [95483] = FOLKAR,       -- Thrall Needs to Know
    [96369] = NOTE,         -- Bad News for Folkar
    [95263] = NOTE,         -- Somber News
    [96335] = CONNERY,      -- The Man in the Iron Chains
    [96337] = CONNERY,      -- More Valuable Than Gold
}

QuestData.ManualEnd = {
    -- 2026-11-27: Alcaz Prison.
    [95309] = FOLKAR,       -- No Orc Left Behind
    [95454] = NOTE,         -- The Honor of the Kor'kron
    [96369] = FOLKAR,       -- Bad News for Folkar
    [95262] = NOTE,         -- The Secret Prison
    [96335] = CONNERY,      -- The Man in the Iron Chains
    [95787] = DIBBS,
    [95788] = DIBBS,
    [95799] = "2916|1455|32|77.5|11.8",     -- Historian Karnik, Hall of Explorers
    [95798] = "252019|1416|32|13.2|69.6",   -- Abra Cadabra, Dalaran
    [97130] = "31439|1416|32|15.4|74.0",    -- Archmage Timear, Dalaran
    [95789] = "773|1434|32|26.9|77.2",      -- Krazek, Booty Bay
}

QuestData.ManualRequiredClasses = {
    -- Ground to Keep, Arathi Highlands: a rogue quest that can be shared
    -- with other classes (user, 2026-11-18). QuestieDB and Carbonite have
    -- no class requirement on it.
    [92867] = 8,        -- ROGUE
}

-- 2026-11-18 (user, the Magram / Gelkis centaur quests in Desolace).
-- Quest id -> "itemId:vendor:name,...", the same shape as QuestDBRules'
-- generated ProvidedItems, for quests QuestieDB lists no objectives for.
-- The clans' profession quests (items and counts: Wowhead Forever,
-- 2026-11-18); Gizmo for Warug (1371) is in the generated data.
QuestData.ManualProvidedItems = {
    [92754] = "13459:0:Greater Shadow Protection Potion",   -- A New Need for Shadow Protection (Magram, Mirda): alchemy, 3
    [92755] = "11135:0:Greater Mystic Essence",             -- Mysterious Mysticism (Gelkis, Halea): enchanting, 3
    [92814] = "10008:0:White Bandit Mask",                  -- I Need a Tailor (Gelkis, Molkar): tailoring
    [92817] = "5739:0:Barbaric Harness",                    -- Leather Technique (Gelkis, Talra): leatherworking
    [92818] = "3855:0:Massive Iron Axe",                    -- Big, No, MASSIVE Iron Axes (Magram, Grolkar): blacksmithing, 2
}

-- Quest id -> the faction that can take it (0 both, 1 Alliance, 2 Horde),
-- REPLACING the row's own side, for rows that have it wrong (checked in game).
QuestData.ManualSide = {
    -- Not My Circus, Riverglades (Jasper Geartoggle, goblin, 75.9, 52.7):
    -- Carbonite marks it Alliance; the game offers it to Horde too (user,
    -- 2026-11-19), and QuestieDB has no race limit on it.
    [95982] = 0,
    -- Biting the Hand (94961, then 94963), Riverglades (Fuzzle, Sunnyglade,
    -- 47.3, 51.3): Carbonite marks both Alliance; the game offers them to
    -- Horde too (user, 2026-11-19), and QuestieDB has no race limit.
    [94961] = 0,
    [94963] = 0,
}

-- Quest chains, in order, for the quest list / tracker's "(part 2/4)".
-- Checked before the generated ones (Tools/gen_quest_chains.py's
-- QuestDBChains.lua, from QuestieDB's links), so only for a chain those
-- get wrong. A step is a quest id, or a list of ids for quests at the
-- same point of the chain (alternatives, or ones that share a part number).
QuestData.ManualChains = {
    -- 2026-12-02: Abigail Sawyer's chain, see ManualRules.
    { steps = { 97000, 97001, 97006, 97007 } },
    -- 2026-11-19: Krol'dok Stronghold (Horde), Eye of Mugg (Alliance) and
    -- Curious Trinkets were here; Tools/gen_quest_chains.py now builds
    -- them (and every other chain) from QuestieDB's links, checked against
    -- Wowhead's series boxes - Quest/Data/QuestDBChains.lua. Add a chain
    -- here only where those are wrong; it wins.
}

-- 2026-11-20: quests whose ONE objective is two places in turn (do
-- something here, then there), so the map joins that objective's areas
-- with the dotted line and numbers them "1a", "1b" (Quest/QuestOverlay.lua
-- AddSteps). Otherwise one objective in several places - mobs that spawn
-- in a few spots, a drop found in several - gets no line (user: "we only
-- want to use the dotted line for quest where you have to do something at
-- one location then go to a second location and do something else").
--
-- 2026-11-25: "letters" - a quest whose separate objectives are one job
-- done in two places in turn. Each is lettered "a", "b", ... in objective
-- order and joined by the dotted line, all shown from the start (even an
-- objective that routing holds back with `first`). An objective done
-- inside a dungeon is shaded at the dungeon's entrance. The arrow still
-- takes them in order.
QuestData.StepQuests = {
    -- Rot and Regret (user: "this is the perfect example of a 'dotted
    -- line' quest a should be in maraudon and b should be marked on the
    -- tree by the quest giver, after doing both ? should come up on the
    -- quest giver"): a = the Vial of Earth Song Water in Maraudon, b = the
    -- burning tree next to Woodwyrd, where the vial is used.
    [93404] = "letters",
    -- Khan Hratha (user, 2026-11-25: "this is a great time to used the
    -- dotted line"): the War Horn Mouthpiece off the centaurs, then the
    -- peak where it's blown (ManualObjectivesByText).
    [96222] = true,
    -- The Pariah's Instructions (2026-11-27): the Nameless Prophet, then
    -- the Khans' spirits, one after another (ManualObjectivesByText).
    [7067] = true,
}

-- 2026-12-01: quests whose giver wants an item before you can take them -
-- the quest is taken and handed in on the spot, so it's never in the log
-- while you're out getting the item, and its objective places never show.
-- Quest id -> { item = id, name = item name, bring = who takes it,
-- where = words for the tooltip, spots = "mapId:x,y;x,y;..." }. The spots
-- are drawn as the item's pin while the quest is available and the item
-- isn't in the bags (QuestPins.lua); the giver's tooltip says what to bring.
-- The Super Egg-O-Matic (2741, then the repeatable 8893), Gadgetzan. User:
-- "it works like you just give the quest item a hippogryph egg to the
-- machine, flag where to pick up this item". The eggs are QuestieDB object
-- 141931, nine spawns on the hippogryph nests in south-east Feralas.
local EGG_SPOTS = "1444:58.62,75.53;58.27,76.71;55.91,76.03;57.01,78.22;57.31,77.35;58.48,76.11;56.65,75.89;57.98,76.3;53.66,74.37"
QuestData.PickupNeeds = {
    [2741] = { item = 8564, name = "Hippogryph Egg", bring = "the Egg-O-Matic in Gadgetzan",
               where = "Feralas, the hippogryph nests (about 57, 77)", spots = EGG_SPOTS },
    [8893] = { item = 8564, name = "Hippogryph Egg", bring = "the Egg-O-Matic in Gadgetzan",
               where = "Feralas, the hippogryph nests (about 57, 77)", spots = EGG_SPOTS },
}

-- Paths a wandering quest giver walks, in Quest/Data/QuestDBRules.lua's
-- Patrols shape: npc id -> "mapId:x,y;x,y;..." (several paths split by
-- "|"). Added to (and replacing) the generated ones; drawn as the quest
-- giver's patrol line (Settings > Quests, patrol paths). Only for NPCs
-- that really wander - an escort's walk is a route (ManualRoutes below).
QuestData.ManualPatrols = {
}

-- Hand-traced routes, drawn as a quest objective while the quest is in
-- the log (Quest/QuestOverlay.lua), in QuestDBRoutes.lua's shape: quest
-- id -> { kind, objective index, "mapId:x,y;x,y;..." [, approx = true] }.
--   "escort"  the way an escorted NPC walks; a patch marks where it ends
--   "patrol"  a walk with no one end: a target that wanders (kill / loot
--             it on the way), a caravan that loops
-- Several paths split by "|". These win over the generated ones.
-- ambush = "mapId:x,y;x,y": where mobs jump the escort, in order (shown as
-- numbered spots on the line). who = "Name": who walks it, for the line's
-- tooltip ("Jom-jom's path").
QuestData.ManualRoutes = {
    -- 2026-12-01 (user, A Little Help From My Friends: "there is no set
    -- escort path he follows you"). Quests where the NPC follows you have no
    -- walk to draw; the generated start -> destination line (approx) was
    -- made up. `false` drops it: the destination area stays the objective,
    -- and ObjectiveNotes say what to do on the way.
    [4491] = false,   -- A Little Help From My Friends: Ringo, Un'Goro -> Marshal's Refuge
    [938] = false,    -- Mist: Mist, Teldrassil -> Sentinel Arynia Cloudsbreak
    [2845] = false,   -- Wandering Shay: Shay Leafrunner, Feralas -> Rockbiter's camp
    [5321] = false,   -- The Sleeper Has Awakened: Kerlonian, Darkshore -> Maestra's Post
    -- Jom-jom's Escape (94556, Horde): Jom-jom stands still until taken,
    -- in the Rotflesh Mushroom cave at 73.3, 24.8 (user, 2026-11-20)
    -- (user, 2026-11-19: "he also doesnt wander the route we highlighted
    -- is his escort route"): he walks out east, round past 76, 30.4, west
    -- along the river and north to Clugfist in Bolder'ok. Wowhead
    -- Forever's pins for him from the user's screenshot, lined up on the
    -- user's copied 76.0, 30.4 (about +-1%).
    -- Its three ambushes (user, 2026-11-20): 76.0, 30.3; 73.0, 32.7;
    -- 68.8, 31.3 - each on the line. From the last ambush to Bolder'ok he
    -- keeps to the road, west of a straight line (the user's walk trail on
    -- two screenshots, 2026-11-20, lined up on the route's own corners).
    -- Down from the cave he swings south-east, then west on the road past
    -- ambushes 1 and 2 (the user's blue line, 2026-11-20, lined up on the
    -- three ambush spots).
    [94556] = { "escort", 1, "2548:73.36,24.74;74.6,26.1;74.9,27.6;75.4,27.3;76.1,26.5;76.7,26.8;77.1,28.6;77.2,29.8;77.5,30.7;76.8,30.5;75.8,30.7;75.3,31.1;74.7,31.8;74.0,32.4;73.5,32.6;72.3,32.4;68.7,31.3;68.3,30.1;67.9,28.9;67.7,27.8;67.3,26.9;66.7,26.3;66.1,25.6;66,24.7;66.1,23.2;66.2,22;66.5,20.8;66.6,19.6;65.5,17.6;64.25,15.72",
        ambush = "2548:76.0,30.3;73.0,32.7;68.8,31.3", who = "Jom-jom" },
    -- Biting the Hand, part 2 (94963): an escort (user, 2026-11-19) -
    -- Fuzzle leads you from his spot in Sunnyglade north, then west along
    -- the road to Fuzzle's Treasure (object 625582, where it's handed in).
    -- The user drew the way on a screenshot of our map; read with our own
    -- place names as the scale (Elbrim's Farm, Sunnyglade, Turner's
    -- Logging Camp, Bristle Hills all land within 0.05%).
    [94963] = { "escort", 1, "2548:47.4,50.5;47.6,49.8;47.8,49.1;47.4,48.6;46.9,48.1;46.2,47.8;45.4,47.9;44.9,47.9;44.4,47.6;43.8,47.2;43.2,46.7;42.5,46.3", who = "Fuzzle" },
    -- Drop the Hammer (94926, Alliance): Komuk (259056), whose Warmaul it
    -- wants, leads a group up and down Riverglades (the user met it,
    -- 2026-11-19). His 138 QuestieDB sightings, binned along the way he
    -- walks: west from 76.3, 30.4 south of the river, then south past
    -- Bolder'ok's lake to 65.6, 45 - and a spur from the north at 67.3, 28.
    [94926] = { "patrol", 1, "2548:76.3,30.4;75.4,32.4;73.5,33.1;71.5,32;69.6,32.6;67.5,32.8;65.7,33.5;65.6,34.6;66.2,36.5;65.4,38.4;65.3,39.8;65.6,41.4;66,43;65.6,45|2548:67.3,27.9;67,29.5;66.8,30.6;66.5,32.4;65.7,33.5", who = "Komuk" },
}

-- More places a quest is picked up, beside its row's Start: quest id ->
-- "giverId|mapId|32|x|y;..." (QuestDBExtras' StartAlts shape, added to it).
QuestData.ManualStartAlts = {
    -- Step One: Rock (95183, Horde): Wowhead Forever lists two givers,
    -- Gorgegut and Hamur (who also takes it in). We only had Gorgegut, and
    -- he had nothing for the user (2026-11-19) - Hamur, Bolder'ok.
    [95183] = "263440|2548|32|67.24|21.75",
    -- WANTED: Caliph Scorpidsting (2781) and WANTED: Andre Firebeard (2875):
    -- QuestieDB has two Wanted Posters for them, Gadgetzan's (the rows'
    -- Start) and Steamwheedle Port's (object 142122, 66.82, 22.29), which
    -- the map never showed (user, 2026-11-20).
    [2781] = "142122|1446|32|66.82|22.29",
    [2875] = "142122|1446|32|66.82|22.29",
    -- 2026-12-02 (QuestDataSuggestions2.md item 2): Demon Dogs, Blood Tinged
    -- Skies and Carrion Grubbage are also given by Lord Tirion Fordring
    -- (12126) in Western Plaguelands - QuestieDB lists him beside Tirion at
    -- his hut (1855), and the standalone collector (Horde) picked all three
    -- up from him at 53.96, 24.62. Turned in at the hut, as the rows have it.
    [5542] = "12126|1422|32|53.95|24.45",
    [5543] = "12126|1422|32|53.95|24.45",
    [5544] = "12126|1422|32|53.95|24.45",
}

-- 2026-12-01: NPC id -> "mapId|x|y": where a giver / turn-in NPC really
-- stands, moving every quest row that names them (Start and End) - for an
-- NPC the source (Carbonite's quest data) places wrongly on all their
-- quests. ManualStartOverride / ManualEndOverride still win for one quest.
QuestData.ManualNpcPositions = {
    -- Ketharas (256222), Mount Hyjal. User: "in moonglade i see an ! for 2
    -- quest from ketharas, however she is not in moonglade she is in hyjal
    -- at 73.2 81.8". Carbonite had her on Dendrite Starblaze's spot in
    -- Moonglade (56.22, 30.64) on all 20 of her quests; QuestieDB has her
    -- in Mount Hyjal at 73.34, 81.88, matching the user.
    [256222] = "2482|73.34|81.88",
    -- Felflick (263757), Mount Hyjal (QuestDataSuggestions2.md item 3).
    -- QuestieDB has 48.58, 73.54; the standalone collector met him at
    -- 49.33, 77.15 every one of 13 times, over 9 quests - about 80 yards
    -- south.
    [263757] = "2482|49.33|77.15",
}

-- Quest id -> "giverId|mapId|32|x|y", REPLACING the row's Start (where
-- ManualStart only fills a missing one) - for pickups the data places
-- wrongly (checked in game).
QuestData.ManualStartOverride = {
    -- 2026-12-02, River Ends (7790) / Rapid Escape (8152), Eastern
    -- Plaguelands (shown again since the blacklist reads IsForever right).
    -- QuestieDB gives the Fallen Skyborne and the Argent Wayfinder the same
    -- spot in Western Plaguelands (70.1, 44.1), which the import picked;
    -- their Eastern Plaguelands spawns match where the standalone collector
    -- met them (8.0, 55.4 and 4.06, 33.15).
    [7790] = "270191|1423|32|8.0|55.47",
    [8152] = "Argent Wayfinder|1423|32|4.04|32.99",
    -- Venom Bottles (2933, Horde): the bottles stand on a table at 31, 57
    -- in the Hinterlands; use one to start the quest (user, 2026-11-20).
    -- QuestieDB's object sits at 23.54, 58.80, classic's spot. The chain
    -- runs on to The Spider God in Zul'Farrak.
    [2933] = "142702|1425|32|31.0|57.0",
    -- 2026-12-01, Tooga, Tanaris. User: "marked at 29.4 60.4 I dont see any
    -- npc here", then "tooga just seems to wander around 30.4 70.8 and only
    -- offers toogas quest". QuestieDB's first of his four spots (29.48,
    -- 60.51) was the rows' Start.
    [1560] = "5955|1446|32|30.4|70.8",
    -- Oasis (97540), the Forever breadcrumb: picked up from Tooga on the
    -- escort, at the pond at 41, 54, and turned in there (Wowhead Forever
    -- comment, quoted by the user: "Take him to these coordinates first
    -- during Tooga's Quest if you want to complete the breadcrumb quest
    -- called Oasis. /way 41 54 ... You pick up the quest and turn it in
    -- there."). ManualRules: only while Tooga's Quest is in the log.
    -- Confirmed in game (user, same day): "you pick up oasis from tooga
    -- once you reach the pond he gives it to you and it turns in right there".
    [97540] = "5955|1446|32|41.0|54.0",
    -- 2026-12-02, Return to Witch Doctor Uzer'i (3122; QuestDataSuggestions.md
    -- item 1): from Neeru Fireblade in the Cleft of Shadow, Orgrimmar
    -- (QuestieDB npc 3216, 49.47, 50.59; recorded at 49.4, 50.4). Carbonite
    -- had her under another id at Azj'Tordin's spot in Feralas.
    [3122] = "3216|1454|32|49.47|50.59",
}

QuestData.ManualEndOverride = {
    [3121] = "3216|1454|32|49.47|50.59",     -- A Strange Request: to Neeru, see ManualStartOverride[3122]
    [7790] = "Argent Wayfinder|1423|32|4.04|32.99",     -- River Ends, see ManualStartOverride
    -- 2026-12-02, Argent Dawn Commission (5405, Horde; QuestDataSuggestions2.md
    -- item 1). The row's turn-in was the Alliance officer at Chillwind Camp.
    -- QuestieDB: Argent Officer Garush (10839) at the Bulwark, Tirisfal
    -- 83.19, 68.45; the standalone collector handed it in at 83.14, 68.54.
    [5405] = "10839|1420|32|83.19|68.45",
    -- Cuergo's Gold: the chest opens at the landmark too (QuestieDB's
    -- chest spot 53.09, 95.89; the row had another of its six, 54, 93).
    [2882] = "142194|1446|32|53.09|95.89",
    [97540] = "5955|1446|32|41.0|54.0",
}

-- Quest id -> a pickup rule in QuestDBRules' Rules format ("s=a,b;n=c";
-- see the key list there), REPLACING the generated one.
QuestData.ManualRules = {
    -- 2026-12-02, Abigail Sawyer's chain (Undercity War Quarter / Mount
    -- Hyjal). User, on Grain of Memory: "abigail sawyer now offers a quest
    -- on my map i cant pick up ... notarized claim". QuestieDB gives none of
    -- these a prerequisite, so all showed from level 54. The quest texts
    -- make the order: Grain of Memory (97000, search Hyjal's Alliance camps)
    -- -> Sawyer's Legacy (97001, from the Old Wardrobe where 97000 ends:
    -- "take the Sawyer Family Ledger to Abigail") -> Notarized Claim (97006,
    -- "take the ledger to Royal Overseer Bauhaus") -> Wood Remains (97007,
    -- "return the notarized ledger to Abigail").
    [97001] = "s=97000",
    [97006] = "s=97001",
    [97007] = "s=97006",
    -- Oasis (97540): only on Tooga's escort (ManualStartOverride).
    [97540] = "p=1560",
    -- 2026-12-01, Challenge of the Desert Wolf (the Odd Totem, Tanaris
    -- 43.0, 41.3). User, level 53 Undead priest: "!" on the map, "but i
    -- cannot pick it up". QuestieDB gives it no rule. Wowhead Forever lists
    -- it as step 2 of the "Odd Totems" series, after Odd Totems (95751,
    -- "Investigate the Odd Totems in Tanaris"). Neither QuestieDB nor
    -- Carbonite has 95751. Its text ("The spirits have shown me a vision
    -- ...", a ghostly wolf, totems) reads like a shaman's quest, but no
    -- source says so, so only the series order is encoded. Rules:Check asks
    -- the game whether 95751 is done, so it works without a row for it.
    [95753] = "s=95751",
    -- 2026-11-30, Hol'anyee's Big Book of Big Lizards (Hol'anyee Marshal,
    -- Un'Goro): a lead-in to Mount Hyjal. No source gives a level (QuestieDB,
    -- Wowhead Forever, GrumpyDragonAtlas all blank), so the map offered it
    -- to anyone. User: level 52 Undead priest, "the quest is not in her
    -- list". GrumpyDragonAtlas has Mount Hyjal's own new quests at 54
    -- whatever their quest level (Area Denial Skunks, Tree Free, Lifted by
    -- Legacy). If she still doesn't offer it at 54, raise this to 55.
    [92020] = "l=54",
    -- 2026-11-27, Alcaz Prison: neither has a rule, so the map would offer
    -- them to anyone. Thrall Needs to Know comes from Folkar after Bad News
    -- for Folkar; Somber News from the note after The Secret Prison (FDJ
    -- 2.1.7's chains).
    [95483] = "s=96369",
    [95263] = "s=95262",
    -- Smuggler's Paradise, Riverglades (Friz Frazzlespark): only offered
    -- after a lead-in - The Goblin Trader (93976, Horde) or A Few Furs for
    -- Friz (94928, Alliance), both of which name it as their next quest.
    -- QuestieDB lists no prerequisite, so the map showed it at once (user,
    -- 2026-11-19: "map shows ... but i cant pick it up").
    [95288] = "s=93976,94928;n=95293",
    -- Step One: Rock (95183, Horde, Bolder'ok): neither giver (Gorgegut,
    -- Hamur) offered it to a Horde player who hadn't done Bolder'ok's
    -- quests yet (user, 2026-11-19). Every other Horde quest there opens
    -- after Land of Giants (95420, Chogg's head to Clugfist), so this is
    -- locked the same way. A guess from that pattern - if it still isn't
    -- offered after Land of Giants, it needs Clugfist's two quests too
    -- (g=95424,95425, like Bloodmaster's Ring).
    [95183] = "s=95420;n=96026",
    -- Khan Shaka (1375, Warug, Desolace): QuestieDB (classic's rule) asks
    -- for Gizmo for Warug (1371) and Friendly with the Magram, so the map
    -- offered it - but the game didn't to a level-44 player at Friendly
    -- with Warug's earlier quests done (user, 2026-11-20). Wowhead Forever
    -- lists no prerequisite at all for it, and every quest Forever added
    -- after Warug's (Valley of Bones, Mountain of Bones, Outcast
    -- Necromancers) needs Honored. Inferred from that: Honored (9000).
    -- If Warug still doesn't offer it at Honored, it's the chain instead.
    [1375] = "s=1371;n=1381;m=93:9000",
    -- Going Home (93125, Rokren, Outcast Hideaway, Shen'dralas): a Gelkis
    -- quest ("Maintain your reputation with the Gelkis"), but QuestieDB
    -- has no prerequisite or reputation for it, so the map offered it to
    -- a Magram player Hated by the Gelkis (user, 2026-11-25: "i cant
    -- actually pick this quest up"). Every other quest in the Gelkis line
    -- starts behind Ongeku (1373), which needs Friendly with the Gelkis
    -- (92); the same standing here. If a Gelkis player at Friendly still
    -- isn't offered it, it needs Nerlokh's quests first too.
    [93125] = "m=92:3000",
    -- Jom-jom's Escape (94556): no lock. The user took it at Jom-jom, in
    -- the Rotflesh Mushroom cave (73.3, 24.8), before Land of Giants
    -- (2026-11-20) - the earlier s=95420 lock came from not finding him.
}

-- 2026-11-28: quests on Questie's blacklist that WoW Forever has - Dungeon
-- Questie's reviewed dungeon lists (data of 2026-11-13) show them live.
QuestData.BlacklistKeep = {
    [3366] = true,      -- The Glowing Shard (Wailing Caverns, from Mutanus)
    [7668] = true,      -- The Darkreaver Menace (Scholomance, Horde)
}

-- Whole rows, in the generated rows' shape, for quests no source has a
-- row for. Added only when the quest has no row.
QuestData.ManualRows = {
    -- QuestieDB has the giver (Mirda, 70.47, 70.39) but no turn-in, so the
    -- import skipped it; Wowhead Forever: turned in to Mirda (2026-11-18).
    [92754] = {
        Quest = "A New Need for Shadow Protection|3|35|30|0|0|0",
        Start = "253097|1443|32|70.47|70.39",
        End = "253097|1443|32|70.47|70.39",
    },
    -- 2026-11-28: dungeon quests only Dungeon Questie lists (its LocalData,
    -- data of 2026-11-13); levels from there. No giver position known yet -
    -- the quest collector fills that in once someone picks them up.
    [3366] = { Quest = "The Glowing Shard|3|25|15|0|0|0" },     -- dropped by Mutanus, Wailing Caverns
    [3911] = { Quest = "The Last Element|3|54|48|0|0|0" },      -- Blackrock Depths (Vivian Lagrave)
    [95056] = { Quest = "Krol'dok No More!|2|42|40|0|0|0" },    -- Krol'dok Stronghold, Horde
}

-- Quest id -> { { match = lower-case objective text, note = short tag,
-- tip = longer line, hold = true: don't route back to the giver while
-- it's unfinished }, ... } for objectives no data places.
-- 2026-11-29: quests turned in INSIDE a dungeon, at an object or NPC the
-- game marks nothing for - quest id -> where, in words (journal, tracker).
-- A quest whose log lists no objectives shows "complete" the moment it's
-- taken; these aren't done until they're handed in in there.
QuestData.TurnInNotes = {
    -- Sunken Temple (user, 2026-11-29: "into the depths and secret of the
    -- circle ... are showing done not quite"; a Wowhead comment they pasted).
    [3446] = "At the Altar of Hakkar, at the very bottom of the temple - from the entrance, the spiral stairs down on the right.",
    [3447] = "At the Idol of Hakkar on the Altar of Hakkar (bottom of the temple). It answers only after the six statues on the Hall of Serpents balcony ring above the altar are lit in order - which also summons Atal'alarion. Order (Wowhead): south, north, south-west, south-east, north-west, north-east.",
}

QuestData.ObjectiveNotes = {
    -- 2026-12-01: follow-you escorts (their made-up lines dropped in
    -- ManualRoutes) - no set path, so say so and what to do on the way.
    [4491] = { { match = "escort ringo", note = "he follows you - no set path",
                 tip = "Ringo follows you: lead him north to Spraggle Frock at Marshal's Refuge (43.6, 8.5). When he faints, use Spraggle's Canteen on him" } },
    [938] = { { match = "lead mist", note = "she follows you - no set path",
                tip = "Mist follows you: lead her to Sentinel Arynia Cloudsbreak (38.3, 34.4)" } },
    [2845] = { { match = "take shay", note = "she follows you - no set path",
                 tip = "Shay follows you but wanders off: ring Shay's Bell to call her back, and lead her to Rockbiter's camp (42.4, 22.0)" } },
    [5321] = { { match = "escort kerlonian", note = "he follows you - no set path",
                 tip = "Kerlonian follows you to Maestra's Post in Ashenvale (27.3, 35.6). When he falls asleep, use the Horn of Awakening on him" } },
    -- Cuergo's Gold (2882): user, "note to be ready for a 5+ mob ambush look
    -- up the exact number". warcraft.wiki.gg (Cuergo's Gold (quest)): "When
    -- you search the mast five level 45 Treasure Hunting Pirates appear",
    -- one wave; a commenter saw a mix of 44s and 45s. "The key to the chest
    -- drops from one of them."
    [2882] = { { match = "cuergo's key", note = "5 pirates ambush at the mast",
                 tip = "Use Cuergo's Treasure Map at the Inconspicuous Landmark (the mast, 53.1, 95.9). Five level 44-45 Treasure Hunting pirates spawn at once - be ready. One drops Cuergo's Key; then open the Pirate's Treasure! chest there" } },
    -- 2026-12-01, Tanaris (user): "for both quest lets not mark the entire
    -- zone as their spawn lets just notate this in the tracker and
    -- journal". Their places are emptied in ManualObjectives; `hold` keeps
    -- routing off the quest giver until they're done.
    -- Gahz'ridian (3161): "collected from little sand mounds all across the
    -- zone" - the Gahz'ridian Dirt (QuestieDB object 140971), found with
    -- the Gahz'ridian Detector the quest gives.
    -- `zone`: found all over the zone - no map pin from the game's marker,
    -- and auto-routing only when nothing else has a destination
    -- (Catalog:IsZoneWide; user: "dont route on auto unless the only quest
    -- are full zone").
    [3161] = { { match = "gahz'ridian ornament", hold = true, zone = true,
                 note = "sand mounds all over Tanaris",
                 tip = "Dig up the little sand mounds (Gahz'ridian Dirt) all over Tanaris - the Gahz'ridian Detector the quest gives you shows them" } },
    -- Tanaris Field Sampling (654): "killing 3 different mobs across the
    -- entire zone and processing the items they drop for a quest item (low
    -- drop rate from the processing step) lets track how many of the
    -- unprocessed samples we have in our bags". The Untested samples
    -- (QuestieDB items 9437 / 9439 / 9442) drop from Tanaris's basilisks,
    -- hyenas and scorpids; the Field Testing Kit turns some into the
    -- Acceptable ones. `bagItem`: the tag counts the untested ones.
    [654] = {
        { match = "acceptable basilisk sample", hold = true, zone = true, bagItem = 9437, bagLabel = "untested",
          note = "basilisks all over Tanaris",
          tip = "Kill basilisks anywhere in Tanaris for Untested Basilisk Samples, then test them with the Field Testing Kit - only some come out Acceptable" },
        { match = "acceptable hyena sample", hold = true, zone = true, bagItem = 9439, bagLabel = "untested",
          note = "hyenas all over Tanaris",
          tip = "Kill hyenas anywhere in Tanaris for Untested Hyena Samples, then test them with the Field Testing Kit - only some come out Acceptable" },
        { match = "acceptable scorpid sample", hold = true, zone = true, bagItem = 9442, bagLabel = "untested",
          note = "scorpids all over Tanaris",
          tip = "Kill scorpids anywhere in Tanaris for Untested Scorpid Samples, then test them with the Field Testing Kit - only some come out Acceptable" },
    },
    -- 2026-12-02 (QuestDataSuggestions.md items 3 to 5, with the user's
    -- notes). Places emptied in ManualObjectives, except the Ichor's.
    -- Crystals of Power: zone-wide, like the Tanaris quests.
    [4284] = {
        { match = "red power crystal", hold = true, zone = true, note = "crystals all over Un'Goro",
          tip = "Power crystals grow all over Un'Goro Crater - pick up the red ones as you pass" },
        { match = "yellow power crystal", hold = true, zone = true, note = "crystals all over Un'Goro",
          tip = "Power crystals grow all over Un'Goro Crater - pick up the yellow ones as you pass" },
        { match = "green power crystal", hold = true, zone = true, note = "crystals all over Un'Goro",
          tip = "Power crystals grow all over Un'Goro Crater - pick up the green ones as you pass" },
        { match = "blue power crystal", hold = true, zone = true, note = "crystals all over Un'Goro",
          tip = "Power crystals grow all over Un'Goro Crater - pick up the blue ones as you pass" },
    },
    -- Morrowgrain (user: "this is created using the pouch consuming 2 soil
    -- and 1 seed giving a casing you open and it some times contains the
    -- morrowgrain"). The tag counts the Un'Goro Soil in the bags.
    [3785] = { { match = "morrowgrain", hold = true, bagItem = 11018, bagLabel = "soil", note = "grow it with the Evergreen Pouch",
                 tip = "Use the Evergreen Pouch anywhere: it takes 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds and gives an Evergreen Herb Casing. Open it - it sometimes holds Morrowgrain" } },
    [3786] = { { match = "morrowgrain", hold = true, bagItem = 11018, bagLabel = "soil", note = "grow it with the Evergreen Pouch",
                 tip = "Use the Evergreen Pouch anywhere: it takes 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds and gives an Evergreen Herb Casing. Open it - it sometimes holds Morrowgrain" } },
    [3791] = { { match = "morrowgrain", hold = true, bagItem = 11018, bagLabel = "soil", note = "grow it with the Evergreen Pouch",
                 tip = "Use the Evergreen Pouch anywhere: it takes 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds and gives an Evergreen Herb Casing. Open it - it sometimes holds Morrowgrain" } },
    [3792] = { { match = "morrowgrain", hold = true, bagItem = 11018, bagLabel = "soil", note = "grow it with the Evergreen Pouch",
                 tip = "Use the Evergreen Pouch anywhere: it takes 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds and gives an Evergreen Herb Casing. Open it - it sometimes holds Morrowgrain" } },
    [3803] = { { match = "morrowgrain", hold = true, bagItem = 11018, bagLabel = "soil", note = "grow it with the Evergreen Pouch",
                 tip = "Use the Evergreen Pouch anywhere: it takes 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds and gives an Evergreen Herb Casing. Open it - it sometimes holds Morrowgrain" } },
    [3804] = { { match = "morrowgrain", hold = true, bagItem = 11018, bagLabel = "soil", note = "grow it with the Evergreen Pouch",
                 tip = "Use the Evergreen Pouch anywhere: it takes 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds and gives an Evergreen Herb Casing. Open it - it sometimes holds Morrowgrain" } },
    [3845] = {
        { match = "large compass", hold = true, note = "in A Small Pack", tip = "Open A Small Pack (the quest gives it) - all three items are inside" },
        { match = "curled map parchment", hold = true, note = "in A Small Pack", tip = "Open A Small Pack (the quest gives it) - all three items are inside" },
        { match = "lion-headed key", hold = true, note = "in A Small Pack", tip = "Open A Small Pack (the quest gives it) - all three items are inside" },
    },
    [4244] = { { match = "mithril casing", hold = true, note = "engineers make it, or the Auction House",
                 tip = "An engineering part: make it, or buy it at the Auction House" } },
    -- The Ichor of Undeath (8256): QuestieDB lists 53 undead that drop it,
    -- in the Plaguelands, Duskwood, Deadwind Pass, Stranglethorn, Azshara
    -- and Winterspring; the user bought it in Orgrimmar. The row's Azshara
    -- point (37.4, 49.6, near the giver) is kept.
    [8256] = { { match = "ichor of undeath", note = "undead drop it, or the Auction House",
                 tip = "Drops from undead (the Plaguelands, Duskwood, Deadwind Pass, Stranglethorn, Azshara, Winterspring), or buy it at the Auction House" } },
    -- Chemist Fuely's slime quests: see ManualObjectivesByText.
    [4293] = { { match = "corrupted felwood sample", note = "Felwood oozes, then test in Undercity",
                 tip = "Kill oozes in Felwood for Felwood Slime Samples (about 20). Then use them on the Testing Equipment next to Chemist Fuely in Undercity and open the boxes - about 1 in 3 holds a Corrupted Felwood Sample" } },
    [4294] = { { match = "pure un'goro sample", note = "Un'Goro oozes, then test in Undercity",
                 tip = "Kill oozes in Un'Goro Crater for Un'Goro Slime Samples (about 20). Then use them on the Testing Equipment next to Chemist Fuely in Undercity and open the boxes - about 1 in 3 holds a Pure Un'Goro Sample" } },
    -- 2026-11-29 (user: these "drop from mobs all over ST ... just note on
    -- the tracker"): the tracker's "(...)" after the objective.
    [1445] = {
        { match = "fetish of hakkar", note = "Atal'ai trolls all over the temple",
          tip = "Drops from the Atal'ai trolls everywhere in the Sunken Temple - no one spot" },
    },
    [4146] = {
        { match = "atal'ai haze", note = "worms, lurkers, oozes all over the temple",
          tip = "Drops from the temple's worms, lurkers and oozes everywhere in the Sunken Temple - no one spot" },
    },
    [4143] = {
        { match = "atal'ai haze", note = "worms, lurkers, oozes all over the temple",
          tip = "Drops from the temple's worms, lurkers and oozes everywhere in the Sunken Temple - no one spot" },
    },
    -- 2026-11-28, Sunken Temple chains (user's test notes).
    [4787] = {
        { match = "ancient egg", note = "cave atop Jintha'Alor, back room",
          tip = "The cave entrance is on top of Jintha'Alor (59.1, 78.6). The egg is in the room at the back (57.5, 86.6), past more elite trolls" },
    },
    [1424] = {
        { match = "artifact", note = "all round the Pool of Tears",
          tip = "Atal'ai Artifacts lie all over the lake bed and along its shores - not at one spot" },
    },
    -- Food for the Taking (93787): see ManualObjectives below.
    [93787] = {
        { match = "feed", note = "all over Meadowsbrook farm",
          tip = "Pick up the feed satchels lying around Meadowsbrook farm" },
    },
    -- King of the Wild Plains: Ombassa has to be called out.
    [95986] = {
        { match = "ombassa", note = "use the Tallstrider Call",
          tip = "Use the Tallstrider Call east of the lake south of Rog'mar to call Ombassa out" },
    },
    [96105] = {
        { match = "ombassa", note = "use the Tallstrider Call",
          tip = "Use the Tallstrider Call east of the lake south of Rog'mar to call Ombassa out" },
    },
    -- Paletusk Harvesting (95162): see ManualObjectives below.
    [95162] = {
        { match = "chunk", note = "grown paletusks round Na'zok",
          tip = "From the Mature Paletusks in the herd round Na'zok - not the little Juveniles. More Mature Paletusks graze west of Rog'mar and north of Powderfuse Port" },
    },
    -- It Takes Guts (95261): entrails drop from beasts all over
    -- Riverglades - too spread out to shade (user, 2026-11-19: "make note
    -- it drops from various beast across the zone"); QuestieDB lists 21
    -- Riverglades beasts. The mushrooms "grow in that cave by Windstead"
    -- (the quest text): the cave Jom-jom is held in, at 73.3, 24.8 (user,
    -- 2026-11-20); pinned in ManualObjectives below.
    [95261] = {
        { match = "beast entrails", note = "from various beasts around the area", hold = true,
          tip = "Comes from various beasts around the area - paletusks, crawlers, crocolisks, buzzards, tallstriders, coyotes, worgs, vipers" },
        { match = "rotflesh", note = "in the cave where Jom-jom is held",
          tip = "Rotflesh Mushrooms grow in the cave by Windstead, where Jom-jom is held (73.3, 24.8)" },
    },
    -- Fetch 'n' Fletch (95951): see ManualObjectives below.
    [95951] = {
        { match = "makeshift stickin", note = "woodpiles, Turner's Logging Camp",
          tip = "Pick up Wood Bundles from the Peasant Woodpiles on the ground in Turner's Logging Camp, then fletch them into spears" },
    },
    -- A Boar's Delight (94734): see ManualObjectives below. The berries
    -- are the only Sweetberry source QuestieDB has (user, 2026-11-23:
    -- "find and mark the berries").
    [94734] = {
        { match = "sweetberry", note = "Freshly Picked Berries, 79, 36-38",
          tip = "Pick them from the Freshly Picked Berries: five round 79, 36-38, east of the Bolder'ok camp, and one at 78.8, 31.0" },
    },
    -- Gaseous Gold (96063): see ManualObjectives below.
    [96063] = {
        { match = "marsh gas", note = "click the gas vents",
          tip = "Click the marsh gas vents on the ground, in the fields between Rog'mar and Powderfuse Port" },
    },
    -- A Conqueror's Crown (Magram): the Conqueror's Helm comes out of a
    -- "Conqueror's Helm" object (580100) in a crypt in the Badlands
    -- (user; Wowhead Forever: object in Badlands, no coordinates).
    -- 2026-11-20 (user: the point shows on the map, but in the Badlands
    -- the arrow sent them back to Desolace): map = 1418, the Badlands -
    -- routing takes the game's own marker for the quest there (the crypt).
    [92743] = {
        { match = "conqueror", note = "crypt, Badlands", hold = true, map = 1418,
          tip = "Loot it from the Conqueror's Helm in a crypt in the Badlands" },
    },
    -- The Monster Surfaces (95267): see ManualObjectives below.
    [95267] = {
        { match = "sea monster", note = "bait the wreckage, 74.6, 72.2",
          tip = "Use the Big Ball o' Bait on the fresh wreckage floating in the water at 74.6, 72.2 - it calls up the Monstrous Threshadon" },
    },
    -- The Big Payback (95326): see ManualObjectives below.
    [95326] = {
        { match = "ruzzgot", note = "Venture Co. Agent, house at 42.4, 20.4",
          tip = "The Venture Co. Agent is only in the house at 42.4, 20.4" },
    },
    -- Corrupting Tears (92847), Orgrul, Shen'dralas (user, 2026-11-24:
    -- "the bark is showing as a single location, its looted from trees
    -- all over the area"). Petrified Bark comes from object 582187, the
    -- "accursed trees" back in the valley (quest text); no source has a
    -- spawn for it. User, same day: "trees are around the plyon at 46 36
    -- not sure where else" - shaded there in ManualObjectivesByText below.
    -- Imbued Tears: Wowhead Forever "purchased in Desolace", and the quest
    -- text says to ask Warug for his crystals - placed in
    -- ManualObjectivesByText below.
    [92847] = {
        { match = "petrified bark", note = "Petrified Trees, 40-50, 25-47",
          tip = "Loot it from the Petrified Trees around the pylon at 46, 36 - out to about 40, 29, 48, 25 and 50, 47" },
        { match = "imbued tears", note = "buy from Warug, Magram Village",
          tip = "Bought from Warug at Magram Village, Desolace 75.0, 68.2 - needs Honored with the Magram" },
    },
    -- Powering the Pylons (96018), Mordent Evenshade (user, 2026-11-24:
    -- "i need a mana sieve i dont have and i need coalesced mana crystals
    -- i dont know where to get either"). Wowhead Forever: "Acquire the
    -- Mana Sieve from within the temple in Shen'dralas and use it to
    -- collect Ancient Mana Crystals ... Borrow the sieve and collect any
    -- floating mana orbs you find". The sieve is object 584729
    -- (QuestieDB, no spawn); the temple is Strange Pylons' "Temple pylon
    -- found" spot, 47.5, 76.7. The crystals (user, same day, in game):
    -- "you click on the blue mana orbs floating around the unstable mana
    -- rifts and it loots to your bag" - seen at the temple site at 42.5,
    -- 59.4 near the quest giver and by the pylon where the bark trees
    -- are. Placed over the rifts in ManualObjectivesByText below.
    [96018] = {
        { match = "mana sieve", note = "top floor of the temple, 47.5, 76.7",
          tip = "Pick up the Mana Sieve on the top floor of the big temple in Shen'dralas, by Magister Kirandis (47.5, 76.7)" },
        { match = "coalesced mana", note = "blue orbs round the Unstable Mana Rifts",
          tip = "Click the blue mana orbs floating around the Unstable Mana Rifts - e.g. the temple site at 42.5, 59.4 and by the pylon at 46, 36" },
        { match = "western pylon", note = "Shen'dralar Pylon, 43.7, 34.4",
          tip = "Use the Pile of Pylon Parts on the western Shen'dralar Pylon at 43.7, 34.4 - it takes 4 mana" },
        { match = "eastern pylon", note = "Shen'dralar Pylon, 73.3, 23.1",
          tip = "Use the Pile of Pylon Parts on the eastern Shen'dralar Pylon at 73.3, 23.1 - it takes 4 mana" },
    },
    -- Tempered Expectations (96060), Vindael: "Use the Phantasmal Blade to
    -- execute 8 wildlife in Shen'dralas". No row had an objective, so
    -- only the game's marker showed (user, 2026-11-25: "slay wildlife
    -- across the zone, its marked as a single spot"). Wowhead Forever's
    -- objective list: Blind Screecher, Prowler, Bear. See ManualObjectives.
    [96060] = {
        { match = "shen", note = "Blind Screechers, Prowlers and Bears",
          tip = "Kill Blind Screechers, Prowlers or Bears with the Phantasmal Blade - they roam the middle and south of the valley" },
    },
    -- Khan Hratha (96222): see ManualObjectivesByText - the mouthpiece
    -- comes first.
    [96222] = {
        { match = "maraudine key", note = "War Horn Mouthpiece first, then call out the Khan",
          tip = "Get a War Horn Mouthpiece from the Maraudine centaurs in the Valley of Spears, then use it atop the highest peak (29.6, 52.0) to challenge Khan Hratha - he drops the key fragment" },
    },
    -- Mana Mania (99258), Historian Biraxas: "Throw the Depleted Crystal
    -- Heart into an Unstable Mana Rift" (QuestieDB). The rifts (NPC 264149)
    -- can't be attacked and drift all over the valley; the objective is
    -- the Nascent Pylon Protector (276401) the heart makes. User,
    -- 2026-11-25: "i also cant kill them so i dont really understand what
    -- to do". Placed over the rifts in ManualObjectives below.
    [99258] = {
        { match = "nascent pylon", note = "throw the heart into an Unstable Mana Rift",
          tip = "Use the Depleted Crystal Heart on any Unstable Mana Rift (the rifts can't be attacked), then deal with the Nascent Pylon Protector that comes out. If no rift works, the Protectors are also known round the western pylon, 44, 35" },
    },
    -- Spectral Iron Ore (93546), Vindael, Shen'dralas (user, 2026-11-25:
    -- "the map shows a single spot the quest text suggest that they are
    -- harvested from around the zone"). Quest text: "Search for Spectral
    -- Iron Deposits around Shen'dralas". QuestieDB: the ore comes from
    -- objects 613761 and 613764, neither with a spawn, so the only spot
    -- was the game's own marker. The quest hands over Vindael's Spectral
    -- Pickaxe (259229). No area until deposits are recorded in game.
    [93546] = {
        { match = "spectral iron ore", note = "Spectral Iron Deposits, foot of the mountains", hold = true,
          tip = "Mine the Spectral Iron Deposits with Vindael's Spectral Pickaxe. They sit round the edge of the valley, at the foot of the mountains (found all down the west side, 28-34 from 48 to 86)" },
    },

    -- 2026-11-20: dungeon objectives found all over the dungeon (or
    -- outside the instance) - a note in the tracker and the quest list
    -- (user: "if its something that happens all over the dungeon make note
    -- of it in the quest list and quest tracker"). Drop lists: QuestieDB.
    -- Uldaman. Outside the instance, in the Badlands caves before the
    -- portal (QuestieDB places these objects on the Badlands map; the
    -- outdoor map shows their spots):
    [704]  = { { match = "carved stone urn", note = "outside the instance, Uldaman's caves",
                 tip = "The urns stand in the caves outside the instance portal, in the Badlands" } },
    [17]   = { { match = "magenta fungus", note = "outside the instance, Uldaman's caves",
                 tip = "Magenta Cap Clusters grow in the caves outside the instance portal" } },
    [2202] = { { match = "magenta fungus", note = "outside the instance, Uldaman's caves",
                 tip = "Magenta Cap Clusters grow in the caves outside the instance portal" } },
    [709]  = { { match = "tablet of ryun", note = "outside the instance, Uldaman's caves",
                 tip = "In an Ancient Chest in the caves outside the instance portal" } },
    [1360] = { { match = "krom stoutarm", note = "outside the instance, North Common Hall",
                 tip = "Krom Stoutarm's Chest, North Common Hall, outside the instance portal" } },
    [2342] = { { match = "garrett family", note = "outside the instance, South Common Hall",
                 tip = "The Garrett Family Chest, South Common Hall, outside the instance portal" } },
    [2418] = {
        { match = "dentrium power stone", note = "Shadowforge dwarves, all over Uldaman",
          tip = "Drops from the Shadowforge dwarves, inside and outside the instance" },
        { match = "an'alleum power stone", note = "Shadowforge dwarves, all over Uldaman",
          tip = "Drops from the Shadowforge dwarves, inside and outside the instance" },
    },
    [2283] = { { match = "shattered necklace", note = "Shadowforge and Stonevault mobs, all over",
                 tip = "Drops from the Shadowforge dwarves and Stonevault troggs all over Uldaman" } },
    -- Zul'Farrak.
    [3042] = { { match = "troll temper", note = "trolls all over Zul'Farrak",
                 tip = "Drops from nearly every Sandfury troll in Zul'Farrak" } },
    [2865] = { { match = "uncracked scarab", note = "Scarabs in Zul'Farrak",
                 tip = "Drops from the Scarabs in Zul'Farrak" } },
    -- Maraudon.
    [7028] = { { match = "theradric crystal", note = "most mobs in Maraudon",
                 tip = "Drops from nearly every mob in Maraudon" } },
    -- 2026-11-27, Maraudon's outer caves (user, who did them all there:
    -- "we kill elementals outside for shards, we fill the vial for
    -- vyletounge corrption and we kill the guy to get the necklace the
    -- nameless profit and we kill ... kahns for gems" / "3 kahns outside
    -- for sure"). Places: ManualObjectivesByText.
    [7068] = { { match = "shadowshard fragment", note = "Shadowshard elementals, purple-side outer cave",
                 tip = "Drops from the Shadowshard Smashers and Rumblers in the outer caves, on the purple side (25-30, 52-60) - not inside the dungeon" } },
    [7070] = { { match = "shadowshard fragment", note = "Shadowshard elementals, purple-side outer cave",
                 tip = "Drops from the Shadowshard Smashers and Rumblers in the outer caves, on the purple side (25-30, 52-60) - not inside the dungeon" } },
    [7029] = {
        { match = "filled cerulean vial", note = "orange crystal pool, outer caves (32.8, 65.8)",
          tip = "Use the Coated Cerulean Vial at the orange crystal pool in the outer caves, 32.8, 65.8 - outside the dungeon" },
        { match = "vylestem vines", note = "Foulspore Cavern (orange wing)",
          tip = "Inside the orange wing: stand within 10 yards of a Vylestem Vine and use the Filled Cerulean Vial, then kill the Noxxious Scion that comes out (immune to nature)" },
    },
    -- The Pariah's Instructions (7067): the Khans' order from FDJ and
    -- warcraft.wiki.gg, "Middle area = 1st, Purple area = 2nd, Orange area =
    -- 3rd, Purple instance = 4th, Orange instance = 5th" - Kolk, Gelk and
    -- Magra in the outer caves (QuestieDB; the user killed those three
    -- there), Maraudos and Veng inside.
    [7067] = { { match = "amulet of union", note = "Nameless Prophet, then the 5 Khans' spirits",
                 tip = "Kill the Nameless Prophet in the outer caves for the Amulet of Spirits. Then use the amulet by each Khan to make his spirit show itself, and kill it for its gem: Kolk (middle) and Gelk (purple side) in the outer caves, Magra in the crystal alcove in the north-east of the orange side (35.6, 60.3), Maraudos roaming The Wicked Grotto inside, Veng in The Noxious Hollow inside. Combine the gems with the amulet" } },
    -- Rot and Regret (93404): see ManualObjectivesByText and
    -- DungeonObjectiveRooms.
    [93404] = { { match = "vial of earth song", note = "inside Maraudon, Rotgrip's pool",
                  tip = "Click the round water geyser in the east of Rotgrip's pool, under the stone bridge, below Princess Theradras" },
                { match = "woodwyrd", note = "use the vial on the burning tree",
                  tip = "Use the Vial of Earth Song Water on the burning tree next to Woodwyrd (Forlorn Gardens, 69.5, 71.7) - not on Woodwyrd himself" } },
    [96776] = { { match = "an'she", note = "inside Maraudon, past Earth Song Falls",
                  tip = "Past Earth Song Falls, in the chamber of brilliant white crystals guarded by giants - the crystal at the highest part of it (quest text, FDJ)" } },
    -- Krol'dok Stronghold.
    [94975] = { { match = "cultist ear", note = "Twilight's Hammer, all over Krol'dok",
                  tip = "Drops from every Twilight's Hammer cultist in Krol'dok Stronghold" } },
    [94983] = { { match = "twilight bangle", note = "Twilight's Hammer, all over Krol'dok",
                  tip = "Drops from every Twilight's Hammer cultist in Krol'dok Stronghold" } },
    [96771] = { { match = "zalfan", note = "up the ramp toward Nar'gurk",
                  tip = "Zalfan Moonshadow paths up the ramp toward Nar'gurk (Forever Dungeon Journal) - his pin is on the dungeon map" } },
}

-- Quest id -> the items to use, in the order the quest uses them; the
-- tracker's item button shows the first one in the bags, so it moves on
-- by itself as the bags change (Quest/QuestItems.lua). An entry is an
-- item id, or { item = id, open = true when it's opened rather than
-- used (no "Use:" line), tip = a line for the button's tooltip,
-- near = "mapId|x|y" where it's used }. Entries with `near` go by distance
-- instead of order: of those in the bags, the one used closest to the
-- player wins (when the player can be placed on the same continent).
QuestData.ManualQuestItems = {
    -- 2026-12-01: the follow-you escorts' wake-up / call-back items.
    [4491] = { { item = 11804, tip = "Use it on Ringo when he faints" } },
    [2845] = { { item = 9189, tip = "Ring it to call Shay back when she wanders off" } },
    [5321] = { { item = 13536, tip = "Use it on Kerlonian when he falls asleep" } },
    -- Chemist Fuely's slime quests (ManualObjectivesByText): the Testing
    -- Equipment hands back a box per sample; the good sample is inside.
    [4293] = { { item = 15103, open = true, tip = "Open it - about 1 in 3 holds a Corrupted Felwood Sample" } },
    [4294] = { { item = 15102, open = true, tip = "Open it - about 1 in 3 holds a Pure Un'Goro Sample" } },
    -- Badlands Reagent Run II (2203 Horde, 2501 Alliance), user
    -- 2026-11-22: open the Thaumaturgy Vessel Lockbox (7870) for three
    -- Empty Thaumaturgy Vessels (7866), then use a vessel on a Scorched
    -- Guardian - each fills one Vessel of Dragon's Blood (QuestieDB:
    -- 7867 comes from NPC 2726). The vessels come first: once they're
    -- in the bags the lockbox is gone.
    [2203] = {
        { item = 7866, tip = "Use it on a Scorched Guardian (the dragons) to fill a Vessel of Dragon's Blood" },
        { item = 7870, open = true, tip = "Open it for 3 Empty Thaumaturgy Vessels" },
    },
    [2501] = {
        { item = 7866, tip = "Use it on a Scorched Guardian (the dragons) to fill a Vessel of Dragon's Blood" },
        { item = 7870, open = true, tip = "Open it for 3 Empty Thaumaturgy Vessels" },
    },
    -- Seeping Corruption (3568, Chemist Cuely, Undercity), user 2026-12-02:
    -- "the tracker does not show the item to use, there are 4 vials each
    -- one needs to be used at a certain spot". The Box of Empty Vials
    -- (10695) opens into Empty Vial Labeled #1-#4 (10687-10690); each is
    -- filled at its own tide pool off the Ruins of Eldarath. QuestieDB had
    -- only the box and the FILLED vials (which can't be used), so once the
    -- box was opened there was no button. `near` (mapId|x|y: QuestieDB's
    -- First..Fourth Tide Pool objects, 152598 / 152604 / 152605 / 152606):
    -- the button holds the vial whose pool is closest, and changes as you
    -- move along the coast (Items:CheckNear).
    -- 2026-12-02 (QuestDataSuggestions.md items 4 and 5): Morrowgrain grows
    -- in the Evergreen Herb Casing (11024) that the Evergreen Pouch (11020)
    -- makes; It's a Secret to Everybody's items are in A Small Pack (11107).
    [3785] = { { item = 11024, open = true, tip = "Open it - it sometimes holds Morrowgrain" },
               { item = 11020, tip = "Use it: 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds make an Evergreen Herb Casing" } },
    [3786] = { { item = 11024, open = true, tip = "Open it - it sometimes holds Morrowgrain" },
               { item = 11020, tip = "Use it: 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds make an Evergreen Herb Casing" } },
    [3791] = { { item = 11024, open = true, tip = "Open it - it sometimes holds Morrowgrain" },
               { item = 11020, tip = "Use it: 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds make an Evergreen Herb Casing" } },
    [3792] = { { item = 11024, open = true, tip = "Open it - it sometimes holds Morrowgrain" },
               { item = 11020, tip = "Use it: 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds make an Evergreen Herb Casing" } },
    [3803] = { { item = 11024, open = true, tip = "Open it - it sometimes holds Morrowgrain" },
               { item = 11020, tip = "Use it: 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds make an Evergreen Herb Casing" } },
    [3804] = { { item = 11024, open = true, tip = "Open it - it sometimes holds Morrowgrain" },
               { item = 11020, tip = "Use it: 2 Un'Goro Soil and 1 Packet of Tharlendris Seeds make an Evergreen Herb Casing" } },
    [3845] = { { item = 11107, open = true, tip = "Open it - the Large Compass, Curled Map Parchment and Lion-headed Key are inside" } },
    [3568] = {
        { item = 10687, near = "1447|47.98|61.03", tip = "Fill it at the First Tide Pool (48.0, 61.0)" },
        { item = 10688, near = "1447|47.84|51.39", tip = "Fill it at the Second Tide Pool (47.8, 51.4)" },
        { item = 10689, near = "1447|48.65|48.50", tip = "Fill it at the Third Tide Pool (48.7, 48.5)" },
        { item = 10690, near = "1447|47.39|46.20", tip = "Fill it at the Fourth Tide Pool (47.4, 46.2)" },
        { item = 10695, open = true, tip = "Open it for the four labeled vials" },
    },
}

-- Quest id -> { { match = lower-case start of the objective's text in the
-- log, after = { objective texts that must be finished first }, first =
-- true: the quest's other objectives stay off the map until this one is
-- done, only = true: replaces the database's line for that objective
-- instead of adding to it, location, ... }, ... }. Like ManualObjectives, but matched by text instead of
-- index - for quests whose objective order no source gives. Only used
-- while the quest is in the log (Catalog:GetObjectiveGeo).
QuestData.ManualObjectivesByText = {
    -- 2026-11-29 (user: "a sample of slime is done in felwood, the map is
    -- routing me to under city to the quest giver" / "a batch of ooze ...
    -- not showing on the map in un goro"). Chemist Fuely's slime quests,
    -- A Sample of Slime... (4293) and ... and a Batch of Ooze (4294). The
    -- log's objective is the TESTED sample, which QuestieDB says comes from
    -- the Testing Equipment beside Fuely, so the row put it in Undercity,
    -- on top of the giver. The raw samples drop from the oozes (QuestieDB
    -- items 12230 / 12235: Cursed and Tainted Ooze and The Ongar in
    -- Felwood; Muculent, Primal and Glutinous Ooze in Un'Goro; Forever's
    -- Vile Moonwell Ooze 260975 has no spawns). Each test uses one raw
    -- sample and gives a Tested Sample box, about 30% holding the good one
    -- (warcraft.wiki.gg: "get at least 20"). The oozes (their spawns as
    -- 1% cells with one cell of margin) until 4 raw samples per good one
    -- still needed are in the bags, then the Testing Equipment (QuestieDB
    -- objects 174848 / 175265). NOT a StepQuests quest (user, same day:
    -- "we dont need dotted lines connecting random segregated spawn
    -- locations, we just want the tracker to send us back and forth"):
    -- the map shows only the step routing is on. The count
    -- latches (QuestCatalog haveEnough): testing them doesn't send the
    -- player back until the last raw sample is used.
    [4293] = {
        { match = "corrupted felwood sample", only = true, withoutItem = 12230, itemPerNeeded = 4,
          label = "Felwood Slime Samples - from the oozes in Felwood",
          drops = { name = "Felwood Slime Sample", item = 12230, npcs = { 7086, 7092, 14345, 260975 } },
            "Felwood Slime Sample|1448|35|39|44|40.08|6.68",
            "Felwood Slime Sample|1448|35|39|45|60.12|13.36",
            "Felwood Slime Sample|1448|35|33|47|30.06|20.04",
            "Felwood Slime Sample|1448|35|38|47|70.14|6.68",
            "Felwood Slime Sample|1448|35|37|48|80.16|13.36",
            "Felwood Slime Sample|1448|35|37|50|70.14|6.68",
            "Felwood Slime Sample|1448|35|40|51|40.08|6.68",
            "Felwood Slime Sample|1448|35|41|52|30.06|6.68",
            "Felwood Slime Sample|1448|35|38|53|40.08|33.40",
            "Felwood Slime Sample|1448|35|39|58|30.06|20.04",
            "Felwood Slime Sample|1448|35|39|64|30.06|6.68",
            "Felwood Slime Sample|1448|35|39|65|40.08|6.68",
            "Felwood Slime Sample|1448|35|39|66|50.10|20.04",
            "Felwood Slime Sample|1448|35|39|69|40.08|6.68",
            "Felwood Slime Sample|1448|35|37|70|60.12|13.36",
            "Felwood Slime Sample|1448|35|37|72|50.10|13.36",
        },
        { match = "corrupted felwood sample", only = true, withItem = 12230, itemPerNeeded = 4,
          label = "Testing Equipment - test the samples, open the boxes",
          "Testing Equipment|1458|32|47.85|73.48" },
    },
    [4294] = {
        { match = "pure un'goro sample", only = true, withoutItem = 12235, itemPerNeeded = 4,
          label = "Un'Goro Slime Samples - from the oozes in Un'Goro Crater",
          drops = { name = "Un'Goro Slime Sample", item = 12235, npcs = { 6556, 6557, 6559 } },
            "Un'Goro Slime Sample|1449|35|37|16|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|50|16|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|37|20|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|45|22|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|65|22|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|60|24|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|69|24|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|46|25|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|33|27|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|50|29|30.06|40.08",
            "Un'Goro Slime Sample|1449|35|36|30|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|68|30|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|30|31|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|36|32|40.08|6.68",
            "Un'Goro Slime Sample|1449|35|30|33|50.10|6.68",
            "Un'Goro Slime Sample|1449|35|37|33|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|27|34|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|32|34|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|36|34|40.08|6.68",
            "Un'Goro Slime Sample|1449|35|73|34|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|32|35|70.14|6.68",
            "Un'Goro Slime Sample|1449|35|66|35|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|33|36|60.12|6.68",
            "Un'Goro Slime Sample|1449|35|59|36|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|63|36|60.12|13.36",
            "Un'Goro Slime Sample|1449|35|33|37|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|37|37|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|56|37|60.12|13.36",
            "Un'Goro Slime Sample|1449|35|37|38|50.10|6.68",
            "Un'Goro Slime Sample|1449|35|63|38|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|71|38|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|31|39|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|35|39|70.14|6.68",
            "Un'Goro Slime Sample|1449|35|56|39|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|30|40|40.08|13.36",
            "Un'Goro Slime Sample|1449|35|35|40|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|39|40|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|35|41|50.10|6.68",
            "Un'Goro Slime Sample|1449|35|30|42|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|37|42|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|23|43|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|23|44|40.08|13.36",
            "Un'Goro Slime Sample|1449|35|57|44|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|31|45|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|38|45|50.10|20.04",
            "Un'Goro Slime Sample|1449|35|24|46|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|57|46|50.10|6.68",
            "Un'Goro Slime Sample|1449|35|59|47|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|36|48|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|41|49|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|56|50|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|41|53|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|73|53|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|37|55|30.06|40.08",
            "Un'Goro Slime Sample|1449|35|58|55|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|27|59|60.12|13.36",
            "Un'Goro Slime Sample|1449|35|60|59|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|44|60|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|27|61|80.16|6.68",
            "Un'Goro Slime Sample|1449|35|39|61|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|53|61|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|32|62|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|48|62|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|32|63|60.12|6.68",
            "Un'Goro Slime Sample|1449|35|39|63|40.08|6.68",
            "Un'Goro Slime Sample|1449|35|57|63|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|35|64|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|40|64|50.10|6.68",
            "Un'Goro Slime Sample|1449|35|48|64|50.10|6.68",
            "Un'Goro Slime Sample|1449|35|28|65|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|34|65|40.08|13.36",
            "Un'Goro Slime Sample|1449|35|40|65|60.12|6.68",
            "Un'Goro Slime Sample|1449|35|50|65|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|56|65|40.08|6.68",
            "Un'Goro Slime Sample|1449|35|27|66|40.08|13.36",
            "Un'Goro Slime Sample|1449|35|42|66|40.08|6.68",
            "Un'Goro Slime Sample|1449|35|55|66|40.08|13.36",
            "Un'Goro Slime Sample|1449|35|34|67|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|43|67|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|71|67|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|27|68|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|55|68|50.10|6.68",
            "Un'Goro Slime Sample|1449|35|43|69|70.14|6.68",
            "Un'Goro Slime Sample|1449|35|57|69|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|45|70|50.10|13.36",
            "Un'Goro Slime Sample|1449|35|34|71|30.06|6.68",
            "Un'Goro Slime Sample|1449|35|34|72|60.12|13.36",
            "Un'Goro Slime Sample|1449|35|54|72|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|29|73|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|33|74|70.14|6.68",
            "Un'Goro Slime Sample|1449|35|33|75|30.06|13.36",
            "Un'Goro Slime Sample|1449|35|36|77|30.06|40.08",
            "Un'Goro Slime Sample|1449|35|30|78|30.06|20.04",
            "Un'Goro Slime Sample|1449|35|56|81|30.06|20.04",
        },
        { match = "pure un'goro sample", only = true, withItem = 12235, itemPerNeeded = 4,
          label = "Testing Equipment - test the samples, open the boxes",
          "Testing Equipment|1458|32|47.74|73.57" },
    },
    -- Rot and Regret (93404), Woodwyrd, Forlorn Gardens: QuestieDB's
    -- objectives are Woodwyrd himself (put out his flame) and the Vial of
    -- Earth Song Water. Only Woodwyrd had a position, so routing sent the
    -- player to him - the quest giver - for the vial (user, 2026-11-24:
    -- "you actually get it in mara"). The vial is inside Maraudon (280),
    -- and Woodwyrd stays off the map until it's in the bags.
    -- 2026-11-24, in game (screenshot: Rot and Regret 2.2k yd while the
    -- other Maraudon quests showed the entrance at 752): the log lists the
    -- vial FIRST, and the row's objective 1 is Woodwyrd's point, so the
    -- vial was merged with Woodwyrd. `only` drops that line; Woodwyrd is
    -- placed by his own objective's text (69.5, 71.7: the user's recorded
    -- turn-in of Word of the Woods; FDJ's "about 53, 76" is wrong).
    [93404] = {
        { match = "vial of earth song", first = true, only = true, "Vial of Earth Song Water|280|32|0|0" },
        -- 2026-11-25: the burning tree next to him (FDJ: 69.5, 71.7) -
        -- the vial is used on it, not on Woodwyrd (QuestieDB credits him).
        { match = "woodwyrd", only = true, "Burning tree by Woodwyrd|2652|32|69.5|71.7" },
    },
    -- Corrupting Tears (92847): Imbued Tears are bought from Warug,
    -- Magram Village (see ObjectiveNotes).
    -- Petrified Bark: the accursed trees (Petrified Tree, object 582187)
    -- round the pylon at 46, 36 (user, 2026-11-24: "like to 40 29 on one
    -- side 50 47 on the other 48 25 the other way"; two recorded loots at
    -- 45, 38 and 48, 39 fall inside). 1% cells filling the triangle those
    -- three points make, plus 1% round it.
    [92847] = {
        { match = "imbued tears", "Warug|1443|32|74.97|68.16" },
        { match = "petrified bark",
            "Petrified Bark|2652|35|47|24|20.04|6.68",
            "Petrified Bark|2652|35|45|25|40.08|6.68",
            "Petrified Bark|2652|35|43|26|60.12|6.68",
            "Petrified Bark|2652|35|41|27|80.16|6.68",
            "Petrified Bark|2652|35|39|28|100.20|6.68",
            "Petrified Bark|2652|35|39|29|100.20|6.68",
            "Petrified Bark|2652|35|40|30|100.20|6.68",
            "Petrified Bark|2652|35|40|31|100.20|6.68",
            "Petrified Bark|2652|35|41|32|90.18|6.68",
            "Petrified Bark|2652|35|41|33|90.18|6.68",
            "Petrified Bark|2652|35|42|34|80.16|6.68",
            "Petrified Bark|2652|35|42|35|80.16|6.68",
            "Petrified Bark|2652|35|43|36|70.14|6.68",
            "Petrified Bark|2652|35|44|37|60.12|6.68",
            "Petrified Bark|2652|35|44|38|60.12|6.68",
            "Petrified Bark|2652|35|45|39|50.10|6.68",
            "Petrified Bark|2652|35|45|40|50.10|6.68",
            "Petrified Bark|2652|35|46|41|50.10|6.68",
            "Petrified Bark|2652|35|46|42|50.10|6.68",
            "Petrified Bark|2652|35|47|43|40.08|6.68",
            "Petrified Bark|2652|35|47|44|40.08|6.68",
            "Petrified Bark|2652|35|48|45|30.06|6.68",
            "Petrified Bark|2652|35|49|46|20.04|6.68",
            "Petrified Bark|2652|35|49|47|20.04|6.68",
        },
    },
    -- Spectral Iron Ore (93546), Vindael: the deposits (object 613761,
    -- "Spectral Iron Deposit") have no spawn anywhere. User, 2026-11-25:
    -- "by spawn patters im assuming they spawn in the ring around the zone
    -- where the mountains are". The ring: every QuestieDB spawn in
    -- Shen'dralas (area 16651) as 1% cells, gaps under 3% closed, then a
    -- band from 2% inside the valley's outer edge to 1% outside it (the
    -- foot of the mountains). Fitted to the user's 10 recorded deposits
    -- (quest done, same day): 29.5, 54 / 32.5, 58.5 / 31, 63 / 33.5, 48 /
    -- 31.5, 86 / 28.5, 68 - all within 2% of the edge, all on the WEST
    -- side. The rest of the ring is the user's spawn-pattern guess; cut it
    -- to the west edge if deposits never turn up elsewhere. The user's
    -- gathering recorder (GatheredNodes) has 7 exact ones; six match the
    -- spots above, the seventh is inside the valley at 40.0, 67.3 - a 3%
    -- square there, first.
    [93546] = {
        { match = "spectral iron ore", only = true,
            "Spectral Iron Deposit|2652|35|39|66|30.06|20.04",
            "Spectral Iron Deposit|2652|35|30|4|70.14|20.04",
            "Spectral Iron Deposit|2652|35|30|7|80.16|20.04",
            "Spectral Iron Deposit|2652|35|30|10|40.08|13.36",
            "Spectral Iron Deposit|2652|35|35|10|30.06|13.36",
            "Spectral Iron Deposit|2652|35|56|11|40.08|13.36",
            "Spectral Iron Deposit|2652|35|30|12|80.16|6.68",
            "Spectral Iron Deposit|2652|35|31|13|70.14|13.36",
            "Spectral Iron Deposit|2652|35|55|13|50.10|6.68",
            "Spectral Iron Deposit|2652|35|55|14|60.12|13.36",
            "Spectral Iron Deposit|2652|35|31|15|60.12|6.68",
            "Spectral Iron Deposit|2652|35|31|16|70.14|33.40",
            "Spectral Iron Deposit|2652|35|56|16|70.14|6.68",
            "Spectral Iron Deposit|2652|35|55|17|100.20|6.68",
            "Spectral Iron Deposit|2652|35|55|18|110.22|6.68",
            "Spectral Iron Deposit|2652|35|73|18|30.06|6.68",
            "Spectral Iron Deposit|2652|35|48|19|30.06|6.68",
            "Spectral Iron Deposit|2652|35|53|19|60.12|6.68",
            "Spectral Iron Deposit|2652|35|60|19|80.16|6.68",
            "Spectral Iron Deposit|2652|35|70|19|70.14|6.68",
            "Spectral Iron Deposit|2652|35|21|20|30.06|6.68",
            "Spectral Iron Deposit|2652|35|47|20|110.22|13.36",
            "Spectral Iron Deposit|2652|35|62|20|160.32|6.68",
            "Spectral Iron Deposit|2652|35|19|21|50.10|20.04",
            "Spectral Iron Deposit|2652|35|30|21|80.16|6.68",
            "Spectral Iron Deposit|2652|35|63|21|170.34|6.68",
            "Spectral Iron Deposit|2652|35|28|22|100.20|13.36",
            "Spectral Iron Deposit|2652|35|47|22|90.18|6.68",
            "Spectral Iron Deposit|2652|35|65|22|80.16|6.68",
            "Spectral Iron Deposit|2652|35|74|22|60.12|6.68",
            "Spectral Iron Deposit|2652|35|46|23|40.08|13.36",
            "Spectral Iron Deposit|2652|35|72|23|80.16|6.68",
            "Spectral Iron Deposit|2652|35|21|24|120.24|6.68",
            "Spectral Iron Deposit|2652|35|34|24|40.08|6.68",
            "Spectral Iron Deposit|2652|35|71|24|80.16|6.68",
            "Spectral Iron Deposit|2652|35|23|25|80.16|13.36",
            "Spectral Iron Deposit|2652|35|34|25|50.10|6.68",
            "Spectral Iron Deposit|2652|35|45|25|50.10|6.68",
            "Spectral Iron Deposit|2652|35|71|25|60.12|6.68",
            "Spectral Iron Deposit|2652|35|35|26|60.12|6.68",
            "Spectral Iron Deposit|2652|35|43|26|60.12|6.68",
            "Spectral Iron Deposit|2652|35|70|26|50.10|6.68",
            "Spectral Iron Deposit|2652|35|24|27|70.14|6.68",
            "Spectral Iron Deposit|2652|35|35|27|140.28|6.68",
            "Spectral Iron Deposit|2652|35|70|27|40.08|20.04",
            "Spectral Iron Deposit|2652|35|25|28|70.14|6.68",
            "Spectral Iron Deposit|2652|35|36|28|120.24|6.68",
            "Spectral Iron Deposit|2652|35|26|29|70.14|6.68",
            "Spectral Iron Deposit|2652|35|38|29|80.16|6.68",
            "Spectral Iron Deposit|2652|35|28|30|60.12|6.68",
            "Spectral Iron Deposit|2652|35|38|30|50.10|6.68",
            "Spectral Iron Deposit|2652|35|70|30|50.10|6.68",
            "Spectral Iron Deposit|2652|35|29|31|160.32|6.68",
            "Spectral Iron Deposit|2652|35|71|31|40.08|13.36",
            "Spectral Iron Deposit|2652|35|30|32|150.30|6.68",
            "Spectral Iron Deposit|2652|35|31|33|150.30|6.68",
            "Spectral Iron Deposit|2652|35|71|33|30.06|6.68",
            "Spectral Iron Deposit|2652|35|33|34|60.12|6.68",
            "Spectral Iron Deposit|2652|35|42|34|40.08|13.36",
            "Spectral Iron Deposit|2652|35|71|34|40.08|20.04",
            "Spectral Iron Deposit|2652|35|35|35|30.06|6.68",
            "Spectral Iron Deposit|2652|35|43|36|30.06|26.72",
            "Spectral Iron Deposit|2652|35|70|37|50.10|13.36",
            "Spectral Iron Deposit|2652|35|63|39|110.22|6.68",
            "Spectral Iron Deposit|2652|35|35|40|30.06|13.36",
            "Spectral Iron Deposit|2652|35|42|40|40.08|26.72",
            "Spectral Iron Deposit|2652|35|61|40|120.24|13.36",
            "Spectral Iron Deposit|2652|35|34|42|50.10|6.68",
            "Spectral Iron Deposit|2652|35|60|42|60.12|6.68",
            "Spectral Iron Deposit|2652|35|67|42|50.10|6.68",
            "Spectral Iron Deposit|2652|35|33|43|60.12|6.68",
            "Spectral Iron Deposit|2652|35|60|43|40.08|13.36",
            "Spectral Iron Deposit|2652|35|33|44|130.26|6.68",
            "Spectral Iron Deposit|2652|35|33|45|120.24|13.36",
            "Spectral Iron Deposit|2652|35|59|45|40.08|13.36",
            "Spectral Iron Deposit|2652|35|33|47|40.08|6.68",
            "Spectral Iron Deposit|2652|35|38|47|50.10|6.68",
            "Spectral Iron Deposit|2652|35|58|47|50.10|6.68",
            "Spectral Iron Deposit|2652|35|32|48|40.08|13.36",
            "Spectral Iron Deposit|2652|35|58|48|40.08|20.04",
            "Spectral Iron Deposit|2652|35|31|50|50.10|6.68",
            "Spectral Iron Deposit|2652|35|30|51|50.10|6.68",
            "Spectral Iron Deposit|2652|35|58|51|60.12|6.68",
            "Spectral Iron Deposit|2652|35|29|52|60.12|6.68",
            "Spectral Iron Deposit|2652|35|59|52|50.10|13.36",
            "Spectral Iron Deposit|2652|35|29|53|50.10|6.68",
            "Spectral Iron Deposit|2652|35|29|54|40.08|13.36",
            "Spectral Iron Deposit|2652|35|60|54|40.08|6.68",
            "Spectral Iron Deposit|2652|35|60|55|60.12|6.68",
            "Spectral Iron Deposit|2652|35|29|56|50.10|6.68",
            "Spectral Iron Deposit|2652|35|61|56|50.10|6.68",
            "Spectral Iron Deposit|2652|35|30|57|40.08|26.72",
            "Spectral Iron Deposit|2652|35|61|57|70.14|6.68",
            "Spectral Iron Deposit|2652|35|63|58|50.10|6.68",
            "Spectral Iron Deposit|2652|35|63|59|60.12|6.68",
            "Spectral Iron Deposit|2652|35|65|60|50.10|13.36",
            "Spectral Iron Deposit|2652|35|30|61|30.06|6.68",
            "Spectral Iron Deposit|2652|35|29|62|40.08|13.36",
            "Spectral Iron Deposit|2652|35|66|62|40.08|26.72",
            "Spectral Iron Deposit|2652|35|28|64|50.10|6.68",
            "Spectral Iron Deposit|2652|35|28|65|40.08|6.68",
            "Spectral Iron Deposit|2652|35|27|66|50.10|6.68",
            "Spectral Iron Deposit|2652|35|66|66|80.16|6.68",
            "Spectral Iron Deposit|2652|35|27|67|40.08|13.36",
            "Spectral Iron Deposit|2652|35|67|67|70.14|13.36",
            "Spectral Iron Deposit|2652|35|28|69|30.06|13.36",
            "Spectral Iron Deposit|2652|35|69|69|50.10|6.68",
            "Spectral Iron Deposit|2652|35|70|70|40.08|66.80",
            "Spectral Iron Deposit|2652|35|27|71|40.08|33.40",
            "Spectral Iron Deposit|2652|35|27|76|30.06|6.68",
            "Spectral Iron Deposit|2652|35|26|77|40.08|13.36",
            "Spectral Iron Deposit|2652|35|25|79|50.10|6.68",
            "Spectral Iron Deposit|2652|35|63|79|60.12|6.68",
            "Spectral Iron Deposit|2652|35|25|80|40.08|20.04",
            "Spectral Iron Deposit|2652|35|59|80|150.30|6.68",
            "Spectral Iron Deposit|2652|35|57|81|170.34|6.68",
            "Spectral Iron Deposit|2652|35|55|82|190.38|6.68",
            "Spectral Iron Deposit|2652|35|25|83|50.10|13.36",
            "Spectral Iron Deposit|2652|35|54|83|80.16|6.68",
            "Spectral Iron Deposit|2652|35|68|83|30.06|6.68",
            "Spectral Iron Deposit|2652|35|51|84|90.18|6.68",
            "Spectral Iron Deposit|2652|35|26|85|110.22|6.68",
            "Spectral Iron Deposit|2652|35|41|85|50.10|6.68",
            "Spectral Iron Deposit|2652|35|49|85|90.18|6.68",
            "Spectral Iron Deposit|2652|35|27|86|300.60|13.36",
            "Spectral Iron Deposit|2652|35|29|88|230.46|6.68",
            "Spectral Iron Deposit|2652|35|29|89|30.06|6.68",
            "Spectral Iron Deposit|2652|35|37|89|40.08|6.68",
            "Spectral Iron Deposit|2652|35|45|89|30.06|6.68",
        },
    },
    -- 2026-11-27, Maraudon's outer caves (see ObjectiveNotes). These sit
    -- under the outer caves' own map (Map/Data/CaveMaps.lua), on Desolace.
    --
    -- Shadowshard Fragments (7068, 7070 below): the Smashers and Rumblers
    -- of the purple-side outer cave - QuestieDB's 15 spawns and the user's
    -- 9 loot spots, 1% cells with one cell of margin. Their rows sent it
    -- to the dungeon's entrance.
    [7068] = {
        { match = "shadowshard fragment", only = true,
          drops = { name = "Shadowshard Fragment", item = 17756, npcs = { 11777, 11778, 11779 } },
            "Shadowshard elementals|1443|35|25|52|40.08|6.68",
            "Shadowshard elementals|1443|35|25|53|60.12|33.40",
            "Shadowshard elementals|1443|35|25|58|50.10|6.68",
            "Shadowshard elementals|1443|35|26|59|40.08|6.68",
        },
    },
    -- Vyletongue Corruption (7029, 7041 below): the vial is filled at the
    -- orange crystal pool in the outer caves - where the user's vial
    -- filled, 32.75, 65.75 (no source has a position). The vines are
    -- inside, and wait for the vial (`first`).
    [7029] = {
        { match = "filled cerulean vial", only = true, first = true, "Orange crystal pool|1443|32|32.75|65.75" },
        { match = "vylestem vines", only = true, "Vylestem Vines healed|280|32|0|0" },
    },
    -- The Pariah's Instructions (7067): one objective, the Amulet of Union,
    -- in steps by the bags - a step quest (StepQuests), "1a" the Nameless
    -- Prophet (QuestieDB's 4 spawns) for the Amulet of Spirits, then each
    -- Khan's spirit until its gem is in the bags, in FDJ's order. The
    -- spirits' spots are QuestieDB's; Maraudos and Veng are inside.
    -- 2026-11-27 (user: "still cant find kahsn 3 and 4"): Forever names
    -- the spirits plain "Kolk", "Gelk", "Magra" (the user's recordings).
    -- Magra: warcraft.wiki.gg, "a crystal-filled alcove in the
    -- northeastern Foulspore Pools", 75.6, 26 on the outer caves' orange
    -- map = 35.6, 60.3 on Desolace. Maraudos: "roaming the Wicked Grotto"
    -- (the wiki) - DungeonObjectiveRooms shades the room. Veng: The
    -- Noxious Hollow (the user).
    [7067] = {
        { match = "amulet of union", only = true, withoutItem = 17757,
          label = "Amulet of Spirits - kill the Nameless Prophet",
          drops = { name = "Amulet of Spirits", item = 17757, npcs = { 13718 } },
            "The Nameless Prophet|1443|35|27|61|30.06|6.68",
            "The Nameless Prophet|1443|35|26|62|40.08|20.04",
            "The Nameless Prophet|1443|35|27|65|30.06|6.68",
        },
        { match = "amulet of union", only = true, withItem = 17757, withoutItem = 17761,
          label = "Gem of the First Khan - Kolk, middle of the outer caves",
          drops = { name = "Gem of the First Khan", item = 17761, npcs = { 12240 } },
          "Kolk|1443|32|29.66|60.48" },
        { match = "amulet of union", only = true, withItem = 17757, withoutItem = 17762,
          label = "Gem of the Second Kahn - Gelk, purple-side outer cave",
          drops = { name = "Gem of the Second Kahn", item = 17762, npcs = { 12239 } },
          "Gelk|1443|32|29.43|56.93" },
        { match = "amulet of union", only = true, withItem = 17757, withoutItem = 17763,
          label = "Gem of the Third Kahn - Magra, crystal alcove NE of the orange-side outer cave",
          drops = { name = "Gem of the Third Kahn", item = 17763, npcs = { 12241 } },
          "Magra|1443|32|35.6|60.3" },
        { match = "amulet of union", only = true, withItem = 17757, withoutItem = 17764,
          label = "Gem of the Fourth Kahn - Maraudos, inside: roams The Wicked Grotto",
          drops = { name = "Gem of the Fourth Kahn", item = 17764, npcs = { 12242 } },
          "Spirit of Maraudos|280|32|0|0" },
        { match = "amulet of union", only = true, withItem = 17757, withoutItem = 17765,
          label = "Gem of the Fifth Kahn - Veng, inside: The Noxious Hollow",
          drops = { name = "Gem of the Fifth Kahn", item = 17765, npcs = { 12243 } },
          "Spirit of Veng|280|32|0|0" },
    },
    -- Khan Hratha (96222), Umarak, Desolace (user, 2026-11-25: "we do not
    -- have the mouthpiece as a item we need to collect at all on the map
    -- or in the tracker or jrounal"). The log's only objective is the
    -- Maraudine Key Fragment, from Khan Hratha (5402, 29.55, 52.0). The
    -- quest text: "Find a war horn mouthpiece from the centaur there and
    -- use it to challenge him atop the highest peak" - Wowhead lists the
    -- War Horn Mouthpiece (6074) as a required item, QuestieDB has it
    -- dropping from the Maraudine centaurs of the Valley of Spears.
    --
    -- Then (user: "make the over lay show you are looking for the mouth
    -- piece the key fragment should only be the single point where you
    -- blow the horn and kill summoned mob" / "this is a great time to used
    -- the dotted line"): a step quest (StepQuests below) - "1a" the
    -- mouthpiece, over the centaurs' spawns (59 of the 7 field droppers,
    -- 1% cells with one cell of margin, kept clear of the peak so the two
    -- stay apart), dotted to "1b" the peak. Routing takes the mouthpiece
    -- until it's in the bags, then the peak; the map drops "1a" then.
    -- `drops`: the mob tooltips (QuestTooltips.lua).
    [96222] = {
        { match = "maraudine key", only = true, withoutItem = 6074,
          label = "War Horn Mouthpiece - from the Maraudine centaurs",
          drops = { name = "War Horn Mouthpiece", item = 6074,
                    npcs = { 4654, 4655, 4656, 4657, 4658, 4659, 6069, 6070, 4704 } },
            "War Horn Mouthpiece|1443|35|34|52|30.06|20.04",
            "War Horn Mouthpiece|1443|35|34|55|20.04|13.36",
            "War Horn Mouthpiece|1443|35|34|57|30.06|6.68",
            "War Horn Mouthpiece|1443|35|27|58|100.20|6.68",
            "War Horn Mouthpiece|1443|35|27|59|120.24|6.68",
            "War Horn Mouthpiece|1443|35|27|60|140.28|13.36",
            "War Horn Mouthpiece|1443|35|28|62|50.10|6.68",
            "War Horn Mouthpiece|1443|35|34|62|30.06|6.68",
            "War Horn Mouthpiece|1443|35|38|62|30.06|6.68",
            "War Horn Mouthpiece|1443|35|29|63|30.06|6.68",
            "War Horn Mouthpiece|1443|35|29|64|50.10|13.36",
            "War Horn Mouthpiece|1443|35|28|66|60.12|6.68",
            "War Horn Mouthpiece|1443|35|28|67|50.10|6.68",
            "War Horn Mouthpiece|1443|35|28|68|40.08|6.68",
            "War Horn Mouthpiece|1443|35|29|69|30.06|6.68",
        },
        { match = "maraudine key", only = true, withItem = 6074,
          label = "Maraudine Key Fragment - blow the horn here, kill Khan Hratha",
          drops = { name = "Maraudine Key Fragment", item = 6077, npcs = { 5402 } },
          "Khan Hratha|1443|32|29.55|52.0" },
    },
    -- Powering the Pylons (96018), Shen'dralas: the sieve in the temple
    -- (Strange Pylons' temple trigger, 47.54, 76.69), then the two
    -- Shen'dralar Pylons (QuestieDB objects 577959 west, 577960 east) -
    -- only once the sieve is in the bags, so routing doesn't send the
    -- player to a pylon they can't power yet.
    [96018] = {
        { match = "mana sieve", "Mana Sieve|2652|32|47.54|76.69" },
        { match = "western pylon", after = { "mana sieve" }, "Western Shen'dralar Pylon|2652|32|43.67|34.37" },
        { match = "eastern pylon", after = { "mana sieve" }, "Eastern Shen'dralar Pylon|2652|32|73.27|23.13" },
        -- Coalesced Mana Crystal: blue orbs floating round the Unstable
        -- Mana Rifts, clicked to loot (user, 2026-11-24). The rifts' 242
        -- QuestieDB spawns (NPC 264149) as 1% cells; they cover both
        -- spots the user saw (42.5, 59.4 and the pylon at 46, 36).
        { match = "coalesced mana", after = { "mana sieve" },
            "Unstable Mana Rift|2652|35|44|32|10.02|6.68",
            "Unstable Mana Rift|2652|35|44|33|30.06|6.68",
            "Unstable Mana Rift|2652|35|45|34|20.04|6.68",
            "Unstable Mana Rift|2652|35|44|35|40.08|6.68",
            "Unstable Mana Rift|2652|35|49|35|20.04|6.68",
            "Unstable Mana Rift|2652|35|45|36|20.04|6.68",
            "Unstable Mana Rift|2652|35|49|36|30.06|6.68",
            "Unstable Mana Rift|2652|35|45|37|30.06|6.68",
            "Unstable Mana Rift|2652|35|49|37|20.04|6.68",
            "Unstable Mana Rift|2652|35|45|38|20.04|6.68",
            "Unstable Mana Rift|2652|35|49|38|10.02|6.68",
            "Unstable Mana Rift|2652|35|45|39|20.04|6.68",
            "Unstable Mana Rift|2652|35|46|40|10.02|6.68",
            "Unstable Mana Rift|2652|35|46|41|20.04|6.68",
            "Unstable Mana Rift|2652|35|46|42|30.06|6.68",
            "Unstable Mana Rift|2652|35|36|43|10.02|6.68",
            "Unstable Mana Rift|2652|35|47|43|20.04|6.68",
            "Unstable Mana Rift|2652|35|35|44|30.06|6.68",
            "Unstable Mana Rift|2652|35|46|44|10.02|6.68",
            "Unstable Mana Rift|2652|35|35|45|50.10|6.68",
            "Unstable Mana Rift|2652|35|35|46|10.02|6.68",
            "Unstable Mana Rift|2652|35|38|46|40.08|6.68",
            "Unstable Mana Rift|2652|35|36|47|60.12|6.68",
            "Unstable Mana Rift|2652|35|54|47|10.02|6.68",
            "Unstable Mana Rift|2652|35|37|48|10.02|6.68",
            "Unstable Mana Rift|2652|35|39|48|20.04|6.68",
            "Unstable Mana Rift|2652|35|52|48|20.04|6.68",
            "Unstable Mana Rift|2652|35|33|49|10.02|6.68",
            "Unstable Mana Rift|2652|35|37|49|10.02|6.68",
            "Unstable Mana Rift|2652|35|40|49|20.04|6.68",
            "Unstable Mana Rift|2652|35|54|49|10.02|6.68",
            "Unstable Mana Rift|2652|35|37|50|10.02|6.68",
            "Unstable Mana Rift|2652|35|39|50|20.04|6.68",
            "Unstable Mana Rift|2652|35|46|50|10.02|6.68",
            "Unstable Mana Rift|2652|35|54|50|10.02|6.68",
            "Unstable Mana Rift|2652|35|37|51|20.04|6.68",
            "Unstable Mana Rift|2652|35|42|51|10.02|6.68",
            "Unstable Mana Rift|2652|35|46|51|10.02|6.68",
            "Unstable Mana Rift|2652|35|53|51|20.04|6.68",
            "Unstable Mana Rift|2652|35|33|52|10.02|6.68",
            "Unstable Mana Rift|2652|35|37|52|30.06|6.68",
            "Unstable Mana Rift|2652|35|42|52|60.12|6.68",
            "Unstable Mana Rift|2652|35|52|52|30.06|6.68",
            "Unstable Mana Rift|2652|35|34|53|10.02|6.68",
            "Unstable Mana Rift|2652|35|37|53|40.08|6.68",
            "Unstable Mana Rift|2652|35|42|53|50.10|6.68",
            "Unstable Mana Rift|2652|35|52|53|10.02|6.68",
            "Unstable Mana Rift|2652|35|35|54|20.04|6.68",
            "Unstable Mana Rift|2652|35|39|54|20.04|6.68",
            "Unstable Mana Rift|2652|35|42|54|60.12|6.68",
            "Unstable Mana Rift|2652|35|51|54|10.02|6.68",
            "Unstable Mana Rift|2652|35|35|55|10.02|6.68",
            "Unstable Mana Rift|2652|35|44|55|30.06|6.68",
            "Unstable Mana Rift|2652|35|50|55|20.04|6.68",
            "Unstable Mana Rift|2652|35|37|56|10.02|6.68",
            "Unstable Mana Rift|2652|35|39|56|10.02|6.68",
            "Unstable Mana Rift|2652|35|41|56|10.02|6.68",
            "Unstable Mana Rift|2652|35|45|56|30.06|6.68",
            "Unstable Mana Rift|2652|35|64|56|10.02|6.68",
            "Unstable Mana Rift|2652|35|36|57|20.04|6.68",
            "Unstable Mana Rift|2652|35|43|57|10.02|6.68",
            "Unstable Mana Rift|2652|35|46|57|30.06|6.68",
            "Unstable Mana Rift|2652|35|62|57|10.02|6.68",
            "Unstable Mana Rift|2652|35|34|58|10.02|6.68",
            "Unstable Mana Rift|2652|35|42|58|10.02|6.68",
            "Unstable Mana Rift|2652|35|46|58|10.02|6.68",
            "Unstable Mana Rift|2652|35|63|58|10.02|6.68",
            "Unstable Mana Rift|2652|35|36|59|20.04|6.68",
            "Unstable Mana Rift|2652|35|42|59|10.02|6.68",
            "Unstable Mana Rift|2652|35|45|59|20.04|6.68",
            "Unstable Mana Rift|2652|35|37|60|10.02|6.68",
            "Unstable Mana Rift|2652|35|42|60|10.02|6.68",
            "Unstable Mana Rift|2652|35|44|60|10.02|6.68",
            "Unstable Mana Rift|2652|35|46|60|10.02|6.68",
            "Unstable Mana Rift|2652|35|36|61|10.02|6.68",
            "Unstable Mana Rift|2652|35|43|61|10.02|6.68",
            "Unstable Mana Rift|2652|35|46|61|10.02|6.68",
            "Unstable Mana Rift|2652|35|37|62|10.02|6.68",
            "Unstable Mana Rift|2652|35|47|62|10.02|6.68",
            "Unstable Mana Rift|2652|35|47|63|10.02|6.68",
            "Unstable Mana Rift|2652|35|49|63|10.02|6.68",
            "Unstable Mana Rift|2652|35|54|63|10.02|6.68",
            "Unstable Mana Rift|2652|35|47|64|10.02|6.68",
            "Unstable Mana Rift|2652|35|53|64|10.02|6.68",
            "Unstable Mana Rift|2652|35|55|64|10.02|6.68",
            "Unstable Mana Rift|2652|35|49|65|10.02|6.68",
            "Unstable Mana Rift|2652|35|52|65|10.02|6.68",
            "Unstable Mana Rift|2652|35|54|65|10.02|6.68",
            "Unstable Mana Rift|2652|35|50|66|20.04|6.68",
            "Unstable Mana Rift|2652|35|54|66|10.02|6.68",
            "Unstable Mana Rift|2652|35|64|67|10.02|6.68",
            "Unstable Mana Rift|2652|35|54|68|10.02|6.68",
            "Unstable Mana Rift|2652|35|63|69|10.02|6.68",
            "Unstable Mana Rift|2652|35|63|70|10.02|6.68",
            "Unstable Mana Rift|2652|35|63|71|10.02|6.68",
            "Unstable Mana Rift|2652|35|63|72|10.02|6.68",
            "Unstable Mana Rift|2652|35|64|73|10.02|6.68",
            "Unstable Mana Rift|2652|35|64|74|10.02|6.68",
            "Unstable Mana Rift|2652|35|71|77|10.02|6.68",
            "Unstable Mana Rift|2652|35|56|78|20.04|6.68",
            "Unstable Mana Rift|2652|35|57|79|10.02|6.68",
            "Unstable Mana Rift|2652|35|53|82|10.02|6.68",
            "Unstable Mana Rift|2652|35|47|83|10.02|6.68",
            "Unstable Mana Rift|2652|35|47|84|10.02|6.68",
            "Unstable Mana Rift|2652|35|47|85|10.02|6.68",
            "Unstable Mana Rift|2652|35|49|87|20.04|6.68",
        },
    },
}

-- Powering the Pylons (96018): the Pile of Pylon Parts (271882, provided)
-- is used on each pylon with 4 mana (FDJ: "Take 8 mana from the arcane
-- orbs around Shen'dralas, then use the pylon parts with 4 mana on each
-- pylon"). Rot and Regret (93404): the vial is used on the burning tree
-- next to Woodwyrd, not on Woodwyrd (FDJ).
QuestData.ManualQuestItems[96018] = {
    { item = 271882, tip = "Use it on a Shen'dralar Pylon once you have 4 mana" },
}
QuestData.ManualQuestItems[93404] = {
    { item = 258296, tip = "Use it on the burning tree next to Woodwyrd - not on Woodwyrd himself" },
}

-- Instance key -> more ways in than QuestData.Instances' one entrance:
-- { "label|ownerMapId|x|y", ... }. Routing heads for the nearest, and
-- quest pins for objectives inside show at each
-- (Catalog:GetInstanceEntrances).
QuestData.ExtraEntrances = {
    -- Uldaman's back entrance, Badlands 67.8, 44.2 (user, 2026-11-22).
    [230] = { "Uldaman (back entrance)|1418|67.8|44.2" },
}

QuestData.ManualObjectives = {
    -- 2026-12-01, Elven Legends (Horde, 7481; user: its "!" missing in
    -- Feralas, a Dungeon Journal quest). The row placed the objective on
    -- open ground in north Feralas, unnamed ("nil"). It's the Skeletal
    -- Remains of Telmius Dreamseeker (QuestieDB object 179544), which
    -- only spawn inside Dire Maul - as the Alliance quest (7482) has it.
    [7481] = { [1] = { "Master Kariel Winthalus Found|234|32|3.74|0|5.01|3.34" } },
    -- 2026-12-01, Cuergo's Gold (2882), Land's End Beach, Tanaris. User:
    -- "instead of the shaded area for cuergos gold it is a the point 53.1
    -- 95.9". The row shaded the beach for the key's droppers. QuestieDB
    -- gives the Inconspicuous Landmark (object 142189), the three pirate
    -- types and the Pirate's Treasure! chest (142194) the same six possible
    -- spots; 53.09, 95.89 is one of them. Using the map at the landmark
    -- summons the pirates (ObjectiveNotes), so the key is found there.
    [2882] = { [1] = { "Inconspicuous Landmark|1446|32|53.09|95.89" } },
    -- 2026-12-01, Tanaris: no places for these (user: notes in the tracker
    -- and journal instead of shading the zone) - see ObjectiveNotes.
    -- Gahz'ridian's one point at 53, 45 and Field Sampling's zone-wide
    -- strips are dropped.
    [3161] = { [1] = {} },
    [654] = { [1] = {}, [2] = {}, [3] = {} },
    -- 2026-12-02 (QuestDataSuggestions.md, with the user's notes): no
    -- places, notes instead (ObjectiveNotes). Emptied here, they also get
    -- no recorded spots (QuestCollector.lua, setByHand).
    -- Crystals of Power (4284): user, "all crystals are picked up from
    -- various locations across the map no need to shade all over". The row
    -- had red and yellow at one point each and green shaded widely.
    [4284] = { [1] = {}, [2] = {}, [3] = {}, [4] = {} },
    -- Morrowgrain: grown from the Evergreen Pouch, anywhere. The rows
    -- shaded north Un'Goro (Horde) and Darnassus (Alliance), where people
    -- happened to open the casings.
    [3785] = { [1] = {} },
    [3786] = { [1] = {} },
    [3791] = { [1] = {} },
    -- It's a Secret to Everybody (3845): the three items are in A Small
    -- Pack (QuestieDB item 11107), which the quest gives. The row shaded
    -- all of Un'Goro.
    [3845] = { [1] = {}, [2] = {}, [3] = {} },
    -- Chasing A-Me 01 (4244): the Mithril Casing is an engineering part
    -- (recorded: Gadgetzan's Auction House, Thunder Bluff). The row shaded
    -- two spots in Orgrimmar.
    [4244] = { [1] = {} },
    -- 2026-11-24, Maraudon audit (user's screenshot: Vyletongue Corruption
    -- 2.0k yd away while the other Maraudon quests showed the entrance at
    -- 752): Carbonite's rows for the Horde Vyletongue Corruption (7029) and
    -- The Scepter of Celebras (7046) put the instance's placeholder spots
    -- (0, 0 / 6, 1.5 / 0, 73 / 0, 79) on DESOLACE's map, so they became real
    -- points in its far corners. The Alliance Vyletongue (7041) has them on
    -- Maraudon's map, which is right. Both are inside Maraudon (280).
    [7029] = { [1] = { "Vylestem Vines healed|280|32|0|0" } },
    [7046] = { [1] = { "Create the Scepter of Celebras|280|32|0|0" } },
    -- A Boar's Delight (94734), Riverglades, for Gobam: only the game's
    -- one marker showed (user, 2026-11-23: "marks a single pick up point
    -- for the items, they are spread out"). No row had objectives;
    -- QuestieDB has the spawns: Sweetberry from the Freshly Picked
    -- Berries (object 620424, 6 bushes round 79, 36), Riverweed from the
    -- Riverweed plants (object 620422, 60 along the river).
    [94734] = {
      [1] = {
        "Sweetberry|2548|32|78.76|31.02", "Sweetberry|2548|32|78.85|36.3", "Sweetberry|2548|32|78.57|37.08", "Sweetberry|2548|32|79.2|37.29",
        "Sweetberry|2548|32|80.02|37.37", "Sweetberry|2548|32|78.92|38.08",
      },
      [2] = {
        "Riverweed|2548|32|58.31|34.32", "Riverweed|2548|32|57.62|34.75", "Riverweed|2548|32|64.79|35.86", "Riverweed|2548|32|58.44|35.96",
        "Riverweed|2548|32|59.51|36.12", "Riverweed|2548|32|58.87|36.54", "Riverweed|2548|32|63.77|36.56", "Riverweed|2548|32|60.42|37.02",
        "Riverweed|2548|32|62.92|37.58", "Riverweed|2548|32|62.6|38.91", "Riverweed|2548|32|61.83|40.61", "Riverweed|2548|32|62.42|40.82",
        "Riverweed|2548|32|59.18|41.72", "Riverweed|2548|32|57.61|42.03", "Riverweed|2548|32|60.78|42.43", "Riverweed|2548|32|58.22|42.58",
        "Riverweed|2548|32|56.88|42.66", "Riverweed|2548|32|56.56|43.1", "Riverweed|2548|32|56.45|44.12", "Riverweed|2548|32|55.38|45.23",
        "Riverweed|2548|32|55.64|46.67", "Riverweed|2548|32|54.94|47.99", "Riverweed|2548|32|55.06|48.66", "Riverweed|2548|32|54.43|49.3",
        "Riverweed|2548|32|40.17|49.6", "Riverweed|2548|32|54.76|50.39", "Riverweed|2548|32|41.19|50.5", "Riverweed|2548|32|54.05|51.49",
        "Riverweed|2548|32|53.15|51.57", "Riverweed|2548|32|51.66|52.77", "Riverweed|2548|32|43.31|56.35", "Riverweed|2548|32|43.67|57.73",
        "Riverweed|2548|32|42.68|59.68", "Riverweed|2548|32|43.5|61.47", "Riverweed|2548|32|42.89|63.55", "Riverweed|2548|32|41.77|65.22",
        "Riverweed|2548|32|52.09|66.28", "Riverweed|2548|32|42.39|66.98", "Riverweed|2548|32|53.46|67.15", "Riverweed|2548|32|43.96|67.2",
        "Riverweed|2548|32|51.37|67.23", "Riverweed|2548|32|48.09|68.09", "Riverweed|2548|32|52.96|68.15", "Riverweed|2548|32|46.41|68.22",
        "Riverweed|2548|32|49.7|68.33", "Riverweed|2548|32|45.59|69.53", "Riverweed|2548|32|54.05|69.72", "Riverweed|2548|32|52.66|71.97",
        "Riverweed|2548|32|49.99|73.77", "Riverweed|2548|32|51.76|74.27", "Riverweed|2548|32|50|76.86", "Riverweed|2548|32|49.7|78.78",
        "Riverweed|2548|32|48.99|79.24", "Riverweed|2548|32|49.99|79.47", "Riverweed|2548|32|54.47|80.16", "Riverweed|2548|32|52.65|80.44",
        "Riverweed|2548|32|50.65|80.79", "Riverweed|2548|32|55.72|80.89", "Riverweed|2548|32|49.93|81.33", "Riverweed|2548|32|53.88|81.71",
      },
    },
    -- Bring Me His Head (94768 Horde, 94890 Alliance) and Death to the
    -- Executioner (95433), Riverglades: each target spawns at one spot
    -- and stays there (user, 2026-11-22) - Kilgar at 26.0, 44.0 and
    -- Executioner Mog, who carries the Executioner's Mace, at 29.9, 41.7.
    -- The data spread both over the whole ogre camp.
    [94768] = { [1] = { "Kilgar's Head|2548|32|26.0|44.0" } },
    [94890] = { [1] = { "Kilgar's Head|2548|32|26.0|44.0" } },
    [95433] = { [1] = { "Executioner's Mace|2548|32|29.9|41.7" } },
    -- 2026-11-28, Sunken Temple chains (user: "Artifacts spawn all over the
    -- lake and the shoreline not just a single point"): Pool of Tears
    -- (1424, Horde), the Atal'ai Artifacts (objects 30854-30856, one spawn
    -- list) all round the Pool of Tears - QuestieDB's 68 spots; the row had
    -- one point in the middle of the lake.
    [1424] = { [1] = {
        "Atal'ai Artifact|1435|32|74.57|51.88", "Atal'ai Artifact|1435|32|68.04|52.84", "Atal'ai Artifact|1435|32|70.64|56.61", "Atal'ai Artifact|1435|32|70.35|59.35",
        "Atal'ai Artifact|1435|32|62.41|52.9", "Atal'ai Artifact|1435|32|74.74|57.02", "Atal'ai Artifact|1435|32|67.46|45.87", "Atal'ai Artifact|1435|32|69.66|59.37",
        "Atal'ai Artifact|1435|32|75.42|60.43", "Atal'ai Artifact|1435|32|72.53|53.11", "Atal'ai Artifact|1435|32|74.74|53.35", "Atal'ai Artifact|1435|32|71.94|60.49",
        "Atal'ai Artifact|1435|32|76.31|53.62", "Atal'ai Artifact|1435|32|66.13|53.87", "Atal'ai Artifact|1435|32|66.45|54.05", "Atal'ai Artifact|1435|32|74.08|60.72",
        "Atal'ai Artifact|1435|32|74.78|54.08", "Atal'ai Artifact|1435|32|65.33|57.13", "Atal'ai Artifact|1435|32|72.43|60.76", "Atal'ai Artifact|1435|32|67.9|61.06",
        "Atal'ai Artifact|1435|32|78.77|57.17", "Atal'ai Artifact|1435|32|67.9|57.85", "Atal'ai Artifact|1435|32|70.85|61.19", "Atal'ai Artifact|1435|32|74.2|61.58",
        "Atal'ai Artifact|1435|32|73.27|55.29", "Atal'ai Artifact|1435|32|61.52|57.88", "Atal'ai Artifact|1435|32|67.31|62.91", "Atal'ai Artifact|1435|32|76.25|63.5",
        "Atal'ai Artifact|1435|32|74.48|58.11", "Atal'ai Artifact|1435|32|73.66|64.78", "Atal'ai Artifact|1435|32|66.49|58.72", "Atal'ai Artifact|1435|32|73.71|59.09",
        "Atal'ai Artifact|1435|32|66.44|59.13", "Atal'ai Artifact|1435|32|70.27|64.86", "Atal'ai Artifact|1435|32|65.44|55.34", "Atal'ai Artifact|1435|32|70.61|66.01",
        "Atal'ai Artifact|1435|32|74.98|55.47", "Atal'ai Artifact|1435|32|74.86|55.85", "Atal'ai Artifact|1435|32|71.54|59.21", "Atal'ai Artifact|1435|32|64.44|56.2",
        "Atal'ai Artifact|1435|32|73.29|56.36", "Atal'ai Artifact|1435|32|75.07|51.8", "Atal'ai Artifact|1435|32|65.45|51.69", "Atal'ai Artifact|1435|32|74.97|51",
        "Atal'ai Artifact|1435|32|66.77|50.92", "Atal'ai Artifact|1435|32|70.35|50.71", "Atal'ai Artifact|1435|32|67.77|49.91", "Atal'ai Artifact|1435|32|64.39|49.44",
        "Atal'ai Artifact|1435|32|72.04|49.4", "Atal'ai Artifact|1435|32|67.13|48.67", "Atal'ai Artifact|1435|32|78.24|48.49", "Atal'ai Artifact|1435|32|71.61|48.21",
        "Atal'ai Artifact|1435|32|69.86|48.07", "Atal'ai Artifact|1435|32|74.31|47.92", "Atal'ai Artifact|1435|32|68.97|47.27", "Atal'ai Artifact|1435|32|66|47.1",
        "Atal'ai Artifact|1435|32|71.07|46.59", "Atal'ai Artifact|1435|32|70.49|45.99", "Atal'ai Artifact|1435|32|68.45|45.96", "Atal'ai Artifact|1435|32|67.3|45.79",
        "Atal'ai Artifact|1435|32|69.77|45.58", "Atal'ai Artifact|1435|32|72.08|44.7", "Atal'ai Artifact|1435|32|75.75|44.7", "Atal'ai Artifact|1435|32|66.08|43.73",
        "Atal'ai Artifact|1435|32|65.45|43.37", "Atal'ai Artifact|1435|32|68.23|43.17", "Atal'ai Artifact|1435|32|73.91|42.31", "Atal'ai Artifact|1435|32|69.8|40.84",
    } },
    -- The Ancient Egg (4787, Horde), The Hinterlands (user, 2026-11-28: "The
    -- entrance to the cave is atop Jintha'alor /way 59.1, 78.6. The egg is in
    -- the room at the back ... /way 57.5, 86.6"): the cave mouth first, so
    -- the arrow takes you up to it, then the egg (object 175889).
    [4787] = { [1] = { "Ancient Egg (cave entrance)|1425|32|59.1|78.6", "Ancient Egg|1425|32|57.5|86.6" } },
    -- Undamaged Venom Sac (2934), The Hinterlands: the data has a stray
    -- cell at 24.5, 65 away from the spiders (user, 2026-11-22: "there is
    -- no spider here, just the other spot"). The rest of the row as it
    -- was, without that cell.
    [2934] = { [1] = {
        "Undamaged Venom Sac|1425|35|34.5|62|5.01|3.34",
        "Undamaged Venom Sac|1425|35|34|62.5|30.06|3.34",
        "Undamaged Venom Sac|1425|35|33.5|63|45.09|13.36",
        "Undamaged Venom Sac|1425|35|33.5|65|50.1|10.02",
        "Undamaged Venom Sac|1425|35|33|66.5|55.11|6.68",
        "Undamaged Venom Sac|1425|35|32.5|67.5|65.13|3.34",
        "Undamaged Venom Sac|1425|35|32|68|65.13|3.34",
        "Undamaged Venom Sac|1425|35|30.5|68.5|75.15|3.34",
        "Undamaged Venom Sac|1425|35|29.5|69|80.16|3.34",
        "Undamaged Venom Sac|1425|35|29|69.5|80.16|3.34",
        "Undamaged Venom Sac|1425|35|28.5|70|85.17|3.34",
        "Undamaged Venom Sac|1425|35|28|70.5|85.17|3.34",
        "Undamaged Venom Sac|1425|35|28.5|71|80.16|3.34",
        "Undamaged Venom Sac|1425|35|29|71.5|75.15|10.02",
        "Undamaged Venom Sac|1425|35|29.5|73|70.14|6.68",
        "Undamaged Venom Sac|1425|35|30|74|65.13|3.34",
        "Undamaged Venom Sac|1425|35|30.5|74.5|60.12|3.34",
        "Undamaged Venom Sac|1425|35|31|75|5.01|3.34",
        "Undamaged Venom Sac|1425|35|35|75|10.02|3.34",
    } },
    -- The Monster Surfaces (95267), Riverglades: the data shaded the whole
    -- murloc island chain. The quest happens at one spot: the Big Ball o'
    -- Bait is used on the fresh wreckage floating in the sea at 74.6, 72.2,
    -- which calls up the Monstrous Threshadon (user, 2026-11-20).
    [95267] = { [1] = { "Fresh Wreckage|2548|32|74.6|72.2" } },
    -- The Big Payback (95326), Stranglethorn: the Venture Co. Agent is
    -- only in the house at 42.4, 20.4 (user, 2026-11-20); the data's area
    -- spread over the whole camp north of it.
    [95326] = { [1] = { "Venture Co. Agent|1434|32|42.4|20.4" } },
    -- Mountain of Bones (92844, "Gently Cursed Bones") and Outcast
    -- Necromancers (92846), Orgrul, south of Magram Village: no row had an
    -- objective, so only single points showed (user, 2026-11-20: "they
    -- cover an area, roughly the same area"). Gently Cursed Bones drop from
    -- the Undead Ravagers (QuestieDB: 26 spawns); the necromancers have 4
    -- spawns among them. 1% cells round those spawns (one cell either side,
    -- two for the necromancers).
    [92844] = { [1] = {
        "Gently Cursed Bone|1443|35|62|80|30.06|6.68",
        "Gently Cursed Bone|1443|35|62|81|40.08|6.68",
        "Gently Cursed Bone|1443|35|62|82|40.08|6.68",
        "Gently Cursed Bone|1443|35|63|83|30.06|6.68",
        "Gently Cursed Bone|1443|35|63|84|40.08|6.68",
        "Gently Cursed Bone|1443|35|63|85|40.08|6.68",
        "Gently Cursed Bone|1443|35|62|86|50.10|6.68",
        "Gently Cursed Bone|1443|35|58|87|30.06|6.68",
        "Gently Cursed Bone|1443|35|62|87|50.10|6.68",
        "Gently Cursed Bone|1443|35|58|88|30.06|6.68",
        "Gently Cursed Bone|1443|35|62|88|40.08|6.68",
        "Gently Cursed Bone|1443|35|57|89|90.18|6.68",
        "Gently Cursed Bone|1443|35|57|90|90.18|6.68",
        "Gently Cursed Bone|1443|35|57|91|90.18|6.68",
        "Gently Cursed Bone|1443|35|61|92|50.10|6.68",
        "Gently Cursed Bone|1443|35|61|93|50.10|6.68",
    } },
    [92846] = { [1] = {
        "Outcast Necromancer|1443|35|58|87|30.06|6.68",
        "Outcast Necromancer|1443|35|62|87|30.06|6.68",
        "Outcast Necromancer|1443|35|57|88|90.18|6.68",
        "Outcast Necromancer|1443|35|57|89|100.20|6.68",
        "Outcast Necromancer|1443|35|57|90|100.20|6.68",
        "Outcast Necromancer|1443|35|58|91|90.18|6.68",
        "Outcast Necromancer|1443|35|62|92|40.08|6.68",
    } },
    -- It Takes Guts (95261), objective 2: Rotflesh Mushrooms (object
    -- 630588) in the cave where Jom-jom is held (user, 2026-11-20).
    -- Objective 1, the entrails, stays a note (they drop all over).
    [95261] = { [2] = { "Rotflesh Mushroom|2548|32|73.3|24.8" } },
    -- Snargl's Snout (94533 Horde, 94679 Alliance), Riverglades: Snargl
    -- stands at 16.9, 72.4 in the Bristle Hills (user, 2026-11-19);
    -- Carbonite's area sat north-east of him, round 25, 60.
    [94533] = { [1] = { "Snargl's Snout|2548|32|16.9|72.4" } },
    [94679] = { [1] = { "Snargl's Snout|2548|32|16.9|72.4" } },
    -- Sunken Treasure (665), Arathi Highlands: the escort ends in the cave
    -- at 35.7, 79.7 (user, in game, 2026-11-18). Carbonite's area sits at
    -- 33.5, 80.0, outside it.
    [665] = { [1] = { "Defend Professor Phizzlethorpe|1417|32|35.7|79.7" } },
    -- Biting the Hand (94961), Riverglades: Twilight Finger Bones drop from
    -- the Twilight Raiders, Neophytes and Shadowmancers round Sunnyglade
    -- and the Twilight Instigators north-east (QuestieDB's drop list).
    -- Carbonite's area had the same faults as Encroaching Twilight's (user,
    -- 2026-11-19: "it does not drop there"): rebuilt from those four's
    -- spawns, as 1% cells, without the mainland south-east of the river
    -- line (see Encroaching Twilight below). Spawns kept: Twilight Raider 211/261, Twilight Shadowmancer 138/138, Twilight Neophyte 200/217, Twilight Instigator 31/31.
    [94961] = { [1] = {
        "Twilight Finger Bone|2548|35|72|23|30.06|6.68",
        "Twilight Finger Bone|2548|35|72|24|50.10|6.68",
        "Twilight Finger Bone|2548|35|72|25|60.12|6.68",
        "Twilight Finger Bone|2548|35|73|26|50.10|6.68",
        "Twilight Finger Bone|2548|35|73|27|50.10|6.68",
        "Twilight Finger Bone|2548|35|67|28|30.06|6.68",
        "Twilight Finger Bone|2548|35|73|28|50.10|6.68",
        "Twilight Finger Bone|2548|35|67|29|30.06|6.68",
        "Twilight Finger Bone|2548|35|74|29|40.08|6.68",
        "Twilight Finger Bone|2548|35|66|30|120.24|6.68",
        "Twilight Finger Bone|2548|35|66|31|120.24|6.68",
        "Twilight Finger Bone|2548|35|66|32|120.24|6.68",
        "Twilight Finger Bone|2548|35|70|33|60.12|6.68",
        "Twilight Finger Bone|2548|35|50|40|50.10|6.68",
        "Twilight Finger Bone|2548|35|47|41|90.18|6.68",
        "Twilight Finger Bone|2548|35|44|42|120.24|6.68",
        "Twilight Finger Bone|2548|35|38|43|180.36|6.68",
        "Twilight Finger Bone|2548|35|37|44|190.38|6.68",
        "Twilight Finger Bone|2548|35|37|45|210.42|6.68",
        "Twilight Finger Bone|2548|35|37|46|210.42|6.68",
        "Twilight Finger Bone|2548|35|40|47|180.36|6.68",
        "Twilight Finger Bone|2548|35|40|48|170.34|6.68",
        "Twilight Finger Bone|2548|35|40|49|150.30|6.68",
        "Twilight Finger Bone|2548|35|41|50|120.24|6.68",
        "Twilight Finger Bone|2548|35|42|51|110.22|6.68",
        "Twilight Finger Bone|2548|35|42|52|100.20|6.68",
        "Twilight Finger Bone|2548|35|42|53|90.18|6.68",
        "Twilight Finger Bone|2548|35|42|54|80.16|6.68",
        "Twilight Finger Bone|2548|35|43|55|60.12|6.68",
        "Twilight Finger Bone|2548|35|43|56|50.10|6.68",
        "Twilight Finger Bone|2548|35|43|57|40.08|6.68",
    } },
    -- Encroaching Twilight (94672), Riverglades: Carbonite's areas ran
    -- across the river where none of these spawn (user, 2026-11-19: "a
    -- little big and crosses the river", then circled the rest on a
    -- screenshot: the mainland south-east of Sunnyglade). Rebuilt from
    -- QuestieDB's spawns as 1% cells, leaving out everything south-east of
    -- the river line (53, 51) -> (46.5, 58.6) - the screenshot read with
    -- our own place names (Elbrim's Farm, Rog'mar, Sunnyglade, Terral's
    -- Watch) as the scale.
    [94672] = {
        -- Twilight Raider (256952): 211 of 261 spawns.
        [1] = {
            "Twilight Raider|2548|35|50|40|50.10|6.68",
            "Twilight Raider|2548|35|47|41|90.18|6.68",
            "Twilight Raider|2548|35|44|42|120.24|6.68",
            "Twilight Raider|2548|35|39|43|170.34|6.68",
            "Twilight Raider|2548|35|37|44|190.38|6.68",
            "Twilight Raider|2548|35|37|45|190.38|6.68",
            "Twilight Raider|2548|35|37|46|200.40|6.68",
            "Twilight Raider|2548|35|40|47|170.34|6.68",
            "Twilight Raider|2548|35|40|48|170.34|6.68",
            "Twilight Raider|2548|35|41|49|140.28|6.68",
            "Twilight Raider|2548|35|43|50|100.20|6.68",
            "Twilight Raider|2548|35|42|51|110.22|6.68",
            "Twilight Raider|2548|35|42|52|100.20|6.68",
            "Twilight Raider|2548|35|42|53|90.18|6.68",
            "Twilight Raider|2548|35|42|54|80.16|6.68",
            "Twilight Raider|2548|35|44|55|50.10|6.68",
            "Twilight Raider|2548|35|44|56|40.08|6.68",
        },
        -- Twilight Shadowmancer (254560): 138 of 138 spawns.
        [2] = {
            "Twilight Shadowmancer|2548|35|49|41|50.10|6.68",
            "Twilight Shadowmancer|2548|35|45|42|90.18|6.68",
            "Twilight Shadowmancer|2548|35|44|43|100.20|6.68",
            "Twilight Shadowmancer|2548|35|41|44|130.26|6.68",
            "Twilight Shadowmancer|2548|35|41|45|130.26|6.68",
            "Twilight Shadowmancer|2548|35|41|46|130.26|6.68",
            "Twilight Shadowmancer|2548|35|42|47|120.24|6.68",
            "Twilight Shadowmancer|2548|35|42|48|120.24|6.68",
            "Twilight Shadowmancer|2548|35|43|49|100.20|6.68",
            "Twilight Shadowmancer|2548|35|43|50|90.18|6.68",
            "Twilight Shadowmancer|2548|35|42|51|90.18|6.68",
            "Twilight Shadowmancer|2548|35|42|52|90.18|6.68",
            "Twilight Shadowmancer|2548|35|42|53|70.14|6.68",
            "Twilight Shadowmancer|2548|35|42|54|70.14|6.68",
            "Twilight Shadowmancer|2548|35|43|55|60.12|6.68",
            "Twilight Shadowmancer|2548|35|43|56|40.08|6.68",
            "Twilight Shadowmancer|2548|35|43|57|30.06|6.68",
        },
        -- Twilight Neophyte (256798): 200 of 217 spawns.
        [3] = {
            "Twilight Neophyte|2548|35|50|40|50.10|6.68",
            "Twilight Neophyte|2548|35|49|41|70.14|6.68",
            "Twilight Neophyte|2548|35|46|42|100.20|6.68",
            "Twilight Neophyte|2548|35|38|43|180.36|6.68",
            "Twilight Neophyte|2548|35|38|44|180.36|6.68",
            "Twilight Neophyte|2548|35|38|45|200.40|6.68",
            "Twilight Neophyte|2548|35|41|46|170.34|6.68",
            "Twilight Neophyte|2548|35|40|47|180.36|6.68",
            "Twilight Neophyte|2548|35|40|48|150.30|6.68",
            "Twilight Neophyte|2548|35|40|49|150.30|6.68",
            "Twilight Neophyte|2548|35|41|50|120.24|6.68",
            "Twilight Neophyte|2548|35|42|51|110.22|6.68",
            "Twilight Neophyte|2548|35|42|52|100.20|6.68",
            "Twilight Neophyte|2548|35|42|53|90.18|6.68",
            "Twilight Neophyte|2548|35|43|54|70.14|6.68",
            "Twilight Neophyte|2548|35|43|55|60.12|6.68",
            "Twilight Neophyte|2548|35|43|56|50.10|6.68",
            "Twilight Neophyte|2548|35|43|57|40.08|6.68",
        },
    },
    -- Admiral Lamora (95124), Riverglades: Lamora stands on the ship at
    -- 90.5, 29.4 and her loot lies at the bottom of the ship at 90.5, 30.4
    -- (user, in game, 2026-11-19). Carbonite's area spread over the
    -- coast at 87-93, 25-36; QuestieDB has no loot position.
    [95124] = {
        [1] = { "Admiral Lamora|2548|32|90.5|29.4" },
        [2] = { "Lamora's Loot|2548|32|90.5|30.4" },
    },
    -- Paletusk Harvesting (95162, Horde): Chunks of Boar Meat for Na'zok
    -- near Bolder'ok. No source lists what drops them in Riverglades (the
    -- item's drop list is classic boars only); the quest says "Don't
    -- bother with the little ones. There's not enough meat on them yet",
    -- so the grown paletusks. Their herd round Na'zok: QuestieDB's 195
    -- Mature Paletusk (255851) spawns at x 64-88, y 14-38, as 1% cells
    -- (user, 2026-11-19: "showing single pick up locations").
    [95162] = { [1] = {
        "Mature Paletusk|2548|35|75|17|40.08|6.68",
        "Mature Paletusk|2548|35|75|18|80.16|6.68",
        "Mature Paletusk|2548|35|75|19|90.18|6.68",
        "Mature Paletusk|2548|35|75|20|90.18|6.68",
        "Mature Paletusk|2548|35|75|21|90.18|6.68",
        "Mature Paletusk|2548|35|65|22|30.06|6.68",
        "Mature Paletusk|2548|35|75|22|90.18|6.68",
        "Mature Paletusk|2548|35|65|23|30.06|6.68",
        "Mature Paletusk|2548|35|78|23|70.14|6.68",
        "Mature Paletusk|2548|35|64|24|90.18|6.68",
        "Mature Paletusk|2548|35|80|24|50.10|6.68",
        "Mature Paletusk|2548|35|63|25|110.22|6.68",
        "Mature Paletusk|2548|35|79|25|60.12|6.68",
        "Mature Paletusk|2548|35|63|26|110.22|6.68",
        "Mature Paletusk|2548|35|76|26|90.18|6.68",
        "Mature Paletusk|2548|35|63|27|110.22|6.68",
        "Mature Paletusk|2548|35|76|27|90.18|6.68",
        "Mature Paletusk|2548|35|65|28|90.18|6.68",
        "Mature Paletusk|2548|35|76|28|90.18|6.68",
        "Mature Paletusk|2548|35|65|29|90.18|6.68",
        "Mature Paletusk|2548|35|76|29|90.18|6.68",
        "Mature Paletusk|2548|35|65|30|90.18|6.68",
        "Mature Paletusk|2548|35|76|30|60.12|6.68",
        "Mature Paletusk|2548|35|64|31|180.36|6.68",
        "Mature Paletusk|2548|35|64|32|110.22|6.68",
        "Mature Paletusk|2548|35|78|32|40.08|6.68",
        "Mature Paletusk|2548|35|64|33|110.22|6.68",
        "Mature Paletusk|2548|35|78|33|30.06|6.68",
        "Mature Paletusk|2548|35|65|34|100.20|6.68",
        "Mature Paletusk|2548|35|78|34|30.06|6.68",
        "Mature Paletusk|2548|35|68|35|60.12|6.68",
        "Mature Paletusk|2548|35|78|35|30.06|6.68",
        "Mature Paletusk|2548|35|68|36|60.12|6.68",
    } },
    -- A Blast Ye Scurvy Dogs! (95123), Riverglades: the Eastsea Powder Kegs
    -- (object 629451, no spawns in QuestieDB; Carbonite places nothing)
    -- stand round the little docks and buildings on the west shore of the
    -- inlet north of Powderfuse Port (user, 2026-11-19). Wowhead Forever's
    -- 11 pins from the user's screenshot (map flush with its left edge,
    -- checked on Bolder'ok and the Powderfuse wharf; about +-1%).
    [95123] = { [1] = {
        "Eastsea Powder Keg|2548|32|80.09|29.94",
        "Eastsea Powder Keg|2548|32|79.54|30.03",
        "Eastsea Powder Keg|2548|32|78.28|31.03",
        "Eastsea Powder Keg|2548|32|79.07|31.03",
        "Eastsea Powder Keg|2548|32|80.97|32.25",
        "Eastsea Powder Keg|2548|32|78.15|32.78",
        "Eastsea Powder Keg|2548|32|78.80|34.06",
        "Eastsea Powder Keg|2548|32|78.97|35.18",
        "Eastsea Powder Keg|2548|32|79.97|35.60",
        "Eastsea Powder Keg|2548|32|78.65|36.59",
        "Eastsea Powder Keg|2548|32|79.97|36.59",
    } },
    -- Gaseous Gold (96063), Riverglades: Marsh Gas Vials come from
    -- clicking marsh gas vents on the ground in the fields south of
    -- Rog'mar, toward Powderfuse Port (user, in game, 2026-11-19). No
    -- source places the vents, but the user confirmed they spawn across
    -- the larger of the two areas the data gave Ombassa (King of the
    -- Wild Plains): x 56-68, y 44-64.5.
    [96063] = { [1] = {
        "Marsh Gas Vial|2548|35|57.5|44|25.05|3.34",
        "Marsh Gas Vial|2548|35|56.5|44.5|40.08|3.34",
        "Marsh Gas Vial|2548|35|56|45|50.1|3.34",
        "Marsh Gas Vial|2548|35|56.5|45.5|110.22|3.34",
        "Marsh Gas Vial|2548|35|56.5|46|115.23|6.68",
        "Marsh Gas Vial|2548|35|57|47|105.21|3.34",
        "Marsh Gas Vial|2548|35|57|47.5|100.2|3.34",
        "Marsh Gas Vial|2548|35|57.5|48|90.18|3.34",
        "Marsh Gas Vial|2548|35|57|48.5|90.18|10.02",
        "Marsh Gas Vial|2548|35|57|50|85.17|3.34",
        "Marsh Gas Vial|2548|35|56.5|50.5|90.18|20.04",
        "Marsh Gas Vial|2548|35|56|53.5|95.19|6.68",
        "Marsh Gas Vial|2548|35|56|54.5|90.18|13.36",
        "Marsh Gas Vial|2548|35|56|56.5|85.17|10.02",
        "Marsh Gas Vial|2548|35|56|58|80.16|3.34",
        "Marsh Gas Vial|2548|35|56.5|58.5|50.1|3.34",
        "Marsh Gas Vial|2548|35|57|59|40.08|3.34",
        "Marsh Gas Vial|2548|35|57.5|59.5|30.06|3.34",
        "Marsh Gas Vial|2548|35|58|60|25.05|3.34",
        "Marsh Gas Vial|2548|35|58.5|60.5|20.04|10.02",
        "Marsh Gas Vial|2548|35|58|62|25.05|3.34",
        "Marsh Gas Vial|2548|35|58|62.5|20.04|13.36",
    } },
    -- King of the Wild Plains (95986 Alliance, 96105 Horde): Ombassa is
    -- summoned with the Tallstrider Call (Wowhead Forever objective text)
    -- at one of four spots east of the lake south of Rog'mar. Pins read
    -- off Wowhead's map; 61.3, 54.3 is the user's copied coordinate
    -- (2026-11-19). The data's own area covered the whole lion plain.
    [95986] = { [1] = {
        "Ombassa's Hide|2548|32|59.3|53.5",
        "Ombassa's Hide|2548|32|59.4|54.6",
        "Ombassa's Hide|2548|32|61.3|54.3",
        "Ombassa's Hide|2548|32|62.4|52.2",
    } },
    [96105] = { [1] = {
        "Ombassa's Hide|2548|32|59.3|53.5",
        "Ombassa's Hide|2548|32|59.4|54.6",
        "Ombassa's Hide|2548|32|61.3|54.3",
        "Ombassa's Hide|2548|32|62.4|52.2",
    } },
    -- Fetch 'n' Fletch (95951, Horde, Rog'mar): Wood Bundles are picked
    -- up from Peasant Woodpiles on the ground in Turner's Logging Camp,
    -- then fletched into 20 Makeshift Stickin' Spears (Wowhead Forever:
    -- objective text, no coordinates). The user says the piles lie in the
    -- same area as the mobs that drop the Woodworker's Axe - Borrowed
    -- Blades (93788)'s area, copied here (2026-11-19).
    [95951] = { [1] = {
        "Peasant Woodpile|2548|35|43.5|54|10.02|3.34",
        "Peasant Woodpile|2548|35|43|54.5|20.04|3.34",
        "Peasant Woodpile|2548|35|38|55|20.04|3.34",
        "Peasant Woodpile|2548|35|42.5|55|25.05|3.34",
        "Peasant Woodpile|2548|35|37.5|55.5|75.15|6.68",
        "Peasant Woodpile|2548|35|37|56.5|80.16|3.34",
        "Peasant Woodpile|2548|35|37|57|75.15|6.68",
        "Peasant Woodpile|2548|35|37|58|80.16|3.34",
        "Peasant Woodpile|2548|35|36.5|58.5|85.17|3.34",
        "Peasant Woodpile|2548|35|36|59|90.18|3.34",
        "Peasant Woodpile|2548|35|35.5|59.5|95.19|3.34",
        "Peasant Woodpile|2548|35|35|60|100.2|3.34",
        "Peasant Woodpile|2548|35|34.5|60.5|105.21|6.68",
        "Peasant Woodpile|2548|35|35|61.5|100.2|6.68",
        "Peasant Woodpile|2548|35|35.5|62.5|95.19|6.68",
        "Peasant Woodpile|2548|35|36|63.5|90.18|6.68",
        "Peasant Woodpile|2548|35|36|64.5|85.17|3.34",
        "Peasant Woodpile|2548|35|36|65|90.18|3.34",
        "Peasant Woodpile|2548|35|36.5|65.5|90.18|3.34",
        "Peasant Woodpile|2548|35|36.5|66|100.2|3.34",
        "Peasant Woodpile|2548|35|36.5|66.5|110.22|3.34",
        "Peasant Woodpile|2548|35|36.5|67|115.23|3.34",
        "Peasant Woodpile|2548|35|37|67.5|110.22|6.68",
        "Peasant Woodpile|2548|35|37|68.5|105.21|3.34",
        "Peasant Woodpile|2548|35|37.5|69|100.2|3.34",
        "Peasant Woodpile|2548|35|37.5|69.5|95.19|3.34",
        "Peasant Woodpile|2548|35|39|70|80.16|3.34",
        "Peasant Woodpile|2548|35|40|70.5|65.13|3.34",
        "Peasant Woodpile|2548|35|41|71|55.11|3.34",
        "Peasant Woodpile|2548|35|41.5|71.5|45.09|3.34",
    } },
    -- Food for the Taking (93787, Horde, Rog'mar): the feed satchels are
    -- picked up all over Meadowsbrook farm, where A Message in Blood
    -- (93786) is done - not one spot (user, in game, 2026-11-19). That
    -- quest's Meadowsbrook Farmhand area, copied: x 40.5-51, y 74-85.5.
    [93787] = { [1] = {
        "Feed Satchel|2548|35|45|74|10.02|3.34",
        "Feed Satchel|2548|35|44|74.5|25.05|3.34",
        "Feed Satchel|2548|35|43|75|40.08|3.34",
        "Feed Satchel|2548|35|42|75.5|55.11|3.34",
        "Feed Satchel|2548|35|41|76|65.13|3.34",
        "Feed Satchel|2548|35|41|76.5|70.14|3.34",
        "Feed Satchel|2548|35|41|77|75.15|3.34",
        "Feed Satchel|2548|35|41.5|77.5|70.14|3.34",
        "Feed Satchel|2548|35|41.5|78|75.15|3.34",
        "Feed Satchel|2548|35|41.5|78.5|80.16|6.68",
        "Feed Satchel|2548|35|41.5|79.5|85.17|3.34",
        "Feed Satchel|2548|35|41.5|80|90.18|3.34",
        "Feed Satchel|2548|35|41|80.5|95.19|3.34",
        "Feed Satchel|2548|35|41|81|100.2|3.34",
        "Feed Satchel|2548|35|40.5|81.5|105.21|10.02",
        "Feed Satchel|2548|35|41|83|100.2|3.34",
        "Feed Satchel|2548|35|42.5|83.5|80.16|3.34",
        "Feed Satchel|2548|35|43.5|84|65.13|3.34",
        "Feed Satchel|2548|35|44|84.5|55.11|3.34",
        "Feed Satchel|2548|35|45|85|10.02|3.34",
    } },
    -- Show Them How It's Done (94483, Horde): the Farholde Scouts only
    -- spawn in two camps between Turner's Logging Camp and Wheeler's
    -- Grange; the data's area ran well past them (user, in game, with the
    -- camps circled on a screenshot, 2026-11-19). Those two outlines,
    -- filled in half-percent strips: about x 43-50, y 62-68 and x 48.5-54,
    -- y 66-73. The data's second area by Farholde Keep (x 64.5-68,
    -- y 77.5-82.5) is kept as it was. Objective 1 (Farholde Priest) is
    -- left alone.
    [94483] = { [2] = {
        "Farholde Scout|2548|35|43.25|62.5|7.51|3.34",
        "Farholde Scout|2548|35|43.25|63|12.52|3.34",
        "Farholde Scout|2548|35|43|63.5|20.04|3.34",
        "Farholde Scout|2548|35|43|64|32.56|3.34",
        "Farholde Scout|2548|35|43|64.5|52.60|3.34",
        "Farholde Scout|2548|35|43|65|62.62|3.34",
        "Farholde Scout|2548|35|43.25|65.5|65.13|3.34",
        "Farholde Scout|2548|35|43.5|66|72.64|3.34",
        "Farholde Scout|2548|35|44|66.5|85.17|3.34",
        "Farholde Scout|2548|35|44.5|67|85.17|3.34",
        "Farholde Scout|2548|35|45|67.5|35.07|3.34",
        "Farholde Scout|2548|35|48.5|67.5|47.59|3.34",
        "Farholde Scout|2548|35|48.5|68|50.10|3.34",
        "Farholde Scout|2548|35|48.5|68.5|50.10|3.34",
        "Farholde Scout|2548|35|48.5|69|52.60|3.34",
        "Farholde Scout|2548|35|48.5|69.5|55.11|3.34",
        "Farholde Scout|2548|35|48.75|70|50.10|3.34",
        "Farholde Scout|2548|35|48.75|70.5|50.10|3.34",
        "Farholde Scout|2548|35|48.75|71|50.10|3.34",
        "Farholde Scout|2548|35|49|71.5|45.09|3.34",
        "Farholde Scout|2548|35|49.25|72|37.57|3.34",
        "Farholde Scout|2548|35|49.5|72.5|32.56|3.34",
        "Farholde Scout|2548|35|51.25|73|10.02|3.34",
        "Farholde Scout|2548|35|65.5|77.5|5.01|3.34",
        "Farholde Scout|2548|35|65|78|25.05|3.34",
        "Farholde Scout|2548|35|64.5|78.5|30.06|3.34",
        "Farholde Scout|2548|35|64.5|79|35.07|13.36",
        "Farholde Scout|2548|35|64.5|81|30.06|3.34",
        "Farholde Scout|2548|35|64.5|81.5|20.04|3.34",
        "Farholde Scout|2548|35|64.5|82|15.03|3.34",
    } },
    -- Unchecked Expansion (95122): both areas ran too far north (user,
    -- 2026-11-19: "a little large particularly on the north side"). The
    -- data's own strips, from y 25.5 down - the tail at y 20.5-25 (and
    -- the bombardiers' patch at 86-91, 22.5-25) is cut.
    [95122] = {
        [1] = {
            "Eastsea Raider|2548|35|79|25.5|125.25|3.34",
            "Eastsea Raider|2548|35|78.5|26|135.27|3.34",
            "Eastsea Raider|2548|35|78|26.5|145.29|3.34",
            "Eastsea Raider|2548|35|77|27|155.31|3.34",
            "Eastsea Raider|2548|35|76|27.5|165.33|3.34",
            "Eastsea Raider|2548|35|75.5|28|170.34|3.34",
            "Eastsea Raider|2548|35|75|28.5|175.35|6.68",
            "Eastsea Raider|2548|35|74.5|29.5|180.36|3.34",
            "Eastsea Raider|2548|35|74.5|30|175.35|3.34",
            "Eastsea Raider|2548|35|74|30.5|180.36|3.34",
            "Eastsea Raider|2548|35|73.5|31|185.37|3.34",
            "Eastsea Raider|2548|35|72.5|31.5|195.39|10.02",
            "Eastsea Raider|2548|35|72.5|33|190.38|10.02",
            "Eastsea Raider|2548|35|72.5|34.5|185.37|3.34",
            "Eastsea Raider|2548|35|73|35|180.36|10.02",
            "Eastsea Raider|2548|35|73.5|36.5|180.36|6.68",
            "Eastsea Raider|2548|35|74|37.5|180.36|16.7",
            "Eastsea Raider|2548|35|74|40|185.37|10.02",
            "Eastsea Raider|2548|35|74|41.5|180.36|3.34",
            "Eastsea Raider|2548|35|74.5|42|55.11|3.34",
            "Eastsea Raider|2548|35|80.5|42|110.22|3.34",
            "Eastsea Raider|2548|35|75.5|42.5|25.05|3.34",
            "Eastsea Raider|2548|35|82|42.5|85.17|3.34",
            "Eastsea Raider|2548|35|83|43|50.1|3.34",
        },
        [2] = {
            "Eastsea Bombardier|2548|35|81|25.5|105.21|3.34",
            "Eastsea Bombardier|2548|35|80|26|120.24|3.34",
            "Eastsea Bombardier|2548|35|79|26.5|40.08|3.34",
            "Eastsea Bombardier|2548|35|84.5|26.5|75.15|3.34",
            "Eastsea Bombardier|2548|35|78|27|45.09|3.34",
            "Eastsea Bombardier|2548|35|85|27|70.14|3.34",
            "Eastsea Bombardier|2548|35|77|27.5|50.1|3.34",
            "Eastsea Bombardier|2548|35|85.5|27.5|65.13|3.34",
            "Eastsea Bombardier|2548|35|76|28|55.11|3.34",
            "Eastsea Bombardier|2548|35|86|28|60.12|3.34",
            "Eastsea Bombardier|2548|35|75.5|28.5|60.12|10.02",
            "Eastsea Bombardier|2548|35|86.5|28.5|55.11|6.68",
            "Eastsea Bombardier|2548|35|87|29.5|50.1|3.34",
            "Eastsea Bombardier|2548|35|75|30|65.13|3.34",
            "Eastsea Bombardier|2548|35|87.5|30|45.09|3.34",
            "Eastsea Bombardier|2548|35|74.5|30.5|70.14|3.34",
            "Eastsea Bombardier|2548|35|87.5|30.5|50.1|3.34",
            "Eastsea Bombardier|2548|35|74|31|75.15|3.34",
            "Eastsea Bombardier|2548|35|88|31|45.09|10.02",
            "Eastsea Bombardier|2548|35|73.5|31.5|80.16|13.36",
            "Eastsea Bombardier|2548|35|88|32.5|40.08|3.34",
            "Eastsea Bombardier|2548|35|88|33|30.06|3.34",
            "Eastsea Bombardier|2548|35|73.5|33.5|85.17|6.68",
            "Eastsea Bombardier|2548|35|88|33.5|15.03|3.34",
            "Eastsea Bombardier|2548|35|73|34.5|90.18|3.34",
            "Eastsea Bombardier|2548|35|72.5|35|95.19|3.34",
            "Eastsea Bombardier|2548|35|72.5|35.5|100.2|3.34",
            "Eastsea Bombardier|2548|35|72|36|105.21|3.34",
            "Eastsea Bombardier|2548|35|71.5|36.5|110.22|3.34",
            "Eastsea Bombardier|2548|35|89.5|36.5|10.02|3.34",
            "Eastsea Bombardier|2548|35|72|37|100.2|6.68",
            "Eastsea Bombardier|2548|35|88.5|37|25.05|3.34",
            "Eastsea Bombardier|2548|35|87|37.5|40.08|3.34",
            "Eastsea Bombardier|2548|35|74|38|80.16|3.34",
            "Eastsea Bombardier|2548|35|87|38|45.09|3.34",
            "Eastsea Bombardier|2548|35|74.5|38.5|70.14|3.34",
            "Eastsea Bombardier|2548|35|87|38.5|50.1|6.68",
            "Eastsea Bombardier|2548|35|75|39|65.13|6.68",
            "Eastsea Bombardier|2548|35|87|39.5|55.11|6.68",
            "Eastsea Bombardier|2548|35|75|40|60.12|3.34",
            "Eastsea Bombardier|2548|35|75.5|40.5|55.11|3.34",
            "Eastsea Bombardier|2548|35|87.5|40.5|55.11|3.34",
            "Eastsea Bombardier|2548|35|75.5|41|50.1|3.34",
            "Eastsea Bombardier|2548|35|87|41|60.12|3.34",
            "Eastsea Bombardier|2548|35|75.5|41.5|45.09|3.34",
            "Eastsea Bombardier|2548|35|86.5|41.5|65.13|3.34",
            "Eastsea Bombardier|2548|35|75.5|42|35.07|3.34",
            "Eastsea Bombardier|2548|35|86|42|60.12|3.34",
            "Eastsea Bombardier|2548|35|76|42.5|20.04|3.34",
            "Eastsea Bombardier|2548|35|85.5|42.5|60.12|3.34",
            "Eastsea Bombardier|2548|35|85.5|43|55.11|3.34",
            "Eastsea Bombardier|2548|35|85.5|43.5|45.09|3.34",
            "Eastsea Bombardier|2548|35|86|44|10.02|3.34",
        },
    },
    -- WANTED: Ghostmaw (95991 Alliance, 95992 Horde): he spawns at one of
    -- several spots along the river, from north-east of Rog'mar down
    -- past Sunnyglade to Wheeler's Grange. The data's area covered the
    -- whole plain (user, in game, 2026-11-19). These are Wowhead
    -- Forever's spawn pins, read off its map by eye (about +-0.5%).
    [95991] = { [1] = {
        "Ghostmaw's Fang|2548|32|62.8|36.6",
        "Ghostmaw's Fang|2548|32|64.0|36.0",
        "Ghostmaw's Fang|2548|32|58.7|40.9",
        "Ghostmaw's Fang|2548|32|59.8|41.4",
        "Ghostmaw's Fang|2548|32|61.4|42.1",
        "Ghostmaw's Fang|2548|32|56.3|42.9",
        "Ghostmaw's Fang|2548|32|58.9|43.2",
        "Ghostmaw's Fang|2548|32|51.9|53.2",
        "Ghostmaw's Fang|2548|32|47.4|54.7",
        "Ghostmaw's Fang|2548|32|42.9|62.8",
        "Ghostmaw's Fang|2548|32|42.0|64.9",
        "Ghostmaw's Fang|2548|32|42.2|66.7",
        "Ghostmaw's Fang|2548|32|50.7|67.6",
        "Ghostmaw's Fang|2548|32|52.3|66.4",
        "Ghostmaw's Fang|2548|32|52.7|67.9",
        "Ghostmaw's Fang|2548|32|51.4|74.2",
    } },
    [95992] = { [1] = {
        "Ghostmaw's Fang|2548|32|62.8|36.6",
        "Ghostmaw's Fang|2548|32|64.0|36.0",
        "Ghostmaw's Fang|2548|32|58.7|40.9",
        "Ghostmaw's Fang|2548|32|59.8|41.4",
        "Ghostmaw's Fang|2548|32|61.4|42.1",
        "Ghostmaw's Fang|2548|32|56.3|42.9",
        "Ghostmaw's Fang|2548|32|58.9|43.2",
        "Ghostmaw's Fang|2548|32|51.9|53.2",
        "Ghostmaw's Fang|2548|32|47.4|54.7",
        "Ghostmaw's Fang|2548|32|42.9|62.8",
        "Ghostmaw's Fang|2548|32|42.0|64.9",
        "Ghostmaw's Fang|2548|32|42.2|66.7",
        "Ghostmaw's Fang|2548|32|50.7|67.6",
        "Ghostmaw's Fang|2548|32|52.3|66.4",
        "Ghostmaw's Fang|2548|32|52.7|67.9",
        "Ghostmaw's Fang|2548|32|51.4|74.2",
    } },
}

-- Mana Mania (99258): the heart is thrown into any Unstable Mana Rift, so
-- its objective goes where the rifts are - the same cells as Powering the
-- Pylons' mana orbs (ManualObjectivesByText above). The row's own area
-- was the Nascent Pylon Protectors' QuestieDB spawns round the western
-- pylon, which only appear once the heart is thrown.
do
    local rifts = {}
    for _, e in ipairs(QuestData.ManualObjectivesByText[96018]) do
        if e.match == "coalesced mana" then
            for _, cell in ipairs(e) do rifts[#rifts + 1] = cell end
        end
    end
    QuestData.ManualObjectives[99258] = { [1] = rifts }
    QuestData.ManualQuestItems[99258] = {
        { item = 286647, tip = "Throw it into an Unstable Mana Rift - any of them" },
    }
end

-- Tempered Expectations (96060): the three kinds of wildlife Wowhead
-- Forever lists for it - Blind Screecher (255174), Prowler (255207) and
-- Bear (263681) - from their 1046 QuestieDB spawns in Shen'dralas, as 1%
-- cells with one cell of margin.
QuestData.ManualObjectives[96060] = { [1] = {
        "Shen'dralas wildlife|2652|35|43|30|30.06|6.68",
        "Shen'dralas wildlife|2652|35|42|31|40.08|13.36",
        "Shen'dralas wildlife|2652|35|42|33|50.10|6.68",
        "Shen'dralas wildlife|2652|35|43|34|50.10|20.04",
        "Shen'dralas wildlife|2652|35|44|37|40.08|6.68",
        "Shen'dralas wildlife|2652|35|45|38|30.06|6.68",
        "Shen'dralas wildlife|2652|35|44|39|40.08|6.68",
        "Shen'dralas wildlife|2652|35|35|40|30.06|13.36",
        "Shen'dralas wildlife|2652|35|44|40|50.10|20.04",
        "Shen'dralas wildlife|2652|35|34|42|40.08|6.68",
        "Shen'dralas wildlife|2652|35|33|43|60.12|6.68",
        "Shen'dralas wildlife|2652|35|42|43|70.14|6.68",
        "Shen'dralas wildlife|2652|35|33|44|190.38|13.36",
        "Shen'dralas wildlife|2652|35|58|45|30.06|6.68",
        "Shen'dralas wildlife|2652|35|33|46|220.44|6.68",
        "Shen'dralas wildlife|2652|35|56|46|50.10|6.68",
        "Shen'dralas wildlife|2652|35|33|47|280.56|6.68",
        "Shen'dralas wildlife|2652|35|32|48|280.56|20.04",
        "Shen'dralas wildlife|2652|35|30|51|300.60|6.68",
        "Shen'dralas wildlife|2652|35|29|52|300.60|13.36",
        "Shen'dralas wildlife|2652|35|29|54|50.10|6.68",
        "Shen'dralas wildlife|2652|35|36|54|240.48|13.36",
        "Shen'dralas wildlife|2652|35|29|55|30.06|13.36",
        "Shen'dralas wildlife|2652|35|33|56|270.54|6.68",
        "Shen'dralas wildlife|2652|35|33|57|30.06|6.68",
        "Shen'dralas wildlife|2652|35|38|57|230.46|6.68",
        "Shen'dralas wildlife|2652|35|33|58|80.16|6.68",
        "Shen'dralas wildlife|2652|35|42|58|210.42|6.68",
        "Shen'dralas wildlife|2652|35|33|59|50.10|6.68",
        "Shen'dralas wildlife|2652|35|43|59|200.40|13.36",
        "Shen'dralas wildlife|2652|35|35|60|30.06|6.68",
        "Shen'dralas wildlife|2652|35|43|61|180.36|6.68",
        "Shen'dralas wildlife|2652|35|29|62|30.06|13.36",
        "Shen'dralas wildlife|2652|35|42|62|190.38|6.68",
        "Shen'dralas wildlife|2652|35|41|63|200.40|6.68",
        "Shen'dralas wildlife|2652|35|29|64|50.10|13.36",
        "Shen'dralas wildlife|2652|35|38|64|230.46|6.68",
        "Shen'dralas wildlife|2652|35|37|65|160.32|6.68",
        "Shen'dralas wildlife|2652|35|54|65|70.14|6.68",
        "Shen'dralas wildlife|2652|35|27|66|70.14|6.68",
        "Shen'dralas wildlife|2652|35|37|66|40.08|13.36",
        "Shen'dralas wildlife|2652|35|45|66|60.12|6.68",
        "Shen'dralas wildlife|2652|35|52|66|90.18|6.68",
        "Shen'dralas wildlife|2652|35|27|67|50.10|13.36",
        "Shen'dralas wildlife|2652|35|45|67|40.08|13.36",
        "Shen'dralas wildlife|2652|35|52|67|80.16|6.68",
        "Shen'dralas wildlife|2652|35|38|68|30.06|6.68",
        "Shen'dralas wildlife|2652|35|52|68|60.12|13.36",
        "Shen'dralas wildlife|2652|35|60|68|30.06|6.68",
        "Shen'dralas wildlife|2652|35|29|69|30.06|6.68",
        "Shen'dralas wildlife|2652|35|45|69|30.06|13.36",
        "Shen'dralas wildlife|2652|35|59|69|50.10|6.68",
        "Shen'dralas wildlife|2652|35|53|70|110.22|13.36",
        "Shen'dralas wildlife|2652|35|52|72|120.24|6.68",
        "Shen'dralas wildlife|2652|35|52|73|160.32|6.68",
        "Shen'dralas wildlife|2652|35|51|74|170.34|20.04",
        "Shen'dralas wildlife|2652|35|28|76|30.06|6.68",
        "Shen'dralas wildlife|2652|35|26|77|50.10|13.36",
        "Shen'dralas wildlife|2652|35|52|77|160.32|6.68",
        "Shen'dralas wildlife|2652|35|34|78|30.06|20.04",
        "Shen'dralas wildlife|2652|35|54|78|140.28|6.68",
        "Shen'dralas wildlife|2652|35|26|79|30.06|20.04",
        "Shen'dralas wildlife|2652|35|55|79|110.22|6.68",
        "Shen'dralas wildlife|2652|35|52|80|30.06|6.68",
        "Shen'dralas wildlife|2652|35|58|80|80.16|6.68",
        "Shen'dralas wildlife|2652|35|50|81|70.14|6.68",
        "Shen'dralas wildlife|2652|35|59|81|50.10|6.68",
        "Shen'dralas wildlife|2652|35|50|82|120.24|13.36",
        "Shen'dralas wildlife|2652|35|28|83|30.06|20.04",
        "Shen'dralas wildlife|2652|35|46|84|30.06|6.68",
        "Shen'dralas wildlife|2652|35|50|84|90.18|6.68",
        "Shen'dralas wildlife|2652|35|46|85|110.22|6.68",
        "Shen'dralas wildlife|2652|35|46|86|70.14|6.68",
        "Shen'dralas wildlife|2652|35|54|86|30.06|13.36",
        "Shen'dralas wildlife|2652|35|49|87|40.08|6.68",
} }

-- Khan Hratha (96222): the War Horn Mouthpiece is used to call him out.
QuestData.ManualQuestItems[96222] = {
    { item = 6074, tip = "Use it atop the highest peak in the Valley of Spears (29.6, 52.0) to challenge Khan Hratha" },
}

-- 2026-11-27: the Alliance copies of the Maraudon outer-cave quests.
QuestData.ObjectiveNotes[7041] = QuestData.ObjectiveNotes[7029]
QuestData.ManualObjectivesByText[7041] = QuestData.ManualObjectivesByText[7029]
QuestData.ManualObjectivesByText[7070] = QuestData.ManualObjectivesByText[7068]
