"""Build Map/Data/CaveMaps.lua: Blizzard's own maps of open-world caves and
mines ("microdungeon" maps), drawn over the zone when the player is inside.

2026-11-24 (user: in Maraudon's outer caves "our map goes blank ... render
a full map of the cave marking the new entrance"; issue #3).

Where the data comes from (wago.tools):
  - The art: Forever's own client files
    (interface/worldmap/microdungeon/<zone>/<cave>/<cave><n>_1..12.blp,
    4x3 tiles of 256 px, the map being their top-left 1002x668).
  - Forever's map tables have no rows for these maps, so where each one
    lies in the world comes from MoP Classic's (product wow_classic):
    UiMapArtTile.FileDataID -> UiMapXMapArt -> UiMap -> UiMapAssignment
    (Region_0/3 = world X min/max, Region_1/4 = world Y min/max). Only
    maps whose 12 tiles all ship with Forever are kept.
  - The parent zone and its world rectangle: Forever's own UiMap /
    UiMapAssignment, so the cave lands in the same zone percent the
    engine already uses.
  - Floor names: MoP Classic's UiMapGroupMember.
  - Instance portals: AzerothCore's areatrigger_teleport "exit" rows -
    where you land when you leave the instance, a few yards outside the
    portal (Maraudon purple lands at -1187.0, 2876.0; the user's
    /aatlas where outside it read -1184.9, 2878.0).

Run:  python -E -s Tools/one_off_imports/gen_cave_maps.py
Reads the snapshot (wago.py: snapshots/wago/, the pinned builds, and
snapshots/azerothcore/areatrigger_teleport.sql); nothing is downloaded.
      python -E -s Tools/one_off_imports/gen_cave_maps.py --download
fetches the newest Forever and MoP Classic builds into new snapshot folders
first (a few minutes: wago's file search is slow), for a resync.
"""
import re
import sys
from collections import defaultdict
from pathlib import Path

import wago

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Map" / "Data" / "CaveMaps.lua"
ACORE = "https://raw.githubusercontent.com/azerothcore/azerothcore-wotlk/master/data/sql/base/db_world/"
ACORE_SNAPSHOT = Path(__file__).resolve().parent / "snapshots" / "azerothcore" / "areatrigger_teleport.sql"
DOWNLOAD = "--download" in sys.argv

# Instance portals to mark: areatrigger_teleport id -> (label, tint r, g, b).
# Exits only (target map 0/1); jump-down exits and the second Deadmines
# exit are left out, as are Caverns of Time's TBC/WotLK instances.
PORTALS = {
    3126: ("Maraudon - purple portal (The Wicked Grotto)", 0.80, 0.50, 1.00),
    3131: ("Maraudon - orange portal (Foulspore Cavern)", 1.00, 0.60, 0.20),
    288: ("Uldaman", None, None, None),
    322: ("Gnomeregan", None, None, None),
    226: ("Wailing Caverns", None, None, None),
    119: ("The Deadmines", None, None, None),
    602: ("Scarlet Monastery - Graveyard", None, None, None),
    604: ("Scarlet Monastery - Cathedral", None, None, None),
    606: ("Scarlet Monastery - Armory", None, None, None),
    608: ("Scarlet Monastery - Library", None, None, None),
    1470: ("Blackrock Spire", None, None, None),
    1472: ("Blackrock Depths", None, None, None),
    2890: ("Molten Core", None, None, None),
}

# Floor names where Blizzard's don't say enough. Maraudon's two outer
# maps are named after the wings in MoP's tables, but each holds the
# OTHER wing's portal (67 "The Wicked Grotto" has the orange exit, 68
# "Foulspore Cavern" the purple one), so they're named by the portal
# they hold instead.
LABELS = {
    67: "Maraudon - orange portal side",
    68: "Maraudon - purple portal side",
}


def table(name, build):
    product = "wowf" if build.startswith("1.") else "wow_classic"
    return wago.table(name, product, build, DOWNLOAD)


