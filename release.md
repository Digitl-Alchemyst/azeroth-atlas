# Azeroth Atlas 1.1.0: CurseForge file upload

Everything the CurseForge **Upload File** form asks for, in order. Copy
each value into its field.

The **Changelog** block at the bottom is written to paste into
CurseForge's rich-text editor. Open this file in a Markdown preview (VS
Code: `Ctrl+Shift+V`), select the rendered text from "Azeroth Atlas
1.1.0" to the end, and copy it. The headings, bold and lists carry over.
(Or set the changelog field to Markdown and paste the raw text.)

---

## Fields

| Field | Value |
| --- | --- |
| **File** | `AzerothAtlas-1.1.0.zip`, two top-level folders: `AzerothAtlas` and `AzerothAtlas_Export` (see Packaging) |
| **Display name** | `Azeroth Atlas 1.1.0` |
| **Version** | `1.1.0` (matches the `.toc`'s `## Version: 1.1.0`) |
| **Release type** | **Release** |
| **Game version** | WoW Forever, **Interface 16001** (the same entry 1.0.x used) |
| **Changelog type** | Rich text (WYSIWYG), or Markdown if you paste the raw text |
| **Changelog** | The block below |
| **Related projects** | *Optional dependency:* Leatrix Maps. *Optional dependency:* TomTom. *Optional dependency:* Podium. Nothing is required. |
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

### Azeroth Atlas 1.1.0

#### New: the Dungeon Journal

- **A Dungeon Journal tab** in the Quest Journal, with five tabs:
  **Overview, Quests, Enemies, Loot, Runs**. Every dungeon and wing in
  level order, plus Forever Dungeon Journal's quest chains.
- **Quests:** what to gather for each dungeon, with **(Zone - Subzone)**
  for every giver; quests **picked up inside** in their own section; quests
  you can't get say **why** (class, faction, reputation, an earlier
  quest). Chains you're partway through show the step you're on.
- **Click quests like the Quest Journal:** click for quest text, Shift-click
  to route, Ctrl-click to track, right-click for the menu, Shift-right-click
  to link. Quests not in your log have a menu too.
- **Enemies:** every boss, rare and trash mob with abilities and loot. A red
  **!** marks mobs that CC, heal or enrage.
- **Share mob info:** right-click any mob or boss to **share its dangerous
  abilities with your group**, put them in the chat box, or copy them.
- **Loot:** every drop, with chances and filters. Shift-click links,
  Ctrl-click tries it on, right-click for a menu.
- **Wanted loot:** tick any item. The tracker lists it, and when it drops
  you get a sound, an alert, "Rolling Need on [item]" to your group and a
  popup with **Need / Greed / Pass**.
- **Runs:** every run's time, deaths, XP, gold, kills and loot.
  **Podium** support: every run keeps its awards.

#### New: tracker Dungeon mode

- **The skull** in the tracker's title bar follows one dungeon: the quests
  to gather (nearest first), then the way in, then the run inside (bosses,
  time, XP, gold, wanted loot and rares).
- **Title bar:** a proper minimize button next to the X; the order is now X,
  −, skull, Journal, Auto.

#### New: rares

- **Rare scanner** in dungeons and the whole world: nameplates, mouseover,
  target and the minimap. A window pops up: **click it to target the rare**.
  In combat it opens right after the fight.
- **Rare spawns on the map:** 399 rares and 1,486 spawn spots. Stars pulse
  when the rare is nearby and grey out once it's killed. Hover for level,
  status and loot; click for a waypoint; right-click to share. Turn them on
  or off, resize them and change their opacity from the map's right-click
  menu.
- Rares the game calls rare that aren't in the data are **learned**, with
  where you saw them.

#### Also in this release

- Cave and mine maps; battleground maps.
- Maraudon, Alcaz Prison, Zul'Farrak, Uldaman and Krol'dok quest spots.
- Quest data recording and export; quest debug mode.
- GatherMate2 import adds nodes on top of the shipped ones.
- Party progress in quest tooltips; drop rates on the tracker; a saved
  error log.
- Many quest fixes. The full list is in `CHANGELOG.md`.
