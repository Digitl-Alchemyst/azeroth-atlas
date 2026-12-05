# 12. Cave maps: building them, their doorways, and the quests inside

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-03. How the engine notices you're in a cave and draws its map is on [page 3](03-Map-Engine.md#where-am-i), its frame level on [page 4](04-Map-Layers.md), the cave pins on [page 9](09-Map-Content.md#services-and-travel), and the data files on [page 10](10-Data-and-Tools.md).

A cave map is a picture of a cave laid over the zone map where the cave is. It shows while you're inside, or after you open it from the cave's pin on the zone map. Quests done inside a cave sit at its doorway until then.

## Two kinds of cave map

| Kind | Data | Made by | How many |
| --- | --- | --- | --- |
| Blizzard's | `Map/Data/CaveMaps.lua`; the art is the game's own (`Interface/WorldMap/MicroDungeon`) | `gen_cave_maps.py`. Forever has the art but not where it goes; MoP Classic's tables place it | 40 maps of 33 caves (Spitescale Cavern isn't in Forever's world) |
| Built | `Map/Data/CaveMapsBuilt.lua`; the art is ours (`Gfx/Caves/<Key>/`) | `gen_wmo_cave_maps.py`, from the game's indoor minimap pictures | 3, all in Felwood: Shadow Hold, the Shrine of the Deceiver, Irontree Cavern |

Both are read the same way. A built cave also has a `mask`, its footprint in 4-yard cells. A built cave's rectangle can hold other places (Jaedenar's ruins are over Shadow Hold), so you count as inside only on its own cells.

## The tools

All in `Tools/one_off_imports/`, reading Forever's own client files from the wago.tools snapshot (`snapshots/wago/wowf-1.60.1.71091/casc/`). Nothing is downloaded unless `--download` is given.

| Tool | Does | Writes |
| --- | --- | --- |
| `wmo.py` | Reads map tiles (which models are placed where) and cave models (their parts, part boxes, floors, portals). Turns a model's coordinates into the world's and back | (a library) |
| `gen_wmo_cave_maps.py` | Builds a map for each cave in its `CAVES` list. `--near zone x y` lists the models placed by a spot; `--preview file.png` draws the quest points on the art | `Map/Data/CaveMapsBuilt.lua`, `Gfx/Caves/<Key>/<key>1_<n>.tga` |
| `gen_cave_insides.py` | For every cave map of both kinds: its doorways, and which quests happen inside | `Map/Data/CaveDoors.lua`, `Tools/quest_db/seed/QuestDBCaves.lua` |
| `Tools/quest_db/build.py` | Passes the cave quests on, with hand fixes (`cave`) applied | `QuestData.CaveParts` in `Quest/Data/QuestDBSteps.lua` |

```mermaid
flowchart LR
    W["wago snapshot:<br/>map tiles, models,<br/>minimap pictures"] --> B["gen_wmo_cave_maps.py"]
    B --> CB["CaveMapsBuilt.lua<br/>+ Gfx/Caves"]
    CM["CaveMaps.lua<br/>(Blizzard's)"] --> I["gen_cave_insides.py"]
    CB --> I
    W --> I
    AC["AzerothCore spawns<br/>(with heights)"] --> I
    QD["QuestieDB<br/>(who each quest part is)"] --> I
    I --> CD["CaveDoors.lua"]
    I --> S["seed/QuestDBCaves.lua"]
    S --> QB["quest_db/build.py<br/>(+ cave fixes)"]
    QB --> CP["QuestData.CaveParts"]
```

## How a cave map is built

The steps, in short. `gen_wmo_cave_maps.py`'s header has the detail and how each was checked.

