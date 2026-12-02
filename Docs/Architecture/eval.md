# Architecture review

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02, build 1.1.1 plus Unreleased. It checks the guide's [health check](../ARCHITECTURE.md#health-check) against the code, and adds what that missed.

**Verdict: keep the core design.** The quest system is the strongest part. The map engine works and is efficient, but sits in one oversized file. The weak spots are at the edges: backups, safety nets, and how the data gets built.

## How it was checked

The code itself, not just these docs:

| Check | How | Result |
| --- | --- | --- |
| Compiles | Every file compiled under Lua 5.1, the game's version | All 79 code files compile |
| Stray globals | Every file's compiled code searched for writes to shared names | One: `_` ([bug 3](#3-a-leaked-global)) |
| Lookups between parts | Every name one part uses to find another, matched to where parts register | All 50 resolve |
| Lua's hard limits | The biggest files compiled with extra variables until Lua refused them | `MinimapEngine.lua` has room for 32 more |
| Memory | The data loaded under Lua 5.1 and measured | About 22 MB |
| Saved data | Each section of your saved-data file measured | 737 KB |
| Errors in play | All 20 entries in your saved error log read | 7 are ours; 1 of those is still happening |
| Automated tests | `python Tools/tests/run.py` | 1,192 pass |
| Backups | Local branches compared with GitHub's | 13 commits not pushed |

## Scorecard

