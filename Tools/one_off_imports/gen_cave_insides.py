"""Each cave's doorways, and which quests happen inside caves (2026-12-03).

User, in Shadow Hold: "for quest like these that happen in a cave can you fold
the routing into the cave entrance until the map opens either by entering or
by clicking it open then show the quest otherwise the quest should just sit
at a point on the entrance ... then go back and add this support for all cave
quest that happen in blizzard mapped caves from mop and that whole system".

Every cave the addon has a map for (Map/Data/CaveMaps.lua, Blizzard's maps
placed from MoP Classic's tables; Map/Data/CaveMapsBuilt.lua, built by
gen_wmo_cave_maps.py) is a model (WMO) placed in the world. Blizzard's caves
name theirs: MoP's UiMapAssignment.WMODoodadPlacementID is the placement's
id in Forever's own map tiles too. Built caves find theirs by model and mouth
(gen_wmo_cave_maps.find_placement). Then:

  1. Doorways: the openings (portals) between the model's indoor parts and
     its outdoor ones, which is where the game's indoors flag flips (wmo.py,
     doorways). Shadow Hold's is 8 yards from where the user stood in its
     doorway. -> Map/Data/CaveDoors.lua. The engine adds them after the
     hand-placed and recorded mouths (Map/Data/CaveExits.lua), so a checked
     one wins; the cave's pin and the folded quests stand on the first.
  2. Who's inside: AzerothCore's creature and object spawns. Unlike the quest
     data they have heights, so a spawn is inside when it stands in one of
     the model's indoor parts (wmo.py, inside_part), and not when it's on the
     ground over it.
  3. Which quests happen inside. A part of a quest - its giver ("s"), its
     turn-in ("e"), or objective n (the n-th of its row in Quest/Data, as the
     game numbers them) - is inside a cave when more of its spawns are
     inside than stand outside over the cave's footprint (its rectangle; a
     built cave's own cells), and one of the part's own places on the map
     is over the cave (an item that drops all over the world folds nothing
     anywhere else). QuestieDB says which NPCs, objects and items each part
     is; an item's spawns are its droppers'.
     An objective QuestieDB gives no NPC or object for (scout through a mine)
     counts as inside when AzerothCore's trigger for the quest is.
     -> Tools/quest_db/seed/QuestDBCaves.lua, QuestData.CaveParts, which the
     quest database build passes on (hand fix `cave` corrects a quest).
     The objective rows are read from Quest/Data, the build's own output, so
     the numbers match the game's; the parts don't change any row.

Run:  python Tools/one_off_imports/gen_cave_insides.py
Reads the snapshots (snapshots/wago/: map tiles and models;
snapshots/azerothcore/spawns.zip) and the installed QuestieDB; nothing is
downloaded. Then run python Tools/quest_db/build.py.
      python Tools/one_off_imports/gen_cave_insides.py --download
fetches what the snapshots lack (a new cave's tiles and model; AzerothCore's
spawn tables when spawns.zip is missing or --acore is given too).
"""
import csv
import io
import math
import re
import sys
import zipfile
from collections import defaultdict
from pathlib import Path

from lupa.lua51 import LuaRuntime

import addon_sources
import gen_wmo_cave_maps as built_tool
import wago
import wmo
from questie_db import (ITEM_NPC_DROPS, ITEM_OBJECT_DROPS, QUEST_FINISHED_BY, QUEST_OBJECTIVES,
                        QUEST_STARTED_BY, QuestieDB, _array)

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
CAVE_FILES = [ROOT / "Map" / "Data" / "CaveMaps.lua", ROOT / "Map" / "Data" / "CaveMapsBuilt.lua"]
OUT_DOORS = ROOT / "Map" / "Data" / "CaveDoors.lua"
OUT_SEED = ROOT / "Tools" / "quest_db" / "seed" / "QuestDBCaves.lua"
QUEST_DATA = ROOT / "Quest" / "Data"
MOP_ASSIGN = HERE / "snapshots" / "wago" / "wow_classic-5.5.4.71089" / "UiMapAssignment.csv"
ACORE = "https://raw.githubusercontent.com/azerothcore/azerothcore-wotlk/master/data/sql/base/db_world/"
ACORE_ZIP = HERE / "snapshots" / "azerothcore" / "spawns.zip"
DOWNLOAD = "--download" in sys.argv
ACORE_FETCH = "--acore" in sys.argv

