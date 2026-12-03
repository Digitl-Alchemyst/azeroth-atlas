<p align="center">
  <img src="Docs/Logo/AzerothAtlas-Logo-512.png" alt="Azeroth Atlas" width="200">
</p>

<h1 align="center">Azeroth Atlas</h1>

<p align="center">
  <b>One map, one minimap, one questing companion and a full dungeon journal, built for WoW Forever.</b>
</p>

Azeroth Atlas replaces the stock map and minimap with a single resizable, zoomable, pannable map window you can pan anywhere. It adds the questing and dungeon tools you'd otherwise need several addons for. It started as a port of Carbonite's map engine and grew from there.

![The big map with quest areas, the Quest List and the tracker](Screenshots/Map%20-%20Quest%20Overlay%20-%20List%20-%20Tracker.jpg)

## Features

**The map**
- One window, two sizes: **M** switches between a small minimap-style window and the big map. Resize from any edge, drag to pan, scroll to zoom.
- Seamless terrain: zone art up close, continent art further out, and the game's detailed minimap tiles when zoomed in.
- 15 map themes, brightness and opacity for every layer, a filter for every icon type, and your own Shift, Ctrl, Alt and middle-click actions.
- Icons for flight masters, inns, mailboxes, banks, trainers, dungeon entrances, portals, boats and zeppelins; rares; party, guild and friends.
- Gathering nodes in three groups, each with its own switch, size, opacity and backdrop: herbs, ore and fishing (only the professions you have, with the skill needed), treasure, and other pick-ups such as Un'Goro dirt piles. Built in, so GatherMate2 isn't needed.
- Maps for the classic dungeons **and** WoW Forever's own new ones, with boss pins, rares, quest spots and automatic level switching.

**Questing**
- Quest tracker with chain parts, dailies, timers and quest-item buttons.
- Quest Journal (**L**) with search, a Party tab and a quest text panel.
- Quest pins and shaded quest areas on the map, including the paths wandering NPCs walk.
- A routing arrow that takes you to the next objective or turn-in, routes through several quests in a row, and uses flight paths, boats and portals.
- `/way` waypoints, with TomTom compatibility.
- Quest data checked against what players actually see on WoW Forever, not just public databases.

