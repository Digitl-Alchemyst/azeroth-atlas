"""Folds quest data recorded in game (Quest/QuestCollector.lua) into the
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
     Quest/Data/QuestDBCollected.lua, which ships with the addon and is
     applied in game exactly like a player's own recordings.
  3. Docs/CollectedReport.md lists what the recordings say about the
     shipped data, for a person to review: quests no source has, givers and
     turn-ins it has no position for or puts somewhere else, objectives it
     can't place, dungeon objectives it doesn't know are in a dungeon, and
     drop rates far from Wowhead's. Fixes worth keeping by name (a giver
     that moved) can go into QuestDBManual.lua; the rest is already applied
     through QuestDBCollected.lua.

The recordings hold no character names. A player's own data ends up both in
their SavedVariables and in the shipped file once imported; that only
doubles their counts on their own client (positions and rates don't move).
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
OUT = os.path.join(ROOT, "Quest", "Data", "QuestDBCollected.lua")
REPORT = os.path.join(ROOT, "Docs", "CollectedReport.md")
DEFAULT_WTF = r"G:\World of Warcraft\_forever_\WTF"
CELL = 2                    # cells per zone percent (QuestCollector.lua)
FAR_PERCENT = 2.0           # a giver this far (zone %) from the data's is "somewhere else"
MIN_LOOTS = 20              # corpses before a drop rate is compared with Wowhead's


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
    (AzerothAtlasDB.global.QuestCollect), else an export's exact copy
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
    for store in (glob_.get("QuestCollect"),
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


def merge(stores):
    out = {"version": 1, "quests": {}, "drops": {}, "names": {}}
    for _, s in stores:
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
                r = o.setdefault("obj", {}).setdefault(idx, {})
                for f in ("text", "type"):
                    if ob.get(f) and not r.get(f):
                        r[f] = ob[f]
                for f in ("cells", "src", "inst"):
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
        "-- Azeroth Atlas | Quest/Data/QuestDBCollected.lua",
        "--",
        "-- GENERATED by Tools/import_collected.py - do not edit by hand.",
        "-- Quest data recorded by players while questing (Quest/QuestCollector.lua),",
        "-- merged from their SavedVariables. Same shape as",
        "-- AzerothAtlasDB.global.QuestCollect; applied with it by QuestCollector.lua.",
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
SHIPPED_FILES = ["QuestDB1.lua", "QuestDB2.lua", "QuestDB3.lua", "QuestDB4.lua", "QuestDB5.lua", "QuestDB6.lua",
                 "QuestDBExtras.lua", "QuestDBImported.lua", "QuestDBDropRates.lua", "QuestDBManual.lua"]


def shipped_data():
    """The shipped quest rows and tables, as Python, for comparing."""
    lua = lua_runtime()
    lua.execute(SHIPPED_STUB)
    for name in SHIPPED_FILES:
        with open(os.path.join(ROOT, "Quest", "Data", name), encoding="utf-8") as f:
            lua.execute(f.read().lstrip("\ufeff"))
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
            "manual_obj": get("ManualObjectives"), "dungeons": get("QuestDungeons"),
            "instances": get("Instances"), "drops": get("DropRates"), "names": get("Names")}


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
    if primary and has_pos(primary):
        out.append(unpack_se(primary))
    for entry in str((sh["end_alts"] if use_end else sh["start_alts"]).get(qid) or "").split(";"):
        if entry and has_pos(entry):
            out.append(unpack_se(entry))
    return out


def objective_spots(sh, qid, idx):
    lst = (sh["manual_obj"].get(qid) or {}).get(idx) or ((sh["rows"].get(qid) or {}).get("Objectives") or {}).get(idx)
    out = []
    for s in (lst or {}).values() if isinstance(lst, dict) else (lst or []):
        p = str(s).split("|")
        try:
            m, x, y = int(float(p[1])), float(p[3]), float(p[4])
        except (IndexError, ValueError):
            continue
        out.append((m, x, y))
    return out


def report(merged, labels):
    sh = shipped_data()
    names = dict(merged["names"])
    who = lambda key: names.get(key, key)
    qname = lambda qid: (sh["rows"].get(qid, {}).get("Quest", "").split("|")[0]
                         or merged["quests"][qid].get("name") or "?")
    missing, no_pos, moved, unplaced, new_spots, dungeon, drops = [], [], [], [], [], [], []

    for qid in sorted(merged["quests"]):
        e = merged["quests"][qid]
        if qid not in sh["rows"]:
            seen = sorted((e.get("start") or {}).items(), key=lambda kv: -kv[1]["n"])
            giver = ("%s at %d %.1f, %.1f" % (who(seen[0][0]), seen[0][1]["map"], seen[0][1]["x"], seen[0][1]["y"])
                     if seen else "giver not seen")
            missing.append("- %d **%s** (level %s) - %s" % (qid, e.get("name", "?"), e.get("level", "?"), giver))
            continue
        for field, use_end, label in (("start", False, "giver"), ("finish", True, "turn-in")):
            known = endpoints(sh, qid, use_end)
            for key, p in sorted((e.get(field) or {}).items(), key=lambda kv: -kv[1]["n"]):
                at = "%d %.1f, %.1f" % (p["map"], p["x"], p["y"])
                if not known:
                    no_pos.append("- %d %s: %s %s at %s (seen %d)" % (qid, qname(qid), label, who(key), at, p["n"]))
                elif all(m != p["map"] or ((x - p["x"]) ** 2 + (y - p["y"]) ** 2) ** .5 > FAR_PERCENT
                         for m, x, y in known):
                    near = min(known, key=lambda k: (k[0] != p["map"], (k[1] - p["x"]) ** 2 + (k[2] - p["y"]) ** 2))
                    moved.append("- %d %s: %s %s seen at %s; data has %d %.1f, %.1f" % (
                        qid, qname(qid), label, who(key), at, near[0], near[1], near[2]))
        for idx, ob in sorted((e.get("obj") or {}).items()):
            cells = ob.get("cells") or {}
            spots = objective_spots(sh, qid, idx)
            text = ob.get("text") or "objective %d" % idx
            srcs = ", ".join("%s x%d" % (who(k), n) for k, n in sorted((ob.get("src") or {}).items(), key=lambda kv: -kv[1])[:4])
            if cells and not [s for s in spots if s[1] > 0 or s[2] > 0]:
                busiest = max(cells, key=cells.get)
                m, cx, cy = busiest // 1000000, busiest % 1000000 // 1000 / CELL, busiest % 1000 / CELL
                unplaced.append("- %d %s: %s - %d spots, busiest %d %.1f, %.1f%s" % (
                    qid, qname(qid), text, len(cells), m, cx, cy, (" (from %s)" % srcs) if srcs else ""))
            elif cells:
                far = 0
                for key in cells:
                    m, cx, cy = key // 1000000, key % 1000000 // 1000 / CELL, key % 1000 / CELL
                    if all(sm != m or ((sx - cx) ** 2 + (sy - cy) ** 2) ** .5 > FAR_PERCENT * 2 for sm, sx, sy in spots):
                        far += 1
                if far:
                    new_spots.append("- %d %s: %s - %d of %d recorded spots are away from the data's%s" % (
                        qid, qname(qid), text, far, len(cells), (" (from %s)" % srcs) if srcs else ""))
            inst = [i for i in (ob.get("inst") or {}) if i in sh["instances"]]
            if inst and qid not in sh["dungeons"] and not any(s[0] in sh["instances"] for s in spots):
                dungeon.append("- %d %s: %s - done inside %s" % (
                    qid, qname(qid), text, ", ".join("%s [%d]" % (str(sh["instances"][i]).split("|")[0], i) for i in inst)))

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
        if theirs is None:
            drops.append("- %s: **%.0f%%** over %d corpses, no Wowhead rate (%s)" % (name, ours, k, mobs))
        elif theirs > 0 and (ours / theirs > 1.5 or ours / theirs < 1 / 1.5):
            drops.append("- %s: **%.0f%%** over %d corpses, Wowhead %.0f%% (%s)" % (name, ours, k, theirs, mobs))

    def section(title, items, note):
        out = ["## %s (%d)" % (title, len(items)), "", note, ""]
        out += items or ["None."]
        return out + [""]

    lines = ["# Collected quest data: review", "",
             "Generated by `Tools/import_collected.py` from %d source(s): %s." % (len(labels), ", ".join(labels) or "none"),
             "Everything here is already applied in game through `Quest/Data/QuestDBCollected.lua`;",
             "this is for checking it, and for moving fixes worth naming into `QuestDBManual.lua`.", ""]
    lines += section("Quests no source has", missing, "Rows are made for these from the recordings.")
    lines += section("Givers and turn-ins the data has no position for", no_pos, "Filled from the recordings.")
    lines += section("Givers and turn-ins seen somewhere else", moved,
                     "More than %.0f%% of the zone from every position the data has. Shown as an extra place;"
                     " if the data's own one is wrong, fix it with ManualStartOverride." % FAR_PERCENT)
    lines += section("Objectives the data can't place", unplaced, "Placed from the recordings.")
    lines += section("Objectives done somewhere the data doesn't show", new_spots, "Added as extra areas.")
    lines += section("Objectives done inside a dungeon the data doesn't know", dungeon,
                     "Candidates for QuestDBManual's QuestDungeons.")
    lines += section("Drop rates", drops,
                     "From %d corpses up; items Wowhead has no rate for, or a rate %s apart from it." % (MIN_LOOTS, "1.5x"))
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
        for name in ("AzerothAtlas_Export.lua", "AzerothAtlas.lua"):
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
    counts = report(merged, labels)
    print("wrote %s: %d quests, %d items from %d source(s)" % (
        os.path.relpath(OUT, ROOT), len(merged["quests"]), len(merged["drops"]), len(stores)))
    print("wrote %s: %s" % (os.path.relpath(REPORT, ROOT), ", ".join("%s %d" % kv for kv in counts.items())))


if __name__ == "__main__":
    main()
