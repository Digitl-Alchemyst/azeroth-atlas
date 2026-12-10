# 3. The map engine

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02. Layers and overlays have [their own page](04-Map-Layers.md); the window around the map is on [page 5](05-Map-Window-and-Big-Map.md).

`Map/MinimapEngine.lua` (6,330 lines) draws the map. Despite the name it is **not** Blizzard's minimap: it is a canvas of our own, built from the game's map art (`C_Map.GetMapArtLayerTextures`) and the minimap's ground tiles, with our own player marker and our own icons on top. It's a port of Carbonite's `Nx.Map`, which is why the code says `Nx.` (`local Nx = AzerothAtlas`) and `MinimapEngine` is also reachable as `AzerothAtlas.Map`.

## Files

| File | Job |
| --- | --- |
| `Map/MinimapEngine.lua` | State, the per-frame tick, position, zoom and pan, art and tiles, city, dungeon and cave maps, service, quest and gather icons, goto, corpse and route trails, browsing, input, debug overlay |
| `Map/DungeonPins.lua`, `DungeonRooms.lua`, `RarePins.lua`, `PlayerBlips.lua`, `AddonPins.lua` | **More `MinimapEngine` methods**, kept in their own files: dungeon pins, room shapes, rare stars, player dots, other addons' pins |
| `Map/ZoomController.lua` | Zoom and pan targets (`SetScale`, `Move`); the engine eases towards them each tick |
| `Map/ScrollScale.lua` | How far one mouse-wheel step zooms |
| `Map/Data/NxMapData.lua` | Carbonite's zone and continent catalogue: `MapInfo`, `MapWorldInfo` (each zone's place and size in world space), `MapZones[continent]`, `ContCnt` |
| `Map/Data/ExplorationOverlays.lua` | Each zone's "revealed" art pieces (the Art Map layer) |
| `Map/Data/MinimapTiles.lua`, `MinimapRuntime.lua`, `MinimapBindings.lua` | Which ground tile files exist, and how they map to world space (the Terrain layer) |
| `Map/Data/CaveMaps.lua`, `CaveMapsBuilt.lua`, `CaveExits.lua`, `CaveDoors.lua`, `DungeonRoomData.lua`, `LeatrixDungeonPins.lua`, `DungeonJournalData.lua`, `BakedPortraits.lua`, `DungeonExtraPins.lua` | Caves, dungeon rooms and pins (see [Dungeon Journal](08-Dungeon-Journal.md#the-map-side)) |

## World space: the one coordinate system

Everything the map places is converted to **world units** first: one flat plane per continent, where 1 unit is 4.575 yards. Zone positions (the "x, y" percentages players use) become world units through `GetWorldPos(mapId, x, y)`, using the zone's row in `MapWorldInfo`. The quest module, the arrow, travel routing and waypoints all use the same space, so distances and bearings can be computed anywhere without the map window being open.

```mermaid
flowchart LR
    Z["Zone position<br/>mapId 1429, 42.5%, 65.1%"] -->|"GetWorldPos<br/>(MapWorldInfo row)"| W["World units<br/>continent-wide, 1 = 4.575 yd"]
    G["Game API<br/>C_Map.GetPlayerMapPosition"] --> Z
    W -->|"(x - MapPosX) x Scale<br/>+ half the window"| S["Screen pixels<br/>inside the map window"]
    W --> D["Distances, bearings:<br/>arrow, routing, travel"]
```

| Engine field | Meaning |
| --- | --- |
| `PlyrX`, `PlyrY`, `PlyrDir`, `PlyrSpeed` | You, in world units; facing; speed (yards per second) |
| `PlyrCont`, `PlyrZone`, `PlyrMapId` | Where you are in the catalogue |
| `MapPosX`, `MapPosY`, `Scale` | The **target** view: the world point at the window's centre, and pixels per world unit |
| `MapPosXDraw`, `MapPosYDraw`, `ScaleDraw` | The view **drawn now**, easing towards the target over a few frames |
| `MapW`, `MapH` | Window size in pixels |
| `DUNGEON_CONT` (99) | A pretend continent for instance maps: dungeons, raids, battlegrounds |
| `Browse*` | What you're looking at when it isn't where you are (browsing) |

Continents are numbered by position in `MapZones` (Kalimdor, Eastern Kingdoms, Zephras Isle...). A map id with no row in the catalogue has no continent, and the engine can't place it outdoors. That's why every new Forever zone needs a catalogue row.

## The tick: what happens every frame

The map window's content frame runs `MinimapEngine:Update(elapsed)` from its `OnUpdate` script, capped at **20 times a second** (0.05 s). The window must be open; with it closed nothing below runs. The arrow and routing work without it.

```mermaid
flowchart TD
    T0["Update(elapsed)<br/>skip if under 0.05 s since the last one"] --> T1["Drag: move the view with the mouse"]
    T1 --> T2["Ease view: ScaleDraw / MapPosDraw towards target"]
    T2 --> T3["RefreshCurrentZone: which zone, continent, dungeon"]
    T3 --> T4["Player position: C_Map, then world units;<br/>speed; facing"]
    T4 --> T5["Center/Follow: move or zoom the view to you<br/>(unless browsing, dragging or off your floor)"]
    T5 --> T6["UpdateTitle"]
    T6 --> T7{"ScaleDraw at or below 4?<br/>(zoomed out)"}
    T7 -->|yes| T8["Base: continent backdrop<br/>Art Map: revealed zone art"]
    T7 -->|no| T9["hide Base and Art Map"]
    T8 --> T10["Terrain: ground tiles (always)"]
    T9 --> T10
    T10 --> T11["City / dungeon map, cave map, subzone labels"]
    T11 --> T12["Player marker, movement trail"]
    T12 --> T13["Goto, corpse and quest-route trails"]
    T13 --> T14["Service icons (every tick)<br/>Quest icons (re-read every 2 s)<br/>Quest areas (QuestOverlay)"]
    T14 --> T15["Gather icons + rare stars (every 0.1 s)"]
    T15 --> T16["Live blips (tracking check every 1 s)"]
    T16 --> T17["Dungeon pins, other addons' pins,<br/>battleground unit positions, player dots"]
    T17 --> T18["Window strata, level bar, big map toolbar"]
    T18 --> T19["Debug overlay (if on)"]
```

Each risky step from T14 on runs inside `pcall`; a failure is logged once and the rest still draw. `self.TickStage` records how far the last tick got, and `/aatlas where` prints it, which helps when the map freezes.

| Throttle | Value | Why |
| --- | --- | --- |
| Whole tick | 0.05 s | Carbonite's rate; smooth enough for panning |
| Quest icons re-read | 2 s | Quest state changes rarely; positions update every tick |
| Gather icons and rare stars | 0.1 s | Hundreds of fixed points |
| Gathering-tracking check (live blips) | 1 s | Polling a buff |
| Service icons re-read | on zone change | Static data; positions update every tick |

## Where am I?

`RefreshCurrentZone` asks the game for your map (`C_Map.GetBestMapForUnit`), finds its continent, and handles the special cases:

| Place | How it's drawn |
| --- | --- |
| Outdoor zone | Continent art, revealed zone art and ground tiles |
| Main city (6 map ids, `CITY_MAPS`) | The city's own art over the ground tiles (City layer); optional zoom-in on entering (`CityMapZoom`) |
| Dungeon or raid | `RegisterInstanceMap` puts it on `DUNGEON_CONT`. Floors come from the client's art, Leatrix's dungeon art, Forever Dungeon Journal's maps, or a picture we ship (`BUNDLED_ART`: Atlas's Scholomance, the user's picture of The Barrow Deeps, a raid the game has no map for). Scholomance, whose game maps are the Pandaria redesign, takes Leatrix's classic levels in the game maps' frame (`CUSTOM_ART` with `clientMap`), or without Leatrix the Atlas picture we ship (`BUNDLED_ART`). Blackrock Spire is one instance (229) with nine levels; the big map's Dungeons menu lists it as two, "Blackrock Spire (Lower)" (the game's six levels) and "(Upper)" (the three tile levels), and the level bar and its arrows keep to the wing on show (`WING_SPLIT`, `FloorWing`, `BrowseTo`'s `wing`) (custom floors get ids from 900000). A level bar switches floors. Some dungeons don't report your position: the map shows, the marker hides (`PlyrPosUnknown`). |
| Battleground | Same canvas as a one-floor dungeon. You and your group come from the game's own unit-position frame (`UpdateUnitPositions`), because the usual position call returns nothing there. |
| Cave or mine | `UpdateCaveState` watches `IsIndoors()` near a known cave rectangle (`CaveMaps.lua`; `CaveMapsBuilt.lua` for caves Blizzard drew no map for, whose `mask` footprint must hold you too). It waits 2 seconds before closing at the mouth, so a flicker doesn't close it. Cave mouths you walk through are learned (`CaveExits`); every cave's doorways also come from its model (`CaveDoors.lua`). A cave can also be opened from its pin on the zone map, and closed with an X. Quests done inside sit at the doorway until the cave is open (`CaveDrawn`) or you're in it ([page 12](12-Cave-Maps.md#the-fold-in-play)). |

## Zoom and pan

- **Zoom** sets a target `Scale`; `Update` eases `ScaleDraw` towards it. The mouse wheel goes through `ScrollScale:Compute`, and the +/- buttons step by 2.
- **Pan** by dragging (`OnMouseDown` starts `Scrolling`; `Update` moves the view by the cursor's movement).
- **Center** (saved as `AutoFollow`) keeps you in the middle. Off, a manual pan stays where you put it.
- **Follow** (saved as `AutoScale`) zooms so that you and your destination (goto, corpse or routed quest) are both in view (`AutoScaleTarget`).
- **Browsing**: `BrowseTo(kind, id)` shows another continent, zone, dungeon or cave without moving you; Center and Follow pause. `StopBrowse` (My Map) goes back to your view at the zoom you had. The big map's toolbar, the dungeon menu and clicks on travel icons all browse.

## Debug tools

| Tool | Shows |
| --- | --- |
| Settings > General > Debug mode, or `/aatlas dbgoverlay` | A text overlay: map ids, continent, tiles drawn, position, goto, corpse, live-blip state |
| `/aatlas where` | Position, map ids and the last tick stage |
| `/aatlas cave` | Cave detection state |
| `/aatlas hideart`, `hidebase`, `hideterrain` | Switch one art layer (saved; same as Settings) |

## Sharp edges

- **One 6,300-line file.** Its seams are already visible (tiles, area maps, caves, icons, trails, browsing, input) and five extension files exist. Split along those seams when a part is next changed; no big-bang refactor.
- **`TakeOwnership` keeps its old name** though it no longer takes over Blizzard's minimap: it sets up the engine's own frames in our window.
- **The engine stops when the window closes.** Anything that must work with the map closed (the arrow, routing, rares detection, travel) has to live outside the tick. It does today; keep it that way.
- **Forever's custom zones** need catalogue rows, art and tiles. Zephras Isle has no continent art, so zooming past its edge shows blank (a known, accepted gap).
