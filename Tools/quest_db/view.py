"""The quest database as the game's code sees it, for comparing two builds.

    python Tools/quest_db/view.py --save Tools/quest_db/_reference
    python Tools/quest_db/view.py --compare Tools/quest_db/_reference

Loads the addon's quest data and code into Lua 5.1 (lupa) on the test
harness's stubs, with the map's real world positions (Map/Data/NxMapData.lua
and MinimapEngine's own GetWorldPos), builds the catalog as the game does at
login (no player data), and writes out every quest, every data table and
what the catalog, rules, recordings and Dungeon Journal answer for each
quest (view.lua). --compare lists every entry that differs.

Written for the move to one quest database (2026-12-02): the reference was
saved from the build before it, and the new build must match it entry by
entry, or each difference is explained and approved.
"""
import argparse, json, pathlib, sys
from lupa.lua51 import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parents[2]
HERE = pathlib.Path(__file__).resolve().parent
TESTS = ROOT / "Tools" / "tests"

# The quest data files the game loads, in Quest/Quest.xml's order: the
# quest database (built by build.py), then the dungeon side's own.
DATA_FILES = [
    "Quest/Data/QuestDB1.lua", "Quest/Data/QuestDB2.lua", "Quest/Data/QuestDB3.lua",
    "Quest/Data/QuestDB4.lua", "Quest/Data/QuestDB5.lua", "Quest/Data/QuestDB6.lua",
    "Quest/Data/QuestDBExtras.lua", "Quest/Data/QuestDBRules.lua", "Quest/Data/QuestDBRoutes.lua",
    "Quest/Data/QuestDBChains.lua", "Quest/Data/QuestDBDropRates.lua", "Quest/Data/QuestDBSteps.lua",
    "Quest/Data/QuestDBDungeons.lua",
    "Quest/Data/DungeonList.lua", "Quest/Data/DungeonLootData.lua", "Quest/Data/DungeonQuestsDGF.lua",
    "Quest/Data/DungeonMobData.lua", "Quest/Data/QuestieObjectiveIds.lua",
]
MAP_DATA = ["Map/Data/NxMapData.lua", "Map/Data/DungeonRoomData.lua", "Map/Data/DungeonJournalData.lua"]
CODE_FILES = [
    "Util/Group.lua",
    "Quest/QuestCatalog.lua", "Quest/QuestRules.lua", "Quest/QuestCollector.lua", "Quest/QuestDebug.lua",
    "Quest/QuestExport.lua", "Quest/QuestPins.lua", "Quest/QuestOverlay.lua", "Quest/QuestRouting.lua",
    "Quest/QuestItems.lua",
    "Quest/DungeonIndex.lua", "Quest/DungeonPlan.lua", "Quest/DungeonFocus.lua", "Quest/DungeonRun.lua",
]
SECTIONS = ["rows", "data", "dungeon", "derived", "dungeons"]

BUILD_CATALOG = """
local C = AzerothAtlas.Modules.Quest.Catalog
for _, build in ipairs(AzerothAtlas.QuestData.Chunks or {}) do
    for id, row in pairs(build()) do C.Quests[id] = row; C.Count = C.Count + 1 end
end
C:FinishLoad()
"""


def _engine_functions():
    """MinimapEngine's own world-position functions, onto the harness's Map."""
    src = (ROOT / "Map/MinimapEngine.lua").read_text(encoding="utf-8").replace("\r\n", "\n")
    out = ["local Map = AzerothAtlas.Map", "Map.DUNGEON_CONT = 99"]
    for name in ("GetWorldPos", "FindContinent", "WorldToZone"):
        i = src.index("function MinimapEngine:%s(" % name)
        j = src.index("\nend\n", i)
        out.append(src[i:j + 4].replace("function MinimapEngine:", "function Map:", 1))
    return "\n".join(out)


def _load(lua, path, name):
    src = path.read_text(encoding="utf-8").lstrip("﻿")
    lua.eval("function(s, n) local f, e = loadstring(s, n) if not f then error(e) end return f end")(src, "@" + name)()


def runtime(data_files=None, code_files=None, setup="", root=ROOT):
    """A Lua state with the quest database loaded and the catalog built."""
    lua = LuaRuntime(unpack_returned_tuples=True)
    errors = []
    lua.globals().print = lambda *a: errors.append("\t".join(str(x) for x in a))
    _load(lua, TESTS / "harness.lua", "harness.lua")
    _load(lua, TESTS / "ui_mock.lua", "ui_mock.lua")
    for f in MAP_DATA:
        _load(lua, root / f, f)
    lua.execute(_engine_functions())
    if setup:
        lua.execute(setup)
    for f in (data_files or DATA_FILES) + (code_files or CODE_FILES):
        _load(lua, root / f, f)
    lua.execute(BUILD_CATALOG)
    _load(lua, HERE / "view.lua", "view.lua")
    lua.globals().VIEW_ERRORS = None
    return lua, errors


def view(lua):
    out = {}
    for s in SECTIONS:
        t = lua.globals().VIEW_SECTION(s)
        out[s] = {str(k): str(v) for k, v in t.items()}
    return out


def save(v, folder):
    folder = pathlib.Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    for s, entries in v.items():
        (folder / (s + ".json")).write_text(json.dumps(entries, sort_keys=True, indent=0, ensure_ascii=False),
                                            encoding="utf-8")


def load_saved(folder):
    folder = pathlib.Path(folder)
    return {s: json.loads((folder / (s + ".json")).read_text(encoding="utf-8")) for s in SECTIONS}


def compare(old, new, rename=None, limit=40):
    """Entries that differ, as (section, key, old, new). rename maps an old
    key prefix to its new one (a table that moved)."""
    rename = rename or {}
    diffs = []
    for s in SECTIONS:
        a, b = old.get(s, {}), new.get(s, {})
        moved = {}
        for k, v in a.items():
            for p, q in rename.items():
                if k == p or k.startswith(p + "."):
                    k = q + k[len(p):]
                    break
            moved[k] = v
        for k in sorted(set(moved) | set(b)):
            if moved.get(k) != b.get(k):
                diffs.append((s, k, moved.get(k), b.get(k)))
    return diffs


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--save", help="write the view to this folder")
    ap.add_argument("--compare", help="compare with the view saved in this folder")
    ap.add_argument("--show", type=int, default=40, help="differences to print")
    args = ap.parse_args()
    lua, errors = runtime()
    v = view(lua)
    for e in errors:
        print("  lua:", e)
    print("view: " + ", ".join("%s %d" % (s, len(v[s])) for s in SECTIONS))
    if args.save:
        save(v, args.save)
        print("saved to", args.save)
    if args.compare:
        diffs = compare(load_saved(args.compare), v)
        print("%d entries differ" % len(diffs))
        for s, k, a, b in diffs[:args.show]:
            print("  %s %s\n    was: %s\n    now: %s" % (s, k, (a or "-")[:300], (b or "-")[:300]))
        sys.exit(1 if diffs else 0)


if __name__ == "__main__":
    main()
