# 1. Core: start-up, modules, events, saved data

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

Core is the addon's shell: it starts everything, gives the other parts a way to talk without knowing each other, and keeps settings on disk. It is small (about 620 lines in `Core/`), but everything depends on it.

## Files

| File | Lines | Job | JS analogy |
| --- | --- | --- | --- |
| `Core/Bootstrap.lua` | 59 | Creates the one global `AzerothAtlas` table (an AceAddon) and turns three game events into the addon's own lifecycle events | `index.js` |
| `Core/Logger.lua` | 83 | `Logger:Get("Map"):warn(...)`: chat output with a prefix and a level (DEBUG/INFO/WARN/ERROR) | `console` with levels |
| `Core/EventBus.lua` | 77 | Publish/subscribe between parts of the addon | an `EventEmitter` |
| `Core/Module.lua` | 103 | `Module:New(name, spec)`: an AceAddon module with saved defaults and a logger | a base class |
| `Core/SavedVariables.lua` | 87 | Binds `AzerothAtlasDB` (AceDB) and merges each module's defaults into it | `localStorage` wrapper |
| `Core/SlashCommands.lua` | 60 | Owns `/aatlas`; other files register subcommands | a CLI router |
| `Core/ErrorLog.lua` | 153 | Keeps Lua errors and warnings in saved data; `/aatlas errors` | Sentry, offline |
| `Compat/Expansion.lua` | 40 | "Is this WoW Forever?" and feature flags | feature detection |
| `Locales/enUS.lua` | 16 | English strings (few; most text is inline) | i18n file |
| `Util/ColorParse.lua`, `Util/UiHelpers.lua` | 175 | Small helpers from Carbonite (`Nx.Split`, colour strings, mouse-over, snap to screen) | utils |
| `Util/Group.lua` | 20 | `GroupChannel()`: the chat channel that reaches your group; `GROUP_CHANNELS`: the ones group messages arrive on ([page 11](11-Addon-Messages.md)) | utils |

## Start-up

Every file runs once, top to bottom, in the order the `.toc` and `.xml` files list them. That defines tables and functions and loads the data; nothing is shown yet. Then the game sends three events:

```mermaid
sequenceDiagram
    participant WoW as WoW client
    participant Boot as Bootstrap
    participant Bus as EventBus
    participant SV as SavedVariables
    participant Slash as SlashCommands / ErrorLog
    participant Mods as Modules: MinimapWindow, Quest

    WoW->>WoW: run every file in load order
    WoW->>Boot: ADDON_LOADED (once)
    Boot->>Bus: AZEROTHATLAS_LOADED
    WoW->>Boot: PLAYER_LOGIN (once)
    Boot->>Bus: AZEROTHATLAS_INITIALIZE
    Bus->>SV: bind AzerothAtlasDB, merge defaults
    Note over SV: Skin also loads the saved skin here
    WoW->>Boot: PLAYER_ENTERING_WORLD (every loading screen)
    Boot->>Bus: AZEROTHATLAS_ENABLE
    Bus->>Slash: create /aatlas, hook the error handler
    Bus->>Mods: OnEnable()
    Mods->>Mods: Quest Core:Start() runs 26 pieces in order
```

**`AZEROTHATLAS_ENABLE` fires after every loading screen**, not only at login. Everything that listens to it must cope with running twice. `Core:Start` does (`if self.Started then return end`); keep that pattern for anything new.

## Two kinds of "module"

Only two parts are real AceAddon modules made with `Module:New`:

| Module | File | Saved settings live in |
| --- | --- | --- |
| `MinimapWindow` | `Map/MinimapWindow.lua` | `profile.MinimapWindow` |
| `Quest` | `Quest/Quest.lua` (its `Core`) | `profile.Quest`, `char.Quest`, `global.Quest` |

Everything else is a **piece**: a plain table hung on a namespace, like a singleton service.

