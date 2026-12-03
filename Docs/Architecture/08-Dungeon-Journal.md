# 8. The Dungeon Journal system

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02. Built 2026-11-28 (released in 1.1.0), reworked 2026-11-29 (1.1.1) after your Sunken Temple runs.

It's our own version of Forever Dungeon Journal, Dungeon Questie and Forever Dungeon Routes in one. It covers each dungeon's quests inside and out, the chains that lead to them, bosses, rares, trash and loot, a guided "gather everything, then go in" mode, and a recorder for every run.

## The pieces

Eleven pieces in `Quest/` and four in `Map/`:

| Piece | File | Lines | Job |
| --- | --- | --- | --- |
| `DungeonIndex` | `Quest/DungeonIndex.lua` | 756 | What belongs to each dungeon: list in level order, quests, chains, bosses, loot, abilities, trash. Data only. Each entry's quest list, pickup words and unlock chain come ready-made from the quest database (`QuestDBDungeons.lua`; [page 10](10-Data-and-Tools.md#the-quest-database-build)); `build.py --why <questID>` says which entries list a quest and why. |
| `DungeonPlan` | `Quest/DungeonPlan.lua` | 301 | Where you stand with each of a dungeon's quests, and the dungeon's phase. Logic only. |
| `DungeonFocus` | `Quest/DungeonFocus.lua` | 337 | The one switch: tracker mode (Quests / Dungeon) and the focused dungeon; filters what the tracker, map and arrow show |
| `DungeonRoute` | `Quest/DungeonRoute.lua` | 304 | The **Fast** order: which lead-in steps to do in what order to walk the least |
| `DungeonRun` | `Quest/DungeonRun.lua` | 1,166 | Records each run: kills, bosses, rares, XP, gold, deaths, trash, drops, rolls |
| `DungeonRunWindow` | `Quest/DungeonRunWindow.lua` | 550 | The small window shown inside a dungeon: time, XP, trash, gold, boss portraits, rares, wanted loot |
| `DungeonPodium` | `Quest/DungeonPodium.lua` | 171 | Copies the Podium addon's end-of-run awards onto our runs (optional) |
| `DungeonWishlist` | `Quest/DungeonWishlist.lua` | 396 | Wanted loot: alerts, "Rolling Need" to the group, the Need/Greed/Pass popup |
| `DungeonRares` | `Quest/DungeonRares.lua` | 775 | Spots rares inside dungeons and in the open world; the click-to-target popup |
| `DungeonJournal` | `Quest/DungeonJournal.lua` | 2,528 | The Dungeon Journal tab: dungeon picker and five pages (Overview, Quests, Enemies, Loot, Runs) |
| `DungeonPanel` | `Quest/DungeonPanel.lua` | 453 | The tracker's rows in Dungeon mode |
| Dungeon pins | `Map/DungeonPins.lua` | 1,646 | Bosses (portraits, dragons, greyed when down), level exits, entrance, quest spots on a dungeon map |
| Dungeon rooms | `Map/DungeonRooms.lua` | 490 | Room shapes, which room you're in, group members' rooms |
| Rare stars | `Map/RarePins.lua` | 212 | World rare spawns on the map |
| FDJ snapshot | `Map/DungeonJournalSnapshot.lua` | 169 | `/aatlas fdjsnapshot`: copies Forever Dungeon Journal's data for the offline importer |

## How they connect

