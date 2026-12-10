# Changelog

All notable changes to Azeroth Atlas are logged here, newest first. Work
in progress goes under **Unreleased** until a version ships; it then gets
that version's number and date. Within a version, entries are dated and
grouped by area.

## Unreleased

- **2026-12-10: Rexxar's turn-in follows his road, not Shadowprey Village.**
  The Champion of the Horde (the Horde's Onyxia attunement) had its turn-in
  pin and the arrow on Shadowprey Village, where the data put Rexxar; he
  walks the road from northern Feralas through Desolace into Stonetalon, the
  blue line on the map. Now there's no pin at Shadowprey, the arrow heads for
  the nearest point of his line and says "follow the blue line", and the
  Dungeon Journal says he walks the blue line (user: "get rid of the ping in
  shadowprey and just direct players to follow the blue line"). His "!" for
  Mistress of Deception sits on his road too. New hand fix `wanders` (npc),
  for any other NPC with no fixed spot.
- **2026-12-10: Deploy installs the same files as the release zip** (the
  Docs and Screenshots folders too), so the CurseForge app sees the game
  folder's copy as the version it has.

## 2.0.0 (2026-12-10)

- **2026-12-10: Keys and attunements have their own pages; Forever Dungeon
  Journal 3.0.5's loot, notes and Shaper's Terrace fix.**
  - New pages in the Dungeon Journal's menu, like Onyxia Attunement (user:
    "give the key to scholo and any other atunment their own section like
    ony attunment"): Key to Scholomance, Seal of Ascension (Upper Blackrock
    Spire's door), Shadowforge Key (Blackrock Depths' shortcuts), Molten
    Core Attunement and Krol'dok Compound Key (Krol'dok Stronghold's
    shortcut). Each lists its last quest with the chain before it. A
    dungeon's Overview links its pages under "Keys and attunements"
    (Zul'Farrak: its Mallet). The two Key to Scholomance quests, new in
    3.0.5, are on their page only, not Scholomance's list (hand fix
    `journal_drop`); the others are done in a run, so they stay on their
    dungeon's list too.
  - Loot from 3.0.5: Fineous Darkvire drops Master Builder's Shirt, Warder
    Stilgiss Verek's Loyal Wraps, Cookie Cat Carrier (Siamese); Phalanx no
    longer lists Golem Skull Helm (Magmus still does) or Rockfist; Shaper's
    Terrace's seven trash drops are confirmed, no longer "probable".
  - Notes from 3.0.5: Mother's Milk (set your hearthstone to Kargath), Urok
    Doomhowl (where the pike is), Warlord's Command (starts from his Command
    in your bags), Rot and Regret (leads to a quest outside Razorfen Downs
    you can solo), Finkle Einhorn (appears once someone skins The Beast),
    and Scholomance's description (the Skeleton Key comes from The Key to
    Scholomance).
  - Shaper's Terrace: the game calls the Izha'Rel and Tor'Rel fight
    "Ravasaur Hunters"; that name now finds them, so the run window ticks
    them off.
  - The Barrow Deeps' Well of Sorrow is the boss's real name (user), not
    LoreForever's "Deepscar Matriarch".
  - The import tools read Forever Dungeon Journal 3.0.5 now (a saved copy,
    with its boss portraits).

- **2026-12-10: Raids. Hyjal Summit, The Barrow Deeps and Onyxia's Lair
  (open on Forever since 2026-12-09) have a Raids tab in the Dungeon
  Journal and entrance icons on the map.**
  - The Dungeon Journal has two sub-tabs along its top, Dungeons and Raids
    (user: "give them their own sub tab so we can swap between raid and
    dungeon"). Each comes back to the page it last showed; Raids opens on
    the raid you're in. A raid's page has the same tabs as a dungeon's: its
    size and level, its ways in (click one for a waypoint), the bosses,
    quests and your runs. Onyxia's Lair links its attunement chain page.
  - Hyjal Summit: 20 players, 13 bosses, entrance on Mount Hyjal at 85.0,
    33.0. The Barrow Deeps: 10 players, 8 bosses, three ways in (user): up
    the ramp at the north end of the Tainted Foothills (Mount Hyjal 68.87,
    62.47), in the ruins south of Lake Kel'Theril (Winterspring 49.79,
    47.16), and behind Varrox Bleakhoof at the end of Blackmaw Hold (a raid
    entrance pin on that level of the dungeon map). Onyxia's Lair: Onyxia,
    with her portrait, and four quests (the two Head of Onyxia turn-ins, A
    Proper String, and The Forging of Quel'Serrar by hand fix, as it's
    finished on her body).
  - The Barrow Deeps has a map: the user's own picture of the whole raid
    from above (user: "here is a barrow deeps raid map"), its grey
    backdrop made dark, shipped as `Gfx/Dungeons/Forever/BarrowDeeps.tga`.
    It's in the big map's Dungeons menu, and its two entrance icons open
    it. The game has no map for this raid, so the map doesn't show where
    you are, and nothing is placed on it yet (no source has where its
    bosses are). Hyjal Summit has no map yet: its entrance icon opens its
    journal page. Onyxia's still opens her map.
  - Sources: the game's own tables (wago.tools, build 1.60.1.71346: the two
    new instances, 2981 and 3052), Forever Dungeon Journal 3.0.4's raid
    pages (sizes, bosses, the Hyjal Summit entrance), QuestieDB 1.1.12.
    Searched as well, nothing more on these raids: Leatrix Maps 1.60.41,
    Carbonite 00027 (no data change), ShortestPathForever, GrumpyDragonAtlas,
    LoreForever, TravelingForever. No addon or game table has the new
    raids' loot, maps or boss positions yet.
  - Hand-kept in `Quest/Data/RaidData.lua`; `DungeonIndex:Raids()` lists
    them apart from the dungeons, so nothing that walks the dungeon list
    (default page, planner) meets a raid.

- **2026-12-09: Egg Freezing is inside Upper Blackrock Spire; the
  Scourgestones are off Scholomance's list.**
  - Upper Blackrock Spire: Egg Freezing, in your log, is under "Inside
    Upper Blackrock Spire" on the tracker and in the journal (it was under
    Leads to), with Egg Collection after it. It isn't counted as gathering,
    and the Fast order stops at picking it up. User: "move egg freezing from
    leads to upper black spire to inside upper black rock spire".
    Scholomance keeps both, Egg Freezing and Egg Collection, under "Leads to
    Scholomance" with their note ("this quest must fufill all differeing
    status for each dungeon with out one breaking the other"). Generally: a
    step whose hand fix `chain_waits` names the dungeon on show is inside
    work there.
  - Scholomance no longer lists Invader's and Corruptor's Scourgestones
    (hand fix `journal_drop` on 5403, 5404, 5406, 5407). User: "for
    scholomance there are quest listed for corrupters and invaders
    scourgestones, to be picked up inside black list these ... you never
    actually pick up a quest for this and there are multiple locations
    outside of the dungeon to do this too". No dungeon lists them now.
  - Duke Nicholas Zverenhoff's turn-ins (Corruptor's 5508, Invader's
    5509, Minion's 5510) and his Argent Dawn Commission (5503) are back.
    They'd been hidden as "not in the game" since 2026-12-07. User: "this
    is at the old lights hope chapel tiny now not the new subzone". His spot
    was already the old chapel (vmangos and ShortestPathForever agree).
    Like the officers' turn-ins: never picked up, a note "At the old Light's
    Hope Chapel, the small one, not the new Light's Hope.", Corruptor's not
    in Dire Maul, on no dungeon's list.
  - A chain step in your log is where the chain stands, even when the game
    hasn't flagged the steps before it done. Egg Freezing needs no quest
    before it; held without Broodling Essence's line, both Upper Blackrock
    Spire and Scholomance had said "pick up Broodling Essence". User: "egg
    freezing is still showing leads to black rock spire put it in the done
    inside dungeon section for upper brs".
  - What kept Egg Freezing under Leads to in game: the data places its
    objective at Searing Gorge's Sea of Cinders, outside the mountain, so it
    counted as work outside (and the Fast order had a stop there). Now it
    has no outdoor spot and is Upper Blackrock Spire's own (hand fixes
    `objectives`, `dungeons` 250, `journal_drop` for Lower), like Mother's
    Milk: Inside Upper Blackrock Spire until it's done, then Turn in
    elsewhere (Tinkee). Scholomance keeps it under Leads to, either way.
    User: "it still says leads to ... i have not frozen the egg the
    objective is not complete if the objective was complete it should
    appear on turn in section scholomance shows good".
  - New `/aatlas dungeon why <quest name or id>`: for the focused dungeon,
    the quest's tracker heading, whether Dungeon mode shows it, its
    objectives' outdoor spots and dungeons, its hand fixes, and the journal
    rows it's on. User: "can you give me a / command to debugg this".
- **2026-12-07: Blackrock Spire on the map: Lower and Upper.** User: "Lets
  seperate on the map system lower and upper black rock spire too, keep the
  bosses and quest respective to each one. but have it on the map dungeon
  select as blackrock spire (upper) or (lower) so they are together on the
  list".
  - The big map's Dungeons menu lists "Blackrock Spire (Lower)" and
    "Blackrock Spire (Upper)" next to each other. Lower shows its six
    levels, Upper its three (Dragonspire Hall, the Hall of Binding, the
    stadium), each with its own bosses and quest spots; the level bar counts
    and steps within the wing on show. The Blackrock Spire entrance pin
    offers both. Inside, the wing is the one you're in.
  - 2026-12-08: Lower's level 4, the one you zone in on, has an entrance
    pin on the portal in the Hall of Blackhand (36.9, 42.0), drawn over
    the green "you" ring, which now sits on the same spot when you zone in
    (user: "for entrance move both the portal and the green you are here
    to 36.9 42.0 entrance icon on top"). Leatrix has none for Lower
    Blackrock Spire. Entrance pins now draw over you and your group
    everywhere.
- **2026-12-07: Scholomance's journal flags the steps done in Upper
  Blackrock Spire.** User: "the quest from uppers the lead to scholomance
  should show in the leads to dungeon section of scholo but have a flag in
  the journal and tracker saying that this step happens in uppers, the
  entire chain should also still be incluided in uppers up until the point
  where quest stop happenign in there which is egg".
  - The Dungeon Journal's card for Egg Freezing and Egg Collection on
    Scholomance now carries the same line as the tracker ("This step and the
    next, Egg Collection, are both done in Upper Blackrock Spire."). Upper
    Blackrock Spire's journal keeps Egg Collection with its whole chain
    (Broodling Essence to Egg Freezing), without the line.

- **2026-12-07: Scholomance's map: the classic dungeon, its bosses in
  place, the deeds and the whelp room.** User: "none of the boss icons are
  placed correctly lots of them are in empty places around the map", and
  Plagued Hatchlings and Barov Family Fortune "none of them show on the map
  where to go"; then "use the art from leatrix if its installed, take the
  art from atlas and package it".
  - The game's maps for Scholomance (306-309) draw the Mists of Pandaria
    redesign (Hall of Illusions, Butcher's Sanctum), while the dungeon and
    every pin and room we have are the classic one, so they fell on empty
    parchment. With Leatrix Maps installed, Scholomance now shows its four
    classic levels (Leatrix_Maps_Dungeon_Art, 1.60.39), in the game maps'
    frame: Leatrix's pins, our rooms and your position all line up.
  - Without Leatrix, it shows Atlas's classic picture of the whole dungeon
    as one level (Atlas_ClassicWoW, GPL-2.0, credit kept on it), shipped in
    `Gfx/Dungeons/Atlas/Scholomance.tga`, with every boss, the entrance,
    the deeds and the whelp room placed on Atlas's own numbers.
  - Bosses Leatrix has wrong: Marduk Blackpool and Vectus are in the
    Viewing Room (level 2), Jandice Barov at the end of the room of pillars
    (level 3), Darkmaster Gandling in the Headmaster's Study beside the
    Barovs (level 4) (vmangos spawns, Forever Dungeon Journal, Atlas; the
    Dawn's Gambit text). `Map/Data/DungeonExtraPins.lua` levels can now take
    a Leatrix boss off (`drop`) or move it (`moved`).
  - Barov Family Fortune: each deed has its own spot, its icon where
    vmangos has the deed (matching the spots you gave): Southshore at the
    back of the Reliquary behind the bookshelves, Tarren Mill right of the
    doors into the whelp room, Brill on the bench in Ras Frostwhisper's
    room, Caer Darrow beside Lord Alexei Barov. Plagued Hatchlings: the
    whelp room on the way to Rattlegore.

- **2026-12-07: Scholomance's Dawn's Gambit line: Egg Freezing.** User:
  "when we turn in return to tinkee we can directly pick up egg freezing
  after no need to go back to winterspring"; then "do not making a
  requirement for the fast gathering tracker part" and "doing egg freezing
  should stay in the leads to scholo category just note that that step and
  the next step egg collection both happen in upper black rock".
  - Forever Dungeon Journal's chain had Tinkee Steamboil, Felnok
    Steelspring's optional breadcrumb in Everlook, between Return to
    Tinkee and Egg Freezing. The journal and the Fast order sent you back
    to Winterspring. Once Egg Freezing was taken, Dawn's Gambit showed as
    blocked and its chain dropped out of the Fast order. Dawn's Gambit's
    and Egg Collection's chains now go straight from Return to Tinkee to
    Egg Freezing (hand fix `journal_chain`; vmangos: Egg Freezing needs no
    quest before it).
  - With Egg Freezing or Egg Collection in your log, the Scholomance
    tracker keeps it under Leads to Scholomance with a note: "This step
    and the next, Egg Collection, are both done in Upper Blackrock Spire."
    The rest of the chain waits: it isn't gathering and has no Fast order
    stops, so the Fast order goes on to Doctor Theolen and the rest. Before,
    the Fast order said to hand Egg Collection in right after picking it
    up. New hand fix `chain_waits` (the dungeon a step is done in), only on
    these two quests.

- **2026-12-07: Bosses and quest spots for the endgame dungeons.** User:
  "black rock depths, all 3 dire mual, blackmaw hold, lower and upper
  black rock spire, scholomane and both sides of stratholme as well as
  shapers terrace. all of these are missing bosses and quest mapping".
  - Blackmaw Hold and Shaper's Terrace had no boss pins (our Forever
    Dungeon Journal snapshot has none for them): their levels now take
    Leatrix's pins, with level arrows and the entrance. Blackmaw Hold
    gains Gortek the Apprentice (rare).
  - Upper Blackrock Spire's three levels had no pins at all: Goraluk
    Anvilcrack, Jed Runewatcher, Pyroguard Emberseer, Solakar Flamewreath,
    Rend, Gyth, The Beast, Lord Valthalak, General Drakkisath. Lower gains
    its rares (the Spirestone three, Bannok Grimaxe, the Burning Felguard,
    Ghok Bashguud) and Mor Grayhoof. Also new: the Crimson Hammersmith,
    Fras Siabi and the Black Guard Swordsmith (Stratholme), Death Knight
    Darkreaver and Kormok (Scholomance). Summoned bosses say how they're
    called.
  - Quest givers and spots inside: Private Rocknot, Princess Moira and
    the Rugged Traveler (Blackrock Depths); Bijou, Warosh, Vaelan, the
    Mosh'aru tablets, the Human Remains and gauntlets, the four spots
    Warlord's Command's documents can be, Awbee, Finkle Einhorn,
    Doomrigger's Coffer, the Darkstone Tablet (Blackrock Spire); the Broken
    Trap, Stomper Kreeg, Captain Kromcrush, Kariel Winthalus' remains, the
    Treasure of the Shen'dralar (Dire Maul); the Twin Bears' totems and the
    Flesh-Eating Lasher (Blackmaw Hold); Mapping the Way Forward's
    landmarks, the Drained Crystal Fragment and Digestible Research's
    journal (Shaper's Terrace). New hand-kept `Map/Data/DungeonExtraPins.lua`,
    sourced from vMaNGOS's spawns and Forever Dungeon Journal 3.0.2.
  - Objectives tied to their boss or room (the boss turns gold, the room
    shaded): the Seal of Ascension gemstones, Warosh's Mojo, Blood of the
    Black Dragon Champion, the Chromatic Carapace, Rend's head, the Soul
    Stained Pike; Ironfel, Windsor's lost information, the Tablet of
    Kurniya, the Encased Fiery Essence, Dark Iron Ale Mugs, the Lost
    Thunderbrew Recipe, Ribbly's head, elemental cores and the KILL ON
    SIGHT dwarves; the four Barov deeds, the Sarkhoff remains, the Alchemy
    Lab, the plagued hatchlings, Krastinov's Bag of Horrors, Darkreaver's
    head; the Felvine shard, Pusillin's book; Bloodmane's totem and
    reliquary, Withermaw's claws and Bonesnout's tusks; the slimes by the
    Achromatic Crystal. Drops from mobs all over get a tracker note
    (Essence of the Elements, Fanny Packs, dragonspawn eyes, Holy Water,
    flesh samples, restless souls, the shackle key, satyr blood, root caps,
    pouches, ravasaurs).
  - Quests the data didn't tie to their dungeon now are: Blackmaw Hold's
    eight, Shaper's Terrace's six, Fragment of the Firelands, Ever After
    (picked up and handed in at the Rugged Traveler inside, not Burning
    Steppes), Egg Collection, both Darkreaver Menaces, A Wee Bit O'
    Necromancy. Mother's Milk named Blackrock Spire's map instance, not
    its key, so it was tied to nothing; the build now refuses that.
  - Clicking a level arrow on a level drawn from the game's map
    (Blackrock Depths, Blackrock Spire, ...) now switches level.

- **2026-12-07: The Scourgestone turn-ins: one giver, nothing to pick
  up, not in Dire Maul.** User, Scholomance: "dungeon tracker has us pick
  up the invaders sourge stone quest ( 3 times from all three quest givers
  as if they are sepearte, in forever its just Argent Officer Garush that
  gives the quest as far as i know ) Further more this is not a quest you
  pick up, you just collect the items and turn them in ... thes quest are
  also showing up for dire maul quest line gathering". New
  `fixes/scourgestones.toml`:
  - Each officer has his own set again, as QuestieDB has them: Garush (The
    Bulwark) Horde 5405 to 5408, Pureheart (Chillwind Camp) Alliance 5401
    to 5404. Carbonite's rows had them swapped about, and 5402 to 5404 for
    both factions, so Horde saw each stone from three givers. Garush's
    Argent Dawn Commission had Light's Hope as its pickup.
  - Duke Zverenhoff's set at Light's Hope Chapel (5503 commission, 5508 to
    5510) is hidden in `not-in-game.toml`, easy to switch back on.
  - New hand fix `turn_in_only` (`TurnInOnly`), on the six turn-ins: never
    picked up. The Dungeon Journal lists them under "Collect inside
    Scholomance" ("Nothing to pick up: hand the items in to Argent Officer
    Garush, as often as you like", and how many stones are in your bags),
    not under Quests to gather: no pickup on the tracker or the map, no Fast
    order stop, and they don't hold the dungeon in Gathering. Without a
    commission, Garush's commission is the quest to pick up first.
  - Corruptor's Scourgestones is Scholomance's, not Dire Maul's: the
    data's only Dire Maul source is Revanchion, a Scourge Invasion boss.
    Scholomance lists Invader's and Corruptor's; Stratholme still lists
    neither, as before.
  - A chain's "any one of" first step never picks a quest that isn't in
    the game.
- **2026-12-04: The Chromatic armour is The Matron Protectorate's card, in
  Upper Blackrock Spire only.** User: "gathering for lower and
  upper both show breast plate and legplates of the chromatic defier the
  real deal is this quest starts inside upper from a dragonsapwn named
  awbee ... just mark this as picked up inside and mark the start of the
  chain"; then, "for upper apply the same knowledge to the ones that show
  there too, the breastplate leg plate quest pair shows as pick up inside
  but it should show the quest that starts the chain not these 2"; and,
  2026-12-05, when it had been done for every quest whose chain starts
  elsewhere: "i only wanted you t touch the quest i named in the
  prompts". New hand fix `journal_start` (`JournalStarts`), set on these
  two only (new `fixes/dungeons/blackrock-spire.toml`): one card, The
  Matron Protectorate, "- needs level 57", under Pick up inside Upper
  Blackrock Spire, with "Awbee - leads to Breastplate of the Chromatic
  Flight and Legplates of the Chromatic Defier" under it, kept when
  folded; opened, the chain to both; "n later" counts it once. With The
  Matron Protectorate in your log, one Leads to card. `journal_drop`
  takes both off Lower Blackrock Spire: the Chromatic Carapace (Gyth) and
  the Brilliant Chromatic Scales are Upper's. Every other quest is as it
  was.
- **2026-12-05: Blackmaw Hold's Fast order.** User, level 56 Horde: "You
  land by some quest givers and the fast routing sends you way off to a
  further quest giver", and after handing in The Legashi Threat: "fast
  tracker tells us turn in black maw pouches pick up black maw pouches pick
  up report rageroar and the fast tracker gets stuck there because i would
  need to go to dungeon and do quest to turn it in, then also i wouldnt be
  able to pick it up again this is a glitch".
  - Stops near where you stand (150 yards) now come first. The order only
    counted yards walked, so a giver you'd pass again later could wait: from
    Valormok it went to Thunder Bluff before Ogtinc, a hundred yards from
    Ekkal. Now Jediga at Valormok is step 1, and Ogtinc comes while you're
    at Ekkal.
  - A chain step whose work is inside the dungeon is picked up, and its
    hand-in and the rest of the chain wait for the run. This applies to
    every dungeon (about 40 steps, e.g. What Is Going On? in Blackrock
    Depths, Message to Maxwell in Lower Blackrock Spire).
  - Blackmaw Pouches is done inside Blackmaw Hold (hand fix `dungeons`).
    The second Blackmaw Pouches (96246) is off the list. New hand fix kind
    `journal_chain` (a Dungeon Journal chain in place of Forever Dungeon
    Journal's); its one use, Blackmaw Pouches before Report to Rageroar, was
    taken back on 2026-12-06 (below).
- **2026-12-06: Blackmaw Hold: Timbermaw Hold reputation, Feeding Time!,
  and Pick up inside folds.** User: "I cannot pick up report to rageroar on
  the twin bears until I am neutral with timbermaw hold, reflec this in
  journal and tracker and track the rep status"; Feeding Time! "listed as
  standard gathering with no known location" (Wowhead: picked up from the
  Flesh-Eating Lasher near the end of the dungeon, for Fel-Tainted Flesh);
  "in the tracker make the pick up inside dungeon section collapsable like
  the rest".
  - Report to Rageroar and The Twin Bears need Neutral with Timbermaw Hold
    (hand fix `rule`, `m=576:0`). Until then they're greyed in the journal,
    "needs Neutral with Timbermaw Hold", with where you stand ("You're
    Unfriendly 1500/3000"), and have no Fast order stops. That, not Blackmaw
    Pouches, is why Ekkal had no "!": Report to Rageroar no longer waits for
    the Pouches, and Blackmaw Reclamation's chain is Forever Dungeon
    Journal's again.
  - Dungeon mode's tracker has a line for each faction a quest waits on:
    "Rep: Timbermaw Hold, Unfriendly 1500/3000", "needs Neutral" on the
    right, updated as it climbs, in every phase. Hover: the quests it opens.
    Click: the Dungeon Journal.
  - Feeding Time! is picked up inside, from the Flesh-Eating Lasher (hand
    fixes `start_if_missing`, `turnin_if_missing`; no spot known), so it's
    under Pick up inside, not a pickup outside with no place, and out of the
    Fast order. New hand fix kind `journal_pickup`: our own words for where a
    quest is picked up, used by the journal and the tracker. Feeding Time!'s:
    near the end of Blackmaw Hold, and the Fel-Tainted Flesh it wants drops
    from the Blackmaw furbolgs, Legashi satyrs and imps in and around the
    dungeon (Felfire Imps the most).
  - The tracker's Pick up inside heading folds like the quest groups:
    "- Pick up inside Blackmaw Hold (1)", click to fold or open,
    right-click for the Dungeon Journal (what a click did before).
- **2026-12-05: A chain waits on the dungeon quest you hold.** User, level
  56 Horde with For The Horde! (kill Rend in Upper Blackrock Spire, step 4
  of Blood of the Black Dragon Champion's chain): "the tracker on the
  gather section it has 8+ steps going through this chain ... at my
  current state do quest inside dungeon hide rest of chain from the fast
  tracker steps, once the quest is done move it to the turn in state,
  after the quest is turned in, show all the next steps to get to blood of
  the back dragon champion in the fast tracker". The Fast order walked
  Blood of the Black Dragon Champion's chain from For The Horde!, starting
  with its turn-in before Rend was dead (22 stops), and counted it as
  gathering. A dungeon quest whose chain runs through one you hold (as
  Operative Bijou does) now waits until that one's handed in: not
  gathering, no Fast order stops. So: For The Horde! is the inside quest
  and the tracker is Ready; done, it's a turn-in (Thrall); handed in, the
  chain's steps from What the Wind Carries are in the Fast order.
- **2026-12-05: Blackhand's Command hidden; Mother's Milk is an inside
  quest.** User: "for upper the quest blackhands command is showing to
  pick up from just outisde the brs entrance, this quest is not in game
  yet hide it like the other MC chains"; `not_in_game` (Blackwing Lair's
  attunement, `fixes/not-in-game.toml`). And: "for lower the quest mothers
  milk is a wierd one, it should not be under outside dungeon, the actual
  objective does clear outside the dungeon but we want it under the
  inside list, how it works is you need to get the spider boss to posion
  you, then go back to the quest giver in flames crest by hearthing back
  to kargath and flying ... add notes on this". Its Milked objective was
  placed around Ragged John in Flame Crest, where it clears; it's now
  placed inside Lower Blackrock Spire (`objectives`, `dungeons`), so it's
  under "Inside Lower Blackrock Spire" in the journal and tracker and
  routing sends you in. Its tracker note: let Mother Smolderweb poison
  you, then hurry to Ragged John in Flame Crest (hearth to Kargath and
  fly), with a goto button for him.
- **2026-12-05: The Tier 0.5 chain only on its own page.** User: "lower
  brs and upper both are showing final perperations as a quest to grab we
  only want to show this entire chain in the tier 0.5 quest chain, we
  have a whole section just for those we dont want those over lapping as
  it will be a single focus for most players outside of normal dungeon
  running". Every quest of the Tier 0.5 page's chains, and each class's
  version of a step (An Earnest Proposition, Anthion's Parting Words,
  Saving the Best for Last), is off the dungeons' lists: 63 more quests
  off Lower and Upper Blackrock Spire, Blackrock Depths (Three Kings of
  Flame, The Challenge), the three Dire Maul wings, Scholomance and both
  Stratholme gates (`fixes/tier-0.5.toml`). The Tier 0.5 page is
  unchanged. Before that, one quest at a time:
- **2026-12-04: Return to Bodley and Just Compensation only on the Tier
  0.5 page.** User: "remove return to bodley out of both black rock spire
  dungeon jorunal it should only live in the .5 teir chain", then "same
  with just compensation". New `fixes/tier-0.5.toml`: `journal_drop` takes
  Return to Bodley off Lower and Upper Blackrock Spire, and every class's
  Just Compensation (listed where its Tier 0 bracers drop) off Blackrock
  Spire, Scholomance and both Stratholme gates. 2026-12-05: "another
  bodley chain for tier .5 is still showing as quest to gather for lbrs
  mea cupla lord valthalak": Mea Culpa, Lord Valthalak off Lower and Upper
  Blackrock Spire too.
- **2026-12-04: "Turn in inside" only when it's ready.** User: "urok
  doomhowl on lowers is marked ot the side turn in inside but it should
  say in your log, the quest isnt done at my state i still need to
  collect the mojo". A quest in your log that's handed in inside the
  dungeon had "Turn in inside" on the right of its journal card whether
  or not it was done; until it's ready it's "In your log".
- **2026-12-04: Chain steps handed in inside the dungeon are with its
  turn-ins.** User: "operative bijou is marked leads to lower black rock
  spire, but the turn in is inside of lbrs and it leads to another quest
  inside, it should be under the turn in inside section the way the chain
  shows in the leads to section can be shown that way in in the turn in
  inside". A step of a dungeon quest's chain in your log that's handed in
  inside the dungeon is under "Turn in inside" once ready, journal and
  tracker, its card saying where and what it leads to ("at Bijou - leads to
  Bijou's Reconnaissance Report in Lower Blackrock Spire - step 1 of 3");
  still to do, with its work inside too, it's under "Inside". It doesn't
  count as gathering left, stays on the tracker once you're inside (it
  used to drop off it there), and the Fast order no longer has a stop for
  it. Then: "we have operative bijou twice keep the one that shows the
  chain on expand". Operative Bijou is on Lower Blackrock Spire's list
  itself as well as step 1 of Bijou's Reconnaissance Report: a dungeon
  quest in your log that's a step of another one's chain now has one card,
  its own, saying what it leads to and listing that chain's steps when
  opened.
- **2026-12-04: Too-high quests picked up inside are under Pick up
  inside.** User: "even though i cant pick it up because of my level sewl
  of accencsion can be picked up inside lbrs show it there despite being
  greyed out it should still be greyed out". Quests that need a higher
  level or more reputation and are picked up inside the dungeon (Seal of
  Ascension, Favor Amongst the Brotherhood, Dire Maul's Gordok quests and
  Librams) are listed under "Pick up inside", greyed, last, instead of
  under Quests to gather.
- **2026-12-04: Ahn'Qiraj hidden until WoW Forever has it.** User: "hide
  these for now yes AQ not out yet" (Eranikus, Tyrant of the Dream greyed
  in Sunken Temple's Quests to gather, Dirge's Kickin' Chimaerok Chops in
  Uldaman's, both needing Brood of Nozdormu reputation). 128 quests in four
  groups in `fixes/not-in-game.toml`, each easy to bring back on its own:
  the Scepter of the Shifting Sands chain (32), Brood of Nozdormu's ring
  quests (18), the Temple of Ahn'Qiraj's quests (52) and the Ruins' (26,
  among them the Cenarion Hold class rewards, which every level 60 would
  have seen as a "!"). Their data stays. The War Effort turn-ins and the
  rest of Silithus are unchanged.
- **2026-12-04: A Broken Trap is Dire Maul's.** User: "the quest a broken
  trap is showing up for both upper and lower black rock spire this si a
  dire mual quest". Its Thorium Widget had been placed "somewhere inside
  Blackrock Spire" by the old data, so the build listed the quest under
  Lower and Upper Blackrock Spire. The widget is made by Engineers: it now
  has no map spot, the tracker says "made by Engineers, or the Auction
  House", and the quest is listed under the Dire Maul wings only. The
  Darkmoon Faire's two Thorium Widget turn-ins had the same spot and are
  off Blackrock Spire's lists too.
- **2026-12-04: The Dungeon Journal's Quests to gather: only what you can
  get.** User: "in the dungeon journal in the quest to gather list, lets
  out right from the player any quest they cant get because of race class
  or faction or profession the only quest we should show are the ones out
  of level but grey them out and keep them at the bottom as reference
  only", and "for quest locked by rep show those greyed out as well and
  show what rep we need and our standing". Quests you can't get (race,
  class, faction, profession, too much reputation, your own quest
  filters, ...) are no longer listed, nor counted in "n of m in your log",
  nor named as what a boss is "Needed for". Then: "YOU KIND OF MISSED ON
  THE HIDING QUEST I CANT DO so the greyed out ones should be for things
  like i need to level or i need more rep in the title it should be noted
  things like race class faction or profession should be hiddien from the
  gather list entirely". Quests that only need a higher level close the
  list, greyed, the soonest first, the title ending "- needs level 58";
  after them, greyed, the ones that need more reputation (and maybe a
  level), the title ending "- needs Friendly with Thorium Brotherhood" and
  "You're Neutral 1200/3000 with Thorium Brotherhood" under it, kept when
  the card is folded. The tracker header's tooltip counts them too. What
  had slipped through: asked again at the level it needs, a quest that
  also needed an earlier quest stopped at "needs quest" and showed as
  "Level nn" whatever else barred it (Fiery Plate Gauntlets and The Demon
  Forge for a non-Blacksmith); and a chain whose next step only another
  race can take was offered as a pickup (The Wrath of Rath'mael for a
  Tauren or Troll). The journal now checks first whether you can ever do
  the quest, it and every quest that has to come before it (of "any one
  of these", one is enough).
- **2026-12-04: A faction recorded doing a quest no longer opens that
  quest's alternatives to it.** A recording proves the quests a quest
  can't be done without, but not which of several "any one of" quests came
  before it: a Horde player's Three Kings of Flame made the Alliance's
  Bodley's Unfortunate Fate, The Sunken Temple (3445), Argent Dawn
  Commission (5401) and 11 more Alliance quests count as Horde ones.
- **2026-12-04: Duke Hydraxis's chain hidden until WoW Forever has it.**
  User: "for lbrs and ubrs in dungeon mode part of the quest gathering
  sends us to duke hydraxis to get poisoned water, stormers and rumblers
  and eye of the emberseer. These quest are not in game currently, I
  believe this will be for MC attunement, hide everything related to these
  quest currently but keep them so we can activiate them later when they
  come out easily". All seven quests of his Molten Core attunement chain
  (Poisoned Water, Stormers and Rumblers, Eye of the Emberseer, The Molten
  Core, Agent of Hydraxis, Hands of the Enemy, A Hero's Reward) go on the
  blacklist: no giver pins, off Lower and Upper Blackrock Spire's lists, no
  Dungeon mode stops. Their data stays. New hand-fix field `not_in_game`,
  all in `Tools/quest_db/fixes/not-in-game.toml`: to bring them back,
  delete the entries there and run `python Tools/quest_db/build.py`.
- **2026-12-04: Lua error in Dungeon mode's Fastest order, fixed.** User:
  "just did a fresh reload after having a bunch of lua errors ... check
  the error logs for our map addon". Our error log had one error, thrown
  3,470 times since 17:32 (and 1,056 times on 12-03):
  `QuestRouting.lua:595: attempt to call a nil value`. With the Fastest
  order on and a quest to pick up as its next stop, every arrow update
  called `PickupRes` from a spot above where that local function is
  defined, which in Lua reads an empty global instead. Each error cut the
  update short, so the arrow stayed wherever it last pointed. The arrow
  now takes that pickup as it should. Then, asked "did you fix the under
  lying issue or supress the error? we need this feature to work well and
  cleanly": when the order's first stop is a pickup with no known place
  (4 of the 365 quests in dungeon chains: The Glowing Shard, Ever After,
  Feeding Time!, The Ultimate Deception), the arrow used to drop the
  order and take Auto-track's nearest quest. It now passes over that stop
  (and its later steps) to the first stop it can point at. Tests run both
  cases, and the static checks now fail on any file that uses a local of
  its own above its declaration (none others found). In game: D-76.
- **2026-12-04: The Videre Elixir: notes, and a goto button for the
  Evoroot.** User: "can you add some notes to this quest and a little
  button that will let us set a way point to 44.6 10.6 to go get the
  root", then "make it add the way point button after the bait is
  aquired so we dont go with out it". The elixir's line and Gregan
  Brewspewer's Evoroot quest now say how it goes: buy Bait from Gregan,
  use it to distract Miblon Snarltooth, take the Evoroot, bring it back
  to Gregan for the elixir. Once the Bait is in your bags, both lines get
  the tracker's goto button for the Evoroot (44.6, 10.6); the elixir's
  loses it once you have the Evoroot. The map still marks the elixir on
  Gregan. Any objective note can now carry such a button (`gotoPlace`,
  with `gotoWithItem` / `gotoWithoutItem`).
- **2026-12-03: Irontree Cavern gets a cave map.** User: "FOR FELWOOD RUN
  CAV MAPPING FOR IRON TREE CAVERN". The cave in Irontree Woods, north
  Felwood, is built like Shadow Hold's, from the game's own minimap
  pictures: one level, a corridor winding from its one way in (56.3,
  17.4, from the cave's model; not yet checked in game). The game's own
  tables named its model (the area "Irontree Cavern" belongs to it), so
  nobody had to stand in it first. Cleansing Felwood's Blood Amber is all
  inside, so that objective now waits at the cave's way in until the cave
  is open or you're in it.
- **2026-12-03: Rescue From Jaedenar's escort, in and back out.** User:
  "the path she goes deeper into the cave to get her gear then back out
  ... the ambush happens 37.5 52.9 ... then the line goes all teh way back
  to where the quest starts but extends all the rest of the way out of
  the cave into felwood". Arko'narin's line stopped at her gear, with its
  one ambush mark on her cell. It now runs in to her gear, marks the
  ambush (3 Legionnaires) at 37.5, 52.9, comes back to her cell and goes
  on down Shadow Hold's corridors and out of the doorway, ending in
  Felwood where the quest completes. The way out is traced through the
  middle of the cave's own floor plan. A hand fix (`route`).
- **2026-12-03: The Shrine of the Deceiver's pin, and closing a built cave
  from its pin.** User: "Shrine of the Deceiver does not have a cave icon
  on the map". Its pin was there, but under Shadow Hold's: the Shadow Hold
  entrance you recorded before entrances were named for their cave
  counted for every cave near it, the Shrine included. An entrance now
  belongs to one cave, the one it's in, so the Shrine's pin stands at its
  own way in. User: "make clicking the cave icon when its open close the
  cave on the ones we build". A cave we built (Shadow Hold, the Shrine)
  opened from its pin now keeps the pin on the map, "Click to close the
  cave's map", and a click closes it like the X. Blizzard's caves' pins
  still step aside while their map is open.
- **2026-12-03: Shrine of the Deceiver gets a cave map.** User: "try
  running it on the cave near by shring of the decieveer". The small
  barrow den beside Shadow Hold's mouth in Felwood is built the same way,
  from the game's own minimap pictures. Its way in, from its model, is at
  39.1, 59.45, between your two readings (59.3 and 59.6). Shadow Hold's
  hand-placed doorway now says which cave it's for, as their rectangles
  overlap; mouths recorded in play say so too. `gen_wmo_cave_maps.py
  --near zone x y` lists the models placed by a spot, to start a new cave.
- **2026-12-03: Quests in a cave wait at its doorway.** User: "for quest
  like these that happen in a cave can you fold the routing into the cave
  entrance until the map opens either by entering or by clicking it open
  then show the quest otherwise the quest should just sit at a point on
  the entrance ... then go back and add this support for all cave quest
  that happen in blizzard mapped caves". A giver, turn-in, objective spot
  or item drop inside a cave now sits at the cave's doorway: one pin per
  quest, "Inside <cave> (open its map to see where)", and no shading in
  the cave. Open the cave from its pin, or walk in, and they show where
  they really are. The arrow heads for the doorway ("(in <cave>)") until
  you're inside, then for the real spot. This works in Shadow Hold and in
  Blizzard's caves (117 quests in 28 caves: Fargodeep, the Deadmines' mine,
  Wailing Caverns' ledge, Blackrock Mountain's Bodley and Lothos, ...).
  Spots of the same quest outside the cave are unchanged, and so are
  dungeons. Which parts are inside comes from AzerothCore's spawns, which
  have heights, tested against each cave's model (`gen_cave_insides.py`).
  A new hand fix, `cave`, corrects a quest. The same tool reads every
  cave's doorways from its model (`Map/Data/CaveDoors.lua`), so cave pins
  now stand at the way in instead of the middle of the cave. How it all
  works, and how to add a cave: `Docs/Architecture/12-Cave-Maps.md`.
- **2026-12-03: Dousing the Flames of Protection: pins only.** User: "for
  the dousing the flames of protection quest just use the single point pin
  no shading these are spot on". Its four braziers in Shadow Hold keep
  their pins at the same spots (you stood on them at 0 yards), but no
  shaded patch is drawn round them now. A new hand fix, `no_shading`,
  does this for any quest whose objectives are exact spots.
- **2026-12-03: Quest shading over cave, city and dungeon maps.** User:
  "also put the quest shading above the new cave map texture". The shaded
  quest areas shared a frame level with the city, dungeon and cave maps,
  so which drew on top wasn't fixed, and in Shadow Hold the cave art hid
  them. They now have a level of their own between the two: the maps at
  +4, quest areas +5, the gather backdrop and other addons' pins +6, our
  icons +7, player dots and rares +8.
- **2026-12-03: The Blood Red Key's drop area follows Shadow Hold.** User:
  "the item drop blood red key, refine its shade area to closer match the
  cave" (the braziers were confirmed spot on and are unchanged). The
  orange shading round an item's drop spots was a round patch about 140
  yards across at each spot, spilling over the rock round the cave. A spot
  inside a cave we built a map for is now shaded on the cave's own floor
  plan instead (4-yard cells, within the same reach of the spot). All 16
  of the key's spots are in Shadow Hold, so its shading is the cave's
  rooms and corridors. The cave's footprint is finer now (4-yard cells,
  with 8 yards of slack round it for counting you as inside).
- **2026-12-03: A cave map for Shadow Hold (Felwood), built from the game's
  own minimap.** User: "I feel like this cave in felwood jadenaar shadwo
  hold should have a cave map for it ... i do 2 quest down here dousing the
  flames of protection and the strange red key". Our cave maps are
  Blizzard's own art, and Blizzard never drew this cave one. A new tool,
  `gen_wmo_cave_maps.py`, builds one from what the minimap shows inside: the
  cave model's minimap pictures, laid out part by part and placed where the
  game puts the model. Checked: the creatures and objects down there stand
  on its floors, to the yard. Inside, the map shows the whole cave over
  Felwood, with its doorway marked (where you stood, 35.37, 58.44). The
  quest pins land in its rooms: the four braziers, Arko'narin's cell, the
  Blood Red Key's drops and the escort route. It comes up only in the cave
  itself, not in Jaedenar's ruins above it. Felwood's map has a Shadow Hold
  pin at the doorway that opens it. Only Shadow Hold so far; the tool takes
  any cave.
- **2026-12-03: A goto button for Corrupted Sabers' moonwell.** User: "for
  corrupted sabers before we corrupt the cat add a button to the tracker
  that will set go to to that way point where the moonwell is that spot was
  correct". While Winna's Kitten Carrier is in your bags, the objective's
  line on the tracker has a button (the goto marker) that sets the goto and
  the arrow on the moonwell (32.6, 66.6, now confirmed in game); it goes
  once the carrier is used. Any hand-fixed step can have one: `gotoButton =
  true` in `objective_steps`.
- **2026-12-03: TomTom controls.** User: "tom tom keeps putting a way point
  back on this even after i clear all way points ... can we expose some
  controls over tom tom in our settings". TomTom's Quest Objectives module
  keeps one waypoint on the quest the game follows (Blizzard's
  super-tracked quest) and adds it again on every quest event, zone change
  and reload, so clearing it never sticks. Settings > Map > Navigation now
  has a TomTom group, for when the real TomTom runs: show TomTom's
  waypoints on the big map at all; not its automatic quest waypoint (on by
  default: our quest pins already mark the spot); only those in the zone
  you're in; and TomTom's own "automatic quest objective waypoints" switch
  (saved in TomTom's settings; off removes the waypoint and stops it coming
  back). Without TomTom that last one is greyed out.
- **2026-12-03: Corrupted Sabers goes to the moonwell first.** User:
  "corrupted sabers has me just going right back to the quest giver before
  i have done the step to corrupt the cat". Its one objective, "Return the
  corrupted cat to Winna Hazzard", sat on Winna. Now, while Winna's Kitten
  Carrier is in your bags, the pin, the arrow and the tracker point at the
  corrupted moonwell in the Ruins of Constellas (32.6, 66.6: the user's
  reading, where their Well of Corruption flasket filled, and Wowhead's
  "31,66" / "32,66"; not Jaedenar's). The carrier is used up when opened,
  and then it's back to Winna, with the note "click the cat at Winna
  first" (you must talk to the cat before she takes the quest). New hand
  fixes file `fixes/zones/felwood.toml`.
- **2026-12-03: Other addons' pins no longer hide ours.** User: "taking
  back silithus is turned in in this camp in silithus its flagged on my map
  by tom tom but we have no marker for the turn in". TomTom set a waypoint
  from the game's quest marker exactly on our turn-in point at Cenarion
  Hold (51.15, 38.29: the database had it right), and other addons' pins
  were drawn two levels above our quest pins, so TomTom's dot covered ours.
  They now sit just under our own icons (layer +5, above the map art and
  quest areas): where both mark a spot, ours shows and takes the hover.
- **2026-12-03: State Secrets only with the Document Box.** User: "we
  should only show this quest on the map if the player owns those
  documents either in bank or in bags. I sold mine". Mason Connery's
  treasure (More Valuable Than Gold, Alcaz Prison) gives a Document Box
  that sells for 25g or starts State Secrets; the map offered State
  Secrets either way. Pickup rules have a new part, `i=<item>`: offered
  only while the character owns that item, in the bags or the bank (the
  bank's count is also kept from the last visit, in case the game only
  counts it at the bank). All three State Secrets (Nazgrel, Renzik, Booty
  Bay) have it now (hand fixes in `alcaz-prison.toml`); the pin comes and
  goes a second after the box does, and the Dungeon Journal says "Needs the
  Document Box in your bags or bank."
- **2026-12-03: Black Guard Swordsmith in the Dungeon Journal.** User: "get
  this boss included abilities loot table". Forever Dungeon Journal 3.0.1's
  new Stratholme boss, optional: summoned by touching the Blacksmithing
  Plans to the right of the stairs up to Baroness Anastari's ziggurat.
  Level 61-62; his loot is Forever Dungeon Journal's five items, the same
  four that lead Wowhead Forever's drops (Black Guard Skullcap 34%,
  Swordsmith Mitts 32%, Plague Defiled Buckler 32%, Bottom Half of Advanced
  Armorsmithing: Volume III 20%, over 2,706 kills) and Insignia of the
  Black Guard (quest). His card says how he's summoned, that he has no
  mechanics, and what his two quest drops are for; his one ability is
  Dazed, the only one Wowhead lists (four versions of it), which any melee
  mob does from behind. Corruption (the Master Swordsmith quest for his
  Insignia) now points at him ("Needed for: Corruption" on his card), and
  is listed under the Service Gate only, his side of Stratholme. `build.py
  --why` no longer crashes on a quest in no chain. Boss levels written as
  a range now show too: also Fel Steed / Shadow Charger (19-21), Arugal's
  Voidwalker (24-25), Dreamscythe & Weaver (51-53), Morphaz & Hazzas
  (52-53).
- **2026-12-03: Your own recordings are folded in, not just gap-fill.**
  User: "my notes and manual imputs should not just fill the gaps but be
  folded in". In game, what you record was already added on top of the
  database (a spot, giver or dungeon it doesn't have yet, at once), except
  dungeon rooms: a room everyone's recordings shade held yours off. Now
  yours are shaded beside them (3 rooms per objective at most, the same
  room never twice). Hand fixes still win: Sunken Temple stays notes only.
  Your recordings to date (Felwood: Forces of Jaedenar's spots, and the
  givers, turn-ins and faction of Corrupted Windblossom, Collection of the
  Corrupt Water, Seeking Spiritual Aid and The Source of the Corruption)
  are imported into the database itself.
- **2026-12-03: The map takes quest parts through one declared hand-off.**
  From the architecture review's smaller items. Map code used to look quest
  parts up by name (`AzerothAtlas.Modules.Quest and ...Quest.Pins`) in 33
  places across 11 files. `Map/QuestLink.lua` now lists every quest part
  the map may ask for (16) and everything it uses on each; map code asks
  `QuestLink:Get("Pins")`. Nothing changes on screen. A new static test
  fails if map code goes around it, uses something it doesn't list, or a
  quest part loses something listed. New file: restart the game fully.
- **2026-12-02: One quest database, built offline.** User: "one source of
  truth for all questing including dungeon quest and chains inside and out
  everything from quest jorunal and dungeon journal and tracker should run
  on this", and "carefull not to loosse any of our hand corrected data".
  - `Tools/quest_db/build.py` makes `Quest/Data` from three inputs: the
    seed (what the import tools made, moved to `Tools/quest_db/seed`), the
    hand fixes and everyone's recordings. The game reads the result as it
    is: nothing is layered at login any more. The Quest Journal, tracker,
    pins and Dungeon Journal all read the same built tables.
  - **Hand fixes are data.** `QuestDBManual.lua` became 277 fixes in TOML
    (`Tools/quest_db/fixes`, one file per zone or dungeon), every comment
    kept as the fix's reason, and was deleted. The build checks each fix
    (known quest, map and instance; the right shape) before using it.
    New fields `journal_add` / `journal_drop` list a quest under a
    Dungeon Journal entry or take it off.
  - **Recordings** are applied by the addon's own code during the build.
    In game, your own recordings are folded in on top of it by the same
    rules, at once: a spot, giver or dungeon it doesn't have yet is
    added.
  - **Factions:** Wowhead Forever's side is folded into QuestieDB's race
    masks. Who was recorded doing a quest ships as `RecordedSides`; the
    quest's side itself is left alone, because the Dungeon Journal picks
    a faction's copy of a quest by it.
  - **The Dungeon Journal's quests** (each entry's list, pickup words,
    Dungeon Questie's pins and prerequisites, Forever Dungeon Journal's
    unlock chains) are worked out by the build into `QuestDBDungeons.lua`.
  - `build.py --why <questID>` says where every part of a quest comes
    from: seed row, each hand fix with its reason, what the recordings
    changed, faction, chain, and which journal entries list it and why.
    Deploy and release run `--check` and refuse a stale `Quest/Data`.
  - **The addon sources are saved copies** (`addon_sources.py`: QuestieDB
    1.1.9, Questie 12.17.1, Carbonite v12.1.0-00026, Forever Dungeon
    Journal 3.0.1, Dungeon Questie 0.2.9, GatherMate2_Data v42.0, Leatrix
    Maps), so re-running an import no longer depends on what's installed.
  - Checked against the old build, as Horde and as Alliance: every quest
    row, every chain, every Dungeon Journal list, pickup line and pin is
    unchanged. New files `QuestDBSteps.lua` and `QuestDBDungeons.lua`:
    restart the game fully.
- **2026-12-02: Sunken Temple: Fetish of Hakkar and Atal'ai Haze stay off
  the temple's map.** User: "make sure those sunken temple quest remain
  how we have them hidden from map and only noted". Players' recordings
  had shaded 4 rooms in the temple for them; hand fixes now hold both
  objectives, so no recording (shipped or yours) adds a room or a spot.
  Fetish of Hakkar keeps its 11 spots round the temple's ruins on the
  Swamp of Sorrows map (user, 2026-12-02: "these items are collected both
  inside and outside").
- **2026-12-02: Gathering in three groups, each with its own switch and
  sliders.** User: "herbs, ore, fishing aka professions can get their own
  grouped together treasure can stand alone and anything else can be
  grouped together in an other gathering category. each group should get
  its own slider set and toggle".
  - **Herbs, ore and fishing** (each only with its profession, as
    before), **Treasure** (chests, footlockers, giant clams) and **Other
    gathering** (Un'Goro Dirt Piles, Bloodpetal Sprouts, Blood of
    Heroes, which used to count as treasure). Each has show on the map,
    icon opacity, icon size and backdrop.
  - Settings > Map > Gathering has a section per group. The map's
    right-click menu has a Gathering column with each group's switch
    and sliders. The Filters have a row per group ("Gathering Nodes" is
    now "Herbs, Ore & Fishing"). Map controls no longer lists the
    gathering sliders.
  - Herbs, ore and fishing keep the old shared settings. Treasure and
    Other start from them, then are their own (`inherit` in
    `MapContextMenu.SLIDERS`).
  - Saved nodes and imports with dirt piles or sprouts under treasure
    are sorted into Other on first use (`GatherRecorder`'s `SplitOther`).
    A new import does the same.
- **2026-12-02: Our own gathering database, with everything built in.**
  User: "we should have our own database ... take the gathermate 2 data,
  take everything we have now and that is our starting gathering nodes
  database". `Tools/one_off_imports/merge_gathermate_data.py` now also
  reads the saved data on this PC: your gathered nodes, the in-game
  GatherMate2 import, and GatherMate2's own recordings. It built them
  into `Map/Data/Gather*.lua`: 15 herbs and 7 Spectral Iron Deposits
  (Shen'dralas) new, plus 2 treasures. Everything else was already in.
  The 479 dirt piles, sprouts and Blood of Heroes moved to the new
  `Map/Data/GatherOther.lua`. Nothing was dropped: herbs and ore only
  gained rows. Spectral Iron Deposit has an id of our own, 9201
  (`GatherNodeInfo.lua`). The in-game import still works as a player's
  own top-up between releases. **New file: restart the game fully once.**
- **2026-12-02: Import tools in `Tools/one_off_imports/`, web data kept
  as a snapshot.** User: "move all tools like this to our tools folder
  and put them in a sub folder called one off imports", and "bake in
  everything we got from wago already".
  - The 24 tools that read an outside source (QuestieDB, Carbonite,
    GatherMate2_Data, Forever Dungeon Journal, Dungeon Questie, Leatrix,
    vMaNGOS, Wowhead, wago.tools, AzerothCore) moved there, with their
    paths fixed and every mention updated. `Tools/` keeps deploy,
    release, the tests, the recording loop and the image makers.
  - The WoW client tables we used from wago.tools are saved in
    `Tools/one_off_imports/snapshots/wago/` (Forever 1.60.1.71091, MoP
    Classic 5.5.4.71089), with AzerothCore's instance exits. The
    escort paths and the Wowhead results moved under `snapshots/` too.
    `gen_cave_maps.py`, `gen_dungeon_list.py` and
    `import_escort_paths.py` read the snapshot, through the new
    `wago.py`, and download only with `--download`. Rebuilt from the
    snapshot, `CaveMaps.lua` and `DungeonList.lua` come out
    byte-identical: everything we got from wago is in.
  - The ground tiles' and subzone names' "missing generators" were
    Carbonite's own build tools, which it never published. Our files
    are a frozen copy; the docs now say so.
  - No data file was regenerated except the gathering ones and those
    two. Hand corrections (`QuestDBManual.lua`, `GatherNodeInfo.lua`)
    only had tool paths in comments updated. 1,528 tests pass.

- **2026-12-02: Recorded drop rates show after 5 corpses, not 8.** User,
  in Felwood: "No drop rate on quest", then "i am running collector and
  we can start with that data for drop rates". Items no source has a
  rate for (Forever's A Sampling of Putrescence: neither Questie nor
  Wowhead knows the organs) only get one from the Collector's
  recordings; it now shows as "~40%" after 5 looted corpses of the mobs
  that drop it (`MIN_LOOTS`, `Quest/QuestCollector.lua`). Shipped rates
  are still only overruled from 20 corpses. Cleansing Felwood's Blood
  Amber stays without a rate: Questie's own correction says it always
  drops.
- **2026-12-02: Drop rates use your recordings even with "Use what was
  recorded" off.** User, after finishing A Sampling of Putrescence: "the
  fall back of using collected data as it arrives to determine drop rate
  never went off". The Collector had it (bear organs 8 from 13 Angerclaw,
  wolf organs 10 from 19 Felpaw), but that switch was off in the shared
  Default profile, and it hid every recording, drop rates included. It's
  for comparing quest spots with and without recordings, so it's now
  "Use what was recorded for quest spots on the map and arrow" and drop
  rates ignore it (`Collector:Sources(true)` in `DropRates`). 1,495
  checks pass.
- **2026-12-02: Recorded drop rates are baked into the shipped table.**
  User: "the goal of the collector is to use live play data to refine our
  quest database ... we should only use live collector data as a fall back
  for when data does not exist". `Tools/gen_drop_rates.py` now reads the
  archived recordings (`Tools/collected`) after Wowhead and cmangos: an
  item nothing has a rate for gets the recorded one from 5 corpses, and
  a rate the recordings put 1.5x off over 20 corpses is replaced. 14 new
  (A Sampling of Putrescence: Bear Organs 64%, Wolf Organs 53%) and 7
  corrected (Theradric Crystal Carving 6.2% -> 78%, Fetish of Hakkar
  10% -> 47%, Troll Temper 12% -> 33%, White Ravasaur Claw 13% -> 36%,
  Dinosaur Bone 19% -> 31%, Thick Yeti Fur 61% -> 38%, Encrypted
  Twilight Text 33% -> 19%). `import_collected.py` runs it after every
  import, before the report. In game the shipped rate always wins: the
  live "~" override from 20 corpses is gone (`Catalog:WithDropRate`).

- **2026-12-02: The Collector records; Azeroth Atlas uses what it records.**
  User: "we want the collector as a side app like how questie does trace,
  it should be bundled with the map addon on release". The recording code
  was in two places: `Quest/QuestCollector.lua` and a copy in the
  Collector addon, which turned itself off when Azeroth Atlas ran. Now
  there is one copy, in `Companion/AzerothAtlas_Collector/Collector.lua`:
  - **The Collector ships in the release zip** as its own folder beside
    `AzerothAtlas/`, and `npm run deploy` installs it. It records whether
    or not Azeroth Atlas is running, into
    `SavedVariables\AzerothAtlas_Collector.lua`: the data file
    `Tools/import_collected.py` reads to improve quest locations. It still
    runs on its own for testers who can't run the full addon.
  - **Azeroth Atlas loads it first** (`## OptionalDeps`), lends it the map
    you're on (cave maps included, as before), and puts each new recording
    on the map within a couple of seconds, as before.
    `Quest/QuestCollector.lua` keeps only the merging and applying (932
    lines, from 1,357).
  - **Nothing recorded is lost.** What Azeroth Atlas recorded itself
    (`AzerothAtlasDB.global.QuestCollect`) is still read on the map, still
    imported, and exported when the Collector has nothing yet.
  - **The switch** "Record quest data as you play" (Settings > Debug,
    `/aatlas collect on|off`) is now the Collector's own. Turned off
    before, it stays off. With the Collector disabled in the AddOns list,
    Azeroth Atlas says at login and in Settings > Debug that nothing is
    being recorded.
  - The Collector's dungeon ids are the game's. The addon turns them into
    its own keys when it merges them. `import_collected.py` now also
    applies the addon's two dungeon aliases (Scarlet Monastery, Dire
    Maul), which it missed before.
  - The Collector's version now follows the addon's (1.1.1).
  - Tests: `collector.lua` records through the real Collector. It checks
    that both sides clean objective text the same way and that dungeon
    ids are merged correctly. `standalone.lua` checks the Collector's
    hooks. 1,491 checks pass. New code paths: restart the game fully.

- **2026-12-02: Questie, RareScanner and TomTom users in the group.** User:
  "we want this to work without running questie, the goal is to eliminate
  addon bloat and feature overlap ... we just want to send questie users
  our quest progress. Do the opt in option ... listen to rare scanner and
  tom tom too". New files: restart the game, not just `/reload`.
  - **Questie** (`Quest/QuestieComms.lua`). Group members running Questie
    show their objective counts in our quest tooltips and Party view, read
    from Questie's own messages; Questie doesn't need to be installed.
    Settings > Quests > Progress & group: "Send my quest progress to
    Questie users in my group" (**off** until turned on) sends ours in
    Questie's format, so their Questie shows it on its tooltips and party
    pins. Our version goes out as `0.0.0` so no one is told to update
    Questie; nothing goes to raids over 15 or battlegrounds; one message
    a second at most. Each objective's id in Questie's order is new data,
    `Quest/Data/QuestieObjectiveIds.lua` (3,840 quests, from
    `Tools/gen_questie_objective_ids.py`).
  - **RareScanner** (`Quest/DungeonRares.lua`). A world rare a guild or
    group member's RareScanner saw respawn glows "seen" on the map, and
    its tooltip gives the respawn time (the middle of the last 5 heard)
    and, after a kill, when it's due back. Switch in Settings > Dungeons >
    Loot & rares.
  - **TomTom** (`Map/Waypoints.lua`). Waypoints TomTom users send to the
    group or guild are added to your list (not whispers; not when the
    real TomTom is enabled, since it takes them itself). Switch in
    Settings > Map.
  - Tests: `questie.lua` (checked against bytes Questie's own writer
    produced), `waypoints.lua`, RareScanner checks in
    `dungeon_journal.lua`; the test EventBus now passes the event name
    first, as the real one does. 1,473 checks pass. Docs: page 11's
    "Other addons' messages". In-game checks Q-49, Q-50, D-72, N-17.

- **2026-12-02: three fixes from the architecture review
  (`Docs/Architecture/eval.md`).**
  - **Mail icon error.** Blizzard's mail icon calls its parent's
    `Layout()` on every mail update; the icon bar it's docked in had none,
    so every mail change raised "attempt to call a nil value" (2,148 times
    in the error log since 2026-11-21). The bar now has a `Layout()` that
    lays it out again on the next frame (`Map/MinimapDock.lua`).
  - **The error log kept every addon's errors.** It keeps an error when
    our folder is on the call stack, but the stack's first line is always
    its own handler, so Quartz, Details, Titan and the rest looked like
    ours (13 of 20 saved entries). That line is now dropped before the
    check, and from the saved stack (`Core/ErrorLog.lua`). Entries already
    saved stay until `/aatlas errors clear`.
  - **A leaked global.** `Quest/DungeonRares.lua` wrote the shared global
    `_` when the rare window opened; it's a local now.

- **2026-12-02: two static checks in the test suite** (`Tools/tests/
  static_checks.py`, run by `run.py`). **globals:** every file is compiled
  under Lua 5.1 and its bytecode read; a write to a global that isn't ours
  or a key binding fails, and so does a lower-case global read that isn't
  Lua's, WoW's or ours (a missing `local` or a typo). **lookups:** every
  `Modules.Quest/Map/Settings` name one part looks up must be registered by
  some file. Also notes the room left under Lua's 200-locals limit
  (`MinimapEngine.lua`: 32). Error-log tests now use a real-shaped stack.
  1,403 checks pass.

- **2026-12-02: branches cleaned up.** `release/1.1.1` and
  `dev/quest-data-checks` were merged into `main` (a straight line, no
  conflicts), pushed, and deleted; 2.0.0 work is on `dev/2.0.0`.

- **2026-12-02: addon messages tidied.** A boss kill heard from another
  Azeroth Atlas user is now only taken from party, raid or instance chat
  (it was taken from any channel, guild and whispers included). The
  guild/friend position receiver runs in a `pcall` like the others. The
  six copies of "which group channel?" are one helper, `Util/Group.lua`
  (a new file: restart the game, not just `/reload`). Tests for both.
- **2026-12-02: quest progress has its own message letter.** Group
  members' objective counts went out as `P`, the same letter as the map's
  guild position message, told apart only by channel. Progress is now `O`
  (`Quest/QuestParty.lua`); a `P` on a group channel is still read as
  progress, so players on older builds keep showing their counts. New test
  suite `Tools/tests/party.lua`; in-game check Q-48.
- **2026-12-02: comments say what's true now.** Every code file, the
  `.xml` load files, the toc and the hand-kept data files: dates, quoted
  requests, build steps and fix stories are gone; what each part does,
  why, and the traps to avoid stay. Wrong headers fixed (`MinimapEngine`
  "Mode: Live", `QuestRouting` "no travel planner", `MinimapWindow`
  "scaffolding", `QuestOverlay`'s frame levels). Comment lines 11,141 ->
  7,527; `MinimapEngine.lua` 8,314 -> 6,301 lines. No code changed
  (`Tools/tests/comments_only.py` checks that against git).
- **2026-12-02: deploy and release scripts; a README.** `npm run deploy`
  mirrors what the game loads into the game's AddOns folder (changed files
  only; says when a restart is needed). `npm run release` runs the tests
  and builds `dist/AzerothAtlas-<version>.zip`: the addon with its Docs and
  Screenshots, plus the export companion, and no `.git`, `.claude`, tools
  or root notes. It checks every entry and never rebuilds a shipped zip.
  `release:dev` makes test builds. One allow-list for both,
  `Tools/addon_files.py`. `README.md` for the GitHub page.

- **2026-12-02: quest factions checked on Wowhead.** User: "for any faction
  only quest do a search against wow head and veryfiy". New
  `Tools/wowhead_quests.py` (from the user's Playwright starter) reads each
  quest's Quick Facts from Wowhead Forever; `Tools/gen_wowhead_side.py`
  writes `Quest/Data/QuestDBWowhead.lua`. Wowhead's side now sets a quest's
  faction, and lifts a QuestieDB race limit that shuts out a whole faction
  (a limit to some of a faction's races stays). Recordings and `ManualSide`
  still win. All 163 quests the sources disagreed on were checked (162 on
  Wowhead Forever; list in `QuestFactionCheck.md`). QuestieDB 1.1.9 matched
  Wowhead on 136 of 162, Carbonite on 20 of 161. Fixed: 12 of the 16 Hyjal
  quests QuestieDB 1.1.9 made Alliance-only are for both factions
  (Blackthorne Blackout, The Staff of the Mountain, Taking to New Heights,
  The Capricious Corvid, ...); Gerenzo's Orders and the
  Super Reaper 6000 chain too; Shen'dralas is Horde-only; Gift Giving, A
  Thief's Reward and Silvia's Sword, hidden from everyone, are Horde.
  Of the 1,019 Forever quests the sources agree on, 88 were checked (87
  match; Greater Friend of the Library is for both factions, not
  Alliance-only); the rest are listed to check later.

- **2026-12-02: your own recordings applied (`QuestDataSuggestions.md`,
  with the user's notes).**
  - **Hand data wins:** recordings no longer add spots to an objective
    `ManualObjectives` sets (even emptied) or one with a zone-wide note.
    Without this, the import would have shaded Tanaris again for
    Gahz'ridian and Tanaris Field Sampling.
  - **Notes instead of shading:** Crystals of Power is zone-wide like the
    Tanaris quests (user: "all crystals are picked up from various
    locations across the map no need to shade all over"). Morrowgrain is
    grown from the Evergreen Pouch (2 Un'Goro Soil and a seed packet make a
    casing that sometimes holds it): the tracker counts your soil and shows
    the casing / pouch button, and Un'Goro and Darnassus aren't shaded any
    more. It's a Secret to Everybody shows A Small Pack to open; Chasing
    A-Me 01's Mithril Casing is "engineers make it, or the Auction House";
    The Ichor of Undeath keeps its Azshara point with a note that undead
    drop it everywhere.
  - **Givers:** Neeru Fireblade is in Orgrimmar's Cleft of Shadow (A
    Strange Request, Return to Witch Doctor Uzer'i), not in Feralas. The
    Forever battleground quests (Conflict at Darkspear Islands, Darkspear
    Islands Clash) are picked up and handed in at any Horde Warbringer /
    Alliance Brigadier General, like the classic ones (user: "this and
    other battle ground quest can be picked up from multiple locations").
  - **Drop rates:** a rate recorded from 20 or more corpses that's 1.5x
    off Wowhead's is shown instead, marked "~" (Theradric Crystal Carving
    ~78%, Wowhead 6%).
  - **Imported:** your account's 179 recorded quests. Sunken Temple's
    Fetish of Hakkar keeps its outdoor Swamp of Sorrows spots (user: they
    drop inside and outside).
- **2026-12-02: the standalone collector's Horde recordings applied
  (`QuestDataSuggestions2.md`).**
  - **Imported:** 208 quests, mostly Mount Hyjal, Winterspring and the
    Plaguelands. 25 Hyjal objectives no source placed now come from the
    recordings (Thorn Seeds, Bear Berries, Moonveil Moss, the bonfires and
    workstations, ...), plus extra spots for classic quests and recorded
    drop rates for Forever items.
  - **Factions:** the recordings rule now also overrides Carbonite's faction
    field (Outcast Necromancers, Tattered Journal), and a recorded quest
    proves its prerequisites (Seeds for a New Season, The Bounty of Nature,
    Hope for Hatchlings). User: "for any faction only quest do a search
    against wow head". Wowhead couldn't be read automatically (403, and its
    Side line is filled in by JavaScript), so every quest whose faction the
    sources disagree on is listed in `QuestFactionCheck.md` for a check by
    hand.
  - **Blacklist:** `gen_quest_import.py` read `Questie.IsForever` as false.
    River Ends (7790) and Rapid Escape (8152) are shown again, pinned to the
    Eastern Plaguelands spots the collector met their giver and Wayfinder
    at; 1374, 1375, 1380, 1381 and 3504, which Forever retired, are hidden.
  - **Givers:** Argent Dawn Commission (Horde) is handed in to Argent
    Officer Garush at the Bulwark; Lord Tirion Fordring in Western
    Plaguelands also gives Demon Dogs, Blood Tinged Skies and Carrion
    Grubbage; Felflick moved to Hyjal 49.33, 77.15 (13 sightings).

- **2026-12-02: Abigail Sawyer's chain in order.** User, on Grain of
  Memory: "abigail sawyer now offers a quest on my map i cant pick up ...
  notarized claim". QuestieDB gives none of the four quests a prerequisite,
  so all showed from level 54. `ManualRules` now chains them from the quest
  texts: Grain of Memory (97000) -> Sawyer's Legacy (97001, from the Old
  Wardrobe) -> Notarized Claim (97006) -> Wood Remains (97007); a
  `ManualChains` entry shows "part 2 of 4" and so on.

- **2026-12-02: a recorded faction beats QuestieDB's race limit.** User:
  "dont mark it alliance only if my horde brother did the quest".
  QuestieDB 1.1.9 made 16 Mount Hyjal quests Alliance-only; the standalone
  collector's Horde recordings include five of them (Ancient Allies,
  Violence Into Verdure, Rites of Respect, Woods Workshop, Stemming the
  Demon Tide). `Rules:Check` now ignores a race limit that shuts out the
  character's faction when the quest recordings (shipped or the player's
  own) show that faction with the quest (`Collector:FactionDid`). Takes
  effect for those five once the collector's data is imported. Review of
  that data: `QuestDataSuggestions2.md`.

- **2026-12-02: Mount Hyjal turn-ins; quest data rebuilt from the updated
  addons.** User: "i picked up gain of memory from abigail sawyer in under
  city upon picking up the quest my map shows a ? on her and routing points
  me back to her ... make sure all hyjal go to quest actually send us to
  hyjal and the proper point".
  - **Grain of Memory (97000)** now turns in at the Old Wardrobe, Mount
    Hyjal 33.3, 41.0. Carbonite's row had a giver and no turn-in, so the
    quest showed "?" on Abigail Sawyer and routing went back to her.
  - **Root cause:** `gen_quest_data.py` only took quests Carbonite *lacks*
    from QuestieDB, so a missing giver or turn-in on a quest Carbonite
    *has* was never filled. It now fills any Start / End a row lacks (or
    holds at 0, 0) from QuestieDB's givers / turn-ins: 159 turn-ins and 104
    pickups across the game.
  - **Stale sources:** the quest generator, chains and escort routes read
    the 2026-11-16 copies of Carbonite.Quests / QuestieDB / Questie beside
    the addon (QuestieDB 1.1.2). They now read the game's installed addons,
    like the other generators (QuestieDB 1.1.9, Carbonite.Quests 00026,
    Forever Dungeon Journal 3.0.0). The trainer import reads the installed
    Carbonite too.
  - **Hyjal audit:** all 174 quests QuestieDB ties to Mount Hyjal now have
    their pickup and turn-in on the map QuestieDB gives (with Ketharas's
    move from 12-01).
  - **Rebuilt from the updated addons:** quest rows, rules, chains, escort
    routes, drop rates, Dungeon Questie's lists, Forever Dungeon Journal's
    loot and quest lists, and Leatrix's dungeon boss pins (several bosses
    moved in its update). GatherMate2_Data, trainers and FDJ portraits came
    out unchanged.
  - **Note:** QuestieDB 1.1.9 makes most of Ketharas's quests
    Alliance-only (Ancient Allies, Seeds for a New Season, ...), so Horde
    characters no longer see them offered.

- **2026-12-02: Seeping Corruption's vials get a tracker button.** User:
  "the quest from undercity in azhara the tracker does not show the item to
  use, there are 4 vials each one needs to be used at a certain spot".
  QuestieDB lists only the Box of Empty Vials and the *filled* vials, which
  can't be used, so once the box was opened there was no button. The
  quest's `ManualQuestItems` entry now lists Empty Vial Labeled #1-#4, each
  with the tide pool it's filled at (QuestieDB's First-Fourth Tide Pool
  objects). New `near` field: the button holds the vial whose pool is
  closest to you and switches as you walk along the coast (checked once a
  second, outside combat); the "nearest quest's item" key follows it. The
  box shows first, until it's opened. Offline tests cover it.

- **2026-12-01: Ketharas is in Mount Hyjal.** User: "in moonglade i see an
  ! for 2 quest from ketharas, however she is not in moonglade she is in
  hyjal at 73.2 81.8". Carbonite's quest data put her on Dendrite
  Starblaze's spot in Moonglade on all 20 of her quests. New
  `ManualNpcPositions` (QuestDBManual.lua) moves an NPC on every quest that
  names them; she now stands at 73.3, 81.9 in Mount Hyjal (QuestieDB's
  spot), for her pickups and her turn-ins.

- **2026-12-01: Elven Legends (Horde) points into Dire Maul.** While
  checking the user's report of missing "!"s for Pusillin and the Elder
  Azj'Tordin and Elven Legends (both need level 54; they show from 54),
  the Horde Elven Legends turned out to place its objective on open ground
  in north Feralas, unnamed. Telmius Dreamseeker's remains are only inside
  Dire Maul, as the Alliance quest has it; the Horde one now matches.

- **2026-12-01: no made-up lines for follow-you escorts.** User, on A
  Little Help From My Friends: "there is no set escort path he follows
  you". Ringo, Mist, Shay Leafrunner and Kerlonian follow you, so their
  straight start-to-destination lines (generated because no real path was
  known) are gone. The destination stays the objective, and the tracker
  says the NPC follows you. Its tooltip says what to do on the way, and the
  item for it gets a tracker button: Spraggle's Canteen when Ringo faints,
  Shay's Bell when Shay wanders off, the Horn of Awakening when Kerlonian
  falls asleep.

- **2026-12-01: drop rates use Wowhead's numbers.** User, on The Scent of
  Lar'korwi: "no drop rate on this quest". QuestieDB's drop file has two
  tables, Wowhead's observed rates and cmangos' loot-table chances, and the
  generator let cmangos win. cmangos puts a flat 100% on hundreds of quest
  items, and the tracker hides 100% as a sure drop, so those showed no
  rate at all (the Ravasaur Pheromone Gland is 87% on Wowhead). Wowhead's
  rate now wins wherever it has one; cmangos only fills gaps. Items shown
  as sure drops fell from 430 to 70, and 629 quests' rates changed.

- **2026-12-01: cave entrances on cave maps.** User, in the Gaping Chasm:
  "there is no enterance or exit marked on the map ... mark those for all
  caves where you can". No data source we have places cave mouths, so the
  addon now records them: where the game's indoors flag flips inside a
  cave's map and settles the other way (held 3 seconds, so a blink isn't
  one), that spot is saved per account and drawn on the cave map with a
  new cave-mouth icon. `/aatlas cave` lists the known ones, `/aatlas cave
  exit` marks one by hand, `/aatlas cave forget` clears this cave's.
  Checked ones go in Map/Data/CaveExits.lua so everyone gets them.
- **2026-12-01: cave pins on the zone map.** User: "mark caves that have
  their own maps on the world map give us the ability to click to open the
  cave map like we do for dungeons". Every cave or mine with its own map
  gets a pin (new Caves filter) at its known entrance, else the middle of
  its map. On the big map, clicking it opens the cave's map zoomed to fit;
  caves with two maps (Maraudon, Blackrock Mountain) offer a menu. The pin
  steps aside while that cave's map is up.
- **2026-12-01: an X closes a cave's map.** User: "when we open a caves map
  put an x on the corner to close it and zoom back out". While a cave's map
  is open from its pin, an X sits in the big map's top-right corner. It
  goes back to what was up before: the zone you were looking at, at the
  same zoom and spot, or your own map if you weren't browsing.

- **2026-12-01: the Egg-O-Matic's Hippogryph Egg is on the map.** User:
  the Super Egg-O-Matic "works like you just give the quest item a
  hippogryph egg to the machine, flag where to pick up this item". The
  quest is taken and handed in on the spot, so it's never in your log while
  you look for the egg. While you can take it and have no egg, the egg's
  pin now sits on the hippogryph nests in south-east Feralas (about
  57, 77), and the machine's tooltip says what to bring and where. The pin
  goes once an egg is in your bags.

- **2026-12-01: timed quests count down in the tracker.** User, after
  Tanaris Field Sampling failed when its two-hour power source ran out:
  "show the timer in the tracker". A quest with a time limit shows the
  time left after its title, "(1:52:07)" in yellow and red in its last 5
  minutes. The tracker redraws every second while one is listed.

- **2026-12-01: Cuergo's Gold points at the mast, and warns of the
  ambush.** User: "instead of the shaded area for cuergos gold it is a the
  point 53.1 95.9" and "note to be ready for a 5+ mob ambush". The key
  objective and the chest are now one point at the Inconspicuous Landmark
  (53.1, 95.9) instead of the shaded beach. The tracker says "5 pirates
  ambush at the mast": using the treasure map there spawns five level 44-45
  Treasure Hunting pirates at once (warcraft.wiki.gg), and one drops the
  key.

- **2026-12-01: zone-wide quests stay off the map and out of auto-routing.**
  User: Gahz'ridian and Tanaris Field Sampling "still put a single point on
  the map near where ever i am ... get rid of that so there is no full zone
  quest clutter on the map", and "dont route on auto unless the only quest
  are full zone". That point was the game's own marker for the quest, which
  for these is just the nearest bit of the zone. A quest whose open
  objectives are all found zone-wide no longer gets that pin, shows no
  distance in the tracker, and the arrow only picks it on Auto when no other
  tracked quest has somewhere to go. You can still pick it yourself.

- **2026-12-01: Gahz'ridian and Tanaris Field Sampling are notes, not
  shading.** User: "for both quest lets not mark the entire zone as their
  spawn lets just notate this in the tracker and journal". Gahz'ridian had
  one wrong spot; its ornaments come from sand mounds all over Tanaris.
  Field Sampling shaded most of the zone for its basilisks, hyenas and
  scorpids. Neither quest marks the map now. The tracker and Quest Journal
  say what to do ("sand mounds all over Tanaris", "basilisks all over
  Tanaris"), and the arrow doesn't send you back to the quest giver until
  they're done. Each Field Sampling line also counts the untested samples
  in your bags ("basilisks all over Tanaris, 5 untested"), since only some
  come out Acceptable from the Field Testing Kit.

- **2026-12-01: Tooga is where he really stands, and Oasis is on his
  escort.** User: Tooga's "!" in Tanaris was "marked at 29.4 60.4 I dont
  see any npc here"; in game he wanders "around 30.4 70.8 and only offers
  toogas quest". His pin is there now. Oasis, the new breadcrumb, isn't
  offered there: you get it from Tooga on the escort, at the pond at
  41, 54, and turn it in there too (a Wowhead Forever comment). The map
  shows Oasis at the pond only while Tooga's Quest is in your log.

- **2026-12-01: Challenge of the Desert Wolf waits for Odd Totems.** User,
  level 53 Undead priest: the Odd Totem in Tanaris showed a "!" "but i
  cannot pick it up". Wowhead Forever lists it as the second step of the
  Odd Totems series, after Odd Totems (95751), which no quest database we
  read has. The map now offers it only once you've done Odd Totems.

- **2026-11-30: Hol'anyee's Big Book of Big Lizards waits for level 54.**
  User, level 52: the map showed Hol'anyee Marshal's "!" in Un'Goro, but
  "the quest is not in her list". No source gives the quest a level, so it
  was offered to everyone. It now shows from level 54, the level Mount
  Hyjal's other new quests ask for.

- **2026-11-30: repeatable quests get a blue "?".** User, at Dadanga in
  Un'Goro: "he needs a blue ? his quest is a daily or weekly some sort of
  repeatable". A quest giver whose quests can all be done again (Dadanga is
  Hungry!, cloth and war-effort turn-ins, Darkmoon Faire, Craftsman's Writs:
  745 quests, from QuestieDB) shows the game's blue "?" instead of the "!",
  and its tooltip marks each one "(repeatable)". A giver with a new quest
  as well keeps the "!".

- **2026-11-29: Chemist Fuely's slime quests lead to the oozes.** User: "a
  sample of slime is done in felwood, the map is routing me to under city
  to the quest giver" / "a batch of ooze doing the same thing in un goro is
  not showing on the map". A Sample of Slime... and ... and a Batch of
  Ooze ask for the tested samples, which come out of the Testing Equipment
  beside Fuely, so the map had them in Undercity. The map and the tracker
  now send you back and forth between the two places, showing only the one
  you're on (no dotted lines). First, the oozes in Felwood or Un'Goro
  Crater, whose tooltips name the sample they drop. Then, once
  you carry about 4 raw samples for every good one still needed (20 to
  start: only about 1 test in 3 comes out good), the Testing Equipment.
  It stays there while you test, and goes back to the oozes only when
  every raw sample is used and you're still short. The tracker's item
  button opens the tested-sample boxes.

- **2026-11-29: PvP quests and reputation turn-ins hidden by default.**
  User: "in cities we have a bunch of pvp related quest and rep turn in
  quest for trade items, lets have those off by default then be able to
  turn them on in our settings". Two new settings under Quest pins on the
  map, both off: PvP quests (the Warsong Gulch, Arathi Basin and Alterac
  Valley quests, the marks of honor turn-ins, A Call to Arms: The
  Plaguelands!) and reputation turn-ins (the cloth donations, the war
  effort's "The Horde / Alliance Needs ...!", commendation signets, signets
  for war supplies). Inside a battleground its PvP quests always show.
  Quests already in your log aren't affected.

- **2026-11-29: the map zooms in when you enter a city.** User: "how
  dungeon maps zoom in a little when you go in, make that happen when we
  enter a city". Walking into Orgrimmar, Thunder Bluff, Undercity,
  Stormwind, Ironforge or Darnassus zooms the map in two clicks of "+" from
  where it was; leaving puts your zoom back. Back from Ragefire Chasm into
  Orgrimmar keeps the city's zoom. Settings > Map controls > Cities sets the clicks
  (0 turns it off).
- **2026-11-29: a run's details open beside the journal.** User: "when
  clicking on a run instead of showing all the info below like a collapsable
  show it to the side like the quest text does seems more managable". The
  Runs tab keeps the list of runs; clicking one shows it in a panel at the
  journal's side, where the quest text goes: its time, bosses, deaths, trash,
  XP, gold and loot value, then each boss with its time and drops, the
  podium and the other drops. Another run replaces it; the same run again,
  the close button, another tab or closing the journal hides it. The shown
  run is highlighted in the list.
- **2026-11-29: A fresh copy of a dungeon is a new run.** User: "live dungeon
  tracker does not reset on its own after leaving a dungeon and coming back
  to a fresh one, still showing old run with timer running". A run knew its
  copy of the dungeon only from the GUIDs of kills, which this client hides
  inside - so a fresh copy looked like the old one, carried on for 90
  minutes. Now the creatures you target, mouse over or see nameplates of
  tell it (as Forever Dungeon Journal reads them): another copy ends the old
  run, and the next kill starts a new one, with a line in chat. So does a
  boss of this run seen alive again, and walking back into a run whose last
  boss is dead.

- **2026-11-29: Turn in elsewhere says where.** User: "on the turn in else
  where quest on the title line add (zone - subzone)". On the tracker in
  Dungeon mode and on the journal's Quests tab, a quest to hand in outside
  the dungeon has its turn-in place after its name, as Leads to has.

- **2026-11-29: Kills named in a group.** User: "we killed hukku one of the 6
  sub bosses and its not tracking on the live tracker" (Trash 0 too). In a
  group the XP line ends "(+N exp group bonus)", and our pattern wanted the
  line to stop after "experience." - so no kill was ever named in a group:
  no trash, and no boss the game reports no fight for (the six Altar Bosses,
  and rares). The XP line may now go on, as Forever Dungeon Journal reads it.

- **2026-11-29: Dungeon Run window counts trash and gold properly.** User:
  "live dungeon tracker is not counting trash mobs and not matching the loot
  value and gold to what dungeon journal shows"; "we want gold and loot value
  separate in our tracker and we want to keep trash kill counts". Inside a
  dungeon this client hides who died (PARTY_KILL names no one); those kills
  were dropped, so only mobs that also gave an XP or death line counted. They
  count now, as Forever Dungeon Journal counts them, merged with the XP or
  death line for the same mob. Gold waited for the money chat line, which can
  come after the coin - so often nothing counted; now any coin gained inside
  counts, except selling at a vendor. Gold and Loot value stay separate (FDJ's
  Loot value is the two added together).

- **2026-11-29: Sunken Temple dragons in pairs; the boss slider no longer
  moves quest pins.** User: "there are 4 dragons, they are fought in pairs
  give each pair 1 icon instead of having 4 crammed in that room"; "the boss
  icon size is moving the ? quest turn in ... for altar of hakkar it shifts it
  left and right". Dreamscythe & Weaver and Morphaz & Hazzas are one pin each
  again, with a "fought together" line on hover: Morphaz & Hazzas in the
  bottom room, Dreamscythe & Weaver where the south tunnel meets the ring
  (user: "more about where my cursor is ... on the edge of the main room and
  that tunnel"). Pins drawn on top of each other are spread apart:
  bosses now only from bosses, everything else only from the rest - so
  making bosses bigger never pushes a quest giver, turn-in or entrance off
  its spot, in any dungeon.

- **2026-11-29: Quests tab - Collapse all / Expand all.** User: "we want to
  be able to collapse all the quest text in the quest tab on the dungeon
  journal down to just the title and in your log if its there or what ever
  else may go on that line depending on state". A switch at the top of the
  Quests tab folds every quest card to its name, with its state on the right
  (In your log, Pick up, Turn in inside, ...), or opens them all. It offers
  Collapse while any card is open. Each card's own +/- still works.

## 1.1.1 (2026-11-29)

- **2026-11-29: Wanted loot by Shift-right-click - clearer; a boss's whole
  loot table from its menu.** User: "on the loot tab shift right click is
  linking item in chat not marking as wanted"; "the left click menu in the
  dungeon journal should support linking the bosses entire loot table to
  chat". The confirmation said "Wanted: [item link]" - in chat that read as
  the item being linked; now it names the item plainly and says where it
  shows (the tracker in Dungeon mode, the Dungeon Run window). Linking a
  boss's loot table (its right-click menu) takes the entire table the
  journal lists - shared and probable drops too, not only the boss's own.
  (Left-clicking a boss's heading opening the menu was tried and taken
  back - user: "right click opens the menu, left click should not open the
  right click menu, it's annoying". Left-click goes to the Enemies tab, as
  before.)

- **2026-11-29: Shift-right-click an item in the Dungeon Journal to want
  it.** User: "in journal on loot tab shift right click should flag loot as
  wanted". Again to stop wanting it; chat says which. Filed under the
  dungeon and boss it drops from, like ticking it. The item's hover and
  its right-click menu say so. (Shift-left-click still links it.)

- **2026-11-29: Link a boss's loot table to chat.** User: "in both
  trackers and the journal can our right click menu also have an option to
  link the loot table to chat". Right-clicking a boss - in the Dungeon
  Journal, on the Quest Tracker, or a portrait in the Dungeon Run window -
  now offers "Link the loot table to the group" (in a group: one message
  per line of links to party / raid / instance chat) and "Put the loot
  table in the chat box"; out of a group it goes into the chat box to send
  where you like. "Lord Cobrahn loot: [item] [item] ...", split into lines
  under the chat limit, never inside a link. A group (Sunken Temple's Altar
  Bosses) links every member's loot, each item once.

- **2026-11-29: The settings window, redesigned - and every dungeon
  setting in it.** User: "everything we have been working on today and the
  entire dungeon journal system need settings exposed in our settings menu
  which is getting a bit cluttered can you make it bigger and redesign it
  to be more intuitive". 820x620 (was 380x440), with a sidebar of short
  pages in five groups instead of five long tabs: General (General, Style),
  Map (Layers & icons, Map controls, Navigation, Gathering), Quests (Quest
  Tracker, Arrow, Quest Journal, Quest text, Progress & group), Dungeons
  (Dungeon Journal, Dungeon mode, Dungeon Run window, Loot & rares, Dungeon
  maps) and Advanced (Debug). Each page has a title and a line on what's on
  it, gold section headings, and hover tips on the new switches. It opens
  on the page you left it on; `/aatlas settings runwindow` (or any page id)
  jumps straight to one. New switches: quest cards start folded; the Find
  group and LFG Forever buttons; tracker notes open by default; wanted loot
  on the tracker; the run window's numbers, rares and wanted loot, and its
  portrait size; dungeon maps' opening zoom and their numbered quest spots.
  New buttons: open the Dungeon Journal, delete every run, show the run
  window now, put it back in place, reset the current run, clear the
  wanted loot list (the last three ask for a second click).
- **2026-11-29: Delete runs from the Runs log.** User: "add the ability to
  delete runs from the runs log". Right-click a run: show / hide its
  details, delete it, or delete every run of that dungeon; a "Delete all
  runs here" line under the totals does the last. Each asks first.
  Shift-right-click still deletes one at once (after asking).
- **2026-11-29: Sunken Temple: Fetish of Hakkar and Atal'ai Haze off the
  map.** User: "both zapper fuel and fetishes of hakkar drop from mobs all
  over st no need to mark these 2 on the map it confused just note on the
  tracker". No more shaded area or marker for them; the tracker says
  "(Atal'ai trolls all over the temple)" / "(worms, lurkers, oozes all over
  the temple)" after the objective.
- **2026-11-29: All four dragons in the bottom room.** User: "still only
  showing 2/4 of the dragon bosses that are in the bottom room". Dreamscythe
  and Weaver moved from the ring down beside Morphaz and Hazzas, two by
  two, as the game's own map has them.

- **2026-11-29: Find a group from the Dungeon Journal.** User: "add a
  find group button to the journal that will open blizzards group finder,
  and another one that will open our own lfg forever addon instead if
  installed otherwise hide the button". Two buttons at the right of the
  journal's header: Find group opens the game's Looking For Group window;
  LFG Forever (shown only when that addon is loaded) searches it for the
  dungeon you're looking at - or just opens it, when it has no listing by
  that name. Sunken Temple is found under its listing's name, The Temple of
  Atal'Hakkar.

- **2026-11-29: Sunken Temple's four dragons, a pin each; the run window's
  wanted loot as icons.** User: "2 of the 4 dragons are not on the map",
  then "on the live tracker just loot icons for the wanted list, we can
  hover over for the full item info". The map pinned each pair once
  (Dreamscythe & Weaver, Morphaz & Hazzas); now all four have their own
  portrait and dragon - Dreamscythe and Weaver side by side on the ring
  they fly round, Morphaz and Hazzas together before the Shade of Eranikus
  (vmangos spawns, fitted to the map). Morphaz turns gold for Blood of
  Morphaz on his own. The Dungeon Run window's wanted loot is a row of item
  icons: the edge is the item's quality, red when it dropped to someone
  else, gold when you won it; greyed once its boss is down without it.
  Hover for the item. The tracker keeps its icon-and-name lines.

- **2026-11-29: Dungeon Run window was empty - fixed.** User: "our new
  dungeon tracker window for runs is empty now". Its rows were laid out
  against the journal's own page (hidden) instead of the window's.
- **2026-11-29: Sunken Temple's bosses in run order, the altar trolls on
  the map.** User: "group the bosses together ... the 4 dragon bosses, the
  6 altar bosses, the 2 troll bosses in the lair of the chosen ... and order
  them in the typical common order. lets get portraits and dragons for the
  6 altar bosses and place them where they go". Everywhere the bosses are
  listed (journal, run window): Atal'alarion, the Altar Bosses, Jammal'an
  and Ogom, the Avatar of Hakkar, the four dragons (Dreamscythe & Weaver,
  Morphaz & Hazzas), the Shade of Eranikus. On the map each of the six
  trolls has its portrait and gold dragon at its own altar on the balcony
  ring - which troll stands where worked out from the vmangos spawns,
  fitted to this map through the six statues. The statues' numbers moved to
  Forever Dungeon Journal's exact spots.

- **2026-11-29: Dungeon Run window - no rings, bigger portraits, a reset,
  trash, loot value, wanted loot.** User: "no rings bigger portraits add a
  reset button keep the trash mob count color should match our regular
  quest tracker window", "add loot value separate it from gold", "add icons
  for the want list of gear to the live tracker too keep them in the
  regular tracker as well, once the boss is killed grey them out, if the
  loot dropped make the name in red if we won make the name in gold".
  Portraits are bigger and have no rings (a rare gets a small dot: green
  nearby, yellow seen). The title is the tracker's Dungeon-mode blue, the
  headings its gold. Numbers: Time, XP, Trash, then Gold (coin looted) and
  Loot value (what the items you received sell for) apart. A reset button
  by the close button ends the run (kept in the Runs tab) and starts a new
  one with the next kill. Wanted loot: icon and name in the window and in
  the tracker - grey once its boss is down without it, red when it dropped
  to someone else, gold when you won it (an item you loot stays shown,
  gold, for the rest of that run).
- **2026-11-29: The Dungeon Run window, restyled.** User: "style the live
  dungeon tracker way more like dungeon journal, this is too much -
  portraits only, info on hover". Now laid out like Forever Dungeon
  Journal's live tracker: the dungeon and bosses down in the title, Time /
  XP / Gold in columns, then round portraits - the bosses, a group's
  members in a strip of their own (Sunken Temple's six Altar Bosses), the
  rares ringed by what's known of them (green nearby, yellow seen). Killed
  ones are greyed and ticked. Everything else is on hover (kill time, drops,
  a rare's state; the numbers: the run's summary). The window's height fits
  what's in it; its width is yours.
- **2026-11-29: The run has its own window.** User: "the active run
  dungeon tracker should be in its own window not the regular tracker where
  all the quests are, we want it to look similar to the one in dungeon
  journal". The Dungeon Run window opens inside a dungeon: a card with the
  time, bosses down, XP, gold, trash and deaths, then every boss as the
  journal's Enemies page draws it (portrait, greyed and ticked once down,
  its drops under it), the rares, and drops from no boss. Click a boss for
  it in the journal; right-click for its menu. Drag and resize it (saved);
  its close button hides it until you next go in. The quest tracker keeps
  the quests. Settings: "Show the Dungeon Run window inside a dungeon".
- **2026-11-29: Sunken Temple's Altar Bosses are one boss.** User: "make
  the altar bosses in st function the same as in dungeon journal". The six
  troll guardians (Gasher, Hukku, Loro, Mijan, Zolo, Zul'Lor) count as one
  boss, down when all six are, with "2/6 down (Gasher, Hukku)" until then
  and all six's drops under it. Each troll's kill used to count as trash.

- **2026-11-29: Sunken Temple's map shows the quests done inside.** User:
  "the only quests showing on the map inside ST are the 2 turn in ones ...
  I do not see where to pick up essence of eranikus ... my blizzard map
  shows all statues on the map and the order". Now flagged (gold, with the
  objective in the tooltip): Morphaz (Blood of Morphaz - "Morphaz & Hazzas"
  is two bosses in one pin and each name counts now), Jammal'an the Prophet
  ("Head of Jammal'an" names him without "the Prophet"; plus "kill the six
  balcony guardians first"), the Avatar of Hakkar (filling the egg), and
  the Shade of Eranikus (drops the Essence that starts The Essence of
  Eranikus). Fetish of Hakkar and Atal'ai Haze, which drop all over the
  temple, get a marker each (the whole area shows while the quest is
  hovered in the Quest Journal). With Secret of the Circle in your log the
  six statues are numbered 1-6 in the order to click them (from the game's
  own map: south, north, south-west, south-east, north-west, north-east).
- **2026-11-29: Dungeon Journal quest cards fold.** User: on the quest tab
  "all the quest text and reward stuff should collapse so we can only see
  the quest name and expand back". Quests-tab cards start folded to their
  name (and state); the "+" before the name opens one, "-" closes it.

- **2026-11-29: Dungeon maps open closer in.** User: "default zoom on
  dungeon maps should be + 3 ticks of our button in from where it is". A
  dungeon floor still fits the window first, then starts three "+" clicks
  further in (Sunken Temple: 7.0 -> ~33.8). Leaving still brings back your
  outdoor zoom; switching to another floor to look at it still fits it whole.

- **2026-11-29: Tracker notes fold away.** User: "the notes in tracker
  lets make those collapsible hidden by default it takes up a lot of room".
  A turn-in-inside note (the Altar / Idol of Hakkar) and a "Pick up inside"
  quest's "where it is" line are hidden; a grey "+" before the title says
  there's one, and hovering the quest shows it. Click the "+" to open it
  ("-" closes it; user: "the + button doesnt work" - it's a button now), or
  right-click the quest, "Show where to turn in". A collapsed quest's "+"
  opens its objectives the same way.

- **2026-11-29: One order, top to bottom, in the tracker and the journal.**
  User: "gathering, leads to, outside dungeon quest, pick up quest inside,
  inside dungeon quest, turn in inside, turn in elsewhere, loot want list";
  "when disappearing tracked stuff in a smaller window it should eat up from
  the bottom always - currently it eats quests before loot". The tracker's
  "Pick up inside" and "Wanted loot" now sit among the quest headings in
  that order, and a window too small for everything cuts from the bottom
  (wanted loot first, then the turn-ins ...), never quests ahead of loot.
  The journal's Quests and Overview tabs use the same sections, plus a
  Wanted loot section and Done last; "Turn in" is now "Turn in elsewhere".

- **2026-11-29: Quests handed in inside a dungeon.** User: Into the Depths
  and Secret of the Circle "showing done not quite to actually turn them
  in"; "show them in a turn in section or a turn in inside the dungeon
  section ... so players do not miss in dungeon turn ins". Neither lists an
  objective, so the game calls them complete as soon as they're taken; both
  are handed in at the Altar / Idol of Hakkar at the bottom of the temple.
  - Dungeon Journal: "Turn in inside <dungeon>" (first, under Leads to),
    "In your log", then "Turn in" (outside) - separate sections. Inside
    turn-ins say where (new TurnInNotes data: the altar, and the six
    statues' order for the Idol).
  - Tracker: "(turn in inside)" instead of "(Complete)", the note under it,
    and a "Turn in inside <dungeon>" heading near the top.
  - They no longer count as done: no "Hand in" phase outside while they
    wait, and "all my quests are done" waits for the hand-in.

- **2026-11-29: "All my quests are done" for the group.** User: "when they
  complete the final one announce to the chat all dungeon quest have been
  completed and let the group know if they missed something now is their
  time to get it before the group disbands". Inside a dungeon, the
  dungeon's quests you hold whose work is in there are watched; quests you
  don't hold (another class's, the other faction's, ST's level 60 one)
  never count. When the last is done - objectives complete, or turned in
  inside - the group gets one line ("All my Sunken Temple quests are done!
  If you still need a quest kill or item in here, now's the time - before
  the group heads out."), once a visit. Solo: just a note to you. Settings:
  "Dungeons: tell the group when all my quests in there are done".

- **2026-11-29: Sunken Temple test fixes.** From the user's in-game notes.
  - Horde: The Sunken Temple (Witch Doctor Uzer'i, Feralas) and the chain
    after it were missing, with no "!" on the map in Dungeon mode. Forever
    Dungeon Journal's chain names the Alliance quest; a one-faction step now
    swaps for this faction's twin.
  - Pool of Tears: the Atal'ai Artifacts all round the lake and shore (68
    spots), not one point. The Ancient Egg: the cave mouth atop Jintha'Alor
    (59.1, 78.6), then the egg in the back room (57.5, 86.6).
  - Tracker, Dungeon mode: a **Fast** button (and a setting) works out the
    order to pick up, do and turn in every lead-in quest that walks the
    least (trips to the other continent count as a long walk), lists it
    stop by stop, and the arrow follows it.
  - Tracker header: no dungeon name before "- Gathering"; its "-" folds the
    section (right-click: the journal, Shift-click: Ready).
  - Quests you can't get yet (level, or any other reason) no longer show
    on the tracker.
  - Ready (or inside): a "Pick up inside" section under the quests, saying
    where each giver is in there. The journal folds "Quests to gather".
  - Gathering lists show the chain icons and "(part 2/4)"; "Leads to" rows
    show "(Zone - Subzone)"; chains that lead to a dungeon add "(part 4 in
    dungeon)" / "(part 4-5 in dungeon)".
  - Loot links: Shift-click or Shift-right-click on loot (Loot tab, boss
    loot in Enemies) links it, even for an item the game hasn't loaded.
  - Tracker's right column (wanted loot's boss) stays on one line, growing
    left.
  - Wanted loot moved to the bottom of the tracker (user: "wanted loot list
    should be at the bottom of the tracker").
  - Fast: a sea trip counted as a 2,500-yard walk, less than Ratchet to
    Tanaris, so the order hopped continents four times (the user's
    screenshot). A trip now outweighs any walk on one continent; the
    tracker's yards count only the walking.

## 1.1.0 (2026-11-28)

- **Quest, item and mob clicks everywhere.** User: "make sure we can do the
  same things with a quest from right clicking them and shift control click
  ... as we can with the quest journal and then support linking for items ...
  give a copy option and a share mob info to chat option".
  - Dungeon Journal quests: click for quest text, Shift-click to route,
    Ctrl-click to track, right-click for the menu, Shift-right-click to link.
    Quests not in your log get a menu too (text, route to the giver, link,
    Wowhead link).
  - Tracker Dungeon mode pickups: click routes, right-click opens the menu,
    Shift-right-click links, Ctrl-click opens the quest text.
  - Items (journal loot, tracker wanted loot): Shift-click links, Ctrl-click
    tries the item on. Right-click opens a menu: link, try on, want / stop
    wanting, Wowhead link.
  - Mobs and bosses (journal Enemies, tracker boss / rare rows, map rare
    pins): right-click for "Share info with the group" (split into
    chat-sized lines; into the chat box when solo), "Put info in the chat
    box" and "Copy info". The info is the name, level, dungeon and its
    dangerous abilities.

- **2026-11-28: Tracker title bar.** User: "give the - button that collapses
  it ... a - button that looks like the x button and move it next to the x
  then it should be skull journal and auto". The roll-up button is now the
  game's own minimize button, from the same art as the close X; it shows the
  expand button while rolled up. Title bar, right to left: X, roll up, skull
  (Dungeon mode), Journal, Auto.

- **2026-11-28: Rares across the whole world, and on the zone maps.** User:
  "enable rare scanning across the entire map and add rare spawn locations to
  the world zone maps with option to turn off resize and change opacity in the
  right click menu".
  - The rare scanner (`Quest/DungeonRares.lua`) now works out in the world too
    (Settings: "Rares: scan the open world too"). It uses the same nameplate,
    mouseover, target and minimap detection, the same alert and the same
    click-to-target window. A rare that's out of sight for 5 minutes and then
    seen again alerts again. Friendly "rares" are ignored. Last seen / killed
    is kept per character.
  - New data `Map/Data/RareSpawns.lua` (from `Tools/gen_rare_spawns.py`): 399
    world rares from QuestieDB's Forever data with 1,486 spawn points on 44
    zone maps, plus 3D models and notable loot from the vmangos database.
    Rares the game calls rare that the data lacks are learned, along with the
    spots where you saw them.
  - New map layer `Map/RarePins.lua`: the game's rare star (gold for rare
    elites). It pulses green when the rare is nearby, glows yellow when seen
    in the last half hour, and greys out when killed. Hover for level, status
    and loot; click for a waypoint. Every zone of your continent is drawn when
    zoomed in, only your own zone when zoomed out.
  - Right-click menu: "Rare spawns: shown / hidden", plus "Rare icons"
    (opacity) and "Rare icon size" sliders. Also in the Filter menu ("Rare
    Spawns") and Settings > Map.
- **2026-11-28: Dungeon quests to gather say where; dungeon pickups apart.**
  User: "in the quest tracker and quest list the quest to gather outside each
  quest name put (zone - subzone)"; "separate out from the gathering list
  quests that are picked up in dungeon give them their own section".
  - Each quest to pick up shows "(Zone - Subzone)" for its giver (or its
    chain's first giver), in the tracker and the Dungeon Journal. The subzone
    is the map's area label holding that spot (`DungeonIndex.PlaceName`).
  - Quests picked up inside the dungeon have their own section, "Picked up
    inside <dungeon>", in the journal and the tracker.

- **2026-11-28: Dungeon rares - accurate tracking and a click-to-target window.**
  User: "look at rare scanner and how it works to detect rares in dungeons, we
  want to be accurate ... pop up a window like rare scanner where we can notify
  the player the rare is nearby and can target the rare". New
  `Quest/DungeonRares.lua` (our own code, studied RareScanner's approach only).
  - Detection like RareScanner's: nameplates, mouseover, target, focus and
    minimap vignettes, keyed by the npc id from the unit's GUID, with
    `issecretvalue` guards and a fallback to the unit's name. Plus a sweep of
    visible nameplates every second while inside.
  - Which npcs are rares: Forever Dungeon Journal's rares, the mob data's rare
    ranks (adds Razorfen Spearhide, Verek), and anything the game itself
    calls rare / rareelite - learned and remembered per character.
  - A learned rare's kill counts as a rare kill, not trash.
  - Tracker: a **Rares** section lists every rare of the dungeon as
    killed / nearby / seen / not seen, from the moment you're inside. Click a
    seen one to reopen the target window.
  - Popup: a secure click-to-target window (`/cleartarget` +
    `/targetexact <name>`) with the rare's 3D model, level, danger tags, loot
    count and a "drops wanted loot" note. Found in combat: the alert comes at
    once and the window opens when combat ends. Right-click closes, Shift-drag
    moves; it closes itself once the rare dies or is gone 90 seconds.
  - Settings: alert, sound and popup toggles in the Dungeon Journal section.

- **2026-11-28: Enemies tab, chain steps, quest text, Podium, wanted loot.**
  - **Enemies tab (was Bosses).** User: "make it enemies tab, show all the
    trash mobs and their loot tables put an ! on the picture of any one of
    them that has dangerous abilities like cc heals or enrages"; "for the
    bosses include their abilities, make them collapse separately".
    - Bosses and rares: each card has its abilities (icon, name, what it
      does) and its loot under it, folding separately. A red **!** on the
      portrait, and CC / Heals / Enrages tags, when it has dangerous casts.
    - Trash: every trash mob in the dungeon (or wing) with portrait, level,
      Elite, spawn count, abilities and its own drops with drop chances.
      Dangerous ones come first and carry the **!**.
    - Forever's own dungeons: what your runs killed shows there.
    - Overview gains a "Dangerous trash" line. Boss tooltips (journal, map
      pins, tracker) list abilities with the dangerous ones marked.
    - Data: `Tools/import_vmangos_mobs.py` builds `Quest/Data/DungeonMobData.lua`
      from the VMaNGOS world database (classic 1.12): 446 trash mobs (159
      dangerous) in 26 dungeons and wings, 150 bosses' casts, 771 spells.
      World-drop tables are left out of trash loot.
  - **Chains:** "it shows cenarion aid as done, we want to just hide the
    first parts of the chains that are done and show ... the current quest
    we are on ... leads to sunken temple".
    - An earlier step of another of the dungeon's quests is folded into
      that quest instead of listed on its own: Cenarion Aid into Blood of
      Morphaz, Test of Lore into Final Passage.
    - A new **Leads to <dungeon>** section shows the step in your log
      (e.g. Of Coursers We Know) with its progress, "leads to Blood of
      Morphaz in Sunken Temple - step 2 of 4", and the remaining path.
      Done steps collapse into "N earlier quests of the chain done".
    - Forever Dungeon Journal's fixed chains now also include the quest
      data's prerequisites of their first step (FDJ leaves out "optional"
      intros the game still requires).
  - **Why a quest isn't available** (user: "if a quest is not available
    say why"): every blocked quest says why in words: the earlier quest by
    name, the profession, the reputation faction, race, level range, an
    exclusive quest already taken, or "no reason known". Also in its
    tooltip and in the quest text panel.
  - **Quest text beside the window** (user: "clicking on a quest should
    bring up its quest text to the side like the quest journal"). Click a
    quest in the Dungeon Journal: the Quest Journal's side panel opens for
    it, even when it isn't in your log. It shows where it's picked up and
    turned in, its objective, notes, reward items, and whether you can take
    it now (if not, why). Its Route button goes to the pickup.
    Right-click now routes the arrow; Shift-click links it.
  - **Podium support** (user: "log its awards to each run ... optional
    dependency"): with Dalorrian's Podium installed, each end screen's
    awards are copied onto the matching run (same map, time inside the
    run). They're kept with the run, so every run's awards are kept, not
    just Podium's last 5. The Runs tab shows your award on each run, the
    whole screen when a run is opened, and "Podium awards" in the totals.
    `## OptionalDeps: Podium`.
  - **Wanted loot** (user: "be able to track any piece of gear ... give it
    a check box add it to the tracker window give notifications via sound
    and chat alert, make the player auto say in party or raid that they are
    rolling need on it and pop up a small window ... give a roll need
    button").
    - Every loot row (Loot, Enemies, Overview) has a checkbox. Ticked items
      are highlighted, and a "Wanted" filter on the Loot tab shows only them.
    - Tracker (Dungeon mode): a "Wanted loot" list for the dungeon, each
      with its boss ("(down)" once killed in the current run). Right-click
      takes one off.
    - When a wanted item comes up for a roll: a raid-warning sound, a chat
      line and on-screen warning, "Rolling Need on [item] - it's on my
      list." to party / raid / instance chat, and a small movable window
      with the item, its time left, and Need / Greed / Pass buttons. In a
      loot window without a roll: the alert and the window without buttons.
    - "You receive loot: [item]" takes it off the list.
    - Settings, Dungeon Journal: sound on / off, tell the group on / off.

- **2026-11-28: Dungeon Journal tabs, chain pages, richer bosses and loot.**
  User: "give the dungeon journal ... 5 tabs the first should show all of
  the main 3 quest bosses and loot, look at the dungeon journal addon
  display chains in the same drop down enhance the boss and loot view".
  - **Five tabs:** Overview | Quests | Bosses | Loot | Runs.
    - **Overview:** the dungeon's location and description, its quests,
      compact boss cards, the best loot (blue and up, with a link to the
      Loot tab) and a one-line summary of your runs.
    - **Quests:** a card per quest with Forever Dungeon Journal's
      objective, pickup, turn-in, reward summary, reward items, notes and
      warnings. The chain's steps are listed under each quest: done, in
      your log, or next.
    - **Bosses:** a card per boss with its portrait, level, RARE and
      killed tags, item count, the quest that needs it, and the game's own
      encounter-journal text where the client has it. Its loot sits under
      it (click to fold), tagged shared, probable and "for you".
    - **Loot:** every item grouped by boss, as cards with an icon and a
      quality-coloured edge. Filters: All, For me (your best armour type,
      your class's weapons, jewellery, cloaks, trinkets), Recipes, and
      Blue+. Each item shows how often it dropped in your runs and how
      often you won it. Ctrl-click tries an item on.
    - **Runs:** totals (runs, finished, best and average time, XP, gold,
      items won), then each run. Click a run to see its kills in order,
      with every drop and its winner.
  - **Quest chains in the dungeon list:** Forever Dungeon Journal's chain
    pages (Alterac Valley Quests, Cozy Sleeping Bag, Tier 0.5, Onyxia
    Attunement, Mallet of Zul'Farrak) appear under a "Quest chains" header,
    in FDJ's step order, filtered to your faction and class. These pages
    have only the Overview and Quests tabs.
  - `Tools/import_fdj_loot.py` now also exports dungeon descriptions and
    locations, full quest details with reward items, and the chain pages.

- **2026-11-28: The Dungeon Journal.** User: "our own stand alone version
  of dungeon journal dungeon questie and forever dungeon routes rolled
  into one". Plan in Docs/DungeonJournalPlan.md.
  - **The Quest Journal has tabs:** Quest Journal | Dungeon Journal. The
    Quest Journal tab is unchanged.
  - **Dungeon Journal tab:**
    - **Dungeon list:** every dungeon and wing in level order, from the
      client's own tables. Grey dungeons and ones whose quests are too
      high are hidden until "Show all". Dungeons you hold quests for show
      a count.
    - **Quests:** this dungeon's quests, inside and out, each with its
      next step: pick up, the earlier quest of its chain to do or turn in,
      pick up inside, level N, in your log, turn in, or done. Click a
      quest to route the arrow to its giver; hover it to see the chain.
    - **Bosses and rares:** portraits, loot (click a boss to open it;
      Shift-click an item to link it), and a mark on bosses a quest
      needs.
    - **Trash drops, and your runs:** each run's time, XP, gold, deaths
      and drops; Shift-right-click deletes one.
    - **Buttons:** "Track on tracker", and a Ready check (done gathering).
  - **Tracker Dungeon mode:** the skull in its title bar, or
    `/aatlas dungeon <name>`.
    - Only the focused dungeon's quests show on the tracker, the map pins,
      the quest areas, the item buttons and the arrow.
    - While gathering: the quests to pick up, nearest first, with the
      arrow taking you to them. Once nothing is left to gather it turns
      Ready by itself (chat line and sound), and then only the dungeon's
      own quests show, plus the way in. Quests that need a higher level
      never hold Ready back.
    - Quests mode is exactly as before.
  - **Inside:** entering a dungeon switches the tracker to Dungeon mode for
    it, and leaving puts it back (option).
    - **Run recorder:** starts with the first kill.
      - Records: boss kills (by encounter, GUID, the XP and death lines,
        corpses, a boss's own loot, and other Azeroth Atlas users in the
        group), XP, money looted, deaths and trash.
      - Drops are tied to their boss, with who won them, Need/Greed/
        Disenchant and the roll. Shift-hover shows everyone's rolls.
      - Re-entering within 90 minutes (20 once done) carries the same run
        on; a reset starts a new one. 100 runs are kept per character.
    - The tracker shows the run's time, XP, gold and bosses.
    - The dungeon map greys and ticks downed bosses. Hovering a boss pin
      shows its loot, or after the kill what dropped and who won it.
  - **Data:**
    - `Tools/gen_dungeon_list.py` writes Quest/Data/DungeonList.lua (37
      dungeons and wings, 295 encounters) from wago.tools' WoW Forever
      client tables.
    - `Tools/import_fdj_loot.py` writes Quest/Data/DungeonLootData.lua
      (38 dungeons, 326 bosses, 2907 loot rows) from Forever Dungeon
      Journal 2.1.7. Boss loot is public game data, free to ship.
    - `Tools/import_dgf_quests.py` writes Quest/Data/DungeonQuestsDGF.lua
      from Dungeon Questie: its reviewed quest list for each dungeon,
      prerequisites, pickup text and giver pins.
      - The journal gained 25 quests FDJ and our database missed, plus
        Dire Maul's and Stratholme's.
      - Chains fall back to its prerequisites.
      - The arrow uses its giver pin where we have no giver position.
    - QuestDBManual: The Glowing Shard, The Last Element and Krol'dok No
      More! added as rows. The Glowing Shard and The Darkreaver Menace
      come off the Questie blacklist (`BlacklistKeep`).
  - **One availability check:** pickup pins and the planner now share
    `Catalog:IsAvailableNow`.
  - **Settings, Quests tab:** a Dungeon Journal section (auto Dungeon
    mode, run panel, kill summary, sharing kills).
  - **First in-game fixes (2026-11-28):**
    - User: "tabs overlap". The journal's tabs are now our own fixed-width
      tabs.
    - User: "clicking the button opens and closes the dungeon selector".
      BigMap.lua closed every popup menu each frame while the map was
      small; now only the map bar's own menus close with it, and a menu
      closes when its button is hidden.
    - User: "default dungeon it shows me is sm lib but im lvl 50 its grey
      to me". A dungeon is grey once you're past its top level, as the
      dungeon finder shows it. Those are hidden and never the default;
      the default is the dungeon your level sits best in.
    - User: "it doesnt show the sm quest ive already done as completed".
      The Done section is open by default, with ticks. A quest counts as
      done when a later quest of its chain is done or in your log.
      Journal quest tooltips show the quest id.
    - Scarlet Monastery and Dire Maul now find their quest and entrance
      data (instance 189 → 435, 429 → 234). "Inside" and the way in work
      for them.
  - **Tests:** `Tools/tests/dungeon_journal.lua` (117), including the
    journal and tracker panel on mock frames.

- **2026-11-27: Alcaz Prison's quests on the dungeon map.** User: "quest
  are not showing properly in the dungeon map for alcaz prison". Our
  FDJ snapshot (2026-11-19) had no quest spots for the prison, and no
  quest row had an objective line. Only Ca'zass's head showed. Data:
  FDJ 2.1.7 (alcazquests2), DungeonGuideForever's objectives, and
  Warcraft Tavern and wowforever.gg for where things are (approximate).
  - **Bosses:** Blazeroar turns gold for Zarla's Journal, and The
    Questioner for the Ornate Shackle Key.
  - **Level 1 areas:** the Strashaz naga's corridor, south from the
    entrance to Ca'zass, and the Defias east wing round Wrex (Blood Red
    Bandanas). DungeonObjectiveAreas can now take an FDJ level
    (`floor`) instead of a game map. Objectives of one quest in the same
    area share one disc and ring (user: "2 next to each other doesnt
    really work"); it was one per objective.
  - **Maximum Security quest spots:**
    - Commander Folkar, behind Katerina: No Orc Left Behind, The Honor
      of the Kor'kron, Bad News for Folkar, Thrall Needs to Know.
    - Mason Connery, in a cell of Zarla's room: The Man in the Iron
      Chains, More Valuable Than Gold.
    - The Perfumed Note, past Blazeroar: The Honor of the Kor'kron,
      Bad News for Folkar, The Secret Prison, Somber News.
    - Quest spots can now be limited to one faction.
  - **World map:** the quests done inside now point to the prison's
    entrance, not back to their givers. Thrall Needs to Know and Somber
    News wait for the quest before them.
  - **2026-11-28, the entrance:** moved from Carbonite's 77.5, 17.2 to
    75.3, 14.1, in the cellar of the prison building (user: "the
    entrance icon for the dungeon on the map is off"; FDJ 2.1.7's portal,
    WoW Handbook the same). Changed in gen_quest_data.py's
    ENTRANCE_FIXES, QuestDBExtras' Instances and the map's entrance flag
    together, so the map icon and quest routing agree.

- **2026-11-27: Maraudon's outer caves.** User: "we kill elementals
  outside for shards, we fill the vial for vyletounge corrption and we
  kill the guy to get the necklace the nameless profit and we kill at
  least 2 kahns for gems" / "3 kahns outside for sure". All of these had
  pointed at the dungeon's entrance.
  - **Shadowshard Fragments (7068, 7070):** an area over the
    Shadowshard Smashers and Rumblers of the purple-side outer cave.
    Built from QuestieDB's 15 spawns and the user's 9 loot spots.
  - **Vyletongue Corruption (7029, 7041):** the vial is at the orange
    crystal pool, 32.75, 65.75, where the user's filled. No source has a
    position for it. The vines (inside, Foulspore Cavern) wait for it.
  - **The Pariah's Instructions (7067):** a dotted-line step quest
    driven by the bags:
    - 1a: the Nameless Prophet, for the Amulet of Spirits.
    - 1b, 1c, 1d: the Spirits of Kolk, Gelk and Magra, in FDJ's order.
    - Then inside the dungeon for Maraudos and Veng.
    - Each step drops off the map once its item is in the bags. Every
      dropper's tooltip names its item.
  - The Spirit of Veng is in The Noxious Hollow (user: "the kahn veng is
    in the naxious hollow inside the dungeon"). That room is shaded on
    the dungeon map while the Amulet of Spirits is in the bags and his
    gem isn't. New: `withItem` / `withoutItem` on DungeonObjectiveRooms
    entries (`Catalog:ItemConditionMet`). Tests: dungeon_pins.lua +3.
  - Khans 3 and 4 (user: "still cant find kahsn 3 and 4"):
    - Magra is "a crystal-filled alcove in the northeastern Foulspore
      Pools" (warcraft.wiki.gg, 75.6, 26 on the outer caves' orange map),
      so 35.6, 60.3 on Desolace.
    - Maraudos is "roaming the Wicked Grotto", and that room is now
      shaded on the dungeon map like Veng's.
    - Forever names the spirits plain "Kolk", "Gelk", "Magra" (the user's
      recordings), so the labels say so.
    - The quest tip now says to use the Amulet of Spirits by each Khan to
      make him show.
  - **Tracker notes follow labelled steps:** `ObjectiveNote` returns the
    step the objective is on ("Gem of the Third Kahn - Magra, crystal
    alcove NE of the orange-side outer cave"), keeping the quest's tip
    for the hover. Khan Hratha gets the same.
  - Tests: quests.lua +6, dungeon_pins.lua +2.
  - Labelled steps are now clustered apart (`objectiveShapes`), so Khans
    a few yards apart stay separate areas. Their dotted line runs in
    step order (`AddSteps`).
  - Mob drop tooltips stop once their objective is done
    (`Catalog:ManualDrops`).
  - Tools/import_collected.py: no longer crashes on a gap in a quest's
    objective list (Arathi Basin's objective 1).
  - Collected data re-imported (57 quests).
  - Tests: quests.lua +18 (518).

- **2026-11-25: Khan Hratha (96222), and objectives that wait on the
  bags.** User: "we do not have the mouthpiece as a item we need to
  collect at all on the map or in the tracker or jrounal".
  - The game's log lists only the Maraudine Key Fragment. The War Horn
    Mouthpiece (6074) is a required item, not an objective (Wowhead).
    The quest text says to take it from the Maraudine centaurs and use it
    "atop the highest peak" to challenge Khan Hratha, who drops the key.
  - New `withoutItem` / `withItem` on `ManualObjectivesByText` entries:
    an entry counts only while that item is out of, or in, the bags.
    `Catalog:CheckItemConditions` (called from QuestItems' BAG_UPDATE
    refresh) fires QUEST_STATE_CHANGED when such an item comes or goes,
    so the map and routing move on.
  - Khan Hratha: until the mouthpiece is in the bags, the key fragment
    points at the Maraudine centaurs of the Valley of Spears (61 QuestieDB
    spawns of the 9 droppers); then at the Khan's peak, 29.55, 52.0. The
    objective's note says "War Horn Mouthpiece first, then call out the
    Khan". The mouthpiece gets a tracker item button.
  - Then a dotted-line step quest (user: "make the over lay show you are
    looking for the mouth piece the key fragment should only be the
    single point where you blow the horn" / "this is a great time to
    used the dotted line"):
    - The map shows "1a", the mouthpiece area (kept clear of the peak),
      dotted to "1b", the peak, from the start. Once the mouthpiece is in
      the bags "1a" goes. Routing still takes them in order.
    - Each area's tooltip names its own step: "War Horn Mouthpiece -
      from the Maraudine centaurs" and "Maraudine Key Fragment - blow the
      horn here, kill Khan Hratha". New: a `label` on a
      ManualObjectivesByText entry, kept per place in the geo
      (`geo.labels`) and per area by QuestOverlay's `objectiveShapes`,
      which also puts step areas in step order.
    - `GetObjectiveGeo(..., ahead)` combines every step still to come for
      any StepQuests quest, in its own cache slot.
  - **Mob tooltips name quest drops** (user: "add tooltip info to
    centuars that drop the mouth piece"): a `drops = {name, item, npcs}`
    on an entry adds "Quest: Khan Hratha / drops War Horn Mouthpiece" to
    those NPCs' tooltips while that step is still to do
    (`Catalog:ManualDrops`, QuestTooltips). Khan Hratha himself says he
    drops the key fragment.
  - Tests: quests.lua +17.

- **2026-11-25: GatherMate2's new build.** User: "gather mate has swapped
  to one for forever and retail we had classic". The installed
  GatherMate2 is now Nevcairiel's 1.52.7, one build for retail and WoW
  Forever. It doesn't come with GatherMate2_Data, which is a separate
  download.
  - **New nodes:** WoW Forever's own Heavy Thorium Vein (4201), Demonsage
    (4401) and Marefoil (4402), with GatherMate2's icons bundled
    (`heartblossom.tga`, new `herbc.tga`). Their skill levels aren't known,
    so they show gold.
  - **Variant names:** a node gathered as "Wilted Peacebloom", "Stunted
    Silverleaf" or "Poor Copper Vein" is recorded as the base node, as
    GatherMate2 counts it (`variants` in GatherNodeInfo.lua).
  - **Import:** Settings > Map > "Import from GatherMate2" (was "...from
    GatherMate2_Data") takes GatherMate2_Data's nodes when it's installed,
    plus the nodes GatherMate2 has recorded itself (its own
    SavedVariables, which win on the same spot). It no longer fails when
    GatherMate2_Data is missing.
  - **Shipped node data updated** from the official GatherMate2_Data
    v42.0 ("Add support for Forever", herbs and mining only), by the new
    `Tools/merge_gathermate_data.py`. It's a merge, because v42.0 has
    fewer nodes than the old community pack the shipped tables came from
    (10858 herbs against 14605):
    - every shipped node is kept;
    - a node at a spot we have under another type (Gold / Mithril,
      Truesilver / Thorium, Peacebloom / Silverleaf) is added at the
      same spot, in the coordinate's spare last two digits;
    - a node within 0.5% of a known one of the same type is skipped, as
      the same node recorded a little apart.
    - Herbs 14605 -> 14874, mining 11011 -> 11300. New: Mount Hyjal
      (2482), Shen'dralas herbs 17 -> 35 and mining 12 -> 40, 11
      Demonsage, 54 Heavy Thorium Veins. Fishing and treasure unchanged.
  - **Imports now add to the shipped data** instead of replacing it
    (`CollectGatherZoneNodes`). Duplicates within 7 yards are still
    dropped. An import of only GatherMate2's own 50 recordings had been
    hiding every other node.
  - Tests: gather.lua (new, 27).

- **2026-11-25: Shen'dralas quest fixes, and fake writ givers.** User,
  questing in Shen'dralas.
  - **Spectral Iron Ore (93546):** no source places the Spectral Iron
    Deposits, so only the game's marker showed. Now a ring round the
    valley's edge, at the foot of the mountains (the user's guess, and
    where their first 3 deposits were), built from every QuestieDB spawn
    in the zone. The objective also has a note and doesn't route back to
    Vindael. Narrowed after the user finished the quest: all 10 recorded
    deposits were within 2% of the valley's edge, all on the west side
    (x 28-34, y 48-86).
  - **Going Home (93125):** locked to Friendly with the Gelkis
    (`ManualRules`). QuestieDB has no lock, so the map offered it to a
    Magram player Hated by the Gelkis.
  - **Fake quest givers:** Carbonite's rows for 10 Craftsman's Writs put
    the writ's item id in the giver slot, so whichever NPC shares that id
    showed a "!". The writ 264149 put one on an Unstable Mana Rift.
    `gen_quest_data.py` now drops such a Start when QuestieDB says the
    quest starts from that item and has an NPC by that id under another
    name. 10 quests (94272-94349).
  - **Mana Mania (99258):** the objective is now shaded over the Unstable
    Mana Rifts, since the Depleted Crystal Heart is thrown into one. It
    was shaded at the Nascent Pylon Protectors' spawns by the western
    pylon. The heart gets a tracker item button and a note.
  - **Tempered Expectations (96060):** "execute 8 wildlife" had no
    objective area, so only the game's marker showed. Now shaded over the
    three creatures Wowhead Forever lists for it: Blind Screecher, Prowler
    and Bear (1046 QuestieDB spawns, middle and south of the valley). The
    objective also gets a note naming them.
  - **Import:** the user's export from the refined collector (new store
    `src-d8d79f9b6b071e4f`, 4 Shen'dralas quests) is archived and merged.
    It backs up the areas above: Tempered Expectations' 8 kills were
    Blind Screechers and Bears, all inside the new area. Mana Mania's
    Nascent Pylon Protector died at 45.5, 38.5, on a rift cell. Report:
    every recorded spot falls in an area the data has.
  - Tests pass (457). Not yet checked in game.

- **2026-11-25: dungeon data, and a standalone collector.** User: "both
  improvements ... then can you copy the data collection parts only into
  a separate addon. my brother cant run the full addon".
  - **Boss links:** the recordings named the boss behind all 6 ZF and
    Maraudon boss-drop items. All 6 were already linked, 5 by
    `DungeonObjectiveHints` and Zum'rah by the journal's text, so no data
    changed.
    - New: a boss that recordings say an item came from at least half the
      time lights up gold on the dungeon map (`DungeonPins.lua`,
      `QuestCollector:SourceNpcs`).
    - Matching is by npc id, because the game hides mob names inside
      dungeons. The map's boss lists get their ids from the journal or
      the Leatrix rows.
  - **Dungeon rooms:** inside a dungeon the game gives addons no position,
    so the collector records the room name (the subzone text) as
    `rooms["instanceID|room"]`.
    - Recorded rooms are shaded on the dungeon map. They are added as
      `DungeonObjectiveRooms` entries, at most 3 rooms per objective.
    - A hand-made room, hint or area entry for the objective wins.
  - **Report:** a new section lists, for each dungeon objective, the mobs
    and objects it came from, which boss that is, whether it's linked,
    and the rooms recorded.
  - **Standalone collector:** `Companion/AzerothAtlas_Collector`, slash
    command `/aacollect`, SavedVariable `AzerothAtlasCollectorDB`. It is
    the recording code only, kept in step with `QuestCollector.lua`.
    - It turns itself off when Azeroth Atlas is loaded.
    - Its store marks raw instance ids (`instRaw`); the import tool turns
      them into the addon's keys (`instance_key_mapper`) and reads its
      file.
    - Packaged on its own, see release.md.
  - Tests in collector.lua, dungeon_pins.lua and standalone.lua (new).

- **2026-11-25: first collected-data import.** User: "i have dumped the
  file once can you go grab it and take a look use it to make
  improvements". One account's data (51 quests, 25 items) is now in
  `Quest/Data/QuestDBCollected.lua`, and `Docs/CollectedReport.md` is
  written.
  - **Data:** Phantasmal Problems (93450, Maraudon) and Zum'rah's Head
    (96775, Zul'Farrak) are added to `QuestDungeons`. No source said
    they were dungeon quests.
  - **Collector fixes** (`QuestCollector.lua`):
    - Objective counts use the highest count seen. Mountain of Bones had
      372 ticks recorded because the count dipped and came back, and each
      recovery was counted again.
    - Nothing is recorded on a continent map. One Maraudon tick had
      landed on Kalimdor.
    - Kill credit goes to the mob you were just fighting, and a mob named
      in the objective is preferred. Before this, no "slain" tick had a
      source.
    - When an item's 40-mob list is full, the least-looted mob that never
      dropped the item is dropped to make room. Zul'Farrak trolls had
      filled Maraudon items' lists.
    - Objectives hand-placed in `ManualObjectivesByText` get nothing added
      by index. Those quests' objective order differs from the log's, and
      the recorded sieve spot had landed on a pylon.
    - Dungeons that `ObjectiveDungeons` already has are not added again.
  - **Import tool:**
    - The report compares positions in world space. Shen'dralas givers on
      the Desolace map had all shown as "moved".
    - It reads `ObjectiveDungeons`, `ManualObjectivesByText`,
      `ManualStartAlts` and `ManualStartOverride`.
    - It opens with an agreement summary.
    - Drop rates are compared from 8 corpses, the number the addon itself
      uses.
  - Tests in collector.lua.
  - **Second dump, same day:** this was the last data from the old
    collector. It added What They've Done to My Peonies' three kill
    objectives, one giver, one turn-in and one item; the data stays in
    `Tools/collected/src-a68dbc7c6b036b3d.json`. `Collector:Clear`
    (`/aatlas collect clear yes`, Settings > Debug) now also empties the
    export copies, so collection starts fresh with a new store id.

- **2026-11-25: lettered steps - Rot and Regret.** User: "this is the
  perfect example of a 'dotted line' quest a should be in maraudon and b
  should be marked on the tree by the quest giver, after doing both ?
  should come up on the quest giver".
  - **New option:** `StepQuests` (QuestDBManual.lua) takes `"letters"`,
    for a quest whose objectives are one job done in two places in turn.
    Its objectives are lettered a, b, ... in order and joined by the
    dotted line, all shown from the start.
  - **Dungeon steps:** a step done inside a dungeon is shaded at the
    dungeon's entrance.
  - **Routing:** the arrow, pins and quest list still take the steps in
    order. `GetObjectiveGeo` gained an `ahead` argument used only by the
    map.
  - **Rot and Regret:**
    - a = the Vial of Earth Song Water (Maraudon entrance).
    - b = the burning tree by Woodwyrd, 69.5, 71.7 (it was Woodwyrd
      himself).
    - The turn-in "?" is on Woodwyrd.
  - Tests in quests.lua.

- **2026-11-24: cave and mine maps (issue #3).** User: "run the full
  support for the cave and mine maps". Blizzard's own maps of 40
  open-world caves and mines now draw over the zone while you're inside
  one. They include Maraudon's outer caves, the entrances of the
  Deadmines, Wailing Caverns, Uldaman, Gnomeregan, Scarlet Monastery and
  Blackrock Mountain, Caverns of Time, and the starter-zone caves and
  mines.
  - **Where the data comes from:** the art ships with Forever. Forever's
    own map tables don't place it, so `Tools/gen_cave_maps.py` takes each
    map's world rectangle from MoP Classic's tables (wago.tools) and the
    instance portals from AzerothCore's exit points. It writes
    `Map/Data/CaveMaps.lua`.
  - **Portals:** each is marked with a portal icon and a tooltip.
    Maraudon's are tinted purple and orange. The Desolace entrance mark
    is unchanged.
  - **Choosing a cave map:** where cave maps overlap, the smallest one
    holding you is shown, and the level bar flips to the others.
    Maraudon's outer maps are named by the portal each holds, since
    Blizzard's floor names have them the other way round.
  - **When it shows:** while indoors, or while the game reports the
    continent. It is switched off with the dungeon map, and uses the
    dungeon map's brightness. `/aatlas where` prints a cave line.
  - MinimapEngine.lua, MinimapWindow.lua, Map.xml; tests in caves.lua.

- **2026-11-24: no blank map in caves with no map of their own.** User:
  in Maraudon's outer caves "our map goes blank". `/aatlas where` there:
  not an instance, best map 1414 (Kalimdor, the continent), position
  38.4, 58.0. The catalog has no continent entry, so nothing was drawn.
  When the game reports a continent outside an instance, the zone under
  the player (C_Map.GetMapInfoAtPosition) is shown instead - Desolace -
  and if that zone gives no position, the player is placed through the
  continent's (map -> world -> zone). `/aatlas where` prints a line for
  it. Forever's UiMapAssignment has no world placement for Maraudon's
  own maps (280/281), so the cave's art can't be laid over the open
  world from game data. MinimapEngine.lua; test in battlegrounds.lua.

- **2026-11-24: Maraudon audit.** User: "make sure the maraudon maps
  support all quest the 2 inside quest pick up and the new quest", and a
  screenshot: 5 Maraudon quests at the entrance (752 yd), 3 elsewhere.
  - Rot and Regret still went to Woodwyrd (2.2k): the log lists the vial
    first, and the row's objective 1 was Woodwyrd's point, which got
    merged into the vial. New `only = true` replaces such a line; the
    test now uses the game's order. Woodwyrd is placed by his own
    objective, with a "use the vial on the burning tree" note and a use
    button for the vial (FDJ).
  - Vyletongue Corruption (Horde, 2.0k) and The Scepter of Celebras had
    the instance's placeholder spots on Desolace's map - real points in
    its corners. Both now point into Maraudon.
  - An'she's Radiance (1.6k) wasn't linked to Maraudon at all.
  - Dungeon map: Celebras the Redeemed (turn in Legends of Maraudon, pick
    up The Scepter of Celebras) and Zaetar's Spirit (Seed of Life) are
    marked - FDJ has no quest pins for Maraudon, so DungeonPins.lua adds
    its own (EXTRA_QUEST_PINS). The vines' room (Foulspore Cavern) is
    shaded; An'she's Radiance is noted past Earth Song Falls.
  - Notes: Vyletongue's never showed (they matched "noxxious scion");
    now on the vial and the vines. New note for The Pariah's
    Instructions (Nameless Prophet, then the five Khans).
  - Powering the Pylons (FDJ): the sieve is on the temple's top floor;
    the Pile of Pylon Parts gets a use button (4 mana per pylon).
  - Web research: Wowhead's comments don't load for our tools (script,
    403 on direct fetch); ClassicDB, warcraft.wiki.gg and FDJ were used.

- **2026-11-24: Rot and Regret routes into Maraudon.** User: the quest
  "tells me to get the vial of earth song water at the quest giver you
  actually get it in mara". Its objectives are Woodwyrd (the giver: put
  out his flame) and the vial, and only Woodwyrd had a position, so
  routing went to him. The vial now points to Maraudon's entrance, and
  Woodwyrd stays off the map until the vial is in your bags (new
  `first = true` in ManualObjectivesByText). Inside, Earth Song Falls is
  shaded, and the tracker note and room text describe the spot (Wowhead,
  via the user's group): the round water geyser in the east of Rotgrip's
  pool, under the stone bridge, below Princess Theradras.

- **2026-11-24: tracker item buttons follow a resize.** User: a quest
  item button "got loose after a resize on the tracker window ... just
  floating attached to nothing", then "finally moved back". The buttons
  sit on UIParent (secure buttons can't be anchored to the tracker), and
  were only moved when the tracker's top-left corner moved; a resize
  re-wraps the rows and moves the right edge, so they waited for the next
  2-second redraw. Now a change in the right edge, width or height moves
  them straight away. In combat they still can't move until it ends.
  QuestItems.lua.

- **2026-11-24: Shen'dralas quest fixes.** User: Corrupting Tears' bark
  "is showing as a single location, its looted from trees all over the
  area", and Powering the Pylons needs "a mana sieve i dont have and …
  mana crystals i dont know where to get either". No source places
  either quest's objectives (QuestieDB has the objects but no spawns;
  Wowhead Forever has no coordinates). Powering the Pylons: the Mana
  Sieve is marked in the temple (47.5, 76.7), the two Shen'dralar
  Pylons (43.7, 34.4 and 73.3, 23.1) show only once the sieve is in your
  bags, the sieve gets a use button in the tracker, and the crystals get
  a note (use the sieve on the floating mana orbs). Corrupting Tears:
  Imbued Tears are marked at Warug in Magram Village (bought, needs
  Honored); the bark gets a note until the trees are recorded. New
  QuestDBManual table `ManualObjectivesByText` places an objective by
  its text in the quest log instead of its number, for quests whose
  objective order no source gives (Catalog:GetObjectiveGeo). Tests
  added to Tools/tests/quests.lua.
  Same day, from the user in game ("trees are around the plyon at 46 36";
  "i dont see floating mana orbs i see unstable mana rift"): the bark is
  shaded round 46, 36, and the crystals are shaded over the Unstable Mana
  Rifts' 242 spawns (shown once you have the sieve). Then ("trees spawn
  in a wider area than that ... 40 29 on one side 50 47 on the other 48
  25 the other way"): the bark area is now the triangle between those
  three points, plus a 1% margin. Then ("you click on the blue mana orbs
  floating around the unstable mana rifts and it loots to your bag"): the
  crystal note says to click the blue orbs round the rifts, and the
  Mana Sieve use button is gone - nothing is used on them.

- **2026-11-24: battleground maps.** User: "we currently have no maps in
  battlegrounds". Alterac Valley, Warsong Gulch and Arathi Basin had
  rows in the map catalog but no continent, and the instance fallback
  only took dungeons and raids, so the map stayed empty. Battlegrounds
  and arenas now go on the instance canvas as one-level maps: the
  client's own battleground map art, opened zoomed to fit, with the
  player and raid members placed from the battleground's map. If the
  client gives no art, the game's old world-map tiles
  (Interface\WorldMap\<Battleground>\…1-12) are drawn after ~3 seconds.
  A map named a moment before the game reports the instance now gets
  another try instead of staying blank. Not yet tested in game.
  MinimapEngine.lua; new Tools/tests/battlegrounds.lua.
  Same day, after the first test (`/aatlas where` in Arathi Basin: the
  game gives addons no position there; user: "the blizzard map shows
  player locations inside battle grounds"): you and your group are now
  drawn by the game itself through a UnitPositionFrame laid over the
  battleground on our map (ported from Carbonite's
  NXWorldMapUnitPositionFrame), clipped to the window. It's used only
  where our own position is unknown. `/aatlas where` now also reports
  whether the map window is updating and how far its last update got,
  to track down the blank window seen in Arathi Basin.
  Found with it ("map window: open … last update never"): the window
  built the minimap-button dock before hooking up its update, and the
  dock's frame sweep threw on a frame the game keeps forbidden to
  addons inside battlegrounds (MinimapDock.lua:392 "Attempt to access
  forbidden object") - so the window was left half-built and never
  drew. The sweeps now skip forbidden frames (MinimapDock.lua
  isButton), the update is hooked up first, and a dock error is logged
  instead of stopping the window (MinimapWindow.lua).
  Then (user: "map is showing i see players im in the right spot ...
  when i zoom in and out the icons get glitchy like a second layer
  strobes in and out"): the game's unit frame was resized on every map
  tick while zooming. It now keeps one size and zooms by scale, as the
  game's own world map does, with dot sizes divided by the scale so
  they stay the same on screen; it is only touched when something
  changed, and its dots are redrawn every frame (as Blizzard's map
  does) instead of 20 times a second.

- **2026-11-23: Riverglades mailboxes and Rog'mar's innkeeper on the
  map.** User: "in riverglades the mailboxes are not marked the rogmar
  innkeeper is not marked". The zone had one mailbox and two
  innkeepers, none at Rog'mar; the Farholde Keep ones are
  Alliance-only, so a Horde player saw no mailbox at all. Added from
  QuestieDB: mailboxes at Rog'mar (58.7, 45.5, Horde) and Powderfuse
  Port (78.6, 53.8, both factions), and Innkeeper Toka at Rog'mar
  (58.0, 45.1, Horde). GuideMailbox.lua, GuideInnkeeper.lua.

- **2026-11-23: our compass icon on party / raid quest messages.** User:
  "when questie reports to chat it puts its icon, can we put the icon we
  made in chat like questie does?". Done Questie's way: each line goes
  out as "{rt1} Azeroth Atlas: ..." (a star and the name for players
  without the addon), and a chat filter in Azeroth Atlas swaps that
  start for the compass. New Gfx/ChatIcon.tga, cut round from the logo
  by the new Tools/make_chat_icon.py. Quest/QuestNotify.lua.

- **2026-11-23: quest areas no longer darken where their patches
  overlap.** User, in A Boar's Delight's berry field (78.5, 36.9 -
  confirmed in game): "there seems to be a bunch of overlapping overlays
  on the map make it one area". Each spawn's patch was drawn
  see-through on its own, so where patches overlapped (the berry bushes
  are close together; recorded spots on top of the data's) the colour
  stacked into blotches. Quest/QuestOverlay.lua now joins an
  objective's patches into one even area before drawing (`unionRects`),
  on the map and minimap, for every quest and for item-drop areas. Two
  different quests' areas still overlap as before.

- **2026-11-23: A Boar's Delight (94734, Riverglades) shows where its
  items grow.** User: "marks a single pick up point for the items they
  are spread out". The quest had no objective spots, so only the game's
  one marker showed. Added from QuestieDB's spawns (ManualObjectives):
  Sweetberry at the 6 Freshly Picked Berries bushes round 79, 36, and
  Riverweed at the 60 plants along the river. The Sweetberry objective
  also has a note in the tracker naming the spot (user: "find and mark
  the berries"); the berries are the only source QuestieDB has.
  - Found while checking: 250 quests have the same gap (no objective
    spots in our data while QuestieDB has spawns for them), 86 of them
    in Naxxramas. The generator only takes objective spots from Carbonite.

- **2026-11-23: party / raid announcements split into three switches,
  plus a rule for big counts.** User: "turn on and off ... the completion
  of an objective and the completion of the entire quest. Separately ...
  progress announcement and set the threshold from 1-30", and Mountain
  of Bones (426 bones, 10+ a pickup) "will announce on a setting of 10
  every pick up very annoying". Settings > Quests > Quest progress now
  has:
  - "...when I finish an objective"
  - "...when a quest is ready to turn in"
  - "...my objective counts as they go up", every 1-30 (was 1-10)
  - "Objectives needing more than 30: only say when finished", on by
    default. Its finish is still said if the objective switch is on.

  All three start as the old single switch was (off unless you'd turned
  it on). Quest/QuestNotify.lua, Settings/SettingsWindow.lua.

- **2026-11-22: "Zul Farrak quest hover.gif"** in Screenshots: the nine
  shots in Screenshots/gif, 1.5 seconds each, lined up to a common crop
  so the frames don't jump, for the CurseForge page.

- **2026-11-22: resizing the Quest Tracker / Journal no longer jumps.**
  User: "sometimes when i grab on the size jumps and the window gets a
  little buggy after that other times the experience is smooth". The
  corner grip used the game's StartSizing, which snaps the window's
  corner to the cursor - grabbed anywhere but the grip's very corner,
  the window jumped up to 20 pixels and then trailed the cursor at that
  offset. UI/Mixins/Resizable.lua now sizes the window itself: the
  corner moves exactly as far as the cursor does, within the size
  limits and the screen edge (the window is kept on screen, so the game
  would shove it otherwise). The window's position is saved at the end
  of a resize too, so it reopens where it was left.

- **2026-11-22: "Map icon size" slider** on the map's right-click menu
  (and Settings > Map), 50-300%: dungeon entrances, mailboxes,
  innkeepers, flight masters, boats and the other map icons
  (`PoiIconScale`, beside the "Map icons" opacity slider).
- **2026-11-22: Zul'Farrak's entrance in Tanaris moved to the portal,
  38.7, 20.1** (user standing on it; Zones.lua had 39.2, 21.4). Map
  icon (GuideDungeonEntrance.lua), routing (QuestDBExtras.lua) and the
  generator's ENTRANCE_FIXES, so a re-run keeps it.

- **2026-11-22: hovering one objective in the Quest Journal lights up only
  its spot.** User, The Prophecy of Mosh'aru: the quest name should light
  both tablets at both bosses, one objective only its own boss / item.
  Journal objective rows pass their index (`Pins:SetFocus(questID,
  objIndex)`, `Pins.FocusObjective` = "questID:index"); dungeon pins carry
  `objKeys` beside `questIDs` - bosses, loot spots (the objective naming
  the item), quest rooms and areas. A hover-only area (Troll Temper)
  shows for its own objective's row too. An objective with nothing on the
  level lights nothing up.

- **2026-11-22: no level selector in a one-level dungeon.** User: "if a
  dungeon only has 1 level / map hide the level selector". Replaces the
  2026-11-16 behaviour of showing it with both arrows greyed out.

- **2026-11-22: party members' progress in the quest tooltip.** User:
  "when we hover a quest it shows other party members on it, lets also
  show their progress there". Under "Also on this quest", each name now
  has their progress: "Ready to turn in", the count for a one-objective
  quest ("3/5"), or a line per objective. The game tells addons nobody
  else's counts, so Azeroth Atlas users share theirs over the group
  channel (new "P" message beside the "Q" quest list, sent a second
  after the log changes, only when it changed; older versions ignore
  it). A member without this version shows "progress unknown".

- **2026-11-22: no drop rate on sure drops.** User: "if the drop rate is
  100% like boss drop items and stuff and unique ones dont show the drop
  rate %". The Quest Tracker leaves the "(100%)" off (Tiara of the Deep,
  Divino-matic Rod, Gahz'rilla's Electrified Scale); rates below 100%
  still show. Applies to recorded rates too.

- **2026-11-22: hovering a quest in the Quest Journal lights it up on the
  dungeon map.** User: "hover a quest and highlight it on the map even if
  its on a boss icon". Its pins - bosses it needs, givers and turn-ins,
  loot spots, quest rooms - grow and pulse over a glow; everything else
  on the level fades back (you and your group stay). Only when the quest
  has something on the level you're looking at.
- **2026-11-22: Zul'Farrak's drop quests get areas.** User: "the troll
  tempers come from trolls everywhere ... flash an overlay that covers
  most of the dungeon", scarabs "should be just one room". New
  `QuestData.DungeonObjectiveAreas` (QuestDBManual.lua), for dungeons
  with no rooms in our data: an ellipse in the quest's colour. Troll
  Temper's covers most of ZF and shows only while the quest is hovered;
  Scarab Shells' sits on Theka the Martyr's room and always shows while
  unfinished, pulsing when hovered.
- **2026-11-22: Zul'Farrak's entrance pin moved to 56.5, 90.0** (user;
  Leatrix had it at 55.2, 88.0). `ENTRANCE_MOVED` in DungeonPins.lua.
  First try moved only Leatrix's pin, but ZF is drawn from Forever
  Dungeon Journal's own picture, so FDJ's entrance (same spot) is the one
  shown; `ENTRANCE_MOVED` now takes FDJ dungeon names too.

- **2026-11-22: dungeon map pins no longer stack; separate size sliders
  for bosses and other dungeon icons.** User, Zul'Farrak next to Leatrix
  Maps: "several things stack up", "allow for adjusting icon sizes on the
  right click menu for dungeons, boss size and other icons should be
  separate". Leatrix's pins put Ruuzlu on Chief Ukorz and Gahz'rilla on
  Hydromancer Velratha, so we drew one portrait where Leatrix shows two.
  Pins that overlap on screen are now spread side by side round their
  spot (rows of up to 4), measured in screen pixels so they rejoin their
  own spots as you zoom in; a boss's dragon and quest ring move with it.
  You and your group are never moved. New sliders on the map's
  right-click menu (and Settings > Map): "Dungeon boss size" (portrait,
  dragon, quest ring) and "Dungeon icon size" (entrance, level arrows,
  quest givers, objectives, you), 50-300%. Room shading keeps its size.

- **2026-11-22: a "Tracker" button on the Quest Journal.** User: "give the
  journal a button to open the tracker". In the journal's title bar beside
  the close button, matching the tracker's "Journal" button: opens the
  Quest Tracker (unrolling it if it was rolled up), or closes it if it's
  open. Gold while the tracker is up, grey when it isn't. Long journal
  titles now stop short of it.

- **2026-11-22: the quest list is now the Quest Journal; the tracker is the
  Quest Tracker.** User's naming from here on. Window titles ("Quest
  Journal", "Quest Journal - Party", "Quest Journal - Debug: zone", "Quest
  Tracker (N)"), the tracker's "Journal" button, Settings labels, the key
  binding, the map's Quests button tooltip, mouse actions and chat help.
  `/aatlas quest journal` added; `/aatlas quest list` still works. Files,
  frames and saved settings keep their old names, so window positions and
  options carry over. The tracker's title now stops short of its buttons
  when the tracker is narrow.
- **2026-11-22: dungeon quests are no longer flagged.** User: "no dont use
  this get rid of it, its also buggy and shows different for different
  quest on different loads". The key before the title and the orange
  `[Dungeon]` after it are gone from the Quest Journal, the Quest Tracker
  and the quest text panel. Dungeon quests already have their own section;
  the few done outside their dungeon will get notes (QuestDBManual's
  ObjectiveNotes). The dungeon icon plus chain icon after the title, for a
  chain that leads to a dungeon, stays. Setting renamed "Flag quest chains
  that lead to a dungeon".
  - **Why it varied between loads** (fixed for the chain flag, which uses
    the same check): `Catalog:GetQuestDungeon` / `GetChainDungeon` cached
    their answer from the first time a quest was drawn - often before the
    catalog had finished loading - for the whole session, and a quest with
    objectives in several dungeons took whichever `pairs()` met first. Now
    nothing is cached until the catalog is ready, the caches empty whenever
    it changes (QUEST_CATALOG_READY), and objectives go in index order.

- **2026-11-22: export the recorded quest data to a file.** User: a
  Settings button that exports it in a neat format for improving the
  addon, creates the file and says where it is. Settings > Debug,
  "Export recorded data to a file" (or `/aatlas export`). Addons can't
  write files - only their SavedVariables, which the game writes when the
  UI reloads or you log out - so the button prepares the export, offers to
  reload, and then says where the file is (in chat, and under the button):
  `World of Warcraft\_forever_\WTF\Account\<account>\SavedVariables\AzerothAtlas_Export.lua`.
  - **A file of its own**: new load-on-demand companion addon
    `AzerothAtlas_Export` (repo: `Companion/AzerothAtlas_Export/`, shipped
    as a second folder), whose only SavedVariable holds the export - none
    of your settings. Without it the export goes into `AzerothAtlas.lua`.
  - **Laid out to read** (`Quest/QuestExport.lua`): a summary, then every
    quest by id - name, whether the database has it, who gave and took it
    and where ("Deputy Willem (npc 823) - Elwynn Forest 48.2, 42.9 - seen
    2"), each objective's busiest spots by zone, what caused the ticks,
    dungeons - and every item's drop rate per mob. `raw` holds the exact
    data for `Tools/import_collected.py`, which now reads export files too.
  - Each player's recorded data now carries a random id, so importing
    their file again (live or export) replaces their data instead of
    counting it twice.
  - New files need a full game restart, and the companion folder installed
    next to `AzerothAtlas`.

- **2026-11-22: quest debug mode, and a Debug tab in Settings.** New file
  `Quest/QuestDebug.lua` needs a full game restart.
  - **Debug mode.** User: pick a zone or dungeon from a drop-down, see
    every quest there sorted by level and grouped by chain, and tick quests
    on to put the map and tracker in the state they'd be in if you had them
    - for quests you've done or never had. While it's on, the quest list
    browses the database instead of your log: a two-step region > zone
    menu, "My side / All sides", "Clear", "Exit", and the search box (or a
    quest ID) narrows it. Each ticked quest joins the live quest list as a
    simulated quest (`Debug:Inject`, from `State:Scan`), so the tracker,
    pins, shaded areas, dungeon pins and arrow all show it. Right-click:
    objectives done, to see the turn-in. Shift-click: route to it. Hovering
    shows what the data has for the quest: giver, turn-in, each objective's
    location count, and recorded data. The tracker marks them "(debug)".
    Kept out of party sharing, Blizzard's super-tracking, quest sounds and
    progress messages, quest data recording, and the menu's share /
    abandon (it offers "stop simulating" instead). `/aatlas quest debug`.
  - **Settings > Debug** (new tab): debug mode on / off, open the quest
    list, clear simulated quests; look up a quest by ID (or the routed
    one), with buttons for its recorded data (`/aatlas collect quest`), the
    database vs. live dump (`/aatlas quest dump`), simulate it, and route
    to it. The recorded quest data controls moved here from the Quests tab,
    with a "Show in chat" button (`/aatlas collect`).
  - Fixed: "Use what was recorded" didn't re-apply until a reload (the
    option-change handler read the event name as the option).
  - Offline tests: `Tools/tests/debug.lua`.

- **2026-11-22: quest data recorded as you play.** User: collect data on
  the quests a player is doing and use it to refine our own data: where
  items are collected, quest mobs, drop rates, quest givers. New files
  (`Quest/QuestCollector.lua`, `Quest/Data/QuestDBCollected.lua`) need a
  full game restart, not a `/reload`.
  - **What's recorded** (account-wide, `AzerothAtlasDB.global.QuestCollect`,
    no character names): every quest giver and turn-in you talk to, and
    where it stands; where each objective tick happens (3/10 -> 4/10), what
    caused it (the looted corpse or object, the mob you killed), and the
    dungeon, if you're in one; drop rates, from the corpses you loot while
    an item objective is unfinished; and the name and level of quests the
    database doesn't have.
  - **What it changes, right away**: missing givers and turn-ins get
    filled in; a giver seen well away from every known position becomes an
    extra pickup spot; objectives with no location get the spots recorded
    for them, and spots far from the data's become extra areas; dungeon
    objectives get their dungeon; the tracker's drop rate falls back to ours
    ("~25%") when Wowhead has none; quests no source has get a row.
  - **Folding it into the addon**: new `Tools/import_collected.py` merges
    any number of SavedVariables files (this PC's accounts, plus files
    testers send) into `Quest/Data/QuestDBCollected.lua`, which ships and
    is applied the same way, and writes `Docs/CollectedReport.md`, a review
    list of what the recordings say about the shipped data. It reads those
    files as data and never runs them.
  - **Controls**: Settings > Quests > "Quest data" (record on / off, use on
    the map on / off, counts, clear); `/aatlas collect` (status, `on`,
    `off`, `use`, `quest <id>`, `clear yes`); `/aatlas quest dump <id>` now
    lists what was recorded. Offline tests: `Tools/tests/collector.lua`.

- **2026-11-22: tracker drop rates; Riverglades, Hinterlands, Krol'dok,
  Uldaman and Badlands fixes.** New files (`Quest/Data/QuestDBDropRates.lua`,
  `Map/Data/BakedPortraits.lua`, the portrait TGAs) need a full game
  restart, not a `/reload`.
  - **Bring Me His Head / Death to the Executioner (Riverglades).** User:
    each target spawns at one spot and stays there. Kilgar is now one
    point at 26.0, 44.0 (both factions' Bring Me His Head, 94768 / 94890)
    and Executioner Mog at 29.9, 41.7 (Death to the Executioner, 95433),
    replacing areas spread over the whole ogre camp
    (`QuestDBManual.lua` `ManualObjectives`).
  - **Drop rates on the tracker.** User: show a quest item's drop rate
    after its name, in another colour. "Undamaged Venom Sac (10%): 3/10",
    the rate in orange, on unfinished objectives. Rates are Wowhead's,
    from QuestieDB's Forever drop tables, the median over the mobs that
    drop the item; 1,322 quests have one. New `Tools/gen_drop_rates.py`
    -> `Quest/Data/QuestDBDropRates.lua`, `Catalog:WithDropRate`.
    Forever's new quests (Riverglades, its dungeons) have no drop data
    anywhere, so they show none.
  - **Undamaged Venom Sac (2934, The Hinterlands).** User: a spot at
    24.8, 65.2 has no spiders. The data had one stray cell there, apart
    from the real area (28-35, 62-75); it's dropped (`ManualObjectives`).
  - **Boss portraits.** User: Zalfan Moonshadow showed a skull, and
    Nar'gurk's pin was "messed up". The pins added by hand had no
    portrait; Zalfan and Tunk now carry their display ids (FDJ 2.1.1).
    Nar'gurk's portrait was the game's live render, which garbled him
    (grey shapes, a black notch, a dark square round the pin - user
    screenshot). Pins now use Forever Dungeon Journal's pre-baked
    portraits where one exists: 284 of the 340 bosses we pin, 64 px
    TGAs in `Gfx/Dungeons/FDJ/Portraits/` (5.7 MB), listed in the
    generated `Map/Data/BakedPortraits.lua` (new
    `Tools/import_fdj_portraits.py`). The rest still use the live render.
  - **Nar'gurk moved** to FDJ 2.1.1's spot (0.381, 0.526); our snapshot
    had the old one.
  - **Where you are in Krol'dok.** User: the map never shows which room
    you're in. The game names no rooms there (every spot is "Krol'dok
    Stronghold") and gives no position, so there is nothing exact to
    show. New fallback for any dungeon level with no named room: the
    green "you" marker sits on the last boss or quest mob you saw (its
    nameplate, your target or mouseover, or its encounter starting),
    shaded round it, with how long ago. Forgotten after 15 minutes.
  - **Uldaman gem spots.** User: the Topaz and Ruby weren't marked. The
    data had them (Ruby: Shadowforge Cache; Topaz: Conspicuous Urn;
    Sapphire: Grimlok; Power Source: Archaedas - QuestieDB), but a loot
    spot was only a faint disc and a small ring next to the big gold
    boss pins. Loot spots now show the item's own icon at boss size,
    ringed in the quest's colour. Tested for both factions' quests
    (2201, 2339).
  - **Uldaman's back entrance** (Badlands 67.8, 44.2). New
    `QuestData.ExtraEntrances` and `Catalog:GetInstanceEntrances` /
    `GetNearestInstanceEntrance`. Routing heads for the nearer entrance,
    quest pins for objectives inside show at both, the ghost trail after
    a death leads to the nearer one, and the map's entrance icons
    include it.
  - **Badlands Reagent Run II (2203 / 2501) item button.** The tracker's
    button now follows your bags: the Thaumaturgy Vessel Lockbox
    ("Open it for 3 Empty Thaumaturgy Vessels") until it's opened, then
    the Empty Thaumaturgy Vessel ("Use it on a Scorched Guardian").
    New `QuestData.ManualQuestItems`: a quest's items in the order they
    are used, each with an optional tooltip line. Items that are opened
    rather than used (lockboxes) now count for any quest's button.
  - **Error log.** Two errors of ours from "secret" values in the saved
    log: learning an NPC's position from a secret GUID
    (`QuestCatalog.lua` `talkingTo`) and the gathering recorder comparing
    a secret target name (`GatherRecorder.lua`). Both now skip secret
    values.
  - **Tests:** 251 checks pass (`python Tools/tests/run.py`), 27 of them
    new: the Riverglades points, the Venom Sac cell gone, the drop rate
    after the item name (and no change without one), both Uldaman
    entrances and routing to the nearer, Horde gem spots and icons,
    portraits, Nar'gurk's spot, the "near" marker. `Tools/tests/run.py`
    loads the two new data files. Not yet checked in game.

- **2026-11-20: Tunk and Krol'dok Moulding (Krol'dok Stronghold).** User:
  Tunk drops Krol'dok Moulding, which starts a quest - flag him on the map
  and say so.
  - Tunk (NPC 259256) has a pin on the stronghold's map at his forge
    east of War Handler Ashka (Forever Dungeon Journal 2.1.1, 20 Nov,
    newer than our snapshot). His tooltip always says he drops the
    moulding, which starts a quest (then Key Ingredients), and that
    everyone in the group can loot it.
  - While your faction's Krol'dok Moulding (94973 Horde, 94980 Alliance)
    can still be taken, his pin turns gold and lists it
    (`Map/DungeonPins.lua` `startsFor`). Any extra pin can now name
    the quests its drop starts.
  - Neither quest had a pickup in any data, so the map never offered
    them. Their Start is now Tunk inside the stronghold
    (`QuestDBManual.lua` `ManualStart`). The Riverglades entrance pin
    lists your faction's one as "Picked up inside the dungeon", and the
    quest list flags it as a dungeon quest.
  - Zalfan Moonshadow (Vengeance of the Highborne), from the same
    Journal update, has a pin too: up the ramp toward Nar'gurk, where he
    paths. His quest's "not placed yet" note is replaced.
  - Not changed: that Journal update also moves Nar'gurk to (0.381,
    0.526). Our snapshot still has him at (0.411, 0.579); re-run
    `/aatlas fdjsnapshot` with the Journal installed to pick that up.
- **2026-11-20: saved error log.** User: "do you have any logging? Can you
  resolve any errors in logs that are outstanding?"
  - There was nothing to resolve. The Logger only wrote to chat, the game
    keeps no Lua error log (its `Logs` folder has none), and the saved
    variables held no errors. So errors seen in play were lost at the
    next reload.
  - New `Core/ErrorLog.lua` keeps them in `AzerothAtlasDB.global.ErrorLog`:
    - every Logger warning and error, whatever the chat level (all the
      pcall-guarded draw steps log there);
    - Lua errors raised in this addon's own files, through the game's
      error handler, which then passes them on unchanged to the handler
      that was there before (the default popup, or BugSack).
  - Repeats are counted with their first and last time and the version.
    The log holds 100 entries at most.
  - `/aatlas errors` lists the newest 20; `/aatlas errors clear` empties
    the log.
  - The three spots that printed errors straight to chat (map theme,
    dungeon map pins, dungeon pin art) now go through the Logger, so
    they are kept too.
- **Tests:** `Tools/tests/` gains `errorlog.lua` and checks for Tunk,
  Zalfan and the moulding pickup. 124 checks and 99 files pass (`python
  Tools/tests/run.py`). Not yet checked in game.

## 1.0.1 — 2026-11-20

Version 1.0.1: the `.toc`'s `## Version:` and the in-game version
string (`Core/Bootstrap.lua`, was still "0.1.0-dev").

### Quest map

- **Dotted lines only join steps.** A quest whose one objective is found
  in several places (mobs that spawn in a few spots, a drop found in
  several) no longer gets dotted lines or "1a / 1b" badges: it's one
  thing to do. The line now runs from one objective's area to the next
  objective's, where they lie apart: do something here, then go there
  and do something else. Areas that touch or overlap (two objectives in
  one camp) get no line. Objectives are still numbered "1", "2" when a
  quest has more than one. `QuestData.StepQuests` (QuestDBManual.lua)
  can still mark a quest whose one objective is two places in turn.
  (`QuestOverlay.lua` `AddSteps`.)
- **Escort path on hover.** Hovering an escort's line now opens with
  "Escort path: Jom-jom" (or "Patrol path", "Caravan route"), then the
  quest and how the escort walks. The line answers from 8px away (was
  6px), a little wider than its 6px glow. Checked in a test harness: a
  hit on the line, and nothing 60px away.

### Quests

- **Gahz'rilla (Wizzle Brassbolts, Shimmering Flats) and Tiara of the
  Deep (Tabetha, Dustwallow Marsh) now show.** Both were hidden until you
  had done their optional breadcrumbs (The Brassbolts Brothers,
  Tabetha's Task). The cause: for a quest with no pickup rule the map
  fell back to Carbonite's "previous quest" link, which names a
  breadcrumb as if it were required. QuestieDB lists every quest we
  have, and no rule there means no requirement, so that fallback is now
  only used for the 10 quests QuestieDB doesn't know. 47 quests were
  hidden this way (35 behind a breadcrumb), all checked against
  QuestieDB. Hardened Shells, Wizzle's other quest, is still hidden as
  low level unless "Show low-level quests" is on. (`QuestRules.lua`.)
- **The Monster Surfaces (Riverglades)** is now one spot, 74.6, 72.2, not
  the whole chain of murloc islands: use the Big Ball o' Bait on the
  fresh wreckage floating in the water there to call up the sea monster.
  The tracker says so too.
- **A Conqueror's Crown (Warug, Desolace):** the arrow sent you back to
  Desolace even in the Badlands, where the helm's marker shows on the
  map. Now:
  - the quest's marker on the map you're on comes before the game's
    cross-zone waypoint;
  - a quest held by a note is held even when its log lists no
    objectives;
  - a held quest takes the game's marker when it isn't on the giver or
    turn-in;
  - the note names the Badlands, so the arrow finds the crypt from
    anywhere in the Eastern Kingdoms.
  (`QuestRouting.lua`.)
- **WANTED: Andre Firebeard and WANTED: Caliph Scorpidsting** now show
  on Steamwheedle Port's Wanted Poster (66.8, 22.3), not just
  Gadgetzan's.
- **Khan Shaka (Warug):** the map offered it at Friendly with Gizmo for
  Warug done, but the game didn't. Wowhead Forever lists no prerequisite
  for it, and every quest Forever added after Warug's needs Honored, so
  it now needs **Honored** with the Magram (plus Gizmo for Warug, as
  before). This is inferred, not confirmed. If Warug still doesn't offer
  it at Honored, the lock is part of the chain instead.
- **Mountain of Bones (Gently Cursed Bones) and Outcast Necromancers
  (Orgrul, Desolace)** now shade the area they're done in, not a single
  point. The bones drop from the Undead Ravagers and the necromancers
  stand among them (QuestieDB spawns, 1% cells).
- **The Big Payback (Stranglethorn):** the Venture Co. Agent is only in
  the house at 42.4, 20.4. The quest now points there, not at the whole
  camp.
- **Venom Bottles (Hinterlands, Horde)** is picked up at the bottles on
  the table at 31, 57, not classic's 23.5, 58.8. Its chain is now flagged
  as leading to Zul'Farrak (The Spider God is read inside ZF). New
  `ManualStartOverride` table for pickups the data places wrongly.

### Dungeon maps

- **Switching level 2 back to level 1 showed nothing** (Maraudon,
  Uldaman, any multi-level dungeon you browse from outside). Going back
  to "your" level centred the view on your own position, somewhere else
  in the world. The view now fits the level unless you're really on it.
  (`MinimapEngine:SetViewFloor`.)
- **Zul'Farrak's map didn't draw** (its boss pins did). The game has no
  old map tiles for ZF, and the Journal's picture of it was never
  reached. Now a dungeon the Journal draws from its own pictures uses
  them. Five bosses the ZF quests need were missing from that map and
  are added: Theka the Martyr, Sergeant Bly, Hydromancer Velratha, Ruuzlu
  and Nekrum Gutchewer, at Leatrix's positions. ZF's three rares show
  silver.
- **"Uldaman" was listed twice; one was Blackrock Depths.** BRD's
  instance id (230) is also Uldaman's map id, which the dungeon lookup
  confused. That also made routing think you were in Uldaman while you
  were in BRD, and sent a BRD corpse run to Uldaman's entrance. Fixed in
  `Catalog:InstanceKey`.
- **Where each quest is done, for Uldaman, Zul'Farrak, Maraudon and
  Krol'dok Stronghold.** Boss quests use the gold ring on the boss pin,
  as before. Boss drops are from QuestieDB and other spots from the
  Journal's notes:
  - Uldaman: Grimlok (sapphire), Archaedas (power source), Ironaya (the
    Obsidian Sentinel past her).
  - Zul'Farrak: Velratha (Tiara, second tablet), Bly (Divino-matic Rod),
    Theka (first tablet, the Spider God's name), Nekrum (medallion),
    Zum'rah (Farraki Papyrus from his graveyard).
  - Maraudon: Noxxion (Celebrian Rod), Vyletongue (Celebrian Diamond),
    Celebras (the Scepter).
  - Krol'dok: Nar'gurk (both Tomes), Zarmok (Cultist Ears, Twilight
    Bangles).

  Pick-ups, loot and places to explore away from a boss now shade that
  spot in the quest's colour, with a ring that names the quest and the
  thing: Uldaman's Shadowforge Cache (ruby), Conspicuous Urn (topaz),
  Tablet of Will and the Hidden Chamber. This works in every dungeon
  the Journal has such spots for (BRD, Stratholme, Scarlet Monastery,
  Dire Maul and more). Each spot goes once its objective is done. In
  Maraudon, Earth Song Falls is shaded for Rot and Regret's Vial of
  Earth Song Water.

  Things found all over the dungeon, or outside the instance, get a note
  in the tracker and quest list instead:
  - Troll Temper, Scarab Shells (ZF);
  - Theradric Crystal Carvings, Shadowshard Fragments, Noxxious Scions
    (Maraudon);
  - Power Stones, the Shattered Necklace (Uldaman);
  - Cultist Ears, Twilight Bangles (Krol'dok);
  - Uldaman's urns, Magenta Caps, the Tablet of Ryun'eh and the two
    family chests, which are in the caves outside the portal.

  An'she's Radiance (Maraudon) and Zalfan Moonshadow (Krol'dok) are
  noted as not placed yet: no data has them.

### Tests

New offline harness, `Tools/tests/` (`pip install lupa`, then
`python Tools/tests/run.py`): the addon's real quest and map files loaded
into Lua 5.1 (WoW's version) on stubbed game APIs. 104 checks pass: 52
quest, 20 dungeon-map and 32 dungeon-pin. Against the 1.0.0 files the same
tests fail for each bug fixed here: breadcrumbs, the blank level 1, ZF's
missing art, and the two Uldamans. All 98 Lua files pass a Lua 5.1
syntax check. Not yet checked in game.

## 1.0.0 — 2026-11-20

First official release. Everything below shipped in it.

- **2026-11-19 / 2026-11-20: work that went into the release without its
  own entry.**
  - **Escort routes.** Escort quests draw the escort's way as a neon
    red-orange line while the quest is in the log:
    - from the classic server scripts' walks
      (`Tools/import_escort_paths.py`, `Tools/escort_paths.json`), else
      QuestieDB's event points, else a straight start-to-end line marked
      approximate (`Tools/gen_escort_routes.py` →
      `Quest/Data/QuestDBRoutes.lua`);
    - hand-traced ones in `QuestDBManual.lua` `ManualRoutes`, which win;
    - a patch where the escort ends, numbered ambush spots where mobs
      jump it, and a tooltip on the line.
    - Wandering targets (Komuk, Drop the Hammer) draw their walk in the
      patrols' cyan.
  - **Quest chains from QuestieDB's links** (`Tools/gen_quest_chains.py`
    → `QuestDBChains.lua`), per faction, for the tracker and list's
    "part 2/4".
  - **Dungeon flags in the quest list and tracker.** Dungeon quests get
    the dungeon key and name. Quests whose chain leads to a dungeon get
    the dungeon and chain icons (`Gfx/QuestChain.tga`). Settings >
    Quests can turn this off.
  - **Forever Dungeon Journal snapshot.** Its maps, pins and art are
    copied into the addon (`Map/Data/DungeonJournalData.lua`,
    `Gfx/Dungeons/`, `/aatlas fdjsnapshot`), so nothing depends on that
    addon.
  - **Riverglades:**
    - Jom-jom's Escape: the route, three ambushes, and no lock.
    - It Takes Guts: the mushrooms in Jom-jom's cave, and the entrails
      noted as from beasts all over.
    - Biting the Hand part 2 is an escort.
    - Step One: Rock: second giver and lock.
  - **Tracker:**
    - on the HIGH strata, over raid frames;
    - fills the height you set, the rest folding into "+N more";
    - item buttons go with it.
  - Logo (`Docs/Logo/`) and the CurseForge listing (`Docs/CurseForge.md`).

- **2026-11-19: renamed to Azeroth Atlas.** The release name. Formerly
  "Alchemy GPS"; every name in the addon moved with it:
  - Folder and `.toc`: `AzerothAtlas`. Global addon table, frame names,
    `Interface\AddOns\...` texture paths: `AzerothAtlas`.
  - Saved settings: `AzerothAtlasDB` (old `AlchemyGPSDB` file copied
    over by hand once, so nothing is lost).
  - Slash command: `/aatlas` (was `/gps`). Not `/atlas`, which the Atlas
    addon already owns.
  - Key binding header and names: `AZEROTHATLAS_*`.
  - Addon-message prefix: `AzerothAtlas1` (was `AlchemyGPS1`), so
    party quest sharing, dungeon rooms and player dots only talk to
    other copies of this version.
  - Earlier entries below were updated to the new names too. The GitHub
    repo was renamed `alchemy-gps` -> `azeroth-atlas` (old links
    redirect); issue links updated.

- **2026-11-19: dragons round boss pins; Drowned City rares.** User:
  gold dragon round bosses, silver round rares, and flag the Drowned
  City's three rares (Umbra, Gill, "Pyromancer" Braxton).
  - `DungeonPins.lua`: every boss pin gets the classic target frame's
    dragon (gold `UI-TargetingFrame-Elite`, silver `-Rare`), cut to the
    part round the portrait hole (centred at 182, 44 per DarkMode's own
    overlay placement) and drawn over the portrait, mouse passing
    through. Pins can now have their own width / height and a pixel
    offset (`w`, `h`, `ox`, `oy`, `levelUp`).
  - `DUNGEON_RARES`: rares by FDJ dungeon name; Gill added (FDJ's map
    lacks him) at an approximate spot by the user's description, with a
    tooltip saying so. Rares show "Rare" in the tooltip.
  - First try cut the dragon out of the classic frame art (x 150-256),
    which lost its head on the left (user screenshot). Now the modern
    dragon-only atlases (`UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold` /
    `-Rare-Silver`), placed as the target frame places them (atlas top
    right 50 right / 47 up of the portrait's centre, drawn as if the pin
    were 53 of its 58 units - tuned from two screenshots, after a
    screenshot showed the frame's own 63 / 41 off-centre), sized from
    `C_Texture.GetAtlasInfo`; no dragon if the client lacks the atlas.
  - The level picker sits at the end of the big map's button row
    (`MinimapWindow:UpdateLevelBar`); centred at the top otherwise.

- **2026-11-19: Drowned City level switches by room.** User: the map
  should switch to Atal'Byzal (Primeval Elemental's level) on entering it
  and back on leaving. `ResolveDungeonMap` already picked the level from
  the room the game names, but only when the game reported no map at
  all; a Forever dungeon drawn from FDJ's pictures can get a game map
  that matches none of its levels, which left the room check off and the
  map on level 1. New `MapFloorKnown`: the room decides whenever the
  game's map didn't match a level.
  - Leaving Atal'Byzal into the city's unnamed passages also switches
    back: `DungeonRooms.lua` `UNNAMED_LEVEL[2970] = 1` - no room name
    (empty, or just the dungeon's name) means level 1 there, since the
    lower level's only room is Atal'Byzal. A room name we don't know
    still leaves the level alone.

- **2026-11-19: Shady Saltseers (95789) on the Drowned City map.** User:
  the Voodoo-Infused Artifacts drop from the Saltseers in Captain
  Dreadrise's room, the Altar of the Serpent (north side); nothing showed.
  First tied to Captain Dreadrise's pin; then (user: the quest is
  separate from the boss, show the area like outside) moved to a new
  `QuestDBManual.lua` `DungeonObjectiveRooms` table: the room is shaded
  in the quest's colour while the objective is unfinished, with a ring
  at its centre for the tooltip (`DungeonRooms.lua`
  `GetQuestRoomPins`, drawn by `DungeonPins.lua`). Outside, routing
  already sent the quest to the dungeon's entrance (`QuestDungeons`).

- **2026-11-19: Smuggler's Paradise (95288) needs its lead-in.** User:
  the map offered it at Friz Frazzlespark but the game wouldn't. It
  follows The Goblin Trader (93976, Horde; after Borrowed Blades 93788,
  Kreza Darkthorn, Rog'mar) or A Few Furs for Friz (94928, Alliance) -
  both name it as their next quest, but QuestieDB gives it no
  prerequisite. New `QuestDBManual.lua` `ManualRules`, merged over the
  generated rules in `QuestRules.lua`. Only 12 quests have this shape
  (3 from Forever); the rest weren't changed without evidence.

- **2026-11-19: Not My Circus (95982, Riverglades) shown to Horde.**
  User (Horde, 41): Jasper Geartoggle offers it but the map had no pin.
  Carbonite's row marks it Alliance (side 1); QuestieDB has no race limit
  and the goblin giver is friendly to both. New `QuestDBManual.lua`
  `ManualSide` (applied in `Catalog:ApplyManual`) sets it to both.
  Checked the rest: 71 faction-locked rows that QuestieDB lists as open to
  both, but 70 are elsewhere - 54 on Zephras Isle, whose Valanaar chain
  QuestieDB itself marks Alliance - so no blanket rule; only this one.

- **2026-11-18: player-provided quest items (Magram / Gelkis, Desolace).**
  User: Gizmo for Warug, I Need a Tailor and others need items from the
  AH or a profession; with the rep objective already done, routing sent
  them straight back to the quest giver.
  - New generated block `QuestData.ProvidedItems` (`gen_quest_rules.py`
    `provided_items`): items a quest asks for that nothing drops, holds
    or rewards in QuestieDB (not quest items, not class 15, not level-1
    "other" consumables like Pamela's Doll or Craftsman's Writs). 419
    quests. Hand additions in `QuestDBManual.lua` `ManualProvidedItems`
    (I Need a Tailor: White Bandit Mask - QuestieDB has no objectives).
  - The clans' Forever profession quests have no objectives in QuestieDB;
    items from Wowhead Forever added to `ManualProvidedItems`: A New
    Need for Shadow Protection (92754, 3 Greater Shadow Protection
    Potions), Mysterious Mysticism (92755, 3 Greater Mystic Essences),
    Leather Technique (92817, Barbaric Harness), Big, No, MASSIVE Iron
    Axes (92818, 2 Massive Iron Axes). 92754 had no row at all (QuestieDB
    has no turn-in, so the import skipped it): new `ManualRows` table,
    added by `Catalog:ApplyManual` when a quest has no row.
  - `QuestDBManual.lua` `ObjectiveNotes`: A Conqueror's Crown (92743) -
    the Conqueror's Helm is looted from an object of the same name
    (580100) in a crypt in the Badlands. Wowhead Forever and QuestieDB
    have no position for it.
  - `Catalog:ObjectiveNote` / `ObjectiveTag`: tracker, list and quest
    text show "(craft or AH)", "(vendor)" or the note on the unfinished
    objective; the tooltips say more.
  - `QuestRouting.lua` `ResolveQuest`: an unfinished objective with
    `hold` gives the quest no destination instead of the giver.
  - Regenerating also refreshed `QuestDBExtras.lua` from the 11-16
    Carbonite.Quests update: +509 names, +172 class quests (sampled:
    all real class quests), nothing removed.
- **2026-11-18: quest list layout.** The +/- now sits right of the
  quest's tick box (as on zone rows); every row is inset 4px so the zone
  tick boxes clear the window border.

- **2026-11-18: quest list clicks, objective +/-, quest text panel.**
  - List clicks (`QuestList.lua` `List:QuestClick`): click opens the
    quest text, Shift-click routes, Ctrl-click tracks / untracks.
    Right-click menu and Shift-right-click link unchanged.
  - A +/- left of the tick box on quests with objectives folds them
    open (same state as the menu's "Show objectives"). Quest rows moved
    4px right to make room.
  - Rewards in the text panel weren't showing: this client's reward
    calls need the quest id and the quest's data loaded. `Api:GetRewards`
    now passes the id to every call, pcalls each one separately, and
    asks for the data (`C_QuestLog.RequestLoadQuestByID`, as
    ForeverDungeonJournal does); the panel redraws on
    `QUEST_DATA_LOAD_RESULT` / `GET_ITEM_INFO_RECEIVED`.
  - Dark mode for the text panel, on by default (`DetailsDark`): the
    parchment desaturated and tinted 0.36, the DarkMode addon's default
    "Dark" mode; white text. Settings > Quests checkbox to turn it off.
  - Button bar on the panel: Track, Route, Share, Abandon, Wowhead.

- **2026-11-18: Riverglades quest routing pass.** User: Riverglades
  quests picked up from NPCs around the world routed back to the giver
  instead of to the turn-in in the Riverglades.
  - **Root cause: stale deploy.** The live client's `Quest/Data/*.lua`
    predated the 2026-11-16 22:47 regeneration; in that older data the
    breadcrumbs (The Riverglades Report 95315, Report to Rog'mar 95141,
    Finding Tan'jani 95143, Overseas Delivery 95144, Twice Misplaced
    Trust 97332, the Lost Shipping Crates, ...) had a Start but no End,
    so routing fell to Blizzard's marker, which on this server sits on
    the giver. Current data has every one of the 24 breadcrumbs' turn-ins
    (audited against QuestieDB: 193 quests touch map 2548, none with a
    turn-in outside the zone that our rows disagree with). Redeployed.
  - **Guard** (`QuestRouting.lua` `PointsBackAtGiver`): Blizzard's live
    point is now skipped when it is within 30 yards of a pickup point
    and the database has a turn-in somewhere else - the turn-in wins.
  - **Krol'dok Stronghold** (instance 3039): its seven quests added to
    `QuestDBManual.lua`'s `QuestDungeons` (route to the entrance at
    37.5, 37.4), and Overlord Mugg / Nar'gurk to `DungeonQuestBosses`.
    List from ForeverDungeonJournal.
  - **Not fixable from data on hand:** about 15 gather objectives
    (Sweetberry, Riverweed, Feed Satchels, Saw Blades, Holy Candles,
    Wildflowers, Marsh Gas Vials, Eastsea Powder Kegs, Robbie's Hat, ...)
    have no position in QuestieDB, Carbonite or any installed addon, and
    Wowhead Forever's pages list the items with no sources or map data.
    These still fall back to Blizzard's marker, then the turn-in.

- **Build-order step 9e, 2026-11-10: gathering-node field (herb/mining/
  fish/treasure).** User's request: see gathering nodes on the tiled
  map, as far out as possible, accurate, AND able to tell a node that
  might actually be there right now from one that's just a known
  historical spot - explicitly not a plain GatherMate2-style static
  dot field.
  - **Data source found already on this server**: `GatherMate2` plus
    a Carbonite companion addon (`Carbonite.Gathermate2_Data`) ship a
    Wowhead-sourced static dump of every herb/ore/fish/treasure spawn
    for this exact "Camelot (Forever)" flavor. Confirmed its zone keys
    are this engine's own uiMapID (zone 1413 present = The Barrens,
    matching `NxMapData.lua` exactly) - no AreaID-style conversion
    problem like the quest-giver case (see `Docs/QuestieIntegration.md`).
    Since it's static data, not a live scan, it isn't bounded by the
    game engine's render distance at all - "as far out as possible" is
    just "the whole zone's static list," trivially satisfied.
  - Ported the four camelot data files (`HerbalismData.lua`,
    `MiningData.lua`, `FishData.lua`, `TreasureData.lua`) verbatim into
    this addon's own `Map/Data/` (`GatherHerb.lua`, `GatherMining.lua`,
    `GatherFish.lua`, `GatherTreasure.lua`), renaming their global
    table names (`AzerothAtlas*` instead of `GatherMateData2*`) so they
    can't collide with GatherMate2/Carbonite's own identically-shaped
    globals if those addons are also loaded. Coordinate decode is a
    direct port of GatherMate2's own `Collector.lua` `DecodeLoc` (a
    packed `x*1000000 + y*100` encoding, confirmed by reading its real
    source, not guessed).
  - **Profession gating** (user's call): herb nodes only show if the
    player knows Herbalism, mining only if Mining, fish only if the
    player has any Fishing skill. Treasure is unconditional - it's a
    plain world chest/loot spawn, not tied to any profession.
  - **"Active right now" investigated at length, not solved live**:
    checked Carbonite's own real node-map renderer
    (`Modules/Map/Pins/GatherPin.lua`) first - it only ever draws the
    static database, gated by zoom scale and gather-skill cap, no live
    presence check at all. Neither GatherMate2 nor Carbonite (both
    mature, long-iterated, purpose-built addons) do live detection -
    real evidence this isn't achievable the easy way. Live-tested two
    real candidate APIs with the user standing at an actual visible
    peacebloom node: `C_VignetteInfo.GetVignettes()` returned 0 (not
    how this server surfaces gathering nodes), and scanning
    `Minimap`'s own child region textures returned ~290 children, most
    clearly some other addon's minimap-skin decoration rather than
    blips - too noisy to isolate the real one without a much larger
    diff-based investigation (stand at a node / stand far from any
    node / diff the two child lists). Root cause isn't a missing
    technique so much as a hard constraint: a resource node is an
    ordinary game object, and the client only learns one exists once
    it's close enough to sync - there's no "list every active node in
    this zone" query for anyone, which is exactly why the native
    yellow blips only appear once you're near them either.
  - **Decision (user's own call after being told the above)**: ship a
    proximity APPROXIMATION instead of true live confirmation. A known
    point renders full-alpha/bright once the player is within
    `GATHER_NEARBY_RANGE` of it (a tuned-by-eye constant, not measured
    yards - needs live-test adjustment), dimmed otherwise. This is
    explicitly NOT a claim the node is actually there - it's "close
    enough that it's worth walking over and looking" - clearly
    different in kind from the quest/flight-master icons elsewhere in
    this file, which only ever show confirmed, API-backed state.
  - Icons use guaranteed-present Blizzard profession-spell textures
    (`Trade_Herbalism`/`Trade_Mining`/`Trade_Fishing`) plus a generic
    bag icon for treasure, rather than GatherMate2's own per-species
    `Artwork` files, so this doesn't carry a soft dependency on
    GatherMate2 staying installed for icons to render.
  - **Performance**: Barrens herb data alone is 857 entries; a player
    with multiple gather professions could have 1500+ points active
    in one zone. Reposition/clip pass (`UpdateGatherIcons`) runs on
    its own 0.1s throttle rather than every tick (unlike the player
    marker's 20Hz) - stationary points don't need that precision. Full
    rebuild (`RefreshGatherIcons`) only runs on zone change, same as
    the service-icon pattern, since none of this data changes
    mid-session (a newly learned profession picks up its node type on
    the next zone change or `/reload`, not instantly).
  - Completely untested in-game as of this writing - both the basic
    rendering and the `GATHER_NEARBY_RANGE` tuning need a live pass.
- **Step 9e REWRITTEN same day: direct GatherMate2 integration,
  dropped the self-ported data entirely.** First live test showed
  doubled-up markers at one node once the user copied their real
  GatherMate2 install + its own collected data into the dev tree - the
  real cause was two independent data sources (our ported Wowhead dump
  vs. their actual GatherMate2 database) disagreeing by a few feet on
  the same real node. User's explicit call: stop maintaining a local
  copy, integrate GatherMate2 directly, and use ITS real per-species
  icons ("so we see whats at the node") instead of one generic icon
  per category.
  - Deleted `Map/Data/GatherHerb.lua`, `GatherMining.lua`,
    `GatherFish.lua`, `GatherTreasure.lua` and their `Map.xml` entries
    entirely - no local gathering data lives in this addon anymore.
  - `RefreshGatherIcons` now reads GatherMate2's own public accessors
    directly (confirmed by reading its real source):
    `GatherMate:GetNodesForZone(zone, dbType)` (a stateless
    coord/nodeID iterator, zone = uiMapID per its HereBeDragons
    dependency), `GatherMate:DecodeLoc(coord)` (called directly, not
    reimplemented, so it can never drift from GatherMate2's own
    encoding), and `GatherMate.nodeTextures[fullDbName][nodeID]` (the
    real per-species icon path - confirmed public via
    `Constants.lua:1322`'s `GatherMate.nodeTextures = node_textures`).
  - `dbType` short keys ("Herb"/"Mine"/"Fish"/"Treasure") and
    `nodeTextures`' full-name keys ("Herb Gathering"/"Mining"/
    "Fishing"/"Treasure") are two different naming schemes GatherMate2
    itself never unifies - bridged with `GM_TYPE_TO_TEXKEY`. Kept a
    generic fallback icon (the same ones the first version used) for
    any nodeID missing from `nodeTextures`.
  - Added `## OptionalDeps: GatherMate2` to the `.toc` for load order.
    This is a real soft runtime dependency now - every call site
    guards with `if GatherMate then`, so no GatherMate2 installed/
    enabled just means no gathering icons, never an error.
  - Profession gating and the proximity-approximation "nearby"
    highlight (both from the first version) are unchanged -
    GatherMate2's own per-node filter is about toggled/deprecated node
    subtypes, not profession knowledge, so it doesn't replace either.
  - Still completely untested in-game as of this writing.
- **Fix, same day: no gathering icons appeared at all after the
  GatherMate2 rewrite above.** Root cause: `GatherMate2.lua:7` declares
  its addon object as `local GatherMate = LibStub("AceAddon-3.0"):
  NewAddon("GatherMate2", ...)` - a FILE-LOCAL variable. There is no
  bare `_G.GatherMate` global at all, despite GatherMate2's own code
  always referring to it that way internally - every `if GatherMate
  then` guard here was seeing a real `nil`, not a real absence of the
  addon. Fixed by resolving it the correct way instead of guessing a
  global name: `LibStub("AceAddon-3.0"):GetAddon("GatherMate2", true)`
  - AceAddon-3.0 keeps its own registry of every addon it creates
  regardless of how the creating file named its local, so this is the
  standard, intended way for one addon to reach another's AceAddon
  object. Resolved once and cached (`GetGatherMate()`).
- **Still no nodes after that fix - rewritten a third time, user's own
  call to "meet in the middle."** Root cause this time: the actual
  node data lives in `Carbonite.Gathermate2_Data`, which is `##
  LoadOnDemand: 1` in its own `.toc` - its raw tables simply don't
  exist in memory until something explicitly loads it. Carbonite's own
  `GatherStorage.lua` only does that when the user manually runs its
  GatherMate import UI action - nothing guarantees that's happened.
  Round 1 (the ported local copy) never hit this because it was our
  own file, always loaded with this addon regardless.
  - Fixed by force-loading the data pack ourselves
    (`EnsureGatherDataLoaded`, calling `C_AddOns.LoadAddOn(
    "Carbonite.Gathermate2_Data")` - the exact same technique
    Carbonite's own `GatherImportCarb` already uses) and reading its
    raw `GatherMateData2HerbDB`/`MineDB`/`FishDB`/`TreasureDB` tables
    LIVE as globals - no local copy of the data, same proven data path
    round 1 used, just pointed at the real installed addon instead of
    a ported duplicate.
  - GatherMate2 proper's live addon object (`GetGatherMate`, from the
    previous fix) is kept, but now strictly as an OPTIONAL upgrade:
    when that addon also happens to be enabled, its real per-species
    icons (`GatherMate.nodeTextures`) are used; otherwise the generic
    per-category fallback icon shows instead. Node POSITIONS no longer
    depend on GatherMate2 proper being enabled at all - only on the
    data pack, which this forces to load itself.
  - Still untested in-game as of this writing - this is the third
    attempt at this feature and needs a clean live pass before trusting
    it's actually fixed this time.
- **Fix, same day: the force-load above triggered a real Blizzard
  protection popup - "GatherMate2 has been blocked from an action only
  available to the Blizzard UI."** Root cause: `EnsureGatherDataLoaded`
  called `C_AddOns.LoadAddOn` every zone change from inside the
  `Update()` OnUpdate tick chain - not a direct hardware event - which
  tainted the execution context; when GatherMate2's own code ran next
  (reacting to `Carbonite.Gathermate2_Data`'s `ADDON_LOADED` firing) it
  inherited that taint and got blocked calling something Blizzard
  restricts to untainted/Blizzard-only code. Fixed two ways: (1) only
  ever attempt the load ONCE per session (`gatherDataLoadAttempted`
  guard), not every zone change; (2) defer the actual `LoadAddOn` call
  via `C_Timer.After(0, ...)`, which runs in a fresh, untainted
  execution context - the standard WoW addon-dev workaround for this
  exact class of taint-inheritance bug. Since the deferred load means
  data isn't ready yet for whichever `RefreshGatherIcons` call
  triggered it (always the first one each session), that same callback
  re-runs `self:RefreshGatherIcons()` once the load actually completes,
  so the player's starting zone doesn't need an extra real zone change
  to populate. Still untested in-game as of this writing.
- **Fix, same day: the taint-deferral fix above STILL tripped the same
  "GatherMate2 has been blocked" popup.** User confirmed via a clean
  isolating test - AzerothAtlas disabled entirely, GatherMate2 left
  enabled on its own: no error at all - that this addon's own code is
  the trigger, not a pre-existing GatherMate2-vs-server incompatibility.
  The only non-passive thing this addon did to GatherMate2 was the
  forced `LoadAddOn` call; since deferring it via `C_Timer.After`
  didn't help, the restriction apparently isn't a taint-inheritance
  issue at all - force-loading an on-demand addon programmatically
  seems to just be blocked outright on this server, regardless of
  calling context. **Dropped the LoadAddOn call entirely** - this addon
  never force-loads anything anymore. `CheckGatherDataPresent` just
  checks whether `Carbonite.Gathermate2_Data`'s raw globals already
  exist; if not, prints a one-time chat message telling the player to
  enable it themselves via the normal Blizzard AddOns list checkbox
  (a real "action available to the Blizzard UI" - exactly what the
  popup itself was steering toward) and `/reload`. Still untested
  in-game as of this writing - this is the fifth pass on this feature.
- **Still tainted even with LoadAddOn fully removed - and a scope
  correction, same day (round 3).** User re-tested: the same "blocked"
  popup still fired, and the "enable Carbonite.Gathermate2_Data"
  message printed too, prompting the user to point out their entire
  Carbonite suite is disabled - meaning `Carbonite.Gathermate2_Data`
  (which hard-requires `## Dependencies: Carbonite` in its own `.toc`)
  could never load for this setup regardless of any fix. More
  importantly, the user clarified the actual direction: **AzerothAtlas
  exists to phase Carbonite out** - depending on a Carbonite-only data
  bridge was backwards on principle, not just broken for this user.
  - Root cause of the taint, now actually understood instead of routed
    around: GatherMate2 ships its own first-party "Import
    GatherMate2Data" button (`/gathermate` -> Import tab ->
    GatherMate2Data section, `GatherMate2/Config.lua:1175-1199`) that
    calls `C_AddOns.LoadAddOn("GatherMate2_Data")` and
    `GatherMateData:PerformMerge(...)` from GatherMate2's own trusted
    code, fired by a direct hardware click - exactly why that's allowed
    and this addon's own programmatic `LoadAddOn` attempts (both
    versions) weren't.
  - **Rewritten back to GatherMate2's own live API as the sole data
    source** - `gm:GetNodesForZone(mapId, dbType)` /
    `gm:DecodeLoc(coord)` / `gm.nodeTextures`, via the already-correct
    `GetGatherMate()` resolution from the earlier AceAddon fix. This
    addon never calls `LoadAddOn` on anything, ever, now. No Carbonite
    dependency anywhere in the chain - `Carbonite.Gathermate2_Data` and
    its raw globals are gone from this code entirely.
  - Confirmed this needs no manual step at all per the user's explicit
    preference ("we dont want to have to do our own dataimport if we
    can just look at the gathermate data that is already there") -
    GatherMate2 records nodes automatically as the player gathers, with
    zero action required, and this addon just reads whatever's already
    in GatherMate2's live database. A one-time, clearly-optional chat
    tip (`ShowGatherImportTip`) mentions GatherMate2's own Import button
    only as a way to pre-seed an empty zone faster, not as a
    requirement.
  - Still untested in-game as of this writing - this is the sixth pass
    on this feature.
- **Still tainted, same day (round 7) - but with the decisive clue**:
  the round-6 rewrite was architecturally correct (no Carbonite, no
  LoadAddOn) but the SAME "GatherMate2 has been blocked" popup still
  fired. User reported the key new fact that finally pinned it down:
  the error ONLY ever appears at initial login/reload, never during
  normal play (walking, zoning, standing near nodes) - ruling out a
  theory floated this session that GatherMate2's own continuous pin-
  drawing was colliding with this addon's native-minimap-hide feature
  (that would show up during play, not specifically at load).
  - Real cause: this addon's very first `RefreshGatherIcons` call
    happens inside `TakeOwnership`'s initial `RefreshCurrentZone`,
    during addon load - before any hardware event (click/keypress) has
    happened yet this session. `GetGatherMate()` /
    `gm:GetNodesForZone()` / `gm:DecodeLoc()` were all being called
    eagerly, un-deferred, at exactly this moment through every round
    since round 3. Round 4's taint-deferral fix deferred a DIFFERENT
    call (`LoadAddOn`, since removed) and never touched this one - so
    it was never actually tested until now.
  - Fixed by deferring `RefreshGatherIcons`'s entire body one frame via
    `C_Timer.After(0, ...)` - the standard workaround for "called before
    any hardware event this session." A `MapId` re-check inside guards
    the rare case of zoning again before the deferred call fires.
  - Still untested in-game as of this writing - this is the seventh
    pass on this feature.
- **Round 7 confirmed NOT fixed - user re-tested, taint still fired.**
  User connected the dots himself: this addon has a "Mode: Live" vs
  "Mode: Tiles" toggle, and "mode live uses parts of the blizzard
  minimap so we cant even fully reassemble it" — directed removing
  "Mode: Live" entirely, returning all of it to Blizzard's own control,
  deleting the dead code, and fixing the "Hide Blizzard minimap"
  checkbox to remember its own state. Checkpoint commit `c8b8a84` made
  first per explicit request, before any of the work below.
  - **Root cause, finally pinned down**: `MinimapEngine.lua`'s
    `TakeOwnership` → `ApplyTakeOwnership` called `mm:SetParent(UIParent)`
    on the real global `Minimap` widget — reparenting it out of
    `MinimapCluster` into this addon's own window — automatically at
    login whenever the map window had been left open last session
    (`MinimapWindow.lua`'s `applyNativeHiddenOnceReady`), before any
    hardware event that session. That reparent call was already flagged
    in its own prior comment as "touches protected frame state." Every
    addon that parents pins/buttons directly to `Minimap` (GatherMate2's
    `Display.lua` confirmed to do exactly this) inherits taint from that
    reparent the next time it touches those pins — matching the user's
    own observation that the error only ever appeared at login/reload,
    never during play. Rounds 1-7 all chased the gathering-node call
    chain itself, which was never the actual cause.
  - **Removed entirely** (`MinimapEngine.lua`): `ApplyTakeOwnership`,
    `ReleaseOwnership`, `ClipMMW`, `PositionOwnedMinimap`,
    `MinimapSetScale`, `MinimapUpdateMask`,
    `MinimapShouldUseBlizzardPlayerArrow`, `MinimapSyncLayer`,
    `MinimapIsHostVisible`, `MinimapSyncVisibility`,
    `MinimapDetachFrms` — the whole live-widget-reparenting mechanism,
    ~500 lines. `TakeOwnership` trimmed to just its tile/marker/icon
    pool setup and mouse wheel/drag wiring; `Update()`'s live-widget
    blend tail and `MMOwn`/`MMApplyPending` guards removed;
    `UpdateDebugOverlay` simplified to drop the now-dead `MMFrm`
    diagnostics.
  - **Removed** (`MinimapWindow.lua`): `SetMode`/`self.Mode`/the
    "Mode: Live"/"Mode: Tiles" title-bar button; `ForceNativeHidden` and
    the `Open()`/close-handler dance that force-hid the native minimap
    while the window was open and restored `PrevNativeHidden` after —
    this was the actual cause of the "checkbox resets on reload"
    complaint, since it overrode the saved preference independently of
    the checkbox. Also removed the `/aatlas mapdebug` slash command (built
    entirely around the now-deleted `MMFrm`/`MMOwn` fields).
  - **Removed** (`ZoomController.lua`): the `MMFrm:SetZoom()` nudge in
    `ScrollSteps` that kept the real widget's zoom level in sync with
    the window's +/- buttons — nothing to sync now that the widget is
    never blended in.
  - **"Hide Blizzard minimap" now actually remembers its state**: with
    `Open()`/`Close()` no longer touching `NativeMinimapHidden`, the
    only writers left are the Settings checkbox and `/aatlas minimap
    hide|show`, both of which set the saved value directly — and the
    pre-existing login-time `applyNativeHiddenOnceReady` poll applies
    whatever was last saved, with nothing to override it anymore.
  - **MinimapDock.lua needed no functional changes** — confirmed its
    button-collection (`Scan()`) reads the global `_G["Minimap"]`
    directly rather than through `MinimapEngine`'s (now-removed)
    borrowed reference, so it keeps working unchanged. Its header
    comment was updated to explain why, and to note it's now the only
    way to reach those buttons at all while "Hide Blizzard minimap" is
    on.
  - Deployed and verified byte-identical against the live client path;
    not yet live-tested — pending the user's next `/reload`, both for
    whether this finally resolves the GatherMate2 taint popup and for a
    general regression check (zoom, pan, dock, icons) now that the live
    widget is out of the picture entirely.
- **"Mode: Live" removal confirmed NOT the fix either - user re-tested,
  popup still fires.** Both with the native minimap shown and hidden at
  reload (the "remember state" fix from the same round DID work
  correctly, confirmed separately).
- **Round 9 - systematic isolation, each test disproving the leading
  theory, culminating in dropping GatherMate2 entirely.**
  - `/console scriptErrors 1` and `/console taintLog 2`: neither
    surfaced a detailed stack trace or taint-propagation message on
    this server's client build - the generic one-line popup is all
    this client exposes, so no further diagnosis was possible that way.
  - User's own clean A/B test turned up a genuinely strange data point:
    enabling the (otherwise-unused) Carbonite suite alongside
    AzerothAtlas **suppressed** the popup, while AzerothAtlas alone (no
    Carbonite) still triggered it. More addons running reducing an
    error, rather than adding more addons increasing risk of one, broke
    every reparenting/taint theory tried so far.
  - Checked whether GatherMate2's LibDataBroker launcher object was
    being displayed as a minimap icon by Titan Panel (also installed)
    and swept up by `MinimapDock.lua`'s button-collector - ruled out by
    reading `Titan/TitanLDB.lua`: Titan's broker bridge parents its
    buttons to Titan's own bar, never to the real `Minimap`, so
    `MinimapDock` can't touch it either way.
  - **Decisive test**: temporarily stubbed `RefreshGatherIcons` to do
    nothing at all (zero calls into GatherMate2's code) - popup still
    fired. This conclusively exonerated the gathering-node feature's
    own code; all 8 prior rounds of fixes had been chasing the wrong
    subsystem the entire time.
  - **Second decisive test**: with the gathering code restored, instead
    temporarily stubbed out `NativeMinimapHide`'s login-time call AND
    `MinimapDock:Create()` together (the only two other places this
    addon touches the real `Minimap`/`MinimapCluster` at login) - popup
    still fired. This means literally every mechanism in this addon
    that touches the real minimap, the gathering-node feature, and the
    live-widget-reparenting mechanism (removed earlier this same day)
    had now each been individually ruled out, while disabling
    AzerothAtlas entirely still reliably fixed it - a real paradox that
    pointed at something structural (load order, addon count/timing)
    rather than any one line of this addon's own runtime code.
  - **User's call, given the above**: stop chasing an unreproducible-
    by-isolation bug and drop the GatherMate2 integration entirely,
    going back to this feature's own original static-Wowhead-data
    design (what build-order step 9e shipped with before the very
    first GatherMate2-related rewrite) - "before trying to copy
    carbonites gathermate 2 node system we had nodes showing on our own
    using our wow head data just get us back to that state." User is
    disabling GatherMate2 on their end as well.
  - **Reverted to static data, cleanly, not just restoring old files**:
    ported `GatherMate2_Data`'s own "Forever"-flavor pack (the
    standalone, non-Carbonite data addon already on this server,
    tailored specifically to this one server build) for herb/mining/
    treasure into `Map/Data/Gather{Herb,Mining,Treasure}.lua`, with the
    global table renamed (`AzerothAtlas*` instead of `GatherMateData2*`)
    so it can never collide with GatherMate2's own identically-shaped
    globals if that addon happens to be loaded anyway. The Forever
    pack's own `FishData.lua` is empty, so `Map/Data/GatherFish.lua`
    instead ports `Carbonite.Gathermate2_Data`'s broader "camelot" pack
    for fish only - same uiMapID zone-key convention, just not curated
    specifically for this one server. Coordinate decode is inlined from
    GatherMate2's own real `DecodeLoc` formula (confirmed via source
    read, not guessed) rather than reimplemented from scratch, since
    the data was generated in exactly that packed encoding. Icons are
    back to one guaranteed-present Blizzard profession-spell texture
    per category (`Trade_Herbalism`/`Trade_Mining`/`Trade_Fishing` +a
    generic bag icon for treasure), not per-species - this feature now
    carries zero runtime dependency on GatherMate2 or Carbonite at all.
  - Removed `## OptionalDeps: GatherMate2` from the `.toc` and all of
    `MinimapEngine.lua`'s now-dead GatherMate2-reading code
    (`GetGatherMate`/`ShowGatherImportTip`/the GatherMate2-calling
    version of `CollectGatherZoneNodes`/the `C_Timer.After` deferral in
    `RefreshGatherIcons`, which is no longer needed at all - reading
    this addon's own static Lua tables has no addon-interaction/taint
    concern to defer around).
  - Deployed and verified byte-identical. Not yet live-tested as of
    this writing.
  - **Open question, explicitly not resolved**: the actual root cause
    of the taint popup was never conclusively identified - every
    specific mechanism tested was ruled out, yet the popup was 100%
    reproducible whenever AzerothAtlas was enabled (with GatherMate2
    enabled) and 100% absent whenever AzerothAtlas was disabled. If this
    addon ever adds another GatherMate2 integration in the future,
    don't assume the cause is understood just because this round's
    specific theories were disproven - re-derive from scratch or re-
    read this entry's full isolation-test history first.
  - **New clue, live-tested after the revert above**: with GatherMate2
    disabled (per the user's own plan) and the gathering-node field
    fully reverted to static data with zero runtime calls into
    GatherMate2 at all, the SAME "has been blocked from an action only
    available to the Blizzard UI" popup now names **AzerothAtlas itself**
    instead of GatherMate2 - still fires, gathering nodes still render
    correctly despite it. This is a meaningful new data point for any
    future investigation: the popup was never really "about"
    GatherMate2 specifically - something in AzerothAtlas's own login-time
    code trips a Blizzard protected-action check regardless of which
    other addon happens to be next in the blamed chain when one is
    present. User's call was to accept this as a known cosmetic issue
    for now rather than open a round 10 investigation; worth revisiting
    if it starts causing real (not just cosmetic) problems.
- **Build-order step 9f, 2026-11-10: per-species gathering-node icons +
  hover tooltip.** Follow-up to step 9e's static-data revert, same day.
  User's request: real per-species icons (copper vein -> copper icon,
  silverleaf -> silverleaf icon, etc. - not the one generic icon per
  category step 9e shipped with), plus a hover tooltip showing the
  node's name and required skill level, colored relative to the
  player's own current profession skill (green/yellow/orange/red/gold).
  - **New file `Map/Data/GatherNodeInfo.lua`**: `[dbType][nodeID] = {
    name=, level=(Herb/Mine only), tex= }`, scoped to exactly the
    species IDs present in this server's own zone data (confirmed by
    grepping `Map/Data/Gather{Herb,Mining,Fish,Treasure}.lua` for their
    distinct node IDs - turned out to be vanilla-era content only, Herb
    401-431, Mine 201-219, which made hand-porting this tractable in
    one pass). Names/icon paths ported from GatherMate2's own
    `Constants.lua` (`node_textures` + `node_ids`, read as static
    reference data - zero runtime call into GatherMate2's code).
    Texture paths still point at GatherMate2's own `Artwork\*.tga`
    files on disk rather than copies bundled into this addon - WoW
    loads a texture by file path regardless of whether that addon's
    Lua is enabled, confirmed by checking the files are present at the
    deployed client path independent of GatherMate2's enabled state -
    this only degrades (falls back to the old generic per-category
    icon) if GatherMate2 is fully *uninstalled*, not just disabled.
  - **Skill-level data** (the `level` field) is NOT sourced from any
    addon - GatherMate2 doesn't track this at all (pure position
    tracker). Hand-entered from well-documented classic WoW Herbalism/
    Mining skill breakpoints. Three Mining entries with real quest/
    reputation gating on top of a skill floor (Dark Iron Deposit,
    Lesser Bloodstone Deposit, Incendicite Mineral Vein - Silithus war
    effort / Blackrock Depths questline resources) use a best-effort
    approximate floor, flagged in the data file's own comments, since
    this is a cosmetic tooltip, not a hard gameplay gate.
  - Fish/Treasure have no `level` field at all (classic fishing has no
    hard skill gate - Fishing skill affects catch chance/quality, not
    whether you can click the pool; Treasure is plain world loot, not
    tied to any profession) - the tooltip code treats a missing level
    as gold ("no level"), per explicit user direction, instead of
    WoW's usual gray for this case.
  - `MinimapEngine.lua`: `CollectGatherZoneNodes` now looks up each
    point's real icon by `nodeID` (falling back to the old generic
    per-category icon if a future/unrecognized ID has no entry) and
    carries `dbType`/`nodeID` on the point; `UpdateGatherIcons` wires
    `EnableMouse(true)` + `OnEnter`/`OnLeave` once per pooled frame
    (frames are reused across different species as zones change, so
    the per-frame `gatherDbType`/`gatherNodeID` fields are refreshed
    every reposition pass, not just at creation) and a new
    `GatherFrameOnEnter` builds the tooltip fresh on every hover
    (re-reads current Herbalism/Mining skill live via
    `GetProfessionInfo` rather than caching it from the last zone
    refresh, so a skill-up mid-session shows correctly without needing
    a `/reload`). New `GatherNodeColor` implements the standard WoW
    profession-difficulty color convention (orange = at/near the skill
    floor = best skill-up odds, climbing to yellow then green as
    current skill clears it by more; red + "(can't harvest)" appended
    to the level if current skill is below the floor).
  - Deployed and verified byte-identical. Not yet live-tested.
- **Build-order step 9g, 2026-11-10: gathering-icon opacity slider in
  the map's right-click menu.** Follow-up to step 9f, same day. User's
  request: a second slider in `MapContextMenu.lua` (alongside the
  existing tile-map-brightness one) that controls the gathering-node
  icons' overall opacity.
  - `MapContextMenu.lua`: added a second label+slider row ("Gathering
    Icon Opacity"), same `OptionsSliderTemplate`/0-100%/persisted
    pattern as row 1's brightness slider - persists to
    `AzerothAtlas.db.profile.GatherIconOpacity`, applied live to
    `MinimapEngine.GatherOpacity`. Menu frame resized taller (70px ->
    136px) to fit both rows.
  - `MinimapEngine.lua`: `TakeOwnership` seeds `self.GatherOpacity`
    from the saved profile value (mirrors the existing `BackgndAlpha`
    seeding right above it), so a chosen value survives `/reload`
    without needing the menu reopened first. `UpdateGatherIcons`
    multiplies it into the existing near/dimmed alpha calculation
    (`(near and 1 or GATHER_DIM_ALPHA) * (self.GatherOpacity or 1)`) -
    a plain 0-1 transparency multiplier on top of the existing
    proximity-based dim/bright logic, not a replacement for it.
  - Deployed and verified byte-identical. Not yet live-tested.
- **Build-order step 9h, 2026-11-10: gathering-icon visibility pass.**
  Same day, user-reported: "100 cannot be the best these get, can
  barely see them" after testing step 9g's opacity slider - plus a
  request for a size slider and "anything else you can think of to
  make these more visible."
  - **Root cause of the "100% still barely visible" report**:
    `GATHER_DIM_ALPHA` (the non-near/"dimmed" icon alpha) was 0.45,
    multiplied by the opacity slider - so even at the slider's max,
    any icon not within `GATHER_NEARBY_RANGE` (a small radius, so
    "dimmed" is the common case for anything visible at a normal zoom
    level, not the exception) topped out at 45% opacity. Raised to
    0.85 - now a subtle closer-is-brighter cue instead of the
    dominant factor in whether an icon is visible at all.
  - Bumped the base icon size 10 -> 12 (`GATHER_ICON_SIZE`,
    `MinimapEngine.lua`).
  - **New size slider** (row 3 in `MapContextMenu.lua`): 50%-300% of
    that base size, persisted as `AzerothAtlas.db.profile.
    GatherIconScale`, applied live to `MinimapEngine.GatherIconScale`
    and multiplied into the size passed to `ClipFrameW` in
    `UpdateGatherIcons`. Menu resized 136px -> 198px for the third row.
  - **New backdrop halo** (the "anything else" ask): each gather icon
    now has a plain dark square (`frm.backdrop`, a `BACKGROUND`-layer
    `SetColorTexture` - no new art asset needed) sized proportionally
    larger than the icon itself (`GATHER_BACKDROP_PAD_RATIO`, 20% per
    side, scales with the size slider rather than a fixed pixel
    border) for contrast against busy map art. Its alpha tracks the
    same near/dim/opacity calculation as the icon itself (at a reduced
    multiplier, `GATHER_BACKDROP_ALPHA_MULT` = 0.7) so it fades
    together with the icon rather than fighting the opacity slider.
  - Deployed and verified byte-identical. Not yet live-tested.
- **Build-order step 9i, 2026-11-10: backdrop halo refinement.**
  Same-day follow-up, user-reported after step 9h: the backdrop was "a
  little 2 big," wanted it to "hug tight with only a couple pixel
  padding," wanted the corners "a slight rounding," and wanted its
  opacity independently controllable (not fixed).
  - **Tight padding**: `GATHER_BACKDROP_PAD_RATIO` (20% of the icon's
    current size) replaced with a flat `GATHER_BACKDROP_PAD = 2`
    (pixels, every side) - no longer scales with the size slider.
  - **Rounded corners**: `frm.backdrop` is now a real `BackdropTemplate`
    frame (was a plain `SetColorTexture` square) using the exact same
    `UI-Tooltip-Background`/`UI-Tooltip-Border` combo
    `MapContextMenu.lua`'s own menu panel already uses, shrunk to icon
    scale (`edgeSize = 3`, 1px insets) - reuses an asset already in
    this addon rather than needing new art. Since BackdropTemplate
    frames don't layer the way `CreateMiniFrame`'s plain child textures
    do, it's a sibling frame (parented to `self.Frm`, not to the icon
    frame itself) kept behind it purely via frame level
    (`level - 1`, set every update pass).
  - **New backdrop-opacity slider** (row 4, `MapContextMenu.lua`): 0-
    100%, persisted as `AzerothAtlas.db.profile.GatherBackdropOpacity`,
    applied live to `MinimapEngine.GatherBackdropOpacity` - replaces
    the old fixed `GATHER_BACKDROP_ALPHA_MULT` (0.7) constant, which is
    now just that slider's default so today's look doesn't change
    until the user actually touches it. Menu resized 198px -> 260px.
  - Becoming a sibling frame instead of a child texture meant hiding
    the icon frame no longer auto-hides the backdrop - fixed in both
    `HideGatherFrames` and the end-of-list hide loop in
    `UpdateGatherIcons`, and the off-screen (`ClipFrameW` returns
    false) branch now explicitly hides it too rather than leaving a
    stale backdrop floating with no icon on top of it.
  - Deployed and verified byte-identical. Not yet live-tested.
- **Build-order step 9j, 2026-11-10: backdrop corners matched to the
  real map window's own chrome.** Same-day follow-up to step 9i - user
  asked for the backdrop's corner rounding to match the map module's
  own window corners specifically, rather than the ad-hoc small
  `edgeSize` picked in step 9i. `frm.backdrop`'s `SetBackdrop` call now
  reads `AzerothAtlas.Skin:GetBackdrop()` directly (the exact same table
  `UI/Window.lua`'s `CreateBorders` applies to the real window frame,
  defined in `UI/Skin.lua`) instead of a separate hardcoded recipe -
  same asset, same `edgeSize`/`tileSize`/`insets`, so it keeps matching
  automatically if that skin table is ever changed later, rather than
  two copies that could drift apart. Fill/border color stay plain black
  (not the skin's own blue-gray tint) - this is still "the black box"
  from the backdrop-opacity slider, not a themed panel.
  - Deployed and verified byte-identical. Not yet live-tested.
- **2026-11-10: zoom buttons restyled to match AlchemyNavigation's.**
  User's request: "steal the style" from the sibling AlchemyNavigation
  project's own undocked-minimap zoom buttons. `MinimapWindow.lua`'s
  zoomIn/zoomOut (build-order step 5) were `UIPanelButtonTemplate`
  (Blizzard's gray beveled button look); replaced with a plain 16x16
  `Button` + a black 50%-alpha `SetColorTexture` background + a
  centered +/- `GameFontNormalSmall` label - copied as-is from
  AlchemyNavigation's `Modules/Map/Minimap.lua` `makeButton` (no hover/
  pressed textures there either, so none added here). Kept this
  window's own bottom-right anchor rather than copying
  AlchemyNavigation's bottom-left placement too - the ask was the
  visual style, not the layout.
  - Deployed and verified byte-identical. Not yet live-tested.
- **Build-order step 9k, 2026-11-10: map filter button + menu.** User's
  request: a "Filter" button on the map window, opening a dropdown-
  style checklist "like the normal Blizzard one does only this is just
  for us, no borrowing from the Blizzard one" - first five items:
  gathering nodes (the profession ones, combined), a separate option
  for treasure, then flight masters/innkeepers/mailboxes.
  - New `Map/FilterMenu.lua`: a small bordered popup (same plain-
    Blizzard-frame-primitives pattern `MapContextMenu.lua` already
    established - explicitly not Blizzard's own `UIDropDownMenu`
    system, per the user's own direction) with one checkbox row per
    filter, using the same stock `UI-CheckBox-*` textures
    `MinimapWindow.lua`'s AutoFollow checkbox already uses. Opens
    anchored below a new title-bar "Filter" button (styled like the
    zoom buttons - flat dark background + text label, no icon texture
    to risk guessing wrong) instead of at the cursor, since this is a
    toolbar dropdown, not a right-click menu.
  - Persisted as `AzerothAtlas.db.profile.MapFilters[key]` - missing key
    means "on," same convention `AutoFollow` already uses, so adding a
    new filter later never needs a migration to default existing
    profiles to visible.
  - `MinimapEngine.lua`: `RefreshGatherIcons` now gates its `dbTypes`
    list on two filter keys - "Gathering" covers Herb/Mine/Fish
    together (the profession-gated ones, combined per the user's own
    request), "Treasure" is separate (not profession-gated at all).
    `RefreshServiceIcons` gates the Mailbox/Innkeeper loop per-kind
    (those keys already match the filter keys exactly) and the
    flight-master `C_TaxiMap` branch on its own "FlightMaster" key.
    Toggling a row calls straight into the relevant Refresh*/Update*
    pair immediately rather than waiting for the next zone change or
    tick, so the checkbox has instant visual effect. Quest-giver icons
    are NOT in this filter list - not asked for, future scope.
  - **Also corrected, same pass**: this file's own header comment
    claimed the "Mode: Live" removal (above) "turned out to be the
    real root cause" of the taint popup - stale, written before round
    9's later live re-test disproved it (see that section's own entry
    above). Corrected to describe what was actually confirmed (fixed
    checkbox persistence) versus what never panned out (the taint
    popup itself, still unresolved, now blaming AzerothAtlas directly
    with GatherMate2 disabled).
  - Deployed and verified byte-identical. Not yet live-tested.

- **Build-order step 9l, 2026-11-10: bankers, dungeon/raid entrances,
  zone transitions, and guard-direction flags.** User's request,
  verbatim: "the flag to mark locations given by guards," "bank
  icons," "dungeon and raid entrances," "zone transitions or bridges
  or w/entrances" - all four to show on the map AND get their own
  `FilterMenu.lua` row. Investigated data sourcing for all four before
  writing any code (same discipline as step 9b's Mailbox/Innkeeper and
  9e's gathering data), via a research subagent reading Carbonite's own
  source tree:
  - **Bankers**: `Carbonite/Data/camelot/Guides/Banker.lua` exists,
    same exact `Nx.GuideData[L["Banker"]]` shape (packed `fac,x,y`
    strings keyed by zone mapID) as the already-ported Mailbox/
    Innkeeper files. Ported verbatim as `Map/Data/GuideBanker.lua`,
    keyed by the plain string `"Banker"` - zero new parsing code, it's
    just another `SERVICE_ICON_TEX` entry and `RefreshServiceIcons`
    loop iteration. Icon: `Interface\MINIMAP\TRACKING\Banker`, same
    confirmed-working `TRACKING` family as Innkeeper.
  - **Dungeon/Raid Entrances**: no dedicated Carbonite Guides file for
    this - the real data lives in `Carbonite/Data/camelot/Zones.lua`'s
    `Nx.Zones`, keyed by INSTANCE mapID (not owner zone), one row per
    zone/instance as `name|minLvl|maxLvl|faction|typ|entryId|ex|ey|
    numPlayers` - `entryId/ex/ey` (the owner zone's mapID and the
    entrance's position in it) only populated for the 34 real
    dungeon/raid rows; plain zone and battleground rows leave them
    blank. Ported the 34 real rows as a local table in the new
    `Map/Data/GuideDungeonEntrance.lua`, which re-buckets them by owner
    zone into the same shared `fac,x,y` string shape at load time (one
    small loop, not exposed as a new global) under the single combined
    key `"DungeonEntrance"` - user asked for dungeons and raids as ONE
    filter, not two. Icon: `Interface\Icons\INV_Misc_Key_03` (no
    matching `TRACKING` category exists for this - that filter list
    has never had a "dungeon" entry - so this uses a plain, vanilla-
    safe item icon instead, not yet live-confirmed).
  - **Zone Transitions**: `Carbonite/Data/camelot/ZoneConnections.lua`'s
    `Nx.ZoneConnections`, a flat array of 76 pipe-delimited strings
    (`flags|contType|name1|mapId1|x1|y1|name2|mapId2|x2|y2`, confirmed
    against that file's own `Nx.Map:ConnectionUnpack`) covering plain
    walk-through zone borders plus named boats/zeppelins/trams/portals.
    Copied verbatim (byte-for-byte on every numeric field, to rule out
    a transcription mistake silently shifting a coordinate) into the
    new `Map/Data/GuideZoneTransition.lua`, which parses each string
    and writes BOTH endpoints into the shared `fac,x,y` shape under one
    combined key `"ZoneTransition"` (also one filter, not per-type, to
    match the user's own single line-item phrasing). Names are kept in
    the raw copied strings for faithfulness but not used (no tooltip
    for this category). `C_Map.GetMapLinksForMap` (the live Blizzard
    equivalent) was searched for across every installed addon and
    found nowhere - no evidence it works on this server build, so the
    static data above was used instead of guessing at a live API with
    zero precedent here. Icon: `Interface\Icons\INV_Misc_Map_01`, also
    not yet live-confirmed.
  - **Guard-given direction flags**: a real Blizzard mechanic (ask a
    guard for directions, get a temporary flag pointing at a city
    service) published through `C_GossipInfo.GetPoiForUiMapID`/
    `GetPoiInfo` - found by reading Carbonite's own `MapEngine.lua`,
    which defensively checks for `GetPoiForUiMapID`'s existence before
    using it (unlike `C_GossipInfo` itself, used unconditionally
    elsewhere in Carbonite, confirming the base table exists) rather
    than assuming every client build has it. No static data source
    makes sense here - it's inherently a live, temporary, one-per-zone
    state, not a fixed location list. New `RefreshServiceIcons` branch
    (existence-checked, `pcall`-wrapped, same defensive shape as the
    `C_TaxiMap` flight-master branch) under filter key `"GuardFlag"`,
    plus a small dedicated frame registering
    `DYNAMIC_GOSSIP_POI_UPDATED` so the flag can appear/change without
    needing a zone change to pick it up (registering an event name a
    client build doesn't have is a harmless no-op, not an error).
    Icon: `Interface\Icons\INV_BannerPVP_01` as a generic flag
    placeholder - **explicitly NOT confirmed to work at all**, unlike
    every other branch in `RefreshServiceIcons`. Carbonite's own code
    doesn't assert this API fires real data on this server build
    either; needs an in-game "ask a guard for directions" test before
    treating it as done, the same way flight masters needed a live
    round of debugging after the first pass.
  - `FilterMenu.lua`: four new rows ("Bankers," "Dungeon/Raid
    Entrances," "Zone Transitions," "Guard Directions"), menu widened
    170→190px (the longest new label was getting clipped). All four
    dispatch through the existing non-gather branch of `SetFilterOn`
    (`RefreshServiceIcons`/`UpdateServiceIcons`) with zero new dispatch
    logic needed - every one of these four keys already matches a
    `SERVICE_ICON_TEX`/filter key used inside that function.
  - Deployed and verified byte-identical. Bankers are high-confidence
    (reuses a confirmed-working icon family and identical data shape);
    dungeon entrances and zone transitions are new data shapes, built
    carefully but not yet live-tested; the guard-flag feature
    specifically is the least certain of the four and may need a
    follow-up round once tested in-game.

- **Build-order step 9m, 2026-11-10: debug overlay cleanup.** User
  reported the on-map debug overlay (`MinimapEngine.lua`'s
  `UpdateDebugOverlay`, shown via `/aatlas debug` or the Settings
  checkbox) was "jumbled" and asked for it to show everything the four
  `Docs/Testing/Phase5-8*.md` checklists (just rewritten the same
  session - see that work above) actually watch for. Every field those
  docs reference was already present - this was purely a presentation
  problem, not missing data:
  - Regrouped the overlay's single flat `Key=Value` dump into three
    labeled sections matching the testing docs: "Pan / Zoom (Phase 5,
    6, 7)" (`Scale`/`ScaleDraw`/`StepTime`/`MapPosX`/`MapPosY`/
    `MapPosXDraw`/`MapPosYDraw`/`Scrolling`/`Ttl` - merged into one
    section rather than three, since all three phases' tests read this
    same underlying animation state), "Window Size (Phase 7)"
    (`MapW`/`MapH`), and "World / Position (Phase 8)" (`MapId`/`Cont`/
    `Zone`/`CurWorldUpdateMapId`/`CurWorldTileCount`/`PlyrX`/`PlyrY`/
    `PlyrDir`). Headers colored gold (`|cffffd100`) for visual
    separation from data rows.
  - Numeric fields now format through a new `fmtNum(v, fmt)` helper
    (`%.2f`/`%.1f`/`%.3f` depending on field, falling back to plain
    `tostring` for non-numbers) instead of raw `tostring()` - the raw
    version could print a float out to a dozen-plus decimal digits,
    which was a real contributor to the "jumbled" look. `Cont`/`Zone`
    stay as plain `tostring` (no rounding) since `nil` is a meaningful,
    by-design value for instances (Phase 8's own test doc) and must
    print as literal `nil`, not error through a `%.2f` format spec.
  - Added one new derived field, `Animating` (`true` when `ScaleDraw`/
    `MapPosXDraw`/`MapPosYDraw` haven't caught up to `Scale`/`MapPosX`/
    `MapPosY` yet) - Phase5 Test 3 and Phase6 Test 2 both come down to
    "is a zoom animation still in flight," which previously meant
    eyeballing two raw floats for a difference; this is the one piece
    of new instrumentation added, not just reformatting.
  - Widened/tallened the overlay frame (520x260 -> 460x320) to fit the
    headered layout without word-wrap collapsing it back into a
    jumble.
  - Deployed and verified byte-identical; not yet visually confirmed
    in-game.

- **Build-order step 9n, 2026-11-10: Phase 5-7 confirmed passing
  live.** User walked `Docs/Testing/Phase5-Zoom.md`, `Phase6-PanDrag.md`,
  and `Phase7-Resize.md` and reported "100% pass" on all of it - the
  first formal pass/fail record either doc has had since the tile-canvas
  rewrite (`ROADMAP.md`'s Step A). One clarification folded into Phase
  6's own doc rather than left as a bare observation: reopening the map
  mid-drag re-triggers the Auto-follow re-center animation - confirmed
  this is the intended Auto-follow behavior (default on), not the
  "stuck scroll state" bug that test was actually checking for, so it's
  recorded as a pass with a note, not a caveat. Updated `STATUS.md`'s
  build-order table (rows 5-7 now "Confirmed passing" instead of
  "pass/fail not yet formally confirmed") and `ROADMAP.md`'s Step A
  (now just "close out Phase 8," 5-7 already done). Phase 8
  (`Phase8-WorldArtCanvas.md`) remains the only unconfirmed phase.
  - **2026-11-11, follow-up**: user deleted all three checklist docs
    (`Phase5-Zoom.md`/`Phase6-PanDrag.md`/`Phase7-Resize.md`) now that
    they're confirmed passing - no longer needed as open checklists,
    this entry is the permanent record instead. Every other doc's
    pointers to those three files (`STATUS.md`, `ROADMAP.md`) were
    redirected here rather than left dangling.

- **Build-order step 9o, 2026-11-11: `Docs/STATUS.md` deleted
  outright.** User's call, confirmed explicitly when asked (deleting a
  central project doc warranted a check first, unlike the three
  disposable checklists above). Its role as a "living audit/snapshot"
  doc is now fully absorbed by this file's own dated entries plus the
  per-phase `Docs/Testing/Phase*.md` docs - there's no separate
  "current state" doc anymore, by design. Every reference to
  `STATUS.md` elsewhere in the repo was found (`grep -rln` across
  `*.md`/`*.lua`/`*.xml`/`*.toc`) and redirected to the specific
  `CHANGELOG.md` section that covers the same fact, rather than left
  pointing at a deleted file:
  - `Docs/ROADMAP.md`: the companion-doc intro, the Mode:Live
    amendment, Step A's two references (build-order table -> this
    file's own dated entries, since there's no table to update
    anymore), Step B's two references (`### Map window` section, for
    both the detail-tile anchor note and the indoor-freeze-gate fix),
    Step C (`### Right-click brightness menu` section), and Step F's
    two references (now `ROADMAP.md`/`CHANGELOG.md` instead of
    `STATUS.md`/`ROADMAP.md`).
  - `Docs/Testing/Phase9-IconsAndUI.md`: one present-tense claim
    ("a gap `STATUS.md` has flagged since") rewritten to not cite a
    file that can no longer "flag" anything.
  - This entry and the one above it (step 9n's own 2026-11-11
    follow-up) are themselves exempt - `CHANGELOG.md` is explicitly a
    dated history, so a past-tense "updated `STATUS.md`'s build-order
    table" is accurate history, not a dangling live pointer.

### Build-order work, 2026-11-10

#### Map window
- Removed a leftover solid dark placeholder texture on the window's
  content frame (`MinimapWindow.lua`). It was a stand-in for the real
  world-art canvas from before build-order step 8 landed, never
  removed once real tiles existed, and was painting over the tile art
  every tick regardless of brightness — the actual cause of "brightness
  slider does nothing, map stays black."
- Minimap mask switched from Blizzard's round mask to a square one
  (`MinimapEngine.lua`). The live-rendered accent patch was only
  filling the inscribed circle while the static world-art background
  already filled the whole square content area; the round mask was the
  only thing cropping the live patch down.
- Live widget sizing reworked from a 6-step fixed preset search (real
  Carbonite's `MMScales`) to directly solving for the one square size
  that fills the window's shorter side at the current scale. The
  preset search caused visible bounce when zoomed in (every preset
  failing at once) and stepped jumps when resizing the window; the new
  math grows smoothly in lockstep with the background tiles.
  - Added a 10% fit margin (`FIT_MARGIN`) after the live widget was
    found to disappear entirely inside Orgrimmar and reappear outside
    it — an exact-fill target has zero slack for the position drift
    city sub-zones apparently introduce, so a small margin keeps it
    fitting instead of failing outright.
- Minimap's own zoom level is now kept in sync with the window's +/-
  zoom buttons (`ZoomController.lua`). Previously only the background
  world-art reacted to zoom; Blizzard's own rendered terrain has a
  separate, discrete zoom level that was never being touched.
- Added an "Auto-follow player" checkbox to the map window's title bar,
  directly left of the Settings gear (`MinimapWindow.lua`, new saved
  flag `AutoFollow`, default on). Backs a continuous per-tick
  re-center-on-player call in `MinimapEngine.lua` that was previously
  always on — manually panning the view would get pulled back to
  center within about half a second of releasing the drag, with no way
  to turn it off. Unchecking the box now lets a manual pan stay put.
- Fixed the live-widget patch vanishing entirely when going indoors
  (`MinimapEngine.lua`). Root cause: `GetWorldZoneInfo` returns a
  fallback rectangle (`0,0,1002,668`, not `nil`) whenever the player's
  current map isn't in the static zone catalog — true for most building
  interiors, since Carbonite's real per-mapID catalog resolver
  (`NxMapData.lua`'s `GetZoneInfo`/`BuildMissingZoneInfo`) was
  deliberately left unported (needs Carbonite's full `Nx.Zones`
  database, confirmed this session to be a real hard dependency, not
  just an unverified assumption — out of scope for now). Because `0` is
  truthy in Lua, the per-tick update block ran anyway on that bogus
  fallback, computing a wildly-wrong player position and fighting the
  live widget's fit check until it failed outright. Now gated on
  `self.Cont` as well, so indoors the view simply freezes at the last
  good outdoor position instead of jumping to noise and disappearing.
  This is a mitigation, not true indoor tracking — real indoor
  movement still won't move the patch; that needs the full zone
  database port mentioned above.
- **Added the real-terrain "detail tile" layer** (new: `Map/Data/
  MinimapTiles.lua`, `MinimapBindings.lua`, `MinimapRuntime.lua`;
  `MinimapEngine.lua`'s new `UpdateMiniFrames`/`ClipFrameTL`/
  `CreateMiniFrame`/`HideMiniFrames`). Root cause of "the live view
  only fills a little box, not the whole window" (user screenshot
  comparison against real Carbonite, 2026-11-10): the live Blizzard
  widget is inherently square (one scalar drives both width and
  height in both our `MinimapSetScale` and real Carbonite's own), so
  on a non-square window it can only ever cover the shorter side —
  that part was never a bug. What actually fills Carbonite's whole
  window is a *third* layer we'd never ported: real per-256px client
  minimap textures (the same art the native minimap renders from,
  referenced by FileDataID), tiled as plain static frames that follow
  the view's pan position rather than the player's live position.
  Ported near-verbatim from Carbonite's `UpdateMiniFrames`/
  `ClipFrameTL` (flat 2D math only — View3D is still an explicit
  non-goal), gated the same way real Carbonite's `UpdateZones` does:
  this layer replaces the zone-overview tiles once zoomed in past a
  scale threshold (`DETAIL_SCALE = 4`, matching Carbonite's own
  `NXDetailScale` default), zone-overview tiles return once zoomed
  back out.
  - The `MapWorldInfo[13]`/`[14]` anchor-index concern noted when this
    first landed turned out to be fine — confirmed live, position
    matches.
  - **Found and fixed live, 2026-11-10**: the detail tiles weren't
    appearing at all once zoomed past the threshold (background went
    blank, only the live-widget patch remained; panning rendered
    nothing new) — all three symptoms traced to one cause.
    `GetMiniInfo` (`MinimapRuntime.lua`) needs a per-zone `.Cont` field
    to know which continent's tile table to use, but that field is
    only ever written by the dead `BuildMissingZoneInfo` resolver
    (needs the real `Nx.Zones` database this addon doesn't have), so
    it's nil on every ordinary outdoor zone — `GetMiniInfo` silently
    returned nil every time. Fixed by falling back to
    `MinimapEngine.Cont`, the engine's own already-reliable current-
    continent number (the same one `MoveZoneTiles` already uses
    correctly), since `GetMiniInfo` is only ever called here with the
    current zone anyway.
  - **Found and fixed live, 2026-11-10 (second round)**: after the fix
    above, detail tiles appeared and were correctly positioned, but
    only ever as one frozen square that didn't change while
    panning/zooming. Root cause: the zoom-threshold gate was wrongly
    written as an either/or switch between the zone-overview layer and
    the detail-tile layer. Re-reading real Carbonite's `UpdateZones`
    (`MapEngine.lua:9831-9900`) shows `UpdateMiniFrames()` is called
    unconditionally on *every* tick at *every* zoom level in every
    branch — the threshold only ever decides whether the coarse
    zone-overview art is *also* drawn on top of it (zoomed out) or
    cleared (zoomed in). Gating `UpdateMiniFrames` itself behind the
    threshold meant detail tiles only ever turned on once already
    zoomed in far enough that a single ~107-world-unit tile exceeded
    the whole window — so only one tile was ever visible, and panning
    within it looked like nothing was happening. Fixed by calling
    `UpdateMiniFrames()` unconditionally every tick, matching real
    Carbonite exactly; only the zone-overview draw/clear choice stays
    behind the threshold.
- **Added a canvas-drawn player-position marker** (new:
  `MinimapEngine.lua`'s `ClipFrameW`/`UpdatePlayerMarker`, `PlyrFrm`).
  Root cause of "I see no icons, I have no idea where I am" and of
  markers visibly disagreeing after zooming: the live Blizzard-widget
  blend was the *only* thing in this addon showing player position,
  and it can legitimately clip out of view entirely (same "pan far
  enough and lose the square" behavior disclosed since this project's
  very first session) or visibly diverge from the tile layers whenever
  the view's pan target differs from the player's raw live position
  (mid-animation after a zoom/recenter, or panned away with auto-follow
  off). Investigated how real Carbonite actually solves this: it has
  no separate "draw the player" mechanism at all — the player marker
  is just one more icon (a "Player" Pin) drawn by the same generic
  per-frame icon renderer as every other world icon (mailbox, inn,
  quest giver), through the identical world-to-screen math this
  addon's own tile code already uses, with one dedicated frame instead
  of the generic icon pool since there's always exactly one. Ported
  that same mechanism at the same scope: one dedicated frame, the real
  `ClipFrameW` point-clip math (fixed pixel size, not scaled by zoom —
  unlike tiles), repositioned every tick, independent of both tile
  layers and the live widget. Includes facing-direction rotation;
  corrected a real degrees-vs-radians unit mismatch found along the
  way in Carbonite's own legacy source (its `PlyrDir` is computed in
  degrees but fed straight into `cos()`/`sin()`, which expect radians)
  rather than porting that mismatch faithfully.
- **Decision, 2026-11-10**: user chose to reopen the full mailbox/
  inn/quest-giver icon system (Carbonite's real Pin/Layer/Renderer
  architecture) as real scope, previously an explicit non-goal.
- **Added static service-location icons** (mailbox, innkeeper, flight
  master; new `Map/Data/GuideMailbox.lua`/`GuideInnkeeper.lua`,
  `MinimapEngine.lua`'s `RefreshServiceIcons`/`UpdateServiceIcons`).
  First concrete slice of the scope decision above. Investigated how
  real Carbonite actually sources these: unlike quest-giver/trainer/
  gather icons (live game state, the generic Pin/Layer/Renderer
  system), static service icons come from a hand-curated per-flavor
  coordinate database keyed by mapID
  (`Carbonite/Data/camelot/Guides/<Kind>.lua`) — ported Mailbox/
  Innkeeper verbatim. Flight Master's own camelot data file ships
  empty for this flavor (no coordinates, just a mode flag) — sourced
  from Blizzard's live `C_TaxiMap` API instead, which is arguably more
  robust anyway (always accurate to what's actually been discovered).
  World positions resolve once per zone change; screen position still
  updates every tick (pan/zoom), reusing step 9a's `ClipFrameW`
  directly rather than new clip math.
  - **Found and fixed live, 2026-11-10**: while wiring this up,
    discovered `GetWorldPos` — referenced by name in several existing
    comments across this file (`RefreshCurrentZone`, `NxMapData.lua`'s
    dead zone-resolver) as if it already existed — was never actually
    implemented. It would have errored on first real call. Added it
    using the exact same per-zone anchor/scale data
    `GetWorldZoneInfo` already relies on successfully, just in its
    general "convert an arbitrary 0-100 zone-relative position"
    form instead of that function's fixed "top-left + full span"
    return.
  - Icon textures are standard Blizzard minimap-tracking-filter
    paths, not Carbonite's own icon atlas, and not yet confirmed to
    exist on this server build — this server has already shown one
    default Blizzard texture path missing entirely this same session
    (the native mail-icon fix). Needs live verification.
  - Completely untested in-game as of this writing.
- **First live test results, 2026-11-10, and fixes from them**:
  - Player marker appeared but never rotated (always pointed up) and
    was reported too small. Bumped `PLAYER_MARKER_SIZE` 20→28. For
    rotation: the hand-rolled UV-corner-rotation math ported from
    Carbonite's legacy `ClipFrameW` couldn't be cross-checked against
    a working reference (the newer Pin-system rewrite's own
    `PlayerPin.lua` doesn't carry facing/rotation over at all - it
    only tracks x/y) and evidently had a bug somewhere. Replaced with
    the texture's native `:SetRotation()` instead - the standard WoW
    API for exactly this, simpler and not dependent on hand-rolled
    trig. Dropped the now-unneeded degrees/radians sign correction on
    `PlyrDir` that only made sense for the old UV-math formula. If
    this turns out mirrored (rotates backwards) rather than not
    rotating, the fix is a one-line sign flip, not another rewrite.
  - Only one of three innkeeper entries in The Barrens (mapID 1413)
    showed, and it was the wrong one for a Horde player (a neutral
    entry near Ratchet, not Crossroads). Root cause: this addon's own
    `ServiceIconFactionOk` had Carbonite's real faction convention
    backwards. Real `hideFaction()` (`GuideLocations.lua`) returns the
    code to HIDE (1 for Horde, 2 for Alliance), and its call site shows
    an entry when `fac ~= hide` - so fac==1 is Alliance-only and
    fac==2 is Horde-only. This addon's port had it exactly reversed,
    silently hiding every Horde-only entry from Horde players (and
    vice versa for Alliance). Fixed - same bug affected Mailbox
    identically, same fix applies to both.
  - No mail icon appeared at all. Root cause: `Interface\Minimap\
    TrackingIcons\Mailbox` is in the exact same `Interface\Minimap\...`
    texture family already confirmed broken on this server build this
    same session (`MinimapDock.lua`'s native mail-icon fix -
    `MiniMap-MailIcon` renders nothing here). Switched to
    `Interface\Icons\INV_Letter_15`, that same earlier fix's own
    already-verified-visible replacement, rather than guessing a third
    path blind. Innkeeper's own path
    (`Interface\MINIMAP\TRACKING\Innkeeper`) is a different, modern
    texture family and is now confirmed working (visible once the
    faction bug above was fixed) - left unchanged.
  - No flight-master icon appeared at a Crossroads landing. **Not yet
    root-caused** - unlike the three fixes above, this one is still
    open. Flight Master's own texture path is in the same now-
    confirmed-working family as Innkeeper, so a texture problem is
    unlikely; more likely `C_TaxiMap.GetTaxiNodesForMap` isn't
    returning what's expected for this mapID on this server build, or
    there's a reachable/current state-filtering mismatch. See
    `RefreshServiceIcons`'s own header comment for the open question.
  - Quest-giver icons still don't appear - **expected, not a bug**:
    the dynamic Pin/Layer/Renderer system quest-givers would need is
    explicitly out of scope so far (see the "reopen full icon/pin
    system" decision above) - only the static service-icon slice
    (mailbox/innkeeper/flight-master) has been built.
- **Flight-master icon, root-caused and fixed, 2026-11-10**: the
  original reachability check (`node.state == Enum.FlightPathState...`)
  never matched anything on this server build. Found an already-
  installed, already-working addon on this exact server
  (`ForeverDungeonJournal/Systems/MapMarkers.lua`) that also calls
  `C_TaxiMap.GetTaxiNodesForMap` and does NOT trust the node's own
  state/type field for reachability either - it tracks "discovered"
  itself, specifically because the live field isn't reliable here. It
  also reads `node.position` defensively (plain `{x,y}` table on some
  builds, a Vector2D needing `:GetXY()` on others). Matched both of
  those: dropped the reachability filter entirely (shows every node
  the API returns for the zone - "shows an undiscovered one too" beats
  "shows none"), fixed position reading, added the same faction filter
  the mailbox/innkeeper fix above uses (`node.faction`, same
  1=Horde-only/2=Alliance-only convention, confirmed against that same
  addon's own filter).
- **Added quest turn-in markers** (user asked to "get... quest
  working" after testing the above). Investigated a large, real,
  already-working quest-map-icon implementation on this same server
  first (`Carbonite.Quests/MapIcons.lua`, 2000+ lines) before writing
  anything. Two findings shaped the scope:
  - A "new available quest, NPC not yet talked to" marker needs a
    static NPC-to-quest database. The one already installed
    (QuestieDB) has exactly this data via its public `LibQuestieDB`
    contract, but stores spawn positions by legacy AreaID, not this
    engine's uiMapID - converting between the two turns out to need
    Questie's own PRIVATE, undocumented `ZoneDB` module (confirmed:
    even Questie's own `QuestiePlayer:GetCurrentZoneId` depends on it
    for exactly this). Not a stable contract to build on - **deferred,
    not built**, real future scope.
  - A "where do I turn in a quest already in my log" marker needs none
    of that - `C_QuestLog.GetQuestsOnMap(mapID)` is a live, standard,
    external-database-free Blizzard API, confirmed current by
    Carbonite.Quests' own use of it as its primary feed. Built this
    half only: `RefreshQuestIcons`/`UpdateQuestIcons` show the
    standard quest-turn-in texture (`Interface\GossipFrame\
    ActiveQuestIcon`, same one Carbonite's own `QuestPin.lua` names)
    at every map point whose quest is flagged complete
    (`C_QuestLog.IsComplete`). Refreshes on zone change plus a plain
    2-second throttle (quest state can change without a zone change,
    unlike the static service-icon data). In-progress objective
    markers (not yet complete) are deliberately left out of this first
    pass - simpler scope, avoids ambiguity about what a mid-quest
    marker would even mean positionally.
  - Completely untested in-game as of this writing.
- **Live test, 2026-11-10 (Camp Taurajo, The Barrens)**: user reported
  neither quest nor flight-master icons appeared. Diagnosed with two
  one-line `/run` checks rather than guessing a third time:
  - Quest icons: confirmed working as designed, not broken - zero
    complete quests in the log at the time, so correctly nothing to
    show. Only a turn-in-ready quest produces a marker.
  - Flight master: genuinely broken. `GetTaxiNodesForMap(1413)`
    returned 38 nodes - the whole continent's flight network (the
    same thing a flight master's own map shows when you talk to one),
    not just nodes physically in The Barrens. Their positions, read as
    percent-through-this-zone, land far outside it once converted to
    world space - not necessarily safely off-screen, since that wrong
    position could coincidentally overlap something else on the
    canvas. Added an explicit 0-1 bounds check on the node's position
    before converting, rejecting every node that doesn't actually
    belong to the current zone.
- **Live test round 2, 2026-11-10 (Camp Taurajo)**: user moved away
  and zoomed in - still no flight-master icon. Ruled out the obvious
  theory first (player marker drawn on a higher frame level than
  service icons, and the node's position is almost exactly the
  player's own coordinate) by asking the user to step away; icon still
  didn't appear, so that wasn't it. One more `/run` check
  (`d.faction, d.type, d.state` for the Taurajo node) found the real
  cause: `print` returned `1  nil  nil` - `C_TaxiMap`'s own
  `node.faction` does NOT use `GuideData`'s hide-code convention
  (1=Alliance-only/2=Horde-only, confirmed against Carbonite's
  `hideFaction()`). It's direct identity instead (1=Horde, 2=Alliance)
  - Camp Taurajo (a real Horde-only flight point) reporting `faction=1`
  proves it. Reusing `ServiceIconFactionOk` for taxi nodes was
  rejecting every node of the player's own faction outright, which is
  why none ever rendered even after the whole-continent bounds-check
  fix. Added a separate `TaxiFactionOk` with the opposite convention -
  deliberately NOT merged into `ServiceIconFactionOk`, since the two
  data sources disagree on what the numbers mean and conflating them
  would silently reintroduce this exact bug later.

#### Right-click brightness menu (new: `MapContextMenu.lua`)
- Added a small right-click popup on the map window with a tile-map
  brightness slider, built on plain frame primitives rather than
  porting Carbonite's full menu system.
- Brightness range is 0–100% (plain alpha-style multiplier on the tile
  art's color channels) — an earlier 0–250% "overbrightening" version
  was tried and explicitly reverted.
- Closes on any click outside the menu, via an `OnUpdate` mouse-button
  poll rather than an invisible full-screen catcher frame — the
  catcher approach tripped Blizzard's protected-action taint warning
  by sitting on top of the action bars.
- Right-click again on the map toggles the menu closed (same action
  that opens it).
- **Fixed, 2026-11-10**: the long-deferred "Your AddOns are
  experiencing a large number of errors" popup, finally reproduced
  with an exact error — `MapContextMenu.lua:93: attempt to call a nil
  value`, firing every single `OnUpdate` tick while this menu was
  open. Root cause: the global `MouseIsOver()` function doesn't exist
  on this server's client build — same pattern as the native mail-icon
  texture also being missing. Switched the outside-click-dismiss check
  to the frame's own `:IsMouseOver()` method, which doesn't depend on
  that global.

#### Minimap icon dock (`MinimapDock.lua`)
- Fixed real addon/Blizzard minimap buttons being swept up as fake
  icons, or missed entirely:
  - The generic "anything anchored to Minimap" scan matched real
    Carbonite's own filter (exclude only `Model`-type objects) too
    loosely for this server — `MinimapBackdrop` (a decorative frame
    carrying the coordinate text) was getting grabbed and rendered as
    a stray sliver of tiny text in the bar. Narrowed to
    `IsObjectType("Button")` in both the one-time scan and the
    repeating child scan.
  - Blizzard's native minimap zoom buttons are real Button-type
    widgets anchored the same way a genuine addon launcher is; added
    to the name-exclude list.
  - A button whose width hadn't resolved yet was retried forever and
    never actually docked — real addon icons simply never appeared.
    Now falls back to Blizzard's standard 32px button size instead of
    waiting indefinitely.
- Added a mail icon to the dock. This server's client uses the modern
  (post-Shadowlands) minimap structure —
  `MinimapCluster.IndicatorFrame.MailFrame` — not the old flat
  `MiniMapMailFrame` global real Carbonite and this addon's own
  `KNOWN_NAMES` list both assumed. The dock forwards that real native
  button (keeping its working hover/tooltip) rather than building a
  fully standalone one:
  - The native button's own texture region is a numeric FileDataID
    that renders as nothing on this server; a separate, non-mouse-
    interactive overlay texture is layered on top instead so it can
    never block the hover.
  - Blizzard's `Interface\Minimap\MiniMap-MailIcon` art also does not
    exist on this client build at all (confirmed with an isolated
    on-screen test) — using `Interface\Icons\INV_Letter_15` instead
    (the same icon real Carbonite's own guide data uses for mailbox
    markers).
  - Visibility is driven by polling `HasNewMail()` every tick rather
    than trusting the native frame's own show/hide, matching real
    Carbonite's own `MailboxNotice` module, which doesn't trust it
    either.
  - Icon creation/acquisition is safe to retry every tick rather than
    once at startup — the native mail frame, like
    `GameTimeFrame`/`TimeManagerClockButton`, can be one of this
    server's lazily-created elements not yet present at addon load.

#### Known open item
- A "large number of AddOn errors" popup was seen once with this
  menu open on screen; cause not yet confirmed. Deferred at the time —
  revisit with `/console scriptErrors 1` set and the exact error text
  next time it reproduces.

- **Build-order step 10, 2026-11-11: right-click goto waypoint + ant-
  trail.** User's request: "carbonite has a feature where you can
  right click set a goto at that spot then get ant trails from you to
  the location... a little number above [the dot] that is the yards
  away... updates as you move... use the flowing arrows like
  carbonite, snag their art if need be." Confirmed the UX against real
  Carbonite's own source (`Carbonite\Modules\Map\MapEngine.lua`) rather
  than guessing: right-click opens a menu (matches this addon's own
  `MapContextMenu.lua` exactly), with "Set Goto"/"Clear Goto" as two of
  that menu's real items.
  - `MapContextMenu.lua`: two new button rows, "Set Goto Here" and
    "Clear Goto" (menu resized 220×260 → 220×320 to fit them), wired to
    two new `MinimapEngine` methods of the same name/intent.
  - `MinimapEngine.lua`'s `OnMouseUp` RightButton branch now also
    captures the click's frame-local pixel position (`ClickFrmX/Y`)
    *before* the menu opens — ported from real Carbonite's own
    `CalcClick` (sampled once, at click time, not resampled when the
    menu item is later clicked). New `FramePosToWorldPos(fx, fy)`
    converts that back into this engine's own world-coordinate space —
    the algebraic inverse of `ClipFrameW`'s forward formula, reusing
    the exact same inversion `MouseWheel`'s zoom-at-cursor code already
    proven working, rather than deriving a new one.
  - Goto storage is a single in-memory point (`GotoWX/GotoWY/GotoCont`)
    — not saved to `AzerothAtlas.db`, matching real Carbonite's own
    `Nx.Map.Targets` (a plain runtime table, confirmed never written to
    its SavedVariables either). Cleared on arrival (within 7 yards —
    real Carbonite's own default `Target.Radius`) with a
    `UIErrorsFrame` message and `PlaySoundFile(567455)`, both real
    calls confirmed in Carbonite's own arrival-check code.
  - Ant trail: pooled arrow frames spaced every 15 world-units (capped
    at 40), straight line from player to goto, textured with real
    Carbonite's own art (`Carbonite\Gfx\Map\IconArrowGrad.tga` for the
    arrows, `IconWayTarget.tga` for the destination dot — both
    confirmed present on disk, per the user's own "snag their art if
    need be"). The "flowing" look is mostly the player's own live
    position advancing every tick; a small extra creep
    (`self.ArrowScroll`) keeps the ants moving while standing still,
    gated on `self.PlyrSpeed == 0` exactly like real Carbonite's own
    `DrawTracking`, reusing this engine's own already-existing
    `PlyrSpeed` field rather than adding a new speed check.
  - Yardage label: a new `#yd` `FontString` anchored above the dot,
    text = `ceil(dist * 4.575)` — the same constant/formula this
    engine's own `PlyrSpeed` calc already uses, confirmed against real
    Carbonite's canonical formula and NOT its dead-code `YardsBetween`
    variant (zero callers anywhere in real Carbonite; it re-multiplies
    by zone `Scale` a second time and would double-apply it). This
    specific `#yd`-above-the-dot display does not exist in real
    Carbonite at all (confirmed — its only live distance readouts are
    a hover tooltip and a separate HUD arrow window, neither anchored
    to the map canvas) — built fresh for this addon, not ported.
  - **Unconfirmed, flagged the same way as the player marker's own
    rotation**: the ant-trail arrows' pointing direction
    (`math.atan2(-dx, -dy)`, feeding this engine's own
    `ClipFrameW`/`:SetRotation`) is derived fresh rather than ported —
    real Carbonite's own rotation formula answers a different question
    (its own legacy degree-based UV-rotation system, which this addon
    doesn't use). If the arrows render pointing backwards or sideways
    rather than along the trail, that one `atan2` call is the fix, not
    a rewrite. Everything else in this entry is either a direct port
    of confirmed-real Carbonite logic or a small, clearly-marked new
    addition — not yet live-tested as a whole.

#### Build-order step 10 follow-up, 2026-11-11: live-tested working + menu restyle.

- **Live-tested, confirmed correct** — the goto/ant-trail feature above
  works as built: trail arrows point the right way (the unconfirmed
  `atan2(-dx, -dy)` guess turned out correct, no fix needed), the addon
  detects arrival and clears the goto, the chat message and sound both
  fire.
- **"Set Goto Here"/"Clear Goto" moved to the top of the menu and
  restyled**, per explicit user request to render first and look like
  "a small line like the carbonite addon" rather than full buttons.
  Read real Carbonite's own menu-rendering code
  (`Nx.Menu:AddItem`/`Nx.Menu:Update`, `Modules/UI/UIEngine.lua:5483-
  5871`) rather than guessing at the look: each of its rows is a plain
  frame spanning the menu width minus margins, ~12px tall, no button
  border/texture at all, with a tinted highlight that fades in on
  hover (manual alpha animation in `Item_OnEnter`/`Item_OnUpdate`) and
  a left-justified `FontString`. `MapContextMenu.lua`'s new
  `createMenuRow` helper reproduces that same look — same borderless,
  width-spanning, left-justified-text shape — but as a plain `Button`
  frame using a WoW `HIGHLIGHT`-layer texture (`SetHighlightTexture`)
  instead of hand-rolling Carbonite's own `OnEnter`/`OnLeave`/`OnUpdate`
  alpha-fade trio, since Blizzard's highlight layer already does the
  identical show-on-hover/hide-on-leave job for free — same visual
  result, no new animation code needed. The two rows now sit at the
  very top of the menu (`-10` and `-10 - (16+2)` from the menu's own
  `TOP`), with every slider/label below them shifted down by a flat 40
  so none of their existing relative spacing needed touching; menu
  height grew from 220×320 to 220×310 to re-fit (shorter overall once
  the old 22px-tall buttons were replaced by 16px-tall rows).

#### Build-order step 10, second follow-up, 2026-11-11: corpse recovery.

User request: "when the user is dead the ant trails should also lead
to the players body and put the grave icon on their body." Read real
Carbonite's own corpse-tracking first (`MapEngine.lua:6645-6650,
7667-7712`) rather than guessing, and found it's a second, fully
independent tracking system next to Goto (its own `DrawTracking` call,
its own icon) — not a variant of Goto — so it was built the same way:
its own frame pool (`self.CorpseTrailFrms`/`self.CorpseFrm`), its own
update function (`UpdateCorpseTrack`), both wired alongside `UpdateGoto`
in `Update()` so a goto and a corpse trail can both be visible at the
same time, matching upstream.

- **Detection + position**: `UnitIsDeadOrGhost("player")` gates the
  whole feature, same as real Carbonite's own guard. Corpse position
  comes from `C_DeathInfo.GetCorpseMapPosition(mapId)` — a live
  Blizzard API returning a 0-1 normalized `{x,y}`, confirmed by reading
  the real call site rather than guessed — fed into this engine's own
  `GetWorldPos(mapId, pctX, pctY)` (already ported earlier this
  session as the direct equivalent of real Carbonite's own
  `Nx.Map:GetWorldPos`) after the same `*100` scaling real Carbonite's
  own call site does.
- **Battleground guard**: real Carbonite also skips corpse-tracking
  inside a battleground via its own `IsBattleGroundMap` check, which
  needs Carbonite's full zone-ID database — a much bigger port this
  file has deliberately avoided elsewhere too (see
  `GetArtSourceMapID`'s own header). Used the lightweight native
  equivalent instead: `GetInstanceInfo()`'s `instanceType == "pvp"`,
  no database needed, same practical effect.
- **Icon**: `Interface\Minimap\POIIcons`, a standard **Blizzard**
  atlas sheet — not a Carbonite art dependency, unlike the goto dot/
  arrows — with the exact texcoord carve (`0.56640625-0.6328125,
  0.00390625-0.0703125`, a 16×16 grid cell) real Carbonite's own
  corpse code uses (`MapEngine.lua:7706-7709`), confirmed working
  there rather than guessed here. Set *after* `ClipFrameW` (which
  stomps texcoords for a plain 0-1 square icon) — the same "override
  clipping" quirk real Carbonite's own corpse code has (its own "FIX
  maybe?" comment at `:7708`) — ported with the same known
  imperfection rather than solved better than the original.
- **Trail**: reuses the same ant-trail renderer as Goto's own trail —
  refactored the shared pooled-arrow spacing/cap/rotation math out of
  `UpdateGoto` into a new `DrawAntTrail(pool, dx, dy, dist, r, g, b, a)`
  helper, matching real Carbonite's own structure (a single shared
  `DrawTracking` primitive serving every tracking type — goto, corpse,
  taxi, battleground flags — tinted differently per caller via
  `SetVertexColor`, not separate art per type: `MapEngine.lua:
  9183-9189`). The corpse trail is tinted **red** (`1,0,0,1`), real
  Carbonite's own exact tint for its "D" (death) tracking mode, so it
  reads differently from a plain (untinted) goto trail at a glance.
  `self.ArrowScroll`'s "flowing" creep is now advanced exactly once
  per tick in `Update()` itself rather than inside `UpdateGoto` (its
  previous location) — advancing it from two call sites in the same
  tick would double its speed whenever a goto and a corpse trail are
  both showing at once; matches real Carbonite's own single shared
  advance before its own several tracking consumers draw
  (`MapEngine.lua:7661-7664`).
- **No arrival-radius auto-clear**, unlike Goto: real Carbonite's own
  corpse-tracking has no such check either — it just keeps pointing at
  the corpse every tick for as long as `UnitIsDeadOrGhost` is true and
  `GetCorpseMapPosition` keeps returning a position, and stops on its
  own once you resurrect.
- Debug overlay: a new "Corpse Track" section reporting
  `UnitIsDeadOrGhost` and whether a corpse is currently being tracked,
  same treatment as every other build-order-10 field.
- **Not yet live-tested** (requires an actual in-game death to check)
  — added to `Phase9-IconsAndUI.md`'s "still needs confirming" list.

#### Build-order step 10, third follow-up, 2026-11-11: #yd label on the grave icon.

User asked for the same live distance label over the grave marker that
the goto dot already has. Real Carbonite's own corpse-tracking has no
such label either (same as the goto dot didn't, before this addon
added one earlier this session) — not a port, added for consistency
between the two trail types per explicit request. Same mechanism as
`GotoYdLabel`: a `FontString` child of the dot frame (`CorpseFrm`) so
it rides along with `ClipFrameW`'s own repositioning for free, text set
to `ceil(dist * YARDS_PER_WORLDUNIT)` and shown/hidden alongside the
dot itself. Renamed `GOTO_YARDS_PER_WORLDUNIT` → `YARDS_PER_WORLDUNIT`
since it's now a second consumer of the same constant, same reasoning
as the earlier `TRAIL_ARROW_*` rename.

#### Build-order step 10, fourth follow-up, 2026-11-11: grave icon texcoord fix.

User reported live: the grave icon rendered squished, with the Arathi
Basin Lumber Mill flag icon visible underneath it — real Carbonite's
own corpse-icon texcoord (carried over verbatim from `MapEngine.lua
:7706-7709`, confirmed working *there*) turned out to be the wrong
cell on this client, one column off from the real corpse icon (its
own 16×16-grid math was right, just pointed at the wrong cell in that
grid). Rather than guess a correction, found an independently-sourced,
dedicated reference: Cartographer3's own `CorpsePOI.lua` — a file that
exists for no other reason than drawing exactly this icon — fixed in
WowAce issue #218 ("Fix POI icons for WoW 3.0.2," Ash Berlin,
2008-10-24) for the exact same `Interface\Minimap\POIIcons` texture,
post-3.0.2 (the patch that grew the atlas to the same 16×16 layout
both this client and Carbonite's own math already agree on).
`CORPSE_TEX_U1/U2/V1/V2` updated from `0.56640625/0.6328125/
0.00390625/0.0703125` to `0.5/0.5625/0/0.0625`. Not yet re-confirmed
live as of this writing — flagged accordingly.

#### Build-order step 10, fifth follow-up, 2026-11-11: grave icon texcoord fix, take two.

The fourth follow-up's fix was ALSO wrong — user reported live it now
showed a captured-objective flag plus an uncaptured Lumber Mill icon,
still two wrong icons, not the grave. Rather than guess a third time,
went to the actual source: fetched Blizzard's own live-client FrameXML
(public mirror, `github.com/Gethe/wow-ui-source`,
`Blizzard_SharedMapDataProviders/DeathMapDataProvider.xml`,
`CorpsePinTemplate`) — the literal file defining this literal pin.
Its real `<TexCoords left="0.56640625" right="0.6328125"
top="0.001953125" bottom="0.03515625"/>` has the SAME left/right as
the very first (Carbonite-sourced) attempt — that U-range was right
all along — but a top/bottom HALF AS TALL. "Squished, with another
icon bleeding in from underneath" (the user's own first bug report)
is exactly what carving a cell twice the correct height would produce
— the second attempt's value was a different, unrelated cell
entirely and never had anything to do with the actual fix.
`CORPSE_TEX_U1/U2/V1/V2` now `0.56640625/0.6328125/0.001953125/
0.03515625`, sourced directly from Blizzard's own shipped template
rather than another addon's possibly-stale copy of it. Still not
independently re-confirmed live on this specific server as of this
writing (its exact client build relative to the live-retail source
used here is an open variable) — flagged accordingly, same as before.

#### Build-order step 11, 2026-11-11: Spirit Healer icons.

Explicit user request: "add icons for the spirit healers too, leatrix
has this so you can see how they get the data." Checked Carbonite
first, per standing project convention — it has no spirit-healer data
anywhere (no "Spirit"/"SpiritHealer" location table in any `Data/*/
MapData` file; `NxMapGuide.lua`'s one `"Spirit"` string is the
unrelated old character-stat name). Unlike Corpse (a live
`C_DeathInfo` API) or Dungeon/Zone data (Carbonite's own real
`Zones.lua`), spirit healer locations have no live Blizzard API and no
Carbonite source at all — they're fixed, hand-surveyed points every
addon that shows them has to hardcode, Leatrix_Maps included.

Read `Leatrix_Maps.lua`'s `POIIcons`/`PinData` consumption code
(`kind == "Spirit"`, gated by its own `ShowSpiritHealers` setting) and
`Leatrix_Maps_Icons.lua`'s own `Leatrix_Maps["Icons"]` table — a
per-mapID list of `{kind, x, y, title, subtitle, texture, ...}` rows.
Extracted every `{"Spirit", ...}` row programmatically (not
hand-retyped, to avoid transcription error across 89 rows), correctly
excluding two commented-out duplicate rows in Leatrix's own Eastern
Plaguelands (mapID 1423) data — its ACTIVE data, not its dead code.
New `Map/Data/GuideSpiritHealer.lua`, same "RAW list → byZone
`fac,x,y|fac,x,y` string" shape every other Guide data file already
uses (`faction` built as 0/show-to-both for every row — Leatrix's own
source never restricts a spirit healer to one side). Map IDs are the
same uiMapID scheme already confirmed in this addon's own
`GatherHerb.lua`/`GatherMining.lua`/`GatherTreasure.lua` (1417, 1418,
1437, etc. all already present there), so no translation was needed.

Icon: deliberately NOT Leatrix's own choice (the
`Vehicle-TempleofKotmogu-GreenBall` atlas — a Temple of Kotmogu
battleground ball icon repurposed as a convenient green dot, not real
"spirit healer" art either, since none exists). Using it would mean
adding atlas-vs-texture branching to `UpdateServiceIcons`, a function
shared by seven other icon categories, all plain `Interface\Icons\...`
paths. Picked `Interface\Icons\Spell_Holy_Resurrection` instead — same
"guaranteed since vanilla" plain-icon-path reasoning as
DungeonEntrance/ZoneTransition/GuardFlag, and thematically the closest
fit available in that family (literally the resurrection-spell icon).

Wired as a new `SpiritHealer` entry in `MinimapEngine.lua`'s
`SERVICE_ICON_TEX` and a new "Spirit Healers" row in `FilterMenu.lua`'s
`FILTERS` list — both `RefreshServiceIcons`/`UpdateServiceIcons` and
`SetFilterOn`'s persistence/instant-refresh logic are fully generic
over `SERVICE_ICON_TEX`'s keys already, so zero other code changed.

#### Build-order step 12, 2026-11-11: hover tooltips on every service icon.

Explicit user request: "all of these things on our map, spirit healer,
zone transitions areas inn keeper flight master mailbox anything i
forgot to list, we want to support hovering the icon to tell what it
is same as how the gather points work." Gather icons identify
themselves via a per-node species database (name + skill-colored
level); service icons have no such database, just a fixed category -
so this is mostly a generic per-category label, upgraded to a real
per-point name wherever the underlying data actually has one.

- **New `SERVICE_ICON_LABEL` table** (`MinimapEngine.lua`) — the
  generic fallback label per kind (`Mailbox`→"Mailbox", `Innkeeper`→
  "Innkeeper", `Banker`→"Banker", `DungeonEntrance`→"Dungeon/Raid
  Entrance", `ZoneTransition`→"Zone Transition", `SpiritHealer`→
  "Spirit Healer", `FlightMaster`→"Flight Master", `GuardFlag`→"Guard
  Directions"). Used whenever a point's own data has no more specific
  name.
- **`RefreshServiceIcons`'s main `SERVICE_ICON_TEX` loop**: the
  `byZone` string parser's regex grew an optional 4th field
  (`"(%d+),([%d%.]+),([%d%.]+),?([^|]*)"` instead of just 3 numeric
  fields) — the `,?` makes the name field fully optional, so every
  pre-existing Mailbox/Innkeeper/Banker/SpiritHealer entry (none of
  which carry a name) still parses identically, no data-file changes
  needed for those four. `GuideDungeonEntrance.lua`'s conversion loop
  now passes its already-present `instanceName` through instead of
  discarding it (`local _, ownerMapId, ...` → `local name,
  ownerMapId, ...`) — it had the real dungeon/raid name the whole
  time, just never used past this file's own header comment.
  `GuideZoneTransition.lua`'s `ParseConnection`/`addPoint` similarly
  now carry both connection endpoints' real names ("Boat to Menethil
  Harbor," "Zeppelin to Undercity," "Portal to Darnassus," etc.)
  through instead of discarding them — most zone-transition entries
  are plain walk-through borders with no name in Carbonite's own
  source either, so those still fall back to the generic "Zone
  Transition" label, exactly as before.
- **FlightMaster branch**: now reads `node.name` (a real
  `TaxiNodeInfo` field — the flight point's own name, e.g.
  "Orgrimmar"), falling back to the generic label only if it's ever
  missing/blank.
- **GuardFlag branch**: tries `info.name` then `info.description`
  before falling back to the generic label — the exact field
  `WorldMapPOIInfo` uses for this isn't confirmed on this server
  build (same unconfirmed-API caveat this branch already carried), so
  this is written defensively rather than assumed.
- **`UpdateServiceIcons`**: newly-created `SvcFrms` now get
  `EnableMouse(true)` + `OnEnter`/`OnLeave` wired to new
  `ServiceFrameOnEnter`/`ServiceFrameOnLeave` functions, the same
  pattern `GatherFrameOnEnter`/`OnLeave` already established for
  gather nodes — just reading a plain `frm.svcLabel` string (set fresh
  every pass from `pt.label`) instead of a dbType/nodeID lookup, since
  there's no skill-level coloring question here.

Not yet live-tested for any of the eight categories.

#### Build-order step 12, follow-up, 2026-11-11: zone-transition destination names + innkeeper location.

Explicit user request, two parts:

1. "for zone transitions don't say [the generic label] in its hover,
   say like 'to Mulgore' 'to Undercity' 'to Duskwood,' leatrix
   supports this, carbonite supports this." Checked both: real
   Leatrix_Maps renders its equivalent "Arrow" zone-crossing pins'
   tooltip as the pin's title field verbatim (`BuildPOITooltip`,
   `local name = pinInfo[4] or ""` — no "to" prefix added at render
   time), and its own data stores the plain destination zone name
   there with no prefix either. Real Carbonite's `Nx.Zones` table
   (`Data/camelot/Zones.lua`) is the matching real source for zone
   display names. New `Map/Data/ZoneNames.lua` — a small, targeted
   48-entry `mapID -> name` port of just the rows `GuideZoneTransition
   .lua`/`GuideInnkeeper.lua` actually reference (same "don't expose
   the whole real module" convention `GuideDungeonEntrance.lua`
   already set for `Nx.Zones`), loaded early in `Map.xml` (right after
   `NxMapData.lua`) since `GuideZoneTransition.lua`'s own conversion
   loop needs it at load time.
2. `GuideZoneTransition.lua`'s `addPoint` now takes the OTHER
   connection endpoint's mapID too, and resolves a blank name (every
   plain walk-through border — the majority of entries, confirmed
   blank in Carbonite's own real data) to that other endpoint's zone
   name via the new lookup, instead of falling through to the generic
   "Zone Transition" label. Named entries (boat/zeppelin/tram/portal)
   are untouched — they already had a real name from the prior
   follow-up.
3. "FOR THE INNKEEPER give the location like how you are [doing it]
   from the FP master" — Innkeeper has no per-point name of its own
   (Carbonite's real source never had one, re-confirmed), so
   `RefreshServiceIcons` now special-cases `kind == "Innkeeper"` to
   use `self.ZoneNames[self.MapId]` (the CURRENT zone's name) ahead of
   the generic "Innkeeper" fallback — same plain-name-no-prefix
   treatment FlightMaster's own `node.name` already has.

**Investigated and explicitly declined, same day: real personal NPC
names for Innkeeper/FlightMaster via QuestieDB.** User initially asked
for the actual NPC's own name (not a location) for both categories,
then narrowed Innkeeper back to a location name (the fix above) and
asked specifically to pursue a real name for the Wind Rider
Master/FlightMaster via QuestieDB. A fork investigation confirmed
neither Carbonite nor Leatrix_Maps has any individual-NPC-name source
for either category, but found QuestieDB (installed on the live
client, not this repo) ships a genuine `NpcDB` with `name`/`spawns`/
`npcFlags` fields and documented `INNKEEPER`/`FLIGHT_MASTER` flag
constants - looked usable at first glance. Read QuestieDB's own public
type definitions directly (`Types/Npc.t.lua`, `Types/General.t.lua`,
`src/api.lua`) to verify before building anything: `spawns` is keyed
by legacy `AreaId`, not this addon's own `uiMapID` scheme, and the
ONLY AreaID<->uiMapID conversion anywhere in that addon lives inside
Questie's own `ZoneDB` module (`support/Forever/Zones/
areaIdToUiMapId.lua`/`uiMapIdToAreaId.lua`, both `QuestieLoader:
ImportModule("ZoneDB")` - a private module, confirmed by checking
QuestieDB's complete public API surface for any public equivalent and
finding none). This is the exact same private, "not a stable public
contract" Questie module this project already decided to avoid once
before for an unrelated quest-icon feature (see this file's earlier
QuestieIntegration-era history). Flagged this concretely to the user
rather than silently building on it or silently declining - given the
choice with this specific risk spelled out, user chose to decline and
keep FlightMaster's existing `node.name` location-based tooltip
instead. **No code changed for FlightMaster as a result** - it was
already doing the chosen thing.

Not yet live-tested for the zone-transition/innkeeper changes.

#### Build-order step 12, fourth follow-up, 2026-11-11: Innkeeper label reverted back to generic.

Same-day reversal, explicit user request: "just call the innkeeper
innkeeper, not the name - we will just have the name of the place be
on the flight master." The third follow-up's `kind == "Innkeeper"`
special case in `RefreshServiceIcons` (showing `self.ZoneNames
[self.MapId]`) is removed - Innkeeper is back to the plain
`SERVICE_ICON_LABEL.Innkeeper` fallback ("Innkeeper"), same treatment
as Mailbox/Banker/SpiritHealer. Only FlightMaster carries a location
name now (`node.name`, unchanged throughout this whole stretch).
`Map/Data/ZoneNames.lua` is untouched - still needed by
`GuideZoneTransition.lua`'s own destination-name resolution.

#### Build-order step 13, 2026-11-11: Style settings tab - swappable art from Leatrix_Maps + Carbonite.

Explicit user request: "comb leatrix for art assets like its icons,
add them to our addon, give me a tab in the settings menu and the
ability to control what icons and art assets are used for what...
just make the tab in settings called style and put as much stuff i
swap in and out to get the look i want, also look through carbonite
for art assets, we can load up here and strip out what we don't use
later."

- **Window Skin - `UI/Skin.lua` grown from one hardcoded theme into
  the real 12-skin switchable registry.** Was a trimmed, single-entry
  ("Modern Dark" equivalent) port of Carbonite's `Nx.Skin`. The other
  11 real skins' data (Blackout, Blackout Blues, Dialog Blue, Dialog
  Gold, Simple Blue, Stone, Tool Blue, Modern Light, Glass, Class
  Color, Faction) are now ported verbatim from Carbonite's own
  `Modules/UI/UIEngine.lua:1210-1436`, keyed in a new `Skin.Skins`
  table. Confirmed first that this addon's own window chrome
  (`UI/Window.lua`'s `CreateBorders`/`SetBordersFade`) only ever reads
  `GetBackdrop`/`GetBorderCol`/`GetBGCol`/`GetFixedSizeBGCol` - never
  the extra `WinBrH`/`WinBrV`/`TabOff`/`TabOn` border-bar/tab-art
  fields every Carbonite skin entry also carries - so those were left
  out entirely rather than ported for nothing. 10 of the 12 skins use
  only stock Blizzard border paths (zero new assets); Blackout and
  Simple Blue's `edgeFile` pointed at Carbonite's own live install
  path (`Interface\Addons\Carbonite\Gfx\Skin\EdgeSquare`) - rewritten
  to a real local copy (`Gfx/Skin/EdgeSquare.tga`, copied in this same
  step) so the skin system no longer needs Carbonite installed at all
  for its own defaults. Class Color/Faction keep their real
  `BdColResolve` live-state override (reads `UnitClass`/
  `UnitFactionGroup` at apply time) over the saved border color.
  `Skin:Set(name)` persists the choice (`AzerothAtlas.db.profile.Skin.
  Name`/`WinBdColor`/`WinSizedBgColor`), recomputes
  `BdCol`/`BgCol`/`FixedBgCol`, then calls the new `Skin:ResetWindows()`
  - a trimmed version of Carbonite's real `ResetBackdrops` sweep (this
  file's own header previously noted it was deleted "since this addon
  has no skin-switcher UI to trigger a live re-skin" - no longer
  true), walking `Nx.Window.Wins` and re-calling each window's own
  already-idempotent `CreateBorders()`/`SetBordersFade(win.BackgndFade)`.
- **The Settings window now actually participates in the skin
  system.** `UI/SmallWindow.lua` (the Settings window's own chrome,
  separate from the big `Nx.Window` class, so `Skin:ResetWindows()`
  can't reach it) previously called `f:SetCarbBackdrop()` with no
  arguments at all - `UI/Widget.lua`'s own hardcoded default, not this
  addon's Skin system - so it never matched the minimap window's own
  theme. New `Methods:ApplySkin()` reads the active Skin's backdrop +
  border/background color and applies all three; called once at
  window creation and again directly from the Style tab's Window Skin
  swatch handler (`SettingsWindow.lua`) on every change.
- **Three more swappable single-texture categories - new
  `UI/StyleOptions.lua` registry** (`Categories` table +
  `GetTex`/`GetChoice`/`SetChoice`), persisted at
  `AzerothAtlas.db.profile.Style`, defaults matching the exact prior
  look so nothing changes for existing users until the tab is opened:
  - *Trail Arrow* (the Goto/Corpse ant-trail arrow): Carbonite
    Gradient (prior default) plus Carbonite's unused `HUDArrow`/
    `HUDArrowChip`/`HUDArrowGloss`/`HUDArrowGlow`/`HUDArrowNeon` - 6
    options.
  - *Goto Marker* (the "set goto here" dot): Carbonite Way Target
    (prior default) plus `IconCircle`/`IconCircleFade`/
    `IconCirclePlus`/`IconRing`/`IconQTarget` - 6 options.
  - *Quest Turn-In Icon*: Blizzard's own `ActiveQuestIcon` (prior
    default, unchanged) plus Carbonite's `IconExclaim`/`IconExclaimB`/
    `IconQuestion` - 4 options.
  - `Map/MinimapEngine.lua`'s `GOTO_DOT_TEX`/`TRAIL_ARROW_TEX`/
    `QUEST_TURNIN_TEX` fixed locals are gone - the first two used to
    be a **live cross-addon reference into Carbonite's own install
    path** (`Interface\AddOns\Carbonite\Gfx\Map\...`), a real
    fragility (breaks if Carbonite is ever disabled/removed) the
    Style tab's "add them to our addon" request was the natural moment
    to fix - all three categories' default option now points at this
    addon's own local `Gfx/Map/` copy. All three `SetTexture` call
    sites now resolve `StyleOptions:GetTex(key)` fresh. QuestIcon
    needed no further plumbing (`RefreshQuestIcons`/`UpdateQuestIcons`
    already re-checks the texture value every throttled update via its
    existing `svcTex` diff); Trail Arrow and Goto Marker's `SetTexture`
    calls only ever fire once per pooled frame, so a new
    `MinimapEngine:ApplyStyleChange(key)` force-updates every
    already-existing pooled frame (`GotoTrailFrms`/`CorpseTrailFrms`/
    `GotoFrm`) so a change while trails are already on-screen takes
    effect immediately.
- **New Style tab in the Settings window.** Ported Carbonite's real
  `UI/TabBar.lua` near-verbatim (already small, built on stock
  `PanelTabButtonTemplate`, nothing to trim) into `UI/TabBar.lua`.
  `Settings/SettingsWindow.lua` rebuilt around it - "General" (the
  three existing checkboxes + Show Minimap button, unchanged) and
  "Style" (new): a scrollable list (`Widget.CreateScrollFrame`, added
  back to `UI/Widget.lua` - the first thing in this addon that
  actually needed one), one row per category (Window Skin, Trail
  Arrow, Goto Marker, Quest Turn-In Icon), each a strip of clickable
  preview swatches - texture categories show the real icon, Window
  Skin shows a two-tone square (`BgCol` fill, `BdCol`/`BdColResolve`
  inset accent). Clicking a swatch persists + applies live and
  highlights gold; every other swatch in view re-syncs so only one per
  category stays highlighted. Window grew from 270x180 to 380x440 to
  fit it - there was no content at the old size that needed keeping.
- **New local asset copies** (`Gfx/Map/`: `IconArrowGrad`,
  `IconWayTarget`, `HUDArrow`/`HUDArrowChip`/`HUDArrowGloss`/
  `HUDArrowGlow`/`HUDArrowNeon`, `IconCircle`/`IconCircleFade`/
  `IconCirclePlus`/`IconRing`/`IconQTarget`, `IconExclaim`/
  `IconExclaimB`/`IconQuestion`; `Gfx/Skin/EdgeSquare`), all copied
  from real, confirmed-on-disk Carbonite files, not guessed.
- **Explicitly staged, not wired**: Leatrix_Maps' `Leatrix_Maps.blp`
  sprite sheet (its Dungeon/Raid/boat/zeppelin/tram pin art) copied
  into a new `Gfx/Staged/` folder per the user's own "load up here, we
  can strip out what we don't use later" instruction - using it needs
  texcoord carving, the same risk class as the corpse-icon texcoord
  saga earlier this project (three wrong guesses before the real
  Blizzard source settled it), not worth that risk for pins already
  rendered a different way here. Carbonite's button-chrome variants
  (`But.tga`/`ButC.tga`/etc.) were left uncopied entirely - they back
  Carbonite's own watch-window/checkbox UI, which this addon has no
  feature consuming at all, so there'd be no picker to attach them to.
  `MapContextMenu.lua`/`FilterMenu.lua`'s own popup-menu look is left
  untouched too - a deliberately different, simpler style from the
  main window chrome, not conflated with "Window Skin" in this pass.

Not yet live-tested - deployed to the live mirror, brace-balance
checked on every edited file, no in-game verification yet (switching
all 12 skins, all three texture categories, confirming persistence
across `/reload`).

#### Build-order step 13, same-day fix, 2026-11-11: Window Skin change left the minimap window a stuck opaque white box.

Reported live, with a screenshot: after this build step shipped, the
minimap window's map content disappeared, replaced by a plain white
rectangle sitting at the window's last position, not reacting to
movement. Root cause: `Window:CreateBorders()` calls
`self.Frm:SetBackdrop(bk)` - and `:SetBackdrop()` is a real WoW API
behavior that resets a frame's backdrop COLOR to opaque white,
discarding whatever tint was previously applied via
`:SetBackdropColor`. `Window:SetBordersFade()` only re-applies the
BORDER color afterward, never the background - in normal play the
background tint only ever gets reapplied by `Window:OnUpdate`'s own
per-tick fade branch, and only while `win.BackgndFade` is actively
changing value that exact tick (a window sitting at a settled fade
level, the common case once the mouse isn't actively hovering in/out,
never re-enters that branch on its own). `Skin:ResetWindows()` (new
this build step, called from `Skin:Set()` on every Style-tab skin
pick) calls `CreateBorders()` + `SetBordersFade()` but never
re-applied the background tint - leaving the window's backdrop
permanently reset to its undertinted default (opaque white) the
moment any skin was picked, until the user happened to mouse over/off
the window again (which nudges `BackgndFade` and self-heals it, by
accident, via that same per-tick branch). Fixed by having
`Skin:ResetWindows()` explicitly re-apply the background color too,
replicating `Window:OnUpdate`'s own color/alpha formula (
`GetBGCol()`/`GetFixedSizeBGCol()`, scaled by the window's current
`BackgndFade`/`BackgndAlphaMin`/`BackgndAlphaDiff`) right after
`CreateBorders()`, instead of depending on that per-tick branch firing
on its own. `UI/SmallWindow.lua`'s own `ApplySkin()` (the Settings
window's equivalent) was already correct - it explicitly calls both
`SetBackdropBorderColor` and `SetBackdropColor` itself, so it was
never affected by this bug.

**How to apply**: any future code that calls `:SetBackdrop()` on an
already-visible, already-tinted frame must re-apply both
`SetBackdropColor` AND `SetBackdropBorderColor` immediately after, in
the same call - don't assume an existing nearby helper (here,
`SetBordersFade`) covers both colors just because it sounds like it
should; it only covered one. Deployed and verified byte-identical -
turned out NOT to be the actual cause of the reported bug (see
immediately below) but is a real fix in its own right, left in place.

#### Build-order step 13, second same-day fix, 2026-11-11: the ACTUAL cause of the stuck white box - `AzerothAtlas.db` didn't exist yet when `Skin:Init()` ran.

The first fix above didn't resolve it - user reported the white box
still appeared after a plain `/reload`, never having touched the Style
tab at all, which is the real tell: `Skin:ResetWindows()` (what the
first fix touched) only ever runs from an explicit Style-tab pick, not
on login. Re-diagnosed with a live `/run` check
(`AzerothAtlas.Modules.Map.MinimapWindow.Win`) rather than guessing a
third theory - it printed "no window," meaning the minimap window
object itself was never successfully created that session at all.

Root cause: `Skin:Init()` (runs unconditionally at this file's own
load time, well before `PLAYER_LOGIN`) called `Skin:Set(..., true)`,
and `Set()` unconditionally wrote
`AzerothAtlas.db.profile.Skin.Name = ...` - but `AzerothAtlas.db` is not
created at file-load time at all; `Core/SavedVariables.lua`'s own
`ensureDB()`/`bind()` only run later, on the `AZEROTHATLAS_INITIALIZE`
event (`PLAYER_LOGIN`) - the exact same timing gap
`MinimapWindow.lua`'s own `OnEnable` comment already documents and
works around, for the exact same reason, one file over. This threw
"attempt to index a nil value (field 'db')" on every single addon
load, unconditionally - not something that could depend on whether the
Style tab was ever opened. The crash happened AFTER `self.Data` was
already assigned (so `GetBackdrop()` kept working) but BEFORE
`Update()` ran (so `self.BdCol`/`self.BgCol` stayed nil). Window
creation (`UI/Window.lua`'s `Window:Create`) calls `CreateBorders()`
(succeeds, shape+default-white backdrop applied, frame shown) then
`SetBordersFade()` (`GetBorderCol()` returns nil → indexing
`col[1]` on nil throws a SECOND error) - this second crash aborted
`Window:Create()` before it returned, so
`MinimapWindow:Open()`'s `self.Win = win` assignment never ran. Net
effect: a bare, half-built frame left on screen (created + shown
before the crash, backdrop shape applied but never colored, title bar/
content/borders/resize never added since the rest of `Create()` never
ran) - exactly a flat white box, frozen, because nothing ever finishes
constructing or updating it, while the module's own `.Win` reference
needed to even find/reposition it stayed nil.

Fixed in `UI/Skin.lua`: `Init()` now always sets the hardcoded
"Modern Dark" default directly (no `AzerothAtlas.db` read attempt at
all), and separately subscribes to `AZEROTHATLAS_INITIALIZE`
(`AzerothAtlas.Core.EventBus`, the same event/mechanism
`SavedVariables.lua` itself uses for this exact timing problem) to
re-apply the user's real saved skin choice once `AzerothAtlas.db`
actually exists. `Set()`/`Update()` also made defensive against
`AzerothAtlas.db` being nil generally, as a second line of defense.

**How to apply**: [[project_alchemy_gps]] - `AzerothAtlas.db` is NOT
available at plain file-load time anywhere in this addon - it's only
safe to read/write starting from the `AZEROTHATLAS_INITIALIZE` event
(fired at `PLAYER_LOGIN`, well after every `.xml`'s `<Script>` tags
have already executed) or later. Any future top-level file-load-time
code (an `:Init()` called unconditionally at the bottom of a file, the
same pattern `UI/Skin.lua` already used before this bug) that touches
`AzerothAtlas.db` needs the same guard-or-defer treatment
`MinimapWindow.lua`'s own `OnEnable` and now `UI/Skin.lua` both use -
this is now the SECOND time this exact timing gap has bitten a feature
in this addon (first documented in `MinimapWindow.lua`'s own header
comment), so a third occurrence should be caught by remembering this
note rather than rediscovering it from scratch. Separately: when a fix
doesn't resolve a reported bug, the next step is a live diagnostic
(here, one `/run` one-liner) to re-anchor on fact rather than guessing
a second theory blind - this project's own established pattern from
the GatherMate2 taint-popup saga, applied successfully again here.
Deployed; awaiting live re-confirmation.

#### Build-order step 14, 2026-11-11: Leatrix_Maps' full icon set + a Player Marker category.

Same-day follow-up to step 13's Style tab. User's request: "scrape all
of the leatrix icons... and be able to swap those out, lets get some
alt icons for our player cursor too." Step 13 only ever wired up ONE
Leatrix asset (the `Leatrix_Maps.blp` sprite sheet, staged but never
consumed, over texcoord-carving caution left from the corpse-icon
saga). This step catalogued Leatrix_Maps' real, much larger icon table
(`POIIcons`, `Leatrix_Maps.lua:4055-4070`, consumed at `:4112-4126`) -
mostly zero-asset Blizzard ATLAS strings, plus 4 confirmed texcoord
rectangles into that same sheet - and made all of it swappable.
Several of this addon's own existing icons (`DungeonEntrance`,
`ZoneTransition`, `FlightMaster`, `SpiritHealer`) had explicit "not yet
confirmed live, tell me if it renders blank" comments from their own
build steps - this gives the user a one-click, confirmed-working
alternative for each without needing to guess-and-replace a default
blind.

**`UI/StyleOptions.lua`'s option shape generalized** from "always a
plain texture path" to one of three kinds: `{tex=path}` (unchanged),
`{atlas=name}` (new - a Blizzard atlas string), or `{tex=path,
coords={l,r,t,b}}` (new - a texcoord-cropped sub-region of a sheet).
`GetTex` (returned only a plain string) is gone, replaced by
`GetOption(key)` (resolves to the full option table, usable as a
reference-identity diff-cache key since each category's option tables
are static/reused) and `ApplyIconSpec(tex, spec)` - the one place that
knows how to realize any of the three kinds onto a Texture object
(`SetAtlas(atlas, false)`, or `SetTexture(tex)`+`SetTexCoord(coords)`,
or plain `SetTexture(tex)`+a `SetTexCoord(0,1,0,1)` reset so a texture
object last used for a cropped icon doesn't keep stale coordinates).
`ApplyIcon(tex, key)` wraps both for simple single-value call sites.
Every `MinimapEngine.lua` call site - including the three pre-existing
categories (Trail Arrow, Goto Marker, Quest Turn-In Icon) - now goes
through this instead of the old `GetTex`+`SetTexture` pair, for one
consistent pattern addon-wide.

**Five new Style categories**, every default kept IDENTICAL to the
addon's existing hardcoded icon (nothing changes for anyone who never
opens the Style tab):
- **Dungeon Entrance Icon** (4 options): current key icon, Leatrix's
  `Dungeon`/`Raid` atlases, Leatrix's combined Dungeon/Raid texcoord
  crop (`(0.375,0.5,0.375,0.5)` of the sheet).
- **Zone Transition Icon** (7 options): current map icon, Leatrix's
  `Garr_LevelUpgradeArrow` exit-arrow atlas, Leatrix's Boat-Alliance/
  Boat-Horde/Travel texcoord crops (`(0,0.125,...)`/`(0.125,0.25,...)`/
  `(0.25,0.375,...)`, all at `0.375,0.5` vertically), Leatrix's
  `MagePortalAlliance`/`MagePortalHorde` portal atlases. One swappable
  look applies uniformly to every zone-transition pin regardless of
  real sub-type (border/boat/zeppelin/tram/portal) - differentiating
  per sub-type would need `GuideZoneTransition.lua`'s data to carry a
  sub-type tag through to render time, a real scope step up for a
  purely aesthetic payoff; deliberately not built.
- **Flight Master Icon** (4 options): current tracking icon, Leatrix's
  `TaxiNode_Alliance`/`TaxiNode_Horde`/`TaxiNode_Neutral` atlases.
- **Spirit Healer Icon** (2 options): current resurrection icon,
  Leatrix's `Vehicle-TempleofKotmogu-GreenBall` atlas.
- **Player Marker** (5 options, brand new - the "player cursor"
  request): current `Interface\Minimap\MinimapArrow`, plus 4 new local
  copies of Carbonite's `Gfx/Map/IconPlyr{P,F,G,Z}.tga`. Disclosed to
  the user in-plan: these were built for Carbonite's OTHER-player
  social/Spy-tracking feature (P=plain, F=marked-foe, G=marked-pal,
  Z=generic zone-presence), not originally for the local player's own
  marker - reused here purely as alternate dot shapes, labeled by
  their Carbonite origin rather than a claimed color since the swatch
  preview itself shows the real look. Their combat-tinted "C" siblings
  were deliberately left out - that's a dynamic combat-state tint, not
  a static style pick, and would be confusing relabeled as one. No
  hearthstone/home icon exists anywhere in Leatrix_Maps (checked both
  its files) and no Mailbox/Innkeeper/Banker/GuardFlag alternative
  exists either - those stay exactly as they were.

**`Map/MinimapEngine.lua`**: `RefreshServiceIcons`'s loop now resolves
`DungeonEntrance`/`ZoneTransition`/`SpiritHealer` (a new
`STYLE_BACKED_KINDS` set) and the separate `FlightMaster`/`GuardFlag`
branches through `StyleOptions:GetOption`, caching the resolved option
table itself onto each point (`pt.iconSpec`, replacing the old flat
`pt.tex` string) so `UpdateServiceIcons`'/`UpdateQuestIcons`' existing
diff-cache can keep comparing by simple `~=`, just against a table
reference instead of a string. `UpdatePlayerMarker`'s one-time-set
guard (`if not frm.texture:GetTexture()`) now resolves through
`ApplyIcon(frm.texture, "PlayerMarker")` - confirmed
`:GetTexture()` still correctly reports "already set" even when the
live choice is an atlas, since `SetAtlas` populates the same underlying
texture field. `ApplyStyleChange(key)` gained a `PlayerMarker` branch
(re-applies directly to `self.PlyrFrm.texture`, same immediate-force
treatment as TrailArrow/GotoMarker already had) and a shared branch for
`DungeonEntrance`/`ZoneTransition`/`FlightMaster`/`SpiritHealer` (just
re-runs `RefreshServiceIcons()`+`UpdateServiceIcons()`, the same cheap
treatment `QuestIcon` already used).

**`Settings/SettingsWindow.lua`**: the per-category row loop was
already fully generic over `StyleOptions.Categories` - the 5 new
categories needed zero new loop code, they just appear as new rows.
Only `buildCategoryRow`'s swatch-preview rendering changed: instead of
re-deriving the atlas-vs-texcoord-vs-plain branching a second time, it
now calls the exact same `StyleOptions:ApplyIconSpec` the live icons
use, since `buildTextureItems` already passes an option's `tex`/
`atlas`/`coords` straight through into the `item` it builds - one
rendering path for both the live icon and its settings-panel preview.

**Assets**: `Gfx/Staged/Leatrix_Maps.blp` promoted to `Gfx/Map/
Leatrix_Maps.blp` (it has a real consumer now, no longer idle) plus
4 new local copies, `Gfx/Map/IconPlyr{P,F,G,Z}.tga` (from
`Carbonite/Gfx/Map/`). No other new binary assets - every other new
option is a zero-copy atlas string.

Deployed to the live mirror, brace/bracket-balance checked on every
edited file (no Lua interpreter available in this environment, so
checked with a purpose-built Python block/bracket balancer instead of
`luac`). Not yet live-tested - see `Docs/Testing/Phase10-StyleTab.md`'s
extended checklist.

**How to apply**: a `StyleOptions` option/consumer pattern like this
generalizes cleanly to "any swappable icon with more than one real
asset kind" - the win here was centralizing the atlas/texcoord/texture
branching in exactly one function (`ApplyIconSpec`) and having every
consumer, including a totally different file's preview rendering, call
through it rather than re-deriving the same three-way branch per call
site.

#### Build-order step 15, 2026-11-11: Mailbox's "black box" icon, and missing Auctioneer icons.

Same-day follow-up. User: "on the actual [map] the mail icon has a
black box and background with a border can we get rid of that and
just have the free icon, also we are missing icons on the map for
auctioneers."

**Mailbox fix**: re-examined the original 2026-11-10 diagnosis that
led to Mailbox using `Interface\Icons\INV_Letter_15` (a flat Blizzard
inventory-item icon). That family has NO alpha transparency at all -
it's always a painted opaque square - so on the map it reads exactly
as described: a solid box with a dark background and a visible edge,
not a free-floating pin, unlike every other category rendered through
the real `Interface\Minimap\TRACKING\...` pin family (Innkeeper/Banker,
both already confirmed working). Re-reading that original diagnosis:
the path actually tried and found broken was
`Interface\Minimap\TrackingIcons\Mailbox` (an older/different
"TrackingIcons" folder, not "TRACKING"), and the broken asset cited
alongside it - `MiniMap-MailIcon` - is a completely unrelated Blizzard
asset (the "you have new mail" minimap-border notification icon, not a
map-tracking pin), which just happened to share the word "mail." The
real modern tracking-pin path, `Interface\Minimap\TRACKING\Mailbox`,
was never actually tried, despite Innkeeper/Banker already proving
that exact family works fine here. Switched to it.

**Auctioneer icons, entirely new**: there had never been a
`SERVICE_ICON_TEX`/`GuideData` entry for this kind at all - confirmed
by grep, not an oversight in an existing branch. `Carbonite/Data/
camelot/Guides/Auctioneer.lua` exists and is the identical shape to
the already-ported Mailbox/Innkeeper/Banker guide files (`Nx.GuideData[
...]`, packed `fac,x,y` strings keyed by zone mapID) - a pure drop-in
port, same as Banker's own step-9l port. New `Map/Data/
GuideAuctioneer.lua`, registered in `Map/Map.xml` alongside the other
Guide data files; `SERVICE_ICON_TEX`/`SERVICE_ICON_LABEL` gained an
`Auctioneer` entry using the same `Interface\Minimap\TRACKING\
Auctioneer` family; `Map/FilterMenu.lua`'s `FILTERS` list gained an
"Auctioneers" row. No new code needed in `RefreshServiceIcons`/
`UpdateServiceIcons`/`SetFilterOn` - `MinimapEngine` and `AzerothAtlas.
Map` are literally the same table (`local MinimapEngine = AzerothAtlas.
Map or {}`), so a new `Map.GuideData["Auctioneer"]` key is immediately
visible as `self.GuideData["Auctioneer"]` with zero extra wiring, and
every other involved function is already fully generic over whatever
keys exist in `SERVICE_ICON_TEX`/`FILTERS`.

Deployed to the live mirror, brace/bracket-balance checked, `Map.xml`
confirmed well-formed. Not yet live-tested - see `Docs/Testing/
Phase9-IconsAndUI.md`'s two new entries.

**How to apply**: [[project_alchemy_gps]] - when re-diagnosing an old
"texture X is broken" conclusion, check whether the ORIGINAL broken
path and the asset actually confirmed-broken in that session's own
evidence are really the same thing - this project has now hit two
unrelated Blizzard assets sharing a word ("mail") getting conflated
into one wrong conclusion that shipped a worse fallback than the real
fix (a confirmed-working sibling family, Innkeeper/Banker's own
`Interface\Minimap\TRACKING\...`, that nobody had actually tried for
Mailbox itself). Separately: a flat `Interface\Icons\...` item-icon
path is a reasonable LAST-RESORT fallback when nothing else is
confirmed to exist (as DungeonEntrance/ZoneTransition/SpiritHealer
still are), but it always looks visibly boxy/opaque against pin-style
art - worth remembering as a known cosmetic tradeoff of that fallback
family, not a new surprise if another one of those three gets the same
complaint later (all three already have real Leatrix_Maps atlas
alternatives in the Style tab from build-order step 14, so that's the
immediate next step if so, not another guess).

### Build-order step 16, 2026-11-11: gathering-node duplicates fixed, active-node detection research started

User's request (verbatim): "some nodes are rendering twice so can you
do a check like maybe check for a node of the same type within 5-10
yards and decide which one to keep I am guessing there are 2 node
entries from wowhead that are slightly off of each other, maybe
compare it to gathermadte2 data if we have a hard table we can just
figure out which ones to exclude from our table, then issue 2... we
need to be able to show on the map if a harvest node is actually
active... take a look at farm hud."

**Issue 1 - duplicate nodes, fixed.** The user's guess was right in
substance, slightly off in detail: there's no separate GatherMate2
table to diff against any more - `Map/Data/Gather{Herb,Mining,Fish,
Treasure}.lua` already ARE the hard GatherMate2-sourced table (a
static port of Carbonite's own `Gathermate2_Data` "camelot" pack, see
this file's own build-order step 9e entry above). That pack is itself
built from crowd-sourced Wowhead spawn reports, which don't always
land on the exact same coordinate for what's physically one node - so
the duplication the user saw is most likely baked into the shipped
data itself, not an addon-side merge bug.

Fixed at render time, not by hand-editing/deleting rows from the
static tables (`MinimapEngine.lua`'s `CollectGatherZoneNodes`, inside
`RefreshGatherIcons`'s per-zone rebuild): every node is now bucketed by
species (`nodeID`) first, then within each species bucket, any point
landing within `GATHER_DEDUPE_YARDS` (7, the middle of the user's own
suggested 5-10 yard range) of one already kept is dropped. Bucketing by
species first keeps this cheap even in a zone with 800+ total entries
(Barrens herb data alone is 857) - two different species can never be
"the same node," so there's no reason to ever compare across species.
Which of a close pair survives isn't deterministic (`pairs()` iteration
order isn't guaranteed stable) - accepted, since anything this close
together is visually indistinguishable on the map anyway; the actual
bug is "two icons where there should be one," not which exact
coordinate wins. Render-time fix (not editing the data) means it stays
correct automatically if this data is ever re-ported/updated, and the
threshold is trivially tunable in one place if 7 yards turns out wrong
in practice.

**Issue 2 - active-node detection, NOT implemented yet, research
groundwork only.** Read FarmHud's real source (`R:\addons\FarmHud\`,
also installed live) before guessing anything: it does **not** do any
independent live-node detection. Per its own `.toc` description
("Turns your minimap into a hud for gathering resources!") and
confirmed in `FarmHud.lua`, it's a minimap-reskin addon - it reparents
and enlarges the REAL native Blizzard `Minimap` frame to fill its own
HUD (plus reparents GatherMate2's pins onto it). Its "active node"
accuracy is a free side effect of still being the literal native
Minimap: Blizzard itself only ever draws a resource blip there when a
node is actually present and in range - FarmHud isn't adding any
detection logic on top of that, it's just making the native blips
bigger and easier to see.

This doesn't transfer directly - AzerothAtlas draws its own separate
custom map window from a static database, it isn't the native Minimap.
But this *is* useful: it confirms the only real ground-truth "is a node
here right now" signal available is the native Minimap's own blip
rendering - the exact same thing this project's own earlier research
(cited in `MinimapEngine.lua`'s gathering-icon header, build-order step
9e/9f era) already went looking for and gave up on, after
`C_VignetteInfo.GetVignettes()` returned 0 and a raw dump of
`Minimap:GetRegions()` returned ~290 entries called "too noisy to
isolate" - but that dump was never actually filtered or grouped by
anything, just eyeballed and abandoned.

Added one read-only diagnostic, not the feature itself:
`/aatlas scanblips` (new slash command, registered from
`MinimapEngine.lua` via `Core/SlashCommands.lua`'s existing `/aatlas`
registry) dumps every distinct texture/atlas path currently present on
the real `Minimap`, grouped with a count, loudest first - a genuinely
different look than the old one-by-one dump. Classic/Wrath-era clients
(this server's interface version matches that family per
`GatherMate2_Data`'s own `## Interface: 16001`) draw minimap blips as
plain Texture regions cropped from one shared sheet
(`Interface\Minimap\ObjectIconsAtlas`) via `SetTexCoord` rather than
individual files - if that path shows up with a small, stable count,
that's the likely real signal, but this is a hypothesis to check live,
not a confirmed fact. See `Docs/Testing/Phase9-IconsAndUI.md`'s new
entry for the exact before/after comparison the user needs to run (on
top of a visibly-active node vs. well away from any node) and report
back before any further implementation.

**How to apply**: [[project_alchemy_gps]] - this project's "live data
source comparison" ideas (user's own instinct here) are usually a
signal something upstream already did the merge; check whether a
proposed second data source has already been folded into the first one
before assuming a diff is needed. For "is X actually present right
now" questions specifically, this project has now twice independently
concluded the native client doesn't expose a clean API for it
(`C_VignetteInfo`, and now confirmed FarmHud doesn't either) - the only
way in is reading the real Minimap's own blip rendering, which needs a
live, in-game, grouped-dump comparison before writing any detection
code, not another blind guess.

#### Step 16 follow-up, same day: `scanblips` result explained, pivoted to a diff-based child-frame scan

First live run of `/aatlas scanblips` came back `regions=0, children=493`
(then `499` moments later), `Minimap:IsShown()=true IsVisible()=false`,
identical both standing on a node and away from one. Rather than
chasing the `IsVisible()=false` angle (this addon's "Hide Blizzard
minimap" default hiding `MinimapCluster`, a `Minimap` ancestor) that
result has a simpler, complete explanation: `scanblips` only ever
looked at `Minimap:GetRegions()` (direct Texture/FontString/Line
children), and on this client, minimap blips plainly aren't raw
Texture regions at all - if they were, they'd have shown up as
`regions > 0` regardless of visibility. They're child **Frames**,
which is exactly what the large `children` count is. This also fully
vindicates this file's own much-older "~290 children, too noisy"
finding (cited just above) - that WAS the right place to look, it was
just abandoned one step too early, before trying to filter or diff it.

A flat dump of ~500 children would still mostly be noise (quest POIs,
group member dots, any other installed addon's own minimap
decoration) that doesn't change based on where the player is standing.
Added `/aatlas diffblips` instead: `/aatlas diffblips start` (run once, away
from any node) snapshots the current child-frame set by object
identity (the frame itself as a table key, since most of these are
anonymous pooled frames with no `GetName()`); `/aatlas diffblips` (no
argument) compares the live set against that snapshot and reports
exactly which frames were added/removed, each described by name (if
any) plus any texture/atlas found one level inside it (a blip frame's
actual icon is typically a nested texture, not on the frame itself).
This cancels out all the "always there" noise automatically - only
whatever appears/disappears because the player walked to a specific
spot should show up in the diff. See `Docs/Testing/Phase9-IconsAndUI.md`'s
updated entry for the exact run order to give the user.

**How to apply**: [[project_alchemy_gps]] - `IsVisible()=false` with a
large nonzero `GetChildren()` count on the same frame is itself useful
evidence that child/pin creation on this client does NOT depend on the
frame's own visibility chain - worth remembering if a future "does X
still update while hidden" question comes up elsewhere in this addon
(e.g. the native-hide feature generally). Also: when a diagnostic
command returns a surprising flat number (zero, or suspiciously
round), explain THAT result fully before reaching for an unrelated
theory (hide state) that happened to also be plausible - the real
cause here was simpler (wrong API for this client's blip
implementation) and sitting in this same file's own prior comment the
whole time.

#### Step 16, final round same day: live-tested, confirmed dead end for Minimap-scanning

Two more live rounds, each ruling out a specific confound before
reaching a real conclusion:

**Round 1 (everything enabled)**: `/aatlas diffblips` came back 19 added
(all later 16, re-tested), 2 removed. The 2 removed were plainly the
Minimap's own zoom in/out buttons churning (named by their own atlas
strings - unrelated noise). The 16-19 added all shared the exact same
20x20 size and the exact same numeric texture ID, and their offsets
from Minimap's center traced a near-continuous line ending at exactly
`(0,0)` (Minimap's center is always the player's own position). That
shape - identical small icons strung out along a line ending at the
player - is the signature of a movement **trail/breadcrumb path**, not
a static marker sitting on one node. The user had Questie and
Platynator both installed and active, either of which commonly draws
exactly this kind of route trail on the minimap; the player was
actively moving ("running to node") during capture, so this was almost
certainly that, not a node signal.

**Round 2 (controlled test - every addon disabled except AzerothAtlas
itself, confirmed via screenshot)**: `/aatlas diffblips start` taken
standing still reported only **4 total Minimap children** (down from
~500 with everything enabled - confirming the ~500 figure really was
nearly all OTHER addons' own reparented buttons/decoration, not
anything native). Walking to and standing directly on top of a
visibly-present node (confirmed in the same screenshot, player
standing on a visible flowering plant) and running `/aatlas diffblips`
again: **0 added, 0 removed**, even right on top of it.

**Conclusion: this is a confirmed dead end, not an inconclusive
result.** With every other addon's influence eliminated and the
trail-confound eliminated, there is still no Lua-reachable object on
`Minimap` corresponding to a resource node - no region, no child frame,
nothing, standing right on top of one. Combined with this project's
two earlier negative findings (`C_VignetteInfo.GetVignettes()` returns
0; FarmHud/GatherMate2/Carbonite all confirmed to do zero independent
detection of their own), the most likely explanation is that this
client renders resource-node blips as part of the native minimap's own
internal compositing (the same way terrain and fog-of-war render) -
genuinely invisible and unreachable to addon Lua code, not merely hard
to filter. **Do not re-attempt a Minimap-scanning approach to this
problem in a future session** without new evidence changing this
conclusion - three independent angles (vignettes, regions, children)
have now all come back empty under a controlled test.

**What IS still available, not yet pursued**: a different framing of
"activity" - not "is a node here right now" (confirmed unreachable) but
"was this specific known node just harvested" (a node the player
interacts with always disappears from the 3D world and respawns later
- a real, addon-detectable EVENT, via `UNIT_SPELLCAST_SUCCEEDED` for
the Herbalism/Mining gather spell or `CHAT_MSG_LOOT`, the same kind of
signal GatherMate2 itself uses to log new node positions). That would
let this addon mark the nearest known DB point as "recently depleted"
and dim/hide it for an estimated respawn window - a materially
different, achievable feature, not the one originally asked for.
**User declined this substitute** when offered (asked directly, same
day) - the existing proximity-dimming approximation stays as the final
word on "activity" for gathering nodes. Issue 2 is CLOSED, not merely
paused - don't re-propose depletion-tracking unprompted in a future
session.

**How to apply**: [[project_alchemy_gps]] - when ALL independent
investigation angles into a single client-side question come back
empty under a controlled test (not just "didn't find it" but "found
nothing even in the simplest, cleanest, most favorable condition"),
treat that as a real answer, not a prompt to keep inventing new
angles. The honest next move is reporting the dead end plainly and
asking whether a genuinely different, adjacent feature (here: depletion-
tracking instead of live-presence) is worth pursuing instead - not
silently downgrading scope or quietly letting the request drop.

### Build-order step 17, 2026-11-11: surfacing native blips by reviving a scoped-down live-widget patch

Direct follow-up, same day. User supplied outside research (FarmHud's
own `.toc`/GitHub) proposing a different angle entirely: since the
native blips can't be READ (step 16's confirmed dead end), show them
by putting the real `Minimap` widget itself inside this addon's own
window, the way FarmHud does.

**Correction to that research, verified by reading FarmHud's actual
source (`R:\addons\FarmHud\FarmHud.lua`)**: it does NOT isolate blips
from terrain via an alpha/mask trick - `UpdateMapAlpha`
(`FarmHud.lua:218-231`) sets the WHOLE `Minimap` frame's alpha
uniformly, terrain and blips together; there's no known way to fade
one without the other, since they're the same native rendering.
FarmHud's real technique is simpler: `MinimapMT.SetParent(Minimap,
FarmHud)` (`:728`), anchored to fill its HUD, `EnableMouse(Minimap,
false)` (`:739`) for click-through, native zoom forced to 0 while
visible (`:1072`). Terrain always comes along with the blips - the win
is just "the real widget, now bigger/positioned where I want it."

**Important prior art, found via `git log` before writing anything
new**: this addon already built almost exactly this. An earlier "Mode:
Live" design (commit history around `4076ed8`, "Remove Mode:Live") had
reparented the real `Minimap` as a small always-on low-alpha accent
blended into the custom map window - then removed it entirely on
suspicion it caused a recurring "blocked from an action only available
to the Blizzard UI" taint popup. The removal commit says plainly that
removing it was live-tested and did **not** fix the popup (which
persisted even with GatherMate2 fully disabled, now blaming AzerothAtlas
itself) - so Mode:Live was specifically tested and isn't confirmed to
be the cause, just a prior suspect. The archived code (`git show
4076ed8^:Map/MinimapEngine.lua`) already guarded every `Minimap`-
touching call with `InCombatLockdown()`, deferred via a pending flag
retried from `Update()` - real, working, already-tested safety logic,
not something that needed redoing.

**What shipped, after a plan the user approved**: a scoped-down
revival, per the user's own explicit direction - gate it behind the
player's gathering-tracking buff (Find Herbs/Find Minerals/Find Fish)
instead of the whole time the map window is open, so the protected-
frame work only ever runs while actually gathering. Detection method
confirmed via a real, already-installed, already-working addon on this
exact server (`GatherMate2/Constants.lua:806-810`, `Display.lua:325-
335`) - `C_Minimap.GetNumTrackingTypes()`/`GetTrackingInfo(id)`
(`.name`/`.active`) matched against `C_Spell.GetSpellName(id)` for
spell IDs 2383/2580/43308 - not a guess, the exact mechanism that addon
already uses successfully here. Checked on a cheap 1s poll from
`Update()` rather than a new event-frame registration (this file had
no event plumbing of its own; a poll this infrequent matches the
quest-icon 2s/gather-icon 0.1s throttles already there).

`Map/MinimapEngine.lua`: new `ShowLiveBlips`/`HideLiveBlips` (bodies
lifted near-verbatim from the archived `ApplyTakeOwnership`/
`ReleaseOwnership`), restored `ClipMMW`/`PositionOwnedMinimap`/
`MinimapSetScale`/`MinimapUpdateMask`/`MinimapSyncLayer`/
`MinimapIsHostVisible`/`MinimapSyncVisibility`/`MinimapDetachFrms`
verbatim from the same archive, a new `UpdateLiveBlips` (the archive's
own inline per-tick fit/position/zoom-kick block, extracted into its
own method), and `IsGatherTrackingActive`. Current `TakeOwnership` was
NOT touched or restored wholesale - it already does all the per-window
pool setup (tile/player-marker/service/quest/gather pools, drag-to-pan
wiring) that was tangled into the same-named function in the archive;
duplicating that would have conflicted. Two things deliberately
dropped, not ported back: the archive's custom transparent POI-arrow
texture (`Gfx/Map/32Transparent` - deleted along with the rest of
Mode:Live, and its branch was provably unreachable anyway, see
`MinimapUpdateMask`'s own comment), and the archive's Ctrl/Alt
"see-through" alpha levels (that was for a cosmetic blend - this
revival's whole point is seeing blips clearly, so it's always full
alpha). While owned, the on-screen native minimap would otherwise go
empty (it's a single widget, not copied) - `ShowLiveBlips` forces
`NativeMinimapHide` on for the duration and `HideLiveBlips` restores
whatever it was, same as the archive did.

**Not yet live-tested - this needs the user's own test, in this
order, not static analysis**: (1) does the old taint/"blocked from an
action" popup reappear (toggling tracking on/off, opening/closing the
map window, entering/leaving combat while active) - if so, stop
immediately and report exactly what reproduces it, this is a cleaner
single-variable test than the original investigation ever got; (2) do
native resource-node blips actually become visible inside the patch
once a known-active node is in range, and does the patch line up/track
correctly as the player moves and the window pans/zooms.

**How to apply**: [[project_alchemy_gps]] - when outside research about
a known addon makes a specific factual claim (here: "alpha/mask
isolates blips from terrain"), verify it against that addon's own real
source before acting on it, the same discipline this project already
applies to its own prior conclusions - the claim was wrong in a way
that would have produced a confusing bug (set alpha low to hide
terrain, blips vanish too) if taken on faith. Separately: before
reviving ANY previously-removed code in this project, `git log`/`git
show` it first - this project's history is full of deliberate removals
with real reasons, and the removal commit itself often already
contains the live-test evidence needed to judge whether reviving it is
safe (here: "removal was tested, didn't fix the thing it was blamed
for" - a materially different risk posture than "removed and never
re-examined").

### Build-order step 17, live-tested follow-up, same day: zoom sync, the native zoom-in limit, and cleanup

First live test came back fast: no taint popup (clean through toggling
tracking, opening/closing the map, combat in/out), and the native
blip DID render - but didn't line up with this engine's own
background, and looked wrong zoomed in (its own terrain texture
floating on top, player-facing arrow visible).

**Root cause, found from the user's own debug-overlay numbers**:
Blizzard's Minimap zoom is a discrete LEVEL (an index into
`GetZoomLevels()`), which determines how many real-world YARDS the
widget shows - independent of its pixel size. Resizing the widget to
"fill the window" (this step's first pass) changed how big it looked
without changing what distance it represented, so it could never
align with this engine's own ScaleDraw-driven background.

**Fix**: `ResolveLiveBlipFit` (new) reads the widget's real current
view radius via `C_Minimap.GetViewRadius()` (confirmed available the
same way `C_Minimap.GetTrackingInfo`/`C_VignetteInfo` etc. already
were this session - with a fallback table ported from GatherMate2's
own bundled `HereBeDragons-Pins-2.0.lua:66-83` for safety) and
searches the widget's real zoom levels for the one whose resulting
yards-per-pixel matches this engine's own scale
(`self.ScaleDraw / YARDS_PER_WORLDUNIT`) while still fitting the
window - picking the largest (most context) that fits. Only re-
searches when `self.ScaleDraw` actually changes, not every tick.
**Confirmed live**: the blip now lines up with this engine's own drawn
node icon at matching zoom.

**Confirmed hard limit, also from the user's own live numbers**:
zooming the custom window in close enough, the search runs out of
levels (`Zoom: 5/6` - already the most zoomed-in Blizzard offers) and
that level's own fixed view radius (~133 yards outdoor) still doesn't
fit the window at that scale - `ResolveLiveBlipFit` falls back to the
closest-available (still too big) size, `ClipMMW`'s own fit-check
correctly fails, and the widget hides (`ZoomType: 0`, confirmed in the
user's own debug overlay). This is a REAL ceiling, not a bug: Blizzard
's own minimap cannot represent less than its own most-zoomed-in
level's fixed real-world radius, regardless of pixel size - there is
no further level to search. A true fix (oversizing the widget past the
window's bounds and clipping the overflow via `SetClipsChildren`,
rather than resizing it to fit) is possible in principle but adds a
new, nontested mechanism for a corner case that only bites at very
tight custom-zoom levels - not attempted this session; flagged as a
possible future follow-up, not a bug to fix blindly.

**Cleanup, both explicit user asks once alignment was confirmed
working**: (1) the native player-facing arrow (misread as a quest-
pointer in testing - a fair read, it's a plain gray arrow that rotates
with facing) was Blizzard's own, restored by this engine's own
`MinimapUpdateMask` - blanked via `SetPlayerTexture("")` (the standard
trick other minimap-replacement addons use) since this engine already
draws its own player marker in the same spot, making the native one
pure redundant clutter, not something we needed to identify or isolate
first. (2) "remove the blizz texture" - full removal isn't possible
(same confirmed fact that makes blips unreadable: terrain and blips
are one baked render, no known way to fade one without the other), so
the widget is now dimmed (`LIVE_BLIP_ALPHA = 0.55`, a first-guess
tunable) rather than fully opaque or fully hidden - terrain reads as a
faint backdrop, the blip (small, bright) still shows through.

**Not yet live-tested**: the dimmed alpha and blanked arrow (both
shipped right after the zoom-sync confirmation, in the same pass).

**How to apply**: [[project_alchemy_gps]] - when a live test surfaces
a numeric mismatch (here: blip offset from the drawn icon), check
whether the debug overlay already being used for OTHER features (Pan/
Zoom, World/Position) can be extended to show the new feature's own
internal state too, rather than adding print-spam - the user was
already watching that exact panel and could read the new values
immediately without being told where to look.

### Build-order step 17, second live-tested follow-up, same day: a third-party addon button was riding along

Next test pass: quest arrow confirmed gone. Two new things reported -
(1) "one addon icon shows briefly in the bottom left corner" of the
patch while zooming, (2) with the widget now dimmed (`LIVE_BLIP_ALPHA`),
what looked like terrain looked "mostly opaque", or if it was actually
gone, left "a shadowed box" visible behind it.

**Diagnosis**: several addons already running this same session
announce themselves in chat as exactly the kind of addon that places a
small button ON the minimap (Titan Panel, Dungeon Journal, Lore
Forever - all common LibDBIcon-style minimap buttons). That style of
button parents itself as a TRUE CHILD of the real `Minimap` and
recalculates its own position from Minimap's current size/shape.
Reparenting and resizing `Minimap` for the live-blip patch drags any
such button along with it - showing up (and its own background panel,
likely the "shadowed box") inside this window's patch instead of its
normal spot, moving as the patch resizes during zoom. This is NOT the
same thing as the native blips (confirmed baked into unreachable C-
side rendering) - a third-party addon's own button is a plain,
unprotected Lua frame, so hiding it is simple and safe.

**Fix**: `ShowLiveBlips` now snapshots and hides every currently-shown
child of `Minimap` before taking it over, `HideLiveBlips` shows them
all back. One-time hide per ownership cycle (when tracking turns on),
not a continuous per-tick re-check - if some addon re-shows its own
button later while tracking stays on, it could reappear; not expected
to be common, but if it recurs this would need to become a per-tick
scan instead.

**Not yet live-tested**: this specific fix.

**How to apply**: [[project_alchemy_gps]] - when reparenting/resizing
a real, live Blizzard frame (not a copy), remember OTHER addons may
already treat that exact frame as a stable anchor (minimap buttons are
the classic case) - check `GetChildren()` for third-party passengers,
not just for the thing you're trying to read/manipulate yourself.

### Build-order step 17, third live-tested follow-up, same day: the one-time hide wasn't enough

Confirmed live - both issues still occurred after the previous fix.
Two gaps in that attempt: (1) it only checked DIRECT children of
`Minimap`, but the passenger button is most likely nested one level
deeper inside its own button frame; (2) it only ran once, at the
moment tracking turned on, but several minimap-button libraries keep
an ongoing `OnUpdate` that re-shows/repositions their own button
(that's how they support being dragged around a minimap's edge) -
which would undo a one-time `Hide()` almost immediately.

Fixed both: `HideMinimapPassengers` (new) recurses into every
descendant of `Minimap`, not just direct children - safe to do
unconditionally, since this session's own earlier fully-isolated
testing already confirmed Blizzard's native Minimap has zero Lua-
visible children of its own, so anything found with other addons
enabled is always a third-party frame. It's now also called
repeatedly from `UpdateLiveBlips` on a cheap 0.5s throttle (not every
tick), not just once from `ShowLiveBlips`, so a button that re-shows
itself mid-session gets caught again quickly instead of staying
visible until the next full show/hide cycle.

**Not yet live-tested**: this fix.

**How to apply**: [[project_alchemy_gps]] - a "hide it once" fix for
something another addon actively maintains (shows/repositions on its
own schedule) needs to re-assert itself on a throttle, not just run
once at the state transition - the first attempt at this exact fix
assumed a one-time hide would stick, and live testing proved it
doesn't for this class of addon behavior.

### Build-order step 17, fourth live-tested follow-up, same day: regions, not just frames

Confirmed live - the flashing icon is gone (previous fix worked), but
a faint dark square stayed behind in its place. Gap: `GetChildren()`
only returns Frame-type children - a plain decorative background
texture parented straight onto a frame with no frame of its own
wrapping it (common for a simple button backdrop) is invisible to that
call and needs `GetRegions()` instead. `HideMinimapPassengers` now
hides shown regions at every level it walks, not just frames - same
safety reasoning as before (confirmed earlier this session Blizzard's
own Minimap has zero Lua-visible regions of its own in isolation, so
anything found with other addons enabled is third-party).

**Not yet live-tested**: this fix.

**How to apply**: [[project_alchemy_gps]] - when walking a frame tree
to find "anything another addon attached here," remember Frames and
Regions (Texture/FontString/Line) are separate APIs
(`GetChildren()` vs `GetRegions()`) - a walk that only checks one will
silently miss bare decorative textures that aren't wrapped in their
own frame.

### Build-order step 17, fifth follow-up, same day: stopped guessing, added a diagnostic instead

Confirmed live again - the dark square is STILL there after the
regions fix, faint. Two blind guesses in a row (frames, then regions)
both reduced but didn't fully solve it, and each cycle costs a live-
test round-trip. Rather than guess a third time, added `/aatlas
mmpassengers` - dumps every frame AND region under the live Minimap
patch right now, each one's own description (name/size/offset/nested
texture, reusing the existing `DescribeMinimapChild` from the step-16
research), whether it's currently shown, and whether this engine's own
hide pass already caught it. Next step is running this live and
reading the actual answer instead of inferring it from a screenshot.

**How to apply**: [[project_alchemy_gps]] - after two guess-and-check
fixes for the same visual report both come back "still there," switch
to a diagnostic dump instead of a third guess - this project already
had the exact describe/recurse logic built (step 16's
`DescribeMinimapChild`) and reusing it here cost almost nothing.

### Build-order step 17, oversize+clip: the native zoom ceiling, solved

User confirmed the ceiling (dot vanishing when zoomed in close to a
node) reproduces in real play, not just in debug numbers, and asked
for the real fix rather than leaving it as a known limit - committed
the revival work so far first (`0b0c927`) as a save point before
attempting it, since this touches protected-frame parenting again.

**Fix**: a new dedicated frame, `self.MMClip` (plain `CreateFrame`,
parented to `UIParent` - NOT the movable map window itself, same
reason the archive avoided making `Minimap` a true descendant of that
window: drag/resize conflicts), sized to the map window's content area
via `SetAllPoints(self.Frm)` (a live anchor - tracks the window
continuously, no per-tick math needed) with `SetClipsChildren(true)`.
The real `Minimap` widget is now reparented to `MMClip` instead of
directly to `UIParent`. `ClipMMW` no longer hides the widget outright
when its aligned size exceeds the window (`self.MMClipSupported`
gates the old hide-outright check) - it now lets the oversized widget
through at its full, correctly-aligned size, and `MMClip`'s own
clipping crops the overflow down to the window's visible bounds. Past
the ceiling, `ResolveLiveBlipFit`'s existing fallback (already picks
the smallest/most-zoomed-in level when nothing fits) turned out to
already be the least-wasteful choice for this too - no change needed
there.

`SetClipsChildren` is a relatively recent API - guarded behind
`self.MMClipSupported` (checked once, cached), so a client without it
just keeps the original hide-at-the-ceiling behavior instead of
erroring.

**Not yet live-tested**: this fix.

**How to apply**: [[project_alchemy_gps]] - when something needs to be
bigger than its visible container without spilling onto the rest of
the screen, a dedicated clipping frame the addon fully owns (not the
user's own movable window) is the general pattern - reparenting into
someone else's draggable/resizable frame is what caused problems here
before, a purpose-built container sidesteps that entirely.

### Build-order step 17, oversize+clip REVERTED, same day: SetClipsChildren doesn't actually clip on this client

Confirmed live, immediately - `SetClipsChildren` exists as a callable
method on this client but doesn't actually clip anything. The widget
rendered as a huge overlay spanning well past the map window, not
synced to its position or size at all - a glaring regression, worse
than the ceiling it was meant to fix.

**Reverted**: `self.MMClipSupported` is now hardcoded `false` (was
probed via `type(self.MMClip.SetClipsChildren) == "function"`, which
only confirms the method exists, not that it does anything real on
this client) - `ClipMMW` always takes its original hide-outright path
at the ceiling again, same as before this whole follow-up.
`ShowLiveBlips` no longer creates/reparents into the `MMClip`
container at all; `mm:SetParent(UIParent)` directly, like before.

The native zoom ceiling (dot vanishes when zoomed in very close to a
node) is back to being a known, accepted limit - not solvable through
this particular API on this client. Left `MMClipSupported` as a flag
(not deleted) in case a future client build implements this for real,
rather than ripping the branching back out.

**User also clarified, re: the separate faint-texture issue (still
open, `/aatlas mmpassengers` output still pending)**: confirmed it IS an
actual texture with visible detail, not a flat alpha-dimmed color box
- rules out a plain single-color backdrop panel as the culprit,
consistent with it being either real (dimmed) Minimap terrain peeking
through at an edge, or a third-party addon's own textured background,
not yet distinguished.

**How to apply**: [[project_alchemy_gps]] - `type(obj.Method) ==
"function"` only proves an API exists on the client, never that it
does what its name/Blizzard's current-retail documentation implies -
this server's client build may predate or diverge from the behavior
assumed. A capability probe needs a real behavioral check (or a live
test) when the API is this consequential, not just an existence check.

### Build-order step 17, `/aatlas mmpassengers` follow-up, same day: filtered to shown-only

First run came back with **2045 total descendants** (mostly Questie's
own per-quest pin frames, parented directly onto `Minimap` - a real,
very large passenger set) - all logged unconditionally, which blew
straight past WoW's own chat scrollback before the one `shown:true`
entry that actually matters could be found. Changed the command to
only log entries where `region:IsShown()`/`child:IsShown()` is true -
that's the whole point of the dump (find what's actually visibly
riding along), so nothing is lost by filtering, and the output is
small enough to actually read.

**How to apply**: [[project_alchemy_gps]] - a diagnostic dump is only
as useful as it is readable; on a client with a large, legitimate
passenger population (Questie's per-quest Minimap pins here), an
unconditional walk needs a relevance filter before the user can act on
it, not just before/after the fact.

### Build-order step 17, sixth follow-up, same day: the square wasn't a hide failure, it was a hide-then-re-show race

`/aatlas mmpassengers` (filtered) found the real culprit: a 177x177
anonymous frame at offset 0,0 (roughly the size of the whole patch,
plus two small 17px regions near a corner) - all three already
tracked as `hidden-by-us:true` (we HAD called `:Hide()` on them) but
still reporting `shown:true` at scan time. The 0.5s re-scan throttle
was catching up after the fact, not preventing the re-show in the
first place - whatever addon owns these re-shows itself faster than
twice a second, so there was always a visible window between its
re-show and our next catch-up pass.

**Fix**: `HideMinimapPassengers` now also attaches a one-time
`HookScript("OnShow", ...)` to every Frame-type descendant it ever
walks (tracked in a new `HookedPassengers` weak table, separate from
`hidden` - this needs to persist across ownership cycles, `hidden`
doesn't), so a passenger frame gets re-hidden the instant it tries to
show itself, not up to 0.5s later. Gated on `engine.MMOwn`, checked
fresh every time the hook fires (not captured when the hook was
attached) - so a frame hooked once doesn't stay silenced forever once
gathering-tracking turns back off and the live patch releases it.

**Not fully covered**: the two small 17px regions - `HookScript` only
exists on Frame-type objects, not plain Texture/FontString/Line
regions, so those still rely on the 0.5s throttle. Left alone for
now - the 177x177 frame matches the "faint square"/"shadowed box"
description far better than two icon-sized 17px regions do, so this
is very likely the actual fix; flagged as still-open only if the user
reports those two specifically after this test.

**Not yet live-tested**: this fix.

**How to apply**: [[project_alchemy_gps]] - when a periodic re-assert
keeps "fixing" the same symptom without ever fully curing it, the
passenger is winning a race against the poll interval, not escaping
detection - the fix is reacting to the event that causes the problem
(OnShow), not polling faster. Doesn't extend to objects that can't
carry scripts (plain Regions) - those still need either a tighter
poll or hiding via a scriptable ancestor.

### Build-order step 17, seventh follow-up, same day: the faint square wasn't a passenger at all

User re-ran `/aatlas mmpassengers` right after the OnShow-hook fix and a
fresh `/reload`, with the square confirmed still visible and tied to
tracking being on (ruled out via a direct test: not present with
tracking off) - result: **0 shown out of 1971 descendants.** Every
actual Lua-level passenger was gone, yet the square remained -
meaning it was never a third-party addon frame/region at all; both
prior rounds of HideMinimapPassengers work (recursive hide, regions,
the OnShow hook) were real, correct fixes for a real, separate
problem (the icon and the first square-like reports), just not THIS
one.

**Root cause**: `MinimapUpdateMask` forced the widget's mask texture
to `Interface\Buttons\White8x8` - a fully-white mask, meaning no
crop/transparency anywhere, every pixel of the underlying texture
shown. Blizzard's native minimap source texture is square internally
and normally cropped to a circle by its own round mask; forcing a
fully-uncropped mask reveals whatever's baked into the corners outside
that circle that Blizzard never intended to be visible - the same
class of native, Lua-unreachable rendering step 16 already hit a wall
on trying to read resource-node blips directly.

**Fix**: dropped the square-mask override entirely. `ShowLiveBlips`
already sets a round-ish mask (`TempPortraitAlphaMask`) once before
`MinimapUpdateMask` ever runs - leaving that in place crops the native
content same as normal gameplay does, hiding whatever's in the
corners. **Trade-off, accepted**: the patch is now a circle inside the
square window instead of filling every corner - the user's own stated
priority was killing the texture artifact over maximizing fill.

**Not yet live-tested**: this fix.

**How to apply**: [[project_alchemy_gps]] - a diagnostic that comes
back clean (0 found) is itself the answer, not a dead end: it rules
out an entire category (anything Lua can see or touch) and points
straight at native/baked rendering instead - exactly the category
step 16 already established can't be read OR, it turns out, safely
unmasked past Blizzard's own intended crop.

### Build-order step 17, eighth follow-up, same day: a physical border, not another mask guess

The round mask (previous follow-up) didn't remove the artifact, just
changed its shape - square corners became a thinner ring right at the
circle's own edge, still visible. User, correctly: two targeted guesses
in a row hadn't fully solved it, and asked for it gone outright, by
whatever means, even if something has to give to get there - no more
blind guessing at Blizzard's own internal rendering.

There's no further lever to pull on Blizzard's side: `SetClipsChildren`
is already confirmed non-functional on this client, and `Minimap` is a
special widget type with no `SetTexCoord` to crop its own rendered
content directly - masking is the only tool Lua has over it, and
every mask shape just relocates the same baked edge artifact rather
than removing it.

**Fix**: four solid black strips (`self.MMEdgeCover`), forming a
picture-frame border around the widget, physically covering the ring
regardless of its exact thickness or position - the same "bezel
around a minimap porthole" look other minimap-replacement addons use
for exactly this situation. Parented to `UIParent` (not `mm` -
`HideMinimapPassengers` recursively hides everything under `mm` every
tick, which would have eaten this too), anchored to `mm`'s own edges
(tracks its position with no extra per-tick math) with thickness kept
proportional to `mm`'s current size (`LIVE_BLIP_EDGE_MARGIN = 0.16`,
16% per side - tunable, a single constant), re-synced to one frame
level above `mm`'s own every tick so draw order is guaranteed
regardless of whatever `MinimapSyncLayer` currently has `mm` set to.
Hidden alongside `mm` itself, both in `UpdateLiveBlips`'s not-shown
branch and in `HideLiveBlips` directly (covers the case where
tracking turns off mid-shown, bypassing `UpdateLiveBlips` entirely).

**Trade-off, explicitly accepted by the user**: the visible porthole
is now smaller (loses ~16% off each edge) in exchange for a guaranteed-
clean edge - no more native rendering artifact, regardless of what
exactly Blizzard bakes into that band.

**Not yet live-tested**: this fix. If the margin turns out too
generous (still some content showing better than the artifact
suggests) or not generous enough (artifact peeks past the border),
`LIVE_BLIP_EDGE_MARGIN` is the one number to tune.

**How to apply**: [[project_alchemy_gps]] - when a native rendering
artifact survives two independent mask/mechanism changes, stop trying
to out-guess Blizzard's internals and cover it with something fully
under this addon's own control instead - a border/bezel overlay is
guaranteed to work regardless of the artifact's exact cause, where
another mask or clip attempt is just another guess at a black box.

**Immediate follow-up, same day: reverted.** User's call on sight -
"thats awful, undo that." The solid black border strips are gone
(`self.MMEdgeCover`/`UpdateLiveBlipEdgeCover`/`LIVE_BLIP_EDGE_MARGIN`
all removed, both call sites in `UpdateLiveBlips` and `HideLiveBlips`
pulled back out). State is back to the round-mask version from the
follow-up before it - the ring-shaped edge artifact is present again,
unresolved, pending direction from the user on how they actually want
it handled.

**Cleanup pass, same day**: user's own read on the whole chase - net
result was trading a faint square for a faint circle, livable for now
- and asked for the dead ends' leftover footprint trimmed, since the
oversize+clip and edge-cover reverts had each left their own now-inert
scaffolding behind (reverted in effect, not in bytes). Removed:
`self.MMClipSupported` (hardcoded `false` since the oversize+clip
revert, never read as true again - `ClipMMW` back to its original,
unbranched hide-outright form), the debug overlay's now-meaningless
`ClipSupported` line, the dead `self.MMMaskName = nil` reset in
`HideLiveBlips` (nothing sets that field anymore since the square-mask
revert), and consolidated `MinimapUpdateMask`'s header comment (two
stacked blocks, one of them describing the reverted square-mask
behavior as if still current) into one accurate one. No behavior
change - everything removed was already inert, just still present.

### Build-order step 17, radar sweep, same day: reframing the edge artifact as a design choice

User's own idea, after accepting the ring artifact as a cosmetic
limit: instead of fighting Blizzard's native rendering again, give the
live-blip patch a deliberate radar look - a very light green tint over
the whole circle, plus a thin (1-3px) line sweeping around like a
clock hand with a fading trail behind it - so the edge reads as part
of the design instead of a leftover artifact.

**Implementation** (`UpdateLiveBlipRadar`, called from `UpdateLiveBlips`
and `HideLiveBlips`): a new frame `self.MMRadar`, parented to
`UIParent` like the widget itself - NOT to `mm`, since
`HideMinimapPassengers` recursively hides everything under `mm` every
tick and would eat this too (the same trap the reverted edge-cover
border hit). Anchored CENTER-to-CENTER on `mm`, resized to match `mm`'s
current width each tick (varies with zoom/fit).

- **Tint**: a plain colored texture masked to the same round shape as
  the widget (`CreateMaskTexture` + `AddMaskTexture`, using the
  identical `TempPortraitAlphaMask` path) - texture masking via this
  API is long-standing, stable WoW functionality (unlike the confirmed-
  broken `SetClipsChildren` from the earlier reverted attempt), so no
  capability-probe/fallback concern here. Very low alpha (0.10).
- **Sweep + trail**: no custom gradient art asset exists or could be
  generated in this environment, so the "fading trail" is approximated
  with `LIVE_BLIP_RADAR_SEGMENTS = 14` thin lines at shrinking angular
  offsets behind the leading edge, each a bit more transparent than the
  last (spanning `LIVE_BLIP_RADAR_TRAIL_SPAN_DEGREES = 75` degrees
  total) - a discrete approximation of a continuous gradient wedge,
  not a true shader-based one. Each segment pivots at its own left-
  center point (`SetRotation`'s normalized rotation-center args) and is
  anchored by that same point to the circle's center, so it reads as a
  hand swinging around a fixed pivot. One full revolution every
  ~6.5 seconds (`LIVE_BLIP_RADAR_DEGREES_PER_SEC = 55`).

All five tunable constants (speed, segment count, trail span,
thickness, tint alpha) are plain locals right above the function - the
exact look is easy to adjust without touching the logic.

**Not yet live-tested**: this fix.

**How to apply**: [[project_alchemy_gps]] - when a native rendering
limitation can't be fixed and a cover-up was already rejected as
visually wrong, reframing the artifact as an intentional design
element (rather than hiding or fighting it) is a legitimate third
path - this one came from the user, not a model guess, which is
exactly the kind of call that belongs with them once the technical
options are exhausted.

**Immediate live-tested follow-up, same day: the sweep wasn't
visibly moving.** Root cause: `UpdateLiveBlips` (and the radar update
in turn) only actually runs about every 0.05s - `Update()`'s own `Ttl`
accumulator gates the whole body - but the `elapsed` value threaded
down into the angle math was the raw single-OnUpdate-frame delta
(~0.007-0.02s depending on framerate), not the ~0.05s that actually
passed since the radar last updated. The angle WAS advancing, just at
a small fraction of the intended rate - a full revolution could take
a minute or more at a high framerate, reading as static over a short
glance. **Fix**: `UpdateLiveBlipRadar` now tracks its own wall-clock
delta via `GetTime()` (`self.MMRadarLastTime`), fully decoupled from
`Update()`'s own throttle/elapsed semantics - correct regardless of
framerate. The now-unneeded `elapsed` plumbing through
`UpdateLiveBlips`/its two call sites was simplified back out (the
value is no longer used anywhere in that chain). Also dropped the
sweep line to 1px per request (`LIVE_BLIP_RADAR_LINE_THICKNESS`).

**How to apply**: [[project_alchemy_gps]] - a throttled Update()'s own
per-call `elapsed` parameter is the time since the LAST RAW FRAME, not
since the throttle last actually let work through - any animation
timed off of it (not just position/zoom interpolation, which already
has its own established pattern here) needs either the accumulated
throttle interval or its own independent `GetTime()` delta, never the
raw per-frame value passed through a throttled call.

**Second live-tested follow-up, same day: SetRotation errored on every
tick.** The 3-arg custom-pivot form (`SetRotation(radians,
normalizedX, normalizedY)`) the sweep was written against isn't valid
on this client at all - `bad argument #2 to 'SetRotation' (Usage:
self:SetRotation(radians [, normalizedRotationPoint]))`, spammed once
per segment per tick (1800+ count within a couple minutes), triggering
WoW's own "large number of errors" warning popup. Only the plain
single-argument form is supported here - rotation always pivots around
a texture's own center, no custom pivot point available.

**Fix**: rebuilt the per-segment math around that constraint instead
of fighting it. Each segment's own CENTER is positioned via plain
trigonometry at the midpoint of where it should visually span - half
its length out from the circle's center, toward its current angle
(`offsetX = radius/2 * cos(angleRad)`, same for sin/Y) - then rotated
by that same angle with the default center pivot. The inner end lands
exactly on the circle's center and the outer end exactly on the edge,
with no pivot-point API involved at all. Re-anchored every tick
(`SetPoint("CENTER", radar, "CENTER", offsetX, offsetY)`) alongside the
existing per-tick size/alpha updates.

**How to apply**: [[project_alchemy_gps]] - this client's Texture
`SetRotation` only takes `(radians)`, never a custom normalized pivot
point, confirmed via the real error message (not an assumption carried
over from retail docs) - any future rotate-around-an-off-center-point
need on this client has to be done via positioning math (offset the
anchor by trig, rotate around the texture's own default center), the
same pattern this fix landed on, not the pivot-argument form.

**Third live-tested follow-up, same day: sweep moved correctly but
read as discrete lines, not a trail, and sat on top of this engine's
own markers instead of under them.** Two separate fixes:

1. **Gradient fade**: 14 segments across a 75-degree span meant ~5.4
degrees between each one - wide enough to read as individually
countable lines fanning out, not a fading trail. Tripled to 42
segments over the same span (~1.8 degrees apart) and switched the
per-segment alpha falloff from linear to quadratic
(`LEAD_ALPHA * (1-t)^2`), plus dropped peak alpha from 0.8 to 0.65 -
denser, smoother, and a softer taper instead of a harsh linear cutoff.

2. **Layering - "get all of that under the yellow dots those seem to
be on the bottom"**: root cause, traced through `MinimapSyncLayer`
(MinimapEngine.lua:716) - `mm` (the live patch) is deliberately kept
ABOVE `self.Win.Frm`'s own level so it reads as a true overlay above
the whole map window, by design. But this engine's own markers
(player dot, gather/service/quest icons) are plain children of
`self.Frm`, nested INSIDE that same window - meaning they were always
bounded below `mm`'s elevated level too (their own internal
self.Frm-relative level offsets, e.g. gather icons at
`self.Frm:GetFrameLevel()+4`, don't change which side of that boundary
they're on). This was already true for the dimmed terrain before the
radar existed, just not obviously so at 0.55 alpha - the radar's
opaque sweep made it immediately visible. Fix: new
`RaiseIconsAboveLivePatch`/`RestoreIconsFromLivePatch` pair -
reparents the player marker and every gather/service/quest icon frame
to `UIParent` (the same actual parent `mm`/`MMRadar` use) while the
patch is shown, so a plain frame-level bump against `MMRadar`'s own
level is an unambiguous same-parent sibling comparison, then
reparents them straight back to `self.Frm` the moment the patch drops
(`UpdateLiveBlips`' own shown/else branches, and `HideLiveBlips`
directly for the tracking-gate-off path that never reaches
`UpdateLiveBlips`'s else branch at all). Confirmed via `Update()`'s own
call order (MinimapEngine.lua:4353-4420) that `UpdatePlayerMarker`/
`UpdateServiceIcons`/`UpdateGatherIcons` all run BEFORE the
`UpdateLiveBlips` call each tick, so this override isn't immediately
undone by their own unconditional per-tick level-setting.

**How to apply**: [[project_alchemy_gps]] - frame level numbers are
only directly comparable between frames sharing the same actual
parent; two frames under different parents can't be reliably ordered
by raw `SetFrameLevel()` value alone, no matter how large the offset -
if one subtree needs to float above an unrelated one on this UI,
reparent the piece that needs raising to a shared parent first, don't
just raise its number.

**Immediate live-tested regression from the reparenting fix above,
same day: gather nodes visible from a distance but vanished up
close.** Root cause: `ClipFrameW` positions every one of these icons
via a 3-arg `frm:SetPoint("TOPLEFT", vx1, -vy1 - self.TitleH)` with NO
explicit relativeTo frame - WoW resolves that implicitly against the
icon's OWN PARENT. Reparenting to UIParent (the previous fix) silently
changed what that anchor was relative to: every icon started
positioning against the whole SCREEN's corner instead of the map
window's, which only looked plausible from far away (coincidentally
inside both rectangles) and clearly wrong up close - most points
landing outside `ClipFrameW`'s own bounds check and getting hidden.

**Real fix: don't reparent at all, bump STRATA instead.** Frame strata
is a hard global sort key that ignores parent and level entirely
(unlike frame level, which only compares directly within shared-parent
siblings) - reused the `MINIMAP_STRATA_ABOVE` lookup table
`MinimapSyncLayer` already had (MinimapEngine.lua:75) to give the
player marker and gather/service/quest icon frames one strata tier
above whatever `mm` currently uses, with zero effect on anchoring,
scale inheritance, or `ClipFrameW`'s own positioning math - restored to
`MEDIUM` (their real, confirmed-unchanged-elsewhere default) the
moment the patch drops.

**How to apply**: [[project_alchemy_gps]] - supersedes the "reparent
to compare siblings" note above: reparenting ANY frame this engine
positions via an implicit-parent `SetPoint` (3-arg, no relativeTo) will
silently break its anchoring - confirmed via `ClipFrameW` specifically,
but the same risk applies to any other icon positioned the same way.
Frame STRATA, not reparenting, is the right tool for "draw above an
unrelated subtree" when the frame's existing anchor must stay intact.

**Fourth follow-up, same day: still read as "a bunch of lines," not a
trail, even at 42 segments.** Root cause was geometric, not a segment-
count/alpha-curve problem: these are thin spokes radiating from a
shared center, and spokes necessarily spread apart approaching the
outer edge (same reason a wheel's spokes are tight at the hub, wide at
the rim) - at 42 segments/1px thickness, the gap between neighboring
spokes at the patch's typical radius exceeded their own width, leaving
visible slivers of background between every one. Fixed by widening
(1px -> 2px trailing segments) and densifying (42 -> 90 segments) so
neighboring spokes overlap at the outer edge instead of gapping.

User also asked for "the 1 line and a fading gradient behind it, one
solid object that spins" - WoW's plain Texture API has no true conic/
angular gradient primitive, so there's no way to draw that as literally
one rotating object without a custom pre-authored wedge-shaped texture
asset (not available in this environment). Kept the multi-segment
approach but gave the sweep's leading segment its own distinct
treatment (full alpha, 3px vs. the trailing segments' 2px) so it reads
as "the line," with the remaining 89 segments forming the fading trail
behind it - same visual intent as requested, built from primitives
already confirmed working on this client.

**How to apply**: [[project_alchemy_gps]] - any radial "spoke fan"
built from individual rotated rectangles needs segment width and count
chosen together relative to the ACTUAL radius it'll render at (not
picked independently) - the gap at the outer edge is
`radius * angleBetweenSegments(radians)`, and that needs to stay below
the segment's own thickness or neighboring spokes visibly separate.

### Build-order step 18 (2026-11-11): map layering fix - Terrain Texture and Art Map layers given explicit, non-colliding frame levels

User reported (via three reference screenshots at different zoom/pan
positions around Thousand Needles) that the terrain tiles and the
zone/continent map art rendered inconsistently relative to each other
- which one appeared "on top" shifted unpredictably with zoom and pan.
User's own framing, confirmed correct by reading the code: this needed
splitting into five explicit, independently-manageable layers moved
through frame z-space ("strata") - Terrain Texture, Art Map, Icons
(already correct), Gathering Radar (already correct), and a final
Terrain<->Art blend (explicitly deferred to last).

**Root cause, confirmed by direct read of `MinimapEngine.lua`, not
guessed**: `TileFrms` (Art Map layer, drawn by `MoveZoneTiles`/
`MoveCurZoneTiles`) and `MiniFrms` (Terrain Texture layer, drawn by
`UpdateMiniFrames`) are both direct children of the same `self.Frm` and
were both assigned the EXACT SAME frame level with zero relative offset
- `MoveCurZoneTiles` passed bare `self.Frm:GetFrameLevel() or 1`, and
`UpdateMiniFrames` independently computed the identical expression.
WoW only guarantees a stable draw order for same-level sibling frames
via an internal, implementation-defined order tied to creation/show
history - with 150 Art tiles and a separately-growing Terrain pool,
both independently Hidden/Shown every tick at every zoom/pan, that
order isn't stable. This is the direct explanation for "different
results at different zooms/pans." The two layers only ever actually
collide in one zoom band - Art is gated off entirely past
`DETAIL_SCALE` (zoomed in), while Terrain always renders regardless of
zoom - so the bug only ever showed up zoomed out past that threshold,
exactly where the reference screenshots sit.

**Stacking order, resolved by checking real Carbonite's own source
rather than trusting this port's own existing comment** (which asserted
Art draws on top of Terrain - turned out to be an unverified claim,
never actually checked against the real call order). Read
`Carbonite/Modules/Map/MapEngine.lua:9886-9894` directly: for an
ORDINARY zone (the only zone type this simplified port implements - no
City-map special-casing), real Carbonite's own per-tick order is
`MoveCurZoneTiles()` then `UpdateMiniFrames()`, both drawing through a
shared, incrementing `self.Level` counter - so Terrain (drawn second)
ends up the TOP layer there, the opposite of what this port's own
comment claimed. (Real Carbonite only reverses this for City maps
specifically - a branch this port never reaches.) Presented both
options to the user with a visual preview; user picked Terrain-above-
Art, matching the real source and the shape of the content (Terrain is
a small patch around the view center, Art is the whole window, so
"detail peeking through over the broad backdrop" reads as correct).

**Fix**: two new named constants in `MinimapEngine.lua`,
`ART_MAP_LEVEL_OFFSET = 1` and `TERRAIN_TILE_LEVEL_OFFSET = 2`, applied
in `MoveCurZoneTiles`/`UpdateMiniFrames` respectively (both relative to
`self.Frm:GetFrameLevel()`, same convention every icon pool already
uses). +1/+2 were free - every icon pool already starts at +3 (gather
backdrop +3, gather icon +4, service +5, quest +6, goto/corpse trail
+7, goto/corpse dot +9, player marker +10), so nothing else needed
renumbering. The two new constants are declared just above
`MoveZoneTiles`, NOT down near `DETAIL_SCALE` where `UpdateMiniFrames`'
own section starts - `MoveCurZoneTiles` is defined earlier in the file
and Lua locals aren't visible to code written before their declaration
in the same chunk, a forward-reference trap this project has hit once
before (build-order step 9h-9k's "nil constant" note). Corrected the
stale "Art drawn on top of it" claims in both the `UpdateMiniFrames`
header comment and `Update()`'s own zoom-gate comment to state the
real, now-implemented order.

**Also added**: `/aatlas hideart`/`/aatlas hideterrain` diagnostic slash
commands (same family as `scanblips`/`diffblips`/`mmpassengers`),
toggling `self.DebugHideArt`/`self.DebugHideTerrain`, read in
`Update()`'s zoom-gate block to force-isolate either layer for live
testing without the other layer's tiles in the way - kept in the file
permanently, same as the other diagnostic commands.

**Confirmed unchanged, by design**: the Icon layer's own explicit
level offsets (+3 and up) and the Gathering Radar layer's own frame-
STRATA-based mechanism (`MinimapSyncLayer`/`RaiseIconsAboveLivePatch`)
are a completely different axis from this fix - neither needed any
code change, only a live regression-test pass (see
`Docs/Testing/Phase11-MapLayering.md`).

**Flagged, not fixed this round**: `RaiseIconsAboveLivePatch`/
`RestoreIconsFromLivePatch` never touch `GotoFrm`/`CorpseFrm`/
`GotoTrailFrms`/`CorpseTrailFrms` - a goto or corpse trail active at the
same moment as the live-blip radar patch may render underneath the
radar sweep. Real, pre-existing, out of scope for this fix.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked (no Lua interpreter available in this environment).
Not yet live-tested - see `Docs/Testing/Phase11-MapLayering.md`.

**How to apply**: [[project_alchemy_gps]] - when two sibling frame
pools need a deterministic stacking order and share the same parent,
give each its own explicit frame-level offset rather than relying on
WoW's same-level sibling draw order, which is implementation-defined
and not stable across independent Hide/Show cycling. Before asserting
"layer X draws on top of layer Y" from an in-code comment, check it
against the real source's own actual call order if one exists - this
project's own comment on this exact question had never been verified
and turned out to be backwards for the only zone type this port
implements.

**Same-day follow-up: title-bar checkbox buttons for the two debug
toggles, direct user request** ("give me buttons in the mini map to
turn each layer on and off" - after being told about the `/aatlas
hideart`/`hideterrain` slash commands). Added two bare checkboxes to
`MinimapWindow.lua`'s title bar, left of the existing Filter button -
same stock-texture-plus-tooltip style as the Auto-follow checkbox, no
text label (title bar is already tight). Both read/write
`MinimapEngine.DebugHideArt`/`DebugHideTerrain` directly rather than a
new SavedVariables field - these are still the Phase 2/3 isolation-
testing toggles from the layering fix above, not a new persisted user
preference, so they intentionally reset to both-on at next login,
matching the slash commands' own existing behavior. The slash commands
now also sync the checkbox's checked-state if the window/checkbox
exist (`syncLayerCheckbox`, nil-guarded the same way `/aatlas minimap
hide|show` already guards its own Settings-window refresh), so toggling
either control keeps the other in sync.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Not yet live-tested.

**Immediate live regression, same day: "my zoom in zoom out buttons are
gone."** Root cause: `MinimapWindow.lua`'s whole title-bar/zoom-button
row (zoomIn/zoomOut/settingsBut/followCB/filterBut, now also
terrainCB/artCB) is parented to `win.Frm`, a SIBLING of `content` (not
a descendant) - these buttons were bumped to `content:GetFrameLevel() +
1` specifically to stay drawn above `content`'s own children (its own
comment already said so). That was safe while Art/Terrain shared
`content`'s bare level (`+0`, the original bug this whole fix
addresses). Confirmed live: WoW compares frame LEVEL as a flat, global
sort key within a shared frame STRATA, regardless of actual parent -
not scoped to literal sibling sets the way "same parent" phrasing
might suggest - so once Terrain's level reached `+2` (above this row's
own `+1`), and Art's reached `+1` (tied with it), both full-window
background layers started painting over the entire chrome row at
once. Icons (+3 through +10) were ALREADY above this row's old `+1`
too, every bit as "wrong" in principle, but never visibly caused this
because small, sparse icon frames rarely land on the exact pixels a
button occupies - only a full-window background layer makes the
collision impossible to miss.

**Fix**: gave the whole chrome row a new `CHROME_LEVEL_OFFSET = 50`
(replacing the old bare `+1`) - a big, deliberately round margin well
above MinimapEngine's own current ceiling (Player Marker at +10), so a
future addition to that internal stack can't silently repeat this
exact collision. Deployed to the live mirror, verified byte-identical;
paren/brace-balance checked. Not yet live-tested.

**How to apply**: [[project_alchemy_gps]] - any frame-level offset
computed relative to a shared baseline (here, `content:GetFrameLevel()`)
needs to be checked against EVERY other offset computed from that same
baseline across the whole addon, not just within the one file being
edited - MinimapEngine.lua's own internal layer stack and
MinimapWindow.lua's chrome-button row turned out to share one baseline
without either file's own comments cross-referencing the other's
numbers. When one side of that shared baseline is a full-window
background layer, a collision that would be invisible with small
sparse icons becomes immediately, unmistakably visible - don't assume
"icons already use a higher offset and nothing broke" means a layer
ordering is actually safe.

### Build-order step 19 (2026-11-11): Terrain layer dynamic coverage radius + geometric fade

User reported (via ten screenshots at varying zoom/pan/window size
around Thousand Needles) that the Terrain Texture layer's tiles "cut
in and out" - rendering only some tiles at some zoom/pan/window-size
combinations - and asked to be able to show the entire continent/world
seamlessly when the window is sized/zoomed for it, using Carbonite
knowledge as far as it goes ("take extra care in this step as its
critical").

**Root cause**: `UpdateMiniFrames`'s tile-grid radius (`DETAIL_RADIUS`,
hardcoded 6) was a FIXED ~640x640-world-unit coverage square,
independent of window size or zoom - whenever the window's actual
visible world extent (`MapW`/`MapH` / `ScaleDraw`) exceeded that fixed
square (any sufficiently zoomed-out and/or large window - both
explicitly supported: `ScrollScale.MIN_SCALE = 0.015`, live window/map
resize), coverage ran out before the window's edges, with no fade of
any kind to hide it. Which tiles happened to fall inside vs. outside
that fixed square as pan/zoom/window size changed is exactly the "cut
in and out" symptom.

**Checked real Carbonite's own equivalent first** (`Modules/Map/
MapEngine.lua:10296-10542`) - its flat-view radius (`self.MiniBlks`) is
ALSO fixed (read once from a user slider, `Nx.db.profile.Map.
DetailSize`, min 2/max 40/default 6, confirmed "REQUIRES RELOAD" via
its own tooltip in `OptionsEngine.lua:925-964`) - real Carbonite does
not solve this geometrically either. What masks the same theoretical
gap there is a scale-threshold alpha fade computed inside
`UpdateMiniFrames` itself (`alphaRange = NXDetailScale*.35`, hide below
`NXDetailScale - alphaRange`, fade up to it) - tuned around a zoom
value that happens to coincide with where Carbonite's own fixed,
rarely-resized window's coverage runs short, not a fix for a resizable
window needing more coverage at the same zoom. This port had never
ported that fade at all - the in-file comment claiming it was correctly
skipped (reasoning from "no caller passes an alphaPer argument") was
based on a flawed trace; Carbonite's `alphaPer` is computed internally
from `self.LOpts`/`self.ScaleDraw`, not received as a parameter.
Corrected that comment as part of this fix.

**Fix, two parts**:
1. `blks` is now computed every tick from the window's actual visible
   extent (`max(MapW, MapH) / ScaleDraw / scale`), capped at
   `MAX_DETAIL_RADIUS = 40` (reusing Carbonite's own shipped slider
   max - an already battle-tested ceiling, 1600 tiles worst case) and
   floored at `MIN_DETAIL_RADIUS = 2` (Carbonite's own slider min),
   with a `DETAIL_SAFETY_MARGIN = 2` to absorb the existing centering
   rounding at the grid's edges.
2. When the needed coverage exceeds the cap, Terrain now fades its own
   alpha out smoothly (`DETAIL_FADE_OVERSHOOT = 2.0` - full alpha at
   the cap, zero by double the cap's tile budget) instead of showing a
   hard-edged square, letting the Art Map layer (unchanged, already
   covers the full zone/continent) show through underneath seamlessly.
   Below full fade-out, skips the tile loop entirely via
   `HideMiniFrames()`, same perf pattern as Carbonite's own early
   return.

The existing tile-pool growth (`CreateMiniFrame` on demand) and
trailing hide loop needed no change - both already recompute fresh
from each tick's own `need`, confirmed correct for a shrinking `blks`
tick-to-tick, not just a growing one. `HideMiniFrames`/`ClipFrameTL`
unchanged.

**Confirmed unchanged, by design**: `/aatlas hideart`/`hideterrain` and
the title-bar checkboxes (Phase 11) still short-circuit from the
outside exactly as before; icon layer and gathering-radar strata
mechanism untouched; the Art Map layer's own tiling untouched (a
Terrain<->Art blend remains a separate, deferred future step, not this
one).

**Performance note**: worst case `MAX_DETAIL_RADIUS = 40` is up to 1600
tile frames/textures - the exact number real Carbonite ships as a real,
user-reachable slider max, so it's inherited from a mature addon's own
tested ceiling, but has NOT been independently profiled in this port's
own render path. Watch for frame-rate complaints specifically at
extreme zoom-out during live testing.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked (no Lua interpreter available in this environment).
Not yet live-tested - see `Docs/Testing/Phase12-TerrainCoverage.md`.

**How to apply**: [[project_alchemy_gps]] - when porting a ported
addon's "this value is fixed/hardcoded, matching the real source"
pattern, check whether the REAL source's own fixed value is masked by
a second mechanism (here, an internal fade) tuned around assumptions
that don't hold for this port's own differences (a resizable window
vs. Carbonite's effectively-fixed one) before assuming "matches the
real source" means "solves the same problem here."

**Same-day follow-up: the auto-fade itself wasn't wanted.** User
confirmed the dynamic-radius fix above worked (screenshot: the entire
Kalimdor continent fully covered, no gaps, at an appropriate zoom) -
but zooming out one more step triggered the new coverage-cap fade, and
the user didn't want that: "I dont want this to happen on the terrain
only layer, no fading, always bright by default, but you can expose
that variable as a slider in my right click menu... so i have control
of it for moving forward with future steps."

**Fix**: removed `DETAIL_FADE_OVERSHOOT` and the whole ratio/alphaPer
fade computation from `UpdateMiniFrames` entirely - this layer no
longer auto-dims itself for any reason. The window-size-aware `blks`
computation from the fix above is unchanged and stays (that part was
confirmed working, not what was objected to). In its place, a plain
user-controlled brightness value: `self.TerrainBrightness` (default 1,
seeded from the saved profile at module init, same pattern as the
existing `self.BackgndAlpha` seeding right above it in the same
function), multiplied into each tile's alpha with nothing else. Added
a new, INDEPENDENT "Terrain Brightness" slider to `MapContextMenu.lua`
(0-100%, same range convention as the existing "Tile Map Brightness"
row) - deliberately a separate control from that existing row rather
than reusing it, since Terrain and Art Map are different layers the
user may want to balance differently, and the existing row already had
its own established behavior before this request.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Not yet live-tested - update
`Docs/Testing/Phase12-TerrainCoverage.md`'s Phase 3 checklist (which
previously tested FOR the fade) to instead confirm Terrain stays at
full/manually-set brightness at every zoom with no automatic dimming,
and confirm the new slider persists across /reload.

**How to apply**: [[project_alchemy_gps]] - porting a mechanism
straight from real Carbonite (here, its scale-based alpha fade) and
getting it technically working is not the same as it being wanted in
this port - confirm a new automatic behavior against what the user
actually asked for before treating "it now matches Carbonite" as done;
here the user wanted manual control instead of automatic behavior for
a layer they're actively iterating on, which only came up once they
saw the auto-fade live.

### Build-order step 20 (2026-11-11): Art Map continent-level stitching

**Report**: "we are only loading one [zone] at a time and its the
fully blank version... we want the fully filled in versions of each
map / look at how carbonite cuts and stitches these maps together into
one map of all the zones laid out together." Explicit instruction going
in: "dont mess with the terrain layer."

**Root cause, confirmed by direct reads of both sides, not guessed**:
`MoveCurZoneTiles` only ever drew `self.Zone`'s own art, which covers
only that one zone's own world-space extent (`zw`/`zh` from
`GetWorldZoneInfo`). Once the window/zoom combination needed to show
more world-space than the current zone covers, there was nothing to
draw past that zone's own edge - not a blank texture, blank *space*
beyond one zone's bounds.

Real Carbonite has a genuinely separate mechanism for this
(`MapEngine.lua:2300-2334`, `InitFrames`'s continent half): a dedicated
per-continent frame pool (`ContFrms[cont]`), built ONCE at init, with
each tile's texture set ONCE, permanently, at that init time - never
re-fetched per zone-change the way the ordinary zone pool is (via
`UpdateWorldArt`). The texture source itself is gated:
`Nx.isRetail or (Nx.isCamelot and rootMapID > 1000)` decides whether to
even try the modern `GetArtLayerTextures` API; for Kalimdor (12) /
Eastern Kingdoms (13) - both low mapIDs, non-retail - that's false, so
real Carbonite goes straight to a static per-tile file path built from
`MapInfo[cont].FileName` (`"Interface\\WorldMap\\"..fileName..fileName..i`).
A mask table, `ContBlks[cont][i]`, skips tile indices entirely (not
just hides them) for the deliberately-cropped outer columns.

This port already had everything this needs except the wiring,
confirmed by reading `Map/Data/NxMapData.lua` directly:
`MapZones[0] = {12, 13, 2521, 113, 0, -1}` (continent index -> root
mapID, already correct), `MapWorldInfo[12]`/`[13]` already carry real
`Scale`/`X`/`Y` anchors, and `MapInfo[1].FileName = "kalimdor_c60"` /
`MapInfo[2].FileName = "easternkingdoms_c60"` were already set, with a
comment explicitly noting Forever had to re-export this continent art
specifically because the modern Map API doesn't serve it on this
server (same category of gap as the already-confirmed missing
`Interface\Minimap\...` texture family and missing `MouseIsOver`
global). `MapInfo[3]` (Zephras Isle, a Forever-custom continent slot)
has no `FileName` - no continent art exists for it, by design.
`MoveZoneTiles`'s existing `zone == 0` branch (shared by both sources)
was already ported verbatim but dead - nothing ever set `self.Zone` to
0, and critically it only ever computes position/crop math for
whichever pool is passed in; it never calls `SetTexture` itself in
either source.

**Fix**:
- New `InitContinentFrames()` (mirrors `InitTileFrames`'s pattern): for
  each continent with a `MapInfo[cont].FileName`, builds a static,
  never-retextured `ContFrms[cont]` pool, skipping tile indices where
  `ContBlks[cont][i] == 0`, texture baked in once via the same static
  path real Carbonite uses. Called once at init alongside
  `InitTileFrames`, same create-once-persist-across-reopen treatment.
- `MoveCurZoneTiles` now runs its own geometric coverage check before
  choosing zone-level vs. continent-level art: `neededSpan = max(MapW,
  MapH) / ScaleDraw` (window's needed world-space span) vs. `max(zw,
  zh)` (the current zone's own world-space span, from
  `GetWorldZoneInfo(self.Cont, self.Zone)`). Past that point, draws
  `MoveZoneTiles(self.Cont, 0, ContFrms[self.Cont], ...)` instead of
  the zone-level call, hiding whichever pool isn't active. Deliberately
  a SEPARATE formula from `UpdateMiniFrames`' own dynamic-radius one -
  not shared code, since Terrain's mechanism is locked in as untouchable
  (see step 19's own follow-up and
  [[feedback_alchemy_gps_terrain_no_autofade]]).
- `self.Cont`/`self.Zone` themselves are never mutated to 0 anywhere -
  they're read by icons, player-position math, and the title bar, so
  the zone-vs-continent choice stays entirely local to the Art Map's
  own draw path.
- One deliberate deviation from "kept verbatim" in `MoveZoneTiles`'
  `zone == 0` branch: dropped the `GetArtLayers(rootMapID)` attempt
  entirely rather than only falling back after it returns nothing - if
  that call ever succeeded with different dimensions than the static
  4x3 grid `ContFrms` was actually built with, `tilex`/`tiley` would
  mismatch the frame pool's real shape. Real Carbonite avoids this by
  never attempting it at all for non-retail/low mapIDs in the first
  place (the `Nx.isRetail or (Nx.isCamelot and rootMapID > 1000)` gate
  above) - this port has no retail/Camelot distinction to model (always
  the one flavor), so that gate collapses to "never attempt it," made
  explicit here instead of left to an untested assumption.
- `UpdateWorldArt` and its `self.MapId`-keyed caching/retry fields are
  completely untouched - continent art never goes through that
  function or shares its cache keys, matching real Carbonite's own
  separate init-time assignment.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Not yet live-tested - see
`Docs/Testing/Phase13-ContinentArt.md`, including an explicit Terrain
regression pass since this touches the same per-tick `Update()`
function Terrain's own gate lives in, immediately adjacent to but not
overlapping this change.

**How to apply**: [[project_alchemy_gps]] - when a ported function has
a comment saying a branch is "dead code, never reached," check whether
the REAL source actually reaches that branch through a totally
different, separate mechanism (here, a dedicated static init-time
frame pool) before assuming "just stop skipping it" is the fix - the
texture-assignment half of this feature was never in the branch itself
in either source, and would have been missed by only un-deadening the
existing code path.

### Build-order step 21 (2026-11-11): Zone "revealed" overlay art

**User feedback that triggered this**: live-testing step 20's
continent backdrop (screenshot `WoWScrnShot_111126_203300.jpg`,
Eastern Kingdoms) got: *"its the continent map we want the zone maps
fit together all revealed liek carbonit does but its getting
somewhere."* The flat continent backdrop itself was correct (real
Classic-era art, not a bug) but real Carbonite never shows it bare -
it draws a second layer on top, each recently-visited zone's own
hand-catalogued "reveal" art, positioned at its real world location,
dimmed/hidden per sub-region against real exploration data. That
mechanism - `Nx.Map:UpdateOverlay`/`UpdateZones`/`AddOldMap`
(`Carbonite/Modules/Map/MapEngine.lua:10045`/`:9831`/`:9698`) - is what
was still missing.

**Root cause / what was ported**:
- `Nx.Map.ZoneOverlays[txFolder][regionName] = "oX,oY,txW,txH"` - a
  hand-authored, 842-line static data table
  (`Carbonite/Data/camelot/MapData/ExplorationOverlays.lua`) breaking
  each zone's overlay art into named sub-regions, each a separate file
  at `Interface\Worldmap\<txFolder>\<regionName><tileIndex>`.
  `txFolder` comes from `MapWorldInfo[mapId].Overlay` - already
  populated for ~53 zones in this port's own `NxMapData.lua`. Ported
  near-verbatim to the new `Map/Data/ExplorationOverlays.lua`, loaded
  right after `NxMapData.lua` in `Map.xml`.
- A real exception found and kept, not dropped: every zone in that
  data uses the "named file" convention EXCEPT `easternplaguelands`,
  whose 21 regions are keyed by plain numeric or comma-separated
  Blizzard fileIDs instead (e.g. `["271518,271527,2212703,2212704"]`
  for a region spanning 4 tiles, one fileID per tile). An earlier pass
  through this port's own plan assumed the branch that handles this
  (`arTx`, real source's multi-texture-ID path) was dead code, having
  only grepped for an UNRELATED convention (underscore-combined-region
  keys, correctly confirmed at zero occurrences) - re-checking the
  full data file directly before writing any code found 21 real
  numeric-keyed entries, all in this one zone. Kept, and ported
  correctly (confirmed the tiling math already lines up: a 4-fileID
  comma list matches a region whose `txW,txH` spans exactly 2x2 tiles
  at 256px each).
- `UpdateOverlay(mapId, bright, noUnexplored)` - trimmed port.
  Dropped (confirmed dead/inapplicable for this single-flavor,
  no-instance/no-battleground port): the modern-instance-canvas early
  return, `ShouldHideQuelThalasZone`, `IsBattleGroundMap`/
  `IsMicroDungeon`/`IsInstanceMap` guards (none of these three
  methods exist in this port at all), `wzone.Phase` (MoP-phasing, not
  reachable on this server), and the underscore-combined-region
  branch + `GetCompressedTexturePath` (confirmed zero occurrences).
  Kept: the `wzone.City` early return, per-region LOD-size skip, the
  real explored/unexplored dimming logic against
  `C_MapExplorationInfo.GetExploredMapTextures` (load-bearing default
  behavior, not an edge case - `NXShowUnexplored` defaults `false` in
  real Carbonite), the full per-region `bW`/`bH` tiling loop, and (per
  above) the `arTx` branch. Kept the real source's own caching helpers
  (`GetParsedOverlay`/`GetCachedLayerInfo`/`GetCachedExploredTextures`)
  as genuine perf optimizations, not incidental complexity - this loop
  runs every tick for up to 4 zones' worth of regions at once.
- `AddOldMap(newMapId)` - maintains `self.MapsDrawnOrder`, a FIFO of
  recently-visited zones (capped at `ZONE_DRAW_CNT = 3`, real
  Carbonite's own default), called from `RefreshCurrentZone` right
  where a zone change is first detected, before `self.MapId` gets
  overwritten. Caught and fixed one real bug while porting this: the
  function's own parameter (`newMapId`, the zone about to become
  current) is used ONLY to strip a stale entry out of the dimmed-zone
  list - the zone actually APPENDED to that list is `self.MapId` (the
  zone being LEFT), read from the live field, not the parameter. An
  earlier pass through this port's own plan had both the function body
  and its call site passing/using the same single value for both
  roles, which would have silently appended the wrong zone (the
  destination instead of the origin) to the dimmed list every time.
  Confirmed against the real call site
  (`MapEngine.lua:6239`, `self:AddOldMap(mapId)` with `mapId` the
  incoming zone, called before `self.MapId` is reassigned) before
  writing this port's version.
- `GetWorldZoneScale(mapId)` - direct port, reusing `self.MapWorldInfo`
  the same way `GetWorldZoneInfo`/`GetWorldPos` already do.
- New frame pool (`GetOverlayFrame`/`HideExtraOverlayFrames`) - unlike
  this file's other icon pools (zone-scoped, rebuilt on zone change),
  this one resets every tick, since the number of overlay regions
  drawn varies by zone and by how many recently-visited zones are
  being drawn at once. Ported from real Carbonite's `GetIconNI`/
  `HideExtraIcons`, this port's own slice of it (that function serves
  five different icon pools there; only one is needed here).
- `ClipFrameTL` extended with the real source's two optional trailing
  params (`texMaxX`, `texMaxY`) - scales computed texcoords for
  overlay art files that aren't clean powers-of-two. Fully
  backward-compatible; existing callers (Terrain tiles, Art Map
  backdrop) never pass these.
- Frame level: a second correction found while implementing, beyond
  the `arTx`/`AddOldMap` ones above. This port's own plan asserted
  "+3 and +8 are free" based on a grep for the literal
  `GetFrameLevel() + N` pattern - but the gather-node backdrop circle
  actually claims +3 already, computed as "gather icon's own level
  minus 1" rather than as its own literal offset, so that grep missed
  it. There is no integer between Terrain's own `+2` and that `+3`
  floor, so every icon-pool offset (gather icon, service, quest,
  goto/corpse trail, goto/corpse dot, player marker) was shifted up by
  exactly 1 to open up `+3` for the new Overlay layer - same relative
  order between icons preserved, zero change in how icons relate to
  each other, and `ART_MAP_LEVEL_OFFSET`/`TERRAIN_TILE_LEVEL_OFFSET`
  themselves untouched (values and code), per the standing "don't mess
  with the terrain layer" instruction. New constant
  `OVERLAY_LEVEL_OFFSET = 3`.
- `UpdateZoneOverlays()` - new orchestrator (no real-source equivalent
  by this name; real Carbonite inlines this loop directly in
  `UpdateZones`). Wired into `Update()`'s existing `DETAIL_SCALE` gate
  alongside `MoveCurZoneTiles` (build-order step 20), since real
  Carbonite gates both on the identical `freeOrScale` condition;
  `HideExtraOverlayFrames()` added to the gate's other two branches
  (debug-hidden, zoomed-in) so stale overlay frames don't linger,
  same reasoning as step 20's `HideContinentFrames` there.

**Confirmed NOT touched**: `UpdateMiniFrames`/`HideMiniFrames`/
`CreateMiniFrame` (reused, not modified)/`TerrainBrightness`/Terrain's
own constants - zero changes. `MoveCurZoneTiles`/`MoveZoneTiles`/
`InitContinentFrames` (build-order step 20) - zero changes, this is a
purely additive layer on top. `ART_MAP_LEVEL_OFFSET`/
`TERRAIN_TILE_LEVEL_OFFSET` values - zero changes.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Not yet live-tested - see
`Docs/Testing/Phase14-ZoneOverlays.md`, including an explicit Terrain
regression pass and an explicit icon-layer relative-ordering check
(since six icon-pool frame-level constants shifted by +1 this step).

**How to apply**: [[project_alchemy_gps]] - a plan approved in plan
mode is a direction, not a literal spec to transcribe unchecked;
implementing it still means re-verifying each factual claim it made
against the real source/data as each piece gets written, not just
against what the planning pass grepped for once. This step found two
such corrections (the `arTx` branch wasn't dead; `AddOldMap`'s
plan-drafted body had the wrong value going into the FIFO) plus one
frame-level numbering error (a derived "-1 from another layer" offset
that a literal-pattern grep couldn't see) - all three were caught by
re-reading the real source/data directly during implementation rather
than trusting the plan's own summary of it.

#### Same-day follow-up: disable per-region unexplored dimming

User live-tested across zoom tiers: far-out correctly showed the
continent backdrop, but mid-range zone/overlay art rendered every
region permanently dimmed/"undiscovered" - even zones long since fully
explored - and close zoom showed nothing (expected; Terrain's own
territory there, unrelated to this layer).

Root cause: `UpdateOverlay`'s `unex` dimming pass depends on matching
each region's `oX,oY,txW,txH` key against real
`C_MapExplorationInfo.GetExploredMapTextures(mapId)` results. On this
Forever-flavor private server, that match apparently never succeeds -
most likely its own exploration tracking doesn't line up closely
enough with Carbonite's hand-authored Classic-client overlay catalog -
so every region fell through to the "not explored" branch every time,
regardless of actual exploration state.

Fix: flipped `SHOW_UNEXPLORED` from `false` (real Carbonite's own
default) to `true`. This short-circuits `unex` to always stay `nil`,
so the entire exploration-lookup/oX-shift/dimming pass never runs -
every region always renders at its full requested brightness (1 for
the current zone, .8 for recently-visited ones). Matches the user's
own stated goal ("all revealed") more directly than a dimming pass
that, on this server, was never actually distinguishing explored from
unexplored - only ever landing on "unexplored."

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Not yet re-tested after this specific flip.

**How to apply**: [[project_alchemy_gps]] - when a ported mechanic
depends on a Blizzard API returning data in a shape a private server
may only partially emulate, don't assume live-testing failures mean
the port's own logic is wrong before considering that the underlying
API call itself may simply not behave the same way here. [[feedback_alchemy_gps_terrain_no_autofade]]'s
same lesson (Terrain: no auto-dimming tied to a computed condition,
manual brightness only) generalizes to this layer too - an auto-dim
tied to a condition this server can't reliably report is worse than no
dimming at all.

#### Same-day second follow-up: still "100% unexplored" after the SHOW_UNEXPLORED fix, added temporary diagnostics

User reloaded and re-tested - still reported the overlay art looking
"100% unexplored." Re-read real Carbonite's `UpdateOverlay` in full
again: confirmed texture *selection* never depends on explored state
anywhere in that function (only `arTx`/`wzone.Phase`/`mode` pick the
filename); the oX shift only ever affects world position and
brightness. Confirmed the port's `SHOW_UNEXPLORED`/`unex` short-circuit
logic is structurally identical to the real source and should work as
intended - meaning the dimming pass likely isn't what's being seen at
all. Strongest remaining theory: `GetCachedLayerInfo` (depends on
`C_Map.GetMapArtLayers`, the same modern-API call build-order step 20
already found unreliable enough to avoid entirely for continent root
art) is silently returning `nil` for these zones on this server, so
`UpdateOverlay` returns early before ever reaching the
`SHOW_UNEXPLORED`-gated code - meaning nothing built in step 21 is
rendering at all, and what's being seen is just the pre-existing
zone/continent backdrop (correctly built in step 20), which - lacking
any bright "revealed" detail on top - reads as "unexplored" to someone
not thinking in addon-internals terms.

Rather than guess a third time, added temporary diagnostic logging
(`/aatlas dbgoverlay` toggle, throttled to one line per ~3s per mapId)
at every early-return point in `UpdateOverlay` plus a per-call summary
(regions drawn/clipped/dimmed/bright) - meant to be removed once the
real cause is confirmed and fixed, not a permanent feature like
`hideart`/`hideterrain`. Deployed to the live mirror, verified
byte-identical; paren/brace-balance checked. Waiting on the next
live-test's chat log output before making another code change.

#### Same-day third follow-up: real root cause found - wrong data file ported entirely

User reloaded with `/aatlas dbgoverlay` on, zoomed to mid-range on
Hillsbrad Foothills, and shared the chat log:

```
[Map] dbgoverlay[1424]: no overlays (wzone=true txFolder="hillsbrad_c60" ZoneOverlays=true)
```

This is definitive, not another theory: `wzone` resolved fine and
`self.ZoneOverlays` existed as a table, but
`self.ZoneOverlays["hillsbrad_c60"]` was `nil`. The previous follow-up's
"GetCachedLayerInfo returning nil" theory was wrong - execution never
even got that far; `UpdateOverlay`'s very first real lookup
(`self.ZoneOverlays[txFolder]`) was failing, for every zone, every
tick, from the moment step 21 first shipped. The `SHOW_UNEXPLORED` flip
two follow-ups ago was correct in spirit but irrelevant to this bug -
that code path was never reached in the first place.

Root cause: `Map/Data/ExplorationOverlays.lua` ported the wrong source
file. `MapWorldInfo[mapId].Overlay` fields in this port's own
`NxMapData.lua` (ported correctly, matching real Carbonite exactly) use
suffixed keys like `"hillsbrad_c60"` - but the file this step ported
its overlay-region data from
(`Carbonite/Data/camelot/MapData/ExplorationOverlays.lua`, the file
named and described throughout this step's main entry above) is
*legacy*, pre-dating this server's own client rebuild, and keys its
zones WITHOUT that suffix (`"hilsbrad"`). The two naming conventions
never had any chance of matching - not a one-zone exception (Eastern
Plaguelands, as this step's main entry assumed) but a wrong-file
problem affecting literally every zone.

The real, currently-used dataset was hiding in plain sight the whole
time: inlined directly inside Carbonite's own `Data/camelot/NxMapData.lua`
(lines 612-1330, right after the `MapWorldInfo` table that file's own
header for this port already explained), under a comment this step's
original research pass never read that far to find:

> AUTO-GENERATED for WoW Forever ("camelot") from the wago.tools DB2 of
> build 1.60.1.69893: generate_overlays.py --cache-dir <db2> --all.
> Blizzard re-authored every vanilla zone map into
> interface/worldmap/<zone>_c60, so the legacy name-keyed entries would
> have drawn the old art on the new maps. Keys here are the fileDataID
> lists of the overlay tiles and the renderer sets them by ID
> (MapEngine: arTx path), so no texture folder is involved and nothing
> has to be extracted from the client.

In other words: this server's client build re-exported every zone's
worldmap overlay art under new internal Blizzard fileIDs, and real
Carbonite ships a second, auto-generated `ZoneOverlays` table
specifically to match it - the file this port originally copied is
categorically the wrong source for this build, not a rare exception.
This also means the main entry's "`arTx` is needed only for Eastern
Plaguelands" framing was an understatement, not wrong exactly but far
too narrow: the correct dataset uses the numeric-fileID convention for
every single zone in it (~44, not 1), which is exactly why
`UpdateOverlay`'s `arTx` branch was kept as a real code path rather
than dropped - it just turns out to be the ONLY path actually exercised
by this server's real data, not a rare exception alongside a
named-file-path majority.

Fix: replaced `Map/Data/ExplorationOverlays.lua`'s entire body with a
verbatim copy of `NxMapData.lua`'s real `Map.ZoneOverlays` block (lines
612-1330) - same `<zone>_c60`-suffixed keys, same numeric-fileID
sub-keys throughout. Kept a handful of entries that break the
"_c60"-suffix pattern (`hyjal`, `zephrasisle`, `riverlands`,
`shendralas`) exactly as found - likely zones this build's re-author
pass didn't touch, or Forever-custom to begin with - still using the
same numeric-fileID convention as everything else in the block, so no
code change was needed to support them. Rewrote the file's own header
comment to explain this real convention instead of the old (wrong)
"named path except Eastern Plaguelands" framing. No changes needed to
`UpdateOverlay` itself - its `arTx` branch was already correctly kept
and already structurally sound; it was simply never being reached
because the data it was looking up didn't exist under the right keys.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Left `/aatlas dbgoverlay` in place for one more
live-test pass (expect "OK txFolder=... regions=N ..." instead of "no
overlays" in the log) before removing it as planned.

**Live-tested, confirmed working** (2026-11-11, same day): user
reloaded with `/aatlas dbgoverlay` on, zoomed to mid-range on Hillsbrad
Foothills, log showed
`OK txFolder="hillsbrad_c60" regions=12 tileW=256 tileH=256
layerW=1002 layerH=668` on every tick - the lookup that was failing
now succeeds, confirmed by screenshot
(`WoWScrnShot_111126_221032.jpg`) showing the current zone's revealed
art actually rendering. User's own words: *"solid check point the
current zone is rendering discovered mapping now we jsut need to stich
and show all zones like that."*

#### Same-day fourth follow-up: draw every zone on the continent, not just recently-visited ones

User's actual goal was never real Carbonite's default behavior (draw
the current zone bright, plus a FIFO of up to 3 recently-*visited*
zones dimmer, gated by genuine visit history) - it's the same "all
revealed" philosophy that drove the earlier `SHOW_UNEXPLORED = true`
decision, just one level up: no per-region fog of war AND no per-zone
visit-history gating either. At continent zoom, every zone belonging
to that continent should show its own revealed art, stitched together,
all at once - regardless of whether the player has ever actually been
there.

Implementation: `UpdateZoneOverlays` no longer iterates
`self.MapsDrawnOrder` (the recently-visited FIFO) - it now iterates
`self.MapZones[self.Cont]`, the same static continent-to-zones array
`FindContinent` already walks and `MoveZoneTiles`' own tiling already
depends on being accurate. Every zone on the current continent other
than the one the player is standing in draws at the dimmer `.8`
brightness; the current zone still draws at full brightness (`1`) on
top. Confirmed `self.MapsDrawnOrder`/`AddOldMap`/`ZONE_DRAW_CNT` had no
other callers anywhere in the file before removing them entirely
(rather than leaving them as dead code) - the FIFO concept is now
fully superseded, not just unused in one spot.

Performance note: this draws meaningfully more overlay frames per tick
than the previous current+3-zones cap - roughly one continent's worth
of zones (around 15-20 for Eastern Kingdoms or Kalimdor) instead of up
to 4, each with anywhere from a handful to ~27 regions (Stranglethorn
Vale), some spanning multiple tiles. `GetOverlayFrame`'s pool already
auto-grows on demand (capped at `MAX_OVERLAY_FRAMES = 1500`, real
Carbonite's own tested ceiling) and wasn't changed - worth a frame-rate
sanity check at the worst case (continent zoom, Eastern Kingdoms or
Kalimdor) per `Phase14-ZoneOverlays.md`'s existing Phase 9.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Not yet live-tested.

**How to apply**: [[project_alchemy_gps]] - this is the second time in
this one build-order step a Carbonite mechanic's real default behavior
(exploration/visit-history-gated reveal) turned out to be the wrong
target entirely for this GPS-style addon's actual goal (show
everything, unconditionally). [[feedback_alchemy_gps_terrain_no_autofade]]
established the same pattern for Terrain brightness earlier in this
project. Worth checking new Carbonite ports against this lens going
forward: does this mechanic gate on real exploration/visit state, and
if so, does the user actually want that gate, or did they ask for
"revealed"/"all shown" from the start?

#### Same-day fifth follow-up: split the continent backdrop into its own "Base" layer, with its own toggle

User, after confirming all-zones stitching worked: *"now can we move
the continent to its own layer call it base give it a toggle box too
please."* Until now the continent backdrop was bundled inside the Art
Map layer/toggle (`DebugHideArt`/`ArtMapCB`) alongside the current
zone's own tile art and the zone overlay stitching - hiding Art Map
hid all three together.

Implementation:
- `MoveCurZoneTiles` (`MinimapEngine.lua`) used to be a single
  zoom-driven choice between "draw the zone's own tiles" and "draw the
  continent backdrop," with no per-flag gating of either - both only
  ran at all if `Update()`'s outer `DebugHideArt` branch let the whole
  function execute. Restructured so the function always runs whenever
  any zone-overview art could show at the current zoom, and applies
  two independent flags to its own two branches: the new
  `self.DebugHideBase` gates the continent-draw branch, the existing
  `self.DebugHideArt` now gates only the zone-tile branch.
- `Update()`'s own `DETAIL_SCALE` gate no longer has a separate
  top-level `DebugHideArt` branch - `MoveCurZoneTiles` handles that
  internally now. `DebugHideArt` still independently gates
  `UpdateZoneOverlays`/`HideExtraOverlayFrames` directly in `Update()`,
  since the overlay (zones' own "revealed" sub-region art) stays
  conceptually part of Art Map, not Base - the user asked to split out
  "the continent" (the backdrop texture), not the overlay stitching.
- New slash command `/aatlas hidebase`, same pattern as `hideart`/
  `hideterrain` (toggles `MinimapEngine.DebugHideBase`, logged, kept in
  sync with its checkbox).
- New title-bar checkbox `BaseCB` (`MinimapWindow.lua`), continuing the
  Terrain/Art Map checkbox row leftward, same bare-checkbox-plus-
  tooltip style, reading/writing `MinimapEngine.DebugHideBase` directly
  (not a persisted SavedVariables field, matching the other two -
  resets to on/shown at next login/reload). Art Map's own tooltip text
  updated to describe its narrower scope now that the continent moved
  out of it.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked on both files. Not yet live-tested - worth confirming
all three toggles (Terrain/Art Map/Base) now behave fully
independently (any one off, the other two unaffected), and that the
title bar still has room for the third checkbox without crowding the
Filter button.

**How to apply**: [[project_alchemy_gps]] - when a single function
makes a zoom-driven choice between two visual layers that later need
independent user-facing toggles, the fix is usually to keep the
zoom-driven choice intact but push each toggle's flag down into its
own branch of that same function, rather than gating the whole
function from the outside - the latter is what caused Base to be
inseparable from Art Map in the first place.

#### Same-day sixth follow-up: "Art Map" redefined as the Overlay layer; old flat zone-tile backdrop removed

User's own words: *"layer 1* art map is what layer zone overlay (layer
3) should be the zone overlay is what i am calling the art map so move
the zone overlay to 1* the same as the art map, and get rid of
whatever lives there now ... at the end the zone overlay should be
able to be toggled on and off by the current art map check box."*
Committed the prior "Base" split first (`5f6d2c5`) as an explicit
safety checkpoint before this one, per the user's own request.

What "lived there" (slot 1, `ART_MAP_LEVEL_OFFSET`, for the
single-zone-zoom case) was `self.TileFrms` - a flat, mostly-plain tile
backdrop of the current zone's own worldmap art, fed every tick by
`UpdateWorldArt` (a trimmed port of `Nx.Map:UpdateWorld`'s texture-
fetch core). The user's own mental model of "Art Map" was never this -
it's the zone "revealed" overlay art (what this file's code already
called Overlay), which until now sat one level higher at its own
`OVERLAY_LEVEL_OFFSET = 3`.

Implementation:
- `OVERLAY_LEVEL_OFFSET` removed as a separate constant. `GetOverlayFrame`
  now computes its level from `ART_MAP_LEVEL_OFFSET` directly - the
  most literal reading of "the same as Art Map": there's only one
  constant now, not two holding equal values by coincidence.
- `UpdateWorldArt` deleted outright (not just stopped calling) - its
  entire purpose was fetching/assigning textures into `TileFrms`, and
  nothing draws from `TileFrms` any more. Its call site in `Update()`
  removed too. Its own cache-state fields
  (`CurWorldUpdateMapId`/`CurWorldUpdateArtID`/`CurWorldTileCount`/
  `WorldArtRetryMapId`/`WorldArtRetryTime`) are now unused but left as
  harmless unset table fields rather than hunted down individually.
- `MoveCurZoneTiles` lost its entire zone-tile branch - it's now
  Base-only (just the continent-backdrop decision). Left unrenamed
  despite no longer matching its own name (every caller/comment already
  refers to it this way; a rename wasn't asked for).
- `MoveZoneTiles`'s own `zone ~= 0` branch and its `frms ==
  self.TileFrms` special case are now dead code in practice (nothing
  calls it that way any more) but deliberately NOT surgically cut out -
  this function is explicitly "kept verbatim, every branch unchanged"
  from the real source, and the dead branch is interleaved with the
  zone==0 (continent) branch that's still load-bearing, not cleanly
  separable without risking it.
- Icon-pool frame-level offsets (gather backdrop +4 through player
  marker +11) were NOT renumbered back down even though +3 is now
  fully unclaimed - folding Overlay back into +1 doesn't free anything
  those offsets need, and renumbering every one of them for no
  functional gain isn't worth the risk of a transcription slip.
- Title-bar `ArtMapCB` tooltip and the `/aatlas hideart` description
  string updated to describe Overlay ("each zone's own revealed
  overlay art, stitched across the continent") instead of the removed
  flat backdrop. DebugHideArt/ArtMapCB already gated Overlay
  independently of the old zone-tile drawing as of the previous
  follow-up (the Base split) - that half of the request was already
  satisfied going in.

**Known risk, flagged rather than silently accepted**: Base's own
continent backdrop (`ContFrms`) and Overlay now sit at the literal
same `FrameLevel` (both `ART_MAP_LEVEL_OFFSET`), and the two genuinely
co-occur - Overlay stitches "revealed" zone art on top of Base's flat
backdrop at the same continent-zoom range. This is the exact "same
FrameLevel, implementation-defined sibling order" situation build-order
step 18 already had to fix once (Art-vs-Terrain). Implemented literally
as asked rather than adding a small protective level offset, since
`ContFrms` are created once up front (`InitContinentFrames`, at window
open) while `OverlayFrms` are created/grown lazily starting the first
tick after that - in practice this should make Overlay's frames
consistently the newer same-level siblings and render on top, but
it's not a documented Blizzard guarantee. If live-testing shows Overlay
rendering BEHIND Base instead of on top of it, the fix is a small
explicit `levelAdd` bump via `GetOverlayFrame`'s existing parameter.

Deployed to the live mirror, verified byte-identical; paren/brace-
balance checked. Not yet live-tested - specifically needs confirming
(1) the current zone's own overlay art still renders correctly now
that it shares Art Map's slot, (2) the Art Map checkbox now toggles
Overlay on/off as expected, and (3) Overlay visibly renders ON TOP of
Base rather than behind it, per the risk noted above.

**How to apply**: [[project_alchemy_gps]] - the user's own naming for
a layer can diverge from what the code happens to call it, and when
that happens the fix is to follow the user's naming, not relitigate
it - "Art Map" meant the overlay art to the user from the start, even
though the code had already settled on calling that layer "Overlay"
and giving a different, older mechanism the "Art Map" name. Also:
removing a now-pointless per-tick API call (UpdateWorldArt) is worth
doing at the same time as removing its only consumer, not left as
"harmless dead weight" - it was still doing real work (C_Map calls,
texture assignment) every tick for a result nothing read.

**How to apply**: [[project_alchemy_gps]] - ground-truth runtime
diagnostics (a throttled debug log reading the addon's own live state)
settled this in one data point after two rounds of plausible-but-wrong
theorizing from re-reading source code alone. When a ported mechanic
silently no-ops with no visible error, prefer adding a cheap temporary
log at the exact early-return/lookup point over re-deriving the whole
call chain by inspection a third time - this is the second time this
step needed that method (`dbgoverlay`'s own addition, previous
follow-up, was the first) and the second time it paid off immediately.
Also: when a data file is ported from a named path with a clear,
singular reference ("Carbonite/Data/camelot/MapData/X.lua"), that
specificity can itself be a trap - it reads as authoritative precisely
because it's the only file with that logical name, when a
server/build-specific override can live inlined inside a completely
different file instead.

#### Same-day seventh follow-up: full 5-layer rework (Base/Art Map/Terrain each get their own level; Service Layer collapsed; Radar Layer moved above it)

The previous follow-up's flagged risk materialized: live screenshots
(`WoWScrnShot_111126_231058/102/110/112.jpg`) showed part of Hillsbrad
Foothills' Overlay art - the Durnholde Keep region - rendering BEHIND
Base's continent backdrop instead of on top of it, visible as a flat,
undetailed reddish-brown patch where Base's own texture showed through.
User's diagnosis, verbatim: *"you missed putting it on the art map
layer part of it is below the base part of it above."*

Rather than patch that one collision, the user redefined the whole
stack. Direct request, verbatim: *"there should be 5 parent layers
this is for just the map this doesnt count the base window it all sits
in or its buttons or controls / 1 The base -> the flat continent
backdrop / 2 Art Map -> Every zone's hand-catalogued 'revealed'
sub-region art, stitched across the whole continent / 3 Terrain
Texture -> Real close-zoom minimap detail tiles / 4 Service Layer ->
layers 4-7 the service icons quest markers goto and corpse trail
corpse dot and the player marker all live here the gathernodes and
their backdrop / 5 Radar Layer -> the sweeping radar green overlay and
our yellow dots for active gathering nodes / this is the layer order
to get the proper functionality moving forward from here not that each
layer works on its own."*

Two genuine ambiguities surfaced before implementing, both resolved by
direct follow-up questions rather than guessed at (this touches a part
of the code - the live-blip radar - that already caused one live
regression once, build-order step 17, when reparenting was tried
carelessly):

- **Where do gather-node icons belong?** Layer 4's own description
  names them, but layer 5's "yellow dots" sounded like it might too.
  User confirmed layer 4 is correct as literally written: the custom
  gather-node icons + black backdrop (sourced from WoWHead data) are
  always-visible and belong to Service Layer. Layer 5's "yellow dots"
  are the NATIVE Blizzard minimap's own harvest-node blips, picked up
  specifically through the Live Blip Radar patch - separate from this
  addon's own icons, and only visible while a gathering skill (e.g.
  Find Herbs) is actively tracked.
- **Should Radar Layer really render above Service Layer?** That
  reverses build-order step 17's fix, which deliberately raised this
  addon's own icons ABOVE the live-blip sweep after a user report that
  they were getting hidden underneath it. Asked directly, with that
  tradeoff spelled out; user confirmed: *"Yes, reverse it."* Radar
  Layer's whole purpose is seeing live native blips clearly, and the
  always-on Service icons sitting on top of them defeated that.

**Implementation, `MinimapEngine.lua`:**
- New level scheme, each a guaranteed-distinct `FrameLevel` (different
  literal levels are a deterministic WoW ordering rule, unlike
  same-level siblings - this is what actually fixes the Base-vs-Overlay
  collision, not just avoids it going forward): `BASE_LEVEL_OFFSET = 1`
  (new - Base no longer shares a level with anything),
  `ART_MAP_LEVEL_OFFSET = 2` (was 1), `TERRAIN_TILE_LEVEL_OFFSET = 3`
  (was 2), level 4 left deliberately unnamed/reserved, `SERVICE_LEVEL_OFFSET
  = 5` (new).
- `MoveCurZoneTiles` (Base's own draw function since the previous
  follow-up) now uses `BASE_LEVEL_OFFSET` instead of borrowing
  `ART_MAP_LEVEL_OFFSET`. `GetOverlayFrame` and Terrain's own tile
  function needed no code changes - they inherit their constants' new
  values automatically.
- Service Layer collapses 7 previously-distinct icon offsets onto ONE
  shared `SERVICE_LEVEL_OFFSET`, per the explicit "not that each layer
  works on its own" instruction: player marker (was +11), service
  icons (+6), quest markers (+7), goto/corpse trail arrows (+8),
  goto dot (+10), corpse dot (+10), gather-node icons (+5) all now
  share level 5. **Flagged, not fixed, same honest treatment as the
  Base/Overlay risk before it**: inter-item order WITHIN Service Layer
  (e.g. whether the player marker wins over a quest marker at the same
  pixel) is now implementation-defined - accepted because the user
  asked for the simplification knowing that, not because it's provably
  safe.
- GatherFrms' own backdrop (`level - 1`, unchanged code) needed no
  edit - `SERVICE_LEVEL_OFFSET` was deliberately set to 5, not 4,
  specifically so this still lands on the reserved level 4, clear of
  Terrain's level 3. Collapsing icons straight onto Terrain's old level
  would have made every gather-node backdrop visually collide with
  Terrain's own tiles.
- Radar Layer reversal: `RaiseIconsAboveLivePatch`/
  `RestoreIconsFromLivePatch` and their two small helpers (which used
  to bump Service icons to a strata above the live-blip patch) are
  removed outright, including their call sites in `UpdateLiveBlips` and
  `HideLiveBlips`. Instead, `UpdateLiveBlips`'s existing
  `MinimapSyncLayer` call now passes `aboveHost = true` - a parameter
  that function already had, previously always left `nil` - bumping
  `mm` (and `MMRadar`, which derives its own strata directly from
  `mm:GetFrameStrata()`) one strata tier above the window's own
  baseline strata whenever the live-blip patch is shown. Same proven
  strata mechanism this file already established in step 17, just
  pointed the other direction.

**Implementation, `MinimapWindow.lua`:**
- Reading `MinimapSyncLayer`'s strata math against `UI/Window.lua`'s
  default window strata (`"MEDIUM"`) surfaced a real, concrete
  regression the reversal above would otherwise cause: once Radar Layer
  can reach `"HIGH"` strata, it would also cover the title-bar chrome
  (zoom/settings/checkbox row), which had no explicit strata of its own
  and inherited the window's plain `"MEDIUM"` - the exact "my zoom
  buttons are gone" class of bug `CHROME_LEVEL_OFFSET` was already
  written once to prevent, just through strata instead of frame level.
  Fixed by explicitly setting all title-bar chrome to `"HIGH"` strata,
  so it always wins regardless of what strata Radar Layer reaches.
- Incidental one-line fix while touching this exact block: `baseCB`
  (added in the earlier same-day "Base" split follow-up) was missing
  from the `CHROME_LEVEL_OFFSET` frame-level loop entirely - added
  there too, alongside the new strata line.
- Updated the block's own stale comment (still described the old
  `+1`/`+10` offsets) to match the new scheme.

Also resolves, as a side effect of deleting the raise/restore
mechanism entirely: a previously-flagged, never-fixed gap noted in this
same changelog (`RaiseIconsAboveLivePatch`/`RestoreIconsFromLivePatch`
never touched `GotoFrm`/`CorpseFrm`) is now moot - nothing in Service
Layer gets touched by live-blip state any more, so there's no longer a
subset of icons that could inconsistently miss the raise.

Balance-checked, deployed to the live mirror, verified byte-identical.
Not yet live-tested - needs confirming: (1) Hillsbrad's Overlay art,
including the previously-broken Durnholde Keep region, now renders
fully on top of Base with no flat/wrong-colored patches; (2) all
Service Layer icon types still render correctly relative to each
other now sharing one level; (3) activating a gathering skill shows
the green radar sweep on top of Service icons, not hidden beneath
them (the deliberate reversal); (4) the title-bar zoom/settings/
checkbox row stays fully visible and clickable while the radar sweep
is active.

**How to apply**: [[project_alchemy_gps]] - when a flagged risk in a
previous entry actually materializes live, the fix isn't necessarily
to patch that one spot; check whether the user wants to redefine the
surrounding structure instead, since a point patch can leave the same
risk category elsewhere in the same file. Also: when a requested
change would reverse a previous, already-live-tested fix (here, step
17's icons-above-radar), surface the tradeoff explicitly and get
confirmation rather than silently either keeping the old behavior or
applying the new one - both answers were legitimate depending on what
Radar Layer is actually for, and only the user could resolve that.
Also: reasoning through a cross-hierarchy strata change by actually
reading the other side's defaults (`UI/Window.lua`'s `"MEDIUM"`
fallback) surfaced a real second-order regression (chrome buttons)
before it ever reached live testing - worth the extra read every time
a strata value is about to change, not just frame levels.

#### Same-day eighth follow-up: Art Map toggle didn't hide Overlay, and froze its pan position instead

Live-tested, user-reported: *"the zone overlay stiched map does not
turn on and off with the art map toggle box how ever when i do turn it
off i can no longer pan the zone stiched map, everything else appears
to be in order."*

Root cause: both places `Update()`'s `DETAIL_SCALE` gate needs to hide
Overlay ENTIRELY - the `DebugHideArt` branch, and the zoomed-in-past-
`DETAIL_SCALE` `else` branch - were calling `HideExtraOverlayFrames()`,
not a function built for this. That function only trims the TRAILING
EXCESS left over from `UpdateZoneOverlays`' own last real draw: it
hides frames from its freshly-reset `Next` up through the PREVIOUS
tick's stale `Used` count - the handful of frames a shrinking draw no
longer needs. Both gate branches correctly skip calling
`UpdateZoneOverlays` itself (to stop redrawing/repositioning while
hidden), but that also means `Next` stays frozen at "last real draw
count + 1" and `Used` stays frozen at an even older, usually smaller
count from the draw before that - so `HideExtraOverlayFrames`' own
trim range (`Next..Used`) was empty or near-empty on every single tick
once either branch took over. Nothing got hidden, and since
repositioning only happens inside `UpdateOverlay` (itself only called
from `UpdateZoneOverlays`), the frames never moved again either -
exactly "stuck visible, stuck in place," matching both halves of the
report at once.

Fix: new `HideAllOverlayFrames()` (`MinimapEngine.lua`, right after
`HideExtraOverlayFrames`) hides every frame from `1` through
`Next - 1` - the actual currently-drawn set, not the stale trim range -
then resets `Used = 0` and `Next = 1` so the bookkeeping is clean
either for the next tick (a no-op loop, since nothing gets drawn while
hidden) or for `UpdateZoneOverlays` to resume cleanly once re-enabled.
Both gate branches in `Update()` now call this instead of
`HideExtraOverlayFrames`; `HideExtraOverlayFrames` itself is untouched
and still correctly used for its original purpose, internally, at
`UpdateZoneOverlays`' own end.

Balance-checked, deployed to the live mirror, verified byte-identical.

**How to apply**: [[project_alchemy_gps]] - a frame-pool's own
"trim the excess" helper (built for shrinking an active redraw) is not
interchangeable with "hide everything" (for when the redraw is skipped
entirely) even though both end in the same `:Hide()` calls - the first
depends on being called every tick right after a fresh draw to have a
meaningful range to trim, and silently does nothing once that
assumption breaks. When a toggle needs to fully suppress a per-tick
drawing function, give it its own dedicated hide-everything path rather
than reusing that function's own internal cleanup step.
