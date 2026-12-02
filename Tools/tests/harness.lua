-- Test harness: the addon's quest modules on stubbed WoW APIs (Lua 5.1).
floor, ceil, max, min, abs, format, strlower, strfind = math.floor, math.ceil, math.max, math.min, math.abs, string.format, string.lower, string.find
-- Loaded by harness.py, which runs the addon files after this one.

PLAYER = { level = 44, faction = "Horde", class = "WARRIOR", race = 2, map = 1443 }
DONE = {}           -- [questID] = true: turned in
REP = {}            -- [factionID] = standing value
LOG = {}            -- quests in the log: { questID=, title=, objectives={ {text=, finished=} }, ready= }
MARKERS = {}        -- [mapId] = { {questID=, x=, y=} } (0-1)
WAYPOINT = {}       -- [questID] = { mapId, x, y }

function strsplit(sep, s, limit)
    local out, start = {}, 1
    while true do
        local i = s:find(sep, start, true)
        if not i then out[#out + 1] = s:sub(start) break end
        out[#out + 1] = s:sub(start, i - 1)
        start = i + 1
    end
    return unpack(out)
end
function UnitLevel() return PLAYER.level end
function UnitFactionGroup() return PLAYER.faction end
function UnitClass() return "Warrior", PLAYER.class end
function UnitRace() return "Orc", "Orc", PLAYER.race end
function UnitGUID() return nil end
function UnitName() return nil end
NOW = 1000
function GetTime() return NOW end
function IsInInstance() return false end
function GetInstanceInfo() return "", "none", 0, "", 0, 0, false, 0 end
function CreateFrame()
    local f = {}
    function f:SetScript() end
    function f:RegisterEvent() end
    return f
end
C_Reputation = { GetFactionDataByID = function(id) return REP[id] and { currentStanding = REP[id] } or nil end }
C_Map = { GetMapInfo = function() return nil end }

-- Map: each zone a 500 x 500 world block, laid out by continent.
local CONT = { [1443] = 1, [1441] = 1, [1446] = 1, [1445] = 1, [1454] = 1, [1413] = 1,
    [1418] = 2, [1434] = 2, [1425] = 2, [1424] = 2, [1411] = 1, [2548] = 2, [1428] = 2, [1416] = 2, [1455] = 2, [1417] = 2, [2652] = 1,
    [1448] = 1, [1449] = 1, [1458] = 2, [1444] = 1, [1450] = 1, [2482] = 1 }
local ORDER = {}
for id in pairs(CONT) do ORDER[#ORDER + 1] = id end
table.sort(ORDER)
local OFF = {}
for i, id in ipairs(ORDER) do OFF[id] = i * 600 end
AzerothAtlas = { Core = {}, Modules = { Quest = {}, Map = {} }, QuestData = {}, UI = {} }
_G.AzerothAtlas = AzerothAtlas
local Map = {}
AzerothAtlas.Map = Map
function Map:FindContinent(zone) return CONT[zone] end
function Map:GetWorldPos(zone, x, y)
    if not CONT[zone] or not x then return nil end
    return OFF[zone] + x * 5, y * 5
end
function Map:GetDisplayableMapForPlayer() return PLAYER.map end
function Map:CanonicalizeMapID(id) return id end

local subs = {}
AzerothAtlas.Core.EventBus = {
    Subscribe = function(_, ev, fn) subs[ev] = subs[ev] or {}; table.insert(subs[ev], fn) end,
    Fire = function(_, ev, ...) for _, fn in ipairs(subs[ev] or {}) do fn(ev, ...) end end,   -- as CallbackHandler: the event first
}

local Q = AzerothAtlas.Modules.Quest
local OPTS = { ShowLowLevel = false, ShowEventQuests = false, ShowQuestAreas = true, ShowPatrolPaths = true }
local LOGS = {}
Q.Core = {
    Opt = function(_, k) return OPTS[k] end,
    ProfileTable = function(_, k) LOGS[k] = LOGS[k] or {}; return LOGS[k] end,
    Char = function(_, k) LOGS[k] = LOGS[k] or {}; return LOGS[k] end,
    -- as Quest/Quest.lua's
    NoteOpen = function(self, key)
        local v = self:Char("TrackerNotesOpen")[key]
        if v == nil then return self:Opt("TrackerNotesDefault") == true end
        return v and true or false
    end,
    ToggleNote = function(self, key) self:Char("TrackerNotesOpen")[key] = not self:NoteOpen(key) end,
    After = function(_, d, fn) end,
    SafeRegisterEvent = function() end,
    HiddenSerial = 0,
    log = { error = function(_, ...) print("LOG ERROR", string.format(...)) end,
            info = function() end },
    Difficulty = function(_, level, questID)
        local p = PLAYER.level
        local diff = (level or p) - p
        local green = (p <= 39) and (math.floor(p / 10) + 5) or (math.floor(p / 5) + 1)
        return 1, 1, 1, (diff < -2 and -diff > green)
    end,
}
HOPTS = OPTS

Q.Api = {
    IsFlaggedCompleted = function(_, id) return DONE[id] == true end,
    GetQuestsOnMap = function(_, mapId) return MARKERS[mapId] end,
    GetNextWaypoint = function(_, id) local w = WAYPOINT[id]; if w then return w[1], w[2], w[3] end end,
}
Q.State = {
    Scanned = true, Serial = 0, Quests = LOG,
    GetQuest = function(_, id) for _, q in ipairs(LOG) do if q.questID == id then return q end end end,
    IsInLog = function(self, id) return self:GetQuest(id) ~= nil end,
    IsWatched = function() return true end,
    GetWatchedQuests = function() local t = {}; for _, q in ipairs(LOG) do t[#t + 1] = q end; return t end,
}
AzerothAtlas.UI.StyleOptions = { GetOption = function(_, k) return { tex = k } end }
