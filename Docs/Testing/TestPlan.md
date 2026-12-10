# Azeroth Atlas: test plan

2026-12-03. Build 1.1.1 plus everything under "Unreleased" in `CHANGELOG.md`.

What's still to check in game, and nothing else: a test is removed from this file once it passes. It replaced the 11 old test docs in this folder. How each part works: the [architecture guide](../ARCHITECTURE.md).

## How to use it

| Section | What's in it | When |
| --- | --- | --- |
| [1. Quick sweep](#1-quick-sweep) | Things you use every day | One normal play session ticks most of it |
| [2. Focused tests](#2-focused-tests) | Need a particular place, quest or action | When you're in the right place |
| [3. Situational](#3-situational) | Need a group, a friend, a battleground, a priest, a rare, another addon or a particular quest | When the chance comes |
| [4. Changes since the last plan](#4-changes-since-the-last-plan) | Every 1.1.1 and Unreleased change, and the test that covers it | Reference |
| [5. Decisions waiting for you](#5-decisions-waiting-for-you) | Questions only you can answer | Any time |

- **Results:** tell me the ID and what happened. A pass is deleted from this file; a fail gets ✘ and what you saw; ☐ is still to do.
- **IDs** follow the [architecture pages](../ARCHITECTURE.md):

  | ID | Area |
  | --- | --- |
  | C | Core |
  | S | Settings and style |
  | M-E | Map engine |
  | M-L | Map layers |
  | M-W | Map window and big map |
  | M-C | What's on the map |
  | N | Navigation |
  | Q | Quests |
  | D | Dungeons |
  | R | Recording and debug |

- **Before you start:** run `npm run deploy` so the game folder has the current build, then **restart the game fully once**. `Quest/Data/QuestDBSteps.lua`, `Quest/Data/QuestDBDungeons.lua`, `Map/QuestLink.lua`, `Map/Data/GatherOther.lua`, `Map/Data/CaveMapsBuilt.lua`, `Map/Data/CaveDoors.lua` and the cave art in `Gfx/Caves` are new since 1.1.1, and `/reload` doesn't load new files. After that, `/reload` is enough.
- **Lua errors:** turn them on with `/console scriptErrors 1`, or use BugSack. A red error counts as a fail for the step you were on. At the end of each session, run `/aatlas errors`.
- **Quest problems:** `/aatlas quest dump <questID>`, and paste the lines. Every quest's data now comes from one built database: I check your lines against `python Tools/quest_db/build.py --why <questID>`, which names the source of each part (import, hand fix and its reason, recordings), and a fix goes into `Tools/quest_db/fixes`, not the game's files.
- **Automated tests:** `python Tools/tests/run.py` runs 1,950 checks, and all pass. They cover logic and data, the quest database's build (every hand fix, recording and Dungeon Journal list), plus static checks on the code for stray globals, typos, broken lookups and the map's quest hand-off. This plan covers what only the game can show: frames, textures, real events, combat, chat and other players.

---

## 1. Quick sweep

Play normally with the map, the tracker and the arrow on screen, and tick what you see along the way.

### The map

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-L-02 | Zoom out until you see the whole continent | Every zone's art, stitched together, with yours a little brighter and the continent backdrop around them. No flat or wrong-coloured patches. | ☐ |
| M-L-03 | Zoom slowly in and out a few times, through the point where the zone art appears | No flicker, no layer jumping on top of another, and nothing left behind. | ☐ |
| M-L-04 | Settings > Map > Layers & icons: turn Base, Art Map, Terrain, City and Dungeon off and back on, one at a time. Then run `/aatlas hidebase`, `/aatlas hideart` and `/aatlas hideterrain` | Each switch hides only its own layer and brings it back. The slash commands and the switches agree. | ☐ |
| M-C-01 | Open a capital city | Mailboxes, the innkeeper, banker, auctioneer, flight master, your class's trainers and the profession trainers. They show as proper pins: no black boxes, no blank squares. | ☐ |
| M-C-02 | Hover each kind | "Mailbox", "Innkeeper", "Banker", "Auctioneer", "Mining Trainer" and so on. The flight master gives the flight point's name. | ☐ |
| M-C-03 | Out in a zone, look at zone exits, dungeon entrances, flight masters and spirit healers | All show, none blank. A zone exit names where it goes ("Mulgore", "Boat to Menethil Harbor"). An entrance names its dungeon. Spirit healers sit at graveyards. | ☐ |
| M-C-04 | Gather in a zone with nodes | One icon per node (no doubles), each on its dark square. Far-off nodes are dimmer. You're happy with the default look at 100%. | ☐ |
| M-C-05 | Zoom in on a zone | Subzone names (Goldshire, Northshire Valley) fade in, and fade out as you zoom back out. Layers & icons > Subzone names turns them off. | ☐ |
| M-C-06 | Big map > Filters: turn each row off and back on | Each row hides only its own kind and brings it back, nothing stays stuck, and your choices survive `/reload`. Settings > Map > Layers & icons has the same switches, and they stay in step. See the row list below. | ☐ |

The Filters rows (M-C-06):

- Herbs, Ore & Fishing, Treasure, Other Gathering, Rare Spawns
- Flight Masters, Innkeepers, Mailboxes, Auctioneers, Bankers
- Dungeon/Raid Entrances, Caves, Zone Transitions
- Boats, Zeppelins, Portals, Trams, Other faction's travel (this one starts off)
- Guard Directions, Spirit Healers, Other addons' pins (big map)
- Class Trainers, Profession Trainers
- Quest Givers, Quest Objectives, Quest Turn-ins

### Quests and the arrow

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| Q-01 | Look at the tracker's title bar | Right to left: X, −, skull, Journal, Auto. In Dungeon mode a **Fast** button appears left of Auto. The − matches the X in size and style. | ☐ |
| Q-02 | Click −, then +. Then `/reload` while it's rolled up | − rolls the tracker up to its title bar, and the button becomes +. + rolls it down to its old height. After `/reload` it's still rolled up. | ☐ |
| Q-03 | Make the tracker as narrow as it goes, in Quests mode and in Dungeon mode | The title stops before Auto, or before Fast in Dungeon mode, and never runs under the buttons. | ☐ |
| Q-04 | Click the skull, Journal and Auto. Right-click the skull. Click X | The skull turns Dungeon mode on or off. Journal opens the Quest Journal. Auto turns green or grey. Right-clicking the skull opens the Dungeon Journal. X closes the tracker, and the Quest Journal's **Tracker** button brings it back. | ☐ |
| Q-05 | Resize the tracker and the Quest Journal, grabbing the grip a little away from its corner | No jump: the corner follows the cursor. | ☐ |
| Q-06 | In the tracker, on a quest: click, Shift-click, right-click, Shift-right-click. Then click a zone heading | Click routes the arrow to it, and clicking again stops. Shift-click stops tracking it. Right-click opens its menu. Shift-right-click puts its link in chat. A zone heading folds. | ☐ |
| Q-07 | In the Quest Journal, on a quest: click, Shift-click, Ctrl-click, right-click, Shift-right-click | Quest text, route, track or untrack, menu, link. | ☐ |
| Q-08 | Hover a quest in the Quest Journal, then one of its objectives | Its pins grow and glow, its areas are shaded strongly, and the rest fades. Move the mouse off and the map is back to normal at once. Hovering an objective lights only that objective. | ☐ |
| Q-09 | Read the tracker's objectives | Drop rates on items that don't always drop, and none on sure drops. A Sampling of Putrescence (Felwood) shows Bear Organs (64%) and Wolf Organs (53%), and The Theradric Crystal Carving (Maraudon) 78%, all from recordings. A "~" rate from your own looting shows only on an item with no rate at all, after 5 corpses of the mobs that drop it. | ☐ |
| Q-10 | In a city, look at the quest givers | Givers of repeatable quests (cloth donations, Darkmoon Faire) show a blue "?", and their tooltip says "(repeatable)". PvP quests and reputation turn-ins don't show. | ☐ |
| Q-11 | Have a quest with a usable item | A button beside the tracker, which follows the tracker when you drag or resize it. The "nearest quest item" key binding (set it in the game's Key Bindings) uses the item of the nearest tracked quest. | ☐ |
| Q-51 | First login after the full restart: watch chat and `/aatlas errors`, then use the tracker, the Quest Journal and the map as usual for a few minutes | No Lua error. Quests, givers, turn-ins, objective spots and areas, chain parts and dungeon flags are where they were before the update: the quest data is now built offline, but what it says hasn't changed. Anything that moved, tell me with `/aatlas quest dump <questID>`. | ☐ |
| N-01 | Route a quest (click it in the tracker) | The arrow points at it, with its name, the step and the distance. The map shows a trail. Blizzard's own quest marker points at the same quest. | ☐ |
| N-02 | Leave Auto on while you quest | The arrow takes the closest tracked quest and doesn't flick between two. | ☐ |

---

## 2. Focused tests

### 2.1 Settings and style

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| S-03 | Settings > General > Style | A Minimap Theme row and a Big Map Theme row, each holding the window skins and the 15 map themes. Then 11 icon rows: Trail Arrow, Goto Marker, Quest Turn-In Icon, Quest Giver Icon, Quest Objective Icon, Quest Arrow, Dungeon Entrance Icon, Zone Transition Icon, Flight Master Icon, Spirit Healer Icon, Player Marker. Every swatch shows a colour preview or real icon art; none is blank. The page scrolls. | ☐ |
| S-04 | Minimap Theme: pick Blackout, Glass, Class Color, then Faction | A window skin restyles every window at once: Settings, the map, the tracker and the Quest Journal. Class Color tints the border in your class's colour; Faction makes it blue or red. A map theme picked in this row styles only the map window. | ☐ |
| S-05 | Pick a different option in each icon row | The map changes within a few seconds: the trail arrow on an active goto, the goto marker, quest turn-in, giver and objective pins, the quest arrow, entrances, zone exits, flight masters and spirit healers. Player Marker: a dot replaces the arrow, and picking an arrow again makes it turn with you. | ☐ |
| S-06 | Look at each row after picking, then `/reload` | One gold-edged swatch per row. After `/reload` every choice is still selected and still shown. | ☐ |
| S-07 | On a character that has never opened Style | Every default icon renders; none is blank. | ☐ |
| S-08 | Settings > Quests: change one switch on each page (Quest Tracker, Arrow, Quest Journal, Quest text, Progress & group) | Each change takes effect without a `/reload`. | ☐ |

### 2.2 Map engine

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-E-05 | Walk into a cave that has its own map (Fargodeep Mine, Elwynn Forest), then into one that doesn't | The first shows the cave's map, with its portals marked. The second keeps the zone map: never a blank one. | ☐ |
| M-E-06 | Turn on the Caves filter. On the big map, click a cave pin | A pin at each cave with its own map. Clicking opens the cave's map, fitted to the window. Maraudon and Blackrock Mountain offer a menu instead. An X in the top-right corner goes back to what was up before, at the same zoom and spot. | ☐ |
| M-E-07 | Walk into a cave and out again, standing 3 seconds on each side. Then try `/aatlas cave`, `/aatlas cave exit` and `/aatlas cave forget` | The cave mouth is saved and drawn with the cave-mouth icon. `cave` lists the known mouths, `cave exit` marks one where you stand, and `cave forget` clears this cave's. | ☐ |
| M-E-10 | Walk into Shadow Hold (Jaedenar, Felwood; its doorway is at 35.4, 58.4) and on down to Arko'narin's cell. Then stand in Jaedenar's ruins above it (outside). Open the cave from its pin and close it with the X | Inside, from the doorway on, the cave's map comes up by itself and your arrow moves along its corridors. Arko'narin, the Blood Red Key's drop pins and the escort route are where you find them. The key's orange shading covers the cave's rooms and corridors, not the rock round them. Outside, above it: Felwood's normal map. The X goes back to what was up before. | ☐ |
| M-E-11 | Felwood: walk into the Shrine of the Deceiver (its way in is at about 39.1, 59.4, beside Shadow Hold's mouth). Come out. Then open it from its pin on Felwood's big map | Inside, its own cave map comes up (a round room with alcoves round it, and a corridor up to the way in), drawn where the cave is. Shadow Hold's map doesn't come up there, nor the Shrine's in Shadow Hold. Its pin stands at its way in. Outside: Felwood's normal map. | ☐ |
| M-E-14 | Felwood, Irontree Woods: walk into Irontree Cavern (its way in at about 56.3, 17.4), with Cleansing Felwood in your log if you can. Come out, then open it from its pin | Inside, its cave map comes up, drawn where the cave is. Tell me where its way in really is, if the pin isn't on it. Cleansing Felwood's Blood Amber waits at the way in outside, and shows where it is inside. Outside: Felwood's normal map. | ☐ |
| M-E-13 | On the big map, open Shadow Hold from its pin, then click its pin again. The same with the Shrine of the Deceiver. Then open Maraudon from its pin (Desolace) | Shadow Hold's and the Shrine's pins stay on the map while open, hovering says "Click to close the cave's map", and a click closes the cave like the X. Maraudon's pin steps aside while its map is open, as before. | ☐ |
| M-E-12 | Look at the cave pins on a few zone maps (Caves filter on): Elwynn Forest (Fargodeep, Jasperlode, Echo Ridge), the Barrens (Wailing Caverns), Westfall (Jangolode, Gold Coast) | Each cave's pin is at its way in, not in the middle of the cave. Tell me any that's on the wrong opening or off by more than a few yards. | ☐ |
| M-E-08 | Leave the big map on the Azeroth view, then on a continent, for a few minutes. Pan and zoom in a zone with many rares and nodes | No frame-rate drop compared with a zone view. | ☐ |

### 2.3 Map layers

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-L-05 | Cross to the other continent (boat, zeppelin or portal) with the map zoomed out | The new continent's backdrop and zone art, with nothing left over from the old one. | ☐ |
| M-L-06 | Zephras Isle, zoomed out | Its zones show, with no error. Blank space past its zones is a known gap. | ☐ |
| M-L-07 | In a zone you haven't fully explored, drag Unexplored areas in the map menu | It starts at 35%. At 0% unexplored parts are black; at 100% they look explored. Settings > Map controls has the same slider. `/reload` keeps the value. | ☐ |
| M-L-08 | Zoom out on Hillsbrad Foothills, then on Elwynn Forest or Durotar | Their revealed areas (Tarren Mill, Southshore, Durnholde Keep, ...) sit in the right places, on top of the backdrop. A zone without revealed art shows only the backdrop, with no error. | ☐ |
| M-L-09 | Show a quest whose area lies on a city or dungeon map. For example: dock the Quest Journal on the big map, open Dungeons > Maraudon, and hover a Maraudon quest. Then zone out and in, `/reload`, and repeat a few times | The shaded area always draws over the city or dungeon art, never under it (a level of its own since 2026-12-03). | ☐ |
| M-L-10 | Find a spot where several icons overlap, such as a city's bank and mailbox, or a quest giver beside a trainer | All of them show and can be hovered. Which one is on top can vary. | ☐ |
| M-L-11 | Turn on Find Herbs, Find Minerals or Find Fish with the map open near nodes. Pan and zoom. Turn tracking off. Then close the map while it's on | A round radar showing the game's own blips, the right size and in the right place. It follows pan and zoom, with no square edge or border. It goes when tracking ends or the map closes, and Blizzard's minimap (if you show it) is back to normal. | ☐ |
| M-L-12 | Same as M-L-11, but watch the layering | The green sweep is above the map's icons and below your own marker. The title-bar and zoom buttons stay visible and clickable. The sweep turns round the middle at every zoom. | ☐ |

### 2.4 Map window and big map

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-W-07 | Hover each toolbar button. Open Continents, then click the map or press Escape | Each button has a tooltip. The menu closes. | ☐ |
| M-W-08 | Close the big map with its close button | It closes with no error. M opens it again. | ☐ |
| M-W-09 | Continents > Azeroth, then Kalimdor, Eastern Kingdoms, Zephras Isle | Azeroth: every continent fits, the title reads "Azeroth (you: your zone)", and My Map turns bronze. Each continent fills the window with its zones, with nothing left from the previous one. | ☐ |
| M-W-10 | Open Zones while on Eastern Kingdoms. Pick a zone, then a city | Zones in columns, cities marked "(city)", level ranges in colour, and a green ">" on the one on show. Each pick fills the window. | ☐ |
| M-W-11 | Dungeons > The Deadmines, then several more, including WoW Forever ones | The Deadmines: its floor map with the floor bar, and the floors switch. Every other dungeon either draws or says "No map to show for ..." and goes back to your map; note any that do neither. A one-level dungeon has no floor bar. | ☐ |
| M-W-12 | While browsing another zone, walk around. Then click My Map | The map stays put while the Player coordinates change. My Map takes you back to your position at your old zoom, following you again. | ☐ |
| M-W-13 | Browse another zone, then press M, or close the map | Back on My Map. Decided on 2026-11-17. | ☐ |
| M-W-14 | Read the footer. Point at a spot you know, such as Whizzbuzz's dock in the Riverglades (79.4, 52.7). Move off the map. On a continent view, cross zone borders | Player x, y is within 0.1 of another coordinate addon. Cursor matches the spot, and shows "--" off the map. On a continent view the Cursor numbers belong to the zone under the cursor. | ☐ |
| M-W-15 | Point at zones above, at and below your level, then at Stranglethorn Vale. Open a dungeon map | The label gives the zone's name and level range: red above your level, orange in range, green or grey below. Stranglethorn adds the fishing skill. No label on a dungeon map. | ☐ |
| M-W-16 | Settings > Map > Map controls > Big map: turn coordinates off, then the zone label, then both on | Each part goes and comes back. | ☐ |
| M-W-17 | Click Filters on the big map toolbar, then click it again | The menu opens under the button, lined up with its left edge, and the second click closes it. | ☐ |
| M-W-18 | Click Quests on the toolbar with room to the map's right. Make the map full-screen and click Quests again. Then: click Quests, press M, close the map, drag the map, press L | It docks against the map's right edge at full height. Full-screen: inside the top-right corner. Clicking Quests again closes it. M or closing the map closes it too, and dragging the map takes it along. Afterwards L opens it at its own saved place and size. | ☐ |
| M-W-19 | Style > Big Map Theme: try several. Press M to shrink and grow the map. `/reload`. Open the toolbar menus and browse | Each theme applies at once, and the small map wears the Minimap Theme. `/reload` keeps the theme. The menus take its colours. My Map's bronze shows over every theme. | ☐ |
| M-W-20 | Go through the themes one by one (table below) | Each looks as described. | ☐ |
| M-W-21 | Settings > Map controls > Mouse clicks: set Ctrl + left click to "Set the goto here". Put "Add a waypoint here", "Zoom in", "Switch small / big map" and "Open the Quest Journal" on other clicks, including middle and buttons 4 and 5 | Every click starts as "Nothing", and each job works on its click. Plain left drag and plain right-click are unchanged. | ☐ |
| M-W-22 | Open the big map, then pull a mob. Open the Quest Journal, pull a mob. Finish the fight. Turn off each Map controls > In combat switch. Resize the map during combat | In combat the map shrinks and the Journal closes, and both come back afterwards. Each switch stops its part. Resizing in combat works, with no "blocked" error. | ☐ |
| M-W-23 | On the big map, hover and click a zone-exit arrow, a boat, a zeppelin, a portal and a tram. Click one whose destination is already on show. Try the same on the small map | The tooltip says "Click to open (zone)", the click opens the other end, and My Map turns bronze. A destination already on show: nothing happens, no error. Small map: no "Click to open" line, and clicks do nothing. | ☐ |
| M-W-24 | On the big map, hover and click a dungeon entrance (The Deadmines), then Blackrock Mountain, then Ahn'Qiraj, then an entrance with no map | "Click to open its map", then the floor map with the floor bar. Blackrock Mountain: one icon, "Click to pick a map", and a list of five. Ahn'Qiraj: a list of two. An entrance with no map has no "Click to" line, and clicking does nothing. | ☐ |
| M-W-25 | Switch between continent, zone and dungeon views several times, clicking travel icons on the way | No errors, and My Map always brings you home. | ☐ |
| M-W-26 | On the map, with quests in your log: hover, click and right-click a quest pin; watch the objective areas and the route trail; click Quests on the big map toolbar, then pull a mob with it open; inside a dungeon, hover a boss (journal lines, a tick on killed ones); right-click a rare star; set a waypoint and check the closest one | All as before. The map now asks for quest parts through one declared hand-off (`Map/QuestLink.lua`); a part it can't get would leave that feature blank, so look for anything missing. | ☐ |

The themes, for M-W-20:

| Theme | Look for | |
| --- | --- | --- |
| A window skin (e.g. Modern Dark) | No theming: your window skin's frame, dark toolbar buttons with gold text | ☐ |
| Classic | Near-black title bar and footer, muted gold button edges, black frame edge | ☐ |
| Warm | Dark brown bars, bronze edges | ☐ |
| Charcoal | Cool slate-grey bars, blue-grey edges | ☐ |
| Class colour | A dark wash of your class colour; edges and button text in it. Try two classes | ☐ |
| Pink, Alliance, Horde, Purple, Teal, Green | A dark wash of that colour; edges and text in it | ☐ |
| Rainbow | A dark rainbow across the title bar and the coordinates bar, still full width after a resize | ☐ |
| Blizzard | The game's gold border on the window's edges; rock texture in the title bar and footer | ☐ |
| Glass | See-through background, a thin bright rim, a faint sheen across the top | ☐ |
| Handheld | A charcoal console round the map: D-pad, A and B, red power light, speaker holes, "AZEROTH ATLAS · POCKET MAP". The buttons are only drawn | ☐ |
| Retro TV | Wood casing, dark bezel, a side panel with knobs, grille and power light; scanlines and glare. Pins under the effects can still be hovered and clicked | ☐ |

### 2.5 What's on the map

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-C-07 | Look at a capital's portal room or the Dark Portal. Turn off Filters > Portals | Portals have their own icon, and the tooltip names where they go. The filter hides only portals. | ☐ |
| M-C-08 | Stormwind or Ironforge, then Eastern Kingdoms zoomed out. Turn off Filters > Trams | A tram icon at the Deeprun Tram, also on the continent view. The filter hides the trams. | ☐ |
| M-C-09 | Look at a zeppelin tower (Grom'gol, Orgrimmar, Undercity) and a dock (Booty Bay, Menethil Harbor, Ratchet). Try the Boats and Zeppelins filters | A zeppelin icon at the towers and a boat icon at the docks. Each filter hides only its own kind. | ☐ |
| M-C-10 | Filters > Other faction's travel: check it starts off, look at the other faction's port, turn it on, then `/reload` | Off: the other faction's boats, zeppelins, portals and trams are hidden; neutral ones (Booty Bay to Ratchet) still show. On: they appear, with a red "Alliance only" or "Horde only" line. Flight masters stay yours and neutral. The setting survives `/reload`. | ☐ |
| M-C-11 | View Eastern Kingdoms, then Azeroth, and hover icons. Compare with a zone view. Turn Filters > Dungeon/Raid Entrances off and on | Dungeon entrances and travel icons from every zone, in the right places: The Deadmines in Westfall, Scarlet Monastery in Tirisfal Glades; Menethil Harbor, Booty Bay, Grom'gol. Hovering names them. Mailboxes, inns and banks show on zone views only. The filter works on these views too. Note whether flight masters show on the wide views, and where. | ☐ |
| M-C-12 | Style > Flight Master Icon: pick "Taxi nodes by faction", then "Tracking icon" | By faction: blue for Alliance, red for Horde, yellow for neutral (Booty Bay, Gadgetzan). Tracking icon: the same icon on every flight master. Either way, only yours and neutral ones show. | ☐ |
| M-C-13 | Look at the zone-exit arrows round Elwynn Forest, then in a few zones, including a Forever one | Each points out of the zone towards where it leads: Westfall west, Redridge east, Stormwind north. Note any wrong one, with the zone and spot. | ☐ |
| M-C-14 | Look for spirit healers in three or four zones. Turn off Filters > Spirit Healers | They sit at the graveyards, with an icon (not blank). The filter hides them. | ☐ |
| M-C-15 | Ask a city guard for directions | A flag on the map where the guard points, with a sensible tooltip. If nothing ever appears, see [Decisions](#5-decisions-waiting-for-you). | ☐ |
| M-C-16 | Gather a herb or vein, and the same node again later. Open a chest, then a door or quest object. Log in on another character | An icon appears at once, with "You gathered here" in its tooltip. The same node doesn't get a second icon. The chest is recorded; the door isn't. Your other character sees them too. | ☐ |
| M-C-17 | Settings > Map > Gathering: click Clear herb (N), then mining, then treasure, then other. Untick "Record the herbs, ore, treasure and other nodes you gather" and gather | Only your recorded nodes go; the shipped ones stay. With recording off, nothing is added. | ☐ |
| M-C-18 | Settings > Map > Gathering > Import from GatherMate2: with GatherMate2 off; then on; then off again with a `/reload`. Then click Remove import | With it off: a message, no error. With it on: counts of herbs, ore, treasure and other nodes. Switched off again: the nodes stay, with no GatherMate2 popup. Remove import: "Using the map's built-in gathering data", and the map still shows every node (they're built in now). | ☐ |
| M-C-25 | Settings > Map > Gathering: untick "Show on the map" under each group in turn, then tick it again. Repeat from the map's right-click menu (Gathering column) and the big map's Filters | Each switch hides only its own group: herbs, ore and fishing pools; chests, footlockers and clams; dirt piles, sprouts and Blood of Heroes. The three places stay in step, and survive `/reload`. | ☐ |
| M-C-26 | Move each group's Icons, Icon size and Backdrop sliders, on the Gathering page and in the right-click menu's Gathering column | Only that group's icons change. The page and the menu show the same values. `/reload` keeps them. | ☐ |
| M-C-27 | First login after the update: look at treasure and herbs you know, then Un'Goro Crater, then the Shen'dralas Spectral Iron you recorded | Treasure and Other look as gathering did before (their sliders start from the old ones). Un'Goro's dirt piles and Bloodpetal Sprouts show, under Other. The Spectral Iron Deposits show with an iron icon and their name, for a character with Mining. | ☐ |
| M-C-28 | On a character without Herbalism, Mining or Fishing, then one with only one of them | No herbs, ore or pools without the profession; only the one it has. Treasure and Other show for both. | ☐ |
| M-C-19 | Settings > Map > Navigation > Movement trail: turn it on and walk. Move its three sliders. Stand still | Red-orange dots behind you. The sliders change spacing, count and lifetime. Old dots fade away. | ☐ |
| M-C-20 | With Questie, HandyNotes or GatherMate2 running, open the big map. Turn off Filters > Other addons' pins (big map). Open Alt+M | Their icons show on our big map, and the filter hides them. Blizzard's map still has them, and they work there. | ☐ |
| M-C-31 | With TomTom running and its quest waypoint on, have a quest ready to turn in (Taking Back Silithus: Windcaller Proudhorn, Cenarion Hold, 51.1, 38.3). Look at the big map there, and hover the spot. Then untick Settings > Map > Navigation > TomTom "... but not its automatic quest waypoint" and look again | By default TomTom's "Turn in: ..." dot isn't on our map at all; our turn-in pin is, with our tooltip ("Ready to turn in", "Turn in: Windcaller Proudhorn"). With it allowed: our pin on top of TomTom's dot, hover still ours. Other addons' pins still show above the map art and quest areas. | ☐ |
| M-C-21 | Open the big map in Elwynn Forest. Zoom out to the continent, then zoom in on a neighbouring zone | Stars where rares spawn: silver for rare, gold for rare elite. On the continent only your zone's stars; the neighbour's appear as you zoom in. | ☐ |
| M-C-22 | Hover a rare star, click it, right-click it | Hover: name, "Level n Rare" or "Rare Elite", last seen or killed, loot with quality, slot and chance, coordinates and the click hints. Click: a waypoint "(name) (rare)" and the arrow on it. Right-click: Share info, Put info in the chat box, Copy info (with the spawn spots and top drops), Waypoint here. | ☐ |
| M-C-23 | Right-click the map (not a star) and click "Rare spawns: shown (click to hide)". Then use the Rare Spawns filter and its Settings switch | All three hide and show the stars, and stay in step. | ☐ |
| M-C-24 | Check the small map, a dungeon map, and 3 or 4 rares you know | Stars show on the small map too, and none on dungeon maps. They sit where those rares really spawn. Stars shown as skulls mean your client lacks the rare art: fine, just note it. | ☐ |

### 2.6 Navigation

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| N-03 | Try `/way 50 50 Test`, `/way Elwynn Forest 42 65 Goldshire`, `/way list`, `/cway`, `/wayb`. Walk onto a waypoint. Then `/way reset all` | A pin in the middle of your zone, with the arrow on it; one in Elwynn; a list; the arrow on the closest; one where you stand. Arriving clears a waypoint and moves the arrow to the closest one left. Reset clears them all. | ☐ |
| N-04 | Use Questie's "set waypoint" (or any addon that uses TomTom) | The waypoint lands on our map and arrow. | ☐ |
| N-05 | Settings > Map > Navigation: untick "Act as TomTom", then `/reload` | `/way` isn't ours any more. `/aatlas way` still works. | ☐ |
| N-06 | Open a flight master's map once. Set a goto in a far zone on the same continent, then one across the sea, then one a short walk away. Then untick "Travel routes" | Far: the arrow and trail go to a flight master first, with a caption such as "Fly to ..., then ...". Across the sea: through the right boat, zeppelin or portal. Close by: straight there. With travel routes off: straight at the target. | ☐ |
| N-07 | Take a flight. Land. Take the same flight again. Untick "Follow your flight" and fly | In the air the arrow points where you'll land and counts down. Landing returns it to your goto or quest. The second estimate is closer to the real time. With the option off, the arrow is left alone. | ☐ |
| N-08 | Settings > Quests > Arrow: turn on degrees off course and "Click the arrow to target who you're heading to". Move the size and X/Y sliders, `/reload`, then drag the arrow | A degrees line under the arrow. Clicking the arrow targets the NPC you're heading to, both in and out of combat. The sliders move and resize it live, and the values stick after `/reload`. Dragging the arrow moves the sliders. | ☐ |
| N-09 | Die outside a battleground, release, and open the map | A tombstone at your corpse: not a flag and not a Lumber Mill icon (this is the third try). A yards label and a red trail from you, alongside any goto. All gone when you resurrect. If the icon is still wrong, describe exactly what shows. | ☐ |
| N-10 | Check the arrow's order: die with a goto set; fly with a goto set; set a goto with a quest routed | The arrow always follows the highest one active: corpse, then flight, then a tracked player (needs a group, N-13), then goto or waypoint, then the quest. | ☐ |
| N-11 | With Auto on and two quests nearby, make progress on one. Then wait 3 minutes | The arrow stays on the one you're doing, even if the other is a bit closer. After 3 minutes without progress it's nearest-first again. | ☐ |
| N-12 | Track a zone-wide quest (Tanaris Field Sampling, Gahz'ridian) alongside others | It has no pin and no distance. Auto never routes to it while another tracked quest has somewhere to go. | ☐ |

### 2.7 Quests

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| Q-12 | In the Quest Journal, hover each of these in turn: a quest ready to turn in; an untracked quest; any quest with objective pins (Filters) or quest areas turned off; a quest on another continent; a quest with spots in several places; a tick box, then a zone heading. Then dock the Journal on a crowded map and run the mouse quickly up and down. Finally, close the Journal with its key while hovering | Ready: its turn-in pin grows with a gold glow. Untracked: its pins and areas show only while hovered. Pins or areas off: the hovered quest still shows. Other continent: the tooltip ends "Not on the map on show". Several spots: its numbered badges and dotted line stay bright. The tick box lights the quest; the zone heading doesn't. The hovered quest is always easy to pick out, with no stutter and no errors. Closing the Journal puts the map back to normal. | ☐ |
| Q-13 | Search the Quest Journal for part of a name, a zone, and an objective word ("wolf"). Search with a zone folded. Clear the box (or press Escape). Search in the Party view | Only matches show, with "N of M match". Zones and objective words match too. Folded zones show their matches. Clearing brings back the full list. | ☐ |
| Q-14 | Click a quest, then another, then the panel's X. Reopen it, then close the Journal | A panel beside the Journal (left of it if there's no room on the right): title, level, zone, chain part, ID, progress, objectives, description, rewards, and who in your group has it. It follows your clicks, with the row highlighted. Both X and closing the Journal close it. | ☐ |
| Q-15 | Settings > Quests > Quest text: Parchment off, Dark mode on, then the text size slider. Then untick "Show quest text in a panel beside the Quest Journal" | Dark background with white text; dimmed; the size changes live. With the panel off, the text opens under the quest. | ☐ |
| Q-16 | Look at a chain quest. Turn on Settings > Quests > Quest Journal > Show quest IDs. Then untick "Show which part of a chain a quest is" | "(part 2/4)" after its title in the Journal and the tracker, and "Part 2 of 4 in a chain" in its tooltip. IDs ("#1234") appear in both at once, with no reload. Unticking removes the part from both. | ☐ |
| Q-17 | Look at quests whose chain leads to a dungeon. Then untick "Flag quest chains that lead to a dungeon" | A chain icon on them, and no other dungeon flag. Unticking removes the icons. | ☐ |
| Q-18 | Shift-right-click a quest in the Journal and in the tracker, with and without a chat box open. Send it and click it. Then untick "Quest links in chat say the level and chain part" | The link, then "(level 12, part 2/4)", going into the open chat box if there is one. Clicking it opens the game's quest tooltip. With the option off, just the link. | ☐ |
| Q-19 | Right-click a quest > Copy Wowhead link | A box with `https://www.wowhead.com/classic/quest=...`, already selected. Ctrl+C copies it. | ☐ |
| Q-20 | Untrack a quest, then progress it. Turn on "Stop tracking a quest once it's ready to hand in" and finish a quest | The first is tracked again. The finished one leaves the tracker. | ☐ |
| Q-21 | Finish a quest's last objective. Settings > Quests > Progress & group > Sound: pick each of the 8, use Play, pick random, pick No sound. Take a quest that's complete at once | The chime plays. Each sound plays when picked, and Play replays it. Random varies; No sound is silent. A quest complete on pickup plays nothing. | ☐ |
| Q-22 | Hover a mob a quest needs killed, a quest item in your bags, the NPC who takes one of your quests, and a mob the game already lists. Then untick "Quest progress on mob and item tooltips" | "Quest: [level] title" and its line ("Kobold Vermin slain: 4/10"). The item's line. "Hand in here" in green when done, or "Hands in here (not done yet)". No quest listed twice. With the option off, nothing is added. | ☐ |
| Q-23 | Hover a mob that drops a quest's item, where we placed the drop by hand: an ooze in Felwood (A Sample of Slime...), or a Maraudine centaur (Khan Hratha's quest) | A line saying it drops the item, for which quest. | ☐ |
| Q-24 | Have a quest with a time limit | The time left after its title, "(1:52:07)" in yellow, turning red in the last 5 minutes. | ☐ |
| Q-25 | Settings > Quests > Quest Journal > Quest pins on the map: PvP quests, reputation turn-ins | Both start off. Turned on, those quests show in cities. Inside a battleground its PvP quests always show. Quests already in your log aren't affected. | ☐ |
| Q-26 | Twice Misplaced Trust (97332): take it from Wharfmaster Lozgil in Booty Bay. Look at Booty Bay, route the quest, view the Riverglades, then hand it in to Wharfmaster Whizzbuzz | It's ready to turn in at once, with no turn-in pin at Lozgil. The caption reads "Turn in: Wharfmaster Whizzbuzz", and the arrow points towards the Riverglades. A turn-in pin sits at 79.4, 52.7. After the hand-in, his own quests show his name. A different ready quest still shows its turn-in pin. | ☐ |
| Q-27 | With a daily quest in your log, or one done today | A blue line at the top of the Journal: "Dailies: N done today, N in your log, reset in ...". If Forever has no dailies, it never shows, and that's fine. | ☐ |
| Q-28 | Look at a quest area where several patches overlap | Overlapping patches don't get darker. | ☐ |
| Q-55 | Felwood, outside Shadow Hold, with Dousing the Flames of Protection (or A Strange Red Key, Rescue From Jaedenar, Ulathek the Traitor, Lord Banehollow) in your log. Look at Felwood's map and follow the arrow. Open the cave from its pin, close it. Walk in, walk out | Cave closed: one pin per quest at Shadow Hold's doorway (35.4, 58.4), its tooltip starting "Inside Shadow Hold (open its map to see where)"; no shading inside the cave; Arko'narin and Lord Banehollow's pins at the doorway too. The arrow heads for the doorway, "(in Shadow Hold)" after the name. Cave opened from its pin: the pins jump to where they are inside. Walking in: the cave opens and the arrow heads for the real spot. Walking out: all back at the doorway. Forces of Jaedenar's Guardians outside stay where they were, shaded. | ☐ |
| Q-56 | The same with Blizzard's caves: Kobold Candles or Gold Dust Exchange (Fargodeep Mine, Elwynn), The Troll Cave (Frostmane Hovel, Dun Morogh), Vile Familiars (Burning Blade Coven, Durotar), Deviate Hides (Nalpak on the Wailing Caverns ledge), Bodley's quests (Blackrock Mountain) | Outside, the spots inside the cave are one pin at its doorway and the arrow heads there; the quest's spots outside the cave keep their pins and shading. Inside, or with the cave opened from its pin: the real spots. Dungeons are as before: their entrances, maps and the Dungeon Journal. | ☐ |

### 2.8 Dungeons

Wailing Caverns is a good place to start (levels 17 to 25). Maraudon and Zul'Farrak suit levels 45 to 55.

**Settings and the journal**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-01 | Settings > Dungeons: open each of its five pages (Dungeon Journal, Dungeon mode, Dungeon Run window, Loot & rares, Dungeon maps), hovering the switches | Each page has its switches, with tips. "Open the Dungeon Journal", "Show it now" and "Put it back in place" act at once. "Delete every run", "Reset the current run" and "Clear the wanted loot list" ask for a second click. | ☐ |
| D-02 | Quest Journal > Dungeon Journal tab. Then `/aatlas dungeon` | The tab opens, with a dungeon drop-down, buttons and a page. The command opens it too. | ☐ |
| D-74 | Open the Dungeon Journal on Wailing Caverns, a Dire Maul wing, Sunken Temple, Blackrock Depths and a chain page (Onyxia Attunement). Look at the quests, their pickup lines and a chain, as Horde and as Alliance if you can | The same quests, pickup lines ("Pick up inside", FDJ's and Dungeon Questie's words) and chains as before: they now come ready-made from the quest database, checked identical offline for both factions. | ☐ |
| D-75 | Dungeon Journal > Stratholme (Service Gate), Bosses. Then, in a run, touch the Blacksmithing Plans to the right of the stairs up to her ziggurat and kill him | Black Guard Swordsmith is listed (optional), "Level 61-62 - 5 items": Black Guard Skullcap, Plague Defiled Buckler, Swordsmith Mitts, Bottom Half of Advanced Armorsmithing: Volume III, Insignia of the Black Guard. Under his name: how he's summoned, "No mechanics", what his quest drops are for. Abilities (1): Dazed. With Corruption (Seril Scourgebane, Everlook) in your log: "Needed for: Corruption" on his card, and Corruption listed under the Service Gate but not the Main Gate. His kill ticks him off in the run window. | ☐ |
| D-76 | `/aatlas errors clear`. Dungeon mode on a dungeon with quests still to gather (Lower Blackrock Spire, say), Fast on, a quest to pick up first in its order. Walk about for a few minutes, picking up and turning in as the order says, then `/aatlas errors` | The arrow points at the order's first stop it has a place for ("Pick up: <giver>"), and moves on down the order as you go. A pickup with no known place is passed over (the tracker still lists it). No QuestRouting.lua error. | ☐ |
| D-77 | Horde. Dungeon Journal on Lower and then Upper Blackrock Spire; Dungeon mode on each with Fast on. Then Azshara's big map at Duke Hydraxis (79.3, 73.7) | No Poisoned Water, Stormers and Rumblers, Eye of the Emberseer or any other of Duke Hydraxis's quests: not in either journal list, not in the Fast order, no "!" on him. The rest of both lists as before. | ☐ |
| D-78 | Dungeon Journal on a dungeon whose quests are partly above your level (Sunken Temple below 45, say), Overview and Quests tabs. Also Blackrock Depths before you're Friendly with the Thorium Brotherhood, and a dungeon with a profession quest you can't take (Dire Maul) | Quests to gather lists only quests you can get: none for another race, class, faction or profession, and no red "Why:" lines. The ones that only need a higher level are at the bottom, greyed, "Level nn" on the right, lowest level first. Their titles end "- needs level nn". Below them, greyed, the ones that need reputation (Favor Amongst the Brotherhood): the title ends "- needs <standing> with Thorium Brotherhood" ("and level nn" if you're too low too), "Reputation" on the right, and under it "You're <your standing> n/m with Thorium Brotherhood", also when the card is folded. Below level 58 and not a Blacksmith: no Fiery Plate Gauntlets (Lower Blackrock Spire) or The Demon Forge (Upper), greyed or not. A Tauren or Troll: no The Wrath of Rath'mael (Ruins of Lordaeron). No other class's Just Compensation, Saving the Best for Last or Anthion's Parting Words. "n of m in your log" counts only what's listed. The tracker header's tooltip says how many need more reputation. Bosses' "Needed for" names no quest you can't get. | ☐ |
| D-79 | Dungeon Journal on Lower and then Upper Blackrock Spire; then on Dire Maul (East, West, North). With A Broken Trap in your log, the tracker | A Broken Trap isn't under either Blackrock Spire. It's under the Dire Maul wings, and its Thorium Widget line on the tracker says "made by Engineers, or the Auction House" (no map spot for it). The Darkmoon Faire's Thorium Widget turn-ins aren't on Blackrock Spire's lists either. | ☐ |
| D-80 | Level 60. Dungeon Journal on Sunken Temple and Uldaman. Then Silithus' big map at Cenarion Hold and around the Ahn'Qiraj gates; Tanaris' Caverns of Time (Anachronos) | No Eranikus, Tyrant of the Dream in Sunken Temple's lists, no Dirge's Kickin' Chimaerok Chops in Uldaman's, not even greyed. No "!" for What Tomorrow Brings, the Scepter chain or the class cloaks, rings and weapons at Cenarion Hold, nor Brood of Nozdormu's ring quests. The War Effort turn-ins in the capitals and Silithus' other quests as before. | ☐ |
| D-81 | Horde, 55+. Pick up Operative Bijou (Lexlort, Kargath). Dungeon Journal on Lower Blackrock Spire, Quests tab; Dungeon mode on it, Fast on; then go in to Bijou | Operative Bijou is under "Turn in inside Lower Blackrock Spire", once, not "Leads to": "Turn in inside" on the right; opened, "at Bijou - leads to Bijou's Reconnaissance Report in Lower Blackrock Spire - step 1 of 3" and the chain's steps. "n to gather" doesn't count it. The tracker has it under "Turn in inside Lower Blackrock Spire", outside and still once inside. No "Turn in Operative Bijou" stop in the Fast order. Once handed in, Bijou's Belongings is under "Inside Lower Blackrock Spire". | ☐ |
| D-82 | Below 57 (55-56). Dungeon Journal on Lower Blackrock Spire; then Blackrock Depths before you're Friendly with the Thorium Brotherhood; then a Dire Maul wing | Seal of Ascension is under "Pick up inside Lower Blackrock Spire", greyed, last, "- needs level 57" in its title, and not in Quests to gather. The same for Favor Amongst the Brotherhood (Lokhtos, in Blackrock Depths: "- needs ... with Thorium Brotherhood") and Dire Maul's Gordok quests. | ☐ |
| D-83 | Below 57. Dungeon Journal on Lower, then Upper Blackrock Spire, Quests tab; then Stratholme | No Breastplate of the Chromatic Flight or Legplates of the Chromatic Defier under Lower. Under Upper, one card for both under "Pick up inside Upper Blackrock Spire": The Matron Protectorate, greyed, "- needs level 57", folded still saying "Awbee - leads to Breastplate of the Chromatic Flight and Legplates of the Chromatic Defier"; opened, the chain to both. "n later" counts it once. Every other quest is a card of its own as before: Egg Collection, The Darkstone Tablet (Upper); Menethil's Gift, Cap of the Scarlet Savant, Leggings of Arcana, Breastplate of Bloodthirst (Stratholme), greyed as themselves. | ☐ |
| D-84 | Horde, 55+, Urok Doomhowl in your log, Omokk's Head not yet. Dungeon Journal on Lower Blackrock Spire | Urok Doomhowl is under "Inside Lower Blackrock Spire" with "In your log" on the right, not "Turn in inside". Once it's ready: under "Turn in inside Lower Blackrock Spire", "Turn in inside". | ☐ |
| D-85 | Any level 50+. Dungeon Journal on Lower and Upper Blackrock Spire, Blackrock Depths, the Dire Maul wings, Scholomance, both Stratholme gates; then the Tier 0.5 chain page | No Tier 0.5 quest in any of the dungeons, at any level, any class: no Final Preparations, Return to Bodley, Just Compensation, Mea Culpa, An Earnest Proposition, Anthion's Parting Words, the Left or Right Piece of Lord Valthalak's Amulet, Three Kings of Flame, The Challenge, Saving the Best for Last. The Tier 0.5 page still has its quests and, opened, its chain. | ☐ |
| D-86 | 55+. Dungeon Journal on Upper and Lower Blackrock Spire; the map by the Blackrock Spire entrance | No Blackhand's Command anywhere: not in the journals, no giver pin by the entrance. | ☐ |
| D-87 | Horde, 55+. Pick up Mother's Milk (Ragged John, Flame Crest). Dungeon Journal on Lower Blackrock Spire; the tracker | Mother's Milk is under "Inside Lower Blackrock Spire" (journal and tracker), not Outside. Its line: "let Mother Smolderweb poison you, then hurry to Ragged John", hover: hearth to Kargath and fly to Flame Crest; a goto button points the arrow at Ragged John. The arrow goes to the Blackrock Spire entrance while it's undone. | ☐ |
| D-88 | Horde, 55-59, Blood and Thunder, Warlord's Command and Eitrigg's Wisdom done; For The Horde! in the log. Dungeon Journal on Upper Blackrock Spire, Dungeon mode on it, Fast on | Rend alive: For The Horde! under "Inside Upper Blackrock Spire"; no Fast order stops for What the Wind Carries and on; with nothing else to pick up, the tracker is Ready. With Rend's head: For The Horde! to turn in to Thrall (Turn in elsewhere), still no chain stops. Handed in: the Fast order has the steps from What the Wind Carries on to Blood of the Black Dragon Champion. | ☐ |
| D-89 | Horde, 55-59, Blackmaw Hold quests not started. Fly to Valormok; Dungeon Journal on Blackmaw Hold, Dungeon mode on it, Fast on. Then hand in The Legashi Threat and pick up Blackmaw Pouches | Landed: step 1 is Beneath Nordrassil from Jediga at Valormok; Claws That Rend is picked up at Ogtinc while you're at Ekkal, not after Thunder Bluff. After The Legashi Threat: the order has "Pick up Blackmaw Pouches" and no turn-in of it, no second Blackmaw Pouches, no Report to Rageroar. With Pouches in the log: Blackmaw Pouches is under Inside. (Report to Rageroar waits for Timbermaw Hold reputation: D-90.) | ☐ |
| D-90 | Horde, 55-59, below Neutral with Timbermaw Hold, The Legashi Threat handed in; Dungeon Journal on Blackmaw Hold, Dungeon mode, Fast on. Hover the tracker's "Rep:" line; gain Timbermaw reputation; click the "Pick up inside" heading twice, then right-click it | Blackmaw Reclamation and The Twin Bears greyed at the bottom of the journal, "needs Neutral with Timbermaw Hold", with where you stand; no Fast order stops for Report to Rageroar or The Twin Bears; the tracker's "Rep: Timbermaw Hold, Unfriendly .../3000", "needs Neutral", its tooltip listing both. Feeding Time! under Pick up inside (near the end, what drops Fel-Tainted Flesh), not in the Fast order. At Neutral the line goes and both are Fast order pickups. The heading folds to "+" and opens again; right-click opens the journal | ☐ |
| D-91 | Horde, 50+. Dungeon Journal on Scholomance, Quests tab; Dungeon mode on it; then the Dire Maul wings. Then talk to Argent Officer Garush (The Bulwark) | Scholomance: no Invader's or Corruptor's Scourgestones anywhere on its list (not under Collect inside, not under Quests to gather), and no Scourgestone pickup on the tracker or map, no Fast order stop. Dire Maul: no Scourgestones. Garush takes the stones and hands it in at once. Duke Nicholas Zverenhoff, at the old (small) Light's Hope Chapel, takes them too: hovering his turn-ins says "At the old Light's Hope Chapel, the small one, not the new Light's Hope."; nothing to pick up from him either. | ☐ |
| D-92 | Big map > Dungeons: Blackmaw Hold, each of its six levels; click the level arrows. Then Shaper's Terrace | Blackmaw Hold: a boss on every level (Impaan, Bonesnout and the Moontouched Wanderer; Withermaw; the Unbound Spirit; Elder Shaman Bloodmane; the Blackmaw Behemoth and Gortek the Apprentice, rare; Varrox Bleakhoof), the entrance on level 1, arrows that switch to the level they point at. Shaper's Terrace: ten bosses (Titanosaur to Nanaya) and the entrance. Note any pin far from where the boss really is. | ☐ |
| D-93 | Big map > Dungeons: Blackrock Spire, all nine levels; hover the new pins | Lower: Mor Grayhoof by Voone and Bannok Grimaxe (rare) by Vosh'gajin; the three Spirestone rares by Omokk; the Burning Felguard (rare) by Urok; Ghok Bashguud (rare) by Wyrmthalak. Upper, which had no pins: Goraluk Anvilcrack and Jed Runewatcher (rare); Pyroguard Emberseer and Solakar Flamewreath ("touch Father Flame"); Rend, Gyth, The Beast, Lord Valthalak and General Drakkisath. Gyth's pin is a guess (the arena's middle): note where he lands. | ☐ |
| D-94 | 55+, in turn with each in your log: Seal of Ascension, Warlord's Command (Horde), The Final Tablets, Lost Thunderbrew Recipe or Hurley Blackbreath, A Shred of Hope (Alliance), KILL ON SIGHT: Dark Iron Dwarves (Horde), The Rise of the Machines. Blackrock Spire's and Blackrock Depths' maps | Voone, Omokk and Wyrmthalak gold for their gemstones; four document spots (one per general, one at Urok's pile: the documents are at one of them); the two tablets by Vosh'gajin and Voone; Hurley gold, his tip saying how he's called; Angerforge and Argelmach gold; the Detention Block shaded for Wardens; The Manufactory and the Hall of Crafting for elemental cores. Without Ever After: the Rugged Traveler's pickup off the bridge east of the Ring of Law. Note any spot that's wrong. | ☐ |
| D-95 | 58+, in turn with each in your log: Barov Family Fortune, The Darkreaver Menace or Judgment and Redemption, Doctor Theolen Krastinov, Sweet Serenity, The Great Ezra Grimm, Shards of the Felvine, Elven Legends. Scholomance's, Stratholme's and Dire Maul's maps | Scholomance: the Reliquary, the Chamber of Summoning, the Laboratory and the Barov Family Vault shaded for the four deeds, each with where in the room; Krastinov's room for the Sarkhoff remains; Death Knight Darkreaver gold in the Great Ossuary. Stratholme: the Crimson Hammersmith in the smithy and Fras Siabi at his shop, gold. Dire Maul: Alzzin gold for the Felvine shard; Kariel Winthalus' remains by Lorekeeper Lydros. Death Knight Darkreaver's, Kormok's and Fras Siabi's pins are approximate: note where they really are. | ☐ |
| D-96 | 55+. Dungeon Journal on Blackmaw Hold and Shaper's Terrace, Quests tab, as Alliance and Horde if you can. With The Twin Bears, Claws That Rend, Mapping the Way Forward, Essence of Seeping Slimes in your log: their maps | Every quest done inside is under the dungeon (Get to the Roots of It, Blackmaw Magic, The Reliquary of Tyr, Blackmaw Reclamation, The Twin Bears; Shaper's Terrace's six), not "Outside". Totem of Ursol on the Depths of the Elders, Totem of Ursoc and the Flesh-Eating Lasher on the Burrow; Withermaw and Bonesnout gold; the five landmarks on Shaper's Terrace; a shaded area by the Achromatic Crystal for the slimes. Digestible Research is picked up at the Partially Digested Journal in the Verdant Plains: its pin is a guess, so note where the journal really lies. | ☐ |
| D-103 | Dungeon Journal: open Scholomance, Blackrock Depths, Lower and Upper Blackrock Spire, Krol'dok Stronghold and Zul'Farrak; click each link under "Keys and attunements". Then Blackrock Depths' Enemies (Fineous Darkvire, Warder Stilgiss, Phalanx), The Deadmines' Cookie, Shaper's Terrace's trash; Lower Blackrock Spire's Quests (Mother's Milk, Urok Doomhowl). Kill Izha'Rel and Tor'Rel in a Shaper's Terrace run | Links: Scholomance > Key to Scholomance; Blackrock Depths > Shadowforge Key and Molten Core Attunement (for Molten Core); both Blackrock Spires > Seal of Ascension (Lower: "for Upper Blackrock Spire"); Krol'dok > Krol'dok Compound Key; Zul'Farrak > Mallet of Zul'Farrak. Each opens its page: its description, the last quest (both factions' where there are two) with the steps before it. The same pages are in the drop-down menu. Scholomance's own list has no Key to Scholomance. Loot: Master Builder's Shirt, Verek's Loyal Wraps; no Rockfist or Golem Skull Helm on Phalanx; Cat Carrier (Siamese) on Cookie; Shaper's trash drops not marked probable. Red notes: hearth to Kargath, where the pike is. The run window ticks Izha'Rel and Tor'Rel off. | ☐ |
| D-102 | Big map: Mount Hyjal, then Winterspring, then Dustwallow Marsh; hover and click each raid entrance icon. Then Blackmaw Hold on the Dungeons menu, its last level | Mount Hyjal: a Hyjal Summit icon at 85.0, 33.0 (Summit of Eternity) and a Barrow Deeps icon at 68.87, 62.47 (north end of the Tainted Foothills, up the ramp); Winterspring: a Barrow Deeps icon at 49.79, 47.16 (ruins south of Lake Kel'Theril). Hyjal Summit's says "Click to open it in the Dungeon Journal" and opens its page; both Barrow Deeps icons say "Click to open its map" and open the Barrow Deeps map (your picture of the whole raid, dark around it, sharp enough to read; no "you" dot). The Barrow Deeps is also in the big map's Dungeons menu. Inside the raid the map shows the same picture. Onyxia's Lair (Dustwallow 52.4, 76.4) still opens her map. Blackmaw Hold's last level: a raid entrance pin, "Raid entrance: The Barrow Deeps", just past Varrox Bleakhoof (move it if the portal is elsewhere: say where). | ☐ |
| D-101 | Quest Journal > Dungeon Journal. Click Raids, then Dungeons, then Raids. Look at each raid's Overview, Quests, Enemies, Loot and Runs; click a way in; on Onyxia's Lair click Attunement. Then go into Onyxia's Lair (or any of the three) and open the journal | Two sub-tabs along the top, Dungeons and Raids. Raids lists Onyxia's Lair (40 players), The Barrow Deeps (10), Hyjal Summit (20), level 60. Each tab comes back to the page it last showed. A raid's Overview: "Raid  N players, level 60", its ways in (the Barrow Deeps: two places plus "Inside Blackmaw Hold, right behind its last boss"), clicking one sets a waypoint. Hyjal Summit 13 bosses, the Barrow Deeps 8 (skull icons), Onyxia with her portrait and four quests (Victory for the Horde / Alliance, A Proper String, The Forging of Quel'Serrar). Loot: "No loot list for this raid yet." Attunement opens the Onyxia Attunement chain page (on Dungeons). Inside a raid, Raids opens on it. | ☐ |
| D-100 | Horde or Alliance, 57+, Egg Freezing in the log, not done (`/reload` after the update). Dungeon Journal on Upper Blackrock Spire (not Lower), Dungeon mode, Fast on; then on Scholomance. Then finish Egg Freezing, hand it in, take Egg Collection, and look at both again | Upper Blackrock Spire: Egg Freezing under "Inside Upper Blackrock Spire" on the tracker and in the journal, not under Leads to; no Fast order stops for it or Egg Collection (none at Searing Gorge's Sea of Cinders). `/aatlas dungeon why egg freezing` says "tracker heading: Inside Upper Blackrock Spire", "work outside the dungeon: false", the objective with 0 outdoor spots and dungeons 250. Scholomance: Egg Freezing under "Leads to Scholomance" with its note, as before. Egg Freezing done: on Upper Blackrock Spire under Turn in elsewhere; on Scholomance under Leads to. Egg Collection taken: Inside on Upper Blackrock Spire; Leads to, with "Done in Upper Blackrock Spire.", on Scholomance. | ☐ |
| D-99 | Big map, Dungeons menu; then go into Blackrock Spire, Lower then Upper | The menu has "Blackrock Spire (Lower)" and "Blackrock Spire (Upper)" next to each other, no plain Blackrock Spire. Lower: its six levels, the level bar "1/6", the arrows stop at level 6; bosses Voone to Wyrmthalak, none of Upper's; level 4 has an entrance pin on the portal in the Hall of Blackhand (36.9, 42.0; no other level has one). Zone in: the green "You (Blackrock Spire)" ring sits on the portal too, the entrance icon drawn over it. Upper: opens on Dragonspire Hall, "1/3", the arrows don't go back into Lower; Goraluk, the Beast, Rend, Drakkisath and the rest. The Blackrock Spire entrance pin on Burning Steppes / Searing Gorge offers both. Inside, the level bar counts within the wing you're in. | ☐ |
| D-98 | Horde or Alliance, Barov Family Fortune and Plagued Hatchlings in the log. Big map, Dungeons ▸ Scholomance, with Leatrix Maps on; then again with it off (reload) | Leatrix on: four classic levels (the Reliquary first), every skull icon on its room: Kirtonos at the top of level 2, Marduk and Vectus in the Viewing Room on level 2, Jandice at the end of the room of pillars and Rattlegore in the Great Ossuary on level 3, Ras, the Barovs, the Ravenian and Gandling on level 4. The four deeds show as their icons: Southshore at the back of the Reliquary, Tarren Mill by the doors into the whelp room (level 2), Brill and Caer Darrow on level 4; the whelp room shaded on level 2. Inside, your arrow on the right level. Leatrix off: one level, Atlas's classic picture, all bosses, deeds and the whelp room on it, no arrow. | ☐ |
| D-97 | Horde or Alliance, 57+, Return to Tinkee handed in, Egg Freezing not taken. Dungeon Journal on Scholomance, Dungeon mode, Fast on. Pick up Egg Freezing from Tinkee; later finish it in Upper Blackrock Spire's Rookery, hand it in and take Egg Collection | Before: Dawn's Gambit's next step is Egg Freezing from Tinkee in Flame Crest, a Fast order pickup; no Tinkee Steamboil, no trip to Everlook. Egg Freezing taken: it stays on the tracker under Leads to Scholomance with "This step and the next, Egg Collection, are both done in Upper Blackrock Spire." under it, and Scholomance's journal card for it says the same (Upper Blackrock Spire's journal still lists Egg Collection, its chain behind it, without that line); the Fast order has no egg stops and goes on to Doctor Theolen and the rest. Done: turn in Egg Freezing and pick up Egg Collection are stops. Egg Collection taken: "Done in Upper Blackrock Spire." under it, no turn-in stop. On Upper Blackrock Spire's journal, Egg Collection as before. | ☐ |
| D-03 | Open the drop-down. Click Show all | Dungeons in level order, coloured by difficulty, with level ranges, plus quest chains ("Chain: ..."). Grey dungeons, and ones whose quests are all too high, are hidden until Show all, then shown greyed. | ☐ |
| D-04 | Pick a chain from the drop-down | Only the Overview and Quests tabs; the page shows the chain's steps. | ☐ |
| D-05 | `/aatlas dungeon wailing`, then `/aatlas dungeon off`, then `/aatlas dungeon help` | Wailing Caverns is focused and the tracker goes to Dungeon mode. Then back to all quests. Then the list of commands. | ☐ |
| D-06 | Click Find group. With LFG Forever loaded, click LFG Forever on Sunken Temple | Find group opens the game's group finder. LFG Forever searches for the dungeon on show (Sunken Temple as "The Temple of Atal'Hakkar"), or just opens. Without that addon the button is hidden. | ☐ |
| D-07 | Overview tab: click its section headings, then `/reload` | Quests, bosses and the best loot on one page. Sections fold and stay folded. | ☐ |
| D-08 | Quests tab | Sections in this order, each only when it has rows: Quests to gather, Leads to (dungeon), Outside (dungeon), Pick up inside (dungeon), Inside (dungeon), Collect inside (dungeon), Turn in inside (dungeon), Turn in elsewhere, Wanted loot, Done. Cards start folded to the quest's name and state. | ☐ |
| D-09 | Use Collapse all / Expand all at the top of the Quests tab, and each card's +/- | Every card folds to its name with its state on the right (In your log, Pick up, Turn in inside, ...), or they all open. It offers Collapse while any card is open. Each card's own +/- still works. | ☐ |
| D-10 | Read the labels on Quests to gather, Leads to and Turn in elsewhere rows. Check 3 to 5 against the giver's spot on the map | "(Zone - Subzone)" in grey after the name, matching where the giver stands (note any that are wrong, with the quest). A chain that starts elsewhere shows its first step's giver. Chain icons, "(part 2/4)", and "(part 4 in dungeon)" where steps are done inside. | ☐ |
| D-11 | Look at a dungeon whose quests are picked up inside (Wailing Caverns, Maraudon, Sunken Temple, Blackrock Depths) | They're under "Pick up inside", with no (Zone - Subzone) label. | ☐ |
| D-12 | Look at a quest you can't get (class, faction, reputation), and one too high for you | "Why: ..." in words under the name ("needs Friendly with Cenarion Circle", "priests only", ...). "Level nn" on the right. | ☐ |
| D-13 | Use the quest clicks on the Quests tab, on a quest in your log and one that isn't | In your log: the same as the Quest Journal (Q-07). Not in your log: a preview ("You can pick it up now" or "Not available: ..."), route to its giver (the first step's, for a chain), "pick it up first" on Ctrl-click, and a menu where Track is greyed. | ☐ |
| D-14 | Right-click a quest: Copy Wowhead link, then Abandon | The link box. Abandon asks first. | ☐ |

**Enemies and loot**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-15 | Enemies tab | Bosses with portraits, then rares, then Trash mobs. Dangerous mobs come first, with a red "!" and tags (CC, Heals, Enrages). Portraits are 3D faces, or a skull if your client can't draw them; note which. A boss Forever Dungeon Journal gives a level range shows it: Sunken Temple's Dreamscythe & Weaver "Level 51-53" and Morphaz & Hazzas "Level 52-53", Shadowfang Keep's Fel Steed / Shadow Charger "Level 19-21". | ☐ |
| D-16 | Click a boss, then a trash mob. Hover an ability, then Shift-click it | A boss's abilities and loot fold separately. A trash mob's open and close. The spell tooltip shows its danger tag. Shift-click links the spell in chat. | ☐ |
| D-17 | Right-click a dangerous trash mob: Copy info, Put info in the chat box, Share info (solo). Then right-click a boss (Enemies and Overview), and a mob with no known abilities | A menu titled with its name. Copy info: one line such as "Deviate Shambler (level 18-19 elite) in Wailing Caverns - DANGER: Entangling Roots (CC); also: ...". Put info: the line in your chat box, unsent. Share solo: the same as Put (for long text the first line goes in, and Copy info has it all). A boss's line says "boss". A mob with no abilities ends "- no dangerous abilities known". | ☐ |
| D-18 | Right-click a boss and use the loot-table entries: in the journal, on the tracker, and on a Dungeon Run window portrait (solo for now) | "Lord Cobrahn loot: [item] [item] ...", the whole table the journal lists, in the chat box. Split into lines under the chat limit, never inside a link. Sunken Temple's Altar Bosses: every member's loot, each item once. Left-clicking a boss heading doesn't open the menu. | ☐ |
| D-19 | Loot tab | Loot per boss, then Trash mobs, with filters for slot, armour type and wanted. | ☐ |
| D-20 | Hover an item. Shift-click it. Ctrl-click a piece of gear | The item tooltip, plus who drops it and the chance. Shift-click: a real item link in chat, even for an item the game hasn't loaded yet. Ctrl-click: the dressing room with it on. | ☐ |
| D-21 | Right-click an item: Copy Wowhead link, then Want it | The menu: Link in chat, Try it on (greyed for non-gear), Want it / Stop wanting it, Copy Wowhead link. The link is `...wowhead.com/classic/item=...`. Want it ticks the box, and chat names the item and where it will show. | ☐ |
| D-22 | Shift-right-click an item (on the Loot tab, and in a boss's loot on Enemies), then again. Tick and untick its box | Wanted, then not: chat says which, naming the item plainly. It's filed under its dungeon and boss, and its hover and menu say so. The box does the same. | ☐ |

**Runs**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-23 | Open the Runs tab after a run | Each run: date, time, deaths, XP, gold, bosses and loot won, plus your Podium award if Podium is installed. | ☐ |
| D-24 | Click a run, then another, then the same one again. Also try the close button and another tab | The run's details open in a panel beside the journal: time, bosses, deaths, trash, XP, gold and loot value; each boss with its time and drops; the podium; other drops. The shown run is highlighted. Another run replaces it. The same run again, the close button or another tab hides it. | ☐ |
| D-25 | Right-click a run: show or hide its details, delete it, delete every run of this dungeon. Use the "Delete all runs here" line. Shift-right-click a run | Every delete asks first, including Shift-right-click on one run. | ☐ |

**Dungeon mode, outside**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-26 | Focus a dungeon you have quests to gather for, and click the skull | The header reads "- Gathering", with no dungeon name. Rows read "! (quest) (Zone - Subzone)", with a distance, nearest first, plus chain icons and "(part 2/4)". Leads to rows have (Zone - Subzone) too. Quests you can't get yet aren't listed. | ☐ |
| D-27 | Click the header's −. Right-click the header. Shift-click it | The section folds. Right-click opens the Dungeon Journal. Shift-click turns Ready on or off by hand, shown as "(manual)". | ☐ |
| D-28 | On a pickup row: click, Ctrl-click, right-click, Shift-right-click. Then have more pickups than fit | Click routes to its giver (again stops), with the row highlighted. Ctrl-click: its quest text. Right-click: the not-in-log menu. Shift-right-click: a link in chat. Too many: "+N more to pick up (Dungeon Journal)", which opens the journal. | ☐ |
| D-29 | Click Fast in the title bar | "Fastest order - n stops, ~yards": every pickup, objective and turn-in, in the order that walks least. Each chain's steps stay in order. A trip to the other continent counts as long, so the order doesn't hop continents back and forth. It ends near the entrance, and the arrow follows the first stop it can point at. Fast again turns it off. | ☐ |
| D-30 | Pick everything up, or press Ready | Ready shows: the dungeon's quests in your log with their objectives (normal tracker clicks); a "Pick up inside" section saying where each giver is in there (click shows or hides it, Ctrl-click opens its text); and "Entrance: (dungeon)" with its distance, which routes there when clicked. | ☐ |
| D-31 | Have more dungeon rows than the tracker holds | Top to bottom: gathering, Leads to, outside quests, Pick up inside, inside quests, Turn in inside, Turn in elsewhere, Wanted loot. A small tracker cuts from the bottom: wanted loot goes first, never quests ahead of loot. | ☐ |
| D-32 | Look at tracker notes: a turn-in-inside note, or a Pick up inside quest's "where it is" line | Hidden, with a grey "+" before the title, and shown when you hover the quest. Clicking "+" opens the note, and "−" closes it. Right-click > Show where to turn in does the same. A folded quest's "+" opens its objectives. | ☐ |
| D-33 | Settings > Dungeons > Dungeon mode: turn on "Going into a dungeon puts the tracker in Dungeon mode", then go in and out of a dungeon | The tracker switches to that dungeon on the way in, and back on the way out if it switched by itself. | ☐ |

**Inside**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-34 | Enter a dungeon | The Dungeon Run window opens. Its title gives the dungeon and the bosses down. It shows Time, XP, Trash, Gold and Loot value, boss portraits (big, no rings), rares with a small dot (green nearby, yellow seen), and wanted loot as item icons. The title is in the tracker's Dungeon-mode blue, the headings in gold. | ☐ |
| D-35 | Kill trash, then a boss, solo and then in a group | Trash counts, in a group too (where the XP line ends "(+N exp group bonus)"). The boss is greyed and ticked. Gold counts coin looted inside, but not vendor sales. Loot value is counted separately. | ☐ |
| D-36 | Drag and resize the window, then close it. Use Settings > Dungeon Run window: Show it now, Put it back in place, Portrait size | Its size and place are saved. Closing it hides it until you next go in. The buttons work, and the portraits resize. | ☐ |
| D-37 | Hover a living boss's portrait, then a dead one's. Click a portrait. Right-click it | Living: its loot table. Dead: what dropped, who won, Need or Greed and the rolls. Click: the boss in the journal. Right-click: its menu (share, loot table). | ☐ |
| D-38 | Click the reset button by the window's close button | The run ends and is kept in Runs. The next kill starts a new one. | ☐ |
| D-39 | Kill the last boss | Chat prints the run summary: time, deaths, trash, XP and gold. | ☐ |
| D-40 | Die and run back in. Leave and come back within 90 minutes. Then enter a fresh (reset) copy | The same run carries on, with no repeat rare alerts. A fresh copy gets a chat line: the old run ends, and the next kill starts a new one. Walking back into a run whose last boss is dead also starts a new one. | ☐ |
| D-41 | Look at the dungeon map inside, and at a classic one (Razorfen Downs) from the Dungeons menu | Bosses show as portraits in dragons, gold and larger when a quest needs them (Amnennar the Coldbringer). Downed bosses are greyed and ticked. Level exits switch floors. The entrance pin, and quest givers inside (Belnistrasz). A WoW Forever dungeon uses Forever Dungeon Journal's pins, without errors. Making bosses bigger (Dungeon boss size) never moves a quest pin. | ☐ |
| D-42 | Settings > Dungeons > Dungeon maps: move the zoom slider; turn numbered quest spots off and on | The opening zoom follows the slider, and the numbered spots go and come back. Switching to another floor to look at it fits that floor whole. | ☐ |
| D-43 | Go into a dungeon level with no named rooms (Krol'dok Stronghold) | Your marker sits on the last boss or quest mob you saw, shaded round, with how long ago. It's forgotten after 15 minutes. | ☐ |

**Wanted loot**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-44 | Want two items from a dungeon | At the bottom of the tracker: "Wanted loot (2)", each with its icon, quality colour and boss name on one line. The run window shows their icons. | ☐ |
| D-45 | On a wanted row: Shift-click, Ctrl-click, right-click > Stop wanting it. Click a row or the header | A link in chat; the dressing room; the row removed. Clicking a row or the header opens the journal's Loot tab. | ☐ |
| D-46 | Kill its boss without it dropping. Then see it drop to someone else, and win one yourself | Greyed when its boss is down without it. Red when it went to someone else. Gold when you won it: it leaves the list, but stays shown in gold for the rest of the run. | ☐ |
| D-47 | Find a wanted item in a corpse you loot solo | A sound and a chat line, with no roll buttons. | ☐ |

### 2.9 Recording and debug

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| R-01 | Settings > Advanced > Debug: check "Record quest data as you play" and "Use what was recorded for quest spots on the map and arrow". Then turn the second off and on near something you recorded since the last import | Both on. Off: only your own recordings that aren't in the database yet leave the map (their spots, givers and dungeon rooms); everything imported stays, as it's part of the database now. Recorded drop rates ("~") still show on the tracker. On: they're back within a couple of seconds. | ☐ |
| R-02 | `/aatlas export`, then `/reload` | A chat line confirms it. After the reload, `AzerothAtlas_Export.lua` is in your SavedVariables folder. | ☐ |
| R-03 | Settings > Advanced > Debug > Quest debug mode: pick a region and a zone, simulate its quests, then stop | Pins, areas and tracker rows appear for the simulated quests. Stopping clears them. | ☐ |
| R-04 | Look up a quest on the Debug page, or run `/aatlas quest dump <id>` | Its giver, turn-in, objectives and rules, readable. | ☐ |
| R-06 | With the Collector on, progress an objective the map places, somewhere well away (100+ yards) from its spots; then one it doesn't place (a new Forever quest) | Both: your new spots show at once (within about 2 seconds), on top of the database's. A tick near a spot it already has adds nothing (already covered). In a dungeon, the room you did it in is shaded at once, beside any room everyone's recordings shade. Your own recordings are folded in, not only used where the database has nothing. | ☐ |

---

## 3. Situational

### 3.1 In a group

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| Q-29 | Quest Journal > Party. Use Shared only and Show all, then leave the group | A header per member, then their quests. A member running Azeroth Atlas shows their whole log; one without it shows only the quests you share, with a note. Shared quests say "you too", and clicking one routes to it. Shared only leaves just those; Show all brings back the rest. Out of the group: "You're not in a group." | ☐ |
| Q-30 | Hover a quest you share | Members' progress in the tooltip. The quest text panel lists who has it. | ☐ |
| Q-31 | Settings > Quests > Progress & group has three "Tell my party / raid ..." switches: when I finish an objective; when a quest is ready to turn in; my objective counts as they go up. Turn them on one at a time. With counts on, kill a quest mob, then set "Say the count every this many kills / items" to 5. Finish the quest. Loot several items at once. Then progress while solo | All three start off. Counts: "Quest title: Kobold Vermin slain: 1/10", with our compass icon. Every 5: only at 5/10 and 10/10. A finished objective and "ready to turn in" each come only with their own switch. Messages come about 1.5 s apart. Solo, nothing is sent. | ☐ |
| Q-48 | Group with someone on 1.1.1 or older, then with someone on this build. Both kill a mob for a quest you share; hover the quest | Both members' counts show in the tooltip: progress now goes out as `O`, and the older build's `P` is still read. | ☐ |
| Q-49 | Group with someone running Questie but not Azeroth Atlas, on a quest you share. They kill a mob for it; hover the quest. Then they abandon it | Within a few seconds of joining, their counts show in the quest's tooltip ("3/10"), and they update as they go. Their quests show in Quest Journal > Party. Abandoned: they drop off it. Untick "Show Questie users' quest progress" (Settings > Quests > Progress & group): back to "progress unknown". | ☐ |
| Q-50 | Same group. Tick "Send my quest progress to Questie users in my group", then kill a mob for the shared quest. Ask them to hover the mob, and to look at their map | It starts off. Once on, their Questie shows your counts on the mob's tooltip and on its party pins. They're never told to update Questie. Untick it: they stop getting updates. | ☐ |
| Q-32 | Right-click a quest > Share with group | The game's quest share. | ☐ |
| D-48 | Use Share info and the loot-table links in a party, an instance group and a raid | They go to party, instance and raid chat. Long text comes as several lines, each under 255 characters, none cut mid-word. | ☐ |
| D-49 | A wanted item drops in a group roll | A raid-warning sound, a chat line and a raid-warning message. The group sees "Rolling Need on [item] - it's on my list." A popup shows the icon, name, time left, and Need / Greed / Pass. | ☐ |
| D-50 | Click Need on the popup. Then, in Settings > Dungeons > Loot & rares, untick "Tell the group I'm rolling Need on it" and "Play a sound when wanted loot drops" | You roll Need (the game's roll frame agrees), and the popup closes. With the switches off: no party message, and no sound. | ☐ |
| D-51 | See the "Rolling Need" message sent inside an instance | It's sent. If the game blocks it, nothing breaks and there's no error; note which happened. | ☐ |
| D-52 | With "Tell the group when all my quests in there are done" on (Settings > Dungeons > Dungeon mode), finish all your quests inside a dungeon | One line to the group, once per visit: "All my (dungeon) quests are done! ...". Solo, just a note to you. Quests you don't hold never count. | ☐ |
| N-13 | Right-click a party member's dot and choose Track with the arrow. Stop tracking from the arrow or the dot. Then track someone who then leaves the group | The menu offers Track with the arrow and Whisper, plus Invite for guildmates and friends. Tracking puts the arrow on them, with a light-blue trail and a bigger dot. It stops by hand, or on its own with a chat line when they leave. | ☐ |
| M-C-25 | Look at party and raid dots | Party blue, raid orange, your own raid sub-group blue, all in the right places. | ☐ |

### 3.2 Guild and friends

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-C-26 | Be on the same continent as a guildmate who runs Azeroth Atlas | Their green dot appears within about 10 to 20 seconds. | ☐ |
| M-C-27 | Be near a friend (not grouped) who runs Azeroth Atlas. Right-click their dot. Untick "Friends (yellow) - those running Azeroth Atlas" in Settings > Map > Layers & icons > Players | A yellow dot within about 10 to 20 seconds; a friend who's also in your guild stays green. The menu offers Track, Whisper and Invite. Unticking hides their dot. | ☐ |
| M-C-28 | Untick "Share my position with online friends", then "with my guild". Go into a dungeon | You fade from their map within a minute. Inside a dungeon your position is never sent. | ☐ |

### 3.3 Battlegrounds and enemies

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-E-09 | Enter a battleground | Its map, with you and your group drawn. No grave or corpse trail inside. | ☐ |
| N-14 | Settings > Quests > Arrow: turn on "Hide the arrow in battlegrounds", then enter one | The arrow is hidden. | ☐ |
| N-15 | Right-click a dot in a battleground | Report AFK is offered. | ☐ |
| M-C-29 | Get an enemy player in sight (target, mouseover, nameplate) | A red dot, or their faction's emblem with that switch on, where you were when you saw them. It fades over two minutes. | ☐ |

### 3.4 Rares

Rares don't spawn every time. In dungeons, try Wailing Caverns (Deviate Faerie Dragon) or Razorfen Kraul (Razorfen Spearhide). In the open world, try Elwynn Forest (Thuros Lightfingers, Narg the Taskmaster, Morgaine the Sly, Gruff Swiftbite, Fedfennel) or Westfall (Sergeant Brashclaw, Vultros).

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-53 | Go into a dungeon, before any kill | The tracker's Rares section lists the dungeon's rares, each "not seen". | ☐ |
| D-54 | Come within nameplate range of a rare | Chat says "Rare nearby: (name) - click the window to target it.", with raid-warning text and a sound. A "Rare nearby!" window shows its 3D model, name, level, tags and item count. The tracker shows it as nearby (green), and the run window gives it a green dot. | ☐ |
| D-55 | Click the window. Hover it. Shift-drag it. Right-click it | Click targets the rare (`/targetexact`). Hover shows its boss tooltip. Shift-drag moves the window. Right-click closes it. | ☐ |
| D-56 | Walk away from the rare, then kill it | After a few seconds it shows as "seen" (yellow). Once killed: a tick and a drop count, the window closes by itself, and the kill counts as a rare, not trash. | ☐ |
| D-57 | Spot a rare in combat. Spot one by mouseover or target only (nameplates off). Find a rare the journal doesn't list but the game calls rare. Meet the same rare twice in one run | In combat: chat and sound at once, and the window right after the fight. Mouseover or target: the same alert. Unlisted: alerted, then listed as "(learned)", and listed from the start next run. Met twice: alerted once. | ☐ |
| D-58 | Click a seen rare in the tracker, then a not-seen one. In Settings > Dungeons > Loot & rares, turn off "Pop up a window to click and target it", then "Alert when a rare is nearby (chat and screen)" | Seen: the window opens again. Not seen: the journal's Enemies tab. Popup off: the alert only. Alert off: nothing, but the rare is still tracked. | ☐ |
| D-59 | Get near a world rare. Click its window and hover it | The same alert, with "Rare" or "Rare Elite" in the sub line. Click targets it. Hover shows its level, "Nearby now", and loot with chances, wanted items starred. | ☐ |
| D-60 | Kill it. Come back within 5 minutes, then again after more than 5 minutes out of sight. `/reload` | The window closes, and its star turns grey ("Killed n min ago"). No second alert within 5 minutes; alerted again after that. Still grey, with the right time, after `/reload`. | ☐ |
| D-61 | Find a friendly NPC marked rare (an event NPC), a Forever rare that isn't in our data, and the minimap's rare vignette if your client shows one | Friendly: no alert. Not in our data: alerted, learned, and given a star where you saw it ("You saw it here"). Vignette: the alert comes before the nameplate is up. | ☐ |
| D-62 | Settings > Dungeons > Loot & rares: untick "Watch for rares out in the world too, not only in dungeons" | No world alerts; dungeon alerts still work. | ☐ |
| D-63 | Run RareScanner as well | Both windows show, as expected. Note anything else odd. See [Decisions](#5-decisions-waiting-for-you). | ☐ |
| M-C-30 | Watch a rare's star when it's nearby, when it was seen in the last half hour, and when it's been killed | It pulses green, then glows yellow, then turns grey. | ☐ |
| D-72 | With a guildmate or group member running RareScanner (not Azeroth Atlas), let them kill a world rare and see it respawn. Hover its star on your map | It glows "seen", and the tooltip says "A guild / group member saw it spawn n min ago" with "(RareScanner; maybe on another layer)", and "Respawn: about n min". Kill it yourself, then hover: "Respawns in about n min". Untick "Show rare spawns and respawn times RareScanner users share" (Settings > Dungeons > Loot & rares): none of that is added. | ☐ |

### 3.5 Other addons

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-64 | With Podium installed, finish a dungeon until Podium shows its awards. Hover the run. Do 6 or more runs. Then play without Podium | Within a few seconds the Runs tab shows your award. Hover lists everyone's award, with the stat. Every run keeps its award (Podium itself keeps only 5). Without Podium: no errors, and simply no awards. | ☐ |
| N-16 | Enable the real TomTom | No errors. TomTom keeps its own arrow, and ours stays out of its way. | ☐ |
| N-18 | With the real TomTom running: Settings > Map > Navigation > TomTom. Set a TomTom waypoint (`/way 50 50 Test`) in another zone. Try each switch, then untick "TomTom: keep a waypoint on the quest you follow", clear TomTom's waypoints, and wait a minute; `/reload` | "Show TomTom's waypoints" off: none of its dots on our big map (TomTom's arrow and Blizzard's map keep them). "Only those in the zone you're in": the other zone's dot goes. With TomTom's quest waypoint off, it's removed and doesn't come back, also after the reload and in TomTom's own options (Quest Objectives). Without TomTom: that last switch is greyed, with a note. | ☐ |
| N-17 | With the real TomTom disabled, a group member or guildmate sends you a TomTom waypoint (TomTom's right-click menu > Send waypoint to). Then turn the real TomTom on and have them send another | A chat line "(name) sent a waypoint: ...", and it's in your waypoint list; the arrow stays on your current goto. With TomTom on, TomTom takes it and we don't add a second. Untick "Take waypoints TomTom users send" (Settings > Map): nothing added. | ☐ |
| R-05 | Run Azeroth Atlas with the Collector (installed with it). Do a quest objective, talk to a giver, loot a quest item. `/aatlas collect`, then `/reload`. Then a tester runs the Collector without Azeroth Atlas | `/aatlas collect` says recording is on, counts what you did, and names `AzerothAtlas_Collector.lua`; after the reload that file is in `WTF\Account\<account>\SavedVariables`. A new giver or spot shows on the map within a couple of seconds. Settings > Debug's "Record quest data" box pauses and resumes it. Alone, it records too and says so at login. Disable the Collector in the AddOns list: Azeroth Atlas says at login and in Settings > Debug that nothing is being recorded. | ☐ |

### 3.6 Sunken Temple (a run; D-65 needs a priest)

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-65 | As a priest, have Of Coursers We Know in your log | Cenarion Aid isn't shown as done. A "Leads to Sunken Temple" section shows the step in your log with its objectives and "step a of b". Earlier steps fold into "N earlier quests of the chain done". | ☐ |
| D-66 | As Horde, visit Witch Doctor Uzer'i in Feralas | The Sunken Temple and the chain after it are there, with a "!" in Dungeon mode. | ☐ |
| D-67 | Do Pool of Tears and The Ancient Egg | Atal'ai Artifact spots all round the lake and its shore. The egg points first to the cave mouth atop Jintha'Alor (59.1, 78.6), then to the back room (57.5, 86.6). | ☐ |
| D-68 | Look at the temple's map | Each of the six altar trolls has its portrait and gold dragon at its own altar on the balcony ring. The dragons are two pins: Morphaz & Hazzas in the bottom room, Dreamscythe & Weaver where the south tunnel meets the ring, each "fought together" on hover. With Secret of the Circle, the statues are numbered 1 to 6 in clicking order. Flagged gold: Morphaz (Blood of Morphaz), Jammal'an ("kill the six balcony guardians first"), the Avatar of Hakkar and the Shade of Eranikus. Fetish of Hakkar and Atal'ai Haze aren't shaded inside; the tracker says "(Atal'ai trolls all over the temple)" and "(worms, lurkers, oozes all over the temple)". | ☐ |
| D-69 | Kill some of the six altar trolls | They count as one boss, "2/6 down (Gasher, Hukku)" until all six are dead, with all their drops under it. | ☐ |
| D-70 | Have Into the Depths and Secret of the Circle in your log | "(turn in inside)" instead of "(Complete)", the altar note, and a "Turn in inside Sunken Temple" heading. They only count as done once handed in. | ☐ |
| D-71 | Look at the boss order in the journal and the run window | Atal'alarion, the Altar Bosses, Jammal'an and Ogom, the Avatar of Hakkar, the dragons, the Shade of Eranikus. | ☐ |
| D-73 | Have The Temple of Atal'Hakkar (Fetish of Hakkar, Horde), or Haze of Evil (Alliance) or Zapper Fuel (Horde) for Atal'ai Haze, in your log. Look at the Sunken Temple map, the Swamp of Sorrows map outside, and the tracker | On the temple's map: no spots, no shaded rooms, no pins for those objectives, only the tracker's notes. Outside, Fetish of Hakkar keeps its spots round the temple's ruins (it drops there too, as you confirmed on 2026-12-02); Atal'ai Haze has none. Recordings had also shaded 4 rooms in the temple; the hand fixes keep them off. | ☐ |

### 3.7 Quest data fixes, as you pass by

These are data fixes from 1.1.1 and Unreleased. Check them when you're nearby. Each is now a hand fix with its reason in `Tools/quest_db/fixes` (one file per zone or dungeon), built into the quest database; if one is wrong, tell me the ID and I'll correct the fix, not the game's files.

| ID | Where | Check | |
| --- | --- | --- | --- |
| Q-33 | Mount Hyjal: the Old Wardrobe (33.3, 41.0) | Grain of Memory turns in there, not back at Abigail Sawyer. Her chain opens in order: Grain of Memory, Sawyer's Legacy (from the Old Wardrobe), Notarized Claim, Wood Remains, with "part 2 of 4" and so on. | ☐ |
| Q-34 | Mount Hyjal: Ketharas (73.3, 81.9) | Her pickups and turn-ins are there, not in Moonglade. | ☐ |
| Q-35 | Mount Hyjal, as Horde | Quests QuestieDB had made Alliance-only now show: the 12 Wowhead says are for both (Blackthorne Blackout, The Staff of the Mountain, Taking to New Heights, The Capricious Corvid, ...) and the five a Horde player recorded (Ancient Allies, Violence Into Verdure, Rites of Respect, Woods Workshop, Stemming the Demon Tide). Felflick is at 49.3, 77.2. Objectives no source placed come from the recordings (Thorn Seeds, Bear Berries, Moonveil Moss, the bonfires). | ☐ |
| Q-36 | Azshara: Seeping Corruption (from Undercity) | The box shows first. Once it's opened, the button holds the Empty Vial for the nearest tide pool and switches as you walk along the coast. | ☐ |
| Q-37 | Tanaris | Gahz'ridian and Tanaris Field Sampling: no shading and no pin, with notes instead ("sand mounds all over Tanaris"; "basilisks all over Tanaris, 5 untested", counting untested samples). Tooga's "!" is near 30.4, 70.8. Oasis shows at the pond (41, 54) only while Tooga's Quest is in your log. Challenge of the Desert Wolf only after Odd Totems. | ☐ |
| Q-38 | Un'Goro Crater | Hol'anyee's Big Book of Big Lizards from level 54. Crystals of Power and Morrowgrain aren't shaded; Morrowgrain's tracker counts your soil and shows the casing or pouch button. Dadanga has a blue "?". The Scent of Lar'korwi shows a drop rate (87%). | ☐ |
| Q-39 | Felwood and Un'Goro: Chemist Fuely's slime quests | First the oozes, whose tooltips name the sample. With about 4 raw samples for every good one still needed, the Testing Equipment in Undercity. Back to the oozes only when every raw sample is used and you're still short. No dotted lines. The item button opens tested-sample boxes. | ☐ |
| Q-40 | Tanaris: Cuergo's Gold | One point at the Inconspicuous Landmark (53.1, 95.9), not a shaded beach. The tracker warns "5 pirates ambush at the mast". | ☐ |
| Q-41 | Feralas | Super Egg-O-Matic: without an egg, the egg's pin is on the hippogryph nests (about 57, 77), and the machine's tooltip says what to bring; the pin goes once an egg is in your bags. The Horde Elven Legends points into Dire Maul. | ☐ |
| Q-42 | Orgrimmar: the Cleft of Shadow | Neeru Fireblade gives A Strange Request and Return to Witch Doctor Uzer'i there, not in Feralas. | ☐ |
| Q-43 | Any Horde Warbringer or Alliance Brigadier General | Conflict at Darkspear Islands and Darkspear Islands Clash are taken and handed in there. | ☐ |
| Q-44 | The Plaguelands | River Ends and Rapid Escape show again, where their giver and Wayfinder were met. Argent Dawn Commission (Horde) turns in to Argent Officer Garush at the Bulwark. Lord Tirion Fordring also gives Demon Dogs, Blood Tinged Skies and Carrion Grubbage. | ☐ |
| Q-45 | Escorts that follow you: Ringo (A Little Help From My Friends), Mist, Shay Leafrunner, Kerlonian | No straight line to the destination, and the tracker says the NPC follows you. Item buttons for Spraggle's Canteen, Shay's Bell and the Horn of Awakening. | ☐ |
| Q-46 | Faction checks from Wowhead | Gerenzo's Orders and the Super Reaper 6000 chain are offered to both factions. Shen'dralas quests are Horde-only. Gift Giving, A Thief's Reward and Silvia's Sword show for Horde. Greater Friend of the Library is offered to both factions. | ☐ |
| Q-47 | Maraudon and Alcaz Prison | Quest spots and areas on the dungeon maps. Rot and Regret's lettered steps route you in. Theradric Crystal Carving shows about 78% ("~"). | ☐ |
| Q-52 | Alcaz Prison's State Secrets (Nazgrel in Orgrimmar, Renzik in Stormwind's SI:7, or the Booty Bay one), after More Valuable Than Gold | Without the Document Box in your bags or bank (sold): no pickup pin for it, and the Dungeon Journal's Alcaz Prison page says "Needs the Document Box in your bags or bank." With the box in your bags, or only in your bank: the pin shows, within a couple of seconds of it reaching your bags. `/aatlas quest dump 96376` says "no - needs item 274041" without it. | ☐ |
| Q-53 | Felwood, Horde: Corrupted Sabers (Winna Hazzard, Bloodvenom Post), just taken | With Winna's Kitten Carrier in your bags: the objective's pin and the arrow go to the corrupted moonwell in the Ruins of Constellas (32.6, 66.6), and the tracker says "Corrupted moonwell, Ruins of Constellas (32.6, 66.6) - open the Kitten Carrier". The objective's line has a goto button on its right (the goto marker icon); hovering it says "Set the goto here", and clicking it sets the goto and the arrow on the moonwell ("waypoint added" in chat). Once you open the carrier (it's used up): no button, back to Winna, with the note "click the cat at Winna first". Hovering the note explains the cat. | ☐ |
| Q-58 | Feralas, Horde: The Videre Elixir (from Donova Snowden, Winterspring). Go to Gregan Brewspewer (45.1, 25.6), take his Evoroot quest, buy Bait, get the Evoroot from Miblon Snarltooth, hand it in | Both quests' lines in the tracker carry a note (hover: the whole how-to). No goto button until the Bait is in your bags; then one on both lines, and it sets the goto on the Evoroot (44.6, 10.6). The elixir's line loses it once the Evoroot is in your bags; the Bait gets the tracker's item button. The map still marks the elixir on Gregan. | ☐ |
| Q-57 | Felwood: Rescue From Jaedenar (needs the Blood Red Key from A Strange Red Key). Take it from Arko'narin in her cell, shortly into Shadow Hold, and escort her | The red-orange line runs from her cell deeper in to where she gets her gear, with ambush 1 at 37.5, 52.9 (the 3 Legionnaires, after the gear). Then it runs back to the cell and on out of the cave through the doorway, ending just outside in Felwood (35.5, 59.0). Tell me any stretch she walks off the line. | ☐ |
| Q-59 | Horde: The Champion of the Horde (Onyxia attunement, from Rokaro in Blackrock Spire), ready to hand in to Rexxar | No turn-in pin in Shadowprey Village. The blue line runs from northern Feralas through Desolace into Stonetalon. The arrow points at the nearest bit of it, reading "Turn in: Rexxar - follow the blue line, it's the road walked", and moves along as you travel. The Dungeon Journal's Onyxia Attunement page says "walks the blue line on the map". Rexxar's "!" for Mistress of Deception, if you don't take it at once, is on his road in Desolace. | ☐ |
| Q-54 | Felwood: Dousing the Flames of Protection with a brazier still to put out. Look at the cave map in Shadow Hold (inside, or opened from its pin) | A pin on each brazier still lit, and no shaded patch round them (other quests' areas still shaded). Standing on a brazier, the tracker reads 0 yards. (On Felwood's map with the cave closed, the quest sits at the doorway: Q-55.) | ☐ |

---

## 4. Changes since the last plan

The 1.1.0 plan was the last one written. Everything after it, and the test that covers it:

| Change | When | Tests |
| --- | --- | --- |
| Settings window redesigned: sidebar, groups, short pages, new dungeon switches | 1.1.1 | S-01, S-08, D-01 |
| The Dungeon Run window: its own window, restyled, its numbers, the reset, wanted loot icons | 1.1.1 | D-34 to D-38, D-44, D-46 |
| Sunken Temple: Altar Bosses as one boss, boss order, quests on its map, statue numbers, Fetish and Haze as notes | 1.1.1 | D-68 to D-71 |
| Turn in inside a dungeon; "All my quests are done" for the group | 1.1.1 | D-70, D-08, D-52 |
| Find group and LFG Forever buttons | 1.1.1 | D-06 |
| Quest cards fold; tracker notes fold; one order top to bottom | 1.1.1 | D-08, D-32, D-31 |
| Shift-right-click to want an item; boss loot tables to chat | 1.1.1 | D-22, D-18 |
| Delete runs | 1.1.1 | D-25 |
| Dungeon maps open closer | 1.1.1 | M-E-04, D-42 |
| Fast order, the new Gathering header, unavailable quests hidden, Pick up inside, chain labels, links for unloaded items, wanted loot at the bottom | 1.1.1 | D-26 to D-31, D-20, D-44 |
| Collapse all / Expand all | 2026-11-29 | D-09 |
| Run details beside the journal | 2026-11-29 | D-24 |
| A fresh copy is a new run; kills named in a group; trash and gold counted | 2026-11-29 | D-35, D-40 |
| Sunken Temple dragons as pairs again; boss size no longer moves quest pins | 2026-11-29 | D-68, D-41 |
| Turn in elsewhere says where | 2026-11-29 | D-10 |
| The map zooms in in cities | 2026-11-29 | M-E-03 |
| PvP quests and reputation turn-ins hidden by default | 2026-11-29 | Q-10, Q-25 |
| Chemist Fuely's slime quests | 2026-11-29 | Q-39 |
| Repeatable quests get a blue "?" | 2026-11-30 | Q-10, Q-38 |
| Hol'anyee waits for level 54 | 2026-11-30 | Q-38 |
| Zone-wide quests: notes only, not auto-routed | 2026-12-01 | N-12, Q-37 |
| Timers in the tracker | 2026-12-01 | Q-24 |
| Cave pins, cave mouths, an X to close a cave map | 2026-12-01 | M-E-06, M-E-07 |
| Egg-O-Matic, Cuergo's Gold, Tooga and Oasis, Odd Totems, Elven Legends, Ketharas | 2026-12-01 | Q-34, Q-37, Q-40, Q-41 |
| Follow-you escorts lose their made-up lines | 2026-12-01 | Q-45 |
| Drop rates from Wowhead | 2026-12-01 | Q-09, Q-38 |
| Seeping Corruption's vials | 2026-12-02 | Q-36 |
| Hyjal turn-ins; Grain of Memory; Abigail Sawyer's chain | 2026-12-02 | Q-33 |
| A recorded faction beats QuestieDB; factions checked on Wowhead | 2026-12-02 | Q-35, Q-46 |
| Questie users' progress read, ours sent to them (opt-in); RareScanner spawns and respawn times; TomTom users' waypoints | 2026-12-02 | Q-49, Q-50, D-72, N-17 |
| Your recordings and the collector's applied (givers, drop rates "~", Morrowgrain, Plaguelands, battleground quests) | 2026-12-02 | Q-09, Q-38, Q-42 to Q-44, Q-47 |
| The Collector is the one recorder, installed with the addon; the addon puts what it records on the map | 2026-12-02 | R-05 |
| The quest database is built offline: hand fixes as checked data, recordings and Wowhead's factions applied at build time, the Dungeon Journal's quest lists from it | 2026-12-02 | Q-51, D-74 |
| Your own recordings folded in at once, dungeon rooms too, not only where the database has nothing; your recordings to date imported into the database (Felwood: Forces of Jaedenar's spots; Corrupted Windblossom, Collection of the Corrupt Water, Seeking Spiritual Aid, The Source of the Corruption) | 2026-12-03 | R-01, R-06 |
| Sunken Temple: Fetish of Hakkar and Atal'ai Haze stay notes only on the temple's map, though recordings had shaded rooms; Fetish keeps its outdoor spots | 2026-12-02 | D-73 |
| The map takes quest parts through one declared hand-off | 2026-12-03 | M-W-26 |
| Black Guard Swordsmith (Forever Dungeon Journal 3.0.1's Stratholme boss) in the Dungeon Journal: loot, level, how he's summoned, Dazed; Corruption tied to him and listed under the Service Gate only | 2026-12-03 | D-75 |
| Boss levels given as a range now show (Dreamscythe & Weaver, Morphaz & Hazzas, Fel Steed / Shadow Charger, Arugal's Voidwalker) | 2026-12-03 | D-15 |
| State Secrets offered only while you own the Document Box (bags or bank); a new pickup rule for an item you must own | 2026-12-03 | Q-52 |
| Other addons' pins drawn under ours (TomTom's quest waypoint hid our Taking Back Silithus turn-in) | 2026-12-03 | M-C-31 |
| Shadow Hold gets a cave map, built from the game's own minimap pictures | 2026-12-03 | M-E-10 |
| An item that drops in a built cave is shaded on the cave (the Blood Red Key) | 2026-12-03 | M-E-10 |
| Quest shading over city, dungeon and cave maps: a frame level of its own | 2026-12-03 | M-E-10, M-L-09 |
| Dousing the Flames of Protection: pins, no shading (new hand fix `no_shading`) | 2026-12-03 | Q-54 |
| Quests inside a cave sit at its doorway until the cave is open or you're in it; routing heads for the doorway; for built and Blizzard caves (`gen_cave_insides.py`, hand fix `cave`) | 2026-12-03 | Q-55, Q-56 |
| Every cave's doorways from its own model; cave pins at the way in | 2026-12-03 | M-E-12 |
| Shrine of the Deceiver gets a cave map | 2026-12-03 | M-E-11 |
| An entrance belongs to one cave (the Shrine's pin was under Shadow Hold's); a built cave's pin closes it while open | 2026-12-03 | M-E-11, M-E-13 |
| Rescue From Jaedenar's escort: in to her gear, the ambush there, back and out of Shadow Hold | 2026-12-03 | Q-57 |
| Irontree Cavern gets a cave map | 2026-12-03 | M-E-14 |
| The Videre Elixir: notes, and a goto button for the Evoroot once the Bait is bought | 2026-12-04 | Q-58 |
| Fast order: a Lua error on every arrow update when the next stop was a pickup, fixed; the arrow takes the first stop it can point at | 2026-12-04 | D-76 |
| Duke Hydraxis's Molten Core attunement chain hidden until WoW Forever has it (new hand fix `not_in_game`, `fixes/not-in-game.toml`) | 2026-12-04 | D-77 |
| Quests to gather: quests you can't get left out (also below their level, and through a chain step only another race, class or profession can take); too-high and reputation-locked ones greyed at the bottom, what each needs in its title, your standing under it | 2026-12-04 | D-78 |
| A Broken Trap listed under Dire Maul only, not Lower or Upper Blackrock Spire (its Thorium Widget had been placed inside Blackrock Spire) | 2026-12-04 | D-79 |
| Ahn'Qiraj hidden until WoW Forever has it: the Scepter of the Shifting Sands chain, Brood of Nozdormu's quests, both raids' quests (128, `fixes/not-in-game.toml`) | 2026-12-04 | D-80 |
| A chain step handed in inside the dungeon (Operative Bijou) is under Turn in inside, journal and tracker, kept on the tracker inside, not counted as gathering, not in the Fast order; a dungeon quest that's a step of another one's chain shows once, with the chain | 2026-12-04 | D-81 |
| Too-high or reputation-locked quests picked up inside the dungeon (Seal of Ascension) under Pick up inside, greyed | 2026-12-04 | D-82 |
| The Chromatic armour is one card, The Matron Protectorate (Awbee, Upper Blackrock Spire), hand fix `journal_start`, and off Lower's list; no other quest changed | 2026-12-05 | D-83 |
| A quest handed in inside the dungeon but not finished says "In your log", not "Turn in inside" (Urok Doomhowl) | 2026-12-04 | D-84 |
| The whole Tier 0.5 chain only on its chain page, in no dungeon's list (`fixes/tier-0.5.toml`, 82 quests) | 2026-12-05 | D-85 |
| Blackhand's Command hidden (not in game yet) | 2026-12-05 | D-86 |
| Mother's Milk under Inside Lower Blackrock Spire, with a note: get poisoned by Mother Smolderweb, hurry to Ragged John | 2026-12-05 | D-87 |
| A dungeon quest whose chain runs through one you hold (Blood of the Black Dragon Champion, For The Horde!) waits until that's handed in: not gathering, no Fast order stops | 2026-12-05 | D-88 |
| Fast order: stops within 150 yards first; a chain step done inside the dungeon is picked up, its hand-in and the rest wait for the run (Blackmaw Pouches, every dungeon) | 2026-12-05 | D-89 |
| Report to Rageroar and The Twin Bears need Neutral with Timbermaw Hold (greyed, where you stand, no stops); the tracker's "Rep:" line per faction; Feeding Time! picked up inside (hand fix `journal_pickup`); Pick up inside folds on the tracker | 2026-12-06 | D-90 |
| Scourgestone turn-ins: Garush's for Horde, Pureheart's for Alliance, Light's Hope's hidden; hand fix `turn_in_only`, "Collect inside Scholomance", never a pickup; not in Dire Maul | 2026-12-07 | D-91 |
| Corrupted Sabers: the corrupted moonwell first, while the Kitten Carrier is in the bags, with a goto button for it on the tracker | 2026-12-03 | Q-53 |
| TomTom controls: which of its pins our big map shows (its automatic quest waypoint hidden by default), and TomTom's own quest waypoint switch | 2026-12-03 | N-18, M-C-31 |
| Rexxar: no turn-in pin in Shadowprey; the arrow follows his blue line (hand fix `wanders`) | 2026-12-10 | Q-59 |
| Gathering in three groups (herbs, ore and fishing; treasure; other), each with its own switch and sliders; our own node database with everything built in | 2026-12-02 | M-C-06, M-C-17, M-C-18, M-C-25 to M-C-28 |

---

## 5. Decisions waiting for you

1. **Changing zone while browsing the big map** (old big map test 11.4). Today, if you're browsing another zone and then fly or hearth somewhere new, the view stays on what you were browsing. The alternative is to snap back to you on every zone change. Shrinking or closing the big map already snaps back (your choice, 2026-11-17). Which way?
2. **Guard directions** (M-C-15). The game call behind it was never confirmed to work on Forever. If no guard ever produces a flag, should the Guard Directions filter row go, or stay in case a client update turns it on?
3. **RareScanner alongside ours** (D-63). With both running you get two alerts and two windows. Keep both, or have ours skip its popup when RareScanner is loaded?
4. **The old test docs.** Delete them, or move them to `Docs/Testing/Archive/`? Git keeps their history either way.
