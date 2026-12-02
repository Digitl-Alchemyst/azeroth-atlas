# Azeroth Atlas: architecture overview

2026-12-02. A map for a JavaScript developer: how a WoW addon runs, how this one is built, where its data comes from, and what to decide before it grows further. The diagrams are Mermaid. GitHub renders them; in VS Code, install the "Markdown Preview Mermaid Support" extension.

---

## 1. The 60-second version

Azeroth Atlas is a **map window plus a questing companion** for WoW Forever. The companion is a quest tracker, quest pins and shaded areas on the map, a routing arrow, and a dungeon journal.

It is two things glued together:

| Half | What it is | Size |
| --- | --- | --- |
| **Code** | ~45,000 lines of Lua: windows, the map renderer, quest logic | ~1.9 MB |
| **Data** | ~74,000 lines of Lua *tables* (generated, not hand-written): every quest, NPC position, gather node, dungeon | ~8.3 MB |

The data is built **offline** by ~30 Python scripts in `Tools/`. They read other addons' databases (Questie, Carbonite, ...), web data (wago.tools, Wowhead) and recordings made while playing. The scripts write the results as Lua files that ship with the addon.

> Mental model for a JS dev: the addon is a **client-side app with a huge static JSON bundle**. `Tools/` is its **build step**. The game is the **browser**.

---

## 2. Lua and WoW for a JavaScript developer

### Lua in one table

