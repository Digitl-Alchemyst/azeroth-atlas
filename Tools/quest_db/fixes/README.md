# Hand fixes to the quest database

One TOML file per zone (`zones/`) or dungeon (`dungeons/`), plus `npcs.toml`,
`chains.toml` and `not-in-game.toml` (quests WoW Forever doesn't have yet). Each fix is `[quest.<id>.<field>]` (or `npc`, `dungeon`) with a
`value` and, in `why`, the reason. `python Tools/quest_db/build.py` checks them and
builds `Quest/Data`; `--why <questID>` shows where each part of a quest comes from.

## Fields

| Field | For | Fills | Holds |
| --- | --- | --- | --- |
| `start` | quest | `ManualStartOverride` | the giver, REPLACING the data's: "npcId\|mapId\|32\|x\|y" (zone percent) |
| `turnin` | quest | `ManualEndOverride` | the turn-in, replacing the data's (same shape) |
| `start_if_missing` | quest | `ManualStart` | the giver, only when the data has no position for it |
| `turnin_if_missing` | quest | `ManualEnd` | the turn-in, only when the data has none |
| `more_givers` | quest | `ManualStartAlts` | more places it's picked up: endpoints joined by ";" |
| `side` | quest | `ManualSide` | faction: 0 both, 1 Alliance, 2 Horde (wins over Wowhead's and the data's) |
| `row` | quest | `ManualRows` | a whole row, for a quest no source has: { Quest = header, Start, End } |
| `rule` | quest | `ManualRules` | the pickup rule, replacing QuestieDB's (Quest/QuestRules.lua's packed string) |
| `classes` | quest | `ManualRequiredClasses` | class bit mask for a class quest no source marks |
| `keep` | quest | `BlacklistKeep` | true: offered although Questie's blacklist drops it |
| `not_in_game` | quest | `NotInGame` | true: in the data but not on WoW Forever yet: put on the blacklist, so nothing shows it (`not-in-game.toml`; delete the fix when it comes out) |
| `objectives` | quest | `ManualObjectives` | objective index -> its locations, REPLACING the data's ("name\|mapId\|32\|x\|y" or "...\|35\|x\|y\|w\|h") |
| `objective_steps` | quest | `ManualObjectivesByText` | spots matched by the objective's text while the quest is in the log, with conditions (see README) |
| `objective_notes` | quest | `ObjectiveNotes` | tracker notes for objectives no data places (hold, zone, bagItem, map, gotoPlace) |
| `quest_items` | quest | `ManualQuestItems` | item buttons: { item, tip, near, open } |
| `provided_items` | quest | `ManualProvidedItems` | items the player brings: "itemId:vendor:name,..." |
| `route` | quest | `ManualRoutes` | an escort or walk route { kind, objective, points, ... }, or false to drop the generated one |
| `map_steps` | quest | `StepQuests` | true, or "letters": the map numbers its steps and joins them |
| `no_shading` | quest | `UnshadedQuests` | true: its objectives get their pins but no shaded areas (the spots are exact) |
| `cave` | quest | `CaveParts` | the parts done inside a cave, replacing `gen_cave_insides.py`'s: { s, e, ["n"] = a cave id or a list }, or false for none |
| `pickup_needs` | quest | `PickupNeeds` | an item the giver wants first: { item, name, bring, where, spots } |
| `turnin_note` | quest | `TurnInNotes` | a note on where it's handed in |
| `turn_in_only` | quest | `TurnInOnly` | true: never picked up and never in the log: you bring the items and the giver hands it in at once (the Scourgestone turn-ins); the Dungeon Journal lists it as one to collect for, not to pick up |
| `dungeons` | quest | `QuestDungeons` | the dungeons the objectives are done inside, by their `QuestData.Instances` key, "280" or "230,231" (not the map instance the `[dungeon.<id>]` fixes use: Blackrock Spire is 250 here, 229 there; the build refuses any other value) |
| `dungeon_boss` | quest | `DungeonQuestBosses` | the boss that drops its item, when the text doesn't name it |
| `journal_add` | quest | `JournalAdd` | Dungeon Journal entries that list it although no source does: activity ids (Quest/Data/DungeonList.lua), a raid's id (Quest/Data/RaidData.lua) or "chain:<page name>" |
| `journal_drop` | quest | `JournalDrop` | Dungeon Journal entries that must not list it (same ids) |
| `journal_start` | quest | `JournalStarts` | the quest its Dungeon Journal card shows until it's started: the first of its chain (the quests sharing one are one card) |
| `journal_chain` | quest | `JournalChains` | the quests before it in its Dungeon Journal chain, in order, replacing Forever Dungeon Journal's (UnlockChains): a list of quest ids |
| `chain_waits` | quest | `ChainWaits` | the dungeon it's done in, by its Dungeon Journal name (`"Upper Blackrock Spire"`), for a step of another dungeon's chain: while it's in the log that chain waits for it (no gathering, no Fast order stops), and that dungeon's tracker keeps it under Leads to with a note on where it's done (Egg Freezing and Egg Collection, for Dawn's Gambit in Scholomance) |
| `journal_pickup` | quest | `JournalPickups` | where it's picked up, in words, for the Dungeon Journal and the tracker's Pick up inside, replacing Forever Dungeon Journal's and the giver's name |
| `name_if_missing` | npc | `Names` | the NPC's name, when the data has none |
| `position` | npc | `ManualNpcPositions` | where it really stands, for every quest it gives or takes: "mapId\|x\|y" |
| `patrol` | npc | `ManualPatrols` | the path it walks: "mapId:x,y;x,y;..." |
| `wanders` | npc | `WanderingNpcs` | true: it has no fixed spot, it walks its patrol path (the blue line on the map): no turn-in pin at the data's spot, its giver pin sits on the line, and routing heads for the nearest point of the line (Rexxar) |
| `objective_areas` | dungeon | `DungeonObjectiveAreas` | areas shaded on the dungeon map for an objective |
| `objective_hints` | dungeon | `DungeonObjectiveHints` | objectives tied to the boss they're near |
| `objective_rooms` | dungeon | `DungeonObjectiveRooms` | objectives tied to a room of the dungeon map |
| `quest_marks` | dungeon | `DungeonQuestMarks` | numbered spots on the dungeon map for a quest |
| `more_entrances` | dungeon | `ExtraEntrances` | more ways in: "label\|ownerMapId\|x\|y" |
| `chain` | chain | `ManualChains` | a chain the generated links get wrong: { steps = { id or {ids}, ... } } |

