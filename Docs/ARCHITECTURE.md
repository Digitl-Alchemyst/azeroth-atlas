# Azeroth Atlas: architecture guide

2026-12-02. How the whole addon works: what each part does, how the parts move and connect, where data comes from, and what to decide before it grows further. Written for a JavaScript developer with no Lua background. The diagrams are Mermaid: GitHub renders them, and in VS Code the "Markdown Preview Mermaid Support" extension does.

This page is the hub. Each part has its own page:

| # | Page | Covers |
| --- | --- | --- |
| 1 | [Core](Architecture/01-Core.md) | Start-up, modules, EventBus, saved data, `/aatlas`, error log |
| 2 | [UI kit and settings](Architecture/02-UI-and-Settings.md) | The two window classes, skins, map themes, icon choices, the settings window page by page |
| 3 | [Map engine](Architecture/03-Map-Engine.md) | World coordinates, the 20-per-second tick, position, zoom and pan, browsing, cities, dungeons, caves, battlegrounds |
| 4 | [Map layers and overlays](Architecture/04-Map-Layers.md) | Strata and frame levels, every layer from continent art to chrome, what shows at which zoom, live blips |
| 5 | [Map window and big map](Architecture/05-Map-Window-and-Big-Map.md) | Opening the map, M and L keys, small vs big, toolbar, menus, mouse clicks, combat, icon bar |
| 6 | [Navigation and routing](Architecture/06-Navigation-and-Routing.md) | Quest routing, the arrow and its priorities, travel by flight, boat and portal, goto, waypoints, TomTom |
| 7 | [Quest system](Architecture/07-Quest-System.md) | The quest pieces, how a quest-log change spreads, eligibility, data precedence, pins, windows, group features |
| 8 | [Dungeon Journal](Architecture/08-Dungeon-Journal.md) | Dungeon mode and its phases, the Fast order, the run recorder, wanted loot, rares, the journal tab, dungeon maps |
| 9 | [Map content](Architecture/09-Map-Content.md) | Services and travel icons, gathering, rares on the map, player dots, other addons' pins, messages between players |
| 10 | [Data, tools, tests, shipping](Architecture/10-Data-and-Tools.md) | Every data file and the script that makes it, the recording loop, companion addons, tests, deploy and release |
| 11 | [Addon messages](Architecture/11-Addon-Messages.md) | The hidden messages copies of the addon send each other: every letter, its fields, channels, timing and checks; adding one |
| 12 | [Cave maps](Architecture/12-Cave-Maps.md) | Blizzard's cave maps and the ones we build from the game's files, doorways, which quests happen inside and how they sit at the doorway until the cave opens; adding a cave |
| | [Architecture review](Architecture/eval.md) | What's working, what to improve next and in what order, with the measurements behind it |
| | [Test plan](Testing/TestPlan.md) | Everything not yet confirmed in game, in one list, and what's retired from the old test docs |

Suggested reading order: this page, then 3 and 4 (the map), 7 (quests), 6 (navigation), 8 (dungeons). The rest are reference.

---

## The 60-second version

Azeroth Atlas is a **map window plus a questing companion** for WoW Forever. The companion is a quest tracker, a quest journal, quest pins and shaded areas on the map, a routing arrow, and a dungeon journal with a run recorder.

| Half | What it is | Size |
| --- | --- | --- |
| **Code** | ~43,000 lines of Lua: windows, the map renderer, quest and dungeon logic | ~1.8 MB |
| **Data** | ~82,000 lines of Lua *tables*, generated rather than hand-written: every quest, NPC position, gather node, dungeon, rare | ~8.2 MB |

The data is **our own database**, shipped as Lua tables. It was seeded once, offline, from other addons' databases (saved versioned copies) and web data (snapshots), by the one-off import tools in `Tools/one_off_imports/`. The quest half is then **built**: `Tools/quest_db/build.py` applies our hand fixes and what players recorded to the seed and writes the finished `Quest/Data`, the one quest database the Quest Journal, tracker, pins, routing and Dungeon Journal all read. Boss, loot and mob data come from their import tools as they are (a few boss facts are filled out by hand from Wowhead inside the tool). The game never reads a source; a tool is re-run only to take in a source's update.

