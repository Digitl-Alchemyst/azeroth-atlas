"""Builds the shipped gathering database (Map/Data/Gather{Herb,Mining,Fish,
Treasure,Other}.lua): what's already there, plus every node source we have.
2026-11-25; saved data and the Other list added 2026-12-02.

    python Tools/one_off_imports/merge_gathermate_data.py              # everything found on this PC
    python Tools/one_off_imports/merge_gathermate_data.py --dry-run    # report only
    python Tools/one_off_imports/merge_gathermate_data.py --data path/to/GatherMate2_Data
    python Tools/one_off_imports/merge_gathermate_data.py --saved a.lua b.lua   # these saved files only
    python Tools/one_off_imports/merge_gathermate_data.py --no-saved   # GatherMate2_Data only

A one-off import: run it when a source has a real update (a new
GatherMate2_Data, a zone's worth of your own gathering). The game never
reads any of these sources; it reads the tables this writes.

Sources, merged in this order onto the shipped tables:
  1. GatherMate2_Data's Forever pack (herbs and ore; its forever folder has
     no fishing or treasure).
  2. GatherMate2's own recordings: GatherMate2.lua in each account's
     SavedVariables (GatherMate2{Herb,Mine,Fish,Treasure}DB).
  3. Azeroth Atlas's saved data (AzerothAtlas.lua): the in-game "Import
     from GatherMate2" copy (global.GatherImport) and the nodes you
     gathered (global.GatheredNodes, recorded by Map/GatherRecorder.lua).
Saved files are read as data with import_collected.py's parser, never run.

Duplicates (as before):
  - a node at a spot the table already has, under the same id: skipped;
  - under another id (spawn spots shared by Gold / Mithril, Truesilver /
    Thorium, Peacebloom / Silverleaf): kept at the same spot with the next
    free suffix (the packed coordinate's last two digits; GatherMate2's
    DecodeLoc ignores them);
  - within NEAR percent of a known node of the same id: the same node
    recorded a little apart, skipped;
  - everything else is added.
The map also drops same-species nodes within 7 yards when it draws
(MinimapEngine's CollectGatherZoneNodes).

Other: GatherMate2 keeps Un'Goro Dirt Piles, Bloodpetal Sprouts and Blood
of Heroes with its treasure. Their ids (Other in GatherNodeInfo.lua) go to
GatherOther.lua instead, from any source.

A recorded node whose name GatherNodeInfo.lua doesn't know has no id to be
stored under: it's listed and left out. Give it an id there first.
"""
import argparse
import glob
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DATA = ROOT / "Map" / "Data"
sys.path.insert(0, str(ROOT / "Tools"))
from import_collected import SavedVariablesParser  # noqa: E402

GAME = Path(r"G:\World of Warcraft\_forever_")
import addon_sources  # noqa: E402
# The addons' saved copies (addon_sources.py); --installed reads the game folder's.
DEFAULT_DATA = addon_sources.folder("GatherMate2_Data")
NEAR = 0.5          # zone percent, on both axes
# Azeroth, Kalimdor, Eastern Kingdoms: a node "recorded" on a continent map
# was picked up where no zone map applied; the map never draws those.
CONTINENTS = {947, 1414, 1415}

# kind: (GatherMate2_Data file, shipped file, shipped global, GatherMate2's own SavedVariable)
KINDS = {
    "Herb": ("HerbalismData.lua", "GatherHerb.lua", "AzerothAtlasHerbDB", "GatherMate2HerbDB"),
    "Mine": ("MiningData.lua", "GatherMining.lua", "AzerothAtlasMineDB", "GatherMate2MineDB"),
    "Fish": ("FishData.lua", "GatherFish.lua", "AzerothAtlasFishDB", "GatherMate2FishDB"),
    "Treasure": ("TreasureData.lua", "GatherTreasure.lua", "AzerothAtlasTreasureDB", "GatherMate2TreasureDB"),
    "Other": (None, "GatherOther.lua", "AzerothAtlasOtherDB", None),
}

# "[1413] = {" or "[1413] =  -- The Barrens" followed by "{" (GatherFish.lua).
ZONE_RE = re.compile(r"^\s*\[(\d+)\]\s*=\s*(?:\{\s*)?(?:--\s*(.*?))?\s*$")
NODE_RE = re.compile(r"^\s*\[(\d+)\]\s*=\s*(\d+),?\s*(?:--.*)?$")


