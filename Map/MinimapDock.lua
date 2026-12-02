-- Azeroth Atlas | Map / MinimapDock
-- The icon bar: collects the buttons other addons and Blizzard put on the
-- minimap (clock, calendar, mail, LibDBIcon launchers, queue status...) and
-- lines them up in a row or column beside our window. With Blizzard's
-- minimap hidden (NativeMinimapHide.lua) this is the only way to reach them.
--
-- Ported from Carbonite's Nx.Map.Dock (MapEngine.lua, "MINIMAP BUTTON
-- DOCK"), simplified:
--   - a plain background-less frame, not an Nx.Window: just the icons and
--     a small drag handle; position saved in profile.DockPosition
--   - one line (row or column, profile.DockOrientation), never a grid
--   - an AceTimer repeat instead of Carbonite's tick counter
--   - Carbonite's continuous Minimap:GetChildren() scan is folded into
--     ScanChildren()

local AzerothAtlas = _G.AzerothAtlas

local MinimapDock = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.MinimapDock or {}
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}
AzerothAtlas.Modules.Map.MinimapDock = MinimapDock

-- Carbonite's mmOwnerNames, minus its own launcher button, ordered so the
-- clock, calendar and mail land first, right after the drag handle.
-- Layout() skips anything not shown (the mail icon only shows with mail),
-- so the bar shrinks and grows with no gaps.
local KNOWN_NAMES = {
    "GameTimeFrame", "TimeManagerClockButton", "MiniMapMailFrame",
    "MiniMapWorldMapButton", "MiniMapTracking", "MiniMapVoiceChatFrame",
    "QueueStatusMinimapButton", "MiniMapInstanceDifficulty",
    "GarrisonLandingPageMinimapButton", "MiniMapLFGFrame",
}

-- Never docked. Carbonite's exclude list plus its AddonMinimapNames:
-- gathering and quest addons' map pins, which their addon re-anchors to
-- Minimap every frame; docking them makes them flash between the map and
-- the bar (seen with GatherMate2). MinimapZoomIn/Out are Blizzard's zoom
-- buttons, which look exactly like an addon launcher.
local EXCLUDE_NAME_PATTERNS = {
    "HandyNotesPin", "QuestieFrame", "GatherNote", "GatherMatePin",
    "MobMapMinimapDot_", "CartographerNotesPOI", "RecipeRadarMinimapIcon",
    "NauticusMiniIcon", "ZGVMarkerMini",
    "MinimapZoomIn", "MinimapZoomOut",
}

local ICON_SPACING = 30
local BASE_X = 15
local BASE_Y = 15
local HANDLE_SIZE = 16

-- A usable minimap button? In battlegrounds the game keeps some of its
-- frames forbidden to addons; even asking one its type throws, which once
-- stopped the map window from building. Forbidden frames are skipped, and
-- the type check can't throw.
local function isButton(f)
    if f.IsForbidden and f:IsForbidden() then return false end
    local ok, yes = pcall(f.IsObjectType, f, "Button")
    return ok and yes
end

local function isExcluded(f)
    local name = f:GetName()
    if not name then return false end
    for _, pat in ipairs(EXCLUDE_NAME_PATTERNS) do
        if name:find(pat, 1, true) then return true end
    end
    return false
end

-- Carbonite's SetChildLevels: a button's own children (icon, cooldown
-- swipe, count text) at the button's frame level.
local function setChildLevels(frm, lvl)
    for _, child in ipairs({ frm:GetChildren() }) do
        child:SetFrameLevel(lvl)
        if child:GetNumChildren() > 0 then
            setChildLevels(child, lvl + 1)
        end
    end
end

