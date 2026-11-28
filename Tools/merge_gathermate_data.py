"""Merges GatherMate2_Data's WoW Forever nodes into the shipped gathering
tables (Map/Data/Gather{Herb,Mining,Fish,Treasure}.lua). 2026-11-25.

    python Tools/merge_gathermate_data.py                 # the installed copy
    python Tools/merge_gathermate_data.py path/to/GatherMate2_Data
    python Tools/merge_gathermate_data.py --dry-run       # report only

Why a merge and not a copy: the shipped tables came from an older
community "Forever" pack with more nodes than the official
GatherMate2_Data (Nevcairiel's, v42.0: "Add support for Forever", a
WoWHead extraction). The official one has fewer nodes overall but adds
zones and nodes the old pack lacked (Mount Hyjal 2482, more Riverglades
and Shen'dralas, Forever's own Demonsage and Heavy Thorium Vein). So:

  - every shipped node is kept;
  - a source node at a spot the table already has, under another node
    type (spawn spots shared by Gold / Mithril, Truesilver / Thorium,
    Peacebloom / Silverleaf), is kept as well: the packed coordinate's
    last two digits are free (GatherMate2's DecodeLoc ignores them), so it
    goes in at the same spot with the next free suffix;
  - a source node within NEAR percent of a shipped node of the same type
    is the same node recorded a little apart - skipped, so the map doesn't
    show it twice;
  - everything else is added.

The source files are only read as text (`[coord] = nodeID,` lines), never
run. Only kinds the source has are touched (its Forever folder has no
fishing or treasure).
"""
import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DEFAULT_SRC = Path(r"G:\World of Warcraft\_forever_\Interface\AddOns\GatherMate2_Data")
NEAR = 0.5          # zone percent, on both axes

# (source file, shipped file, shipped global)
KINDS = [
    ("HerbalismData.lua", "GatherHerb.lua", "AzerothAtlasHerbDB"),
    ("MiningData.lua", "GatherMining.lua", "AzerothAtlasMineDB"),
    ("FishData.lua", "GatherFish.lua", "AzerothAtlasFishDB"),
    ("TreasureData.lua", "GatherTreasure.lua", "AzerothAtlasTreasureDB"),
]

ZONE_RE = re.compile(r"^\s*\[(\d+)\]\s*=\s*\{\s*$")
NODE_RE = re.compile(r"^\s*\[(\d+)\]\s*=\s*(\d+),?\s*$")


def parse(path):
    db, zone = {}, None
    for line in path.read_text(encoding="utf-8").splitlines():
        m = ZONE_RE.match(line)
        if m:
            zone = int(m.group(1))
            db.setdefault(zone, {})
            continue
        m = NODE_RE.match(line)
        if m and zone is not None:
            db[zone][int(m.group(1))] = int(m.group(2))
    return db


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


def write(path, name, db):
    lines = [name + " = {"]
    for zone in sorted(db):
        if not db[zone]:
            continue
        lines.append("\t[%d] = {" % zone)
        for coord in sorted(db[zone]):
            lines.append("\t\t[%d] = %d," % (coord, db[zone][coord]))
        lines.append("\t},")
    lines.append("}")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src", nargs="?", default=str(DEFAULT_SRC), help="the GatherMate2_Data folder")
    ap.add_argument("--flavor", default="forever", help="its data folder (default: %(default)s)")
    ap.add_argument("--dry-run", action="store_true")
    args = ap.parse_args()

    src_dir = Path(args.src) / args.flavor
    if not src_dir.is_dir():
        raise SystemExit("no %s folder in %s" % (args.flavor, args.src))
    toc = next(Path(args.src).glob("*.toc"), None)
    version = toc and re.search(r"^## Version: *(.+)$", toc.read_text(encoding="utf-8"), re.M)
    print("source: %s (%s)" % (src_dir, version.group(1).strip() if version else "version?"))

    for src_name, out_name, global_name in KINDS:
        src_path = src_dir / src_name
        if not src_path.exists():
            print("%-18s not in the source, left as it is" % out_name)
            continue
        out_path = ROOT / "Map" / "Data" / out_name
        ours = parse(out_path)
        before = sum(map(len, ours.values()))
        src = parse(src_path)
        new_zones = sorted(set(src) - set(ours))
        added, shared, near = merge(ours, src)
        after = sum(map(len, ours.values()))
        print("%-18s %6d -> %6d nodes: %d added, %d at a shared spot, %d skipped as near a known one; new zones %s"
              % (out_name, before, after, added, shared, near, new_zones or "none"))
        if not args.dry_run:
            write(out_path, global_name, ours)


if __name__ == "__main__":
    main()
