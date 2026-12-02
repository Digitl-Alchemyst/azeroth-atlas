### Azeroth Atlas

**One map, one minimap and one questing companion, built for WoW Forever.**

Azeroth Atlas replaces the stock map and minimap with a single resizable, zoomable map window you can pan anywhere, and adds the questing tools you'd otherwise need several addons for. It started as a port of Carbonite's map engine and grew from there, with support for artwork from Leatrix Maps and many other features for maps and questing brought together in one place.

#### The map

*   **One window, two sizes.** Press **M** to switch between a small minimap-style window and a big map. Drag any edge or corner to resize it, drag the map to pan, and scroll to zoom.
*   **Rich, seamless terrain.** Zone art up close, continent art further out, and the client's own detailed minimap tiles when you zoom in, so you can pan edge to edge without gaps. Blend how you like (custom auto blend distance WIP)
*   **Hides the Blizzard minimap** (optional, remembered between sessions).
*   **15 map themes**, plus brightness and opacity sliders for every layer. + more with Leatrix support
*   **Filter menu.** Turn each icon type on or off.

#### Icons on the map

*   Flight masters, innkeepers, mailboxes, bankers, auctioneers, spirit healers and trainers
*   Dungeon and raid entrances, zone transitions, portals, trams, boats and zeppelins
*   Herb, mining, fishing and treasure nodes with real per-species icons, and a tooltip showing the skill needed, coloured against your own skill
*   Records the nodes you gather yourself
*   Party, guild and friends on the map (optional) Enemies last known location
*   Subzone names, zone level ranges and a movement trail

#### Dungeon maps

*   Maps for the classic dungeons **and** WoW Forever's own new ones
*   Boss and rare pins with portraits, entrances and links between levels
*   Full quest support
*   Switches level automatically as you move between rooms

#### Questing

*   **Quest tracker** with chain parts ("part 2/4"), quest IDs and dailies
*   **Quest journal** (press **L**) with search, a Party tab and a quest text panel
*   **Dungeon journal** Tracks dungeon quest chain progress
*   **Quest pins and shaded quest areas** on the map
*   **Routing arrow** that takes you to the next objective or turn-in, including smart routing between several quests
*   **Use-quest-item key.** Bind one key that uses the item for your nearest quest.
*   Progress messages, a quest-complete sound (your choice of eight), and quest info in tooltips
*   Escort quest routing and ambush points
*   Supports routing with mutiple stop points in sequence 

#### Travel and waypoints

*   Travel routes that use flight paths, and following your flight on the map
*   `Multiple waypoint support with /way` waypoints, with optional TomTom compatibility
*   Track another player on the map
*   Auto routing for nearest quest

#### Getting started

*   **M** opens the map and switches between small and big.
*   **L** opens the quest list.
*   **/aatlas** lists every command. **/aatlas settings** opens the settings window.

#### Notes

*   Built for **WoW Forever**.
*   No other addons are required. Everything it needs is built in.
*   Works alongside Leatrix Maps (it uses Leatrix's art for WoW Forever's new dungeons when Leatrix Maps is installed) and intergrates with TomTom.
*   This is an early release. Please report bugs on the Issues page with a screenshot and, for quest problems, the output of `/aatlas quest dump <questID>`.

#### Addon Credits:

Azeroth Atlas is inspired by the work of these projects:

*   [**Carbonite**](https://www.curseforge.com/wow/addons/carbonite): map engine, window code and quest data (GPL-3.0)
*   [**Leatrix Maps**](https://www.curseforge.com/wow/addons/leatrix-maps) by Leatrix: map themes, dungeon pins and dungeon art, used with the author's permission
*   **[GatherMate2](https://www.curseforge.com/wow/addons/gathermate2) / [GatherMate2\_Data](https://www.curseforge.com/wow/addons/gathermate2_data)**: gathering node positions and icons (GPL)
*   [**ForeverDungeonRoutes**](https://www.curseforge.com/wow/addons/forever-dungeon-routes) by Checkov23: dungeon room data (MIT)
*   [**Ace3** libraries](https://www.curseforge.com/wow/addons/ace3)

Created by: Digital Alchemyst aka [@Aldamir](https://github.com/Aldamir) Nocturna - Horde/PVP