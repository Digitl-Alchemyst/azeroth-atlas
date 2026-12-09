-- Azeroth Atlas | Map / MinimapWindow
-- The map window: builds it (an Nx.Window from UI/Window.lua) around
-- MinimapEngine's content frame and drives the engine's tick. Title-bar
-- controls (Center, Follow, settings gear), zoom buttons, speed readout,
-- dungeon level bar, M and L keys, and the strata stack that keeps the map
-- above other addons. Also owns the module's saved settings and applies
-- "Hide Blizzard minimap" at login.

local AzerothAtlas = _G.AzerothAtlas
local Module = AzerothAtlas.Core.Module

-- Core/SavedVariables.lua's bind() copies dbDefaults.profile's keys onto
-- the root db.profile, then makes this module's self:DB().profile from
-- db.profile.MinimapWindow. So this module's own fields must be nested
-- under its name. The sibling `Map` entry seeds the root db.profile.Map,
-- which the ported Nx.Window code reads (Nx.db.profile.Map.Compatibility,
-- Carbonite's combat-lockdown flag).
local MinimapWindow = Module:New("MinimapWindow", {
    defaults = {
        profile = {
            MinimapWindow = {
                NativeMinimapHidden = true,
                AutoFollow = true,
                -- M / L key overrides (ApplyKeys) and Carbonite's auto-scale
                -- (MinimapEngine:AutoScaleTarget).
                OverrideMLKeys = true,
                -- Big map (Map/BigMap.lua).
                BlizzardBigMap = true,
                BigMapCoords = true,
                BigMapZoneLevels = true,
                AutoScale = true,
                AutoScaleMin = 0.05,
                AutoScaleMax = 4,
            },
            Map = {
                Compatibility = true,
            },
        },
    },
})

-- Self-register alongside the rest of the Map module family (same
-- pattern as ZoomController.lua/NativeMinimapHide.lua/etc.).
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}
AzerothAtlas.Modules.Map.MinimapWindow = MinimapWindow

-- The map draws above other addons' frames: DIALOG beats the MEDIUM/HIGH
-- strata of action bars, raid frames and unit frames. FULLSCREEN is the
-- overlay tier for the map's own chrome and player marker. Popups that
-- must open over the map (Settings, the quest list, menus) use
-- FULLSCREEN_DIALOG or TOOLTIP.
local MAP_STRATA = "DIALOG"
local OVERLAY_STRATA = "FULLSCREEN"
MinimapWindow.MAP_STRATA = MAP_STRATA
MinimapWindow.OVERLAY_STRATA = OVERLAY_STRATA