| Namespace | Pieces | Example |
| --- | --- | --- |
| `AzerothAtlas.Modules.Map` | `MinimapEngine` (also `AzerothAtlas.Map`), `MinimapWindow`, `BigMap`, `BigMapThemes`, `ZoomController`, `ScrollScale`, `Travel`, `Waypoints`, `MouseActions`, `CombatState`, `GatherRecorder`, `MinimapDock`, `MapContextMenu`, `FilterMenu`, `NativeMinimapHide` | `AzerothAtlas.Modules.Map.Travel:NextLeg(t)` |
| `AzerothAtlas.Modules.Quest` (`Q`) | `Core`, `Catalog`, `Rules`, `State`, `Routing`, `Pins`, `Tracker`, `List`, the 11 `Dungeon*` pieces, ... | `Q.Catalog:GetEndpoints(id)` |
| `AzerothAtlas.UI` | `Window`, `Widget`, `TabBar`, `StyleOptions`, `ThemeLibrary`, `Mixins` | `AzerothAtlas.UI.Window:Create{...}` |
| `AzerothAtlas` (top level, Carbonite style) | `Window` (`Nx.Window`), `Button`, `Skin`, `Map` | `local Nx = AzerothAtlas` |
| `AzerothAtlas.Core` | `EventBus`, `Logger`, `Module`, `SlashCommands`, `ErrorLog` | `AzerothAtlas.Core.EventBus:Fire(...)` |

The Quest module starts its pieces itself, in a fixed order, each inside `pcall` so one failure doesn't stop the rest (see [Quest system](07-Quest-System.md#start-up)). Map pieces start when the map window first opens, or at file load.

## EventBus

`EventBus:Subscribe(event, fn)`, `EventBus:Fire(event, ...)`. It wraps Ace's CallbackHandler with two fixes that matter:

1. **Every subscription gets its own owner.** CallbackHandler keys subscriptions by `(event, self)`. With the plain colon call, `self` is always the bus, so each new subscriber would replace the last. The wrapper hands each one a unique owner, and the same function subscribed twice is ignored.
2. **Each subscriber runs inside `pcall`.** One subscriber's error is logged and the others still run. Without this, a crash in one `AZEROTHATLAS_ENABLE` listener would stop `/aatlas` from ever being created.

| Event | Fired by | Means |
| --- | --- | --- |
| `AZEROTHATLAS_LOADED` | Bootstrap | Our files are loaded |
| `AZEROTHATLAS_INITIALIZE` | Bootstrap | Saved data can be bound |
| `AZEROTHATLAS_ENABLE` | Bootstrap | Start working (after every loading screen) |
| `MODULE_ENABLED` / `MODULE_DISABLED` | Module | An AceAddon module switched on or off |

