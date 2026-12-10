---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/Data/DungeonExtraPins.lua
--
-- HAND-KEPT - nothing generates this file. Bosses, quest givers and quest
-- spots for dungeon levels drawn from the game's own maps, where Leatrix's
-- pins and our Forever Dungeon Journal snapshot have none: summoned bosses,
-- rares, quest NPCs and the objects a quest loots or uses. Read by
-- Map/DungeonPins.lua (collect).
--
-- Keyed by the level's game map id (uiMapID), or a tile level's id for
-- Upper Blackrock Spire (1002295-1002297, Map/Data/DungeonRoomData.lua's
-- TileFloors). x, y: 0-1 on that map.
--   bosses = { { name, x, y, npcID, displayID, level, rare, note }, ... }
--       added beside the level's own bosses (skipped when one has the name)
--   notes  = { [boss name] = "a line for its tooltip" }   for the level's own bosses
--   drop   = { [boss name] = true }       Leatrix bosses taken off this level (wrong level)
--   moved  = { [boss name] = { x, y } }   Leatrix bosses put somewhere else on it
--   entrance = { x, y }                   where Leatrix has no entrance pin for the level
--   raidEntrances = { { x, y, name, note }, ... }   a raid's way in from inside the dungeon
-- Or keyed by a shipped picture's pinKey ("Scholomance (Atlas)"; Map/
-- MinimapEngine.lua BUNDLED_ART), in that picture's 0-1. raidEntrances also
-- take Leatrix's key for Forever Dungeon Journal's picture of a Forever
-- dungeon's level ("2974_6": Blackmaw Hold's sixth).
--   quests = { { x, y, note, spots = { { name, quests = { { id, name, faction,
--       acts = { "start" / "end" / "loot" / "use" }, item, itemName } } } } } }
--       Map/DungeonPins.lua EXTRA_QUEST_PINS' shape, without `floor`
--
-- Sources:
--   vmangos  spawn spots from the vmangos world database (github.com/vmangos/core,
--            db_latest), turned into map positions with the game's UiMapAssignment
--            bounds (wago.tools, wow_classic 5.5.4); they match Leatrix's pins to
--            about 0.01 on these maps. Which level a spot is on: its height against
--            the bosses Leatrix puts on each level. displayIDs and levels: its
--            creature_template.
--   FDJ      Forever Dungeon Journal 3.0.2 (installed 2026-12-07), newer than our
--            snapshot: its Lower Blackrock Spire bosses (levels 1-6 = maps 253,
--            252, 251, 250, 254, 255), Stratholme's Crimson Hammersmith, the
--            Rugged Traveler in Blackrock Depths.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas

