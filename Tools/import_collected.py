"""Folds quest data recorded in game (the Collector addon,
Companion/AzerothAtlas_Collector) into the
addon's own data. 2026-11-22.

    pip install lupa          (only for the report, to read our own data files)
    python Tools/import_collected.py                  # this PC's accounts
    python Tools/import_collected.py path/to/AzerothAtlas_Export.lua ...   # files testers sent
                                                  (their exports, or whole AzerothAtlas.lua files)
    python Tools/import_collected.py --wtf "G:/World of Warcraft/_forever_/WTF"
    python Tools/import_collected.py --rebuild        # just re-merge what's archived

SavedVariables files are read by a small parser here, never run - a file
someone sent could hold any Lua.

Three steps:
  1. Each file's recorded data (an export from Settings > Debug, or the
     live AzerothAtlasDB.global.QuestCollect) is archived as
     Tools/collected/<label>.json - replaced, never added to, when the same
     player's data is imported again, so nothing is counted twice. The label
     is the data's own random id ("src-<id>"); older data without one is
     "local-<hash>" for an account on this PC, or the file's name.
  2. Every archive is merged (counts added up, positions averaged) into
     Tools/quest_db/recordings/QuestDBCollected.lua, which the quest
     database build applies with the addon's own recording code.
  3. Tools/gen_drop_rates.py is run, which bakes the recorded drop rates
     into Tools/quest_db/seed/QuestDBDropRates.lua: rates for items nothing
     else has, and corrections where Forever is far off Wowhead.
  4. The quest database is rebuilt (Tools/quest_db/build.py), so
     Quest/Data has it all.
  5. Docs/CollectedReport.md lists what the recordings say about the data
     as it was without them (the imports and the hand fixes), for a person
     to review: quests no source has, givers and turn-ins it has no
     position for or puts somewhere else, objectives it can't place,
     dungeon objectives it doesn't know are in a dungeon, and drop rates
     far from Wowhead's. Fixes worth keeping by name (a giver that moved)
     can go into Tools/quest_db/fixes; the rest is already in the database.

The recordings hold no character names. Once imported, a player's own data
is in the database too; in game their own copy then adds only what the
database doesn't already have.
"""
import argparse
import glob
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
ARCHIVE = os.path.join(HERE, "collected")
OUT = os.path.join(ROOT, "Tools", "quest_db", "recordings", "QuestDBCollected.lua")
SEED = os.path.join(ROOT, "Tools", "quest_db", "seed")
REPORT = os.path.join(ROOT, "Docs", "CollectedReport.md")
DEFAULT_WTF = r"G:\World of Warcraft\_forever_\WTF"
CELL = 2                    # cells per zone percent (QuestCollector.lua)
FAR_PERCENT = 2.0           # a giver this far (zone %) from the data's is "somewhere else"
MIN_LOOTS = 8               # corpses before the report compares a drop rate with Wowhead's (gen_drop_rates.py bakes from 5; 20 to replace one)


def lua_runtime():
    try:
        from lupa.lua51 import LuaRuntime
    except ImportError:
        sys.exit("needs lupa: pip install lupa")
    return LuaRuntime(unpack_returned_tuples=True)


def to_py(v):
    """A Lua value as plain Python (tables -> dicts with int / str keys)."""
    if hasattr(v, "items"):
        out = {}
        for k, x in v.items():
            if isinstance(k, float) and k.is_integer():
                k = int(k)
            out[k] = to_py(x)
        return out
    if isinstance(v, float) and v.is_integer():
        return int(v)
    return v


