-- Azeroth Atlas | Settings / SettingsWindow
-- The settings window: /aatlas settings. Built on UI/SmallWindow.lua's
-- chrome (AzerothAtlas.UI.Window). 820x620, a sidebar of short pages in
-- five groups:
--
--   GENERAL    General, Style
--   MAP        Layers & icons, Map controls, Navigation, Gathering
--   QUESTS     Quest Tracker, Arrow, Quest Journal, Quest text, Progress & group
--   DUNGEONS   Dungeon Journal, Dungeon mode, Dungeon Run window,
--              Loot & rares, Dungeon maps
--   ADVANCED   Debug
--
-- Each page has a title and a line saying what's on it; a page is built
-- the first time it's opened. The last page opened is remembered
-- (profile.SettingsPage). Every switch saves the moment it's clicked;
-- there's no Apply. Map options live in the profile; quest and dungeon
-- ones go through Quest Core:Opt/SetOpt, which fires the event the feature
-- listens for.

local AzerothAtlas = _G.AzerothAtlas
local Nx = AzerothAtlas
AzerothAtlas.Modules.Settings = AzerothAtlas.Modules.Settings or {}

local Widget = AzerothAtlas.UI.Widget

local SettingsWindow = {}
AzerothAtlas.Modules.Settings.SettingsWindow = SettingsWindow

-- Layout.
local WIN_W, WIN_H = 820, 620
local NAV_W = 180               -- the sidebar
local SCROLLBAR = 24
local PAGE_W = WIN_W - 16 - NAV_W - 12 - SCROLLBAR   -- a page's scroll child
local PAGE_TOP = 50             -- the page's title and its line above the scroll
local GOLD = { 1, 0.82, 0 }

local function minimapDB()
    local MinimapWindow = AzerothAtlas:GetModule("MinimapWindow", true)
    return MinimapWindow and MinimapWindow:DB().profile or {}
end

local function questCore()
    return AzerothAtlas.Modules.Quest and AzerothAtlas.Modules.Quest.Core
end

local win
local nextCBID = 0
-- Tracked so Refresh() can re-sync checked-state against the DB -
-- options also change from outside this window (/aatlas, the tracker's
-- own buttons), and a checkbox only reads get() once, at creation.
local checkboxes = {}

-- A checkbox; `tip`, if given, shows on hover. Takes 26 pixels.
local function addCheckbox(parent, y, label, get, set, tip)
    nextCBID = nextCBID + 1
    local cb = CreateFrame("CheckButton", "AzerothAtlasSettingsCB" .. nextCBID, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", 4, y)
    cb:SetSize(24, 24)

    local text = _G[cb:GetName() .. "Text"]
    if text then
        text:SetText(label)
        if text.SetWidth then text:SetWidth(PAGE_W - 40) end
        if text.SetJustifyH then text:SetJustifyH("LEFT") end
    end

    cb:SetChecked(get() and true or false)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
    end)
    if tip then
        cb:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(label, 1, 1, 1, 1, true)
            GameTooltip:AddLine(tip, GOLD[1], GOLD[2], GOLD[3], true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end

    tinsert(checkboxes, { cb = cb, get = get })
    return cb
end

-- A quest-module option's checkbox (Core:Opt / SetOpt).
local function optBox(parent, y, key, label, tip)
    local Core = questCore()
    return addCheckbox(parent, y, label,
        function() return Core:Opt(key) and true or false end,
        function(value) Core:SetOpt(key, value) end, tip)
end

-- A labelled slider ("Arrow size: 1.2"), refreshed with the checkboxes.
-- Takes 46 pixels of height; fmt formats the value.
local sliders = {}
local nextSliderID = 0

local function addSlider(parent, y, label, minV, maxV, step, get, set, fmt)
    nextSliderID = nextSliderID + 1
    local name = "AzerothAtlasSettingsSlider" .. nextSliderID
    local s = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    s:SetPoint("TOPLEFT", 14, y - 16)
    s:SetWidth(360)
    s:SetMinMaxValues(minV, maxV)
    s:SetValueStep(step)
    if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
    fmt = fmt or "%g"
    -- fmt: a format string, or a function (value -> text).
    local function fmtv(v)
        if type(fmt) == "function" then return fmt(v) end
        return fmt:format(v)
    end
    local text, low, high = _G[name .. "Text"], _G[name .. "Low"], _G[name .. "High"]
    if low then low:SetText(fmtv(minV)) end
    if high then high:SetText(fmtv(maxV)) end
    local function show(v)
        if text then text:SetText(label .. ": " .. fmtv(v)) end
    end
    s:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + .5) * step
        show(v)
        if not self.refreshing then set(v) end
    end)
    local entry = { get = get }
    function entry.refresh()
        local v = get() or minV
        s.refreshing = true
        s:SetValue(v)
        s.refreshing = false
        show(v)
    end
    entry.refresh()
    tinsert(sliders, entry)
    return s
end

-- A section heading: gold, with a faint rule under it. Takes 26 pixels.
local function addHeader(parent, y, text)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOPLEFT", 6, y - 2)
    fs:SetText(text)
    local rule = parent:CreateTexture(nil, "ARTWORK")
    rule:SetHeight(1)
    rule:SetPoint("TOPLEFT", 6, y - 18)
    rule:SetPoint("TOPRIGHT", parent, "TOPLEFT", PAGE_W - 6, y - 18)
    rule:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.25)
    return y - 26
end

-- A grey hint line (wraps); returns the y under it.
local function addNote(parent, y, text, lines)
    local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    fs:SetPoint("TOPLEFT", 8, y)
    fs:SetWidth(PAGE_W - 16)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    return y - 14 * (lines or 1) - 4
end

