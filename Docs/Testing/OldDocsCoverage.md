# Old test docs: where everything went

2026-12-02. The bookkeeping behind the [test plan](TestPlan.md): what happened to every item in the 11 old test docs in this folder. Only needed until you decide what to do with those docs ([decision 4](TestPlan.md#5-decisions-waiting-for-you)); delete this file along with them.

## Retired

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

## Coverage map: every old item

Where each item in the old docs went. "Confirmed" means it passed before the plan was written; "retired" is explained above. Test IDs point into the [test plan](TestPlan.md); an ID that is no longer there has passed.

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