function MinimapWindow:OnEnable()
    -- Module enable runs on ADDON_LOADED, but saved settings are only bound at
    -- PLAYER_LOGIN (AZEROTHATLAS_INITIALIZE). Before that, self:DB() returns
    -- defaults only, so applying the hide setting then would ignore what's
    -- saved. Poll until the real saved view exists.
    local function applyNativeHiddenOnceReady()
        if not AzerothAtlas.Core.SavedVariables:GetModuleDB(self:GetName()) then
            AzerothAtlas:ScheduleTimer(applyNativeHiddenOnceReady, 0.1)
            return
        end
        local NativeMinimapHide = AzerothAtlas.Modules.Map.NativeMinimapHide
        if NativeMinimapHide then
            NativeMinimapHide:SetNativeHidden(self:DB().profile.NativeMinimapHidden == true)
        end

        self:ApplyKeys()

        -- Reopen the window if it was open last session (UI/Window.lua saves
        -- SaveData["Hide"] in profile.WindowLayouts). Nothing saved yet means a
        -- first login: don't open a window the player never asked for.
        local layouts = AzerothAtlas.db and AzerothAtlas.db.profile
            and AzerothAtlas.db.profile.WindowLayouts
        local saved = layouts and layouts["AzerothAtlasMinimapWindow"]
        if saved and not saved["Hide"] then
            self:Open()
        end
    end
    applyNativeHiddenOnceReady()

    AzerothAtlas.Core.SlashCommands:Register("minimap", function(rest)
        rest = (rest or ""):lower()
        local NativeMinimapHide_ = AzerothAtlas.Modules.Map.NativeMinimapHide
        if not NativeMinimapHide_ then return end
        -- Saves the choice, not just applies it, so it survives to the next login
        -- and matches the Settings checkbox.
        if rest == "hide" then
            self:DB().profile.NativeMinimapHidden = true
            NativeMinimapHide_:SetNativeHidden(true)
        elseif rest == "show" then
            self:DB().profile.NativeMinimapHidden = false
            NativeMinimapHide_:SetNativeHidden(false)
        else
            self.log:info("usage: /aatlas minimap hide|show")
            return
        end
        -- Keep the Settings window's checkbox in sync if it's open -
        -- it only reads get() once, at creation, otherwise (see that
        -- file's own `checkboxes` comment).
        local SettingsWindow = AzerothAtlas.Modules.Settings and AzerothAtlas.Modules.Settings.SettingsWindow
        if SettingsWindow and SettingsWindow.Refresh then SettingsWindow:Refresh() end
    end, "hide|show the native Blizzard minimap")

    AzerothAtlas.Core.SlashCommands:Register("showmap", function()
        self:Open()
    end, "open the (placeholder) minimap window")
end

-- Opens the map window (a one-way open: it closes with its own X). The
-- window never touches Blizzard's minimap; that's the saved "Hide
-- Blizzard minimap" preference alone.

function MinimapWindow:Open()

    local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine

    if self.Win then
        self.Win:Show(true)
        return
    end

    local Nx = AzerothAtlas

    -- (name, minResizeW, minResizeH, secure, titleLines, borderType, hide, noButs)
    -- secure = false: no protected children, so Window's combat mouse-down
    -- guard never applies.
    local win = Nx.Window:Create("AzerothAtlasMinimapWindow", 120, 120, false, 1)
    self.Win = win
    -- Pinned above other addons (see MAP_STRATA) - set before the first
    -- SetLayoutMode below so the saved layout's own layer never applies.
    win.ForceStrata = MAP_STRATA
    win.OnStrataChanged = function() self:SyncStrata() end

    -- Default position and size for the normal layout mode. Negative
    -- fractions are Window:SetLayoutMode's "% of screen" convention: just
    -- above the action bars, left of centre.
    win:InitLayoutData(nil, -0.43, -0.81, 220, 220, 2, nil)
    win:SetLayoutMode(1)

    win:CreateButtons(true, true, false)    -- closer + maxer, no miner
    win:SetTitle("Azeroth Atlas")

    -- Settings gear: one slot left of the maximise button, the same anchor
    -- math CreateButtons uses for Close/Max. A plain icon button (Carbonite's
    -- window had no settings button).
    local settingsBut = CreateFrame("Button", nil, win.Frm)
    settingsBut:SetSize(12, 12)
    settingsBut:SetPoint("TOPRIGHT", win.Frm, "TOPRIGHT",
        win.BorderW - 26.5 - 20, win.Sizeable and -win.BorderH or -3)
    settingsBut:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    settingsBut:SetPushedTexture("Interface\\Buttons\\UI-OptionsButton")
    settingsBut:GetPushedTexture():SetVertexColor(0.7, 0.7, 0.7)
    settingsBut:SetHighlightTexture("Interface\\Buttons\\UI-OptionsButton")
    settingsBut:GetHighlightTexture():SetBlendMode("ADD")
    settingsBut:SetScript("OnClick", function()
        local SettingsWindow = AzerothAtlas.Modules.Settings and AzerothAtlas.Modules.Settings.SettingsWindow
        if SettingsWindow then SettingsWindow:Open() end
    end)
    self.SettingsBut = settingsBut

    -- Header checkboxes, right to left, no labels (hover tooltips):
    --   Center (next to the gear): saved as AutoFollow. Keeps the player in
    --     the middle of the map; off, a manual pan stays where you left it.
    --   Follow (left of Center): saved as AutoScale. Carbonite's auto-scale:
    --     with a goto, corpse or routed quest, zooms so both the player and
    --     that point stay in view.
    -- The saved names are older than these labels; kept so saved settings
    -- carry over.
    local function makeHeaderCB(anchor, field, title, text)
        local cb = CreateFrame("CheckButton", nil, win.Frm)
        cb:SetSize(14, 14)
        cb:SetPoint("RIGHT", anchor, "LEFT", -6, 0)
        cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
        cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
        cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
        cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
        cb:SetChecked(self:DB().profile[field] ~= false)
        cb:SetScript("OnClick", function(b)
            self:DB().profile[field] = b:GetChecked() and true or false
            local SettingsWindow = AzerothAtlas.Modules.Settings and AzerothAtlas.Modules.Settings.SettingsWindow
            if SettingsWindow and SettingsWindow.Refresh then SettingsWindow:Refresh() end
        end)
        cb:SetScript("OnEnter", function(b)
            GameTooltip:SetOwner(b, "ANCHOR_LEFT")
            GameTooltip:SetText(title)
            GameTooltip:AddLine(text, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        cb:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return cb
    end

    local centerCB = makeHeaderCB(settingsBut, "AutoFollow", "Center",
        "Keeps you in the middle of the map at any zoom or window size. "
        .. "Uncheck to pan freely without the map snapping back to you.")
    self.CenterCB = centerCB

    local followCB = makeHeaderCB(centerCB, "AutoScale", "Follow",
        "With a goto, corpse or quest route active, zooms the map in and out so "
        .. "both you and that point stay in the frame. Picks the goto first, then "
        .. "your corpse, then the quest.")
    self.FollowCB = followCB

    -- Stop the title text just left of the leftmost control.
    local titleFS = win.TitleFStr and win.TitleFStr[1]
    if titleFS then
        local _, _, _, _, ty = titleFS:GetPoint(1)
        titleFS:ClearAllPoints()
        titleFS:SetPoint("TOPLEFT", win.Frm, "TOPLEFT", win.BorderW, ty or -win.BorderH)
        titleFS:SetPoint("RIGHT", followCB, "LEFT", -6, 0)
        titleFS:SetWordWrap(false)
    end

    -- Zoom buttons: +/- two scroll steps (MiniMap:ZoomIn/ZoomOut's delta).
    -- Flat 16x16, black at 50% with a centred label, bottom right.
    local ZoomController = AzerothAtlas.Modules.Map.ZoomController

    local function makeZoomButton(label)
        local b = CreateFrame("Button", nil, win.Frm)
        b:SetSize(16, 16)

        local bg = b:CreateTexture(nil, "BACKGROUND")
        bg:SetAllPoints()
        bg:SetColorTexture(0, 0, 0, 0.5)

        local text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        text:SetPoint("CENTER")
        text:SetText(label)

        return b
    end

    local zoomIn = makeZoomButton("+")
    zoomIn:SetPoint("BOTTOMRIGHT", win.Frm, "BOTTOMRIGHT", -6, 4)
    zoomIn:SetScript("OnClick", function() ZoomController:ScrollSteps(2) end)

    local zoomOut = makeZoomButton("-")
    zoomOut:SetPoint("RIGHT", zoomIn, "LEFT", -2, 0)
    zoomOut:SetScript("OnClick", function() ZoomController:ScrollSteps(-2) end)

    -- The content frame: the clip area the engine's tile and icon frames are
    -- parented to and positioned against. Give it no background texture: it
    -- would cover the tiles. win.Frm's own backdrop shows where tiles don't.
    local content = CreateFrame("Frame", nil, win.Frm)
    win:Attach(content)
    self.Content = content

    -- Chrome must stay above the map. Frame level is compared across a whole
    -- strata, not just among siblings, so the engine's full-window layers
    -- (levels +1 to +6 and up) could cover these buttons; hence the big margin
    -- in CHROME_LEVEL_OFFSET.
    --
    -- Strata: the window is pinned to MAP_STRATA ("DIALOG") so other addons'
    -- MEDIUM/HIGH frames can't show through. Chrome and the player marker go
    -- one tier higher (OVERLAY_STRATA, "FULLSCREEN"), the tier the live-blip
    -- radar reaches, and win there on level. SyncStrata re-applies all of this
    -- every tick, because changing a parent's strata drags its children along.
    self.Chrome = { zoomIn, zoomOut, settingsBut, self.CenterCB, self.FollowCB }

    -- Movement speed, bottom-left corner; text set by MinimapEngine:Update.
    local speedFrm = CreateFrame("Frame", nil, win.Frm)
    speedFrm:SetSize(110, 16)
    speedFrm:SetPoint("BOTTOMLEFT", win.Frm, "BOTTOMLEFT", 8, 4)
    local speedBg = speedFrm:CreateTexture(nil, "BACKGROUND")
    speedBg:SetAllPoints()
    speedBg:SetColorTexture(0, 0, 0, 0.5)
    local speedText = speedFrm:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    speedText:SetPoint("LEFT", 4, 0)
    speedText:SetJustifyH("LEFT")
    speedText:SetTextColor(0.85, 0.85, 0.85)
    self.SpeedFrm, self.SpeedText = speedFrm, speedText
    self.Chrome[#self.Chrome + 1] = speedFrm

    -- Dungeon level bar: top-centre of the map inside a dungeon
    -- (UpdateLevelBar). Arrows flip through the floors; clicking the name
    -- goes back to your own.
    local levelBar = CreateFrame("Frame", nil, win.Frm)
    levelBar:SetSize(240, 20)
    levelBar:SetPoint("TOP", win.Frm, "TOP", 0, -((win.TopH or 20) + 4))
    local levelBg = levelBar:CreateTexture(nil, "BACKGROUND")
    levelBg:SetAllPoints()
    levelBg:SetColorTexture(0, 0, 0, 0.6)
    local function arrow(dir, point, x)
        local b = CreateFrame("Button", nil, levelBar)
        b:SetSize(20, 20)
        b:SetPoint(point, x, 0)
        local base = "Interface\\Buttons\\UI-SpellbookIcon-" .. (dir < 0 and "Prev" or "Next") .. "Page-"
        b:SetNormalTexture(base .. "Up")
        b:SetPushedTexture(base .. "Down")
        b:SetDisabledTexture(base .. "Disabled")
        b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
        b:SetScript("OnClick", function() MinimapEngine:StepViewFloor(dir) end)
        b:SetScript("OnEnter", function(btn)
            GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
            GameTooltip:SetText(dir < 0 and "Previous level" or "Next level")
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        return b
    end
    local prevBut = arrow(-1, "LEFT", 0)
    local nextBut = arrow(1, "RIGHT", 0)
    local nameBut = CreateFrame("Button", nil, levelBar)
    nameBut:SetPoint("LEFT", prevBut, "RIGHT", 2, 0)
    nameBut:SetPoint("RIGHT", nextBut, "LEFT", -2, 0)
    nameBut:SetHeight(20)
    local levelText = nameBut:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    levelText:SetAllPoints()
    levelText:SetWordWrap(false)
    nameBut:SetScript("OnClick", function() MinimapEngine:SetViewFloor(nil) end)
    nameBut:SetScript("OnEnter", function(btn)
        GameTooltip:SetOwner(btn, "ANCHOR_BOTTOM")
        GameTooltip:SetText("Dungeon level")
        GameTooltip:AddLine("Arrows: look at the other levels. Click here: back to the level you're on.",
            1, 1, 1, true)
        GameTooltip:Show()
    end)
    nameBut:SetScript("OnLeave", function() GameTooltip:Hide() end)
    levelBar:Hide()
    self.LevelBar, self.LevelText = levelBar, levelText
    self.LevelPrev, self.LevelNext = prevBut, nextBut
    self.Chrome[#self.Chrome + 1] = levelBar

    MinimapEngine:TakeOwnership(win, content)

    -- Update() runs from the content frame's OnUpdate, as Carbonite's map
    -- does: real per-frame `elapsed`, and it stops by itself while hidden. The
    -- engine's own throttle caps the work at ~20 a second. Set once, here (the
    -- reopen path returns earlier). Hooked up before the dock below, so a dock
    -- error can't leave the map without its tick.
    content:SetScript("OnUpdate", function(_, elapsed)
        MinimapEngine:Update(elapsed)
    end)

    -- Real source creates its button dock right alongside the map
    -- window itself, same first-open-only lifecycle (MapEngine.lua
    -- :456-457, `self.Maps[1] = self:Create(1); self.Dock:Create()`).
    local MinimapDock = AzerothAtlas.Modules.Map.MinimapDock
    if MinimapDock then
        local ok, err = pcall(MinimapDock.Create, MinimapDock)
        if not ok then
            AzerothAtlas.Core.Logger:Get("Map"):error("minimap dock failed: %s", tostring(err))
        end
    end

    -- The big map's toolbar, coordinates, zone levels and frame (Map/BigMap.lua).
    local BigMap = AzerothAtlas.Modules.Map.BigMap
    if BigMap then
        BigMap:Attach(self, win, content)
        win.Frm:HookScript("OnHide", function() BigMap:OnMapHidden() end)
    end

    win:Show(true)
    win.Frm:SetFrameStrata(MAP_STRATA)
    self:SyncStrata()
end

-- SyncStrata re-applies the strata stack described in Open(): window at
-- MAP_STRATA, chrome and player marker at OVERLAY_STRATA. Cheap, and called
-- every engine tick, since setting a parent's strata resets its children's.
--
-- UpdateLevelBar: the dungeon level bar, "Level name  2/3". Shown only in a
-- dungeon (or cave group) with more than one level.
function MinimapWindow:UpdateLevelBar()
    local bar = self.LevelBar
    if not bar then return end
    local E = AzerothAtlas.Modules.Map.MinimapEngine
    if not E or not E.GetViewFloorIndex then return end
    local i = E:GetViewFloorIndex()
    local floors = E.DungeonFloors
    -- Outside a dungeon: the cave maps overlapping where you stand
    -- (MinimapEngine:UpdateCaveMap), e.g. Maraudon's two sides.
    local caves = not i and E.CaveList
    if caves and #caves >= 2 and E.CaveShown then
        floors, i = {}, 1
        for n, r in ipairs(caves) do
            floors[n] = { name = r.cave.floor or r.cave.name }
            if r == E.CaveShown then i = n end
        end
    end
    -- Lower or Upper Blackrock Spire (MinimapEngine WING_SPLIT): only the
    -- levels of the wing on show, counted from its first.
    local lo, hi = 1, floors and #floors or 0
    if i and not caves and E.FloorWing then
        local _, a, b = E:FloorWing(i)
        if a then lo, hi = a, b end
    end
    if not i or not floors or hi - lo < 1 then
        if bar:IsShown() then bar:Hide() end
        return
    end
    -- On the big map it sits at the end of its button row; otherwise centred
    -- at the top.
    local BigMap = AzerothAtlas.Modules.Map.BigMap
    local row = BigMap and BigMap.Bar
    local inRow = row and row:IsShown() and row:GetWidth() > 0 or false
    if inRow ~= self._LevelInRow then
        self._LevelInRow = inRow
        bar:ClearAllPoints()
        if inRow then
            bar:SetPoint("LEFT", row, "RIGHT", 6, 0)
        else
            bar:SetPoint("TOP", self.Win.Frm, "TOP", 0, -((self.Win.TopH or 20) + 4))
        end
    end
    local f = floors[i]
    local winfo = f.mapId and E.MapWorldInfo and E.MapWorldInfo[f.mapId]
    local name = (winfo and winfo.Name) or f.name or ("Level " .. i)
    local text = ("%s  |cffa0a0a0%d/%d|r"):format(name, i - lo + 1, hi - lo + 1)
    if text ~= self._LevelText then
        self._LevelText = text
        self.LevelText:SetText(text)
        self.LevelPrev:SetEnabled(i > lo)
        self.LevelNext:SetEnabled(i < hi)
    end
    if not bar:IsShown() then bar:Show() end
end

local CHROME_LEVEL_OFFSET = 50
function MinimapWindow:SyncStrata()
    local win = self.Win
    if not win or not win.Frm then return end
    local f = win.Frm
    if f:GetFrameStrata() ~= MAP_STRATA then f:SetFrameStrata(MAP_STRATA) end

    local base = self.Content and self.Content:GetFrameLevel() or f:GetFrameLevel()
    for _, b in ipairs({ win.ButClose, win.ButMaxer }) do
        local bf = b and b.Frm
        if bf then
            if bf:GetFrameStrata() ~= MAP_STRATA then bf:SetFrameStrata(MAP_STRATA) end
            if bf:GetFrameLevel() < base + CHROME_LEVEL_OFFSET then
                bf:SetFrameLevel(base + CHROME_LEVEL_OFFSET)
            end
        end
    end
    for _, c in ipairs(self.Chrome or {}) do
        if c:GetFrameStrata() ~= OVERLAY_STRATA then c:SetFrameStrata(OVERLAY_STRATA) end
        if c:GetFrameLevel() ~= base + CHROME_LEVEL_OFFSET then
            c:SetFrameLevel(base + CHROME_LEVEL_OFFSET)
        end
    end
end

---------------------------------------------------------------------------------------
-- M and L keys: M flips the map between its normal and maximised (big map)
-- size, opening it if closed; L toggles the quest list. Override bindings
-- sit on top of the player's own bindings without changing them: turn the
-- "M / L keys" option off (Settings > Map) and the game's M and L come
-- back. They can't change in combat, so a change waits for combat to end.
---------------------------------------------------------------------------------------

function MinimapWindow:ToggleMapSize()
    if not self.Win or not self.Win:IsShown() then
        self:Open()
        return
    end
    self.Win:ToggleSize()
end

function MinimapWindow:ToggleQuestList()
    local List = AzerothAtlas.Modules.Map.QuestLink:Get("List")
    if List then List:Toggle() end
end

-- Global entry points for Bindings.xml.
_G.AzerothAtlas_ToggleMapSize = function() MinimapWindow:ToggleMapSize() end
_G.AzerothAtlas_ToggleQuestList = function() MinimapWindow:ToggleQuestList() end
_G.BINDING_HEADER_AZEROTHATLAS = _G.BINDING_HEADER_AZEROTHATLAS or "Azeroth Atlas"
_G.BINDING_NAME_AZEROTHATLAS_TOGGLEMAP = "Toggle map size (small / big)"
_G.BINDING_NAME_AZEROTHATLAS_QUESTLIST = "Toggle Quest Journal"

local keyOwner = CreateFrame("Frame", "AzerothAtlasKeyOwner", UIParent)
keyOwner:RegisterEvent("PLAYER_REGEN_ENABLED")
keyOwner:SetScript("OnEvent", function()
    if keyOwner.pending then MinimapWindow:ApplyKeys() end
end)

function MinimapWindow:ApplyKeys()
    if InCombatLockdown() then
        keyOwner.pending = true
        return
    end
    keyOwner.pending = nil
    ClearOverrideBindings(keyOwner)
    if self:DB().profile.OverrideMLKeys ~= false then
        SetOverrideBinding(keyOwner, false, "M", "AZEROTHATLAS_TOGGLEMAP")
        SetOverrideBinding(keyOwner, false, "L", "AZEROTHATLAS_QUESTLIST")
        -- Alt+M / Alt+L keep the game's own world map and quest log
        -- reachable while M and L belong to Azeroth Atlas.
        SetOverrideBinding(keyOwner, false, "ALT-M", "TOGGLEWORLDMAP")
        SetOverrideBinding(keyOwner, false, "ALT-L", "TOGGLEQUESTLOG")
    end
end