> Mental model for a JS dev: the addon is a **client-side app with a huge static JSON bundle**. `Tools/one_off_imports/` holds its **seed scripts**, run by hand; `Tools/quest_db/build.py` is a **static site generator** for the quest data. The game is the **browser**, with no network and no file access.

---

## Lua and WoW for a JavaScript developer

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
| `a && a.b` | `a and a.b` | Used everywhere here to reach parts that may not be loaded yet. |
| Regex | "patterns" (`%d+`, `%a`) | Simpler than regex; no `\|` alternation. |
| `// comment` | `-- comment` | |
| ES modules / `import` | **none** | See below. |

### How WoW runs an addon

| Browser / Node idea | WoW equivalent | In this addon |
| --- | --- | --- |
| `<script>` tags in order | The **`.toc` file** lists files; `.xml` files list more, in load order | `AzerothAtlas.toc` → `Core/Core.xml`, `Map/Map.xml`, `Quest/Quest.xml`, ... |
| `import` / `require` | **No modules.** Every file runs top to bottom in one shared global scope. Files reach each other through one global table. | `_G.AzerothAtlas` (like `window.AzerothAtlas`) |
| DOM elements | **Frames** (`CreateFrame("Frame")`), textures, font strings | Windows, pins, the arrow |
| CSS `z-index` and stacking contexts | **Frame level** and **strata** | [Page 4](Architecture/04-Map-Layers.md) |
| `addEventListener` | `frame:RegisterEvent("QUEST_LOG_UPDATE")` | Game events: quest log changed, zone changed, login |
| Custom events / an event emitter | Our own **EventBus** (`Core/EventBus.lua`) | `QUEST_STATE_CHANGED`, `QUEST_CATALOG_READY`, ... |
| `requestAnimationFrame` | `OnUpdate` scripts (every frame) | The map's tick, the arrow |
| `setTimeout` | `C_Timer.After(sec, fn)` | |
| `localStorage` | **SavedVariables**: one global table written to disk **only at logout or `/reload`** | `AzerothAtlasDB` |
| `fetch` / network | **None.** No network, no file reading. Everything is bundled or recorded in game. | Why data is generated offline |
| `postMessage` to other tabs | **Addon messages**: hidden chat to other players' copies | Party quests, guild positions, boss kills ([page 9](Architecture/11-Addon-Messages.md)) |
| npm packages | Libraries copied into `Libs/` (Ace3: addon, events, timers, saved data) | `Libs/libs.xml` |
| Content Security Policy | **Taint**: our code may not touch Blizzard's protected UI during combat | Why some things wait for combat to end |

**`/reload`** in game re-runs everything, like a page refresh. "Deploy" means copying the files into the game's `Interface/AddOns/AzerothAtlas` folder. New files need a full game restart.

---

## The whole addon on one page

```mermaid
flowchart TB
    subgraph Offline["Offline (your PC, Python)"]
        SRC["Other addons' databases (saved copies),<br/>wago.tools, Wowhead"] --> TOOLS["Tools/one_off_imports/*.py<br/>(run by hand)"]
        TOOLS -->|"quest seed"| QDB["Tools/quest_db/build.py<br/>seed + hand fixes + recordings"]
        FIXES["Hand fixes<br/>Tools/quest_db/fixes"] --> QDB
    end
    TOOLS -->|"writes"| DATA[("Generated Lua data<br/>Quest/Data, Map/Data")]
    QDB -->|"writes Quest/Data"| DATA

    subgraph Game["In game"]
        CORE["Core<br/>start-up, EventBus,<br/>modules, saved data"]
        UIK["UI kit<br/>windows, skins, themes"]
        SET["Settings window"]
        subgraph MapSide["Map"]
            ENG["Map engine<br/>world space, tick, art and tiles"]
            WIN["Map window + big map<br/>keys, toolbar, menus"]
            CONTENT["Map content<br/>services, gathering, rares,<br/>player dots, other addons' pins"]
        end
        subgraph QuestSide["Quests"]
            QS["Quest system<br/>catalogue, rules, state,<br/>tracker, journal, pins"]
            NAV["Navigation<br/>routing, arrow, travel, waypoints"]
            DJ["Dungeon Journal<br/>focus, plan, runs, rares, loot"]
        end
        DATA --> ENG
        DATA --> QS
        DATA --> DJ
        CORE --> UIK
        UIK --> WIN
        UIK --> QS
        WIN --> ENG
        ENG --> CONTENT
        QS -->|"pins, areas"| ENG
        DJ -->|"dungeon pins, rare stars"| ENG
        QS --> NAV
        DJ --> NAV
        NAV -->|"trails, goto"| ENG
        ENG -->|"world coordinates"| NAV
        SET --> WIN
        SET --> QS
        SET --> DJ
    end

    GAME["WoW client<br/>events, map and quest APIs"] --> CORE
    GAME --> QS
    GAME --> ENG
    PEERS["Other players' copies<br/>(addon messages)"] <--> QS
    PEERS <--> DJ
    PEERS <--> CONTENT
    OTHER["Other addons<br/>Questie, TomTom callers, Podium,<br/>GatherMate2, LFG Forever"] <--> NAV
    OTHER --> CONTENT
    OTHER --> DJ
    QS -->|"recordings"| SV[("SavedVariables<br/>AzerothAtlasDB")]
    SV -->|"import_collected.py"| QDB
```

