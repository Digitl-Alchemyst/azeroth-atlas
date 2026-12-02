# Suggested changes from collected quest data

2026-12-01. This lists what the recordings in the game folder suggest.

## Applied (2026-12-02, with your notes)

| # | Done | Note |
| --- | --- | --- |
| A | yes | `QuestCollector.lua` (`setByHand`). Replaces file 2's `CollectedIgnore`. |
| B | no | Not applied as a rule: it would drop good spots where an item is *used* at a place. Its four quests are covered one by one: Morrowgrain (4), Chasing A-Me 01 and the Ichor (5), the slime samples (already hand-placed, as you noted). |
| C | no change | You confirmed the Fetish of Hakkar drops outside too, so the outdoor spots are real and stay. |
| 1 | yes | Neeru Fireblade, Orgrimmar. |
| 2 | yes | The classic battleground quests already had every Warbringer / Brigadier General spawn; the 11 Forever ones in Carbonite's data now do too (`gen_quest_data.py`, `EVERYWHERE_GIVERS`). |
| 3 | yes, your way | Zone-wide notes, no shading, like the Tanaris quests. |
| 4 | yes | All six Morrowgrain quests: note, soil count, casing and pouch buttons. |
| 5 | yes | Chasing A-Me 01: note, no shading. Ichor: Azshara point kept plus a note (QuestieDB lists 53 undead that drop it). It's a Secret to Everybody: the pack to open, no shading. |
| 6 | no | All ten Corrupted Songflower quests are on Questie's blacklist and are taken and handed in on the spot at the flower, so which flower the data names makes no difference. |
| 7 | b | 20+ corpses and 1.5x off: the recorded rate, marked "~". |
| 8 | yes | 179 quests imported (`Tools/collected/src-d8d79f9b6b071e4f.json`). |

## The data

- **Source:** `G:\World of Warcraft\_forever_\WTF\Account\KUNIMITZU\SavedVariables\AzerothAtlas.lua` (the live recordings) and `AzerothAtlas_Export.lua`. Both hold the same store (id `d8d79f9b6b071e4f`).
- **Size:** 174 quests and 77 quest items. The last import (2026-11-25) had 9 quests and 11 items from this account, so 165 quests are new.
- **How it was read:** `Tools/import_collected.py` was run in a scratch folder, so the repo is untouched. Its full report is at `C:\Users\DIGITA~1\AppData\Local\Temp\claude\f3d51f31625a219c\049d54be-0668-4c00-a4b2-3c1ce1a420f1\scratchpad\collect\CollectedReport.md`.

How well the recordings agree with the shipped data:

| What | Agree |
| --- | --- |
| Givers and turn-ins recorded where the data has them | 324 of 333 |
| Objectives recorded inside the data's areas | 67 of 110 |
| Dungeon objectives in a dungeon the data already names | 30 of 30 |
| Drop rates (8+ corpses) within 1.5x of Wowhead's | 6 of 16 |

The data mostly holds up. The suggestions below cover the 9 givers and turn-ins, the objectives that disagree, and the drop rates.

## Summary