class SavedVariablesParser:
    """Reads a SavedVariables file as data - never runs it (a file someone
    sent could hold any Lua). The game writes plain assignments of table
    literals: name = { ["key"] = value, [1] = value, value, -- [2] }."""

    def __init__(self, text):
        self.s, self.i, self.n = text, 0, len(text)

    def error(self, what):
        raise ValueError("%s at character %d" % (what, self.i))

    def skip(self):
        s, n = self.s, self.n
        while self.i < n:
            c = s[self.i]
            if c in " \t\r\n;":
                self.i += 1
            elif s.startswith("--", self.i):
                if s.startswith("--[[", self.i):
                    end = s.find("]]", self.i)
                    self.i = n if end < 0 else end + 2
                else:
                    end = s.find("\n", self.i)
                    self.i = n if end < 0 else end + 1
            else:
                break

    def name(self):
        j = self.i
        while j < self.n and (self.s[j].isalnum() or self.s[j] == "_"):
            j += 1
        if j == self.i:
            self.error("expected a name")
        word, self.i = self.s[self.i:j], j
        return word

    ESCAPES = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'", "\n": "\n",
               "a": "\a", "b": "\b", "f": "\f", "v": "\v"}

    def string(self):
        q = self.s[self.i]
        self.i += 1
        out = []
        while True:
            if self.i >= self.n:
                self.error("unfinished string")
            c = self.s[self.i]
            if c == q:
                self.i += 1
                return "".join(out)
            if c == "\\":
                d = self.s[self.i + 1]
                if d.isdigit():
                    j = self.i + 1
                    while j < self.i + 4 and self.s[j].isdigit():
                        j += 1
                    out.append(chr(int(self.s[self.i + 1:j])))
                    self.i = j
                    continue
                out.append(self.ESCAPES.get(d, d))
                self.i += 2
                continue
            out.append(c)
            self.i += 1

    def number(self):
        j = self.i
        while j < self.n and (self.s[j].isalnum() or self.s[j] in ".-+"):
            if self.s[j] in "-+" and j > self.i and self.s[j - 1] not in "eE":
                break
            j += 1
        text, self.i = self.s[self.i:j], j
        try:
            v = float(int(text, 16)) if text.lower().startswith(("0x", "-0x")) else float(text)
        except ValueError:
            self.error("bad number %r" % text)
        return int(v) if v.is_integer() and abs(v) < 2 ** 53 else v

    def value(self):
        self.skip()
        c = self.s[self.i] if self.i < self.n else ""
        if c == "{":
            return self.table()
        if c in "\"'":
            return self.string()
        if c.isdigit() or c in "-.":
            return self.number()
        word = self.name()
        if word in ("true", "false"):
            return word == "true"
        if word == "nil":
            return None
        self.error("unexpected %r" % word)

    def table(self):
        self.i += 1
        out, pos = {}, 1
        while True:
            self.skip()
            if self.i >= self.n:
                self.error("unfinished table")
            c = self.s[self.i]
            if c == "}":
                self.i += 1
                return out
            if c == ",":
                self.i += 1
                continue
            if c == "[":
                self.i += 1
                key = self.value()
                self.skip()
                if self.s[self.i] != "]":
                    self.error("expected ]")
                self.i += 1
                self.skip()
                if self.s[self.i] != "=":
                    self.error("expected =")
                self.i += 1
                out[key] = self.value()
            elif c.isalpha() or c == "_":
                j = self.i
                word = self.name()
                self.skip()
                if self.i < self.n and self.s[self.i] == "=":
                    self.i += 1
                    out[word] = self.value()
                else:
                    self.i = j
                    out[pos] = self.value()
                    pos += 1
            else:
                out[pos] = self.value()
                pos += 1

    def assignments(self):
        out = {}
        while True:
            self.skip()
            if self.i >= self.n:
                return out
            name = self.name()
            self.skip()
            if self.s[self.i] != "=":
                self.error("expected =")
            self.i += 1
            out[name] = self.value()


def read_saved(path):
    """The recorded store in a SavedVariables file, or None: the live one
    (AzerothAtlasDB.global.QuestCollect), the standalone collector's
    (AzerothAtlasCollectorDB.QuestCollect, AzerothAtlas_Collector.lua),
    else an export's exact copy
    (AzerothAtlasExport.raw from AzerothAtlas_Export.lua, or
    AzerothAtlasDB.global.Export.raw when the companion wasn't installed)."""
    with open(path, encoding="utf-8", errors="replace") as f:
        text = f.read().lstrip("﻿")
    try:
        saved = SavedVariablesParser(text).assignments()
    except (ValueError, IndexError) as e:  # a half-written or foreign file
        print("  skipped %s: %s" % (path, e))
        return None
    db = saved.get("AzerothAtlasDB")
    glob_ = db.get("global") if isinstance(db, dict) and isinstance(db.get("global"), dict) else {}
    export = saved.get("AzerothAtlasExport")
    standalone = saved.get("AzerothAtlasCollectorDB")
    for store in (glob_.get("QuestCollect"),
                  standalone.get("QuestCollect") if isinstance(standalone, dict) else None,
                  export.get("raw") if isinstance(export, dict) else None,
                  glob_.get("Export", {}).get("raw") if isinstance(glob_.get("Export"), dict) else None):
        if isinstance(store, dict) and (store.get("quests") or store.get("drops")):
            return store
    return None


def keys_back(v):
    """JSON's string keys back to numbers where they were numbers."""
    if isinstance(v, dict):
        out = {}
        for k, x in v.items():
            if isinstance(k, str) and k.lstrip("-").isdigit():
                k = int(k)
            out[k] = keys_back(x)
        return out
    return v


def short_hash(text):
    return hashlib.sha1(text.encode("utf-8")).hexdigest()[:8]


def archive(store, label):
    os.makedirs(ARCHIVE, exist_ok=True)
    path = os.path.join(ARCHIVE, label + ".json")
    with open(path, "w", encoding="utf-8") as f:
        json.dump(store, f, sort_keys=True, indent=0)
    return path


def load_archives():
    stores = []
    for path in sorted(glob.glob(os.path.join(ARCHIVE, "*.json"))):
        with open(path, encoding="utf-8") as f:
            stores.append((os.path.basename(path)[:-5], keys_back(json.load(f))))
    return stores