-- A button; returns it.
local function addButton(parent, x, y, w, label, onClick, tip)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetPoint("TOPLEFT", x, y)
    b:SetText(label)
    b:SetScript("OnClick", onClick)
    if tip then
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(self:GetText() or label)
            GameTooltip:AddLine(tip, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    return b
end

-- A button that asks for a second click before it acts.
local function addDangerButton(parent, x, y, w, label, act, tip)
    local b
    local armed = false
    b = addButton(parent, x, y, w, label, function()
        if not armed then
            armed = true
            b:SetText("Click again to confirm")
            return
        end
        armed = false
        act()
        b:SetText(type(label) == "function" and label() or label)
    end, tip)
    b:SetScript("OnHide", function()
        armed = false
        b:SetText(label)
    end)
    return b
end

-- The quest module didn't load: a page says so.
local function noQuestModule(content)
    local msg = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    msg:SetPoint("TOPLEFT", 8, -10)
    msg:SetText("The quest module failed to load.")
    return -40
end

---------------------------------------------------------------------------------------
-- GENERAL
---------------------------------------------------------------------------------------

local function buildGeneral(content)
    local y = -6
    y = addHeader(content, y, "Minimap and icon bar")

    addCheckbox(content, y, "Hide Blizzard minimap",
        function() return minimapDB().NativeMinimapHidden == true end,
        function(value)
            minimapDB().NativeMinimapHidden = value
            local NativeMinimapHide = AzerothAtlas.Modules.Map.NativeMinimapHide
            if NativeMinimapHide then NativeMinimapHide:SetNativeHidden(value) end
        end)
    y = y - 26

    local Logger = AzerothAtlas.Core.Logger
    addCheckbox(content, y, "Debug mode",
        function() return Logger.minLevel == Logger.LEVEL.DEBUG end,
        function(value) Logger:SetLevel(value and "DEBUG" or "INFO") end)
    y = y - 26

    -- Icon bar orientation: a single line of icons, a row or a column, never
    -- wrapping (Map/MinimapDock.lua's Layout/IsVertical).
    addCheckbox(content, y, "Icon bar: vertical column",
        function()
            local MinimapDock = AzerothAtlas.Modules.Map.MinimapDock
            return MinimapDock and MinimapDock:IsVertical() or false
        end,
        function(value)
            AzerothAtlas.db.profile.DockOrientation = value and "Column" or "Row"
            local MinimapDock = AzerothAtlas.Modules.Map.MinimapDock
            if MinimapDock and MinimapDock.Win then MinimapDock:Layout() end
        end)
    y = y - 34

    local showBut = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    showBut:SetSize(120, 22)
    showBut:SetPoint("TOPLEFT", 4, y)
    showBut:SetText("Show Minimap")
    showBut:SetScript("OnClick", function()
        local MinimapWindow = AzerothAtlas:GetModule("MinimapWindow", true)
        if MinimapWindow then MinimapWindow:Open() end
    end)
    return y - 34
end

---------------------------------------------------------------------------------------
-- MAP
---------------------------------------------------------------------------------------

local MAP_LAYERS = {
    { key = "Base",    label = "Base - continent backdrop when zoomed far out" },
    { key = "Art",     label = "Art Map - zones' revealed overlay art" },
    { key = "Terrain", label = "Terrain - close-zoom ground texture" },
    { key = "City",    label = "City maps - inside the main cities" },
    { key = "Dungeon", label = "Dungeon maps - inside dungeons and raids" },
}

local PLAYER_FILTERS = {
    { key = "Party", label = "Party members (blue)" },
    { key = "Raid",  label = "Raid members (orange)" },
    { key = "Guild", label = "Guildmates (green) - those running Azeroth Atlas" },
    { key = "Friend", label = "Friends (yellow) - those running Azeroth Atlas" },
    { key = "Enemy", label = "Enemy players (red) - where you last saw them" },
}

local function mapFilterOn(key)
    local filters = AzerothAtlas.db.profile.MapFilters
    return not filters or filters[key] ~= false
end

local function setMapFilter(key, on)
    AzerothAtlas.db.profile.MapFilters = AzerothAtlas.db.profile.MapFilters or {}
    AzerothAtlas.db.profile.MapFilters[key] = on
end

local function mapLocals()
    return AzerothAtlas.Modules.Map.MinimapEngine, AzerothAtlas.Modules.Map.FilterMenu
end

local function buildMapLayers(content)
    local MinimapEngine, FilterMenu = mapLocals()
    local y = -6
    y = addHeader(content, y, "Map layers")
    for _, layer in ipairs(MAP_LAYERS) do
        local key = layer.key
        addCheckbox(content, y, layer.label,
            function() return MinimapEngine:IsLayerShown(key) end,
            function(value) MinimapEngine:SetLayerShown(key, value) end)
        y = y - 26
    end
    -- Subzone names (from Carbonite).
    addCheckbox(content, y, "Subzone names (Goldshire...) as you zoom in",
        function() return AzerothAtlas.db.profile.ShowAreaNames ~= false end,
        function(value)
            AzerothAtlas.db.profile.ShowAreaNames = value
            MinimapEngine.AreaLabelKey = nil
        end)
    y = y - 26

    y = y - 8
    y = addHeader(content, y, "Map icons")
    if FilterMenu and FilterMenu.FILTERS then
        for _, f in ipairs(FilterMenu.FILTERS) do
            local key = f.key
            addCheckbox(content, y, f.label,
                function() return FilterMenu.IsFilterOn(key) end,
                function(value) FilterMenu.SetFilterOn(key, value) end)
            y = y - 26
        end
    end

    y = y - 8
    y = addHeader(content, y, "Players")
    for _, f in ipairs(PLAYER_FILTERS) do
        local key = f.key
        addCheckbox(content, y, f.label,
            function() return mapFilterOn(key) end,
            function(value) setMapFilter(key, value) end)
        y = y - 26
    end
    addCheckbox(content, y, "Show enemies as their faction's emblem",
        function() return AzerothAtlas.db.profile.EnemyFactionIcons == true end,
        function(value) AzerothAtlas.db.profile.EnemyFactionIcons = value end)
    y = y - 26
    addCheckbox(content, y, "Share my position with my guild",
        function() return AzerothAtlas.db.profile.ShareGuildPosition ~= false end,
        function(value) AzerothAtlas.db.profile.ShareGuildPosition = value end)
    y = y - 26
    addCheckbox(content, y, "Share my position with online friends",
        function() return AzerothAtlas.db.profile.ShareFriendPosition ~= false end,
        function(value) AzerothAtlas.db.profile.ShareFriendPosition = value end)
    y = y - 26
    return y
end

local function buildMapControls(content)
    local y = -6
    -- Map/MouseActions.lua: a button per click; clicking it lists the jobs it
    -- can have.
    local MouseActions = AzerothAtlas.Modules.Map.MouseActions
    if MouseActions then
        y = y - 8
        y = addHeader(content, y, "Mouse clicks on the map")
        local note = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        note:SetPoint("TOPLEFT", 6, y)
        note:SetWidth(PAGE_W - 16)
        note:SetJustifyH("LEFT")
        note:SetText("Each of these does nothing until you give it a job. Plain left-drag "
            .. "still moves the map and plain right-click still opens its menu.")
        y = y - 30
        for _, slot in ipairs(MouseActions.SLOTS) do
            local key = slot.key
            local label = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            label:SetPoint("TOPLEFT", 8, y - 4)
            label:SetText(slot.label)
            local btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
            btn:SetSize(190, 20)
            btn:SetPoint("TOPLEFT", 140, y)
            local function refresh() btn:SetText(MouseActions:Label(MouseActions:Get(key))) end
            refresh()
            btn:SetScript("OnShow", refresh)
            btn:SetScript("OnClick", function(self)
                local BigMap = AzerothAtlas.Modules.Map.BigMap
                if not (BigMap and BigMap.OpenMenu) then return end
                local items = {}
                local current = MouseActions:Get(key)
                for _, a in ipairs(MouseActions.ACTIONS) do
                    items[#items + 1] = { a.label, function()
                        MouseActions:Set(key, a.id)
                        refresh()
                    end, a.id == current }
                end
                BigMap.OpenMenu(self, items)
            end)
            y = y - 24
        end
    end

    -- Zoom in a little on entering a city, as dungeon maps do.
    y = y - 8
    y = addHeader(content, y, "Cities")
    addSlider(content, y, "Zoom in when you enter a city (clicks of +, 0 = off)", 0, 6, 1,
        function() return tonumber(AzerothAtlas.db.profile.CityMapZoom) or 2 end,
        function(v) AzerothAtlas.db.profile.CityMapZoom = v end, "%d")
    y = y - 50

    -- Transparency by layer: the same sliders as the map's right-click menu
    -- (one list, MapContextMenu.SLIDERS).
    local MapContextMenu = AzerothAtlas.Modules.Map.MapContextMenu
    if MapContextMenu and MapContextMenu.SLIDERS then
        y = y - 8
        y = addHeader(content, y, "Brightness and opacity")
        local tip = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        tip:SetPoint("TOPLEFT", 6, y + 2)
        tip:SetText("Also on the map's right-click menu.")
        y = y - 14
        for _, def in ipairs(MapContextMenu.SLIDERS) do
            -- Gathering's sliders are on the Gathering page, by group.
            if not def.gather then
                addSlider(content, y, def.label, def.min, def.max, def.step,
                    function() return MapContextMenu.SliderValue(def) end,
                    function(v) MapContextMenu.SetSliderValue(def, v) end,
                    MapContextMenu.Pct)
                y = y - 46
            end
        end
        y = addNote(content, y - 4, "Gathering icons have theirs on Map > Gathering, one set per group.")
    end

    -- Map/CombatState.lua.
    y = y - 8
    y = addHeader(content, y, "In combat")
    for _, o in ipairs({
        { key = "CombatShrinkMap",      label = "Big map drops to the small map when combat starts" },
        { key = "CombatCloseQuestList", label = "Quest Journal closes when combat starts" },
        { key = "CombatRestore",        label = "Put them back the way they were when combat ends" },
    }) do
        local key = o.key
        addCheckbox(content, y, o.label,
            function() return AzerothAtlas.db.profile[key] ~= false end,
            function(value) AzerothAtlas.db.profile[key] = value end)
        y = y - 26
    end

    -- The big map (M): Map/BigMap.lua.
    y = y - 8
    y = addHeader(content, y, "Big map (M)")
    addCheckbox(content, y, "Player and cursor coordinates",
        function() return minimapDB().BigMapCoords ~= false end,
        function(value) minimapDB().BigMapCoords = value end)
    y = y - 26
    addCheckbox(content, y, "Zone name and level range under the cursor",
        function() return minimapDB().BigMapZoneLevels ~= false end,
        function(value) minimapDB().BigMapZoneLevels = value end)
    y = y - 26
    return y
end

local function buildNavigation(content)
    local y = -6
    y = y - 8
    y = addHeader(content, y, "Navigation")
    -- Map/Travel.lua.
    addCheckbox(content, y, "Travel routes: use flight paths, boats and portals",
        function() return AzerothAtlas.db.profile.TravelRoute ~= false end,
        function(value)
            AzerothAtlas.db.profile.TravelRoute = value
            local Travel = AzerothAtlas.Modules.Map.Travel
            if Travel then Travel.CacheKey = nil end
        end)
    y = y - 26
    addCheckbox(content, y, "Follow your flight: the arrow points where it lands",
        function() return AzerothAtlas.db.profile.TrackFlight ~= false end,
        function(value) AzerothAtlas.db.profile.TrackFlight = value end)
    y = y - 26
    -- Map/Waypoints.lua.
    addCheckbox(content, y, "Act as TomTom: /way, and waypoints from other addons (/reload)",
        function() return AzerothAtlas.db.profile.EmulateTomTom ~= false end,
        function(value) AzerothAtlas.db.profile.EmulateTomTom = value end)
    y = y - 26
    addCheckbox(content, y, "Take waypoints TomTom users send to the group or guild",
        function() return AzerothAtlas.db.profile.ReadTomTomWaypoints ~= false end,
        function(value) AzerothAtlas.db.profile.ReadTomTomWaypoints = value end,
        "Added to your waypoint list without changing where the arrow points. "
        .. "When the real TomTom is enabled, it takes them instead.")
    y = y - 26
    -- The real TomTom, when it's running (Map/AddonPins.lua; TomTom's own
    -- modules/poi.lua for its quest waypoint).
    y = y - 8
    y = addHeader(content, y, "TomTom")
    local T = _G.TomTom
    local realTomTom = type(T) == "table" and not T.AzerothAtlas
    local function poiSettings()
        return realTomTom and type(T.profile) == "table" and type(T.profile.poi) == "table" and T.profile.poi or nil
    end
    addCheckbox(content, y, "Show TomTom's waypoints on the big map",
        function() return AzerothAtlas.db.profile.TomTomPins ~= false end,
        function(value) AzerothAtlas.db.profile.TomTomPins = value end,
        "TomTom's own dots. Off hides them on our map only: TomTom's arrow and Blizzard's map keep them. "
        .. "Filters > Other addons' pins has to be on too.")
    y = y - 26
    addCheckbox(content, y, "... but not its automatic quest waypoint",
        function() return AzerothAtlas.db.profile.TomTomHideQuestPin ~= false end,
        function(value) AzerothAtlas.db.profile.TomTomHideQuestPin = value end,
        "TomTom keeps a waypoint on the quest the game follows (\"Turn in: ...\") and puts it back whenever "
        .. "you clear it. Our quest pins already mark that spot.")
    y = y - 26
    addCheckbox(content, y, "... and only those in the zone you're in",
        function() return AzerothAtlas.db.profile.TomTomPinsHereOnly == true end,
        function(value) AzerothAtlas.db.profile.TomTomPinsHereOnly = value end)
    y = y - 26
    local poi = addCheckbox(content, y, "TomTom: keep a waypoint on the quest you follow (TomTom's own setting)",
        function()
            local s = poiSettings()
            return s ~= nil and s.setClosest == true
        end,
        function(value)
            local s = poiSettings()
            if not s then return end
            s.setClosest = value
            -- TomTom turns its quest waypoint module on or off from the
            -- setting, and clears the waypoint when it goes off.
            if type(T.EnableDisablePOIIntegration) == "function" then pcall(T.EnableDisablePOIIntegration, T) end
        end,
        "TomTom's \"Enable automatic quest objective waypoints\" (TomTom > Quest Objectives). Off: TomTom stops "
        .. "putting a waypoint on the quest the game follows, and removes the one it has. Saved in TomTom's settings.")
    y = y - 26
    if not poiSettings() then
        poi:Disable()
        local label = _G[poi:GetName() .. "Text"]
        if label and label.SetTextColor then label:SetTextColor(0.5, 0.5, 0.5) end
        y = addNote(content, y, realTomTom and "This TomTom has no quest waypoint setting."
            or "TomTom isn't running: Azeroth Atlas answers /way and other addons' waypoints itself.")
    end
    addCheckbox(content, y, "Center: keep you in the middle of the map",
        function() return minimapDB().AutoFollow ~= false end,
        function(value)
            minimapDB().AutoFollow = value
            local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
            if MinimapWindow and MinimapWindow.CenterCB then MinimapWindow.CenterCB:SetChecked(value) end
        end)
    y = y - 26
    addCheckbox(content, y, "Follow: zoom to keep you and your destination in view",
        function() return minimapDB().AutoScale ~= false end,
        function(value)
            minimapDB().AutoScale = value
            local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
            if MinimapWindow and MinimapWindow.FollowCB then MinimapWindow.FollowCB:SetChecked(value) end
        end)
    y = y - 26
    addCheckbox(content, y, "M: map size, L: Quest Journal (Alt+M / Alt+L: Blizzard's)",
        function() return minimapDB().OverrideMLKeys ~= false end,
        function(value)
            minimapDB().OverrideMLKeys = value
            local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
            if MinimapWindow then MinimapWindow:ApplyKeys() end
        end)
    y = y - 26

    local hint = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 4, y - 6)
    hint:SetWidth(PAGE_W - 16)
    hint:SetJustifyH("LEFT")
    hint:SetText("Follow fits one destination at a time, in this order: "
        .. "your goto point, then your corpse, then the quest you're routed to. "
        .. "Center and Follow are also the two checkboxes on the map's header.\n\n"
        .. "With the M / L option on, Alt+M and Alt+L open the game's own world map and "
        .. "quest log. Unticking it gives plain M and L back to them.")

    -- MinimapEngine:UpdateTrail.
    y = y - 8
    y = addHeader(content, y, "Movement trail")
    addCheckbox(content, y, "Show a trail of dots where you've walked",
        function() return AzerothAtlas.db.profile.ShowTrail ~= false end,
        function(value) AzerothAtlas.db.profile.ShowTrail = value end)
    y = y - 26
    addSlider(content, y, "Yards between dots", 2, 50, 1,
        function() return AzerothAtlas.db.profile.TrailYards or 10 end,
        function(v) AzerothAtlas.db.profile.TrailYards = v end, "%d")
    y = y - 46
    addSlider(content, y, "Most dots", 10, 300, 10,
        function() return AzerothAtlas.db.profile.TrailCount or 100 end,
        function(v) AzerothAtlas.db.profile.TrailCount = v end, "%d")
    y = y - 46
    addSlider(content, y, "Seconds a dot lasts", 10, 600, 10,
        function() return AzerothAtlas.db.profile.TrailSeconds or 90 end,
        function(v) AzerothAtlas.db.profile.TrailSeconds = v end, "%d")
    y = y - 46
    return y
