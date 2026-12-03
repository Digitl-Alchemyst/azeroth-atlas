"""Converts Quest/Data/QuestDBManual.lua into Tools/quest_db/fixes/ (2026-12-02).

    python Tools/one_off_imports/convert_quest_manual.py [--check]

Run once, for the move to one quest database. The values come from running
the file (Lua 5.1, lupa), so its shared locals, the computed Mana Mania cells
and the quests that share another's entries come out as the plain data they
amount to. The comments come from reading the source: each entry keeps the
comments above it, inside it and after it on its line as its `why`; a
table's own header comment (what its fields mean) goes to
Tools/quest_db/fixes/README.md. --check only reports.

Checked when it ran: the fixes, turned back into tables, equalled what
QuestDBManual.lua built, entry for entry (31 tables, 277 fixes), and every
one of its 830 comment lines is in fixes/. The file was then deleted; its
last copy: git show 37a5f9a:Quest/Data/QuestDBManual.lua.
"""
import argparse, pathlib, re, sys
from lupa.lua51 import LuaRuntime

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / "Tools" / "quest_db"))
import fixes as F  # noqa: E402

MANUAL = ROOT / "Quest" / "Data" / "QuestDBManual.lua"


# ---------------------------------------------------------------------------
# Tokens
# ---------------------------------------------------------------------------

TOKEN = re.compile(r"""
    (?P<comment>--[^\n]*)
  | (?P<str>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')
  | (?P<num>\d+(?:\.\d+)?(?:[eE][-+]?\d+)?)
  | (?P<name>[A-Za-z_][A-Za-z0-9_]*)
  | (?P<op>\.\.|==|~=|<=|>=|[{}\[\]()=,;.#+\-*/<>:])
  | (?P<nl>\n)
  | (?P<ws>[ \t\r]+)
""", re.X)


def tokens(src):
    out, line = [], 1
    for m in TOKEN.finditer(src):
        kind = m.lastgroup
        text = m.group()
        if kind == "nl":
            line += 1
            continue
        if kind == "ws":
            continue
        if kind == "comment":
            text = text[2:]
            text = text[1:] if text.startswith(" ") else text
        out.append((kind, text, line))
    return out


# ---------------------------------------------------------------------------
# Where each comment belongs
# ---------------------------------------------------------------------------

class Parsed:
    def __init__(self):
        self.entries = {}       # (table, key) -> [comment, ...]
        self.docs = {}          # table -> [comment, ...] (its header, footer)
        self.general = []       # the file's header
        self.locals = {}        # local name -> [comment, ...]
        self.used = {}          # (table, key) -> local names the entry uses

    def add(self, table, key, comments, names=()):
        self.entries.setdefault((table, key), []).extend(comments)
        if names:
            self.used.setdefault((table, key), set()).update(names)


