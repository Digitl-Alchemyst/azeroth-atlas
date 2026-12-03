# 10. Data, tools, tests and shipping

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

In game, nothing is fetched: there is no network and no file reading. Every fact the addon knows is a Lua table shipped with the addon. About 8.3 MB of the addon is data.

**The shipped tables are the database.** Each was built once, offline, from the sources below by a one-off import tool in `Tools/one_off_imports/`, and our own corrections live in them (or beside them, in `QuestDBManual.lua`). The game never reads a source. A tool is only run again when a source has a real update worth taking in, or to bake in what players recorded.

> For a JS developer: the generated `Data/*.lua` files are a big static bundle that's committed to git. `Tools/one_off_imports/` is a set of seed and migration scripts you run by hand, not a build step that runs every time. Recordings from play are the "analytics" that feed the next release.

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
        HAND["You and me<br/>(QuestDBManual.lua)"]
    end
    subgraph Quest["Quest/Data"]
        Q1["QuestDB1-6, Extras, Imported, Rules"]
        Q2["Chains, Routes, DropRates"]
        Q3["Wowhead (factions)"]
        Q4["Collected"]
        Q5["Manual"]
        Q6["DungeonList, DungeonLootData,<br/>DungeonQuestsDGF, DungeonMobData"]
    end
    subgraph Map["Map/Data"]
        M1["NxMapData, ExplorationOverlays,<br/>ZoneNames, Guide*"]
        M2["Gather*.lua, GatherNodeInfo"]
        M3["RareSpawns, CaveMaps,<br/>DungeonRoomData, ZoneArrowAngles"]
        M4["DungeonJournalData, BakedPortraits,<br/>LeatrixDungeonPins, GuideTrainer"]
    end
    CQ --> Q1
    QDB --> Q1
    QDB --> Q2
    WH --> Q3
    REC --> Q4
    HAND --> Q5
    WG --> Q6
    FDJ --> Q6
    DGF --> Q6
    VM --> Q6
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

### Quest data (`Quest/Data/`, about 7 MB)