# --- merging -------------------------------------------------------------------------

def add_counts(into, src):
    for k, n in (src or {}).items():
        if isinstance(n, (int, float)):
            into[k] = into.get(k, 0) + n


def instance_key_mapper():
    """The game's instance id -> the addon's QuestData.Instances key
    (Catalog:InstanceKey): classic dungeons are keyed by their first map's
    uiMapID, found through the room data's map list. The Collector
    (Companion/AzerothAtlas_Collector) records the game's ids. The same
    rule as Catalog:InstanceKey in Quest/QuestCatalog.lua, INSTANCE_ALIAS
    included; a dungeon with no key keeps the game's id, as the addon
    does when it merges a Collector store (QuestCollector.lua)."""
    lua = lua_runtime()
    lua.execute(SHIPPED_STUB)
    for path in (os.path.join(ROOT, "Map", "Data", "DungeonRoomData.lua"),
                 os.path.join(ROOT, "Quest", "Data", "QuestDBExtras.lua")):
        with open(path, encoding="utf-8") as f:
            lua.execute(f.read().lstrip("﻿"))
    g = lua.globals().AzerothAtlas
    floors = to_py(g.DungeonRoomData.ClientFloors) or {}
    instances = to_py(g.QuestData.Instances) or {}

    alias = {189: 435, 429: 234}    # QuestCatalog.lua's INSTANCE_ALIAS

    def key(i):
        if alias.get(i) in instances:
            return alias[i]
        maps = lines_of(floors.get(i))
        for m in maps:
            if m in instances:
                return m
        if maps:
            return i        # a dungeon the addon has no key for: kept as the game's id
        return i
    return key


def normalise(store, inst_key):
    """A standalone collector's store in the addon's own terms."""
    if not store.get("instRaw"):
        return store
    for e in (store.get("quests") or {}).values():
        for ob in (e.get("obj") or {}).values():
            if ob.get("inst"):
                fixed = {}
                for i, n in ob["inst"].items():
                    k = inst_key(i)
                    fixed[k] = fixed.get(k, 0) + n
                ob["inst"] = fixed
    return store


def merge(stores):
    out = {"version": 1, "quests": {}, "drops": {}, "names": {}}
    inst_key = None
    for _, s in stores:
        if s.get("instRaw"):
            inst_key = inst_key or instance_key_mapper()
            s = normalise(s, inst_key)
        for key, name in (s.get("names") or {}).items():
            out["names"].setdefault(key, name)
        for qid, e in (s.get("quests") or {}).items():
            o = out["quests"].setdefault(qid, {})
            for f in ("name", "level", "startItem"):
                if e.get(f) and not o.get(f):
                    o[f] = e[f]
            if e.get("side"):
                o.setdefault("side", {}).update({k: True for k in e["side"]})
            for field in ("start", "finish"):
                for key, p in (e.get(field) or {}).items():
                    have = o.setdefault(field, {}).get(key)
                    n = p.get("n", 1)
                    if not have:
                        o[field][key] = {"map": p["map"], "x": p["x"], "y": p["y"], "n": n}
                    elif have["map"] == p["map"]:
                        t = have["n"] + n
                        have["x"] = (have["x"] * have["n"] + p["x"] * n) / t
                        have["y"] = (have["y"] * have["n"] + p["y"] * n) / t
                        have["n"] = t
            for idx, ob in (e.get("obj") or {}).items():
                # 2026-11-27: a gap in the game's array (Arathi Basin's
                # objective 1 never recorded) comes back as None.
                if not ob:
                    continue
                r = o.setdefault("obj", {}).setdefault(idx, {})
                for f in ("text", "type"):
                    if ob.get(f) and not r.get(f):
                        r[f] = ob[f]
                for f in ("cells", "src", "inst", "rooms"):
                    if ob.get(f):
                        add_counts(r.setdefault(f, {}), ob[f])
        for name, d in (s.get("drops") or {}).items():
            o = out["drops"].setdefault(name, {})
            if d.get("id"):
                o["id"] = d["id"]
            o.setdefault("q", {}).update({q: True for q in (d.get("q") or {})})
            for npc, m in (d.get("m") or {}).items():
                t = o.setdefault("m", {}).setdefault(npc, {"k": 0, "d": 0})
                t["k"] += m.get("k", 0)
                t["d"] += m.get("d", 0)
    return out


# --- writing Lua ------------------------------------------------------------------------

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "") + '"'


def lua_key(k):
    if isinstance(k, int):
        return "[%d]" % k
    if k.isidentifier():
        return k
    return "[" + lua_str(k) + "]"


