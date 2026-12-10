# 7. The quest system

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02. Routing and the arrow are on [page 6](06-Navigation-and-Routing.md), the Dungeon Journal on [page 8](08-Dungeon-Journal.md), and where the quest data comes from on [page 10](10-Data-and-Tools.md).

The quest system is the `Quest` module (`Quest/`, 33 code files, about 22,000 lines). It knows every quest on WoW Forever, watches your quest log, and shows the result: the Quest Tracker, the Quest Journal, pins and shaded areas on the map, the arrow, quest item buttons, tooltips and messages to your group.

## The pieces

Every piece is a table on `AzerothAtlas.Modules.Quest`, written `Q` in the code (`Q.Catalog`, `Q.State`, ...). The module's `Core` (in `Quest.lua`) owns the options and starts the pieces.

| Group | Piece | File | Job |
| --- | --- | --- | --- |
| Module | `Core` | `Quest.lua` | Options (`Opt`, `SetOpt`), per-character tables (`Char`), start-up, `/aatlas quest` and `/aatlas dungeon` |
| Knowledge | `Catalog` | `QuestCatalog.lua` | Every quest: name, level, giver, turn-in, objective areas, chains, dungeon links; applies the hand fixes; "is it available to me?" |
| | `Rules` | `QuestRules.lua` | Pickup rules: prerequisites, exclusions, level, race and faction, class, profession, reputation, an item you must own (bags or bank: State Secrets' Document Box), start items |
| | `Collector` | `QuestCollector.lua` | Folds your own recordings (made by the Collector addon) into the catalogue at once, by the same rules the build uses for everyone's, which are built into the database. The build runs it too |
| Live state | `Api` | `QuestApi.lua` | One wrapper over the game's quest-log calls (old and new APIs) |
| | `State` | `QuestState.lua` | A cache of your quest log: which quests, objectives, progress, watched or not |
| | `Party` | `QuestParty.lua` | Your group's quests and progress, shared between Azeroth Atlas users |
| | `QuestieComms` | `QuestieComms.lua` | Questie users' progress read from Questie's own messages; ours sent to them if you turn it on ([page 11](11-Addon-Messages.md#questie)) |
| Decisions | `Routing` | `QuestRouting.lua` | Where to go next ([page 6](06-Navigation-and-Routing.md)) |
| | `Pins` | `QuestPins.lua` | Which givers (!), objectives and turn-ins (?) to show, with colours and tooltips |
| | `Overlay` | `QuestOverlay.lua` | Shaded objective areas, where a quest-starting item drops (on a built cave's own floor plan when the spot is in one), patrol and escort lines, numbered steps |
| On screen | `Tracker` | `QuestTracker.lua` | The Quest Tracker window |
| | `List` | `QuestList.lua` | The Quest Journal window: My quests, Party, Debug views, search; hosts the Dungeon Journal tab |
| | `Details` | `QuestDetails.lua` | The quest text panel beside the Journal (parchment or dark), with rewards |
| | `Menu`, `Links` | `QuestMenu.lua` | Right-click menus for quests, items and mobs; chat links, Wowhead links, sharing text in chat |
| | `Items` | `QuestItems.lua` | Quest item buttons beside the tracker, and a key binding for the nearest one |
| | `HUD` | `HUDArrow.lua` | The arrow ([page 6](06-Navigation-and-Routing.md#the-arrow)) |
| | `Notify` | `QuestNotify.lua` | Progress messages to your group, the quest-complete sound |
| | `Tooltips` | `QuestTooltips.lua` | Quest lines on mob and item tooltips; "Hand in here" on NPCs |
| Plumbing | `SuperTrack` | `SuperTrack.lua` | Mirrors the routed quest into Blizzard's marker |
| | `TrackerHider` | `TrackerHider.lua` | Hides Blizzard's own quest tracker (`HideBlizzTracker`) |
| | `Debug` | `QuestDebug.lua` | Debug mode: pick a zone and simulate having its quests |
| | `Export` | `QuestExport.lua` | Writes your recordings to the Export companion addon's file |

## Start-up

`Core:Start()` runs the pieces in this order, each inside `pcall` (a piece that fails is logged; the rest start):

```mermaid
flowchart LR
    A["Catalog"] --> B["Rules"] --> C["State"] --> D["Collector"] --> E["Debug"] --> F["Export"] --> G["TrackerHider"]
    G --> H["Routing"] --> I["SuperTrack"] --> J["Pins"] --> K["Overlay"] --> L["Items"]
    L --> M["DungeonIndex, DungeonPlan, DungeonFocus,<br/>DungeonRun, DungeonPodium,<br/>DungeonWishlist, DungeonRares"]
    M --> N["Tracker"] --> O["List"] --> P["DungeonJournal"] --> R["Details"] --> S["Notify"] --> T["Tooltips"] --> U["HUD"]
```

The catalogue doesn't load all at once. After half a second it unpacks one `QuestDB` chunk every 0.15 s, so login doesn't freeze, then runs `FinishLoad`:

```mermaid
sequenceDiagram
    participant Cat as Catalog
    participant Col as Collector
    participant Bus as EventBus
    participant All as Tracker, Pins, Routing, Journal, ...

    Cat->>Cat: unpack QuestDB1..6 (one chunk per 0.15 s):<br/>the built database, already final
    Cat->>Col: ApplyAll: your own recordings,<br/>folded in on top by the build's rules
    Cat->>Cat: ApplyLearned: positions this client saw
    Cat->>Cat: BuildGiverIndex: which quests each NPC gives
    Cat->>Bus: QUEST_CATALOG_READY
    Bus->>All: draw for the first time
```

Until `QUEST_CATALOG_READY`, the tracker shows your log without map data.

## How a change moves through the system

The usual chain, from the game to the screen:

```mermaid
flowchart TD
    G["Game events<br/>QUEST_LOG_UPDATE, QUEST_ACCEPTED, QUEST_TURNED_IN,<br/>QUEST_REMOVED, UNIT_QUEST_LOG_CHANGED, PLAYER_LEVEL_UP"] --> S["State: MarkDirty, then Scan<br/>(through Api)"]
    S -->|"QUEST_STATE_CHANGED"| R["Routing<br/>recalculate"]
    S -->|"QUEST_STATE_CHANGED"| T["Tracker, Journal, Details<br/>redraw"]
    S -->|"QUEST_STATE_CHANGED"| P["Pins, Overlay<br/>rebuild (the map picks them up within 2 s)"]
    S -->|"QUEST_STATE_CHANGED"| N["Notify: progress messages, sound"]
    S -->|"QUEST_STATE_CHANGED"| I["Items: buttons"]
    S -->|"QUEST_STATE_CHANGED"| D["DungeonFocus, DungeonPlan, Journal"]
    S -->|"QUEST_STATE_CHANGED"| Q["Party: send your log to the group"]
    R -->|"QUEST_ROUTE_CHANGED"| T
    R -->|"QUEST_ROUTE_CHANGED"| SU["SuperTrack"]
    R -->|"QUEST_ROUTE_CHANGED"| I
    O["Settings: Core:SetOpt"] -->|"QUEST_OPTION_CHANGED"| T
    O -->|"QUEST_OPTION_CHANGED"| P
    O -->|"QUEST_OPTION_CHANGED"| R
```

Pieces also call each other directly when they need an answer now (`Q.Catalog:IsEligible(id)`, `Q.State:IsInLog(id)`). Events say "something changed"; direct calls ask a question.

### Quest events

| Event | Fired by | Heard by | Means |
| --- | --- | --- | --- |
| `QUEST_CATALOG_READY` | Catalog, Collector (after merging new recordings) | 13 pieces | The quest database finished loading, or changed |
| `QUEST_STATE_CHANGED` | State, DungeonFocus | 13 pieces | Your quest log changed |
| `QUEST_OPTION_CHANGED` | Core:SetOpt, Settings, Pins | 11 pieces | An option changed |
| `QUEST_ROUTE_CHANGED` | Routing | 7 pieces | The destination changed |
| `QUEST_PARTY_CHANGED` | Party | Tracker, Journal, Details | A group member's quests changed |
| `QUEST_DEBUG_CHANGED` | Debug | Journal, Settings | Debug mode or its simulated quests changed |

## Can I take this quest? (eligibility)

`Catalog:IsEligible(id, opts)` and `Catalog:IsAvailableNow(id)` decide whether a giver's "!" shows; `Rules:Check(id, level)` gives the reason when it doesn't (the Dungeon Journal's "Why: ..."). `Rules:Barred(id)` gives only the reasons time can't change (race, profession, too much reputation, a spell, past it), and `Rules:RepMissing(id)` the reputation still to earn: the Dungeon Journal hides the first and greys the second.

A faction recorded doing a quest (`Rules:RecordedForFaction`) also proves the quests it can't be done without: all of its `g` prerequisites, or its only `s` one. Not a choice among several: a Horde player's Three Kings of Flame doesn't make the Alliance's Bodley's Unfortunate Fate theirs (before 2026-12-04 it did, for 14 Alliance quests, The Sunken Temple and Argent Dawn Commission among them).

```mermaid
flowchart TD
    A["Quest id"] --> B{"Blacklisted?"}
    B -->|yes| NO["hidden"]
    B -->|no| C{"Faction<br/>(row's side, after Wowhead and ManualSide)"}
    C -->|"other faction"| NO
    C --> D{"Rules:Check"}
    D --> D1["level: minimum, and gray quests<br/>only with 'Show low level'"]
    D --> D2["race mask: a recording or Wowhead<br/>can lift a whole-faction mask"]
    D --> D3["class, profession, reputation, spell"]
    D --> D4["prerequisites done, exclusions not done,<br/>not already in the log or done"]
    D1 --> E{"Kind filters: event, PvP,<br/>reputation turn-ins (off by default)"}
    D2 --> E
    D3 --> E
    D4 --> E
    E --> YES["giver pin shows"]
```

## Who wins when the data disagrees

The same quest can be described by several sources. Nearly all of it is settled offline, when the quest database is built ([page 10](10-Data-and-Tools.md#the-quest-database-build)); the game reads the result as it is. Later steps win:

```mermaid
flowchart TB
    subgraph Build["Built offline: Tools/quest_db/build.py"]
        A["1. Seed<br/>QuestDB1-6 (Carbonite, gaps from QuestieDB),<br/>rules, chains, routes, Dungeon Questie"]
        B["2. Hand fixes (fixes/*.toml): rows in this order:<br/>whole rows, side, missing givers and turn-ins,<br/>NPC moves, replaced givers and turn-ins,<br/>objective areas; and the tables beside them<br/>(rules, routes, notes, chains, dungeons)"]
        C["3. Everyone's recordings<br/>ADD spots, fill gaps;<br/>never touch an objective a hand fix describes"]
        D["4. Wowhead's side<br/>opens a race mask that shuts out a whole faction"]
        E["5. The Dungeon Journal's lists<br/>FDJ, done or picked up inside, Dungeon Questie,<br/>then journal_add / journal_drop"]
    end
    subgraph Game["In game"]
        F["6. Your own recordings<br/>folded in by the same rules: new spots,<br/>givers, dungeons and rooms; drop rates where none"]
        G["7. Learned<br/>positions your client saw, fill gaps only"]
        H["At pickup time: Rules<br/>prerequisites, level, race mask;<br/>a faction recorded doing it is let through"]
    end
    A --> B --> C --> D --> E --> F --> G --> H
```

`python Tools/quest_db/build.py --why <questID>` prints each step for one quest: the seed row, each hand fix with its reason, what the recordings changed, its faction, its chain, and the Dungeon Journal entries that list it.

| Hand fix (`Tools/quest_db/fixes`, field) | Kind | Example |
| --- | --- | --- |
| `row` | add a quest | A New Need for Shadow Protection |
| `start_if_missing` / `turnin_if_missing` | fill a gap | Krol'dok Moulding starts inside the dungeon |
| `start` / `turnin` | replace | Neeru Fireblade is in Orgrimmar, not Feralas |
| `more_givers` | extra givers | Lord Tirion also gives Demon Dogs |
| `position` (npc) | move an NPC | Felflick in Hyjal |
| `side` | faction | Not My Circus is for both |
| `rule` | pickup rule | the Abigail Sawyer chain |
| `[[chain]]`, `map_steps` | chain display | Grain of Memory → Notarized Claim |
| `objectives`, `objective_steps` | objective areas | Cuergo's Gold at one point; slime samples; Fetish of Hakkar and Atal'ai Haze kept off the Sunken Temple map; Corrupted Sabers' moonwell, with a tracker goto button (`gotoButton`) |
| `no_shading` | pins without shaded areas (exact spots) | Dousing the Flames of Protection's braziers |
| `cave` | the parts done inside a cave, replacing `gen_cave_insides.py`'s ([page 12](12-Cave-Maps.md#which-quests-happen-inside)) | (none yet) |
| `objective_notes` | tracker notes (`hold`, `zone`, `bagItem`), and a goto button that adds nothing to the map (`gotoPlace`, shown by what's in the bags) | "crystals all over Un'Goro"; The Videre Elixir's Evoroot, once the Bait is bought |
| `quest_items` | item buttons | the four Seeping Corruption vials |
| `route`, `patrol` (npc) | paths | escorts |
| `wanders` (npc) | an NPC with no fixed spot: no pin at the data's spot, its "!" on its line, routing to the nearest point of the line (`Catalog:WanderPaths`) | Rexxar |
| `dungeons`, `objective_rooms`, ... (dungeon) | dungeon links | which room an objective is in |
| `journal_add` / `journal_drop` | the Dungeon Journal's quest lists | (none yet) |
| `keep` | un-hide a quest | |

Every field, and what each old table's header said, is in `Tools/quest_db/fixes/README.md`. Each fix carries its reason in `why`.

Rules from your own decisions, kept in memory and in the code: **zone-wide quests are notes only** (no shading, no pin, not auto-routed); **spawn-area steps get no dotted lines**; **a quest a player recorded for a faction is never closed to that faction**.

## On the map: pins and areas

```mermaid
flowchart LR
    CAT["Catalog"] --> PINS["Pins:Collect<br/>givers you can take (!),<br/>objectives, turn-ins (?)"]
    ST["State"] --> PINS
    FOC["DungeonFocus<br/>(Dungeon mode filter)"] --> PINS
    PINS -->|"every 2 s"| ENG["MinimapEngine<br/>RefreshQuestIcons / UpdateQuestIcons"]
    CAT --> OVL["Overlay:Rebuild<br/>clusters of spots into shapes,<br/>escort routes, patrols"]
    ST --> OVL
    OVL -->|"Overlay:Draw every tick"| ENG
    LIST["Journal hover"] -->|"Pins:SetFocus"| PINS
    PINS --> OVL
```

- **Colours**: each tracked quest gets a colour slot, shared by its pins, areas and tracker row.
- **Repeatable** quests show a blue "?" (2026-11-30).
- **Inside a cave** (2026-12-03): a giver, turn-in, objective spot or item drop inside a cave (`QuestData.CaveParts`) sits at the cave's doorway, unshaded, saying "Inside <cave>", until the cave's map is open or you're in it. Then it shows where it really is ([page 12](12-Cave-Maps.md#the-fold-in-play)).
- **Hiding pins**: right-click a pin to hide that quest's pins (`Pins:SetHidden`); "unhide all" in the menu.
- **Filters**: Quest Givers, Quest Objectives and Quest Turn-ins in the filter menu (`profile.MapFilters`).

## The windows

| Window | What's in it | Notes |
| --- | --- | --- |
| **Quest Tracker** (`HIGH` strata) | Tracked quests grouped by zone, objectives with counts and drop rates, timers, item buttons, a goto button on a step with a place to go (hand fix `gotoButton`, or a note's `gotoPlace`), notes that fold; in Dungeon mode the dungeon's rows first ([page 8](08-Dungeon-Journal.md)) | Title bar, right to left: close, roll up (−/+), the skull (Dungeon mode on or off; right-click: Dungeon Journal), Journal, Auto, and Fast in Dungeon mode. Rolled-up state saved |
| **Quest Journal** (`FULLSCREEN_DIALOG`) | Tabs: **Quest Journal** and **Dungeon Journal**. Quest Journal views: My quests (by zone, search box), Party (each member's quests), Debug (regions and zones to simulate) | Docks beside the big map (Quests button) |
| **Quest text panel** | Title, level, zone, chain part, ID, progress, objectives, description, rewards, who in your group has it | Parchment or dark mode, text size; for quests not in your log it previews from the catalogue |

**Clicks in the Quest Journal and the Dungeon Journal:**

| Click | On a quest in your log | On a quest not in your log |
| --- | --- | --- |
| Left | Quest text | Quest text (preview) |
| Shift-left | Route the arrow to it | Route to its giver |
| Ctrl-left | Track / untrack | "Pick it up first" |
| Right | Menu: text, route, track, link, Wowhead link, share, abandon | Menu: text, route to giver, link, Wowhead link |
| Shift-right | Quest link in chat (with level and chain part) | Same |

**The tracker's clicks are different**, built for steering while you play: click routes the arrow (click again to stop), Shift-click stops tracking, right-click opens the menu (fold, share, abandon, ...), Shift-right-click links the quest. Shift-click a zone heading stops tracking the whole zone. In Dungeon mode, a pickup row routes to its giver on click, and Ctrl-click opens its quest text.

Menus open on right-click only, never left-click.

## Group features

`Party` sends your quest ids and objective progress to group members who run Azeroth Atlas (addon messages, prefix `AzerothAtlas1`, kinds `Q` and `O`, on party, raid or instance channels only; [page 11](11-Addon-Messages.md)). It powers the Party view, "you too" markers, tooltips showing members' progress and the quest text panel's "who has it". Members without the addon show only the quests the game says you share.

`Notify` can tell your group about objective progress ("Kobold Vermin slain: 5/10", off by default, every N kills, spaced 1.5 s apart) and plays a sound when a quest completes (8 sounds, random, or none).

## Quest items

`Items` puts a button beside the tracker for each usable quest item, and keeps one hidden secure button (`AzerothAtlasQuestItemNearest`) aimed at the item of the nearest tracked quest, which the key binding clicks. Secure buttons can't change in combat, so changes wait for combat to end. Where one quest has several items that each belong to a spot (the Seeping Corruption vials), it picks the item for the pool you're nearest.

## Recording, debug and export

- **Recording** is the Azeroth Atlas Collector addon's (`Companion/AzerothAtlas_Collector`), installed with this one, as QuestieTrace is with Questie. It records, while you play: where givers and turn-ins stand, where objective progress happens (grid cells), what drops what and how often, and your faction, into its own file, `SavedVariables\AzerothAtlas_Collector.lua`. `Collector` here lends it the map you're on (caves included), hears each new recording, and folds it into the catalogue at once (`QUEST_CATALOG_READY`): a spot, giver, dungeon or dungeon room the database doesn't have yet is added beside its own, never over a hand fix. Only drop rates wait: yours show ("~25%") where the database has no rate, and `import_collected.py` bakes them in. Without the Collector enabled nothing new is recorded, and `/aatlas collect` and Settings > Debug say so. What this addon recorded itself before 2026-12-02 (in `global.QuestCollect`) is still read. The offline side is on [page 10](10-Data-and-Tools.md#the-recording-loop).
- **Debug mode** (Settings > Debug) picks a region and zone and simulates having its quests, so pins, areas and the tracker can be checked without playing them. Simulated quests are flagged (`q.simulated`).
- **Export** writes recordings into the `AzerothAtlas_Export` companion addon's saved file (load-on-demand), so the export is a small file without your settings.

## Sharp edges

- **Map data arrives late.** For the first seconds after login the catalogue is still loading. Anything that asks the catalogue must cope with "not loaded yet" and redraw on `QUEST_CATALOG_READY`.
- **The quest data is built, not assembled.** After changing a hand fix, the seed or the recordings, run `python Tools/quest_db/build.py` and commit `Quest/Data` with it; deploy and release refuse a stale one. The build runs the catalogue's and collector's own code, so a change to how they apply fixes or recordings needs a rebuild too.
- **`State` is the only reader of the quest log.** Keep it that way; everything else should ask `State` or `Api`, so simulated quests (debug mode) and Dungeon-mode filtering keep working.
- **Names.** `List` is the Quest Journal. `QuestCollector` puts recordings on the map; the Collector addon makes them.
- **The Collector's dungeon ids are the game's** (`instRaw`). `Combined` turns them into the catalogue's keys with `Catalog:InstanceKey`, and `Tools/import_collected.py` does the same with its own copy of `INSTANCE_ALIAS`: change both together.
