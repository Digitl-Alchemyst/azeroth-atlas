# Azeroth Atlas 1.1.0: in-game test plan

Work through this in game before uploading 1.1.0 to CurseForge. Each test
says where to go, what to do and what you should see. Tick the box when it
passes. When something fails, note the test number and what you saw, and
send it with a screenshot. If Lua errors appear, send the text from
Settings > Debug > error log, or from `/aatlas errors`.

The automated tests (`python Tools/tests/run.py`, 808 checks) already pass.
This plan covers what only the real game can show: frames, textures,
secure buttons, chat, combat, real npcs and real loot rolls.

**Legend:** ☐ to do · ✔ pass · ✘ fail (write what you saw)

---

## 0. Before you start

| # | Step | Expected | |
|---|---|---|---|
| 0.1 | Deploy 1.1.0 (or unzip the release zip into `Interface\AddOns`). Log in. | No Lua error at login. `/aatlas` prints help. | ☐ |
| 0.2 | AddOns list at the character screen (or hover the addon in it). | Azeroth Atlas shows version **1.1.0**. | ☐ |
| 0.3 | Settings > Quests: find the **Dungeon Journal** section. | 11 checkboxes: Dungeon mode on entering, run panel, chat summary, share kills, two wanted-loot boxes, four rare boxes, "scan the open world too". All on. | ☐ |
| 0.4 | Settings > Map: the filter list. | Has **Rare Spawns** (on). Sliders include **Rare icons** and **Rare icon size**. | ☐ |
| 0.5 | Optional: install Podium (for section 7) and keep RareScanner (for section 9.10). | | ☐ |