def parse(src):
    toks = tokens(src)
    p = Parsed()
    i, n = 0, len(toks)
    pending = []
    last_direct = None          # (line, comments) of the last one-line assignment

    def match(j, *want):
        for k, w in enumerate(want):
            if j + k >= n:
                return False
            kind, text, _ = toks[j + k]
            if w.startswith(":"):
                if kind != w[1:]:
                    return False
            elif text != w:
                return False
        return True

    def balanced(j):
        """Index after the {...} starting at j; comments inside are returned."""
        depth, inner, names = 0, [], set()
        while j < n:
            kind, text, _ = toks[j]
            if kind == "comment":
                inner.append(text)
            elif kind == "name" and text.isupper():
                names.add(text)
            elif text == "{":
                depth += 1
            elif text == "}":
                depth -= 1
                if depth == 0:
                    return j + 1, inner, names
            j += 1
        raise ValueError("unbalanced braces")

    def rest_of_line(j):
        line = toks[j][2]
        names = set()
        while j < n and toks[j][2] == line and toks[j][0] != "comment":
            if toks[j][0] == "name" and toks[j][1].isupper():
                names.add(toks[j][1])
            j += 1
        trailing = []
        if j < n and toks[j][0] == "comment" and toks[j][2] == line:
            trailing.append(toks[j][1])
            j += 1
        return j, trailing, names

    def table_entries(table, j):
        """Entries of the table constructor at j ("{"); returns the index after it."""
        assert toks[j][1] == "{"
        j += 1
        index = 0
        pend = []
        prev = None             # (key, end line)
        while j < n:
            kind, text, line = toks[j]
            if kind == "comment":
                if prev and line == prev[1]:
                    p.add(table, prev[0], [text])
                else:
                    pend.append(text)
                j += 1
                continue
            if text == "}":
                p.docs.setdefault(table, []).extend(pend)
                return j + 1
            if text in (",", ";"):
                j += 1
                continue
            if match(j, "[", ":num", "]", "="):
                key = int(toks[j + 1][1])
                j += 4
            elif match(j, ":name", "=") and not match(j, ":name", "=", "="):
                key = toks[j][1]
                j += 2
            else:
                index += 1
                key = index
            inner, names = [], set()
            depth = 0
            while j < n:
                kind2, text2, line2 = toks[j]
                if depth == 0 and text2 in (",", ";", "}"):
                    break
                if kind2 == "comment":
                    inner.append(text2)
                elif kind2 == "name" and text2.isupper():
                    names.add(text2)
                elif text2 == "{":
                    depth += 1
                elif text2 == "}":
                    depth -= 1
                end_line = line2
                j += 1
            if j < n and toks[j][1] in (",", ";"):
                end_line = toks[j][2]
            p.add(table, key, pend + inner, names)
            pend = []
            prev = (key, end_line)
        raise ValueError("unterminated table " + table)

    first_statement = True
    while i < n:
        kind, text, line = toks[i]
        if kind == "comment":
            pending.append((text, line))
            i += 1
            continue
        if first_statement:
            p.general.extend(t for t, _ in pending)
            pending = []
            first_statement = False
        comments = [t for t, _ in pending]
        # QuestData.X = QuestData.X or {}  /  local QuestData = ...
        if match(i, "QuestData", ".", ":name", "=", "{"):
            table = toks[i + 2][1]
            p.docs.setdefault(table, []).extend(comments)
            pending = []
            i = table_entries(table, i + 4)
            last_direct = None
            continue
        if match(i, "QuestData", ".", ":name", "[", ":num", "]", "="):
            table, key = toks[i + 2][1], int(toks[i + 4][1])
            j = i + 7
            if toks[j][1] == "{":
                j2, inner, names = balanced(j)
                j3, trailing, _ = j2, [], set()
                if j3 < n and toks[j3][0] == "comment" and toks[j3][2] == toks[j2 - 1][2]:
                    trailing = [toks[j3][1]]
                    j3 += 1
                end = toks[j2 - 1][2]
            else:
                j3, trailing, names = rest_of_line(j)
                inner = []
                end = line
                # QuestData.T[a] = QuestData.T[b]: the same entry as b.
                if match(j, "QuestData", ".", ":name", "[", ":num", "]"):
                    inner = ["The same as %s[%s]." % (toks[j + 2][1], toks[j + 4][1])]
            if not comments and last_direct and last_direct[0] == line - 1:
                comments = list(last_direct[1])
            p.add(table, key, comments + inner + trailing, names)
            last_direct = (end, comments)
            pending = []
            i = j3
            continue
        if text == "local" and match(i + 1, ":name", "="):
            name = toks[i + 1][1]
            j = i + 3
            if toks[j][1] == "{":
                j, inner, _ = balanced(j)
                trailing = []
            else:
                j, trailing, _ = rest_of_line(j)
                inner = []
            p.locals[name] = comments + inner + trailing
            pending = []
            i = j
            continue
        if text == "do":
            # A block that computes entries: its comments go to each.
            depth = 1
            j = i + 1
            while j < n and depth:
                t = toks[j][1]
                if toks[j][0] == "name" and t in ("do", "then", "function"):
                    depth += 1
                elif toks[j][0] == "name" and t == "end":
                    depth -= 1
                elif match(j, "QuestData", ".", ":name", "[", ":num", "]", "="):
                    p.add(toks[j + 2][1], int(toks[j + 4][1]), comments)
                j += 1
            pending = []
            i = j
            continue
        # Anything else: a line we don't keep (QuestData.Names = QuestData.Names or {}).
        j, trailing, _ = rest_of_line(i)
        p.general.extend(comments + trailing)
        pending = []
        i = j
    p.general.extend(t for t, _ in pending)
    return p


# ---------------------------------------------------------------------------
# Values
# ---------------------------------------------------------------------------