```mermaid
flowchart TB
    subgraph Data["Static data (generated)"]
        DL["DungeonList<br/>(GroupFinderActivity)"]
        DLOOT["DungeonLootData<br/>(FDJ's data files; a few boss facts<br/>filled out from Wowhead)"]
        DQ["Quest database: DungeonGoals,<br/>DungeonPickups, DungeonQuests, UnlockChains<br/>(built from FDJ, Dungeon Questie, the catalogue)"]
        DM["DungeonMobData<br/>(vMaNGOS)"]
        DJD["DungeonJournalData, BakedPortraits,<br/>DungeonRoomData, LeatrixDungeonPins"]
        RS["RareSpawns"]
    end
    IDX["DungeonIndex"]
    DL --> IDX
    DLOOT --> IDX
    DQ --> IDX
    DM --> IDX
    CAT["Quest Catalog + Rules + State"] --> PLAN["DungeonPlan<br/>quest states, phase"]
    IDX --> PLAN
    PLAN --> FOC["DungeonFocus<br/>mode + focused dungeon"]
    FOC -->|"AllowSet / PickupSet"| FILT["State:GetWatchedQuests,<br/>Pins:GetGivers, Routing"]
    PLAN --> ROUTE["DungeonRoute<br/>Fast order"]
    ROUTE --> RT["Routing: arrow takes the next stop"]
    RUN["DungeonRun<br/>run recorder"] -->|"DUNGEON_RUN_CHANGED"| UIS
    RARES["DungeonRares"] --> RUN
    RARES -->|"RARE_SPOTS_CHANGED"| RP["RarePins (map)"]
    WISH["DungeonWishlist"] -->|"DUNGEON_WISHLIST_CHANGED"| UIS
    POD["DungeonPodium"] --> RUN
    FOC -->|"DUNGEON_FOCUS_CHANGED"| UIS
    subgraph UIS["On screen"]
        DJ["Dungeon Journal tab"]
        PANEL["Tracker: DungeonPanel"]
        RW["Dungeon Run window"]
        DP["Dungeon map: DungeonPins"]
    end
    IDX --> DJ
    DJD --> DP
    RUN --> DP
    RS --> RP
```

| Event | Fired by | Heard by |
| --- | --- | --- |
| `DUNGEON_FOCUS_CHANGED` | DungeonFocus | Tracker, Dungeon Journal |
| `DUNGEON_RUN_CHANGED` | DungeonRun, DungeonRares, DungeonPodium | Tracker, Dungeon Journal (the Run window re-reads on its own timer) |
| `DUNGEON_WISHLIST_CHANGED` | DungeonWishlist | Tracker, Dungeon Journal |
| `RARE_SPOTS_CHANGED` | DungeonRares | RarePins |
| `RARES_CHANGED`, `DUNGEON_RARE_SPOTTED` | DungeonRares | (nothing listens yet) |

## The two modes and the dungeon's phases

The tracker has two modes. **Quests mode** is the normal tracker: nothing about dungeons filters it. **Dungeon mode** (the skull button, `/aatlas dungeon <name>`, or entering a dungeon with "Dungeon mode on entering" on) follows one dungeon:

```mermaid
stateDiagram-v2
    [*] --> Quests
    Quests --> Dungeon: skull / journal "Track on tracker" / entering a dungeon
    Dungeon --> Quests: skull / /aatlas dungeon off / leaving (if it was automatic)
    state Dungeon {
        [*] --> gather
        gather --> ready: nothing left to pick up or advance outside,<br/>or Shift-click: manual Ready
        ready --> run: you go in
        run --> handin: you come out with everything done
        handin --> [*]: turned in
        gather --> run: you go in early
    }
```

| Phase | Tracker shows | Arrow goes to |
| --- | --- | --- |
| **gather** | "- Gathering": each quest to pick up or advance, with "(Zone - Subzone)" and distance; Fast order if on | The nearest pickup, or the Fast order's next stop |
| **ready** | The dungeon's quests in your log, "Pick up inside" (where each giver is in there), the entrance | The entrance |
| **run** | Your quests for the dungeon; the Run window opens beside it | Quest targets inside, when the dungeon reports your position |
| **handin** | The turn-ins | The turn-in NPCs |

Each quest's state comes from the first step of its chain not yet done:

| State | Meaning |
| --- | --- |
| `done` | Turned in |
| `packed` | The dungeon quest itself is in your log |
| `ready` | ... and its objectives are done: turn it in |
| `chain` | An earlier quest of the chain is in your log: do it |
| `turnin` | An earlier quest is done: turn it in |
| `pickup` | The next quest can be picked up now |
| `inside` | The next quest is picked up inside the dungeon |
| `level` | The next quest needs a higher level |
| `blocked` | It can't be offered to you (class, faction, reputation...; the journal says why) |

