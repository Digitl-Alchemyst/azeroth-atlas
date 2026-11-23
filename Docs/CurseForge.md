# Azeroth Atlas — CurseForge Listing

Everything the CurseForge "Create Project" form and the first file upload ask for, in the order you'll meet them. Copy each block into its field. The **Description** section is written to paste straight into CurseForge's rich-text editor: open this file in a Markdown preview (VS Code: `Ctrl+Shift+V`), select the rendered text and copy it, so the headings, bold and bullet lists carry over.

---

## 1. Project basics

**Game:** World of Warcraft

**Project type / class:** Addons

**Project name:**
Azeroth Atlas

**Project URL slug** (if asked):
azeroth-atlas

---

## 2. Summary (short description)

Shown in search results and addon lists. Keep it to one line.

> A full map, minimap and questing companion for WoW Forever: rich zoomable map, quest tracker and arrow, gathering nodes, dungeon maps and travel routes.

Shorter backup, if the form cuts it off:

> Map, minimap and questing companion for WoW Forever: zoomable map, quest tracker, arrow, gathering nodes and dungeon maps.

---

## 3. Description (long, paste as rich text)

*Copy everything from the heading below down to the end of the Credits list.*

### Azeroth Atlas

**One map, one minimap and one questing companion, built for WoW Forever.**

Azeroth Atlas replaces the stock map and minimap with a single resizable, zoomable map window you can pan anywhere, and adds the questing tools you'd otherwise need several addons for. It started as a port of Carbonite's map engine and grew from there, with features from Leatrix Maps and others brought together in one place.

#### The map

- **One window, two sizes.** Press **M** to switch between a small minimap-style window and a big map. Drag any edge or corner to resize it, drag the map to pan, and scroll to zoom.
- **Rich, seamless terrain.** Zone art up close, continent art further out, and the client's own detailed minimap tiles when you zoom in, so you can pan edge to edge without gaps.
- **Hides the Blizzard minimap** (optional, remembered between sessions).
- **15 map themes**, plus brightness and opacity sliders for every layer.
- **Filter menu.** Turn each icon type on or off.

#### Icons on the map

- Flight masters, innkeepers, mailboxes, bankers, auctioneers, spirit healers and trainers
- Dungeon and raid entrances, zone transitions, portals, trams, boats and zeppelins
- Herb, mining, fishing and treasure nodes with real per-species icons, and a tooltip showing the skill needed, coloured against your own skill
- Records the nodes you gather yourself
- Party, guild and friends on the map (optional)
- Subzone names, zone level ranges and a movement trail

#### Dungeon maps

- Maps for the classic dungeons **and** WoW Forever's own new ones
- Boss and rare pins with portraits, entrances and links between levels
- Switches level automatically as you move between rooms

#### Questing

- **Quest tracker** with chain parts ("part 2/4"), quest IDs and dailies
- **Quest list** (press **L**) with search, a Party tab and a quest text panel
- **Quest pins and shaded quest areas** on the map
- **Routing arrow** that takes you to the next objective or turn-in, including smart routing between several quests
- **Use-quest-item key.** Bind one key that uses the item for your nearest quest.
- Progress messages, a quest-complete sound (your choice of eight), and quest info in tooltips

#### Travel and waypoints

- Travel routes that use flight paths, and following your flight on the map
- `/way` waypoints, with optional TomTom compatibility
- Track another player on the map

#### Getting started

- **M** opens the map and switches between small and big.
- **L** opens the quest list.
- **/aatlas** lists every command. **/aatlas settings** opens the settings window.

#### Notes

- Built for **WoW Forever**.
- No other addons are required. Everything it needs is built in.
- Works alongside Leatrix Maps (it uses Leatrix's art for WoW Forever's new dungeons when Leatrix Maps is installed) and TomTom.
- This is an early release. Please report bugs on the Issues page with a screenshot and, for quest problems, the output of `/aatlas quest dump <questID>`.

#### Credits

Azeroth Atlas stands on the work of these projects:

- **Carbonite**: map engine, window code and quest data (GPL-3.0)
- **Leatrix Maps** by Leatrix: map themes, dungeon pins and dungeon art, used with the author's permission
- **GatherMate2 / GatherMate2_Data**: gathering node positions and icons (GPL)
- **Questie / QuestieDB**: WoW Forever zone data (GPL-3.0 terms)
- **ForeverDungeonRoutes** by Checkov23: dungeon room data (MIT)
- **Ace3** libraries

---

## 4. Categories

You can choose up to **4**. Pick from CurseForge's dropdown; the names below are the closest matches I know of, so use the nearest one if the wording differs.

