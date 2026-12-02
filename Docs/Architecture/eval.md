# Architecture review

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02. It checks the guide's [health check](../ARCHITECTURE.md#health-check) against the code. Only open items are listed: once something is done, it is removed from this page.

**Verdict: keep the core design.** The quest system is the strongest part. The map engine works and is efficient, but sits in one oversized file. The weak spots left are the size of that file and how the data gets built.

## What's next

| # | Change | Why | Effort |
| --- | --- | --- | --- |
| 1 | [Split `MinimapEngine.lua`](#1-split-minimapenginelua) | Room for only 32 more file-level variables | A day or two, spread out |
| 2 | [Make the data build repeatable](#2-make-the-data-build-repeatable) | The same sources should always give the same data | Gradual |
| 3 | [Smaller items](#3-smaller-items) | Each removes a small trap | When you're next in those files |

```mermaid
flowchart LR
    subgraph Soon["Before the engine runs out of room"]
        D["(1) Split MinimapEngine.lua"]
    end
    subgraph Gradual["Gradually"]
        direction TB
        E["(2) Pin the sources"] --> F["Hand fixes as data"] --> G["Overrides applied at build time"]
    end
    Soon --> Gradual
    Soon -.-> H["(3) Smaller items,<br/>whenever you're in those files"]
```

## Scorecard

| Area | Verdict | More |
| --- | --- | --- |
| Core: start-up, events, saved data | Solid | [Page 1](01-Core.md) |
| Quest system | The best part: small pieces, one-way data flow | [What's working](#whats-working) |
| Map engine | Works and is efficient; one file is close to a hard Lua limit | [Split it](#1-split-minimapenginelua) |
| Data pipeline | Right idea, but the data can't be rebuilt the same way twice | [Make it repeatable](#2-make-the-data-build-repeatable) |
| Tests | Good on logic, and catch stray globals, typos and broken lookups; nothing visual | [Page 10](10-Data-and-Tools.md#tests) |
| Backup and release | Everything is on GitHub; zips are still made by hand | [Smaller items](#3-smaller-items) |

## What's working

- **One shared namespace, a clear load order.** Everything lives in one global table, and the files load in a fixed order. No file writes a stray global, and the tests check that on every run.
- **The quest side is a store with subscribers.** In JS terms, Redux plus pub/sub: one "quest log changed" event updates 13 parts. Each listener runs inside an error trap (`pcall`), so one broken part can't take the rest down.
- **The map side is a well-built loop.** It runs 20 times a second, throttled per layer, and reuses its frames instead of creating new ones. That matters because WoW never frees a frame once it exists.
- **Data is built offline, and your in-game recordings win.** Nothing is fetched while you play, and what players actually saw beats QuestieDB and Wowhead. For a server whose public data is wrong, that's the right core decision. Memory once loaded is about 22 MB, and the saved data is 737 KB with capped lists: neither is a concern.
- **The game's hard rules are followed.** Protected actions wait for combat to end, and secret values are checked before use.
- **Every lookup between parts works.** All 50 names the parts use to find each other point at something that exists, and the tests check that on every run.
- **The tests run real Lua 5.1.** A file that broke one of Lua's hard limits would fail them before it shipped.

## 1. Split `MinimapEngine.lua`

Lua 5.1 refuses any function with more than 200 local variables, and a file's top level counts as a function. `Map/MinimapEngine.lua` has 168: compiling it with extra variables showed exactly 32 more fit. Every test run prints the room left. It is growing fast:

| Date | Lines | Lines declaring file-level `local`s |
| --- | --- | --- |
| 2026-11-10 | 2,285 | 32 |
| 2026-11-11 | 5,279 | 90 |
| 2026-11-18 | 6,974 | 129 |
| 2026-11-28 | 7,951 | 147 |
| 2026-12-01 | 8,314 | 157 |

Some lines declare more than one variable, so today's 157 lines hold 168.

- **When:** at the recent pace, two to three more weeks of map work fill it. The tests would catch it before a release, but it would block that release at a bad moment.
- **How:** move out the layers that already stand alone: gathering, service icons, radar, zone art. Five files already extend the engine this way (`DungeonPins`, `DungeonRooms`, `RarePins`, `PlayerBlips`, `AddonPins`).
- **Stopgap:** group constants into tables, since a table counts as one variable.
- Its `Update` function alone is 471 lines. More on the engine's seams: [page 3](03-Map-Engine.md#sharp-edges).

## 2. Make the data build repeatable

Today the game assembles each quest at login from about 20 override tables, and the generators read whatever addon versions are installed on G:. The hub's [one big decision](../ARCHITECTURE.md#the-one-big-decision) has the full picture.

1. **Pin the sources.** Build from saved copies of each source, labelled with their version, instead of whatever is installed on G:. A QuestieDB update has already changed Hyjal silently once.
2. **Write hand fixes as data,** checked against a schema, instead of as Lua code in `QuestDBManual.lua`.
3. **Apply the overrides at build time,** so "why is this quest here?" has one answer you can test in Python. [Page 7](07-Quest-System.md#who-wins-when-the-data-disagrees) shows the layers today.
4. **Bring in the two missing generators** (`AreaLabels` and `MinimapTiles`). See [page 10](10-Data-and-Tools.md#map-data-mapdata-about-14-mb).

## 3. Smaller items

| Item | Why | More |
| --- | --- | --- |
| A release script for deploying and zipping | The zip exclusions can't be forgotten | [Page 10](10-Data-and-Tools.md#deploy-and-release) |
| A declared way for quest code to hand pins to the map | Today the map looks quest parts up by name. The tests catch a broken name, but a declared hand-off would be clearer | [Hub](../ARCHITECTURE.md#how-the-parts-reach-each-other) |
| Comments that say what's true now | `MinimapEngine.lua` is 37% comments, much of it history, and some headers are wrong | [Page 3](03-Map-Engine.md#sharp-edges) |
| A new letter for the reused `P` addon message | `P` means a position on guild and whisper channels but objective progress on group channels | [Page 9](09-Map-Content.md#addon-messages-between-players) |
| One shared file for the collector code | It's copied into the companion addon and can drift | [Page 10](10-Data-and-Tools.md#the-companion-addons-companion) |
| A `THIRD_PARTY.md`: sources, licences, permissions | Must be settled before any public release | [Hub, risk 9](../ARCHITECTURE.md#risks-most-important-first) |

## What I'd leave alone

| Leave | Why |
| --- | --- |
| Two framework modules alongside plain tables | Converting them all would be churn for no gain |
| The 20-per-second map loop | It's the right model for a moving map |
| Memory and saved data | About 22 MB and 737 KB: no need to load data on demand |
| The engine as a whole | Split it along the seams it already has; no rewrite |

## Outside this addon

Your LFG Forever addon fails on a secret value at its `Core.lua:707`: 285 times in the error log, last on 2026-12-01.

## Appendix: the numbers

Measured on 2026-12-02: compiled under Lua 5.1 (the game's version), data loaded and measured, saved data measured section by section.

| Measure | Value |
| --- | --- |
| Code | 79 files, about 46,000 lines |
| Generated data | 48 files, about 74,000 lines, 8.5 MB |
| Biggest files | `MinimapEngine.lua` 8,314 lines; `DungeonJournal.lua` 2,529; `UI/Window.lua` 2,076; `QuestCatalog.lua` 1,890 |
| Longest functions | `MinimapEngine:Update` 471 lines; `MinimapWindow:Open` 338; `Tracker:Render` 304 |
| File-level variables (limit 200) | `MinimapEngine.lua` 168; `DungeonPins.lua` 81; `QuestCatalog.lua` 79 |
| Memory once loaded | Quest and dungeon data 18.7 MB; map data 3.4 MB |
| Saved data (`AzerothAtlas.lua` in the game's WTF folder) | 737 KB: GatherMate2 import 325, Forever Dungeon Journal snapshot 178, quest recordings 140, characters 67, error log 16 |
| Automated tests | 1,403 checks pass |