| JavaScript | Lua | Notes |
| --- | --- | --- |
| `const x = 1` / `let` | `local x = 1` | Forget `local` and it's a **global** (like `window.x`). |
| `{a: 1}` and `[1, 2]` | `{ a = 1 }` and `{ 1, 2 }` | One type, the **table**, is both object and array. Arrays start at **1**. |
| `arr.length` | `#arr` | |
| `null` / `undefined` | `nil` | Only `nil` and `false` are falsy (`0` and `""` are truthy). |
| `===` / `!==` | `==` / `~=` | |
| `"a" + "b"` | `"a" .. "b"` | |
| `function f(a) {}` | `function f(a) end` | Blocks end with `end`, not `}`. |
| `obj.method()` with `this` | `obj:method()` | `:` passes the object as `self` (Lua's `this`). |
| `for (const [k, v] of Object.entries(t))` | `for k, v in pairs(t) do ... end` | `ipairs` for arrays in order. |
| `try { } catch` | `pcall(fn)` | Returns `ok, err`. |
| `return [a, b]` | `return a, b` | Functions return several values. |
| Regex | "patterns" (`%d+`, `%a`) | Simpler than regex; no `\|` alternation. |
| `// comment` | `-- comment` | |
| ES modules / `import` | **none** | See below. |

### How WoW runs an addon

| Browser / Node idea | WoW equivalent | In this addon |
| --- | --- | --- |
| `<script>` tags in order | The **`.toc` file** lists files; `.xml` files list more, in load order | `AzerothAtlas.toc` → `Core/Core.xml`, `Map/Map.xml`, `Quest/Quest.xml`, ... |
| `import` / `require` | **No modules.** Every file runs top to bottom in one shared global scope. Files reach each other through one global table. | `_G.AzerothAtlas` (like `window.AzerothAtlas`) |
| DOM elements | **Frames** (`CreateFrame("Frame")`), textures, font strings | Windows, pins, the arrow |
| `addEventListener` | `frame:RegisterEvent("QUEST_LOG_UPDATE")` | Game events: quest log changed, zone changed, login |
| Custom events / an event emitter | Our own **EventBus** (`Core/EventBus.lua`) | `QUEST_STATE_CHANGED`, `QUEST_CATALOG_READY`, ... |
| `requestAnimationFrame` | `OnUpdate` scripts (every frame) | The arrow and map redraws |
| `setTimeout` | `C_Timer.After(sec, fn)` | |
| `localStorage` | **SavedVariables**: one global table written to disk **only at logout or `/reload`** | `AzerothAtlasDB` (settings, recordings) |
| `fetch` / network | **None.** No network, no file reading. Everything is bundled or recorded in game. | This is why data is generated offline. |
| npm packages | Libraries copied into `Libs/` (Ace3: addon, events, timers, saved data) | `Libs/libs.xml` |
| Content Security Policy | **Taint**: our code may not touch Blizzard's protected UI during combat | Why some features avoid Blizzard frames |

**`/reload`** in game re-runs everything, like a page refresh. "Deploy" means copying the files into the game's `Interface/AddOns/AzerothAtlas` folder.

---

## 3. The big picture

```mermaid
flowchart TB
    subgraph Build["Offline build (your PC, Python)"]
        SRC["Other addons' databases<br/>Questie, Carbonite, FDJ, DGF,<br/>Leatrix, GatherMate2"]
        WEB["Web data<br/>wago.tools, Wowhead"]
        REC["Recordings from play<br/>(SavedVariables files)"]
        TOOLS["Tools/*.py<br/>~30 generators"]
        SRC --> TOOLS
        WEB --> TOOLS
        REC --> TOOLS
    end

    TOOLS -->|"writes"| DATA["Generated Lua data<br/>Quest/Data, Map/Data<br/>(committed to git)"]

    subgraph Game["In game (Lua)"]
        DATA --> CORE
        CORE["Core: bootstrap, events,<br/>modules, saved settings"]
        UI["UI kit: windows,<br/>buttons, skins"]
        MAP["Map module: tile renderer,<br/>big map, pins, dungeon maps"]
        QUEST["Quest module: catalog, rules,<br/>tracker, routing, arrow,<br/>dungeon journal"]
        SET["Settings window"]
        CORE --> UI --> MAP --> QUEST --> SET
        QUEST -->|"draws through"| MAP
        QUEST -->|"records play"| SV[("SavedVariables<br/>AzerothAtlasDB")]
    end

    SV -->|"export, then<br/>import_collected.py"| REC
```

### Folders

| Folder | Role | JS analogy |
| --- | --- | --- |
| `Libs/` | Ace3 libraries (third-party) | `node_modules` (vendored) |
| `Core/` | Bootstrap, logger, EventBus, module base class, saved settings, `/aatlas` slash command | app shell / DI container |
| `Compat/`, `Util/`, `Locales/` | Client-version shims, helpers, English strings | polyfills, utils, i18n |
| `UI/` | Window, button, tab bar, theme and skin system | component library |
| `Map/` | The map window: tile renderer (`MinimapEngine.lua`), big map, pins, dungeon maps, gather nodes, rares | a canvas or map library |
| `Quest/` | The questing companion (section 5) | the "app" feature code |
| `Settings/` | The options window | settings page |
| `Companion/` | Two tiny separate addons: **Collector** (records quest data without the map, for testers) and **Export** (holds the export file) | satellite packages |
| `Tools/` | Python generators, importers, the Wowhead reader, the **test suite** (`Tools/tests`) | build scripts + tests |
| `Docs/` | Plans, comparisons, reports, this file. Not shipped. | docs |
| `Gfx/`, `Snd/` | Images and sounds | assets |

---

## 4. Start-up: what happens at login

Files load in `.toc`/`.xml` order. Then the game fires three events, and the addon turns them into its own events.

```mermaid
sequenceDiagram
    participant WoW as WoW client
    participant Boot as Core/Bootstrap
    participant Bus as EventBus
    participant Mods as Modules (Map, Quest, ...)
    participant Cat as Quest Catalog

    WoW->>WoW: run every file in load order (defines tables & functions, loads data)
    WoW->>Boot: ADDON_LOADED
    Boot->>Bus: AZEROTHATLAS_LOADED
    WoW->>Boot: PLAYER_LOGIN
    Boot->>Bus: AZEROTHATLAS_INITIALIZE (saved settings bound)
    WoW->>Boot: PLAYER_ENTERING_WORLD
    Boot->>Bus: AZEROTHATLAS_ENABLE
    Bus->>Mods: OnEnable()
    Mods->>Mods: Quest Core:Start() starts ~26 pieces in a fixed order
    Mods->>Cat: Catalog:Start()
    loop one quest file every 0.15 s (keeps the game from freezing)
        Cat->>Cat: unpack a QuestDB chunk into Catalog.Quests
    end
    Cat->>Cat: ApplyManual, apply recordings, ApplyLearned
    Cat->>Bus: QUEST_CATALOG_READY
    Bus->>Mods: tracker, pins, routing, journal draw
```

The quest pieces start in this order (`Quest/Quest.lua`, `STARTUP`). Each start is wrapped in `pcall`, so one crash doesn't stop the rest:

`Catalog → Rules → State → Collector → Debug → Export → TrackerHider → Routing → SuperTrack → Pins → Overlay → Items → Dungeon* (7 pieces) → Tracker → List → DungeonJournal → Details → Notify → Tooltips → HUD`

---

## 5. The quest module

Every piece is a plain table hung on `AzerothAtlas.Modules.Quest` (written `Q` in the code): `Q.Catalog`, `Q.Rules`, and so on. Each piece is like a singleton service. Pieces talk either **directly** (`Q.Catalog:GetEndpoints(id)`) or through the **EventBus**.

```mermaid
flowchart LR
    subgraph Data["Knowledge (static)"]
        CAT["Catalog<br/>every quest: giver, turn-in,<br/>objective areas"]
        RUL["Rules<br/>who may take it: level, faction,<br/>race, prerequisites"]
        COL["Collector<br/>records play, applies<br/>shipped recordings"]
    end
    subgraph Live["Live state"]
        API["Api<br/>wraps the game's quest-log API"]
        ST["State<br/>cache of your quest log"]
    end
    subgraph Decide["Decisions"]
        ROU["Routing<br/>where to go next"]
        PINS["Pins<br/>which ! and ? to show"]
    end
    subgraph Show["On screen"]
        TRK["Tracker<br/>quest list beside the screen"]
        LST["List / Journal<br/>full windows"]
        OVL["Overlay<br/>shaded areas, patrol lines"]
        HUD["HUD arrow"]
        ITM["Items<br/>quest item buttons"]
        MAP["Map engine"]
    end

    API --> ST
    CAT --> PINS
    RUL --> PINS
    COL --> CAT
    ST --> ROU
    CAT --> ROU
    ROU --> HUD
    ROU --> TRK
    PINS --> MAP
    OVL --> MAP
    ST --> TRK
    ST --> ITM
    CAT --> OVL
```

### The events that tie it together

| Event (EventBus) | Fired by | Listened to by | Means |
| --- | --- | --- | --- |
| `QUEST_CATALOG_READY` | Catalog, Collector | 13 listeners | The quest database finished loading or changed |
| `QUEST_STATE_CHANGED` | State | 13 listeners | Your quest log changed (picked up, progress, done) |
| `QUEST_OPTION_CHANGED` | Settings, Pins | 11 listeners | A setting changed: redraw |
| `QUEST_ROUTE_CHANGED` | Routing | 7 listeners | The arrow's target changed |
| `DUNGEON_*`, `RARE_*` | Dungeon pieces | the journal, pins | Dungeon run or rares changed |

### Key files

| File | Lines | What it does |
| --- | --- | --- |
| `Quest/QuestCatalog.lua` | 1,900 | Loads quest data, applies the hand-made fixes, answers "where is X" |
| `Quest/QuestRules.lua` | ~480 | Pickup rules: prerequisites, level, race/faction, professions |
| `Quest/QuestCollector.lua` | 1,400 | Records givers, objective spots and drop rates while you play; merges shipped recordings |
| `Quest/QuestRouting.lua` | 830 | Picks the next destination for the arrow |
| `Quest/QuestPins.lua`, `QuestOverlay.lua` | 900, 1,050 | What to draw on the map |
| `Quest/QuestTracker.lua`, `QuestList.lua` | 900, 1,350 | The tracker and Quest Journal windows |
| `Quest/DungeonJournal.lua` + 10 `Dungeon*.lua` | ~7,000 | The Dungeon Journal, run recorder, rares |
| `Map/MinimapEngine.lua` | **8,300** | The map renderer: tiles, pan/zoom, icons, gather nodes |

---

## 6. The data: where it comes from

This is the part that grows fastest. In game nothing is fetched: every fact is a Lua table built in advance.

```mermaid
flowchart LR
    subgraph Sources
        Q["QuestieDB 1.1.9<br/>(installed addon)"]
        QC["Questie corrections<br/>+ blacklist"]
        C["Carbonite.Quests<br/>(older Questie merge)"]
        F["Forever Dungeon Journal,<br/>DungeonGuideForever"]
        L["Leatrix Maps"]
        G["GatherMate2 data"]
        V["vmangos mobs"]
        W["wago.tools (game tables)"]
        WH["Wowhead (Playwright)"]
        R["Recordings<br/>(yours, testers')"]
    end
    subgraph Tools["Tools/*.py"]
        GQ["gen_quest_data.py<br/>+ gen_quest_import, gen_quest_rules"]
        GC["gen_quest_chains.py"]
        GR["gen_escort_routes.py"]
        GD["gen_drop_rates.py"]
        GW["gen_wowhead_side.py"]
        IC["import_collected.py"]
        IF["import_fdj_*.py, import_dgf_quests.py"]
        IL["import_leatrix_dungeon_pins.py"]
        MG["merge_gathermate_data.py"]
    end
    subgraph Out["Generated Lua (committed)"]
        QDB["QuestDB1-6, Extras, Imported, Rules"]
        CH["QuestDBChains"]
        RO["QuestDBRoutes"]
        DR["QuestDBDropRates"]
        WS["QuestDBWowhead"]
        COLL["QuestDBCollected"]
        DJ["DungeonLootData, DungeonList, ..."]
        LP["LeatrixDungeonPins"]
        GA["Gather*.lua"]
    end
    C --> GQ
    Q --> GQ
    QC --> GQ
    Q --> GC --> CH
    Q --> GR --> RO
    Q --> GD --> DR
    GQ --> QDB
    WH --> GW --> WS
    R --> IC --> COLL
    F --> IF --> DJ
    L --> IL --> LP
    G --> MG --> GA
    V --> IF
    W --> IF
```

### The quest data files

| File | Made by | From | Holds |
| --- | --- | --- | --- |
| `QuestDB1-6.lua` | `gen_quest_data.py` | Carbonite.Quests, gaps filled from QuestieDB | One row per quest: name, side, level, giver, turn-in, objective areas |
| `QuestDBImported.lua` | `gen_quest_data.py` | QuestieDB | Quests Carbonite lacks, plus Questie's blacklist |
| `QuestDBExtras.lua` | `gen_quest_data.py` | Carbonite | Alternate givers/turn-ins, NPC names, dungeon entrances |
| `QuestDBRules.lua` | `gen_quest_rules.py` | QuestieDB | Pickup rules as strings: `"s=123;l=54;r=4294967373"` |
| `QuestDBChains.lua` | `gen_quest_chains.py` | QuestieDB | Quest chains |
| `QuestDBRoutes.lua` | `gen_escort_routes.py` | QuestieDB + traced paths | Escort and patrol paths |
| `QuestDBDropRates.lua` | `gen_drop_rates.py` | QuestieDB (Wowhead's tables) | Item drop % |
| `QuestDBWowhead.lua` | `gen_wowhead_side.py` | Wowhead pages | Faction per quest (checked 2026-12-02) |
| `QuestDBCollected.lua` | `import_collected.py` | Recordings | What players saw: givers, spots, drops, faction |
| **`QuestDBManual.lua`** | **hand-written** | You + me, from play and screenshots | Every fix no source gets right (section 7) |

**Important:** the generators read the addons **installed in your game folder** (`G:\World of Warcraft\_forever_\Interface\AddOns`). Running a generator after Questie updates changes the output, so it's like `npm install` without a lockfile (see section 10).

---

## 7. The data: who wins when sources disagree

The same quest can be described by several layers. In order, later layers win:

```mermaid
flowchart TB
    A["1. Generated rows<br/>QuestDB1-6 (Carbonite, gaps from QuestieDB)"]
    B["2. ManualRows<br/>whole rows no source has"]
    C["3. WowheadSide<br/>faction from Wowhead"]
    D["4. ManualSide<br/>faction set by hand"]
    E["5. ManualStart / ManualEnd<br/>fill a missing giver or turn-in"]
    F["6. ManualNpcPositions<br/>move an NPC everywhere"]
    G["7. Start/End overrides<br/>replace a giver or turn-in"]
    H["8. ManualObjectives / ByText<br/>replace objective areas"]
    I["9. Recordings (QuestDBCollected + yours)<br/>ADD spots, fill gaps;<br/>never touch hand-set objectives"]
    J["10. Learned<br/>positions your client saw, fill gaps only"]
    K["At pickup time: Rules<br/>prerequisites, level, race mask"]
    L["Faction tie-breakers<br/>a recording beats everything;<br/>then Wowhead; then QuestieDB's mask"]
    A --> B --> C --> D --> E --> F --> G --> H --> I --> J --> K --> L
```

### The hand-made tables (`Quest/Data/QuestDBManual.lua`, ~2,500 lines)

| Table | Kind | Example |
| --- | --- | --- |
| `ManualRows` | add a quest | A New Need for Shadow Protection |
| `ManualStart` / `ManualEnd` | fill a gap | Krol'dok Moulding starts inside the dungeon |
| `ManualStartOverride` / `ManualEndOverride` | replace | Neeru Fireblade is in Orgrimmar, not Feralas |
| `ManualStartAlts` | extra givers | Lord Tirion also gives Demon Dogs |
| `ManualNpcPositions` | move an NPC | Felflick in Hyjal |
| `ManualSide` | faction | Not My Circus is for both |
| `ManualRules` | pickup rule | the Abigail Sawyer chain |
| `ManualChains`, `StepQuests` | chain display | Grain of Memory → Notarized Claim |
| `ManualObjectives`, `ManualObjectivesByText` | objective areas | Cuergo's Gold at one point; slime samples |
| `ObjectiveNotes` | tracker notes (`hold`, `zone`, `bagItem`) | "crystals all over Un'Goro" |
| `ManualQuestItems` | item buttons | the four Seeping Corruption vials |
| `ManualRoutes`, `ManualPatrols` | paths | escorts |
| `QuestDungeons`, `Dungeon*` | dungeon links | which room an objective is in |
| `BlacklistKeep` | un-hide a quest | |

Each entry carries a dated comment saying **why** (often quoting you). That's valuable, but it's also why the file keeps growing.

---

## 8. The recording loop

Players improve the data by playing.

```mermaid
sequenceDiagram
    participant You as You (in game)
    participant Col as QuestCollector.lua
    participant SV as SavedVariables (disk)
    participant Exp as Export companion addon
    participant Py as import_collected.py
    participant Repo as QuestDBCollected.lua

    You->>Col: pick up, kill, loot, hand in
    Col->>Col: record giver spot, objective cells,<br/>drop counts, your faction
    Col->>SV: written at logout or /reload
    You->>Exp: Settings > Debug > Export (optional)
    Py->>SV: read AzerothAtlas.lua or _Export.lua<br/>(parsed, never executed)
    Py->>Py: archive Tools/collected/src-id.json
    Py->>Repo: merge every archive
    Py->>Py: Docs/CollectedReport.md (what disagrees)
    Repo-->>You: shipped to every player next release
```

The report is how the `QuestDataSuggestions*.md` files were made: recordings that disagree with the data become suggestions for you to review.

---

## 9. Testing and shipping

```mermaid
flowchart LR
    E["Edit in R:\addons\AzerothAtlas"] --> T["python Tools/tests/run.py<br/>runs the Lua in Python (lupa)<br/>with fake WoW APIs: 1,192 checks"]
    T --> D["Copy changed files to<br/>G:\...\AddOns\AzerothAtlas"]
    D --> RL["/reload in game"]
    RL --> E
    T --> G["git commit"]
    G --> Z["Release zip<br/>(no .git, .claude, Docs,<br/>suggestion files)"]
    Z --> CF["CurseForge"]
```

- **Tests** (`Tools/tests/`): `harness.lua` fakes the WoW API (`UnitRace`, `C_Map`, frames), and `run.py` loads the addon's files into a Lua VM inside Python. They check data and logic, not visuals.
- **Branches:** `main` is old (the rename). Releases were made on local `release/x.y.z` branches, which aren't pushed. This work is on `dev/quest-data-checks`.

---

## 10. Health check: before it gets out of hand

### Where the weight is

| Area | Lines | Comment share | Concern |
| --- | --- | --- | --- |
| Quest code | 22,000 | 14% | Fine; well split into pieces |
| Map code | 16,400 | **30%** | One 8,300-line file; comments carry a lot of history |
| Quest data (generated) | 28,000 (6.9 MB) | | Loaded into memory at every login |
| Map data (generated) | 46,000 (1.4 MB) | | Gather nodes are most of it |
| Hand data (`QuestDBManual.lua`) | 2,500 | high | Grows with every in-game fix |
| Python tools | 6,400 | 3% | ~30 scripts, little shared structure |
| Tests | 4,500 | | Good coverage of quest logic |

### Risks, most important first

| # | Risk | Why it matters | Suggested direction |
| --- | --- | --- | --- |
| 1 | **Builds aren't reproducible.** Generators read whatever addon versions are installed on G:. | A Questie update silently changes faction, givers and rules on the next regeneration (QuestieDB 1.1.9 did, in Hyjal). | Snapshot each source with its version (a "lockfile"): copy inputs into `Tools/sources/<name>-<version>/` and regenerate only from there. |
| 2 | **Fixes are spread across 4 layers and 3 files.** The order in section 7 lives in code (`QuestCatalog.ApplyManual`, `QuestCollector.applyObjectives`, `QuestRules.Check`). | Hard to answer "why is this quest shown here?", and each new kind of fix adds another table and another rule. | Bake overrides at **build time**: the generator applies Manual, Wowhead and recordings, and the game reads one final row per quest. Keep runtime layering only for the player's own live recordings. |
| 3 | **`QuestDBManual.lua` is code-shaped data.** 2,500 lines of Lua tables with prose comments, CRLF line endings. | Easy to break syntax, hard to diff or validate, can't be checked automatically. | Move hand fixes to a data format (one JSON or YAML file per area or zone) with a schema; the generator validates and writes Lua. The comment becomes a `why` field. |
| 4 | **Very large files.** `MinimapEngine.lua` 8,300 lines, `DungeonJournal.lua` 2,500, `QuestCatalog.lua` 1,900. | Slow to change safely, and Lua has a limit of 200 locals per function scope. | Split along seams already there (tiles / icons / gather / input) when next touched; don't do a big-bang refactor. |
| 5 | **History lives in comments.** Dated user quotes and "REMOVED ... round 9" essays. | Readers wade through past debates; the comment drifts from the code. | Comments say *what and why now*; history goes in `CHANGELOG.md` and git. Trim when a file is next edited. |
| 6 | **Third-party data and licences.** Carbonite (GPL-3.0) code and data, Leatrix art, FDJ snapshot, GatherMate2 data, Wowhead-derived facts. | Must be settled before a public release (a memory note already tracks Leatrix and FDJ). | One `THIRD_PARTY.md`: source, licence, permission status, which files. |
| 7 | **Manual deploy and release.** Copying files to G: by hand; zips built by hand with an exclusion list. | Easy to ship a stale file or a Docs file. | One script: `build.py deploy` (copy to G:) and `build.py zip` (versioned, exclusions built in, listing printed). |
| 8 | **Git hygiene.** `main` is behind; release branches are local only. | Nothing is backed up off this PC; history is hard to follow. | Merge releases into `main`, tag them (`v1.1.1`), push. Day-to-day work on short `dev/*` branches. |
| 9 | **Web scraping.** The Wowhead reader works but needs CAPTCHAs and could break. | Not something the addon can depend on. | Keep it an optional offline check; its output is just another source snapshot (risk 1). |

### The one big decision

```mermaid
flowchart LR
    subgraph Now["Today: assemble at runtime"]
        A1["Generated rows"] --> A3["Game applies<br/>~20 override tables<br/>at every login"]
        A2["Manual + Wowhead +<br/>recordings"] --> A3
    end
    subgraph Option["Option: assemble at build time"]
        B1["Sources (pinned)"] --> B3["Generator applies<br/>overrides, validates,<br/>reports conflicts"]
        B2["Hand fixes (JSON/YAML)<br/>+ recordings"] --> B3
        B3 --> B4["Final data,<br/>one row per quest"]
        B4 --> B5["Game just reads it<br/>(+ your own live recordings)"]
    end
```

In web terms: today the page assembles its content client-side from many fragments on every load. The option is a **static site generator**: the build step resolves everything, so the runtime is simpler and faster, and "why is this quest like this?" has one answer you can test in Python.

**Recommendation:** do it gradually, in order: risk 1 (pin the sources), then 3 (hand fixes as data), then 2 (bake overrides), with 7 and 8 alongside, since they're cheap. Leave 4 and 5 for whenever a file is next touched.

---

## 11. Glossary

| Term | Meaning |
| --- | --- |
| **uiMap / map id** | The game's id for a zone map (1449 = Un'Goro Crater, 2482 = Mount Hyjal) |
| **Start / End string** | `"npcId\|mapId\|32\|x\|y"`: a giver or turn-in and where it stands (x, y in % of the map) |
| **Race mask** | A number whose bits are races; Alliance and Horde races have different bits (Forever adds 2^32 and 2^33) |
| **Chunk** | One `QuestDBn.lua` file, unpacked a bit at a time after login so the game doesn't freeze |
| **SavedVariables** | The table the game saves to disk at logout (`WTF/Account/<name>/SavedVariables/AzerothAtlas.lua`) |
| **Taint** | Blizzard's lock on its own UI during combat; addon code that touches it can get blocked |
| **Carbonite / Questie / FDJ / DGF / Leatrix / GatherMate2** | Other addons whose data or code this one ports or reads |
| **Forever** | WoW Forever, the classic-era server this targets; its new zones (Hyjal, Riverglades, Shen'dralas, Zephras Isle) are where most data fixes happen |