**Dungeons**
- A Dungeon Journal (the Quest Journal's second tab): overview, every quest and the chains leading to it, bosses and trash with dangerous abilities flagged, loot with filters and a wanted list, and a log of every run.
- Dungeon mode on the tracker: gather the quests, then follow them in run order inside.
- A live Dungeon Run window: time, XP, kills, gold, loot value, and your wanted gear.
- Rare alerts, in dungeons and optionally in the open world.

<p align="center">
  <img src="Screenshots/Stranglethorn%20Vale%20Map.jpg" alt="Stranglethorn Vale with quest areas and routes" width="49%">
  <img src="Screenshots/Zul%20Farrak%20quest%20hover.gif" alt="Quest details on hover in Zul'Farrak" width="49%">
</p>

## Install

1. Download the latest release zip.
2. Unzip it into `World of Warcraft\_forever_\Interface\AddOns`. You get two folders: `AzerothAtlas` and `AzerothAtlas_Export`.
3. Start the game. No other addons are needed.

`AzerothAtlas_Export` is a small helper that only loads when you export recorded quest data (Settings > Debug). You can leave it enabled.

## Getting started

| Key or command | Does |
| --- | --- |
| **M** | Open the map; press again to switch small and big |
| **L** | Open the Quest Journal; its second tab is the Dungeon Journal |
| `/aatlas settings` | Open the settings |
| `/aatlas` | List every command |
| `/aatlas errors` | Show errors the addon has caught |
| `/aatlas quest dump <questID>` | Everything the addon knows about one quest, for bug reports |
| `/way [zone] x y [note]` | Set a waypoint |

The full command list and feature tour are in [Docs/description.md](Docs/description.md).

## Reporting bugs

Open an issue with a screenshot, and for quest problems paste the output of `/aatlas quest dump <questID>`. `/aatlas errors` lists any Lua errors Azeroth Atlas caught.

## Development

Edit in this repo, then copy the addon into the game to test it. The scripts need Python 3 and, for the tests, the `lupa` package (`pip install lupa`). Node is only used to run them.

| Command | Does |
| --- | --- |
| `npm test` | Runs the automated tests in real Lua 5.1 (logic, data, and static checks for stray globals and broken lookups) |
| `npm run deploy` | Copies what the game loads into the game's AddOns folder; only changed files, and removes files that are gone from the repo. Then `/reload`, or restart the game if it says new files were added |
| `npm run deploy:dry` | Shows what `deploy` would change |
| `npm run release` | Runs the tests and builds `dist/AzerothAtlas-<version>.zip`: the addon, its docs and screenshots, and the export companion. Never rebuilds a version that already has a zip |
| `npm run release:dev` | The same, named after the current commit, for test builds |

The game folder defaults to `G:\World of Warcraft\_forever_\Interface\AddOns`; set `AZEROTHATLAS_ADDONS` to use another. The version comes from `## Version` in `AzerothAtlas.toc`.

**How it works:** start with the [architecture guide](Docs/ARCHITECTURE.md). It explains every part of the addon, written for developers who know JavaScript but not Lua. What's still to test in game is in the [test plan](Docs/Testing/TestPlan.md), and changes are in the [changelog](CHANGELOG.md).

| Folder | What's in it |
| --- | --- |
| `Core/` | Start-up, events, saved data, slash commands, error log |
| `Map/` | The map engine, window, layers and icons; map data in `Map/Data/` |
| `Quest/` | Tracker, journals, quest pins, routing, dungeons; the quest database in `Quest/Data/` (built by `Tools/quest_db/build.py`, never edited by hand) |
| `UI/`, `Settings/` | Window chrome, skins and the settings window |
| `Libs/` | Ace3 libraries |
| `Gfx/`, `Snd/` | Textures and sounds |
| `Companion/` | The Collector (records quest data; installed with the addon) and the export companion |
| `Tools/` | Tests, deploy and release scripts; `Tools/quest_db/` builds the quest database from the imports, the hand fixes (`fixes/`, TOML) and players' recordings; `Tools/one_off_imports/` holds the tools that read other addons and websites, with saved copies of their sources (not shipped) |
| `Docs/` | Architecture guide, test plan, logo |

Work toward 2.0.0 happens on the `dev/2.0.0` branch; `main` holds released versions.

## Credits

Azeroth Atlas builds on the work of these projects:

- [Carbonite](https://www.curseforge.com/wow/addons/carbonite): map engine, window code and quest data (GPL-3.0)
- [Leatrix Maps](https://www.curseforge.com/wow/addons/leatrix-maps) by Leatrix: map themes, dungeon pins and dungeon art, used with the author's permission
- [Forever Dungeon Journal](https://www.curseforge.com/wow/addons/forever-dungeon-journal) by Exehn: dungeon maps, boss and loot data
- [Dungeon Questie (DungeonGuideForever)](https://www.curseforge.com/wow/addons/dungeon-questie) by videocat: dungeon quests and their chains
- [QuestieDB](https://www.curseforge.com/wow/addons/questie): world rare spawn points (GPL-3.0)
- [VMaNGOS](https://github.com/vmangos/core): dungeon mob, ability and drop data (GPL)
- [GatherMate2](https://www.curseforge.com/wow/addons/gathermate2) / [GatherMate2_Data](https://www.curseforge.com/wow/addons/gathermate2_data): gathering node positions and icons (GPL)
- [ForeverDungeonRoutes](https://www.curseforge.com/wow/addons/forever-dungeon-routes) by Checkov23: dungeon room data (MIT)
- [wago.tools](https://wago.tools): WoW Forever's and MoP Classic's own client tables (zone bounds, cave maps, the dungeon list, and the game files our own cave maps are built from)
- [AzerothCore](https://github.com/azerothcore/azerothcore-wotlk): escort paths and instance exits
- [FarmHud](https://www.curseforge.com/wow/addons/farmhud) and [RareScanner](https://www.curseforge.com/wow/addons/rarescanner): ideas for live gathering dots and rare detection
- [Ace3](https://www.curseforge.com/wow/addons/ace3) libraries

Created by Digital Alchemyst ([GitHub](https://github.com/Digitl-Alchemyst)).
