-- Azeroth Atlas | Map / FilterMenu
-- The map's icon filters: one checkbox per icon category (gathering
-- nodes, treasure, service NPCs, entrances, transitions, quest pins,
-- rares...). FILTERS is the one list; Settings > Map shows it, and the big
-- map's toolbar opens it as a dropdown (Open). Plain Blizzard frames like
-- MapContextMenu.lua, not UIDropDownMenu or Carbonite's Nx.Menu.
--
-- Saved as AzerothAtlas.db.profile.MapFilters[key]: nil means on (or the
-- row's `default`), so a new filter needs no migration. Toggling a row
-- calls MinimapEngine's matching Refresh*/Update* pair straight away
-- (the three gathering rows share RefreshGatherIcons; service kinds share
-- RefreshServiceIcons), so the change shows at once.

local AzerothAtlas = _G.AzerothAtlas
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}

local FilterMenu = {}
AzerothAtlas.Modules.Map.FilterMenu = FilterMenu

-- Order matches the user's own request order.
local FILTERS = {
    -- The three gathering groups (MinimapEngine.GATHER_GROUPS). "Gathering"
    -- keeps its old key: it was the herb, ore and fishing switch already.
    { key = "Gathering",       label = "Herbs, Ore & Fishing" },
    { key = "Treasure",        label = "Treasure" },
    { key = "GatherOther",     label = "Other Gathering" },
    -- Rare spawns (Map/RarePins.lua).
    { key = "Rares",           label = "Rare Spawns" },
    { key = "FlightMaster",    label = "Flight Masters" },
    { key = "Innkeeper",       label = "Innkeepers" },
    { key = "Mailbox",         label = "Mailboxes" },
    { key = "Auctioneer",      label = "Auctioneers" },
    { key = "Banker",          label = "Bankers" },
    { key = "DungeonEntrance", label = "Dungeon/Raid Entrances" },
    -- Caves and mines with a map of their own.
    { key = "Cave",            label = "Caves" },
    { key = "ZoneTransition",  label = "Zone Transitions" },
    { key = "Boat",            label = "Boats" },
    { key = "Zeppelin",        label = "Zeppelins" },
    -- Portals and trams have rows of their own (as Leatrix Maps), and a
    -- switch for the other faction's flight masters, boats, zeppelins,
    -- portals and trams: off unless turned on (default = false).
    { key = "Portal",          label = "Portals" },
    { key = "Tram",            label = "Trams" },
    { key = "OpposingFaction", label = "Other faction's travel", default = false },
    { key = "GuardFlag",       label = "Guard Directions" },
    { key = "SpiritHealer",    label = "Spirit Healers" },
    -- Questie, GatherMate2, HandyNotes... pins from Blizzard's map
    -- (Map/AddonPins.lua).
    { key = "AddonPins",       label = "Other addons' pins (big map)" },
    -- Your class's trainers, and every profession / riding / first aid /
    -- cooking / fishing one.
    { key = "ClassTrainer",      label = "Class Trainers" },
    { key = "ProfessionTrainer", label = "Profession Trainers" },
    -- The three quest pin roles (Quest/QuestPins.lua).
    { key = "QuestGiver",      label = "Quest Givers" },
    { key = "QuestObjective",  label = "Quest Objectives" },
    { key = "QuestTurnIn",     label = "Quest Turn-ins" },
}

local QUEST_FILTERS = { QuestGiver = true, QuestObjective = true, QuestTurnIn = true }

local ROW_HEIGHT = 22
-- Wide enough for "Dungeon/Raid Entrances".
local MENU_WIDTH = 190

local menu

-- A row's state when it was never changed: on, unless the row says
-- default = false.
local DEFAULT_OFF = {}
for _, f in ipairs(FILTERS) do
    if f.default == false then DEFAULT_OFF[f.key] = true end
end

local function IsFilterOn(key)
    local filters = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.MapFilters
    local v = filters and filters[key]
    if v == nil then return not DEFAULT_OFF[key] end
    return v ~= false
end

