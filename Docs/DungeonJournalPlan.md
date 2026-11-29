# Dungeon Journal — Build Plan

*Written 2026-11-28. Status: plan, nothing built yet. Checkpoint before work: commit `503d559`.*

A new **Dungeon Journal** tab in the Quest Journal, and a **Dungeon** mode on the Quest Tracker. Together they cover a dungeon from start to finish:

1. **Gather.** Find the dungeon's quests and get to the givers, through any chains that lead to the dungeon.
2. **Ready.** Once the quests are gathered, show only that dungeon's quests, inside and outside it.
3. **Run.** Inside, track bosses, rares, time, XP, gold, deaths and loot: what dropped, who won it, and whether they rolled Need or Greed.

It is our own standalone system. It builds on the quest system we already have: Catalog, State, Routing, Pins, Overlay, DungeonPins and DungeonRooms. Three addons were studied for it; we depend on none of them:

| Source addon | What we learned from it | How we use it |
|---|---|---|
| **Forever Dungeon Journal** (FDJ, Exehn; no license file) | Boss and loot tables, curated "required to unlock" chains, Run Log and Dungeon Tracker: kill detection without the combat log, loot-roll chat parsing, run resume and reset rules | Behaviour reference only; we write our own code. Data goes into the existing FDJ snapshot (permission already pending, see below) |
| **Dungeon Questie** (DungeonGuideForever, Videocat; MIT code, data partly GPLv3 from CMaNGOS) | The per-quest readiness model: pick up first, in your log, turn in first, ready for dungeon, locked, skipped breadcrumb | We copy the design, not the data. Its quest lists are used only as an offline cross-check in a tool, never shipped (GPLv3) |
| **Forever Dungeon Routes** (MIT) | Room-by-subzone positioning | Already in use (Map/DungeonRooms.lua) |
| **wago.tools `wowf`** (the game's own client tables) | `GroupFinderActivity`: every dungeon and wing with its instance id, min level and suggested max level. `DungeonEncounter`: every boss encounter id and its instance | **New, license-clean source.** Generated into our own data file |

> Checked 2026-11-28 against build 1.60.1.71139: the client has no Encounter Journal loot tables (`JournalEncounterItem` doesn't exist for Forever). Loot can only come from FDJ or from what we record as we play. See Decision 1.

---

## 1. What the player sees

### 1.1 Quest Journal: two tabs

The Quest Journal window gets a tab strip, using UI/TabBar.lua like the Settings window:

```
┌ Quest Journal ─────────────────────────── Tracker  X ┐
│ [ Quest Journal ] [ Dungeon Journal ]                │
```

The **Quest Journal** tab stays exactly as it is now: party view, search and debug mode. The **Dungeon Journal** tab is new:

```
┌ Dungeon Journal ─────────────────────────── Tracker  X ┐
│ [Maraudon  46-55 ▾]  [Show all]   [Focus]  [Ready ☐]   │
│ Gathering · 3 of 7 in your log · 2 to pick up · 2 later│
│────────────────────────────────────────────────────────│
│ - Quests to gather                                     │
│   ▸ Legends of Maraudon         PICK UP: Cavindra      │
│      Desolace 54.8, 26.0                              │
│   ▸ The Pariah's Instructions   IN YOUR LOG (step 2/5) │
│   ▸ Corruption of Earth and Seed  LEVEL 47             │
│ - Dungeon quests                                       │
│   Shadowshard Fragments (outside: purple caves)  2/10  │
│   Vyletongue Corruption        inside · Foulspore      │
│ - Bosses                                               │
│   (portrait) Noxxion         ● quest   loot ▸          │
│   (portrait) Razorlash                 loot ▸          │
│   ...                                                  │
│ - Rares                                                │
│ - Your runs (4)                                        │
│   Nov 27 · 52:10 · 0 deaths · 38,400 XP · 4g 12s       │
└────────────────────────────────────────────────────────┘
```

**The dungeon drop-down.**
- Every dungeon and wing, in level order. Scarlet Monastery's 4 wings, Dire Maul's 3, Stratholme's 2 and Lower/Upper Blackrock Spire are listed separately.
- Each name is coloured by difficulty and shows its level range, a count of your quests there, and a ★ on the focused dungeon.
- **Hidden by default:** dungeons that are grey to you (the top of their level range is trivial), and dungeons you can't take any quest for yet (lowest pickup level, and the dungeon's minimum level, above your level).
- **Show all** brings those back, greyed, for browsing.
- Always listed, whatever the filters: the focused dungeon, any dungeon with a quest in your log, and the dungeon you're standing in.
- The default selection is the focused dungeon, else the one you're in, else the lowest-level dungeon that's in range.

**Quests to gather.** One line per dungeon quest that isn't in your log yet, showing its next step:

| State | Shown as | Click |
|---|---|---|
| Pick up now | `PICK UP: <giver>` + place | routes the arrow to the giver |
| Earlier quest in your log | `IN YOUR LOG: <step>` (step n/m) | opens that quest, as the Quest Journal does |
| Earlier quest to pick up | `PICK UP FIRST: <step>` + giver | routes to that giver |
| Turn in an earlier quest | `TURN IN FIRST: <step>` | routes to the turn-in |
| Too low | `LEVEL nn` | — |
| Can't be offered | `NOT AVAILABLE` + reason (faction, class, reputation, unknown) | — |
| Picked up inside the dungeon | `PICK UP INSIDE` | — |
| Done | listed under "Done" (folded) | — |

Expanding a line (▸) shows the whole chain, with a tick on each finished step. Hovering it lights up the givers on the map, using the same Pins:SetFocus hover the Quest Journal uses.

**Dungeon quests.** The quests for this dungeon that are in your log, split into **Outside** (for example, Maraudon's shards, the vial and the Khans) and **Inside**. Objectives and drop rates show as they do on the tracker.

**Bosses and Rares.**
- Portrait, name and level for each.
- A gold ring when a quest needs that boss. This reuses DungeonPins' `questNeeds`.
- **Before the kill**, hovering shows the boss's loot table (item links, so the normal item tooltip works), with quest items marked.
- **After the kill** in the current or last run, hovering shows what actually dropped, who won each item, Need/Greed/Pass, and the roll numbers.

**Your runs.** History for this dungeon, newest first: date, time, deaths, XP, gold, bosses killed, and the loot you won. Hover a run for the details. Right-click a run to delete it.

**Buttons.**
- **Focus** makes this the dungeon the tracker's Dungeon mode follows; **Unfocus** clears it.
- **Ready ☐** is the manual "I'm done gathering" switch. It also turns on by itself once nothing reachable is left to gather (see §2.3).

### 1.2 Quest Tracker: a Dungeon mode

A new title-bar button sits beside "Journal": **Quests** / **Dungeon**. Clicking it flips the tracker's mode.

- **Quests mode** is exactly today's tracker. Map pins, quest areas, routing and item buttons behave as now: **nothing changes for players who never touch Dungeon mode.**
- **Dungeon mode** follows the focused dungeon, and **the map, routing, quest areas and item buttons follow the tracker**:

| Phase | Tracker shows | Map shows | Arrow routes to |
|---|---|---|---|
| **Gather** | Header "Maraudon · Gathering 3/7 · [Ready]". "Pick up" rows (quests you don't have yet, which the tracker can't list today). Chain quests in your log, with objectives as normal. A "2 more at level 47" footer | Only the givers of the next pickups, and objectives of the dungeon-chain quests. All other quest pins, areas and givers are hidden | Nearest pickup or chain objective, the same nearest-first logic as now |
| **Ready** | Header "Maraudon · Ready". This dungeon's quests only, **Outside** first, then **Inside**. An "Enter Maraudon" row with distance | This dungeon's quest pins and areas, plus the entrance | Outside objectives first, then the entrance (the nearest one: Uldaman's back door counts) |
| **Run** (inside) | The run panel (below), then the Inside quests | The dungeon map. Downed bosses greyed (see 1.3) | As now inside dungeons (rooms, and the "near last boss" fallback) |
| **Hand-in** (left with quests complete) | "Turn in" rows for this dungeon's finished quests | Their turn-ins only | Nearest turn-in |

**The run panel** opens on the first kill inside the dungeon:

```
┌ Maraudon · 34:12 ───── XP 18,240 · 1g 74s · ☠ 1 ┐
│ (Noxxion)(Razorlash)(Lord Vyletongue)(Celebras)…│  ← portraits; killed = grey + tick
│ Trash 41 · Rares 1/2                            │
```

- Hovering a living boss shows its loot table. Hovering a downed one shows the drops, the winner, Need/Greed and the rolls.
- Clicking the XP figure flips it to gold, and back (as FDJ does). At the level cap it shows gold by default.
- Options can hide the time, XP or gold, the bosses, and the whole panel for solo runs.

### 1.3 Dungeon map

- **Downed bosses greyed.** A boss killed in the current run (or this lockout) is drawn desaturated at 60% alpha with a tick badge. Its tooltip reads "Killed at 12:34 into the run", then the drops and their winners.
- In Dungeon mode, quest spots and rooms are limited to the focused dungeon's quests. Inside a dungeon that's almost everything anyway.

### 1.4 What doesn't change

- The Quest Journal tab and Quests mode keep their current behaviour, names and saved positions.
- No per-quest dungeon flags are added to the Quest Journal (user decision of 2026-11-22). The Dungeon Journal groups by dungeon, so it needs none.

---

## 2. How it works

### 2.1 The dungeon list (new data)

`Tools/gen_dungeon_list.py` builds `Quest/Data/DungeonList.lua` from wago.tools `wowf`:

- **GroupFinderActivity**, category 2 (dungeons): `ID`, `MapID` (instance id), `MinLevel`, `MaxLevelSuggestion`, `FullName_lang`. One row per wing (SM ×4, DM ×3, Strat ×2, BRS ×2).
- **DungeonEncounter**: `ID` (the id ENCOUNTER_END reports), `MapID`, `Name_lang`, `OrderIndex`, `Faction`.

Generated shape:

```lua
QuestData.DungeonList = {
  -- key = activity id, so each wing is its own entry
  [809] = { name = "Maraudon", inst = 349, min = 46, max = 55, key = 280 },   -- key: QuestData.Instances key
  [805] = { name = "Scarlet Monastery - Graveyard", inst = 189, min = 30, max = 38, key = 435, wing = "Graveyard" },
  ...
}
QuestData.Encounters = { [3403] = { inst = 2994, name = "Overseer Wrex", order = 0 }, ... }
```

- `key` joins the generated list to `QuestData.Instances`, the map's dungeon art, DungeonRoomData and the FDJ snapshot names. The join uses `Catalog:InstanceKey()`, which already handles the BRD/Uldaman id clash.
- **Live fallback:** `C_LFGList.GetActivityInfoTable(id)` supplies `minLevelSuggestion`/`maxLevelSuggestion`, as Dungeon Questie and LFG Forever read them, so a server change reaches us without a regen.
- Raids are excluded in v1 (Decision 4).

### 2.2 Which quests belong to a dungeon (the Dungeon Index)

New `Quest/DungeonIndex.lua`. It is built once each time `QUEST_CATALOG_READY` fires, mirroring how QuestDebug builds its index.

For each dungeon (wing), the **goal quests** are:
1. Quests done inside it: `Catalog:GetQuestDungeon(id) == key`. This already covers QuestDungeons, ObjectiveDungeons, objective rows on the instance map, and pickups/turn-ins inside.
2. The FDJ snapshot's `DB[dungeon].quests` (its curated list per dungeon, including the "return to X" steps).
3. A new hand-made table, `QuestDBManual.DungeonQuestsExtra`, for anything both of those miss.

The **chains** are built per goal, back to the first step. All the links already exist in our data: `Catalog:GetPrerequisite`, the reverse of QuestDBChains' `ChainNext`, the header `nextId`, `ManualChains`, and (new, from the snapshot) FDJ's `QUEST_PREREQ_CHAINS`. FDJ's chains are deliberately "required to unlock" only and skip optional breadcrumbs, so they win when they disagree with the generated links.

**Follow-ups** are quests after a goal in its chain that are turned in outside, for example "Return to Sully McCleary". They are kept for the Hand-in phase.

**Wings.** A goal belongs to a wing when its objective boss or room belongs to that wing. The wing comes from DungeonEncounter's boss list plus the FDJ snapshot's wing data. When a wing can't be told, the quest is listed under every wing of that dungeon (shared quests keep shared progress, as in Dungeon Questie).

**Faction variants** (Krol'dok 94973/94980 and others) are filtered per character with the existing `Catalog:IsEligible`.

Output: `DungeonIndex:Get(key)` returns `{ goals = {...}, chain = { [goal] = { step1, step2, ... } }, followUps = {...}, bosses = {...}, rares = {...} }`.

**Audit tool.** `Tools/audit_dungeon_quests.py` compares our per-dungeon lists with Dungeon Questie's and FDJ's, and writes `Docs/DungeonQuestAudit.md` listing what each source has that we don't. It reads both addons from disk and bundles nothing from them. This is the "check before claiming" step for missing quests.

### 2.3 The planner: where you are with each quest

New `Quest/DungeonPlan.lua`. It is pure logic with no UI, so it can be tested offline. It reruns on `QUEST_STATE_CHANGED`, level-up and `QUEST_CATALOG_READY`.

**Step state for each goal:** walk the goal's chain from the start and stop at the first step that isn't flagged done (`Api:IsFlaggedCompleted`):

| First unfinished step is… | State |
|---|---|
| in the log, ready to turn in | `turnin` |
| in the log, objectives outside the dungeon | `chain` (a quest to do now, outside) |
| in the log, objectives inside (it's the goal or an inside step) | `packed` (ready for the dungeon) |
| not in the log, and can be picked up now | `pickup` |
| not in the log, picked up inside the dungeon | `inside` |
| not in the log, level too low | `level` (+ the level) |
| not in the log, unavailable (faction, class, rep, `Rules:Check`) | `blocked` (+ the reason) |
| everything done | `done` |

"Can be picked up now" is the `available()` check that sits inside `Pins:GetGivers` today: eligibility, blacklist, not in the log, not done, and `Rules:Check`. **It moves to `Catalog:IsAvailableNow(questID)`**, so the giver pins and the planner can never disagree.

**The dungeon's phase**, worked out from those states:

```
Run      you're inside the focused dungeon (Catalog:CurrentInstance)
Hand-in  outside, and every goal in the log is ready to turn in,
         with no inside work left
Ready    manual Ready is on,
         or no goal is in pickup / chain / turnin outside
         (everything reachable is gathered)
Gather   otherwise
```

- **Gather → Ready switches by itself** (Decision 2). Chat says "Ready for Maraudon: the tracker now shows only Maraudon's quests." The tracker's Ready box shows it, and unticking it goes back to gathering.
- Quests at `level` or `blocked` never hold the switch back: "if we don't want to get all the quests".
- Manual Ready is saved per character for each dungeon.

### 2.4 The focus filter: one switch the whole addon reads

New `Quest/DungeonFocus.lua`. Saved per character: `{ dungeon = activityId, trackerMode = "quests" | "dungeon", ready = { [activityId] = true } }`.

`Focus:IsActive()` is true only when the tracker is in Dungeon mode and a dungeon is focused. While it's active, the planner supplies:
- `Focus:Allows(questID)`: whether an in-log quest is shown. Gather shows the chain steps and goals in the log. Ready and Run show the goals, plus inside pickups once taken. Hand-in shows the finished goals and their follow-ups.
- `Focus:Pickups()`: the virtual pickup entries for the tracker and giver pins, as `{ questID, giverPoint }`.

**Where it plugs in.** Each hook is one guarded line, so Quests mode is untouched:

| File | Change |
|---|---|
| `QuestState:GetWatchedQuests()` | also filters by `Focus:Allows` when Focus is active. Tracker, Routing, Overlay and Items all go through this |
| `QuestPins:Collect` | objective and turn-in pins skip quests Focus doesn't allow (it reads `State.Quests` directly) |
| `QuestPins:GetGivers` | when Focus is active, keeps only the givers of `Focus:Pickups()`. The cache key gains `Focus.Serial` |
| `QuestRouting:Recalc` | adds pickup candidates (new target kind `"pickup"`, drawn like a giver), and in Ready an `"entrance"` candidate via `Catalog:GetNearestInstanceEntrance` |
| `QuestTracker:Render` | Dungeon mode draws the header, pickup rows and run panel, then the usual quest rows for what's left |
| `DungeonPins` | the quest filter while Focus is active, plus the greyed downed bosses (§2.6) |

Debug mode's simulated quests (`q.simulated`) go through the planner like real ones, so the whole flow can be tested at any level. Anything that talks to the game or the group still skips them, per the existing rule.

### 2.5 The run recorder

New `Quest/DungeonRun.lua`. Our own code, using the event approach FDJ's Run Log proved works on this client. Two client facts drive the design: WoW Forever closes COMBAT_LOG_EVENT_* to addons, and many values arrive as *secret values*. Every value is checked with `issecretvalue` before use, as QuestCollector already does.

**What counts as a run.**
- One copy of a dungeon, identified by the zoneUID in creature GUIDs (`Creature-0-server-map-zoneUID-npc-spawn`), plus the instance id.
- It **starts on the first kill inside** (user: "once we enter the dungeon and make our first kill").
- Going back in within 90 minutes (20 after the final boss) continues the same run. That covers corpse runs and vendor trips, and the time outside is logged.
- "<Dungeon> has been reset." (`INSTANCE_RESET_SUCCESS`) or a new zoneUID starts a new run.

**Kills.** Every source is merged inside a 3-second window, so one death is counted once:

| Source | Gives |
|---|---|
| `ENCOUNTER_END` (success) | boss by encounter id → `QuestData.Encounters`. The best signal, and language-proof |
| `PARTY_KILL` / `UNIT_DIED` | GUID → npc id (when not secret) |
| `CHAT_MSG_COMBAT_XP_GAIN` "X dies, you gain N experience" | name + XP |
| `CHAT_MSG_COMBAT_HOSTILE_DEATH` "X dies." | name |
| a corpse seen on a nameplate or the target | npc id (catches kills the events missed) |
| loot only that boss drops, seen in a roll or loot window | boss killed (FDJ's "lootkill") |

Boss and rare lists come from the same lists DungeonPins draws (Leatrix pins, FDJ snapshot, `DUNGEON_RARES`), matched by npc id, then encounter id, then name or alias. **A fallback is learned:** the npc id → name pairs seen are stored account-wide and reused.

**Totals.**

| Total | How it's counted |
|---|---|
| **XP** | `PLAYER_XP_UPDATE` deltas, with level-ups handled. Split into mob XP (matched to kills) and quest XP (`QUEST_TURNED_IN`'s XP) |
| **Gold** | Money looted (`CHAT_MSG_MONEY`, including party shares) and the net `PLAYER_MONEY` change. The tracker shows money looted |
| **Time** | First kill → final boss kill (or now). Time outside is listed separately |
| **Deaths** | `PLAYER_DEAD`, plus party members' deaths when the GUID is readable |
| **Trash** | Kills that aren't bosses or rares, out of the total seen (learned for each dungeon) |

**Saved runs:** per character, the last 100 runs (Decision 5). Each run holds dungeon, wing, start, end, kills `{t, npc, name, boss, xp}`, totals, deaths, outside spans and loot (§2.6).

### 2.6 Loot and rolls

| Event | Records |
|---|---|
| `LOOT_READY` / `LOOT_OPENED` | each slot's link + `GetLootSourceInfo` → source npc → boss |
| `START_LOOT_ROLL(rollID)` | the item link up for a roll |
| `hooksecurefunc("RollOnLoot")` | your own Need/Greed/Pass |
| `CHAT_MSG_LOOT` (patterns built from the game's own `LOOT_ROLL_*` / `LOOT_ITEM*` format strings, so every language works) | who chose Need/Greed/Pass, everyone's roll numbers, the winner ("X won: item", "You won"), "everyone passed", and who received what |
| Master looter / free-for-all | winner = whoever received it, choice = "looted" |

- Each drop is stored on the boss kill it came from: `{ id, link, winner, choice, roll, rolls = { {name, kind, n}, ... } }`. Drops are matched by source npc, else by "only this boss drops it", else by "a good item rolled on within 3 minutes of the last boss".
- **The boss tooltip after the kill** lists each drop in quality colour, with the winner (class colour when known), Need/Greed and the roll, and "(you)" when it was you. With Shift held, it lists everyone's rolls.

**The loot table before the kill:**
1. **The FDJ snapshot, extended with `loot`.** `Map/DungeonJournalSnapshot.lua` already copies `DB[dungeon].bosses`, and adding each boss's `loot`/`probableLoot` is a few lines. `Tools/import_fdj_snapshot.py` writes it to a new `Map/Data/DungeonLootData.lua`. See Decision 1.
2. **Learned drops:** every drop the run recorder attributes to a boss is added account-wide. A boss missing from the snapshot (a new Forever boss) gains a table this way. Learned drops can also be added to the collector export later.
- Item names and icons come from the game (`Item:CreateFromItemID` / `GET_ITEM_INFO_RECEIVED`). We store ids only.

**Greyed bosses on the map:** `DungeonRun:IsBossDown(instKey, bossName/npcID)` is read by `DungeonPins` for the boss pin's art (`SetDesaturated`, alpha, tick). Only the current run counts, so leaving and coming back within a lockout still shows them down.

### 2.7 Group sync (optional, last phase)

Boss kills go to the group on the existing `AzerothAtlas1` prefix as `K|inst|encounter|npc`. A member whose client missed the kill (out of range, or dead) still greys the boss and counts it. No loot data is sent; each client reads the loot chat itself.

---

## 3. Saved data

| Where | Key | Holds |
|---|---|---|
| char `Quest.DungeonFocus` | `dungeon`, `trackerMode`, `ready[activity]`, `journalDungeon`, `showAll`, `folded[section]` | focus and UI state |
| char `Quest.DungeonRuns` | `runs = { ... }` (cap 100), `nextId` | the run history |
| global `DungeonLearned` | `names[npc]`, `loot[inst][boss] = {itemId = count}`, `trash[inst]` | what's learned while playing, account-wide |
| profile `Quest` options | see §4.4 | settings |

Options are read through `Core:Opt` with DEFAULTS, the existing rule, so older profiles get the new defaults.

---

## 4. Files

### 4.1 New

| File | What |
|---|---|
| `Tools/gen_dungeon_list.py` | wago `wowf` → `Quest/Data/DungeonList.lua` (dungeons, wings, levels, encounters) |
| `Tools/audit_dungeon_quests.py` | cross-check against Dungeon Questie/FDJ → `Docs/DungeonQuestAudit.md` (nothing bundled) |
| `Quest/Data/DungeonList.lua` | generated |
| `Map/Data/DungeonLootData.lua` | generated from the extended FDJ snapshot (Decision 1) |
| `Quest/DungeonIndex.lua` | the quests, chains, bosses and rares of each dungeon |
| `Quest/DungeonPlan.lua` | step states and phases |
| `Quest/DungeonFocus.lua` | focus, tracker mode, the filter hooks |
| `Quest/DungeonRun.lua` | the run recorder: kills, XP, gold, time, deaths |
| `Quest/DungeonLoot.lua` | drops, rolls, winners, learned loot |
| `Quest/DungeonJournal.lua` | the Dungeon Journal tab |
| `Quest/DungeonTrackerPanel.lua` | the tracker's Dungeon-mode header, pickup rows and run panel |
| `Tools/tests/dungeon_journal.lua` | offline tests (§6) |

### 4.2 Changed

| File | Change |
|---|---|
| `Quest/Quest.xml` | load order: DungeonList data, then Index → Plan → Focus → Run → Loot after Routing, then the UI files after QuestList |
| `Quest/QuestCatalog.lua` | `IsAvailableNow` (moved out of Pins), `GetChainSteps(goal)` (ordered chain list) |
| `Quest/QuestPins.lua` | uses `Catalog:IsAvailableNow`; Focus filter in `Collect` and `GetGivers` |
| `Quest/QuestState.lua` | Focus filter in `GetWatchedQuests` |
| `Quest/QuestRouting.lua` | `pickup` and `entrance` targets |
| `Quest/QuestTracker.lua` | Quests/Dungeon title button; hands Dungeon mode to DungeonTrackerPanel |
| `Quest/QuestList.lua` | the tab strip; hands the Dungeon Journal tab to DungeonJournal.lua; the title follows the tab |
| `Quest/HUDArrow.lua` | labels for the new target kinds ("Pick up: …", "Enter Maraudon") |
| `Map/DungeonPins.lua` | greyed downed bosses; loot/drops in the boss tooltip; Focus filter |
| `Map/DungeonJournalSnapshot.lua` + `Tools/import_fdj_snapshot.py` | also copy loot, levels, prereq chains and rares |
| `Quest/Data/QuestDBManual.lua` | `DungeonQuestsExtra`, `DungeonWingOverrides` (hand-made) |
| `Settings/SettingsWindow.lua` | a "Dungeon Journal" section on the Quests tab |
| `Quest/Quest.lua` | the `/aatlas dungeon …` slash command; new DEFAULTS |
| `Tools/tests/run.py`, `harness.lua` | new test file; stubs for the loot/roll/encounter events |
| `CHANGELOG.md`, `Docs/ROADMAP.md` | entries |

### 4.3 Slash commands

```
/aatlas dungeon                open the Dungeon Journal tab
/aatlas dungeon <name>         focus a dungeon (part of a name is enough)
/aatlas dungeon off            clear the focus, tracker back to Quests mode
/aatlas dungeon ready          toggle manual Ready
/aatlas dungeon run            print the current run's summary
/aatlas dungeon dump <name>    debug: goals, chains, step states (like /aatlas quest dump)
```

### 4.4 Settings (Quests tab → "Dungeon Journal")

Defaults in brackets:
- Switch to Ready by itself once everything is gathered [on]
- Focus the dungeon you enter, and switch the tracker to Dungeon mode [on] (Decision 3)
- Show the run panel on solo runs [on]
- Run panel: show time [on], XP [on], gold [on], bosses [on]
- Grey out downed bosses on the dungeon map [on]
- Print a run summary in chat when the final boss dies [on]
- Share boss kills with the group [on] (§2.7)
- Hide grey / too-high dungeons in the list [on] (the "Show all" button flips this)

---

## 5. Build order

Each phase ends deployed to the live AddOns folder with offline tests passing, and with an in-game check list for you. Phases 1–2 change nothing you can see, apart from the debug dump.

| # | Phase | Delivers | Can be tested by |
|---|---|---|---|
| **0** | **Probes** | `/aatlas dungeon probe` logs what this client gives inside a dungeon: ENCOUNTER_END ids, whether PARTY_KILL/UNIT_DIED GUIDs are secret, `GetLootSourceInfo`, the CHAT_MSG_LOOT formats, `C_LFGList` levels. FDJ shows most of this works, but our run code should be checked against your client | one dungeon run, then send me the ErrorLog/collect dump |
| **1** | **Data** | `gen_dungeon_list.py` + DungeonList.lua; snapshot extension (loot, prereq chains, levels, rares) + re-import; DungeonIndex; the audit report | offline tests; `/aatlas dungeon dump Maraudon` |
| **2** | **Planner + Focus core** | DungeonPlan states and phases; `Catalog:IsAvailableNow` refactor (Pins unchanged in behaviour, covered by tests); Focus state + slash commands | offline tests with simulated quests (debug mode) |
| **3** | **Dungeon Journal tab** | tab strip; drop-down with level order and filters; quest sections with step states and click-to-route; bosses and rares with loot hover (pre-kill); run history placeholder | in game: browse, filters, hover |
| **4** | **Tracker Dungeon mode + map filter** | the Quests/Dungeon button; Gather pickup rows and chain rows; Ready (auto + manual) with outside/inside and entrance routing; Hand-in; filters in Pins, Overlay, Routing, Items, Givers; arrow labels | in game: pick a dungeon at your level and gather it; check Quests mode is unchanged |
| **5** | **Run recorder + run panel** | runs, kills, bosses, rares, trash, XP, gold, time, deaths, resume/reset; the run panel; greyed bosses on the map; chat summary | in game: one full run, solo or grouped |
| **6** | **Loot + rolls** | drops matched to bosses; Need/Greed/Pass, roll numbers and winners from chat; post-kill hover on the tracker, journal and map; learned loot | in game: a grouped run with rolls |
| **7** | **History, sync, polish** | Runs section in the Dungeon Journal (details hover, delete); group kill sync; settings section; changelog; docs; screenshots | in game |

Rough size: about 3,500–4,500 new Lua lines over the 8 phases, plus 2 Python tools. Phases 1–4 are the quest side and 5–7 the run side. Each half works on its own, so they can ship separately.

---

## 6. Tests

New `Tools/tests/dungeon_journal.lua`, run by `python Tools/tests/run.py`.

**Data**
- every DungeonList entry joins an Instances key
- every wing maps to its dungeon
- encounter ids are unique

**Index**
- Maraudon's goals include 7068/7070 (shards), 7029/7041 (vial) and 7067 (Pariah)
- Zul'Farrak includes Gahz'rilla and Tiara of the Deep, with their chains back to the Hinterlands Venom Bottles quest
- Alcaz includes 96772, 96334, 96332 and its follow-ups
- faction variants are split

**Planner**
- states for a fresh level-44 character: pickup, level, blocked
- a chain step in the log gives `chain`; the goal in the log gives `packed`
- Gather → Ready switches when the last reachable pickup is taken, and not while a `level` quest is left
- manual Ready wins
- Hand-in comes after leaving with goals complete

**Focus**
- off: `GetWatchedQuests`, givers and pins are identical to today's (a snapshot comparison)
- on: only the focused set; pickups become giver pins; routing picks a pickup in Gather and the entrance in Ready

**Run**
- stubbed events: a kill merged from ENCOUNTER_END + XP chat + UNIT_DIED counts once
- secret values are ignored
- resume within 90 minutes continues the run; reset starts a new one
- the XP delta over a level-up is right
- money from the loot chat is counted

**Loot**
- the chat patterns for need, greed, roll and won, built from stubbed globals
- the winner and choice land on the right boss
- master loot is handled
- "only this boss drops it" marks the kill

**UI smoke**
- the journal tab and tracker Dungeon mode render with no errors on empty, gathering, ready and run states

---

## 7. Edge cases and how they're handled

| Case | Handling |
|---|---|
| Dungeon quests done outside (Maraudon's shards, vial, Khans) | the **Outside** group in Ready; routed before the entrance |
| Quests picked up inside (Belnistrasz, Alcaz's Perfumed Note) | state `inside`; they don't hold back Ready; they show in Run once taken |
| A quest started by a drop inside (Krol'dok Moulding) | listed as `inside`, with the dropper's name |
| Chain started by an item (Hinterlands Venom Bottles → ZF) | the start-item rule already gives the pickup a place; it's used as a pickup step |
| Breadcrumbs | FDJ's chains skip optional ones; a breadcrumb whose follow-up is in progress shows as skipped, not required |
| Wings (SM, DM, Strat, BRS) | separate list entries; quests split by boss/room; unknown → shared |
| Shared entrances (BRD/BRS/MC/BWL, the AQ raids) | the entrance comes from the wing's own Instances key; raids are out of v1 |
| Two entrances (Uldaman back door) | `GetNearestInstanceEntrance` |
| Level too low for the last quest | footer "2 more at level 47"; doesn't block Ready |
| Rep/unknown-locked quests (Khan Shaka investigation) | `blocked` with `Rules`' reason, or "requirement unknown"; never routed to |
| Repeatable / daily quests | listed, but they don't count toward the Gather total |
| FDJ also installed | we don't read it; two run trackers would show, so a one-time tip offers to hide ours or tells you FDJ's `/dj tracker` |
| Dead / ghost run back | time outside is logged; the run keeps going |
| Leaving mid-run for a vendor | same run if back within 90 minutes |
| Debug simulated quests | go through the planner; never sent to the group or recorded |
| Secret values (names inside Forever dungeons) | ignored everywhere; npc ids and encounter ids are preferred |

---

## 8. Decisions: my defaults (tell me to change any)

1. **Loot tables before the kill.** **Bundled from FDJ, filled out from Dungeon Questie / Wowhead.** Settled 2026-11-28 (user: "the boss loot is public data we dont need permission to publish it we can also dungeon questie or wow head so dont hold back there"). Learned drops add to it.
2. **Gather → Ready.** Default: **switch automatically**, with a chat line and the Ready box to undo it. Alternative: ask with a popup first.
3. **Entering a dungeon without a focus.** Default: **focus that dungeon and flip the tracker to Dungeon mode**; leaving puts the tracker back where it was. Alternative: only the run panel appears and the tracker stays in Quests mode.
4. **Raids.** Default: **dungeons only in v1.** Raids can use the same system later.
5. **Run history size.** Default: the **last 100 runs per character.**
6. **Name clash.** FDJ's own window is also titled "DungeonJournal". Ours is a tab inside our Quest Journal, so it's fine, but say if you'd like a different tab name.

---

## 9. Before public release

- **Boss loot, dungeon quests and chains** (FDJ, Dungeon Questie, Wowhead): public game data, cleared to ship (2026-11-28).
- **wago.tools client data** (levels, encounters) is the game's own data, the same as the map data we already ship.
