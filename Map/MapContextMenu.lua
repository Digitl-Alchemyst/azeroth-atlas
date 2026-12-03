-- Azeroth Atlas | Map / MapContextMenu
-- The map window's right-click menu (from MinimapEngine:OnMouseUp). Plain
-- Blizzard frames, not Carbonite's Nx.Menu, but styled like it: thin
-- borderless highlight rows.
--
-- Top: Set Goto Here / Clear Goto (Carbonite's own menu items), add a
-- waypoint, rare spawns on/off. Below: three columns ("Map layers",
-- "Icons", "Gathering") of compact sliders, one row each of
-- MapContextMenu.SLIDERS; the Gathering column puts each group's on / off
-- row above its three sliders. Each slider
-- is a profile value applied live to a MinimapEngine field; Settings > Map
-- builds the same list. Brightness sliders may go above 100% (they tint
-- with SetVertexColor); opacity sliders stop at 100%. Terrain brightness is
-- manual only, never faded automatically.
--
-- The menu opens down and right from the cursor, or up / left when that
-- would run off the screen.

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}

local MapContextMenu = {}
AzerothAtlas.Modules.Map.MapContextMenu = MapContextMenu

-- One row per slider: profile key, engine field (read by the drawing
-- code), label, range, step, default, and an optional extra on change.
local function questOverlayChanged()
    local Overlay = AzerothAtlas.Modules.Map.QuestLink:Get("Overlay")
    if Overlay then Overlay.Drawn = nil end
end

MapContextMenu.SLIDERS = {
    -- Map layers
    { col = 1, key = "BackgndBrightness", field = "BackgndAlpha", label = "Zone art",
      min = 0, max = 1, step = 0.05, default = 1 },
    { col = 1, key = "TerrainBrightness", field = "TerrainBrightness", label = "Terrain",
      min = 0, max = 1, step = 0.05, default = 1 },
    { col = 1, key = "CityBrightness", field = "CityBrightness", label = "City maps",
      min = 0, max = 1, step = 0.05, default = 1 },
    { col = 1, key = "DungeonBrightness", field = "DungeonBrightness", label = "Dungeon maps",
      min = 0, max = 1, step = 0.05, default = 1 },
    { col = 1, key = "UnexploredBrightness", field = "UnexploredBrightness", label = "Unexplored areas",
      min = 0, max = 1, step = 0.05, default = 0.35 },
    { col = 1, key = "QuestAreaOpacity", field = "QuestAreaOpacity", label = "Quest areas",
      min = 0, max = 3, step = 0.1, default = 1, changed = questOverlayChanged },
    -- Map/RarePins.lua. The on/off is the row above the sliders.
    { col = 1, key = "RareIconOpacity", field = "RareOpacity", label = "Rare icons",
      min = 0, max = 1, step = 0.05, default = 1 },
    { col = 1, key = "RareIconScale", field = "RareIconScale", label = "Rare icon size",
      min = 0.5, max = 3, step = 0.1, default = 1 },
    -- Icons
    { col = 2, key = "PoiOpacity", field = "PoiOpacity", label = "Map icons",
      min = 0, max = 1, step = 0.05, default = 1 },
    -- Size of the same icons: dungeon entrances, mailboxes, innkeepers,
    -- flight masters, boats and the rest.
    { col = 2, key = "PoiIconScale", field = "PoiIconScale", label = "Map icon size",
      min = 0.5, max = 3, step = 0.1, default = 1 },
    { col = 2, key = "QuestIconOpacity", field = "QuestIconOpacity", label = "Quest icons",
      min = 0, max = 1, step = 0.05, default = 1 },
    -- Map/DungeonPins.lua: bosses (portrait, dragon, quest ring) vs every
    -- other dungeon pin (entrance, level arrows, quest givers, objectives,
    -- you); room shading keeps its size.
    { col = 2, key = "DungeonBossScale", field = "DungeonBossScale", label = "Dungeon boss size",
      min = 0.5, max = 3, step = 0.1, default = 1 },
    { col = 2, key = "DungeonIconScale", field = "DungeonIconScale", label = "Dungeon icon size",
      min = 0.5, max = 3, step = 0.1, default = 1 },
    -- Gathering: three groups (MinimapEngine.GATHER_GROUPS, whose fields
    -- these set), each with its own opacity, size and backdrop, under the
    -- group's on / off row (column 3 here, Settings > Gathering). The
    -- herb, ore and fishing rows keep the keys all gathering used to
    -- share; Treasure and Other start from those values (`inherit`,
    -- copied once).
    { col = 3, gather = "Professions", key = "GatherIconOpacity", field = "GatherOpacity", label = "Icons",
      min = 0, max = 1, step = 0.05, default = 1 },
    { col = 3, gather = "Professions", key = "GatherIconScale", field = "GatherIconScale", label = "Icon size",
      min = 0.5, max = 3, step = 0.1, default = 1 },
    { col = 3, gather = "Professions", key = "GatherBackdropOpacity", field = "GatherBackdropOpacity", label = "Backdrop",
      min = 0, max = 1, step = 0.05, default = 0.7 },
    { col = 3, gather = "Treasure", key = "TreasureIconOpacity", field = "TreasureOpacity", label = "Icons",
      min = 0, max = 1, step = 0.05, default = 1, inherit = "GatherIconOpacity" },
    { col = 3, gather = "Treasure", key = "TreasureIconScale", field = "TreasureIconScale", label = "Icon size",
      min = 0.5, max = 3, step = 0.1, default = 1, inherit = "GatherIconScale" },
    { col = 3, gather = "Treasure", key = "TreasureBackdropOpacity", field = "TreasureBackdropOpacity", label = "Backdrop",
      min = 0, max = 1, step = 0.05, default = 0.7, inherit = "GatherBackdropOpacity" },
    { col = 3, gather = "Other", key = "OtherGatherIconOpacity", field = "OtherGatherOpacity", label = "Icons",
      min = 0, max = 1, step = 0.05, default = 1, inherit = "GatherIconOpacity" },
    { col = 3, gather = "Other", key = "OtherGatherIconScale", field = "OtherGatherIconScale", label = "Icon size",
      min = 0.5, max = 3, step = 0.1, default = 1, inherit = "GatherIconScale" },
    { col = 3, gather = "Other", key = "OtherGatherBackdropOpacity", field = "OtherGatherBackdropOpacity", label = "Backdrop",
      min = 0, max = 1, step = 0.05, default = 0.7, inherit = "GatherBackdropOpacity" },
}