## What the old file said about each table

Kept word for word from `Quest/Data/QuestDBManual.lua`, where each table had its own
header comment.

### The file's header

```text
-------------------------------------------------------------------------------------
Azeroth Atlas | Quest/Data/QuestDBManual.lua

HAND-MAINTAINED - unlike the other files in this folder, nothing
generates this one. It holds what the generated data can't know:
this server's newest content, where QuestieDB has the quests but not
where their objectives, givers or turn-ins are.

Read by QuestCatalog.lua (loaded after this file):
  QuestDungeons  quest id -> instance ids (comma-separated) the quest's
                 objectives are done inside. Routing and the quest
                 pins then point at the dungeon's entrance - without
                 this they fell back to the quest giver.
  ManualStart /  Start / End in the rows' packed shape
  ManualEnd      ("giverId|mapId|32|x|y", 0-100 zone percent). Only
                 fill a row that has no position of its own.
  ManualStartOverride  quest id -> Start, REPLACING the row's own (a
                 pickup the data places wrongly; checked in game).
  ManualEndOverride    the same for End (a turn-in placed wrongly).
  ManualRequiredClasses  quest id -> class bit mask (WARRIOR=1 PALADIN=2
                 HUNTER=4 ROGUE=8 PRIEST=16 SHAMAN=64 MAGE=128
                 WARLOCK=256 DRUID=1024), for class quests no source
                 marks as one. Added to QuestDBExtras' RequiredClasses:
                 the pickup is hidden from other classes, and a shared
                 copy in another class's log is flagged.
  ManualObjectives  quest id -> { [objective index] = { "name|mapId|32|x|y", ... } }.
                 REPLACES that objective's generated locations - for
                 rows the source data places wrongly (checked in game).
  ManualProvidedItems  quest id -> "itemId:vendor:name,..." - items the
                 player crafts, buys or brings, for quests the generated
                 ProvidedItems (QuestDBRules.lua) misses.
  ManualRows     quest id -> a whole row, for quests no source has.
  ManualRules    quest id -> pickup rule, replacing QuestDBRules' one.
  ManualSide     quest id -> 0 both / 1 Alliance / 2 Horde, replacing
                 a row's wrong faction.
  ObjectiveNotes  quest id -> notes on objectives no data places; with
                 `hold`, routing won't send you back to the giver
                 while that objective is unfinished; with `map` too, it
                 takes the game's marker for the quest on that map.
-------------------------------------------------------------------------------------
```