1. **Where the cave is.** The map tile under the cave's mouth lists every model placed on it. The cave is the one using the cave's model file, nearest the mouth.
2. **Its parts.** The model's root file lists its parts ("groups"): which are indoors, and each one's box.
3. **The pictures.** Each indoor part has its own minimap pictures, the ones the minimap shows while you're inside, at 2 pixels a yard. Laid together they make the cave.
4. **Into the world.** The cave is turned by its placement's facing and moved to its position. Checked on Shadow Hold: AzerothCore's 117 spawns there stand on its floors.
5. **Levels.** Where two floors lie more than 10 yards over each other is reported, so a cave that winds back under itself could get one map per level. Both caves so far are one map.
6. **The art.** North-up, a dark edge around it, cut into 256-pixel tiles. Empty tiles aren't written.
7. **The footprint** (`mask`): where you count as inside, and where an item that drops in the cave is shaded.

## Doorways

A cave model's doorways are its portals between an indoor part and an outdoor one. That's where the game's indoors flag flips, which is also what the addon's mouth recorder watches. `gen_cave_insides.py` writes every cave's into `CaveDoors.lua`; openings within 30 yards of each other are one doorway. Shadow Hold's is 8 yards from where the user stood in it. The Shrine of the Deceiver's (39.12, 59.45) is between the user's two readings (39.1, 59.3 and 39.1, 59.6).

The engine (`MinimapEngine:CaveExitsFor`) takes a cave's doorways in this order. A later one within 1% of an earlier one is the same doorway.

1. Hand-placed: `Map/Data/CaveExits.lua`, checked in game.
2. Recorded: where you walked through the mouth (`/aatlas cave exit` records one by hand). Each is kept with the cave you were in.
3. The model's: `CaveDoors.lua`, listed under their own cave.

The first is where the cave's pin and its folded quests stand.

A hand-placed or recorded entrance belongs to one cave only (`CaveExitOwner`):
- one with a cave named on it (`cave = "ShadowHold"`) is that cave's;
- one without a name (shipped, or recorded before 2026-12-03) is the cave it's in. That's a built cave whose footprint holds it, then a Blizzard cave whose rectangle does, then a built cave's rectangle, then the nearest cave. On a tie the smaller rectangle wins.

Before this, an entrance counted for every cave near it. Shadow Hold's recorded entrance put the Shrine of the Deceiver's pin underneath Shadow Hold's.

**Cave pins.** A cave's pin opens its map. While the map is open, a Blizzard cave's pin steps aside. A built cave's pin, opened from that pin, stays over the doorway's own mark, and clicking it closes the cave like the X (user, 2026-12-03: "make clicking the cave icon when its open close the cave on the ones we build").

## Which quests happen inside

The quest data has no heights, so it can't tell a spot in a cave from the ground over it. AzerothCore's spawns have heights. A spawn is inside when it stands in one of the cave's indoor parts. One on the ground over the cave is above every part's ceiling.

A part of a quest is inside a cave when:
- more of its spawns are inside than stand outside over the cave's footprint, and
- one of the part's own places on our map is over the cave.

A part is the giver (`s`), the turn-in (`e`) or objective `n`. QuestieDB says which NPCs, objects and items each part is; an item's spawns are its droppers'. An objective QuestieDB names no NPC or object for (scouting through a mine) uses AzerothCore's trigger for the quest.

The second rule leaves out parts our map never puts over the cave. Only spots over a cave fold, so these would change nothing. A world drop like "Lore for a Price" has droppers in a dozen caves, and listing them all would only bury the real ones.

119 quests have parts inside a cave. `gen_cave_insides.py` prints them cave by cave, with the spawn counts behind each (`1 (14 in, 0 out)`).

**Correcting one:** hand fix `cave` in `Tools/quest_db/fixes/` (see its README). It replaces what the tool found, and `false` means nothing of the quest folds.

## The fold, in play

The user, 2026-12-03: "fold the routing into the cave entrance until the map opens either by entering or by clicking it open then show the quest otherwise the quest should just sit at a point on the entrance".