end

-- What each gathering group's section says under its heading.
local GATHER_GROUP_NOTES = {
    Professions = "Herbs show only if this character has Herbalism, ore only with Mining, "
        .. "fishing pools only with Fishing.",
    Treasure = "Chests, footlockers and giant clams.",
    Other = "Everything else you gather: Un'Goro Dirt Piles, Bloodpetal Sprouts, Blood of Heroes.",
}

local function buildGathering(content)
    local y = -6
    -- The three groups (MinimapEngine.GATHER_GROUPS): each its own switch
    -- (the Filter menu's row) and its own sliders (MapContextMenu.SLIDERS
    -- rows with `gather` set, also on the map's right-click menu).
    local E = AzerothAtlas.Modules.Map.MinimapEngine
    local FilterMenu = AzerothAtlas.Modules.Map.FilterMenu
    local MapContextMenu = AzerothAtlas.Modules.Map.MapContextMenu
    if E and E.GATHER_GROUPS and FilterMenu and MapContextMenu then
        for _, g in ipairs(E.GATHER_GROUPS) do
            y = y - 8
            y = addHeader(content, y, g.label)
            if GATHER_GROUP_NOTES[g.key] then
                y = addNote(content, y, GATHER_GROUP_NOTES[g.key])
            end
            local filter = g.filter
            addCheckbox(content, y, "Show on the map",
                function() return FilterMenu.IsFilterOn(filter) end,
                function(value) FilterMenu.SetFilterOn(filter, value) end)
            y = y - 26
            for _, def in ipairs(MapContextMenu.SLIDERS) do
                if def.gather == g.key then
                    addSlider(content, y, def.label, def.min, def.max, def.step,
                        function() return MapContextMenu.SliderValue(def) end,
                        function(v) MapContextMenu.SetSliderValue(def, v) end,
                        MapContextMenu.Pct)
                    y = y - 46
                end
            end
        end
    end

    -- Map/GatherRecorder.lua.
    local Recorder = AzerothAtlas.Modules.Map.GatherRecorder
    if Recorder then
        y = y - 8
        y = addHeader(content, y, "Gathered nodes")
        -- Node glow's settings (on, near-only, speed) are hidden while
        -- the feature is parked (MinimapEngine.lua, GATHER_GLOW_ENABLED).
        addCheckbox(content, y, "Record the herbs, ore, treasure and other nodes you gather",
            function() return AzerothAtlas.db.profile.RecordGathering ~= false end,
            function(value) AzerothAtlas.db.profile.RecordGathering = value end)
        y = y - 28
        local x = 4
        for _, kind in ipairs(Recorder.KINDS) do
            local btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
            btn:SetSize(108, 22)
            btn:SetPoint("TOPLEFT", x, y)
            local function label()
                local n = Recorder:Count(kind)
                btn:SetText(("Clear %s (%d)"):format(kind == "Mine" and "mining" or kind:lower(), n))
                btn:SetEnabled(n > 0)
            end
            btn:SetScript("OnShow", label)
            btn:SetScript("OnClick", function()
                Recorder:Clear(kind)
                label()
            end)
            btn:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText("Forget every " .. Recorder.KIND_LABEL[kind]:gsub("s$", "") .. " you recorded")
                GameTooltip:AddLine("Every character's - the map's own nodes stay.", 1, 1, 1, true)
                GameTooltip:Show()
            end)
            btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
            label()
            x = x + 112
        end
        y = y - 30

        -- One-off import.
        local imp = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        imp:SetSize(220, 22)
        imp:SetPoint("TOPLEFT", 4, y)
        -- GatherMate2_Data's nodes plus GatherMate2's own (GatherRecorder:Import).
        imp:SetText("Import from GatherMate2")
        local rem = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        rem:SetSize(120, 22)
        rem:SetPoint("LEFT", imp, "RIGHT", 4, 0)
        rem:SetText("Remove import")
        local status = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        status:SetPoint("TOPLEFT", 8, y - 26)
        status:SetWidth(PAGE_W - 16)
        status:SetJustifyH("LEFT")
        local function showStatus(msg)
            local info = Recorder:ImportInfo()
            rem:SetEnabled(info ~= nil)
            if msg then
                status:SetText(msg)
            elseif info then
                local c = info.counts or {}
                status:SetText(("Built-in data plus an import (%s): %d herbs, %d mining, %d treasure, %d other.")
                    :format(info.when and date("%Y-%m-%d", info.when) or "?", c.Herb or 0, c.Mine or 0,
                        c.Treasure or 0, c.Other or 0))
            else
                status:SetText("Using the map's built-in gathering data.")
            end
        end
        imp:SetScript("OnClick", function()
            local _, msg = Recorder:Import()
            showStatus(msg)
        end)
        rem:SetScript("OnClick", function()
            Recorder:RemoveImport()
            showStatus()
        end)
        imp:SetScript("OnShow", function() showStatus() end)
        showStatus()
        y = y - 56
    end
    return y
end

---------------------------------------------------------------------------------------
-- QUESTS
---------------------------------------------------------------------------------------

local function optList(content, y, list)
    for _, o in ipairs(list) do
        if o.gap then
            y = y - 8
        else
            optBox(content, y, o.key, o.label, o.tip)
            y = y - 26
        end
    end
    return y
end

