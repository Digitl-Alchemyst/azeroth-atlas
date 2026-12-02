# 10. Data, tools, tests and shipping

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

In game, nothing is fetched: there is no network and no file reading. Every fact the addon knows is a Lua table built **offline** by the Python scripts in `Tools/` and shipped with the addon. About 8.3 MB of the addon is data.

> For a JS developer: `Tools/` is the build step, the generated `Data/*.lua` files are a big static bundle that's committed to git, and recordings from play are the "analytics" that feed the next build.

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
| `QuestDBDropRates.lua` | 53 KB | `gen_drop_rates.py` | How often an objective item drops |
| `QuestDBWowhead.lua` | 3 KB | `wowhead_quests.py` → `gen_wowhead_side.py` | Faction per quest, checked on Wowhead |
| `QuestDBCollected.lua` | 182 KB | `import_collected.py` | What players recorded: givers, spots, drops, faction |
| `QuestDBManual.lua` | 158 KB | **by hand** | Every fix no source gets right ([page 7](07-Quest-System.md#who-wins-when-the-data-disagrees)) |
| `DungeonList.lua` | 17 KB | `gen_dungeon_list.py` | Every dungeon and wing, levels (wago.tools `GroupFinderActivity`) |
| `DungeonLootData.lua` | 433 KB | `import_fdj_loot.py` | Bosses, loot, chains (Forever Dungeon Journal) |
| `DungeonQuestsDGF.lua` | 31 KB | `import_dgf_quests.py` | Dungeon quest lists, prerequisites, giver pins (Dungeon Questie) |
| `DungeonMobData.lua` | 288 KB | `import_vmangos_mobs.py` | Trash and boss abilities, danger tags (vMaNGOS) |

### Map data (`Map/Data/`, about 1.4 MB)

| File | Size | Made by | Holds |
| --- | --- | --- | --- |
| `NxMapData.lua`, `ZoneNames.lua` | 112 KB | Ported from Carbonite | Zone and continent catalogue (world space) |
| `ExplorationOverlays.lua` | 43 KB | Ported from Carbonite | Revealed-art pieces per zone |
| `MinimapTiles.lua`, `MinimapRuntime.lua`, `MinimapBindings.lua` | 44 KB | `maps/heights/build_minimap_tiles.py` (**not in this repo**) | Ground tiles |
| `AreaLabels.lua` | 37 KB | `maps/labels/build_area_labels.py` (**not in this repo**) | Subzone names and positions |
| `Guide*.lua` (mailbox, inn, bank, AH, entrances, zone exits) | 22 KB | Ported from Carbonite | Service and travel spots |
| `GuideSpiritHealer.lua` | 9 KB | From Leatrix Maps | Graveyards |
| `GuideTrainer.lua` | 14 KB | `import_carbonite_trainers.py` | Trainers |
| `Gather{Herb,Mining,Fish,Treasure}.lua` | 662 KB | Carbonite + `merge_gathermate_data.py` | Gathering nodes |
| `GatherNodeInfo.lua` | 14 KB | Ported from GatherMate2 | Node names, icons, skills |
| `RareSpawns.lua` | 65 KB | `gen_rare_spawns.py` | World rares, spawns, loot |
| `CaveMaps.lua` / `CaveExits.lua` | 10 KB | `gen_cave_maps.py` / learned in play | Caves |
| `DungeonRoomData.lua` | 39 KB | `gen_dungeon_rooms.py` | Dungeon rooms |
| `LeatrixDungeonPins.lua` | 26 KB | `import_leatrix_dungeon_pins.py` | Classic dungeon map pins |
| `DungeonJournalData.lua` | 275 KB | `import_fdj_snapshot.py` (from `/aatlas fdjsnapshot`) | Forever dungeon maps, pins, journal text |
| `BakedPortraits.lua` | 4 KB | `import_fdj_portraits.py` | Which boss portraits are shipped as images |
| `ZoneArrowAngles.lua` | 7 KB | `gen_zone_arrow_angles.py` | Which way zone-exit arrows point |
| `ZoneLevels.lua` | 4 KB | From Leatrix Maps | Zone level ranges, fishing skill |

### Other tools

| Tool | Does |
| --- | --- |
| `questie_db.py` | Read-only access to QuestieDB's stored data (used by the generators) |
| `wowhead_quests.py` | Reads Wowhead Forever's Quick Facts with a real browser (Playwright). Stops at a CAPTCHA; `--headed` waits for you to solve it |
| `make_logo.py`, `make_chain_icon.py`, `make_chat_icon.py`, `make_transport_icons.py`, `slice_leatrix_sheet.py` | Draw or cut images in `Gfx/` |

**The generators read the addons installed in your game folder** (`G:\World of Warcraft\_forever_\Interface\AddOns`), not copies in this repo. Running one after Questie updates changes its output. That's the first risk in the [health check](../ARCHITECTURE.md#health-check).

## The recording loop

Players improve the data by playing:

```mermaid
sequenceDiagram
    participant You as You or a tester (in game)
    participant Col as QuestCollector / Collector addon
    participant SV as SavedVariables (disk)
    participant Py as import_collected.py
    participant Repo as QuestDBCollected.lua

    You->>Col: pick up, kill, loot, hand in
    Col->>Col: giver spots, objective cells,<br/>drop counts, faction
    Col->>SV: written at logout or /reload
    Note over SV: AzerothAtlas.lua, AzerothAtlas_Export.lua,<br/>or AzerothAtlas_Collector.lua
    Py->>SV: read (parsed, never run)
    Py->>Py: archive Tools/collected/<source>.json
    Py->>Repo: merge every archive
    Py->>Py: Docs/CollectedReport.md: what disagrees with the data
    Repo-->>You: shipped in the next release
```

The report is where the `QuestDataSuggestions*.md` files came from: recordings that disagree with the data become suggestions for you to review, and accepted ones become `QuestDBManual` entries.

### The companion addons (`Companion/`)

| Addon | What | Why separate |
| --- | --- | --- |
| **Azeroth Atlas Collector** (`AzerothAtlas_Collector`, 658 lines) | Records quest data with no map and no tracker; turns itself off if Azeroth Atlas is running | For testers who don't want the full addon. Shares recording code with `QuestCollector.lua` **by copy** |
| **Azeroth Atlas (export)** (`AzerothAtlas_Export`, load-on-demand) | Only a SavedVariables table | The export lands in a small file of its own, without your settings |

## Tests

`python Tools/tests/run.py` runs the addon's Lua inside Python (the `lupa` library) against fake WoW APIs, then two static checks on the code itself. **1,403 checks pass** as of 2026-12-02.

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
| `collector.lua` | Recording and merging |
| `caves.lua`, `battlegrounds.lua` | Cave and battleground maps |
| `gather.lua`, `rare_pins.lua` | Gather and rare pins |
| `debug.lua`, `errorlog.lua`, `settings.lua` | Debug mode, error log, settings pages |
| `standalone.lua` | The Collector companion |
| `static_checks.py`: globals | Every file compiled under Lua 5.1 and its bytecode read: no global writes except ours and key bindings, no lower-case global reads that aren't Lua's, WoW's or ours (a missing `local` or a typo). Also notes the room left under Lua's 200-locals limit |
| `static_checks.py`: lookups | Every `Modules.Quest/Map/Settings` name one part looks up is registered by some file, so a rename can't quietly blank a feature |

The static checks exist because Lua has no `ReferenceError`: a misspelled name is just `nil`, and the map tests answer unknown names with a stand-in, so no ordinary test can catch a typo.

They check logic and data, not visuals: what a frame looks like, real game events and combat behaviour can only be checked in game. That's what the [test plan](../Testing/TestPlan.md) is for.

## Deploy and release

```mermaid
flowchart LR
    E["Edit in R:\addons\AzerothAtlas"] --> T["python Tools/tests/run.py"]
    T --> D["Copy changed files to<br/>G:\...\AddOns\AzerothAtlas"]
    D --> RL["/reload in game<br/>(a full restart for new files)"]
    RL --> E
    T --> G["git commit"]
    G --> Z["Release zip<br/>(no .git, .claude, Docs,<br/>suggestion files)"]
    Z --> CF["CurseForge"]
```

- **New files need a full client restart.** `/reload` doesn't pick up files added to the `.toc` or `.xml` lists.
- **Release zips** leave out `.git`, `.claude`, `Docs` and the suggestion files. Check the zip listing every time.
- **Changelog**: work after a release goes under "Unreleased"; a shipped version's section and zip stay as they were.
- **Branches** (cleaned up 2026-12-02): `main` holds everything up to and including 1.1.1 and is on GitHub. Work toward 2.0.0 is on `dev/2.0.0`, also pushed. The old `release/1.1.1` and `dev/quest-data-checks` branches were merged into `main` and deleted. There are no tags.
