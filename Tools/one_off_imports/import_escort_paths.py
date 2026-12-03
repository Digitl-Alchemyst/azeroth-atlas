"""Exact escort paths, and where mobs ambush them, from the classic server
scripts (2026-11-19; ambushes 2026-11-20).

    python Tools/one_off_imports/import_escort_paths.py

Writes Tools/one_off_imports/snapshots/escort_paths.json, which Tools/one_off_imports/gen_escort_routes.py reads:
    "maps":   { "<uiMap>": [instance map, minX, minY, maxX, maxY] }
              each classic zone map's world bounds
    "walks":  { "<npc id>": [[worldX, worldY], ...] }
              every NPC with a scripted walk, its points in order
    "ambush": { "<npc id>": [[worldX, worldY], ...] }
              the points of that walk where the script sends mobs at the
              escort (or brings in the fight it ends with), in order
    "quests": { "<quest id>": {"npc": id, "who": name, "walk": [...], "ambush": [...]} }
              one stretch of a longer walk that is that quest's escort
              (QUEST_LEGS below)

Sources (downloaded each run, nothing kept):
  - AzerothCore's world database: script_waypoint (escorts scripted in
    C++) and waypoints (SmartAI escorts) - the world coordinates of each
    point the NPC walks to, in order; smart_scripts - a waypoint reached
    that summons (straight away or through an action list); and
    creature_template, for each NPC's C++ script name.
  - AzerothCore's C++ zone scripts (src/server/scripts, Eastern Kingdoms
    and Kalimdor, via a shallow sparse git clone): the escort's
    WaypointReached cases that summon or spawn an ambush.
  - WoW Forever's own UiMapAssignment table (wago.tools, product "wowf"):
    each zone map's world bounds, for world -> zone percent. Read from
    the wago snapshot (wago.py); --download takes the newest build.
The classic escorts walk the same way on WoW Forever. WoW Forever's new
escorts aren't in any server project - those are traced by hand as hand
fixes (field `route`, Tools/quest_db/fixes).
"""
import csv
import io
import json
import math
import re
import shutil
import subprocess
import tempfile
import sys
import urllib.request

import wago
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent / "snapshots" / "escort_paths.json"
ACORE_GIT = "https://github.com/azerothcore/azerothcore-wotlk.git"
ACORE = "https://raw.githubusercontent.com/azerothcore/azerothcore-wotlk/master/data/sql/base/db_world/"
WAGO = "https://wago.tools/"
SIMPLIFY = 3        # yards: points closer than this to the line are dropped

# A walk that holds more than one escort: quest -> (npc, first point, last
# point, who - for the line's tooltip). The Gizelton caravan loops Desolace; its script hires guards for
# Bodyguard for Hire at point 77 and ends it at 103 (north -> south), and
# for Gizelton Caravan at 208 and ends it at 235 (south -> north).
QUEST_LEGS = {
    5821: (11625, 77, 103, "Gizelton Caravan"),
    5943: (11625, 208, 235, "Gizelton Caravan"),
}

# SmartAI actions that bring mobs: summon creature, summon creature group.
SMART_SUMMON = (12, 107)
# A C++ waypoint case that does any of these brings mobs; one that only
# summons a vendor (the Gizelton caravan's shop stops) doesn't count.
CPP_SUMMON = re.compile(r"\b(?:\w*Summon\w*|DoSpawn\w*|\w*Ambush\w*|SpawnCreature)\s*\(")
CPP_NOT = re.compile(r"VENDOR|SELLER")


def fetch(url):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (AzerothAtlas data tool)"})
    with urllib.request.urlopen(req, timeout=120) as r:
        return r.read().decode("utf-8")


def bounds():
    """uiMap -> (instance map, minX, minY, maxX, maxY) for whole-zone maps:
    the wago snapshot's (wago.py), or with --download the newest build's."""
    download = "--download" in sys.argv
    build = wago.build("wowf", download)
    out = {}
    for r in wago.table("UiMapAssignment", "wowf", build, download):
        if (r["UiMin_0"], r["UiMin_1"], r["UiMax_0"], r["UiMax_1"]) != ("0", "0", "1", "1"):
            continue
        ui = int(r["UiMapID"])
        if ui not in out:
            out[ui] = (int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]),
                       float(r["Region_3"]), float(r["Region_4"]))
    return build, out


