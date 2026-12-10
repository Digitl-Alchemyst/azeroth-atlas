# 10. Data, tools, tests and shipping

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

In game, nothing is fetched: there is no network and no file reading. Every fact the addon knows is a Lua table shipped with the addon. About 8.3 MB of the addon is data.

**The shipped tables are the database.** The map's tables were each built once, offline, from the sources below by a one-off import tool in `Tools/one_off_imports/`. The quest tables are **built** by `Tools/quest_db/build.py` from three inputs: the seed (what the import tools made), our hand fixes and what players recorded ([below](#the-quest-database-build)). The game reads `Quest/Data` as it is and never reads a source. An import tool is only run again when a source has a real update worth taking in.

> For a JS developer: the generated `Data/*.lua` files are a big static bundle that's committed to git. `Tools/one_off_imports/` is a set of seed and migration scripts you run by hand. `Tools/quest_db/build.py` is a static site generator for the quest data: seed + hand fixes + recordings in, one finished bundle out, with a `--check` that deploy and release run. Recordings from play are the "analytics" that feed the next release.

## Where everything comes from

```mermaid
flowchart LR
    subgraph Sources
        QDB["QuestieDB 1.1.9<br/>(installed addon)"]
        CQ["Carbonite.Quests<br/>Carbonite map data"]
        FDJ["Forever Dungeon Journal"]
        DGF["Dungeon Questie<br/>(DungeonGuideForever)"]
        LM["Leatrix Maps"]
        GM["GatherMate2 / _Data"]
        VM["vMaNGOS<br/>(classic server DB)"]
        WG["wago.tools<br/>(Forever client tables)"]
        WH["Wowhead Forever<br/>(Playwright)"]
        REC["Recordings<br/>(SavedVariables files)"]
        HAND["You and me<br/>(hand fixes)"]
    end
    subgraph QDBB["Tools/quest_db"]
        S1["seed/: QuestDB1-6, Imported, Extras,<br/>Rules, Chains, Routes, DropRates"]
        S2["seed/: Wowhead (factions),<br/>DungeonQuestsDGF, Caves"]
        FX["fixes/*.toml<br/>each with its reason"]
        RC["recordings/<br/>QuestDBCollected.lua"]
        B["build.py"]
    end
    subgraph Quest["Quest/Data"]
        Q1["QuestDB1-6, Extras, Rules, Routes,<br/>Chains, DropRates, Steps, Dungeons<br/>(the built quest database)"]
        Q6["DungeonList, DungeonLootData,<br/>DungeonMobData, QuestieObjectiveIds"]
    end
    subgraph Map["Map/Data"]
        M1["NxMapData, ExplorationOverlays,<br/>ZoneNames, Guide*"]
        M2["Gather*.lua, GatherNodeInfo"]
        M3["RareSpawns, CaveMaps,<br/>DungeonRoomData, ZoneArrowAngles"]
        M4["DungeonJournalData, BakedPortraits,<br/>LeatrixDungeonPins, GuideTrainer"]
    end
    CQ --> S1
    QDB --> S1
    WH --> S2
    DGF --> S2
    REC --> RC
    HAND --> FX
    S1 --> B
    S2 --> B
    FX --> B
    RC --> B
    Q6 -->|"read"| B
    B --> Q1
    WG --> Q6
    FDJ --> Q6
    VM --> Q6
    QDB --> Q6
    CQ --> M1
    GM --> M2
    REC --> M2
    QDB --> M3
    VM --> M3
    WG --> M3
    REC --> M3
    FDJ --> M4
    LM --> M4
    CQ --> M4
```

## The data files

### The quest database's inputs (`Tools/quest_db/`, not shipped)