def lua_val(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return ("%.2f" % v).rstrip("0").rstrip(".")
    if isinstance(v, str):
        return lua_str(v)
    if isinstance(v, dict):
        def order(k):
            return (0, k, "") if isinstance(k, int) else (1, 0, k)
        return "{" + ",".join("%s=%s" % (lua_key(k), lua_val(v[k])) for k in sorted(v, key=order)) + "}"
    raise TypeError(type(v))


def write_lua(merged, labels):
    q = merged["quests"]
    lines = [
        "---------------------------------------------------------------------------------------",
        "-- Azeroth Atlas | Tools/quest_db/recordings/QuestDBCollected.lua",
        "--",
        "-- GENERATED by Tools/import_collected.py - do not edit by hand.",
        "-- Quest data recorded by players while questing (the Collector addon),",
        "-- merged from their SavedVariables. Same shape as the Collector's store;",
        "-- applied by the quest database build (Tools/quest_db/build.py) with the",
        "-- addon's own code (QuestCollector.lua). Not shipped: the build is.",
        "-- Sources: %s." % (", ".join(labels) if labels else "none yet"),
        "---------------------------------------------------------------------------------------",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.QuestData = AzerothAtlas.QuestData or {}",
        "local quests = {}",
    ]
    for qid in sorted(q):
        lines.append("quests[%d]=%s" % (qid, lua_val(q[qid])))
    lines.append("AzerothAtlas.QuestData.Collected = { version = 1, quests = quests,")
    lines.append("    drops = %s," % lua_val(merged["drops"]))
    lines.append("    names = %s }" % lua_val(merged["names"]))
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")


# --- the report -----------------------------------------------------------------------------

SHIPPED_STUB = """
AzerothAtlas = { QuestData = {}, Core = {}, Modules = {} }
_G.AzerothAtlas = AzerothAtlas
"""
# The data as it is without the recordings: the imports (the quest database's
# seed) and the hand fixes.
SHIPPED_FILES = ["QuestDB1.lua", "QuestDB2.lua", "QuestDB3.lua", "QuestDB4.lua", "QuestDB5.lua", "QuestDB6.lua",
                 "QuestDBExtras.lua", "QuestDBImported.lua", "QuestDBDropRates.lua"]
MAP_DATA = os.path.join(ROOT, "Map", "Data", "NxMapData.lua")
DUNGEON_DATA = [os.path.join(ROOT, "Map", "Data", n) for n in ("DungeonRoomData.lua", "DungeonJournalData.lua")]
# World units (1 = 4.575 yards), the same as QuestCollector.lua's: a giver
# this far from every position the data has is somewhere new; a recorded
# spot this close to one of the data's is already covered.
FAR_ENDPOINT = 15
NEAR_OBJECTIVE = 20
YARDS = 4.575


def world_mapper(lua):
    """map, x, y (zone %) -> (continent, world x, world y), or None - the
    addon's own Map:GetWorldPos, from NxMapData.lua. Comparing in world
    space matters (2026-11-25): Shen'dralas (2652) is carved out of south
    Desolace (1443), and the data has some of its givers on the Desolace
    map - by map id they all looked moved."""
    with open(MAP_DATA, encoding="utf-8") as f:
        lua.execute(f.read().lstrip("﻿"))
    m = lua.globals().AzerothAtlas.Map
    zones, info, winfo = to_py(m.MapZones), to_py(m.MapInfo), to_py(m.MapWorldInfo)
    cont_of = {}
    for cont in range(1, int(m.ContCnt or 0) + 1):
        for z in (zones.get(cont) or {}).values():
            cont_of.setdefault(z, cont)

    def world(mp, x, y):
        cont = cont_of.get(mp)
        w, i = winfo.get(mp), info.get(cont)
        if cont is None or not isinstance(w, dict) or not isinstance(i, dict) or "Scale" not in w or "X" not in w:
            return None
        return cont, i.get("X", 0) + w["X"] + x * w["Scale"], i.get("Y", 0) + w["Y"] + y * w["Scale"] / 1.5
    return world


def shipped_data():
    """The shipped quest rows and tables, as Python, for comparing."""
    lua = lua_runtime()
    lua.execute(SHIPPED_STUB)
    for name in SHIPPED_FILES:
        with open(os.path.join(SEED, name), encoding="utf-8") as f:
            lua.execute(f.read().lstrip("﻿"))
    sys.path.insert(0, os.path.join(ROOT, "Tools", "quest_db"))
    import fixes
    lua.execute(fixes.lua_source(fixes.load()[0]))
    qd = lua.globals().AzerothAtlas.QuestData
    rows = {}
    for _, build in qd.Chunks.items():
        for qid, row in build().items():
            rows[int(qid)] = to_py(row)
    for qid, row in (to_py(qd.ManualRows) or {}).items():
        rows.setdefault(qid, row)
    get = lambda k: to_py(qd[k]) or {}
    return {"rows": rows, "start_alts": get("StartAlts"), "end_alts": get("EndAlts"),
            "manual_start": get("ManualStart"), "manual_end": get("ManualEnd"),
            "manual_start_alts": get("ManualStartAlts"), "manual_start_override": get("ManualStartOverride"),
            "manual_obj": get("ManualObjectives"), "by_text": get("ManualObjectivesByText"),
            "dungeons": get("QuestDungeons"), "obj_dungeons": get("ObjectiveDungeons"),
            "instances": get("Instances"), "drops": get("DropRates"), "names": get("Names"),
            "world": world_mapper(lua), **dungeon_data(lua, qd)}


def dungeon_data(lua, qd):
    """Room names per instance, journal bosses by npc id, and what already
    ties a dungeon objective to a boss or a room - for the report's
    dungeon section (2026-11-25)."""
    for path in DUNGEON_DATA:
        with open(path, encoding="utf-8") as f:
            lua.execute(f.read().lstrip("﻿"))
    g = lua.globals().AzerothAtlas
    rooms = {}
    for iid, lst in (to_py(g.DungeonRoomData.Rooms) or {}).items():
        rooms[iid] = {str(r[1]).lower(): r[1] for r in lines_of(lst) if isinstance(r, dict) and 1 in r}
    bosses, journal = {}, {}
    for _, d in (to_py(g.DungeonJournal.DB) or {}).items():
        if not isinstance(d, dict):
            continue
        for b in lines_of(d.get("bosses")):
            if isinstance(b, dict) and isinstance(b.get("npcID"), int):
                bosses[b["npcID"]] = b.get("name")
        for q in lines_of(d.get("quests")):
            if isinstance(q, dict) and isinstance(q.get("objective"), str):
                journal[q.get("id")] = q["objective"].lower()
    get = lambda k: to_py(qd[k]) or {}
    return {"rooms": rooms, "bosses": bosses, "journal": journal, "boss_of_quest": get("DungeonQuestBosses"),
            "hints": get("DungeonObjectiveHints"), "room_defs": get("DungeonObjectiveRooms"),
            "areas": get("DungeonObjectiveAreas")}


def curated_for(sh, text):
    """Hand-made dungeon entries (hints, rooms, areas) whose match is in the objective text."""
    lower, out = (text or "").lower(), []
    for key in ("hints", "room_defs", "areas"):
        for iid, defs in sh[key].items():
            for d in lines_of(defs):
                if isinstance(d, dict) and isinstance(d.get("match"), str) and d["match"] in lower:
                    out.append((key, iid, d))
    return out


def unpack_se(se):
    parts = str(se).split("|")
    try:
        return int(float(parts[1])), float(parts[3]), float(parts[4])
    except (IndexError, ValueError):
        return 0, 0.0, 0.0


def has_pos(se):
    m, x, y = unpack_se(se)
    return m != 0 and (x > 0 or y > 0)


def endpoints(sh, qid, use_end):
    row = sh["rows"].get(qid, {})
    out = []
    primary = row.get("End" if use_end else "Start") or (sh["manual_end"] if use_end else sh["manual_start"]).get(qid)
    if not use_end and sh["manual_start_override"].get(qid):
        primary = sh["manual_start_override"][qid]
    if primary and has_pos(primary):
        out.append(unpack_se(primary))
    alts = [(sh["end_alts"] if use_end else sh["start_alts"]).get(qid)]
    if not use_end:
        alts.append(sh["manual_start_alts"].get(qid))
    for packed in alts:
        for entry in str(packed or "").split(";"):
            if entry and has_pos(entry):
                out.append(unpack_se(entry))
    return out


def lines_of(lst):
    """A Lua list (a dict with 1.. keys once converted) as a Python list."""
    if isinstance(lst, dict):
        return [v for k, v in sorted(((k, v) for k, v in lst.items() if isinstance(k, int)), key=lambda kv: kv[0])]
    return list(lst or [])


def by_text_entry(sh, qid, text):
    """The hand fixes' objective_steps (ManualObjectivesByText) entry for a recorded objective
    text, or None (matched the way the catalog does: the text starts with it)."""
    lower = (text or "").lower()
    for e in lines_of(sh["by_text"].get(qid)):
        if isinstance(e, dict) and isinstance(e.get("match"), str) and lower.startswith(e["match"]):
            return e
    return None


def objective_lines(sh, qid, idx, text):
    """The data's lines for one objective, and whether they're hand-placed
    by text (those win in game - QuestCollector.lua adds nothing to them),
    else ManualObjectives, else the row's."""
    e = by_text_entry(sh, qid, text)
    if e:
        return [str(s) for s in lines_of(e)], True
    lst = (sh["manual_obj"].get(qid) or {}).get(idx) or ((sh["rows"].get(qid) or {}).get("Objectives") or {}).get(idx)
    return [str(s) for s in lines_of(lst)], False


def objective_spots(sh, lines):
    """World-space centres of an objective's locations (QuestCollector's
    locationCentres), and the instances its zeroed lines name."""
    spots, insts = [], set()
    for s in lines:
        p = s.split("|")
        try:
            m, typ, x, y = int(float(p[1])), int(float(p[2])), float(p[3]), float(p[4])
        except (IndexError, ValueError):
            continue
        if m in sh["instances"]:
            insts.add(m)
        if x <= 0 and y <= 0:
            continue
        if typ > 33 and len(p) >= 7:
            try:
                x += float(p[5]) / 1002 * 50
                y += float(p[6]) / 668 * 50
            except ValueError:
                pass
        w = sh["world"](m, x, y)
        if w:
            spots.append(w)
    return spots, insts


def dist(a, b):
    return ((a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2) ** .5 if a[0] == b[0] else float("inf")


def cell_place(key):
    return key // 1000000, key % 1000000 // 1000 / CELL, key % 1000 / CELL


def objective_dungeons(sh, qid, idx):
    """The instances QuestDBExtras' ObjectiveDungeons ("1=230;2=242,250") gives one objective."""
    out = set()
    for part in str(sh["obj_dungeons"].get(qid) or "").split(";"):
        if "=" in part and part.split("=")[0] == str(idx):
            out.update(int(i) for i in part.split("=")[1].split(",") if i.isdigit())
    return out


def dungeon_line(sh, who, qid, qname, text, ob):
    """One report line for an objective done inside a dungeon."""
    src = ob.get("src") or {}
    total = sum(src.values()) or 1
    parts = []
    lower = text.lower()
    named = sh["journal"].get(qid, "")
    curated = curated_for(sh, text)
    for key, n in sorted(src.items(), key=lambda kv: -kv[1]):
        if not str(key).startswith("npc:"):
            parts.append("%s x%d" % (who(key), n))
            continue
        npc = int(str(key)[4:])
        boss = sh["bosses"].get(npc)
        if not boss:
            parts.append("%s x%d" % (who(key), n))
            continue
        b = boss.lower()
        already = (b in lower or b in named or sh["boss_of_quest"].get(qid) == boss
                   or any(k == "hints" and str(d.get("boss", "")).lower() == b for k, _, d in curated))
        state = "already linked" if already else ("linked from recordings" if n * 2 >= total else "under half")
        parts.append("**%s** (boss, npc %d) x%d - %s" % (boss, npc, n, state))
    rooms = []
    for key, n in sorted((ob.get("rooms") or {}).items(), key=lambda kv: -kv[1]):
        iid, _, room = str(key).partition("|")
        iid = int(iid) if iid.isdigit() else iid
        known = room.lower() in sh["rooms"].get(iid, {})
        placed = any(k != "hints" and i == iid for k, i, _ in curated)
        rooms.append("%s x%d%s" % (room, n, "" if known else " (not in the room data)") +
                     (" - hand-made entry wins" if placed and known else ""))
    return "- %d %s: %s - from %s%s" % (qid, qname, text, ", ".join(parts) or "nothing recorded",
                                         ("; rooms: " + ", ".join(rooms)) if rooms else "")


def report(merged, labels):
    sh = shipped_data()
    world = sh["world"]
    names = dict(merged["names"])
    who = lambda key: names.get(key, key)
    qname = lambda qid: (sh["rows"].get(qid, {}).get("Quest", "").split("|")[0]
                         or merged["quests"][qid].get("name") or "?")
    missing, no_pos, moved, unplaced, new_spots, dungeon, drops = [], [], [], [], [], [], []
    dungeon_lines = []
    # How much of what was recorded agrees with the data already - the
    # measure of the data (and of the recordings) in the report's header.
    t = {"endpoints": 0, "endpoints_ok": 0, "objectives": 0, "objectives_ok": 0,
         "dungeon_objs": 0, "dungeon_ok": 0, "unusable_cells": 0, "rates": 0, "rates_ok": 0}

    for qid in sorted(merged["quests"]):
        e = merged["quests"][qid]
        if qid not in sh["rows"]:
            seen = sorted((e.get("start") or {}).items(), key=lambda kv: -kv[1]["n"])
            giver = ("%s at %d %.1f, %.1f" % (who(seen[0][0]), seen[0][1]["map"], seen[0][1]["x"], seen[0][1]["y"])
                     if seen else "giver not seen")
            missing.append("- %d **%s** (level %s) - %s" % (qid, e.get("name", "?"), e.get("level", "?"), giver))
            continue
        for field, use_end, label in (("start", False, "giver"), ("finish", True, "turn-in")):
            raw = endpoints(sh, qid, use_end)
            known = [(k, world(*k)) for k in raw]
            known = [(k, w) for k, w in known if w]
            for key, p in sorted((e.get(field) or {}).items(), key=lambda kv: -kv[1]["n"]):
                at = "%d %.1f, %.1f" % (p["map"], p["x"], p["y"])
                here = world(p["map"], p["x"], p["y"])
                t["endpoints"] += 1
                if not known:
                    no_pos.append("- %d %s: %s %s at %s (seen %d)" % (qid, qname(qid), label, who(key), at, p["n"]))
                    continue
                if not here:
                    continue
                near, w = min(known, key=lambda kw: dist(here, kw[1]))
                gap = dist(here, w)
                if gap > FAR_ENDPOINT:
                    moved.append("- %d %s: %s %s seen at %s; data has %d %.1f, %.1f (%s)" % (
                        qid, qname(qid), label, who(key), at, near[0], near[1], near[2],
                        "%.0f yards away" % (gap * YARDS) if gap != float("inf") else "another continent"))
                else:
                    t["endpoints_ok"] += 1
        for idx, ob in sorted((e.get("obj") or {}).items()):
            text = ob.get("text") or "objective %d" % idx
            lines, hand = objective_lines(sh, qid, idx, text)
            spots, insts = objective_spots(sh, lines)
            cells = {}
            for key, n in (ob.get("cells") or {}).items():
                m, cx, cy = cell_place(key)
                w = world(m, cx + .5 / CELL, cy + .5 / CELL)
                if w:
                    cells[key] = (n, w)
                else:
                    t["unusable_cells"] += 1
            srcs = ", ".join("%s x%d" % (who(k), n) for k, n in sorted((ob.get("src") or {}).items(), key=lambda kv: -kv[1])[:4])
            from_ = (" (from %s)" % srcs) if srcs else ""
            if cells:
                t["objectives"] += 1
                if not spots:
                    m, cx, cy = cell_place(max(cells, key=lambda k: cells[k][0]))
                    unplaced.append("- %d %s: %s - %d spots, busiest %d %.1f, %.1f%s" % (
                        qid, qname(qid), text, len(cells), m, cx, cy, from_))
                else:
                    far = [k for k, (n, w) in cells.items() if min(dist(w, s) for s in spots) > NEAR_OBJECTIVE]
                    if far:
                        new_spots.append("- %d %s%s: %s - %d of %d recorded spots are away from the data's%s" % (
                            qid, qname(qid), " [hand-placed]" if hand else "", text, len(far), len(cells), from_))
                    else:
                        t["objectives_ok"] += 1
            if ob.get("inst"):
                dungeon_lines.append(dungeon_line(sh, who, qid, qname(qid), text, ob))
            inst = [i for i in (ob.get("inst") or {}) if i in sh["instances"]]
            if inst:
                t["dungeon_objs"] += 1
                knows = set(insts) | objective_dungeons(sh, qid, idx)
                knows.update(int(i) for i in str(sh["dungeons"].get(qid) or "").replace(";", ",").split(",")
                             if i.strip().isdigit())
                if all(i in knows for i in inst):
                    t["dungeon_ok"] += 1
                else:
                    dungeon.append("- %d %s: %s - done inside %s" % (
                        qid, qname(qid), text, ", ".join("%s [%d]" % (str(sh["instances"][i]).split("|")[0], i)
                                                         for i in inst if i not in knows)))

    for name, d in sorted(merged["drops"].items()):
        k = sum(m["k"] for m in d.get("m", {}).values() if m["d"] > 0)
        got = sum(m["d"] for m in d.get("m", {}).values())
        if k < MIN_LOOTS:
            continue
        ours = got / k * 100
        theirs = None
        for qid in d.get("q", {}):
            for part in str(sh["drops"].get(qid) or "").split(";"):
                if part.startswith(name + "="):
                    theirs = float(part.split("=", 1)[1])
        mobs = ", ".join("%s %d/%d" % (who("npc:%d" % npc), m["d"], m["k"])
                         for npc, m in sorted(d.get("m", {}).items(), key=lambda kv: -kv[1]["d"]) if m["d"] > 0)
        t["rates"] += 1
        if theirs is None:
            drops.append("- %s: **%.0f%%** over %d corpses, no Wowhead rate (%s)" % (name, ours, k, mobs))
        elif theirs > 0 and (ours / theirs > 1.5 or ours / theirs < 1 / 1.5):
            drops.append("- %s: **%.0f%%** over %d corpses, Wowhead %.0f%% (%s)" % (name, ours, k, theirs, mobs))
        else:
            t["rates_ok"] += 1

    def section(title, items, note):
        out = ["## %s (%d)" % (title, len(items)), "", note, ""]
        out += items or ["None."]
        return out + [""]

    lines = ["# Collected quest data: review", "",
             "Generated by `Tools/import_collected.py` from %d source(s): %s." % (len(labels), ", ".join(labels) or "none"),
             "Everything here is already in the quest database (the build applies `Tools/quest_db/recordings`);",
             "this is for checking it, and for moving fixes worth naming into `Tools/quest_db/fixes`.", "",
             "Agreement with the shipped data (compared in world space, as the game does):", "",
             "- givers / turn-ins: %d of %d recorded where the data has them" % (t["endpoints_ok"], t["endpoints"]),
             "- objectives with recorded spots: %d of %d inside the data's areas" % (t["objectives_ok"], t["objectives"]),
             "- objectives done in a dungeon: %d of %d in a dungeon the data already names" % (t["dungeon_ok"], t["dungeon_objs"]),
             "- drop rates from %d+ corpses: %d of %d within 1.5x of Wowhead's" % (MIN_LOOTS, t["rates_ok"], t["rates"]),
             "- recorded spots on no usable map (a continent, say), ignored: %d" % t["unusable_cells"], ""]
    lines += section("Quests no source has", missing, "Rows are made for these from the recordings.")
    lines += section("Givers and turn-ins the data has no position for", no_pos, "Filled from the recordings.")
    lines += section("Givers and turn-ins seen somewhere else", moved,
                     "More than %d world units (~%d yards) from every position the data has. Shown as an extra place;"
                     " if the data's own one is wrong, fix it with a `start` fix." % (FAR_ENDPOINT, FAR_ENDPOINT * YARDS))
    lines += section("Objectives the data can't place", unplaced, "Placed from the recordings.")
    lines += section("Objectives done somewhere the data doesn't show", new_spots,
                     "Added as extra areas - except [hand-placed] ones (ManualObjectivesByText), which win in game;"
                     " check those by hand.")
    lines += section("Objectives done inside a dungeon the data doesn't know", dungeon,
                     "Candidates for the `dungeons` fix.")
    lines += section("Inside dungeons: what each objective came from, and where", dungeon_lines,
                     "Bosses by npc id (the game hides names inside dungeons). A boss an item came from at least"
                     " half the time is lit up on the dungeon map from the recordings alone; rooms are shaded"
                     " unless a hand-made entry already places the objective.")
    lines += section("Drop rates", drops,
                     "From %d corpses up; items Wowhead has no rate for, or a rate %s apart from it. gen_drop_rates.py already baked the ones from 20 corpses (and any Wowhead lacks, from 5); these need more." % (MIN_LOOTS, "1.5x"))
    os.makedirs(os.path.dirname(REPORT), exist_ok=True)
    with open(REPORT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines))
    return {"missing": len(missing), "no_pos": len(no_pos), "moved": len(moved), "unplaced": len(unplaced),
            "new_spots": len(new_spots), "dungeon": len(dungeon), "drops": len(drops)}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("files", nargs="*", help="SavedVariables AzerothAtlas.lua files testers sent")
    ap.add_argument("--wtf", default=DEFAULT_WTF, help="the client's WTF folder (default: %(default)s)")
    ap.add_argument("--rebuild", action="store_true", help="don't import, just merge the archives")
    args = ap.parse_args()

    if not args.rebuild:
        sources = []
        # An account's export first, its live file after - the live one is newer.
        for name in ("AzerothAtlas_Export.lua", "AzerothAtlas.lua", "AzerothAtlas_Collector.lua"):
            for path in glob.glob(os.path.join(args.wtf, "Account", "*", "SavedVariables", name)):
                account = os.path.basename(os.path.dirname(os.path.dirname(path)))
                sources.append((path, "local-" + short_hash(account.lower())))
        for path in args.files:
            stem = os.path.splitext(os.path.basename(path))[0]
            safe = "".join(c if c.isalnum() or c in "-_" else "_" for c in stem)
            sources.append((path, "%s-%s" % (safe, short_hash(os.path.abspath(path).lower()))))
        for path, label in sources:
            store = read_saved(path)
            if not store:
                print("  %s: nothing recorded (%s)" % (label, os.path.basename(path)))
                continue
            # The store's own id, when it has one: the same player's data
            # under the same name, from whichever file it came.
            if isinstance(store.get("id"), str) and store["id"].isalnum():
                label = "src-" + store["id"]
            archive(store, label)
            print("  %s: %d quests, %d items" % (label, len(store.get("quests") or {}), len(store.get("drops") or {})))

    stores = load_archives()
    labels = [label for label, _ in stores]
    merged = merge(stores)
    write_lua(merged, labels)
    print("wrote %s: %d quests, %d items from %d source(s)" % (
        os.path.relpath(OUT, ROOT), len(merged["quests"]), len(merged["drops"]), len(stores)), flush=True)
    # The recordings refine the shipped drop rates too (2026-12-02): the
    # table every new player gets, not only the "~" a player's own
    # recordings show live. Before the report, which compares with it.
    print("regenerating drop rates (Tools/gen_drop_rates.py):", flush=True)
    import subprocess
    done = subprocess.run([sys.executable, "-I", os.path.join(HERE, "gen_drop_rates.py")])
    if done.returncode != 0:
        print("  gen_drop_rates.py failed - run it by hand")
    print("rebuilding the quest database (Tools/quest_db/build.py):", flush=True)
    done = subprocess.run([sys.executable, os.path.join(HERE, "quest_db", "build.py")])
    if done.returncode != 0:
        print("  the build failed - fix what it says, then run python Tools/quest_db/build.py")
    counts = report(merged, labels)
    print("wrote %s: %s" % (os.path.relpath(REPORT, ROOT), ", ".join("%s %d" % kv for kv in counts.items())))


if __name__ == "__main__":
    main()