| Where | Open when | While closed | Code |
| --- | --- | --- | --- |
| Map pins | The cave's map is drawn (you're inside, or you opened it from its pin), or you're inside with cave maps switched off | An objective's spots in the cave become one pin at each doorway, "Inside <cave> (open its map to see where)". A giver or turn-in inside stands at the doorway. An item that drops inside gets a pin at the doorway | `Catalog.OnMap`, `QuestPins.lua` |
| Shaded areas | Same | No shading in the cave; spots outside it keep theirs | `QuestOverlay.lua` |
| Routing and the arrow | You're inside the cave | Heads for the doorway, "(in <cave>)" after the name. Inside, it heads for the real spot | `Catalog.InCave`, `QuestRouting.lua` |

`Catalog:FoldGeo` (objectives), `FoldPoint` (givers, turn-ins) and `FoldDropArea` (item drops) do the folding. A cave is all the maps that share its name (Maraudon's two sides, Blackrock Mountain's floors). The pins refresh the moment a cave's map opens or closes (`CaveDrawnKey`).

Dungeons aren't touched. Instance spawns aren't on the outdoor maps, and dungeon entrances, the Dungeon Journal and the run window don't read the fold.

## Adding a cave Blizzard drew no map for

1. **Stand in its doorway** and note the zone's map id and the spot (`/aatlas where`).
2. **Find its model**:
   `python Tools/one_off_imports/gen_wmo_cave_maps.py --download --near <zone> <x> <y>`
   The model a few yards from you, under `world/wmo/dungeon/md_`, is the cave.

   Without a reading from the doorway, the game's tables name it. `AreaTable.csv` gives the cave's area id (Irontree Cavern: 1768). `WMOAreaTable.csv` gives that area's model id (1552). Then list the cave models placed in the zone (`--near` at a few spots) and read each one's root file: the one whose `wmoId` matches is the cave. Its doorways (`wmo.doorways`) give the mouth. This is how Irontree Cavern was found.
3. **Add it to `CAVES`** in `gen_wmo_cave_maps.py`:
   - `key`: a Lua-safe id, e.g. `"ShrineOfTheDeceiver"`;
   - `name`;
   - `zone`;
   - `continent`: `"azeroth"` or `"kalimdor"`;
   - `model`;
   - `mouth`: your spot.

   Above it, add a comment with the date and what the user asked.
4. **Build it**:
   `python Tools/one_off_imports/gen_wmo_cave_maps.py --download --preview <some.png>`
   Check what it prints:
   - how far the model is from the mouth (a few yards);
   - how much of the floor is stacked (more than about 15% may want one map per level);
   - which quest points land on the cave.

   Look at the preview too.
5. **Doorways and quests**:
   `python Tools/one_off_imports/gen_cave_insides.py`
   Read the new cave's part of the report. If a doorway is wrong in game, add the right spot to `Map/Data/CaveExits.lua` with `cave = "<key>"`.
6. **The quest database**: `python Tools/quest_db/build.py`.
7. **Tests**: `python Tools/tests/run.py`. Add the cave to `Tools/tests/caves.lua` if it's special.
8. **Ship**: `npm run deploy`. New art files need the game restarted, not just `/reload`.

`gen_cave_insides.py` also needs re-running after `gen_cave_maps.py` changes Blizzard's caves, and after the quest database's objective rows change.

## Limits

- **Placements.** Only models placed flat and unscaled; the tool stops on any other.
- **Levels.** One map per cave. Stacked levels are reported, not split.
- **Spawns.** AzerothCore's spawns are its own (Wrath of the Lich King era), not Forever's. A Forever-only NPC inside a cave has no spawn to test, so its part doesn't fold unless a `cave` fix says so.
- **Blizzard caves' footprint.** They have none, only their rectangle, so a spot of a folded objective anywhere in the rectangle folds.
- **Stale doorways.** A doorway recorded in play may reach folded objectives only after a `/reload`, because each objective's fold is worked out once and kept. Givers, turn-ins and drops pick it up at once.
