# In-game checks: quest database build, map hand-off, your recordings, State Secrets, TomTom controls, Corrupted Sabers, Black Guard Swordsmith, Shadow Hold's cave map, Dousing the Flames pins only, cave quests at the doorway, Shrine of the Deceiver's cave map, closing a built cave from its pin, Rescue From Jaedenar's escort, Irontree Cavern's cave map, The Videre Elixir's notes and goto button, Dungeon mode's Fast order and the arrow, Duke Hydraxis hidden, Quests to gather only what you can get, A Broken Trap under Dire Maul, Ahn'Qiraj hidden, Operative Bijou under Turn in inside, Seal of Ascension under Pick up inside, the Chromatic armour is The Matron Protectorate's card, Urok Doomhowl in your log, the Tier 0.5 chain off the dungeons, Blackhand's Command hidden, Mother's Milk inside, For The Horde! before the rest of its chain, Blackmaw Hold's Fast order, Timbermaw Hold reputation and Feeding Time!, the Scourgestone turn-ins

2026-12-03. Full copies of these are in `Docs/Testing/TestPlan.md` (same IDs).
Tell me each ID with pass or fail, and what you saw on a fail. A passed check
gets deleted, here and in the test plan.

**First: restart the game fully** (not `/reload`). There are new files, and
`/reload` doesn't load them.

## Q-51: login and quests as before

1. Log in. Watch chat, then type `/aatlas errors`.
2. Use the tracker, the Quest Journal and the map as usual for a few minutes.

**Pass:** no Lua error. Givers, turn-ins, objective spots and areas, chain
parts ("Part 2 of 4") and dungeon flags are where they were before.
If a quest looks moved, send me `/aatlas quest dump <questID>`.

## M-W-26: the map's quest features

With quests in your log:

1. Hover, left-click and right-click a quest pin.
2. Look at the objective areas and the route trail.
3. Click **Quests** on the big map's toolbar, then pull a mob with it open.
4. Inside a dungeon, hover a boss: you should see the journal lines, and a tick on killed bosses.
5. Right-click a rare's star.
6. Set a waypoint and check which one is closest.

**Pass:** all of it works as before. Something blank or missing (a tooltip
line, a menu, the trail) is a fail.

## D-73: Sunken Temple notes

Have **The Temple of Atal'Hakkar** (Fetish of Hakkar, Horde), or **Haze of
Evil** (Alliance) or **Zapper Fuel** (Horde) in your log.

1. Open the Sunken Temple's map.
2. Open the Swamp of Sorrows map.
3. Look at the tracker.

**Pass:**
- **Temple map:** no spots, no shaded rooms and no pins for Fetish of Hakkar or Atal'ai Haze.
- **Swamp of Sorrows map:** Fetish of Hakkar still has its spots round the temple's ruins (about 76-80, 37-49). Atal'ai Haze has none.
- **Tracker:** the notes "(Atal'ai trolls all over the temple)" and "(worms, lurkers, oozes all over the temple)".

## D-74: Dungeon Journal lists as before

Open the Dungeon Journal on each of these:
- Wailing Caverns
- a Dire Maul wing
- Sunken Temple
- Blackrock Depths
- the Onyxia Attunement chain page

On each, look at the quests, their pickup lines and a chain. Check both
factions if you can.

**Pass:** the same quests, pickup lines ("Pick up inside", and the words
from Forever Dungeon Journal and Dungeon Questie) and chains as before.

## R-06: your recordings show at once

With the Collector on:

1. Progress an objective the map places, 100+ yards from its spots.
2. Progress one near a spot it already has.
3. Progress a quest the map doesn't place at all (a new Forever quest).
4. In a dungeon, progress an objective in a room.

**Pass:**
1. Your new spots appear within about 2 seconds, alongside the database's.
2. Nothing new appears, because that spot is already covered.
3. Your spots appear.
4. That room is shaded on the dungeon's map.

## R-01: the "Use what was recorded" switch

After R-06, with your new spots showing:

1. Settings > Advanced > Debug: untick **Use what was recorded for quest spots on the map and arrow**.
2. Tick it again.

