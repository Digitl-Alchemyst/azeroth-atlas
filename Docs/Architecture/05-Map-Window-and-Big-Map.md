# 5. The map window, the big map and its controls

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

The [map engine](03-Map-Engine.md) draws; the files here make the window around it and react to you: open, resize, toolbar, menus, clicks, keys and combat.

## Files

| File | Lines | Job |
| --- | --- | --- |
| `Map/MinimapWindow.lua` | 640 | The `MinimapWindow` module: builds the window (an `Nx.Window`), runs the engine's tick, title-bar controls, zoom buttons, speed readout, level bar, M and L keys, strata |
| `Map/BigMap.lua` | 553 | What the window gets when it's big: toolbar, coordinates footer, zone label under the cursor, docked Quest Journal, theme |
| `Map/BigMapThemes.lua` | 643 | Draws the 15 map themes (colour washes, Blizzard frame, Glass, Handheld, Retro TV) |
| `Map/MapContextMenu.lua` | 387 | The right-click menu: goto and waypoint rows, rare spawns on/off, 16 brightness, opacity and size sliders |
| `Map/FilterMenu.lua` | 247 | Which icons show (`profile.MapFilters`) |
| `Map/MouseActions.lua` | 139 | Your own click bindings (Ctrl, Alt, Shift and middle clicks, mouse buttons 4 and 5) |
| `Map/CombatState.lua` | 108 | On combat: big map drops to small, Quest Journal closes; both come back after |
| `Map/MinimapDock.lua` | 555 | The icon bar: other addons' minimap buttons and the mail icon, in a row or column |
| `Map/NativeMinimapHide.lua` | 51 | Hides or shows Blizzard's own minimap (General > Hide Blizzard minimap) |

## Opening the window

```mermaid
sequenceDiagram
    participant You
    participant Key as M key (override binding)
    participant MW as MinimapWindow
    participant Win as Nx.Window
    participant Eng as MinimapEngine
    participant BM as BigMap

    You->>Key: press M
    Key->>MW: AzerothAtlas_ToggleMapSize()
    alt window closed
        MW->>Win: Open(): create window, content frame
        MW->>Eng: TakeOwnership(): tile, marker and icon pools, mouse wiring
        MW->>BM: Attach(): toolbar, footer, label (hidden while small)
        MW->>MW: chrome: Center, Follow, gear, zoom +/-, speed
        Win-->>Eng: content frame OnUpdate calls Update() every frame
    else window open
        MW->>Win: ToggleSize(): maximise or restore
    end
    Eng->>BM: every tick: BigMap:Update() shows or hides the big-map parts
```

**Keys.** `Bindings.xml` declares two bindings, "Toggle map size" and "Toggle Quest Journal". `ApplyKeys` puts them on **M** and **L** as override bindings (Navigation > "M: map size, L: Quest Journal"), and moves the game's own world map and quest log to **Alt+M** and **Alt+L**. Override bindings can't change in combat, so a change waits for combat to end. A third binding clicks the quest item button for the nearest tracked quest (see [Quest system](07-Quest-System.md)).

**Title bar**, right to left: close and maximise, settings gear, **Center**, **Follow**, then the location text. The Filter button and the layer checkboxes that used to be here moved to Settings on 2026-11-16. Zoom +/- sit at the side and the speed readout at the bottom left; all are "chrome" at overlay level +50 ([layers](04-Map-Layers.md)).

## Small and big

There is one window. It counts as **big** when it's maximised or at least 480 pixels wide (`BigMap:IsBig()`). Each tick, `BigMap:Update` shows or hides the big-map parts and repaints the theme if it changed.

```mermaid
flowchart LR
    S["Small map<br/>follows you; Minimap Theme"] -->|"M, or drag to 480 px or wider"| B["Big map<br/>toolbar, coordinates, zone label,<br/>Big Map Theme, clickable travel icons"]
    B -->|"M, or shrink"| S
    B -->|"combat starts"| S2["small (CombatState)"]
    S2 -->|"combat ends"| B
```

