# 4. Map layers and overlays

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02. Replaces `Docs/layers.md` (2026-11-16).

WoW decides what is drawn on top of what in two steps:

1. **Strata**: a few named tiers, lowest to highest: `BACKGROUND`, `LOW`, `MEDIUM`, `HIGH`, `DIALOG`, `FULLSCREEN`, `FULLSCREEN_DIALOG`, `TOOLTIP`. A frame in a higher tier is always on top.
2. **Frame level**: a number within a tier. Higher is on top. Two frames on the **same** level have no promised order.

In CSS terms, strata are stacking contexts and the frame level is `z-index` inside one.

## The whole screen: which tier each window uses

```mermaid
flowchart BT
    LOW["LOW<br/>quest arrow and its target button"]
    MED["MEDIUM<br/>icon dock (other addons' minimap buttons)"]
    HIGH["HIGH<br/>Quest Tracker, Dungeon Run window,<br/>quest item buttons, rare popup"]
    DIA["DIALOG<br/>the map window and its art and icons;<br/>wanted-loot roll popup"]
    FS["FULLSCREEN<br/>the map's overlay: player marker,<br/>buttons (chrome), live-blip radar"]
    FSD["FULLSCREEN_DIALOG<br/>Quest Journal (and Dungeon Journal),<br/>Settings, quest text panel, run details"]
    TT["TOOLTIP<br/>every menu: map right-click, filters,<br/>big map menus, quest and pin menus;<br/>debug overlay"]
    LOW --> MED --> HIGH --> DIA --> FS --> FSD --> TT
```

The map sits in `DIALOG` (since 2026-11-16) so that other addons' action bars, unit frames and raid frames (`MEDIUM`/`HIGH`) can't show through it. Anything that must open over the map uses `FULLSCREEN_DIALOG` or `TOOLTIP`. `MinimapWindow:SyncStrata` re-applies the map's tiers every tick; it costs only a few string compares, and other addons sometimes change them.

## Inside the map: the layer stack

Levels are offsets above the map's content frame (`*_LEVEL_OFFSET` in `MinimapEngine.lua`).

```mermaid
flowchart BT
    L1["+1 Base<br/>continent backdrop"]
    L2["+2 Art Map<br/>zones' revealed art"]
    L3["+3 Terrain<br/>minimap ground tiles"]
    L4["+4 City / Dungeon map<br/>and the quest areas (QuestOverlay)"]
    L5["+5 gather icon backdrop"]
    L6["+6 Service layer<br/>services, travel, gather nodes, quest pins,<br/>trails and goto/corpse markers, dungeon pins"]
    L7["+7 player dots, rare stars<br/>+8 other addons' pins"]
    O1["overlay tier +1: live-blip radar"]
    O30["overlay tier +30: player marker"]
    O50["overlay tier +50: chrome (zoom, Center, Follow, gear, speed)"]
    L1 --> L2 --> L3 --> L4 --> L5 --> L6 --> L7 --> O1 --> O30 --> O50
```

