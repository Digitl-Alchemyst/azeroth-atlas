# Quest factions checked on Wowhead

2026-12-02. Every quest whose faction the sources disagree on, with what Wowhead Forever says.

## How it was checked

`Tools/one_off_imports/wowhead_quests.py` (from your Playwright starter) opens each quest's Wowhead Forever page in a real browser and reads the Quick Facts box (Side, Races, level, giver, turn-in) into `Tools/one_off_imports/snapshots/wowhead/quests.json`. `Tools/one_off_imports/gen_wowhead_side.py` turns that into the seed's `Tools/quest_db/seed/QuestDBWowhead.lua`, and `python Tools/quest_db/build.py` puts it into the quest database.

After a few dozen pages Wowhead asks "Let's confirm you are human". The run then stops. To finish the rest, run this and solve the CAPTCHA in the window that opens (it waits for you, then carries on):

```
python Tools/one_off_imports/wowhead_quests.py Tools/one_off_imports/snapshots/wowhead/todo_ids.txt Tools/one_off_imports/snapshots/wowhead/quests.json --headed
python Tools/one_off_imports/gen_wowhead_side.py
python Tools/quest_db/build.py
```

`Tools/one_off_imports/snapshots/wowhead/todo_ids.txt` holds the ids still to do. Your starter script that was at the bottom of this file is now `Tools/one_off_imports/wowhead_quests.py`.

## The quests the sources agree on (started 2026-12-02, stopped by request)

88 of the 1,019 Forever quests where QuestieDB and Carbonite agree were checked: 87 match Wowhead. The one that doesn't, Greater Friend of the Library (84394), is for both factions on Wowhead (QuestieDB: Alliance-only) and is fixed. The other 931 are in `Tools/one_off_imports/snapshots/wowhead/todo_ids.txt`, which lists only quests not yet checked (anything already in `Tools/one_off_imports/snapshots/wowhead/quests.json` is skipped anyway). To go on later:

```
python Tools/one_off_imports/wowhead_quests.py Tools/one_off_imports/snapshots/wowhead/todo_ids.txt Tools/one_off_imports/snapshots/wowhead/quests.json --headed
python Tools/one_off_imports/gen_wowhead_side.py
python Tools/quest_db/build.py
```

## What the quest database build does with it

- **Wowhead's side sets the quest's faction**, replacing Carbonite's faction field.
- **It also lifts QuestieDB's race limit, but only one that shuts out a whole faction.** A limit to some races of a faction (Troll and Undead only; Zephras Isle's race 95) stays.
- **Quests whose Wowhead page lists races are left to QuestieDB.**
- **A hand fix's `side` still wins**, and a faction recorded doing a quest is always let through (`RecordedSides`). No recording contradicts Wowhead so far.

## Results so far

| | |
| --- | --- |
| Sources agree (not checked) | 3951 |
| Disputed, checked on Wowhead | 162 of 163 |
| QuestieDB 1.1.9 agrees with Wowhead | 136 of 162 |
| QuestieDB 1.1.2 agrees | 114 of 162 |
| Carbonite agrees | 20 of 161 |
| Recordings that contradict Wowhead | 0 |

So QuestieDB 1.1.9 is mostly right, and Carbonite's faction field mostly wrong. Notable fixes:
- **Hyjal:** 12 of the 16 quests QuestieDB 1.1.9 made Alliance-only are for both factions (Blackthorne Blackout, The Staff of the Mountain, Taking to New Heights, The Capricious Corvid, ...). Itching for a Fixing, Rocket Gnomes and Now We're Cooking really are Alliance-only; Threading a Solution is Horde-only.
- **Riverglades:** the 6 Alliance-only quests really are; Not My Circus and Biting the Hand are for both (as set by hand before).
- **Shen'dralas:** really Horde-only (Proof of Concept, Bone Raising, ...).
- **Gerenzo's Orders and the Super Reaper 6000 chain (Stonetalon)** are for both; Carbonite had them Horde-only.
- **Argent Dawn Commission and the Scourgestone turn-ins** are one per faction (5401 Alliance, 5405 to 5408 Horde).
- **Gift Giving (8981)** is Horde and **A Thief's Reward (9365)** is Horde; both were hidden from everyone.