def parse(path):
    """{zone: {coord: nodeID}} and {zone: comment} from a Lua table file."""
    db, notes, zone = {}, {}, None
    if not path.exists():
        return db, notes
    for line in path.read_text(encoding="utf-8").splitlines():
        m = NODE_RE.match(line)
        if m and zone is not None:
            db[zone][int(m.group(1))] = int(m.group(2))
            continue
        m = ZONE_RE.match(line)
        if m:
            zone = int(m.group(1))
            db.setdefault(zone, {})
            if m.group(2):
                notes[zone] = m.group(2)
    return db, notes


def node_info():
    """GatherNodeInfo.lua -> ({kind: {lower name: id}}, {kind: set(ids)})."""
    by_name, ids, kind = {}, {}, None
    for line in (DATA / "GatherNodeInfo.lua").read_text(encoding="utf-8").splitlines():
        m = re.match(r"^\s{4}(\w+) = \{\s*$", line)
        if m:
            kind = m.group(1)
            by_name.setdefault(kind, {})
            ids.setdefault(kind, set())
            continue
        m = re.match(r'^\s*\[(\d+)\] = \{ name = "([^"]+)"(.*)$', line)
        if m and kind:
            nid = int(m.group(1))
            ids[kind].add(nid)
            by_name[kind][m.group(2).lower()] = nid
            for v in re.findall(r'"([^"]+)"', m.group(3).split("variants", 1)[1] if "variants" in m.group(3) else ""):
                by_name[kind][v.lower()] = nid
    return by_name, ids