`level` and `blocked` never hold back Ready ("if we don't want to get all the quests"), and they don't show on the tracker.

**Fast order** (`DungeonRoute`): every chain still to do becomes its stops (pick up, objectives, turn in, the next step, ...). A step shared by two chains is one stop. A small beam search picks the order that walks the least, counting a trip to the other continent as more than any walk on one. The tracker lists the stops; the arrow takes the first.

## The run recorder

WoW Forever closes the combat log to addons, and inside dungeons some values the client hands over are "secret" (`issecretvalue`). So `DungeonRun` hears kills from several places and counts each death once:

```mermaid
flowchart LR
    E1["ENCOUNTER_END<br/>(a boss fight won)"] --> K["Kill<br/>(one per death, merged within seconds)"]
    E2["PARTY_KILL / UNIT_DIED<br/>(by GUID, when readable)"] --> K
    E3["XP and death chat lines<br/>'X dies, you gain N experience'"] --> K
    E4["A boss's corpse on target<br/>or a nameplate"] --> K
    E5["Loot only that boss drops<br/>(rolled on or looted)"] --> K
    E6["Group: K message from<br/>another Azeroth Atlas"] --> K
    K --> RUN[("run: kills, bosses, rares,<br/>xp, money, deaths, trash, drops")]
    L["START_LOOT_ROLL, CHAT_MSG_LOOT,<br/>LOOT_OPENED"] --> RUN
    X["PLAYER_XP_UPDATE, PLAYER_MONEY,<br/>PLAYER_DEAD, MERCHANT_*"] --> RUN
```

- A run is **one copy** of the dungeon (the zone part of the creatures' GUIDs), starting at the first kill inside. Going back in within 90 minutes (20 once the last boss is dead) continues it; "<dungeon> has been reset" or a new copy starts a new one.
- Kept per character: `char.Quest.DungeonRuns`, the last 100 runs.
- The last boss down: a summary line in chat (`DungeonRunSummary`). With all your quests in there done, it can tell the group (`DungeonQuestsDoneAnnounce`).
- Sunken Temple's six altar trolls count as **one** boss ("2/6 down") and its dragons as pairs.

## Wanted loot

```mermaid
sequenceDiagram
    participant You
    participant DJ as Dungeon Journal (Loot tab)
    participant W as DungeonWishlist
    participant Game
    participant Grp as Group chat

    You->>DJ: tick an item (or Shift-right-click, or "Want it")
    DJ->>W: Add(item, dungeon, boss)
    W-->>You: tracker "Wanted loot", Run window icons
    Game->>W: START_LOOT_ROLL for that item
    W->>You: sound, chat line, raid-warning text
    W->>Grp: "Rolling Need on [item] - it's on my list" (if on)
    W->>You: popup: Need / Greed / Pass, time left
    Game->>W: "You receive loot: [item]"
    W->>W: off the list
```

Seen in a corpse you loot yourself (no roll): the same alert without the buttons.

## Rares

`DungeonRares` spots rares the way RareScanner does, with our own code and data: minimap vignettes (`VIGNETTE_MINIMAP_UPDATED`), nameplates, mouseover and target. It reads the npc id from the GUID, and falls back to the name when a value is secret.

- **Which npcs are rares**: Forever Dungeon Journal's rares, the mob data's rare ranks, and anything the game classifies as rare, which is learned for next time (`char.Quest.DungeonRares`).
- **Alert**: chat, raid-warning text, sound, and a popup with the rare's 3D model. The popup is a secure button whose macro is `/targetexact <name>`, so clicking it targets the rare. Secure buttons can't change in combat, so a rare found in combat pops up when combat ends.
- **Open world** (`RareScanWorld`): the same for world rares, with `Map/Data/RareSpawns.lua` (QuestieDB rare ranks plus vMaNGOS loot) and learned spots. Not alerted again for 5 minutes once seen. Kills grey the star. States: nearby, seen (yellow), killed (grey), not seen.

## The Dungeon Journal tab

The Quest Journal's second tab (`QuestList` hands its window over while it's selected).