| Slot | Category |
| --- | --- |
| Primary (main) | **Map & Minimap** |
| 2 | **Quests & Leveling** |
| 3 | **Professions** (for the gathering nodes) |
| 4 | **Miscellaneous** (or leave empty) |

---

## 5. License

**GNU General Public License v3.0 (GPL-3.0)**

This isn't optional. Azeroth Atlas contains code ported from Carbonite, which is GPL-3.0, and the GPL requires anything built from it to use the same license. Also add a `LICENSE` file with the GPL-3.0 text to the repo before the first upload.

---

## 6. Links

| Field | Value |
| --- | --- |
| Source code | https://github.com/Digitl-Alchemyst/azeroth-atlas |
| Issues | https://github.com/Digitl-Alchemyst/azeroth-atlas/issues |
| Wiki | leave empty |
| Donation | leave empty, or your own link |

**Heads-up:** the GitHub repo is **private**, so these links will be broken for everyone else. Either make the repo public before publishing, or leave both fields empty and let people report bugs in the CurseForge comments.

---

## 7. Logo (project avatar)

- Square (1:1), **at least 400 × 400 px**. 512 × 512 PNG is a safe choice.
- It must be your own artwork. CurseForge rejects the game's logo, generic game art, or another project's avatar.
- Idea: a compass rose or folded map, with "AA" or a small Azeroth outline.

---

## 8. Screenshots / gallery (after the project is created)

You already have these in `Screenshots/`:

| File | Caption |
| --- | --- |
| `Stranglethorn Vale Map.jpg` | The big map: Stranglethorn Vale |
| `Stranglethorn Vale.jpg` | The small map window |
| `Quest Tracker Map.jpg` | Quest tracker and quest pins on the map |
| `Quest.jpg` | Quest list and quest text panel |
| `quest and gathering off.jpg` | The map with quest and gathering icons filtered off |

Worth adding: a dungeon map with boss pins, the routing arrow, and the theme picker.

---

## 9. Project settings

| Setting | Choose |
| --- | --- |
| Allow comments | On |
| Allow distribution (CurseForge app / third parties) | On |
| Allow donations / rewards program | Your choice |

---

## 10. First file upload

| Field | Value |
| --- | --- |
| File | A `.zip` with one top-level folder named exactly **`AzerothAtlas`** (see "Packaging" below) |
| Display name | Azeroth Atlas 0.1.0-beta |
| Release type | **Beta** (Alpha if you'd rather signal "very early") |
| Game version | The WoW Forever version, **Interface 16001**. Pick whichever entry in the game-version list matches; if it's unclear, check the version Leatrix Maps or Questie use for their Forever files. |
| Related projects | *Optional dependency:* Leatrix Maps. *Optional dependency:* TomTom. Nothing is required. |
| Changelog | Paste the block below |

**Changelog for the first upload:**

> **0.1.0-beta: first public release.**
>
> - Resizable, zoomable map and minimap window (M), with 15 themes and per-layer brightness
> - Service, travel, dungeon-entrance and gathering-node icons, with a filter menu
> - Dungeon maps for classic and WoW Forever dungeons, with boss and rare pins
> - Quest tracker, quest list (L), quest pins and areas, and a routing arrow
> - `/way` waypoints, travel routes and flight following
> - Type `/aatlas` for every command

### Packaging: what goes in the zip

Include the folders and files the game loads:

- `AzerothAtlas.toc`, `Bindings.xml`, `CHANGELOG.md`
- `Compat/`, `Core/`, `Gfx/`, `Libs/`, `Locales/`, `Map/`, `Quest/`, `Settings/`, `Snd/`, `UI/`, `Util/`
- `LICENSE` (once added)

Leave these out, because players don't need them:

- `.git/`, `Docs/`, `Screenshots/`, `Tools/`

Before zipping, change the `.toc`'s `## Version:` from `0.1.0-dev` to `0.1.0-beta` so it matches the upload.

---

## 11. Before you publish: checklist

- [ ] Add a GPL-3.0 `LICENSE` file to the repo.
- [ ] Decide on the repo: make it public, or drop the source and issue links.
- [ ] Make the 400 × 400+ logo.
- [ ] Do an in-game pass on the 2026-11-18 feature batch. `Docs/ROADMAP.md` still lists it as untested, and anything broken should come out of the description or be fixed first.
- [ ] Get a written OK from Leatrix for redistributing the themes, dungeon pins and art on CurseForge (if the earlier permission didn't already cover public release), and keep it somewhere safe.
- [ ] Bump the `.toc` version and build the zip as above.