def waypoints():
    """npc id -> {point id: (worldX, worldY)}; script_waypoint wins over
    waypoints (an NPC in both walks the C++ one)."""
    wp = {}
    for prio, name in ((0, "script_waypoint.sql"), (1, "waypoints.sql")):
        for m in re.finditer(r"\((\d+),(\d+),(-?[\d.]+),(-?[\d.]+),(-?[\d.]+),", fetch(ACORE + name)):
            wp.setdefault((prio, int(m.group(1))), {})[int(m.group(2))] = (float(m.group(3)), float(m.group(4)))
    out = {}
    for (prio, npc), pts in sorted(wp.items()):
        out.setdefault(npc, pts)
    return out


def smart_ambushes():
    """npc id -> point ids where its SmartAI summons on reaching them."""
    row = re.compile(r"\((-?\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),(\d+),((?:-?[\d.]+,){6})(\d+),"
                     r"((?:-?[\d.]+,){6})(\d+),((?:-?[\d.]+,){4})((?:-?[\d.]+,){4})'((?:[^'\\]|\\.)*)'\)")
    rows = {}
    for m in row.finditer(fetch(ACORE + "smart_scripts.sql")):
        e, st, rid, link, ev = (int(m.group(i)) for i in (1, 2, 3, 4, 5))
        rows.setdefault((e, st), {})[rid] = dict(
            ev=ev, link=link, act=int(m.group(10)),
            ep=[float(v) for v in m.group(9).rstrip(",").split(",")],
            ap=[float(v) for v in m.group(11).rstrip(",").split(",")])

    def in_list(lid, depth=0):
        if depth > 3:
            return False
        for r in rows.get((lid, 9), {}).values():
            if r["act"] in SMART_SUMMON or (r["act"] == 80 and in_list(int(r["ap"][0]), depth + 1)):
                return True
        return False

    def summons(e, r, seen=()):
        if r["act"] in SMART_SUMMON:
            return True
        if r["act"] == 80 and in_list(int(r["ap"][0])):
            return True
        if r["act"] in (87, 88) and any(v > 0 and in_list(int(v)) for v in r["ap"]):
            return True
        nr = r["link"] and r["link"] not in seen and rows.get((e, 0), {}).get(r["link"])
        return bool(nr) and summons(e, nr, seen + (r["link"],))

    out = {}
    for (e, st), rs in rows.items():
        if st != 0:
            continue
        for r in rs.values():
            if r["ev"] == 40 and r["ep"][0] > 0 and summons(e, r):
                out.setdefault(e, set()).add(int(r["ep"][0]))
    return out


def block_after(text, i):
    """The {...} block that starts at the first { after i."""
    j = text.index("{", i)
    depth = 0
    for k in range(j, len(text)):
        if text[k] == "{":
            depth += 1
        elif text[k] == "}":
            depth -= 1
            if depth == 0:
                return text[j:k + 1]
    return text[j:]


