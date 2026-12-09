"""Static checks on the addon's own code (2026-12-02, from the architecture review).

Lua has no ReferenceError: a misspelled name is silently nil, and a name
assigned without `local` silently becomes a global that every addon shares
(and that WoW can blame us for: taint). The map tests also answer unknown
names with a stand-in, so neither mistake can fail a normal test. These two
checks catch them without running anything:

  globals   every file is compiled under Lua 5.1 and its bytecode read:
            writes to globals (SETGLOBAL) must be on the allowed list, and
            lower-case global reads (GETGLOBAL) must be Lua's, WoW's or ours
            - anything else is a missing `local` or a typo. And no global
            read of a name the file declares as a file-level local (any
            case): that's a use above the declaration, which reads the
            (empty) global instead - QuestRouting.lua's PickupRes, 2026-12-04.
  lookups   every `Modules.Quest.X` / `Modules.Map.X` / `Modules.Settings.X`
            name one part uses to find another must be registered by some
            file (`X = ...` or `function ...X`), so a rename can't quietly
            blank a feature.
  quest link  map code takes quest parts only through Map/QuestLink.lua
            (QuestLink:Get), uses nothing on them that QuestLink.PARTS
            doesn't list, and the quest file registering each part still
            defines everything listed.

Also prints how much room the biggest files have left under Lua 5.1's
200-locals limit (informational).
"""
import collections
import pathlib
import re
import struct

from lupa.lua51 import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parents[2]
SKIP = {".git", "Libs", "Tools", "Docs", "Gfx", "Snd", "Screenshots", ".claude"}

# Global writes we mean to make.
ALLOWED_WRITE_PREFIXES = ("AzerothAtlas", "SLASH_", "BINDING_")

LUA_STD = set("""assert collectgarbage dofile error gcinfo getfenv getmetatable ipairs load loadfile loadstring
module newproxy next pairs pcall print rawequal rawget rawset require select setfenv setmetatable tonumber
tostring type unpack xpcall _G _VERSION coroutine debug io math os package string table bit""".split())
WOW_LOWER = set("""abs acos asin atan atan2 ceil cos deg exp floor fmod frexp ldexp log log10 max min mod rad random
sin sqrt tan format gmatch gsub strbyte strchar strfind strlen strlower strmatch strrep strrev strsub strupper
strtrim strsplit strjoin strconcat strsplittable tostringall foreach foreachi getn sort tinsert tremove wipe date time
difftime debugstack debugprofilestart debugprofilestop debuglocals hooksecurefunc issecure issecurevariable securecall
securecallfunction secureexecuterange geterrorhandler seterrorhandler forceinsecure scrub issecretvalue issecrettable
canaccessvalue canaccesssecrets getglobal setglobal strlenutf8 strcmputf8i tContains tDeleteItem tInvert
fastrandom tAppendAll tFilter""".split())


def code_files():
    for p in sorted(ROOT.rglob("*.lua")):
        parts = set(p.relative_to(ROOT).parts)
        if parts & SKIP or "Data" in parts:
            continue
        yield p


def rel(p):
    return str(p.relative_to(ROOT)).replace("\\", "/")


# ------------------------------------------------------------------ bytecode
class _Reader:
    """Just enough of the Lua 5.1 bytecode format to list global reads and writes."""

    def __init__(self, b):
        assert b[:4] == b"\x1bLua" and b[4] == 0x51, "not Lua 5.1 bytecode"
        self.b = b
        self.order = "little" if b[6] == 1 else "big"
        self.fmt = "<d" if b[6] == 1 else ">d"
        self.int_sz, self.size_t_sz = b[7], b[8]
        self.i = 12

    def _n(self, size):
        v = int.from_bytes(self.b[self.i:self.i + size], self.order)
        self.i += size
        return v

    def byte(self):
        return self._n(1)

    def int(self):
        return self._n(self.int_sz)

    def string(self):
        n = self._n(self.size_t_sz)
        if n == 0:
            return None
        s = self.b[self.i:self.i + n - 1]
        self.i += n
        return s.decode("utf-8", "replace")

    def function(self, out):
        self.string(); self.int(); self.int()
        self.byte(); self.byte(); self.byte(); self.byte()
        code = [self.int() for _ in range(self.int())]
        consts = []
        for _ in range(self.int()):
            t = self.byte()
            if t == 0:
                consts.append(None)
            elif t == 1:
                consts.append(bool(self.byte()))
            elif t == 3:
                consts.append(struct.unpack(self.fmt, self.b[self.i:self.i + 8])[0]); self.i += 8
            elif t == 4:
                consts.append(self.string())
            else:
                raise ValueError("constant type %d" % t)
        for _ in range(self.int()):
            self.function(out)
        lines = [self.int() for _ in range(self.int())]
        for _ in range(self.int()):
            self.string(); self.int(); self.int()
        for _ in range(self.int()):
            self.string()
        for pc, ins in enumerate(code):
            op = ins & 0x3F
            if op in (5, 7):  # GETGLOBAL, SETGLOBAL
                out.append(("get" if op == 5 else "set", consts[(ins >> 14) & 0x3FFFF],
                            lines[pc] if pc < len(lines) else 0))