**Pass:**
1. Unticked: only the spots, givers and rooms you recorded since the last import leave the map. Everything imported stays, because it's part of the database now. Drop rates ("~") still show on the tracker.
2. Ticked: they come back within a couple of seconds.

## Q-52: State Secrets needs the Document Box

You've done More Valuable Than Gold and sold the Document Box.

1. Open Orgrimmar's map and look at Nazgrel in Grommash Hold (32.3, 35.8).
2. Open the Dungeon Journal on **Alcaz Prison**, Quests.
3. Type `/aatlas quest dump 96376`.

**Pass:**
1. No pickup pin for State Secrets at Nazgrel.
2. If the journal lists State Secrets, its reason reads "Needs the Document Box in your bags or bank."
3. The dump says "can be picked up now: no - needs item 274041".

(On a character that still has the box, in the bags or only in the bank, the pin shows.)

## N-18 and M-C-31: TomTom controls, and our turn-in pin

Settings > Map > Navigation, the new **TomTom** group. With Taking Back Silithus still in your log:

1. Open the big map on Silithus, at Cenarion Hold (51.1, 38.3), and hover the spot.
2. Untick **"... but not its automatic quest waypoint"** and look again.
3. Untick **"TomTom: keep a waypoint on the quest you follow"**. Clear TomTom's waypoints, wait a minute, then `/reload`.
4. Try **"Show TomTom's waypoints on the big map"** off and on, and **"... and only those in the zone you're in"** with a TomTom waypoint (`/way 50 50 Test`) in another zone.

**Pass:**
1. By default TomTom's green "Turn in: Taking Back Silithus" dot isn't on our map; our turn-in pin is, and its tooltip is ours ("Ready to turn in", "Turn in: Windcaller Proudhorn").
2. TomTom's dot shows, under our pin; hovering still gives ours.
3. TomTom's quest waypoint is removed and doesn't come back, also after the reload. TomTom's own options (Quest Objectives) show it off too.
4. Off: none of TomTom's dots on our big map (TomTom's arrow and Blizzard's map keep them). Only-your-zone: the other zone's dot goes.

If no pin of ours shows at Cenarion Hold, send me `/aatlas quest dump 8276`.

## Q-53: Corrupted Sabers, the moonwell first, with a goto button

Have Corrupted Sabers (Winna Hazzard, Bloodvenom Post) with Winna's Kitten Carrier still in your bags.

1. Look at the tracker, the arrow and Felwood's map.
2. Go to the moonwell, open the carrier, and look again.

**Pass:**
1. Tracker: "Corrupted moonwell, Ruins of Constellas (32.6, 66.6) - open the Kitten Carrier". The pin and the arrow are at the moonwell, not Winna.
2. On the right of that objective's line, a goto button (the goto marker icon). Hovering it says "Set the goto here". Clicking it puts the goto and the arrow on the moonwell, with "waypoint added" in chat.
3. Once the carrier's gone: no button; the pin and arrow go back to Winna, and the tracker says "click the cat at Winna first".

## M-E-10: Shadow Hold's cave map

Already seen: the cave drawn in the right place, its doorway marked, the pin opening it, and the braziers spot on.

Shadow Hold, Jaedenar, Felwood: the doorway is at 35.4, 58.4. Have the big map or the map window open.

1. Walk in through the doorway and on down to Arko'narin's cell.
2. Come back out and stand in Jaedenar's ruins, above the cave.
3. Open the cave from its pin on Felwood's big map, then click the X.

**Pass:**
1. From the doorway in, the cave's map comes up by itself, and your arrow moves along its corridors.
2. Arko'narin's cell, the Blood Red Key's drop pins and the escort route are where you find them. Tell me any that's off, and by how much.
3. The Blood Red Key's orange shading is drawn over the cave art (not hidden under it) and covers the cave's rooms and corridors, in small steps, and not the rock round them. Only the far corner of the big north room, the little ring passage and the entrance stair are left out (more than 69 yards from any drop spot).
4. Outside, above it: Felwood's normal map, no cave.
5. The X goes back to what was up before.

