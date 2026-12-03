"""Escort routes for the quest map overlay (2026-11-19).

    python Tools/one_off_imports/gen_escort_routes.py [--report]

Writes Tools/quest_db/seed/QuestDBRoutes.lua (the quest database build
makes Quest/Data from it): for every escort quest we have a row
for, the line from where the escort starts to where it ends, drawn as the
quest's objective while it's in the log (Quest/QuestOverlay.lua).

Where the route comes from, first that has one:
  - the giver has a recorded walking path (QuestieDB waypoints - a
    caravan that is the escort): that path, as a "caravan" (drawn like an
    escort, but it loops, so no end patch).
  - the escorted NPC's scripted walk from the classic server scripts
    (Tools/one_off_imports/snapshots/escort_paths.json, made by Tools/one_off_imports/import_escort_paths.py): the
    exact way it walks. The NPC is the giver, or one QuestieDB lists as
    starting it, or one the quest's text names; its walk only counts if
    it begins at the giver or at that NPC's own spawn.
  - otherwise it's start -> destination, flagged approx (a straight line):
      start        the quest's giver (our row's Start)
      destination  QuestieDB's event point (triggerEnd: where the game
                   counts the escort done), else our row's objective
                   area, else the turn-in NPC when the quest text says
                   the escort goes to them (DEST_IS_END below).
Hand-traced routes (Wowhead pins, the player's own run) are hand fixes
(field `route`, Tools/quest_db/fixes), which win over these.
"""
import argparse
import json
import math
import re
from pathlib import Path

from questie_db import QuestieDB

ROOT = Path(__file__).resolve().parents[2]
ADDONS = ROOT.parent
# 2026-12-02: QuestieDB as installed in the game (kept up to date there).
import addon_sources  # noqa: E402
# The addons' saved copies (addon_sources.py); --installed reads the game folder's.
GAME_ADDONS = addon_sources.root("QuestieDB")
SEED = ROOT / "Tools" / "quest_db" / "seed"
OUT = SEED / "QuestDBRoutes.lua"

# Picked by the wording of the quest's objective / event text.
ESCORT_WORDS = re.compile(
    r"escort|safely|to safety|escape|accompan|lead .* (?:to|back|out)|guide .* (?:to|back|out)"
    r"|help .* (?:to|back|reach|out)|get .* out|protect .* (?:until|out)",
    re.I)

# Escorts whose text doesn't say so (event text is just a name).
ALSO_ESCORTS = {
    660,    # Hints of a New Plague? - Kinelory
    1440,   # Return to Vahlarriel - "Rescue Dalinda Malem"
    2904,   # A Fine Mess - "Kernobee Rescue"
    4121,   # Precarious Predicament - "Prisoner Transport" (Grark Lorkrub)
}

# Matched by the words but not escorts (reviewed 2026-11-19).
NOT_ESCORTS = {
    122,    # Underbelly Scales - gather
    1249,   # The Missing Diplomat - subdue Tapoke Jahn
    3525,   # Extinguishing the Idol - hold one spot in Razorfen Downs
    4122,   # Grark Lorkrub - go and find him (4121 is the escort)
    6608,   # You Too Good. - fishing
    6661,   # Deeprun Rat Roundup - flute
    7583,   # Suppression - a Doomguard
    93383,  # Contents Under Pressure - a pack
    96674,  # Ewe Wandered Off - sheep
    98093,  # Field to Clear - kill
}

# Escorts whose turn-in NPC is where the escort ends (the text says so).
DEST_IS_END = {
    94556,  # Jom-jom's Escape: "to Clugfist at Bolder'ok"
    96811,  # Escaping the Shadows: "back to Nethergarde Keep"
    93585,  # This Light of Mine: "to The Harborage"
    99144,  # Seeking Refuge: Bareth Dawnstone, out of Crusader's Outpost
}

