-- The settings window (2026-11-29, user: "make it bigger and redesign it
-- to be more intuitive", every Dungeon Journal setting in it): every page
-- builds, the sidebar opens them, the last one is remembered, and the
-- Dungeons pages' switches reach their options. Layout needs the game.
local pass, fail = 0, 0
local function check(name, cond, detail)
    if cond then pass = pass + 1 else fail = fail + 1; print("FAIL " .. name .. (detail ~= nil and ("  [" .. tostring(detail) .. "]") or "")) end
end

-- Frames with a name answer GetName (the checkbox templates' "...Text").
local realCreate = CreateFrame
function CreateFrame(kind, name, ...)
    local f = realCreate(kind, name, ...)
    if type(name) == "string" then rawset(f, "GetName", function() return name end) end
    return f
end

local SW = AzerothAtlas.Modules.Settings.SettingsWindow
check("loads", SW ~= nil)

-- every page's builder, on its own
local ids = {}
for _, g in ipairs(SW.GROUPS) do
    for _, p in ipairs(g.pages) do
        ids[#ids + 1] = p.id
        local ok, y = pcall(p.build, NEW_FRAME(), NEW_FRAME())
        check("page builds: " .. p.id, ok and type(y) == "number" and y < 0, ok and tostring(y) or y)
    end
end
check("five groups, seventeen pages", #SW.GROUPS == 5 and #ids == 17, #ids)
local want = { dungeons = true, dungeonmode = true, runwindow = true, lootrares = true, dungeonmaps = true }
local got = 0
for _, g in ipairs(SW.GROUPS) do
    if g.label == "Dungeons" then for _, p in ipairs(g.pages) do if want[p.id] then got = got + 1 end end end
end
check("the Dungeons group has its five pages", got == 5, got)

-- the window: opens on the remembered page, switches, remembers
AzerothAtlas.db.profile.SettingsPage = "runwindow"
local ok, err = pcall(SW.Open, SW)
check("opens", ok, err)
check("on the page it was left on", SW.Page == "runwindow", SW.Page)
SW:ShowPage("lootrares")
check("sidebar: switches page", SW.Page == "lootrares")
check("sidebar: remembered", AzerothAtlas.db.profile.SettingsPage == "lootrares")
SW:ShowPage("map")
SW:ShowPage("nonsense")
check("an unknown page: General", SW.Page == "general")
for _, id in ipairs(ids) do
    local okP, e = pcall(SW.ShowPage, SW, id)
    check("shows: " .. id, okP and SW.Page == id, e)
end
ok, err = pcall(SW.Open, SW, "dungeonmaps")
check("Open(page) jumps there", ok and SW.Page == "dungeonmaps", err)
ok, err = pcall(SW.Refresh, SW)
check("refresh", ok, err)

-- every new option has a default
for _, k in ipairs({ "DJCardsFolded", "DJFindGroupButton", "DJLFGForeverButton", "TrackerNotesDefault",
    "TrackerWantedLoot", "RunWinStats", "RunWinRares", "RunWinWanted", "RunWinPortraitScale", "DungeonQuestMarks" }) do
    check("default: " .. k, QUEST_DEFAULTS[k] ~= nil)
end

-- Gathering (2026-12-02): three groups, each a switch and three sliders.
local E = AzerothAtlas.Modules.Map.MinimapEngine
local MCM = AzerothAtlas.Modules.Map.MapContextMenu
local FM = AzerothAtlas.Modules.Map.FilterMenu
check("three gathering groups", #E.GATHER_GROUPS == 3, #E.GATHER_GROUPS)
local filterKeys = {}
for _, f in ipairs(FM.FILTERS) do filterKeys[f.key] = true end
for _, g in ipairs(E.GATHER_GROUPS) do
    check("group " .. g.key .. ": its switch is a Filter row", filterKeys[g.filter])
    local fields = {}
    for _, def in ipairs(MCM.SLIDERS) do
        if def.gather == g.key then fields[def.field] = true end
    end
    check("group " .. g.key .. ": its three sliders set its fields",
        fields[g.opacity] and fields[g.scale] and fields[g.backdrop], g.key)
    check("group " .. g.key .. ": on unless switched off", FM.IsFilterOn(g.filter))
end
local function sliderDef(key)
    for _, def in ipairs(MCM.SLIDERS) do if def.key == key then return def end end
end
AzerothAtlas.db.profile.GatherIconScale = 1.6
check("treasure size starts at the old shared size", MCM.SliderValue(sliderDef("TreasureIconScale")) == 1.6)
AzerothAtlas.db.profile.GatherIconScale = 2
check("... and is its own afterwards", MCM.SliderValue(sliderDef("TreasureIconScale")) == 1.6)
check("other's backdrop: default when nothing to start from", MCM.SliderValue(sliderDef("OtherGatherBackdropOpacity")) == 0.7)
local ok2, y2
for _, g in ipairs(SW.GROUPS) do
    for _, p in ipairs(g.pages) do
        if p.id == "gathering" then ok2, y2 = pcall(p.build, NEW_FRAME(), NEW_FRAME()) end
    end
end
-- 3 groups x (gap 8, header 26, note 18, switch 26, 3 sliders x 46) = 648
-- (the recorder's part isn't loaded here).
check("gathering page builds its groups", ok2 and y2 <= -648, ok2 and y2 or y2)

print(("%d passed, %d failed"):format(pass, fail))