def _say(lines, ok, name, detail=None):
    if not ok:
        lines.append("FAIL %s%s" % (name, ("  [%s]" % detail) if detail else ""))
    return ok


_FILE_LOCAL = re.compile(r"^local\s+(?:function\s+(\w+)|([\w\s,]+?)\s*(?:=|$))", re.M)


def _file_locals(text):
    """{name: line} for the locals a file declares at its top level
    (`local function X`, `local a, b = ...` at the start of a line)."""
    out = {}
    for m in _FILE_LOCAL.finditer(text):
        names = [m.group(1)] if m.group(1) else [n.strip() for n in m.group(2).split(",")]
        for n in names:
            if re.fullmatch(r"\w+", n) and n not in out:
                out[n] = text.count("\n", 0, m.start()) + 1
    return out


def globals_check():
    lua = LuaRuntime(encoding=None)
    dump = lua.eval("function(s, n) local f = loadstring(s, n) return f and string.dump(f) end")
    per_file, sets, decls = {}, set(), {}
    for p in code_files():
        src = p.read_bytes().lstrip(b"\xef\xbb\xbf")
        b = dump(src, ("@" + rel(p)).encode())
        if not b:
            continue  # the syntax suite reports it
        out = []
        _Reader(bytes(b)).function(out)
        per_file[rel(p)] = out
        decls[rel(p)] = _file_locals(src.decode("utf-8", "replace"))
        sets.update(n for kind, n, _ in out if kind == "set")
    passed = failed = 0
    lines = []
    for name, out in per_file.items():
        bad_sets = ["%s (line %d)" % (n, ln) for kind, n, ln in out
                    if kind == "set" and not n.startswith(ALLOWED_WRITE_PREFIXES)]
        bad_gets = ["%s (line %d)" % (n, ln) for kind, n, ln in out
                    if kind == "get" and n[:1].islower() and n not in LUA_STD
                    and n not in WOW_LOWER and n not in sets]
        # `local X = X` reads the global on its own line, on purpose.
        early = ["%s (line %d, declared line %d)" % (n, ln, decls[name][n]) for kind, n, ln in out
                 if kind == "get" and n in decls[name] and ln != decls[name][n]]
        for ok, what, items in ((not bad_sets, "writes no stray globals", bad_sets),
                                (not bad_gets, "reads no unknown lower-case globals", bad_gets),
                                (not early, "uses no file-level local above its declaration", early)):
            if _say(lines, ok, "%s %s" % (name, what), ", ".join(items[:5])):
                passed += 1
            else:
                failed += 1
    # Room left under Lua 5.1's 200-locals limit, for the files with the most.
    check = lua.eval("function(s, n) local f, e = loadstring(s, n) return e end")
    tops = []
    for p in code_files():
        n = len(re.findall(rb"^local\s", p.read_bytes(), re.M))
        tops.append((n, p))
    for _, p in sorted(tops, key=lambda t: -t[0])[:3]:
        src = p.read_bytes().lstrip(b"\xef\xbb\xbf")
        lo, hi = 0, 200
        while lo < hi:
            mid = (lo + hi + 1) // 2
            pad = ("local " + ", ".join("_pad%d" % i for i in range(mid)) + "\n").encode()
            if check(pad + src, ("@" + rel(p)).encode()) is None:
                lo = mid
            else:
                hi = mid - 1
        lines.append("  note: %s has room for %d more file-level locals (Lua 5.1 allows 200)" % (rel(p), lo))
    return passed, failed, lines


def _strip_comments(s):
    s = re.sub(r"--\[(=*)\[.*?\]\1\]", "", s, flags=re.S)
    return re.sub(r"--[^\n]*", "", s)


ALIAS = re.compile(r"local\s+(\w+)\s*=\s*(?:_G\.)?AzerothAtlas\.Modules\.(Quest|Map|Settings)[ \t]*(?:$|;|--)", re.M)


def lookups_check():
    defined = collections.defaultdict(set)
    used = collections.defaultdict(list)
    for p in code_files():
        if "Companion" in p.relative_to(ROOT).parts:
            continue
        src = _strip_comments(p.read_text(encoding="utf-8", errors="replace"))
        aliases = {"AzerothAtlas.Modules.Quest": "Quest", "AzerothAtlas.Modules.Map": "Map",
                   "AzerothAtlas.Modules.Settings": "Settings"}
        for m in ALIAS.finditer(src):
            aliases[m.group(1)] = m.group(2)
        for alias, mod in aliases.items():
            a = re.escape(alias)
            for m in re.finditer(r"(?<![\w.])" + a + r"\.(\w+)\s*=(?!=)", src):
                defined[mod].add(m.group(1))
            for m in re.finditer(r"function\s+" + a + r"[.:](\w+)", src):
                defined[mod].add(m.group(1))
            for m in re.finditer(r"(?<![\w.])" + a + r"[.:](\w+)", src):
                used[(mod, m.group(1))].append("%s:%d" % (rel(p), src.count("\n", 0, m.start()) + 1))
    passed = failed = 0
    lines = []
    for (mod, name), places in sorted(used.items()):
        if _say(lines, name in defined[mod], "Modules.%s.%s is registered somewhere" % (mod, name),
                ", ".join(places[:3])):
            passed += 1
        else:
            failed += 1
    return passed, failed, lines