-- The gathering group a SLIDERS row belongs to (nil for the others).
function MapContextMenu.GatherGroup(def)
    local E = AzerothAtlas.Modules.Map.MinimapEngine
    for _, g in ipairs(E and E.GATHER_GROUPS or {}) do
        if g.key == def.gather then return g end
    end
end

function MapContextMenu.SliderValue(def)
    local p = AzerothAtlas.db and AzerothAtlas.db.profile
    local v = p and p[def.key]
    -- A new slider that splits off an old one starts where the old one
    -- was, and from then on is its own (the value is copied, once).
    if v == nil and p and def.inherit and p[def.inherit] ~= nil then
        v = p[def.inherit]
        p[def.key] = v
    end
    if v == nil then return def.default end
    return v
end

function MapContextMenu.SetSliderValue(def, value)
    if AzerothAtlas.db and AzerothAtlas.db.profile then
        AzerothAtlas.db.profile[def.key] = value
    end
    local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine
    if MinimapEngine then MinimapEngine[def.field] = value end
    if def.changed then def.changed() end
end

-- Puts every slider's saved value on the engine (at login).
function MapContextMenu.ApplyAll()
    local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine
    if not MinimapEngine or not (AzerothAtlas.db and AzerothAtlas.db.profile) then return end
    for _, def in ipairs(MapContextMenu.SLIDERS) do
        MinimapEngine[def.field] = MapContextMenu.SliderValue(def)
    end
end

local menu

local ROW_H = 16
local ROW_GAP = 2
local COL_W = 200
local PAD = 12
local SLIDER_H = 38
local HEADER_H = 18