def run_manual(lua=None):
    lua = lua or LuaRuntime(unpack_returned_tuples=True)
    lua.execute("AzerothAtlas = { QuestData = {} }; _G.AzerothAtlas = AzerothAtlas")
    lua.execute(MANUAL.read_text(encoding="utf-8"))
    return lua, lua.eval("AzerothAtlas.QuestData")


def seed_names():
    """Quest names and starting maps from the generated rows, for titles and files."""
    from view import runtime  # noqa: E402  (Tools/quest_db)
    lua, _ = runtime()
    out = {}
    for qid, row in lua.eval("AzerothAtlas.Modules.Quest.Catalog.Quests").items():
        header = row["Quest"] or ""
        maps = []
        for se in (row["Start"] or "", row["End"] or ""):
            m = re.match(r"^\d+\|(\d+)\|", se)
            if m:
                maps.append(int(m.group(1)))
        for objs in (row["Objectives"] or {}).values():
            for loc in (objs or {}).values():
                m = re.match(r"^[^|]*\|(\d+)\|", str(loc))
                if m:
                    maps.append(int(m.group(1)))
        out[int(qid)] = (header.split("|")[0], maps[0] if maps else None)
    instances = {int(k): str(v).split("|")[0] for k, v in lua.eval("AzerothAtlas.QuestData.Instances").items()}
    # The Dungeon* tables key by the game's instance id (GetInstanceInfo):
    # names from the dungeon list (wings: the dungeon's own name).
    for row in lua.eval("AzerothAtlas.QuestData.DungeonList").values():
        inst, name = int(row["inst"]), str(row["name"])
        if row["wing"]:
            name = re.split(r" - | \(", name)[0]
        instances.setdefault(inst, name)
    zones = {int(k): str(v) for k, v in lua.eval("AzerothAtlas.Map.ZoneNames or {}").items()}
    return out, instances, zones


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "other"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="report only, write nothing")
    args = ap.parse_args()

    src = MANUAL.read_text(encoding="utf-8")
    parsed = parse(src)
    lua, QD = run_manual()
    ltype = lua.eval("type")
    values = {}
    for table in QD.keys():
        if table not in F.TABLE_KIND:
            sys.exit("QuestDBManual.lua sets %s, which has no fix kind" % table)
        values[table] = F.from_lua(QD[table], ltype)

    # Zone names for the files: ZoneNames.lua is loaded by view.runtime only
    # through NxMapData; read it directly.
    zl = LuaRuntime()
    zl.execute("AzerothAtlas = { Map = {} }; _G.AzerothAtlas = AzerothAtlas")
    zl.execute((ROOT / "Map/Data/ZoneNames.lua").read_text(encoding="utf-8").lstrip("﻿"))
    sys.path.insert(0, str(ROOT / "Tools" / "quest_db"))
    rows, instances, _ = seed_names()
    zones = {int(k): str(v) for k, v in zl.eval("AzerothAtlas.Map.ZoneNames").items()}
    # Forever's own zones aren't in ZoneNames: NxMapData's names.
    nx = LuaRuntime()
    nx.execute("AzerothAtlas = { Map = {} }; _G.AzerothAtlas = AzerothAtlas")
    nx.execute((ROOT / "Map/Data/NxMapData.lua").read_text(encoding="utf-8").lstrip("﻿"))
    for k, w in nx.eval("AzerothAtlas.Map.MapWorldInfo").items():
        if w["Name"]:
            zones.setdefault(int(k), str(w["Name"]))

    def why(table, key):
        lines = list(parsed.entries.get((table, key), []))
        for name in sorted(parsed.used.get((table, key), ())):
            for c in parsed.locals.get(name, []):
                lines.append("%s: %s" % (name, c))
        return "\n".join(lines) or None

    # Records by scope and id.
    records = {}                # (scope, id) -> [(field, value, why)]
    chains = []
    unmatched = []
    for table, t in values.items():
        kind = F.TABLE_KIND[table]
        scope = F.KINDS[kind][0]
        if scope == "chain":
            for i, c in enumerate(t if isinstance(t, list) else t.get("list", []), 1):
                chains.append((c, why(table, i)))
            continue
        if isinstance(t, list):
            t = {str(i): v for i, v in enumerate(t, 1)}
        for key, v in t.items():
            if key == "list":
                sys.exit("%s has a numbered part" % table)
            key = int(key)
            if (table, key) not in parsed.entries and why(table, key) is None:
                unmatched.append((table, key))
            records.setdefault((scope, key), []).append((kind, v, why(table, key)))
    order = list(F.KINDS)
    for r in records.values():
        r.sort(key=lambda f: order.index(f[0]))

    # Which file each record goes in.
    def quest_place(qid, fx):
        f = dict((k, v) for k, v, _ in fx)
        if "dungeons" in f:
            inst = int(str(f["dungeons"]).split(",")[0])
            return "dungeons", instances.get(inst, "instance %d" % inst)
        zone = None
        for se in (f.get("start"), f.get("start_if_missing"), (f.get("row") or {}).get("Start"),
                   f.get("turnin"), f.get("turnin_if_missing")):
            m = re.match(r"^\d+\|(\d+)\|", se or "")
            if m:
                zone = int(m.group(1))
                break
        zone = zone or rows.get(qid, (None, None))[1]
        if not zone:
            for locs in (f.get("objectives") or {}).values():
                for loc in (locs if isinstance(locs, list) else []):
                    m = re.match(r"^[^|]*\|(\d+)\|", str(loc))
                    if m:
                        zone = int(m.group(1))
                        break
                if zone:
                    break
        if zone in instances:
            return "dungeons", instances[zone]
        return "zones", zones.get(zone, "Other")

    files = {}
    for (scope, key), fx in sorted(records.items()):
        if scope == "quest":
            folder, name = quest_place(key, fx)
            title = rows.get(key, (None,))[0] or (dict((k, v) for k, v, _ in fx).get("row") or {}).get("Quest", "").split("|")[0]
        elif scope == "dungeon":
            folder, name = "dungeons", instances.get(key, "instance %d" % key)
            title = name
        else:
            folder, name, title = "", "npcs", None
        path = ("%s/%s.toml" % (folder, slug(name))) if folder else "npcs.toml"
        files.setdefault(path, (name, []))[1].append((scope, key, title, fx))

    header = ("%s: hand fixes to the quest database (Tools/quest_db/fixes.py has every field,\n"
              "fixes/README.md what each means). Converted from Quest/Data/QuestDBManual.lua\n"
              "on 2026-12-02; edit here, then run python Tools/quest_db/build.py.")
    out = {}
    for path, (name, recs) in files.items():
        out[path] = F.dump_file(header % name, recs)
    out["chains.toml"] = F.dump_file(header % "Chains", [], chains)

    # The README: every table's own description, word for word.
    readme = ["# Hand fixes to the quest database", "",
              "One TOML file per zone (`zones/`) or dungeon (`dungeons/`), plus `npcs.toml` and",
              "`chains.toml`. Each fix is `[quest.<id>.<field>]` (or `npc`, `dungeon`) with a",
              "`value` and, in `why`, the reason. `python Tools/quest_db/build.py` checks them and",
              "builds `Quest/Data`; `--why <questID>` shows where each part of a quest comes from.", "",
              "## Fields", "", "| Field | For | Fills | Holds |", "| --- | --- | --- | --- |"]
    for k, (scope, table, desc) in F.KINDS.items():
        readme.append("| `%s` | %s | `%s` | %s |" % (k, scope, table, desc.replace("|", "\\|")))
    readme += ["", "## What the old file said about each table", "",
               "Kept word for word from `Quest/Data/QuestDBManual.lua`, where each table had its own",
               "header comment.", ""]
    readme += ["### The file's header", "", "```text"] + parsed.general + ["```", ""]
    for table in sorted(parsed.docs):
        if not parsed.docs[table]:
            continue
        readme += ["### `%s` (%s)" % (F.TABLE_KIND.get(table, table), table), "", "```text"]
        readme += parsed.docs[table] + ["```", ""]
    out["README.md"] = "\n".join(readme) + "\n"

    print("%d records in %d files, %d chains" % (len(records), len(files), len(chains)))
    if unmatched:
        print("entries with no comment:", len(unmatched))
    if args.check:
        return
    folder = F.FIXES
    if folder.exists():
        for old in folder.rglob("*.toml"):
            old.unlink()
    for path, text in out.items():
        p = folder / path
        p.parent.mkdir(parents=True, exist_ok=True)
        p.write_text(text, encoding="utf-8", newline="\n")
    print("wrote", folder)


if __name__ == "__main__":
    main()