## Q-57: Rescue From Jaedenar's escort

Needs the Blood Red Key (A Strange Red Key). Take Rescue From Jaedenar from Arko'narin in her cell, shortly into Shadow Hold, and escort her.

**Pass:**
- The red-orange line runs from her cell deeper in to where she gets her gear.
- Ambush 1 is at 37.5, 52.9: the 3 Legionnaires, after the gear.
- The line runs back to her cell, then on down the corridors and out of the doorway, ending just outside in Felwood (35.5, 59.0).
- Tell me any stretch where she walks off the line.

## Q-54: Dousing the Flames of Protection, pins only

With Dousing the Flames of Protection in your log and a brazier still lit (Malice or Suffering), look at the cave map inside Shadow Hold (or open it from its pin).

**Pass:** a pin on each brazier still lit, at the same spot as before, and no pink shaded patch round it. Other quests' areas (Forces of Jaedenar, say) are still shaded. With the cave closed, the quest sits at the doorway instead (Q-55).

## Q-55: Shadow Hold's quests wait at the doorway

Have Dousing the Flames of Protection, A Strange Red Key, Rescue From Jaedenar, Ulathek the Traitor or Lord Banehollow in your log (any one will do). Stand outside Shadow Hold, in Jaedenar.

1. Look at Felwood's map, and hover the quest's pin at the doorway.
2. Follow the arrow.
3. Open the cave from its pin, then close it with the X.
4. Walk in, then back out.

**Pass:**
1. With the cave closed, there's one pin per quest at Shadow Hold's doorway (35.4, 58.4). Its tooltip starts "Inside Shadow Hold (open its map to see where)". Nothing is shaded inside the cave, and Arko'narin and Lord Banehollow wait at the doorway too.
2. The arrow heads for the doorway, with "(in Shadow Hold)" after the name.
3. With the cave opened from its pin, the pins jump to where they really are; the X puts them back at the doorway.
4. Inside, the arrow heads for the real spot. Back outside, everything is at the doorway again.
5. Forces of Jaedenar's Guardians out in the ruins stay where they were, shaded.

## Q-56: the same in Blizzard's caves

Any you pass: Kobold Candles or Gold Dust Exchange (Fargodeep Mine, Elwynn), The Troll Cave (Frostmane Hovel, Dun Morogh), Vile Familiars (Burning Blade Coven, Durotar), Deviate Hides (Nalpak, on the Wailing Caverns ledge), Bodley's quests (Blackrock Mountain).

**Pass:**
- Outside, the quest's spots inside the cave are one pin at its doorway, and the arrow heads there. Its spots outside the cave keep their pins and shading.
- Inside, or with the cave opened from its pin, the real spots show.
- Dungeons are as before: their entrances, their maps, the Dungeon Journal.

## M-E-11: Shrine of the Deceiver's cave map

Felwood: its way in is at about 39.1, 59.4, beside Shadow Hold's mouth.

1. Walk in, then come out.
2. Open it from its pin on Felwood's big map.

**Pass:**
- Inside, its own cave map comes up, drawn where the cave is: a round room with alcoves round it, and a corridor up to the way in.
- Shadow Hold's map doesn't come up in the Shrine, nor the Shrine's in Shadow Hold.
- Its pin stands at its own way in, not under Shadow Hold's (fixed: your recorded Shadow Hold entrance had counted for the Shrine too).
- Outside: Felwood's normal map.

## Q-58: The Videre Elixir's notes and goto button

Horde. Have The Videre Elixir from Donova Snowden (Winterspring), and go to Gregan Brewspewer in Feralas (45.1, 25.6).

1. Take Gregan's Evoroot quest, before buying any Bait.
2. Buy Bait from Gregan.
3. Get the Evoroot from Miblon Snarltooth, then hand it in to Gregan.

**Pass:**
- Both quests' lines in the tracker carry a note. Hovering shows the whole how-to.
- No goto button on either line until the Bait is in your bags.
- With the Bait, both lines have one, and it sets the goto on the Evoroot (44.6, 10.6).
- The elixir's line loses the button once the Evoroot is in your bags.
- The Bait has the tracker's item button.
- The map still marks the elixir on Gregan.

