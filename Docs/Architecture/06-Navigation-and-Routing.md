# 6. Navigation: routing, the arrow, travel and waypoints

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02.

Navigation answers one question, "where should I go next?", and shows the answer in four places: the **arrow** on screen, the **ant trail** on the map, the tracker's **distance column**, and Blizzard's own **super-track** marker. Five parts work together:

| Part | File | Answers |
| --- | --- | --- |
| Quest routing | `Quest/QuestRouting.lua` | Which quest objective, giver, turn-in or entrance is next |
| The arrow | `Quest/HUDArrow.lua` | Which destination wins right now, and how to show it |
| Travel | `Map/Travel.lua` | Is a flight, boat, zeppelin, portal or tram quicker than walking? |
| Waypoints and goto | `Map/Waypoints.lua`, `MinimapEngine` (goto, corpse) | Points you set: right-click, `/way`, other addons via TomTom, waypoints TomTom users send ([page 11](11-Addon-Messages.md#tomtom)) |
| Dungeon Fastest order | `Quest/DungeonRoute.lua` | In which order to do a dungeon's lead-in quests ([Dungeon Journal](08-Dungeon-Journal.md)) |

## The whole flow

```mermaid
flowchart TB
    subgraph Sources["Where destinations come from"]
        CORPSE["Your corpse<br/>(dead or ghost)"]
        FLIGHT["Where your flight lands<br/>(Travel:FlightTarget)"]
        TRACKP["A player you track<br/>(PlayerBlips)"]
        GOTO["Goto / waypoints<br/>(map right-click, /way, TomTom)"]
        ROUTE["Quest routing<br/>(Routing.Target)"]
    end
    ROUTE -->|"QUEST_ROUTE_CHANGED"| SUPER["SuperTrack<br/>mirrors into Blizzard's C_SuperTrack"]
    CORPSE --> PICK{"HUD arrow:<br/>first one that applies wins"}
    FLIGHT --> PICK
    TRACKP --> PICK
    GOTO --> PICK
    ROUTE --> PICK
    PICK --> LEG["Travel:NextLeg(target)<br/>a faster first step?"]
    LEG --> ARROW["Arrow: bearing, yards, ETA,<br/>caption: 'Fly to Orgrimmar, then Zeppelin to Undercity'"]
    ROUTE --> TRK["Tracker: distance column, order"]
    GOTO --> TRAIL["Map: ant trails<br/>goto, corpse (red), quest route"]
    CORPSE --> TRAIL
    ROUTE --> TRAIL
    LEG --> TRAIL
```

**Arrow priority** (`overrideTarget()` in `HUDArrow.lua`), highest first:

1. **Corpse**, while dead or a ghost ("Run back to your corpse"; inside an instance: "Run back in")
2. **Flight**: where your flight lands, with a countdown
3. **Tracked player**
4. **Goto or waypoint** ("Right-click the arrow to clear - 2 more waypoints")
5. **Quest**: `Routing.Target`

## Quest routing

Routing has no window. It keeps two things up to date, about four times a second:

- `Routing.Target`: the destination `{ kind, questID, objIndex, x, y (world units), mId, cont, name, detail, inside, entrance, source, auto }`
- `Routing.QuestInfo[questID]`: for every tracked quest, its resolved point, distance and yards (read by the tracker)

```mermaid
flowchart TD
    A["Tick (0.25 s); every 4th tick all tracked quests"] --> B{"A point you set by hand?<br/>(SetManualPoint)"}
    B -->|yes| T["Target = that point"]
    B -->|no| C{"A quest you pinned?<br/>(click a quest: SetManualQuest)"}
    C -->|yes| R["Resolve that quest"]
    C -->|no| D{"Dungeon mode with the Fast order on?"}
    D -->|yes| F["Next stop of DungeonRoute"]
    D -->|no| E{"Auto-track on?"}
    E -->|yes| N["Closest tracked quest<br/>(also Dungeon-mode pickups)"]
    E -->|no| X["No target"]
    N --> R
    R --> S["Resolve a quest:<br/>1. catalogue objective spot (nearest cluster)<br/>2. the game's own quest waypoint / POI<br/>3. turn-in or giver from the catalogue<br/>objective inside a dungeon you're not in: its entrance<br/>inside a cave you're not in: its doorway"]
    S --> T
    T -->|"changed?"| EV["EventBus: QUEST_ROUTE_CHANGED"]
```

Details that matter:

- **Stickiness.** An auto-tracked quest keeps the arrow until another is closer by 15% (`AUTO_SWITCH_FACTOR` 0.85). For 3 minutes after one of its objectives moves, a quest counts as half its distance (`WORKING_FACTOR`, `WORKING_SECONDS`), so the arrow stays on what you're doing.
- **Zone-wide quests** ("kill X anywhere in Un'Goro") are never picked by auto-routing unless nothing else is left. Their tracker notes say where to go.
- **Caves** (2026-12-03): an objective spot, giver or turn-in inside a cave you're not in is the cave's doorway, named "(in <cave>)". Once you're inside, the real spot is the target ([page 12](12-Cave-Maps.md#the-fold-in-play)).
- **Dungeon mode** ([page 8](08-Dungeon-Journal.md)): pickups for the focused dungeon count as destinations. With nothing left to pick up, the dungeon's entrance is the destination. Givers come from our data, else Dungeon Questie's pin, else the entrance if the quest is picked up inside.
- **Position without the map.** Routing reads your position itself (`C_Map.GetPlayerMapPosition`, every 0.04 s at most) and converts it to world units through the map engine's catalogue, so the arrow works with the map window closed.
- **Another continent** is "far": the arrow still points (Travel may route it), and the tracker shows the zone instead of yards.

## Travel routing

`Map/Travel.lua` (2026-11-18, the idea from Carbonite, built differently). It runs a shortest-time search (Dijkstra) over:

- you and the destination
- every flight master **you know**, learned per character whenever a flight map opens (`TAXIMAP_OPENED`)
- both ends of every boat, zeppelin, portal and tram (`Map/Data/GuideZoneTransition.lua`'s `TravelLinks`; one-way portals only one way)

| Step | Cost |
| --- | --- |
| Walk or ride between any two points on a continent | straight distance x 1.15 at 7 yd/s, or 11.2 yd/s once you've been seen mounted |
| Fly between two known flight masters | distance x 1.25 at 31.5 yd/s, plus 15 s |
| Boat or zeppelin / tram / portal | 150 s / 80 s / 10 s |

On one continent a route only replaces the straight walk when it's clearly quicker (15% and at least 30 s), so the arrow doesn't flick between walking and flying. No route for a corpse run (ghosts can't fly) or while flying. The answer is a **next leg**: the arrow and the ant trail point at its first step, and the caption describes the rest.

**Following a flight:** `OnTakeTaxi` notes where you're flying to. While on the taxi, the arrow points at the landing spot and counts down. Times are learned per route (`global.FlightTimes`), so the estimate improves.

Settings: Navigation > "Travel routes: use flight paths, boats and portals" (`TravelRoute`), "Follow your flight" (`TrackFlight`).

## Goto, waypoints and TomTom

| Kind | Set by | Lives in | Clears |
| --- | --- | --- | --- |
| **Goto** | Map right-click "Set goto here", a mouse action | `MinimapEngine.GotoWX/WY/GotoCont` | Within 7 yards (chat message and sound), "Clear goto", right-clicking the arrow |
| **Waypoints** | "Add a waypoint here", `/way 50 50 Name`, `/way Elwynn Forest 42 65`, `/wayb` (where you stand), other addons calling TomTom | `Waypoints.List`; the closest becomes the goto | Arrival moves on to the closest one left; `/way reset all` |
| **Corpse** | Dying (`PLAYER_DEAD`); inside an instance, the entrance you died behind | `MinimapEngine.CorpseWX/WY` | Resurrecting (`PLAYER_ALIVE`, `PLAYER_UNGHOST`) |

**TomTom emulation** (Navigation > "Act as TomTom", needs `/reload`): if the real TomTom isn't loaded, `Waypoints` creates a `TomTom` global with the calls other addons use (`AddWaypoint`, `AddZWaypoint`, `AddMFWaypoint`, `RemoveWaypoint`, `ClearAllWaypoints`, `SetCrazyArrow`, `SetClosestWaypoint`, ...), so Questie's "set waypoint" lands on our map and arrow. If the real TomTom is loaded, it's left alone, with a few controls in Navigation > TomTom: which of its pins our big map shows (all, none, only in your zone; its automatic quest waypoint, `from = "TomTom/poi"`, hidden by default: profile `TomTomPins`, `TomTomHideQuestPin`, `TomTomPinsHereOnly`, read by `Map/AddonPins.lua`), and TomTom's own "automatic quest objective waypoints" switch (`TomTom.profile.poi.setClosest`, through `TomTom:EnableDisablePOIIntegration`), which re-adds a waypoint on the quest the game follows whenever it's cleared.

The map draws ant trails (moving arrows from you to the point): goto and waypoints, the corpse run (red), and the routed quest, all with one shared animation step per tick. Styles: Style > Trail Arrow, Goto Marker.

## The arrow

`HUDArrow.lua` draws a 48-pixel arrow (`LOW` strata, draggable, saved anchor) with three lines under it: name, detail and distance (with ETA). It recalculates on every frame from the chosen target and your facing, and refreshes the captions every 0.1 s.

| Option (Settings > Arrow) | Effect |
| --- | --- |
| Show / hide, size, X and Y offset | Position (dragging moves the sliders too) |
| Degrees off course | A line with how far you're turned away |
| Click the arrow to target who you're heading to | A secure button on the arrow targets the NPC (works in combat; it's set up out of combat) |
| Hide in battlegrounds | |
| Style > Quest Arrow | Plain, Chip, Gloss, Glow, Neon |

Right-click the arrow: clear the goto, or stop tracking a player.

## SuperTrack

`Quest/SuperTrack.lua` mirrors the routed quest into Blizzard's `C_SuperTrack` (option `SuperTrackSync`), so the game's own marker agrees with ours. Blizzard's super-track is protected in combat, so a change during combat waits until it ends.

## Players on the map you can track

Right-click a player's dot (party, raid, guild, friend): **Track with the arrow**, Whisper, Invite, and in battlegrounds Report AFK. Tracking draws a light-blue trail and makes their dot bigger. It stops when they leave the group or you right-click the arrow ([map content](09-Map-Content.md#players)).

## Zone exits

Zone-exit arrows on the map point out of the zone towards where they lead. The angles are computed offline (`Tools/one_off_imports/gen_zone_arrow_angles.py` → `Map/Data/ZoneArrowAngles.lua`), because the data says where an exit is, not which way it faces.

## Sharp edges

- **Two arrival radiuses must agree.** Routing's point arrival and the map's goto arrival are both 7 yards, kept in sync by hand.
- **Priority is hard-coded.** Corpse > flight > tracked player > goto > quest lives inside `overrideTarget()`. A new destination kind means editing that function.
