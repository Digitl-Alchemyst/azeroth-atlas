# Azeroth Atlas 1.0.1: CurseForge file upload

Everything the CurseForge **Upload File** form asks for, in order. Copy
each value into its field.

The **Changelog** block at the bottom is written to paste into
CurseForge's rich-text editor. Open this file in a Markdown preview (VS
Code: `Ctrl+Shift+V`), select the rendered text from "Azeroth Atlas
1.0.1" to the end, and copy it. The headings, bold and lists carry over.
(Or set the changelog field to Markdown and paste the raw text.)

---

## Fields

| Field | Value |
| --- | --- |
| **File** | `AzerothAtlas-1.0.1.zip`, two top-level folders: `AzerothAtlas` and `AzerothAtlas_Export` (see Packaging) |
| **Display name** | `Azeroth Atlas 1.0.1` |
| **Version** | `1.0.1` (matches the `.toc`'s `## Version: 1.0.1`) |
| **Release type** | **Release** |
| **Game version** | WoW Forever, **Interface 16001** (the same entry 1.0.0 used) |
| **Changelog type** | Rich text (WYSIWYG), or Markdown if you paste the raw text |
| **Changelog** | The block below |
| **Related projects** | *Optional dependency:* Leatrix Maps. *Optional dependency:* TomTom. Nothing is required. |
| **Parent file / additional files** | None |

---

## Packaging: what goes in the zip

Include, inside a folder named `AzerothAtlas`:

- `AzerothAtlas.toc`, `Bindings.xml`, `CHANGELOG.md`
- `Compat/`, `Core/`, `Gfx/`, `Libs/`, `Locales/`, `Map/`, `Quest/`, `Settings/`, `Snd/`, `UI/`, `Util/`
- `LICENSE`, if added

Leave out: `.git/`, `.claude/`, `Companion/`, `Docs/`, `Screenshots/`, `Tools/`, `prompt.md`, `release.md`.

And, as a second top-level folder beside it, `AzerothAtlas_Export`: the
contents of `Companion/AzerothAtlas_Export/` (its `.toc` and `Export.lua`).
It's the load-on-demand companion that gives the quest data export
(Settings > Debug) a file of its own. Without it, exports still work but go
into `AzerothAtlas.lua` with the player's settings.

Not in this zip: `Companion/AzerothAtlas_Collector/`, the standalone quest
data collector for people who can't run the full addon. It ships on its own
as `AzerothAtlas_Collector-<version>.zip`, with one top-level folder
`AzerothAtlas_Collector` holding its `.toc`, `Collector.lua` and
`README.txt`. If someone installs both, it turns itself off.

---

## Changelog

### Azeroth Atlas 1.0.1

#### Quest map

- **Dotted lines now only join quest steps.** A quest whose objective
  is in several places (mobs that spawn in a few spots, a drop found in
  several) no longer gets dotted lines or "1a / 1b" badges. The line now
  runs from one objective to the next, where they lie apart.
- **Escort paths on hover.** Hover an escort's line and the tooltip
  opens with **Escort path: (name)**, then the quest and how the escort
  walks. The line is easier to hit.

#### Quests

- **Gahz'rilla** (Wizzle Brassbolts, Shimmering Flats) and **Tiara of the
  Deep** (Tabetha, Dustwallow Marsh) now show on the map. They were hidden
  until you had done their optional breadcrumbs. 47 quests in all were
  hidden this way, all fixed.
- **The Monster Surfaces** (Riverglades) points at the one spot, 74.6,
  72.2: use the Big Ball o' Bait on the fresh wreckage floating in the
  water there.
- **A Conqueror's Crown** (Desolace): the arrow no longer sends you back
  to Desolace from the Badlands. It goes to the helm's crypt.
- **WANTED: Andre Firebeard** and **WANTED: Caliph Scorpidsting** show on
  Steamwheedle Port's Wanted Poster, not just Gadgetzan's.
- **Khan Shaka** (Warug) is no longer offered on the map before the game
  offers it. It now needs Honored with the Magram (inferred, not yet
  confirmed in game).
- **Mountain of Bones** (Gently Cursed Bones) and **Outcast
  Necromancers** (Orgrul, Desolace) shade the area they're done in, not
  a single point.
- **The Big Payback** (Stranglethorn): the Venture Co. Agent is in the
  house at 42.4, 20.4, and the quest points there.
- **Venom Bottles** (Hinterlands) is picked up at the bottles on the
  table at 31, 57, and its chain is flagged as leading to Zul'Farrak.

#### Dungeon maps

- **Fixed:** switching from level 2 back to level 1 showed an empty map
  (Maraudon, Uldaman and other multi-level dungeons).
- **Fixed:** Zul'Farrak's map didn't draw. It also gains five missing
  bosses: Theka the Martyr, Sergeant Bly, Hydromancer Velratha, Ruuzlu
  and Nekrum Gutchewer.
- **Fixed:** "Uldaman" was listed twice in the dungeon list; one was
  Blackrock Depths. This also fixes the corpse-run arrow after dying in
  BRD.
- **Where every quest is done in Uldaman, Zul'Farrak, Maraudon and
  Krol'dok Stronghold:**
  - The boss that drops what a quest needs gets the gold ring on its
    pin.
  - Pick-ups and places to explore are shaded in the quest's colour,
    with a ring naming the quest, for example Uldaman's gem cache,
    topaz urn, Tablet of Will and the Hidden Chamber. This works in
    other dungeons too (Blackrock Depths, Stratholme, Scarlet Monastery,
    Dire Maul and more).
  - Drops from mobs all over the dungeon, and objectives outside the
    instance, get a note in the tracker and quest list.