### Folders

| Folder | Role | JS analogy |
| --- | --- | --- |
| `Libs/` | Ace3 libraries (third-party) | `node_modules` (vendored) |
| `Core/` | Bootstrap, logger, EventBus, module base, saved settings, `/aatlas`, error log | app shell |
| `Compat/`, `Util/`, `Locales/` | Client-version check, helpers, English strings | polyfills, utils, i18n |
| `UI/` | Two window classes, buttons, tab bar, skins, icon choices, theme parts | component library |
| `Map/` | The map: engine, window, big map, menus, layers, pins, travel, waypoints, player dots | a map library |
| `Quest/` | Quests, navigation and the Dungeon Journal | the app's features |
| `Settings/` | The options window | settings page |
| `Companion/` | Two small separate addons, shipped in the same zip: **Collector** (records the quest data; also runs alone) and **Export** (holds the export) | satellite packages |
| `Tools/` | Deploy, release, the test suite, the recording loop; `quest_db/` builds the quest database (seed, hand fixes, recordings); `one_off_imports/` holds every tool that reads an outside source, and the saved copies of its sources | build scripts + tests; seed scripts |
| `Docs/` | This guide, the test plan, themes, roadmap. Not shipped. | docs |
| `Gfx/`, `Snd/` | Images and sounds | assets |

---

## Start-up

```mermaid
sequenceDiagram
    participant WoW as WoW client
    participant Boot as Core/Bootstrap
    participant Bus as EventBus
    participant Map as MinimapWindow module
    participant Q as Quest module
    participant Cat as Quest Catalog

    WoW->>WoW: run every file in load order:<br/>Libs, Core, Compat, Locales, Util, UI, Map, Quest, Settings
    WoW->>Boot: ADDON_LOADED
    Boot->>Bus: AZEROTHATLAS_LOADED
    WoW->>Boot: PLAYER_LOGIN
    Boot->>Bus: AZEROTHATLAS_INITIALIZE (saved data bound)
    WoW->>Boot: PLAYER_ENTERING_WORLD (after every loading screen)
    Boot->>Bus: AZEROTHATLAS_ENABLE
    Bus->>Map: OnEnable: settings, M/L keys, Blizzard minimap on/off
    Bus->>Q: OnEnable: Core:Start() runs 26 pieces in order
    Q->>Cat: Catalog:Start()
    loop one quest file every 0.15 s
        Cat->>Cat: unpack a chunk
    end
    Cat->>Bus: QUEST_CATALOG_READY
    Bus->>Q: tracker, pins, routing, journals draw
    Note over Map: The map engine starts drawing when you first open the map
```

