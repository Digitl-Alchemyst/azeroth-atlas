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

---------------------------------------------------------------------------------------
-- The Drowned City (instance 2970), new to WoW Forever. Entrance:
-- underwater in Sunken Hollow, Stranglethorn Vale, about 21.5, 27.8
-- (QuestData.Instances). QuestieDB names every objective (the four
-- Tablets of I'lalai, Var'Taka, Captain Dreadrise, the fetish and idol
-- droppers) but has no spawn for any of them. Quest list and givers:
-- ForeverDungeonJournal (Data/Dungeons.lua, Data/QuestUpdates.lua).
---------------------------------------------------------------------------------------

QuestData.QuestDungeons = {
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
    -- Water - no source places it; by its name, the waters of Earth Song
    -- Falls, Princess Theradras' cave.
    [349] = {
        { match = "earth song water", room = "Earth Song Falls",
          text = "The waters of Earth Song Falls (by the item's name - no data places it)" },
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
}

local DIBBS = "2277|1424|32|50.6|57.1"      -- Loremaster Dibbs, Southshore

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
}

QuestData.ManualEnd = {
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
QuestData.StepQuests = {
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
}

-- Quest id -> "giverId|mapId|32|x|y", REPLACING the row's Start (where
-- ManualStart only fills a missing one) - for pickups the data places
-- wrongly (checked in game).
QuestData.ManualStartOverride = {
    -- Venom Bottles (2933, Horde): the bottles stand on a table at 31, 57
    -- in the Hinterlands; use one to start the quest (user, 2026-11-20).
    -- QuestieDB's object sits at 23.54, 58.80, classic's spot. The chain
    -- runs on to The Spider God in Zul'Farrak.
    [2933] = "142702|1425|32|31.0|57.0",
}

-- Quest id -> a pickup rule in QuestDBRules' Rules format ("s=a,b;n=c";
-- see the key list there), REPLACING the generated one.
QuestData.ManualRules = {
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
    -- Jom-jom's Escape (94556): no lock. The user took it at Jom-jom, in
    -- the Rotflesh Mushroom cave (73.3, 24.8), before Land of Giants
    -- (2026-11-20) - the earlier s=95420 lock came from not finding him.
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
}

-- Quest id -> { { match = lower-case objective text, note = short tag,
-- tip = longer line, hold = true: don't route back to the giver while
-- it's unfinished }, ... } for objectives no data places.
QuestData.ObjectiveNotes = {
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
    [7068] = { { match = "shadowshard fragment", note = "Shadowshard elementals",
                 tip = "Drops from the Shadowshard Rumblers, Smashers and Thunderers in Maraudon's caves" } },
    [7070] = { { match = "shadowshard fragment", note = "Shadowshard elementals",
                 tip = "Drops from the Shadowshard Rumblers, Smashers and Thunderers in Maraudon's caves" } },
    [7029] = { { match = "noxxious scion", note = "orange crystal pool, then the vines",
                 tip = "Fill the vial at the orange crystal pool, then use it on the Vylestem Vines to bring out the Scions" } },
    [7041] = { { match = "noxxious scion", note = "orange crystal pool, then the vines",
                 tip = "Fill the vial at the orange crystal pool, then use it on the Vylestem Vines to bring out the Scions" } },
    [96776] = { { match = "an'she", note = "inside Maraudon - not placed yet",
                  tip = "No data places An'she's Radiance inside Maraudon yet" } },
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
-- used (no "Use:" line), tip = a line for the button's tooltip }.
QuestData.ManualQuestItems = {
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
    -- Bring Me His Head (94768 Horde, 94890 Alliance) and Death to the
    -- Executioner (95433), Riverglades: each target spawns at one spot
    -- and stays there (user, 2026-11-22) - Kilgar at 26.0, 44.0 and
    -- Executioner Mog, who carries the Executioner's Mace, at 29.9, 41.7.
    -- The data spread both over the whole ogre camp.
    [94768] = { [1] = { "Kilgar's Head|2548|32|26.0|44.0" } },
    [94890] = { [1] = { "Kilgar's Head|2548|32|26.0|44.0" } },
    [95433] = { [1] = { "Executioner's Mace|2548|32|29.9|41.7" } },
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
