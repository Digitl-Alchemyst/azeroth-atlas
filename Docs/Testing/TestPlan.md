# Azeroth Atlas: test plan

2026-12-02. Build 1.1.1 plus everything under "Unreleased" in `CHANGELOG.md`.

This is one list of everything not yet confirmed in game. It replaces the 11 test docs in this folder. Every item in those docs is accounted for in one of four ways:

- carried over here, reworded where names, menus or settings changed;
- merged with a duplicate;
- already confirmed;
- retired, because what it tested has changed or gone.

The [coverage map](#8-coverage-map-every-old-item) at the end says which, item by item. Where an old doc and the code disagreed, the code was checked and wins. How each part works: the [architecture guide](../ARCHITECTURE.md).

## How to use it

| Section | What's in it | When |
| --- | --- | --- |
| [1. Quick sweep](#1-quick-sweep) | Things you use every day | One normal play session ticks most of it |
| [2. Focused tests](#2-focused-tests) | Need a particular place, quest or action | When you're in the right place |
| [3. Situational](#3-situational) | Need a group, a friend, a battleground, a priest, a rare, another addon or a particular quest | When the chance comes |
| [4. Changes since the last plan](#4-changes-since-the-last-plan) | Every 1.1.1 and Unreleased change, and the test that covers it | Reference |
| [5. Decisions waiting for you](#5-decisions-waiting-for-you) | Questions only you can answer | Any time |
| [6](#6-already-confirmed) to [8](#8-coverage-map-every-old-item) | Already confirmed, retired, and where every old item went | Reference |

- **Ticking:** ☐ to do, ✔ pass, ✘ fail (write what you saw), – can't test (say why). Edit the box in this file, or just tell me the ID and what happened.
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

- **Before you start:** make sure the game folder has the current build, then **restart the game fully once**. `Quest/Data/QuestDBWowhead.lua` is new since 1.1.1, and `/reload` doesn't load new files. After that, `/reload` is enough.
- **Lua errors:** turn them on with `/console scriptErrors 1`, or use BugSack. A red error counts as a fail for the step you were on. At the end of each session, run `/aatlas errors`. Before the first session, run `/aatlas errors clear` once: the log saved before 2026-12-02 holds other addons' errors too.
- **Quest problems:** `/aatlas quest dump <questID>`, and paste the lines.
- **Automated tests:** `python Tools/tests/run.py` runs 1,403 checks, and all pass. They cover logic and data, plus static checks on the code for stray globals, typos and broken lookups. This plan covers what only the game can show: frames, textures, real events, combat, chat and other players.

---

## 1. Quick sweep

Play normally with the map, the tracker and the arrow on screen, and tick what you see along the way.

### Start-up and errors

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| C-01 | Log in | No Lua error. `/aatlas` prints its help. The AddOns list shows 1.1.1. | ☐ |
| C-02 | Play for 30 minutes: quest, fly, gather, fight | No Lua errors and no stutter. No "Azeroth Atlas has been blocked from an action" popup. If it appears, click **Ignore** (not Disable) and send BugSack's text. It was last seen on 2026-11-11 and its cause was never found. | ☐ |
| C-03 | Press Alt+M, then Alt+L | Blizzard's world map and quest log work as before. Other addons' icons still show on Blizzard's map. | ☐ |
| C-04 | `/reload` with the big map, Quest Journal, quest text panel and tracker open | All come back where they were, with no errors. | ☐ |
| C-05 | `/aatlas errors` at the end of the session | Nothing new. | ☐ |
| C-06 | With Lua errors on and the icon bar showing, get new mail, then take everything from your mailbox | No "Minimap.lua ... attempt to call a nil value" error. The mail icon shows in the icon bar while you have mail and goes when you don't. Fixed 2026-12-02: it fired on every mail change before. | ✔ 2026-12-02 |
| C-07 | After `/aatlas errors clear`, play a session with your usual addons. Then `/aatlas errors` | Only errors from Azeroth Atlas are listed, or errors in Blizzard's code with Azeroth Atlas on the stack. No Quartz, Details, Titan or other addons' errors. Fixed 2026-12-02. | ✔ 2026-12-02 |

### Settings

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| S-01 | `/aatlas settings`, or the gear on the map's title bar | An 820 x 620 window with a sidebar of five groups: General, Map, Quests, Dungeons, Advanced. Each page has a title, a line saying what's on it, and tips on hover. Close it and reopen it: it opens on the same page. | ☐ |
| S-02 | General page: Hide Blizzard minimap, Debug mode, Icon bar: vertical column | Each one works. The icon bar becomes a column. | ☐ |

### The map

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-E-01 | Walk around an outdoor zone with the map open | It shows the ground around you and follows you. Your marker points where you face, and walking north moves it up. Nothing flickers while you stand still. | ☐ |
| M-E-02 | Cross a zone border | The map moves on to the new zone with no jump and no blank moment. | ☐ |
| M-E-03 | Walk into a main city | The city's own map, zoomed in two clicks. Leaving puts your zoom back. Settings > Map > Map controls > Cities sets the number of clicks (0 turns it off). | ☐ |
| M-E-04 | Go into a dungeon and out again with the map open, first small, then big | The floor map, three "+" clicks closer than "fit to window". Leaving returns to the outdoor map at your old zoom. | ☐ |
| M-W-01 | Press M, then M again, then L. Then drag the small map to about half the screen wide | M makes the map big, then small again. The toolbar, coordinates and zone label show only while it's big. L opens the Quest Journal. Dragging the small map wide brings up the big-map parts without maximising, and shrinking it hides them. | ☐ |
| M-W-02 | Look at the title bar and the zoom buttons, zoomed in and zoomed out | Close, maximise, the gear, Center, Follow and zoom +/- are visible and clickable at every zoom. They vanished once, on 2026-11-11. | ☐ |
| M-W-03 | Drag the map, then click Center | Dragging turns Center off, and the map stays where you left it. Center puts you back in the middle. | ☐ |
| M-W-04 | Right-click the map | Thin rows on top: Set goto here, Add a waypoint here, Clear goto. Then a Rare spawns line. Then two columns of sliders, each showing its %: **Map layers** (Zone art, Terrain, Quest areas, City maps, Dungeon maps, Unexplored areas) and **Icons** (Map icons, Map icon size, Quest icons, Gathering icons, Gathering icon size, Gathering backdrop, Dungeon boss size, Dungeon icon size, Rare icons, Rare icon size). | ☐ |
| M-W-05 | Move each slider, then `/reload` | Each changes its layer or icons as you drag. Test City maps in a city and Dungeon maps on a dungeon map. The sliders under Settings > Map > Map controls > Brightness and opacity match. After `/reload`, every value is kept. | ☐ |
| M-W-06 | Open menus near the bottom and right edges of the screen: the map menu, a player dot's menu, the Dungeons list, a Settings dropdown | They open upwards or to the left, and never run off the screen. | ☐ |
| M-L-01 | Zoom in close, on the small map and on the big map | The ground fills the window to every edge, with icons and trails on top. Note any dark wedge or missing tile, with the zoom and the place. | ☐ |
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

- Gathering Nodes, Treasure, Rare Spawns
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
| Q-09 | Read the tracker's objectives | Drop rates on items that don't always drop, and none on sure drops. A "~" marks a rate recorded from 20 or more corpses that replaced Wowhead's. | ☐ |
| Q-10 | In a city, look at the quest givers | Givers of repeatable quests (cloth donations, Darkmoon Faire) show a blue "?", and their tooltip says "(repeatable)". PvP quests and reputation turn-ins don't show. | ☐ |
| Q-11 | Have a quest with a usable item | A button beside the tracker, which follows the tracker when you drag or resize it. The "nearest quest item" key binding (set it in the game's Key Bindings) uses the item of the nearest tracked quest. | ☐ |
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
| M-E-08 | Leave the big map on the Azeroth view, then on a continent, for a few minutes. Pan and zoom in a zone with many rares and nodes | No frame-rate drop compared with a zone view. | ☐ |

### 2.3 Map layers

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| M-L-05 | Cross to the other continent (boat, zeppelin or portal) with the map zoomed out | The new continent's backdrop and zone art, with nothing left over from the old one. | ☐ |
| M-L-06 | Zephras Isle, zoomed out | Its zones show, with no error. Blank space past its zones is a known gap. | ☐ |
| M-L-07 | In a zone you haven't fully explored, drag Unexplored areas in the map menu | It starts at 35%. At 0% unexplored parts are black; at 100% they look explored. Settings > Map controls has the same slider. `/reload` keeps the value. | ☐ |
| M-L-08 | Zoom out on Hillsbrad Foothills, then on Elwynn Forest or Durotar | Their revealed areas (Tarren Mill, Southshore, Durnholde Keep, ...) sit in the right places, on top of the backdrop. A zone without revealed art shows only the backdrop, with no error. | ☐ |
| M-L-09 | Show a quest whose area lies on a city or dungeon map. For example: dock the Quest Journal on the big map, open Dungeons > Maraudon, and hover a Maraudon quest. Then zone out and in, `/reload`, and repeat a few times | The shaded area always draws over the city or dungeon art, never under it. The two share a frame level, so their order isn't guaranteed. If it ever fails, the fix is a one-line level change. | ☐ |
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
| M-C-17 | Settings > Map > Gathering: click Clear herb (N), then mining, then treasure. Untick "Record the herbs, ore and treasure you gather" and gather | Only your recorded nodes go; the shipped ones stay. With recording off, nothing is added. | ☐ |
| M-C-18 | Settings > Map > Gathering > Import from GatherMate2: with GatherMate2 off; then on; then off again with a `/reload`. Then click Remove import | With it off: a message, no error. With it on: counts of herbs, ore and treasure, and "Using imported data (date)". Switched off again: the nodes stay, with no GatherMate2 popup. Remove import: "Using the map's built-in gathering data". | ☐ |
| M-C-19 | Settings > Map > Navigation > Movement trail: turn it on and walk. Move its three sliders. Stand still | Red-orange dots behind you. The sliders change spacing, count and lifetime. Old dots fade away. | ☐ |
| M-C-20 | With Questie, HandyNotes or GatherMate2 running, open the big map. Turn off Filters > Other addons' pins (big map). Open Alt+M | Their icons show on our big map, and the filter hides them. Blizzard's map still has them, and they work there. | ☐ |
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

### 2.8 Dungeons

Wailing Caverns is a good place to start (levels 17 to 25). Maraudon and Zul'Farrak suit levels 45 to 55.

**Settings and the journal**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-01 | Settings > Dungeons: open each of its five pages (Dungeon Journal, Dungeon mode, Dungeon Run window, Loot & rares, Dungeon maps), hovering the switches | Each page has its switches, with tips. "Open the Dungeon Journal", "Show it now" and "Put it back in place" act at once. "Delete every run", "Reset the current run" and "Clear the wanted loot list" ask for a second click. | ☐ |
| D-02 | Quest Journal > Dungeon Journal tab. Then `/aatlas dungeon` | The tab opens, with a dungeon drop-down, buttons and a page. The command opens it too. | ☐ |
| D-03 | Open the drop-down. Click Show all | Dungeons in level order, coloured by difficulty, with level ranges, plus quest chains ("Chain: ..."). Grey dungeons, and ones whose quests are all too high, are hidden until Show all, then shown greyed. | ☐ |
| D-04 | Pick a chain from the drop-down | Only the Overview and Quests tabs; the page shows the chain's steps. | ☐ |
| D-05 | `/aatlas dungeon wailing`, then `/aatlas dungeon off`, then `/aatlas dungeon help` | Wailing Caverns is focused and the tracker goes to Dungeon mode. Then back to all quests. Then the list of commands. | ☐ |
| D-06 | Click Find group. With LFG Forever loaded, click LFG Forever on Sunken Temple | Find group opens the game's group finder. LFG Forever searches for the dungeon on show (Sunken Temple as "The Temple of Atal'Hakkar"), or just opens. Without that addon the button is hidden. | ☐ |
| D-07 | Overview tab: click its section headings, then `/reload` | Quests, bosses and the best loot on one page. Sections fold and stay folded. | ☐ |
| D-08 | Quests tab | Sections in this order, each only when it has rows: Quests to gather, Leads to (dungeon), Outside (dungeon), Pick up inside (dungeon), Inside (dungeon), Turn in inside (dungeon), Turn in elsewhere, Wanted loot, Done. Cards start folded to the quest's name and state. | ☐ |
| D-09 | Use Collapse all / Expand all at the top of the Quests tab, and each card's +/- | Every card folds to its name with its state on the right (In your log, Pick up, Turn in inside, ...), or they all open. It offers Collapse while any card is open. Each card's own +/- still works. | ☐ |
| D-10 | Read the labels on Quests to gather, Leads to and Turn in elsewhere rows. Check 3 to 5 against the giver's spot on the map | "(Zone - Subzone)" in grey after the name, matching where the giver stands (note any that are wrong, with the quest). A chain that starts elsewhere shows its first step's giver. Chain icons, "(part 2/4)", and "(part 4 in dungeon)" where steps are done inside. | ☐ |
| D-11 | Look at a dungeon whose quests are picked up inside (Wailing Caverns, Maraudon, Sunken Temple, Blackrock Depths) | They're under "Pick up inside", with no (Zone - Subzone) label. | ☐ |
| D-12 | Look at a quest you can't get (class, faction, reputation), and one too high for you | "Why: ..." in words under the name ("needs Friendly with Cenarion Circle", "priests only", ...). "Level nn" on the right. | ☐ |
| D-13 | Use the quest clicks on the Quests tab, on a quest in your log and one that isn't | In your log: the same as the Quest Journal (Q-07). Not in your log: a preview ("You can pick it up now" or "Not available: ..."), route to its giver (the first step's, for a chain), "pick it up first" on Ctrl-click, and a menu where Track is greyed. | ☐ |
| D-14 | Right-click a quest: Copy Wowhead link, then Abandon | The link box. Abandon asks first. | ☐ |

**Enemies and loot**

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-15 | Enemies tab | Bosses with portraits, then rares, then Trash mobs. Dangerous mobs come first, with a red "!" and tags (CC, Heals, Enrages). Portraits are 3D faces, or a skull if your client can't draw them; note which. | ☐ |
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
| D-29 | Click Fast in the title bar | "Fastest order - n stops, ~yards": every pickup, objective and turn-in, in the order that walks least. Each chain's steps stay in order. A trip to the other continent counts as long, so the order doesn't hop continents back and forth. It ends near the entrance, and the arrow follows the first stop. Fast again turns it off. | ☐ |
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
| R-01 | Settings > Advanced > Debug: check "Record quest data as you play" and "Use what was recorded on the map, arrow and tracker" | Both on. | ☐ |
| R-02 | `/aatlas export`, then `/reload` | A chat line confirms it. After the reload, `AzerothAtlas_Export.lua` is in your SavedVariables folder. | ☐ |
| R-03 | Settings > Advanced > Debug > Quest debug mode: pick a region and a zone, simulate its quests, then stop | Pins, areas and tracker rows appear for the simulated quests. Stopping clears them. | ☐ |
| R-04 | Look up a quest on the Debug page, or run `/aatlas quest dump <id>` | Its giver, turn-in, objectives and rules, readable. | ☐ |

---

## 3. Situational

### 3.1 In a group

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| Q-29 | Quest Journal > Party. Use Shared only and Show all, then leave the group | A header per member, then their quests. A member running Azeroth Atlas shows their whole log; one without it shows only the quests you share, with a note. Shared quests say "you too", and clicking one routes to it. Shared only leaves just those; Show all brings back the rest. Out of the group: "You're not in a group." | ☐ |
| Q-30 | Hover a quest you share | Members' progress in the tooltip. The quest text panel lists who has it. | ☐ |
| Q-31 | Settings > Quests > Progress & group has three "Tell my party / raid ..." switches: when I finish an objective; when a quest is ready to turn in; my objective counts as they go up. Turn them on one at a time. With counts on, kill a quest mob, then set "Say the count every this many kills / items" to 5. Finish the quest. Loot several items at once. Then progress while solo | All three start off. Counts: "Quest title: Kobold Vermin slain: 1/10", with our compass icon. Every 5: only at 5/10 and 10/10. A finished objective and "ready to turn in" each come only with their own switch. Messages come about 1.5 s apart. Solo, nothing is sent. | ☐ |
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

### 3.5 Other addons

| ID | Do this | Expect | |
| --- | --- | --- | --- |
| D-64 | With Podium installed, finish a dungeon until Podium shows its awards. Hover the run. Do 6 or more runs. Then play without Podium | Within a few seconds the Runs tab shows your award. Hover lists everyone's award, with the stat. Every run keeps its award (Podium itself keeps only 5). Without Podium: no errors, and simply no awards. | ☐ |
| N-16 | Enable the real TomTom | No errors. TomTom keeps its own arrow, and ours stays out of its way. | ☐ |
| R-05 | A tester runs the Azeroth Atlas Collector companion without the main addon, then with it | Alone, it records quest data. With Azeroth Atlas running, it turns itself off. | ☐ |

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

### 3.7 Quest data fixes, as you pass by

These are data fixes from 1.1.1 and Unreleased. Check them when you're nearby.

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
| Your recordings and the collector's applied (givers, drop rates "~", Morrowgrain, Plaguelands, battleground quests) | 2026-12-02 | Q-09, Q-38, Q-42 to Q-44, Q-47 |
| The icon bar answers the mail icon's `Layout()` call (no error on every mail change) | 2026-12-02 | C-06 |
| The error log keeps only our errors | 2026-12-02 | C-07, C-05 |
| The rare window no longer writes the global `_` | 2026-12-02 | D-54, C-02 |

---

## 5. Decisions waiting for you

1. **Changing zone while browsing the big map** (old big map test 11.4). Today, if you're browsing another zone and then fly or hearth somewhere new, the view stays on what you were browsing. The alternative is to snap back to you on every zone change. Shrinking or closing the big map already snaps back (your choice, 2026-11-17). Which way?
2. **Guard directions** (M-C-15). The game call behind it was never confirmed to work on Forever. If no guard ever produces a flag, should the Guard Directions filter row go, or stay in case a client update turns it on?
3. **RareScanner alongside ours** (D-63). With both running you get two alerts and two windows. Keep both, or have ours skip its popup when RareScanner is loaded?
4. **The old test docs.** Once you've looked over the coverage map below: delete them, or move them to `Docs/Testing/Archive/`? Git keeps their history either way.

---

## 6. Already confirmed

| When | What | From |
| --- | --- | --- |
| before 2026-11-10 | The Phase 5 to 7 test docs (they were removed once they passed) | |
| 2026-11-10 | Mailbox and innkeeper positions, and the per-faction filter | Phase 9 |
| 2026-11-10 | Gathering icons per species, with a tooltip giving the skill level in colour | Phase 9 |
| 2026-11-10 | Close-zoom detail tiles in the right place on the right continent | Phase 9 |
| 2026-11-10 | The icon bar collects addon and Blizzard buttons without duplicates, and the mail button works in it | Phase 9 |
| 2026-11-10 | The map's right-click menu no longer causes a taint popup | Phase 9 |
| 2026-11-11 | Goto: the trail arrows point the right way, and arriving gives a chat line and a sound | Phase 9 |
| 2026-11-11 | Live blips: no taint popup when toggling tracking, opening the map or fighting, and the blips line up | Phase 9 |
| 2026-11-11 | "Is this node up right now?" can't be read by addons: researched and closed | Phase 9 |
| 2026-11-11 | Your zone's revealed art at full brightness (screenshot `WoWScrnShot_111126_221032`) | Phase 14 |
| 2026-11-11 | Terrain fills the window at every size, up to its 40-tile cap, and never dims by itself (your rule, kept) | Phase 12 |
| after 2026-11-11 | Every zone of the continent stitched together | Phase 14 |
| 2026-11-29 | The 1.1.0 Dungeon Journal in real Sunken Temple runs. What broke became 1.1.1, whose fixes are tested above | 1.1.0 plan |

---

## 7. Retired

Retired items aren't tests any more. The change that made each one out of date is given, with the test that now covers that ground.

| Old item | Why it's retired | Now |
| --- | --- | --- |
| Phase 8: setup (debug overlay fields) and "known non-goals" | Written when only outdoor zones had a map. Cities, dungeons, caves and battlegrounds have maps now. | M-E-01 to M-E-05, M-E-09 |
| Phase 10: 1 (General / Style tabs, 380 x 440), 3 (nine rows), 13 (same look as before step 14) | The Settings window was redesigned on 2026-11-29, and the Style rows changed on 2026-11-18. "Same as before step 14" no longer means anything. | S-01, S-03, S-07 |
| Phase 11: 1b, the title-bar layer checkboxes and their sync with slash commands | The checkboxes and the Filter button left the title bar on 2026-11-16. | M-L-04, M-W-17 |
| Phase 11: 2, "characterise the dark wedge" | The terrain grid became dynamic (Phase 12, confirmed). A wedge now would simply be a bug. | M-L-01 |
| Phase 11: 3, "Art's own tile grid has no gaps" | Zone-level art tiles were removed on 2026-11-11. | — |
| Phase 11: 5, "icons raise above the live patch" | Reversed on purpose on 2026-11-11: the radar is drawn above the icons. | M-L-12 |
| Phase 11: 5, "note whether trails render under the sweep" | Now by design: trails are icons, below the radar. | M-L-12 |
| Phase 13: phases 1, 2, 3 and 6 | Zone-level art tiles were removed on 2026-11-11 (the doc says so itself). | — |
| Phase 13: 7, and Phase 14: 7 (Terrain unchanged pixel for pixel) | Terrain coverage was confirmed after both changes. | M-L-01 |
| Phase 14: 2's first item, and 9 (recently visited zones) | That list was removed the same day; every zone of the continent draws. | Confirmed; M-E-08 |
| Phase 14: 3, "no dimming anywhere" | Since 2026-11-18 the Unexplored areas slider sets how dark unexplored parts are (35% by default). | M-L-07 |
| Phase 14: 7's second item, and 11's first (icon frame levels) | The levels have been reworked since; see [Architecture page 4](../Architecture/04-Map-Layers.md). | M-L-10 |
| Carbonite 1.27.1 and 1.27.2 (no node glow) | Checked in code on 2026-12-02: `GATHER_GLOW_ENABLED = false`, and the Gathering page has no glow settings. Parked as GitHub issue #2. | — |
| Carbonite 2.15.6 ("a mob that only drops a quest item gets no line") | No longer quite true: since 2026-11-25 hand-placed drops add a line. | Q-23 |
| Carbonite intro ("none of it tested or committed"; `Compare-Carbonite.md`); Leatrix intro (`Compare-Leatrix.md`) | Both were committed long ago, and the Compare docs are deleted. | — |
| Big map 6.1 (16 swatches), 6.7 (the Blizzard-frame checkbox is gone), 6.8 (the Window Skin row) | Since 2026-11-18 the Style page has Minimap Theme and Big Map Theme rows, each holding the window skins and the map themes. | S-03, S-04, M-W-19 |
| Big map 8.5 ("resolved via db-se" in the dump) | The quest data was rebuilt on 2026-12-02. The in-game checks stay. | Q-26 |
| Big map 9.5 (a profile with the old Alliance, Horde or Neutral choice) | A one-time conversion: your profile was converted on 2026-11-17. | — |
| Big map 10.1 and 10.3 (the theme files and `Themes.md`) | File checks, done on 2026-12-02: the 12 images are in `Gfx/Themes/Leatrix/`, and `Docs/Themes.md` is there. | — |
| Big map 11.3 (shrink while browsing: undecided) | Decided on 2026-11-17: back to My Map. | M-W-13 |
| Big map, last line: open tests from the old claude.ai in-game plan (dungeon tiles, portraits, boats and zeppelins, party badges, quest right-click menu) | All covered here. | M-E-04, D-41, D-15, M-C-09, Q-29, Q-06, Q-07 |
| 1.1.0: 0.2 (version 1.1.0), 0.3 (Settings > Quests' Dungeon Journal section, 11 boxes), 0.4 (Settings > Map's filter list) | 1.1.1 shipped, and the Settings window was redesigned. | C-01, D-01, M-C-06 |
| 1.1.0: 3.43 (a run opens below), 3.44 (deleted at once), 4.1 (dungeon name in the header), 4.2 ("Picked up inside" while gathering), 5.3 (the run row in the tracker), 6.2 ("(down)" after the boss) | All changed in 1.1.1. | D-24, D-25, D-26, D-30, D-34, D-46 |

Names and paths that moved. Old docs use the left column:

| Old | Now |
| --- | --- |
| Settings > Map: Map layers, Players, the filter list | Settings > Map > Layers & icons |
| Settings > Map: Mouse clicks, Brightness and opacity, In combat, Big map (M) | Settings > Map > Map controls |
| Settings > Map: Navigation, Movement trail | Settings > Map > Navigation |
| Settings > Map: Gathered nodes, Import from GatherMate2(_Data) | Settings > Map > Gathering |
| Settings > Quests: Quest list and tracker | Settings > Quests > Quest Journal |
| Settings > Quests: Quest progress | Settings > Quests > Progress & group |
| Settings > Quests: Dungeon Journal section | Settings > Dungeons (five pages) |
| Settings > Quests: Quest data; Settings > Debug | Settings > Advanced > Debug |
| Settings > Style | Settings > General > Style |
| Map title bar: Terrain, Art Map and Base checkboxes, Filter button | Settings > Map > Layers & icons; big map toolbar > Filters |
| Auto-follow checkbox | Center and Follow on the map's title bar |
| Tile Map Brightness, Terrain Brightness, Gathering Icon Backdrop Opacity | Zone art, Terrain, Gathering backdrop (map right-click menu) |
| "Art Map" in Phase 11 to 13 | Base (the continent backdrop); "Art Map" now means the zones' revealed art |
| Quest List | Quest Journal |

---

## 8. Coverage map: every old item

Where each item in the old docs went. "Confirmed" and "retired" are explained in sections 6 and 7.

**Release-1.1.0-TestPlan.md**

| Old items | Now |
| --- | --- |
| 0.1, 0.2 | C-01 |
| 0.3 | D-01 |
| 0.4 | M-C-06, M-W-04 |
| 0.5 | Sections 3.4 and 3.5 |
| 1.1 to 1.10 | Q-01 to Q-04 |
| 2.1 to 2.8 | D-02 to D-05 |
| 3.1, 3.2 | D-07 |
| 3.3 | D-08 |
| 3.4 to 3.6 | D-10 |
| 3.7 | D-11 |
| 3.8, 3.9 | D-12 |
| 3.10 | D-65 |
| 3.11 to 3.19 | D-13, D-14, Q-18, Q-19, Q-32 |
| 3.20 to 3.25 | D-15, D-16 |
| 3.26 to 3.33 | D-17, D-48 |
| 3.34 to 3.41 | D-19 to D-22 |
| 3.42 | D-23 |
| 3.43 | D-24 |
| 3.44 | D-25 |
| 4.1 | D-26 |
| 4.2, 4.9, 4.10 | D-30 |
| 4.3 to 4.7 | D-28 |
| 4.8 | D-27 |
| 5.1 | D-33 |
| 5.2 | D-53 |
| 5.3 | D-34, D-35 |
| 5.4, 5.5 | D-37 |
| 5.6 | D-39 |
| 5.7 | D-41 |
| 5.8 | D-40 |
| 6.1 | D-44 |
| 6.2, 6.8 | D-46 |
| 6.3 to 6.5 | D-45 |
| 6.6 | D-49 |
| 6.7, 6.10 | D-50 |
| 6.9 | D-47 |
| 6.11 | D-51 |
| 7.1 to 7.4 | D-64 |
| 8.1, 8.2 | D-54 |
| 8.3 to 8.6 | D-55 |
| 8.7, 8.8 | D-56 |
| 8.9 to 8.12 | D-57 |
| 8.13, 8.14 | D-58 |
| 9.1 to 9.3 | D-59 |
| 9.4, 9.5, 9.11 | D-60 |
| 9.6 to 9.8 | D-61 |
| 9.9 | D-62 |
| 9.10 | D-63 |
| 10.1, 10.2 | M-C-21 |
| 10.3 to 10.5 | M-C-22 |
| 10.6 | M-C-30 |
| 10.7, 10.9 | M-C-23 |
| 10.8 | M-W-04, M-W-05 |
| 10.10 to 10.12, 10.14 | M-C-24 |
| 10.13 | M-E-08 |
| 11.1 | Q-07 |
| 11.2 | Q-13, Q-29, R-03 |
| 11.3 | Q-06 |
| 11.4 | M-W-04 |
| 12.1 | M-E-05 |
| 12.2 | M-E-09 |
| 12.3 | Q-47, M-L-09 |
| 12.4 | R-01, R-02 |
| 12.5 | R-03 |
| 12.6 | M-C-18 |
| 12.7 | Q-30 |
| 12.8 | Q-09 |
| 12.9, 13.1 | C-05 |
| 13.2 | C-02 |
| 13.3 | C-04 |

**BigMapPhaseTestPlan.md**

| Old items | Now |
| --- | --- |
| 1.1 to 1.3 | M-W-01 |
| 1.4, 1.5 | M-W-07 |
| 1.6 | M-W-08 |
| 2.1, 2.2 | M-W-09 |
| 2.3, 2.4 | M-W-10 |
| 2.5, 2.6 | M-W-11 |
| 2.7, 2.8 | M-W-12 |
| 3.1 to 3.4 | M-W-14 |
| 3.5 to 3.7 | M-W-15 |
| 3.8 | M-W-16 |
| 4.1 to 4.7 | M-C-11 |
| 5.1 | M-W-17 |
| 5.2 to 5.8 | M-W-18 |
| 6.1, 6.7 | Retired; S-03 |
| 6.2 to 6.6 | M-W-19 |
| 6.8 | Retired; S-04 |
| The theme table | M-W-20 |
| 7.1 to 7.3 | Q-08 |
| 7.4 to 7.12 | Q-12 |
| 8.1 to 8.4, 8.6, 8.7 | Q-26 |
| 8.5 | Retired |
| 9.1 to 9.4 | M-C-12 |
| 9.5 | Retired |
| 9.6 | M-C-02 |
| 10.1, 10.3 | Retired (checked) |
| 10.2 | C-01 |
| 11.1 | M-E-01 |
| 11.2 | M-E-04 |
| 11.3 | M-W-13 |
| 11.4 | Decision 1 |
| 11.5 | M-E-08 |
| 11.6 | C-04 |

**Carbonite-Features.md**

| Old items | Now |
| --- | --- |
| 1.2.1 to 1.2.4 | M-C-01, M-C-02, M-C-06 |
| 1.4.1, 1.4.2 | M-C-05 |
| 1.6.1 to 1.6.5 | N-06 |
| 1.8.1 to 1.8.4 | N-07 |
| 1.9.1 to 1.9.5 | N-03 |
| 1.9.6 | N-04 |
| 1.9.7 | N-05 |
| 1.9.8 | N-16 |
| 1.10.1 to 1.10.4 | N-13 |
| 1.10.5 | N-15 |
| 1.11.1, 1.11.2, 1.11.4, 1.11.5 | N-08 |
| 1.11.3 | N-14 |
| 1.12.1 to 1.12.5 | M-W-21 |
| 1.14.1 to 1.14.5 | M-W-22 |
| 1.15.1 to 1.15.3 | M-C-19 |
| 1.19.1 to 1.19.3 | M-C-20, C-03 |
| 1.21.1 to 1.21.4, 1.21.6, 1.21.7, 1.21.11 | M-W-04, M-W-05 |
| 1.21.5 | M-L-07 |
| 1.21.8 to 1.21.10 | M-W-06 |
| 1.25.1 to 1.25.4 | M-C-16 |
| 1.25.5, 1.25.6 | M-C-17 |
| 1.26.1 to 1.26.4 | M-C-18 |
| 1.27.1, 1.27.2 | Retired (checked in code) |
| 1.28.1 to 1.28.4 | M-C-27 |
| 1.28.5, 1.28.6 | M-C-28 |
| 2.3.1 to 2.3.6 | Q-29 |
| 2.4.1 to 2.4.5 | Q-13 |
| 2.5.1 to 2.5.4 | Q-14 |
| 2.5.5 to 2.5.7 | Q-15 |
| 2.6.1, 2.6.1b, 2.6.2, 2.6.3 | Q-16 |
| 2.6.4 | Q-27 |
| 2.7.1 to 2.7.4, 2.7.6 | Q-18 |
| 2.7.5 | Q-19 |
| 2.11.1, 2.11.2 | Q-20 |
| 2.11.3, 2.11.4 | N-11 |
| 2.12.1 to 2.12.6 | Q-31 |
| 2.13.1 to 2.13.5 | Q-21 |
| 2.15.1 to 2.15.5 | Q-22 |
| 2.15.6 | Retired; Q-23 |
| R.1 | C-02 |
| R.2 | C-03 |
| R.3 | C-04 |
| R.4 | N-10 |

**Leatrix-Features.md**

| Old items | Now |
| --- | --- |
| 1.1 to 1.4 | M-C-07, M-C-06 |
| 2.1 to 2.3 | M-C-08 |
| 3.1 to 3.3 | M-C-09 |
| 4.1 to 4.5 | M-C-10 |
| 5.1 to 5.6 | M-W-23 |
| 6.1 to 6.5, 6.7 | M-W-24 |
| 6.6 | M-W-06 |
| 7.1 to 7.5 | M-L-07 |
| 8.1 to 8.6 | D-41 |
| 9.1, 9.2 | M-C-13 |
| 10.1 | C-03 |
| 10.2 | M-C-06 |
| 10.3 | M-W-25 |

**Phase8-WorldArtCanvas.md**

| Old items | Now |
| --- | --- |
| Tests 1, 2, 4 and 5 (art shows, moves with the marker, marker direction, no flicker) | M-E-01 |
| Test 3 (zone crossing) | M-E-02 |
| Setup and non-goals | Retired |

**Phase9-IconsAndUI.md**

| Old items | Now |
| --- | --- |
| Native blips: step 1 and alignment | Confirmed |
| Native blips: later radar and edge fixes | M-L-11 |
| Radar sweep | M-L-11, M-L-12 |
| "Node active?" research | Confirmed closed |
| Duplicate nodes | M-C-04 |
| Guard directions | M-C-15 |
| Entrance, zone transition and flight master icons | M-C-03, S-07 |
| Bankers, mailbox icon, auctioneers | M-C-01 |
| Filter button and menu | M-W-17, M-C-06 |
| Zoom button restyle | M-W-02 |
| Gathering icon sliders | M-C-04, M-W-05 |
| Auto-follow | M-W-03 |
| Goto menu rows | M-W-04 |
| Corpse grave icon | N-09 |
| Taint popup | C-02 |
| Spirit healers | M-C-14 |
| Service icon tooltips | M-C-02, M-C-03 |
| The seven [x] items | Confirmed |

**Phase10-StyleTab.md**

| Old items | Now |
| --- | --- |
| 1 | Retired; S-01 |
| 2 | S-02 |
| 3 | Retired; S-03 |
| 4 | S-04 |
| 5 to 8 | S-03, S-05 |
| 9 | S-05, S-07 |
| 10 | S-05 |
| 11, 12 | S-06 |
| 13 | Retired; S-07 |

**Phase11-MapLayering.md**

| Old items | Now |
| --- | --- |
| 1 (Terrain above Art; threshold hand-off) | M-L-01, M-L-03 |
| 1b, checkboxes | Retired; M-L-04 |
| 1b, chrome | M-W-02 |
| 2, isolation | M-L-04 |
| 2, wedge | Retired; M-L-01 |
| 3, isolation | M-L-04 |
| 3, tile gaps | Retired |
| 3, re-check | M-L-03 |
| 4 (icons above, trails) | M-L-01 |
| 5 (radar regression) | M-L-11 |
| 5 (icons above the patch, trails under it) | Retired; M-L-12 |

**Phase12-TerrainCoverage.md**

| Old items | Now |
| --- | --- |
| 1, 2, 3, 4 | Confirmed |
| 3b (the slider) | M-W-04, M-W-05 |
| 5, toggles | M-L-04 |
| 5, icons, radar and trails | M-L-01, M-L-11 |
| 5, frame rate | M-E-08 |

**Phase13-ContinentArt.md**

| Old items | Now |
| --- | --- |
| 1, 2, 3, 6 | Retired |
| 4 | M-L-05 |
| 5 | M-L-06 |
| 7 | Retired; M-L-01 |
| 8 | M-L-04 |

**Phase14-ZoneOverlays.md**

| Old items | Now |
| --- | --- |
| 1 | Confirmed |
| 2, first item | Retired |
| 2, all zones | Confirmed |
| 2, crossing continents | M-L-05 |
| 3 | Retired; M-L-07 |
| 4 | M-L-08 |
| 5 | M-L-08 |
| 6 | M-L-05 |
| 7, Terrain | Retired; M-L-01 |
| 7, icon order | M-L-10 |
| 8 | M-L-04 |
| 9 | Retired; M-E-08 |
| 10, first two items | M-L-02, M-L-04 |
| 10, flat patches | M-L-08 |
| 11, icon cluster | M-L-10 |
| 11, gather backdrop | M-C-04 |
| 11, radar on top | M-L-12 |
| 11, chrome | M-L-12, M-W-02 |
