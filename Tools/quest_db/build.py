"""Builds the addon's quest database, Quest/Data/QuestDB*.lua (2026-12-02).

    python Tools/quest_db/build.py             build it
    python Tools/quest_db/build.py --check     is Quest/Data what the build makes?
                                               (npm run deploy / release run this)
    python Tools/quest_db/build.py --why 654   where each part of quest 654 comes from

One quest database, made from three inputs, in this order:

  seed/        what the import tools wrote (Tools/one_off_imports, from the
               saved addon copies): Carbonite's rows, QuestieDB's rules,
               chains, routes, drop rates, Wowhead Forever's sides. Never
               edited by hand; re-run the tool instead.
  fixes/       the hand fixes: one TOML file per zone or dungeon, one entry
               per quest and field, each with why (fixes.py: the fields and
               the checks they must pass).
  recordings/  what players recorded with the Collector addon
               (Tools/import_collected.py writes it).

The steps are apply.lua's and the addon's own recording code
(QuestCollector.lua). The game loads the result as it is and folds in,
by the same code, what the player records themself. Every Quest/Data/QuestDB*.lua file is
written here; nothing else writes them.
"""
import argparse, pathlib, re, sys
from lupa.lua51 import LuaRuntime

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import fixes as F  # noqa: E402
import view as V   # noqa: E402

SEED = HERE / "seed"
RECORDINGS = HERE / "recordings" / "QuestDBCollected.lua"
OUT = ROOT / "Quest" / "Data"

# The seed files, in the order the game loaded them before the build.
SEED_FILES = ["QuestDB1.lua", "QuestDB2.lua", "QuestDB3.lua", "QuestDB4.lua", "QuestDB5.lua", "QuestDB6.lua",
              "QuestDBExtras.lua", "QuestDBImported.lua", "QuestDBRules.lua", "QuestDBRoutes.lua",
              "QuestDBChains.lua", "QuestDBDropRates.lua", "QuestDBWowhead.lua", "DungeonQuestsDGF.lua",
              "QuestDBCaves.lua"]
ROW_SEED = {i: "QuestDB%d.lua" % i for i in range(1, 7)}
ROW_SEED[7] = "QuestDBImported.lua"
# The dungeon side's own data, loaded as the game loads it (not built here).
OTHER_DATA = ["Quest/Data/DungeonList.lua", "Quest/Data/DungeonLootData.lua", "Quest/Data/RaidData.lua",
              "Quest/Data/DungeonMobData.lua", "Quest/Data/QuestieObjectiveIds.lua"]

ROW_FILES = ["QuestDB%d.lua" % i for i in range(1, 7)]
ROW_LEVELS = ["1-10", "11-20", "21-30", "31-40", "41-50", "51 and up"]
# Every other table the build writes, by file. A table missing from here,
# CONSUMED and OTHER_TABLES stops the build (nothing is dropped unseen).
TABLE_FILES = {
    "QuestDBExtras.lua": ("NPC names, prerequisites, class quests, more givers and turn-ins, dungeons, Questie's blacklist",
                          ["Names", "Prev", "RequiredClasses", "StartAlts", "EndAlts", "Instances",
                           "ObjectiveDungeons", "EndpointDungeons", "Blacklist"]),
    "QuestDBRules.lua": ("who can take each quest and when (QuestieDB's rules), items, patrols, repeatables, "
                         "quests handed in without being picked up, NPCs with no fixed spot",
                         ["Rules", "StartItems", "Patrols", "QuestItems", "ProvidedItems", "Repeatable", "TurnInOnly",
                          "WanderingNpcs"]),
    "QuestDBRoutes.lua": ("escort routes", ["Routes"]),
    "QuestDBChains.lua": ("quest chains", ["Chains", "ChainNext", "ManualChains"]),
    "QuestDBDropRates.lua": ("objective item drop rates", ["DropRates"]),
    "QuestDBSteps.lua": ("how objectives are worked: notes, steps placed by their text, item buttons, map steps, "
                         "quests shown without shading, the parts done inside caves",
                         ["ObjectiveNotes", "ManualObjectivesByText", "ManualQuestItems", "HandObjectives",
                          "ObjectiveSources", "RecordedSides", "StepQuests", "UnshadedQuests", "CaveParts",
                          "PickupNeeds", "TurnInNotes"]),
    "QuestDBDungeons.lua": ("dungeon quests: each Dungeon Journal entry's quests, where they're picked up, "
                            "unlock chains; quests done in dungeons: the dungeon, boss, rooms, hints and marks",
                            ["DungeonGoals", "DungeonPickups", "DungeonQuests", "UnlockChains",
                             "QuestDungeons", "DungeonQuestBosses", "DungeonObjectiveHints", "DungeonObjectiveRooms",
                             "DungeonObjectiveAreas", "DungeonQuestMarks", "ExtraEntrances", "JournalStarts",
                             "JournalPickups", "ChainWaits"]),
}
# The game's load order (Quest/Quest.xml; Tools/tests check it).
GAME_FILES = ["Quest/Data/" + f for f in ROW_FILES + list(TABLE_FILES)]
# Applied by the build; the game never sees them.
CONSUMED = {"Chunks", "Collected", "ManualRows", "ManualSide", "WowheadSide", "ManualStart", "ManualEnd",
            "ManualNpcPositions", "ManualStartOverride", "ManualEndOverride", "ManualObjectives", "ManualRoutes",
            "ManualStartAlts", "ManualRequiredClasses", "ManualProvidedItems", "ManualRules", "ManualPatrols",
            "BlacklistKeep", "NotInGame", "DGF", "JournalAdd", "JournalDrop", "JournalChains"}