# ------------------------------------------------------------------ quest link
QUEST_LINK = ROOT / "Map" / "QuestLink.lua"
GET = r'(?:AzerothAtlas\.Modules\.Map\.)?QuestLink:Get\("(\w+)"\)'


def _quest_link_parts():
    src = _strip_comments(QUEST_LINK.read_text(encoding="utf-8"))
    block = src.split("QuestLink.PARTS = {", 1)[1].split("\n}", 1)[0]
    return {name: set(re.findall(r'"(\w+)"', body)) for name, body in re.findall(r"(\w+)\s*=\s*\{([^}]*)\}", block)}


def _map_uses(text, where):
    """[(part, member, place)] for one Map file: members used on a part got
    from QuestLink:Get, directly or through a helper that hands one back."""
    out = []
    rows = text.split("\n")
    helpers = dict(re.findall(r"local function (\w+)\(\)\s*\n\s*return " + GET + r"\s*\n\s*end", text))
    for name, part in helpers.items():
        for m in re.finditer(r"\b%s\(\)[:.](\w+)" % name, text):
            out.append((part, m.group(1), where))
    pick = GET + (r"|\b(%s)\(\)" % "|".join(helpers) if helpers else "")
    for i, row in enumerate(rows):
        m = re.match(r"\s*local\s+([\w\s,]+?)\s*=\s*(.+)$", row)
        if not m:
            continue
        bound = [g[0] or helpers[g[1]] for g in re.findall(pick, m.group(2))] if helpers else re.findall(GET, m.group(2))
        if not bound:
            continue
        # The rest of the function the line is in.
        scope = []
        for r2 in rows[i + 1:]:
            if re.match(r"(?:end\b|(?:local )?function\b)", r2):
                break
            scope.append(r2)
        scope = "\n".join(scope)
        for name, part in zip((n.strip() for n in m.group(1).split(",")), bound):
            for u in re.finditer(r"(?<![\w.])%s[:.](\w+)" % re.escape(name), scope):
                out.append((part, u.group(1), "%s:%d" % (where, i + 1)))
    return out


def quest_link_check():
    """Map code reaches the quest module only through Map/QuestLink.lua, and
    both sides keep to what it declares: the map uses nothing on a part that
    isn't listed, and the quest module still defines everything listed."""
    parts = _quest_link_parts()
    lines, counts = [], [0, 0]

    def ok(cond, what, where=None):
        counts[0 if _say(lines, cond, what, where) else 1] += 1

    uses = []
    for p in sorted((ROOT / "Map").glob("*.lua")):
        if p == QUEST_LINK:
            continue
        text = _strip_comments(p.read_text(encoding="utf-8", errors="replace"))
        ok("Modules.Quest" not in text, "%s reaches the quest module only through QuestLink" % rel(p))
        for m in re.finditer(GET, text):
            ok(m.group(1) in parts, "QuestLink declares part %s" % m.group(1),
               "%s:%d" % (rel(p), text.count("\n", 0, m.start()) + 1))
        uses += _map_uses(text, rel(p))
    for part, member, where in sorted(set(uses)):
        ok(member in parts.get(part, ()), "QuestLink declares %s.%s, which the map uses" % (part, member), where)

    # Everything declared is defined by the file that registers the part
    # (function X:m, X.m = ..., self.m = ...).
    files = {}
    for p in sorted((ROOT / "Quest").glob("*.lua")):
        text = _strip_comments(p.read_text(encoding="utf-8", errors="replace"))
        for part, local in re.findall(r"^(?:Q|AzerothAtlas\.Modules\.Quest)\.(\w+)\s*=\s*(\w+)\s*$", text, re.M):
            files[part] = (p, local, text)
    for part, members in sorted(parts.items()):
        ok(part in files, "the quest module registers %s, which QuestLink declares" % part)
        if part not in files:
            continue
        p, local, text = files[part]
        defined = set(re.findall(r"function\s+%s[.:](\w+)" % local, text))
        # Assignments, several at once too: X.a, self.b = ...
        target = r"(?<![\w.])(?:%s|self)\.\w+" % local
        for lhs in re.findall(r"(%s(?:\s*,\s*%s)*)\s*=(?!=)" % (target, target), text):
            defined |= set(re.findall(r"\.(\w+)", lhs))
        for member in sorted(members):
            ok(member in defined, "%s (%s) defines %s, which QuestLink declares" % (part, rel(p), member))
    return counts[0], counts[1], lines