-- Thin, borderless highlight row in Carbonite's menu style: a Button
-- spanning the menu width, with a HIGHLIGHT-layer texture WoW shows on
-- hover by itself.
local function createMenuRow(parent, text, yOffset, onClick)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, yOffset)
    row:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -PAD, yOffset)

    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(row)
    hl:SetColorTexture(0.4, 0.4, 0.8, 0.35)
    row:SetHighlightTexture(hl)

    local fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", row, "LEFT", 4, 0)
    fs:SetJustifyH("LEFT")
    fs:SetText(text)
    row.label = fs

    row:SetScript("OnClick", onClick)
    return row
end

local function pct(v) return ("%d%%"):format(math.floor(v * 100 + .5)) end
MapContextMenu.Pct = pct

-- A compact slider: "Label .......... 80%" over a thin bar.
local sliderCount = 0
local function createSlider(parent, def, x, y)
    sliderCount = sliderCount + 1
    local name = "AzerothAtlasMapMenuSlider" .. sliderCount
    local label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y)
    label:SetText(def.label)
    local value = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    value:SetPoint("TOPRIGHT", parent, "TOPLEFT", x + COL_W - 8, y)

    local slider = CreateFrame("Slider", name, parent, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 4, y - 14)
    slider:SetWidth(COL_W - 12)
    slider:SetHeight(14)
    slider:SetMinMaxValues(def.min, def.max)
    slider:SetValueStep(def.step)
    slider:SetObeyStepOnDrag(true)
    for _, part in ipairs({ "Low", "High", "Text" }) do
        local fs = _G[name .. part]
        if fs then fs:SetText("") end
    end
    slider:SetScript("OnValueChanged", function(self, v)
        value:SetText(pct(v))
        if not self.refreshing then MapContextMenu.SetSliderValue(def, v) end
    end)
    slider.def = def
    slider.valueText = value
    return slider
end

-- A gathering group's on / off row at the top of its sliders: the group's
-- Filter menu switch. Clicking it keeps the menu open.
local function createGroupRow(parent, g, x, y)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(COL_W - 8, ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 2, y)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(row)
    hl:SetColorTexture(0.4, 0.4, 0.8, 0.35)
    row:SetHighlightTexture(hl)
    local fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", row, "LEFT", 2, 0)
    fs:SetJustifyH("LEFT")
    local function FilterMenu() return AzerothAtlas.Modules.Map.FilterMenu end
    function row.refresh()
        local F = FilterMenu()
        local on = not F or F.IsFilterOn(g.filter)
        fs:SetText(g.label .. ": " .. (on and "|cff40ff40shown|r" or "|cffff6060hidden|r"))
    end
    row:SetScript("OnClick", function()
        local F = FilterMenu()
        if F then F.SetFilterOn(g.filter, not F.IsFilterOn(g.filter)) end
        row.refresh()
    end)
    row.refresh()
    return row
end

