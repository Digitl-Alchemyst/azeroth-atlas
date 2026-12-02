# Suggested changes from collected quest data, part 2: the Horde collector

2026-12-02. The companion file `QuestDataSuggestions.md` covers your own recordings. This one covers the standalone collector's recordings, made mostly on quests you haven't done.

## Applied (2026-12-02, later)

Everything below was applied the same day, at your request, except where noted:

| # | Done | Note |
| --- | --- | --- |
| D | yes, wider | Covers Carbonite's faction field as well as QuestieDB's race limit, and a recorded quest now proves its prerequisites too (Seeds for a New Season, The Bounty of Nature, Hope for Hatchlings). The Wowhead check you asked for couldn't be done from here: see `QuestFactionCheck.md`. |
| E | yes | River Ends and Rapid Escape shown; 1374, 1375, 1380, 1381 and 3504 hidden. Their giver and Wayfinder pinned to the Eastern Plaguelands spots the collector met them at: QuestieDB also gives both one shared Western Plaguelands spot, which the import picked. |
| 1 | turn-in only | `ManualEndOverride[5405]`, Garush. The pickup is left until someone sees Garush offer it. |
| 2 | yes | `ManualStartAlts` for 5542 to 5544. |
| 3 | yes | `ManualNpcPositions[263757]`. |
| 4, 5 | yes | Imported (`Tools/collected/src-8e9aba7c6b0b4761.json`). It's a Secret to Everybody and Chasing A-Me 01 were first kept out through a `CollectedIgnore` list; since file 1 was applied, its item A does it (both are hand-emptied now). File 1's item B was not applied: as worded, it would also drop good spots where a quest item is *used* at a place (Well of Corruption's Filled Flasket, Step Two: More Rock's Heavy Weightstone, Vyletongue's Cerulean Vial). |
| 6 | nothing to do | The 7 Forever items with no Wowhead rate show the recorded rate since the import; the rest waits on file 1's item 7. |

Your own account's data (file 1) was imported the same day.

## The data

- **Source:** `R:\addons\AzerothAtlas_Collector.lua` (the standalone collector's SavedVariables; store id `8e9aba7c6b0b4761`).
- **Size:** 208 quests and 87 quest items, all done by a Horde character. Only 30 of these quests are also in your recordings.
- **Where:** Mount Hyjal 65, Winterspring 24, Western Plaguelands 23, Tirisfal 16, Felwood 13, Un'Goro 11, Undercity 8, a few elsewhere, and 26 with no position (in a city, or handed in at once).
- **How it was read:** `Tools/import_collected.py` was run on a scratch copy of the addon with only this file, so the repo is untouched. It was compared against today's regenerated quest data (QuestieDB 1.1.9). The full report is at `C:\Users\DIGITA~1\AppData\Local\Temp\claude\f3d51f31625a219c\0096f834-cca2-437e-92c6-f9c87f1ef66a\scratchpad\bro\AzerothAtlas\Docs\CollectedReport.md`.

How well the recordings agree with the shipped data:

| What | Agree |
| --- | --- |
| Givers and turn-ins recorded where the data has them | 250 of 270 |
| Objectives recorded inside the data's areas | 64 of 121 |
| Dungeon objectives | none recorded |
| Drop rates (8+ corpses) within 1.5x of Wowhead's | 1 of 12 |

**Today's Hyjal fix checks out.** Grain of Memory was handed in at the Old Wardrobe, Hyjal 33.32, 41.01. Today's regenerated data has 33.3, 41.0. Every other Hyjal giver and turn-in matches as well, except Felflick (item 3) and one Veteran of the Third War sighting (see "No change needed"). Ketharas shows up as "moved" only because the report doesn't read the hand fixes, and hers is fixed already.

## Summary

| # | Change | Kind | Confidence |
| --- | --- | --- | --- |
| D | Quests a Horde player has done are never Alliance-only | code | **Decided** (you, today) |
| E | Questie's blacklist reads `Questie.IsForever` as false: 2 Forever quests hidden, 5 retired ones shown | code, generator | high |
| 1 | Argent Dawn Commission (Horde) is handed in to Argent Officer Garush in Tirisfal | data | high |
| 2 | Lord Tirion Fordring in Western Plaguelands also gives Demon Dogs, Blood Tinged Skies, Carrion Grubbage | data | high |
| 3 | Felflick stands at Hyjal 49.3, 77.1 | data | high |
| 4 | Hyjal objectives no source places: placed from the recordings | import | high |
| 5 | Extra spots for classic quests in Winterspring, the Plaguelands and Felwood | import | high, after file 1's A and B |
| 6 | Drop rates: same pattern as file 1 | decision | goes with file 1's item 7 |

## D. Horde-done quests are not Alliance-only (Decided)

**The problem.** QuestieDB 1.1.9 (installed today) added an Alliance-only race limit to 64 quests. Sixteen of those are in Mount Hyjal. The collector, playing Horde, completed five of them:

| Quest | Giver |
| --- | --- |
| Ancient Allies (90487) | Ketharas |
| Violence Into Verdure (93747) | Ketharas |
| Rites of Respect (95611) | Ketharas |
| Woods Workshop (96796) | Ketharas |
| Stemming the Demon Tide (95793) | Witherbeard |

So the limit is wrong for these, and since this morning Horde characters don't see them offered.

**Your decision:** if the Horde collector did a quest, it isn't Alliance-only.

**Suggested way to do it.**
- The recordings already store each quest's faction (`side = { H = true }`), and the shipped `QuestDBCollected.lua` carries it to every player.
- When the recordings show a faction completing a quest, a race limit that excludes that faction is ignored. This works for both factions, so a later Alliance recording fixes a wrong Horde-only limit the same way.
- This covers future recordings with no hand lists to keep.

**Worth deciding with it:** a quest can't be done without its prerequisites. Violence Into Verdure needs Seeds for a New Season (95568), and Rites of Respect needs The Bounty of Nature (93759). Both carry the same new Alliance-only limit, though the collector didn't record them (probably done before the collector was running). Lifting the limit on the prerequisites of a quest the recordings prove too would fix those two as well.

The other 9 newly limited Hyjal quests have no recording either way:
- Ketharas's The Staff of the Mountain, Taking to New Heights, Hope for Hatchlings and The Capricious Corvid;
- Itching for a Fixing, Rocket Gnomes, Back to the Grind and Blackthorne Blackout;
- Threading a Solution, which is now Horde-only.

They stay as QuestieDB has them until someone records them.

## E. The blacklist misreads `Questie.IsForever`

**The problem.** `Tools/gen_quest_import.py` (`_eval_blacklist`) treats every `Questie.Is…` flag as false. On this server Questie sets `IsForever = true` (`Questie/Modules/VersionCheck.lua`), so two kinds of entries come out backwards:

| Entry | Quests | Questie on Forever | Our data |
| --- | --- | --- | --- |
| `not Questie.IsForever` | River Ends (7790), Rapid Escape (8152) | shown | hidden |
| `... or Questie.IsForever` | 1374, 1375, 1380, 1381, 3504 | hidden | shown |

**Evidence.**
- The collector did both hidden quests. River Ends was picked up from the Fallen Skyborne (Eastern Plaguelands 8.0, 55.4) and handed in at the Argent Wayfinder (4.1, 33.2), which then started Rapid Escape. QuestieDB has the same spots. That's why the report lists them as "quests no source has".
- The wrongly shown ones are retired quests Forever replaced. Questie's own comments say 1380 and 1381 were replaced by Khan Hratha (96222), and 1374 by 93128. So the old and new Khan Hratha quests can both show on the map.

**Suggested fix.** Evaluate `Questie.IsForever` as true (other `Is…` flags stay false), then regenerate.

## 1. Argent Dawn Commission (5405, Horde): Argent Officer Garush, Tirisfal

- **What the data says:** the Horde row's turn-in is the Alliance officer at Chillwind Camp (Western Plaguelands 42.84, 83.72). Its giver is Duke Zverenhoff at Light's Hope.
- **What the collector did:** handed it in at Tirisfal 83.14, 68.54, at the Bulwark.
- **QuestieDB:** started and finished by Argent Officer Garush (10839), at Tirisfal 83.19, 68.45.
- **Suggested fix:**
  - `ManualEndOverride[5405] = "10839|1420|32|83.19|68.45"`
  - `ManualStartOverride[5405]` with the same spot. QuestieDB says Garush gives it too, but nobody has recorded the pickup, so check that one in game first.

## 2. Lord Tirion Fordring, Western Plaguelands 53.95, 24.45

- **Quests:** Demon Dogs (5542), Blood Tinged Skies (5543), Carrion Grubbage (5544).
- **What the data says:** the giver is Tirion Fordring (1855) at his hut, Eastern Plaguelands 5.16, 35.57.
- **What the collector did:** picked all three up from Lord Tirion Fordring (12126) at Western Plaguelands 53.96, 24.62.
- **QuestieDB:** both Tirions give these quests, and 12126 stands at 53.95, 24.45. Only the hut Tirion (1855) takes them back.
- **Suggested fix:**
  - `ManualStartAlts` for 5542 to 5544 with Lord Tirion's spot, so the nearer giver is marked.
  - Turn-ins unchanged; the collector didn't record those.

## 3. Felflick (263757), Mount Hyjal

- **What the data says:** QuestieDB and our data put him at 48.58, 73.54.
- **What the collector saw:** every one of 13 pickups and hand-ins over 9 quests happened at 49.33, 77.15, about 80 yards south.
- **Suggested fix:** `ManualNpcPositions[263757] = "2482|49.33|77.15"`. This moves him on every quest that names him, as was done for Ketharas.

## 4. Hyjal objectives no source places (25)

Importing places these from the recordings:

**Gathered and looted:**
- Thorn Seed (A Thorn in the Paw): 11 spots
- Moonveil Moss (Barkbound Blessings): 8 spots
- Bear Berries (Sweetpaw Jam): 8 spots
- Fel-Slime Crystal (Crystalline Collection): 5 spots, and one Pristine one
- Tarnished Highfeather Bangle (Tarnished Treasures): 5 spots
- Hyjal Silphium (Herbs for the Bruised and Weary): 5 spots
- Prickly Pinecone (Prickly Pinecones): 3 spots
- Pieces of Missing Mail (Unfrozen Deliveries): from Ice Thistle Yetis in Winterspring

**One-off spots (a thing to click or a place to stand):**
- Ruined Ballista, Catapult and Flying Machine (Violence Into Verdure)
- the four workstations (The Experimental Method)
- the South and Southeast bonfires (Blademaster's Bonfires)
- Remains buried (Rites of Respect)
- Seed planted in Sunderbark's remains (The Dying Ancients)
- Warlock Bones on the Slime Altar (A Fitting End)
- Horde Flag (Flags of Our Forebears)
- Elder Pinespeaker and Elder Mistpaw (Meet the Elders)

**Suggested fix:**
- Import as is: each one-off spot is one recorded visit, which is exactly where the thing is.
- **To check in game:** Blademaster's Bonfires has only its South and Southeast bonfires recorded. If the quest wants more than those two, the others still need placing.

## 5. Extra spots for classic quests (32)

These are mobs killed a little outside the data's areas:
- Winterspring: yetis, owlbeasts, Winterfall furbolgs, owls
- Plaguelands: Skeletal Fragments, plaguehounds, plaguebats, Andorhal lockboxes
- Felwood: Angerclaw Grizzlies, Jaedenar, Warpwood
- Hyjal: harpies, Ashen Acolytes, Felguard Sentinels, Deadwood furbolgs

**Suggested fix:** import them, except for three that file 1's fixes already block:
- **It's a Secret to Everybody (3845):** all three items were recorded at one spot in Un'Goro (30.5, 50.5) with no source. They came out of a container opened in the bags, so the spot says nothing about where to look. File 1's item B (no recorded source, no spot) covers it.
- **Chasing A-Me 01 (4244):** the Mithril Casing again, a bought item (item B).
- **A Sample of Slime (4293):** hand-placed, already ignored.

**One worth having:** Counting Out Time (4972) has one point in Andorhal (43.8, 69.1). The collector looted its Small Lockboxes at five spots around the town (40.0, 68.0 to 46.0, 73.0), which turns the one point into the real search area.

## 6. Drop rates

From 8 or more corpses:

| Item | Recorded | Wowhead | Corpses |
| --- | --- | --- | --- |
| Skeletal Fragments | 73% | 13% | 15 |
| Slab of Carrion Worm Meat | 44% | 25% | 9 |
| Encrypted Twilight Text | 19% | 33% | 21 |
| Thick Yeti Fur | 38% | 61% | 26 |
| Wormwing Pinfeather | 92% | none (Forever) | 13 |
| Enchanted Harpy Amulet | 81% | none | 16 |
| Ephemeral Essence | 50% | none | 12 |
| Fel-Slime Ooze | 50% | none | 16 |
| Winterspring Owl Feather | 50% | none | 10 |
| Fel Ash Experimentation Notes | 32% | none | 34 |
| Scrap of Horde Heraldry | 20% | none | 10 |

- **No Wowhead rate (7 items, all Forever quests):** the tracker already shows the recorded rate ("~92%") once imported. Nothing to decide.
- **The other 4 go both ways.** Skeletal Fragments runs far above Wowhead, but Thick Yeti Fur and Encrypted Twilight Text run below. That weakens file 1's "Forever drops more" idea. With option b there (recorded rate from 20+ corpses, 1.5x apart), only Encrypted Twilight Text (21) and Thick Yeti Fur (26) qualify from this file, and both would *lower* the shown rate.
- **Suggested:** decide file 1's item 7 with both files in view; the numbers here fit option c ("seen …%") as well as b.

## No change needed

| Report item | Why |
| --- | --- |
| Ketharas (Ancient Allies, Violence Into Verdure, Rites of Respect) "seen 3379 yards away" | Fixed 2026-12-01 (`ManualNpcPositions`); the report doesn't read hand fixes. Her recorded spot, 73.29, 81.71, matches. |
| Veteran of the Third War (Anywhere But Here) seen 69 yards from the data | One sighting at 21.9, 56.8 against QuestieDB's 20.36, 59.31; he may walk. Not enough to move him. |
| Corrupted Felwood Sample (4293) | Hand-placed; recordings can't override it. |
| Rapid Escape (8152) has no turn-in recorded | Not handed in yet in the recordings; QuestieDB has none either. Comes with E. |

## How it would be applied

Together with file 1:

1. Code:
   - D (faction from the recordings, in the catalog's pickup rules), with tests.
   - E (`_eval_blacklist`), then regenerate with `python Tools/gen_quest_data.py`.
   - File 1's A, B and C.
2. Data: items 1 to 3 here and file 1's 1 to 6, in `QuestDBManual.lua`, with tests.
3. Import:
   - `python Tools/import_collected.py R:/addons/AzerothAtlas_Collector.lua`, which archives this store as `Tools/collected/src-8e9aba7c6b0b4761.json`.
   - Then your own account's data, as file 1 describes.
4. Run `python Tools/tests/run.py`, deploy, and add the changelog entries under Unreleased.

This file sits in the addon's root, like file 1: delete it or leave it out of the release zip before packaging.