function MinimapDock:Create()
    if self.Win then return end

    local f = CreateFrame("Frame", "AzerothAtlasDock", UIParent)
    -- Docked Blizzard buttons still call their parent's methods. The mail icon
    -- calls self:GetParent():Layout() on every mail update
    -- (MiniMapMailFrameMixin:OnEvent), so the bar must have a Layout(). It lays
    -- the bar out again on the next frame, outside Blizzard's handler.
    local layoutQueued = false
    f.Layout = function()
        if layoutQueued or not (C_Timer and C_Timer.After) then return end
        layoutQueued = true
        C_Timer.After(0, function()
            layoutQueued = false
            MinimapDock:Layout()
        end)
    end
    f:SetSize(HANDLE_SIZE, HANDLE_SIZE)
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:SetFrameStrata("MEDIUM")

    local saved = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.DockPosition
    if saved and saved.point then
        f:SetPoint(saved.point, UIParent, saved.relPoint or saved.point, saved.x, saved.y)
    else
        -- Default spot, roughly Carbonite's: 45 px in from the right, near the top.
        f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -45, -60)
    end

    -- The drag handle at the bar's leading edge (left of a row, top of a
    -- column): the bar's only clickable part of its own. Blizzard's window-drag
    -- cursor icon.
    local handle = CreateFrame("Button", nil, f)
    handle:SetSize(HANDLE_SIZE, HANDLE_SIZE)
    handle:SetPoint("CENTER", f, "TOPLEFT", BASE_X, -BASE_Y)
    local tex = handle:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints(handle)
    tex:SetTexture("Interface\\Cursor\\UI-Cursor-Move")
    handle:SetHighlightTexture("Interface\\Cursor\\UI-Cursor-Move")
    handle:GetHighlightTexture():SetBlendMode("ADD")
    handle:EnableMouse(true)
    handle:RegisterForDrag("LeftButton")
    handle:SetScript("OnDragStart", function() f:StartMoving() end)
    handle:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        AzerothAtlas.db.profile.DockPosition = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    self.Handle = handle

    self.Win = f

    self.OwnedFrms = {}
    self.Frms = {}

    self:CreateMailIcon()
    self:Scan()

    -- Real source's own 3-second delay before the one-time full sweep
    -- (MapEngine.lua:15962) - gives slower-loading addons' minimap
    -- buttons a chance to exist first.
    AzerothAtlas:ScheduleTimer(function() self:Scan() end, 3)

    -- Real source's continuous mm:GetChildren() scan + grid layout are
    -- two separate throttled passes (MapEngine.lua:3803-3907 vs.
    -- :16090-16238); one repeating timer covers both here.
    self.UpdateTicker = AzerothAtlas:ScheduleRepeatingTimer(function()
        self:CreateMailIcon()
        self:ScanChildren()
        self:Layout()
    end, 1)
end

-- The mail icon. On this client the mail button is
-- MinimapCluster.IndicatorFrame.MailFrame, not the old global
-- MiniMapMailFrame. The native button is docked as it is, keeping its own
-- hover and tooltip; only two things are replaced:
--   - its picture: its texture is a numeric FileDataID that draws nothing
--     here. Don't touch the native button's own regions (doing so broke
--     it); a texture of ours is laid on top with SetAllPoints, without
--     EnableMouse, so the tooltip still works.
--   - its show/hide: driven by HasNewMail() every tick, as Carbonite's
--     MailboxNotice does, not by Blizzard's own state.
-- Safe to call every tick: the frame can be created late, so this retries
-- until it exists.
function MinimapDock:CreateMailIcon()
    if self.MailIcon then
        self:RefreshMailIcon()
        return
    end

    local cluster = _G.MinimapCluster
    local native = cluster and cluster.IndicatorFrame and cluster.IndicatorFrame.MailFrame
    if not native then return end

    -- The envelope from Titan Panel's mail plugin: Gfx/Map/IconMail.blp is a
    -- copy of TitanPost's artwork/Mail.blp (Titan Panel Development Team), so
    -- Titan needn't be installed. (Interface\Minimap\MiniMap-MailIcon doesn't
    -- exist on this client.)
    local overlay = native:CreateTexture(nil, "OVERLAY")
    overlay:SetAllPoints(native)
    overlay:SetTexture("Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconMail")

    self.MailIcon = native
    table.insert(self.Frms, native)
    self:RefreshMailIcon()
end

function MinimapDock:RefreshMailIcon()
    local f = self.MailIcon
    if not f then return end
    if _G.HasNewMail and _G.HasNewMail() then
        f:Show()
    else
        f:Hide()
    end
end

