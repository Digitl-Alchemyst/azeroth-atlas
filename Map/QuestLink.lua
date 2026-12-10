---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/QuestLink.lua
--
-- What the map takes from the quest module, declared in one place.
--
-- Map/ loads before Quest/, so map code can't hold a quest part when it
-- loads. It asks for one when it runs,
--
--     local Pins = AzerothAtlas.Modules.Map.QuestLink:Get("Pins")
--     if Pins then Pins:Collect(self, pts) end
--
-- and gets nil while that part isn't there (it failed to load, or a test
-- loads the map alone). QuestLink.PARTS below is the whole contract: every
-- quest part the map may ask for, and everything the map uses on it. Get
-- refuses a part that isn't listed. The tests (Tools/tests/static_checks.py,
-- quest_link_check) check that the map uses nothing it hasn't listed and
-- that the quest module still has everything listed, so a rename on either
-- side fails the tests instead of quietly blanking a map feature.
--
-- The other way round, quest code calls the map engine (AzerothAtlas.Map)
-- directly: Quest/ loads after it.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.Modules = AzerothAtlas.Modules or {}
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}

local QuestLink = {}
AzerothAtlas.Modules.Map.QuestLink = QuestLink

-- [part] = { what the map uses on it: methods, and fields it reads or sets }.
QuestLink.PARTS = {
    -- Quest pins on the zone map, minimap and dungeon maps, and their mouse
    -- handling (MinimapEngine, DungeonPins, DungeonRooms, BigMap).
    Pins = { "Collect", "ShowTooltip", "OnClick", "OnRightClick", "SetFocus", "FocusQuest", "FocusObjective",
             "QuestColor" },
    -- Objective areas drawn under the pins; Drawn = nil makes them redraw.
    Overlay = { "Draw", "Drawn" },
    -- The route trail's target ({ x, y, cont, inside }) and the player's
    -- world position (MinimapEngine, Travel, Waypoints).
    Routing = { "Target", "GetPlayerPos" },
    -- The quest log, for dungeon pins and rooms.
    State = { "Quests", "GetQuest", "IsInLog" },
    -- Quest data: names, who can take a quest, dungeon entrances, objectives
    -- that depend on the bags.
    Catalog = { "GetName", "IsEligible", "InstanceKey", "GetInstanceEntrance", "GetInstanceEntrances",
                "GetNearestInstanceEntrance", "ItemConditionMet" },
    Rules = { "Check" },
    Api = { "IsFlaggedCompleted" },
    -- The mobs an objective drops from, as recorded (dungeon boss pins).
    Collector = { "SourceNpcs" },
    -- Settings (Opt) and per-character saved data (Char).
    Core = { "Opt", "Char" },
    -- The Quest Journal window, opened and docked from the map.
    List = { "Toggle", "Dock", "IsDocked", "Win" },
    HUD = { "ApplyStyle" },
    Menu = { "MobMenu" },
    -- Dungeon Journal text for boss and rare tooltips and menus; a raid's
    -- page, opened from its entrance icon (MinimapEngine).
    DungeonJournal = { "AddBossTooltip", "MobInfoText", "Open" },
    DungeonIndex = { "PlaceName", "Raids" },
    -- Bosses already killed this run (ticked on the dungeon map).
    DungeonRun = { "BossDownByNames" },
    -- Rare spawns: records, learned spots, alive / dead (RarePins).
    DungeonRares = { "WorldRecord", "WorldTooltip", "LearnedSpots", "State" },
}

-- The quest part, or nil while it isn't there.
function QuestLink:Get(part)
    if not self.PARTS[part] then
        error("QuestLink: the map takes no quest part named " .. tostring(part)
            .. " (declare it in Map/QuestLink.lua)", 2)
    end
    local Q = AzerothAtlas.Modules.Quest
    return Q and Q[part]
end
