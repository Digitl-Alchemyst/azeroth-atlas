"""Offline tests for Azeroth Atlas (2026-11-20).

    pip install lupa
    python Tools/tests/run.py

Loads the addon's real Lua files into Lua 5.1 (WoW's version, through
lupa) on stubbed game APIs (harness.lua), then runs:
  syntax          every .lua file outside Libs/ compiles under Lua 5.1
  quests.lua      quest data, pickup rules, map pins, overlay steps and
                  hover, routing (Quest/*)
  dungeon_maps    dungeon floors, level switching, the dungeon list
  battlegrounds   battleground maps on the instance canvas
  dungeon_pins    boss rings, quest spots and rooms in dungeons
  collector.lua   quest data the Collector records, on the map (QuestCollector.lua)
  debug.lua       quest debug mode: zones, chains, simulated quests (QuestDebug.lua)
  dungeon_journal the Dungeon Journal: dungeons, quest plan, Dungeon mode, run recorder
  settings.lua    the settings window: every page builds, the sidebar
  standalone.lua  the Collector addon on its own (Companion/AzerothAtlas_Collector)
  globals         (static_checks.py) no stray global writes, no unknown
                  lower-case global reads (missing `local` or a typo), no
                  local used above its declaration
  lookups         (static_checks.py) every Modules.Quest/Map/Settings name
                  one part looks up is registered by some file
  quest link      (static_checks.py) the map takes quest parts only through
                  Map/QuestLink.lua, and both sides keep to what it declares
  quest_db        (quest_db.py) the quest database build: fixes, recordings,
                  the Dungeon Journal's lists, --why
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
    "Quest/Data/QuestDBExtras.lua", "Quest/Data/QuestDBRules.lua", "Quest/Data/QuestDBRoutes.lua",
    "Quest/Data/QuestDBChains.lua", "Quest/Data/QuestDBDropRates.lua", "Quest/Data/QuestDBSteps.lua",
    "Quest/Data/QuestDBDungeons.lua",
    "Map/Data/DungeonRoomData.lua",
    "Quest/QuestCatalog.lua", "Quest/QuestRules.lua", "Quest/QuestCollector.lua", "Quest/QuestDebug.lua", "Quest/QuestExport.lua", "Quest/QuestPins.lua",
    "Quest/QuestOverlay.lua", "Quest/QuestRouting.lua", "Quest/QuestItems.lua",
]
DUNGEON_FILES = ["Util/Group.lua"] + QUEST_FILES + [
    "Map/Data/DungeonJournalData.lua", "Quest/Data/DungeonList.lua", "Quest/Data/DungeonLootData.lua", "Quest/Data/RaidData.lua", "Quest/Data/DungeonMobData.lua", "Map/Data/RareSpawns.lua",
    "Quest/DungeonIndex.lua", "Quest/DungeonPlan.lua", "Quest/DungeonFocus.lua", "Quest/DungeonRun.lua", "Quest/DungeonPodium.lua", "Quest/DungeonWishlist.lua", "Quest/DungeonRares.lua", "Quest/DungeonRoute.lua",
]
QUEST_ROWS = QUEST_FILES[:6]   # QuestDB1-6: the rows themselves
MAP_FILES = [
    "Util/Group.lua", "Map/QuestLink.lua", "Map/Data/NxMapData.lua", "Map/Data/DungeonRoomData.lua", "Map/ScrollScale.lua", "Map/MinimapEngine.lua", "Map/DungeonRooms.lua",
    "Map/Data/LeatrixDungeonPins.lua", "Map/Data/CaveMaps.lua", "Map/Data/CaveMapsBuilt.lua", "Map/Data/CaveExits.lua", "Map/Data/CaveDoors.lua", "Map/Data/DungeonJournalData.lua", "Map/Data/BakedPortraits.lua",
    "Map/Data/DungeonExtraPins.lua",
    "Map/DungeonPins.lua",
    "Quest/Data/QuestDBExtras.lua", "Quest/Data/QuestDBRules.lua", "Quest/Data/QuestDBSteps.lua",
    "Quest/Data/QuestDBDungeons.lua", "Quest/QuestCatalog.lua", "Quest/QuestRules.lua", "Quest/QuestPins.lua",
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
# Quest/QuestParty.lua in a party of two: Tri (party1) and us. Timers run
# at once; sent messages land in SENT; the event handler in ON_EVENT.
PARTY_SETUP = """
SENT = {}
C_ChatInfo = { SendAddonMessage = function(prefix, msg, channel) SENT[#SENT + 1] = { msg = msg, channel = channel } end,
    RegisterAddonMessagePrefix = function() end }
C_Timer = { After = function(_, fn) fn() end }
function IsInGroup() return true end
function IsInRaid() return false end
function UnitExists(u) return u == "party1" end
function UnitIsUnit() return false end
function UnitName(u) if u == "party1" then return "Tri" end if u == "player" then return "Me" end end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
function CreateFrame()
    local f = {}
    function f:SetScript(_, fn) ON_EVENT = fn end
    function f:RegisterEvent() end
    return f
end
"""
# Quest/QuestieComms.lua: one party member, "Varok Saurfang" (UnitName
# gives first and last name apart, as on Forever), and options to flip.
QUESTIE_SETUP = PARTY_SETUP.replace(
    'if u == "party1" then return "Tri" end', 'if u == "party1" then return "Varok", "Saurfang" end') + """
QOPTS = {}
AzerothAtlas.Modules.Quest.Core.Opt = function(_, k) return QOPTS[k] end
"""
WAYPOINT_SETUP = """
AzerothAtlas.db = { profile = {} }
SlashCmdList = {}
"""
# 2026-11-29: the settings window - the pieces it reaches for, stood in.
SETTINGS_SETUP = """
AzerothAtlas.Modules.Settings = {}
AzerothAtlas.db = { profile = {}, global = {} }
function AzerothAtlas:GetModule() return nil end
AzerothAtlas.Core.SlashCommands = { Register = function() end }
AzerothAtlas.Core.Logger = { LEVEL = { DEBUG = 1, INFO = 2 }, minLevel = 2, SetLevel = function() end }
AzerothAtlas.UI.Window = { Create = function(_, spec)
    local f = CreateFrame("Frame", spec.name); f.content = CreateFrame("Frame"); return f end }
AzerothAtlas.UI.Mixins = { Draggable = { RestoreAnchor = function() end } }
AzerothAtlas.UI.StyleOptions = { Categories = {}, GetChoice = function() end, SetChoice = function() end }
AzerothAtlas.Skin = { Names = {}, Skins = {}, Set = function() end }
AzerothAtlas.Modules.Map.MinimapEngine = { IsLayerShown = function() return true end, SetLayerShown = function() end,
    DUNGEON_OPEN_CLICKS = 3 }
local Q = AzerothAtlas.Modules.Quest
Q.Core.SetOpt = function(_, k, v) HOPTS[k] = v end
"""
def _quest_defaults():
    src = (ROOT / "Quest/Quest.lua").read_text(encoding="utf-8")
    i = src.index("local DEFAULTS = {")
    j = src.index("\n}\n", i)
    return "QUEST_DEFAULTS = " + src[i + len("local DEFAULTS = "):j + 2] + "\n"
def _gather_groups():
    """The engine's gathering groups, onto the settings test's stand-in engine."""
    src = (ROOT / "Map/MinimapEngine.lua").read_text(encoding="utf-8")
    i = src.index("MinimapEngine.GATHER_GROUPS = {")
    j = src.index("\n}\n", i)
    return "AzerothAtlas.Modules.Map.MinimapEngine." + src[len("MinimapEngine.") + i:j + 2] + "\n"
SETTINGS_SETUP += _quest_defaults()
SETTINGS_SETUP += _gather_groups()
STANDALONE_SETUP = """
AzerothAtlas = nil
LOADED, UNITS, LOOT, QLOG, SAID, TIMERS = {}, {}, {}, {}, {}, {}
MAPTYPE, PARENT = { [1443] = 3 }, {}
POS = { x = 0.40, y = 0.50 }
INSTANCE, SUBZONE = nil, ""
C_AddOns = { IsAddOnLoaded = function(n) return LOADED[n] or false end }
C_Timer = { After = function(_, fn) TIMERS[#TIMERS + 1] = fn end }
function RUN_TIMERS() local t = TIMERS; TIMERS = {}; for _, fn in ipairs(t) do fn() end end
function CreateFrame()
    local f = {}
    FRAME = f
    function f:SetScript(_, fn) FRAME_SCRIPT = fn end
    function f:RegisterEvent() end
    return f
end
SlashCmdList = {}
DEFAULT_CHAT_FRAME = { AddMessage = function(_, m) SAID[#SAID + 1] = m end }
function time() return 1700000000 end
function UnitGUID(u) return UNITS[u] and UNITS[u].guid end
function UnitName(u) return UNITS[u] and UNITS[u].name end
function UnitIsDead(u) return UNITS[u] and UNITS[u].dead or false end
function GetQuestID() return QUEST_ID end
function GetTitleText() return nil end
function IsInInstance() return INSTANCE ~= nil end
function GetInstanceInfo() return "x", "party", 1, "", 5, 0, false, INSTANCE end
function GetSubZoneText() return SUBZONE end
C_Map = {
    GetBestMapForUnit = function() return PLAYER.map end,
    GetMapInfo = function(m) return { mapType = MAPTYPE[m] or 3, parentMapID = PARENT[m] or 0 } end,
    GetPlayerMapPosition = function() return { GetXY = function() return POS.x, POS.y end } end,
}
C_QuestLog = {
    GetNumQuestLogEntries = function() return #QLOG end,
    GetInfo = function(i) local q = QLOG[i]; return q and { title = q.title, level = q.level, questID = q.questID } end,
    GetQuestObjectives = function(id) for _, q in ipairs(QLOG) do if q.questID == id then return q.objectives end end end,
}
function GetNumLootItems() return #LOOT end
function GetLootSlotInfo(i) return "tex", LOOT[i].name, 1 end
function GetLootSlotLink(i) return LOOT[i].id and ("|Hitem:" .. LOOT[i].id .. ":::|h[x]|h") or nil end
function GetLootSourceInfo(i)
    local out = {}
    for _, g in ipairs(LOOT[i].guids) do out[#out + 1] = g; out[#out + 1] = 1 end
    return unpack(out)
end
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


def static_suite(check):
    p, f, lines = check()
    for l in lines:
        print("   ", l)
    print("    %d passed, %d failed" % (p, f))
    return p, f


if __name__ == "__main__":
    import static_checks
    import quest_db
    total_pass = total_fail = 0
    for name, run in [
        ("syntax", syntax),
        ("quests.lua", lambda: suite("quests.lua", QUEST_FILES, build=True)),
        ("collector.lua", lambda: suite("collector.lua", ["Companion/AzerothAtlas_Collector/Collector.lua"] + QUEST_FILES,
                                        build=True, setup="SlashCmdList = {}; C_Timer = { After = function() end }")),
        ("debug.lua", lambda: suite("debug.lua", QUEST_FILES, build=True)),
        ("dungeon_journal.lua", lambda: suite("dungeon_journal.lua", ["Tools/tests/ui_mock.lua"] + DUNGEON_FILES
                                              + ["Quest/QuestMenu.lua", "Quest/DungeonJournal.lua", "Quest/DungeonPanel.lua", "Quest/QuestTracker.lua", "Quest/DungeonRunWindow.lua"], build=True)),
        ("dungeon_maps.lua", lambda: suite("dungeon_maps.lua", MAP_FILES, permissive=True)),
        ("battlegrounds.lua", lambda: suite("battlegrounds.lua", MAP_FILES, permissive=True)),
        ("caves.lua", lambda: suite("caves.lua", MAP_FILES + ["Quest/QuestOverlay.lua"], permissive=True)),
        ("rare_pins.lua", lambda: suite("rare_pins.lua", MAP_FILES + ["Map/FilterMenu.lua", "Map/Data/RareSpawns.lua",
                                                                      "Map/RarePins.lua", "Map/AddonPins.lua"], permissive=True)),
        ("dungeon_pins.lua", lambda: suite("dungeon_pins.lua", QUEST_ROWS + MAP_FILES + ["Map/Data/GuideDungeonEntrance.lua"],
                                           permissive=True, build=True)),
        ("standalone.lua", lambda: suite("standalone.lua", ["Companion/AzerothAtlas_Collector/Collector.lua"],
                                         setup=STANDALONE_SETUP)),
        ("gather.lua", lambda: suite("gather.lua", ["Map/Data/GatherNodeInfo.lua", "Map/Data/GatherTreasure.lua",
                                                    "Map/Data/GatherOther.lua", "Map/GatherRecorder.lua"],
                                     setup="ROOT_DIR = %r" % ROOT.as_posix())),
        ("settings.lua", lambda: suite("settings.lua", ["Tools/tests/ui_mock.lua", "Map/QuestLink.lua", "Map/FilterMenu.lua",
                                                        "Map/MapContextMenu.lua",
                                                        "Settings/SettingsWindow.lua"],
                                       permissive=True, setup=SETTINGS_SETUP)),
        ("errorlog.lua", lambda: suite("errorlog.lua", ["Core/Logger.lua", "Core/ErrorLog.lua"],
                                       permissive=True, setup=ERRORLOG_SETUP)),
        ("party.lua", lambda: suite("party.lua", ["Util/Group.lua", "Quest/QuestParty.lua"], setup=PARTY_SETUP)),
        ("questie.lua", lambda: suite("questie.lua", ["Util/Group.lua", "Quest/QuestParty.lua", "Quest/QuestieComms.lua"],
                                      setup=QUESTIE_SETUP)),
        ("waypoints.lua", lambda: suite("waypoints.lua", ["Map/QuestLink.lua", "Map/Waypoints.lua"],
                                        setup=QUESTIE_SETUP + WAYPOINT_SETUP)),
        ("quest_db (build)", lambda: static_suite(quest_db.check)),
        ("globals (static)", lambda: static_suite(static_checks.globals_check)),
        ("lookups (static)", lambda: static_suite(static_checks.lookups_check)),
        ("quest link (static)", lambda: static_suite(static_checks.quest_link_check)),
    ]:
        print(name)
        p, f = run()
        total_pass += p
        total_fail += f
    print("TOTAL: %d passed, %d failed" % (total_pass, total_fail))
    sys.exit(1 if total_fail else 0)