| Part | What it shows |
| --- | --- |
| Dungeon picker | Dungeons in level order, coloured by difficulty; quest chains as their own pages; grey dungeons and ones whose quests are too high hidden until "Show all" |
| Track on tracker, Ready | Dungeon mode for this one; manual "done gathering" |
| Find group, LFG Forever | The game's group finder; the LFG Forever addon's search, if loaded |
| **Overview** | Quests, bosses and best loot in one page; sections fold |
| **Quests** | Cards per quest: Leads to, In your log, Quests to gather, Picked up inside, Done. "(Zone - Subzone)", "Why: ...", "Level nn". Collapse all / Expand all |
| **Enemies** | Bosses (portraits, abilities and loot as two folds), rares, trash; danger tags (CC, heals, enrage) and a red "!" |
| **Loot** | Per boss and trash; filters (slot, armour type, wanted); want checkboxes; dressing room |
| **Runs** | Every run: date, time, deaths, XP, gold, bosses, loot, Podium award. Click for details beside the journal; delete a run with the right-click menu or Shift-right-click |

Right-click menus (mobs, bosses, items, runs) share text with the group, put it in the chat box, copy it, link loot tables, or copy Wowhead links. Long messages are split into lines under 255 characters, never mid-word.

## The map side

- **`DungeonPins`** draws on a dungeon's map: bosses with their portrait in a round mask and a dragon frame (gold when a quest needs them), downed bosses greyed and ticked, level exits (click to change floor), the entrance, quest givers and spots inside (numbered where order matters, like Sunken Temple's statues). Pins come from the bundled FDJ snapshot (`DungeonJournalData.lua`), Leatrix's pins for classic dungeons, and your sightings (`NoteDungeonSighting`).
- **`DungeonRooms`** knows room shapes (`DungeonRoomData.lua`, from recordings) so the map can switch floors by room and say which room you're in. It shares your room with group members (message `R|...`; it also reads Forever Dungeon Routes' `FDRGroup` messages; [page 11](11-Addon-Messages.md)).
- The dungeon list for browsing (big map > Dungeons) and the map of a dungeon you're not in both come from the engine's instance canvas ([page 3](03-Map-Engine.md#where-am-i)).

## Saved data

| Key (per character, under `char.Quest`) | Holds |
| --- | --- |
| `DungeonFocus` | Mode, focused dungeon, manual Ready per dungeon, the journal's dungeon, what to go back to after an automatic focus |
| `DungeonRuns` | `runs` (newest last, up to 100), `nextId` |
| `DungeonWishlist` | `items[itemID] = { id, quality, slot, name, dungeon, from, time }` |
| `DungeonRares` | Learned rares; world rares seen and killed |

## Sharp edges

- **Kill detection is a patchwork by necessity.** No combat log, plus secret values. A death can come from six places, and they're merged by time. New dungeons or a client update can change which ones work. The tests cover the parsing; only play shows what the client actually sends.
- **Chat-line patterns** (`makePattern`) are built from the client's global strings, so they follow the client's language. Non-English clients are untested.
- **Third-party data**: loot and journal text come from Forever Dungeon Journal's data, quest lists from Dungeon Questie (through the quest database build), mob abilities from vMaNGOS. Where those have nothing for a boss, a short note and its abilities can be filled out by hand from Wowhead in `import_fdj_loot.py` (`FILL`: Black Guard Swordsmith); the card shows the note under the boss's description. Licences and permissions are tracked separately (see the [main guide](../ARCHITECTURE.md#health-check)).
- **`DungeonJournal.lua` is 2,528 lines.** Its pages (`Page_overview`, `Page_quests`, ...) are natural seams for a split.