DOOR_MERGE_YD = 30     # doorways closer than this are one (a mouth can be several openings side by side)
DOOR_MARGIN = 2        # zone percent past a cave's rectangle a doorway may lie (MinimapEngine's CAVE_EXIT_MARGIN)
MASK_SLACK = built_tool.MASK_SLACK
CONTINENTS = {0: "azeroth", 1: "kalimdor"}


# ---------------------------------------------------------------------------
# AzerothCore's spawns (with heights) and quest triggers
# ---------------------------------------------------------------------------

def _rows(sql):
    """The value rows of a dumped table: lists of fields (the leading numeric
    ones are all this reads, so a comment's commas don't matter)."""
    for line in sql.splitlines():
        if line.startswith("("):
            yield line.strip().rstrip(",;").strip("()").split(",")


def acore():
    """{"creature": {id: [(map, x, y, z)]}, "gameobject": {...},
    "trigger": {id: (map, x, y, z, radius)}, "trigger_quest": {id: quest}},
    from spawns.zip (written from AzerothCore's tables with --download --acore)."""
    if ACORE_FETCH or not ACORE_ZIP.exists():
        if not DOWNLOAD:
            raise SystemExit("%s is missing: run with --download --acore" % ACORE_ZIP)
        out = {}
        sql = wago.fetch(ACORE + "creature.sql")
        out["creature.csv"] = ["%s,%s,%s,%s,%s" % (i, f[4], f[10], f[11], f[12])
                               for f in _rows(sql) if f[4] in ("0", "1") and f[8].strip() == "1"
                               for i in {f[1], f[2], f[3]} - {"0"}]
        sql = wago.fetch(ACORE + "gameobject.sql")
        out["gameobject.csv"] = ["%s,%s,%s,%s,%s" % (f[1], f[2], f[7], f[8], f[9])
                                 for f in _rows(sql) if f[2] in ("0", "1") and f[6].strip() == "1"]
        sql = wago.fetch(ACORE + "areatrigger.sql")
        out["areatrigger.csv"] = [",".join(f[:6]) for f in _rows(sql) if f[1] in ("0", "1")]
        sql = wago.fetch(ACORE + "areatrigger_involvedrelation.sql")
        out["areatrigger_involvedrelation.csv"] = [",".join(f[:2]) for f in _rows(sql)]
        ACORE_ZIP.parent.mkdir(parents=True, exist_ok=True)
        with zipfile.ZipFile(ACORE_ZIP, "w", zipfile.ZIP_DEFLATED) as z:
            z.writestr("README.txt", "AzerothCore (azerothcore-wotlk, master, data/sql/base/db_world), maps 0 and 1:\n"
                       "creature.csv / gameobject.csv: entry,map,x,y,z (phase 1 only);\n"
                       "areatrigger.csv: entry,map,x,y,z,radius; areatrigger_involvedrelation.csv: trigger,quest.\n"
                       "Written by Tools/one_off_imports/gen_cave_insides.py --download --acore.\n")
            for name, lines in out.items():
                z.writestr(name, "\n".join(lines) + "\n")
    data = {"creature": defaultdict(list), "gameobject": defaultdict(list), "trigger": {}, "trigger_quest": {}}
    with zipfile.ZipFile(ACORE_ZIP) as z:
        for kind in ("creature", "gameobject"):
            for row in csv.reader(io.TextIOWrapper(z.open(kind + ".csv"), encoding="utf-8")):
                data[kind][int(row[0])].append((int(row[1]), float(row[2]), float(row[3]), float(row[4])))
        for row in csv.reader(io.TextIOWrapper(z.open("areatrigger.csv"), encoding="utf-8")):
            data["trigger"][int(row[0])] = (int(row[1]), float(row[2]), float(row[3]), float(row[4]), float(row[5]))
        for row in csv.reader(io.TextIOWrapper(z.open("areatrigger_involvedrelation.csv"), encoding="utf-8")):
            data["trigger_quest"][int(row[0])] = int(row[1])
    return data


# ---------------------------------------------------------------------------
# The caves: entries, models, footprints, doorways
# ---------------------------------------------------------------------------