def spot(coord):
    """Packed coord -> (x, y) in zone percent, and the spot key (suffix dropped)."""
    return (coord // 1000000 / 100.0, coord % 1000000 // 100 / 100.0), coord - coord % 100


def merge(ours, src):
    added = shared = near = 0
    for zone, nodes in sorted(src.items()):
        table = ours.setdefault(zone, {})
        by_spot = {}
        points = []
        for coord, node in table.items():
            xy, key = spot(coord)
            by_spot.setdefault(key, set()).add(node)
            points.append((xy, node))
        for coord, node in sorted(nodes.items()):
            (x, y), key = spot(coord)
            here = by_spot.get(key)
            if here is not None:
                if node in here:
                    continue                    # already there
                free = next((key + s for s in range(1, 100) if key + s not in table), None)
                if free is None:
                    continue
                table[free] = node
                here.add(node)
                shared += 1
                continue
            if any(n == node and abs(x - a) < NEAR and abs(y - b) < NEAR for (a, b), n in points):
                near += 1
                continue
            table[key] = node
            by_spot[key] = {node}
            points.append(((x, y), node))
            added += 1
    return added, shared, near


def write(path, name, db, notes):
    lines = [name + " = {"]
    for zone in sorted(db):
        if not db[zone]:
            continue
        lines.append("\t[%d] = {%s" % (zone, ("  -- " + notes[zone]) if zone in notes else ""))
        for coord in sorted(db[zone]):
            lines.append("\t\t[%d] = %d," % (coord, db[zone][coord]))
        lines.append("\t},")
    lines.append("}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def clean(table):
    """A saved {mapId: {coord: id}} with only number keys (GatherMate2 keeps
    other things alongside)."""
    out = {}
    if not isinstance(table, dict):
        return out
    for zone, nodes in table.items():
        if isinstance(zone, int) and isinstance(nodes, dict):
            t = {c: n for c, n in nodes.items() if isinstance(c, int) and n is not None}
            if t:
                out[zone] = t
    return out


def count(db):
    return sum(map(len, db.values()))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--data", default=str(DEFAULT_DATA), help="the GatherMate2_Data folder ('' to skip)")
    ap.add_argument("--flavor", default="forever", help="its data folder (default: %(default)s)")
    ap.add_argument("--saved", nargs="*", help="SavedVariables files (default: every account's on this PC)")
    ap.add_argument("--no-saved", action="store_true", help="leave saved data out")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    by_name, info_ids = node_info()
    other_ids = info_ids.get("Other", set())
    ours, notes = {}, {}
    for kind, (_, out_name, _, _) in KINDS.items():
        ours[kind], notes[kind] = parse(DATA / out_name)
    before = {k: count(v) for k, v in ours.items()}

    # Shipped Treasure rows that are really Other move first.
    moved = 0
    for zone, nodes in ours["Treasure"].items():
        for coord in [c for c, n in nodes.items() if n in other_ids]:
            ours["Other"].setdefault(zone, {})[coord] = nodes.pop(coord)
            moved += 1
    if moved:
        print("moved %d shipped Treasure rows to Other (Un'Goro Dirt Pile, Bloodpetal Sprout, Blood of Heroes)" % moved)

    sources = []   # (label, kind, {zone: {coord: id}})

    if args.data:
        src_dir = Path(args.data) / args.flavor
        if src_dir.is_dir():
            toc = next(Path(args.data).glob("*.toc"), None)
            version = toc and re.search(r"^## Version: *(.+)$", toc.read_text(encoding="utf-8"), re.M)
            label = "GatherMate2_Data %s" % (version.group(1).strip() if version else "")
            for kind, (src_name, _, _, _) in KINDS.items():
                if src_name and (src_dir / src_name).exists():
                    sources.append((label, kind, parse(src_dir / src_name)[0]))
        else:
            print("no %s folder in %s: GatherMate2_Data skipped" % (args.flavor, args.data))

    unknown = {}
    if not args.no_saved:
        files = args.saved
        if files is None:
            files = sorted(glob.glob(str(GAME / "WTF" / "Account" / "*" / "SavedVariables" / "AzerothAtlas.lua"))
                           + glob.glob(str(GAME / "WTF" / "Account" / "*" / "SavedVariables" / "GatherMate2.lua")))
        for f in files:
            text = Path(f).read_text(encoding="utf-8", errors="replace").lstrip("\ufeff")
            try:
                saved = SavedVariablesParser(text).assignments()
            except (ValueError, IndexError) as e:
                print("  skipped %s: %s" % (f, e))
                continue
            account = Path(f).parent.parent.name
            for kind, (_, _, _, own) in KINDS.items():
                if own and own in saved:
                    sources.append(("GatherMate2's recordings (%s)" % account, kind, clean(saved[own])))
            glob_ = (saved.get("AzerothAtlasDB") or {}).get("global") or {}
            imp = (glob_.get("GatherImport") or {}).get("nodes") or {}
            for kind in KINDS:
                if kind in imp:
                    sources.append(("Azeroth Atlas import (%s)" % account, kind, clean(imp[kind])))
            for kind, maps in (glob_.get("GatheredNodes") or {}).items():
                if kind not in KINDS or not isinstance(maps, dict):
                    continue
                table = {}
                for zone, nodes in maps.items():
                    if not isinstance(zone, int) or not isinstance(nodes, dict):
                        continue
                    for coord, nid in nodes.items():
                        if isinstance(nid, str):       # recorded by name: GatherNodeInfo didn't know it then
                            nid = by_name.get(kind, {}).get(nid.lower()) or by_name.get("Other", {}).get(nid.lower())
                            if nid is None:
                                unknown[(kind, nodes[coord])] = unknown.get((kind, nodes[coord]), 0) + 1
                                continue
                        if isinstance(coord, int):
                            table.setdefault(zone, {})[coord] = nid
                sources.append(("your gathering (%s)" % account, kind, table))

    off_map, no_info = {}, {}
    for label, kind, table in sources:
        # Other's ids, from wherever they come.
        split = {"Other": {}, kind: {}}
        for zone, nodes in table.items():
            if zone in CONTINENTS:
                off_map[label] = off_map.get(label, 0) + len(nodes)
                continue
            for coord, nid in nodes.items():
                if nid not in info_ids.get(kind, ()) and nid not in other_ids:
                    no_info[(kind, nid)] = no_info.get((kind, nid), 0) + 1
                into = "Other" if nid in other_ids else kind
                split[into].setdefault(zone, {})[coord] = nid
        for into, part in split.items():
            if not part:
                continue
            new_zones = sorted(set(part) - set(ours[into]))
            added, shared, near = merge(ours[into], part)
            print("%-9s %-42s %6d nodes: %5d added, %3d at a shared spot, %5d near a known one%s"
                  % (into, label, count(part), added, shared, near,
                     ("; new zones %s" % new_zones) if new_zones and added else ""))

    for (kind, name), n in sorted(unknown.items()):
        print("left out: %d %s node(s) named %r - no id in GatherNodeInfo.lua" % (n, kind, name))
    for label, n in sorted(off_map.items()):
        print("left out: %d node(s) from %s recorded on a continent map, not a zone" % (n, label))
    for (kind, nid), n in sorted(no_info.items()):
        print("note: %d %s node(s) with id %s, which GatherNodeInfo.lua doesn't name (kept, bag icon)" % (n, kind, nid))

    print()
    for kind, (_, out_name, global_name, _) in KINDS.items():
        after = count(ours[kind])
        print("%-20s %6d -> %6d" % (out_name, before[kind], after))
        if not args.dry_run and (after != before[kind] or not (DATA / out_name).exists() or (kind == "Treasure" and moved)):
            write(DATA / out_name, global_name, ours[kind], notes[kind])
    if args.dry_run:
        print("(dry run: nothing written)")


if __name__ == "__main__":
    main()