Good characters to test with: one around level 17-25 (Wailing Caverns,
Shadowfang Keep, Blackfathom Deeps) and one at 45-55 (Maraudon, Sunken
Temple, Zul'Farrak). The Sunken Temple tests need a priest.

---

## 1. Quest Tracker title bar

| # | Step | Expected | |
|---|---|---|---|
| 1.1 | Look at the tracker's title bar. | Right to left: **X**, **−**, **skull**, **Journal**, **Auto**. No overlaps. | ☐ |
| 1.2 | Compare the **−** with the **X**. | Same size, same style (both red Blizzard panel buttons, or both the classic grey/gold ones), side by side. | ☐ |
| 1.3 | Hover the **−**. | Tooltip "Roll up". | ☐ |
| 1.4 | Click the **−**. | The tracker rolls up to its title bar. The button becomes a **+** (expand) in the same style. Tooltip says "Roll down". | ☐ |
| 1.5 | Click the **+**. | It rolls back down to its old height. | ☐ |
| 1.6 | `/reload` while rolled up. | Still rolled up, and the button still shows **+**. | ☐ |
| 1.7 | Make the tracker as narrow as it goes. | The title "Quest Tracker (n)" stops before **Auto** and doesn't run under the buttons. | ☐ |
| 1.8 | Click the skull, then Journal, then Auto. | Skull: Dungeon mode on/off. Journal: the Quest Journal opens. Auto: auto-track flips (text colour changes). | ☐ |
| 1.9 | Right-click the skull. | The Dungeon Journal opens. | ☐ |
| 1.10 | Click the **X**. | The tracker closes; the Quest Journal's **Tracker** button brings it back. | ☐ |

**If 1.2 fails** (the − is blank or a different style), say which: blank,
or the wrong style. There's a fallback to switch.

---

## 2. Dungeon Journal: opening and the dungeon list

| # | Step | Expected | |
|---|---|---|---|
| 2.1 | Open the Quest Journal; click the **Dungeon Journal** tab. | The tab opens with a dungeon drop-down, buttons and a page. | ☐ |
| 2.2 | `/aatlas dungeon`. | Opens the same tab. | ☐ |
| 2.3 | Open the drop-down. | Dungeons in level order, coloured by difficulty, each with its level range. Quest chains ("Chain: …") are listed too. | ☐ |
| 2.4 | Check what's hidden. | Grey dungeons, and ones whose quests are all too high, are hidden. **Show all** brings them back, greyed. | ☐ |
| 2.5 | Pick a chain from the drop-down. | Only the Overview and Quests tabs; the page shows the chain's steps. | ☐ |
| 2.6 | `/aatlas dungeon wailing` | Focuses Wailing Caverns; the tracker goes to Dungeon mode. | ☐ |
| 2.7 | `/aatlas dungeon off` | Tracker back to all quests. | ☐ |
| 2.8 | `/aatlas dungeon help` | Lists the dungeon commands. | ☐ |

---

## 3. Dungeon Journal: the five tabs

Pick a dungeon you have quests for (Wailing Caverns is ideal).

### 3a. Overview

| # | Step | Expected | |
|---|---|---|---|
| 3.1 | Overview tab. | Quests, then bosses, then loot highlights, in one page. | ☐ |
| 3.2 | Click a section header. | It folds and unfolds; this survives a `/reload`. | ☐ |

### 3b. Quests: sections and labels

| # | Step | Expected | |
|---|---|---|---|
| 3.3 | Quests tab. | Sections in this order (each only when it has rows): **Leads to \<dungeon\>**, **In your log**, **Quests to gather**, **Picked up inside \<dungeon\>**, **Done**. | ☐ |
| 3.4 | In **Quests to gather**, read a quest name. | After the name: **(Zone - Subzone)** in grey, for example "(The Barrens - The Crossroads)". | ☐ |
| 3.5 | Check 3-5 of those labels against the giver's real spot on the map. | The zone is right. The subzone is the area the giver stands in (or the nearest one). **Note any that are wrong**, with the quest name. | ☐ |
| 3.6 | A quest whose chain starts somewhere else ("first: …"). | The label is the location of the **first step's** giver. | ☐ |
| 3.7 | A dungeon with quests picked up inside (Wailing Caverns: Disciple of Naralex's quests; Maraudon, Sunken Temple, Blackrock Depths have several). | They're in **Picked up inside \<dungeon\>**, not in "Quests to gather". They have no (Zone - Subzone) label. | ☐ |
| 3.8 | A quest you can't get (wrong class / faction / missing reputation). | Under its name: **"Why: …"** in words (e.g. "needs Friendly with Cenarion Circle", "priests only", "needs quest X done first"). | ☐ |
| 3.9 | A quest too high for you. | Right side "Level nn". | ☐ |
| 3.10 | Priest, Sunken Temple: have **Of Coursers We Know** in your log. | **Cenarion Aid** isn't shown as done. A "Leads to Sunken Temple" section shows the step in your log with its objectives, "step a of b". Earlier finished steps fold into "N earlier quests of the chain done". | ☐ |

### 3c. Quests: clicks (same as the Quest Journal)

Do each one on **a quest in your log** and on **a quest not in your log**.

| # | Click | In your log | Not in your log | |
|---|---|---|---|---|
| 3.11 | Left-click | Quest text opens in the side panel; again closes it. | Same (preview from the catalog: "You can pick it up now" or "Not available: …"). | ☐ |
| 3.12 | Shift-click | Arrow routes to the quest; again stops. | Arrow routes to its giver (the first step's giver for a chain). | ☐ |
| 3.13 | Ctrl-click | Track / untrack; the tracker updates. | Chat says "\<quest\> isn't in your log - pick it up first." | ☐ |
| 3.14 | Right-click | The quest menu: Show quest text, Route here, Track, Link in chat, Copy Wowhead link, Share with group, Abandon. | The menu: Show quest text, Route to its giver, Link in chat, Copy Wowhead link, "Track (not in your log)" greyed out. | ☐ |
| 3.15 | Shift-right-click | A quest link in your chat box (with level / part if that's on). | Same, a clickable quest link. | ☐ |
| 3.16 | Menu > Copy Wowhead link | A box with `https://www.wowhead.com/classic/quest=…`, already selected. Ctrl+C copies. | Same. | ☐ |
| 3.17 | Menu > Share with group (in a group) | The game's quest share. | — | ☐ |
| 3.18 | Menu > Abandon | Asks first; Yes abandons. | — | ☐ |
| 3.19 | Send a link from 3.15 and click it in chat. | The game's quest tooltip opens. | | ☐ |

### 3d. Enemies

| # | Step | Expected | |
|---|---|---|---|
| 3.20 | Enemies tab. | Bosses with portraits, then rares, then **Trash mobs**. | ☐ |
| 3.21 | A dangerous mob (CC / heals / enrage). | A red **!** on its picture and coloured tags (CC, Heals, Enrages). Dangerous mobs listed first. | ☐ |
| 3.22 | Click a boss. | Its abilities and loot open and close **separately** (two folds). | ☐ |
| 3.23 | Click a trash mob. | Its abilities and loot open/close. | ☐ |
| 3.24 | Hover an ability. | Spell tooltip with its text and danger tag. Shift-click links the spell in chat. | ☐ |
| 3.25 | Mob portraits. | 3D-portrait faces (or a skull if your client can't draw them). Note which. | ☐ |

### 3e. Enemies: right-click mob menu (share / copy)

| # | Step | Expected | |
|---|---|---|---|
| 3.26 | Right-click a dangerous trash mob. | Menu titled with its name: **Share info in chat** (or "with the group" when grouped), **Put info in the chat box**, **Copy info**. | ☐ |
| 3.27 | **Copy info**. | A box with one line, e.g. "Deviate Shambler (level 18-19 elite) in Wailing Caverns - DANGER: Entangling Roots (CC); also: …". Ctrl+C copies it. Paste it somewhere to check. | ☐ |
| 3.28 | **Put info in the chat box**, solo. | The line is in your chat box, unsent. You choose where to send it. | ☐ |
| 3.29 | **Share info** while solo. | Same as 3.28. If the text is long, chat says the first line went in and Copy info has all of it. | ☐ |
| 3.30 | **Share info** in a party. | It's sent to party chat. A long one comes in several lines, each under 255 characters, none cut mid-word. | ☐ |
| 3.31 | Share info in an instance group (dungeon finder) and in a raid. | Goes to instance chat / raid chat. | ☐ |
| 3.32 | Right-click a boss (Enemies, Overview). | The same menu; the text says "boss" and lists its dangerous abilities. | ☐ |
| 3.33 | A mob with no known abilities. | The text ends "- no dangerous abilities known". | ☐ |

### 3f. Loot

| # | Step | Expected | |
|---|---|---|---|
| 3.34 | Loot tab. | Loot per boss, then **Trash mobs**; filter chips (slot, armour type, "wanted"). | ☐ |
| 3.35 | Hover an item. | The game's item tooltip, plus who drops it and the chance. | ☐ |
| 3.36 | **Shift-click** an item. | Its item link in your chat box; send it, click it. Real item link. | ☐ |
| 3.37 | **Ctrl-click** a piece of gear. | The dressing room opens with it on. | ☐ |
| 3.38 | **Right-click** an item. | Menu: Link in chat, Try it on (greyed for non-gear without a link), Want it / Stop wanting it, Copy Wowhead link. | ☐ |
| 3.39 | Menu > Copy Wowhead link. | `https://www.wowhead.com/classic/item=…`. | ☐ |
| 3.40 | Menu > Want it. | Its checkbox ticks, chat says you'll be told when it drops, the tracker lists it (section 6). | ☐ |
| 3.41 | Tick / untick the checkbox directly. | Same as 3.40 / undoes it. | ☐ |

### 3g. Runs

| # | Step | Expected | |
|---|---|---|---|
| 3.42 | Runs tab after at least one run. | Each run: date, time, deaths, XP, gold, bosses, loot won, and your Podium award (if Podium). | ☐ |
| 3.43 | Click a run. | It opens to its kills and drops. | ☐ |
| 3.44 | Shift-right-click a run. | Deleted. | ☐ |

---

## 4. Tracker Dungeon mode (outside)

| # | Step | Expected | |
|---|---|---|---|
| 4.1 | Focus a dungeon you have quests to gather for; click the skull. | Header "\<Dungeon\> - Gathering". Rows **! \<quest\> (Zone - Subzone)** with a distance on the right, nearest first. | ☐ |
| 4.2 | Quests picked up inside the dungeon. | Under their own header **Picked up inside \<dungeon\> (n)**, after the outside ones, with no distance and no location. | ☐ |
| 4.3 | Click a pickup row. | Arrow routes to its giver; again stops. The row is highlighted while routed. | ☐ |
| 4.4 | **Ctrl-click** a pickup row. | Its quest text opens in the side panel. | ☐ |
| 4.5 | **Right-click** a pickup row. | The not-in-log quest menu (as 3.14). | ☐ |
| 4.6 | **Shift-right-click** a pickup row. | A quest link in your chat box. | ☐ |
| 4.7 | More pickups than fit. | "+N more to pick up (Dungeon Journal)"; click opens the journal. | ☐ |
| 4.8 | Shift-click the header. | Ready on/off by hand ("(manual)" shown). | ☐ |
| 4.9 | Pick everything up. | Switches to Ready by itself; an "Entrance: \<dungeon\>" row with distance; click routes there. | ☐ |
| 4.10 | Quests in your log for the dungeon. | Shown as normal tracker quests with objectives; their normal clicks still work (click route, right-click menu, Shift-click untrack, Shift-right-click link). | ☐ |

---

## 5. Inside a dungeon: run tracker and rares

| # | Step | Expected | |
|---|---|---|---|
| 5.1 | Enter the dungeon. | The tracker switches to Dungeon mode for it (if on in Settings). | ☐ |
| 5.2 | Before any kill. | A **Rares (n)** section already lists the dungeon's rares, each **not seen**. | ☐ |
| 5.3 | Kill some trash, then a boss. | The run row appears (time, XP, gold, deaths, trash). The boss gets a tick and a drop count. | ☐ |
| 5.4 | Hover a living boss / a dead boss. | Loot table / what dropped, who won, Need/Greed and rolls. | ☐ |
| 5.5 | Right-click a boss row. | The mob menu (share / put in chat / copy). | ☐ |
| 5.6 | Kill the last boss. | Chat prints the run summary (time, deaths, trash, XP, gold). | ☐ |
| 5.7 | The dungeon map. | Downed bosses greyed with a tick. | ☐ |
| 5.8 | Die, run back in. | Same run continues; no new alerts for rares already told. | ☐ |

---

## 6. Wanted loot

| # | Step | Expected | |
|---|---|---|---|
| 6.1 | Want 2 items from a dungeon (Loot tab). | Tracker: **Wanted loot (2)**, each with icon, quality colour, boss name. | ☐ |
| 6.2 | Kill that boss. | The row says "(down)" after the boss name. | ☐ |
| 6.3 | Shift-click a wanted row. | Its link in chat. Ctrl-click: dressing room. | ☐ |
| 6.4 | Right-click a wanted row. | The item menu; **Stop wanting it** removes the row. | ☐ |
| 6.5 | Left-click a wanted row / the header. | The journal's Loot tab. | ☐ |
| 6.6 | A wanted item drops in a group roll. | Raid-warning sound, a chat line, a raid-warning message, and the group sees "Rolling Need on \[item\] - it's on my list." Popup "this item dropped you want" with icon, name, time left, **Need / Greed / Pass**. | ☐ |
| 6.7 | Click **Need** on the popup. | You roll Need (the game's roll frame agrees). Popup closes. | ☐ |
| 6.8 | You win it. | It leaves the wanted list. | ☐ |
| 6.9 | A wanted item in a corpse you loot solo. | Sound and chat line. | ☐ |
| 6.10 | Untick "tell the group" in Settings. | No party message in 6.6. Untick sound: no sound. | ☐ |
| 6.11 | The "Rolling Need" message inside an instance. | It's sent. If the game blocks it, nothing breaks (no Lua error); note it. | ☐ |

---

## 7. Podium (optional)

| # | Step | Expected | |
|---|---|---|---|
| 7.1 | With Podium, finish a dungeon until Podium shows its awards. | Within a few seconds, the run on the Runs tab shows your award. | ☐ |
| 7.2 | Hover the run. | Every player's award, with stat. | ☐ |
| 7.3 | Do 6+ runs. | All runs keep their awards (Podium itself keeps 5). | ☐ |
| 7.4 | Without Podium installed. | No errors; Runs tab just has no awards. | ☐ |

---

## 8. Rares inside dungeons

Rares don't spawn every time; repeat runs or test where one is known to be
up. Wailing Caverns: **Deviate Faerie Dragon**. Razorfen Kraul: **Razorfen
Spearhide**. Gnomeregan / Shadowfang have others in the journal's Enemies.

| # | Step | Expected | |
|---|---|---|---|
| 8.1 | Come within nameplate range of a rare (nameplates on). | Chat: "Rare nearby: \<name\> - click the window to target it." Raid-warning text and a sound. A window "Rare nearby!" with its 3D model, name, level, danger tags, item count. | ☐ |
| 8.2 | Tracker Rares section. | That rare shows **nearby** (green). | ☐ |
| 8.3 | Click the window. | You target that rare (`/targetexact`). | ☐ |
| 8.4 | Hover the window. | Its boss tooltip (abilities, loot). | ☐ |
| 8.5 | Shift-drag the window. | It moves. | ☐ |
| 8.6 | Right-click the window. | It closes. | ☐ |
| 8.7 | Walk away from it. | After a few seconds the tracker shows **seen** (yellow). | ☐ |
| 8.8 | Kill it. | Tracker: tick + drop count. The window closes by itself. Kill counts as a rare, not as trash. | ☐ |
| 8.9 | Spot a rare **while in combat**. | Chat/sound come at once ("the target window opens after the fight"). The window opens right after combat ends. | ☐ |
| 8.10 | Spot it by **mouseover** or **target** only (nameplates off). | Same alert. | ☐ |
| 8.11 | A rare the journal didn't list but the game calls rare (silver dragon on its portrait). | It's alerted, then shows in the Rares list with "(learned)". Next run it's listed from the start. | ☐ |
| 8.12 | Same rare seen twice in one run. | Alerted once. | ☐ |
| 8.13 | Click a **seen** rare in the tracker. | The target window reopens. Click a **not seen** one: journal Enemies tab. | ☐ |
| 8.14 | Turn off "Rares: pop up a window". | Alert only, no window. Turn off "alert": nothing (but still tracked). | ☐ |

---

## 9. Rares in the open world

Known rares (from QuestieDB). Elwynn Forest: **Thuros Lightfingers**,
**Narg the Taskmaster**, **Morgaine the Sly**, **Gruff Swiftbite**,
**Fedfennel**. Westfall, Barrens, Stonetalon (**Sergeant Brashclaw**,
**Vultros** in Westfall) and every other zone have some; the map shows them.

| # | Step | Expected | |
|---|---|---|---|
| 9.1 | Get near a world rare. | Same alert and window as 8.1, with "Rare" / "Rare Elite" in the sub line. | ☐ |
| 9.2 | Click the window. | Targets it. | ☐ |
| 9.3 | Hover the window. | Level, status ("Nearby now"), loot with chances; wanted items starred. | ☐ |
| 9.4 | Kill it. | The window closes; its map star turns grey ("Killed n min ago"). | ☐ |
| 9.5 | Leave and come back within 5 minutes. | No second alert. After more than 5 minutes out of sight: alerted again. | ☐ |
| 9.6 | A friendly npc marked rare (event npc). | No alert. | ☐ |
| 9.7 | A rare not in the data (Forever-only, silver dragon portrait). | Alerted; becomes a learned rare; a star appears on the map where you saw it ("You saw it here"). | ☐ |
| 9.8 | The minimap rare skull/star (vignette), if your client shows one. | Alert even before the nameplate is up. | ☐ |
| 9.9 | Settings: untick "scan the open world too". | No world alerts; dungeon ones still work. | ☐ |
| 9.10 | With RareScanner also running. | Both windows show. Expected; turn ours off in Settings if you prefer RareScanner's. Note anything else odd. | ☐ |
| 9.11 | `/reload` after killing a rare. | Its map star is still grey with the right "killed … ago". | ☐ |

---

## 10. Rare spawns on the map

| # | Step | Expected | |
|---|---|---|---|
| 10.1 | Open the big map in Elwynn Forest. | Rare stars (silver = rare, gold = rare elite) where the rares spawn. | ☐ |
| 10.2 | Zoom out to the continent. | Only your current zone's stars. Zoom in on a neighbouring zone: its stars appear. | ☐ |
| 10.3 | Hover a star. | Name, "Level n Rare/Rare Elite", last seen / killed, loot (quality colours, slot, chance), coordinates, "click: waypoint here", "Right-click: share or copy its info". | ☐ |
| 10.4 | Click a star. | A waypoint "\<name\> (rare)" there; the arrow points to it. | ☐ |
| 10.5 | Right-click a star. | Menu: Share info, Put info in the chat box, Copy info, **Waypoint here**. Copy info includes where it spawns and its top drops. | ☐ |
| 10.6 | A rare nearby right now. | Its star pulses green. Seen in the last half hour: yellow glow. Killed: grey. | ☐ |
| 10.7 | Right-click the map (not a star). | The map menu has **Rare spawns: shown (click to hide)**. Click it: stars vanish; menu now says hidden. Click again: back. | ☐ |
| 10.8 | Menu sliders **Rare icons** and **Rare icon size**. | Opacity and size change live; values survive `/reload`. | ☐ |
| 10.9 | Filter menu **Rare Spawns** and Settings > Map. | Same on/off, in sync with 10.7. | ☐ |
| 10.10 | The minimap window. | Stars show there too (same layer), at the right spots. | ☐ |
| 10.11 | Check spawn accuracy for 3-4 rares you know. | Stars sit where the rare really spawns / patrols. Note any badly off. | ☐ |
| 10.12 | Inside a dungeon. | No world stars on the dungeon map. | ☐ |
| 10.13 | Performance: pan and zoom the big map in a zone with many rares. | No stutter compared to before. | ☐ |
| 10.14 | If stars show as skulls instead of stars. | Note it: your client lacks the rare atlas (fallback is fine). | ☐ |

---

## 11. Quest Journal tab (regression)

Nothing here should have changed.

| # | Step | Expected | |
|---|---|---|---|
| 11.1 | Quest Journal tab: click / Shift-click / Ctrl-click / right-click / Shift-right-click a quest. | Text / route / track / menu / link, as in 1.0.1. | ☐ |
| 11.2 | Party view, search, debug mode. | As before. | ☐ |
| 11.3 | Tracker in Quests mode: click / Shift-click / right-click / Shift-right-click. | Route / untrack / menu / link, as before. | ☐ |
| 11.4 | Map right-click menu: goto, waypoint, clear goto, all older sliders. | As before. | ☐ |

---

## 12. Earlier 1.1.0 changes (quick checks)

These went in after 1.0.1 and are also in this release.

| # | Area | Check | |
|---|---|---|---|
| 12.1 | Cave and mine maps | Walk into a cave (e.g. Fargodeep Mine): its own map shows; portals marked. A cave with no map: no blank map. | ☐ |
| 12.2 | Battleground maps | Enter a battleground: map shows, you and your group drawn. | ☐ |
| 12.3 | Maraudon / Alcaz Prison | Quest spots and areas on the dungeon maps; Rot and Regret routes in. | ☐ |
| 12.4 | Quest data collector | Settings > Quests > Quest data: recording on; the export in Settings > Debug (or `/aatlas export`) works. | ☐ |
| 12.5 | Debug mode | Settings > Debug: pick a zone, simulate quests; pins appear; stop simulating clears them. | ☐ |
| 12.6 | GatherMate2 import | Settings > Map > Import from GatherMate2: adds nodes on top of the shipped ones. | ☐ |
| 12.7 | Party progress | In a group, quest tooltips show members' progress. | ☐ |
| 12.8 | Drop rates | Tracker objectives show drop rates (not on sure drops). | ☐ |
| 12.9 | Error log | `/aatlas errors` shows saved errors (should be none from this test run). | ☐ |

---

## 13. Errors and wrap-up

| # | Step | Expected | |
|---|---|---|---|
| 13.1 | After the whole run: `/aatlas errors`. | No Azeroth Atlas errors. Copy any you see. | ☐ |
| 13.2 | Taint check: after combat with the rare window shown, use action bars, open/close bags and the world map. | No "Azeroth Atlas has been blocked from an action" message. | ☐ |
| 13.3 | `/reload` with everything open. | Windows come back where they were; no errors. | ☐ |

**Send back:** the numbers of anything ✘, with what you saw, plus
screenshots of 1.1 (title bar), 3.4 (zone labels), 8.1 (rare window) and
10.1 (map stars).