def lua_tables():
    """The addon's cave entries and quest rows, read with the game's own files."""
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("AzerothAtlas = {}; _G.AzerothAtlas = AzerothAtlas")
    for f in CAVE_FILES:
        lua.execute(f.read_text(encoding="utf-8"))
    rows = {}
    for f in sorted(QUEST_DATA.glob("QuestDB[0-9].lua")) + [QUEST_DATA / "QuestDBExtras.lua", QUEST_DATA / "QuestDBRules.lua"]:
        lua.execute(f.read_text(encoding="utf-8"))
    data = lua.eval("AzerothAtlas.QuestData")
    for chunk in data["Chunks"].values():
        for qid, row in chunk().items():
            rows[int(qid)] = row
    extra = {name: {int(k): str(v) for k, v in data[name].items()} for name in ("StartAlts", "EndAlts", "StartItems")}
    return lua.eval("AzerothAtlas.CaveMaps"), rows, extra


class Cave:
    """One cave model placed in the world, and its maps (floors)."""

    def __init__(self, key, cont, placement, root):
        self.key, self.cont, self.pl, self.root = key, cont, placement, root
        self.floors = []           # [(entry, to_world, to_pct)]
        boxes = [g["box"] for g in root["groups"]]
        self.reach = max(math.hypot(max(abs(b[0]), abs(b[3])), max(abs(b[1]), abs(b[4]))) for b in boxes) + 20

    @property
    def id(self):
        return self.floors[0][0]["id"]

    @property
    def name(self):
        return self.floors[0][0]["name"]

    def near(self, x, y):
        return math.hypot(x - self.pl.p["x"], y - self.pl.p["y"]) <= self.reach

    def inside(self, x, y, z):
        return wmo.inside_part(self.root, *self.pl.local(x, y, z)) is not None

    def over(self, x, y):
        """Is world x, y over the cave's footprint (a floor's rectangle; a
        built cave's own cells, give or take MASK_SLACK)?"""
        return any(self.over_pct(e["zone"], *to_pct(x, y)) for e, _, to_pct in self.floors)

    def over_pct(self, zone, px, py):
        """The same for zone percent px, py in uiMap `zone`."""
        for e, _, _ in self.floors:
            if e["zone"] != zone or not (e["l"] <= px <= e["r"] and e["t"] <= py <= e["b"]):
                continue
            mask = e["mask"]
            if not mask:
                return True
            rows, cols = len(mask), len(mask[0])
            i = int((px - e["l"]) / (e["r"] - e["l"]) * cols)
            j = int((py - e["t"]) / (e["b"] - e["t"]) * rows)
            for jj in range(max(0, j - MASK_SLACK), min(rows, j + MASK_SLACK + 1)):
                if "#" in mask[jj][max(0, i - MASK_SLACK):i + MASK_SLACK + 1]:
                    return True
        return False


def tiles_under(x0, y0, x1, y1):
    """Every map tile a world rectangle reaches."""
    (ax, ay), (bx, by) = wmo.tile_of(x0, y0), wmo.tile_of(x1, y1)
    return [(tx, ty) for tx in range(min(ax, bx), max(ax, bx) + 1) for ty in range(min(ay, by), max(ay, by) + 1)]


def by_area_name(name, cont, tiles, version):
    """A cave whose placement MoP's tables name isn't in Forever's tiles
    (rebuilt after Classic: Night Web's Hollow, Frostmane Hold): the model
    in those tiles that Forever's own tables give the cave's area to
    (AreaTable name -> WMOAreaTable -> the model's id)."""
    areas = {r["ID"] for r in wago.table("AreaTable", "wowf", version, DOWNLOAD) if r["AreaName_lang"] == name}
    wmo_ids = {int(r["WMOID"]) for r in wago.table("WMOAreaTable", "wowf", version, DOWNLOAD) if r["AreaTableID"] in areas}
    for tx, ty in tiles:
        for p in wmo.models_placed(wmo.obj0(CONTINENTS[cont], tx, ty, version, DOWNLOAD)):
            if "fdid" in p and wmo.wmo_root(wago.casc(p["fdid"], "wowf", version, DOWNLOAD)).get("wmoId") in wmo_ids:
                return p
    return None