START_RE = re.compile(r'Start="(\d+)\|(\d+)\|\d+\|([\d.]+)\|([\d.]+)"')
END_RE = re.compile(r'End="(\d+)\|(\d+)\|\d+\|([\d.]+)\|([\d.]+)"')
OBJ1_RE = re.compile(r'\[1\]=\{("[^}]*)\}')
ROW_RE = re.compile(r'"([^"|]*)\|(\d+)\|(\d+)\|([\d.]+)\|([\d.]+)(?:\|([\d.]+)\|([\d.]+))?"')


def our_rows():
    rows = {}
    for f in sorted(SEED.glob("QuestDB[0-9]*.lua")):
        for m in re.finditer(r"^\[(\d+)\]=\{Quest=\[=\[([^\]]*)\]=\](.*)$", f.read_text(encoding="utf-8"), re.M):
            rows[int(m.group(1))] = (m.group(2).split("|"), m.group(3))
    return rows


def patrols():
    text = (SEED / "QuestDBRules.lua").read_text(encoding="utf-8")
    text = text.split("QuestData.Patrols = {", 1)[1].split("\n}", 1)[0]
    return {int(a): b for a, b in re.findall(r'^\[(\d+)\]="([^"]*)"', text, re.M)}


def load_exact():
    """Tools/one_off_imports/snapshots/escort_paths.json -> (maps, walks, ambushes, quest legs)."""
    f = Path(__file__).resolve().parent / "snapshots" / "escort_paths.json"
    if not f.exists():
        return {}, {}, {}, {}
    d = json.loads(f.read_text(encoding="utf-8"))
    return ({int(u): b for u, b in d["maps"].items()},
            {int(n): w for n, w in d["walks"].items()},
            {int(n): a for n, a in d.get("ambush", {}).items()},
            {int(q): v for q, v in d.get("quests", {}).items()})


def pack(pieces):
    """[(uiMap, [(x, y), ...]), ...] -> "map:x,y;x,y|map:..." """
    return "|".join("%d:%s" % (u, ";".join("%g,%g" % (round(x, 2), round(y, 2)) for x, y in pts))
                    for u, pts in pieces)


def place_points(points, pieces, maps):
    """World points (ambushes) -> "map:x,y;..." on the maps the route's
    pieces are on (the first that holds each point)."""
    out = []
    for wx, wy in points:
        for u, _ in pieces:
            _, minX, minY, maxX, maxY = maps[u]
            zx, zy = (maxY - wy) / (maxY - minY) * 100, (maxX - wx) / (maxX - minX) * 100
            if 0 <= zx <= 100 and 0 <= zy <= 100:
                if out and out[-1][0] == u:
                    out[-1][1].append((zx, zy))
                else:
                    out.append((u, [(zx, zy)]))
                break
    return pack(out) if out else None


def project(walk, maps, cont, home):
    """World points -> [(uiMap, [(x, y), ...]), ...] on that continent:
    start on the quest's own zone (home) when the walk starts in it; stay in
    the current zone while a point is in it, else the smallest zone map that
    holds it."""
    def area(u):
        _, minX, minY, maxX, maxY = maps[u]
        return (maxX - minX) * (maxY - minY)
    by_size = sorted((u for u, b in maps.items() if b[0] == cont), key=area)
    def pct(u, wx, wy):
        _, minX, minY, maxX, maxY = maps[u]
        return (maxY - wy) / (maxY - minY) * 100, (maxX - wx) / (maxX - minX) * 100

    out, cur = [], None
    zx, zy = pct(home, *walk[0])
    if 0 <= zx <= 100 and 0 <= zy <= 100:
        cur = home
        out.append((home, []))
    for wx, wy in walk:
        for u in ([cur] if cur else []) + [u for u in by_size if u != cur]:
            zx, zy = pct(u, wx, wy)
            if 0 <= zx <= 100 and 0 <= zy <= 100:
                if u == cur:
                    out[-1][1].append((zx, zy))
                else:
                    if cur:
                        # Into another zone: the old piece runs on to this
                        # point (held to its map's edge), so no gap.
                        px, py = pct(cur, wx, wy)
                        out[-1][1].append((min(100, max(0, px)), min(100, max(0, py))))
                    cur = u
                    out.append((u, [(zx, zy)]))
                break
    return [(u, pts) for u, pts in out if len(pts) >= 2]