| File | Size | Made by | Holds |
| --- | --- | --- | --- |
| `seed/QuestDB1-6.lua` | 5.1 MB | `gen_quest_data.py` | One row per quest: name, side, level, giver, turn-in, objective areas (Carbonite, gaps from QuestieDB) |
| `seed/QuestDBImported.lua` | 67 KB | `gen_quest_data.py` + `gen_quest_import.py` | Quests Carbonite lacks; Questie's blacklist |
| `seed/QuestDBExtras.lua` | 139 KB | `gen_quest_data.py` | Alternate givers and turn-ins, NPC names, dungeon entrances |
| `seed/QuestDBRules.lua` | 280 KB | `gen_quest_rules.py` (called by `gen_quest_data.py`) | Pickup rules, start items, patrols, quest items |
| `seed/QuestDBChains.lua` | 108 KB | `gen_quest_chains.py` | Chains: "part 2 of 5" |
| `seed/QuestDBRoutes.lua` | 13 KB | `gen_escort_routes.py` (+ `import_escort_paths.py`) | Escort and patrol paths |
| `seed/QuestDBDropRates.lua` | 53 KB | `gen_drop_rates.py` | How often an objective item drops: Wowhead's, then cmangos', refined by players' recordings (rates nothing else has, and Forever's own where it's far off Wowhead) |
| `seed/QuestDBWowhead.lua` | 3 KB | `wowhead_quests.py` → `gen_wowhead_side.py` | Faction per quest, checked on Wowhead |
| `seed/DungeonQuestsDGF.lua` | 31 KB | `import_dgf_quests.py` | Dungeon quest lists, prerequisites, giver pins (Dungeon Questie) |
| `seed/QuestDBCaves.lua` | 6 KB | `gen_cave_insides.py` | Which parts of 119 quests (giver, turn-in, objectives) are done inside a cave ([page 12](12-Cave-Maps.md#which-quests-happen-inside)) |
| `fixes/**/*.toml` | 37 files | **by hand** | Every fix no source gets right, one file per zone or dungeon, each with its reason (`fixes/README.md` lists the fields; [page 7](07-Quest-System.md#who-wins-when-the-data-disagrees)) |
| `recordings/QuestDBCollected.lua` | 186 KB | `import_collected.py` | What players recorded: givers, spots, drops, faction |

### Quest data (`Quest/Data/`, about 6.8 MB)

| File | Size | Made by | Holds |
| --- | --- | --- | --- |
| `QuestDB1-6.lua` | 5.1 MB | `build.py` | One finished row per quest. Loaded a chunk at a time |
| `QuestDBExtras.lua` | 161 KB | `build.py` | NPC names, prerequisites, class quests, more givers and turn-ins, dungeons, Questie's blacklist |
| `QuestDBRules.lua` | 286 KB | `build.py` | Who can take each quest and when (QuestieDB's rules, Wowhead's side folded in), items, patrols, repeatables |
| `QuestDBRoutes.lua`, `QuestDBChains.lua`, `QuestDBDropRates.lua` | 172 KB | `build.py` | Escort routes; chains (generated and hand); drop rates |
| `QuestDBSteps.lua` | 58 KB | `build.py` | How objectives are worked: notes, steps placed by their text, item buttons, map steps, the mobs each objective drops from, who was recorded doing each quest, the parts done inside caves |
| `QuestDBDungeons.lua` | 67 KB | `build.py` | Each Dungeon Journal entry's quests, where they're picked up, unlock chains; quests done in dungeons: the dungeon, boss, rooms, hints and marks |
| `DungeonList.lua` | 17 KB | `gen_dungeon_list.py` | Every dungeon and wing, levels (wago.tools `GroupFinderActivity`) |
| `DungeonLootData.lua` | 443 KB | `import_fdj_loot.py` | Bosses, loot, chains (Forever Dungeon Journal 3.0.5); a boss's `note` and `abilities` filled out by hand from Wowhead (the tool's `FILL`); our key and attunement chain pages, each with the dungeon pages that link to it (the tool's `ATTUNEMENTS`) |
| `RaidData.lua` | 6 KB | by hand | Forever's raids for the Dungeon Journal's Raids tab: size, bosses, ways in, attunement (the game's tables, Forever Dungeon Journal 3.0.4, the user's entrances) |
| `DungeonMobData.lua` | 288 KB | `import_vmangos_mobs.py` | Trash and boss abilities, danger tags (vMaNGOS) |
| `QuestieObjectiveIds.lua` | 76 KB | `gen_questie_objective_ids.py` | Each objective's mob, item or object id in Questie's order, sent to Questie users ([page 11](11-Addon-Messages.md#questie)) |

## The quest database build

```mermaid
flowchart LR
    SEED["seed/<br/>(import tools)"] --> B1
    subgraph Build["Tools/quest_db/build.py"]
        B1["load the seed"] --> B2["apply the hand fixes<br/>(fixes/*.toml, checked first)"]
        B2 --> B3["apply everyone's recordings<br/>(the addon's own code)"]
        B3 --> B4["fold Wowhead's side<br/>into the race masks"]
        B4 --> B5["work out each Dungeon<br/>Journal entry's quests"]
    end
    B5 --> OUT["Quest/Data<br/>(what the game loads)"]
```

- **The same code as the game.** The build runs the addon's own Lua (the catalogue, the collector, the Dungeon Journal's index) inside Python, the same way the tests do, so a fix or a recording means exactly what it would in game. Rows go back to the chunk they came from; the output is the same every time.
- **`python Tools/quest_db/build.py`** checks every fix (known quest, map and instance; the right shape for its field; one entry per quest and field) and rewrites `Quest/Data`. `--check` only says whether `Quest/Data` is up to date: deploy and release run it and refuse a stale database.
- **`--why <questID>`** answers "why is this quest like this?": its seed row, each hand fix with its reason, what the recordings changed, its faction, its chain and where that comes from, and every Dungeon Journal entry that lists it and why.
- **A hand fix** goes in the zone's or dungeon's file in `fixes/`: `[quest.<id>.<field>]` with a `value` and a `why`. The fields are listed in `fixes/README.md`; [page 7](07-Quest-System.md#who-wins-when-the-data-disagrees) shows the order they apply in. Then run the build and commit both.
- **What stays in game**: your own recordings, folded in on top of the database by the same rules the build uses (a spot, giver, dungeon or room it doesn't have yet is added at once; hand fixes still win), and positions your client learned fill gaps. `python Tools/import_collected.py` folds them into the database itself. Everything else is decided by the build.
- `Tools/quest_db/view.py` dumps everything the game's code answers about every quest, for comparing two builds.

### Map data (`Map/Data/`, about 1.4 MB)

| File | Size | Made by | Holds |
| --- | --- | --- | --- |
| `NxMapData.lua`, `ZoneNames.lua` | 112 KB | Ported from Carbonite | Zone and continent catalogue (world space) |
| `ExplorationOverlays.lua` | 43 KB | Ported from Carbonite | Revealed-art pieces per zone |
| `MinimapTiles.lua`, `MinimapRuntime.lua`, `MinimapBindings.lua` | 44 KB | Copied from Carbonite | Ground tiles. Carbonite made them with its own build tool (`build_minimap_tiles.py`), which it never published: our files are a frozen copy, edited by hand if ever needed |
| `AreaLabels.lua` | 37 KB | Copied from Carbonite | Subzone names and positions. Same: made by Carbonite's unpublished `build_area_labels.py` |
| `Guide*.lua` (mailbox, inn, bank, AH, entrances, zone exits) | 22 KB | Ported from Carbonite | Service and travel spots |
| `GuideSpiritHealer.lua` | 9 KB | From Leatrix Maps | Graveyards |
| `GuideTrainer.lua` | 14 KB | `import_carbonite_trainers.py` | Trainers |
| `Gather{Herb,Mining,Fish,Treasure,Other}.lua` | 662 KB | Carbonite, then `merge_gathermate_data.py` | Our gathering database: Carbonite's nodes, GatherMate2_Data's, GatherMate2's and our own recordings, deduplicated ([page 9](09-Map-Content.md#gathering)) |
| `GatherNodeInfo.lua` | 14 KB | Ported from GatherMate2, by hand since | Node names, icons, skills, and which group each is in. Ids from 9201 are ours (Forever nodes GatherMate2 has no id for) |
| `RareSpawns.lua` | 65 KB | `gen_rare_spawns.py` | World rares, spawns, loot |
| `CaveMaps.lua` / `CaveExits.lua` | 10 KB | `gen_cave_maps.py` / learned in play | Caves |
| `CaveMapsBuilt.lua` (+ `Gfx/Caves/`) | 31 KB (+ 5.8 MB of art) | `gen_wmo_cave_maps.py` | Caves Blizzard drew no map for, made from the game's indoor minimap pictures: Shadow Hold, the Shrine of the Deceiver and Irontree Cavern ([page 12](12-Cave-Maps.md)) |
| `CaveDoors.lua` | 3 KB | `gen_cave_insides.py` | Every cave's doorways, from its own model; after the hand-placed and recorded ones |
| `DungeonRoomData.lua` | 39 KB | `gen_dungeon_rooms.py` | Dungeon rooms |
| `LeatrixDungeonPins.lua` | 26 KB | `import_leatrix_dungeon_pins.py` | Classic dungeon map pins |
| `DungeonJournalData.lua` | 275 KB | `import_fdj_snapshot.py` (from `/aatlas fdjsnapshot`) | Forever dungeon maps, pins, journal text |
| `BakedPortraits.lua` | 4 KB | `import_fdj_portraits.py` | Which boss portraits are shipped as images |
| `DungeonExtraPins.lua` | 19 KB | By hand (vMaNGOS spawns, FDJ 3.0.2; sources in its comments) | Bosses, notes and quest spots per dungeon level that neither Leatrix nor the FDJ snapshot has ([page 8](08-Dungeon-Journal.md#the-map-side)) |
| `ZoneArrowAngles.lua` | 7 KB | `gen_zone_arrow_angles.py` | Which way zone-exit arrows point |
| `ZoneLevels.lua` | 4 KB | From Leatrix Maps | Zone level ranges, fishing skill |

## One-off imports and snapshots

`Tools/` holds only what's used all the time: deploy, release, the tests, the quest database build (`quest_db/`), the recording loop (`import_collected.py`, `gen_drop_rates.py`) and the image makers. Every tool that reads an outside source is in **`Tools/one_off_imports/`**: all the `gen_*` and `import_*` tools named in the tables above, `merge_gathermate_data.py`, and these helpers:

| Tool | Does |
| --- | --- |
| `questie_db.py` | Read-only access to QuestieDB's stored data (used by the quest tools, and by `gen_drop_rates.py`) |
| `wago.py` | Reads WoW's own data tables from the wago.tools snapshot (below) |
| `wmo.py` | Reads the game's map tiles (which models are placed where) and cave models (parts, floors, doorways), for the cave tools ([page 12](12-Cave-Maps.md#the-tools)) |
| `wowhead_quests.py` | Reads Wowhead Forever's Quick Facts with a real browser (Playwright). Stops at a CAPTCHA; `--headed` waits for you to solve it |
| `slice_leatrix_sheet.py` | Cuts Leatrix Maps' icon sheet into `Gfx/Themes/Leatrix` |

Where a source is a website, what we took from it is kept in `Tools/one_off_imports/snapshots/`, so those tools rebuild with no download:

| Snapshot | What | Used by |
| --- | --- | --- |
| `wago/wowf-1.60.1.71091/` | WoW Forever's own client tables from wago.tools: zones and their world rectangles (`UiMap`, `UiMapAssignment`), the dungeon finder's dungeons (`GroupFinderActivity`), boss encounters (`DungeonEncounter`), the cave map art files; in `casc/`, raw client files by id (a cave's model and its parts, the map tile it's placed in, its minimap pictures) | `gen_cave_maps.py`, `gen_dungeon_list.py`, `import_escort_paths.py`, `gen_wmo_cave_maps.py`, `gen_cave_insides.py` |
| `wago/wow_classic-5.5.4.71089/` | MoP Classic's map tables: where each cave map lies in the world (Forever's tables don't say), and which model placement each cave is | `gen_cave_maps.py`, `gen_cave_insides.py` |
| `azerothcore/areatrigger_teleport.sql` | Where you land leaving each instance (the cave maps' portal marks) | `gen_cave_maps.py` |
| `azerothcore/spawns.zip` | AzerothCore's creature and object spawns on the two continents, with heights, and its quest triggers | `gen_cave_insides.py` |
| `escort_paths.json` | Escort walks and ambush points from AzerothCore's scripts, and the zone bounds | `gen_escort_routes.py` (made by `import_escort_paths.py`) |
| `wowhead/` | The Wowhead Quick Facts read so far, and the quest ids still to check | `gen_wowhead_side.py` (made by `wowhead_quests.py`) |

wago.tools publishes each game build's own data tables as spreadsheets. It's a reference book, not something the addon talks to. Rebuilding `CaveMaps.lua` and `DungeonList.lua` from the snapshot gives byte-identical files (checked 2026-12-02), so everything we got from it is in. `--download` on those tools fetches the newest build into a new snapshot folder (a resync); `wago.PINNED` names the builds in use.

**The addons the other tools read are saved copies** (`snapshots/addons/<Addon>-<version>.zip`, made by `addon_sources.py`, 2026-12-02): QuestieDB 1.1.9, Questie 12.17.1, Carbonite and Carbonite.Quests v12.1.0-00026, Forever Dungeon Journal 3.0.5 (with its boss portraits; 3.0.1 kept), Dungeon Questie 0.2.9, GatherMate2_Data v42.0, Leatrix Maps 1.60.39 and 1.60.31. Each zip holds just the files the tools open; rebuilt from them, every quest table comes out byte-identical. `--installed` reads the game folder instead, on purpose; `addon_sources.py --save <Addon>` saves an update as a new copy. Not saved: the vMaNGOS database (`gen_rare_spawns.py`, `import_vmangos_mobs.py`), which isn't on this PC.

Hand corrections are safe from every tool: they live in `Tools/quest_db/fixes` and `GatherNodeInfo.lua`, which no tool writes; the quest tools write only into `Tools/quest_db/seed`, and `merge_gathermate_data.py` only ever adds nodes.

## The recording loop

Players improve the data by playing:

```mermaid
sequenceDiagram
    participant You as You or a tester (in game)
    participant Col as Collector addon
    participant SV as SavedVariables (disk)
    participant Py as import_collected.py
    participant Repo as Tools/quest_db<br/>recordings, seed drop rates
    participant Data as Quest/Data

    You->>Col: pick up, kill, loot, hand in
    Col->>Col: giver spots, objective cells,<br/>drop counts, faction
    Col->>SV: written at logout or /reload
    Note over SV: AzerothAtlas_Collector.lua (also AzerothAtlas_Export.lua,<br/>and AzerothAtlas.lua for recordings before 2026-12-02)
    Py->>SV: read (parsed, never run)
    Py->>Py: archive Tools/collected/<source>.json
    Py->>Repo: merge every archive (recordings/QuestDBCollected.lua)
    Py->>Repo: gen_drop_rates.py: recorded drop rates baked in
    Py->>Data: build.py: the quest database rebuilt
    Py->>Py: Docs/CollectedReport.md: what disagrees with the data
    Data-->>You: shipped in the next release
```

The recordings are there to refine the shipped data, so a new player gets what others recorded. The build applies them with the addon's own code: they add objective spots and fill missing givers, but never touch an objective a hand fix describes (an `objectives` fix, a step placed by its text, or a note). Drop rates are baked into the seed's `QuestDBDropRates.lua`: an item nothing else has a rate for gets the recorded one from 5 corpses of the mobs that dropped it, and a Wowhead rate the recordings put 1.5x or more off over 20 corpses is replaced. In game, a player's own drop rates show only for items the shipped table has no rate for (the "~" rate); the import bakes them in. Their spots, givers, dungeons and rooms are folded in at once, as the build does with everyone's.

The report lists what the recordings disagree with, for you to review; what you accept becomes a hand fix in `Tools/quest_db/fixes` (on 2026-12-02 two such review files were applied that way, then deleted).

### The companion addons (`Companion/`)

| Addon | What | Why separate |
| --- | --- | --- |
| **Azeroth Atlas Collector** (`AzerothAtlas_Collector`) | The one quest data recorder. Writes `AzerothAtlas_Collector.lua`, the file `import_collected.py` reads. Azeroth Atlas loads it first (`OptionalDeps`), lends it the map you're on and puts each new recording on the map (`Quest/QuestCollector.lua`) | Like QuestieTrace beside Questie: shipped and installed with the addon, and also runs on its own for testers who can't run the full addon. One copy of the recording code |
| **Azeroth Atlas (export)** (`AzerothAtlas_Export`, load-on-demand) | Only a SavedVariables table | The export lands in a small file of its own, without your settings |

## Tests

`python Tools/tests/run.py` runs the addon's Lua inside Python (the `lupa` library) against fake WoW APIs, then the quest database build's tests and three static checks on the code itself. **1,950 checks pass** as of 2026-12-03.

```mermaid
flowchart LR
    RUN["run.py"] --> H["harness.lua<br/>fake game: UnitRace, C_Map,<br/>frames, events, saved data"]
    H --> UI["ui_mock.lua<br/>fake frames and textures"]
    RUN --> LOAD["load the addon's files<br/>in .toc order"]
    LOAD --> T["test files"]
```

| Test file | Covers |
| --- | --- |
| `quests.lua` | Catalogue, rules, factions, hand fixes, routing, suggestions applied |
| `dungeon_journal.lua` | Index, plan, focus, run recorder parsing, wishlist, rares, Podium, journal pages |
| `dungeon_pins.lua`, `dungeon_maps.lua` | Dungeon pins and floors |
| `collector.lua` | The Collector recording beside the addon, and the addon merging it onto the map |
| `caves.lua`, `battlegrounds.lua` | Cave and battleground maps |
| `gather.lua`, `rare_pins.lua` | Gathering: node names, the Other split (data, saved data, import), GatherMate2 import; rare pins |
| `debug.lua`, `errorlog.lua`, `settings.lua` | Debug mode, error log, settings pages (including the gathering groups' switches and sliders) |
| `standalone.lua` | The Collector on its own, and its hooks |
| `party.lua`, `questie.lua`, `waypoints.lua` | Addon messages: our `Q` and `O`, Questie's format (against bytes Questie wrote), TomTom waypoints; RareScanner's are in `dungeon_journal.lua` ([page 11](11-Addon-Messages.md)) |
| `static_checks.py`: globals | Every file compiled under Lua 5.1 and its bytecode read: no global writes except ours and key bindings, no lower-case global reads that aren't Lua's, WoW's or ours (a missing `local` or a typo). Also notes the room left under Lua's 200-locals limit |
| `static_checks.py`: lookups | Every `Modules.Quest/Map/Settings` name one part looks up is registered by some file, so a rename can't quietly blank a feature |
| `static_checks.py`: quest link | Map code takes quest parts only through `Map/QuestLink.lua`, uses nothing on them it doesn't declare, and every declared member still exists in the quest file that registers the part |
| `quest_db.py` | The quest database build: every fix reads and passes its checks; `Quest/Data` is what the build makes and loads in order; recordings add spots, and a hand fix or a zone note keeps them off; Wowhead's side; blacklist keeps; removed routes; the Dungeon Journal's lists and `journal_add` / `journal_drop`; `--why` |

The static checks exist because Lua has no `ReferenceError`: a misspelled name is just `nil`, and the map tests answer unknown names with a stand-in, so no ordinary test can catch a typo.

They check logic and data, not visuals: what a frame looks like, real game events and combat behaviour can only be checked in game. That's what the [test plan](../Testing/TestPlan.md) is for.

## Deploy and release

```mermaid
flowchart LR
    E["Edit in R:\addons\AzerothAtlas"] --> T["npm test"]
    T --> D["npm run deploy<br/>(game folder mirrors the repo)"]
    D --> RL["/reload in game<br/>(a full restart for new files)"]
    RL --> E
    T --> G["git commit"]
    G --> Z["npm run release<br/>dist/AzerothAtlas-version.zip"]
    Z --> CF["CurseForge"]
```

The scripts live in `Tools/` and run from `package.json` in the addon root. They need Python 3 (and `lupa` for the tests); Node only runs them.

| Command | Script | Does |
| --- | --- | --- |
| `npm test` | `Tools/tests/run.py` | All automated tests |
| `npm run deploy` | `Tools/deploy.py` | Copies what the game loads into `G:\...\AddOns\AzerothAtlas`: only changed files, and removes files no longer in the repo. Installs and updates `AzerothAtlas_Collector`; updates `AzerothAtlas_Export` if it's installed. Says whether `/reload` is enough or new files need a restart |
| `npm run deploy:dry` | `Tools/deploy.py --dry-run` | Lists what deploy would change |
| `npm run release` | `Tools/release.py` | Runs the tests, then builds `dist/AzerothAtlas-<version>.zip` and checks every entry |
| `npm run release:dev` | `Tools/release.py --dev` | A test build named after the commit (`-dev-<commit>`, plus `-dirty` with uncommitted changes) |

Which files ship is decided in one place, `Tools/addon_files.py`, as allow-lists, so deploy and release can't disagree:

| | Game folder (deploy) | Release zip |
| --- | --- | --- |
| `AzerothAtlas.toc`, `Bindings.xml` | yes | yes |
| `Core`, `Compat`, `Locales`, `Util`, `UI`, `Map`, `Quest`, `Settings`, `Libs`, `Gfx`, `Snd` | yes | yes |
| `Docs`, `Screenshots` | no | yes |
| `Companion/AzerothAtlas_Collector` | as its own addon folder, always | as its own top folder |
| `Companion/AzerothAtlas_Export` | as its own addon folder, if installed | as its own top folder |
| `.git`, `.claude`, `Tools`, root notes (`README.md`, `CHANGELOG.md`), `package.json`, `dist/` | no | no |

- **Both check the load list first.** Every file the `.toc` and its `.xml` lists load must be in the set, or nothing is copied or zipped.
- **Both refuse a stale quest database.** If `Quest/Data` isn't what `Tools/quest_db/build.py` makes from the seed, fixes and recordings, nothing is copied or zipped (release checks even with `--skip-tests`). Run the build and commit.
- **A shipped zip is never rebuilt.** `release` stops if `AzerothAtlas-<version>.zip` exists in `dist/` or beside the repo (where zips up to 1.1.1 were kept). Bump `## Version` in `AzerothAtlas.toc` first. It warns if a companion's version or the changelog doesn't match.
- **New files need a full client restart.** `/reload` doesn't pick up files added to the `.toc` or `.xml` lists; deploy lists them when it copies any.
- **Another game folder:** set `AZEROTHATLAS_ADDONS`, or pass `--addons`.
- **Changelog**: work after a release goes under "Unreleased"; a shipped version's section and zip stay as they were.
- **Branches** (cleaned up 2026-12-02): `main` holds everything up to and including 1.1.1 and is on GitHub. Work toward 2.0.0 is on `dev/2.0.0`, also pushed. The old `release/1.1.1` and `dev/quest-data-checks` branches were merged into `main` and deleted. There are no tags.