-- The known names (clock, calendar, mail) can be created late by
-- Blizzard's own code, so this is retried every tick until each resolves;
-- the owned[] guard makes it a no-op after that.
function MinimapDock:ScanKnownNames()
    local owned = self.OwnedFrms
    for _, name in ipairs(KNOWN_NAMES) do
        local f = _G[name]
        if f and not owned[f] then
            owned[f] = true
            table.insert(self.Frms, f)
        end
    end
end

-- Carbonite's MinimapOwnInit sweep: known global names, then every frame
-- anchored to Minimap with SetPoint but parented elsewhere. Only Buttons
-- are taken: MinimapBackdrop and similar furniture are anchored the same
-- way and would otherwise end up in the bar.
function MinimapDock:Scan()
    local mm = _G["Minimap"]
    if not mm then return end

    self:ScanKnownNames()

    local owned = self.OwnedFrms
    local mapFrm = AzerothAtlas.Modules.Map.MinimapEngine and AzerothAtlas.Modules.Map.MinimapEngine.Frm
    local winFrm = self.Win

    local f = EnumerateFrames()
    while f do
        if f ~= mm and not owned[f] and isButton(f) then
            local ok, pt, relTo = pcall(f.GetPoint, f)
            if ok and relTo == mm then
                local parent = f:GetParent()
                if parent ~= mm and parent ~= mapFrm and parent ~= winFrm and not isExcluded(f) then
                    owned[f] = true
                    table.insert(self.Frms, f)
                end
            end
        end
        f = EnumerateFrames(f)
    end
end

-- Buttons parented straight to Minimap after Scan() ran (late-loading
-- addons): Carbonite's continuous MinimapDetachFrms pass. Cheap (direct
-- children only), so it runs every tick of the timer. Applies the exclude
-- list too: gathering pins are direct children of Minimap.
function MinimapDock:ScanChildren()
    self:ScanKnownNames()

    local mm = _G["Minimap"]
    if not mm then return end

    local owned = self.OwnedFrms

    -- Buttons only, as in Scan().
    for _, child in ipairs({ mm:GetChildren() }) do
        if isButton(child) and child:IsShown() and not owned[child] and not isExcluded(child) then
            owned[child] = true
            table.insert(self.Frms, child)
        end
    end
end

-- Lays the bar out (Carbonite's MinimapDetachFrms math: each icon scaled
-- to 32 px, CENTER/TOPLEFT anchoring) in a single line that grows in one
-- direction. Slot 0 is the drag handle; icons start at slot 1. The bar's
-- frame isn't resized; children draw past its bounds.
function MinimapDock:IsVertical()
    return AzerothAtlas.db and AzerothAtlas.db.profile
        and AzerothAtlas.db.profile.DockOrientation == "Column"
end

function MinimapDock:Layout()
    local win = self.Win
    if not win then return end

    local butLvl = win:GetFrameLevel() + 1
    local strata = win:GetFrameStrata()
    local vertical = self:IsVertical()

    local n = 1

    -- IsShown(), not IsVisible() as in Carbonite. The clock, calendar and mail
    -- are children of MinimapCluster, which NativeMinimapHide hides: they're
    -- shown but not visible, and gating on IsVisible() would never dock them.
    for _, f in ipairs(self.Frms) do
        if f:IsShown() then
            -- A button whose width isn't resolved yet docks at 32 px (the minimap
            -- button standard) instead of waiting; Carbonite's Show() nudge for this
            -- could wait forever.
            local w = f:GetWidth()
            if not w or w <= 0 then w = 32 end

            local sc = 32 / math.max(w, 32)
            local x = vertical and BASE_X or (BASE_X + n * ICON_SPACING)
            local y = vertical and (BASE_Y + n * ICON_SPACING) or BASE_Y

            f:SetParent(win)
            f:ClearAllPoints()
            f:SetPoint("CENTER", win, "TOPLEFT", x / sc, -y / sc)
            f:SetScale(sc)
            f:SetFrameStrata(strata)
            f:SetFrameLevel(butLvl)
            setChildLevels(f, butLvl + 1)

            n = n + 1
        end
    end
end