local function buildTracker(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    y = addHeader(content, y, "The tracker")
    y = optList(content, y, {
        { key = "TrackerShown",       label = "Show the Quest Tracker" },
        { key = "TrackerLocked",      label = "Lock it (no dragging or resizing)" },
        { key = "TrackerCollapsed",   label = "Rolled up to its title bar" },
        { key = "HideBlizzTracker",   label = "Hide Blizzard's quest tracker" },
        { key = "SuperTrackSync",     label = "Keep Blizzard's tracked quest in step" },
    })
    y = y - 6
    y = addHeader(content, y, "What it shows")
    y = optList(content, y, {
        { key = "TrackerGroupByZone", label = "Group quests by zone / dungeon" },
        { key = "TrackerItemButtons", label = "Buttons for usable quest items" },
        { key = "TrackerNotesDefault", label = "Notes open by default (where to turn in, where an inside quest is)",
          tip = "Off: a quest with a note shows a + - click it (or right-click the quest) to open the note. Hover always shows it." },
    })
    y = y - 8
    local trackAll = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    trackAll:SetSize(150, 22)
    trackAll:SetPoint("TOPLEFT", 4, y)
    trackAll:SetText("Track all quests")
    trackAll:SetScript("OnClick", function()
        local State = AzerothAtlas.Modules.Quest.State
        if State then State:WatchAll() end
    end)

    local list = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    list:SetSize(150, 22)
    list:SetPoint("TOPLEFT", 162, y)
    list:SetText("Open the Quest Journal")
    list:SetScript("OnClick", function()
        local List = AzerothAtlas.Modules.Quest.List
        if List then List:Toggle() end
    end)

    local unhide = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
    unhide:SetSize(308, 22)
    unhide:SetPoint("TOPLEFT", 4, y - 26)
    local function unhideLabel()
        local Pins = AzerothAtlas.Modules.Quest.Pins
        local n = Pins and Pins:NumHidden() or 0
        unhide:SetText(n > 0 and ("Show the %d hidden quest%s on the map again"):format(n, n == 1 and "" or "s")
            or "No quests hidden from the map")
        unhide:SetEnabled(n > 0)
    end
    unhide:SetScript("OnClick", function()
        local Pins = AzerothAtlas.Modules.Quest.Pins
        if Pins then Pins:UnhideAll() end
        unhideLabel()
    end)
    unhide:SetScript("OnShow", unhideLabel)
    unhideLabel()
    y = y - 26

    local hint = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("TOPLEFT", 4, y - 30)
    hint:SetWidth(PAGE_W - 16)
    hint:SetJustifyH("LEFT")
    hint:SetText("Tracker: click a quest to route to it, right-click to collapse, "
        .. "Shift-click to untrack. Click a zone heading to fold it, Shift-click it to "
        .. "untrack the whole zone. Right-click a quest pin on the map to hide one of its quests.\n\n"
        .. "Quest item hotkey: Key Bindings > Azeroth Atlas > \"Use the nearest quest's item\", "
        .. "or type /aatlas quest key F.\n\n"
        .. "Quest map pins are toggled from the map's Filter button.")
    return y - 150
end

local function buildArrow(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    y = addHeader(content, y, "The quest arrow")
    y = optList(content, y, {
        { key = "ArrowShown",  label = "Show the quest arrow" },
        { key = "ArrowLocked", label = "Lock it (click-through)" },
        { key = "AutoTrack",   label = "Point at the closest quest by itself" },
        { key = "RouteTrail",  label = "Show the route trail on the map" },
    })
    y = y - 6
    y = addHeader(content, y, "Arrow extras")
    for _, opt in ipairs({
        { key = "ArrowDirText",      label = "Show how many degrees you're off course" },
        { key = "ArrowTargetButton", label = "Click the arrow to target who you're heading to" },
        { key = "ArrowHideInBG",     label = "Hide the arrow in battlegrounds" },
    }) do
        local key = opt.key
        addCheckbox(content, y, opt.label,
            function() return Core:Opt(key) end,
            function(value) Core:SetOpt(key, value) end)
        y = y - 26
    end
    addSlider(content, y, "Arrow size", 0.5, 2, 0.05,
        function() return Core:Opt("ArrowScale") or 1 end,
        function(v) Core:SetOpt("ArrowScale", v) end, "%.2f")
    y = y - 46
    -- X / Y: where the arrow's middle sits, from the middle of the screen.
    -- Dragging the arrow moves these too.
    local function arrowOffset(axis)
        local HUD = AzerothAtlas.Modules.Quest.HUD
        local f = HUD and HUD.Frm
        local cx, cy
        if f then cx, cy = f:GetCenter() end
        if cx then
            local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
            local ux, uy = UIParent:GetCenter()
            return math.floor((axis == "x" and (cx - ux / k) or (cy - uy / k)) + .5)
        end
        local a = Core:ProfileTable("ArrowAnchor")
        return (a.point == "CENTER" and a[axis]) or 0
    end
    local function setArrowOffset(axis, v)
        local a = Core:ProfileTable("ArrowAnchor")
        local ox, oy = arrowOffset("x"), arrowOffset("y")
        a.point, a.relPoint = "CENTER", "CENTER"
        a.x, a.y = ox, oy
        a[axis] = v
        AzerothAtlas.Core.EventBus:Fire("QUEST_OPTION_CHANGED", "ArrowAnchor")
    end
    addSlider(content, y, "Arrow X offset", -800, 800, 1,
        function() return arrowOffset("x") end,
        function(v) setArrowOffset("x", v) end, "%d")
    y = y - 46
    addSlider(content, y, "Arrow Y offset", -500, 500, 1,
        function() return arrowOffset("y") end,
        function(v) setArrowOffset("y", v) end, "%d")
    y = y - 46
    return y
end

local function buildQuestJournal(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    -- Quest IDs, chain parts.
    y = addHeader(content, y, "Quest Journal and Quest Tracker")
    addCheckbox(content, y, "Show which part of a chain a quest is (part 2/4)",
        function() return Core:Opt("ListShowChain") ~= false end,
        function(value) Core:SetOpt("ListShowChain", value) end)
    y = y - 26
    -- The chains leading to a dungeon.
    addCheckbox(content, y, "Flag quest chains that lead to a dungeon",
        function() return Core:Opt("ListShowDungeon") ~= false end,
        function(value) Core:SetOpt("ListShowDungeon", value) end)
    y = y - 26
    addCheckbox(content, y, "Show quest IDs",
        function() return Core:Opt("ListShowIDs") == true end,
        function(value) Core:SetOpt("ListShowIDs", value) end)
    y = y - 26
    addCheckbox(content, y, "Quest links in chat say the level and chain part",
        function() return Core:Opt("QuestLinkExtras") ~= false end,
        function(value) Core:SetOpt("QuestLinkExtras", value) end)
    y = y - 26
    y = y - 6
    y = addHeader(content, y, "Quest pins on the map")
    y = optList(content, y, {
        { key = "ShowQuestAreas",  label = "Shade the areas where quests are done" },
        { key = "ShowPatrolPaths", label = "Draw the path a wandering quest NPC walks" },
        { key = "ShowLowLevel",    label = "Show low-level (gray) quests to pick up" },
        { key = "ShowEventQuests", label = "Show holiday / event quests to pick up" },
        { key = "ShowPvPQuests",   label = "Show PvP quests to pick up (battlegrounds, marks of honor)" },
        { key = "ShowTurninQuests", label = "Show reputation turn-ins (cloth donations, war effort, signets)" },
    })
    y = addNote(content, y - 2, "Which pins show at all: the map's Filter button.")
    return y
end

local function buildQuestText(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    -- Quest/QuestDetails.lua.
    y = addHeader(content, y, "Quest text")
    addCheckbox(content, y, "Show quest text in a panel beside the Quest Journal",
        function() return Core:Opt("ListTextSide") ~= false end,
        function(value) Core:SetOpt("ListTextSide", value) end)
    y = y - 26
    -- On by default.
    addCheckbox(content, y, "Dark mode (dimmed like the DarkMode addon)",
        function() return Core:Opt("DetailsDark") ~= false end,
        function(value) Core:SetOpt("DetailsDark", value) end)
    y = y - 26
    addCheckbox(content, y, "Parchment background",
        function() return Core:Opt("DetailsParchment") ~= false end,
        function(value) Core:SetOpt("DetailsParchment", value) end)
    y = y - 28
    do
        local Details = AzerothAtlas.Modules.Quest.Details
        local label = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", 8, y - 4)
        label:SetText("Text colour")
        local btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        btn:SetSize(210, 20)
        btn:SetPoint("TOPLEFT", 110, y)
        local function refresh()
            local cur = Core:Opt("DetailsColor") or "auto"
            for _, c in ipairs(Details and Details.COLOR_CHOICES or {}) do
                if c.id == cur then btn:SetText(c.label) end
            end
        end
        refresh()
        btn:SetScript("OnShow", refresh)
        btn:SetScript("OnClick", function(self)
            local BigMap = AzerothAtlas.Modules.Map.BigMap
            if not (BigMap and BigMap.OpenMenu and Details) then return end
            local cur = Core:Opt("DetailsColor") or "auto"
            local items = {}
            for _, c in ipairs(Details.COLOR_CHOICES) do
                items[#items + 1] = { c.label, function()
                    Core:SetOpt("DetailsColor", c.id)
                    refresh()
                end, c.id == cur }
            end
            BigMap.OpenMenu(self, items)
        end)
        y = y - 30
    end
    addSlider(content, y, "Quest text size", 0.7, 1.5, 0.05,
        function() return Core:Opt("DetailsScale") or 1 end,
        function(v) Core:SetOpt("DetailsScale", v) end, "%.2f")
    y = y - 46
    return y
end

local function buildProgress(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    -- Quest/QuestNotify.lua.
    local Notify = AzerothAtlas.Modules.Quest.Notify
    if Notify then
        y = addHeader(content, y, "Quest progress")
        local label = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("TOPLEFT", 8, y - 4)
        label:SetText("Sound")
        local btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        btn:SetSize(190, 20)
        btn:SetPoint("TOPLEFT", 70, y)
        local function refresh() btn:SetText(Notify:SoundLabel(Notify:SoundChoice())) end
        refresh()
        btn:SetScript("OnShow", refresh)
        btn:SetScript("OnClick", function(self)
            local BigMap = AzerothAtlas.Modules.Map.BigMap
            if not (BigMap and BigMap.OpenMenu) then return end
            local cur = Notify:SoundChoice()
            local items = {}
            local function add(choice)
                items[#items + 1] = { Notify:SoundLabel(choice), function()
                    Core:SetOpt("CompleteSound", choice)
                    refresh()
                    Notify:PlaySound(choice)
                end, choice == cur }
            end
            add(0)
            for i = 1, #Notify.SOUNDS do add(i) end
            add("random")
            BigMap.OpenMenu(self, items)
        end)
        local play = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        play:SetSize(60, 20)
        play:SetPoint("LEFT", btn, "RIGHT", 4, 0)
        play:SetText("Play")
        play:SetScript("OnClick", function() Notify:PlaySound() end)
        y = y - 28
        -- Progress to the group: three switches, a count up to 30, and the
        -- big-count rule (QuestNotify.lua's OnProgress).
        local function groupBox(label, key)
            addCheckbox(content, y, label,
                function() return Notify:GroupOpt(key) end,
                function(value) Core:SetOpt(key, value) end)
            y = y - 26
        end
        groupBox("Tell my party / raid when I finish an objective", "GroupMsgObjective")
        groupBox("Tell my party / raid when a quest is ready to turn in", "GroupMsgQuest")
        groupBox("Tell my party / raid my objective counts as they go up", "GroupMsgCounts")
        y = y - 4
        addSlider(content, y, "Say the count every this many kills / items", 1, 30, 1,
            function() return Core:Opt("GroupProgressEvery") or 1 end,
            function(v) Core:SetOpt("GroupProgressEvery", v) end, "%d")
        y = y - 46
        addCheckbox(content, y, ("Objectives needing more than %d: only say when finished"):format(Notify.BIG_COUNT),
            function() return Core:Opt("GroupMsgBigQuiet") ~= false end,
            function(value) Core:SetOpt("GroupMsgBigQuiet", value) end)
        y = y - 26
        -- Auto-watch; Quest/QuestTooltips.lua.
        addCheckbox(content, y, "Quest progress on mob and item tooltips",
            function() return Core:Opt("QuestTooltips") ~= false end,
            function(value) Core:SetOpt("QuestTooltips", value) end)
        y = y - 26
        addCheckbox(content, y, "Track a quest again when it progresses",
            function() return Core:Opt("AutoWatchProgress") ~= false end,
            function(value) Core:SetOpt("AutoWatchProgress", value) end)
        y = y - 26
        addCheckbox(content, y, "Stop tracking a quest once it's ready to hand in",
            function() return Core:Opt("AutoUnwatchDone") == true end,
            function(value) Core:SetOpt("AutoUnwatchDone", value) end)
        y = y - 26
    end
    -- Quest/QuestieComms.lua: Questie's own party messages.
    y = addHeader(content, y - 6, "Group members running Questie")
    y = addNote(content, y, "Azeroth Atlas users always share progress with each other. "
        .. "These two talk to Questie users, without you running Questie.", 2)
    addCheckbox(content, y, "Show Questie users' quest progress in my tooltips",
        function() return Core:Opt("QuestieRead") ~= false end,
        function(value) Core:SetOpt("QuestieRead", value) end)
    y = y - 26
    addCheckbox(content, y, "Send my quest progress to Questie users in my group",
        function() return Core:Opt("QuestieShare") == true end,
        function(value) Core:SetOpt("QuestieShare", value) end,
        "Their Questie then shows your counts on its party map pins and tooltips. "
        .. "Off until you turn it on; never in raids over 15 or battlegrounds.")
    y = y - 26
    return y
end

---------------------------------------------------------------------------------------
-- DUNGEONS: the Dungeon Journal, Dungeon mode, the Dungeon Run window,
-- wanted loot and rares, dungeon maps
---------------------------------------------------------------------------------------

local function Q() return AzerothAtlas.Modules.Quest end

local function buildDungeonJournal(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    y = addNote(content, y, "The Dungeon Journal is the Quest Journal's second tab: every dungeon's quests, bosses, loot, "
        .. "rares and your runs.", 2)
    addButton(content, 4, y, 200, "Open the Dungeon Journal", function()
        local DJ = Q().DungeonJournal
        if DJ then DJ:Open() end
    end)
    y = y - 32
    y = addHeader(content, y, "Quests tab")
    optBox(content, y, "DJCardsFolded", "Quest cards start folded to just the quest's name",
        "Click a card's + to open its text and rewards. Each one you open or close stays that way.")
    y = y - 26
    y = y - 6
    y = addHeader(content, y, "Finding a group")
    optBox(content, y, "DJFindGroupButton", "Find group button (opens the game's Looking For Group window)")
    y = y - 26
    optBox(content, y, "DJLFGForeverButton", "LFG Forever button (searches it for the dungeon you're looking at)",
        "Shown only when the LFG Forever addon is installed and on.")
    y = y - 26
    local status = content:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    status:SetPoint("TOPLEFT", 34, y)
    local function refresh()
        local DJ = Q().DungeonJournal
        local has = DJ and DJ.LFGForever and DJ.LFGForever() ~= nil
        status:SetText(has and "|cff40ff40LFG Forever is installed.|r" or "LFG Forever isn't loaded - its button stays hidden.")
    end
    refresh()
    content:HookScript("OnShow", refresh)
    y = y - 22
    y = y - 6
    y = addHeader(content, y, "Runs log")
    y = addNote(content, y, "The Runs tab keeps each run: time, XP, gold, kills, drops. Right-click a run there to delete "
        .. "it, or every run of that dungeon.", 2)
    local function runCount() return #(Q().DungeonRun and Q().DungeonRun:Runs() or {}) end
    local del
    del = addDangerButton(content, 4, y, 260, "Delete every run, all dungeons", function()
        local Run = Q().DungeonRun
        if Run then Run:DeleteWhere() end
        local DJ = Q().DungeonJournal
        if DJ and DJ.Render then DJ:Render() end
    end, "Forgets every run of every dungeon, for this character. Can't be undone.")
    local count = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    count:SetPoint("LEFT", del, "RIGHT", 8, 0)
    local function showCount() count:SetText(("%d runs kept"):format(runCount())) end
    showCount()
    del:HookScript("OnClick", showCount)
    content:HookScript("OnShow", showCount)
    y = y - 30
    return y
end

local function buildDungeonMode(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    y = addNote(content, y, "Dungeon mode turns the Quest Tracker, map and arrow to one dungeon: first the quests to "
        .. "gather and the chains leading to it, then (Ready) only its own quests, then the run inside.", 2)
    y = addHeader(content, y, "Turning it on")
    y = optList(content, y, {
        { key = "DungeonAutoFocus", label = "Going into a dungeon puts the tracker in Dungeon mode" },
        { key = "DungeonFastest",   label = "Gather in the Fastest order (the tracker's Fast button)",
          tip = "The shortest path through the quests to pick up, instead of nearest first." },
    })
    y = y - 6
    y = addHeader(content, y, "On the tracker")
    y = optList(content, y, {
        { key = "TrackerWantedLoot",   label = "Show your wanted loot (greyed once its boss is down, red if it dropped, gold if you won it)" },
        { key = "TrackerNotesDefault", label = "Notes open by default (where to turn in, where an inside quest is)" },
    })
    y = y - 6
    y = addHeader(content, y, "The group")
    y = optList(content, y, {
        { key = "DungeonQuestsDoneAnnounce", label = "Tell the group when all my quests in there are done" },
        { key = "DungeonShareKills",          label = "Share boss kills with Azeroth Atlas users in the group" },
    })
    return y
end

local function buildRunWindow(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    y = addNote(content, y, "A small window of its own while you're inside a dungeon: time, XP, trash, gold and loot "
        .. "value, the bosses and rares as portraits, your wanted loot as icons. Hover any of it for more.", 2)
    y = addHeader(content, y, "The window")
    optBox(content, y, "DungeonRunPanel", "Show the Dungeon Run window inside a dungeon")
    y = y - 26
    y = optList(content, y, {
        { key = "RunWinStats",  label = "Numbers: Time, XP, Trash, Gold, Loot value" },
        { key = "RunWinRares",  label = "Rares (a green dot: nearby, yellow: seen)" },
        { key = "RunWinWanted", label = "Wanted loot icons" },
    })
    addSlider(content, y, "Portrait size", 0.6, 1.6, 0.05,
        function() return Core:Opt("RunWinPortraitScale") or 1 end,
        function(v) Core:SetOpt("RunWinPortraitScale", v) end,
        function(v) return ("%d%%"):format(math.floor(v * 100 + 0.5)) end)
    y = y - 50
    local RW = function() return Q().DungeonRunWindow end
    addButton(content, 4, y, 170, "Show it now", function() if RW() then RW():ShowNow() end end,
        "Brings it back after closing it with its x (it comes back by itself the next time you go in).")
    addButton(content, 178, y, 170, "Put it back in place", function() if RW() then RW():ResetPosition() end end,
        "Moves it back to its starting spot and width.")
    y = y - 32
    y = addHeader(content, y, "The run")
    optBox(content, y, "DungeonRunSummary", "Chat summary when the last boss dies")
    y = y - 30
    addDangerButton(content, 4, y, 220, "Reset the current run", function()
        local Run = Q().DungeonRun
        if Run then Run:ResetCurrent() end
        if RW() and RW().Render then RW():Render() end
    end, "Ends the run (it stays in the Runs log) and starts a new one with the next kill - the window's reset button does the same.")
    y = y - 30
    return y
end

local function buildLootRares(content)
    local Core = questCore()
    if not Core then return noQuestModule(content) end
    local y = -6
    y = addHeader(content, y, "Wanted loot")
    y = addNote(content, y, "Tick items you want on the Dungeon Journal's Loot tab (or right-click an item). They show on the "
        .. "tracker and the Dungeon Run window, and you're told when one drops.", 2)
    y = optList(content, y, {
        { key = "DungeonWishSound",    label = "Play a sound when wanted loot drops" },
        { key = "DungeonWishAnnounce", label = "Tell the group I'm rolling Need on it" },
    })
    local function wishCount()
        local Wish = Q().DungeonWishlist
        return Wish and Wish:Count() or 0
    end
    local clear
    clear = addDangerButton(content, 4, y - 2, 240, "Clear the wanted loot list", function()
        local Wish = Q().DungeonWishlist
        if not Wish then return end
        for _, w in ipairs(Wish:List()) do Wish:Remove(w.id) end
    end, "Unticks every wanted item, every dungeon.")
    local n = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    n:SetPoint("LEFT", clear, "RIGHT", 8, 0)
    local function showN() n:SetText(("%d items wanted"):format(wishCount())) end
    showN()
    clear:HookScript("OnClick", showN)
    content:HookScript("OnShow", showN)
    y = y - 34
    y = addHeader(content, y, "Rares")
    y = optList(content, y, {
        { key = "DungeonRareAlert", label = "Alert when a rare is nearby (chat and screen)" },
        { key = "DungeonRareSound", label = "Play a sound" },
        { key = "DungeonRarePopup", label = "Pop up a window to click and target it" },
        { key = "RareScanWorld",    label = "Watch for rares out in the world too, not only in dungeons" },
        { key = "RareScanRead",     label = "Show rare spawns and respawn times RareScanner users share",
          tip = "Guild and group members running RareScanner share when a world rare respawns. "
            .. "Shown on the rare's map pin and tooltip; may be another layer." },
    })
    return y
end

local function buildDungeonMaps(content)
    local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine
    local y = -6
    y = addHeader(content, y, "Dungeon maps")
    addCheckbox(content, y, "Show dungeon maps inside dungeons and raids",
        function() return MinimapEngine:IsLayerShown("Dungeon") end,
        function(value) MinimapEngine:SetLayerShown("Dungeon", value) end)
    y = y - 26
    if questCore() then
        optBox(content, y, "DungeonQuestMarks", "Numbered quest spots (Sunken Temple's statues, in the order to light them)")
        y = y - 26
    end
    addSlider(content, y, "Zoom in when a dungeon map opens (clicks of +)", 0, 6, 1,
        function() return AzerothAtlas.db.profile.DungeonMapZoom or MinimapEngine.DUNGEON_OPEN_CLICKS or 3 end,
        function(v) AzerothAtlas.db.profile.DungeonMapZoom = v end, "%d")
    y = y - 50
    y = addNote(content, y, "Bosses show with their portrait and a gold dragon - gold when a quest needs them. "
        .. "Hover a boss for its quests and loot.", 2)
    return y
end

---------------------------------------------------------------------------------------
-- STYLE
---------------------------------------------------------------------------------------

local SWATCH_SIZE = 28
local SWATCH_GAP = 6
-- A number, not GetWidth(): the scroll child's width is set explicitly
-- below (see buildStyle), and GetWidth() on a frame sized by anchors
-- isn't resolved yet in the same frame it's built.
local SCROLL_CHILD_WIDTH = PAGE_W - 8

-- Re-run after every swatch click so the one just picked lights up and
-- the rest of its row go back to normal.
local swatchRefreshers = {}

local function highlightSwatch(btn, selected)
    if selected then
        btn:SetBackdropBorderColor(1, 0.82, 0, 1)
    else
        btn:SetBackdropBorderColor(0.25, 0.25, 0.25, 1)
    end
end

-- Same BackdropTemplate client-compat check as UI/Widget.lua's own
-- CreateFrame (only present/needed on Retail-era clients; older
-- clients already have SetBackdrop on every frame).
local function makeSwatchButton(parent)
    local template = _G.BackdropTemplateMixin and "BackdropTemplate" or nil
    local btn = CreateFrame("Button", nil, parent, template)
    btn:SetSize(SWATCH_SIZE, SWATCH_SIZE)
    btn:SetBackdrop({
        bgFile = "Interface\\Buttons\\White8x8",
        edgeFile = "Interface\\Buttons\\White8x8",
        edgeSize = 2,
    })
    return btn
end

-- `items` is a list of { id, label, tex=<path> } / { id, label,
-- atlas=<name> } / { id, label, tex=<path>, coords={l,r,t,b} } (an icon
-- preview: a StyleOptions option table, drawn with ApplyIconSpec) or
-- { id, label, bg={r,g,b,a}, accent={r,g,b,a} } (a skin's two-tone
-- preview, no texture). `getSelectedId()` and `onSelect(id)` close over
-- whichever system (Skin or StyleOptions) owns that category's choice.
local function buildCategoryRow(parent, yPos, label, items, getSelectedId, onSelect)
    local lbl = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    lbl:SetPoint("TOPLEFT", 4, yPos)
    lbl:SetText(label)
    yPos = yPos - 18

    local rowX = 4
    local rowY = yPos

    for _, item in ipairs(items) do
        if rowX + SWATCH_SIZE > SCROLL_CHILD_WIDTH then
            rowX = 4
            rowY = rowY - (SWATCH_SIZE + SWATCH_GAP)
        end

        local btn = makeSwatchButton(parent)
        btn:SetPoint("TOPLEFT", rowX, rowY)

        if item.tex or item.atlas then
            btn:SetBackdropColor(0.05, 0.05, 0.05, 1)
            local icon = btn:CreateTexture(nil, "ARTWORK")
            icon:SetPoint("CENTER")
            icon:SetSize(SWATCH_SIZE - 8, SWATCH_SIZE - 8)
            -- `item` is shaped like a StyleOptions spec (tex/atlas/coords),
            -- so the same ApplyIconSpec that draws the live icon draws its
            -- preview.
            AzerothAtlas.UI.StyleOptions:ApplyIconSpec(icon, item)
        else
            btn:SetBackdropColor(item.bg[1], item.bg[2], item.bg[3], item.bg[4] or 1)
            if item.accent then
                local inner = btn:CreateTexture(nil, "ARTWORK")
                inner:SetPoint("CENTER")
                inner:SetSize(SWATCH_SIZE - 14, SWATCH_SIZE - 14)
                inner:SetColorTexture(item.accent[1], item.accent[2], item.accent[3], item.accent[4] or 1)
            end
        end

        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText(item.label)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

        local function refresh()
            highlightSwatch(btn, getSelectedId() == item.id)
        end
        refresh()
        tinsert(swatchRefreshers, refresh)

        btn:SetScript("OnClick", function()
            onSelect(item.id)
            for _, fn in ipairs(swatchRefreshers) do fn() end
        end)

        rowX = rowX + SWATCH_SIZE + SWATCH_GAP
    end

    return rowY - (SWATCH_SIZE + SWATCH_GAP + 12)
end

local function buildWindowSkinItems()
    local items = {}
    for _, name in ipairs(AzerothAtlas.Skin.Names) do
        local data = AzerothAtlas.Skin.Skins[name]
        local br, bg, bb, ba = Nx.Util_str2rgba(data["BgCol"])

        local accentStr = data["BdCol"]
        if type(data["BdColResolve"]) == "function" then
            local ok, val = pcall(data.BdColResolve)
            if ok and val then accentStr = val end
        end
        local ar, ag, ab, aa = Nx.Util_str2rgba(accentStr)

        items[#items + 1] = {
            id = name, label = name,
            bg = { br, bg, bb, ba },
            accent = { ar, ag, ab, aa },
        }
    end
    return items
end

local function buildTextureItems(categoryKey)
    local items = {}
    for _, cat in ipairs(AzerothAtlas.UI.StyleOptions.Categories) do
        if cat.key == categoryKey then
            for _, opt in ipairs(cat.options) do
                items[#items + 1] = {
                    id = opt.id, label = opt.label,
                    tex = opt.tex, atlas = opt.atlas, coords = opt.coords,
                }
            end
        end
    end
    return items
end

local function buildStyle(child)

    local y = -4
    swatchRefreshers = {}

    local function setWindowSkin(id)
        AzerothAtlas.Skin:Set(id)
        if win then win:ApplySkin() end
        -- The quest tracker is built on the same small-window
        -- chrome as this window, so Skin:ResetWindows can't reach
        -- it either.
        local Tracker = AzerothAtlas.Modules.Quest and AzerothAtlas.Modules.Quest.Tracker
        if Tracker and Tracker.Win then Tracker.Win:ApplySkin() end
    end

    -- One list, the window skins and the map themes (Map/BigMapThemes.lua),
    -- in both rows. A skin picked for the minimap is the window skin, worn by
    -- every window.
    local Themes = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.BigMapThemes
    local BigMap = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.BigMap
    if Themes and BigMap then
        local function items(forBig)
            local list = {}
            for _, t in ipairs(Themes:GetList(forBig)) do
                local bg, accent = Themes:Preview(t.id)
                list[#list + 1] = { id = t.id, label = t.name, bg = bg, accent = accent }
            end
            return list
        end
        y = buildCategoryRow(child, y, "Minimap Theme (a window skin here styles every window)", items(false),
            function() return BigMap:MiniThemeChoice() end,
            function(id)
                if type(id) == "string" then
                    BigMap:SetMiniThemeId(nil)
                    setWindowSkin(id)
                else
                    BigMap:SetMiniThemeId(id)
                end
            end)
        y = buildCategoryRow(child, y, "Big Map Theme (when the map is big)", items(true),
            function() return BigMap:ThemeId() end,
            function(id) BigMap:SetThemeId(id) end)
    else
        y = buildCategoryRow(child, y, "Window Skin", buildWindowSkinItems(),
            function() return AzerothAtlas.db.profile.Skin and AzerothAtlas.db.profile.Skin.Name end,
            setWindowSkin)
    end

    for _, cat in ipairs(AzerothAtlas.UI.StyleOptions.Categories) do
        y = buildCategoryRow(child, y, cat.label, buildTextureItems(cat.key),
            function() return AzerothAtlas.UI.StyleOptions:GetChoice(cat.key) end,
            function(id) AzerothAtlas.UI.StyleOptions:SetChoice(cat.key, id) end)
    end

    return y
end


---------------------------------------------------------------------------------------
-- ADVANCED
---------------------------------------------------------------------------------------

local function buildDebug(content, panel)

    local QM = AzerothAtlas.Modules.Quest
    local Core = QM and QM.Core
    if not Core then
        local msg = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        msg:SetPoint("TOPLEFT", 8, -10)
        msg:SetText("The quest module failed to load.")
        return -40
    end
    local Debug, Collector = QM.Debug, QM.Collector
    local refreshers = {}
    local function refreshAll()
        for _, fn in ipairs(refreshers) do fn() end
    end

    local function button(x, y, w, label, onClick, tip)
        local b = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        b:SetSize(w, 22)
        b:SetPoint("TOPLEFT", x, y)
        b:SetText(label)
        b:SetScript("OnClick", onClick)
        if tip then
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                GameTooltip:SetText(label)
                GameTooltip:AddLine(tip, 1, 1, 1, true)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        end
        return b
    end
    local function text(y, str, font)
        local fs = content:CreateFontString(nil, "OVERLAY", font or "GameFontDisableSmall")
        fs:SetPoint("TOPLEFT", 8, y)
        fs:SetWidth(330)
        fs:SetJustifyH("LEFT")
        fs:SetText(str or "")
        return fs
    end

    local y = -6
    -- Quest debug mode ------------------------------------------------------------
    if Debug then
        y = addHeader(content, y, "Quest debug mode")
        text(y, "The Quest Journal shows every quest in the database by zone or dungeon, by level, chains"
            .. " together. Tick quests to see the map, tracker and arrow as if you had them - quests you've"
            .. " done or never had. Nothing is sent to the game or your group.")
        y = y - 44
        local toggle = button(4, y, 200, "", function() Debug:Toggle() end)
        local list = button(208, y, 128, "Open Quest Journal", function()
            if QM.List then
                local win = QM.List:Create()
                if not win:IsShown() then QM.List:Toggle() end
            end
        end)
        y = y - 26
        local clear = button(4, y, 200, "", function() Debug:ClearAll() end,
            "Every simulated quest off. Debug mode stays as it is.")
        refreshers[#refreshers + 1] = function()
            toggle:SetText(Debug:IsOn() and "Turn debug mode off" or "Turn debug mode on")
            local n = Debug:NumTicked()
            clear:SetText(("Clear simulated quests (%d)"):format(n))
            clear:SetEnabled(n > 0)
        end
        y = y - 34
    end

    -- Look up one quest -----------------------------------------------------------
    y = addHeader(content, y, "Look up a quest")
    local label = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", 8, y - 5)
    label:SetText("Quest ID")
    local box = CreateFrame("EditBox", "AzerothAtlasDebugQuestID", content, "InputBoxTemplate")
    box:SetSize(90, 20)
    box:SetPoint("TOPLEFT", 70, y - 1)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(7)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    button(168, y, 168, "Use the routed quest", function()
        local t = QM.Routing and QM.Routing.Target
        if t and t.questID then box:SetText(tostring(t.questID)) end
    end, "The quest the arrow is pointing you to.")
    y = y - 28
    local function questID()
        local id = tonumber(box:GetText() or "")
        if not id then
            local t = QM.Routing and QM.Routing.Target
            id = t and t.questID
            if id then box:SetText(tostring(id)) end
        end
        if not id then Core.Say("type a quest ID first") end
        return id
    end
    button(4, y, 164, "Recorded data", function()
        local id = questID()
        if id and Collector then Collector:Slash("quest " .. id) end
    end, "What was recorded while questing for this quest: givers, turn-ins, objective spots, drop rates. (/aatlas collect quest)")
    button(172, y, 164, "Database vs. live", function()
        local id = questID()
        if id then Core:DumpQuest(id) end
    end, "What the addon's data and the game each say about this quest, and recorded data. (/aatlas quest dump)")
    y = y - 26
    if Debug then
        button(4, y, 164, "Simulate it", function()
            local id = questID()
            if not id then return end
            if not (QM.Catalog and QM.Catalog:GetHeader(id)) then
                Core.Say("quest %d isn't in the database", id)
                return
            end
            if not Debug:IsOn() then Debug:SetOn(true) end
            Debug:SetSimulated(id, true)
            Core.Say("simulating quest %d: %s", id, QM.Catalog:GetName(id) or "?")
        end, "Turns debug mode on and puts this quest on the map and tracker as if you had it.")
        button(172, y, 164, "Route to it", function()
            local id = questID()
            if id and QM.Routing then QM.Routing:SetManualQuest(id) end
        end, "Points the arrow at it - for a quest in your log or simulated.")
        y = y - 26
    end
    text(y - 2, "Results go to the chat window.")
    y = y - 22

    -- Recorded quest data (moved from the Quests tab) -------------------------------
    if Collector then
        y = y - 6
        y = addHeader(content, y, "Recorded quest data")
        -- The recording is the Azeroth Atlas Collector addon's (shipped beside
        -- this one); its switch is its own.
        addCheckbox(content, y, "Record quest data as you play (givers, objective spots, drop rates)",
            function() return Collector:Recording() end,
            function(value) Collector:SetRecording(value) end,
            "Done by the Azeroth Atlas Collector addon, installed with this one. It writes SavedVariables\\AzerothAtlas_Collector.lua: the file that improves quest locations.")
        y = y - 26
        addCheckbox(content, y, "Use what was recorded for quest spots on the map and arrow",
            function() return Core:Opt("UseCollected") ~= false end,
            function(value) Core:SetOpt("UseCollected", value) end,
            "Off: quest givers, turn-ins and objective spots come only from the shipped data, to compare. Drop rates on the tracker always use your recordings.")
        y = y - 28
        local status = text(y, "", "GameFontHighlightSmall")
        y = y - 58          -- room for the "Collector isn't enabled" line too
        button(4, y, 164, "Show in chat", function() Collector:Slash("status") end,
            "What has been recorded, and how many quests it improved. (/aatlas collect)")
        local clear = button(172, y, 164, "Clear recorded data", nil)
        local armed = false
        local function refresh()
            local why = Collector:OffReason()
            status:SetText((why and ("|cffff8040" .. why .. "|r\n") or "")
                .. "Recorded by every character: " .. Collector:StatusText()
                .. ". Quests improved on the map: " .. Collector:Improved() .. ".")
            armed = false
            clear:SetText("Clear recorded data")
        end
        refreshers[#refreshers + 1] = refresh
        clear:SetScript("OnClick", function()
            if not armed then
                armed = true
                clear:SetText("Click again to clear")
                return
            end
            Collector:Clear()
            refresh()
        end)
        clear:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:SetText("Forget all recorded quest data")
            GameTooltip:AddLine("Every character's, and any export. The addon's own quest data stays.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        clear:SetScript("OnLeave", function() GameTooltip:Hide() end)
        y = y - 30
        -- Quest/QuestExport.lua: writes the collected data to a file and says where.
        local Export = QM.Export
        if Export then
            button(4, y, 332, "Export recorded data to a file", function()
                Export:Run()
                refreshAll()
            end, "Writes everything recorded, laid out to read, to a file of its own. The game only writes files"
                .. " when the UI reloads, so it offers to reload. The file's location is shown here and in chat.")
            y = y - 26
            local where = text(y, "", "GameFontHighlightSmall")
            refreshers[#refreshers + 1] = function()
                local last = Export:Last()
                local pending = AzerothAtlas.db and AzerothAtlas.db.global.ExportPending
                if pending then
                    where:SetText("|cffffd100Ready - written at the next reload or logout, to:|r\n" .. Export:Path(pending.file))
                elseif last then
                    where:SetText(("|cffffd100Last export (%s):|r\n%s"):format(
                        date("%Y-%m-%d %H:%M", last.when or 0), Export:Path(last.file)))
                else
                    where:SetText("Exports go to " .. Export:Path() .. ". Send that file, or run"
                        .. " Tools/import_collected.py on it.")
                end
            end
            y = y - 50
        end
    end

    panel:SetScript("OnShow", refreshAll)
    refreshAll()
    AzerothAtlas.Core.EventBus:Subscribe("QUEST_DEBUG_CHANGED", function()
        if panel:IsShown() then refreshAll() end
    end)
    return y
end

---------------------------------------------------------------------------------------
-- The window: the sidebar and its pages
---------------------------------------------------------------------------------------

local GROUPS = {
    { label = "General", pages = {
        { id = "general", label = "General", build = buildGeneral,
          desc = "The minimap, the icon bar and debug logging." },
        { id = "style", label = "Style", build = buildStyle,
          desc = "Window skins, map themes and every icon set. Click a swatch - it changes at once." },
    } },
    { label = "Map", pages = {
        { id = "map", label = "Layers & icons", build = buildMapLayers,
          desc = "What the map draws: its layers, icons and other players." },
        { id = "mapcontrols", label = "Map controls", build = buildMapControls,
          desc = "Mouse clicks, brightness and opacity, combat, and the big map (M)." },
        { id = "navigation", label = "Navigation", build = buildNavigation,
          desc = "Travel routes, TomTom waypoints, keeping you in view, and your movement trail." },
        { id = "gathering", label = "Gathering", build = buildGathering,
          desc = "Herbs, ore and fishing, treasure, and other nodes: each shown or hidden, "
              .. "with its own size and opacity. Recording, and importing GatherMate2's." },
    } },
    { label = "Quests", pages = {
        { id = "quests", label = "Quest Tracker", build = buildTracker,
          desc = "The Quest Tracker window: showing, locking and what it lists." },
        { id = "arrow", label = "Arrow", build = buildArrow,
          desc = "The quest arrow: when it shows, its size and where it sits." },
        { id = "journal", label = "Quest Journal", build = buildQuestJournal,
          desc = "The Quest Journal's lists, quest links in chat, and quest pins on the map." },
        { id = "questtext", label = "Quest text", build = buildQuestText,
          desc = "The quest text panel: dark mode, parchment, colour and size." },
        { id = "progress", label = "Progress & group", build = buildProgress,
          desc = "Sounds and party messages as objectives fill up, tooltips and auto-tracking." },
    } },
    { label = "Dungeons", pages = {
        { id = "dungeons", label = "Dungeon Journal", build = buildDungeonJournal,
          desc = "The Dungeon Journal: its quest cards, finding a group, and the runs log." },
        { id = "dungeonmode", label = "Dungeon mode", build = buildDungeonMode,
          desc = "The tracker following one dungeon: when it starts and what it shows." },
        { id = "runwindow", label = "Dungeon Run window", build = buildRunWindow,
          desc = "The live window inside a dungeon: what's in it, its size, and the run itself." },
        { id = "lootrares", label = "Loot & rares", build = buildLootRares,
          desc = "Wanted loot alerts, and rare spawn alerts in dungeons and out in the world." },
        { id = "dungeonmaps", label = "Dungeon maps", build = buildDungeonMaps,
          desc = "Inside a dungeon: its map, how far it zooms in, and quest spots." },
    } },
    { label = "Advanced", pages = {
        { id = "debug", label = "Debug", build = buildDebug,
          desc = "Quest debug mode, looking up a quest, and recorded quest data." },
    } },
}
SettingsWindow.GROUPS = GROUPS

local pageById = {}
for _, g in ipairs(GROUPS) do
    for _, p in ipairs(g.pages) do pageById[p.id] = p end
end
-- Old tab ids (saved before the redesign) land on their nearest page.
local OLD_TAB = { quests = "quests", map = "map", style = "style", debug = "debug", general = "general" }

local WHITE = "Interface\\Buttons\\WHITE8X8"

local function buildPage(p, host)
    if p.frame then return p.frame end
    local frame = CreateFrame("Frame", nil, host)
    frame:SetAllPoints()
    frame:Hide()
    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 6, -4)
    title:SetText(p.label)
    local desc = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    desc:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    desc:SetWidth(PAGE_W)
    desc:SetJustifyH("LEFT")
    desc:SetText(p.desc or "")
    desc:SetTextColor(0.75, 0.75, 0.75)
    local line = frame:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 0, -(PAGE_TOP - 6))
    line:SetPoint("TOPRIGHT", 0, -(PAGE_TOP - 6))
    line:SetColorTexture(1, 1, 1, 0.12)
    local scroll = Widget.CreateScrollFrame(frame, "AzerothAtlasSettingsPage_" .. p.id)
    scroll:SetPoint("TOPLEFT", 0, -PAGE_TOP)
    scroll:SetPoint("BOTTOMRIGHT", -SCROLLBAR, 0)
    local content = scroll.ScrollChild
    content:SetWidth(PAGE_W)
    local ok, y = pcall(p.build, content, frame)
    if not ok then
        local err = content:CreateFontString(nil, "OVERLAY", "GameFontRedSmall")
        err:SetPoint("TOPLEFT", 8, -10)
        err:SetWidth(PAGE_W - 16)
        err:SetJustifyH("LEFT")
        err:SetText("This page failed to build: " .. tostring(y))
        y = -60
        local log = AzerothAtlas.Core and AzerothAtlas.Core.Logger
        if log and log.Error then pcall(log.Error, log, "Settings page %s: %s", p.id, tostring(y)) end
    end
    content:SetHeight(math.max(1, -(tonumber(y) or -40) + 20))
    p.frame = frame
    return frame
end

local function navButton(parent, label)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(22)
    b.sel = b:CreateTexture(nil, "BACKGROUND")
    b.sel:SetAllPoints()
    b.sel:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 0.18)
    b.sel:Hide()
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b.bar:SetWidth(3)
    b.bar:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1)
    b.bar:Hide()
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.text:SetPoint("LEFT", 16, 0)
    b.text:SetText(label)
    return b
end

function SettingsWindow:ShowPage(id)
    id = OLD_TAB[id] or id
    local p = pageById[id] or pageById.general
    if not win then return end
    for _, other in pairs(pageById) do
        if other.frame and other ~= p then other.frame:Hide() end
        if other.nav then
            local on = other == p
            other.nav.sel:SetShown(on)
            other.nav.bar:SetShown(on)
            if on then other.nav.text:SetTextColor(1, 1, 1) else other.nav.text:SetTextColor(0.8, 0.8, 0.8) end
        end
    end
    buildPage(p, win.pageHost):Show()
    self.Page = p.id
    if AzerothAtlas.db and AzerothAtlas.db.profile then AzerothAtlas.db.profile.SettingsPage = p.id end
end

local function create()
    if win then return win end

    win = AzerothAtlas.UI.Window:Create{
        name   = "AzerothAtlasSettingsWindow",
        title  = "Azeroth Atlas Settings",
        width  = WIN_W,
        height = WIN_H,
        -- Above the map, which sits in DIALOG strata.
        strata = "FULLSCREEN_DIALOG",
    }

    -- The sidebar.
    local nav = CreateFrame("Frame", nil, win.content, "BackdropTemplate")
    nav:SetPoint("TOPLEFT", 0, 0)
    nav:SetPoint("BOTTOMLEFT", 0, 0)
    nav:SetWidth(NAV_W)
    if nav.SetBackdrop then
        nav:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
        nav:SetBackdropColor(0, 0, 0, 0.35)
        nav:SetBackdropBorderColor(1, 1, 1, 0.1)
    end
    win.nav = nav
    local y = -8
    for _, g in ipairs(GROUPS) do
        local h = nav:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        h:SetPoint("TOPLEFT", 10, y)
        h:SetText(g.label:upper())
        h:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        y = y - 16
        for _, p in ipairs(g.pages) do
            local b = navButton(nav, p.label)
            b:SetPoint("TOPLEFT", 1, y)
            b:SetPoint("TOPRIGHT", -1, y)
            b:SetScript("OnClick", function() SettingsWindow:ShowPage(p.id) end)
            p.nav = b
            y = y - 22
        end
        y = y - 8
    end
    local ver = nav:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    ver:SetPoint("BOTTOMLEFT", 10, 8)
    ver:SetText("Changes save as you click.")

    -- Where the pages go.
    local host = CreateFrame("Frame", nil, win.content)
    host:SetPoint("TOPLEFT", NAV_W + 12, 0)
    host:SetPoint("BOTTOMRIGHT", 0, 0)
    win.pageHost = host

    AzerothAtlas.UI.Mixins.Draggable.RestoreAnchor(win, UIParent, { point = "CENTER", relPoint = "CENTER", x = 0, y = 0 })
    SettingsWindow:ShowPage(AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.SettingsPage or "general")
    return win
end

function SettingsWindow:Refresh()
    for _, entry in ipairs(checkboxes) do
        entry.cb:SetChecked(entry.get() and true or false)
    end
    for _, entry in ipairs(sliders) do entry.refresh() end
    for _, fn in ipairs(swatchRefreshers) do fn() end
end

function SettingsWindow:IsShown()
    return win ~= nil and win:IsShown()
end

-- `page`: a page id to open on ("runwindow", "dungeons", ...).
function SettingsWindow:Open(page)
    create():Show()
    if page then self:ShowPage(page) end
end

function SettingsWindow:Close()
    if win then win:Hide() end
end

function SettingsWindow:Toggle()
    if self:IsShown() then self:Close() else self:Open() end
end

AzerothAtlas.Core.SlashCommands:Register("settings", function(arg)
    arg = type(arg) == "string" and arg:match("^%s*(%S+)") or nil
    if arg and pageById[arg:lower()] then return SettingsWindow:Open(arg:lower()) end
    SettingsWindow:Toggle()
end, "open the settings window (or a page: /aatlas settings runwindow)")

-- Quest options also change from outside this window (the tracker's
-- own close and Auto buttons, /aatlas quest ...); keep the Quests tab's
-- checkboxes honest when they do.
AzerothAtlas.Core.EventBus:Subscribe("QUEST_OPTION_CHANGED", function()
    if win then SettingsWindow:Refresh() end
end)