def load_caves(entries, version):
    mop = defaultdict(list)
    for r in csv.DictReader(open(MOP_ASSIGN, encoding="utf-8")):
        if r["WMODoodadPlacementID"] != "0":
            mop[r["UiMapID"]].append(r)
    built = {c["key"]: c for c in built_tool.CAVES}
    caves = {}
    for e in entries:
        if isinstance(e["id"], str):
            spec = built[e["id"]]
            pl, _ = built_tool.find_placement(spec, version)
            cont = {"azeroth": 0, "kalimdor": 1}[spec["continent"]]
        else:
            rs = mop.get(str(e["id"]))
            if not rs:
                print("  %s (%s): no model in MoP's tables, skipped" % (e["name"], e["id"]))
                continue
            uid, cont = int(rs[0]["WMODoodadPlacementID"]), int(rs[0]["MapID"])
            x0, y0, x1, y1 = (float(rs[0]["Region_%d" % i]) for i in (0, 1, 3, 4))
            pl = None
            tiles = tiles_under(x0, y0, x1, y1)
            for tx, ty in tiles:
                for p in wmo.models_placed(wmo.obj0(CONTINENTS[cont], tx, ty, version, DOWNLOAD)):
                    if p["uid"] == uid and "fdid" in p:
                        pl = wmo.Placement(p)
                if pl:
                    break
            if not pl:
                p = by_area_name(e["name"], cont, tiles, version)
                if not p:
                    print("  %s (%s): placement %d not in Forever's map tiles, nor a model with its area; skipped"
                          % (e["name"], e["id"], uid))
                    continue
                pl = wmo.Placement(p)
                print("  %s (%s): found by its area name (MoP's placement %d isn't in Forever)" % (e["name"], e["id"], uid))
        key = pl.p["uid"]
        if key not in caves:
            root = wmo.wmo_root(wago.casc(pl.p["fdid"], "wowf", version, DOWNLOAD))
            caves[key] = Cave(key, cont, pl, root)
        to_world, to_pct = built_tool.zone_converters(e["zone"], version)
        caves[key].floors.append((e, to_world, to_pct))
    return list(caves.values())


def doors(cave):
    """{cave id: [(x, y)]}: the doorways in each floor's own zone percent,
    those within DOOR_MARGIN of its rectangle."""
    pts = []
    for c in wmo.doorways(cave.root):
        wx, wy, _ = cave.pl.world(*c)
        if all(math.hypot(wx - a, wy - b) > DOOR_MERGE_YD for a, b in pts):
            pts.append((wx, wy))
    out = {}
    for e, _, to_pct in cave.floors:
        mine = []
        for wx, wy in pts:
            x, y = to_pct(wx, wy)
            if e["l"] - DOOR_MARGIN <= x <= e["r"] + DOOR_MARGIN and e["t"] - DOOR_MARGIN <= y <= e["b"] + DOOR_MARGIN:
                mine.append((round(x, 2), round(y, 2)))
        out[e["id"]] = mine
    return out


# ---------------------------------------------------------------------------
# Quests
# ---------------------------------------------------------------------------

def part_spawns(q, sp, quest_id):
    """{part: [(map, x, y, z)]} for a quest's giver "s", turn-in "e" and its
    objectives by lower-case name: QuestieDB's ids, AzerothCore's spawns."""
    def item_spawns(item, depth=0):
        out = []
        for npc in _array(q.table("Item", item, ITEM_NPC_DROPS)).values():
            out += sp["creature"].get(npc, [])
        for obj in _array(q.table("Item", item, ITEM_OBJECT_DROPS)).values():
            out += sp["gameobject"].get(obj, [])
        return out

    def entity(kind, ident):
        if kind == "Npc":
            return sp["creature"].get(ident, [])
        if kind == "Object":
            return sp["gameobject"].get(ident, [])
        return item_spawns(ident)

    parts = {}
    for key, field in (("s", QUEST_STARTED_BY), ("e", QUEST_FINISHED_BY)):
        groups = _array(q.table("Quest", quest_id, field))
        found = []
        for g, kind in ((1, "Npc"), (2, "Object"), (3, "Item")):
            for ident in _array(groups.get(g)).values():
                if isinstance(ident, int):
                    found += entity(kind, ident)
        parts[key] = found
    objectives = {}
    groups = _array(q.table("Quest", quest_id, QUEST_OBJECTIVES))
    for g, kind in ((1, "Npc"), (2, "Object"), (3, "Item")):
        for entry in _array(groups.get(g)).values():
            entry = _array(entry)
            ident = entry.get(1)
            if isinstance(ident, int):
                found = entity(kind, ident)
                for name in {q.name(kind, ident).lower(), (entry.get(2) or "").lower()} - {""}:
                    objectives.setdefault(name, []).extend(found)
    for entry in _array(groups.get(5)).values():       # kill credit: several NPCs as one
        entry = _array(entry)
        found, names = [], set()
        for ident in _array(entry.get(1)).values():
            if isinstance(ident, int):
                found += entity("Npc", ident)
                names.add(q.name("Npc", ident).lower())
        if isinstance(entry.get(3), str):
            names.add(entry[3].lower())
        for name in names:
            objectives.setdefault(name, []).extend(found)
    return parts, objectives


