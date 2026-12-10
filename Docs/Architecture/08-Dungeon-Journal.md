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
| Dungeon pins | `Map/DungeonPins.lua` | 1,687 | Bosses (portraits, dragons, greyed when down), level exits, entrance, quest spots on a dungeon map |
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
| **ready** | The dungeon's quests in your log, "Pick up inside" (where each giver is in there; its heading folds, "-" / "+", right-click for the journal), the entrance | The entrance |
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
| `collect` | Never picked up (hand fix `turn_in_only`, `Catalog:TurnInOnly`): you bring the items and the giver hands it in at once. A repeatable one is never `done`, even after a hand-in |
| `level` | The next quest needs a higher level, and nothing else (it's asked again at the level it needs) |
| `rep` | It needs more reputation, and maybe a higher level, and nothing else (detail: the faction, the standing value it needs, the level). Asked again with `Rules:Check`'s `ignoreRep` |
| `blocked` | Never for you: another race, class, faction or profession (or too much reputation, a spell, past it), the quest itself or a quest that has to be turned in before it (`barred()`: all of them; of "any one of these", every one). Also anything else that keeps it from being offered now |

`level`, `rep` and `blocked` never hold back Ready ("if we don't want to get all the quests"), and they don't show on the tracker or in the Fast order, except that the tracker has a line for each faction a `rep` quest waits on (`DungeonPanel.RepNeeds`): "Rep: Timbermaw Hold, Unfriendly 1500/3000", "needs Neutral" on the right, in every phase, its tooltip the quests it opens (user, 2026-12-06: "track the rep status"). The journal leaves `blocked` quests out altogether (nor do they count in its "n of m in your log"); `level` ones close the Quests to gather list, greyed, the soonest first, then the `rep` ones, greyed, for reference. The title says what each is waiting for ("- needs level 58", "- needs Friendly with Thorium Brotherhood", "... and level 60"); a `rep` card's line under it says where you stand ("You're Neutral 1200/3000 with Thorium Brotherhood"), folded or not.

A chain step in your log that's handed in inside the dungeon (`Catalog:TurnInInside`; Operative Bijou, to Bijou in Lower Blackrock Spire) sets the row's `turnInInside` (ready) or `workInside` (its objectives inside too). It doesn't count as gathering left (`plan.gatherLeft`) but as needing the dungeon, the tracker keeps it in every phase (`allow`) under "Turn in inside" or "Inside" (`Focus:GroupFor`), the run window watches it, and the Fast order's chain stops end before it. A dungeon quest in your log that's also an earlier step of another of the dungeon's quests (Operative Bijou, step 1 of Bijou's Reconnaissance Report: both on Lower Blackrock Spire's list) gets one card, its own: `row.leadsTo` makes it say what it leads to and list that chain's steps when opened, and the other quest's row (`row.dupOf`, `row.dupHeld`) isn't listed. That other quest waits until the one you hold is handed in. It isn't gathering (`counts.dupGather`), and the Fast order skips it (`DungeonRoute` graph). With For The Horde! (Rend, in Upper Blackrock Spire) in the log, Blood of the Black Dragon Champion's chain has no stops, and the tracker can be Ready. Done, For The Horde! is a turn-in. Handed in, the chain's steps from What the Wind Carries are gathering again.

A chain step done in another dungeon waits the same way, when its hand fix `chain_waits` names that dungeon (`Catalog:ChainWaits`; only Egg Freezing and Egg Collection, Upper Blackrock Spire, for Scholomance's Dawn's Gambit). With it in your log and not done, the row gets `waitsIn` (the dungeon's name): not gathering (`counts.waitGather`), no Fast order stops, and kept on the tracker (`allow`) under Leads to outside the run. The tracker draws `DungeonPanel.ElsewhereNote` under its title: "This step and the next, Egg Collection, are both done in Upper Blackrock Spire." The journal's card (`DJ:QuestCard`) has the same line under its title, for the step in your log or, still to pick up, the step you pick up next. Not picked up yet, it's a Fast order pickup and its chain's stops end there. Done, its turn-in and the next steps are stops again. On that dungeon's own journal (the name matches) nothing changes.

A `level` or `rep` row is the dungeon quest itself, greyed. When that row's step is picked up inside, the row sets `pickInside`: the journal lists it under Pick up inside, greyed, instead of Quests to gather.

**Hand fix `journal_start` (`Catalog:JournalStart`, data `JournalStarts`): a card for the quest the chain starts with.** Only quests with the fix get this; today that's Breastplate of the Chromatic Flight and Legplates of the Chromatic Defier (`fixes/dungeons/blackrock-spire.toml`: The Matron Protectorate, from Awbee in Upper Blackrock Spire). The user asked for it for those two only (2026-12-05: "i only wanted you t touch the quest i named"), so don't extend it to other quests unless asked. With the fix, the row is `startCard`:
- `StepFor` walks the chain for a `level` or `rep` goal too. That makes the row's step the first one still to do: picked up inside, so `pickInside`; in your log, the row is that step's state.
- The card is that step: the step's title and its own need ("- needs level 57"; `stepState` / `stepDetail`). The line under it, kept when folded, says who gives it and what it leads to: "Awbee - leads to Breastplate of the Chromatic Flight and Legplates of the Chromatic Defier".
- `startCard` rows at the same step and state are one card: the first row gets `leadsToAll`; opened, the card lists each quest's chain, a shared step once. The others get `dupOf` and aren't listed.
- `gatherLeft` and `later` (the summary's "n later") count that card once. `total` ("n of m in your log") counts the dungeon's quests.

**Key and attunement pages** (2026-12-10, user: "give the key to scholo and any other atunment their own section like ony attunment"): Key to Scholomance, Seal of Ascension, Shadowforge Key, Molten Core Attunement and Krol'dok Compound Key are chain pages of ours, made by `import_fdj_loot.py` (`ATTUNEMENTS`) from Forever Dungeon Journal's record of each chain's last quest; the steps before it are its prerequisite chain, as on FDJ's Onyxia Attunement page. Each page's `dungeons` names the journal pages that link to it; a page without one is linked from its `parent` (Mallet of Zul'Farrak). `Index:PagesFor(e)` lists them; a dungeon's Overview shows them under "Keys and attunements" (`DJ:KeysCard`). The two Key to Scholomance quests are done outside, so `fixes/dungeons/scholomance.toml` takes them off Scholomance's list; the other keys' quests are done in a run and stay on their dungeon's list too.

The Tier 0.5 chain lives only on its chain page (user, 2026-12-05: "we have a whole section just for those"). `fixes/tier-0.5.toml` takes its quests off every dungeon's list with `journal_drop`. That covers each quest of the page's chains (`UnlockChains` and `Index:Chain` of its 18 Saving the Best for Last quests) and each class's version of a step, which shares the step's name. `Tools/tests/dungeon_journal.lua` rebuilds that set from the page's data and fails if one shows up in a dungeon's list again.

A quest handed in inside the dungeon says "Turn in inside" on the right only once it's ready; still to finish, it's "In your log" (Urok Doomhowl).

`barred()` runs before the level and reputation are looked at: asked again at the level it needs, a quest that also needs an earlier quest used to stop at "needs quest" and was kept as `level`, whatever else barred it (Fiery Plate Gauntlets for a non-Blacksmith), and a chain whose next step only another race can take was offered as a pickup (The Wrath of Rath'mael for a Tauren).

**Fast order** (`DungeonRoute`): every chain still to do becomes its stops (pick up, objectives, turn in, the next step, ...). A step shared by two chains is one stop. A small beam search picks the order that walks the least, counting a trip to the other continent as more than any walk on one. The tracker lists the stops; the arrow takes the first it can point at (a pickup with no known place, and its later steps, are passed over).
- **Near stops first** (`NEAR_YARDS`, 150): while a stop it can take is that close to where the search stands, it takes one of those before anything farther. Walking least alone left a giver you're next to for the way back (Blackmaw Hold: Ogtinc, a hundred yards from Ekkal, came after Thunder Bluff). Now what's by the flight path you land at is step 1 (Jediga at Valormok; user, 2026-12-05).
- **A step whose work is inside this dungeon** (`Catalog:GetQuestDungeon` is the dungeon's key, and it isn't ready): its pickup and any objectives outside are stops. Its turn-in and the rest of the chain aren't: they come after the run. This applies to every dungeon: Blackmaw Pouches, What Is Going On? in Blackrock Depths, Message to Maxwell in Lower Blackrock Spire, about 40 steps in all. Before, the Fast order had you hand these in before the dungeon (user, 2026-12-05, Blackmaw Pouches: "i would need to go to dungeon and do quest to turn it in"). Once you hold the step, its chain waits (`dupHeld`, above) when the step is one of the dungeon's own quests.

**Hand fix `journal_chain`** (data `JournalChains`, applied by the build in `apply.lua` over FDJ's `UnlockChains`): a dungeon quest's chain, in place of FDJ's. None is set now. Blackmaw Reclamation had one (Blackmaw Pouches before Report to Rageroar) until the user found what Ekkal waits for is Neutral with Timbermaw Hold (2026-12-06); that is a `rule` fix (`m=576:0`) on Report to Rageroar and The Twin Bears in `fixes/dungeons/blackmaw-hold.toml`.

**Hand fix `turn_in_only`** (data `TurnInOnly`, shipped in `QuestDBRules.lua`): a quest that's never picked up or in the log. Only the Argent Dawn's Scourgestone turn-ins have it (`fixes/scourgestones.toml`; user, 2026-12-07: "this is not a quest you pick up, you just collect the items and turn them in"). Once its own prerequisites are met (an Argent Dawn Commission), the row is `collect`. It isn't gathering, isn't in `pickups` (no tracker or map pickup, no Fast order stop), and doesn't hold back Ready. The journal lists it under "Collect inside <dungeon>", after Inside: "Nothing to pick up: hand the items in to Argent Officer Garush, as often as you like", where it's handed in in the title, and on the right the count of its `QuestItems` in your bags ("7 in bags"), else "Collect". The user wants the stones kept in each dungeon's list (2026-12-04: "the goal is to be able to hone in on a single dungeon"); today that's Scholomance (Invader's, Corruptor's).

**Hand fix `journal_pickup`** (data `JournalPickups`, shipped in `QuestDBDungeons.lua`): our own words for where a quest is picked up. `DungeonIndex:HandPickupText` returns them, and they win over FDJ's words and the giver's name in the journal's rows and tooltips and the tracker's Pick up inside. Only Feeding Time! has them: the Flesh-Eating Lasher near the end of Blackmaw Hold (its giver is placed inside with no spot, `start_if_missing` "Flesh-Eating Lasher|2974|32|0|0"), and what drops the Fel-Tainted Flesh it wants.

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
| **Quests** | Cards per quest, in sections: Quests to gather, Leads to, Outside, Pick up inside, Inside, Collect inside, Turn in inside, Turn in elsewhere, Done. "(Zone - Subzone)". Too-high and reputation-locked quests greyed at the bottom of Quests to gather, or of Pick up inside when they're picked up in the dungeon (Seal of Ascension); quests you can't get aren't listed. A chain step in your log is under Leads to, unless it's handed in inside the dungeon: then under Turn in inside once ready (Operative Bijou, with what it leads to, as under Leads to), or Inside while its work is in there too. Collapse all / Expand all |
| **Enemies** | Bosses (portraits, abilities and loot as two folds), rares, trash; danger tags (CC, heals, enrage) and a red "!" |
| **Loot** | Per boss and trash; filters (slot, armour type, wanted); want checkboxes; dressing room |
| **Runs** | Every run: date, time, deaths, XP, gold, bosses, loot, Podium award. Click for details beside the journal; delete a run with the right-click menu or Shift-right-click |

Right-click menus (mobs, bosses, items, runs) share text with the group, put it in the chat box, copy it, link loot tables, or copy Wowhead links. Long messages are split into lines under 255 characters, never mid-word.

## The map side

- **`DungeonPins`** draws on a dungeon's map: bosses with their portrait in a round mask and a dragon frame (gold when a quest needs them), downed bosses greyed and ticked, level exits (click to change floor), the entrance, quest givers and spots inside (numbered where order matters, like Sunken Temple's statues). Pins come from the bundled FDJ snapshot (`DungeonJournalData.lua`), Leatrix's pins for classic dungeons, and your sightings (`NoteDungeonSighting`). Where the snapshot has a Forever dungeon's pictures but no bosses on them (Blackmaw Hold, Shaper's Terrace), the levels take Leatrix's pins for the same pictures (`"2974"`, `"2974_2"` ...; same frame), with their level arrows and entrance. `Map/Data/DungeonExtraPins.lua` (hand-kept, sources in its comments) adds what neither has, per game map (or Upper Blackrock Spire's tile level): summoned bosses and rares (Lower Blackrock Spire's, Upper's whole roster, the Crimson Hammersmith, Death Knight Darkreaver, Kormok, Mor Grayhoof, Lord Valthalak), notes on existing pins (how Hurley Blackbreath is called), and quest givers and loot spots inside (Princess Moira, the Rugged Traveler, Bijou, the Mosh'aru tablets, the Warlord's Command documents, Kariel Winthalus' remains). Forever dungeons' extra spots stay in `DungeonPins.lua`'s `EXTRA_QUEST_PINS` (by FDJ level).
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