### `keep` (BlacklistKeep)

```text
Quests on Questie's blacklist that WoW Forever has: Dungeon Questie's
reviewed dungeon lists show them live.
```

### `not_in_game` (NotInGame)

```text
Quests the data has that WoW Forever doesn't have yet (2026-12-04: Duke
Hydraxis's Molten Core attunement chain; everything Ahn'Qiraj, 128
quests in four groups; 2026-12-05: Blackhand's Command, Blackwing Lair's
attunement). The build puts them on the
blacklist: no giver pin, no Dungeon Journal line, no Dungeon mode stop.
The rest of the quest's data stays. They all live in not-in-game.toml;
when one comes out, delete its entries there and rebuild.
```

### `objective_areas` (DungeonObjectiveAreas)

```text
[instanceID] = objectives found across an area of a dungeon our room
data doesn't cover (Zul'Farrak is open air: no rooms). Each is an
ellipse on the game map `map`: centre x, y and size w, h, all 0-1 of
that map, shaded in the quest's colour while the objective is
unfinished (Map/DungeonPins.lua). hover = true: it covers most of the
dungeon, so it shows only while the quest is hovered in the Quest
Journal. `match` is lower-case text of the objective.
```

### `objective_hints` (DungeonObjectiveHints)

```text
[instanceID] = objectives no database has a position for, tied to the
boss they're found near (Map/DungeonPins.lua: the boss pin turns gold
and its tooltip says so while the objective is unfinished). `match` is
lower-case text of the objective. Source: forg.gg's Drowned City guide,
approximate by its own account. The first tablet: next to the first
boss (checked in game).
```

### `objective_rooms` (DungeonObjectiveRooms)

```text
[instanceID] = objectives found in a room rather than on a boss: the
room (Map/Data/DungeonRoomData.lua's name for it) is shaded in the
quest's colour on the dungeon map while the objective is unfinished
(Map/DungeonRooms.lua GetQuestRoomPins). `match` is lower-case text
of the objective.
```

### `dungeon_boss` (DungeonQuestBosses)

```text
Quest id -> the boss that drops what the quest needs, for objectives
whose text names the item, not the boss (Map/DungeonPins.lua marks
that boss on the dungeon map). Var'Taka and Captain Dreadrise are
named in their own objectives.
```

### `quest_marks` (DungeonQuestMarks)

```text
Numbered spots for a quest in the log, on a dungeon level
(Map/DungeonPins.lua questMarks). Secret of the Circle: the six Atal'ai
statues round the ring, in the order they're lit, as the game's own map
of Sunken Temple (220) numbers them: 1 south, 2 north, 3 south-west, 4
south-east, 5 north-west, 6 north-east. Spots: Forever Dungeon Journal's
statue markers (DUNGEON_MAPS["Sunken Temple"].markers).
```

### `more_entrances` (ExtraEntrances)

```text
Instance key -> more ways in than QuestData.Instances' one entrance:
{ "label|ownerMapId|x|y", ... }. Routing heads for the nearest, and
quest pins for objectives inside show at each
(Catalog:GetInstanceEntrances).
```

### `chain` (ManualChains)