def which_caves(spawns, caves):
    """The caves a set of spawns is inside: more of them inside than stand
    outside over its footprint (a tie would hide real outdoor places)."""
    out = []
    for c in caves:
        ins = outs = 0
        for m, x, y, z in spawns:
            if m != c.cont or not c.near(x, y):
                continue
            if c.inside(x, y, z):
                ins += 1
            elif c.over(x, y):
                outs += 1
        if ins > outs:
            out.append((c, ins, outs))
    return out


def row_objectives(row):
    """[(index, lower-case name)] of a quest row's objectives."""
    out = []
    objs = row["Objectives"]
    if objs is None:
        return out
    for i, lst in objs.items():
        first = lst[1] if lst is not None and lst[1] is not None else ""
        out.append((int(i), str(first).split("|")[0].lower()))
    return sorted(out)


def part_spots(qid, row, extra):
    """{part: [(zone, x, y)]}: where the map puts each part of a quest - its
    giver and alternates (and a start item's drop spots), its turn-ins, and
    each objective's places (an area's middle)."""
    def se(s):
        f = str(s).split("|")
        try:
            return [(int(f[1]), float(f[3]), float(f[4]))]
        except (IndexError, ValueError):
            return []

    out = {"s": [], "e": []}
    for key, field, alts in (("s", "Start", "StartAlts"), ("e", "End", "EndAlts")):
        if row[field] is not None:
            out[key] += se(row[field])
        for s in extra[alts].get(qid, "").split(";"):
            out[key] += se(s) if s else []
    for part in extra["StartItems"].get(qid, "").split("|")[3:]:
        zone, _, pts = part.partition(":")
        for xy in pts.split(";"):
            if "," in xy and zone.isdigit():
                x, y = xy.split(",")
                out["s"].append((int(zone), float(x), float(y)))
    objs = row["Objectives"]
    for i, lst in (objs.items() if objs is not None else ()):
        spots = []
        for s in (lst.values() if lst is not None else ()):
            f = str(s).split("|")
            try:
                zone, typ, x, y = int(f[1]), int(f[2]), float(f[3]), float(f[4])
            except (IndexError, ValueError):
                continue
            if typ > 33 and len(f) >= 7:      # an area: its middle (QuestCatalog's GetObjectiveGeo)
                x += float(f[5]) / 1002 * 50
                y += float(f[6]) / 668 * 50
            spots.append((zone, x, y))
        out[int(i)] = spots
    return out


def classify(rows, extra, caves, sp, q):
    triggers = defaultdict(list)
    for t, quest in sp["trigger_quest"].items():
        if t in sp["trigger"]:
            m, x, y, z, _ = sp["trigger"][t]
            triggers[quest].append((m, x, y, z))
    out = {}
    for qid in sorted(rows):
        if not q.scalars("Quest", qid):
            continue
        spots = part_spots(qid, rows[qid], extra)
        # Only caves the part's own map places are over: an item dropped
        # all over the world folds nothing anywhere else.
        def over(key):
            return [c for c in caves if any(c.over_pct(*s) for s in spots.get(key, ()))]
        parts, objectives = part_spawns(q, sp, qid)
        found = {}
        for key in ("s", "e"):
            hits = which_caves(parts[key], over(key))
            if hits:
                found[key] = hits
        for i, name in row_objectives(rows[qid]):
            spawns = objectives.get(name)
            if spawns is None and triggers.get(qid) and not objectives:
                spawns = triggers[qid]      # an objective with no NPC or object: the quest's trigger
            hits = which_caves(spawns or [], over(i))
            if hits:
                found[i] = hits
        if found:
            out[qid] = found
    return out


# ---------------------------------------------------------------------------
# Output
# ---------------------------------------------------------------------------

def lua_id(v):
    return '"%s"' % v if isinstance(v, str) else str(v)