## 1. Not on Wowhead Forever (1)

Wowhead has no Forever page for this quest (it sends you to the quest list); Questie hides it too.

| Quest | Wowhead | QuestieDB 1.1.9 | QuestieDB 1.1.2 | Carbonite | Recorded | Now |
| --- | --- | --- | --- | --- | --- | --- |
| Wanted: ORCS! (7402) | [not checked yet](https://www.wowhead.com/forever/quest=7402) | both | both | Horde | - | hidden from Alliance |

## 2. Zephras Isle (49)

Wowhead limits these to race 95 (Forever's new Alliance race), sometimes with race 5. QuestieDB's race mask says the same, so they're left to it.

| Quest | Wowhead | QuestieDB 1.1.9 | QuestieDB 1.1.2 | Carbonite | Recorded | Now |
| --- | --- | --- | --- | --- | --- | --- |
| Coming of Age (92460) | [Both (races 95)](https://www.wowhead.com/forever/quest=92460) | both | both | Alliance | - | hidden from Horde |
| Harmony in Balance (92461) | [Both (races 95)](https://www.wowhead.com/forever/quest=92461) | both | both | Alliance | - | hidden from Horde |
| Infestation Investigation (92462) | [Both (races 95)](https://www.wowhead.com/forever/quest=92462) | both | both | Alliance | - | hidden from Horde |
| Among the Faithful (92528) | [Both (races 95)](https://www.wowhead.com/forever/quest=92528) | both | both | Alliance | - | hidden from Horde |
| Falaath Village (92529) | [Both (races 95)](https://www.wowhead.com/forever/quest=92529) | both | both | Alliance | - | hidden from Horde |
| Havoc in the Highlands (92550) | [Both (races 95)](https://www.wowhead.com/forever/quest=92550) | both | both | Alliance | - | hidden from Horde |
| Stolen Supplies (92551) | [Both (races 95)](https://www.wowhead.com/forever/quest=92551) | Alliance | both | Alliance | - | hidden from Horde |
| Desperate Times (92640) | [Both (races 95)](https://www.wowhead.com/forever/quest=92640) | both | both | Alliance | - | hidden from Horde |
| Disrupting Logistics (92642) | [Both (races 95)](https://www.wowhead.com/forever/quest=92642) | both | both | Alliance | - | hidden from Horde |
| The Turncoat (92643) | [Both (races 95)](https://www.wowhead.com/forever/quest=92643) | both | both | Alliance | - | hidden from Horde |
| Unfortunate News (92644) | [Both (races 95)](https://www.wowhead.com/forever/quest=92644) | both | both | Alliance | - | hidden from Horde |
| Breaking the Breaker (92645) | [Both (races 95)](https://www.wowhead.com/forever/quest=92645) | both | both | Alliance | - | hidden from Horde |
| Blood Tithe (92679) | [Both (races 95)](https://www.wowhead.com/forever/quest=92679) | both | both | Alliance | - | hidden from Horde |
| Make Yourself Useful (92682) | [Both (races 95)](https://www.wowhead.com/forever/quest=92682) | both | both | Alliance | - | hidden from Horde |
| Flutterfly Dust (92683) | [Both (races 95)](https://www.wowhead.com/forever/quest=92683) | both | both | Alliance | - | hidden from Horde |
| Ornery Ornery Galestriders (92684) | [Both (races 95)](https://www.wowhead.com/forever/quest=92684) | both | both | Alliance | - | hidden from Horde |
| The Hills Have Eyes (92685) | [Both (races 95)](https://www.wowhead.com/forever/quest=92685) | both | both | Alliance | - | hidden from Horde |
| Standing Our Ground (92693) | [Both (races 95)](https://www.wowhead.com/forever/quest=92693) | both | both | Alliance | - | hidden from Horde |
| What Is My Purpose? (92698) | [Both (races 95)](https://www.wowhead.com/forever/quest=92698) | both | both | Alliance | - | hidden from Horde |
| Deliver the News (92703) | [Both (races 95)](https://www.wowhead.com/forever/quest=92703) | both | both | Alliance | - | hidden from Horde |
| Return to Valanaar (92880) | [Both (races 95)](https://www.wowhead.com/forever/quest=92880) | both | both | Alliance | - | hidden from Horde |
| The High Elder's Request (92881) | [Both (races 95)](https://www.wowhead.com/forever/quest=92881) | both | both | Alliance | - | hidden from Horde |
| Making Our Move (92947) | [Both (races 95)](https://www.wowhead.com/forever/quest=92947) | both | both | Alliance | - | hidden from Horde |
| Infiltrating the Cult (93036) | [Both (races 95)](https://www.wowhead.com/forever/quest=93036) | both | both | Alliance | - | hidden from Horde |
| Prepare for Battle (93065) | [Both (races 95)](https://www.wowhead.com/forever/quest=93065) | both | both | Alliance | - | hidden from Horde |
| The Strange Hermit (93159) | [Both (races 95)](https://www.wowhead.com/forever/quest=93159) | both | both | Alliance | - | hidden from Horde |
| The Forest's Bounty (93160) | [Both (races 95)](https://www.wowhead.com/forever/quest=93160) | both | both | Alliance | - | hidden from Horde |
| Mercy Falls on Deaf Ears (93165) | [Both (races 95)](https://www.wowhead.com/forever/quest=93165) | both | both | Alliance | - | hidden from Horde |
| Free the Hollows (93172) | [Both (races 95)](https://www.wowhead.com/forever/quest=93172) | both | both | Alliance | - | hidden from Horde |
| Crab Season (93317) | [Both (races 95)](https://www.wowhead.com/forever/quest=93317) | both | both | Alliance | - | hidden from Horde |
| Tower Defense (93320) | [Both (races 95)](https://www.wowhead.com/forever/quest=93320) | both | both | Alliance | - | hidden from Horde |
| The Western Watch (93926) | [Both (races 95)](https://www.wowhead.com/forever/quest=93926) | both | both | Alliance | - | hidden from Horde |
| A Last Request (93927) | [Both (races 95)](https://www.wowhead.com/forever/quest=93927) | both | both | Alliance | - | hidden from Horde |
| Deliver the Signet (93948) | [Both (races 95)](https://www.wowhead.com/forever/quest=93948) | both | both | Alliance | - | hidden from Horde |
| Bugged (93949) | [Both (races 95)](https://www.wowhead.com/forever/quest=93949) | both | both | Alliance | - | hidden from Horde |
| The Inner Sanctum (93958) | [Both (races 95)](https://www.wowhead.com/forever/quest=93958) | both | both | Alliance | - | hidden from Horde |
| Unnerving Silence (94484) | [Both (races 95)](https://www.wowhead.com/forever/quest=94484) | both | both | Alliance | - | hidden from Horde |
| Tears of the Lady (94485) | [Both (races 95)](https://www.wowhead.com/forever/quest=94485) | both | both | Alliance | - | hidden from Horde |
| Feathers for Binding (94486) | [Both (races 95)](https://www.wowhead.com/forever/quest=94486) | both | both | Alliance | - | hidden from Horde |
| Unwanted and Unworthy (94487) | [Both (races 95)](https://www.wowhead.com/forever/quest=94487) | both | both | Alliance | - | hidden from Horde |
| The Ties That Bind (94488) | [Both (races 95)](https://www.wowhead.com/forever/quest=94488) | both | both | Alliance | - | hidden from Horde |
| The Wounds of Betrayal (94489) | [Both (races 95)](https://www.wowhead.com/forever/quest=94489) | both | both | Alliance | - | hidden from Horde |
| Ripped Missive (94490) | [Both](https://www.wowhead.com/forever/quest=94490) | both | both | Alliance | - | shown to both |
| The Fate of the Den (94491) | [Both (races 95)](https://www.wowhead.com/forever/quest=94491) | both | both | Alliance | - | hidden from Horde |
| A Sacrifice in Vain (94493) | [Both](https://www.wowhead.com/forever/quest=94493) | both | both | Alliance | - | shown to both |
| The Cult's True Plans (94568) | [Both (races 95)](https://www.wowhead.com/forever/quest=94568) | both | both | Alliance | - | hidden from Horde |
| Aid For The Refugees (94896) | [Both (races 95)](https://www.wowhead.com/forever/quest=94896) | both | both | Alliance | - | hidden from Horde |
| The Fate of a Loved One (94897) | [Both (races 95)](https://www.wowhead.com/forever/quest=94897) | both | both | Alliance | - | hidden from Horde |
| Al'Aketh Assassins (98512) | [Both (races 95)](https://www.wowhead.com/forever/quest=98512) | both | both | Alliance | - | hidden from Horde |

## 3. Mount Hyjal (16)

QuestieDB 1.1.9 made these Alliance-only; Wowhead has most of them for both.

| Quest | Wowhead | QuestieDB 1.1.9 | QuestieDB 1.1.2 | Carbonite | Recorded | Now |
| --- | --- | --- | --- | --- | --- | --- |
| Ancient Allies (90487) | [Both](https://www.wowhead.com/forever/quest=90487) | Alliance | both | both | Horde | shown to both |
| The Staff of the Mountain (90647) | [Both](https://www.wowhead.com/forever/quest=90647) | Alliance | both | both | - | shown to both |
| Itching for a Fixing (91564) | [Alliance](https://www.wowhead.com/forever/quest=91564) | Alliance | both | both | - | hidden from Horde |
| Rocket Gnomes (92094) | [Alliance](https://www.wowhead.com/forever/quest=92094) | Alliance | both | - | - | hidden from Horde |
| Taking to New Heights (92171) | [Both](https://www.wowhead.com/forever/quest=92171) | Alliance | both | both | - | shown to both |
| Now We're Cooking (92433) | [Alliance](https://www.wowhead.com/forever/quest=92433) | Alliance | Alliance | both | - | hidden from Horde |
| Blackthorne Blackout (93422) | [Both](https://www.wowhead.com/forever/quest=93422) | Alliance | both | both | - | shown to both |
| Violence Into Verdure (93747) | [Both](https://www.wowhead.com/forever/quest=93747) | Alliance | both | both | Horde | shown to both |
| The Bounty of Nature (93759) | [Both](https://www.wowhead.com/forever/quest=93759) | Alliance | both | both | - | shown to both |
| Seeds for a New Season (95568) | [Both](https://www.wowhead.com/forever/quest=95568) | Alliance | both | both | - | shown to both |
| Hope for Hatchlings (95569) | [Both](https://www.wowhead.com/forever/quest=95569) | Alliance | both | both | - | shown to both |
| Rites of Respect (95611) | [Both](https://www.wowhead.com/forever/quest=95611) | Alliance | both | both | Horde | shown to both |
| Threading a Solution (95769) | [Horde](https://www.wowhead.com/forever/quest=95769) | Horde | both | both | - | hidden from Alliance |
| Stemming the Demon Tide (95793) | [Both](https://www.wowhead.com/forever/quest=95793) | Alliance | both | both | Horde | shown to both |
| Woods Workshop (96796) | [Both](https://www.wowhead.com/forever/quest=96796) | Alliance | both | both | Horde | shown to both |
| The Capricious Corvid (96930) | [Both](https://www.wowhead.com/forever/quest=96930) | Alliance | both | both | - | shown to both |

## 4. Shen'dralas (12)

Wowhead: Horde-only, as QuestieDB 1.1.9 says (Carbonite and 1.1.2 had both). Tattered Journal is for both.

| Quest | Wowhead | QuestieDB 1.1.9 | QuestieDB 1.1.2 | Carbonite | Recorded | Now |
| --- | --- | --- | --- | --- | --- | --- |
| Mountain of Bones (92844) | [Horde](https://www.wowhead.com/forever/quest=92844) | Horde | Alliance | Alliance | Horde | hidden from Alliance |
| Outcast Necromancers (92846) | [Horde](https://www.wowhead.com/forever/quest=92846) | Alliance | Alliance | Alliance | Horde | hidden from Alliance |
| Corrupting Tears (92847) | [Horde](https://www.wowhead.com/forever/quest=92847) | Horde | both | both | Horde | hidden from Alliance |
| Proof of Concept (92873) | [Horde](https://www.wowhead.com/forever/quest=92873) | Horde | both | both | - | hidden from Alliance |
| No Mercy for the Weak (92893) | [Horde](https://www.wowhead.com/forever/quest=92893) | Horde | both | both | - | hidden from Alliance |
| Bone Raising (92894) | [Horde](https://www.wowhead.com/forever/quest=92894) | Horde | both | both | - | hidden from Alliance |
| Ravaging Ravagers (93035) | [Horde](https://www.wowhead.com/forever/quest=93035) | Horde | both | both | - | hidden from Alliance |
| Outing Outcasts (93037) | [Horde](https://www.wowhead.com/forever/quest=93037) | Horde | both | both | - | hidden from Alliance |
| Bone Burying (93062) | [Horde](https://www.wowhead.com/forever/quest=93062) | Horde | both | both | - | hidden from Alliance |
| Bristleback Retreat (93066) | [Horde](https://www.wowhead.com/forever/quest=93066) | Horde | both | both | - | hidden from Alliance |
| Going Home (93125) | [Horde](https://www.wowhead.com/forever/quest=93125) | Horde | both | both | - | hidden from Alliance |
| Tattered Journal (93644) | [Both](https://www.wowhead.com/forever/quest=93644) | both | both | Alliance | Horde | shown to both |

## 5. Riverglades (9)

| Quest | Wowhead | QuestieDB 1.1.9 | QuestieDB 1.1.2 | Carbonite | Recorded | Now |
| --- | --- | --- | --- | --- | --- | --- |
| My Kingdom for a Horse (94613) | [Alliance](https://www.wowhead.com/forever/quest=94613) | Alliance | Alliance | both | - | hidden from Horde |
| Saving Sunnyglade (94877) | [Alliance](https://www.wowhead.com/forever/quest=94877) | Alliance | Alliance | both | - | hidden from Horde |
| Scraps of Knowledge (94879) | [Alliance](https://www.wowhead.com/forever/quest=94879) | Alliance | Alliance | both | - | hidden from Horde |
| Curious Trinkets (94881) | [Alliance](https://www.wowhead.com/forever/quest=94881) | Alliance | Alliance | both | - | hidden from Horde |
| Biting the Hand (94961) | [Both](https://www.wowhead.com/forever/quest=94961) | both | both | Alliance | - | shown to both |
| Biting the Hand (94963) | [Both](https://www.wowhead.com/forever/quest=94963) | both | both | Alliance | - | shown to both |
| Love Thy Neighbor (95330) | [Alliance](https://www.wowhead.com/forever/quest=95330) | Alliance | Alliance | both | - | hidden from Horde |
| Not My Circus (95982) | [Both](https://www.wowhead.com/forever/quest=95982) | both | both | Alliance | - | shown to both |
| Something's in the Water (96084) | [Alliance](https://www.wowhead.com/forever/quest=96084) | Alliance | Alliance | both | - | hidden from Horde |

## 6. Everything else (76)

| Quest | Wowhead | QuestieDB 1.1.9 | QuestieDB 1.1.2 | Carbonite | Recorded | Now |
| --- | --- | --- | --- | --- | --- | --- |
| WANTED: "Hogger" (176) | [Alliance](https://www.wowhead.com/forever/quest=176) | Alliance | Alliance | both | - | hidden from Horde |
| Bounty: Gnarlpine Furbolg (490) | [Alliance](https://www.wowhead.com/forever/quest=490) | Alliance | Alliance | both | - | hidden from Horde |
| "Pretty Boy" Duncan (610) | [Alliance](https://www.wowhead.com/forever/quest=610) | Alliance | Alliance | both | - | hidden from Horde |
| Gerenzo's Orders (1090) | [Both](https://www.wowhead.com/forever/quest=1090) | both | both | Horde | - | shown to both |
| Gerenzo's Orders (1092) | [Both](https://www.wowhead.com/forever/quest=1092) | both | both | Horde | - | shown to both |
| Super Reaper 6000 (1093) | [Both](https://www.wowhead.com/forever/quest=1093) | both | both | Horde | - | shown to both |
| Further Instructions (1094) | [Both](https://www.wowhead.com/forever/quest=1094) | both | both | Horde | - | shown to both |
| Gerenzo Wrenchwhistle (1096) | [Both](https://www.wowhead.com/forever/quest=1096) | both | both | Horde | - | shown to both |
| Argent Dawn Commission (5401) | [Alliance](https://www.wowhead.com/forever/quest=5401) | both | both | Alliance | - | shown to both |
| Argent Dawn Commission (5405) | [Horde](https://www.wowhead.com/forever/quest=5405) | both | both | Horde | Horde | hidden from Alliance |
| Corruptor's Scourgestones (5406) | [Horde](https://www.wowhead.com/forever/quest=5406) | both | both | Horde | Horde | hidden from Alliance |
| Invader's Scourgestones (5407) | [Horde](https://www.wowhead.com/forever/quest=5407) | both | both | Horde | - | hidden from Alliance |
| Minion's Scourgestones (5408) | [Horde](https://www.wowhead.com/forever/quest=5408) | both | both | Horde | - | hidden from Alliance |
| A Little Luck (6606) | [Horde](https://www.wowhead.com/forever/quest=6606) | both | both | Horde | - | hidden from Alliance |
| A Simple Request (8233) | [Both](https://www.wowhead.com/forever/quest=8233) | both | both | Alliance | - | shown to both |
| Gift Giving (8981) | [Horde](https://www.wowhead.com/forever/quest=8981) | Horde | Horde | Alliance | - | hidden from Alliance |
| Writ of Safe Passage (9165) | [None](https://www.wowhead.com/forever/quest=9165) | both | both | Horde | - | hidden from Alliance |
| A Thief's Reward (9365) | [Horde](https://www.wowhead.com/forever/quest=9365) | Alliance | Alliance | Horde | - | hidden from Alliance |
| Stepping Stones (79192) | [Both](https://www.wowhead.com/forever/quest=79192) | both | both | Alliance | - | shown to both |
| Silvia's Sword (79363) | [Both (races 2, 6, 8)](https://www.wowhead.com/forever/quest=79363) | Horde | Horde | Alliance | - | hidden from Alliance |
| Taste Testing (79678) | [Both](https://www.wowhead.com/forever/quest=79678) | both | both | Alliance | - | shown to both |
| An Earnest Proposition (84151) | [Alliance](https://www.wowhead.com/forever/quest=84151) | Alliance | both | both | - | hidden from Horde |
| A Wee Bit O' Necromancy (84330) | [Both](https://www.wowhead.com/forever/quest=84330) | both | Alliance | Alliance | - | shown to both |
| The Grand Alliance (91882) | [Alliance](https://www.wowhead.com/forever/quest=91882) | Alliance | both | both | - | hidden from Horde |
| At Home in the Shadows (92483) | [Both (races 5, 95)](https://www.wowhead.com/forever/quest=92483) | both | both | Alliance | - | hidden from Horde |
| A Student of Nature (92485) | [Both (races 95)](https://www.wowhead.com/forever/quest=92485) | both | both | Alliance | - | hidden from Horde |
| Aid from Moonglade (92612) | [Both](https://www.wowhead.com/forever/quest=92612) | Alliance | both | both | - | shown to both |
| WANTED: Bruuz (92706) | [Both](https://www.wowhead.com/forever/quest=92706) | both | Horde | Horde | - | shown to both |
| Economic Warfare (92812) | [Both](https://www.wowhead.com/forever/quest=92812) | both | Horde | Horde | - | shown to both |
| A Cousin Abroad (92842) | [Alliance](https://www.wowhead.com/forever/quest=92842) | Alliance | both | both | - | hidden from Horde |
| Ground to Keep (92867) | [Alliance](https://www.wowhead.com/forever/quest=92867) | Alliance | both | both | - | hidden from Horde |
| Dutiful Steps (92872) | [Alliance](https://www.wowhead.com/forever/quest=92872) | Alliance | Alliance | both | - | hidden from Horde |
| A Cleansing Cry (93044) | [Alliance](https://www.wowhead.com/forever/quest=93044) | Alliance | Horde | Horde | - | hidden from Horde |
| Khan Jehn (93128) | [None](https://www.wowhead.com/forever/quest=93128) | both | Horde | Horde | - | hidden from Alliance |
| Khan Jehn (93196) | [Horde](https://www.wowhead.com/forever/quest=93196) | Horde | both | both | - | hidden from Alliance |
| Notes on Draenethyst (93465) | [Both](https://www.wowhead.com/forever/quest=93465) | both | Horde | Horde | - | shown to both |
| The Great Ursera Spirit (94006) | [Both (races 95)](https://www.wowhead.com/forever/quest=94006) | both | both | Alliance | - | hidden from Horde |
| Craftsman's Writ: Elixir of Wisdom (94212) | [Both](https://www.wowhead.com/forever/quest=94212) | both | Horde | Horde | - | shown to both |
| Craftsman's Writ: Lesser Mana Potion (94213) | [Both](https://www.wowhead.com/forever/quest=94213) | both | Horde | Horde | - | shown to both |
| Craftsman's Writ: Elixir of Lesser Agility (94216) | [Both](https://www.wowhead.com/forever/quest=94216) | both | Horde | Horde | - | shown to both |
| Craftsman's Writ: Ornate Spyglass (94229) | [Both](https://www.wowhead.com/forever/quest=94229) | both | both | Alliance | - | shown to both |
| Craftsman's Writ: Practice Lock (94233) | [Both](https://www.wowhead.com/forever/quest=94233) | both | Alliance | Alliance | - | shown to both |
| Craftsman's Writ: Phoenix Pants (94251) | [Both](https://www.wowhead.com/forever/quest=94251) | both | Horde | Horde | - | shown to both |
| Craftsman's Writ: Swift Boots (94298) | [Both](https://www.wowhead.com/forever/quest=94298) | both | both | Alliance | - | shown to both |
| Strength and Mercy (94638) | [Both (races 95)](https://www.wowhead.com/forever/quest=94638) | both | both | Alliance | - | hidden from Horde |
| Child of Nature (94911) | [Horde](https://www.wowhead.com/forever/quest=94911) | Horde | Horde | both | - | hidden from Alliance |
| Moonglade (94913) | [Horde](https://www.wowhead.com/forever/quest=94913) | Horde | Horde | both | - | hidden from Alliance |
| Welcome to Azeroth (95350) | [Horde](https://www.wowhead.com/forever/quest=95350) | Horde | Horde | both | - | hidden from Alliance |
| Partial Mystical Notes (95384) | [Both](https://www.wowhead.com/forever/quest=95384) | both | both | Alliance | - | shown to both |
| Strahnbrad Mystery (95534) | [Both](https://www.wowhead.com/forever/quest=95534) | both | both | Alliance | - | shown to both |
| Shady Saltseers (95789) | [Both](https://www.wowhead.com/forever/quest=95789) | both | both | Alliance | - | shown to both |
| The Saltseer Captain (95791) | [Both](https://www.wowhead.com/forever/quest=95791) | both | both | Alliance | - | shown to both |
| Call of Air (96136) | [Horde (races 96)](https://www.wowhead.com/forever/quest=96136) | Horde | Horde | both | - | hidden from Alliance |
| The Cook in the Cage (97047) | [Both](https://www.wowhead.com/forever/quest=97047) | both | Alliance | Alliance | - | shown to both |
| Exorcising Terrordale (97176) | [Horde](https://www.wowhead.com/forever/quest=97176) | Horde | both | both | - | hidden from Alliance |
| Ott of Tarren Mill (97178) | [Horde (races 2, 5, 6)](https://www.wowhead.com/forever/quest=97178) | Horde | both | both | - | hidden from Alliance |
| Call of Fire (97243) | [Horde](https://www.wowhead.com/forever/quest=97243) | Horde | Horde | both | - | hidden from Alliance |
| Anything of Value (97328) | [Both](https://www.wowhead.com/forever/quest=97328) | both | both | Alliance | - | shown to both |
| Where's the Key? (97329) | [Both](https://www.wowhead.com/forever/quest=97329) | both | Alliance | Alliance | - | shown to both |
| Zimmix's Great Escape (97331) | [Both](https://www.wowhead.com/forever/quest=97331) | both | both | Alliance | - | shown to both |
| End of the Dark Horde (97883) | [Alliance](https://www.wowhead.com/forever/quest=97883) | Alliance | both | both | - | hidden from Horde |
| Camping 101: Enchanting (97940) | [Alliance (races 4, 7)](https://www.wowhead.com/forever/quest=97940) | Alliance | Alliance | both | - | hidden from Horde |
| Camping 101: Mining (97948) | [Alliance (races 4, 95)](https://www.wowhead.com/forever/quest=97948) | Alliance | Alliance | both | - | hidden from Horde |
| Camping 101: Alchemy (97963) | [Both (races 95)](https://www.wowhead.com/forever/quest=97963) | both | both | Alliance | - | hidden from Horde |
| Camping 101: First Aid (97965) | [Both (races 95)](https://www.wowhead.com/forever/quest=97965) | both | both | Alliance | - | hidden from Horde |
| Camping 101: Fishing (97967) | [Both (races 95)](https://www.wowhead.com/forever/quest=97967) | both | both | Alliance | - | hidden from Horde |
| Camping 101: Herbalism (97968) | [Both (races 95)](https://www.wowhead.com/forever/quest=97968) | both | both | Alliance | - | hidden from Horde |
| Journey to the Crossroads (98024) | [Horde](https://www.wowhead.com/forever/quest=98024) | Horde | Horde | both | - | hidden from Alliance |
| Message from the Supreme Magister (98471) | [Alliance (races 95)](https://www.wowhead.com/forever/quest=98471) | Alliance | Alliance | both | - | hidden from Horde |
| Call of Fire (98517) | [Horde (races 96)](https://www.wowhead.com/forever/quest=98517) | Horde | Horde | both | - | hidden from Alliance |
| Darkspear Islands Clash (98898) | [Alliance](https://www.wowhead.com/forever/quest=98898) | Alliance | both | both | - | hidden from Horde |
| Darkspear's Basic Care Package (98910) | [Horde](https://www.wowhead.com/forever/quest=98910) | Horde | both | both | - | hidden from Alliance |
| Theramore Basic Care Package (98913) | [None](https://www.wowhead.com/forever/quest=98913) | Alliance | both | both | - | hidden from Horde |
| The Great Tree Provides (99050) | [Alliance (races 3, 4, 95)](https://www.wowhead.com/forever/quest=99050) | Alliance | Alliance | both | - | hidden from Horde |
| Swift as the Wind (99204) | [Horde (races 2)](https://www.wowhead.com/forever/quest=99204) | Horde | both | both | - | hidden from Alliance |
| The Great Masquerade (99435) | [Alliance](https://www.wowhead.com/forever/quest=99435) | Alliance | Alliance | both | - | hidden from Horde |