AzerothAtlas.DungeonExtraPins = {
    ------------------------------------------------------------------ Blackrock Depths
    -- The Grim Guzzler level (243).
    [243] = {
        notes = {
            -- warcraft.wiki.gg (Hurley Blackbreath) and guides; vmangos has the
            -- three Thunderbrew Lager Kegs at 0.478, 0.583.
            ["Hurley Blackbreath"] = "Comes out when you break the three Thunderbrew Lager kegs in the Grim Guzzler's side room",
            ["Plugger Spazzring"] = "Sells Dark Iron Ale Mugs (Rocknot's Ale)",
        },
        quests = {
            -- vmangos: Private Rocknot at the Grim Guzzler's bar.
            { x = 0.511, y = 0.606, spots = {
                { name = "Private Rocknot", quests = {
                    { id = 4295, name = "Rocknot's Ale", acts = { "start", "end" } },
                } },
            } },
            -- vmangos: Princess Moira beside the Emperor's throne.
            { x = 0.931, y = 0.130, note = "Beside Emperor Dagran Thaurissan's throne",
              spots = {
                { name = "Princess Moira Bronzebeard", quests = {
                    { id = 4003, name = "The Royal Rescue", faction = "Horde", acts = { "end" } },
                    { id = 4004, name = "The Princess Saved?", faction = "Horde", acts = { "start" } },
                    { id = 4362, name = "The Fate of the Kingdom", faction = "Alliance", acts = { "end" } },
                    { id = 4363, name = "The Princess's Surprise", faction = "Alliance", acts = { "start" } },
                } },
            } },
            -- FDJ 3.0.2 (MAP_QUEST_PINS and its note on Ever After): on a hidden ledge
            -- above the lava, off the bridge just east of the Ring of Law.
            { x = 0.558, y = 0.781,
              note = "On a hidden ledge above the lava: from the bridge east of the Ring of Law, jump down from the railing by the small brazier and follow the wall. The ledge's door leads above Lord Incendius - no way back",
              spots = {
                { name = "Rugged Traveler", quests = {
                    { id = 82062, name = "Ever After", acts = { "start", "end" } },
                } },
            } },
        },
    },

    ------------------------------------------------------------ Lower Blackrock Spire
    -- 250: War Master Voone's level.
    [250] = {
        bosses = {
            -- vmangos summons him on Voone's own spot (0.525, 0.542); FDJ's pin,
            -- just south of it, keeps the two apart.
            { name = "Mor Grayhoof", x = 0.525, y = 0.600, npcID = 16080, displayID = 15997, level = 60,
              note = "Summoned in War Master Voone's room for the Tier 0.5 set quests - not there otherwise" },
        },
        quests = {
            -- vmangos: by Voone.
            { x = 0.538, y = 0.534, spots = {
                { name = "Sixth Mosh'aru Tablet", quests = {
                    { id = 4788, name = "The Final Tablets", acts = { "loot" }, item = 12741, itemName = "Sixth Mosh'aru Tablet" },
                } },
            } },
            -- vmangos: one of the four spots the documents appear at, each by a
            -- general (or Urok); which one is random.
            { x = 0.516, y = 0.536, note = "One of four spots the documents can be (random): by Voone, Omokk, Wyrmthalak or Urok's Tribute Pile",
              spots = {
                { name = "Inconspicuous Documents", quests = {
                    { id = 4903, name = "Warlord's Command", faction = "Horde", acts = { "loot" }, item = 12562, itemName = "Important Blackrock Documents" },
                } },
            } },
            -- vmangos: the Human Remains and the gauntlets beside them, at the
            -- bottom of the spire (below Voone's height).
            { x = 0.420, y = 0.547, note = "Down at the bottom, below Highlord Omokk's camp",
              spots = {
                { name = "Human Remains", quests = {
                    { id = 5103, name = "Hot Fiery Death", acts = { "start" } },
                } },
                { name = "Unfired Plate Gauntlets", quests = {
                    { id = 5124, name = "Fiery Plate Gauntlets", acts = { "loot" }, item = 12812, itemName = "Unfired Plate Gauntlets" },
                } },
            } },
        },
    },
    -- 251: Shadow Hunter Vosh'gajin's and Mother Smolderweb's level.
    [251] = {
        bosses = {
            { name = "Bannok Grimaxe", x = 0.525, y = 0.752, npcID = 9596, displayID = 9668, level = 59, rare = true,
              note = "Rare: not always up" },
        },
        quests = {
            -- vmangos.
            { x = 0.636, y = 0.524, spots = {
                { name = "Bijou", quests = {
                    { id = 4981, name = "Operative Bijou", faction = "Horde", acts = { "end" } },
                    { id = 4982, name = "Bijou's Belongings", faction = "Horde", acts = { "start", "end" } },
                    { id = 4983, name = "Bijou's Reconnaissance Report", faction = "Horde", acts = { "start" } },
                    { id = 5001, name = "Bijou's Belongings", faction = "Alliance", acts = { "start", "end" } },
                    { id = 5002, name = "Message to Maxwell", faction = "Alliance", acts = { "start" } },
                } },
            } },
            -- vmangos: by Vosh'gajin.
            { x = 0.556, y = 0.732, spots = {
                { name = "Fifth Mosh'aru Tablet", quests = {
                    { id = 4788, name = "The Final Tablets", acts = { "loot" }, item = 12740, itemName = "Fifth Mosh'aru Tablet" },
                } },
            } },
        },
    },
    -- 252: Highlord Omokk's level.
    [252] = {
        bosses = {
            { name = "Spirestone Butcher", x = 0.499, y = 0.582, npcID = 9219, displayID = 11574, level = 57, rare = true,
              note = "Rare: not always up" },
            { name = "Spirestone Battle Lord", x = 0.356, y = 0.576, npcID = 9218, displayID = 11576, level = 58, rare = true,
              note = "Rare: not always up" },
            { name = "Spirestone Lord Magus", x = 0.378, y = 0.632, npcID = 9217, displayID = 11578, level = 58, rare = true,
              note = "Rare: not always up" },
        },
        quests = {
            -- vmangos (Warosh <The Cursed>).
            { x = 0.515, y = 0.435, spots = {
                { name = "Warosh", quests = {
                    { id = 4867, name = "Urok Doomhowl", acts = { "start", "end" } },
                } },
            } },
            { x = 0.349, y = 0.546, note = "One of four spots the documents can be (random): by Voone, Omokk, Wyrmthalak or Urok's Tribute Pile",
              spots = {
                { name = "Inconspicuous Documents", quests = {
                    { id = 4903, name = "Warlord's Command", faction = "Horde", acts = { "loot" }, item = 12562, itemName = "Important Blackrock Documents" },
                } },
            } },
        },
    },
    -- 253: Urok Doomhowl's level, the one you come in on. Entrance: the
    -- portal the map draws in the Hall of Blackhand, as the user placed it in
    -- game (2026-12-08); Leatrix has none for Lower Blackrock Spire. (vmangos'
    -- areatrigger 1468 lands you by the alcove on the west wall, 0.268, 0.382,
    -- which isn't where Forever's portal is.) Map/DungeonRooms.lua ROOM_MOVED
    -- puts the entrance room, and so the green "you", on the same spot.
    [253] = {
        entrance = { x = 0.369, y = 0.420 },
        bosses = {
            { name = "Burning Felguard", x = 0.520, y = 0.345, npcID = 10263, displayID = 5047, level = 57, rare = true,
              note = "Rare: not always up" },
        },
        notes = {
            ["Urok Doomhowl"] = "Called by Omokk's Head on the Roughshod Pike, set on Urok's Tribute Pile (Warosh's Scroll)",
        },
        quests = {
            { x = 0.453, y = 0.533, note = "One of four spots the documents can be (random): by Voone, Omokk, Wyrmthalak or Urok's Tribute Pile",
              spots = {
                { name = "Inconspicuous Documents", quests = {
                    { id = 4903, name = "Warlord's Command", faction = "Horde", acts = { "loot" }, item = 12562, itemName = "Important Blackrock Documents" },
                } },
            } },
        },
    },
    -- 254: Halycon's level.
    [254] = {
        quests = {
            -- vmangos: the Scarshield Infiltrator, who turns out to be Vaelan.
            { x = 0.463, y = 0.418, note = "The Scarshield Infiltrator: talk to him and he turns out to be Vaelan",
              spots = {
                { name = "Vaelan", quests = {
                    { id = 4742, name = "Seal of Ascension", acts = { "start", "end" } },
                    { id = 4743, name = "Seal of Ascension", acts = { "start", "end" } },
                } },
            } },
        },
    },
    -- 255: Overlord Wyrmthalak's level.
    [255] = {
        bosses = {
            { name = "Ghok Bashguud", x = 0.358, y = 0.600, npcID = 9718, displayID = 11809, level = 59, rare = true,
              note = "Rare: not always up" },
        },
        quests = {
            { x = 0.567, y = 0.542, note = "One of four spots the documents can be (random): by Voone, Omokk, Wyrmthalak or Urok's Tribute Pile",
              spots = {
                { name = "Inconspicuous Documents", quests = {
                    { id = 4903, name = "Warlord's Command", faction = "Horde", acts = { "loot" }, item = 12562, itemName = "Important Blackrock Documents" },
                } },
            } },
        },
    },

    ------------------------------------------------------------ Upper Blackrock Spire
    -- Drawn from the game's old map tiles in Blackrock Spire's frame (map 250):
    -- vmangos spots, the level by its room (Map/Data/DungeonRoomData.lua).
    -- 1002295: Dragonspire Hall.
    [1002295] = {
        bosses = {
            { name = "Goraluk Anvilcrack", x = 0.286, y = 0.265, npcID = 10899, displayID = 10222, level = 61,
              note = "The Demon Forge: use the Blood Stained Pike on him as he dies" },
            { name = "Jed Runewatcher", x = 0.303, y = 0.255, npcID = 10509, displayID = 9686, level = 59, rare = true,
              note = "Rare: not always up" },
        },
        quests = {
            -- vmangos has it at 0.283, 0.266, under Goraluk's pin: drawn just south.
            { x = 0.283, y = 0.280, spots = {
                { name = "Unforged Runic Breastplate", quests = {
                    { id = 5127, name = "The Demon Forge", acts = { "loot" }, item = 12806, itemName = "Unforged Rune Covered Breastplate" },
                } },
            } },
        },
    },
    -- 1002296: Hall of Binding and the Rookery.
    [1002296] = {
        bosses = {
            { name = "Pyroguard Emberseer", x = 0.303, y = 0.271, npcID = 9816, displayID = 2172, level = 60 },
            { name = "Solakar Flamewreath", x = 0.389, y = 0.386, npcID = 10264, displayID = 9581, level = 60,
              note = "Comes when you touch Father Flame in the Rookery: hold off the dragonkin waves first" },
        },
        quests = {
            { x = 0.347, y = 0.401, spots = {
                { name = "Doomrigger's Coffer", quests = {
                    { id = 4764, name = "Doomrigger's Clasp", faction = "Alliance", acts = { "loot" }, item = 12352, itemName = "Doomrigger's Clasp" },
                } },
            } },
            { x = 0.328, y = 0.404, spots = {
                { name = "Darkstone Tablet", quests = {
                    { id = 4768, name = "The Darkstone Tablet", faction = "Horde", acts = { "loot" }, item = 12358, itemName = "Darkstone Tablet" },
                } },
            } },
        },
    },
    -- 1002297: Blackrock Stadium, the Furnace and the Spire Throne.
    [1002297] = {
        bosses = {
            { name = "Warchief Rend Blackhand", x = 0.512, y = 0.245, npcID = 10429, displayID = 9778, level = 62,
              note = "Comes down to the arena on Gyth after the waves" },
            -- No spawn in vmangos (the event brings him): the arena's middle
            -- (Map/Data/DungeonRoomData.lua), beside Rend's pin.
            { name = "Gyth", x = 0.475, y = 0.215, npcID = 10339, displayID = 9806, level = 62,
              note = "Rend's black dragon: comes into the arena with Rend on his back after the waves" },
            { name = "The Beast", x = 0.648, y = 0.305, npcID = 10430, displayID = 10193, level = 62 },
            -- vmangos: where the brazier summons him.
            { name = "Lord Valthalak", x = 0.615, y = 0.426, npcID = 16042, displayID = 14308, level = 63,
              note = "Summoned for the Tier 0.5 set quests - not there otherwise" },
            { name = "General Drakkisath", x = 0.334, y = 0.453, npcID = 10363, displayID = 10115, level = 62 },
        },
        quests = {
            -- vmangos.
            { x = 0.486, y = 0.396, spots = {
                { name = "Awbee", quests = {
                    { id = 5160, name = "The Matron Protectorate", acts = { "start" } },
                } },
            } },
            -- Finkle comes out of The Beast when it's skinned (FDJ, warcraft.wiki.gg):
            -- drawn just beside The Beast's pin.
            { x = 0.660, y = 0.320, note = "Skin The Beast: Finkle Einhorn comes out of it",
              spots = {
                { name = "Finkle Einhorn", quests = {
                    { id = 5047, name = "Finkle Einhorn, At Your Service!", acts = { "start" } },
                } },
            } },
        },
    },

    ---------------------------------------------------------------------- Stratholme
    -- 317: the Main Gate side.
    [317] = {
        bosses = {
            -- FDJ (Stratholme: Living); vmangos has the Blacksmithing Plans that
            -- call him at 0.125, 0.476.
            { name = "Crimson Hammersmith", x = 0.127, y = 0.483, npcID = 11120, displayID = 10637, level = 60,
              note = "Comes when you touch the Blacksmithing Plans in the smithy" },
            -- vmangos: no spawn of his own; the Premium Siabi Tobacco box in his
            -- shop on King's Square, 0.536, 0.699, calls him.
            { name = "Fras Siabi", x = 0.536, y = 0.699, npcID = 11058, displayID = 10475, level = 61,
              note = "Comes when you open the Premium Siabi Tobacco box in his shop" },
        },
    },
    -- 318: the Service Gate side.
    [318] = {
        bosses = {
            -- vmangos: the Blacksmithing Plans that call him, right of the stairs
            -- up to Baroness Anastari's ziggurat (FDJ's loot note).
            { name = "Black Guard Swordsmith", x = 0.727, y = 0.524, npcID = 11121, displayID = 775, level = 61,
              note = "Comes when you touch the Blacksmithing Plans right of the stairs up to Baroness Anastari's ziggurat" },
        },
    },

    ---------------------------------------------------------------------- Scholomance
    -- WoW Forever's client draws Scholomance's maps (306-309) with the Mists of
    -- Pandaria redesign's art, so the map shows Leatrix Maps' classic levels when
    -- it's installed (drawn in 306-309's frame: these keys) or else Atlas's
    -- classic picture, all floors on one level ("Scholomance (Atlas)").
    -- Map/MinimapEngine.lua CUSTOM_ART / BUNDLED_ART.
    -- The deeds: vmangos' gameobjects 176484-176487, matching the players' notes
    -- the user gave (2026-12-07): Southshore "in the very back of the first
    -- room ... hidden behind those bookshelves", Tarren Mill "on a table to the
    -- right of the doors leading into the dragon whelpling room", Brill "along
    -- the wall in Ras Frostwhisper's room ... on the bench", Caer Darrow "in the
    -- room where Lord Alexei Barov is".
    -- 306: The Reliquary.
    [306] = {
        quests = {
            { x = 0.845, y = 0.441, note = "At the very back (east end) of the Reliquary, the first big room, behind the bookshelves in its northeast corner",
              spots = {
                { name = "The Deed to Southshore", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13450, itemName = "The Deed to Southshore" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13450, itemName = "The Deed to Southshore" },
                } },
            } },
        },
    },

    -- 307: Chamber of Summoning. Leatrix has Jandice Barov here and Marduk
    -- Blackpool and Vectus on 308, which is the wrong way round: vmangos spawns
    -- Marduk and Vectus here (z 105, in the Viewing Room; Dawn's Gambit: "Place
    -- Dawn's Gambit in the Viewing Room ... Defeat Vectus"), as do FDJ and Atlas
    -- (6), and Jandice on 308 (z 96, Rattlegore's height) in the alcove of the
    -- room of pillars (Atlas: 3).
    [307] = {
        drop = { ["Jandice Barov"] = true },
        bosses = {
            { name = "Marduk Blackpool", x = 0.444, y = 0.639, npcID = 10433, displayID = 10248, level = 58 },
            { name = "Vectus", x = 0.482, y = 0.662, npcID = 10432, displayID = 2606, level = 60,
              note = "Dawn's Gambit: place it in this room, then defeat him" },
        },
        quests = {
            { x = 0.335, y = 0.552, note = "On a table just right of the doors into the whelp room (the upper Great Ossuary), in the hall before it",
              spots = {
                { name = "The Deed to Tarren Mill", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13451, itemName = "The Deed to Tarren Mill" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13451, itemName = "The Deed to Tarren Mill" },
                } },
            } },
        },
    },

    -- 308: Rattlegore's level. Darkmaster Gandling: FDJ and Atlas (14) put him in
    -- the Headmaster's Study beside Alexei, Illucia and the Ravenian (309);
    -- Leatrix in the one on this level.
    [308] = {
        drop = { ["Marduk Blackpool"] = true, ["Vectus"] = true, ["Darkmaster Gandling"] = true },
        bosses = {
            { name = "Jandice Barov", x = 0.543, y = 0.144, npcID = 10503, displayID = 11073, level = 61 },
            -- The Darkreaver quests: "Use the Divination Scryer in the heart of the
            -- Great Ossuary's basement" (quest text): no spawn in vmangos, so the
            -- middle of that room on this level (Map/Data/DungeonRoomData.lua).
            { name = "Death Knight Darkreaver", x = 0.317, y = 0.725, npcID = 14516, displayID = 14591, level = 62,
              note = "Comes when you use the Divination Scryer in the middle of the Great Ossuary and beat the spirits it calls" },
        },
    },

    -- 309: Ras Frostwhisper's level.
    [309] = {
        bosses = {
            { name = "Darkmaster Gandling", x = 0.673, y = 0.302, npcID = 1853, displayID = 11070, level = 61 },
            -- Summoned "in Ras Frostwhisper's room with the Brazier from the
            -- Dungeon Set 2 quests" (FDJ); vmangos' spell focus for it is about
            -- 20 yards north of Ras. Approximate: just north of Ras's pin.
            { name = "Kormok", x = 0.406, y = 0.850, npcID = 16118, displayID = 16020, level = 60,
              note = "Summoned in Ras Frostwhisper's room for the Tier 0.5 set quests - not there otherwise" },
        },
        quests = {
            { x = 0.373, y = 0.859, note = "In Ras Frostwhisper's room, on the bench along the wall at the back, near where Ras stands",
              spots = {
                { name = "The Deed to Brill", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13471, itemName = "The Deed to Brill" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13471, itemName = "The Deed to Brill" },
                } },
            } },
            { x = 0.805, y = 0.272, note = "In Lord Alexei Barov's room, the Barov Family Vault, next to him",
              spots = {
                { name = "The Deed to Caer Darrow", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13448, itemName = "The Deed to Caer Darrow" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13448, itemName = "The Deed to Caer Darrow" },
                } },
            } },
        },
    },

    -- Atlas's classic picture (no Leatrix Maps): every floor on one level. Placed
    -- on Atlas's own numbers for it (Atlas_ClassicWoW's CL_Scholomance legend:
    -- A entrance, 1 Blood Steward + Deed to Southshore, 2 Kirtonos, 3 Jandice,
    -- 4 Deed to Tarren Mill, 5 Rattlegore + Darkreaver, 6 Marduk + Vectus,
    -- 7 Ras + Deed to Brill + Kormok, 8 Malicia, 9 Theolen, 10 Polkelt,
    -- 11 Ravenian, 12 Alexei + Deed to Caer Darrow, 13 Illucia, 14 Gandling).
    -- x, y from its 512x512 pixels: x = (171 + px * 683/512) / 1024, y = py / 512.
    ["Scholomance (Atlas)"] = {
        entrance = { x = 0.329, y = 0.336 },
        bosses = {
            { name = "Kirtonos the Herald", x = 0.358, y = 0.129, npcID = 10506, displayID = 7534, level = 60 },
            { name = "Jandice Barov", x = 0.712, y = 0.156, npcID = 10503, displayID = 11073, level = 61 },
            { name = "Rattlegore", x = 0.261, y = 0.469, npcID = 11622, displayID = 12073, level = 61 },
            { name = "Death Knight Darkreaver", x = 0.282, y = 0.512, npcID = 14516, displayID = 14591, level = 62,
              note = "Comes when you use the Divination Scryer in the middle of the Great Ossuary and beat the spirits it calls" },
            { name = "Marduk Blackpool", x = 0.334, y = 0.484, npcID = 10433, displayID = 10248, level = 58 },
            { name = "Vectus", x = 0.365, y = 0.500, npcID = 10432, displayID = 2606, level = 60,
              note = "Dawn's Gambit: place it in this room, then defeat him" },
            { name = "Ras Frostwhisper", x = 0.295, y = 0.816, npcID = 10508, displayID = 7919, level = 62 },
            { name = "Kormok", x = 0.297, y = 0.781, npcID = 16118, displayID = 16020, level = 60,
              note = "Summoned in Ras Frostwhisper's room for the Tier 0.5 set quests - not there otherwise" },
            { name = "Instructor Malicia", x = 0.472, y = 0.865, npcID = 10505, displayID = 11069, level = 60 },
            { name = "Doctor Theolen Krastinov", x = 0.560, y = 0.709, npcID = 11261, displayID = 10901, level = 60 },
            { name = "Lorekeeper Polkelt", x = 0.467, y = 0.566, npcID = 10901, displayID = 11492, level = 60 },
            { name = "The Ravenian", x = 0.671, y = 0.838, npcID = 10507, displayID = 10433, level = 60 },
            { name = "Lord Alexei Barov", x = 0.770, y = 0.707, npcID = 10504, displayID = 11072, level = 60 },
            { name = "Lady Illucia Barov", x = 0.672, y = 0.527, npcID = 10502, displayID = 11835, level = 60 },
            { name = "Darkmaster Gandling", x = 0.682, y = 0.711, npcID = 1853, displayID = 11070, level = 61 },
        },
        quests = {
            { x = 0.499, y = 0.283, note = "At the very back (east end) of the Reliquary, the first big room, behind the bookshelves in its northeast corner",
              spots = {
                { name = "The Deed to Southshore", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13450, itemName = "The Deed to Southshore" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13450, itemName = "The Deed to Southshore" },
                } },
            } },
            { x = 0.256, y = 0.381, note = "On a table just right of the doors into the whelp room (the upper Great Ossuary), in the hall before it",
              spots = {
                { name = "The Deed to Tarren Mill", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13451, itemName = "The Deed to Tarren Mill" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13451, itemName = "The Deed to Tarren Mill" },
                } },
            } },
            { x = 0.276, y = 0.797, note = "In Ras Frostwhisper's room, on the bench along the wall at the back, near where Ras stands",
              spots = {
                { name = "The Deed to Brill", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13471, itemName = "The Deed to Brill" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13471, itemName = "The Deed to Brill" },
                } },
            } },
            { x = 0.784, y = 0.738, note = "In Lord Alexei Barov's room, the Barov Family Vault, next to him",
              spots = {
                { name = "The Deed to Caer Darrow", quests = {
                    { id = 5341, name = "Barov Family Fortune", faction = "Horde", acts = { "loot" }, item = 13448, itemName = "The Deed to Caer Darrow" },
                    { id = 5343, name = "Barov Family Fortune", faction = "Alliance", acts = { "loot" }, item = 13448, itemName = "The Deed to Caer Darrow" },
                } },
            } },
            { x = 0.239, y = 0.512, note = "The Plagued Hatchlings: the whelp room on the way to Rattlegore (the upper Great Ossuary)",
              spots = {
                { name = "Plagued Hatchling", quests = {
                    { id = 5529, name = "Plagued Hatchlings", acts = { "kill" }, itemName = "Plagued Hatchling" },
                } },
            } },
        },
    },

    --------------------------------------------------------------------- Blackmaw Hold
    -- The last level (Leatrix's "2974_6", Forever Dungeon Journal's picture).
    -- A way into the Barrow Deeps raid, "deep inside the Blackmaw Hold dungeon
    -- in Azshara, right behind the final boss, Varrox Bleakhoof" (the user,
    -- 2026-12-10). Varrox's pin is at 0.638, 0.586, reached from the level
    -- arrow at 0.740, 0.770: this is a little past him, the far side from
    -- the way in - to move once someone stands on it.
    ["2974_6"] = {
        raidEntrances = {
            { x = 0.612, y = 0.537, name = "The Barrow Deeps", note = "Behind Varrox Bleakhoof" },
        },
    },

    ------------------------------------------------------------------------ Dire Maul
    -- 235: Gordok Commons (North).
    [235] = {
        quests = {
            -- vmangos.
            { x = 0.265, y = 0.578, spots = {
                { name = "Broken Trap", quests = {
                    { id = 1193, name = "A Broken Trap", acts = { "start", "end" } },
                } },
            } },
            { x = 0.620, y = 0.657, note = "After King Gordok falls with his guards alive: you're the new king",
              spots = {
                { name = "Stomper Kreeg", quests = {
                    { id = 5528, name = "The Gordok Taste Test", acts = { "start", "end" } },
                } },
            } },
            { x = 0.335, y = 0.490, note = "After King Gordok falls with his guards alive: you're the new king",
              spots = {
                { name = "Captain Kromcrush", quests = {
                    { id = 7703, name = "Unfinished Gordok Business", acts = { "start", "end" } },
                } },
            } },
        },
    },
    -- 238: the Athenaeum level (West).
    [238] = {
        quests = {
            -- vmangos: by Lorekeeper Lydros.
            { x = 0.726, y = 0.174, spots = {
                { name = "Skeletal Remains of Kariel Winthalus", quests = {
                    { id = 7481, name = "Elven Legends", faction = "Horde", acts = { "use" } },
                    { id = 7482, name = "Elven Legends", faction = "Alliance", acts = { "use" } },
                } },
            } },
            { x = 0.707, y = 0.241, spots = {
                { name = "Treasure of the Shen'dralar", quests = {
                    { id = 7877, name = "The Treasure of the Shen'dralar", acts = { "end" } },
                } },
            } },
        },
    },
}