```text
Quest chains, in order, for the quest list / tracker's "(part 2/4)".
Checked before the generated ones (Tools/one_off_imports/gen_quest_chains.py's
QuestDBChains.lua, from QuestieDB's links), so only for a chain those
get wrong. A step is a quest id, or a list of ids for quests at the
same point of the chain (alternatives, or ones that share a part number).
Tools/one_off_imports/gen_quest_chains.py builds the chains from QuestieDB's links,
checked against Wowhead's series boxes (Quest/Data/QuestDBChains.lua).
Add a chain here only where those are wrong; it wins.
```

### `position` (ManualNpcPositions)

```text
NPC id -> "mapId|x|y": where a giver / turn-in NPC really stands, moving
every quest row that names them (Start and End), for an NPC the source
(Carbonite's quest data) places wrongly on all their quests.
ManualStartOverride / ManualEndOverride still win for one quest.
```

### `objective_steps` (ManualObjectivesByText)

```text
Quest id -> { { match = lower-case start of the objective's text in the
log, after = { objective texts that must be finished first }, first =
true: the quest's other objectives stay off the map until this one is
done, only = true: replaces the database's line for that objective
instead of adding to it, gotoButton = true: while this step applies, the
tracker puts a button on the objective's line that sets the goto on the
step's first place (Corrupted Sabers' moonwell), location, ... }, ... }. Like ManualObjectives, but matched by text instead of
index - for quests whose objective order no source gives. Only used
while the quest is in the log (Catalog:GetObjectiveGeo).
```

### `objective_notes`: a goto button (`gotoPlace`)

```text
gotoPlace = "name|mapId|32|x|y": the tracker puts a goto button on the
objective's line that sets the goto there, without adding the place to
the map or the routing (a step does both). gotoWithItem / gotoWithoutItem
= item id: the button shows only while that item is / isn't in the bags.
The Videre Elixir (2026-12-04): the Evoroot Miblon Snarltooth guards,
once the Bait is in the bags ("so we dont go with out it") and until the
Evoroot is.
```

### `patrol` (ManualPatrols)

```text
Paths a wandering quest giver walks, in Quest/Data/QuestDBRules.lua's
Patrols shape: npc id -> "mapId:x,y;x,y;..." (several paths split by
"|"). Added to (and replacing) the generated ones; drawn as the quest
giver's patrol line (Settings > Quests, patrol paths). Only for NPCs
that really wander - an escort's walk is a route (ManualRoutes below).
```

### `provided_items` (ManualProvidedItems)

```text
The Magram / Gelkis centaur quests in Desolace. Quest id ->
"itemId:vendor:name,...", the same shape as QuestDBRules' generated
ProvidedItems, for quests QuestieDB lists no objectives for. The clans'
profession quests (items and counts: Wowhead Forever); Gizmo for Warug
(1371) is in the generated data.
```

### `quest_items` (ManualQuestItems)

```text
Quest id -> the items to use, in the order the quest uses them; the
tracker's item button shows the first one in the bags, so it moves on
by itself as the bags change (Quest/QuestItems.lua). An entry is an
item id, or { item = id, open = true when it's opened rather than
used (no "Use:" line), tip = a line for the button's tooltip,
near = "mapId|x|y" where it's used }. Entries with `near` go by distance
instead of order: of those in the bags, the one used closest to the
player wins (when the player can be placed on the same continent).
```

### `route` (ManualRoutes)

```text
Hand-traced routes, drawn as a quest objective while the quest is in
the log (Quest/QuestOverlay.lua), in QuestDBRoutes.lua's shape: quest
id -> { kind, objective index, "mapId:x,y;x,y;..." [, approx = true] }.
  "escort"  the way an escorted NPC walks; a patch marks where it ends
  "patrol"  a walk with no one end: a target that wanders (kill / loot
            it on the way), a caravan that loops
Several paths split by "|". These win over the generated ones.
ambush = "mapId:x,y;x,y": where mobs jump the escort, in order (shown as
numbered spots on the line). who = "Name": who walks it, for the line's
tooltip ("Jom-jom's path").
```

### `row` (ManualRows)

```text
Whole rows, in the generated rows' shape, for quests no source has a
row for. Added only when the quest has no row.
```

### `rule` (ManualRules)

