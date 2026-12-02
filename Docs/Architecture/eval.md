# Architecture review

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02, build 1.1.1 plus Unreleased. It checks the guide's [health check](../ARCHITECTURE.md#health-check) against the code, and adds what that missed. Updated later the same day: improvement steps 1 to 3 are done (see [Progress](#progress)).

**Verdict: keep the core design.** The quest system is the strongest part. The map engine works and is efficient, but sits in one oversized file. The weak spots are at the edges: backups, safety nets, and how the data gets built.

## Progress

| Step | Status | What was done |
| --- | --- | --- |
| [1. Clean up the branches](#1-clean-up-the-branches) | **Done** 2026-12-02 | `release/1.1.1` and `dev/quest-data-checks` merged into `main`, pushed, and deleted. 2.0.0 work is on `dev/2.0.0`, also pushed |
| [2. Fix the three bugs](#2-fix-the-three-bugs) | **Done** 2026-12-02 | All three fixed on `dev/2.0.0`, with new error-log tests. Still to see in game: [C-06 and C-07](../Testing/TestPlan.md#start-up-and-errors) |
| [3. Add two checks to the test suite](#3-add-two-checks-to-the-test-suite) | **Done** 2026-12-02 | `Tools/tests/static_checks.py`, run by `run.py`. 1,403 checks pass |
| [4. Split `MinimapEngine.lua`](#4-split-minimapenginelua) | To do | The test run now prints the room left (32) |
| [5. Make the data build repeatable](#5-make-the-data-build-repeatable) | To do | |
| [6. Smaller items](#6-smaller-items) | To do | |

## How it was checked

The code itself, not just these docs:

| Check | How | Result at review time |
| --- | --- | --- |
| Compiles | Every file compiled under Lua 5.1, the game's version | All 79 code files compile |
| Stray globals | Every file's compiled code searched for writes to shared names | One: `_` ([bug 3](#3-a-leaked-global)) |
| Lookups between parts | Every name one part uses to find another, matched to where parts register | All 50 resolve |
| Lua's hard limits | The biggest files compiled with extra variables until Lua refused them | `MinimapEngine.lua` has room for 32 more |
| Memory | The data loaded under Lua 5.1 and measured | About 22 MB |
| Saved data | Each section of your saved-data file measured | 737 KB |
| Errors in play | All 20 entries in your saved error log read | 7 are ours; 1 of those was still happening |
| Automated tests | `python Tools/tests/run.py` | 1,192 pass (1,403 after step 3) |
| Backups | Local branches compared with GitHub's | 13 commits not pushed (all pushed since) |

The stray-globals and lookups checks now run with every test run, so those two rows are checked on every change.

## Scorecard

| Area | Verdict | More |
| --- | --- | --- |
| Core: start-up, events, saved data | Solid; its one bug, in the error log, is fixed | [Bug 2](#2-the-error-log-keeps-every-addons-errors) |
| Quest system | The best part: small pieces, one-way data flow | [What's working](#whats-working) |
| Map engine | Works and is efficient; one file is close to a hard Lua limit | [Split it](#4-split-minimapenginelua) |
| Data pipeline | Right idea, but the data can't be rebuilt the same way twice | [Make it repeatable](#5-make-the-data-build-repeatable) |
| Tests | Good on logic, and now catch stray globals, typos and broken lookups; nothing visual | [Two new checks](#3-add-two-checks-to-the-test-suite) |
| Backup and release | Was the weakest; now everything is on GitHub, on two branches | [Branches](#1-clean-up-the-branches) |

## What's working

- **One shared namespace, a clear load order.** Everything lives in one global table, and the files load in a fixed order. Across all 79 code files there was exactly one stray global ([bug 3](#3-a-leaked-global)), now none.
- **The quest side is a store with subscribers.** In JS terms, Redux plus pub/sub: one "quest log changed" event updates 13 parts. Each listener runs inside an error trap (`pcall`), so one broken part can't take the rest down.
- **The map side is a well-built loop.** It runs 20 times a second, throttled per layer, and reuses its frames instead of creating new ones. That matters because WoW never frees a frame once it exists.
- **Data is built offline, and your in-game recordings win.** Nothing is fetched while you play, and what players actually saw beats QuestieDB and Wowhead. For a server whose public data is wrong, that's the right core decision. Memory once loaded is about 22 MB, and the saved data is 737 KB with capped lists: neither is a concern.
- **The game's hard rules are followed.** Protected actions wait for combat to end, and secret values are checked before use. Our secret-value errors stopped once those checks went in (last seen 2026-11-22). One case of our code tainting Blizzard's cast bar (17 times on 2026-11-24) hasn't come back.
- **Every lookup between parts works.** All 50 names the parts use to find each other point at something that exists.
- **The tests run real Lua 5.1.** A file that broke one of Lua's hard limits would fail them before it shipped.

## Bugs found

Three, each a one-line fix, all fixed on 2026-12-02:

| # | Bug | Where | Seen | Status |
| --- | --- | --- | --- | --- |
| 1 | Blizzard's mail icon errors on every mail update | `Map/MinimapDock.lua` | 2,148 times, 2026-11-21 to 2026-12-02 | Fixed; check in game: [C-06](../Testing/TestPlan.md#start-up-and-errors) |
| 2 | The error log keeps every addon's errors | `Core/ErrorLog.lua` | 13 of its 20 entries | Fixed and tested; check in game: [C-07](../Testing/TestPlan.md#start-up-and-errors) |
| 3 | A leaked global, `_` | `Quest/DungeonRares.lua:665` | Not in the log | Fixed; the globals check now guards it |

### 1. The mail icon error

- **What happened:** an error every time your mail changed: 2,148 times from 2026-11-21 to 2026-12-02 09:36.
- **Cause:** Blizzard's mail icon ends its mail-update handler with `self:GetParent():Layout()` (`MiniMapMailFrameMixin:OnEvent` in Blizzard's `Minimap.lua`). Our icon bar moves that icon into its own frame (`SetParent`), and that frame had no `Layout`.
- **In JS terms:** you moved a DOM node under a parent that lacks a method the child calls on its parent.
- **Fixed:** the bar's frame now has a `Layout` that lays the bar out again on the next frame, outside Blizzard's handler (`MinimapDock:Create`).
- **Testing:** [C-06](../Testing/TestPlan.md#start-up-and-errors): get and take mail with Lua errors on. [Page 5](05-Map-Window-and-Big-Map.md#sharp-edges) notes the general trap: docked Blizzard buttons may call methods on their parent.

### 2. The error log keeps every addon's errors

- **What happened:** 13 of the log's 20 entries came from other addons (Quartz, ArcHUD3, Details, Titan, DungeonGuideForever and more) or a macro, burying ours.
- **Cause:** the log keeps an error when our folder appears in the call stack. But the first line of every stack is the log's own handler (`Core/ErrorLog.lua`), so every error matched.
- **Why the tests missed it:** they faked the call stack as empty (`debugstack` returns `""` in `Tools/tests/run.py`).
- **Fixed:** the handler's own lines are dropped from the stack before the check, and from the saved stack. Three new tests in `Tools/tests/errorlog.lua` use a real-shaped stack: another addon's error is not kept, while a Blizzard error with our code on the stack is.
- **Old entries stay:** run `/aatlas errors clear` once to empty the log of other addons' errors.
- More on the error log: [page 1](01-Core.md#error-handling).

### 3. A leaked global

- **What happened:** `Quest/DungeonRares.lua:665` set `_` without `local`, which overwrote the game's shared `_` whenever the rare window opened.
- **Risk:** no harm seen, but globals written by an addon are a classic cause of taint ("Azeroth Atlas has been blocked from an action").
- **Fixed:** declared `local`. Putting the old line back makes the new globals check fail, so it can't return unnoticed.

> **Not ours, but yours:** the log also shows your LFG Forever addon failing on a secret value at its `Core.lua:707`, 285 times, last on 2026-12-01.

## What to improve

In this order:

| # | Change | Why | Effort | Status |
| --- | --- | --- | --- | --- |
| 1 | [Clean up the branches](#1-clean-up-the-branches) | Both releases existed only on this PC | Minutes | **Done** |
| 2 | [Fix the three bugs](#2-fix-the-three-bugs) | Bug 1 fired on every mail update | Under an hour | **Done** |
| 3 | [Add two checks to the test suite](#3-add-two-checks-to-the-test-suite) | A typo couldn't fail a test | About an hour | **Done** |
| 4 | [Split `MinimapEngine.lua`](#4-split-minimapenginelua) | Room for only 32 more file-level variables | A day or two, spread out | To do |
| 5 | [Make the data build repeatable](#5-make-the-data-build-repeatable) | The same sources should always give the same data | Gradual | To do |
| 6 | [Smaller items](#6-smaller-items) | Each removes a small trap | When you're next in those files | To do |

```mermaid
flowchart LR
    subgraph Done["Done 2026-12-02"]
        direction TB
        A["(1) Branches cleaned up"] --> B["(2) Three bugs fixed"] --> C["(3) Two new test checks"]
    end
    subgraph Soon["Before the engine runs out of room"]
        D["(4) Split MinimapEngine.lua"]
    end
    subgraph Gradual["Gradually"]
        direction TB
        E["(5) Pin the sources"] --> F["Hand fixes as data"] --> G["Overrides applied at build time"]
    end
    Done --> Soon --> Gradual
    Done -.-> H["(6) Smaller items,<br/>whenever you're in those files"]
```

### 1. Clean up the branches

- **Found:** GitHub's `main` predated 1.1.0, with no tags. 13 commits existed only on this PC: local `main` was 4 ahead of GitHub's (1.1.0), `release/1.1.1` 7 more, `dev/quest-data-checks` 2 more.
- **Done 2026-12-02:** the three branches were one straight line, so `main` was moved up to the newest commit (no merge conflicts), pushed, and the two old branches deleted. Work toward 2.0.0 is on `dev/2.0.0`, also pushed.
- **Not done, on purpose:** no release tags. 1.1.1 is out, and the work after it continues toward 2.0.0.
- From now on: push `dev/2.0.0` as you go, and merge it into `main` when 2.0.0 ships. See [page 10](10-Data-and-Tools.md#deploy-and-release).

### 2. Fix the three bugs

The [three bugs above](#bugs-found), plus tests that an error from another addon stays out of the error log. **Done 2026-12-02**; the in-game checks are C-06 and C-07 in the [test plan](../Testing/TestPlan.md#start-up-and-errors).

### 3. Add two checks to the test suite

- **Why:** in Lua a misspelled variable is silently `nil`, not an error like JS's `ReferenceError`. The map tests even answer unknown names with a stand-in (`PERMISSIVE` in `Tools/tests/run.py`), so typos slipped through.
- **Done 2026-12-02,** in `Tools/tests/static_checks.py`, run by `run.py` after the other suites:
  - **globals:** every file is compiled under Lua 5.1 and its bytecode read. A write to a global that isn't ours (`AzerothAtlas...`) or a key binding (`SLASH_`, `BINDING_`) fails. So does a lower-case global read that isn't Lua's, WoW's or ours, which means a missing `local` or a typo. 158 checks, two per file.
  - **lookups:** every `Modules.Quest`, `Modules.Map` or `Modules.Settings` name one part looks up must be registered by some file. 50 checks.
  - The run also prints the room left under Lua's 200-locals limit for the three fullest files.
- **Proven:** putting [bug 3](#3-a-leaked-global) back, or adding a lookup of a part that doesn't exist, makes the run fail with the file and line.
- Together they give most of what a linter (luacheck, Lua's ESLint) would, with no new tools. More: [page 10](10-Data-and-Tools.md#tests).

### 4. Split `MinimapEngine.lua`

Lua 5.1 refuses any function with more than 200 local variables, and a file's top level counts as a function. `Map/MinimapEngine.lua` has 168: compiling it with extra variables showed exactly 32 more fit. It is growing fast:

| Date | Lines | Lines declaring file-level `local`s |
| --- | --- | --- |
| 2026-11-10 | 2,285 | 32 |
| 2026-11-11 | 5,279 | 90 |
| 2026-11-18 | 6,974 | 129 |
| 2026-11-28 | 7,951 | 147 |
| 2026-12-01 | 8,314 | 157 |

Some lines declare more than one variable, so today's 157 lines hold 168.

- **When:** at the recent pace, two to three more weeks of map work fill it. The tests would catch it before a release, but it would block that release at a bad moment. Every test run now prints the room left.
- **How:** move out the layers that already stand alone: gathering, service icons, radar, zone art. Five files already extend the engine this way (`DungeonPins`, `DungeonRooms`, `RarePins`, `PlayerBlips`, `AddonPins`).
- **Stopgap:** group constants into tables, since a table counts as one variable.
- Its `Update` function alone is 471 lines. More on the engine's seams: [page 3](03-Map-Engine.md#sharp-edges).

### 5. Make the data build repeatable

Today the game assembles each quest at login from about 20 override tables, and the generators read whatever addon versions are installed on G:. The hub's [one big decision](../ARCHITECTURE.md#the-one-big-decision) has the full picture.

1. **Pin the sources.** Build from saved copies of each source, labelled with their version, instead of whatever is installed on G:. A QuestieDB update has already changed Hyjal silently once.
2. **Write hand fixes as data,** checked against a schema, instead of as Lua code in `QuestDBManual.lua`.
3. **Apply the overrides at build time,** so "why is this quest here?" has one answer you can test in Python. [Page 7](07-Quest-System.md#who-wins-when-the-data-disagrees) shows the layers today.
4. **Bring in the two missing generators** (`AreaLabels` and `MinimapTiles`). See [page 10](10-Data-and-Tools.md#map-data-mapdata-about-14-mb).

### 6. Smaller items

| Item | Why | More |
| --- | --- | --- |
| A release script for deploying and zipping | The zip exclusions can't be forgotten | [Page 10](10-Data-and-Tools.md#deploy-and-release) |
| A declared way for quest code to hand pins to the map | Today the map looks quest parts up by name. The lookups check now catches a broken name, but a declared hand-off would be clearer | [Hub](../ARCHITECTURE.md#how-the-parts-reach-each-other) |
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

## Next steps

- [x] Clean up the branches and push everything (2026-12-02)
- [x] Fix bugs 1 to 3, with tests for the error-log filter (2026-12-02)
- [x] Add the two checks to `Tools/tests/run.py` (2026-12-02)
- [x] Add these findings to the hub's [health check](../ARCHITECTURE.md#health-check) (2026-12-02)
- [ ] In game: run `/aatlas errors clear` once, then [C-06 and C-07](../Testing/TestPlan.md#start-up-and-errors)
- [ ] Split `MinimapEngine.lua` before it runs out of room
- [ ] Start the data-build work by pinning the sources

## Appendix: the numbers

Measured on 2026-12-02, before the fixes.

### Size

| Measure | Value |
| --- | --- |
| Code | 79 files, about 46,000 lines |
| Generated data | 48 files, about 74,000 lines, 8.5 MB |
| Biggest files | `MinimapEngine.lua` 8,314 lines; `DungeonJournal.lua` 2,529; `UI/Window.lua` 2,076; `QuestCatalog.lua` 1,890 |
| Longest functions | `MinimapEngine:Update` 471 lines; `MinimapWindow:Open` 338; `Tracker:Render` 304 |
| File-level variables (limit 200) | `MinimapEngine.lua` 168; `DungeonPins.lua` 81; `QuestCatalog.lua` 79 |

### Memory and saved data

| Measure | Value |
| --- | --- |
| Quest and dungeon data, once loaded | 18.7 MB |
| Map data, once loaded | 3.4 MB |
| Saved data (`AzerothAtlas.lua` in the game's WTF folder) | 737 KB: GatherMate2 import 325, Forever Dungeon Journal snapshot 178, quest recordings 140, characters 67, error log 16 |

### Our errors in the saved log

| Error | Where | Seen | Now |
| --- | --- | --- | --- |
| Mail icon `Layout` call | Blizzard's minimap code, caused by our icon bar | 2,148 times, 2026-11-21 to 2026-12-02 | Fixed 2026-12-02: [bug 1](#1-the-mail-icon-error) |
| Secret value turned into text | `Quest/QuestCatalog.lua`, the NPC you talk to | 5 times, 2026-11-21 | Fixed: checked before use |
| Secret value compared | `Map/GatherRecorder.lua` | 10 times, 2026-11-21 to 11-22 | Fixed: checked before use |
| Forbidden Blizzard frame touched | `Map/MinimapDock.lua:392` | 5 times, 2026-11-22 to 11-24 | Fixed: forbidden frames are skipped |
| Taint in Blizzard's cast bar | Blizzard's code, tainted by ours | 17 times, 2026-11-24 | Not seen since |
| Nil call | `Quest/DungeonJournal.lua:1347` | 3 times, 2026-11-28 | Not seen since |
| Nil call | `Quest/QuestRouting.lua:577` | 54 times, 2026-11-29 | Not seen since |

The other 13 entries came from other addons and one macro ([bug 2](#2-the-error-log-keeps-every-addons-errors)).
