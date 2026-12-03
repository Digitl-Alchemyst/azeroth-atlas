"""Turns the Dungeon Journal snapshot (/aatlas fdjsnapshot, saved in
AzerothAtlasDB.global.FDJSnapshot) into Map/Data/DungeonJournalData.lua,
and copies the art it names from ForeverDungeonJournal into
Gfx/Dungeons/FDJ/ (paths rewritten to our copies). 2026-11-19.

    python Tools/one_off_imports/import_fdj_snapshot.py [path\\to\\SavedVariables\\AzerothAtlas.lua]

Without a path it looks in every account under the game's WTF folder.
See Map/DungeonJournalSnapshot.lua for what the snapshot holds.
"""
import glob
import os
import re
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
FDJ_DIR = os.path.normpath(os.path.join(ROOT, "..", "ForeverDungeonJournal"))
GAME = r"G:\World of Warcraft\_forever_"
FDJ_PREFIX = "interface\\addons\\foreverdungeonjournal\\"
OUR_PREFIX = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Dungeons\\FDJ\\"
OUT_LUA = os.path.join(ROOT, "Map", "Data", "DungeonJournalData.lua")
OUT_GFX = os.path.join(ROOT, "Gfx", "Dungeons", "FDJ")


# --- A reader for the game's SavedVariables (plain Lua table literals) -------------

class Reader:
    TOKEN = re.compile(r'''
        (?P<ws>\s+|--[^\n]*)
      | (?P<str>"(?:\\.|[^"\\])*")
      | (?P<num>-?(?:0x[0-9a-fA-F]+|\d+\.?\d*(?:[eE][-+]?\d+)?|\.\d+(?:[eE][-+]?\d+)?))
      | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
      | (?P<sym>[{}\[\]=,;])
    ''', re.X)

    def __init__(self, text):
        self.toks = []
        pos = 0
        while pos < len(text):
            m = self.TOKEN.match(text, pos)
            if not m:
                raise ValueError("can't read at %d: %r" % (pos, text[pos:pos + 40]))
            pos = m.end()
            kind = m.lastgroup
            if kind != "ws":
                self.toks.append((kind, m.group()))
        self.i = 0

    def peek(self):
        return self.toks[self.i] if self.i < len(self.toks) else (None, None)

    def take(self, value=None):
        tok = self.toks[self.i]
        if value is not None and tok[1] != value:
            raise ValueError("expected %r, got %r" % (value, tok[1]))
        self.i += 1
        return tok

    def value(self):
        kind, v = self.take()
        if kind == "str":
            return unescape(v[1:-1])
        if kind == "num":
            return int(v, 16) if v.lower().startswith(("0x", "-0x")) else (float(v) if re.search(r"[.eE]", v) else int(v))
        if kind == "name":
            return {"true": True, "false": False, "nil": None}[v]
        if v == "{":
            return self.table()
        raise ValueError("unexpected %r" % v)

    def table(self):
        out, n = {}, 0
        while self.peek()[1] != "}":
            if self.peek()[1] == "[":
                self.take("[")
                k = self.value()
                self.take("]")
                self.take("=")
                out[k] = self.value()
            elif self.peek()[0] == "name" and self.toks[self.i + 1][1] == "=":
                k = self.take()[1]
                self.take("=")
                out[k] = self.value()
            else:
                n += 1
                out[n] = self.value()
            if self.peek()[1] in (",", ";"):
                self.take()
        self.take("}")
        return out

    def assignments(self):
        out = {}
        while self.i < len(self.toks):
            name = self.take()[1]
            self.take("=")
            out[name] = self.value()
        return out


ESC = {"n": "\n", "t": "\t", "r": "\r", "\\": "\\", '"': '"', "'": "'", "a": "\a", "b": "\b", "f": "\f", "v": "\v"}


def unescape(s):
    out, i = [], 0
    while i < len(s):
        c = s[i]
        if c == "\\" and i + 1 < len(s):
            n = s[i + 1]
            if n.isdigit():
                m = re.match(r"\d{1,3}", s[i + 1:])
                out.append(chr(int(m.group())))
                i += 1 + len(m.group())
                continue
            if n == "\n":
                out.append("\n")
            else:
                out.append(ESC.get(n, n))
            i += 2
            continue
        out.append(c)
        i += 1
    return "".join(out)


# --- Art ----------------------------------------------------------------------------

copied = {}
missing = []