| Level | Layer | Shows | Visible when | Switch | Brightness slider |
| --- | --- | --- | --- | --- | --- |
| +1 | **Base** | One flat backdrop of the continent | Zoomed out (`ScaleDraw` at or below 4) and the view reaches past your zone | Layers & icons: Base | Zone art |
| +2 | **Art Map** | Each zone's "revealed" art, stitched across the continent; your zone at full brightness, others at 80% | Zoomed out (scale at or below 4) | Layers & icons: Art Map | Zone art; Unexplored areas |
| +3 | **Terrain** | Close-up ground tiles, a grid of 2 to 40 tiles that grows with the window and zoom | Always | Layers & icons: Terrain | Terrain (manual only, never fades by itself) |
| +4 | **City / Dungeon map** | A main city's or dungeon floor's own art | Inside a city, dungeon, raid or battleground (and when browsing one) | Layers & icons: City, Dungeon | City maps; Dungeon maps |
| +4 | **Quest areas** | Shaded objective areas, patrol and escort lines, numbered steps | A tracked or hovered quest has areas here | Settings (quest areas), filters | Quest areas |
| +5 | gather backdrop | Dark rounded square behind each gather icon | With its icon | Gathering filters | Backdrop, one per gathering group |
| +6 | **Service** | Mailbox, inn, bank, auction house, flight master, spirit healer, trainers, dungeon entrances, caves, zone exits, boats, zeppelins, portals, trams, guard flags; gather nodes; quest givers, objectives and turn-ins; goto, waypoint, corpse and route trails and markers; dungeon bosses and level exits | Per filter | Filter menu | Map icons, Map icon size, Quest icons, Dungeon boss size, Dungeon icon size; each gathering group's icons and icon size ([page 9](09-Map-Content.md#gathering)) |
| +7 | Players, rares | Party, raid, guild, friend and enemy dots; rare spawn stars | Per filter | Layers & icons: Players; filter: Rare Spawns | Rare icons, Rare icon size |
| +8 | Other addons' pins | Questie, HandyNotes, GatherMate2 pins | Big map only | Filter: Other addons' pins | |
| overlay +1 | **Radar** | Blizzard's own minimap, moved under our window, to show the gathering blips the game draws itself; a green sweep on top | While Find Herbs, Minerals or Fish is active | Automatic | |
| overlay +30 | Player marker | You | Always (hidden in dungeons that don't report your position) | | |
| overlay +50 | Chrome | Zoom buttons, Center, Follow, settings gear, speed readout | Always | | |

Inside the Service layer every icon shares one level (a simplification you chose on 2026-11-11), so two different icon types on the same pixel have no fixed order.

### What shows at which zoom

```mermaid
flowchart LR
    subgraph Out["Zoomed out: scale at or below 4"]
        O1["Base"] --- O2["Art Map"] --- O3["Terrain"]
    end
    subgraph In["Zoomed in: scale above 4"]
        I3["Terrain only"]
    end
    subgraph Place["Inside a city, dungeon or battleground (any zoom)"]
        P4["City / Dungeon map over Terrain"]
    end
    Out -->|"zoom in"| In
    In -->|"zoom out"| Out
```

### "Art Map" used to mean something else

Old test docs (Phase 11 to 14) use the names as they were on 2026-11-11, which changed several times that day:

| When | "Art Map" meant | Now called |
| --- | --- | --- |
| Before step 20 | Zone-level art tiles (`TileFrms`, `UpdateWorldArt`) | Removed |
| Step 20 | Those, plus a continent-level backdrop | The continent backdrop is now **Base** |
| Step 21, 6th follow-up | The zones' revealed overlay art | **Art Map** (today) |

`TileFrms` came back on 2026-11-16 as the pool for the **City / Dungeon** layer.

## Who draws each icon, and how often

| Provider | File | Data | Refresh |
| --- | --- | --- | --- |
| Services, travel, entrances, caves | `MinimapEngine` (`RefreshServiceIcons` / `UpdateServiceIcons`) | `Map/Data/Guide*.lua`, `ZoneArrowAngles`, `CaveMaps` | Re-read on zone change; placed every tick |
| Quest pins | `MinimapEngine` (`RefreshQuestIcons`), asking `Q.Pins` | Quest catalogue and your log | Re-read every 2 s; placed every tick |
| Quest areas and lines | `Quest/QuestOverlay.lua` (`Overlay:Draw`) | Catalogue objectives, routes, patrols | Rebuilt when dirty or on a timer; skipped when the view hasn't moved |
| Gather nodes | `MinimapEngine` (`UpdateGatherIcons`) | `Gather*.lua` (herbs, ore, fish, treasure, other), your recorded nodes, an import | Every 0.1 s; each icon sized and faded by its group's sliders |
| Rare stars | `Map/RarePins.lua` | `RareSpawns.lua`, learned rares | Every 0.1 s; re-read on `RARE_SPOTS_CHANGED` |
| Dungeon pins | `Map/DungeonPins.lua` | FDJ snapshot, Leatrix pins, portraits, the run | Every tick |
| Player dots | `Map/PlayerBlips.lua` | Group units, guild and friend messages, enemies seen | Every tick |
| Other addons' pins | `Map/AddonPins.lua` | Their world-map pins, read from the HereBeDragons-Pins library they all use | Every tick, big map only |
| Subzone names | `MinimapEngine` (`UpdateAreaLabels`) | `AreaLabels.lua` | Every tick; fade in as you zoom |

Filters (`profile.MapFilters`) follow "missing means on": only switches you turned off are saved. **Other faction's travel** is the one that starts off.

## Hover highlight

Hovering a quest in the Quest Journal or the Dungeon Journal lights it up on the map. Its pins grow and glow, its areas are shaded strongly, and everything else fades. The list sets the focus (`Pins:SetFocus`); `Overlay:UpdateHover` and the quest icon pass both read it on the next tick, so nothing is redrawn from the list's side.

## Live blips and the radar

The game draws gathering-node blips inside its own minimap, where addon code can't read them. That was researched and closed as a dead end on 2026-11-11. To show them anyway, while a Find Herbs, Minerals or Fish buff is active the engine **borrows Blizzard's minimap**: it moves it above our window at the right size, masks it round, lays a light radar sweep over it, and hands it back when the buff ends (`ShowLiveBlips` / `HideLiveBlips`).

This touches a protected frame, so it waits until combat ends (`MMApplyPending`). A wider version of this ("Mode: Live") was removed on 2026-11-10 while chasing a taint popup. Removing it didn't stop the popup, and this narrower one was brought back on 2026-11-11.

## Sharp edges

- **Quest areas and city/dungeon art share level +4.** The Service layer moved to 6 when the City layer was added, so quest areas tie with city and dungeon art and their order isn't promised (the overlay's comment says so). Test item M-L-09 checks it; the fix would be +5 or a level of its own.
- **Old docs disagree.** Phase 11 to 14 tests use old names and old level numbers. The [test plan](../Testing/TestPlan.md) retires them.
- **Blizzard's minimap in our window.** It's the one piece that touches a protected frame. If a "blocked action" popup ever appears again, check this first.