def cpp_ambushes(wanted):
    """npc id -> point ids where its C++ escort script summons. wanted:
    the NPCs with a script_waypoint walk."""
    names = {}
    t = fetch(ACORE + "creature_template.sql")
    for m in re.finditer(r"\((\d+),(?:[^()']|'(?:[^'\\]|\\.)*')*?,'(\w*)',(?:-?\d+|NULL)\)", t):
        if m.group(2) and int(m.group(1)) in wanted:
            names[int(m.group(1))] = m.group(2)
    tmp = Path(tempfile.mkdtemp(prefix="acore_"))
    out = {}
    try:
        subprocess.run(["git", "clone", "-q", "--depth", "1", "--filter=blob:none", "--sparse", ACORE_GIT, str(tmp / "ac")],
                       check=True)
        subprocess.run(["git", "-C", str(tmp / "ac"), "sparse-checkout", "set",
                        "src/server/scripts/EasternKingdoms", "src/server/scripts/Kalimdor"], check=True)
        src = [p.read_text(encoding="utf-8", errors="replace")
               for p in (tmp / "ac" / "src" / "server" / "scripts").rglob("*.cpp")]
        for npc, name in names.items():
            for text in src:
                start = text.find("class " + name)
                if start < 0:
                    continue
                nxt = text.find("class npc_", start + 10)
                sect = text[start: nxt if nxt > 0 else len(text)]
                w = re.search(r"void WaypointReached\(uint32 \w+[^)]*\)\s*(?:override)?", sect)
                if not w:
                    break
                body = block_after(sect, w.end())
                for cm in re.finditer(r"((?:case\s+(\d+)\s*:\s*)+)(.*?)(?=\bcase\s+\d+\s*:|default\s*:|\Z)", body, re.S):
                    code = cm.group(3)
                    if CPP_SUMMON.search(code) and not CPP_NOT.search(code):
                        out.setdefault(npc, set()).update(int(x) for x in re.findall(r"case\s+(\d+)", cm.group(1)))
                break
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    return out


def simplify(p, eps):
    """Douglas-Peucker: keep the points that bend the line."""
    if len(p) < 3:
        return p
    a, b = p[0], p[-1]
    ax, ay = b[0] - a[0], b[1] - a[1]
    L = math.hypot(ax, ay)

    def d(c):
        if L < 1e-9:
            return math.hypot(c[0] - a[0], c[1] - a[1])
        return abs(ax * (a[1] - c[1]) - ay * (a[0] - c[0])) / L
    i, m = max(((i, d(c)) for i, c in enumerate(p[1:-1], 1)), key=lambda t: t[1])
    return simplify(p[:i + 1], eps)[:-1] + simplify(p[i:], eps) if m > eps else [a, b]


def rnd(pts):
    return [[round(x, 1), round(y, 1)] for x, y in pts]


def main():
    build, B = bounds()
    W = waypoints()
    amb = smart_ambushes()
    for npc, ids in cpp_ambushes(set(W)).items():
        amb.setdefault(npc, set()).update(ids)
    # The tables don't say which continent a walk is on (Kalimdor and the
    # Eastern Kingdoms share world coordinates), so the walks stay in world
    # coordinates; gen_escort_routes.py puts them on the quest's continent.
    maps = {str(u): [b[0]] + [round(v, 1) for v in b[1:]] for u, b in B.items() if b[0] in (0, 1)}
    walks = {str(npc): rnd(simplify([pts[k] for k in sorted(pts)], SIMPLIFY)) for npc, pts in W.items()}
    ambush = {str(npc): rnd([W[npc][k] for k in sorted(ids) if k in W[npc]])
              for npc, ids in amb.items() if npc in W and any(k in W[npc] for k in ids)}
    quests = {}
    for qid, (npc, a, b, who) in QUEST_LEGS.items():
        pts = W.get(npc, {})
        leg = [pts[k] for k in sorted(pts) if a <= k <= b]
        if len(leg) >= 2:
            quests[str(qid)] = {"npc": npc, "who": who, "walk": rnd(simplify(leg, SIMPLIFY)),
                                "ambush": rnd([pts[k] for k in sorted(amb.get(npc, ())) if a <= k <= b and k in pts])}
    OUT.write_text(json.dumps({"_source": "AzerothCore script_waypoint, waypoints, smart_scripts, creature_template,"
                                          " C++ zone scripts; wowf %s UiMapAssignment" % build,
                               "maps": maps, "walks": walks, "ambush": ambush, "quests": quests},
                              separators=(",", ":")), encoding="utf-8")
    print("wowf build %s: %d zone maps; %d NPC walks, %d with ambushes; %d quest legs (%s)" % (
        build, len(maps), len(walks), len(ambush), len(quests), OUT.name))


if __name__ == "__main__":
    main()