def our_path(path):
    """FDJ's art path -> our copy's path; copies the file the first time."""
    rest = path[len(FDJ_PREFIX):]
    if path in copied:
        return copied[path]
    rel = rest.replace("\\", os.sep)
    base, ext = os.path.splitext(rel)
    found = None
    for cand in ([rel] if ext.lower() in (".blp", ".tga") else [base + ".blp", base + ".tga", base + ".BLP", base + ".TGA"]):
        src = os.path.join(FDJ_DIR, cand)
        if os.path.isfile(src):
            found = (src, cand)
            break
    if not found:
        # Not in the Journal's folder either (it names it but doesn't
        # ship it): point at our folder anyway, so nothing refers to the
        # Journal - it draws nothing, as it did there.
        missing.append(path)
        copied[path] = OUR_PREFIX + rest
        return copied[path]
    src, cand = found
    dst = os.path.join(OUT_GFX, cand)
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(src, dst)
    new = OUR_PREFIX + rest
    copied[path] = new
    return new


def rewrite(v):
    if isinstance(v, str):
        return our_path(v) if v.lower().startswith(FDJ_PREFIX) else v
    if isinstance(v, dict):
        return {k: rewrite(x) for k, x in v.items()}
    return v


# --- Lua out ------------------------------------------------------------------------

def lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "\\r") + '"'


def lua_num(n):
    if isinstance(n, bool):
        return "true" if n else "false"
    if isinstance(n, int):
        return str(n)
    r = repr(round(n, 6))
    return r[:-2] if r.endswith(".0") else r


IDENT = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*$")
KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in",
            "local", "nil", "not", "or", "repeat", "return", "then", "true", "until", "while", "goto"}


def lua(v, ind=0):
    if isinstance(v, str):
        return lua_str(v)
    if isinstance(v, (bool, int, float)):
        return lua_num(v)
    if not v:
        return "{}"
    pad, inner = "    " * ind, "    " * (ind + 1)
    n = len(v)
    is_list = all(i in v for i in range(1, n + 1))
    simple = all(not isinstance(x, dict) for x in v.values())
    parts = []
    if is_list:
        items = [lua(v[i], ind + 1) for i in range(1, n + 1)]
        if simple and sum(len(s) for s in items) < 90:
            return "{ " + ", ".join(items) + " }"
        return "{\n" + "".join(inner + s + ",\n" for s in items) + pad + "}"
    def key(k):
        if isinstance(k, str) and IDENT.match(k) and k not in KEYWORDS:
            return k
        return "[" + (lua_str(k) if isinstance(k, str) else lua_num(k)) + "]"
    ordered = sorted(v.items(), key=lambda kv: (isinstance(kv[0], str), kv[0] if not isinstance(kv[0], str) else kv[0].lower()))
    items = [key(k) + " = " + lua(x, ind + 1) for k, x in ordered]
    if simple and sum(len(s) for s in items) < 90:
        return "{ " + ", ".join(items) + " }"
    return "{\n" + "".join(inner + s + ",\n" for s in items) + pad + "}"


def main():
    paths = sys.argv[1:] or glob.glob(os.path.join(GAME, "WTF", "Account", "*", "SavedVariables", "AzerothAtlas.lua"))
    snap = None
    for p in paths:
        with open(p, encoding="utf-8") as f:
            db = Reader(f.read()).assignments().get("AzerothAtlasDB") or {}
        s = (db.get("global") or {}).get("FDJSnapshot")
        if s and (snap is None or s.get("made", "") > snap.get("made", "")):
            snap, src = s, p
    if not snap:
        sys.exit("no FDJSnapshot found - run /aatlas fdjsnapshot in game, then /reload")
    made = snap.pop("made", "?")
    if os.path.isdir(OUT_GFX):
        shutil.rmtree(OUT_GFX)
    snap = rewrite(snap)
    header = """---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/Data/DungeonJournalData.lua
--
-- GENERATED by Tools/one_off_imports/import_fdj_snapshot.py - do not edit by hand.
-- A snapshot of what we use from Forever Dungeon Journal (by Exehn),
-- taken in game with /aatlas fdjsnapshot on %s, so Azeroth Atlas
-- doesn't need that addon (user, 2026-11-19). Its art is copied to
-- Gfx/Dungeons/FDJ/. See Map/DungeonJournalSnapshot.lua for the fields.
-- Permission to ship this is still to be asked for before a public release.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.DungeonJournal = """ % made
    with open(OUT_LUA, "w", encoding="utf-8", newline="\n") as f:
        f.write(header + lua(snap) + "\n")
    print("snapshot from", src, "made", made)
    print("dungeon maps:", len(snap.get("DUNGEON_MAPS") or {}), " journal dungeons:", len(snap.get("DB") or {}))
    print("art files copied:", len(copied) - len(missing))
    if missing:
        print("NOT FOUND in the Journal's folder either (pointed at ours, draws nothing):")
        for m in missing:
            print("  ", m)
    print("wrote", OUT_LUA)


if __name__ == "__main__":
    main()
