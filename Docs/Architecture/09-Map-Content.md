# 9. What's on the map: services, gathering, rares, players, other addons

Part of the [architecture guide](../ARCHITECTURE.md). 2026-12-02. How these are stacked is on [page 4](04-Map-Layers.md); quest pins and areas are on [page 7](07-Quest-System.md#on-the-map-pins-and-areas); dungeon pins on [page 8](08-Dungeon-Journal.md#the-map-side).

Everything here is drawn by the [map engine](03-Map-Engine.md) or one of its extension files, from bundled data plus what the addon learns while you play.

## Services and travel

| Kind | Data | From | Notes |
| --- | --- | --- | --- |
| Mailbox, innkeeper, banker, auctioneer | `Map/Data/Guide*.lua` | Carbonite's guide data | Your faction and neutral only |
| Flight master | `C_TaxiMap` and the guide data | Game, Carbonite | Your faction and neutral; tooltip names the flight point. Style: tracking icon or Leatrix's faction nodes |
| Spirit healer | `GuideSpiritHealer.lua` | Leatrix Maps (89 graveyards) | |
| Class and profession trainers | `GuideTrainer.lua` | Carbonite (`import_carbonite_trainers.py`) | Only your class's class trainers |
| Dungeon and raid entrances | `GuideDungeonEntrance.lua` | Carbonite | Big map: click to open the dungeon's map; Blackrock Mountain and Ahn'Qiraj give a list |
| Zone exits, boats, zeppelins, portals, trams | `GuideZoneTransition.lua` (+ `TravelLinks` for routing), `ZoneArrowAngles.lua` | Carbonite, Leatrix; angles computed offline | Tooltip names the destination; big map: click to open it. "Other faction's travel" (off by default) shows the other side's, marked "Alliance only" / "Horde only" |
| Caves and mines | `CaveMaps.lua`, `CaveMapsBuilt.lua`, `CaveExits` (shipped and learned), `CaveDoors.lua` | Generated: Blizzard's cave art placed by `gen_cave_maps.py`; caves Blizzard never drew built from the game's indoor minimap pictures by `gen_wmo_cave_maps.py` (Shadow Hold, the Shrine of the Deceiver and Irontree Cavern, Felwood, so far); doorways from each cave's model; mouths learned in play ([page 12](12-Cave-Maps.md)) | Pin on the zone map, at the cave's doorway; opens the cave's map |
| Guard directions | `C_GossipInfo` (`DYNAMIC_GOSSIP_POI_UPDATED`) | Game | A flag where a guard points. Unconfirmed that this client sends it |
| Subzone names | `AreaLabels.lua` | A frozen copy of Carbonite's (made by its own, unpublished build tool) | Fade in as you zoom in; Layers & icons > Subzone names |

`RefreshServiceIcons` re-reads these on a zone change; `UpdateServiceIcons` places them every tick. On a continent or Azeroth view only entrances and transports show, gathered from every zone. Mailboxes and the like would be too many.

## Gathering

The gathering nodes are **our own database**: `Map/Data/Gather{Herb,Mining,Fish,Treasure,Other}.lua`. It was built once from every source we had (Carbonite's camelot pack, GatherMate2_Data's Forever pack, GatherMate2's own recordings, the in-game GatherMate2 import and the nodes we gathered ourselves) and the game reads only it. Nothing reads GatherMate2 at runtime. When a source has a real update, `Tools/one_off_imports/merge_gathermate_data.py` folds it in ([page 10](10-Data-and-Tools.md#one-off-imports-and-snapshots)).

```mermaid
flowchart LR
    subgraph Shipped["Shipped: our database"]
        GH["GatherHerb / Mining / Fish /<br/>Treasure / Other.lua"]
        GI["GatherNodeInfo.lua<br/>node names, icons, skill levels"]
    end
    subgraph Yours["A player's own top-up (account-wide)"]
        REC["GatherRecorder<br/>UNIT_SPELLCAST_SENT + SUCCEEDED<br/>(Herb Gathering, Mining, Opening)"]
        GN[("global.GatheredNodes")]
        IMP[("global.GatherImport<br/>(from GatherMate2)")]
        REC --> GN
    end
    GH --> C["CollectGatherZoneNodes<br/>per group: its switch,<br/>professions you know,<br/>merge nodes within 7 yd"]
    GN --> C
    IMP --> C
    GI --> C
    C --> D["Gather icons, every 0.1 s<br/>each group's size, opacity,<br/>backdrop; dim when far"]
    GN -.->|"merge_gathermate_data.py<br/>bakes them in"| GH
    IMP -.-> GH
```

**Three groups** (`MinimapEngine.GATHER_GROUPS`), each with its own switch and its own icon opacity, icon size and backdrop sliders. They're on Settings > Gathering and in a Gathering column on the map's right-click menu. The switches are also Filter rows.

| Group | Kinds | Shows | Switch (Filter key) | Sliders (profile keys) |
| --- | --- | --- | --- | --- |
| Herbs, ore and fishing | Herb, Mine, Fish | Each kind only if the character has its profession (Herbalism, Mining, Fishing) | Herbs, Ore & Fishing (`Gathering`) | `GatherIconOpacity`, `GatherIconScale`, `GatherBackdropOpacity` |
| Treasure | Treasure: chests, footlockers, giant clams | Always | Treasure (`Treasure`) | `TreasureIconOpacity`, `TreasureIconScale`, `TreasureBackdropOpacity` |
| Other gathering | Other: Un'Goro Dirt Piles, Bloodpetal Sprouts, Blood of Heroes | Always | Other Gathering (`GatherOther`) | `OtherGatherIconOpacity`, `OtherGatherIconScale`, `OtherGatherBackdropOpacity` |

The professions group kept the keys all gathering used to share, so its look is unchanged. Treasure and Other copy those values once (`inherit` in `MapContextMenu.SLIDERS`) and are their own from then on.

- **Recording** (Gathering > Record...): a successful gather stores the node where you stand. Opening counts only for names `GatherNodeInfo` knows as a treasure or an Other node, so doors and quest objects aren't recorded. A node within 10 yards of one you already recorded replaces it. Clear buttons per kind remove only yours.
- **Import from GatherMate2**: copies GatherMate2_Data's nodes and GatherMate2's own recordings into `global.GatherImport`, Other's ids split out of its treasure. After that GatherMate2 can be switched off. Saved data from before the split is sorted the same way on first use (`GatherRecorder`'s `SplitOther`).
- **Duplicates**: the build tool skips a node within 0.5% of a known one of the same species, and the map merges same-species nodes within 7 yards as it draws.
- **Live blips**: with a Find Herbs, Minerals or Fish buff active, the game's own blips show through the radar ([page 4](04-Map-Layers.md#live-blips-and-the-radar)). "Is this node up right now?" can't be read by addons (researched on 2026-11-11, closed). That's also why the **node glow** stays parked: every possible spot would glow (GitHub issue #2; `GATHER_GLOW_ENABLED = false`).

## Rares on the map

`Map/RarePins.lua` draws world rare spawns from `Map/Data/RareSpawns.lua` (generated by `gen_rare_spawns.py` from QuestieDB's rare ranks plus vMaNGOS loot) and spots learned in play. Silver star: rare. Gold: rare elite. They pulse green while nearby, glow yellow if seen in the last half hour, and turn grey when killed ("Killed n min ago"). Only your current zone's stars show on a continent view. Click: waypoint. Right-click: share, copy or waypoint. The detection itself is `DungeonRares` ([page 8](08-Dungeon-Journal.md#rares)); it fires `RARE_SPOTS_CHANGED` when a spot is learned. A spawn a guild or group member's RareScanner reports also makes a star glow, and gives its tooltip a respawn time ([page 11](11-Addon-Messages.md#rarescanner)). Settings: filter "Rare Spawns", sliders "Rare icons" and "Rare icon size", a toggle row in the right-click menu.

## Players

| Who | Colour | Position from |
| --- | --- | --- |
| Party (and your raid sub-group) | blue | The game (`C_Map.GetPlayerMapPosition` with the unit) |
| Raid | orange | The game |
| Guildmates running Azeroth Atlas | green | Their addon tells the guild (hidden addon message `P|map|x|y|class|level|guid|name`) |
| Friends running Azeroth Atlas | yellow | Hidden whispers, a couple every 2 seconds, each friend every 10 s or more; only believed from someone on your friends list |
| Enemy players | red, or their faction emblem | **Your** position when you last saw them (target, mouseover, nameplate, combat), fading over two minutes |
| You and your group in a battleground | | The game's own unit-position frame, drawn into our map |

Sharing your position: Layers & icons > Share my position with my guild / with online friends. Never sent from inside an instance. Right-click a dot to track (arrow and blue trail), whisper, invite, or report AFK in a battleground ([page 6](06-Navigation-and-Routing.md#players-on-the-map-you-can-track)).

## Other addons' pins

`Map/AddonPins.lua` shows pins that Questie, HandyNotes, GatherMate2 and others put on Blizzard's world map through the HereBeDragons-Pins library. They're redrawn on our **big map only**, and Blizzard's map keeps its own copy. They sit just under our own icons ([layer +5](04-Map-Layers.md)): where one marks the same spot as ours, such as TomTom's quest waypoint on our turn-in, ours shows and takes the hover. Filter: "Other addons' pins (big map)". The real TomTom's pins have their own rules (Navigation > TomTom, [page 6](06-Navigation-and-Routing.md)): all or none, only in your zone, and its automatic quest waypoint hidden unless you allow it; they're told apart by the library's registry (`worldmapPinRegistry[TomTom]`) and the waypoint each pin carries (`icon.uid.from`).

## Your movement trail

Navigation > Movement trail: red-orange dots where you've walked. The spacing, maximum count and lifetime are sliders (`ShowTrail`, `TrailYards`, `TrailCount`, `TrailSeconds`).

## Addon messages between players

Guildmates' and friends' dots come from position messages other copies of Azeroth Atlas send. All the addon's messages, what each carries and how receivers check them: [page 11](11-Addon-Messages.md).
