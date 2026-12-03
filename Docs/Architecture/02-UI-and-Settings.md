# 2. UI kit, themes and the settings window

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

The `UI/` folder is the addon's component library: windows, buttons, tab bars, skins and icon choices. `Settings/SettingsWindow.lua` is the biggest consumer of all of it.

## Two window classes

The addon has two kinds of window, for historical reasons:

| | `Nx.Window` (`UI/Window.lua`, 2,075 lines) | `AzerothAtlas.UI.Window` (`UI/SmallWindow.lua`, 131 lines) |
| --- | --- | --- |
| Origin | Carbonite's real window class, copied nearly line for line | A small window, via AlchemyNavigation |
| Features | Resize from any edge or corner, maximise/minimise, layout modes, saved layouts (`profile.Map`, `WindowLayouts`), hover fade | Title bar, close button, drag (`Mixins/Draggable`), corner resize (`Mixins/Resizable`), Esc closes, a content frame |
| Used by | **The map window only** | Quest Tracker, Quest Journal (which also hosts the Dungeon Journal), Dungeon Run window, Settings |

`UI/Button.lua` is Carbonite's button class, used only by `Nx.Window`'s close and maximise buttons. `UI/Widget.lua` makes skinned frames and scroll frames. `UI/TabBar.lua` makes tab strips (the Quest Journal's two tabs).

```mermaid
flowchart TB
    subgraph Carbonite["Carbonite port"]
        NXW["Nx.Window<br/>UI/Window.lua"]
        BTN["Nx.Button<br/>UI/Button.lua"]
        SKIN["Nx.Skin<br/>UI/Skin.lua: 12 window skins"]
        NXW --> BTN
        NXW --> SKIN
    end
    subgraph Small["Small window kit"]
        SW["UI.Window<br/>UI/SmallWindow.lua"]
        DR["Mixins: Draggable, Resizable"]
        WID["Widget: frames, scroll frames"]
        TAB["TabBar"]
        SW --> DR
        SW --> WID
    end
    SW -->|"ApplySkin()"| SKIN
    MAPW["Map window"] --> NXW
    TRK["Quest Tracker"] --> SW
    JRN["Quest Journal + Dungeon Journal"] --> SW
    JRN --> TAB
    RUN["Dungeon Run window"] --> SW
    SET["Settings"] --> SW
```

## Looks: skins, themes and icon choices

Three separate systems, all picked on the Settings **Style** page:

| System | File | What it changes | Saved as |
| --- | --- | --- | --- |
| **Window skins** (12) | `UI/Skin.lua` | Backdrop, border and colours of every window: Modern Dark, Blackout, Glass, Class Color, Faction, ... | `profile.Skin.Name` |
| **Map themes** (15, from Leatrix Maps) | `Map/BigMapThemes.lua` (colours in `UI/ThemeLibrary.lua`) | The map window's frame: Classic, Warm, Charcoal, the colour washes, Rainbow, Blizzard, Glass, Handheld, Retro TV | `profile.MinimapWindow.MinimapTheme`, `.BigMapTheme` |
| **Icon choices** (11 categories) | `UI/StyleOptions.lua` | One texture each: trail arrow, goto marker, quest turn-in, quest giver, quest objective, quest arrow, dungeon entrance, zone transition, flight master, spirit healer, player marker | `profile.Style[category]` |

How the map window decides what to wear:

```mermaid
flowchart TD
    A{"Is the map big?<br/>(maximised, or at least 480 px wide)"}
    A -->|no| M["Minimap Theme row"]
    A -->|yes| B["Big Map Theme row"]
    B -->|"Same as the minimap"| M
    B -->|"a skin or a map theme"| W["wear that"]
    M -->|"a window skin"| S["Skin:Set: restyles every window"]
    M -->|"a map theme"| T["theme on the map window only"]
```

`StyleOptions` options come in three shapes: a plain texture `{ tex = path }`, a Blizzard atlas `{ atlas = name }`, or a crop of a sheet `{ tex = path, coords = {l, r, t, b} }`. `StyleOptions:ApplyIcon(texture, category)` handles all three; the map engine and the arrow call it, so a new icon option needs no engine change.

`UI/ThemeLibrary.lua` is a "parts bin": Leatrix's 15 palettes, how its art themes are built, and the paths of the game textures they use ([Docs/Themes.md](../Themes.md) describes them). Its icons are sliced into `Gfx/Themes/Leatrix/` by `Tools/one_off_imports/slice_leatrix_sheet.py`.

## Settings window

`/aatlas settings`, or the gear on the map's title bar. 820 x 620 since 2026-11-29: a sidebar of short pages in five groups. Each page is a `build*` function in `Settings/SettingsWindow.lua`. They read and write the owning module's saved data directly, then nudge it to redraw: `Core:SetOpt` fires `QUEST_OPTION_CHANGED`; map options call the engine's refresh functions.

| Group | Page | Holds | Saved in |
| --- | --- | --- | --- |
| General | General | Hide Blizzard's minimap, debug mode, icon bar as a column | `profile.MinimapWindow` |
| | Style | Minimap Theme, Big Map Theme, the 11 icon categories | `profile.Skin`, `profile.Style`, `profile.MinimapWindow` |
| Map | Layers & icons | Map layers (Base, Art Map, Terrain, City, Dungeon), subzone names, map icon filters, player dots, sharing your position | `profile.MapLayers`, `profile.MapFilters`, `profile.MinimapWindow` |
| | Map controls | Mouse clicks, city zoom, the brightness and opacity sliders (except gathering's), in-combat behaviour, big map coordinates and zone label | `profile.MinimapWindow`, root profile |
| | Navigation | Travel routes, follow your flight, act as TomTom, Center, Follow, M/L keys, movement trail | `profile.MinimapWindow` |
| | Gathering | Three groups (herbs, ore and fishing; treasure; other), each with show on the map, icons, icon size and backdrop. Record gathered nodes, clear them, GatherMate2 import | `profile.MapFilters`, root profile (sliders), `global.GatheredNodes`, `global.GatherImport` |
| Quests | Quest Tracker | What the tracker shows | `profile.Quest` |
| | Arrow | Arrow options and extras, size and offsets | `profile.Quest` |
| | Quest Journal | Chain parts, dungeon-chain flags, quest IDs, link text | `profile.Quest` |
| | Quest text | Side panel, dark mode, parchment, text size | `profile.Quest` |
| | Progress & group | Messages to the group, sounds, tooltips, auto-watch | `profile.Quest` |
| Dungeons | Dungeon Journal | Folded cards, Find group and LFG Forever buttons, delete all runs | `profile.Quest`, `char.Quest.DungeonRuns` |
| | Dungeon mode | Auto-focus on entering, tracker options, group messages | `profile.Quest` |
| | Dungeon Run window | Show it, portrait size, reset the run | `profile.Quest` |
| | Loot & rares | Wanted-loot alerts, rare alerts, open-world scanning | `profile.Quest` |
| | Dungeon maps | Dungeon maps on/off, numbered quest spots, zoom | `profile.MinimapWindow`, `profile.Quest` |
| Advanced | Debug | Quest debug mode (simulate quests), look up a quest, recording on/off, export | `profile.Quest`, `char.Quest.Debug` |

The page last open is remembered (`SettingsPage`). The Settings window lists the quest options by hand; there is no single option registry, so a new option needs a line in `Quest.lua`'s defaults **and** a line on its page.

## Sharp edges

- **Two window classes.** Fixes to dragging, resizing or skinning may need doing twice. The map window keeps `Nx.Window` for its free-edge resize. Nothing else needs it.
- **Old names.** "Quest List" in code (`QuestList.lua`, `List`, `AzerothAtlasQuestList`) is the **Quest Journal** on screen. "Minimap" in code (`MinimapWindow`, `MinimapEngine`) is the map window, which is not Blizzard's minimap.
- **`UI/Window.lua` is still mostly Carbonite's code**, with `Nx.` names. Treat it as vendored: change it only when needed, and note it in the file's header.