def exact_route(q, qid, giver, smap, sx, sy, blob, maps, walks, names, ambushes):
    """The escorted NPC's scripted walk as (path, how, who, ambush), or
    Nones."""
    if smap not in maps:
        return None, None, None, None
    cont = maps[smap][0]
    cands = [giver]
    st = q.value("Quest", qid, 2)
    if isinstance(st, list) and st and isinstance(st[0], list):
        cands += [i for i in st[0] if isinstance(i, int)]
    for n, ids in names.items():
        if re.search(r"\b" + re.escape(n) + r"\b", blob):
            cands += ids
    for npc in dict.fromkeys(cands):
        if npc not in walks:
            continue
        pieces = project(walks[npc], maps, cont, smap)
        if not pieces:
            continue
        u0, (x0, y0) = pieces[0][0], pieces[0][1][0]
        homes = [(smap, sx, sy)]
        for area, coords in (q.value("Npc", npc, 7) or {}).items():
            ui = q.ui_map(area)
            homes += [(ui, c[0], c[1]) for c in coords if isinstance(c, list) and len(c) == 2]
        if not any(u == u0 and math.hypot(x - x0, y - y0) <= 3 for u, x, y in homes):
            continue
        amb = ambushes.get(npc) and place_points(ambushes[npc], pieces, maps)
        return pack(pieces), "%s's scripted walk" % q.name("Npc", npc), q.name("Npc", npc), amb
    return None, None, None, None