| Area | Verdict | More |
| --- | --- | --- |
| Core: start-up, events, saved data | Solid, apart from one bug in the error log | [Bug 2](#2-the-error-log-keeps-every-addons-errors) |
| Quest system | The best part: small pieces, one-way data flow | [What's working](#whats-working) |
| Map engine | Works and is efficient; one file is close to a hard Lua limit | [Split it](#4-split-minimapenginelua) |
| Data pipeline | Right idea, but the data can't be rebuilt the same way twice | [Make it repeatable](#5-make-the-data-build-repeatable) |
| Tests | Good on logic; can't catch typos or anything visual | [Two new checks](#3-add-two-checks-to-the-test-suite) |
| Backup and release | The weakest: the last two releases exist only on this PC | [Push and tag](#1-push-to-github-and-tag-the-releases) |

## What's working

- **One shared namespace, a clear load order.** Everything lives in one global table, and the files load in a fixed order. Across all 79 code files there is exactly one stray global ([bug 3](#3-a-leaked-global)).
- **The quest side is a store with subscribers.** In JS terms, Redux plus pub/sub: one "quest log changed" event updates 13 parts. Each listener runs inside an error trap (`pcall`), so one broken part can't take the rest down.
- **The map side is a well-built loop.** It runs 20 times a second, throttled per layer, and reuses its frames instead of creating new ones. That matters because WoW never frees a frame once it exists.
- **Data is built offline, and your in-game recordings win.** Nothing is fetched while you play, and what players actually saw beats QuestieDB and Wowhead. For a server whose public data is wrong, that's the right core decision. Memory once loaded is about 22 MB, and the saved data is 737 KB with capped lists: neither is a concern.
- **The game's hard rules are followed.** Protected actions wait for combat to end, and secret values are checked before use. Our secret-value errors stopped once those checks went in (last seen 2026-11-22). One case of our code tainting Blizzard's cast bar (17 times on 2026-11-24) hasn't come back.
- **Every lookup between parts works.** All 50 names the parts use to find each other point at something that exists.
- **The tests run real Lua 5.1.** A file that broke one of Lua's hard limits would fail them before it shipped.

## Bugs found

Three, each a one-line fix:

| # | Bug | Where | Seen | Status |
| --- | --- | --- | --- | --- |
| 1 | Blizzard's mail icon errors on every mail update | `Map/MinimapDock.lua:529` | 2,148 times, 2026-11-21 to 2026-12-02 | Still happening |
| 2 | The error log keeps every addon's errors | `Core/ErrorLog.lua:104` | 13 of its 20 entries | Still happening |
| 3 | A leaked global, `_` | `Quest/DungeonRares.lua:665` | Not in the log | No harm seen |

### 1. The mail icon error

- **What happens:** an error every time your mail changes: 2,148 times from 2026-11-21 to 2026-12-02 09:36, and still going.
- **Cause:** Blizzard's mail icon ends its mail-update handler with `self:GetParent():Layout()` (`MiniMapMailFrameMixin:OnEvent` in Blizzard's `Minimap.lua`). Our icon bar moves that icon into its own frame (`Map/MinimapDock.lua:529`), and that frame has no `Layout`.
- **In JS terms:** you moved a DOM node under a parent that lacks a method the child calls on its parent.
- **Fix:** give the bar's frame a `Layout` that re-lays out our own bar.
- **Testing:** until it's fixed, [C-02](../Testing/TestPlan.md#start-up-and-errors) fails whenever your mail changes with Lua errors turned on.

### 2. The error log keeps every addon's errors

- **What happens:** 13 of the log's 20 entries come from other addons (Quartz, ArcHUD3, Details, Titan, DungeonGuideForever and more) or a macro, burying ours.
- **Cause:** the log keeps an error when our folder appears in the call stack. But the first line of every stack is the log's own handler (`Core/ErrorLog.lua:104`), so every error matches.
- **Why the tests missed it:** they fake the call stack as empty (`debugstack` returns `""` in `Tools/tests/run.py`).
- **Fix:** ignore the handler's own line before checking the stack.
- More on the error log: [page 1](01-Core.md#error-handling).

### 3. A leaked global

- **What happens:** `Quest/DungeonRares.lua:665` sets `_` without `local`, which overwrites the game's shared `_`.
- **Risk:** no harm seen so far, but globals written by an addon are a classic cause of taint ("Azeroth Atlas has been blocked from an action").
- **Fix:** declare it `local`.

> **Not ours, but yours:** the log also shows your LFG Forever addon failing on a secret value at its `Core.lua:707`, 285 times, last on 2026-12-01.

## What to improve

In this order:

| # | Change | Why | Effort |
| --- | --- | --- | --- |
| 1 | [Push to GitHub and tag the releases](#1-push-to-github-and-tag-the-releases) | Both releases exist only on this PC | Minutes |
| 2 | [Fix the three bugs](#2-fix-the-three-bugs) | Bug 1 fires on every mail update | Under an hour |
| 3 | [Add two checks to the test suite](#3-add-two-checks-to-the-test-suite) | A typo can't fail a test today | About an hour |
| 4 | [Split `MinimapEngine.lua`](#4-split-minimapenginelua) | Room for only 32 more file-level variables | A day or two, spread out |
| 5 | [Make the data build repeatable](#5-make-the-data-build-repeatable) | The same sources should always give the same data | Gradual |
| 6 | [Smaller items](#6-smaller-items) | Each removes a small trap | When you're next in those files |

```mermaid
flowchart LR
    subgraph Week["This week"]
        direction TB
        A["(1) Push and tag"] --> B["(2) Fix the three bugs"] --> C["(3) Two new test checks"]
    end
    subgraph Soon["Before the engine runs out of room"]
        D["(4) Split MinimapEngine.lua"]
    end
    subgraph Gradual["Gradually"]
        direction TB
        E["(5) Pin the sources"] --> F["Hand fixes as data"] --> G["Overrides applied at build time"]
    end
    Week --> Soon --> Gradual
    Week -.-> H["(6) Smaller items,<br/>whenever you're in those files"]
```

### 1. Push to GitHub and tag the releases

- GitHub's `main` predates 1.1.0, and there are no tags.
- 13 commits exist only on this PC: local `main` is 4 ahead of GitHub's (1.1.0), `release/1.1.1` 7 more, `dev/quest-data-checks` 2 more.
- Push the three branches and tag both releases. Merge each release into `main`, as the hub's [risk 11](../ARCHITECTURE.md#risks-most-important-first) suggests.

### 2. Fix the three bugs

The [three bugs above](#bugs-found), plus a test that an error from another addon stays out of the error log.

### 3. Add two checks to the test suite

- **Why:** in Lua a misspelled variable is silently `nil`, not an error like JS's `ReferenceError`. The map tests even answer unknown names with a stand-in (`PERMISSIVE` in `Tools/tests/run.py`), so typos slip through.
- **The two checks,** both written for this review:
  - **Stray globals:** search the compiled code for writes to shared names. That's how [bug 3](#3-a-leaked-global) was found.
  - **Lookups between parts:** every name one part uses to find another must be registered somewhere.
- Together they give most of what a linter (luacheck, Lua's ESLint) would, with no new tools.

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

- **When:** at the recent pace, two to three more weeks of map work fill it. The tests would catch it before a release, but it would block that release at a bad moment.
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
| A declared way for quest code to hand pins to the map | Today the map looks quest parts up by name, so a rename would quietly blank a layer | [Hub](../ARCHITECTURE.md#how-the-parts-reach-each-other) |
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

- [ ] Push the branches and tag 1.1.0 and 1.1.1
- [ ] Fix bugs 1 to 3, with a test for the error-log filter
- [ ] Add the two checks to `Tools/tests/run.py`
- [ ] Add these findings to the hub's [health check](../ARCHITECTURE.md#health-check)
- [ ] Split `MinimapEngine.lua` before it runs out of room
- [ ] Start the data-build work by pinning the sources

## Appendix: the numbers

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
| Mail icon `Layout` call | Blizzard's minimap code, caused by our icon bar | 2,148 times, 2026-11-21 to 2026-12-02 | Still happening: [bug 1](#1-the-mail-icon-error) |
| Secret value turned into text | `Quest/QuestCatalog.lua`, the NPC you talk to | 5 times, 2026-11-21 | Fixed: checked before use |
| Secret value compared | `Map/GatherRecorder.lua` | 10 times, 2026-11-21 to 11-22 | Fixed: checked before use |
| Forbidden Blizzard frame touched | `Map/MinimapDock.lua:392` | 5 times, 2026-11-22 to 11-24 | Fixed: forbidden frames are skipped |
| Taint in Blizzard's cast bar | Blizzard's code, tainted by ours | 17 times, 2026-11-24 | Not seen since |
| Nil call | `Quest/DungeonJournal.lua:1347` | 3 times, 2026-11-28 | Not seen since |
| Nil call | `Quest/QuestRouting.lua:577` | 54 times, 2026-11-29 | Not seen since |

The other 13 entries come from other addons and one macro ([bug 2](#2-the-error-log-keeps-every-addons-errors)).