| Toolbar button | Does | Through |
| --- | --- | --- |
| My Map | Back to you, at the zoom you had | `MinimapEngine:StopBrowse` |
| Continents | Azeroth, Kalimdor, Eastern Kingdoms, Zephras Isle | `BrowseTo("azeroth")`, `BrowseTo("zone", continent)` |
| Zones | The zones and cities of the continent on show, with level ranges (`ZoneLevels.lua`) | `BrowseTo("zone", id)` |
| Dungeons | Any dungeon or raid with a map | `BrowseTo("dungeon", key)` |
| Filters | The filter menu | `FilterMenu:Toggle` |
| Quests | Docks the Quest Journal to the map's side (or inside its corner if there's no room) | `BigMap:ToggleQuests` |

On the big map only, clicking a zone exit, boat, zeppelin, portal or tram opens the map at the other end, and clicking a dungeon entrance opens its floor map. Blackrock Mountain and Ahn'Qiraj give a small list to pick from. The small map always follows you, so clicks there don't browse. The docked Journal closes when the map closes or shrinks.

## Menus and clicks

```mermaid
flowchart TD
    C["Click on the map"] --> D{"Which click?"}
    D -->|"left drag"| P["Pan (Scrolling)"]
    D -->|"plain right-click"| R["MapContextMenu:<br/>Set goto here / Add a waypoint here / Clear goto,<br/>Rare spawns shown or hidden,<br/>Map layers sliders, Icons sliders"]
    D -->|"Ctrl, Alt or Shift click,<br/>middle, buttons 4 and 5"| M["MouseActions: what you chose<br/>(nothing by default)"]
    D -->|"on an icon"| I["The icon's own handler:<br/>tooltip, click to browse,<br/>right-click menu (players, rares, pins)"]
    W["Mouse wheel"] --> Z["Zoom (ScrollScale)"]
```

Menus open upward near the bottom of the screen and leftward near the right edge, so they never run off it. They close on any click outside them. Menus are frames of our own, not Blizzard's dropdown menus, which taint easily.

**MouseActions jobs:** nothing, set the goto here, add a waypoint here, clear the goto, open the map menu, show where you are, open the zone under the mouse (big map), zoom in, zoom out, switch small/big map, open the Quest Journal. The click types are Ctrl, Alt or Shift with left or right, middle, and buttons 4 and 5; plain left and right stay as drag and menu. Saved in `profile.MinimapWindow.MapMouse`.

## Combat

`CombatState` listens for `PLAYER_REGEN_DISABLED` and `ENABLED`. On entering combat it shrinks the big map and closes the Quest Journal (each can be switched off in Map controls > In combat), and restores them afterwards. Two other parts also wait for combat to end: the M/L key change, and taking over Blizzard's minimap for live blips. Protected actions are blocked in combat, and trying one is what causes "blocked action" popups.

## The icon bar (MinimapDock)

Other addons put buttons on Blizzard's minimap. With Blizzard's minimap hidden, `MinimapDock` collects them (by known names and by scanning the minimap's children) into a bar beside our window, in a row or a column. A mail icon appears there when you have mail. Settings: General > Icon bar: vertical column. It keeps retrying for buttons that appear late, so a button that comes and goes doesn't leave a gap.

Docked buttons are moved into the bar's frame (`SetParent`), so the bar must answer what their old parent did. Blizzard's mail icon calls its parent's `Layout()` on every mail update, so the bar has a `Layout()` that lays it out again on the next frame. Before 2026-12-02 it had none, and every mail change raised an error (see the [review](eval.md#1-the-mail-icon-error)).

## Sharp edges

- **The big map is not a separate window.** Size decides it. Anything big-map-only (clickable travel icons, other addons' pins, toolbar) checks `IsBig()` and must cope with the window changing size mid-drag.
- **Browsing and moving.** Shrinking or closing the big map always goes back to My Map (your request, 2026-11-17, `BigMap:Update` / `OnMapHidden`). Moving to a new zone while browsing on the big map is still open: the view stays on what you were browsing. See the test plan's "Decisions waiting for you".
- **Blizzard code still runs on docked buttons.** A button moved into the icon bar keeps its own scripts, and they may call methods on their parent. If a newly docked Blizzard button errors, look for a parent method it expects, as the mail icon expected `Layout()`.
- **`MinimapWindow` started as "phase 2 scaffolding".** Its header still describes that; the real job is the table at the top of this page.