def areatrigger_teleport():
    """AzerothCore's instance exits, from the snapshot (or downloaded into it)."""
    if DOWNLOAD or not ACORE_SNAPSHOT.exists():
        text = wago.fetch(ACORE + "areatrigger_teleport.sql")
        ACORE_SNAPSHOT.parent.mkdir(parents=True, exist_ok=True)
        ACORE_SNAPSHOT.write_text(text, encoding="utf-8", newline="")
    return ACORE_SNAPSHOT.read_text(encoding="utf-8")


def portals():
    """[(id, mapId, worldX, worldY)] for the PORTALS exits."""
    out = []
    for line in areatrigger_teleport().splitlines():
        line = line.strip()
        if not line.startswith("(") or "'" not in line:
            continue
        q1, q2 = line.index("'"), line.rindex("'")
        tid = int(line[1:q1].rstrip(","))
        if tid not in PORTALS:
            continue
        nums = line[q2 + 2:].rstrip("),;").split(",")
        out.append((tid, int(nums[0]), float(nums[1]), float(nums[2])))
    missing = set(PORTALS) - {p[0] for p in out}
    assert not missing, f"portals not in areatrigger_teleport: {missing}"
    return out


def main():
    wowf, mop = wago.build("wowf", DOWNLOAD), wago.build("wow_classic", DOWNLOAD)
    print("Forever", wowf, "/ MoP Classic", mop, "(downloading)" if DOWNLOAD else "(snapshot)")

    # Forever: art files present, zones and their world rectangles.
    fpaths = wago.files("interface/worldmap/microdungeon", "wowf", wowf, DOWNLOAD)
    fzones = {int(r["ID"]): r["Name_lang"] for r in table("UiMap", wowf) if r["Type"] == "3"}
    by_name = {}
    for z, n in sorted(fzones.items()):
        by_name.setdefault(n, z)
    fbounds = {}
    for r in table("UiMapAssignment", wowf):
        if (r["UiMin_0"], r["UiMin_1"], r["UiMax_0"], r["UiMax_1"]) != ("0", "0", "1", "1"):
            continue
        ui = int(r["UiMapID"])
        if ui in fzones and ui not in fbounds:
            fbounds[ui] = (int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]),
                           float(r["Region_3"]), float(r["Region_4"]))

    # MoP Classic: cave maps, their art and world placement.
    um = {int(r["ID"]): r for r in table("UiMap", mop)}
    art_files = defaultdict(set)
    for r in table("UiMapArtTile", mop):
        art_files[int(r["UiMapArtID"])].add(int(r["FileDataID"]))
    xm = defaultdict(set)
    for r in table("UiMapXMapArt", mop):
        xm[int(r["UiMapID"])].add(int(r["UiMapArtID"]))
    asg = defaultdict(list)
    for r in table("UiMapAssignment", mop):
        asg[int(r["UiMapID"])].append(r)
    floor_names = {}
    for r in table("UiMapGroupMember", mop):
        floor_names.setdefault(int(r["UiMapID"]), r["Name_lang"])
    exits = portals()

    caves = []
    for m, arts in sorted(xm.items()):
        r = um.get(m)
        if not r or r["Type"] not in ("4", "5", "6"):
            continue
        fs = set().union(*(art_files[a] for a in arts))
        if len(fs) != 12 or not fs <= set(fpaths):
            continue
        world = [a for a in asg[m] if a["MapID"] in ("0", "1")]
        if not world:
            continue
        a = world[0]
        cont = int(a["MapID"])
        x0, y0, x1, y1 = (float(a[k]) for k in ("Region_0", "Region_1", "Region_3", "Region_4"))
        bases = {re.sub(r"_\d+\.blp$", "", fpaths[f]) for f in fs}
        assert len(bases) == 1, (m, bases)
        base = bases.pop()
        # The parent zone in MoP's tables, matched to Forever's by name.
        # Zone rectangles overlap (Wailing Caverns' centre is inside
        # Durotar's), so containment is only the fallback.
        zone, p, seen = None, m, set()
        while p in um and p not in seen:
            seen.add(p)
            p = int(um[p]["ParentUiMapID"])
            if p in um and um[p]["Type"] == "3":
                zone = by_name.get(um[p]["Name_lang"])
                break
        if zone is None or zone not in fbounds:
            cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
            best = None
            for z, (zc, zx0, zy0, zx1, zy1) in fbounds.items():
                if zc == cont and zx0 <= cx <= zx1 and zy0 <= cy <= zy1:
                    area = (zx1 - zx0) * (zy1 - zy0)
                    if best is None or area < best[0]:
                        best = (area, z)
            if not best:
                print("  no Forever zone for", r["Name_lang"], m)
                continue
            zone = best[1]
            print("  zone by position:", r["Name_lang"], m, "->", fzones[zone])
        _, zx0, zy0, zx1, zy1 = fbounds[zone]

        def pct(wx, wy):
            return round(100 * (zy1 - wy) / (zy1 - zy0), 3), round(100 * (zx1 - wx) / (zx1 - zx0), 3)

        left, top = pct(x1, y1)
        right, bottom = pct(x0, y0)
        pins = []
        for tid, pm, px, py in exits:
            if pm == cont and x0 <= px <= x1 and y0 <= py <= y1:
                label, cr, cg, cb = PORTALS[tid]
                pins.append((label, *pct(px, py), cr, cg, cb))
        caves.append({
            "id": m, "zone": zone, "zoneName": fzones[zone], "name": r["Name_lang"],
            "floor": LABELS.get(m) or floor_names.get(m), "art": base,
            "rect": (left, top, right, bottom), "portals": pins,
        })

    lines = [
        "---------------------------------------------------------------------------------------",
        "-- Azeroth Atlas | Map/Data/CaveMaps.lua",
        "--",
        "-- GENERATED by Tools/one_off_imports/gen_cave_maps.py (see its header). Do not edit by hand -",
        "-- re-run the tool. Read by Map/MinimapEngine.lua (cave maps, 2026-11-24).",
        f"-- Forever build {wowf}, placements from MoP Classic {mop}.",
        "--   { id = MoP uiMap, zone = Forever uiMap, name, floor, art = tile path",
        "--     without \"_1..12\", l, t, r, b = zone percent,",
        "--     portals = { {label, x, y, r, g, b}, ... } (zone percent, tint or nil) }",
        "---------------------------------------------------------------------------------------",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.CaveMaps = {",
    ]

    def q(s):
        return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

    for c in sorted(caves, key=lambda c: (c["zoneName"], c["name"], c["id"])):
        # Client paths are case-insensitive; the file list gives them lower case.
        art = "Interface\\" + "\\".join(c["art"].split("/")[1:])
        l, t, rr, b = c["rect"]
        lines.append(f"\t{{ id = {c['id']}, zone = {c['zone']}, name = {q(c['name'])}, "
                     f"floor = {q(c['floor']) if c['floor'] else 'nil'}, -- {c['zoneName']}")
        lines.append(f"\t\tart = {q(art)},")
        lines.append(f"\t\tl = {l:g}, t = {t:g}, r = {rr:g}, b = {b:g},")
        if c["portals"]:
            lines.append("\t\tportals = {")
            for label, px, py, cr, cg, cb in c["portals"]:
                tint = f", {cr:g}, {cg:g}, {cb:g}" if cr is not None else ""
                lines.append(f"\t\t\t{{ {q(label)}, {px:g}, {py:g}{tint} }},")
            lines.append("\t\t},")
        lines.append("\t},")
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(caves)} cave maps -> {OUT.relative_to(ROOT)}")
    for c in caves:
        print(f"  {c['zoneName']}: {c['name']} ({c['id']}) {c['floor'] or ''} {c['rect']} portals {len(c['portals'])}")


if __name__ == "__main__":
    main()