local function SetFilterOn(key, on)
    if not (AzerothAtlas.db and AzerothAtlas.db.profile) then return end
    AzerothAtlas.db.profile.MapFilters = AzerothAtlas.db.profile.MapFilters or {}
    AzerothAtlas.db.profile.MapFilters[key] = on

    local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine
    -- .Frm: Settings > Map can change a filter before the map window
    -- has ever been opened, when there are no icon pools yet - the
    -- first open reads the saved filters anyway.
    if not MinimapEngine or not MinimapEngine.Frm then return end
    if key == "Rares" then
        MinimapEngine:RefreshRareIcons()
        MinimapEngine:UpdateRareIcons()
    elseif key == "Gathering" or key == "Treasure" or key == "GatherOther" then
        MinimapEngine:RefreshGatherIcons()
        MinimapEngine:UpdateGatherIcons()
    elseif QUEST_FILTERS[key] then
        MinimapEngine:RefreshQuestIcons()
        MinimapEngine:UpdateQuestIcons()
    else
        MinimapEngine:RefreshServiceIcons()
        MinimapEngine:UpdateServiceIcons()
    end
end

-- Settings > Map reads the rows from here, so the list and its refresh
-- behaviour stay in one place.
FilterMenu.FILTERS = FILTERS
FilterMenu.IsFilterOn = IsFilterOn
FilterMenu.SetFilterOn = SetFilterOn

local function create()
    if menu then return menu end

    local height = 16 + #FILTERS * ROW_HEIGHT
    menu = CreateFrame("Frame", "AzerothAtlasFilterMenu", UIParent, "BackdropTemplate")
    menu:SetSize(MENU_WIDTH, height)
    menu:SetFrameStrata("TOOLTIP")
    menu:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    menu:SetBackdropColor(0, 0, 0, 0.9)
    menu:Hide()

    menu.rows = {}
    for i, f in ipairs(FILTERS) do
        local y = -10 - (i - 1) * ROW_HEIGHT

        -- Same stock Blizzard checkbox textures MinimapWindow.lua's
        -- own AutoFollow checkbox already uses - an established
        -- convention in this project, not a new asset.
        local cb = CreateFrame("CheckButton", nil, menu)
        cb:SetSize(14, 14)
        cb:SetPoint("TOPLEFT", menu, "TOPLEFT", 10, y)
        cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
        cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
        cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
        cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")

        local label = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        label:SetPoint("LEFT", cb, "RIGHT", 6, 0)
        label:SetText(f.label)

        local key = f.key
        cb:SetScript("OnClick", function(btn)
            SetFilterOn(key, btn:GetChecked() and true or false)
        end)

        menu.rows[key] = cb
    end

    -- Same outside-click dismiss pattern as MapContextMenu.lua (no
    -- intercepting frame - see that file's own header comment for why
    -- a full-screen clickable overlay tripped a taint warning there).
    menu:SetScript("OnUpdate", function(self)
        if not self:IsShown() then return end
        if (IsMouseButtonDown("LeftButton") or IsMouseButtonDown("RightButton"))
            and not self:IsMouseOver() then
            FilterMenu:Close()
        end
    end)

    return menu
end

-- leftAlign: open down and to the right of the anchor (the big map's
-- toolbar button sits at the map's left edge).
function FilterMenu:Open(anchorFrame, leftAlign)
    local m = create()

    for _, f in ipairs(FILTERS) do
        m.rows[f.key]:SetChecked(IsFilterOn(f.key))
    end

    m:ClearAllPoints()
    if leftAlign then
        m:SetPoint("TOPLEFT", anchorFrame, "BOTTOMLEFT", 0, -4)
    else
        m:SetPoint("TOPRIGHT", anchorFrame, "BOTTOMRIGHT", 0, -4)
    end
    m:Show()
end

function FilterMenu:Close()
    if not menu then return end
    menu:Hide()
end

function FilterMenu:IsShown()
    return menu ~= nil and menu:IsShown()
end

function FilterMenu:Toggle(anchorFrame, leftAlign)
    if self:IsShown() then
        self:Close()
    else
        self:Open(anchorFrame, leftAlign)
    end
end