Details on [page 1](Architecture/01-Core.md#start-up) and [page 7](Architecture/07-Quest-System.md#start-up).

---

## How things move: events and timers

The addon is driven two ways. **Events** say "something changed" and are handled once. **Timers and per-frame loops** recompute things that change continuously, like your position.

### The loops

| Loop | Rate | Runs while | Does |
| --- | --- | --- | --- |
| Map tick (`MinimapEngine:Update`) | 20 per second | The map window is open | Position, view, every layer and icon ([page 3](Architecture/03-Map-Engine.md#the-tick-what-happens-every-frame)) |
| Arrow (`HUDArrow` `OnUpdate`) | Every frame; captions every 0.1 s | The arrow is shown | Bearing, distance, ETA |
| Routing tick | 0.25 s; all tracked quests every 1 s | Always | Picks the destination ([page 6](Architecture/06-Navigation-and-Routing.md#quest-routing)) |
| Catalogue loading | A chunk every 0.15 s | The first seconds after login | Unpacks quest data |
| Rare nameplate sweep | 1 s | Inside a dungeon (and open world, if on) | "Nearby" rares |
| Dungeon Run window | Its own timer | Inside a dungeon | Time and counters |
| Position sharing | A few seconds | Sharing is on, not in an instance | Guild and friends dots |
| Podium scan | A few seconds | Podium installed | Copies awards |

### The EventBus events

| Event | Fired by | Heard by |
| --- | --- | --- |
| `AZEROTHATLAS_LOADED` / `_INITIALIZE` / `_ENABLE` | Bootstrap | Saved data, skins, slash commands, error log, modules |
| `QUEST_CATALOG_READY` | Catalog, Collector | Catalog, Routing, Pins, Overlay, Tracker, List, Tooltips, Debug, DungeonIndex, DungeonPlan, DungeonFocus, DungeonJournal |
| `QUEST_STATE_CHANGED` | State, DungeonFocus | Routing, Pins, Overlay, Tracker, List, Details, Items, Notify, Tooltips, Party, DungeonFocus, DungeonJournal |
| `QUEST_OPTION_CHANGED` | Quest Core, Settings, Pins | Routing, Pins, Overlay, Tracker, List, Details, HUD, SuperTrack, TrackerHider, Collector, Settings |
| `QUEST_ROUTE_CHANGED` | Routing | Tracker, List, Details, Pins, Overlay, Items, SuperTrack |
| `QUEST_PARTY_CHANGED` | Party | Tracker, List, Details |
| `QUEST_DEBUG_CHANGED` | Debug | List, Settings |
| `DUNGEON_FOCUS_CHANGED` | DungeonFocus | Tracker, DungeonJournal |
| `DUNGEON_RUN_CHANGED` | DungeonRun, DungeonRares, DungeonPodium | Tracker, DungeonJournal |
| `DUNGEON_WISHLIST_CHANGED` | DungeonWishlist | Tracker, DungeonJournal |
| `RARE_SPOTS_CHANGED` | DungeonRares | RarePins (map) |
| `RARES_CHANGED`, `DUNGEON_RARE_SPOTTED` | DungeonRares | nobody yet |
| `MODULE_ENABLED` / `_DISABLED` | Module | nobody yet |

The map side uses **no** EventBus events of its own: the tick re-reads what it needs, on throttles. That's simple and robust; the cost is work done 20 times a second while the map is open.

### How the parts reach each other

```mermaid
flowchart LR
    subgraph Quest["Quest/ (loads after Map/)"]
        P["Pins, Overlay"]
        R["Routing, HUD"]
        D["DungeonFocus, DungeonRun, DungeonRares"]
    end
    subgraph Map["Map/"]
        L["QuestLink<br/>(declares what the map takes)"]
        E["MinimapEngine, DungeonPins,<br/>RarePins, BigMap"]
        T["Travel, Waypoints"]
    end
    E -->|"QuestLink:Get('Pins')<br/>at call time"| L
    T -->|"QuestLink:Get('Routing')"| L
    L -.->|"Modules.Quest[part]"| P
    L -.-> R
    L -.-> D
    R -->|"world coordinates, corpse, goto"| E
    R --> T
```

Map loads before Quest, so Map code can't hold a quest part at load. It asks `Map/QuestLink.lua` for one when it runs (`QuestLink:Get("Pins")`, nil while it isn't there). QuestLink declares every quest part the map may ask for (16) and everything the map uses on each; it refuses a part it doesn't list. The tests' quest link check fails if map code goes around it, uses something undeclared, or a quest part loses something declared. Quest code calls the map engine directly: it loads after it.

---

## Saved data

One table per account, `AzerothAtlasDB`, written at logout or `/reload`:

| Scope | Holds | Examples |
| --- | --- | --- |
| `profile` | Settings | `MinimapWindow.*`, `Quest.*` (quest and dungeon options), `MapFilters`, `MapLayers`, `Skin`, `Style`, window layouts, brightness sliders |
| `char` | This character's state | Unwatched and folded quests, Dungeon mode, runs (100), wanted loot, learned rares, debug simulations |
| `global` | The whole account | Error log, quest recordings, export, gathered nodes, GatherMate2 import, flight times, FDJ snapshot |

The full map is on [page 1](Architecture/01-Core.md#saved-data-azerothatlasdb).

---

## Rules that hold everywhere

| Rule | Why | Where |
| --- | --- | --- |
| **Wrap risky work in `pcall` and log once** | One broken layer or piece must not stop the rest | Quest start-up, map tick, EventBus |
| **Never touch protected things in combat**; queue them for `PLAYER_REGEN_ENABLED` | Taint: "Azeroth Atlas has been blocked from an action" | M/L keys, item buttons, rare popup, live blips, SuperTrack, CombatState |
| **Check secret values** (`issecretvalue`) before using unit data inside instances | The Forever client hides some values in dungeons | DungeonRun, DungeonRares |
| **Never fetch at runtime** | No network in WoW | All data shipped as Lua tables; sources only seed them (`Tools/one_off_imports/`) |
| **Throttle anything per-frame** | 20 ticks a second times hundreds of icons | Map tick, gather 0.1 s, quests 2 s |
| **Menus open on right-click only** | Your decision | Every menu |
| **Your recordings beat third-party data** | What players saw in game is the truth on Forever | Faction, givers, objective spots, applied when the quest database is built; only a hand fix beats them |
| **Fix data as data** | A fix with its reason can be checked and explained | Hand fixes are TOML in `Tools/quest_db/fixes`, applied by the build; never Lua in `Quest/Data` |
| **WoW Forever only** | One client to support | `Compat/Expansion.lua` |

---

## Health check

### Where the weight is

| Area | Files | Lines | Comment share | Concern |
| --- | --- | --- | --- | --- |
| Quest code (incl. dungeons) | 34 | 22,000 | 13% | Fine; well split into pieces |
| Map code | 22 | 14,000 | 17% | One 6,300-line file with room for only 31 more file-level variables |
| UI + Settings + Core | 19 | 6,200 | | `UI/Window.lua` is vendored Carbonite |
| Quest data (built) | 17 | 36,000 (6.8 MB) | | Loaded into memory at login |
| Map data (generated) | 30 | 46,000 (1.4 MB) | | Mostly gather nodes |
| Hand fixes (`Tools/quest_db/fixes`, TOML) | 39 | 3,900 | every fix has a `why` | Checked by the build; not shipped |
| Python tools | 43 | 9,800 | 3% | The quest database build (`Tools/quest_db/`) is shared by the build, the tests and the recording loop. The 25 that read outside sources are in `Tools/one_off_imports/` |
| Tests | 22 | 5,900 | | Good on logic; static checks catch stray globals, typos, broken lookups and the map's quest hand-off; no visuals |

### Risks, most important first

| # | Risk | Why it matters | Suggested direction |
| --- | --- | --- | --- |
| 1 | **Very large files.** `MinimapEngine.lua` 6,300 lines, `DungeonJournal.lua` 2,500, `UI/Window.lua` 2,000, `QuestCatalog.lua` 1,800. | Slow to change safely. Lua 5.1 allows at most 200 locals per function, a file's top level included: `MinimapEngine.lua` has 169 and gained about 30 in two weeks, so it fills in two to three weeks of map work. The tests would catch it, but it would block a release. | Split `MinimapEngine.lua` soon, along its existing seams; split the others when next touched. No big-bang refactor. The test run prints the room left. |
| 2 | **In-game behaviour has no automated check**, and 11 test docs drifted from the code. | Features stay "untested" for weeks; old docs test things that no longer exist. | One living [test plan](Testing/TestPlan.md); retire old docs once mapped. The offline tests check the code itself for stray globals, typos and broken lookups, and the quest data's build ([page 10](Architecture/10-Data-and-Tools.md#tests)). |
| 3 | **Third-party data and licences.** Carbonite (GPL-3.0) code and data, Leatrix art, Atlas's classic Scholomance picture (Atlas_ClassicWoW, GPL-2.0, `Gfx/Dungeons/Atlas`), Blizzard's own minimap art shipped as cave maps (`Gfx/Caves`: Shadow Hold, Shrine of the Deceiver, Irontree Cavern), FDJ snapshot, Dungeon Questie, GatherMate2 data, vMaNGOS, Wowhead-derived facts, Questie's message format (GPL-3.0; our reader and writer are written from the format, not copied). | Must be settled before a public release. | One `THIRD_PARTY.md`: source, licence, permission, files. |
| 4 | **Web scraping.** The Wowhead reader needs CAPTCHAs and may break. | Not something to depend on. | Keep it an optional offline check whose output is a source snapshot. |

### How the quest data is built

```mermaid
flowchart LR
    S["Seed<br/>(import tools, from saved<br/>copies of their sources)"] --> B["Tools/quest_db/build.py<br/>checks the fixes, applies them<br/>and the recordings with the<br/>addon's own code"]
    F["Hand fixes<br/>(TOML, each with its reason)"] --> B
    R["Everyone's recordings"] --> B
    B --> D["Quest/Data<br/>one finished database"]
    D --> G["The game reads it as it is<br/>(+ your own live recordings,<br/>folded in at once)"]
```

Decided and done on 2026-12-02: the quest data is assembled at build time, not at every login. In web terms it's a **static site generator**: the build resolves everything, the runtime is simpler, and "why is this quest like this?" has one answer you can test in Python (`build.py --why <questID>`). Quest Journal, tracker, pins and Dungeon Journal all read the same built tables. [Page 10](Architecture/10-Data-and-Tools.md#the-quest-database-build) has the details.

**Next:** split `MinimapEngine.lua` (risk 1) before it runs out of room. Use the test plan (2) to close the old docs. Settle third-party permissions (3) before any public release. The [architecture review](Architecture/eval.md) has the reasoning and the measurements.

---

## Glossary

| Term | Meaning |
| --- | --- |
| **uiMap / map id** | The game's id for a map (1449 = Un'Goro Crater, 2482 = Mount Hyjal) |
| **World units** | The map engine's coordinates: one plane per continent, 1 unit = 4.575 yards |
| **Scale** | Map zoom: pixels per world unit. "Zoomed out" means scale 4 or less |
| **Browsing** | The map showing somewhere you aren't (another zone, continent, dungeon or cave) |
| **Floor / level** | One map of a multi-level dungeon |
| **Strata / frame level** | WoW's stacking tiers and the z-index within a tier |
| **Tick** | One run of the map engine's `Update`, up to 20 a second |
| **Start / End string** | `"npcId\|mapId\|32\|x\|y"`: a giver or turn-in and where it stands |
| **Race mask** | A number whose bits are races (Forever adds 2^32 and 2^33) |
| **Chunk** | One `QuestDBn.lua` file, unpacked a bit at a time after login |
| **Seed** | What the import tools made from the sources (`Tools/quest_db/seed`): the quest database before hand fixes and recordings |
| **Hand fix** | One correction no source gets right, with its reason: a TOML entry in `Tools/quest_db/fixes` |
| **The build** | `Tools/quest_db/build.py`: seed + hand fixes + recordings → `Quest/Data`. `--why <questID>` explains a quest; `--check` is run by deploy and release |
| **SavedVariables** | The table the game saves at logout (`WTF/Account/<name>/SavedVariables/AzerothAtlas.lua`) |
| **Taint** | Blizzard's lock on its protected UI during combat |
| **Secure button** | A button allowed to do protected things (target, use an item) when clicked; can't be changed in combat |
| **Secret value** | A value the Forever client hides from addons inside instances |
| **Vignette** | The minimap's skull or star for a rare or treasure |
| **Dungeon mode / Gather / Ready / Run** | The tracker following one dungeon, and its phases ([page 8](Architecture/08-Dungeon-Journal.md)) |
| **Live blips / radar** | Blizzard's minimap shown inside our map while a gathering-tracking buff is on |
| **Carbonite / Questie / FDJ / DGF / FDR / Leatrix / GatherMate2 / Podium** | Other addons whose code or data this one ports, reads or works with. FDJ = Forever Dungeon Journal, DGF = Dungeon Questie (DungeonGuideForever), FDR = Forever Dungeon Routes |
| **Forever** | WoW Forever, the classic-era server this targets; new zones (Hyjal, Riverglades, Shen'dralas, Zephras Isle) are where most data fixes happen |