| # | Change | Kind | Confidence |
| --- | --- | --- | --- |
| A | Recordings must not re-shade hand-placed and zone-wide objectives | code, collector | must-do before importing |
| B | Item objectives with no recorded source (bought, made or handed over) aren't placed | code, collector | high |
| C | Sunken Temple kills recorded as outdoor Swamp of Sorrows spots | code, collector | high (cause to confirm) |
| 1 | Neeru Fireblade is in Orgrimmar (A Strange Request, Return to Witch Doctor Uzer'i) | data | high |
| 2 | Horde Warbringer: every spawn, and a turn-in (Conflict at Darkspear Islands) | data | high |
| 3 | Crystals of Power: red and yellow crystals everywhere they grow, not one spot | data | high |
| 4 | Morrowgrain Research: grown from the Evergreen Pouch, not found in Un'Goro | data | medium |
| 5 | Chasing A-Me 01 / The Ichor of Undeath: bought items, notes instead of spots | data | medium |
| 6 | Corrupted Songflower: the flower that took it isn't the one the data names | data | needs a check in game |
| 7 | Drop rates: Forever's are often far higher than Wowhead's | decision | your call |
| 8 | Import the rest of the recordings (new spots, unplaced Forever objectives) | import | high, after A to C |

## A. Hand-placed and zone-wide objectives get shaded again (must-do)

**The problem.** When the recordings are applied (`Quest/QuestCollector.lua`, `applyObjectives`), recorded spots are added to an objective unless it's placed by text (`ManualObjectivesByText`). Objectives emptied or replaced in `ManualObjectives` get no such protection.

**Who it hits.** The two Tanaris quests you asked to keep off the map:
- Gahz'ridian (3161): 24 recorded spots.
- Tanaris Field Sampling (654): 20 spots across its three samples.

Importing this data as it stands would shade both all over Tanaris again.

**Suggested fix.** Recordings don't add spots to:
- an objective `ManualObjectives` sets, emptied or not, since hand data wins;
- an objective whose `ObjectiveNotes` entry has `zone = true`.

This also covers Cuergo's Gold, though its recorded spot already sits on the hand-placed one.

## B. Item objectives with no source: bought, made or handed over

Four item objectives were recorded inside cities, and none has a recorded source (no mob or object looted):

| Quest | Item | Recorded at |
| --- | --- | --- |
| Chasing A-Me 01 (4244) | Mithril Casing | Gadgetzan 52.0, 27.5 (the Auction House); Thunder Bluff 45.0, 59.5 |
| The Ichor of Undeath (8256) | Ichor of Undeath | Orgrimmar 53.5, 65.5 |
| Morrowgrain Research (3786) | Morrowgrain | Thunder Bluff (three spots); Tanaris 59.5, 27.5 | ** Note from me to claude ** this quest is dont by using an item that consumes 2 ungoro soil and a seed packet and gives you a casing to open inside are random herbs and some times the morrowgrain
| A Sample of Slime / ... and a Batch of Ooze (4293 / 4294) | the tested samples | Undercity, at the Testing Equipment (hand-placed, already ignored) | note from me to claude we already fixed this the quest collect slime from 2 zones 1 for each quest bring the slimes back to UC to process, our settings superceed on things like this

These items were bought, crafted or handed over, so the spot where they arrived says nothing about where to get them. Shipped as is, they'd shade the Gadgetzan Auction House, Thunder Bluff and Orgrimmar.

**Suggested fix.** An item objective whose recordings name no mob or object it came from adds no spots. Recorded drop counts and dungeon rooms are unaffected.

## C. Sunken Temple kills recorded outdoors

**The problem.** The Temple of Atal'Hakkar (1445), Fetish of Hakkar: 20 kills, all of Atal'ai inside the temple.
- 8 were recorded correctly as inside the dungeon.
- 12 were recorded as outdoor spots in east Swamp of Sorrows (76.5 to 80.5, 37.5 to 49.0), where none of those mobs live.
- Shipped, these would shade 11 bogus areas in Swamp of Sorrows.

**The cause.** The collector skips outdoor spots when `IsInInstance()` says you're in an instance, so that call must have said "no" for those 12 kills. The engine has run into this before: the game can name a map before it reports the instance.

**Suggested fix.**
- Treat you as inside whenever `GetInstanceInfo()` gives an instance type other than "none", or the catalog recognises the instance.
- Drop the 12 bogus spots from this import.
- **Cofirmed by user** these items are collected both inside and outside

## 1. Neeru Fireblade is in Orgrimmar

- **Quests:** A Strange Request (3121) is turned in to Neeru Fireblade, and Return to Witch Doctor Uzer'i (3122) starts from her.
- **What the data says:** Carbonite has her under another id (36208) in Feralas at 77.08, 37.45, which is Azj'Tordin's spot at Lariss Pavilion.
- **What else says Orgrimmar:**
  - You were recorded handing in and picking up at Orgrimmar 49.4, 50.4.
  - QuestieDB has her (npc 3216) at Orgrimmar 49.47, 50.59, in the Cleft of Shadow.
- **Suggested fix:**
  - `ManualEndOverride[3121] = "3216|1454|32|49.47|50.59"`
  - `ManualStartOverride[3122] = "3216|1454|32|49.47|50.59"`

## 2. Horde Warbringer: Conflict at Darkspear Islands (98891, Forever)

- **What the data says:** it has the giver only at the Crossroads (Barrens 46.7, 8.7) and no turn-in at all.
- **What you did:** you picked it up and handed it in at Orgrimmar 80.6, 30.4.
- **QuestieDB:** the Horde Warbringer (15350) has 8 spawns:
  - Barrens 46.71, 8.68 and 64.77, 35.10
  - Orgrimmar 80.68, 30.51
  - Thunder Bluff 57.8, 76.4
  - Undercity 58.27, 97.9
  - Arathi Highlands 73.5, 29.13
  - map 1416 63.09, 59.87
  - map 1425 50.33, 89.57
- **Suggested fix:**
  - `ManualStartAlts[98891]` with every spawn.
  - `ManualEnd[98891]` at Orgrimmar, plus the same spawns as turn-in alternatives, so the nearest one is used.
  - **User Confrimed** this and other battle ground quest can be picked up from multiple locations

## 3. Crystals of Power (4284): crystals grow all over Un'Goro

- **What the data says:**
  - the Red Power Crystal at one point (50.3, 63.17);
  - the Yellow Power Crystal at one point (50.0, 50.15);
  - the Green Power Crystal over many areas.
- **What you found:** Red at 56.0, 60.5 and 60.0, 59.0; Yellow at 39.5, 26.5. Neither is near the data's single point.
- **QuestieDB:** each colour has two crystal objects (e.g. red 164660 and 164780), each with 148 spawns in Un'Goro.
- **Suggested fix:**
  - Rebuild the red and yellow objectives (and blue, if the row lacks it) from QuestieDB's spawns, shaded like the green one.
  - Keep the recorded spots as a check.
  -- User request make this quest like the 2 un goro all crystals are picked up from various locations across the maps no need ot shade all over 

## 4. Morrowgrain Research (3786): grown, not found

- **What the data says:** it shades a dozen areas in north Un'Goro.
- **What you did:** your Morrowgrain appeared in Thunder Bluff and Tanaris, with no source. It comes from using the Evergreen Pouch, which works anywhere.
- **Suggested fix:**
  - Empty the objective in `ManualObjectives`.
  - Add an `ObjectiveNotes` entry ("grown with the Evergreen Pouch, anywhere"), with a tip on what the pouch needs.
- **To confirm in game:** what the pouch needs (Un'Goro Soil, Tharlendris Seeds).
user confirmed this is created using the pouching consuming 2 soil and 1 seed giving a casing you open and it some times contains the morrow grain 

## 5. Bought items: Chasing A-Me 01 (4244) and The Ichor of Undeath (8256)

**Mithril Casing (4244):**
- An engineering part. You got it at the Gadgetzan Auction House.
- The data shades two spots in Orgrimmar (79.0, 22.5 and around 48.5, 70), which look like the same kind of "bought here" spot.
- Suggested: a note, "made by engineers, or the Auction House", and no shading.

**Ichor of Undeath (8256):**
- The data places it at one point in Azshara (37.43, 49.55). You got it in Orgrimmar.
- Suggested: a note, "Auction House, or drops from undead". Worth checking on Wowhead what drops it on Forever before deciding whether to keep the Azshara point.

## 6. Corrupted Songflower (4118): needs a check in game

- **What happened:** you handed in Corrupted Songflower 4118 at the flower at Felwood 34.4, 52.3.
- **What the sources say:**
  - Our data (Carbonite) puts 4118 at the flower at 50.58, 13.92, and gives the 34.4, 52.3 flower to a different id (4401).
  - QuestieDB ties 4118 to yet another flower (56.01, 10.67).
- **What it likely means:** these quests are identical and the sources disagree on which flower gives which id. Either any flower gives any of them on Forever, or both sources have them shuffled.
- **Suggested fix:** list every Corrupted Songflower spot as an alternative for each Corrupted Songflower quest, so whichever one you get, the nearest flower is marked.
- **To confirm first:** the same may apply to the Windblossom, Whipper Root and Night Dragon quests. Next time you're in Felwood, check whether two different flowers offer the same quest name with different results, or tell me which flower gave which.

## 7. Drop rates: Forever's often run well above Wowhead's

From 8 or more corpses each:

| Item | Recorded | Wowhead | Corpses |
| --- | --- | --- | --- |
| Theradric Crystal Carving | 78% | 6% | 32 |
| Webbed Pterrordax Scale | 73% | 24% | 11 |
| Fetish of Hakkar | 47% | 10% | 43 |
| Uncracked Scarab Shell | 45% | 10% | 11 |
| White Ravasaur Claw | 36% | 13% | 22 |
| Troll Temper | 33% | 12% | 49 |
| Atal'ai Haze | 31% | 20% | 16 |
| Dinosaur Bone | 31% | 19% | 26 |
| Laden Dew Gland | 6% | 12% | 17 |
| Blood Red Bandana | 80% | none (Forever quest) | 10 |

- **What the tracker does now:** it shows Wowhead's rate whenever there is one. A recorded rate ("~80%") is used only when Wowhead has none, as for the Blood Red Bandana.
- **The pattern:** 9 of these 10 are far above Wowhead's. Forever may drop quest items more often, or quest items may drop more often in a group (some of these were dungeon runs).
- **Options:**
  - **a. Keep Wowhead's** (now). Steady, but understates Forever's rates.
  - **b. Use the recorded rate once it has 20+ corpses** and differs by 1.5x or more, marked "~". Affects Theradric Crystal Carving, Fetish of Hakkar, White Ravasaur Claw, Troll Temper and Dinosaur Bone now.
  - **c. Show both** when they differ, e.g. "(24%, seen 73%)".
- **Recommended:** b. The counts are real Forever kills, and 20 corpses is enough to tell 6% from 78%.

## 8. Import the rest

After A to C, importing ships the remaining recordings to every player through `Quest/Data/QuestDBCollected.lua`:

- **New objective spots:** mobs killed a little outside the data's areas, in Tanaris, Un'Goro, Felwood and Stranglethorn: Wastewander, Dunemaul, Pterrordax, Southsea pirates, Bloodpetal, ravasaurs and others. That's 32 objectives, minus the ones A and B block.
- **Objectives the data can't place:** mostly Forever quests, placed from where they were done:
  - Gritty Business (97534): 7 Desert Debris spots around Gadgetzan.
  - Strange Pylons (92914), A Brief History Lesson (93016), Forlorn Gardens (93341) in Shen'dralas.
  - Right Place, Wrong Time (95285), Fragments of the Pylons (96010), Step Two: More Rock (96026), More Valuable Than Gold (96337).
- **Dungeon rooms:** where dungeon objectives were done, shaded on the dungeon maps unless a hand-made entry already places them.
  - Sunken Temple, Maraudon and Zul'Farrak are covered.
  - Alcaz Prison's rooms (A Little Payback, Blood Red Bandanas) are recorded, but the dungeon has no room data yet, so they can't be shaded.
- **Givers and turn-ins:** one turn-in the data has no position for (98891, covered by item 2).

## Already fixed, or no change needed

| Report item | Why no change |
| --- | --- |
| Cuergo's Gold (2882) turn-in at 53.1, 95.9 | Fixed today (`ManualEndOverride`); the report doesn't read the hand overrides. |
| Oasis (97540) turn-in at 41.2, 54.3 | Fixed today, same. |
| Warcaller Gorlach (5093) seen 150 yards from the data | He walks a long patrol through Orgrimmar (already in the patrol data); you met him on it. |
| Centaur Pariah (7067) seen 259 yards away | Walks a patrol in south Desolace (already in the data); you met her at its west end. |
| Slime samples (4293 / 4294), Khan Hratha (96222) | Hand-placed objectives; recordings already can't override them. |
| The Battle for Arathi Basin (8169) rooms | Battleground; not in the room data, so unused. |
| Boss links (Morphaz, Jammal'an, ZF / Maraudon bosses) | Already linked, or linked by the recordings alone (Morphaz). |

## How it would be applied

1. Code: A, B and C in `Quest/QuestCollector.lua`, with tests.
2. Data: items 1 to 6 in `Quest/Data/QuestDBManual.lua`, with tests.
3. Drop rates: whichever option you pick for item 7.
4. Run `python Tools/tests/run.py`, then `python Tools/import_collected.py`. This archives the recordings and regenerates `QuestDBCollected.lua` and `Docs/CollectedReport.md`.
5. Deploy and add the changelog entries under Unreleased.

This file sits in the addon's root, so delete it or leave it out of the release zip before packaging.