| File | Size | Made by | Holds |
| --- | --- | --- | --- |
| `QuestDB1-6.lua` | 5.1 MB | `gen_quest_data.py` | One row per quest: name, side, level, giver, turn-in, objective areas (Carbonite, gaps from QuestieDB). Loaded a chunk at a time |
| `QuestDBImported.lua` | 67 KB | `gen_quest_data.py` + `gen_quest_import.py` | Quests Carbonite lacks; Questie's blacklist |
| `QuestDBExtras.lua` | 139 KB | `gen_quest_data.py` | Alternate givers and turn-ins, NPC names, dungeon entrances |
| `QuestDBRules.lua` | 280 KB | `gen_quest_rules.py` (called by `gen_quest_data.py`) | Pickup rules, start items, patrols, quest items |
| `QuestDBChains.lua` | 108 KB | `gen_quest_chains.py` | Chains: "part 2 of 5" |
| `QuestDBRoutes.lua` | 13 KB | `gen_escort_routes.py` (+ `import_escort_paths.py`) | Escort and patrol paths |
| `QuestDBDropRates.lua` | 53 KB | `gen_drop_rates.py` | How often an objective item drops: Wowhead's, then cmangos', refined by players' recordings (rates nothing else has, and Forever's own where it's far off Wowhead) |
| `QuestDBWowhead.lua` | 3 KB | `wowhead_quests.py` → `gen_wowhead_side.py` | Faction per quest, checked on Wowhead |
| `QuestDBCollected.lua` | 182 KB | `import_collected.py` | What players recorded: givers, spots, drops, faction |
| `QuestDBManual.lua` | 158 KB | **by hand** | Every fix no source gets right ([page 7](07-Quest-System.md#who-wins-when-the-data-disagrees)) |
| `DungeonList.lua` | 17 KB | `gen_dungeon_list.py` | Every dungeon and wing, levels (wago.tools `GroupFinderActivity`) |
| `DungeonLootData.lua` | 433 KB | `import_fdj_loot.py` | Bosses, loot, chains (Forever Dungeon Journal) |
| `DungeonQuestsDGF.lua` | 31 KB | `import_dgf_quests.py` | Dungeon quest lists, prerequisites, giver pins (Dungeon Questie) |
| `DungeonMobData.lua` | 288 KB | `import_vmangos_mobs.py` | Trash and boss abilities, danger tags (vMaNGOS) |
| `QuestieObjectiveIds.lua` | 76 KB | `gen_questie_objective_ids.py` | Each objective's mob, item or object id in Questie's order, sent to Questie users ([page 11](11-Addon-Messages.md#questie)) |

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
| `DungeonRoomData.lua` | 39 KB | `gen_dungeon_rooms.py` | Dungeon rooms |
| `LeatrixDungeonPins.lua` | 26 KB | `import_leatrix_dungeon_pins.py` | Classic dungeon map pins |
| `DungeonJournalData.lua` | 275 KB | `import_fdj_snapshot.py` (from `/aatlas fdjsnapshot`) | Forever dungeon maps, pins, journal text |
| `BakedPortraits.lua` | 4 KB | `import_fdj_portraits.py` | Which boss portraits are shipped as images |
| `ZoneArrowAngles.lua` | 7 KB | `gen_zone_arrow_angles.py` | Which way zone-exit arrows point |
| `ZoneLevels.lua` | 4 KB | From Leatrix Maps | Zone level ranges, fishing skill |

## One-off imports and snapshots

`Tools/` holds only what's used all the time: deploy, release, the tests, the recording loop (`import_collected.py`, `gen_drop_rates.py`) and the image makers. Every tool that reads an outside source is in **`Tools/one_off_imports/`**: all the `gen_*` and `import_*` tools named in the tables above, `merge_gathermate_data.py`, and these helpers:

| Tool | Does |
| --- | --- |
| `questie_db.py` | Read-only access to QuestieDB's stored data (used by the quest tools, and by `gen_drop_rates.py`) |
| `wago.py` | Reads WoW's own data tables from the wago.tools snapshot (below) |
| `wowhead_quests.py` | Reads Wowhead Forever's Quick Facts with a real browser (Playwright). Stops at a CAPTCHA; `--headed` waits for you to solve it |
| `slice_leatrix_sheet.py` | Cuts Leatrix Maps' icon sheet into `Gfx/Themes/Leatrix` |

Where a source is a website, what we took from it is kept in `Tools/one_off_imports/snapshots/`, so those tools rebuild with no download:

| Snapshot | What | Used by |
| --- | --- | --- |
| `wago/wowf-1.60.1.71091/` | WoW Forever's own client tables from wago.tools: zones and their world rectangles (`UiMap`, `UiMapAssignment`), the dungeon finder's dungeons (`GroupFinderActivity`), boss encounters (`DungeonEncounter`), the cave map art files | `gen_cave_maps.py`, `gen_dungeon_list.py`, `import_escort_paths.py` |
| `wago/wow_classic-5.5.4.71089/` | MoP Classic's map tables: where each cave map lies in the world (Forever's tables don't say) | `gen_cave_maps.py` |
| `azerothcore/areatrigger_teleport.sql` | Where you land leaving each instance (the cave maps' portal marks) | `gen_cave_maps.py` |
| `escort_paths.json` | Escort walks and ambush points from AzerothCore's scripts, and the zone bounds | `gen_escort_routes.py` (made by `import_escort_paths.py`) |
| `wowhead/` | The Wowhead Quick Facts read so far, and the quest ids still to check | `gen_wowhead_side.py` (made by `wowhead_quests.py`) |

wago.tools publishes each game build's own data tables as spreadsheets. It's a reference book, not something the addon talks to. Rebuilding `CaveMaps.lua` and `DungeonList.lua` from the snapshot gives byte-identical files (checked 2026-12-02), so everything we got from it is in. `--download` on those tools fetches the newest build into a new snapshot folder (a resync); `wago.PINNED` names the builds in use.

**The other tools read the addons installed in your game folder** (`G:\World of Warcraft\_forever_\Interface\AddOns`), not copies in this repo: QuestieDB, Carbonite, GatherMate2_Data, Forever Dungeon Journal, Dungeon Questie, Leatrix Maps. Run one only when you mean to take in that addon's update, then check the diff. Hand corrections are safe from them: they live in `QuestDBManual.lua` and `GatherNodeInfo.lua`, which no tool writes, and `merge_gathermate_data.py` only ever adds nodes.

## The recording loop

Players improve the data by playing:

```mermaid
sequenceDiagram
    participant You as You or a tester (in game)
    participant Col as Collector addon
    participant SV as SavedVariables (disk)
    participant Py as import_collected.py
    participant Repo as QuestDBCollected.lua<br/>QuestDBDropRates.lua

    You->>Col: pick up, kill, loot, hand in
    Col->>Col: giver spots, objective cells,<br/>drop counts, faction
    Col->>SV: written at logout or /reload
    Note over SV: AzerothAtlas_Collector.lua (also AzerothAtlas_Export.lua,<br/>and AzerothAtlas.lua for recordings before 2026-12-02)
    Py->>SV: read (parsed, never run)
    Py->>Py: archive Tools/collected/<source>.json
    Py->>Repo: merge every archive
    Py->>Repo: gen_drop_rates.py: recorded drop rates baked in
    Py->>Py: Docs/CollectedReport.md: what disagrees with the data
    Repo-->>You: shipped in the next release
```

The recordings are there to refine the shipped data, so a new player gets what others recorded. Drop rates are baked into `QuestDBDropRates.lua`: an item nothing else has a rate for gets the recorded one from 5 corpses of the mobs that dropped it, and a Wowhead rate the recordings put 1.5x or more off over 20 corpses is replaced. In game, a player's own recordings only fill what the shipped data lacks (the "~" rate); they never overrule it.

The report is where the `QuestDataSuggestions*.md` files came from: recordings that disagree with the data become suggestions for you to review, and accepted ones become `QuestDBManual` entries.

### The companion addons (`Companion/`)

| Addon | What | Why separate |
| --- | --- | --- |
| **Azeroth Atlas Collector** (`AzerothAtlas_Collector`) | The one quest data recorder. Writes `AzerothAtlas_Collector.lua`, the file `import_collected.py` reads. Azeroth Atlas loads it first (`OptionalDeps`), lends it the map you're on and puts each new recording on the map (`Quest/QuestCollector.lua`) | Like QuestieTrace beside Questie: shipped and installed with the addon, and also runs on its own for testers who can't run the full addon. One copy of the recording code |
| **Azeroth Atlas (export)** (`AzerothAtlas_Export`, load-on-demand) | Only a SavedVariables table | The export lands in a small file of its own, without your settings |

## Tests

`python Tools/tests/run.py` runs the addon's Lua inside Python (the `lupa` library) against fake WoW APIs, then two static checks on the code itself. **1,528 checks pass** as of 2026-12-02.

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
- **A shipped zip is never rebuilt.** `release` stops if `AzerothAtlas-<version>.zip` exists in `dist/` or beside the repo (where zips up to 1.1.1 were kept). Bump `## Version` in `AzerothAtlas.toc` first. It warns if a companion's version or the changelog doesn't match.
- **New files need a full client restart.** `/reload` doesn't pick up files added to the `.toc` or `.xml` lists; deploy lists them when it copies any.
- **Another game folder:** set `AZEROTHATLAS_ADDONS`, or pass `--addons`.
- **Changelog**: work after a release goes under "Unreleased"; a shipped version's section and zip stay as they were.
- **Branches** (cleaned up 2026-12-02): `main` holds everything up to and including 1.1.1 and is on GitHub. Work toward 2.0.0 is on `dev/2.0.0`, also pushed. The old `release/1.1.1` and `dev/quest-data-checks` branches were merged into `main` and deleted. There are no tags.