def area_center(rows_text):
    """Middle of an objective's rows (strips and points), on its first map."""
    pts, zone = [], None
    for name, z, typ, x, y, w, h in ROW_RE.findall(rows_text):
        z, x, y = int(z), float(x), float(y)
        if not (x or y):
            continue
        zone = zone or z
        if z != zone:
            continue
        if int(typ) >= 35 and w:
            x += float(w) / 10.02 / 2
            y += float(h) / 6.68 / 2
        pts.append((x, y))
    if not pts:
        return None
    return zone, sum(p[0] for p in pts) / len(pts), sum(p[1] for p in pts) / len(pts)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--report", action="store_true")
    args = ap.parse_args()

    q = QuestieDB(GAME_ADDONS / "QuestieDB")
    rows = our_rows()
    walks = patrols()
    maps, scripted, ambushes, legs = load_exact()
    names = {}
    for npc in scripted:
        n = q.name("Npc", npc)
        if n and len(n) > 3:
            names.setdefault(n.lower(), []).append(npc)
    out, report = [], []
    for qid in sorted(rows):
        head, rest = rows[qid]
        if qid in NOT_ESCORTS:
            continue
        text = q.value("Quest", qid, 8)
        text = " ".join(t for t in (text or []) if isinstance(t, str))
        trig = q.value("Quest", qid, 9)
        trig_text = trig[0] if isinstance(trig, list) and trig and isinstance(trig[0], str) else ""
        if qid not in ALSO_ESCORTS and not ESCORT_WORDS.search(trig_text + " " + text):
            continue
        title = head[0]
        sm = START_RE.search(rest)
        if not sm:
            report.append((qid, title, "SKIP no giver position"))
            continue
        giver, smap, sx, sy = int(sm.group(1)), int(sm.group(2)), float(sm.group(3)), float(sm.group(4))

        # One stretch of a longer scripted walk (the Gizelton caravan's two
        # escorts): that stretch, and its ambushes.
        leg = legs.get(qid)
        if leg and smap in maps:
            pieces = project(leg["walk"], maps, maps[smap][0], smap)
            if pieces:
                who = leg.get("who") or q.name("Npc", leg["npc"])
                out.append((qid, title, "escort", pack(pieces), False, "%s's scripted walk (its leg)" % who, who,
                            place_points(leg["ambush"], pieces, maps)))
                continue

        # A giver that walks: its path is the escort.
        if giver in walks:
            # "caravan": an escort with no one end (it loops), so no end
            # patch.
            out.append((qid, title, "caravan", walks[giver], False, "giver's recorded path", q.name("Npc", giver), None))
            continue

        # The escorted NPC's scripted walk: the exact way.
        path, how, who, amb = exact_route(q, qid, giver, smap, sx, sy, (trig_text + " " + text).lower(),
                                          maps, scripted, names, ambushes)
        if path:
            out.append((qid, title, "escort", path, False, how, who, amb))
            continue

        dest, how = None, None
        if isinstance(trig, list) and len(trig) > 1 and isinstance(trig[1], dict):
            for area, coords in trig[1].items():
                ui = q.ui_map(area)
                if ui and coords and isinstance(coords[0], list):
                    dest, how = (ui, coords[0][0], coords[0][1]), "event point"
                    break
        if not dest:
            om = OBJ1_RE.search(rest)
            c = om and area_center(om.group(1))
            if c and ((c[1] - sx) ** 2 + (c[2] - sy) ** 2) ** 0.5 > 3:
                dest, how = c, "objective area"
        if not dest and qid in DEST_IS_END:
            em = END_RE.search(rest)
            if em:
                dest, how = (int(em.group(2)), float(em.group(3)), float(em.group(4))), "turn-in NPC"
        if not dest:
            report.append((qid, title, "SKIP no destination known"))
            continue
        if dest[0] != smap:
            report.append((qid, title, "SKIP destination on another map (%d -> %d)" % (smap, dest[0])))
            continue
        dist = ((dest[1] - sx) ** 2 + (dest[2] - sy) ** 2) ** 0.5
        if dist < 2:
            report.append((qid, title, "SKIP destination at the giver"))
            continue
        path = "%d:%g,%g;%g,%g" % (smap, round(sx, 2), round(sy, 2), round(dest[1], 2), round(dest[2], 2))
        # The giver is who you escort, as a rule.
        out.append((qid, title, "escort", path, True, how, q.name("Npc", giver), None))

    lines = [
        "-- AUTO-GENERATED by Tools/one_off_imports/gen_escort_routes.py. Do not edit by hand;",
        "-- hand-traced routes are hand fixes (field `route`, Tools/quest_db/fixes).",
        "-- Sources: QuestieDB (event points, NPC waypoints), the classic server",
        "-- scripts' escort walks (Tools/one_off_imports/snapshots/escort_paths.json) and our quest rows.",
        "--",
        "-- Quest id -> { kind, objective index, path [, approx] }: the line an",
        "-- escort follows, drawn as that objective while the quest is in the log.",
        "--   path    \"mapId:x,y;x,y;...\" in zone percent; \"|\" between zones",
        "--   approx  true: just start -> destination (the real path isn't known)",
        "--   who     who walks it, for the line's tooltip (\"Jom-jom's path\")",
        "--   ambush  \"mapId:x,y;...\": where the script sends mobs at the escort",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.QuestData = AzerothAtlas.QuestData or {}",
        "local QuestData = AzerothAtlas.QuestData",
        "",
        "QuestData.Routes = {",
    ]
    def lua_str(s):
        return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

    for qid, title, kind, path, approx, how, who, amb in out:
        lines.append('[%d]={"%s",1,"%s"%s%s%s}, -- %s (%s)' % (
            qid, kind, path, ",approx=true" if approx else "",
            ",who=" + lua_str(who) if who else "",
            ',ambush="%s"' % amb if amb else "", title, how))
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print("escort routes: %d (%d exact, %d start->destination); skipped %d" % (
        len(out), sum(1 for o in out if not o[4]), sum(1 for o in out if o[4]), len(report)))
    if args.report:
        for qid, title, kind, path, approx, how, who, amb in out:
            print("  %6d %-34s %-22s %s" % (qid, title[:34], how, path[:60]))
        for qid, title, why in report:
            print("  %6d %-34s %s" % (qid, title[:34], why))


if __name__ == "__main__":
    main()