## M-E-14: Irontree Cavern's cave map

Felwood, Irontree Woods: the way in is at about 56.3, 17.4 (from the cave's model; nobody has stood there yet). Have Cleansing Felwood in your log if you can.

1. Walk in, then come out.
2. Open it from its pin on Felwood's big map.

**Pass:**
- Inside, its cave map comes up, drawn where the cave is.
- The pin is on the way in. If it isn't, tell me where the way in really is.
- Cleansing Felwood's Blood Amber waits at the way in while you're outside, and shows where it really is inside.
- Outside: Felwood's normal map.

## M-E-13: a built cave's pin closes it

On the big map:

1. Open Shadow Hold from its pin, then click its pin again.
2. The same with the Shrine of the Deceiver.
3. Open Maraudon from its pin (Desolace).

**Pass:**
- Shadow Hold's and the Shrine's pins stay on the map while open. Hovering one says "Click to close the cave's map", and a click closes the cave like the X.
- Maraudon's pin steps aside while its map is open, as before.

## M-E-12: cave pins at the way in

With the Caves filter on, look at Elwynn Forest (Fargodeep, Jasperlode, Echo Ridge), the Barrens (Wailing Caverns) and Westfall (Jangolode, Gold Coast).

**Pass:** each cave's pin is at its way in, not in the middle of the cave. Tell me any that's on the wrong opening, or off by more than a few yards.

## D-75: Black Guard Swordsmith (new boss)

1. Open the Dungeon Journal on **Stratholme (Service Gate)** and look at **Bosses**.
2. If you can, have **Corruption** (Seril Scourgebane, Everlook; Master Swordsmiths) in your log.
3. If you're in a run: touch the **Blacksmithing Plans** on the ground to the right of the stairs up to Baroness Anastari's ziggurat, then kill him.

**Pass:**
- He's listed as optional, with "Level 61-62 - 5 items": Black Guard Skullcap, Plague Defiled Buckler, Swordsmith Mitts, Bottom Half of Advanced Armorsmithing: Volume III and Insignia of the Black Guard.
- Under his name: how he's summoned, "No mechanics: a plain melee fight", and what the Armorsmithing half and the Insignia are for.
- **Abilities (1): Dazed**, with its text. (Wowhead lists it four times: four versions of the same daze, shown once.)
- With Corruption in your log: "Needed for: Corruption" on his card. Corruption is listed under Stratholme (Service Gate) and not under Stratholme (Main Gate).
- In a run, killing him ticks him off in the run window.

## D-76: Dungeon mode's Fast order and the arrow

This is the fix for the Lua errors you saw (`QuestRouting.lua:595`), which fired on every arrow update.

1. Type `/aatlas errors clear`.
2. Turn on Dungeon mode for a dungeon with quests still to gather (Lower Blackrock Spire, say) and click **Fast**, with a quest to pick up first in its order.
3. Walk about for a few minutes, picking quests up and turning them in as the order says.
4. Type `/aatlas errors`.

**Pass:**
- The arrow points at the order's first stop it has a place for ("Pick up: <giver>"), and moves on down the order as you go.
- A pickup with no known place is passed over; the tracker still lists it.
- `/aatlas errors` shows no QuestRouting.lua error.

## D-77: Duke Hydraxis's quests hidden

Horde.

1. Open the Dungeon Journal on **Lower Blackrock Spire**, then **Upper Blackrock Spire**. Turn on Dungeon mode on each, with **Fast** on.
2. Open Azshara's big map at Duke Hydraxis (79.3, 73.7).

**Pass:**
- No Poisoned Water, Stormers and Rumblers, Eye of the Emberseer or any other of Duke Hydraxis's quests: not in either journal list, not in the Fast order.
- No "!" on Duke Hydraxis.
- The rest of both lists is as before.

## D-78: Quests to gather, only what you can get

1. Open the Dungeon Journal on a dungeon whose quests are partly above your level (Sunken Temple below level 45, say). Look at the **Overview** and **Quests** tabs.
2. Open Blackrock Depths before you're Friendly with the Thorium Brotherhood.
3. Open a dungeon with a profession quest you can't take (Dire Maul).

**Pass:**
- **Quests to gather** lists only quests you can get. None for another race, class, faction or profession, and no red "Why:" lines.
- The ones that only need a higher level are at the bottom, greyed, lowest level first. Each title ends "- needs level nn".
- Below them, greyed, the ones that need reputation (Favor Amongst the Brotherhood in Blackrock Depths). The title ends "- needs <standing> with Thorium Brotherhood", plus "and level nn" if you're too low as well. "Reputation" on the right. Under the name: "You're <your standing> n/m with Thorium Brotherhood". This line stays when the card is folded.
- Not a Blacksmith: no Fiery Plate Gauntlets (Lower Blackrock Spire) or The Demon Forge (Upper Blackrock Spire), not even greyed.
- On a Tauren or Troll: no The Wrath of Rath'mael (Ruins of Lordaeron).
- No other class's Just Compensation, Saving the Best for Last or Anthion's Parting Words.
- The "n of m in your log" line at the top counts only what's listed.
- With Dungeon mode on Blackrock Depths, the tracker header's tooltip says how many "need more reputation".
- On the Enemies tab, no boss says "Needed for" a quest you can't get.

## D-79: A Broken Trap under Dire Maul only

1. Open the Dungeon Journal on Lower Blackrock Spire, then Upper Blackrock Spire.
2. Open it on Dire Maul (East, West and North).
3. If you have A Broken Trap in your log, look at it on the tracker.

**Pass:**
- A Broken Trap isn't listed under either Blackrock Spire.
- It is listed under the Dire Maul wings.
- On the tracker its Thorium Widget line says "made by Engineers, or the Auction House", with no map spot.
- The Darkmoon Faire's Thorium Widget turn-ins aren't on Blackrock Spire's lists either.

## D-80: Ahn'Qiraj hidden

1. On a level 60, open the Dungeon Journal on Sunken Temple, then Uldaman.
2. Open Silithus' big map: Cenarion Hold and the Ahn'Qiraj gates.
3. Open Tanaris' big map at the Caverns of Time (Anachronos).

**Pass:**
- No Eranikus, Tyrant of the Dream in Sunken Temple's lists, and no Dirge's Kickin' Chimaerok Chops in Uldaman's, not even greyed.
- No "!" for What Tomorrow Brings or the rest of the Scepter chain, for the class cloaks, rings and weapons at Cenarion Hold, or for Brood of Nozdormu's ring quests.
- The War Effort turn-ins in the capitals ("The Horde Needs Copper Bars!" and the like) and Silithus' other quests show as before.

## D-81: Operative Bijou under Turn in inside

1. On a Horde character, level 55 or more, pick up Operative Bijou (Lexlort, Kargath).
2. Open the Dungeon Journal on Lower Blackrock Spire, Quests tab.
3. Turn Dungeon mode on for Lower Blackrock Spire, with Fast on.
4. Go into Lower Blackrock Spire to Bijou.

**Pass:**
- Operative Bijou is under **Turn in inside Lower Blackrock Spire**, once (not twice), not under Leads to, with "Turn in inside" on the right.
- Opened, its card says "at Bijou - leads to Bijou's Reconnaissance Report in Lower Blackrock Spire - step 1 of 3", and lists the chain's steps.
- The "n to gather" at the top doesn't count it.
- On the tracker it's under "Turn in inside Lower Blackrock Spire", outside and still once you're inside.
- The Fast order has no "Turn in Operative Bijou" stop.
- Once you hand it in, Bijou's Belongings shows under **Inside Lower Blackrock Spire**.

## D-82: Seal of Ascension under Pick up inside

1. On a character below level 57, open the Dungeon Journal on Lower Blackrock Spire.
2. Open Blackrock Depths before you're Friendly with the Thorium Brotherhood.
3. Open a Dire Maul wing.

**Pass:**
- Seal of Ascension is under **Pick up inside Lower Blackrock Spire**, greyed, at the bottom of that section, its title ending "- needs level 57". It's not in Quests to gather.
- Favor Amongst the Brotherhood (Lokhtos, inside Blackrock Depths) is under Pick up inside too, greyed, "- needs ... with Thorium Brotherhood".
- Dire Maul's Gordok quests are the same.

## D-83: The Chromatic armour is The Matron Protectorate's card

1. On a character below level 57, open the Dungeon Journal on Lower Blackrock Spire, Quests tab.
2. Open it on Upper Blackrock Spire.
3. Open it on Stratholme.

**Pass:**
- Lower Blackrock Spire doesn't list Breastplate of the Chromatic Flight or Legplates of the Chromatic Defier.
- Upper Blackrock Spire has one card for both, under **Pick up inside Upper Blackrock Spire**: **The Matron Protectorate**, greyed, "- needs level 57". Folded, it still says "Awbee - leads to Breastplate of the Chromatic Flight and Legplates of the Chromatic Defier". Opened, it lists the chain to both.
- The summary's "n later" counts that card once.
- No other quest changed: Egg Collection and The Darkstone Tablet (Upper), and in Stratholme Menethil's Gift, Cap of the Scarlet Savant, Leggings of Arcana and Breastplate of Bloodthirst each have their own card, greyed, under their own names.

## D-84: Urok Doomhowl says In your log until it's done

1. Horde, 55+: pick up Urok Doomhowl, but don't get Omokk's Head yet.
2. Open the Dungeon Journal on Lower Blackrock Spire, Quests tab.
3. Get the head, so the quest is ready.

**Pass:**
- Before step 3: Urok Doomhowl is under **Inside Lower Blackrock Spire**, "In your log" on the right, not "Turn in inside".
- After step 3: it's under **Turn in inside Lower Blackrock Spire**, "Turn in inside" on the right.

## D-85: The Tier 0.5 chain only on its own page

1. Open the Dungeon Journal on Lower and Upper Blackrock Spire, Blackrock Depths, each Dire Maul wing, Scholomance and both Stratholme gates, Quests tab.
2. Open the Tier 0.5 chain page.

**Pass:**
- None of the dungeons lists a Tier 0.5 quest, on any class or level. That means no:
  - Final Preparations, Return to Bodley, Mea Culpa, Lord Valthalak
  - Just Compensation, An Earnest Proposition, Anthion's Parting Words
  - The Left or Right Piece of Lord Valthalak's Amulet
  - Three Kings of Flame, The Challenge
  - Saving the Best for Last
- The Tier 0.5 page still lists its Saving the Best for Last quests, and opening one shows the whole chain.

## D-86: Blackhand's Command hidden

1. On a 55+ character, open the Dungeon Journal on Upper Blackrock Spire, then Lower.
2. Look at the map by the Blackrock Spire entrance.

**Pass:** no Blackhand's Command in either journal, and no giver pin for it by the entrance.

## D-87: Mother's Milk is an inside quest

1. Horde, 55+: pick up Mother's Milk from Ragged John in Flame Crest.
2. Open the Dungeon Journal on Lower Blackrock Spire, Quests tab, and look at the tracker.

**Pass:**
- It's under **Inside Lower Blackrock Spire** in the journal and the tracker, not "Outside".
- Its tracker line says "let Mother Smolderweb poison you, then hurry to Ragged John". Hovering it adds: hearth to Kargath and fly to Flame Crest.
- A goto button on that line points the arrow at Ragged John.
- While it's not done, the arrow leads to the Blackrock Spire entrance.

## D-88: For The Horde! before the rest of its chain

1. Horde, 55-59: have Blood and Thunder, Warlord's Command and Eitrigg's Wisdom done, and For The Horde! in your log.
2. Open the Dungeon Journal on Upper Blackrock Spire. Turn on Dungeon mode for it, with Fast on.
3. Kill Rend and loot his head.
4. Hand For The Horde! in to Thrall.

**Pass:**
- Step 2: For The Horde! is under **Inside Upper Blackrock Spire**. The tracker has no Fast order stops for What the Wind Carries and the rest of the chain. With nothing else to pick up, the tracker is **Ready**.
- Step 3: For The Horde! is a turn-in to Thrall (Turn in elsewhere). There are still no chain stops.
- Step 4: the Fast order lists the steps from What the Wind Carries on to Blood of the Black Dragon Champion.

## D-89: Blackmaw Hold's Fast order

1. Horde, 55-59, no Blackmaw Hold quests started. Fly to Valormok. Open the Dungeon Journal on Blackmaw Hold, turn on Dungeon mode for it, with Fast on.
2. Follow the order to Ekkal and Ogtinc. Hand in The Legashi Threat and pick up Blackmaw Pouches.
3. Run Blackmaw Hold for the pouches, then hand Blackmaw Pouches in to Ekkal.

**Pass:**
- Step 1: the first stop is Beneath Nordrassil from Jediga, by the flight master. Claws That Rend (Ogtinc) comes while you're at Ekkal, not after Thunder Bluff.
- Step 2: the order says "Pick up Blackmaw Pouches". It never says to hand it in before the run, and never says to pick up a second Blackmaw Pouches. With Pouches in your log, Blackmaw Pouches is under **Inside Blackmaw Hold**.
- Step 3: handed in, it's gone from the order. (Report to Rageroar waits for Timbermaw Hold reputation, not for the Pouches: D-90.)

## D-90: Timbermaw Hold reputation, Feeding Time!, Pick up inside folds

1. Horde, 55-59, below Neutral with Timbermaw Hold, The Legashi Threat handed in. Open the Dungeon Journal on Blackmaw Hold, Dungeon mode on it, Fast on.
2. Hover the tracker's "Rep:" line.
3. Gain reputation with Timbermaw Hold (Blackmaw Pouches, or furbolg kills) and watch the line.
4. Click the "- Pick up inside Blackmaw Hold" heading, then click it again. Right-click it.

**Pass:**
- Step 1: the journal has Blackmaw Reclamation and The Twin Bears greyed at the bottom, "needs Neutral with Timbermaw Hold", with "You're Unfriendly .../3000 with Timbermaw Hold". The Fast order has no Report to Rageroar or The Twin Bears. The tracker has "Rep: Timbermaw Hold, Unfriendly .../3000", "needs Neutral" on the right. Feeding Time! is under **Pick up inside Blackmaw Hold**, not Quests to gather, and isn't in the Fast order; its line (click it) says near the end of Blackmaw Hold, and what drops Fel-Tainted Flesh.
- Step 2: the tooltip lists Report to Rageroar (for Blackmaw Reclamation) and The Twin Bears.
- Step 3: the numbers climb. At Neutral the "Rep:" line goes, and the Fast order has Report to Rageroar (Ekkal) and The Twin Bears (Lorekeeper Nok, Ursolan), and the quest givers have their "!".
- Step 4: the first click folds the section to its heading, "+"; the second opens it. Right-click opens the Dungeon Journal and doesn't fold it.

## D-91: Scourgestone turn-ins: one giver, nothing to pick up

1. Horde, 50+. Open the Dungeon Journal on Scholomance, Quests tab. Turn on Dungeon mode for it, with Fast on.
2. Open the Dungeon Journal on each Dire Maul wing.
3. Loot a few Invader's Scourgestones, then look at Scholomance's journal again.
4. Take the stones to Argent Officer Garush at The Bulwark and hand them in.

**Pass:**
- Step 1: Invader's and Corruptor's Scourgestones show once each, under **Collect inside Scholomance**, not Quests to gather. Each says "Nothing to pick up: hand the items in to Argent Officer Garush, as often as you like", with (Tirisfal Glades - The Bulwark) in the title and "Collect" on the right. The tracker and map have no Scourgestone pickup, and the Fast order has no stop for them. Without an Argent Dawn Commission, Garush's commission is the quest to pick up, at The Bulwark (not Light's Hope).
- Step 2: no Scourgestones in any Dire Maul wing.
- Step 3: the right side says how many stones are in your bags ("3 in bags").
- Step 4: Garush takes them and the quest completes right away. It stays under Collect. Nothing at Light's Hope Chapel offers them.