```text
Quest id -> a pickup rule in QuestDBRules' Rules format ("s=a,b;n=c";
see the key list in Quest/QuestRules.lua), REPLACING the generated one.
`i=<item id>` is ours: offered only while the character owns that item, in
the bags or the bank (State Secrets and the Document Box).
Jom-jom's Escape (94556): no lock. It can be taken at Jom-jom, in the
Rotflesh Mushroom cave (73.3, 24.8), before Land of Giants.
```

### `side` (ManualSide)

```text
Quest id -> the faction that can take it (0 both, 1 Alliance, 2 Horde),
REPLACING the row's own side, for rows that have it wrong (checked in game).
```

### `more_givers` (ManualStartAlts)

```text
More places a quest is picked up, beside its row's Start: quest id ->
"giverId|mapId|32|x|y;..." (QuestDBExtras' StartAlts shape, added to it).
```

### `start` (ManualStartOverride)

```text
Quest id -> "giverId|mapId|32|x|y", REPLACING the row's Start (where
ManualStart only fills a missing one) - for pickups the data places
wrongly (checked in game).
```

### `dungeons` (QuestDungeons)

```text
-------------------------------------------------------------------------------------
The Drowned City (instance 2970), new to WoW Forever. Entrance:
underwater in Sunken Hollow, Stranglethorn Vale, about 21.5, 27.8
(QuestData.Instances). QuestieDB names every objective (the four
Tablets of I'lalai, Var'Taka, Captain Dreadrise, the fetish and idol
droppers) but has no spawn for any of them. Quest list and givers:
ForeverDungeonJournal (Data/Dungeons.lua, Data/QuestUpdates.lua).
-------------------------------------------------------------------------------------
```

### `map_steps` (StepQuests)

```text
Quests whose ONE objective is two places in turn (do something here,
then there), so the map joins that objective's areas with the dotted
line and numbers them "1a", "1b" (Quest/QuestOverlay.lua AddSteps).
Otherwise one objective in several places (mobs that spawn in a few
spots, a drop found in several) gets no line. Only add a quest here when
asked: bag-conditioned back-and-forth steps don't belong here.

"letters": a quest whose separate objectives are one job done in two
places in turn. Each is lettered "a", "b", ... in objective order and
joined by the dotted line, all shown from the start (even an objective
that routing holds back with `first`). An objective done inside a
dungeon is shaded at the dungeon's entrance. The arrow still takes them
in order.
```

### `no_shading` (UnshadedQuests)

```text
true: the quest's objectives keep their pins (and the arrow and tracker
distances), but the map shades no area round them. For objectives at
exact spots the player has checked in game, where a round patch only
blurs the spot. Only when asked. First use: Dousing the Flames of
Protection's braziers in Shadow Hold (user, 2026-12-03: "just use the
single point pin no shading these are spot on").
```

### `cave` (CaveParts)

```text
The parts of a quest done inside a cave: s (its giver), e (its turn-in),
"n" (objective n) = the cave's id in Map/Data/CaveMaps*.lua (a number for
Blizzard's, a key like "ShadowHold" for a built one), or a list of them.
false: none. Replaces what Tools/one_off_imports/gen_cave_insides.py found
for the quest (Tools/quest_db/seed/QuestDBCaves.lua). While the cave's map
isn't open, those parts sit at its doorway, and routing heads there until
you're inside (Docs/Architecture/12-Cave-Maps.md).

[quest.<id>.cave]
value = { s = "ShadowHold", "2" = [67, 68] }   # giver in Shadow Hold, objective 2 in Maraudon
why = "..."

[quest.<id>.cave]
value = false                                  # nothing folds
why = "..."
```

### `turnin_note` (TurnInNotes)

```text
Quest id -> { { match = lower-case objective text, note = short tag,
tip = longer line, hold = true: don't route back to the giver while
it's unfinished }, ... } for objectives no data places.
TurnInNotes: quests turned in INSIDE a dungeon, at an object or NPC the
game marks nothing for: quest id -> where, in words (journal, tracker).
A quest whose log lists no objectives shows "complete" the moment it's
taken; these aren't done until they're handed in in there.
```