OTHER_TABLES = {"DungeonList", "Encounters", "QuestieObjectiveIds"}
KEEP_PRIVATE = {"_recorded"}       # a "_" key that is data, not a cache

HEADER = """-- AUTO-GENERATED by Tools/quest_db/build.py - do not edit by hand.
-- The quest database: {what}.
-- Built from Tools/quest_db/seed (ported from Carbonite / Carbonite.Quests and
-- QuestieDB, GPL-3.0, and Wowhead Forever), the hand fixes in
-- Tools/quest_db/fixes and what players recorded (Tools/quest_db/recordings).
-- Change those, then run python Tools/quest_db/build.py;
-- --why <questID> shows where each part of a quest comes from.

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.QuestData = AzerothAtlas.QuestData or {{}}
local QuestData = AzerothAtlas.QuestData
"""


# ---------------------------------------------------------------------------
# Running the steps
# ---------------------------------------------------------------------------

class Build:
    """The build's Lua state, step by step."""

    def __init__(self, fixes=None, watch=None):
        self.fixes = fixes if fixes is not None else self._load_fixes()
        self.watch = watch              # a quest id: its facts after each step
        self.steps = []                 # (step, facts)
        lua = self.lua = LuaRuntime(unpack_returned_tuples=True)
        self.messages = []
        lua.globals().print = lambda *a: self.messages.append("\t".join(str(x) for x in a))
        V._load(lua, V.TESTS / "harness.lua", "harness.lua")
        V._load(lua, V.TESTS / "ui_mock.lua", "ui_mock.lua")
        for f in V.MAP_DATA:
            V._load(lua, ROOT / f, f)
        lua.execute(V._engine_functions())
        for f in SEED_FILES:
            V._load(lua, SEED / f, "seed/" + f)
        lua.execute(F.lua_source(self.fixes))
        V._load(lua, RECORDINGS, "recordings/" + RECORDINGS.name)
        for f in OTHER_DATA:
            V._load(lua, ROOT / f, f)
        for f in V.CODE_FILES:
            V._load(lua, ROOT / f, f)
        V._load(lua, HERE / "view.lua", "view.lua")
        V._load(lua, HERE / "apply.lua", "apply.lua")
        B = self.B = lua.globals().BUILD
        B.seedRows()
        self._step("seed")
        B.tables()
        B.rows()
        self._step("fixes")
        lua.execute("AzerothAtlas.Modules.Quest.Catalog:FinishLoad()")
        self._step("recordings")
        B.faction()
        self._step("faction")
        B.recorded()
        B.dungeons()

    @staticmethod
    def _load_fixes():
        fx, errors = F.load()
        if errors:
            sys.exit("fixes/ can't be read:\n  " + "\n  ".join(errors))
        return fx

    def _step(self, name):
        if self.watch is not None:
            self.steps.append((name, dict(self.B.FACTS(self.watch).items())))

    def check_fixes(self):
        lua = self.lua
        quests = {int(k) for k in lua.eval("AzerothAtlas.Modules.Quest.Catalog.Quests").keys()}
        quests |= {int(k) for k in lua.eval("AzerothAtlas.QuestData.Rules").keys()}
        maps = {int(k) for k in lua.eval("AzerothAtlas.Map.MapWorldInfo").keys()}
        # `dungeons` takes QuestData.Instances keys only (GetQuestDungeon drops
        # anything else); the dungeon-map fixes are keyed by map instance too.
        keys = {int(k) for k in lua.eval("AzerothAtlas.QuestData.Instances").keys()}
        inst = keys | {int(r["inst"]) for r in lua.eval("AzerothAtlas.QuestData.DungeonList").values()}
        journal = {int(r["id"]) for r in lua.eval("AzerothAtlas.QuestData.DungeonList").values()}
        journal |= {int(r["id"]) for r in (lua.eval("AzerothAtlas.RaidData") or {}).values()}
        journal |= {"chain:" + n for n in (lua.eval("AzerothAtlas.DungeonLoot.Chains") or {}).keys()}
        caves = set()
        for f in ("Map/Data/CaveMaps.lua", "Map/Data/CaveMapsBuilt.lua"):
            for v in re.findall(r'[{ ]id = (\d+|"[^"]+")', (ROOT / f).read_text(encoding="utf-8")):
                caves.add(v.strip('"') if v.startswith('"') else int(v))
        return F.check(self.fixes, {"quests": quests, "maps": maps | inst, "instances": inst, "journal": journal,
                                    "caves": caves, "dungeon_keys": keys})

    # -- the result ---------------------------------------------------------

    def py(self, v):
        """A Lua value as Python: lists, dicts with str keys ("12" for 12), "_" keys left out."""
        t = self._type(v)
        if t == "number":
            return int(v) if float(v).is_integer() else float(v)
        if t in ("string", "boolean"):
            return v
        if t != "table":
            raise ValueError("can't write a %s" % t)
        n = 0
        while v[n + 1] is not None:
            n += 1
        out, arr = {}, [self.py(v[i]) for i in range(1, n + 1)]
        for k, x in v.items():
            kt = self._type(k)
            if kt == "number":
                if not float(k).is_integer():
                    raise ValueError("a fractional key %r" % k)
                if 1 <= int(k) <= n:
                    continue
                out[str(int(k))] = self.py(x)
            elif kt == "string":
                if k.startswith("_") and k not in KEEP_PRIVATE:
                    continue
                if self._type(x) == "function":
                    continue
                out[k] = self.py(x)
            else:
                raise ValueError("a %s key" % kt)
        if not out:
            return arr
        if arr:
            out[""] = arr
        return out

    @property
    def _type(self):
        t = getattr(self, "_lt", None)
        if t is None:
            t = self._lt = self.lua.eval("type")
        return t

    def files(self):
        """{ file name: text } for every file the build writes."""
        lua = self.lua
        QD = lua.eval("AzerothAtlas.QuestData")
        names = set(QD.keys())
        unknown = names - CONSUMED - OTHER_TABLES - {t for _, ts in TABLE_FILES.values() for t in ts}
        if unknown:
            sys.exit("The build has tables it doesn't know where to write: %s (build.py TABLE_FILES)"
                     % ", ".join(sorted(unknown)))
        out = {}
        # Rows: back to the seed file they came from, else by level.
        rows = lua.eval("AzerothAtlas.Modules.Quest.Catalog.Quests")
        frm = self.B.From
        by_file = {f: [] for f in ROW_FILES}
        for qid, row in rows.items():
            qid = int(qid)
            i = frm[qid]
            if not i or i > 6:
                level = int((str(row["Quest"]).split("|") + ["0"] * 3)[2] or 0)
                i = min(6, max(1, (level - 1) // 10 + 1))
            by_file[ROW_FILES[i - 1]].append((qid, self.py(row)))
        for i, f in enumerate(ROW_FILES):
            lines = [HEADER.format(what="quest rows, levels %s: header, giver / turn-in, objective locations"
                                   % ROW_LEVELS[i]),
                     "-- Each file only registers a builder; QuestCatalog.lua runs them after login.",
                     "QuestData.Chunks = QuestData.Chunks or {}",
                     "QuestData.Chunks[#QuestData.Chunks + 1] = function()",
                     "return {"]
            for qid, row in sorted(by_file[f]):
                lines.append("[%d]=%s," % (qid, lua_value(row, ROW_ORDER)))
            lines += ["}", "end", ""]
            out[f] = "\n".join(lines)
        for f, (what, tables) in TABLE_FILES.items():
            lines = [HEADER.format(what=what)]
            for name in tables:
                v = QD[name]
                if v is None:
                    lines.append("QuestData.%s = {}" % name)
                    continue
                v = self.py(v)
                if isinstance(v, (dict, list)) and v:
                    lines.append("QuestData.%s = {" % name)
                    for k, x in _entries(v):
                        lines.append("%s%s," % (k, lua_value(x)))
                    lines.append("}")
                else:
                    lines.append("QuestData.%s = %s" % (name, lua_value(v)))
            lines.append("")
            out[f] = "\n".join(lines)
        return out


# ---------------------------------------------------------------------------
# Lua source
# ---------------------------------------------------------------------------

ROW_ORDER = ["Quest", "Start", "End", "Objectives"]


def _key_order(k):
    return (0, int(k), "") if re.fullmatch(r"-?\d+", k) else (1, 0, k)


def _lua_key(k):
    if re.fullmatch(r"-?\d+", k):
        return "[%s]" % k
    if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", k):
        return k
    return "[%s]" % _lua_str(k)


def _lua_str(s):
    out = []
    for ch in s:
        o = ord(ch)
        if ch == "\\":
            out.append("\\\\")
        elif ch == '"':
            out.append('\\"')
        elif ch == "\n":
            out.append("\\n")
        elif ch == "\r":
            out.append("\\r")
        elif o < 32 or o == 127:
            out.append("\\%03d" % o)
        else:
            out.append(ch)
    return '"' + "".join(out) + '"'


def _entries(v):
    """(key source, value) for a table's entries: the list part first."""
    if isinstance(v, list):
        return [("", x) for x in v]
    out = [("", x) for x in v.get("", [])]
    for k in sorted((k for k in v if k != ""), key=_key_order):
        out.append(("%s=" % _lua_key(k), v[k]))
    return out


def lua_value(v, order=None):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        if v != v or v in (float("inf"), float("-inf")):
            raise ValueError("not a finite number")
        return repr(v)
    if isinstance(v, str):
        return _lua_str(v)
    if isinstance(v, list):
        return "{" + ",".join(lua_value(x) for x in v) + "}"
    items = _entries(v)
    if order:
        rank = {("%s=" % k): i for i, k in enumerate(order)}
        items.sort(key=lambda e: (rank.get(e[0], len(order)),))
    return "{" + ",".join("%s%s" % (k, lua_value(x)) for k, x in items) + "}"


# ---------------------------------------------------------------------------
# --why
# ---------------------------------------------------------------------------

def _short(s, n=160):
    s = s or "-"
    return s if len(s) <= n else s[:n] + "..."


def why(qid):
    b = Build(watch=qid)
    lua = b.lua
    row = lua.eval("AzerothAtlas.Modules.Quest.Catalog.Quests")[qid]
    name = str(row["Quest"]).split("|")[0] if row is not None else "(no row)"
    print("Quest %d: %s" % (qid, name))
    frm = b.B.From[qid]
    steps = b.steps
    seed = steps[0][1]
    print("\nseed (Tools/quest_db/seed/%s):" % (ROW_SEED.get(frm) or "no row; tables only"))
    for k in sorted(seed):
        print("  %-16s %s" % (k, _short(seed[k])))
    mine = [f for f in b.fixes if f.key == qid and F.KINDS[f.kind][0] == "quest"]
    for i in range(1, len(steps)):
        name, now = steps[i]
        before = steps[i - 1][1]
        changed = [k for k in sorted(set(before) | set(now)) if before.get(k) != now.get(k)]
        if name == "fixes":
            files = sorted({f.file for f in mine})
            print("\nhand fixes (%s):" % (", ".join("Tools/quest_db/fixes/" + f for f in files) or "none"))
            for f in mine:
                print("  %s (fills %s)" % (f.kind, F.KINDS[f.kind][1]))
                for line in (f.why or "(no reason given)").splitlines():
                    print("      " + line)
            npcs = {int(m) for k in ("Start", "End") for m in re.findall(r'^"(\d+)\|', seed.get(k) or "")}
            for f in b.fixes:
                if F.KINDS[f.kind][0] == "npc" and f.key in npcs:
                    print("  npc %d %s: %s" % (f.key, f.kind, (f.why or "").splitlines()[0] if f.why else ""))
        elif name == "recordings":
            print("\nrecordings (Tools/quest_db/recordings/%s):" % RECORDINGS.name)
        elif name == "faction":
            fold = b.B.Folded[qid]
            print("\nfaction:")
            if fold is not None:
                print("  race mask %s, because %s" % (fold["mask"], fold["why"]))
            sides = lua.eval("AzerothAtlas.QuestData.RecordedSides")[qid]
            if sides:
                print("  recorded doing it: %s (the game lets them past side and race: RecordedSides)" % sides)
        if not changed:
            print("  (no change)" if name != "fixes" or not mine else "  (rows and tables: no change)")
        for k in changed:
            print("  %-16s %s\n  %-16s -> %s" % (k, _short(before.get(k)), "", _short(now.get(k))))
    for kind in ("ObjectiveSources",):
        v = lua.eval("AzerothAtlas.QuestData.%s" % kind)[qid]
        if v is not None:
            print("  %s: %s" % (kind, lua.globals().VIEW_SER(v)))
    # Its chain: a hand chain (fixes/chains.toml) wins over QuestieDB's links
    # (seed QuestDBChains.lua), which win over the rows' next quests. The
    # Dungeon Journal's unlock chain is Forever Dungeon Journal's, else the
    # prerequisites followed back.
    Catalog = lua.eval("AzerothAtlas.Modules.Quest.Catalog")
    # (Nothing back, not two values, for a quest in no chain.)
    res = Catalog.GetChainPart(Catalog, qid)
    part, total = res if isinstance(res, tuple) else (res, None)
    hand = next((f for f in b.fixes if f.kind == "chain" and any(
        qid in (s if isinstance(s, list) else [s]) for s in f.value.get("steps", []))), None)
    generated = lua.eval("AzerothAtlas.QuestData.Chains")[qid]
    unlock = lua.eval("AzerothAtlas.QuestData.UnlockChains")[qid]
    if part or unlock is not None:
        print("\nchain (%s):" % lua.eval("PLAYER.faction"))
    if part:
        src = ("hand chain, Tools/quest_db/fixes/%s: %s" % (hand.file, (hand.why or "").splitlines()[0]) if hand
               else "QuestieDB's links (seed QuestDBChains.lua: %s)" % generated if generated
               else "the rows' prerequisite and next quest")
        print("  part %d of %d, from %s" % (part, total, src))
    if unlock is not None:
        print("  Dungeon Journal unlock chain (Forever Dungeon Journal): %s"
              % ", ".join(str(int(x)) for x in unlock.values()))

    # The Dungeon Journal entries that list it, and why.
    Index = lua.eval("AzerothAtlas.Modules.Quest.DungeonIndex")
    listed = sorted(((k, v[qid]) for k, v in b.B.JournalWhy.items() if v[qid] is not None), key=lambda p: str(p[0]))
    if listed:
        print("\nDungeon Journal (DungeonGoals):")
    for eid, reasons in listed:
        e = Index.Get(Index, eid)
        print("  %-44s %s" % ("%s (%s)" % (e["name"] if e is not None else "?", eid), "; ".join(reasons.values())))
    print("\nin game: Quest/Data/%s" % next(
        (f for f in ROW_FILES if ("[%d]=" % qid) in (OUT / f).read_text(encoding="utf-8")), "(no row)"))


# ---------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="exit 1 if Quest/Data isn't what the build makes")
    ap.add_argument("--why", type=int, metavar="QUESTID", help="where each part of a quest comes from")
    args = ap.parse_args()
    if args.why:
        why(args.why)
        return
    b = Build()
    errors = b.check_fixes()
    for m in b.messages:
        print("  lua:", m)
    if errors:
        print("fixes/: %d problems" % len(errors))
        for e in errors:
            print("  " + e)
        sys.exit(1)
    files = b.files()
    stale = [f for f, text in files.items()
             if not (OUT / f).exists() or (OUT / f).read_text(encoding="utf-8") != text]
    if args.check:
        if stale:
            print("Quest/Data is out of date (run python Tools/quest_db/build.py): " + ", ".join(stale))
            sys.exit(1)
        print("Quest/Data is up to date (%d files, %d fixes)" % (len(files), len(b.fixes)))
        return
    for f in stale:
        (OUT / f).write_text(files[f], encoding="utf-8", newline="\n")
    folded = len(list(b.B.Folded.keys()))
    print("built %d files (%d changed), %d fixes, %d race masks opened by Wowhead's side" % (len(files), len(stale), len(b.fixes), folded))


if __name__ == "__main__":
    main()