The quest and dungeon events are listed in the [main guide](../ARCHITECTURE.md#the-eventbus-events).

## Saved data (`AzerothAtlasDB`)

AceDB stores one table per account, written to `WTF/Account/<account>/SavedVariables/AzerothAtlas.lua` **only at logout or `/reload`** (a crash loses what changed since). It has three scopes:

```mermaid
flowchart LR
    DB[("AzerothAtlasDB")] --> P["profile<br/>(shared by characters on the same profile)"]
    DB --> C["char<br/>(this character)"]
    DB --> G["global<br/>(the whole account)"]
    P --> P1["MinimapWindow: map options"]
    P --> P2["Quest: quest options, arrow anchor"]
    P --> P3["root keys: MapFilters, MapLayers, Skin,<br/>Style, Map + WindowLayouts (window sizes),<br/>brightness sliders"]
    C --> C1["Quest: Unwatched, Collapsed, ListOpen,<br/>DungeonFocus, DungeonRuns, DungeonWishlist,<br/>DungeonRares, Debug, DebugSim"]
    G --> G1["ErrorLog"]
    G --> G2["QuestCollect (recordings), Export,<br/>ExportPending, LastExport"]
    G --> G3["GatheredNodes, GatherImport,<br/>FlightTimes, FDJSnapshot"]
```

`bind()` runs at `AZEROTHATLAS_INITIALIZE`. It copies each module's defaults into the scopes **only where the key is missing** (your values are never overwritten), then gives each module a view: `mod:DB().profile` is `db.profile[<module name>]`. Some older map settings sit on the root profile instead (`AzerothAtlas.db.profile.MapFilters`); they work the same way, but you have to know where to look.

The quest options have their defaults in a table in `Quest/Quest.lua` and are read through `Core:Opt(key)`. That returns the default when nothing is saved, so new options need no migration. `Core:SetOpt` saves and fires `QUEST_OPTION_CHANGED`.

## `/aatlas` commands

`SlashCommands:Register(name, handler, help)`; `/aatlas` alone prints the list.

| Command | Owner | Does |
| --- | --- | --- |
| `settings` | SettingsWindow | Opens the settings |
| `minimap`, `showmap` | MinimapWindow | Opens the map window, hides/shows Blizzard's minimap |
| `quest ...` | Quest | Status, `quest dump <id>`, recording commands |
| `dungeon ...` | Quest | Focus a dungeon: `dungeon wailing`, `dungeon off`, `dungeon help` |
| `errors` | ErrorLog | Lists saved errors |
| `debug` | Core | Logger to DEBUG |
| `way` (and `/way`, `/cway`, `/wayb`) | Waypoints | Waypoints, TomTom style |
| `blips` | PlayerBlips | Player dot diagnostics |
| `fdjsnapshot` | DungeonJournalSnapshot | Copies Forever Dungeon Journal's data into saved data (for `import_fdj_snapshot.py`) |
| `where`, `cave`, `dbgoverlay` | MinimapEngine | Position and cave diagnostics, debug overlay |
| `hideart`, `hidebase`, `hideterrain` | MinimapEngine | Map layer switches (same as Settings) |
| `scanblips`, `diffblips`, `mmpassengers` | MinimapEngine | Diagnostics from the minimap-blip research (kept on purpose) |

## Error handling

Three layers keep one broken feature from taking down the rest:

| Layer | Where | Effect |
| --- | --- | --- |
| `pcall` around each quest piece's start | `Quest/Quest.lua` | A piece that fails to start is logged; the others start |
| `pcall` around each draw step in the map tick | `MinimapEngine:Update` | A failing layer (quest overlay, rare pins, dungeon pins, player blips, big map...) is logged **once per distinct error** and the rest of the map still draws |
| `pcall` around each EventBus subscriber | `Core/EventBus.lua` | One listener's error doesn't stop the others |

`ErrorLog` saves every warning and error, plus Lua errors raised in our own files (it hooks the game's error handler, then passes the error on to BugSack or the default popup). An error counts as ours when our folder is in its message or on its call stack. The handler's own lines are dropped from the stack first, since they're in our folder too and would make every error look like ours. It keeps one entry per distinct message with a count, at most 100, oldest dropped first. Read it with `/aatlas errors` (`/aatlas errors clear` empties it), in Settings > Debug, or in the SavedVariables file.

## Sharp edges

- **Globals by accident.** A missing `local` creates a global. The tests' globals check ([page 10](10-Data-and-Tools.md#tests)) fails on one.
- **Load order is the dependency graph.** A file can only use, at load time, what earlier files defined. `Map` loads before `Quest`, so Map code that needs Quest asks for it at call time through `Map/QuestLink.lua` (`QuestLink:Get("Pins")`, nil until it's there), which declares every quest part the map uses. That's why the code has many `X and X.Y` guards.
- **Two settings shapes.** Module views (`mod:DB().profile`) next to root keys (`db.profile.MapFilters`). The [settings page map](02-UI-and-Settings.md#settings-window) lists where each page saves.