local function create()
    if menu then return menu end

    menu = CreateFrame("Frame", "AzerothAtlasMapContextMenu", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetClampedToScreen(true)
    menu:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    menu:SetBackdropColor(0, 0, 0, 0.9)
    menu:Hide()

    local y = -10
    local function row(text, fn)
        local r = createMenuRow(menu, text, y, function()
            local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine
            if MinimapEngine then fn(MinimapEngine) end
            MapContextMenu:Close()
        end)
        y = y - (ROW_H + ROW_GAP)
        return r
    end
    menu.gotoRow = row("Set goto here", function(E) E:SetGotoAtClick() end)
    -- A waypoint here, queued behind the goto (Map/Waypoints.lua).
    menu.waypointRow = row("Add a waypoint here", function(E)
        if not E.ClickFrmX then return end
        local wx, wy = E:FramePosToWorldPos(E.ClickFrmX, E.ClickFrmY)
        local zone, zx, zy
        if wx then zone, zx, zy = E:ZoneAtWorld(wx, wy) end
        local W = AzerothAtlas.Modules.Map.Waypoints
        if zone and W then
            W:Add(zone, zx / 100, zy / 100, { title = "Map waypoint", crazy = false, from = "map" })
        end
    end)
    menu.clearGotoRow = row("Clear goto", function(E) E:ClearGoto() end)
    -- Rare spawns on / off (the map Filter menu's "Rare Spawns").
    menu.rareRow = row("Rare spawns", function()
        local FilterMenu = AzerothAtlas.Modules.Map.FilterMenu
        if FilterMenu and FilterMenu.SetFilterOn then
            FilterMenu.SetFilterOn("Rares", not FilterMenu.IsFilterOn("Rares"))
        end
    end)

    -- A thin divider, then the three columns.
    y = y - 4
    local line = menu:CreateTexture(nil, "ARTWORK")
    line:SetColorTexture(1, 1, 1, 0.15)
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", menu, "TOPLEFT", PAD, y)
    line:SetPoint("TOPRIGHT", menu, "TOPRIGHT", -PAD, y)
    y = y - 6

    local heads = { "Map layers", "Icons", "Gathering" }
    local colY = {}
    for col = 1, #heads do
        local x = PAD + (col - 1) * COL_W
        local h = menu:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        h:SetPoint("TOPLEFT", menu, "TOPLEFT", x + 4, y)
        h:SetText(heads[col])
        colY[col] = y - HEADER_H
    end
    menu.sliders = {}
    menu.gatherRows = {}
    local lastGroup
    for _, def in ipairs(MapContextMenu.SLIDERS) do
        local col = def.col
        local x = PAD + (col - 1) * COL_W
        -- Each gathering group: its on / off row, then its sliders.
        if def.gather and def.gather ~= lastGroup then
            lastGroup = def.gather
            local g = MapContextMenu.GatherGroup(def)
            if g then
                menu.gatherRows[#menu.gatherRows + 1] = createGroupRow(menu, g, x, colY[col])
                colY[col] = colY[col] - (ROW_H + ROW_GAP)
            end
        end
        menu.sliders[#menu.sliders + 1] = createSlider(menu, def, x, colY[col])
        colY[col] = colY[col] - SLIDER_H
    end
    local bottom = math.min(unpack(colY))
    menu:SetSize(PAD * 2 + COL_W * #heads, -bottom + 8)

    -- Dismiss on an outside click by polling, never with a full-screen
    -- click-catcher: a mouse-enabled frame over UIParent sits above
    -- Blizzard's protected action bars and gets the addon blocked ("only
    -- available to the Blizzard UI"). Use the frame's :IsMouseOver(); the
    -- global MouseIsOver() doesn't exist on this client.
    menu:SetScript("OnUpdate", function(self)
        if not self:IsShown() then return end
        if (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton"))
            and not self:IsMouseOver() then
            MapContextMenu:Close()
        end
    end)

    return menu
end

function MapContextMenu:Open()
    local m = create()
    local FilterMenu = AzerothAtlas.Modules.Map.FilterMenu
    local on = not FilterMenu or FilterMenu.IsFilterOn("Rares")
    m.rareRow.label:SetText(on and "Rare spawns: |cff40ff40shown|r (click to hide)" or "Rare spawns: |cffff6060hidden|r (click to show)")

    for _, row in ipairs(m.gatherRows) do row.refresh() end
    for _, slider in ipairs(m.sliders) do
        local v = MapContextMenu.SliderValue(slider.def)
        slider.refreshing = true
        slider:SetValue(v)
        slider.refreshing = false
        slider.valueText:SetText(pct(v))
    end

    -- Down and right from the cursor, or up / left when that would run
    -- off the screen.
    local scale = UIParent:GetEffectiveScale()
    local x, y = GetCursorPosition()
    x, y = x / scale, y / scale
    local w, h = m:GetWidth(), m:GetHeight()
    local up = y - h < 0
    local left = x + w > UIParent:GetWidth()
    local point = (up and "BOTTOM" or "TOP") .. (left and "RIGHT" or "LEFT")
    m:ClearAllPoints()
    m:SetPoint(point, UIParent, "BOTTOMLEFT", x, y)

    m:Show()
end

function MapContextMenu:Close()
    if not menu then return end
    menu:Hide()
end

function MapContextMenu:IsShown()
    return menu ~= nil and menu:IsShown()
end

-- Saved values onto the engine once the saved settings are in.
AzerothAtlas.Core.EventBus:Subscribe("AZEROTHATLAS_ENABLE", function()
    MapContextMenu.ApplyAll()
end)
