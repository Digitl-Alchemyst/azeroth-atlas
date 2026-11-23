"""Offline tests for Azeroth Atlas (2026-11-20).

    pip install lupa
    python Tools/tests/run.py

Loads the addon's real Lua files into Lua 5.1 (WoW's version, through
lupa) on stubbed game APIs (harness.lua), then runs:
  syntax          every .lua file outside Libs/ compiles under Lua 5.1
  quests.lua      quest data, pickup rules, map pins, overlay steps and
                  hover, routing (Quest/*)
  dungeon_maps    dungeon floors, level switching, the dungeon list
  dungeon_pins    boss rings, quest spots and rooms in dungeons
  collector.lua   quest data recorded while questing (QuestCollector.lua)
  debug.lua       quest debug mode: zones, chains, simulated quests (QuestDebug.lua)
Exit status 1 if anything fails. No game client needed - and none of this
replaces a look in game.
"""
import pathlib, re, sys
from lupa.lua51 import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parents[2]
HERE = pathlib.Path(__file__).resolve().parent

QUEST_FILES = [
    "Quest/Data/QuestDB1.lua", "Quest/Data/QuestDB2.lua", "Quest/Data/QuestDB3.lua",
    "Quest/Data/QuestDB4.lua", "Quest/Data/QuestDB5.lua", "Quest/Data/QuestDB6.lua",
    "Quest/Data/QuestDBExtras.lua", "Quest/Data/QuestDBImported.lua", "Quest/Data/QuestDBRules.lua",
    "Quest/Data/QuestDBRoutes.lua", "Quest/Data/QuestDBChains.lua", "Quest/Data/QuestDBDropRates.lua",
    "Quest/Data/QuestDBManual.lua", "Quest/Data/QuestDBCollected.lua",
    "Map/Data/DungeonRoomData.lua",
    "Quest/QuestCatalog.lua", "Quest/QuestRules.lua", "Quest/QuestCollector.lua", "Quest/QuestDebug.lua", "Quest/QuestExport.lua", "Quest/QuestPins.lua",
    "Quest/QuestOverlay.lua", "Quest/QuestRouting.lua",
]
QUEST_ROWS = QUEST_FILES[:6]   # QuestDB1-6: the rows themselves
MAP_FILES = [
    "Map/Data/NxMapData.lua", "Map/Data/DungeonRoomData.lua", "Map/MinimapEngine.lua", "Map/DungeonRooms.lua",
    "Map/Data/LeatrixDungeonPins.lua", "Map/Data/DungeonJournalData.lua", "Map/Data/BakedPortraits.lua",
    "Map/DungeonPins.lua",
    "Quest/Data/QuestDBExtras.lua", "Quest/Data/QuestDBImported.lua", "Quest/Data/QuestDBRules.lua",
    "Quest/Data/QuestDBManual.lua", "Quest/QuestCatalog.lua", "Quest/QuestRules.lua", "Quest/QuestPins.lua",
]
PERMISSIVE = """
STUB = setmetatable({}, { __call = function() return nil end, __index = function(t, k) return t end })
setmetatable(_G, { __index = function(_, k) return STUB end })
setmetatable(AzerothAtlas.Core, { __index = function() return STUB end })
setmetatable(AzerothAtlas.UI, { __index = function() return STUB end })
"""
ERRORLOG_SETUP = """
PREV_CALLS = {}
function geterrorhandler() return function(msg) PREV_CALLS[#PREV_CALLS + 1] = msg end end
function seterrorhandler(fn) CURRENT_HANDLER = fn end
function debugstack() return "" end
function date() return "2026-11-20 12:00:00" end
AzerothAtlas.VERSION_STRING = "test"
DEFAULT_CHAT_FRAME = { AddMessage = function() end }
AzerothAtlas.Core.SlashCommands = { Register = function(_, cmd, fn) if cmd == "errors" then SLASH_ERRORS = fn end end }
"""
BUILD_CATALOG = """
local C = AzerothAtlas.Modules.Quest.Catalog
for _, build in ipairs(AzerothAtlas.QuestData.Chunks) do
    for id, row in pairs(build()) do C.Quests[id] = row; C.Count = C.Count + 1 end
end
C:FinishLoad()
"""


def load(lua, path, name):
    src = path.read_text(encoding="utf-8").lstrip("\ufeff")
    lua.eval("function(s, n) local f, e = loadstring(s, n) if not f then error(e) end return f end")(src, "@" + name)()


def suite(test, files, permissive=False, build=False, setup=None):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lines = []
    lua.globals().print = lambda *a: lines.append("\t".join(str(x) for x in a))
    load(lua, HERE / "harness.lua", "harness.lua")
    if permissive:
        lua.execute(PERMISSIVE)
    if setup:
        lua.execute(setup)
    for f in files:
        load(lua, ROOT / f, f)
    if build:
        lua.execute(BUILD_CATALOG)
    load(lua, HERE / test, test)
    for l in lines:
        if l.startswith("FAIL") or l.startswith("  ") or re.match(r"\d+ passed", l):
            print("   ", l)
    m = re.search(r"(\d+) passed, (\d+) failed", "\n".join(lines))
    return (int(m.group(1)), int(m.group(2))) if m else (0, 1)


def syntax():
    lua = LuaRuntime()
    check = lua.eval("function(s, n) local f, e = loadstring(s, n) return e end")
    n = bad = 0
    for p in sorted(ROOT.rglob("*.lua")):
        if {".git", "Libs", "tests"} & set(p.relative_to(ROOT).parts):
            continue
        n += 1
        e = check(p.read_text(encoding="utf-8", errors="replace").lstrip("\ufeff"), "@" + str(p.relative_to(ROOT)))
        if e:
            bad += 1
            print("    ERR", e)
    print("    %d files, %d syntax errors" % (n, bad))
    return n - bad, bad


if __name__ == "__main__":
    total_pass = total_fail = 0
    for name, run in [
        ("syntax", syntax),
        ("quests.lua", lambda: suite("quests.lua", QUEST_FILES, build=True)),
        ("collector.lua", lambda: suite("collector.lua", QUEST_FILES, build=True)),
        ("debug.lua", lambda: suite("debug.lua", QUEST_FILES, build=True)),
        ("dungeon_maps.lua", lambda: suite("dungeon_maps.lua", MAP_FILES, permissive=True)),
        ("dungeon_pins.lua", lambda: suite("dungeon_pins.lua", QUEST_ROWS + MAP_FILES, permissive=True, build=True)),
        ("errorlog.lua", lambda: suite("errorlog.lua", ["Core/Logger.lua", "Core/ErrorLog.lua"],
                                       permissive=True, setup=ERRORLOG_SETUP)),
    ]:
        print(name)
        p, f = run()
        total_pass += p
        total_fail += f
    print("TOTAL: %d passed, %d failed" % (total_pass, total_fail))
    sys.exit(1 if total_fail else 0)