def write_doors(caves, version):
    lines = [
        "---------------------------------------------------------------------------------------",
        "-- Azeroth Atlas | Map/Data/CaveDoors.lua",
        "--",
        "-- GENERATED by Tools/one_off_imports/gen_cave_insides.py (see its header). Do not edit by",
        "-- hand - re-run the tool. Each cave's doorways, from its own model: the openings between",
        "-- its indoor parts and its outdoor ones, where the game's indoors flag flips (2026-12-03).",
        "-- Read by Map/MinimapEngine.lua (CaveExitsFor) after the hand-placed and recorded mouths",
        "-- (Map/Data/CaveExits.lua), so a checked one wins.",
        f"-- Forever build {version}.",
        "--   [cave id (Map/Data/CaveMaps*.lua)] = { { x, y }, ... }   the cave's zone percent",
        "---------------------------------------------------------------------------------------",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.CaveDoors = {",
    ]
    for c in caves:
        for cid, pts in doors(c).items():
            e = next(f[0] for f in c.floors if f[0]["id"] == cid)
            what = e["name"] + (" - " + e["floor"] if e["floor"] else "")
            if pts:
                lines.append("\t[%s] = { %s }, -- %s" % (lua_id(cid), ", ".join("{ %g, %g }" % p for p in pts), what))
            else:
                lines.append("\t-- [%s] %s: no doorway in its model" % (lua_id(cid), what))
    lines.append("}")
    OUT_DOORS.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def write_seed(found, rows):
    lines = [
        "-- GENERATED by Tools/one_off_imports/gen_cave_insides.py - do not edit by hand; re-run it",
        "-- (hand fix `cave` corrects a quest). The parts of each quest that happen inside a cave:",
        "-- its giver (s), turn-in (e) and objectives (by number), each the id of the cave",
        "-- (Map/Data/CaveMaps*.lua; one of its floors) or a list of them. The map shows such a",
        "-- part at the cave's doorway, and routing heads there, until the cave's map is open",
        "-- (Quest/QuestCatalog.lua, FoldGeo). From AzerothCore's spawns, which have heights,",
        "-- and QuestieDB (GPL-3.0), which says who each part is.",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.QuestData = AzerothAtlas.QuestData or {}",
        "local QuestData = AzerothAtlas.QuestData",
        "",
        "QuestData.CaveParts = {",
    ]
    for qid in sorted(found):
        items = []
        for key in sorted(found[qid], key=lambda k: (isinstance(k, int), str(k).zfill(3))):
            ids = sorted({c.id for c, _, _ in found[qid][key]}, key=str)
            v = lua_id(ids[0]) if len(ids) == 1 else "{%s}" % ",".join(map(lua_id, ids))
            items.append(("%s=%s" if isinstance(key, str) else "[%d]=%s") % (key, v))
        title = str(rows[qid]["Quest"]).split("|")[0]
        lines.append("[%d]={%s}, -- %s" % (qid, ",".join(items), title))
    lines.append("}")
    OUT_SEED.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main():
    version = wago.PINNED["wowf"]
    built_tool.DOWNLOAD = DOWNLOAD
    print("Forever", version, "(downloading what's missing)" if DOWNLOAD else "(snapshot)")
    entries, rows, extra = lua_tables()
    entries = [{k: e[k] for k in ("id", "zone", "name", "floor", "l", "t", "r", "b")}
               | {"mask": list(e["mask"].values()) if e["mask"] else None} for e in entries.values()]
    caves = load_caves(entries, version)
    print("%d caves (%d maps)" % (len(caves), sum(len(c.floors) for c in caves)))
    write_doors(caves, version)
    print("doorways ->", OUT_DOORS.relative_to(ROOT))

    sp = acore()
    q = QuestieDB(addon_sources.root("QuestieDB") / "QuestieDB")
    found = classify(rows, extra, caves, sp, q)
    for c in caves:
        mine = [(qid, k, ins, outs) for qid, parts in found.items() for k, hits in parts.items()
                for cc, ins, outs in hits if cc is c]
        if mine:
            print("  %s:" % c.name)
            for qid in sorted({m[0] for m in mine}):
                bits = ["%s (%d in, %d out)" % (k, ins, outs) for qq, k, ins, outs in mine if qq == qid]
                print("    %6d %-40s %s" % (qid, str(rows[qid]["Quest"]).split("|")[0][:40], ", ".join(bits)))
    write_seed(found, rows)
    print("%d quests with parts inside caves -> %s" % (len(found), OUT_SEED.relative_to(ROOT)))


if __name__ == "__main__":
    main()
