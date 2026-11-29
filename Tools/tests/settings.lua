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

print(("%d passed, %d failed"):format(pass, fail))
