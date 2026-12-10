-- Azeroth Atlas | Map / MinimapEngine
-- Draws the map window's content: Blizzard's continent and zone art as
-- tiles, the close-zoom terrain tiles, dungeon and cave maps, the player
-- marker, and the icon layers (services, quests, gathering, goto trails).
-- Owns the pan and zoom state (PlyrX/Y, Scale, MapPosX/Y).
--
-- Started as a port of Carbonite's Nx.Map (Carbonite/Modules/Map/
-- MapEngine.lua); "Carbonite" below means that file.
--
-- The real Blizzard Minimap widget is only borrowed while a gathering-
-- tracking buff is on (live blips, see ShowLiveBlips). Otherwise it stays
-- under Blizzard's control (NativeMinimapHide.lua).
--
-- Lua 5.1 allows 200 locals per function, and this file's top level is
-- close to that (the tests print the room left). Put new state in tables
-- or in a new file that extends MinimapEngine (DungeonPins.lua, RarePins.lua).

local AzerothAtlas = _G.AzerothAtlas
local Nx = AzerothAtlas
AzerothAtlas.Modules.Map = AzerothAtlas.Modules.Map or {}

-- Map\Data\NxMapData.lua (Carbonite's zone database) also writes onto
-- AzerothAtlas.Map. Share one table whichever file loads first, so the
-- data (MapInfo, MapZones, ContBlks...) and these methods live together.
local MinimapEngine = AzerothAtlas.Map or {}
AzerothAtlas.Map = MinimapEngine
AzerothAtlas.Modules.Map.MinimapEngine = MinimapEngine

local MINIMAP_STRATA_RANK = {
    WORLD = 0,
    BACKGROUND = 1,
    LOW = 2,
    MEDIUM = 3,
    HIGH = 4,
    DIALOG = 5,
    FULLSCREEN = 6,
    FULLSCREEN_DIALOG = 7,
    TOOLTIP = 8,
}

local MINIMAP_STRATA_ABOVE = {
    WORLD = "BACKGROUND",
    BACKGROUND = "LOW",
    LOW = "MEDIUM",
    MEDIUM = "HIGH",
    HIGH = "DIALOG",
    DIALOG = "FULLSCREEN",
    FULLSCREEN = "FULLSCREEN_DIALOG",
    FULLSCREEN_DIALOG = "FULLSCREEN_DIALOG",
    TOOLTIP = "TOOLTIP",
}

---------------------------------------------------------------------------------------
-- One-time setup per window: frame pools and mouse wiring. Safe to call
-- again on reopen; the pools persist. (The name is historical: it no
-- longer takes over anything.)
---------------------------------------------------------------------------------------

function MinimapEngine:TakeOwnership(win, contentFrm)

    self.Win = win
    self.Frm = contentFrm

    -- Our content frame already sits below the title bar, so no title offset
    -- (Carbonite's frame includes it). Non-zero would double-subtract in ClipMMW.
    self.TitleH = 0

    -- Saved slider values are read here so they apply after /reload before the
    -- right-click menu (MapContextMenu.lua) is ever opened. This one: Art Map
    -- brightness.
    self.BackgndAlpha = (AzerothAtlas.db and AzerothAtlas.db.profile
        and AzerothAtlas.db.profile.BackgndBrightness) or 1

    -- Herb, ore and fishing icon opacity and size (the professions group;
    -- Treasure's and Other's come from MapContextMenu.ApplyAll below).
    self.GatherOpacity = (AzerothAtlas.db and AzerothAtlas.db.profile
        and AzerothAtlas.db.profile.GatherIconOpacity) or 1
    self.GatherIconScale = (AzerothAtlas.db and AzerothAtlas.db.profile
        and AzerothAtlas.db.profile.GatherIconScale) or 1
    -- Literals, not the DEFAULT_* constants: those locals are declared further
    -- down the file and aren't in scope here.
    self.GatherBackdropOpacity = (AzerothAtlas.db and AzerothAtlas.db.profile
        and AzerothAtlas.db.profile.GatherBackdropOpacity) or 0.7

    -- Terrain brightness (separate from Art Map's BackgndAlpha).
    self.TerrainBrightness = (AzerothAtlas.db and AzerothAtlas.db.profile
        and AzerothAtlas.db.profile.TerrainBrightness) or 1

    -- The other per-layer sliders: one list, MapContextMenu.SLIDERS.
    local MapContextMenu = AzerothAtlas.Modules.Map.MapContextMenu
    if MapContextMenu and MapContextMenu.ApplyAll then MapContextMenu.ApplyAll() end

    -- Layer on/off switches are saved settings (Settings > Map).
    self:LoadLayerSettings()

    -- Frame pools are created once and kept across close and reopen: WoW never
    -- frees a frame, so recreating them would leak.
    if not self.TileFrms then
        self:InitTileFrames()
    end
    -- Continent art: one fixed set per continent (InitContinentFrames).
    if not self.ContFrms then
        self:InitContinentFrames()
    end
    self.MiniFrms = self.MiniFrms or {}

    if not self.PlyrFrm then
        self.PlyrFrm = self:CreateMiniFrame()
    end

    self.SvcFrms = self.SvcFrms or {}
    self.SvcPts = self.SvcPts or {}

    self.QuestFrms = self.QuestFrms or {}
    self.QuestPts = self.QuestPts or {}

    self.GatherFrms = self.GatherFrms or {}
    self.GatherPts = self.GatherPts or {}

    -- Goto trail pool. The goto itself (GotoWX/WY/Cont) is session-only and
    -- never saved, as in Carbonite. Its dot frame is created in UpdateGoto,
    -- because its texture constant is declared later in the file.
    self.GotoTrailFrms = self.GotoTrailFrms or {}
    self.ArrowScroll = self.ArrowScroll or 0

    -- Corpse trail: separate from the goto's, so both can show at once.
    self.CorpseTrailFrms = self.CorpseTrailFrms or {}

    -- Quest route trail (UpdateQuestRoute): a third, independent pool.
    self.QuestTrailFrms = self.QuestTrailFrms or {}

    -- PlyrX/Y: a fallback until Update() resolves a zone (and when there is
    -- none). Scale/MapPosX/Y are the zoom and pan target; ScaleDraw/
    -- MapPosXDraw/Y/StepTime are the animated values stepping toward it. Both
    -- sets use `or` so a reopen resumes where you left off. Resetting only one
    -- set would leave them mismatched (the animation only runs while
    -- StepTime ~= 0).
    self.PlyrX, self.PlyrY = self.PlyrX or 0, self.PlyrY or 0
    self.PlyrDir = self.PlyrDir or 0
    self.Scale = self.Scale or 1
    self.MapPosX, self.MapPosY = self.MapPosX or 0, self.MapPosY or 0
    self.StepTime = self.StepTime or 0
    self.ScaleDraw = self.ScaleDraw or 1
    self.MapPosXDraw, self.MapPosYDraw = self.MapPosXDraw or 0, self.MapPosYDraw or 0

    -- Drag state resets on every open, so a window closed mid-drag doesn't
    -- reopen stuck scrolling.
    self.Scrolling = false
    self.ScrollingX, self.ScrollingY = nil, nil

    -- contentFrm is new per window, so mouse wiring goes here (Carbonite does
    -- it in Nx.Map:Create).
    contentFrm:EnableMouseWheel(true)
    contentFrm:SetScript("OnMouseWheel", function(_, value)
        self:MouseWheel(value)
    end)

    -- Drag to pan (Carbonite's OnMouseDown/OnMouseUp, left button). Other
    -- clicks are MouseActions.lua's.
    contentFrm:EnableMouse(true)
    contentFrm:SetScript("OnMouseDown", function(_, button)
        self:OnMouseDown(button)
    end)
    contentFrm:SetScript("OnMouseUp", function(_, button)
        self:OnMouseUp(button)
    end)
end

---------------------------------------------------------------------------------------
-- Live blips. Blizzard's resource-node blips can't be read from Lua: they
-- are drawn inside the Minimap widget. So while a gathering-tracking buff
-- (Find Herbs, Find Minerals, Find Fish) is on, the real Minimap is placed
-- over our window (ShowLiveBlips) and given back when it ends
-- (HideLiveBlips). Polled once a second from Update(); this file has no
-- event frame of its own. Tracking is detected the way GatherMate2 does:
-- C_Minimap.GetTrackingInfo names matched to these spells' names.
--
-- Every change to the Minimap is protected-frame work: it waits out combat
-- (MMApplyPending, retried from Update()). The positioning functions below
-- are Carbonite's (ClipMMW, PositionOwnedMinimap, MinimapSetScale, ...).
---------------------------------------------------------------------------------------

local GATHER_TRACKING_SPELL_IDS = { 2383, 2580, 43308 } -- Find Herbs, Find Minerals, Find Fish
local gatherTrackingSpellNames -- lazily resolved by name, see IsGatherTrackingActive

local function IsGatherTrackingActive()
    if not gatherTrackingSpellNames then
        gatherTrackingSpellNames = {}
        for _, spellID in ipairs(GATHER_TRACKING_SPELL_IDS) do
            local name = C_Spell.GetSpellName(spellID)
            if name then gatherTrackingSpellNames[name] = true end
        end
    end
    for id = 1, (C_Minimap.GetNumTrackingTypes() or 0) do
        local info = C_Minimap.GetTrackingInfo(id)
        if info and info.active and gatherTrackingSpellNames[info.name] then
            return true
        end
    end
    return false
end

-- Hides every shown descendant of frm, frames and texture regions at every
-- depth, and records them in `hidden` for HideLiveBlips to restore.
-- Blizzard's Minimap has no Lua-visible children of its own, so everything
-- found here is another addon's (minimap buttons).
--
-- Frames that re-show themselves faster than the 0.5 s re-scan get an
-- OnShow hook (HookedPassengers) that hides them again while engine.MMOwn
-- is true. MMOwn is checked when the hook fires, so it goes quiet once live
-- blips end. Regions can't be hooked (no HookScript): the re-scan covers them.
local HookedPassengers = setmetatable({}, { __mode = "k" })

local function HideMinimapPassengers(frm, hidden, engine)
    for _, region in ipairs({ frm:GetRegions() }) do
        if region:IsShown() and not hidden[region] then
            hidden[region] = true
            region:Hide()
        end
    end
    for _, child in ipairs({ frm:GetChildren() }) do
        if child:IsShown() and not hidden[child] then
            hidden[child] = true
            child:Hide()
        end
        if not HookedPassengers[child] then
            HookedPassengers[child] = true
            child:HookScript("OnShow", function(frame)
                if engine.MMOwn then
                    frame:Hide()
                end
            end)
        end
        HideMinimapPassengers(child, hidden, engine)
    end
end

-- Takes over the real Minimap. Deferred in combat (MMApplyPending). Parented
-- to UIParent and placed by anchor math, not parented into our window, so
-- dragging and resizing the window can't conflict with it.
function MinimapEngine:ShowLiveBlips()
    if self.MMOwn then return end
    if InCombatLockdown() then
        self.MMApplyPending = true
        return
    end
    self.MMApplyPending = nil

    local mm = _G["Minimap"]
    if not mm then return end
    self.MMFrm = mm
    self.MMOwn = true

    if not self.MMOriginalParent then
        self.MMOriginalParent = mm:GetParent()
        self.MMOriginalStrata = mm:GetFrameStrata()
        self.MMOriginalLevel = mm:GetFrameLevel()
        self.MMOriginalShown = mm:IsShown()
        self.MMOriginalAlpha = mm:GetAlpha()
        self.MMOriginalWidth = mm:GetWidth()
        self.MMOriginalHeight = mm:GetHeight()
        self.MMOriginalScale = mm:GetScale()
        self.MMOriginalPoints = {}
        for index = 1, mm:GetNumPoints() do
            self.MMOriginalPoints[index] = { mm:GetPoint(index) }
        end
    end

    -- The widget is one object: MinimapCluster is hidden while we borrow it
    -- (restored in HideLiveBlips).
    local NativeMinimapHide = AzerothAtlas.Modules.Map.NativeMinimapHide
    if NativeMinimapHide then
        if self.MMPrevNativeHidden == nil then
            self.MMPrevNativeHidden = NativeMinimapHide:IsNativeHidden()
        end
        NativeMinimapHide:SetNativeHidden(true)
    end

    -- Round mask: the Classic mask is broken on this client. This is the only
    -- crop; a square mask shows junk Blizzard bakes into the corners.
    mm:SetMaskTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
    mm:SetClampedToScreen(true)
    mm:SetWidth(140)
    mm:SetHeight(140)

    mm:SetParent(UIParent)

    -- MinimapBackdrop is a sibling under MinimapCluster, not a child of mm.
    local backdrop = _G["MinimapBackdrop"]
    if backdrop then
        backdrop:Hide()
        local mmc = _G["MinimapCluster"]
        if mmc then backdrop:SetParent(mmc) end
    end

    -- Other addons' minimap buttons are children of Minimap and follow its size,
    -- so they would show inside our patch: hide them (HideMinimapPassengers).
    self.MMHiddenChildren = {}
    HideMinimapPassengers(mm, self.MMHiddenChildren, self)
end

-- Gives the Minimap back. The zoom nudge is needed: without it the terrain
-- stays rendered at the smaller size.
function MinimapEngine:HideLiveBlips()
    local mm = self.MMFrm
    if not mm or not self.MMOwn then return end

    self.MMOwn = false
    self.MMZoomType = nil
    self.MMPassengerCheckAt = nil
    mm:Hide()
    self:UpdateLiveBlipRadar(false)

    -- Restore the addon buttons ShowLiveBlips hid (plain frames, safe in combat).
    if self.MMHiddenChildren then
        for child in pairs(self.MMHiddenChildren) do
            child:Show()
        end
        self.MMHiddenChildren = nil
    end

    if not InCombatLockdown() and self.MMOriginalParent then
        mm:SetParent(self.MMOriginalParent)
        mm:ClearAllPoints()
        for _, point in ipairs(self.MMOriginalPoints or {}) do
            mm:SetPoint(unpack(point))
        end
        if self.MMOriginalStrata then mm:SetFrameStrata(self.MMOriginalStrata) end
        if self.MMOriginalLevel then mm:SetFrameLevel(self.MMOriginalLevel) end
        if self.MMOriginalAlpha then mm:SetAlpha(self.MMOriginalAlpha) end
        if self.MMOriginalWidth then mm:SetWidth(self.MMOriginalWidth) end
        if self.MMOriginalHeight then mm:SetHeight(self.MMOriginalHeight) end
        if self.MMOriginalScale then mm:SetScale(self.MMOriginalScale) end

        if mm.GetZoom and mm.SetZoom then
            local ok, err = pcall(function()
                local zoom = mm:GetZoom() or 0
                local altZoom = zoom == 0 and 1 or 0
                mm:SetZoom(altZoom)
                mm:SetZoom(zoom)
            end)
            if not ok then
                AzerothAtlas.Core.Logger:warn("release zoom-kick failed: %s", tostring(err))
            end
        end

        if type(mm.SetMaskTexture) == "function" then
            mm:SetMaskTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        end
        if self.MMOriginalShown then mm:Show() else mm:Hide() end
    end

    if type(mm.SetPlayerTexture) == "function" then
        mm:SetPlayerTexture("Interface\\Minimap\\MinimapArrow")
    end
    self.MMArrowName = nil

    local NativeMinimapHide = AzerothAtlas.Modules.Map.NativeMinimapHide
    if NativeMinimapHide and self.MMPrevNativeHidden ~= nil then
        NativeMinimapHide:SetNativeHidden(self.MMPrevNativeHidden)
        self.MMPrevNativeHidden = nil
    end
end

---------------------------------------------------------------------------------------
-- Clip the minimap to the map and set position, size and texture coords.
-- XY is the centre. Width and height are not scaled. Carbonite's ClipMMW.
--
-- Hides the widget when it would be bigger than the window: past
-- Blizzard's closest zoom no native level matches ours. (SetClipsChildren
-- exists on this client but doesn't clip, so oversize-and-crop won't work.)
---------------------------------------------------------------------------------------
function MinimapEngine:ClipMMW(frm, bx, by, w, h)
    local scale = self.ScaleDraw

    local bw = w * scale
    local bh = h * scale
    local clipW = self.MapW
    local clipH = self.MapH
    local x = (bx - self.MapPosXDraw) * scale + clipW * .5
    local y = (by - self.MapPosYDraw) * scale + clipH * .5

    local vx0 = x - bw * .5
    local vx1 = vx0
    local vx2 = vx0 + bw

    if vx1 < 0 or vx2 > clipW then
        return false
    end

    w = vx2 - vx1

    if w <= 0 then
        return false
    end

    local vy0 = y - bh * .5
    local vy1 = vy0
    local vy2 = vy0 + bh

    if vy1 < 0 or vy2 > clipH then
        return false
    end

    h = vy2 - vy1

    if h <= 0 then
        return false
    end

    local sc = w / 140
    self.MMFScale = sc

    local isc = 1
    self:MinimapSetScale(sc, isc)

    if not self:PositionOwnedMinimap(vx1, -vy1 - self.TitleH) then
        frm:Hide()
        return false
    end

    frm:Show()

    return true
end

---------------------------------------------------------------------------------------
-- Position Blizzard's minimap without anchoring or parenting it to the
-- movable window. localX/localY are offsets from the map content frame's
-- TOPLEFT, in that frame's unscaled coordinates. Carbonite's
-- PositionOwnedMinimap.
---------------------------------------------------------------------------------------
function MinimapEngine:PositionOwnedMinimap(localX, localY)
    if InCombatLockdown() then
        return false
    end

    local mm = self.MMFrm
    local mapFrame = self.Frm
    if not mm or not mapFrame then
        return false
    end

    local mapLeft = mapFrame:GetLeft()
    local mapTop = mapFrame:GetTop()
    local mapScale = mapFrame:GetEffectiveScale()
    local minimapScale = mm:GetEffectiveScale()
    if type(mapLeft) ~= "number" or type(mapTop) ~= "number"
        or type(mapScale) ~= "number" or mapScale <= 0
        or type(minimapScale) ~= "number" or minimapScale <= 0 then
        return false
    end

    local left = (mapLeft + localX) * mapScale / minimapScale
    local top = (mapTop + localY) * mapScale / minimapScale

    mm:ClearAllPoints()
    mm:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)

    return true
end

-- Carbonite's MinimapSetScale.
function MinimapEngine:MinimapSetScale(scale, iconScale)
    if InCombatLockdown() then
        return
    end
    local mm = self.MMFrm
    local sz = 140 * scale / iconScale
    mm:SetWidth(sz)
    mm:SetHeight(sz)
    mm:SetScale(iconScale)
end

-- Hides Blizzard's own player arrow; we draw our own marker. Doesn't touch
-- the mask (see ShowLiveBlips).
function MinimapEngine:MinimapUpdateMask()
    -- Blank, not hidden: "" suppresses the arrow without hiding the widget.
    local arrow = ""
    if self.MMArrowName ~= arrow then
        self.MMArrowName = arrow
        if type(self.MMFrm.SetPlayerTexture) == "function" then
            local ok, err = pcall(self.MMFrm.SetPlayerTexture, self.MMFrm, arrow)
            if not ok then
                AzerothAtlas.Core.Logger:warn("SetPlayerTexture blank failed: %s", tostring(err))
            end
        end
    end
end

-- Carbonite's MinimapSyncLayer.
function MinimapEngine:MinimapSyncLayer(preferredLevel, hostOffset, aboveHost)
    local mm = self.MMFrm
    if not mm then
        return preferredLevel or 1
    end

    local level = type(preferredLevel) == "number" and preferredLevel or 1
    local offset = type(hostOffset) == "number" and hostOffset or 1
    local winFrame = self.Win and self.Win.Frm
    local mapFrame = self.Frm

    if not InCombatLockdown() and mm.SetFrameStrata then
        local targetStrata = winFrame and winFrame.GetFrameStrata
            and winFrame:GetFrameStrata()
        local targetRank = targetStrata
            and MINIMAP_STRATA_RANK[targetStrata] or -1
        local mapStrata = mapFrame and mapFrame.GetFrameStrata
            and mapFrame:GetFrameStrata()
        local mapRank = mapStrata and MINIMAP_STRATA_RANK[mapStrata] or -1

        if mapStrata and mapRank > targetRank then
            targetStrata = mapStrata
        end

        if aboveHost and targetStrata then
            targetStrata = MINIMAP_STRATA_ABOVE[targetStrata] or targetStrata
        end

        if targetStrata and mm:GetFrameStrata() ~= targetStrata then
            mm:SetFrameStrata(targetStrata)
        end
    end

    if winFrame then
        if winFrame.GetFrameLevel then
            local winLevel = winFrame:GetFrameLevel()
            if type(winLevel) == "number" then
                level = max(level, winLevel + offset)
            end
        end
    end

    if mapFrame and mapFrame.GetFrameLevel then
        local mapLevel = mapFrame:GetFrameLevel()
        if type(mapLevel) == "number" then
            level = max(level, mapLevel + offset)
        end
    end

    mm:SetFrameLevel(level)
    return level
end

-- Carbonite's MinimapIsHostVisible.
function MinimapEngine:MinimapIsHostVisible()
    return self.Win and self.Win.Frm:IsVisible()
        and self.Frm and self.Frm:IsVisible() or false
end

-- Carbonite's MinimapSyncVisibility.
function MinimapEngine:MinimapSyncVisibility()
    local mm = self.MMFrm
    if not self.MMOwn or not mm then return true end
    local visible = self:MinimapIsHostVisible()
    if visible and not self.MMHiddenByMap then return true end

    self.MMHiddenByMap = true
    local inCombat = InCombatLockdown()
    if inCombat and mm.IsProtected and mm:IsProtected() then
        mm:SetAlpha(0)
    elseif mm:IsShown() then
        mm:Hide()
    end
    return visible and not inCombat
end

-- No-op. Carbonite hands minimap buttons to its dock here; MinimapDock.lua
-- does that job separately.
function MinimapEngine:MinimapDetachFrms()
end

local LIVE_BLIP_FIT_MARGIN = 0.9 -- see ResolveLiveBlipFit's own header

-- Dims the borrowed minimap. Its terrain and blips are one image, so the
-- terrain can only be faded, not removed. Raise it if blips get too faint.
local LIVE_BLIP_ALPHA = 0.55

-- The widget's zoom level, not its pixel size, decides how many yards it
-- shows. To line the blips up with our icons, ResolveLiveBlipFit picks the
-- zoom level whose yards per pixel matches ours. Yards per world unit:
local GATHER_YARDS_PER_WORLDUNIT = 4.575

-- Fallback view radii when C_Minimap.GetViewRadius isn't there (from
-- HereBeDragons-Pins-2.0).
local MINIMAP_VIEW_RADIUS_FALLBACK = {
    [false] = { [0] = 466 + 2 / 3, [1] = 400, [2] = 333 + 1 / 3, [3] = 266 + 2 / 3, [4] = 200, [5] = 133 + 1 / 3 },
    [true]  = { [0] = 300, [1] = 240, [2] = 180, [3] = 120, [4] = 80, [5] = 50 },
}

local function GetMinimapViewRadius(zoom)
    if C_Minimap and C_Minimap.GetViewRadius then
        return C_Minimap.GetViewRadius()
    end
    local byIndoor = MINIMAP_VIEW_RADIUS_FALLBACK[IsIndoors() and true or false]
    return byIndoor and byIndoor[zoom]
end

-- Picks the most zoomed-out level (the view radius shrinks as the level
-- rises) whose size still fits the window, and sets it; SetZoom per
-- candidate is invisible, all within one tick. Returns width and height in
-- world units (what ClipMMW expects), or nil if no level has a radius.
function MinimapEngine:ResolveLiveBlipFit()
    local mm = self.MMFrm
    local scale = self.ScaleDraw
    if not scale or scale <= 0 then return nil end

    local fitBound = LIVE_BLIP_FIT_MARGIN * min(self.MapW or 0, self.MapH or 0)
    local levels = (mm.GetZoomLevels and mm:GetZoomLevels()) or 1

    local bestFit, bestLevel
    for level = 0, levels - 1 do
        mm:SetZoom(level)
        local radius = GetMinimapViewRadius(level)
        if radius and radius > 0 then
            local fit = (2 * radius) / GATHER_YARDS_PER_WORLDUNIT
            if fit * scale <= fitBound then
                bestFit, bestLevel = fit, level
                break
            end
            if not bestFit or fit < bestFit then
                bestFit, bestLevel = fit, level
            end
        end
    end

    if bestLevel then
        mm:SetZoom(bestLevel)
    end
    return bestFit
end

-- The radar look over the live patch: a green tint and a sweeping line with
-- a fading trail. It also hides the faint ring Blizzard draws at the mask's
-- edge. Lives in its own frame (MMRadar) parented to UIParent, not to mm:
-- HideMinimapPassengers hides mm's children every tick. Anchored centre to
-- centre on mm and resized each tick; the tint uses the same round mask.
local LIVE_BLIP_RADAR_DEGREES_PER_SEC = 55
-- The trail is many thin spokes from the centre. They must overlap at the
-- outer edge or gaps show, hence the count and width. Segment 1 is the
-- leading line: full alpha, thicker.
local LIVE_BLIP_RADAR_SEGMENTS = 90
local LIVE_BLIP_RADAR_TRAIL_SPAN_DEGREES = 75
local LIVE_BLIP_RADAR_LINE_THICKNESS = 2
local LIVE_BLIP_RADAR_LEAD_LINE_THICKNESS = 3
local LIVE_BLIP_RADAR_LEAD_ALPHA = 0.6
local LIVE_BLIP_RADAR_TINT_ALPHA = 0.10
local LIVE_BLIP_RADAR_R, LIVE_BLIP_RADAR_G, LIVE_BLIP_RADAR_B = 0.3, 1.0, 0.4

-- Uses its own GetTime() delta. Update() runs its body about every 0.05 s
-- but passes the per-frame elapsed, which would make the sweep crawl.
function MinimapEngine:UpdateLiveBlipRadar(shown)
    if not shown then
        if self.MMRadar then
            self.MMRadar:Hide()
        end
        self.MMRadarLastTime = nil
        return
    end

    local mm = self.MMFrm
    local now = GetTime()
    if not self.MMRadar then
        local radar = CreateFrame("Frame", nil, UIParent)
        radar:SetPoint("CENTER", mm, "CENTER")

        local mask = radar:CreateMaskTexture()
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        mask:SetAllPoints(radar)

        local tint = radar:CreateTexture(nil, "OVERLAY")
        tint:SetAllPoints(radar)
        tint:SetColorTexture(LIVE_BLIP_RADAR_R, LIVE_BLIP_RADAR_G, LIVE_BLIP_RADAR_B, LIVE_BLIP_RADAR_TINT_ALPHA)
        tint:AddMaskTexture(mask)

        radar.segments = {}
        for i = 1, LIVE_BLIP_RADAR_SEGMENTS do
            local seg = radar:CreateTexture(nil, "OVERLAY")
            seg:SetColorTexture(LIVE_BLIP_RADAR_R, LIVE_BLIP_RADAR_G, LIVE_BLIP_RADAR_B, 1)
            radar.segments[i] = seg
        end

        self.MMRadar = radar
        self.MMRadarAngle = 0
        self.MMRadarLastTime = now
    end

    local radar = self.MMRadar
    local dt = now - (self.MMRadarLastTime or now)
    self.MMRadarLastTime = now
    self.MMRadarAngle = (self.MMRadarAngle + dt * LIVE_BLIP_RADAR_DEGREES_PER_SEC) % 360

    local size = mm:GetWidth()
    radar:SetSize(size, size)

    local strata, level = mm:GetFrameStrata(), mm:GetFrameLevel()
    radar:SetFrameStrata(strata)
    radar:SetFrameLevel(level + 1)

    -- SetRotation takes only radians here (the 3-argument pivot form errors) and
    -- always pivots on the texture's centre. So each segment's centre is placed
    -- halfway along its radius, then rotated: its inner end lands on the
    -- circle's centre and its outer end on the edge.
    local radius = size / 2
    local stepDeg = LIVE_BLIP_RADAR_TRAIL_SPAN_DEGREES / LIVE_BLIP_RADAR_SEGMENTS
    for i, seg in ipairs(radar.segments) do
        local angleRad = math.rad(self.MMRadarAngle - (i - 1) * stepDeg)
        local offsetX = (radius / 2) * math.cos(angleRad)
        local offsetY = (radius / 2) * math.sin(angleRad)
        seg:SetPoint("CENTER", radar, "CENTER", offsetX, offsetY)
        seg:SetRotation(angleRad)
        if i == 1 then
            seg:SetSize(radius, LIVE_BLIP_RADAR_LEAD_LINE_THICKNESS)
            seg:SetAlpha(1)
        else
            seg:SetSize(radius, LIVE_BLIP_RADAR_LINE_THICKNESS)
            local t = (i - 1) / LIVE_BLIP_RADAR_SEGMENTS
            seg:SetAlpha(LIVE_BLIP_RADAR_LEAD_ALPHA * (1 - t) * (1 - t))
        end
    end

    radar:Show()
end

-- Per tick while live blips are on: size and zoom the borrowed minimap with
-- ResolveLiveBlipFit (re-run only when ScaleDraw changes).
--
-- Layering: the live patch (mm and MMRadar) is raised one strata above the
-- window (MinimapSyncLayer with aboveHost = true), so the native blips show
-- above our icons. Strata is a global sort key that ignores parents; frame
-- level only orders siblings. Don't reparent our icons to UIParent to fix
-- their order: ClipFrameW anchors them with SetPoint("TOPLEFT", x, y),
-- which is relative to their parent, so they'd land in the wrong place.
-- MinimapWindow gives its title-bar buttons their own strata so mm can't
-- cover them.
function MinimapEngine:UpdateLiveBlips()
    local mm = self.MMFrm
    if not mm then return end

    if not self:MinimapSyncVisibility() then
        return
    end
    self.MMHiddenByMap = nil

    -- Re-hide passengers on a throttle: minimap-button libraries re-show their
    -- buttons from OnUpdate (it's how they support dragging round the edge).
    local now = GetTime()
    if not self.MMPassengerCheckAt or now >= self.MMPassengerCheckAt then
        self.MMPassengerCheckAt = now + 0.5
        self.MMHiddenChildren = self.MMHiddenChildren or {}
        HideMinimapPassengers(mm, self.MMHiddenChildren, self)
    end

    local shown = false
    if not InCombatLockdown() then
        if self.MMScale ~= self.ScaleDraw or not self.MMLiveFit then
            self.MMLiveFit = self:ResolveLiveBlipFit()
        end
        local fit = self.MMLiveFit
        if fit and fit > 0 and self:ClipMMW(mm, self.PlyrX, self.PlyrY, fit, fit) then
            shown = true
        end
    end

    if shown then
        mm:SetAlpha(LIVE_BLIP_ALPHA)
        self:MinimapUpdateMask()
        self:MinimapSyncLayer(self.Win.Frm:GetFrameLevel() or 1, 1, true)
        self:MinimapDetachFrms()

        if self.MMZoomType ~= 1 or self.MMScale ~= self.ScaleDraw then
            self.MMZoomType = 1
            self.MMScale = self.ScaleDraw
            local ok, err = pcall(function()
                local zoom = mm:GetZoom() or 0
                local altZoom = zoom == 0 and 1 or 0
                mm:SetZoom(altZoom)
                mm:SetZoom(zoom)
            end)
            if not ok then
                AzerothAtlas.Core.Logger:warn("zoom-kick failed: %s", tostring(err))
            end
        end
        self:UpdateLiveBlipRadar(true)
    else
        self.MMZoomType = 0
        mm:Hide()
        self:UpdateLiveBlipRadar(false)
    end
end

---------------------------------------------------------------------------------------
-- World art. Ported from Carbonite against Map\Data\NxMapData.lua (its zone
-- database). Every layer draws from the same Scale/ScaleDraw/MapPosX/YDraw
-- state, so they all pan and zoom together.
--
-- Not ported: Nx.Map:UpdateWorld (garrison art, fog diffing, old map ids),
-- SetToCurrentZone/SetMapByID (RefreshCurrentZone replaces them), and the
-- City/ModernZoneArt/StartZone gate in MoveCurZoneTiles.
---------------------------------------------------------------------------------------

-- Carbonite's InitFrames, the TileFrms half. Continents: InitContinentFrames.
function MinimapEngine:InitTileFrames()
    self.TileFrms = {}
    local f = self.Frm
    for i = 1, 150 do
        local tf = CreateFrame("Frame", nil, f)
        self.TileFrms[i] = tf
        local t = tf:CreateTexture()
        t:SetAllPoints(tf)
        t:SetSnapToPixelGrid(false)
        t:SetTexelSnappingBias(0)
        tf.texture = t
    end
end

-- Continent art pools (Carbonite's InitFrames, the ContFrms half). Only one
-- continent shows at a time, so each gets a small pool, built once.
-- Continent art never changes: textures are set here once, and MoveZoneTiles
-- only positions and crops them.
--
-- Uses the static per-tile files named by MapInfo[cont].FileName, as
-- Carbonite does for these low map ids. A continent without FileName
-- (Zephras Isle) gets no pool. ContBlks[cont][i] == 0 marks a cropped outer
-- tile: skipped, so frms[i] stays nil (MoveZoneTiles checks for nil).
function MinimapEngine:InitContinentFrames()
    self.ContFrms = {}
    local f = self.Frm
    for cont = 1, self.ContCnt or 0 do
        local info = self.MapInfo and self.MapInfo[cont]
        local fileName = info and info.FileName
        if fileName then
            local mask = self.ContBlks and self.ContBlks[cont]
            local tilex = info.TileX or 4
            local tiley = info.TileY or 3
            self.ContFrms[cont] = {}
            for i = 1, tilex * tiley do
                if not mask or mask[i] ~= 0 then
                    local cf = CreateFrame("Frame", nil, f)
                    self.ContFrms[cont][i] = cf
                    local t = cf:CreateTexture()
                    t:SetAllPoints(cf)
                    t:SetSnapToPixelGrid(false)
                    t:SetTexelSnappingBias(0)
                    cf.texture = t
                    t:SetTexture("Interface\\WorldMap\\" .. fileName .. "\\" .. fileName .. i)
                end
            end
        end
    end
end

-- Hides every continent pool except exceptCont (nil: all). Call it whenever
-- zone art, close-zoom art or a hidden Base means continent tiles must not
-- linger underneath.
function MinimapEngine:HideContinentFrames(exceptCont)
    if not self.ContFrms then return end
    for cont, pool in pairs(self.ContFrms) do
        if cont ~= exceptCont then
            self:HideZoneTileFrames(pool)
        end
    end
end

-- Carbonite's GetArtSourceMapID/GetArtLayers/GetArtLayerTextures. They undo
-- a client hotfix that wraps the map-art results one level deeper.
function MinimapEngine:GetArtSourceMapID(id)
    local info = id and self.MapWorldInfo and self.MapWorldInfo[id]
    if not info then return id end
    return info.ArtMapID or info.RBaseMap or id
end

function MinimapEngine:GetArtLayers(id)
    local layers = id and C_Map and C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(id)
    if layers and layers[1] and layers[1].layerWidth == nil and type(layers[1][1]) == "table" then
        layers = layers[1]
    end
    return layers
end

function MinimapEngine:GetArtLayerTextures(id, layer)
    local textures = id and C_Map and C_Map.GetMapArtLayerTextures and C_Map.GetMapArtLayerTextures(id, layer)
    if textures and type(textures[1]) == "table" then
        textures = textures[1]
    end
    return textures
end

-- Carbonite's HideZoneTileFrames.
function MinimapEngine:HideZoneTileFrames(frms, clearTextures)
    if not frms then return end
    for i = 1, 150 do
        local frm = frms[i]
        if frm then
            frm:Hide()
            if clearTextures and frm.texture then
                frm.texture:SetTexture(nil)
            end
        end
    end
    if clearTextures and frms == self.TileFrms then
        self.CurWorldTileCount = 0
    end
end

-- Carbonite's GetWorldZoneInfo, without the name lookup and the
-- ParentMapCache fallback (callers only pass zones in the catalog).
function MinimapEngine:GetWorldZoneInfo(cont, zone)
    if not cont or not zone then
        return nil, 0, 0, 1002, 668
    end
    local info = self.MapInfo[cont]
    if not info then
        return nil, 0, 0, 1002, 668
    end
    if zone == 0 then
        zone = self.MapZones[0] and self.MapZones[0][cont]
    end
    local winfo = self.MapWorldInfo[zone]
    if not winfo or not winfo.X then
        return nil, 0, 0, 1002, 668
    end
    local x = info.X + winfo.X
    local y = info.Y + winfo.Y
    local scale = winfo.Scale * 100
    return nil, x, y, scale, scale / 1.5
end

-- Zone percent (0-100) to world coordinates; x and y default to the zone's
-- centre. Carbonite's GetWorldPos.
function MinimapEngine:GetWorldPos(mapId, x, y)
    local cont = self:FindContinent(mapId)
    if not cont then return nil end
    local info = self.MapInfo[cont]
    local winfo = self.MapWorldInfo[mapId]
    if not info or not winfo or not winfo.X or not winfo.Scale then return nil end
    local anchorX = info.X + winfo.X
    local anchorY = info.Y + winfo.Y
    return anchorX + (x or 50) * winfo.Scale, anchorY + (y or 50) * winfo.Scale / 1.5
end

-- Frame levels of the map's layers, as offsets from self.Frm's level. Each
-- layer has its own level: siblings at the same level draw in no fixed
-- order, which made layers swap at some zooms. Bottom to top:
--   Base       the continent backdrop
--   Art Map    the zones' revealed art (Overlay)
--   Terrain    close-zoom detail tiles (above Art, as in Carbonite)
--   City       city, dungeon and cave maps (UpdateAreaMap, UpdateCaveMap)
--   Quest      the shaded quest areas and lines (Quest/QuestOverlay.lua):
--              a level of their own over City, so a city, dungeon or cave
--              map never hides them (user, 2026-12-03: "put the quest
--              shading above the new cave map texture")
--   Service    every icon, trail and dot; the gather backdrop and other
--              addons' pins sit at icon level - 1. Order within Service
--              isn't fixed.
-- The radar patch (live blips) sits above all of these by strata, not
-- level (UpdateLiveBlips). Declared here, before MoveZoneTiles, because a
-- local is only visible to code below it.
local BASE_LEVEL_OFFSET = 1
local ART_MAP_LEVEL_OFFSET = 2
local TERRAIN_TILE_LEVEL_OFFSET = 3
-- City / Dungeon / cave map layer (UpdateAreaMap, UpdateCaveMap): above
-- Terrain, below the quest areas.
local CITY_LEVEL_OFFSET = 4
local QUEST_AREA_LEVEL_OFFSET = 5
-- level 6 reserved: the gather backdrop and other addons' pins (derived as
-- icon level - 1)
local SERVICE_LEVEL_OFFSET = 7
-- The player marker is above everything the map draws, in the overlay
-- strata (MinimapWindow.OVERLAY_STRATA). Chrome is +50 in that strata, so
-- buttons still win.
local PLAYER_LEVEL_OFFSET = 30
MinimapEngine.SERVICE_LEVEL_OFFSET = SERVICE_LEVEL_OFFSET
MinimapEngine.QUEST_AREA_LEVEL_OFFSET = QUEST_AREA_LEVEL_OFFSET

-- /aatlas hideart, hidebase, hideterrain: toggle a layer. Saved like the
-- Settings > Map switches, whose checkboxes are refreshed (nil-guarded: the
-- window or checkbox may not exist yet).
local LAYER_KEY_FOR_FIELD = { DebugHideArt = "Art", DebugHideBase = "Base", DebugHideTerrain = "Terrain" }
local function syncLayerCheckbox(_, debugHideField)
    local key = LAYER_KEY_FOR_FIELD[debugHideField]
    if key then
        MinimapEngine:SetLayerShown(key, not MinimapEngine[debugHideField])
    end
    local SettingsWindow = AzerothAtlas.Modules.Settings and AzerothAtlas.Modules.Settings.SettingsWindow
    if SettingsWindow and SettingsWindow.Refresh then SettingsWindow:Refresh() end
end

AzerothAtlas.Core.SlashCommands:Register("hideart", function()
    local Logger = AzerothAtlas.Core.Logger:Get("Map")
    MinimapEngine.DebugHideArt = not MinimapEngine.DebugHideArt
    Logger:info("hideart: Art Map layer is now %s",
        MinimapEngine.DebugHideArt and "FORCED HIDDEN" or "normal")
    local win = AzerothAtlas.Modules.Map.MinimapWindow
    syncLayerCheckbox(win and win.ArtMapCB, "DebugHideArt")
end, "toggle forcing the Art Map (zone revealed overlay art) layer hidden - map-layering diagnostic")

-- Base: the continent backdrop.
AzerothAtlas.Core.SlashCommands:Register("hidebase", function()
    local Logger = AzerothAtlas.Core.Logger:Get("Map")
    MinimapEngine.DebugHideBase = not MinimapEngine.DebugHideBase
    Logger:info("hidebase: Base (continent backdrop) layer is now %s",
        MinimapEngine.DebugHideBase and "FORCED HIDDEN" or "normal")
    local win = AzerothAtlas.Modules.Map.MinimapWindow
    syncLayerCheckbox(win and win.BaseCB, "DebugHideBase")
end, "toggle forcing the Base (continent backdrop) layer hidden - map-layering diagnostic")

AzerothAtlas.Core.SlashCommands:Register("hideterrain", function()
    local Logger = AzerothAtlas.Core.Logger:Get("Map")
    MinimapEngine.DebugHideTerrain = not MinimapEngine.DebugHideTerrain
    Logger:info("hideterrain: Terrain Texture layer is now %s",
        MinimapEngine.DebugHideTerrain and "FORCED HIDDEN" or "normal")
    local win = AzerothAtlas.Modules.Map.MinimapWindow
    syncLayerCheckbox(win and win.TerrainCB, "DebugHideTerrain")
end, "toggle forcing the Terrain Texture (close-zoom detail tile) layer hidden - map-layering diagnostic")

-- /aatlas dbgoverlay: prints which early return UpdateOverlay hits,
-- throttled to once per ~3 s per map. A diagnostic.
local DebugOverlayLastLog = {}
local function DebugOverlayLog(mapId, fmt, ...)
    if not MinimapEngine.DebugOverlay then return end
    local now = GetTime()
    if (DebugOverlayLastLog[mapId] or 0) + 3 > now then return end
    DebugOverlayLastLog[mapId] = now
    AzerothAtlas.Core.Logger:Get("Map"):info("dbgoverlay[%s]: " .. fmt, mapId, ...)
end

AzerothAtlas.Core.SlashCommands:Register("dbgoverlay", function()
    MinimapEngine.DebugOverlay = not MinimapEngine.DebugOverlay
    AzerothAtlas.Core.Logger:Get("Map"):info("dbgoverlay: %s",
        MinimapEngine.DebugOverlay and "ON (throttled ~3s/zone)" or "off")
end, "toggle temporary diagnostic logging for UpdateOverlay's early-return points - build-order step 21 bug hunt")

-- Carbonite's MoveZoneTiles: the tile grid's crop, position and texcoord
-- math, unchanged. Only the zone == 0 (continent) path is used now. The
-- zone ~= 0 and TileFrms branches are unused, but interleaved with it, so
-- they're left as ported.
function MinimapEngine:MoveZoneTiles(cont, zone, frms, alpha, level)
    local zname, zx, zy, zw, zh = self:GetWorldZoneInfo(cont, zone)
    if not zx then
        self:HideZoneTileFrames(frms)
        return
    end

    local scale = self.ScaleDraw
    local tilex, tiley, layerInfo
    if zone == 0 then
        -- Don't try the C_Map layer API for continents: Carbonite skips it for
        -- these low map ids, and its grid could differ from ContFrms' 4x3 pool.
        layerInfo = nil
        tilex = self.MapInfo[cont].TileX or 4
        tiley = self.MapInfo[cont].TileY or 3

        if self.MapInfo[cont].ZXOff and self.MapInfo[cont].ZYOff then
            zx = zx + self.MapInfo[cont].ZXOff
            zy = zy + self.MapInfo[cont].ZYOff
        end

        if self.MapInfo[cont].ZWOff and self.MapInfo[cont].ZHOff then
            zw = zw + self.MapInfo[cont].ZWOff
            zh = zh + self.MapInfo[cont].ZHOff
        end
    else
        local layers = self:GetArtLayers(self:GetArtSourceMapID(zone))
        if layers and layers[1] then
            layerInfo = layers[1]
            tilex = ceil(layerInfo.layerWidth / layerInfo.tileWidth)
            tiley = ceil(layerInfo.layerHeight / layerInfo.tileHeight)
        else
            tilex = self.MapWorldInfo[zone].TileX or 4
            tiley = self.MapWorldInfo[zone].TileY or 3
        end

        if self.MapWorldInfo[zone].ZXOff and self.MapWorldInfo[zone].ZYOff then
            zx = zx + self.MapWorldInfo[zone].ZXOff
            zy = zy + self.MapWorldInfo[zone].ZYOff
        end

        if self.MapWorldInfo[zone].ZWOff and self.MapWorldInfo[zone].ZHOff then
            zw = zw + self.MapWorldInfo[zone].ZWOff
            zh = zh + self.MapWorldInfo[zone].ZHOff
        end
    end

    local clipW = self.MapW
    local clipH = self.MapH
    local x = (zx - self.MapPosXDraw) * scale + clipW / 2
    local y = (zy - self.MapPosYDraw) * scale + clipH / 2
    local bx = 0
    local by = 0
    local bw, bh
    if layerInfo then
        bw = zw * layerInfo.tileWidth / layerInfo.layerWidth * scale
        bh = zh * layerInfo.tileHeight / layerInfo.layerHeight * scale
    else
        bw = zw * (tilex == 15 and 1 or 1024 / 1002) / tilex * scale
        bh = zh * (tiley == 10 and 1 or 768 / 668) / tiley * scale
    end

    local w, h
    local texX1, texX2
    local texY1, texY2
    local numtiles = tilex * tiley
    if frms == self.TileFrms and self.CurWorldTileCount then
        numtiles = min(numtiles, self.CurWorldTileCount)
    end

    for i = 1, numtiles do
        local frm = frms[i]
        if frm then
            texX1 = 0
            texY1 = 0
            texX2 = layerInfo
                and min(layerInfo.tileWidth, layerInfo.layerWidth - bx * layerInfo.tileWidth)
                    / layerInfo.tileWidth
                or 1
            texY2 = layerInfo
                and min(layerInfo.tileHeight, layerInfo.layerHeight - by * layerInfo.tileHeight)
                    / layerInfo.tileHeight
                or 1

            local vx0 = bx * bw + x
            local vx1 = vx0
            local vx2 = vx0 + bw * texX2

            if vx1 < 0 then
                vx1 = 0
                texX1 = (vx1 - vx0) / bw
            end

            if vx2 > clipW then
                vx2 = clipW
                texX2 = (vx2 - vx0) / bw
            end

            local vy0 = by * bh + y
            local vy1 = vy0
            local vy2 = vy0 + bh * texY2

            if vy1 < 0 then
                vy1 = 0
                texY1 = (vy1 - vy0) / bh
            end

            if vy2 > clipH then
                vy2 = clipH
                texY2 = (vy2 - vy0) / bh
            end

            w = vx2 - vx1
            h = vy2 - vy1

            if w <= 0 or h <= 0 then
                frm:Hide()
            else
                frm:SetPoint("TOPLEFT", vx1, -vy1 - self.TitleH)
                frm:SetWidth(w)
                frm:SetHeight(h)
                frm:SetFrameLevel(level)

                frm.texture:SetTexCoord(texX1, texX2, texY1, texY2)

                -- Carbonite has this line commented out, so its brightness never applied.
                -- Applied as brightness (RGB), 0-100%.
                frm.texture:SetVertexColor(alpha, alpha, alpha, 1)

                frm:Show()
            end
        end

        bx = bx + 1

        if bx >= tilex then
            bx = 0
            by = by + 1
        end
    end

    for i = numtiles + 1, 150 do
        local frm = frms[i]
        if frm then frm:Hide() end
    end
end

-- Base layer: the continent backdrop (Carbonite's MoveCurZoneTiles, trimmed;
-- the name is Carbonite's). Draws the continent when the view needs more
-- than the current zone covers. This is its own geometric check: don't
-- share UpdateMiniFrames' radius formula, which is Terrain's alone. Gated
-- by DebugHideBase only.
function MinimapEngine:MoveCurZoneTiles()
    -- TileFrms belongs to the City / Dungeon map layer (UpdateAreaMap); it
    -- isn't cleared here.

    if not self.Cont then
        self:HideContinentFrames()
        return
    end

    -- The Azeroth view draws every continent.
    if self.ShowAllConts and self.ContFrms then
        local lvl = (self.Frm:GetFrameLevel() or 1) + BASE_LEVEL_OFFSET
        for cont, pool in pairs(self.ContFrms) do
            if self.DebugHideBase then
                self:HideZoneTileFrames(pool)
            else
                self:MoveZoneTiles(cont, 0, pool, self.BackgndAlpha or 1, lvl)
            end
        end
        return
    end

    local level = (self.Frm:GetFrameLevel() or 1) + BASE_LEVEL_OFFSET
    local info = self.MapInfo and self.MapInfo[self.Cont]
    local fileName = info and info.FileName
    local contPool = fileName and self.ContFrms and self.ContFrms[self.Cont]

    if contPool then
        local _, _, _, zw, zh = self:GetWorldZoneInfo(self.Cont, self.Zone)
        local scaleDraw = self.ScaleDraw
        if not scaleDraw or scaleDraw <= 0 then scaleDraw = 1 end
        local neededSpan = max(self.MapW or 0, self.MapH or 0) / scaleDraw

        if zw and zh and neededSpan > max(zw, zh) then
            if self.DebugHideBase then
                self:HideContinentFrames()
            else
                self:HideContinentFrames(self.Cont)
                self:MoveZoneTiles(self.Cont, 0, contPool, self.BackgndAlpha or 1, level)
            end
            return
        end
    end

    self:HideContinentFrames()
end

---------------------------------------------------------------------------------------
-- Saved layer switches (Settings > Map, profile.MapLayers), loaded into
-- the DebugHide* fields the engine reads every tick. A missing key means
-- shown, as in MapFilters.
---------------------------------------------------------------------------------------

local LAYER_FIELDS = {
    Base    = "DebugHideBase",
    Art     = "DebugHideArt",
    Terrain = "DebugHideTerrain",
    City    = "HideCityArt",
    Dungeon = "HideDungeonArt",
}

function MinimapEngine:LoadLayerSettings()
    local layers = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.MapLayers or {}
    for key, field in pairs(LAYER_FIELDS) do
        self[field] = layers[key] == false
    end
end

function MinimapEngine:IsLayerShown(key)
    local layers = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.MapLayers
    return not layers or layers[key] ~= false
end

function MinimapEngine:SetLayerShown(key, on)
    local field = LAYER_FIELDS[key]
    if not field then return end
    if AzerothAtlas.db and AzerothAtlas.db.profile then
        AzerothAtlas.db.profile.MapLayers = AzerothAtlas.db.profile.MapLayers or {}
        AzerothAtlas.db.profile.MapLayers[key] = on and true or false
    end
    self[field] = not on
end

---------------------------------------------------------------------------------------
-- Dungeon maps. Instances aren't in Carbonite's zone catalog, so each
-- dungeon floor is registered as a zone on a made-up continent
-- (DUNGEON_CONT), far from the real continents. Zoom, pan, follow, the
-- player marker and gotos then work unchanged, and UpdateAreaMap draws the
-- floor's map art (C_Map.GetMapArtLayerTextures).
--
-- Size: C_Map.GetMapWorldSize in yards / 4.575 when the client reports it,
-- else a typical dungeon size. It only affects the opening zoom and the
-- yard readouts.
---------------------------------------------------------------------------------------

local DUNGEON_CONT = 99
MinimapEngine.DUNGEON_CONT = DUNGEON_CONT

-- A dungeon opens fit to the window, then this many clicks of the window's
-- "+" further in (each click is two scroll steps: ZoomController:ScrollSteps(2)).
MinimapEngine.DUNGEON_OPEN_CLICKS = 3
function MinimapEngine.DungeonOpenScale(mapW, mapH, zw, zh)
    local scale = math.min(mapW / zw, mapH / zh) * .9
    local ScrollScale = AzerothAtlas.Modules.Map.ScrollScale
    if ScrollScale then
        -- The click count is a setting (Dungeon maps).
        local clicks = tonumber(AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.DungeonMapZoom)
            or MinimapEngine.DUNGEON_OPEN_CLICKS
        for _ = 1, math.max(0, math.min(8, clicks)) * 2 do scale = ScrollScale:Compute(scale, 1) end
    end
    return scale
end
local DUNGEON_DEFAULT_SCALE = 1.5   -- ~690 yards across

-- Entering a main city zooms in by this many "+" clicks (a setting; 0 =
-- off). Leaving restores the zoom, as for dungeons.
MinimapEngine.CITY_OPEN_CLICKS = 2
function MinimapEngine.CityClicks()
    local v = tonumber(AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.CityMapZoom)
    return math.max(0, math.min(6, v or MinimapEngine.CITY_OPEN_CLICKS))
end
function MinimapEngine.CityOpenScale(scale, clicks)
    local ScrollScale = AzerothAtlas.Modules.Map.ScrollScale
    if not (ScrollScale and scale) then return scale end
    for _ = 1, (clicks or MinimapEngine.CityClicks()) * 2 do scale = ScrollScale:Compute(scale, 1) end
    return scale
end

-- Battlegrounds and arenas have catalog rows in NxMapData but no continent.
-- They go on the instance canvas like a one-level dungeon: the client's map
-- art (UpdateAreaMap), players placed from that map's coordinates. If the
-- client returns no art, the old world-map tiles
-- (Interface\WorldMap\<file>\<file>1..12) are drawn instead.
local BATTLEGROUND_TILE_FILES = {
    [1459] = "AlteracValley",
    [1460] = "WarsongGulch",
    [1461] = "ArathiBasin",
}

local function battlegroundTiles(mapId)
    local file = BATTLEGROUND_TILE_FILES[mapId]
    if not file then return nil end
    local tiles = {}
    for n = 1, 12 do tiles[n] = "Interface\\WorldMap\\" .. file .. "\\" .. file .. n end
    return tiles
end

function MinimapEngine:RegisterInstanceMap(mapId)
    if not mapId or mapId == 0 then return nil end
    local inInstance, instType = IsInInstance()
    local battleground = instType == "pvp" or instType == "arena"
    if not inInstance or (instType ~= "party" and instType ~= "raid" and not battleground) then
        return nil
    end

    local winfo = self.MapWorldInfo[mapId] or {}
    -- The catalog's own size for a battleground (Carbonite's measured
    -- Scale) unless the client reports one.
    if winfo.CatalogScale == nil then winfo.CatalogScale = winfo.Scale or false end
    local scale = winfo.CatalogScale or DUNGEON_DEFAULT_SCALE
    if C_Map and C_Map.GetMapWorldSize then
        local ok, w = pcall(C_Map.GetMapWorldSize, mapId)
        if ok and type(w) == "number" and w > 10 then
            scale = w / 4.575 / 100
        end
    end

    self.MapInfo[DUNGEON_CONT] = self.MapInfo[DUNGEON_CONT]
        or { X = 100000, Y = 100000, Name = "Instance" }
    winfo.Scale = scale
    winfo.X = 0
    winfo.Y = 0
    winfo.Dungeon = true
    if battleground then
        winfo.Battleground = true
        winfo.FallbackTiles = winfo.FallbackTiles or battlegroundTiles(mapId)
    end
    if not winfo.Name then
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapId)
        winfo.Name = info and info.name
    end
    self.MapWorldInfo[mapId] = winfo

    self.MapZones[DUNGEON_CONT] = self.MapZones[DUNGEON_CONT] or {}
    local list = self.MapZones[DUNGEON_CONT]
    for _, id in ipairs(list) do
        if id == mapId then return DUNGEON_CONT end
    end
    list[#list + 1] = mapId
    return DUNGEON_CONT
end

---------------------------------------------------------------------------------------
-- Dungeon floors (levels), and WoW Forever's own dungeons.
--
-- A dungeon is a list of floors, built by ResolveDungeonMap on each
-- instance or floor change and kept in self.DungeonFloors:
--   { mapId, name, spec, posMap }
-- Every floor is its own zone on DUNGEON_CONT at the same origin, so the
-- floor being looked at is always drawn in the same space.
--
-- Two sources of floors:
--   1. The client's dungeon maps: the player's floor and its siblings from
--      C_Map's map group. Art and positions come from the client.
--   2. WoW Forever's new dungeons, which have no map art in the client.
--      Leatrix Maps ships art for them; when it's installed its art file
--      is drawn from its folder (never copied: third-party work Leatrix
--      uses with permission). CUSTOM_ART is Leatrix_Maps.lua's dungeonArt
--      rows. These floors get made-up map ids (CUSTOM_FLOOR_BASE +
--      instance * 10 + floor). The player is placed on one only when the
--      client reports a map of its own for that dungeon (posMap).
--
-- The floor shown is the player's (PlayerFloor) unless another was picked
-- on the level bar (ViewFloor; MinimapWindow:UpdateLevelBar). The player
-- marker and party dots show only on the floor they're on.
---------------------------------------------------------------------------------------

local CUSTOM_FLOOR_BASE = 900000
local LEATRIX_ART = "Interface\\AddOns\\Leatrix_Maps\\Leatrix_Maps_Dungeon_Art"
local LEATRIX_ATLAS_W, LEATRIX_ATLAS_H = 2048, 4096
-- [instance id] = { { x, y, h (default 683), file suffix, name, w, ah }, ... }
--   w, ah: the art file's size when it isn't LEATRIX_ATLAS_W x _H.
--   clientMap: the game's map of the level, when Leatrix's picture is
--     drawn in that map's frame (Scholomance): the level then keeps the
--     game's pins, rooms and the player's position (posMap), and is drawn
--     before the game's own art is looked at.
local CUSTOM_ART = {
    [2959] = { { x = 0, y = 1368, name = "City of Dalaran (1)" },
               { x = 1024, y = 1368, name = "City of Dalaran (2)" } },
    [2998] = { { x = 0, y = 2060 } },                  -- Excavation Site: Wetlands
    [2999] = { { x = 1024, y = 2060 } },               -- Ruins of Lordaeron
    [3065] = { { x = 0, y = 2752 } },                  -- The Hall of Thanes
    [2970] = { { x = 0, y = 0, file = "8" } },         -- The Drowned City
    [3039] = { { x = 1024, y = 0, file = "8" } },      -- Krol'dok Stronghold
    [2994] = { { x = 0, y = 684, file = "8" } },       -- Alcaz Prison
    [3001] = { { x = 1024, y = 2736, file = "7" } },   -- The Shaper's Terrace
    -- Scholomance's classic levels, which the game doesn't have (its maps
    -- 306-309 draw the Mists of Pandaria redesign). Leatrix Maps 1.60.39:
    -- Leatrix_Maps_Dungeon_Art, 4096x4096.
    [289] = { { x = 0, y = 0, w = 4096, ah = 4096, clientMap = 306, name = "The Reliquary" },
              { x = 1024, y = 0, w = 4096, ah = 4096, clientMap = 307, name = "Chamber of Summoning" },
              { x = 0, y = 683, w = 4096, ah = 4096, clientMap = 308, name = "The Upper Study" },
              { x = 1024, y = 683, w = 4096, ah = 4096, clientMap = 309, name = "Headmaster's Study" } },
}
local NO_FLOORS = {}

-- Dungeons whose game map isn't the dungeon you run, drawn from a picture
-- we ship when Leatrix Maps (CUSTOM_ART) isn't installed (Gfx/Dungeons/
-- Atlas). Scholomance: WoW Forever's client has only the Mists of Pandaria
-- redesign's art for its classic maps (306-309 draw the same tile files as
-- 476-479), while the dungeon, its bosses and every position source are
-- classic. The picture is Atlas's classic map (Atlas_ClassicWoW, GPL-2.0,
-- Dan Gilbert and the Atlas team; its credit kept in the corner), 1024x683
-- at the top of a 1024x1024 texture. One level, every floor on it; its
-- pins are hand-placed (Map/Data/DungeonExtraPins.lua, keyed by `pinKey`),
-- and the player isn't drawn on it (the game's position is for the levels).
-- The Barrow Deeps (3052), Forever's raid opened 2026-12-09: the game has no
-- map for it at all. The picture is the user's own render of the whole raid
-- from above (2026-12-10, "here is a barrow deeps raid map"), its grey
-- backdrop made dark, 1024x848 at the top of a 1024x1024 texture
-- (Gfx/Dungeons/Forever). Nothing is placed on it yet: no source has where
-- its bosses or ways in are. u2 / v2: the part of the texture the picture
-- fills (Scholomance's 683 / 1024 when left out). name: shown in the
-- Dungeons menu when no other table names the instance.
local BUNDLED_ART = {
    [289] = { { file = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Dungeons\\Atlas\\Scholomance",
                name = "Scholomance", pinKey = "Scholomance (Atlas)" } },
    [3052] = { { file = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Dungeons\\Forever\\BarrowDeeps",
                 name = "The Barrow Deeps", pinKey = "The Barrow Deeps (picture)", v2 = 848 / 1024 } },
}

-- Instances the big map treats as two dungeons (the user, 2026-12-07:
-- "seperate on the map system lower and upper black rock spire ... have it
-- on the map dungeon select as blackrock spire (upper) or (lower) so they
-- are together on the list"). One list of floors still, so the pins, rooms
-- and level links keep working; the Dungeons menu has an entry per wing, and
-- the level bar and its arrows keep to the wing of the level on show.
-- Wing 1: the game's own levels (Lower Blackrock Spire's six); wing 2: the
-- levels drawn from the old map tiles (Upper's three, GetInstanceTileFloors).
-- aliases: dungeon names (entrance pins, FDJ) that mean the wing.
local WING_SPLIT = {
    [229] = {
        { name = "Blackrock Spire (Lower)", aliases = { "Blackrock Spire", "Lower Blackrock Spire" } },
        { name = "Blackrock Spire (Upper)", aliases = { "Blackrock Spire", "Upper Blackrock Spire" } },
    },
}

local function floorWing(f)
    return (f and f.tile) and 2 or 1
end

local leatrixState
local function leatrixInstalled()
    if leatrixState == nil then
        leatrixState = false
        local getInfo = (C_AddOns and C_AddOns.GetAddOnInfo) or GetAddOnInfo
        if getInfo then
            local ok, name, _, _, _, reason = pcall(getInfo, "Leatrix_Maps")
            leatrixState = ok and name ~= nil and reason ~= "MISSING" or false
        end
        if _G.LeaMapsDB ~= nil or _G.LeaMapsLC ~= nil then leatrixState = true end
    end
    return leatrixState
end

local function readable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

-- Forever Dungeon Journal's data: every Forever dungeon's level art, plus
-- boss, entrance and level-exit positions (drawn by DungeonPins.lua). Read
-- from our bundled snapshot (Map/Data/DungeonJournalData.lua, art in
-- Gfx/Dungeons/FDJ/; see DungeonJournalSnapshot.lua), never from the FDJ
-- addon. Only dungeons whose every level is its own texture are taken; the
-- classic ones come from the client's own tiles.
function MinimapEngine:GetFDJDungeon(instanceID)
    local fdj = AzerothAtlas.DungeonJournal
    if type(fdj) ~= "table" or type(fdj.DUNGEON_MAPS) ~= "table" then return nil end
    local name = instanceID and type(fdj.INSTANCE_ID_TO_DUNGEON) == "table"
        and fdj.INSTANCE_ID_TO_DUNGEON[instanceID]
    if type(name) ~= "string" then return nil end
    local data = fdj.DUNGEON_MAPS[name]
    if not data then
        local alt = name:match("^The (.+)$") or ("The " .. name)
        data, name = fdj.DUNGEON_MAPS[alt], alt
    end
    if type(data) ~= "table" or type(data.floors) ~= "table" or not data.floors[1] then return nil end
    for _, f in ipairs(data.floors) do
        if type(f) ~= "table" or type(f.texture) ~= "string" then return nil end
    end
    return data, name
end

-- FDJ's entry and level for one of the game's dungeon maps (the classic
-- dungeons, whose levels FDJ keys by uiMapID; wings such as "Scarlet
-- Monastery: Library" are entries of their own): data, level, entry name.
local fdjByClientMap = {}
function MinimapEngine:GetFDJForClientMap(mapId)
    local fdj = AzerothAtlas.DungeonJournal
    if type(fdj) ~= "table" or type(fdj.DUNGEON_MAPS) ~= "table" or not mapId then return nil end
    local hit = fdjByClientMap[mapId]
    if hit == nil then
        hit = false
        for name, data in pairs(fdj.DUNGEON_MAPS) do
            local floors = type(data) == "table" and type(data.floors) == "table" and data.floors or {}
            for i, f in ipairs(floors) do
                if type(f) == "table" and f.uiMapID == mapId then
                    hit = { data, i, name }
                    break
                end
            end
            if hit then break end
        end
        fdjByClientMap[mapId] = hit
    end
    if hit then return hit[1], hit[2], hit[3] end
    return nil
end

-- The game's world map tiles of a dungeon map (12 of them, 4 across 3
-- down), by its legacy map file (NxMapData's migration table, e.g.
-- WailingCaverns floor 1 -> Interface\WorldMap\WailingCaverns\
-- WailingCaverns1_1..12). The client returns no C_Map art for dungeon
-- maps, but these files exist.
local function legacyTiles(mapId)
    local Map = AzerothAtlas.Map
    if not Map or not Map.GetLegacyMapInfo then return nil end
    local ok, _, floorNum, mapFile = pcall(Map.GetLegacyMapInfo, Map, mapId)
    if not ok or type(mapFile) ~= "string" then return nil end
    local base = "Interface\\WorldMap\\" .. mapFile .. "\\" .. mapFile
        .. ((floorNum and floorNum > 0) and floorNum or "") .. "_"
    local tiles = {}
    for n = 1, 12 do tiles[n] = base .. n end
    return tiles
end

-- Art specs: which file, and which rectangle of it (0-1 texcoords) is
-- the level's map.
local function fdjSpec(name, i, f)
    return { path = f.texture, u1 = 0, u2 = f.texRight or 1, v1 = 0, v2 = f.texBottom or 1,
        fdjName = name, fdjFloor = i }
end

local function leatrixSpec(s)
    local h = s.h or 683
    local aw, ah = s.w or LEATRIX_ATLAS_W, s.ah or LEATRIX_ATLAS_H
    return {
        path = LEATRIX_ART .. (s.file or ""),
        u1 = (s.x + .5) / aw, u2 = (s.x + 1024 - .5) / aw,
        v1 = (s.y + .5) / ah, v2 = (s.y + h - .5) / ah,
        -- In the game map's frame: its pins, rooms and hand-kept spots apply.
        clientMap = s.clientMap, gameFrame = s.clientMap and true or nil,
    }
end

-- An outdoor zone in the static catalog (as opposed to a dungeon floor).
function MinimapEngine:IsOutdoorMap(mapId)
    local cont = mapId and self:FindContinent(mapId)
    return cont ~= nil and cont ~= DUNGEON_CONT
end

local function registerFloor(self, mapId, name, spec, posMap, blank)
    local scale = DUNGEON_DEFAULT_SCALE
    local sizeMap = posMap or (not spec and mapId)
    if sizeMap and C_Map and C_Map.GetMapWorldSize then
        local ok, w = pcall(C_Map.GetMapWorldSize, sizeMap)
        if ok and type(w) == "number" and w > 10 then scale = w / 4.575 / 100 end
    end
    self.MapInfo[DUNGEON_CONT] = self.MapInfo[DUNGEON_CONT]
        or { X = 100000, Y = 100000, Name = "Instance" }
    local winfo = self.MapWorldInfo[mapId] or {}
    winfo.Scale, winfo.X, winfo.Y, winfo.Dungeon = scale, 0, 0, true
    winfo.CustomArt, winfo.PosMap, winfo.Blank = spec, posMap, blank
    if name and name ~= "" then
        winfo.Name = name
    elseif not winfo.Name and not spec then
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapId)
        winfo.Name = info and info.name
    end
    self.MapWorldInfo[mapId] = winfo
    self.MapZones[DUNGEON_CONT] = self.MapZones[DUNGEON_CONT] or {}
    local list = self.MapZones[DUNGEON_CONT]
    for _, id in ipairs(list) do
        if id == mapId then return end
    end
    list[#list + 1] = mapId
end

-- A client map that is a dungeon floor: Blizzard's map types Dungeon (4),
-- Micro (5) and Orphan (6). Not the world, a continent or a zone. Inside
-- The Drowned City the client reports no map and falls back to 947, the
-- whole world.
local function isDungeonMapType(mapId)
    if not mapId or mapId == 0 or not C_Map.GetMapInfo then return false end
    local ok, info = pcall(C_Map.GetMapInfo, mapId)
    local t = ok and info and info.mapType
    return type(t) == "number" and t >= 4
end

function MinimapEngine:BuildDungeonFloors(instanceID, playerMap)
    -- Classic levels the game has no picture of (Scholomance): Leatrix's
    -- when it's installed, else the one we ship.
    local framed = instanceID and CUSTOM_ART[instanceID]
    if framed and framed[1].clientMap and leatrixInstalled() then
        local custom = {}
        for i, s in ipairs(framed) do
            custom[i] = {
                mapId = CUSTOM_FLOOR_BASE + instanceID * 10 + i, name = s.name, spec = leatrixSpec(s),
                posMap = s.clientMap,
            }
        end
        return custom
    end
    local bundled = instanceID and BUNDLED_ART[instanceID]
    if bundled then
        local custom = {}
        for i, b in ipairs(bundled) do
            custom[i] = {
                mapId = CUSTOM_FLOOR_BASE + instanceID * 10 + i, name = b.name,
                spec = { path = b.file, u1 = 0, u2 = b.u2 or 1, v1 = 0, v2 = b.v2 or 683 / 1024, pinKey = b.pinKey },
            }
        end
        return custom
    end
    local dungeonMap = playerMap and playerMap ~= 0 and not self:IsOutdoorMap(playerMap)
        and isDungeonMapType(playerMap) and playerMap or nil
    local floors
    if dungeonMap then
        floors = {}
        local members
        if C_Map.GetMapGroupID and C_Map.GetMapGroupMembersInfo then
            local ok, group = pcall(C_Map.GetMapGroupID, dungeonMap)
            if ok and readable(group) and group then
                local ok2, list = pcall(C_Map.GetMapGroupMembersInfo, group)
                if ok2 and type(list) == "table" and #list > 0 then members = list end
            end
        end
        if members then
            for _, m in ipairs(members) do
                if m.mapID then floors[#floors + 1] = { mapId = m.mapID, name = m.name } end
            end
        end
        if #floors == 0 then floors[1] = { mapId = dungeonMap } end
        local art = self:GetArtLayerTextures(dungeonMap, 1)
        if art and art[1] then return floors end
    end
    -- The game names no map inside the instance: use a classic dungeon's maps
    -- from the room data (DungeonRooms.lua).
    local listed = not dungeonMap and self.GetInstanceClientFloors and self:GetInstanceClientFloors(instanceID)
    if listed and listed[1] then
        local art = self:GetArtLayerTextures(listed[1], 1)
        floors = {}
        for i, id in ipairs(listed) do
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(id)
            local name = info and info.name
            if art and art[1] then
                floors[i] = { mapId = id, name = name }
            elseif i <= 9 then
                -- No art from C_Map: FDJ's own picture of this level if it
                -- has one (Wailing Caverns' full original cave), else the
                -- game's tiles. clientMap: the room data and FDJ's bosses
                -- know the level by this id.
                local data, level, fdjName = self:GetFDJForClientMap(id)
                local f = data and data.floors[level]
                -- FDJ keys some dungeons' levels by picture rather than the game's map
                -- (Zul'Farrak, 219), and the game has no old tiles for them. A dungeon FDJ
                -- draws wholly from its own pictures, with as many levels as the game's
                -- maps: use its picture.
                if not f then
                    local own, ownName = self:GetFDJDungeon(instanceID)
                    if own and #own.floors == #listed then
                        data, level, fdjName, f = own, i, ownName, own.floors[i]
                    end
                end
                local spec
                if f and type(f.texture) == "string" then
                    spec = fdjSpec(fdjName, level, f)
                else
                    local tiles = legacyTiles(id)
                    spec = tiles and { tiles = tiles, fdjName = fdjName, fdjFloor = level }
                end
                if spec then
                    spec.clientMap = id
                    local wing = fdjName and fdjName:match(": (.+)$")
                    floors[#floors + 1] = { mapId = CUSTOM_FLOOR_BASE + instanceID * 10 + i,
                        name = wing or (f and f.label) or name, spec = spec }
                end
            end
        end
        if floors[1] then return floors end
        floors = nil
    end
    local fdjData, fdjName = self:GetFDJDungeon(instanceID)
    if fdjData then
        local custom = {}
        for i, f in ipairs(fdjData.floors) do
            custom[i] = {
                mapId = CUSTOM_FLOOR_BASE + instanceID * 10 + i,
                name = f.label or (#fdjData.floors > 1 and ("Level " .. i)) or fdjName,
                spec = fdjSpec(fdjName, i, f),
                posMap = (#fdjData.floors == 1) and dungeonMap or nil,
            }
        end
        return custom
    end
    local spec = instanceID and CUSTOM_ART[instanceID]
    if spec and leatrixInstalled() then
        local custom = {}
        for i, s in ipairs(spec) do
            custom[i] = {
                mapId = CUSTOM_FLOOR_BASE + instanceID * 10 + i, name = s.name, spec = leatrixSpec(s),
                posMap = (#spec == 1) and dungeonMap or nil,
            }
        end
        return custom
    end
    if not floors and instanceID and (spec or (AzerothAtlas.QuestData and AzerothAtlas.QuestData.Instances
            and AzerothAtlas.QuestData.Instances[instanceID])) then
        floors = { { mapId = CUSTOM_FLOOR_BASE + instanceID * 10 + 1, blank = true,
            name = select(1, GetInstanceInfo()), posMap = dungeonMap } }
    end
    return floors
end

-- Called from RefreshCurrentZone every tick. Inside a dungeon: the map
-- id of the floor to treat as the player's zone. Otherwise nil.
function MinimapEngine:ResolveDungeonMap(rawMap)
    local inInstance, instType = IsInInstance()
    local instanceID = tonumber((select(8, GetInstanceInfo())))
    -- A dungeon picked from the big map's menu while outside it.
    local browsing = self.BrowseInstance
    if browsing then inInstance, instType, instanceID = true, "party", browsing end
    local known = instanceID and (CUSTOM_ART[instanceID]
        or (AzerothAtlas.QuestData and AzerothAtlas.QuestData.Instances
            and AzerothAtlas.QuestData.Instances[instanceID]))
    -- A battleground is one map of its own, not a dungeon with levels
    -- (RegisterInstanceMap) - even if its instance id is in a table here.
    local battleground = instType == "pvp" or instType == "arena"
    if battleground or (not known and (not inInstance or (instType ~= "party" and instType ~= "raid"))) then
        if self.DungeonFloors or self.DungeonKey then
            self.DungeonFloors, self.DungeonKey, self.DungeonInstance = nil, nil, nil
            self.ViewFloor, self.PlayerFloor, self.RoomFloorKnown = nil, nil, nil
            self.MapFloorKnown = nil
        end
        return nil
    end
    local best = not browsing and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil
    if not readable(best) then best = nil end
    local playerMap = (best and isDungeonMapType(best)) and best or nil
    local key = tostring(instanceID) .. ":" .. tostring(playerMap)
    if key ~= self.DungeonKey then
        local oldFloor, oldInstance = self.PlayerFloor, self.DungeonInstance
        self.DungeonKey, self.DungeonInstance = key, instanceID
        local floors = self:BuildDungeonFloors(instanceID, playerMap)
        -- Levels the game has no map for, drawn from its old map tiles (Upper
        -- Blackrock Spire; DungeonRooms.lua).
        local tiles = self.GetInstanceTileFloors and self:GetInstanceTileFloors(instanceID)
        if tiles then
            if not floors or (#floors == 1 and floors[1].blank) then floors = {} end
            local n = #floors
            for k, t in ipairs(tiles) do
                floors[n + k] = { mapId = CUSTOM_FLOOR_BASE + instanceID * 10 + math.min(9, n + k), name = t.name,
                    spec = { tiles = t.tiles, fdrFloor = t.id }, tile = true }
            end
        end
        self.DungeonFloors = floors
        self.PlayerFloor = nil
        for i, f in ipairs(floors or NO_FLOORS) do
            registerFloor(self, f.mapId, f.name, f.spec, f.posMap, f.blank)
            if f.mapId == playerMap or (f.posMap and f.posMap == playerMap) then
                self.PlayerFloor = i
            end
        end
        -- Whether the game's map told us the level. A Forever dungeon drawn from
        -- FDJ's pictures (The Drowned City and Atal'Byzal) can report a map that
        -- matches none of its levels; then the room decides.
        self.MapFloorKnown = self.PlayerFloor ~= nil
        -- A new dungeon, or the player changed floor: show where they are.
        if oldInstance ~= instanceID or oldFloor ~= self.PlayerFloor then
            self.ViewFloor = nil
        end
        -- Upper Blackrock Spire picked from the Dungeons menu: its first level.
        if browsing and self.BrowseWing and WING_SPLIT[instanceID] then
            for n, f in ipairs(floors or NO_FLOORS) do
                if floorWing(f) == self.BrowseWing then
                    self.ViewFloor = (n ~= 1) and n or nil
                    break
                end
            end
        end
    end
    -- No map from the game, or one that isn't any of the levels: the
    -- room it names tells the level (DungeonRooms.lua). Kept while
    -- between named rooms.
    local useRoom = not browsing and not (playerMap and self.MapFloorKnown)
    local roomLevel = useRoom and self.GetRoomLevel and self:GetRoomLevel(self.DungeonFloors)
    if roomLevel then
        self.RoomFloorKnown = true
        if roomLevel ~= self.PlayerFloor then
            self.PlayerFloor, self.ViewFloor = roomLevel, nil
        end
    elseif playerMap and self.MapFloorKnown then
        self.RoomFloorKnown = nil
    end
    local floors = self.DungeonFloors
    if not floors or not floors[1] then return nil end
    return floors[self.PlayerFloor or 1].mapId
end

-- Index of the floor being looked at, or nil outside a dungeon.
function MinimapEngine:GetViewFloorIndex()
    local floors = self.DungeonFloors
    if not floors or not floors[1] or self.Cont ~= DUNGEON_CONT then return nil end
    local i = self.ViewFloor or self.PlayerFloor or 1
    if i > #floors then i = #floors end
    return i
end

-- Map id of the floor being looked at (the player's zone outside a dungeon).
function MinimapEngine:GetViewMapId()
    local i = self:GetViewFloorIndex()
    return i and self.DungeonFloors[i].mapId or self.MapId
end

function MinimapEngine:IsViewingPlayerFloor()
    return self.ViewFloor == nil or not self:GetViewFloorIndex()
end

-- Shows floor i (nil: back to the player's own floor), fitted to the window.
function MinimapEngine:SetViewFloor(i)
    if i == nil then self.CaveView = nil end   -- back to the cave picked for you
    local floors = self.DungeonFloors
    if not floors or not floors[1] then return end
    if i then i = max(1, min(#floors, i)) end
    if i and i == (self.PlayerFloor or 1) then i = nil end
    if i == self.ViewFloor then return end
    self.ViewFloor = i
    local mapId = self:GetViewMapId()
    local _, x, y, zw, zh = self:GetWorldZoneInfo(DUNGEON_CONT, mapId)
    local ZoomController = AzerothAtlas.Modules.Map.ZoomController
    if ZoomController and x and zw > 0 and self.MapW and self.MapH then
        -- Centre on the player only when they're really on this level. Back on
        -- "their" level while browsing from outside, or when the game named no
        -- level, their position is elsewhere and would give an empty view.
        local onLevel = self.PlayerFloor ~= nil and not self:IsBrowsing()
        if i or self.PlyrPosUnknown or not onLevel then
            ZoomController:Move(x + zw / 2, y + zh / 2, min(self.MapW / zw, self.MapH / zh) * .9, 10)
        elseif self.PlyrX then
            ZoomController:Move(self.PlyrX, self.PlyrY, nil, 10)
        end
    end
end

-- The wing (WING_SPLIT) of floor i (default: the one on show) of the
-- dungeon on show, and its first and last floor. Not a split dungeon: nil,
-- and every floor.
function MinimapEngine:FloorWing(i)
    local floors = self.DungeonFloors
    if not floors or not floors[1] then return nil end
    if not WING_SPLIT[self.DungeonInstance] then return nil, 1, #floors end
    i = i or self:GetViewFloorIndex() or 1
    local wing, lo, hi = floorWing(floors[i]), nil, nil
    for n, f in ipairs(floors) do
        if floorWing(f) == wing then
            lo = lo or n
            hi = n
        end
    end
    return wing, lo or 1, hi or #floors
end

-- The wings of an instance the big map lists as two dungeons, or nil.
function MinimapEngine:GetWingSplit(instanceID)
    return instanceID and WING_SPLIT[instanceID] or nil
end

function MinimapEngine:StepViewFloor(delta)
    local i = self:GetViewFloorIndex()
    if i then
        -- Not past the wing's ends (Lower / Upper Blackrock Spire).
        local _, lo, hi = self:FloorWing(i)
        if lo and (i + delta < lo or i + delta > hi) then return end
        self:SetViewFloor(i + delta)
        return
    end
    self:StepCaveView(delta)   -- overlapping cave maps
end

-- The map id to ask C_Map for the player's position on a floor: the
-- floor itself, or for a Forever dungeon's art floor the client map it
-- matches (nil when there is none).
function MinimapEngine:GetPositionMap(mapId)
    local winfo = mapId and self.MapWorldInfo[mapId]
    if winfo and (winfo.CustomArt or winfo.Blank) then return winfo.PosMap end
    return mapId
end

-- A unit's own map id -> the floor it is on, or nil.
function MinimapEngine:FloorForMap(map)
    for _, f in ipairs(self.DungeonFloors or NO_FLOORS) do
        if f.mapId == map or (f.posMap and f.posMap == map) then return f.mapId end
    end
    return nil
end

-- One Forever-dungeon floor: a single frame showing its part of
-- Leatrix's art sheet, clipped to the map window like a terrain tile.
-- A level drawn from the game's world map tiles: 12 tiles of 256 px,
-- 4 across 3 down, the map being their top-left 1002x668 (the layout
-- Forever Dungeon Routes' MapView.lua uses for the same files).
local TILE_PX, TILE_MAP_W, TILE_MAP_H = 256, 1002, 668
function MinimapEngine:DrawTileFloor(mapId, s)
    local frms = self.CustomTileFrms or {}
    self.CustomTileFrms = frms
    local _, zx, zy, zw, zh = self:GetWorldZoneInfo(DUNGEON_CONT, mapId)
    if not zx then return end
    local lvl = (self.Frm:GetFrameLevel() or 1) + CITY_LEVEL_OFFSET
    for i = 1, 12 do
        local frm = frms[i]
        if not frm then
            frm = self:CreateMiniFrame()
            frms[i] = frm
        end
        local id = s.tiles[i]
        if id then
            local row, col = math.floor((i - 1) / 4), (i - 1) % 4
            local w = math.min(TILE_PX, TILE_MAP_W - col * TILE_PX)
            local h = math.min(TILE_PX, TILE_MAP_H - row * TILE_PX)
            if frm.tileId ~= id then
                frm.texture:SetTexture(id)
                frm.tileId = id
            end
            frm:SetFrameLevel(lvl)
            local db = self.DungeonBrightness or 1
            frm.texture:SetVertexColor(db, db, db, 1)
            if self:ClipFrameTL(frm, zx + col * TILE_PX / TILE_MAP_W * zw, zy + row * TILE_PX / TILE_MAP_H * zh,
                    w / TILE_MAP_W * zw, h / TILE_MAP_H * zh) then
                -- 0-1 over the visible part of the used w x h corner.
                local ulx, uly, _, lly, urx = frm.texture:GetTexCoord()
                local su, sv = w / TILE_PX, h / TILE_PX
                frm.texture:SetTexCoord(ulx * su, urx * su, uly * sv, lly * sv)
            end
        else
            frm:Hide()
        end
    end
end

local function hideTileFloor(self)
    for _, f in ipairs(self.CustomTileFrms or {}) do f:Hide() end
end

function MinimapEngine:DrawCustomFloor(mapId, winfo)
    if winfo.CustomArt and winfo.CustomArt.tiles then
        if self.CustomArtFrm then self.CustomArtFrm:Hide() end
        return self:DrawTileFloor(mapId, winfo.CustomArt)
    end
    hideTileFloor(self)
    local frm = self.CustomArtFrm
    if not frm then
        frm = self:CreateMiniFrame()
        self.CustomArtFrm = frm
    end
    local s = winfo.CustomArt
    local path = s.path
    if frm.path ~= path then
        frm.texture:SetTexture(path)
        frm.path = path
    end
    frm:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + CITY_LEVEL_OFFSET)
    local db = self.DungeonBrightness or 1
    frm.texture:SetVertexColor(db, db, db, 1)
    local _, zx, zy, zw, zh = self:GetWorldZoneInfo(DUNGEON_CONT, mapId)
    if not zx or not self:ClipFrameTL(frm, zx, zy, zw, zh) then return end
    -- ClipFrameTL left 0-1 coords for the visible part of the floor;
    -- map them into the floor's rectangle on the art sheet.
    local ulx, uly, _, lly, urx = frm.texture:GetTexCoord()
    local u1, u2, v1, v2 = s.u1, s.u2, s.v1, s.v2
    frm.texture:SetTexCoord(u1 + ulx * (u2 - u1), u1 + urx * (u2 - u1),
        v1 + uly * (v2 - v1), v1 + lly * (v2 - v1))
end

function MinimapEngine:HideCustomFloor()
    if self.CustomArtFrm then self.CustomArtFrm:Hide() end
    hideTileFloor(self)
end

---------------------------------------------------------------------------------------
-- Cave and mine maps. Forever ships Blizzard's open-world cave map art but
-- doesn't place it. Map/Data/CaveMaps.lua (Tools/one_off_imports/gen_cave_maps.py, from MoP
-- Classic's tables) gives each cave's rectangle in its zone and the
-- instance portals in it. Caves Blizzard drew no map for are built from the
-- game's indoor minimap pictures (Map/Data/CaveMapsBuilt.lua,
-- Tools/one_off_imports/gen_wmo_cave_maps.py; Shadow Hold, 2026-12-03): their own art,
-- cols x rows tiles filling the rectangle, and a footprint (`mask`) so only
-- the cave itself counts as inside, not every indoor spot in the rectangle.
--
-- When the player is indoors (IsIndoors, or the game reporting the
-- continent: ZoneUnderPlayer) inside a cave's rectangle, its 12 tiles are
-- laid over the zone there and its portals marked. The game picks between
-- overlapping cave maps by the WMO group you're in, which addons can't see:
-- the smallest rectangle holding the player wins and is kept while it
-- still holds them; the level bar flips between the others (StepViewFloor
-- -> StepCaveView). Rectangles are tested in continent coordinates, so a
-- cave works whichever zone the game says you're in (Blackrock Mountain
-- straddles two). Hidden with the dungeon map (HideDungeonArt).
---------------------------------------------------------------------------------------
local CAVE_GRACE = 2          -- seconds a cave stays up after IsIndoors() blinks off at its mouth
local CAVE_PORTAL_SIZE = 22
local CAVE_PORTAL_ICON = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconPortal"

-- Cave mouths. No source places them, so they're recorded: inside a cave's
-- rectangle, where IsIndoors() flips and stays flipped CAVE_EXIT_HOLD
-- seconds (it blinks at the mouth) is a way in or out. Saved per account
-- (AzerothAtlasDB.global.CaveExits), merged within CAVE_EXIT_MERGE zone
-- percent; checked ones are copied to Map/Data/CaveExits.lua for everyone.
-- /aatlas cave exit marks one by hand; /aatlas cave forget drops this
-- cave's recorded ones.
local CAVE_EXIT_SIZE = 20
local CAVE_EXIT_ICON = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconCaveExit"
local CAVE_EXIT_HOLD = 3      -- seconds the indoors flag must stay flipped
local CAVE_EXIT_MERGE = 1.0   -- zone percent: closer than this is the same mouth
local CAVE_EXIT_MARGIN = 2    -- zone percent past a cave's rectangle that still counts as its mouth
MinimapEngine.CAVE_EXIT_HOLD = CAVE_EXIT_HOLD

local function round2(v) return math.floor(v * 100 + 0.5) / 100 end

-- Is zone percent x, y at cave c (its rectangle, give or take the margin)?
local function nearCave(c, x, y)
    return x >= c.l - CAVE_EXIT_MARGIN and x <= c.r + CAVE_EXIT_MARGIN
        and y >= c.t - CAVE_EXIT_MARGIN and y <= c.b + CAVE_EXIT_MARGIN
end
MinimapEngine.NearCave = nearCave

-- The recorded mouths, { [zone] = { {x, y, n}, ... } }; a session table
-- when the saved variables aren't there (tests).
function MinimapEngine:CaveExitStore()
    local db = AzerothAtlas.db and AzerothAtlas.db.global
    if db then
        db.CaveExits = db.CaveExits or {}
        return db.CaveExits
    end
    self.CaveExitsSession = self.CaveExitsSession or {}
    return self.CaveExitsSession
end

-- Records a mouth at zone percent x, y (merged into one already close) of
-- the cave with id `cave` (nil: any cave whose rectangle it's near).
function MinimapEngine:AddCaveExit(zone, x, y, cave)
    local store = self:CaveExitStore()
    local list = store[zone] or {}
    store[zone] = list
    x, y = round2(x), round2(y)
    for _, e in ipairs(list) do
        if math.abs(e[1] - x) <= CAVE_EXIT_MERGE and math.abs(e[2] - y) <= CAVE_EXIT_MERGE
            and (e.cave == cave or cave == nil
                or (e.cave == nil and self:CaveExitOwner(zone, e) == self:CaveExitOwner(zone, { cave = cave }))) then
            local n = e[3] or 1
            e[1], e[2], e[3] = round2((e[1] * n + x) / (n + 1)), round2((e[2] * n + y) / (n + 1)), n + 1
            e.cave = e.cave or cave     -- an old untagged mouth takes the cave's name
            return e
        end
    end
    list[#list + 1] = { x, y, 1, cave = cave }
    return list[#list]
end

-- Every mouth known for cave c: { {x, y, recorded}, ... }. The shipped
-- hand-placed ones first (Map/Data/CaveExits.lua), then the recorded ones,
-- then the doorways in its own model (Map/Data/CaveDoors.lua,
-- Tools/one_off_imports/gen_cave_insides.py); one within CAVE_EXIT_MERGE
-- of an earlier one is the same mouth. A hand-placed or recorded mouth
-- belongs to one cave (CaveExitOwner: where caves' rectangles overlap, as
-- Shadow Hold's and the Shrine of the Deceiver's do); the model's doorways
-- are listed under their own cave.
function MinimapEngine:CaveExitsFor(c)
    local out = {}
    local lists = { (AzerothAtlas.CaveExits or {})[c.zone] or {}, self:CaveExitStore()[c.zone] or {},
        (AzerothAtlas.CaveDoors or {})[c.id] or {} }
    for pass, list in ipairs(lists) do
        for _, e in ipairs(list or {}) do
            if nearCave(c, e[1], e[2]) and (pass == 3 or self:CaveExitOwner(c.zone, e) == c.name) then
                local dup
                for _, o in ipairs(out) do
                    if math.abs(o[1] - e[1]) <= CAVE_EXIT_MERGE and math.abs(o[2] - e[2]) <= CAVE_EXIT_MERGE then dup = true end
                end
                if not dup then out[#out + 1] = { e[1], e[2], pass == 2 } end
            end
        end
    end
    return out
end

-- The player's spot in zone percent of the first cave here: zone, x, y, caves.
function MinimapEngine:PlayerCaveSpot()
    local here = self:CavesAtPlayer()
    local r = here and here[1]
    if not r then return nil end
    return r.cave.zone, (self.PlyrX - r.zx) / r.zw * 100, (self.PlyrY - r.zy) / r.zh * 100, here
end

-- Watches IsIndoors() for the flip at a cave's mouth (UpdateCaveState):
-- where it flips inside a cave's rectangle and settles the other way
-- (held CAVE_EXIT_HOLD seconds) is a mouth. A blink - off and back on -
-- settles where it started, so it isn't one.
function MinimapEngine:WatchCaveMouth(now)
    local raw = (IsIndoors and IsIndoors()) and true or false
    if self.CaveSettled == nil then self.CaveSettled = raw end
    if raw ~= self.CaveRawIndoor then
        self.CaveRawIndoor = raw
        self.CaveFlip = nil
        if raw ~= self.CaveSettled and not (UnitOnTaxi and UnitOnTaxi("player")) then
            local zone, x, y, here = self:PlayerCaveSpot()
            if zone then self.CaveFlip = { at = now, zone = zone, x = x, y = y, cave = here[1].cave.id } end
        end
        self.CaveFlipAt = now
    elseif raw ~= self.CaveSettled and now - (self.CaveFlipAt or now) >= CAVE_EXIT_HOLD then
        self.CaveSettled = raw
        local f = self.CaveFlip
        self.CaveFlip = nil
        if f then self:AddCaveExit(f.zone, f.x, f.y, f.cave) end
    end
end

-- Is engine position x, y on a built cave's footprint (rows of cells over
-- its rectangle, "#" = cave art), give or take CAVE_MASK_SLACK cells (8
-- yards round its edge and doorway)? Blizzard's caves have none: all of
-- the rectangle counts.
local CAVE_MASK_SLACK = 2
local function inCaveMask(r, x, y)
    local mask = r.cave.mask
    if not mask then return true end
    local j = math.floor((y - r.y) / r.h * #mask) + 1
    local i = math.floor((x - r.x) / r.w * #mask[1]) + 1
    for jj = j - CAVE_MASK_SLACK, j + CAVE_MASK_SLACK do
        local row = mask[jj]
        if row then
            for ii = math.max(1, i - CAVE_MASK_SLACK), i + CAVE_MASK_SLACK do
                if row:byte(ii) == 35 then return true end
            end
        end
    end
    return false
end
MinimapEngine.InCaveMask = inCaveMask

-- Is zone percent x, y on built cave c's footprint, give or take
-- CAVE_MASK_SLACK cells (inCaveMask, without the engine's rectangles)?
local function onCaveMaskPct(c, x, y)
    local mask = c.mask
    local j = math.floor((y - c.t) / (c.b - c.t) * #mask) + 1
    local i = math.floor((x - c.l) / (c.r - c.l) * #mask[1]) + 1
    for jj = j - CAVE_MASK_SLACK, j + CAVE_MASK_SLACK do
        local row = mask[jj]
        if row then
            for ii = math.max(1, i - CAVE_MASK_SLACK), i + CAVE_MASK_SLACK do
                if row:byte(ii) == 35 then return true end
            end
        end
    end
    return false
end

-- Which cave a mouth e ({x, y, cave = id?}, zone percent of `zone`)
-- belongs to, by name (a cave's maps share their mouths), or nil. A tagged
-- one: the cave it names. An untagged one (shipped, or recorded before
-- mouths were tagged): the cave it's in - a built cave whose footprint holds
-- it, then a Blizzard cave whose rectangle does, then a built cave's
-- rectangle, then the nearest within CAVE_EXIT_MARGIN; the smaller
-- rectangle on a tie. One mouth, one cave: Shadow Hold's, recorded before
-- 2026-12-03, had drawn the Shrine of the Deceiver's pin on it (the user:
-- "Shrine of the Deceiver does not have a cave icon on the map").
local caveExitOwners = setmetatable({}, { __mode = "k" })
function MinimapEngine:CaveExitOwner(zone, e)
    local caves = AzerothAtlas.CaveMaps or {}
    if e.cave ~= nil then
        for _, c in ipairs(caves) do
            if c.id == e.cave then return c.name end
        end
        return nil
    end
    local x, y = e[1], e[2]
    local hit = caveExitOwners[e]
    if hit and hit[1] == x and hit[2] == y and hit[3] == zone then return hit[4] end
    local best, bestTier, bestScore
    for _, c in ipairs(caves) do
        if c.zone == zone and nearCave(c, x, y) then
            local inRect = x >= c.l and x <= c.r and y >= c.t and y <= c.b
            local tier, score
            if c.mask and inRect and onCaveMaskPct(c, x, y) then
                tier = 1
            elseif inRect then
                tier = c.mask and 3 or 2
            else
                tier = 4
            end
            if tier < 4 then
                score = (c.r - c.l) * (c.b - c.t)
            else
                local dx = math.max(c.l - x, 0, x - c.r)
                local dy = math.max(c.t - y, 0, y - c.b)
                score = dx * dx + dy * dy
            end
            if not best or tier < bestTier or (tier == bestTier and score < bestScore) then
                best, bestTier, bestScore = c, tier, score
            end
        end
    end
    local name = best and best.name
    caveExitOwners[e] = { x, y, zone, name }
    return name
end

-- The built cave (its CaveRects entry) whose footprint holds engine
-- position x, y in `zone`, or nil.
function MinimapEngine:BuiltCaveAt(zone, x, y)
    local cont = zone and self:FindContinent(zone)
    if not cont then return nil end
    for _, r in ipairs(self:CaveRects(cont)) do
        if r.cave.mask and r.cave.zone == zone and x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h
            and inCaveMask(r, x, y) then
            return r
        end
    end
    return nil
end

-- Is engine position x, y on cave c's footprint (an AzerothAtlas.CaveMaps
-- entry): in its rectangle and, for a built cave, on its own cells give or
-- take CAVE_MASK_SLACK? Quest parts inside a cave fold to its doorway
-- while it's closed (Quest/QuestCatalog.lua, FoldGeo).
function MinimapEngine:OnCaveFootprint(c, x, y)
    local cont = c and self:FindContinent(c.zone)
    if not cont then return false end
    for _, r in ipairs(self:CaveRects(cont)) do
        if r.cave == c then
            return x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h and inCaveMask(r, x, y)
        end
    end
    return false
end

-- Is the cave called `name` drawn on the map now (the player's, or one
-- opened from its pin)? Its quests then show where they really are.
function MinimapEngine:CaveMapOpen(name)
    return self.CaveDrawn ~= nil and self.CaveDrawn[name] == true
end

-- Is the player inside the cave called `name` (UpdateCaveState's caves
-- here)? Routing heads for the real spots then, not the doorway.
function MinimapEngine:PlayerInCave(name)
    for _, r in ipairs(self.CaveList or {}) do
        if r.cave.name == name then return true end
    end
    return false
end

-- Strips ({x1, y1, x2, y2, ...}, engine units, appended to `flat`) over
-- built cave r's own cells within `radius` of any of the points ({x, y,
-- x, y, ...}): an item dropping in the cave shaded on the cave itself,
-- not in round patches over the rock round it (Quest/QuestOverlay.lua;
-- the Blood Red Key in Shadow Hold, 2026-12-03).
function MinimapEngine:CaveFootprintStrips(flat, r, pts, radius)
    local mask = r.cave.mask
    local rows, cols = #mask, #mask[1]
    local ch, cw = r.h / rows, r.w / cols
    local r2 = radius * radius
    for j = 1, rows do
        local row = mask[j]
        local y1 = r.y + (j - 1) * ch
        local cy = y1 + ch / 2
        local x1
        for i = 1, cols + 1 do
            local on = false
            if i <= cols and row:byte(i) == 35 then
                local cx = r.x + (i - 0.5) * cw
                for k = 1, #pts, 2 do
                    local dx, dy = cx - pts[k], cy - pts[k + 1]
                    if dx * dx + dy * dy <= r2 then on = true break end
                end
            end
            if on and not x1 then
                x1 = r.x + (i - 1) * cw
            elseif not on and x1 then
                local n = #flat
                flat[n + 1], flat[n + 2], flat[n + 3], flat[n + 4] = x1, y1, r.x + (i - 1) * cw, y1 + ch
                x1 = nil
            end
        end
    end
end

-- Caves on continent `cont` as rectangles in the engine's coordinates.
function MinimapEngine:CaveRects(cont)
    local cache = self.CaveRectCache or {}
    self.CaveRectCache = cache
    if cache[cont] then return cache[cont] end
    local list = {}
    for _, c in ipairs(AzerothAtlas.CaveMaps or {}) do
        if self:FindContinent(c.zone) == cont then
            local _, zx, zy, zw, zh = self:GetWorldZoneInfo(cont, c.zone)
            if zx then
                -- Blizzard's art: 4 x 3 tiles, the map their top-left
                -- 1002 x 668. A built cave's: cols x rows tiles filling the
                -- rectangle, the empty ones not shipped (false here).
                local cols, rows = c.cols or 4, c.rows or 3
                local skip = {}
                for _, i in ipairs(c.empty or {}) do skip[i] = true end
                local tiles = {}
                for i = 1, cols * rows do tiles[i] = not skip[i] and (c.art .. "_" .. i) or false end
                list[#list + 1] = {
                    cave = c, tiles = tiles, cols = cols, rows = rows,
                    artW = c.cols and cols * TILE_PX or TILE_MAP_W, artH = c.rows and rows * TILE_PX or TILE_MAP_H,
                    zx = zx, zy = zy, zw = zw, zh = zh,
                    x = zx + c.l / 100 * zw, y = zy + c.t / 100 * zh,
                    w = (c.r - c.l) / 100 * zw, h = (c.b - c.t) / 100 * zh,
                }
            end
        end
    end
    cache[cont] = list
    return list
end

-- The cave rectangles holding the player, in data order (stable for the
-- level bar), or nil.
function MinimapEngine:CavesAtPlayer()
    local cont, x, y = self.PlyrCont, self.PlyrX, self.PlyrY
    if not cont or cont == DUNGEON_CONT or self.PlyrPosUnknown or not x or IsInInstance() then return nil end
    local out
    for _, r in ipairs(self:CaveRects(cont)) do
        if x >= r.x and x <= r.x + r.w and y >= r.y and y <= r.y + r.h and inCaveMask(r, x, y) then
            out = out or {}
            out[#out + 1] = r
        end
    end
    return out
end

-- Works out this tick's cave: self.CaveList (the caves here) and
-- self.CaveShown (the one drawn), or both nil.
function MinimapEngine:UpdateCaveState()
    local now = GetTime()
    self:WatchCaveMouth(now)
    if (IsIndoors and IsIndoors()) or self.ContinentZone then self.CaveIndoorAt = now end
    local list = self.CaveIndoorAt and now - self.CaveIndoorAt < CAVE_GRACE and self:CavesAtPlayer() or nil
    if not list then
        self.CaveList, self.CaveShown, self.CaveView = nil, nil, nil
        return nil
    end
    local function find(id)
        if not id then return nil end
        for _, r in ipairs(list) do if r.cave.id == id then return r end end
    end
    local shown = find(self.CaveView)
    if not shown then
        self.CaveView = nil
        shown = find(self.CaveShown and self.CaveShown.cave.id)
        if not shown then
            for _, r in ipairs(list) do
                if not shown or r.w * r.h < shown.w * shown.h then shown = r end
            end
        end
    end
    self.CaveList, self.CaveShown = list, shown
    return shown
end

-- Level bar arrows outside a dungeon: the other caves here.
function MinimapEngine:StepCaveView(delta)
    local list, shown = self.CaveList, self.CaveShown
    if not list or not shown or #list < 2 then return end
    for i, r in ipairs(list) do
        if r == shown then
            local j = max(1, min(#list, i + delta))
            self.CaveView = list[j].cave.id
            self.CaveShown = list[j]
            return
        end
    end
end

local function CavePortalOnEnter(frm)
    GameTooltip:SetOwner(frm, "ANCHOR_CURSOR")
    GameTooltip:SetText(frm.caveLabel or "?")
    GameTooltip:AddLine("Instance portal", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

local function CaveExitOnEnter(frm)
    GameTooltip:SetOwner(frm, "ANCHOR_CURSOR")
    GameTooltip:SetText("Cave entrance / exit")
    GameTooltip:AddLine(frm.caveExitRecorded and "Recorded when you walked through it"
        or "The way in and out of this cave", 0.7, 0.7, 0.7)
    GameTooltip:Show()
end

function MinimapEngine:HideCaveMap()
    for _, f in ipairs(self.CaveTileFrms or {}) do f:Hide() end
    for _, f in ipairs(self.CavePortalFrms or {}) do f:Hide() end
    for _, f in ipairs(self.CaveExitFrms or {}) do f:Hide() end
    self.CaveDrawn, self.CaveDrawnKey = nil, ""
end

-- The cave opened from its world-map pin (BrowseTo("cave")), as
-- UpdateCaveState's rectangle, or nil.
function MinimapEngine:BrowsedCave()
    local id = self.BrowseCave
    if not id or not self.Cont then return nil end
    for _, r in ipairs(self:CaveRects(self.Cont)) do
        if r.cave.id == id then return r end
    end
    return nil
end

-- Draws the cave picked by UpdateCaveState, when the map is showing the
-- player's own surroundings (not a dungeon, city map or another zone).
function MinimapEngine:UpdateCaveMap()
    local r = self:UpdateCaveState()
    local caves = self.CaveList
    -- A cave opened from its pin on the big map.
    if self.BrowseCave then
        r = self:BrowsedCave()
        caves = r and { r } or nil
        if not r or self.HideDungeonArt or self.MapId ~= r.cave.zone then
            self:HideCaveMap()
            return
        end
    else
        local viewMap = self:GetViewMapId()
        if not r or self.HideDungeonArt or self:IsBrowsing() or self.Cont ~= self.PlyrCont
            or self:GetAreaMapKind(viewMap) then
            self:HideCaveMap()
            return
        end
    end
    -- The caves drawn, by name: their world-map pins step aside, and their
    -- quests show where they are instead of at the doorway (CaveDrawnKey
    -- changes when they do, for the quest pins' and areas' caches).
    self.CaveDrawn = {}
    local names = {}
    for _, cr in ipairs(caves) do
        if not self.CaveDrawn[cr.cave.name] then names[#names + 1] = cr.cave.name end
        self.CaveDrawn[cr.cave.name] = true
    end
    table.sort(names)
    self.CaveDrawnKey = table.concat(names, ";")
    local frms = self.CaveTileFrms or {}
    self.CaveTileFrms = frms
    local lvl = (self.Frm:GetFrameLevel() or 1) + CITY_LEVEL_OFFSET
    local db = self.DungeonBrightness or 1
    -- Every tile gets a frame, an empty one hidden, so the list has no
    -- holes (HideCaveMap walks it with ipairs).
    local n = r.cols * r.rows
    for i = 1, n do
        local frm = frms[i]
        if not frm then
            frm = self:CreateMiniFrame()
            frms[i] = frm
        end
        local id = r.tiles[i]
        if not id then
            frm:Hide()
        else
            local row, col = math.floor((i - 1) / r.cols), (i - 1) % r.cols
            local w = math.min(TILE_PX, r.artW - col * TILE_PX)
            local h = math.min(TILE_PX, r.artH - row * TILE_PX)
            if frm.tileId ~= id then
                frm.texture:SetTexture(id)
                frm.tileId = id
            end
            frm:SetFrameLevel(lvl)
            frm.texture:SetVertexColor(db, db, db, 1)
            if self:ClipFrameTL(frm, r.x + col * TILE_PX / r.artW * r.w, r.y + row * TILE_PX / r.artH * r.h,
                    w / r.artW * r.w, h / r.artH * r.h) then
                local ulx, uly, _, lly, urx = frm.texture:GetTexCoord()
                local su, sv = w / TILE_PX, h / TILE_PX
                frm.texture:SetTexCoord(ulx * su, urx * su, uly * sv, lly * sv)
            end
        end
    end
    for i = n + 1, #frms do frms[i]:Hide() end

    -- Every portal of every cave here, so both Maraudon portals show
    -- whichever side's map is up.
    local pfrms = self.CavePortalFrms or {}
    self.CavePortalFrms = pfrms
    local n = 0
    local size = CAVE_PORTAL_SIZE * (self.PoiIconScale or 1)
    local plvl = (self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET
    local done = {}
    for _, cr in ipairs(caves) do
        for _, p in ipairs(cr.cave.portals or {}) do
            if not done[p[1]] then
                done[p[1]] = true
                n = n + 1
                local frm = pfrms[n]
                if not frm then
                    frm = self:CreateMiniFrame()
                    frm.texture:SetTexture(CAVE_PORTAL_ICON)
                    frm:EnableMouse(true)
                    frm:SetScript("OnEnter", CavePortalOnEnter)
                    frm:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    pfrms[n] = frm
                end
                frm.caveLabel = p[1]
                frm.texture:SetVertexColor(p[4] or 1, p[5] or 1, p[6] or 1, 1)
                if self:ClipFrameW(frm, cr.zx + p[2] / 100 * cr.zw, cr.zy + p[3] / 100 * cr.zh, size, size) then
                    frm:SetFrameLevel(plvl)
                end
            end
        end
    end
    for i = n + 1, #pfrms do pfrms[i]:Hide() end

    -- The ways in and out (recorded, or Map/Data/CaveExits.lua).
    local efrms = self.CaveExitFrms or {}
    self.CaveExitFrms = efrms
    local en = 0
    local esize = CAVE_EXIT_SIZE * (self.PoiIconScale or 1)
    local seen = {}
    for _, cr in ipairs(caves) do
        for _, e in ipairs(self:CaveExitsFor(cr.cave)) do
            local key = cr.cave.zone .. ":" .. e[1] .. ":" .. e[2]
            if not seen[key] then
                seen[key] = true
                en = en + 1
                local frm = efrms[en]
                if not frm then
                    frm = self:CreateMiniFrame()
                    frm.texture:SetTexture(CAVE_EXIT_ICON)
                    frm:EnableMouse(true)
                    frm:SetScript("OnEnter", CaveExitOnEnter)
                    frm:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    efrms[en] = frm
                end
                frm.caveExitRecorded = e[3]
                if self:ClipFrameW(frm, cr.zx + e[1] / 100 * cr.zw, cr.zy + e[2] / 100 * cr.zh, esize, esize) then
                    frm:SetFrameLevel(plvl)
                end
            end
        end
    end
    for i = en + 1, #efrms do efrms[i]:Hide() end
end

-- /aatlas cave [exit|forget]
AzerothAtlas.Core.SlashCommands:Register("cave", function(rest)
    local E = MinimapEngine
    local function say(msg)
        if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff33ff99Azeroth Atlas|r: " .. msg) end
    end
    local zone, x, y, here = E:PlayerCaveSpot()
    if not zone then
        say("you're not inside a cave's map here.")
        return
    end
    rest = (rest or ""):lower()
    if rest == "exit" then
        E:AddCaveExit(zone, x, y, here[1].cave.id)
        say(("marked a way in / out here (%.1f, %.1f)."):format(x, y))
    elseif rest == "forget" then
        local list = E:CaveExitStore()[zone] or {}
        local n = 0
        for i = #list, 1, -1 do
            for _, r in ipairs(here) do
                if nearCave(r.cave, list[i][1], list[i][2]) and E:CaveExitOwner(zone, list[i]) == r.cave.name then
                    table.remove(list, i)
                    n = n + 1
                    break
                end
            end
        end
        say(("forgot %d recorded way(s) in / out of this cave."):format(n))
    else
        local parts = {}
        for _, e in ipairs(E:CaveExitsFor(here[1].cave)) do
            parts[#parts + 1] = ("%.1f, %.1f%s"):format(e[1], e[2], e[3] and " (recorded)" or "")
        end
        say(("in %s at %.1f, %.1f. Ways in / out: %s. /aatlas cave exit marks one here, /aatlas cave forget clears the recorded ones.")
            :format(here[1].cave.name, x, y, #parts > 0 and table.concat(parts, "; ") or "none yet"))
    end
end, "cave [exit|forget] - mark a cave's way in / out where you stand, or clear the recorded ones")

---------------------------------------------------------------------------------------
-- City / Dungeon map layer. Inside a main city (MapWorldInfo rows flagged
-- City) or a dungeon, that place's own map art is drawn over Terrain and
-- under Service, so it's the main map; each can be switched off in
-- Settings > Map to fall back to Terrain alone.
--
-- This is Carbonite's city handling: TileFrms filled from
-- GetArtLayerTextures(mapId, 1) and placed with MoveZoneTiles.
---------------------------------------------------------------------------------------

function MinimapEngine:GetAreaMapKind(mapId)
    local winfo = mapId and self.MapWorldInfo and self.MapWorldInfo[mapId]
    if not winfo then return nil end
    if winfo.City then return "City" end
    if winfo.Dungeon then return "Dungeon" end
    return nil
end

function MinimapEngine:UpdateAreaMap()
    local mapId = self:GetViewMapId()
    local kind = self.Cont and self:GetAreaMapKind(mapId)
    if not kind or (kind == "City" and self.HideCityArt)
        or (kind == "Dungeon" and self.HideDungeonArt) then
        self:HideZoneTileFrames(self.TileFrms)
        self:HideCustomFloor()
        return
    end

    local winfo = self.MapWorldInfo[mapId]
    if winfo and winfo.Blank then
        self:HideZoneTileFrames(self.TileFrms)
        self:HideCustomFloor()
        return
    end
    if winfo and winfo.CustomArt then
        self:HideZoneTileFrames(self.TileFrms)
        self:DrawCustomFloor(mapId, winfo)
        return
    end
    self:HideCustomFloor()

    if self.AreaArtMapId ~= mapId then
        local now = GetTime()
        if self.AreaArtRetryMapId == mapId and now < (self.AreaArtRetryAt or 0) then
            self:HideZoneTileFrames(self.TileFrms)
            return
        end
        local textures = self:GetArtLayerTextures(self:GetArtSourceMapID(mapId), 1)
        if (not textures or not textures[1]) and winfo and winfo.FallbackTiles then
            -- A battleground the client gives no art for: after a few tries, its old
            -- world-map tiles. The player's position still comes from its own map.
            winfo.ArtMisses = (winfo.ArtMisses or 0) + 1
            if winfo.ArtMisses >= 3 then
                winfo.CustomArt = { tiles = winfo.FallbackTiles }
                winfo.PosMap = mapId
                self:HideZoneTileFrames(self.TileFrms, true)
                self:DrawCustomFloor(mapId, winfo)
                return
            end
        end
        if not textures or not textures[1] then
            -- Map art can arrive a moment after a loading screen - try
            -- again in a second rather than giving up on this map.
            self.AreaArtRetryMapId, self.AreaArtRetryAt = mapId, now + 1
            self:HideZoneTileFrames(self.TileFrms, true)
            return
        end
        local n = min(#textures, 150)
        for i = 1, 150 do
            local frm = self.TileFrms[i]
            if frm then
                frm.texture:SetTexture(i <= n and textures[i] or nil)
            end
        end
        self.CurWorldTileCount = n
        self.AreaArtMapId = mapId
        self.AreaArtRetryMapId = nil
    end

    -- City and dungeon maps' own brightness sliders.
    local bright = (kind == "City" and self.CityBrightness) or (kind == "Dungeon" and self.DungeonBrightness) or 1
    self:MoveZoneTiles(self.Cont, mapId, self.TileFrms, bright,
        (self.Frm:GetFrameLevel() or 1) + CITY_LEVEL_OFFSET)
end

---------------------------------------------------------------------------------------
-- Window title: the location, written like Titan Panel's Location button
-- ("Zone - Subzone"), then the player's coordinates. Speed is shown at the
-- map's bottom left (MinimapWindow.SpeedText).
---------------------------------------------------------------------------------------

function MinimapEngine:UpdateTitle()
    local win = self.Win
    if not win then return end

    local zone = GetRealZoneText and GetRealZoneText() or ""
    if zone == "" then zone = GetZoneText and GetZoneText() or "" end
    local sub = GetSubZoneText and GetSubZoneText() or ""
    local title = zone
    if sub ~= "" and sub ~= zone then
        title = (zone ~= "" and (zone .. " - ") or "") .. sub
    end
    if not self.PlyrPosUnknown and self.PlyrRZX and self.PlyrRZY then
        title = ("%s  |cffa0a0a0%.1f, %.1f|r"):format(title, self.PlyrRZX, self.PlyrRZY)
    end
    if self:IsBrowsing() then
        title = ("|cffffd100%s|r  |cffa0a0a0(you: %s)|r"):format(self.BrowseName or "?", title)
    end
    if title ~= self._LastTitle then
        self._LastTitle = title
        win:SetTitle(title)
    end

    local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
    local speedText = MinimapWindow and MinimapWindow.SpeedText
    if speedText then
        local text = "Speed: stopped"
        if self.PlyrSpeed and self.PlyrSpeed > 0 then
            local pct = self.PlyrSpeed / 6.4 * 100 - 100
            if math.abs(pct) < .5 then pct = 0 end
            text = ("Speed %+.0f%%"):format(pct)
        end
        if text ~= self._LastSpeed then
            self._LastSpeed = text
            speedText:SetText(text)
        end
    end
end

---------------------------------------------------------------------------------------
-- Auto-scale (Carbonite's NXAutoScaleOn block in Nx.Map:Update). While
-- there is somewhere to go, the view centres between the player and that
-- place and zooms so both stay on screen, re-fitting as the player closes
-- in; when the destination goes, the earlier zoom comes back. All three
-- trails can run at once, so the one fitted is, in order: goto, corpse,
-- quest.
--
-- Carbonite's math: the player-to-target distance spans half the window
-- on its tighter axis, each step at most halves or doubles the zoom, and
-- the result is clamped to the Auto Scale Min/Max settings.
---------------------------------------------------------------------------------------

function MinimapEngine:GetAutoScaleTarget()
    if self.GotoWX and self.GotoCont == self.Cont then
        return self.GotoWX, self.GotoWY
    end
    if self.CorpseWX and self.CorpseCont == self.Cont then
        return self.CorpseWX, self.CorpseWY
    end
    local Routing, Core = AzerothAtlas.Modules.Map.QuestLink:Get("Routing"), AzerothAtlas.Modules.Map.QuestLink:Get("Core")
    local t = Routing and Routing.Target
    if t and t.x and t.cont == self.Cont and not t.inside
        and not (Core and Core:Opt("RouteTrail") == false) then
        return t.x, t.y
    end
    return nil
end

local AUTOSCALE_MIN_DISTANCE = .1

function MinimapEngine:AutoScaleTarget()
    local ZoomController = AzerothAtlas.Modules.Map.ZoomController
    local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
    if not ZoomController or not MinimapWindow then return false end
    local opts = MinimapWindow:DB().profile

    local tx, ty
    if opts.AutoScale ~= false then
        tx, ty = self:GetAutoScaleTarget()
    end

    if not tx then
        if self.ScaleBeforeTarget then
            ZoomController:Move(self.PlyrX, self.PlyrY, self.ScaleBeforeTarget, 30)
            self.ScaleBeforeTarget = nil
            return true
        end
        return false
    end

    if not self.ScaleBeforeTarget then
        self.ScaleBeforeTarget = self.Scale
    end

    local mX = (tx + self.PlyrX) * .5
    local mY = (ty + self.PlyrY) * .5
    local dx = max(math.abs(tx - self.PlyrX), AUTOSCALE_MIN_DISTANCE)
    local dy = max(math.abs(ty - self.PlyrY), AUTOSCALE_MIN_DISTANCE)
    local scale = min(self.MapW / dx, self.MapH / dy) * .5

    local cur = self.Scale or 1
    scale = max(min(scale, cur * 2), cur / 2)
    scale = max(min(scale, opts.AutoScaleMax or 4), opts.AutoScaleMin or .05)

    ZoomController:Move(mX, mY, scale, 30)
    return true
end

---------------------------------------------------------------------------------------
-- Terrain: close-zoom detail tiles. Frames tiled with the client's 256 px
-- minimap textures (Map/Data/MinimapTiles.lua's FileDataIDs, the same art
-- the real minimap draws from), positioned from MapPosXDraw/Y like any
-- tile layer. Carbonite's UpdateMiniFrames/CreateMiniFrame/HideMiniFrames/
-- ClipFrameTL, flat view only (no View3D).
--
-- Drawn every tick at every zoom. DETAIL_SCALE only decides whether the
-- coarser layers are also drawn; it doesn't switch this one off. Terrain
-- draws above Art Map (TERRAIN_TILE_LEVEL_OFFSET), as in Carbonite.
---------------------------------------------------------------------------------------

-- Most tiles the Terrain grid builds along one side, however big the
-- window or far out the zoom: caps the worst case at MAX_DETAIL_RADIUS^2
-- tiles (Carbonite's DetailSize slider maximum). The side actually used is
-- worked out each tick in UpdateMiniFrames from the window's size and zoom.
local MAX_DETAIL_RADIUS = 40
local MIN_DETAIL_RADIUS = 2

-- Extra tiles per axis to absorb UpdateMiniFrames' centring round-off;
-- without them a hairline gap can show at the window's edge.
local DETAIL_SAFETY_MARGIN = 2

-- Zoom threshold for the coarser layers only (MoveCurZoneTiles vs
-- HideZoneTileFrames in Update()). Carbonite's NXDetailScale default.
-- Terrain doesn't depend on it.
local DETAIL_SCALE = 4

function MinimapEngine:CreateMiniFrame()
    local tf = CreateFrame("Frame", nil, self.Frm)
    local t = tf:CreateTexture()
    tf.texture = t
    t:SetAllPoints(tf)
    t:SetSnapToPixelGrid(false)
    t:SetTexelSnappingBias(0)
    return tf
end

function MinimapEngine:HideMiniFrames()
    for i = 1, #self.MiniFrms do
        self.MiniFrms[i]:Hide()
    end
end

-- Carbonite's ClipFrameTL, flat half only, without its ScrollingFrm
-- micro-tile special case (a tile under .3 px simply hides). texMaxX/Y
-- (optional) scale the texcoords for overlay art that isn't a power of two
-- (UpdateOverlay); other callers don't pass them.
function MinimapEngine:ClipFrameTL(frm, bx, by, w, h, texMaxX, texMaxY)
    local scale = self.ScaleDraw

    local bw = w * scale
    local clipW = self.MapW
    local x = (bx - self.MapPosXDraw) * scale + clipW * .5

    local texX1, texX2 = 0, 1
    local vx1 = x
    local vx2 = x + bw

    if vx1 < 0 then
        vx1 = 0
        texX1 = (vx1 - x) / bw
    end
    if vx2 > clipW then
        vx2 = clipW
        texX2 = (vx2 - x) / bw
    end

    w = vx2 - vx1
    if w <= 0 then
        frm:Hide()
        return false
    end

    local bh = h * scale
    local clipH = self.MapH
    local y = (by - self.MapPosYDraw) * scale + clipH * .5

    local texY1, texY2 = 0, 1
    local vy1 = y
    local vy2 = y + bh

    if vy1 < 0 then
        vy1 = 0
        texY1 = (vy1 - y) / bh
    end
    if vy2 > clipH then
        vy2 = clipH
        texY2 = (vy2 - y) / bh
    end

    h = vy2 - vy1
    if h <= 0 then
        frm:Hide()
        return false
    end

    frm:SetPoint("TOPLEFT", vx1, -vy1 - self.TitleH)
    frm:SetWidth(w)
    frm:SetHeight(h)
    if texMaxX and texMaxY then
        texX1 = texX1 * texMaxX
        texX2 = texX2 * texMaxX
        texY1 = texY1 * texMaxY
        texY2 = texY2 * texMaxY
    end
    frm.texture:SetTexCoord(texX1, texX2, texY1, texY2)
    frm:Show()
    return true
end

-- Frame pool for the zones' revealed art (UpdateOverlay), from Carbonite's
-- GetIconNI/HideExtraIcons. Reset every tick, unlike the zone-scoped icon
-- pools, because how many regions are drawn changes with the view.
local MAX_OVERLAY_FRAMES = 1500 -- Carbonite's ceiling

function MinimapEngine:GetOverlayFrame(levelAdd)
    self.OverlayFrms = self.OverlayFrms or {}
    local frms = self.OverlayFrms
    local pos = frms.Next or 1
    if pos > MAX_OVERLAY_FRAMES then pos = MAX_OVERLAY_FRAMES end
    local f = frms[pos]
    if not f then
        f = self:CreateMiniFrame()
        frms[pos] = f
    end
    f:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + ART_MAP_LEVEL_OFFSET + (levelAdd or 0))
    f.texture:SetVertexColor(1, 1, 1, 1)
    f.texture:SetTexCoord(0, 1, 0, 1)
    frms.Next = pos + 1
    return f
end

function MinimapEngine:HideExtraOverlayFrames()
    local frms = self.OverlayFrms
    if not frms then return end
    for n = (frms.Next or 1), (frms.Used or 0) do
        if frms[n] then frms[n]:Hide() end
    end
end

-- Hides every overlay frame. Use this, not HideExtraOverlayFrames, when the
-- overlay must disappear (Art Map off, or zoomed in past DETAIL_SCALE):
-- HideExtraOverlayFrames only trims frames past the last draw's count, so
-- with UpdateZoneOverlays skipped it hides nothing and the art sticks.
function MinimapEngine:HideAllOverlayFrames()
    local frms = self.OverlayFrms
    if not frms then return end
    local count = (frms.Next or 1) - 1
    for n = 1, count do
        if frms[n] then frms[n]:Hide() end
    end
    frms.Used = 0
    frms.Next = 1
end

-- Carbonite's GetWorldZoneScale. The BaseMap redirect is unused by our data
-- but harmless.
function MinimapEngine:GetWorldZoneScale(mapId)
    local winfo = self.MapWorldInfo[mapId]
    if winfo and winfo.BaseMap then
        winfo = self.MapWorldInfo[winfo.BaseMap]
    end
    if winfo and winfo.Scale then
        return winfo.Scale
    end
    return 10.02
end

-- Caches for the revealed art (Carbonite's): they save splitting strings
-- and API calls for every region of every zone, every tick.
local OverlayCache = {
    layerInfo = {},
    exploredTextures = {},
    parsedOverlays = {},
    lastExploredCheck = {},
}

local function GetParsedOverlay(txFolder, txName, whxyStr)
    local cacheKey = txFolder .. txName
    local cached = OverlayCache.parsedOverlays[cacheKey]
    if cached then
        return cached
    end

    local oX, oY, txW, txH = Nx.Split(",", whxyStr)
    local arTx
    if string.find(txName, ",") then
        arTx = { Nx.Split(",", txName) }
    elseif tonumber(txName) then
        arTx = { txName }
    end

    cached = {
        oX = tonumber(oX),
        oY = tonumber(oY),
        txW = tonumber(txW),
        txH = tonumber(txH),
        arTx = arTx,
        whxyKey = oX .. "," .. oY .. "," .. txW .. "," .. txH,
    }
    OverlayCache.parsedOverlays[cacheKey] = cached
    return cached
end

function MinimapEngine:GetCachedLayerInfo(mapId)
    local artMapID = self:GetArtSourceMapID(mapId)
    local artID = C_Map and C_Map.GetMapArtID and C_Map.GetMapArtID(artMapID) or artMapID
    local cached = OverlayCache.layerInfo[mapId]
    if cached and cached.artID == artID then
        return cached.info
    end

    local layers = self:GetArtLayers(artMapID)
    if not layers or not layers[1] then
        return nil
    end

    local layerInfo = layers[1]
    OverlayCache.layerInfo[mapId] = { artID = artID, info = layerInfo }
    return layerInfo
end

function MinimapEngine:GetCachedExploredTextures(mapId, forceRefresh)
    local now = GetTime()
    local lastCheck = OverlayCache.lastExploredCheck[mapId] or 0

    if not forceRefresh and (now - lastCheck) < 2 and OverlayCache.exploredTextures[mapId] then
        return OverlayCache.exploredTextures[mapId]
    end

    local exploredWHXY = {}
    local explored = C_MapExplorationInfo and C_MapExplorationInfo.GetExploredMapTextures
        and C_MapExplorationInfo.GetExploredMapTextures(mapId)
    if explored then
        for i, ex in ipairs(explored) do
            local key = ex.offsetX .. "," .. ex.offsetY .. "," .. ex.textureWidth .. "," .. ex.textureHeight
            exploredWHXY[key] = true
        end
    end

    OverlayCache.exploredTextures[mapId] = exploredWHXY
    OverlayCache.lastExploredCheck[mapId] = now
    return exploredWHXY
end

-- Always draw every region at full brightness: no exploration lookup. This
-- server's exploration data never matches Carbonite's overlay catalog, so
-- the dimming pass showed every zone as unexplored.
local SHOW_UNEXPLORED = true
local UNEXPLORED_ALPHA = .35

-- The zones' revealed art: the Art Map layer, over Base's continent
-- backdrop. The current zone at bright = 1, the continent's other zones at
-- .8 (UpdateZoneOverlays). Trimmed from Carbonite's UpdateOverlay: no
-- instance canvas, Quel'Thalas, battleground or phasing branches, no
-- underscore-combined regions. Keeps the numeric fileID branch: Eastern
-- Plaguelands' regions are keyed by fileIDs
-- (e.g. ["271518,271527,2212703,2212704"]).
function MinimapEngine:UpdateOverlay(mapId, bright, noUnexplored)
    if mapId == nil or mapId == 0 or mapId == -1 then
        return
    end

    local wzone = self.MapWorldInfo[mapId]
    if wzone and wzone.City then
        DebugOverlayLog(mapId, "wzone.City set, skipping")
        return
    end
    local txFolder = (wzone and wzone.Overlay) or ""
    local overlays = self.ZoneOverlays and self.ZoneOverlays[txFolder]
    if not overlays then
        DebugOverlayLog(mapId, "no overlays (wzone=%s txFolder=%q ZoneOverlays=%s)",
            tostring(wzone ~= nil), txFolder, tostring(self.ZoneOverlays ~= nil))
        return
    end

    local unex
    if not noUnexplored and (not overlays or not SHOW_UNEXPLORED) then
        if not (wzone and wzone.Explored) then
            unex = true
        end
    end

    local path = "Interface\\Worldmap\\" .. txFolder .. "\\"
    local alpha = self.BackgndAlpha or 1
    local unExAl = self.UnexploredBrightness or UNEXPLORED_ALPHA     -- a slider
    local exploredWHXY = unex and self:GetCachedExploredTextures(mapId) or {}

    local layerInfo = self:GetCachedLayerInfo(mapId)
    if not layerInfo then
        local artMapID = self:GetArtSourceMapID(mapId)
        DebugOverlayLog(mapId, "no layerInfo (overlays found, txFolder=%q, artMapID=%s, C_Map.GetMapArtLayers=%s)",
            txFolder, tostring(artMapID),
            tostring(C_Map and C_Map.GetMapArtLayers ~= nil))
        return
    end
    DebugOverlayLog(mapId, "OK txFolder=%q regions=%d tileW=%s tileH=%s layerW=%s layerH=%s",
        txFolder, (function() local n=0 for _ in pairs(overlays) do n=n+1 end return n end)(),
        tostring(layerInfo.tileWidth), tostring(layerInfo.tileHeight),
        tostring(layerInfo.layerWidth), tostring(layerInfo.layerHeight))
    local TILE_SIZE_WIDTH = layerInfo.tileWidth
    local TILE_SIZE_HEIGHT = layerInfo.tileHeight
    local layerWidth = layerInfo.layerWidth
    local layerHeight = layerInfo.layerHeight
    local zoneScale = self:GetWorldZoneScale(mapId)
    local worldPerPixelX = zoneScale * 100 / layerWidth
    local worldPerPixelY = zoneScale * 100 / (1.5 * layerHeight)

    local scale = self.ScaleDraw or 1
    local minVisibleSize = scale < 0.15 and 128 or (scale < 0.3 and 64 or 0)

    local dbgDrawn, dbgClipped, dbgDimmed, dbgBright = 0, 0, 0, 0

    for oName, whxyStr in pairs(overlays) do
        if oName ~= "dynamic" then
            local parsed = GetParsedOverlay(txFolder, oName, whxyStr)
            local oX, oY = parsed.oX, parsed.oY
            local txW, txH = parsed.txW, parsed.txH
            local arTx = parsed.arTx
            local whxyKey = parsed.whxyKey

            if not (txW < minVisibleSize and txH < minVisibleSize) then
                local lev = 0
                local brt = bright
                local txName = path .. oName

                if exploredWHXY[whxyKey] then
                    oX = oX - 10000
                end

                if unex then
                    if oX < 0 then
                        oX = oX + 10000
                    else
                        brt = unExAl
                        lev = 1
                    end
                end

                if brt == unExAl then dbgDimmed = dbgDimmed + 1 else dbgBright = dbgBright + 1 end

                local bW = ceil(txW / TILE_SIZE_WIDTH)
                local bH = ceil(txH / TILE_SIZE_HEIGHT)
                local txIndex = 1

                for bY = 0, bH - 1 do
                    local txPixelH, txFileH
                    if bY < bH - 1 then
                        txPixelH, txFileH = TILE_SIZE_HEIGHT, TILE_SIZE_HEIGHT
                    else
                        txPixelH = txH % TILE_SIZE_HEIGHT
                        if txPixelH == 0 then txPixelH = TILE_SIZE_HEIGHT end
                        txFileH = 16
                        while txFileH < txPixelH do txFileH = txFileH * 2 end
                    end

                    for bX = 0, bW - 1 do
                        local txPixelW, txFileW
                        if bX < bW - 1 then
                            txPixelW, txFileW = TILE_SIZE_WIDTH, TILE_SIZE_WIDTH
                        else
                            txPixelW = txW % TILE_SIZE_WIDTH
                            if txPixelW == 0 then txPixelW = TILE_SIZE_WIDTH end
                            txFileW = 16
                            while txFileW < txPixelW do txFileW = txFileW * 2 end
                        end

                        local f = self:GetOverlayFrame(lev)
                        local wx, wy = self:GetWorldPos(mapId,
                            (oX + bX * TILE_SIZE_WIDTH) / layerWidth * 100,
                            (oY + bY * TILE_SIZE_HEIGHT) / layerHeight * 100)

                        if wx and self:ClipFrameTL(f, wx, wy,
                                txPixelW * worldPerPixelX,
                                txPixelH * worldPerPixelY,
                                txPixelW / txFileW,
                                txPixelH / txFileH) then

                            f.texture:SetColorTexture(1, 0, 0, 0)

                            if arTx then
                                local textureID = arTx[txIndex]
                                f.texture:SetTexture(tonumber(textureID) or textureID)
                            else
                                f.texture:SetTexture(txName .. txIndex)
                            end
                            f.texture:SetVertexColor(brt, brt, brt, alpha)
                            dbgDrawn = dbgDrawn + 1
                        else
                            dbgClipped = dbgClipped + 1
                        end

                        txIndex = txIndex + 1
                    end
                end
            end
        end
    end

    DebugOverlayLog(mapId, "done bright=%s unex=%s dimmedRegions=%d brightRegions=%d drawnTiles=%d clippedTiles=%d",
        tostring(bright), tostring(unex), dbgDimmed, dbgBright, dbgDrawn, dbgClipped)
end

-- Draws every zone of the current continent, not just visited ones: the
-- whole map shows as revealed (self.MapZones[self.Cont]). Carbonite inlines
-- a narrower version of this loop in UpdateZones.
function MinimapEngine:UpdateZoneOverlays()
    self.OverlayFrms = self.OverlayFrms or {}
    self.OverlayFrms.Used = (self.OverlayFrms.Next or 1) - 1
    self.OverlayFrms.Next = 1

    local zones = self.Cont and self.MapZones and self.MapZones[self.Cont]
    if zones then
        for _, zoneId in ipairs(zones) do
            if zoneId ~= self.MapId then
                self:UpdateOverlay(zoneId, .8, true)
            end
        end
    end
    -- And every other continent's zones in the Azeroth view.
    if self.ShowAllConts then
        for cont = 1, self.ContCnt or 0 do
            if cont ~= self.Cont then
                for _, zoneId in ipairs(self.MapZones[cont] or {}) do
                    self:UpdateOverlay(zoneId, .8, true)
                end
            end
        end
    end
    if self.MapId then
        self:UpdateOverlay(self.MapId, 1)
    end

    self:HideExtraOverlayFrames()
end

-- Carbonite's UpdateMiniFrames, flat view. miniT/basex/basey come from
-- GetMiniInfo (Map/Data/MinimapRuntime.lua). Called every tick at every
-- zoom.
--
-- The grid's side (`blks`) is worked out every tick from the window's
-- visible extent (MapW/MapH / ScaleDraw), capped at MAX_DETAIL_RADIUS. A
-- fixed size left gaps at the edges of big or zoomed-out windows.
--
-- Never dims itself: no automatic fade (a deliberate choice; don't add
-- one). Brightness is only the Terrain slider (self.TerrainBrightness,
-- MapContextMenu.lua), separate from Art Map's.
function MinimapEngine:UpdateMiniFrames()
    local miniT, basex, basey = self:GetMiniInfo(self.MapId)
    if not miniT then
        self:HideMiniFrames()
        return
    end

    -- World units per minimap tile (256 * Carbonite's constant).
    local scale = 256 * 0.416767770014

    local scaleDraw = self.ScaleDraw
    if not scaleDraw or scaleDraw <= 0 then scaleDraw = 1 end
    local mapExtent = max(self.MapW or 0, self.MapH or 0)

    -- Exact tile count (no margin yet) needed to span the window's
    -- LARGER dimension at the current zoom.
    local neededRaw = mapExtent / scaleDraw / scale

    local blks = min(MAX_DETAIL_RADIUS,
        max(MIN_DETAIL_RADIUS, ceil(neededRaw) + DETAIL_SAFETY_MARGIN))

    local miniX = floor((self.MapPosXDraw - basex) / scale - blks / 2 + .5)
    local miniY = floor((self.MapPosYDraw - basey) / scale - blks / 2 + .5)

    local need = blks * blks
    if #self.MiniFrms < need then
        for n = #self.MiniFrms + 1, need do
            self.MiniFrms[n] = self:CreateMiniFrame()
        end
    end

    basex = basex + miniX * scale
    basey = basey + miniY * scale

    local al = self.TerrainBrightness or 1
    local level = (self.Frm:GetFrameLevel() or 1) + TERRAIN_TILE_LEVEL_OFFSET
    local frmNum = 1
    local wy = basey

    for y = miniY, miniY + blks - 1 do
        local wx = basex
        for x = miniX, miniX + blks - 1 do
            local frm = self.MiniFrms[frmNum]
            local key = (x + miniT[3]) * 100 + (y + miniT[4])
            local txname = miniT[1][key]

            if txname and txname ~= "" then
                if self:ClipFrameTL(frm, wx, wy, scale, scale) then
                    frm:SetFrameLevel(level)
                    frm.texture:SetVertexColor(1, 1, 1, al)
                    frm.texture:SetTexture(txname)
                end
            else
                frm:Hide()
            end

            wx = wx + scale
            frmNum = frmNum + 1
        end
        wy = wy + scale
    end

    for n = frmNum, #self.MiniFrms do
        self.MiniFrms[n]:Hide()
    end
end

---------------------------------------------------------------------------------------
-- The player marker: one dedicated frame, placed with ClipFrameW from
-- PlyrX/Y/PlyrDir every tick. In Carbonite the player is just another pin
-- with its own frame reference (self.PlyrFrm); the generic pin machinery
-- isn't ported.
---------------------------------------------------------------------------------------

-- Fixed pixel size: icons keep their size on screen; only their position
-- follows zoom and pan.
local PLAYER_MARKER_SIZE = 28

---------------------------------------------------------------------------------------
-- Subzone names (Carbonite's Nx.Map:UpdateAreaLabels, flat view):
--   * Carbonite's label list (Map/Data/AreaLabels.lua): {areaID, x%, y%,
--     w%, h%} per map; names from C_Map.GetAreaInfo, so they follow the
--     client's language
--   * a label shows once its area is 70 px wide on screen and fades in up
--     to 140, so zoomed out only big areas are named
--   * the map you're on plus every zone of the continent on show (all
--     continents in the Azeroth view); none inside a dungeon
-- Ours, not Carbonite's: labels sit one level under the icons, a label
-- that would hang over the map's edge is skipped, and the pass only runs
-- when the view moved. Settings > Map, "Subzone names" (profile.ShowAreaNames).
---------------------------------------------------------------------------------------

local AREA_LABEL_MIN_PX = 70
local areaNameCache = {}

local function AreaName(areaID)
    local name = areaNameCache[areaID]
    if name == nil then
        local ok, n = false, nil
        if C_Map and C_Map.GetAreaInfo then ok, n = pcall(C_Map.GetAreaInfo, areaID) end
        name = (ok and type(n) == "string" and n ~= "") and n or false
        areaNameCache[areaID] = name
    end
    return name or nil
end

function MinimapEngine:HideAreaLabels()
    for _, fs in ipairs(self.AreaLabelFStrs or {}) do fs:Hide() end
    self.AreaLabelKey = nil
end

function MinimapEngine:UpdateAreaLabels()
    local labels = AzerothAtlas.Map.AreaLabels
    local show = AzerothAtlas.db and AzerothAtlas.db.profile.ShowAreaNames ~= false
    if not show or not labels or not self.Frm or not self.Cont or self.Cont == DUNGEON_CONT
            or not self.MapW or not self.ScaleDraw or not self.MapPosXDraw then
        if self.AreaLabelKey ~= false then
            self:HideAreaLabels()
            self.AreaLabelKey = false
        end
        return
    end
    local key = ("%s|%s|%.1f|%.1f|%.5f|%d|%d"):format(tostring(self.MapId), tostring(self.ShowAllConts),
        self.MapPosXDraw, self.MapPosYDraw, self.ScaleDraw, self.MapW, self.MapH)
    if key == self.AreaLabelKey then return end
    self.AreaLabelKey = key

    local host = self.AreaLabelHost
    if not host then
        host = CreateFrame("Frame", nil, self.Frm)
        host:SetAllPoints(self.Frm)
        host:EnableMouse(false)
        self.AreaLabelHost = host
        self.AreaLabelFStrs = {}
    end
    host:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET - 1)
    local pool = self.AreaLabelFStrs

    local scale, cw, ch = self.ScaleDraw, self.MapW, self.MapH
    local used, seen = 0, {}
    local function drawMap(mapId)
        if not mapId or seen[mapId] then return end
        seen[mapId] = true
        local list = labels[mapId]
        local winfo = list and self.MapWorldInfo[mapId]
        if not winfo or not winfo.Scale then return end
        for i = 1, #list do
            local e = list[i]
            local wpx = e[4] * winfo.Scale * scale
            if wpx >= AREA_LABEL_MIN_PX then
                local name = AreaName(e[1])
                -- Not "name and GetWorldPos(...)": "and" keeps only the
                -- first of the two values, leaving my nil.
                local mx, my
                if name then mx, my = self:GetWorldPos(mapId, e[2], e[3]) end
                if mx then
                    local sx = (mx - self.MapPosXDraw) * scale + cw * .5
                    local sy = (my - self.MapPosYDraw) * scale + ch * .5
                    if sx > 0 and sx < cw and sy > 8 and sy < ch - 8 then
                        used = used + 1
                        local fs = pool[used]
                        if not fs then
                            fs = host:CreateFontString(nil, "OVERLAY", "GameFontNormal")
                            fs:SetJustifyH("CENTER")
                            fs:SetShadowColor(0, 0, 0, .9)
                            fs:SetShadowOffset(1, -1)
                            fs:SetTextColor(1, .95, .8, 1)
                            fs:SetWordWrap(false)
                            pool[used] = fs
                        end
                        fs:SetText(name)
                        local half = (fs:GetStringWidth() or 0) / 2
                        if sx - half < 2 or sx + half > cw - 2 then
                            fs:Hide()
                            used = used - 1
                        else
                            fs:ClearAllPoints()
                            fs:SetPoint("CENTER", host, "TOPLEFT", sx, -sy - (self.TitleH or 0))
                            local a = (wpx - AREA_LABEL_MIN_PX) / AREA_LABEL_MIN_PX
                            fs:SetAlpha(a > 1 and 1 or a)
                            fs:Show()
                        end
                    end
                end
            end
        end
    end

    drawMap(self.MapId)
    local conts = self.ShowAllConts and {} or { self.Cont }
    if self.ShowAllConts then
        for c = 1, self.ContCnt or 0 do conts[#conts + 1] = c end
    end
    for _, c in ipairs(conts) do
        for _, id in ipairs(self.MapZones and self.MapZones[c] or {}) do drawMap(id) end
    end
    for n = used + 1, #pool do pool[n]:Hide() end
end

---------------------------------------------------------------------------------------
-- Movement trail (Carbonite's Nx.Map:UpdatePlyrHistory and its ring
-- buffer): a dot is dropped each time you've moved the spacing from the
-- last one, the oldest is reused once the count is reached, and each fades
-- over its lifetime. Spacing is in yards (Carbonite's is in map units).
-- Dots remember their continent, so another continent's trail isn't drawn
-- here. Recorded while the map window is open.
-- Settings > Map, "Movement trail": on/off (profile.ShowTrail), spacing
-- (TrailYards, 10), dots (TrailCount, 100), lifetime (TrailSeconds, 90).
---------------------------------------------------------------------------------------

local TRAIL_TEX = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconCircleFade"

local TRAIL_YARDS_PER_UNIT = 4.575    -- YARDS_PER_WORLDUNIT, declared further down

local function trailOpt(key, default)
    local db = AzerothAtlas.db
    local v = db and db.profile[key]
    if v == nil then return default end
    return v
end

function MinimapEngine:HideTrail()
    for _, f in ipairs(self.TrailFrms or {}) do f:Hide() end
end

function MinimapEngine:UpdateTrail()
    if not trailOpt("ShowTrail", true) or not self.PlyrX or self.PlyrPosUnknown or not self.Cont then
        self:HideTrail()
        return
    end
    local count = math.max(1, math.floor(trailOpt("TrailCount", 100)))
    local hist = self.TrailHist
    if not hist or hist.cnt ~= count then
        hist = { cnt = count, nextI = 1, lastX = nil, lastY = nil }
        self.TrailHist = hist
    end
    local now = GetTime()

    -- Drop a dot once you've moved the spacing from the last one.
    local spacing = trailOpt("TrailYards", 10) / TRAIL_YARDS_PER_UNIT
    local moved = not hist.lastX or hist.lastCont ~= self.Cont
        or ((self.PlyrX - hist.lastX) ^ 2 + (self.PlyrY - hist.lastY) ^ 2) ^ .5 > spacing
    if moved then
        hist.lastX, hist.lastY, hist.lastCont = self.PlyrX, self.PlyrY, self.Cont
        local i = hist.nextI
        local d = hist[i] or {}
        hist[i] = d
        d.t, d.x, d.y, d.cont = now, self.PlyrX, self.PlyrY, self.Cont
        hist.nextI = i >= count and 1 or i + 1
    end

    local frms = self.TrailFrms
    if not frms then
        frms = {}
        self.TrailFrms = frms
    end
    local life = math.max(1, trailOpt("TrailSeconds", 90))
    local size = math.min(math.max(3 + (self.ScaleDraw or 1) * .8, 4), 12)
    local level = (self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET - 1
    local used = 0
    for i = 1, count do
        local d = hist[i]
        local age = d and now - d.t
        if age and age < life and d.cont == self.Cont then
            used = used + 1
            local f = frms[used]
            if not f then
                f = self:CreateMiniFrame()
                f.texture:SetTexture(TRAIL_TEX)
                frms[used] = f
            end
            if self:ClipFrameW(f, d.x, d.y, size, size, 0) then
                f.texture:SetVertexColor(1, .25, .15, (life - age) / life * .9)
                f:SetFrameLevel(level)
            end
        end
    end
    for n = used + 1, #frms do frms[n]:Hide() end
end

-- Carbonite's ClipFrameW, core math only (no View3D, no instance-map
-- wrapper). Unlike ClipFrameTL (tiles), w and h are not scaled: only the
-- centre follows zoom and pan.
function MinimapEngine:ClipFrameW(frm, bx, by, w, h, dir)
    local scale = self.ScaleDraw
    local clipW = self.MapW
    local clipH = self.MapH

    local x = (bx - self.MapPosXDraw) * scale + clipW * .5
    local y = (by - self.MapPosYDraw) * scale + clipH * .5

    -- Icons vanish once panned off the visible canvas (Carbonite passes
    -- hideOutside = true at every icon call site).
    if x < 0 or x > clipW or y < 0 or y > clipH then
        frm:Hide()
        return false
    end

    local bw, bh = w, h
    local texX1, texX2 = 0, 1
    local texY1, texY2 = 0, 1

    local vx1 = x - bw * .5
    local vx2 = vx1 + bw
    if vx1 < 0 then
        vx1 = 0
        texX1 = (vx1 - (x - bw * .5)) / bw
    end
    if vx2 > clipW then
        vx2 = clipW
        texX2 = (vx2 - (x - bw * .5)) / bw
    end
    local fw = vx2 - vx1
    if fw < .3 then
        frm:Hide()
        return false
    end

    local vy1 = y - bh * .5
    local vy2 = vy1 + bh
    if vy1 < 0 then
        vy1 = 0
        texY1 = (vy1 - (y - bh * .5)) / bh
    end
    if vy2 > clipH then
        vy2 = clipH
        texY2 = (vy2 - (y - bh * .5)) / bh
    end
    local fh = vy2 - vy1
    if fh < .3 then
        frm:Hide()
        return false
    end

    frm:SetPoint("TOPLEFT", vx1, -vy1 - self.TitleH)
    frm:SetWidth(fw)
    frm:SetHeight(fh)
    -- An icon that is part of a bigger file keeps to its part (StyleOptions'
    -- ApplyIconSpec marks it): a sheet crop is clipped within its crop; an
    -- atlas keeps its own coordinates.
    local tex = frm.texture
    local tc = tex.azaTC
    if tex.azaAtlas then
        -- left as the atlas set it
    elseif tc then
        local cw, ch = tc[2] - tc[1], tc[4] - tc[3]
        tex:SetTexCoord(tc[1] + texX1 * cw, tc[1] + texX2 * cw, tc[3] + texY1 * ch, tc[3] + texY2 * ch)
    else
        tex:SetTexCoord(texX1, texX2, texY1, texY2)
    end

    -- Facing, for the player marker: the texture's own SetRotation, which
    -- pivots on its centre and works with the cropping above. (Carbonite's
    -- texcoord rotation didn't turn the marker on this client.) If it ever
    -- rotates the wrong way, flip the sign of PlyrDir.
    frm.texture:SetRotation(dir or 0)

    frm:Show()
    return true
end

-- Places the player marker every tick from PlyrX/Y/PlyrDir.
function MinimapEngine:UpdatePlayerMarker()
    local frm = self.PlyrFrm
    if not frm then return end
    -- The marker's texture is a Style choice (StyleOptions' PlayerMarker), set
    -- once here; ApplyStyleChange("PlayerMarker") changes it live. GetTexture()
    -- is non-nil for an atlas too, so this guard works for both.
    if not frm.texture:GetTexture() then
        AzerothAtlas.UI.StyleOptions:ApplyIcon(frm.texture, "PlayerMarker")
    end
    -- Inside a dungeon whose map doesn't report the player's position there is
    -- nothing honest to draw.
    if self.PlyrPosUnknown or not self:IsViewingPlayerFloor() then
        frm:Hide()
        return
    end
    -- Always on top: overlay strata plus its own level, above every icon,
    -- trail and the radar patch.
    local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
    local overlay = MinimapWindow and MinimapWindow.OVERLAY_STRATA or "FULLSCREEN"
    if frm:GetFrameStrata() ~= overlay then frm:SetFrameStrata(overlay) end
    frm:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + PLAYER_LEVEL_OFFSET)
    self:ClipFrameW(frm, self.PlyrX, self.PlyrY,
        PLAYER_MARKER_SIZE, PLAYER_MARKER_SIZE, self.PlyrDir)
end

---------------------------------------------------------------------------------------
-- Battlegrounds. The game gives addons no position there
-- (GetPlayerMapPosition and UnitPosition are nil) but still draws you and
-- your group on its own map, with a UnitPositionFrame: told which map it
-- covers (SetUiMapID), it places the units itself, without the coordinates
-- reaching addon code. Ported from Carbonite (NXWorldMapUnitPositionFrame).
--
-- The frame is laid over the map's rectangle on the canvas, inside a
-- ScrollFrame the size of the map window that clips what falls outside.
-- Used only while our own position is unknown and the player's level has a
-- game map; otherwise our marker and dots (UpdatePlayerMarker,
-- PlayerBlips.lua) draw.
---------------------------------------------------------------------------------------

local UNIT_PIN_PLAYER, UNIT_PIN_GROUP = 28, 12
local UNIT_FRAME_W = 1000   -- the game unit frame's own width; zoom is its scale

-- nil when this client can't make one (then never tried again).
function MinimapEngine:GetUnitPositionFrame()
    if self.UnitPosFrm ~= nil then return self.UnitPosFrm or nil end
    self.UnitPosFrm = false
    local ok, upf = pcall(CreateFrame, "UnitPositionFrame", nil, nil, "UnitPositionFrameTemplate")
    if not ok or not upf then ok, upf = pcall(CreateFrame, "UnitPositionFrame") end
    if not ok or not upf or not upf.SetUiMapID then
        self.UnitPosError = "this client can't create a UnitPositionFrame"
        return nil
    end
    local clip = CreateFrame("ScrollFrame", nil, self.Frm)
    clip:SetAllPoints(self.Frm)
    local child = CreateFrame("Frame", nil, clip)
    child:SetSize(1, 1)
    clip:SetScrollChild(child)
    upf:SetParent(child)
    upf:Show()
    self.UnitPosClip, self.UnitPosChild, self.UnitPosFrm = clip, child, upf
    return upf
end

function MinimapEngine:UpdateUnitPositions()
    local posMap = self.PlyrPosUnknown and self.PlyrCont == DUNGEON_CONT and self.PlyrMapId
        and self:IsViewingPlayerFloor() and not self:IsBrowsing()
        and self:GetPositionMap(self.PlyrMapId)
    local _, zx, zy, zw, zh
    if posMap then _, zx, zy, zw, zh = self:GetWorldZoneInfo(DUNGEON_CONT, self.PlyrMapId) end
    if not posMap or not zx or not self.MapW or self.MapW <= 0 then
        if self.UnitPosClip then self.UnitPosClip:Hide() end
        self.UnitPosShowing = nil
        return
    end
    local upf = self:GetUnitPositionFrame()
    if not upf then return end
    local clip, child = self.UnitPosClip, self.UnitPosChild

    local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
    local overlay = MinimapWindow and MinimapWindow.OVERLAY_STRATA or "FULLSCREEN"
    if clip:GetFrameStrata() ~= overlay then clip:SetFrameStrata(overlay) end
    clip:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + PLAYER_LEVEL_OFFSET)
    clip:Show()

    -- The map's rectangle on screen, the same math as MoveZoneTiles. The frame
    -- keeps one size (UNIT_FRAME_W wide) and zoom is its scale, as the game's
    -- world map does: resizing it makes the game redraw its dots, which
    -- strobed during zooms. Dot sizes are divided by the scale to keep their
    -- size on screen.
    local scale = self.ScaleDraw
    local x = (zx - self.MapPosXDraw) * scale + self.MapW * .5
    local y = (zy - self.MapPosYDraw) * scale + self.MapH * .5
    local k = UNIT_FRAME_W / zw                 -- frame units per world unit
    local s = max(.01, scale / k)               -- shows zw * scale pixels
    if child.NxW ~= self.MapW or child.NxH ~= self.MapH then
        child:SetSize(self.MapW, self.MapH)
        child.NxW, child.NxH = self.MapW, self.MapH
    end
    local w, h = UNIT_FRAME_W, zh * k
    if upf.NxW ~= w or upf.NxH ~= h then
        upf:SetSize(w, h)
        upf.NxW, upf.NxH = w, h
    end
    local sizeChanged = upf.NxScale ~= s
    if sizeChanged then
        upf:SetScale(s)
        upf.NxScale = s
    end
    -- Offsets are in the frame's own (scaled) units.
    local px, py = x / s, -y / s
    if upf.NxX ~= px or upf.NxY ~= py then
        upf:ClearAllPoints()
        upf:SetPoint("TOPLEFT", child, "TOPLEFT", px, py)
        upf.NxX, upf.NxY = px, py
    end

    if upf.NxMapId ~= posMap then
        upf:SetUiMapID(posMap)
        upf.NxMapId = posMap
        if upf.SetNeedsFullUpdate then upf:SetNeedsFullUpdate() end
    end

    if upf.UpdatePlayerPins and upf.SetPinSize and upf.SetPinTexture then
        -- The current client's frame. Dot sizes follow the scale.
        if sizeChanged or not upf.NxStyled then
            upf:SetPinSize("player", UNIT_PIN_PLAYER / s)
            upf:SetPinSize("party", UNIT_PIN_GROUP / s)
            upf:SetPinSize("raid", UNIT_PIN_GROUP / s)
        end
        -- Redrawn every frame, like Blizzard's own map does (its pin's
        -- OnUpdate) - not only on our 20-a-second map ticks.
        if not clip.NxPinUpdate then
            clip.NxPinUpdate = true
            clip:SetScript("OnUpdate", function()
                local f = self.UnitPosFrm
                if not f then return end
                local ok, err = pcall(f.UpdatePlayerPins, f)
                if not ok then
                    clip:SetScript("OnUpdate", nil)
                    self.UnitPosError = tostring(err)
                end
            end)
        end
        if not upf.NxStyled then
            upf:SetPinTexture("player", "UI-WorldMapArrow")
            if upf.SetShouldShowUnits then
                upf:SetShouldShowUnits("player", true)
                upf:SetShouldShowUnits("party", true)
                upf:SetShouldShowUnits("raid", true)
            end
            if upf.SetUseClassColor then
                upf:SetUseClassColor("player", false)
                upf:SetUseClassColor("party", true)
                upf:SetUseClassColor("raid", true)
            end
            upf.NxStyled = true
        end
    elseif upf.ClearUnits and upf.AddUnit and upf.FinalizeUnits then
        -- Older clients' frame: the units are listed every tick.
        upf:ClearUnits()
        upf:AddUnit("player", "Interface\\WorldMap\\WorldMapArrow",
            UNIT_PIN_PLAYER / s, UNIT_PIN_PLAYER / s, 1, 1, 1, 1, 7, true)
        local base, count
        if IsInRaid() then base, count = "raid", MAX_RAID_MEMBERS or 40
        elseif IsInGroup() then base, count = "party", MAX_PARTY_MEMBERS or 4 end
        for i = 1, count or 0 do
            local unit = base .. i
            if UnitExists(unit) and not UnitIsUnit(unit, "player") then
                upf:AddUnit(unit, "WhiteDotCircle-RaidBlips", UNIT_PIN_GROUP / s, UNIT_PIN_GROUP / s, 1, 1, 1, 1)
            end
        end
        upf:FinalizeUnits()
    end
    self.UnitPosShowing = posMap
end

---------------------------------------------------------------------------------------
-- Service icons: mailboxes, inns, flight masters, banks, trainers, dungeon
-- entrances, zone exits, boats, portals... Positions come from Carbonite's
-- hand-made guide data (Map/Data/Guide*.lua) per map; flight masters from
-- the live C_TaxiMap API (always matches what the player has discovered).
--
-- Positions are static, so they're resolved on zone change
-- (RefreshServiceIcons, from RefreshCurrentZone) and only placed on screen
-- every tick (UpdateServiceIcons) with ClipFrameW.
---------------------------------------------------------------------------------------

-- The Filter menu's switches (FilterMenu.lua), shared with the gathering
-- section below. A missing key means on, so a new filter needs no saved-
-- data migration.
local function IsMapFilterOn(key)
    -- FilterMenu knows which rows start off ("Other faction's travel"); ask it
    -- when it's loaded.
    local FilterMenu = AzerothAtlas.Modules.Map.FilterMenu
    if FilterMenu and FilterMenu.IsFilterOn then return FilterMenu.IsFilterOn(key) end
    local filters = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.MapFilters
    return not filters or filters[key] ~= false
end

local SERVICE_ICON_SIZE = 16
-- Boats, zeppelins, portals and trams a size up: the ways off a continent.
local SERVICE_ICON_SIZE_BY_KIND = { Boat = 22, Zeppelin = 22, Portal = 22, Tram = 22 }
-- Kinds shown on a continent or the Azeroth view.
local WIDE_VIEW_KINDS = { DungeonEntrance = true, Boat = true, Zeppelin = true, Portal = true, Tram = true }
-- Kinds the "Other faction's travel" filter can bring back.
local OPPOSING_KINDS = { Boat = true, Zeppelin = true, Portal = true, Tram = true }

-- Blizzard's minimap-tracking textures. Use the Interface\Minimap\TRACKING\
-- family: Interface\Icons\ item art is an opaque square on the map, and
-- MiniMap-MailIcon (the new-mail notice) draws nothing on this client.
local SERVICE_ICON_TEX = {
    Mailbox         = "Interface\\MINIMAP\\TRACKING\\Mailbox",
    Innkeeper       = "Interface\\MINIMAP\\TRACKING\\Innkeeper",
    -- Data: Map/Data/GuideAuctioneer.lua.
    Auctioneer      = "Interface\\MINIMAP\\TRACKING\\Auctioneer",
    -- DungeonEntrance and ZoneTransition have no TRACKING icon, so they use
    -- Interface\Icons\ art; the Style tab offers Leatrix atlas alternatives.
    Banker          = "Interface\\MINIMAP\\TRACKING\\Banker",
    DungeonEntrance = "Interface\\Icons\\INV_Misc_Key_03",
    ZoneTransition  = "Interface\\Icons\\INV_Misc_Map_01",
    -- No Blizzard tracking icon or Carbonite data exists for spirit healers
    -- (see Map/Data/GuideSpiritHealer.lua): the resurrection spell's icon.
    SpiritHealer    = "Interface\\Icons\\Spell_Holy_Resurrection",
    -- Boats and zeppelins (GuideZoneTransition.lua): icons drawn for this
    -- addon by Tools/make_transport_icons.py.
    Boat            = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconBoat",
    Zeppelin        = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconZeppelin",
    -- Portals and trams, the same way.
    Portal          = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconPortal",
    Tram            = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconTram",
    -- Trainers (Map/Data/GuideTrainer.lua, from Carbonite's guides): the game's
    -- "find trainers" tracking icons.
    ClassTrainer      = "Interface\\MINIMAP\\TRACKING\\Class",
    ProfessionTrainer = "Interface\\MINIMAP\\TRACKING\\Profession",
}

-- Kinds whose icon is a Style choice (Leatrix atlas alternatives);
-- FlightMaster has its own branch below. The rest read SERVICE_ICON_TEX.
local STYLE_BACKED_KINDS = {
    DungeonEntrance = true,
    ZoneTransition  = true,
    SpiritHealer    = true,
}

-- Tooltip label for a point with no name of its own.
local SERVICE_ICON_LABEL = {
    Mailbox         = "Mailbox",
    Innkeeper       = "Innkeeper",
    Auctioneer      = "Auctioneer",
    Banker          = "Banker",
    DungeonEntrance = "Dungeon/Raid Entrance",
    ZoneTransition  = "Zone Transition",
    SpiritHealer    = "Spirit Healer",
    FlightMaster    = "Flight Master",
    GuardFlag       = "Guard Directions",
    Boat            = "Boat",
    Zeppelin        = "Zeppelin",
    Portal          = "Portal",
    Tram            = "Tram",
    ClassTrainer      = "Class Trainer",
    ProfessionTrainer = "Profession Trainer",
}

---------------------------------------------------------------------------------------
-- Click a travel or dungeon icon to open where it goes (as Leatrix Maps
-- does). Big map only: the small map always follows you.
--   zone exit, boat, zeppelin, portal, tram   opens the map it leads to
--   dungeon / raid entrance                   opens the dungeon's map; when
--                                             several share one entrance
--                                             (Blackrock Mountain, Ahn'Qiraj)
--                                             a small list picks one. A raid
--                                             with no map (Hyjal Summit): its
--                                             Dungeon Journal page
-- Uses BrowseTo, the same call as the big map's Zones and Dungeons menus.
---------------------------------------------------------------------------------------

-- Cave pins (RefreshServiceIcons).
local CAVE_PIN_SPEC = { tex = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconCave" }
local CAVE_PIN_SIZE = 20

local function BigMapShown()
    local BigMap = AzerothAtlas.Modules.Map.BigMap
    return BigMap and BigMap.IsBig and BigMap:IsBig() or false
end

local function NormDungeonName(n)
    return ((n or ""):lower():gsub("^the ", ""):gsub("[^%w]", ""))
end

-- The big map's browsable dungeons whose name matches an entrance's.
local function DungeonsNamed(names)
    local found = {}
    local list = MinimapEngine:GetBrowseDungeons()
    for _, want in ipairs(names or {}) do
        local w = NormDungeonName(want)
        for _, d in ipairs(list) do
            local hit = NormDungeonName(d.name) == w
            for _, a in ipairs(d.aliases or NO_FLOORS) do
                if NormDungeonName(a) == w then hit = true end
            end
            local key = tostring(d.id) .. ":" .. tostring(d.wing)
            if hit and not found[key] then
                found[key] = true
                found[#found + 1] = d
            end
        end
    end
    return found
end

-- A raid with no map of our own whose name matches an entrance's: its
-- Dungeon Journal entry (Quest/Data/RaidData.lua), or nil.
local function RaidPageNamed(names)
    local Index = AzerothAtlas.Modules.Map.QuestLink:Get("DungeonIndex")
    if not (Index and Index.Raids) then return nil end
    for _, want in ipairs(names or {}) do
        local w = NormDungeonName(want)
        for _, e in ipairs(Index:Raids() or NO_FLOORS) do
            if NormDungeonName(e.name) == w then return e end
        end
    end
    return nil
end

-- Is pt a built cave's pin whose map is open from that pin? It stays on
-- the map then, and a click closes the cave like the X (the user,
-- 2026-12-03: "make clicking the cave icon when its open close the cave on
-- the ones we build"). Blizzard's caves' pins still step aside.
function MinimapEngine:CavePinCloses(pt)
    local c = pt and pt.caves and pt.caves[1]
    if not (c and c.mask and self.BrowseCave) then return false end
    for _, b in ipairs(AzerothAtlas.CaveMaps or {}) do
        if b.id == self.BrowseCave then return b.name == pt.caveName end
    end
    return false
end

-- What clicking the point would open, as a tooltip line, or nil.
local function ServiceClickHint(pt)
    if not pt or not BigMapShown() then return nil end
    if pt.caves then
        if MinimapEngine:CavePinCloses(pt) then return "Click to close the cave's map" end
        return #pt.caves == 1 and "Click to open the cave's map" or "Click to pick a map"
    end
    if pt.dest and pt.dest ~= MinimapEngine.MapId then
        return "Click to open " .. MinimapEngine:MapName(pt.dest)
    end
    if pt.dungeons then
        local n = #DungeonsNamed(pt.dungeons)
        if n == 1 then return "Click to open its map" end
        if n > 1 then return "Click to pick a map" end
        if RaidPageNamed(pt.dungeons) then return "Click to open it in the Dungeon Journal" end
    end
    return nil
end

local function ServiceFrameOnClick(frm)
    local pt = frm.svcPt
    if not pt or not BigMapShown() then return end
    local E = MinimapEngine
    -- A cave's pin opens the cave's map; a built cave's, open, closes it.
    if pt.caves then
        GameTooltip:Hide()
        if E:CavePinCloses(pt) then
            E:CloseCave()
        elseif #pt.caves == 1 then
            E:BrowseTo("cave", pt.caves[1].id)
        else
            local BigMap = AzerothAtlas.Modules.Map.BigMap
            local items = {}
            for _, c in ipairs(pt.caves) do
                items[#items + 1] = { c.floor or c.name, function() E:BrowseTo("cave", c.id) end }
            end
            if BigMap and BigMap.OpenMenu then BigMap.OpenMenu(frm, items) end
        end
        return
    end
    if pt.dest and pt.dest ~= E.MapId then
        GameTooltip:Hide()
        E:BrowseTo("map", pt.dest)
        return
    end
    if pt.dungeons then
        local found = DungeonsNamed(pt.dungeons)
        if #found == 1 then
            GameTooltip:Hide()
            E:BrowseTo("dungeon", found[1].id, found[1].name, found[1].wing)
        elseif #found > 1 then
            local BigMap = AzerothAtlas.Modules.Map.BigMap
            local items = {}
            for _, d in ipairs(found) do
                items[#items + 1] = { d.name, function() E:BrowseTo("dungeon", d.id, d.name, d.wing) end }
            end
            if BigMap and BigMap.OpenMenu then BigMap.OpenMenu(frm, items) end
        else
            local raid = RaidPageNamed(pt.dungeons)
            local DJ = AzerothAtlas.Modules.Map.QuestLink:Get("DungeonJournal")
            if raid and DJ and DJ.Open then
                GameTooltip:Hide()
                DJ:Open(raid.id)
            end
        end
    end
end

local function ServiceFrameOnEnter(frm)
    GameTooltip:SetOwner(frm, "ANCHOR_CURSOR")
    GameTooltip:SetText(frm.svcLabel or "?")
    local pt = frm.svcPt
    if pt and pt.factionNote then
        GameTooltip:AddLine(pt.factionNote, 1, 0.45, 0.45)
    end
    local hint = ServiceClickHint(pt)
    if hint then GameTooltip:AddLine(hint, 0.5, 0.85, 1) end
    GameTooltip:Show()
end

local function ServiceFrameOnLeave()
    GameTooltip:Hide()
end

local function ServiceFrameOnMouseUp(frm, button)
    if button == "LeftButton" then
        ServiceFrameOnClick(frm)
    elseif button == "RightButton" then
        -- The map's own right-click menu, as if the icon weren't there.
        MinimapEngine:OnMouseUp("RightButton")
    end
end

-- Guard directions: talk to a guard, pick "directions", get a temporary
-- flag (C_GossipInfo.GetPoiForUiMapID/GetPoiInfo, as Carbonite reads it).
-- Not confirmed to return data on this server; existence-checked and
-- pcall-wrapped.
local GUARDFLAG_TEX = "Interface\\Icons\\INV_BannerPVP_01"
-- Not style-backed: a fixed spec table, the same shape StyleOptions:GetOption
-- returns, so UpdateServiceIcons' diff-by-reference works for every point.
local GUARDFLAG_SPEC = { tex = GUARDFLAG_TEX }

-- Carbonite's faction filter (GuideLocations.lua's hideFaction). Guide data
-- codes: fac 1 = Alliance only (hidden from Horde), fac 2 = Horde only
-- (hidden from Alliance). Don't swap them.
local function ServiceIconFactionOk(fac)
    if fac == 0 then return true end
    local faction = UnitFactionGroup("player")
    if faction == "Horde" then return fac == 2 end
    if faction == "Alliance" then return fac == 1 end
    return true
end

-- C_TaxiMap's node.faction uses the opposite scheme: 1 = Horde, 2 =
-- Alliance. Keep this separate from ServiceIconFactionOk.
local function TaxiFactionOk(fac)
    if not fac or fac == 0 then return true end
    local faction = UnitFactionGroup("player")
    if faction == "Horde" then return fac == 1 end
    if faction == "Alliance" then return fac == 2 end
    return true
end

function MinimapEngine:HideServiceFrames()
    for i = 1, #self.SvcFrms do
        self.SvcFrms[i]:Hide()
    end
end

-- Rebuilds the service-icon world positions for the current zone. Call on
-- zone change only (RefreshCurrentZone); the positions are static.
function MinimapEngine:RefreshServiceIcons()
    local pts = {}
    self.SvcPts = pts
    if not self.MapId then return end

    local StyleOptions = AzerothAtlas.UI.StyleOptions
    for kind, tex in pairs(SERVICE_ICON_TEX) do
        -- Filter keys are the kind names ("Mailbox", "Innkeeper"...).
        if IsMapFilterOn(kind) then
            -- Style-backed kinds resolve through the Style tab's current choice. The
            -- option table itself is cached on each point, so UpdateServiceIcons can
            -- diff by reference for every kind.
            local iconSpec = STYLE_BACKED_KINDS[kind]
                and StyleOptions:GetOption(kind)
                or { tex = tex }
            local data = self.GuideData and self.GuideData[kind]
            -- A continent or Azeroth view shows the points of every zone on it
            -- (dungeons, boats, zeppelins).
            local zoneList = { self.MapId }
            if self.WideView then
                zoneList = {}
                if WIDE_VIEW_KINDS[kind] then
                    local conts = self.ShowAllConts and { 1, 2, 3 } or { self.Cont }
                    for _, c in ipairs(conts) do
                        for _, id in ipairs(self.MapZones[c] or {}) do zoneList[#zoneList + 1] = id end
                    end
                end
            end
            for _, zoneId in ipairs(zoneList) do
            local entry = data and data[zoneId]
            if entry then
                -- The trailing ",name" is optional: most guide entries have no name.
                for fac, x, y, name in entry:gmatch("(%d+),([%d%.]+),([%d%.]+),?([^|]*)") do
                    fac = tonumber(fac)
                    -- "Boat to Darkshore#1439": the map the point leads to
                    -- (GuideZoneTransition.lua).
                    local dest
                    local base, d = name:match("^(.-)#(%d+)$")
                    if base then name, dest = base, tonumber(d) end
                    local own = ServiceIconFactionOk(fac)
                    local shown = own or (OPPOSING_KINDS[kind] and IsMapFilterOn("OpposingFaction"))
                    -- Class trainers: your own class's only, like Carbonite's "Show Class
                    -- Trainer".
                    if shown and kind == "ClassTrainer" then
                        local _, token = UnitClass("player")
                        shown = token ~= nil and name:upper() == token .. " TRAINER"
                    end
                    local wx, wy
                    if shown then wx, wy = self:GetWorldPos(zoneId, tonumber(x), tonumber(y)) end
                    -- Dungeons sharing one entrance (Blackrock Mountain, Ahn'Qiraj) become one
                    -- icon listing them all.
                    local merged
                    if wx and kind == "DungeonEntrance" then
                        for _, other in ipairs(pts) do
                            if other.dungeons and other.zone == zoneId and other.px == x and other.py == y then
                                other.dungeons[#other.dungeons + 1] = name
                                other.label = other.label .. " / " .. name
                                merged = true
                                break
                            end
                        end
                    end
                    if wx and not merged then
                            -- Generic labels (Innkeeper, Mailbox...); only flight masters carry a
                            -- place name.
                            local label = (name ~= "" and name) or SERVICE_ICON_LABEL[kind]
                            local pt = { x = wx, y = wy, iconSpec = iconSpec, label = label,
                                size = SERVICE_ICON_SIZE_BY_KIND[kind], dest = dest }
                            if not own then
                                pt.factionNote = (fac == 1 and "Alliance only") or "Horde only"
                            end
                            if kind == "DungeonEntrance" and name ~= "" then
                                pt.dungeons, pt.zone, pt.px, pt.py = { name }, zoneId, x, y
                            end
                            -- The exit arrow points into the zone it leads to, like Leatrix's
                            -- (Map/Data/ZoneArrowAngles.lua, from Tools/one_off_imports/gen_zone_arrow_angles.py).
                            -- Only the arrow style turns; the map-scroll icon stays upright.
                            if kind == "ZoneTransition" and iconSpec.atlas == "Garr_LevelUpgradeArrow" then
                                local angles = AzerothAtlas.Map.ZoneArrowAngles
                                pt.rot = angles and angles[zoneId .. ":" .. x .. ":" .. y]
                            end
                            pts[#pts + 1] = pt
                    end
                end
            end
            end
        end
    end

    -- Caves with their own maps: one pin per cave (its floors share it), at its
    -- known way in, else the middle of its map. Zone views only; click opens
    -- the cave map.
    if IsMapFilterOn("Cave") and not self.WideView then
        local byName = {}
        for _, c in ipairs(AzerothAtlas.CaveMaps or {}) do
            if c.zone == self.MapId then
                local pt = byName[c.name]
                if pt then
                    pt.caves[#pt.caves + 1] = c
                else
                    local ex = self:CaveExitsFor(c)[1]
                    local px = ex and ex[1] or (c.l + c.r) / 2
                    local py = ex and ex[2] or (c.t + c.b) / 2
                    local wx, wy = self:GetWorldPos(c.zone, px, py)
                    if wx then
                        pt = { x = wx, y = wy, iconSpec = CAVE_PIN_SPEC, label = c.name,
                            size = CAVE_PIN_SIZE, caves = { c }, caveName = c.name }
                        byName[c.name] = pt
                        pts[#pts + 1] = pt
                    end
                end
            end
        end
    end

    -- Flight masters. Don't filter on node.state: it isn't reliable on this
    -- server (Forever Dungeon Journal ignores it too), so every node returned is
    -- shown. node.position may be a plain {x, y} table or a Vector2D (:GetXY()).
    if IsMapFilterOn("FlightMaster") and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
        local ok, nodes = pcall(C_TaxiMap.GetTaxiNodesForMap, self.MapId)
        if ok and type(nodes) == "table" then
            local showOther = IsMapFilterOn("OpposingFaction")
            for _, node in ipairs(nodes) do
                local own = TaxiFactionOk(tonumber(node.faction))
                if own or showOther then
                    local pos = node.position
                    local nx, ny = pos and pos.x, pos and pos.y
                    if pos and (nx == nil or ny == nil) and pos.GetXY then
                        nx, ny = pos:GetXY()
                    end
                    -- GetTaxiNodesForMap returns the whole continent's network, not just this
                    -- zone's. A node outside 0-1 here belongs to another zone: skip it before
                    -- GetWorldPos, or it lands somewhere meaningless (possibly on screen).
                    if nx and ny and nx >= 0 and nx <= 1 and ny >= 0 and ny <= 1 then
                        local wx, wy = self:GetWorldPos(self.MapId, nx * 100, ny * 100)
                        if wx then
                            -- node.name is the flight point's name ("Orgrimmar").
                            local label = (node.name and node.name ~= "" and node.name)
                                or SERVICE_ICON_LABEL.FlightMaster
                            -- Style-backed; a "by faction" set gives each node its own faction's icon.
                            local spec = StyleOptions:ForFaction(StyleOptions:GetOption("FlightMaster"),
                                tonumber(node.faction) or 0)
                            pts[#pts + 1] = { x = wx, y = wy, iconSpec = spec, label = label,
                                -- C_TaxiMap: 1 = Horde, 2 = Alliance.
                                factionNote = not own and ((tonumber(node.faction) == 1 and "Horde only")
                                    or "Alliance only") or nil }
                        end
                    end
                end
            end
        end
    end

    -- Filter "Guard Directions". One flag per map at a time (asking a second
    -- guard replaces the first).
    if IsMapFilterOn("GuardFlag") and C_GossipInfo and C_GossipInfo.GetPoiForUiMapID and C_GossipInfo.GetPoiInfo then
        local ok, poiID = pcall(C_GossipInfo.GetPoiForUiMapID, self.MapId)
        if ok and poiID then
            local infoOk, info = pcall(C_GossipInfo.GetPoiInfo, self.MapId, poiID)
            if infoOk and type(info) == "table" and info.position then
                local pos = info.position
                local nx, ny = pos.x, pos.y
                if (nx == nil or ny == nil) and pos.GetXY then
                    nx, ny = pos:GetXY()
                end
                if nx and ny then
                    local wx, wy = self:GetWorldPos(self.MapId, nx * 100, ny * 100)
                    if wx then
                        -- The name field isn't confirmed on this client: tries .name, then
                        -- .description, then the generic label.
                        local label = (info.name and info.name ~= "" and info.name)
                            or (info.description and info.description ~= "" and info.description)
                            or SERVICE_ICON_LABEL.GuardFlag
                        pts[#pts + 1] = { x = wx, y = wy, iconSpec = GUARDFLAG_SPEC, label = label }
                    end
                end
            end
        end
    end
end

-- DYNAMIC_GOSSIP_POI_UPDATED fires when a guard's flag appears, so it shows
-- without a zone change. Registering an event this client lacks is harmless.
local guardFlagWatcher = CreateFrame("Frame")
guardFlagWatcher:RegisterEvent("DYNAMIC_GOSSIP_POI_UPDATED")
guardFlagWatcher:SetScript("OnEvent", function()
    if MinimapEngine.RefreshServiceIcons then
        MinimapEngine:RefreshServiceIcons()
    end
end)

-- Places every service icon on screen every tick (positions are static,
-- the view moves).
function MinimapEngine:UpdateServiceIcons()
    local pts = self.SvcPts
    if not pts or #pts == 0 then
        self:HideServiceFrames()
        return
    end

    if #self.SvcFrms < #pts then
        for n = #self.SvcFrms + 1, #pts do
            local frm = self:CreateMiniFrame()
            -- Hover tooltips, same wiring as the gather icons; reads frm.svcLabel.
            frm:EnableMouse(true)
            frm:SetScript("OnEnter", ServiceFrameOnEnter)
            frm:SetScript("OnLeave", ServiceFrameOnLeave)
            frm:SetScript("OnMouseUp", ServiceFrameOnMouseUp)
            self.SvcFrms[n] = frm
        end
    end

    local StyleOptions = AzerothAtlas.UI.StyleOptions
    local level = (self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET
    for i, pt in ipairs(pts) do
        local frm = self.SvcFrms[i]
        if frm.svcIconSpec ~= pt.iconSpec then
            StyleOptions:ApplyIconSpec(frm.texture, pt.iconSpec)
            frm.svcIconSpec = pt.iconSpec
        end
        frm.svcLabel = pt.label
        frm.svcPt = pt
        -- MapContextMenu's "Map icon size".
        local size = (pt.size or SERVICE_ICON_SIZE) * (self.PoiIconScale or 1)
        -- A cave's pin steps aside while its map is drawn, except a built
        -- cave's opened from it: that one stays, over the doorway's own
        -- mark, to close it (CavePinCloses).
        local closes = pt.caveName and self:CavePinCloses(pt)
        if pt.caveName and self.CaveDrawn and self.CaveDrawn[pt.caveName] and not closes then
            frm:Hide()
        elseif self:ClipFrameW(frm, pt.x, pt.y, size, size, pt.rot) then
            frm:SetFrameLevel(closes and level + 1 or level)
            frm:SetAlpha(self.PoiOpacity or 1)      -- a slider
        end
    end
    for n = #pts + 1, #self.SvcFrms do
        self.SvcFrms[n]:Hide()
    end
end

---------------------------------------------------------------------------------------
-- Quest icons (turn-in, objective, giver). What goes on the map is decided
-- in Quest/QuestPins.lua; this file owns the frames and draws them with the
-- fixed-size ClipFrameW point clip. A point may carry a size, a tint,
-- tooltip lines and a click target.
--
-- GetQuestsOnMap's x/y are 0-1, so *100 for GetWorldPos.
---------------------------------------------------------------------------------------

local QUEST_ICON_SIZE = 16
-- The quest icons' textures are Style choices (StyleOptions), resolved on
-- each RefreshQuestIcons; UpdateQuestIcons re-applies a changed one.

function MinimapEngine:HideQuestFrames()
    for i = 1, #self.QuestFrms do
        self.QuestFrms[i]:Hide()
    end
end

local function QuestFrameOnEnter(frm)
    local pt = frm.questPt
    local QuestPins = AzerothAtlas.Modules.Map.QuestLink:Get("Pins")
    if pt and pt.label and QuestPins then
        QuestPins:ShowTooltip(frm, pt)
    end
end

local function QuestFrameOnLeave()
    GameTooltip:Hide()
end

local function QuestFrameOnMouseUp(frm, button)
    local pt = frm.questPt
    local QuestPins = AzerothAtlas.Modules.Map.QuestLink:Get("Pins")
    if button == "LeftButton" and pt and QuestPins then
        QuestPins:OnClick(pt)
    elseif button == "RightButton" and pt and QuestPins and QuestPins.OnRightClick then
        QuestPins:OnRightClick(frm, pt)
    end
end

-- Called on zone change and on a time throttle from Update(): quest state
-- changes without zone changes. QuestPins zeroes QuestRefreshAt when quest
-- state or the route changes, so the map doesn't wait out the throttle
-- after a turn-in.
function MinimapEngine:RefreshQuestIcons()
    local pts = {}
    self.QuestPts = pts
    local mapId = self.MapId
    if not mapId then return end

    local QuestPins = AzerothAtlas.Modules.Map.QuestLink:Get("Pins")
    if QuestPins and QuestPins.Collect then
        local ok, err = pcall(QuestPins.Collect, QuestPins, self, pts)
        if not ok and self.QuestPinError ~= err then
            -- Report a failure once, not on every refresh tick.
            self.QuestPinError = err
            AzerothAtlas.Core.Logger:Get("Map"):error("quest pins failed: %s", tostring(err))
        end
        return
    end

    -- The Quest module didn't load: fall back to turn-in markers straight from
    -- Blizzard's POI list, so a problem there can't empty this map.
    if not C_QuestLog or not C_QuestLog.GetQuestsOnMap then return end

    local ok, quests = pcall(C_QuestLog.GetQuestsOnMap, mapId)
    if not ok or type(quests) ~= "table" then return end

    local iconSpec = AzerothAtlas.UI.StyleOptions:GetOption("QuestIcon")
    for _, info in ipairs(quests) do
        local questID = info and info.questID
        if questID and type(info.x) == "number" and type(info.y) == "number" then
            local completeOk, complete = pcall(C_QuestLog.IsComplete, questID)
            if completeOk and complete then
                local wx, wy = self:GetWorldPos(mapId, info.x * 100, info.y * 100)
                if wx then
                    pts[#pts + 1] = { x = wx, y = wy, iconSpec = iconSpec }
                end
            end
        end
    end
end

function MinimapEngine:UpdateQuestIcons()
    local pts = self.QuestPts
    if not pts or #pts == 0 then
        self:HideQuestFrames()
        return
    end

    if #self.QuestFrms < #pts then
        for n = #self.QuestFrms + 1, #pts do
            local frm = self:CreateMiniFrame()
            -- Same hover/click wiring as the service and gather pools;
            -- what the tooltip says and what a click does is QuestPins'
            -- business, read from frm.questPt (set fresh every pass).
            frm:EnableMouse(true)
            frm:SetScript("OnEnter", QuestFrameOnEnter)
            frm:SetScript("OnLeave", QuestFrameOnLeave)
            frm:SetScript("OnMouseUp", QuestFrameOnMouseUp)
            self.QuestFrms[n] = frm
        end
    end

    local level = (self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET
    for i, pt in ipairs(pts) do
        local frm = self.QuestFrms[i]
        if frm.svcIconSpec ~= pt.iconSpec then
            AzerothAtlas.UI.StyleOptions:ApplyIconSpec(frm.texture, pt.iconSpec)
            frm.svcIconSpec = pt.iconSpec
        end
        frm.questPt = pt
        local size = pt.size or QUEST_ICON_SIZE
        if self:ClipFrameW(frm, pt.x, pt.y, size, size) then
            -- A quest hovered in the quest list (QuestPins' Pins:SetFocus): its pins on
            -- top with a glow, the rest faded.
            frm:SetFrameLevel(level + (pt.focus and 2 or 0))
            -- Frames are pooled across roles: always set the tint, so
            -- an untinted pin never inherits the last quest's colour.
            frm.texture:SetVertexColor(pt.r or 1, pt.g or 1, pt.b or 1,
                (pt.dim and 0.22 or 1) * (self.QuestIconOpacity or 1))     -- a slider
            -- Same reason: a low-level pickup pin is drawn gray, and
            -- the next pin to use this frame must not stay that way.
            frm.texture:SetDesaturated(pt.desat and true or false)
            if pt.focus then
                local glow = frm.focusGlow
                if not glow then
                    glow = frm:CreateTexture(nil, "BACKGROUND")
                    glow:SetTexture("Interface\\Cooldown\\star4")
                    glow:SetBlendMode("ADD")
                    glow:SetPoint("CENTER")
                    frm.focusGlow = glow
                end
                glow:SetSize(size * 2.6, size * 2.6)
                if pt.r then
                    glow:SetVertexColor(pt.r, pt.g, pt.b, 1)
                else
                    glow:SetVertexColor(1, 0.82, 0.2, 1)
                end
                glow:Show()
            elseif frm.focusGlow then
                frm.focusGlow:Hide()
            end
        end
    end
    for n = #pts + 1, #self.QuestFrms do
        self.QuestFrms[n]:Hide()
    end
end

-- Called by StyleOptions:SetChoice when a Style option changes. Icons
-- resolved in Refresh*() (quest, dungeon entrance, zone exit, flight
-- master, spirit healer) just need a Refresh+Update. TrailArrow,
-- GotoMarker and PlayerMarker set their texture once when a frame is
-- created, so existing frames are updated here directly.
function MinimapEngine:ApplyStyleChange(key)
    local StyleOptions = AzerothAtlas.UI.StyleOptions

    if key == "TrailArrow" then
        local spec = StyleOptions:GetOption("TrailArrow")
        -- A plain numeric loop, not ipairs over a table literal: a pool
        -- that doesn't exist yet would be a nil hole and end ipairs
        -- early, skipping the pools after it.
        local pools = { self.GotoTrailFrms, self.CorpseTrailFrms, self.QuestTrailFrms }
        for n = 1, 3 do
            local pool = pools[n]
            if pool then
                for _, f in ipairs(pool) do
                    StyleOptions:ApplyIconSpec(f.texture, spec)
                end
            end
        end
    elseif key == "GotoMarker" then
        if self.GotoFrm then
            StyleOptions:ApplyIcon(self.GotoFrm.texture, "GotoMarker")
        end
        if self.QuestRouteFrm then
            StyleOptions:ApplyIcon(self.QuestRouteFrm.texture, "GotoMarker")
        end
    elseif key == "PlayerMarker" then
        if self.PlyrFrm then
            StyleOptions:ApplyIcon(self.PlyrFrm.texture, "PlayerMarker")
        end
    elseif key == "QuestIcon" or key == "QuestGiverIcon" or key == "QuestObjectiveIcon" then
        -- self.Frm: the Style tab can be used before the map window has
        -- ever been opened, when there are no icon pools to update yet.
        if self.Frm then
            self:RefreshQuestIcons()
            self:UpdateQuestIcons()
        end
    elseif key == "HUDArrow" then
        -- Not a map icon at all - the Quest module's floating arrow -
        -- but StyleOptions:SetChoice has this one notification hook.
        local HUD = AzerothAtlas.Modules.Map.QuestLink:Get("HUD")
        if HUD then HUD:ApplyStyle() end
    elseif key == "DungeonEntrance" or key == "ZoneTransition"
        or key == "FlightMaster" or key == "SpiritHealer" then
        self:RefreshServiceIcons()
        self:UpdateServiceIcons()
    end
end

---------------------------------------------------------------------------------------
-- Gathering nodes (herb, mining, fishing, treasure, other) from static data, not
-- GatherMate2's live database: reading GatherMate2 live brought a taint
-- popup that was never traced to our code.
--
-- Data: our own database, Map/Data/Gather{Herb,Mining,Fish,Treasure,
-- Other}.lua, built once from GatherMate2_Data's Forever pack, Carbonite's
-- camelot pack, and GatherMate2's and our players' recordings (re-run
-- Tools/one_off_imports/merge_gathermate_data.py to take in a source's
-- update); global names renamed (AzerothAtlas*) so they can't collide
-- with GatherMate2's.
-- Coordinates use GatherMate2's packed encoding (DecodeGatherCoord).
-- Per-species name, icon and skill level: Map/Data/GatherNodeInfo.lua.
--
-- No client API says whether a node is up right now (vignettes return
-- nothing; the minimap's blips aren't readable, hence live blips above). So
-- a node near the player is drawn brighter: "worth walking over", not a
-- claim it's there.
--
-- Three groups (2026-12-02, the user's), each with its own switch (Filter
-- menu) and its own opacity, size and backdrop sliders (MapContextMenu's
-- SLIDERS rows with `gather` set):
--   Professions  herbs, ore and fishing pools; herbs show only with
--                Herbalism, ore only with Mining, pools only with Fishing
--   Treasure     chests, footlockers, clams; not gated
--   Other        everything else gathered (Un'Goro Dirt Piles, Bloodpetal
--                Sprouts, Blood of Heroes); not gated
-- The fields name the engine fields the sliders set.
---------------------------------------------------------------------------------------

MinimapEngine.GATHER_GROUPS = {
    { key = "Professions", label = "Herbs, ore and fishing", filter = "Gathering",
      kinds = { "Herb", "Mine", "Fish" }, profession = true,
      opacity = "GatherOpacity", scale = "GatherIconScale", backdrop = "GatherBackdropOpacity" },
    { key = "Treasure", label = "Treasure", filter = "Treasure", kinds = { "Treasure" },
      opacity = "TreasureOpacity", scale = "TreasureIconScale", backdrop = "TreasureBackdropOpacity" },
    { key = "Other", label = "Other gathering", filter = "GatherOther", kinds = { "Other" },
      opacity = "OtherGatherOpacity", scale = "OtherGatherIconScale", backdrop = "OtherGatherBackdropOpacity" },
}
-- dbType -> its group.
local GATHER_GROUP_OF = {}
for _, g in ipairs(MinimapEngine.GATHER_GROUPS) do
    for _, kind in ipairs(g.kinds) do GATHER_GROUP_OF[kind] = g end
end

-- Base size; the group's size slider (e.g. self.GatherIconScale) multiplies it.
local GATHER_ICON_SIZE = 12
-- World units, tuned by eye: how close counts as "near" (brighter).
local GATHER_NEARBY_RANGE = 3
local GATHER_NEARBY_RANGE_SQ = GATHER_NEARBY_RANGE * GATHER_NEARBY_RANGE
-- Alpha of icons that aren't near. Keep it high: most visible icons aren't
-- near, so this mostly decides whether they can be seen at all.
local GATHER_DIM_ALPHA = 0.85
-- Node glow (1.27) is parked: see UpdateGatherIcons.
local GATHER_GLOW_ENABLED = false
-- Backdrop halo behind each icon for contrast: a flat 2 px on every side,
-- whatever the size slider.
local GATHER_BACKDROP_PAD = 2
-- Default for the backdrop-opacity slider (MapContextMenu.lua).
local DEFAULT_GATHER_BACKDROP_OPACITY = 0.7

-- Fallback icon per category, for a node ID GatherNodeInfo.lua doesn't know.
local GATHER_ICON_TEX = {
    Herb     = "Interface\\Icons\\Trade_Herbalism",
    Mine     = "Interface\\Icons\\Trade_Mining",
    Fish     = "Interface\\Icons\\Trade_Fishing",
    Treasure = "Interface\\Icons\\INV_Misc_Bag_10",
    Other    = "Interface\\Icons\\INV_Misc_Bag_10",
}

-- Per-species name, icon and skill level (Map/Data/GatherNodeInfo.lua):
-- [dbType][nodeID] = { name=, level=(Herb/Mine only), tex= }.
local GATHER_NODE_INFO = _G.AzerothAtlasGatherNodeInfo

-- Profession-difficulty colours: orange at the skill floor, yellow and
-- green as your skill passes it, red below it (can't harvest). Fish and
-- Treasure have no level and show gold.
-- Returns r, g, b, cantHarvest (true only for red).
local function GatherNodeColor(info, curSkill)
    if not info or not info.level then
        return 1, 0.82, 0, false
    end
    if not curSkill or curSkill < info.level then
        return 1, 0.1, 0.1, true
    end
    local over = curSkill - info.level
    if over <= 25 then
        return 1, 0.5, 0.25, false
    elseif over <= 75 then
        return 1, 1, 0, false
    else
        return 0.1, 1, 0.1, false
    end
end

-- Read on hover, not cached in the point list, so a skill-up shows
-- without a re-scan.
local function GetCurrentGatherSkill(dbType)
    if dbType ~= "Herb" and dbType ~= "Mine" then return nil end
    local wantName = (dbType == "Herb") and "Herbalism" or "Mining"
    local p1, p2 = GetProfessions()
    for _, idx in ipairs({ p1, p2 }) do
        if idx then
            local name, _, skillLevel = GetProfessionInfo(idx)
            if name == wantName then return skillLevel end
        end
    end
    return nil
end

local function GatherFrameOnEnter(frm)
    local dbType, nodeID = frm.gatherDbType, frm.gatherNodeID
    if not dbType then return end
    local info = GATHER_NODE_INFO and GATHER_NODE_INFO[dbType] and GATHER_NODE_INFO[dbType][nodeID]
    -- A recorded node the shipped list doesn't know keeps its name as its ID
    -- (Map/GatherRecorder.lua).
    local name = (info and info.name) or (type(nodeID) == "string" and nodeID) or dbType
    local r, g, b, cantHarvest = GatherNodeColor(info, GetCurrentGatherSkill(dbType))

    local label
    if info and info.level then
        if cantHarvest then
            label = string.format("%s (%d - can't harvest)", name, info.level)
        else
            label = string.format("%s (%d)", name, info.level)
        end
    else
        label = name
    end

    GameTooltip:SetOwner(frm, "ANCHOR_CURSOR")
    GameTooltip:SetText(label, r, g, b)
    if frm.gatherMine then
        GameTooltip:AddLine("You gathered here", 0.6, 0.8, 1)
    end
    GameTooltip:Show()
end

local function GatherFrameOnLeave()
    GameTooltip:Hide()
end

-- The static data per dbType: [uiMapID] = { [packedCoord] = nodeID }.
local GATHER_DB = {
    Herb     = _G.AzerothAtlasHerbDB,
    Mine     = _G.AzerothAtlasMineDB,
    Fish     = _G.AzerothAtlasFishDB,
    Treasure = _G.AzerothAtlasTreasureDB,
    Other    = _G.AzerothAtlasOtherDB,
}

-- GatherMate2's GatherMate:DecodeLoc.
local function DecodeGatherCoord(coord)
    return math.floor(coord / 1000000) / 10000, math.floor(coord % 1000000 / 100) / 10000
end

local function GetKnownGatherProfessions()
    local known = {}
    local p1, p2, _, fishing = GetProfessions()
    for _, idx in ipairs({ p1, p2 }) do
        if idx then
            local name = GetProfessionInfo(idx)
            if name == "Herbalism" then known.Herb = true end
            if name == "Mining" then known.Mine = true end
        end
    end
    if fishing then known.Fish = true end
    return known
end

function MinimapEngine:HideGatherFrames()
    for i = 1, #self.GatherFrms do
        self.GatherFrms[i]:Hide()
        -- The backdrop is a sibling frame, not a child of the icon: hide it too.
        self.GatherFrms[i].backdrop:Hide()
    end
end

-- Duplicate nodes: the data comes from crowd-sourced reports that don't
-- always agree on one node's spot. Points of the same species (nodeID)
-- within GATHER_DEDUPE_YARDS collapse to one, at draw time so updated data
-- stays deduplicated. Grouped by species first; a zone can have 800+
-- points. Which of a close pair survives isn't stable, and doesn't matter.
local GATHER_DEDUPE_YARDS = 7
-- Yards to world units (4.575 yards each).
local GATHER_DEDUPE_RANGE_SQ = (GATHER_DEDUPE_YARDS / 4.575) ^ 2

-- pcall per dbType, so one bad zone in the data can't stop the others.
local function CollectGatherZoneNodes(engine, mapId, dbType, pts)
    -- Nodes imported from GatherMate2_Data (GatherRecorder's Import) are added
    -- on top of the shipped tables, which already hold more; pass 2 drops the
    -- duplicates.
    local Recorder = AzerothAtlas.Modules.Map.GatherRecorder
    local imported = Recorder and Recorder:Imported(dbType)
    local importedNodes = imported and imported[mapId]
    local db = GATHER_DB[dbType]
    local zoneNodes = db and db[mapId]
    -- And the nodes you've gathered yourself (Map/GatherRecorder.lua), listed
    -- first so a shipped node in the same spot is the duplicate dropped.
    local mine = Recorder and Recorder:Nodes(dbType, mapId)
    if not zoneNodes and not mine and not importedNodes then return end

    local infoByID = GATHER_NODE_INFO and GATHER_NODE_INFO[dbType]
    local fallbackTex = GATHER_ICON_TEX[dbType]

    -- Pass 1: decode + world-position everything, bucketed by species
    -- (nodeID) so the dedupe pass below only ever compares points that
    -- could possibly be the same physical spawn.
    local bySpecies = {}
    local function add(nodes, isMine)
        for coord, nodeID in pairs(nodes) do
            local gx, gy = DecodeGatherCoord(coord)
            local wx, wy = engine:GetWorldPos(mapId, gx * 100, gy * 100)
            if wx then
                local bucket = bySpecies[nodeID]
                if not bucket then
                    bucket = {}
                    bySpecies[nodeID] = bucket
                end
                bucket[#bucket + 1] = { x = wx, y = wy, mine = isMine }
            end
        end
    end
    if mine then add(mine, true) end
    if importedNodes then add(importedNodes, false) end
    if zoneNodes then add(zoneNodes, false) end

    -- Pass 2: within each species bucket, drop any point landing
    -- within range of one already kept.
    for nodeID, bucket in pairs(bySpecies) do
        local info = infoByID and infoByID[nodeID]
        local tex = (info and info.tex) or fallbackTex
        local kept = {}
        for _, p in ipairs(bucket) do
            local dup = false
            for _, k in ipairs(kept) do
                local dx, dy = p.x - k.x, p.y - k.y
                if dx * dx + dy * dy <= GATHER_DEDUPE_RANGE_SQ then
                    dup = true
                    break
                end
            end
            if not dup then
                kept[#kept + 1] = p
                pts[#pts + 1] = { x = p.x, y = p.y, tex = tex, dbType = dbType, nodeID = nodeID, mine = p.mine }
            end
        end
    end
end

-- Rebuilds the point list for the current zone: on zone change only, the
-- data is static. A newly learned profession shows from the next zone
-- change or /reload.
function MinimapEngine:RefreshGatherIcons()
    local mapId = self.MapId
    local pts = {}
    self.GatherPts = pts
    if not mapId then return end

    -- Each group's own Filter row; the profession kinds only with the
    -- profession.
    local dbTypes = {}
    for _, g in ipairs(MinimapEngine.GATHER_GROUPS) do
        if IsMapFilterOn(g.filter) then
            local known = g.profession and GetKnownGatherProfessions()
            for _, kind in ipairs(g.kinds) do
                if not known or known[kind] then dbTypes[#dbTypes + 1] = kind end
            end
        end
    end

    for _, dbType in ipairs(dbTypes) do
        pcall(CollectGatherZoneNodes, self, mapId, dbType, pts)
    end
end

-- Repositioned on its own 0.1 s throttle from Update(), not every tick: a
-- zone can hold 800+ stationary points.
function MinimapEngine:UpdateGatherIcons()
    local pts = self.GatherPts
    if not pts or #pts == 0 then
        self:HideGatherFrames()
        return
    end

    if #self.GatherFrms < #pts then
        for n = #self.GatherFrms + 1, #pts do
            local frm = self:CreateMiniFrame()
            frm:EnableMouse(true)
            frm:SetScript("OnEnter", GatherFrameOnEnter)
            frm:SetScript("OnLeave", GatherFrameOnLeave)
            -- Backdrop halo: a sibling of frm (parented to self.Frm), kept behind it by
            -- frame level (icon level - 1). A plain solid square: the window skin's
            -- backdrop border overlaps itself at this size.
            frm.backdrop = CreateFrame("Frame", nil, self.Frm, "BackdropTemplate")
            frm.backdrop:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8" })
            frm.backdrop:SetBackdropColor(0, 0, 0, 1)
            -- Node glow: the quest pins' focus glow, pulsing behind the icon.
            frm.glow = frm:CreateTexture(nil, "BACKGROUND")
            frm.glow:SetTexture("Interface\\Cooldown\\star4")
            frm.glow:SetBlendMode("ADD")
            frm.glow:SetPoint("CENTER")
            frm.glow:SetVertexColor(1, 0.82, 0.3, 1)
            frm.glow:Hide()
            self.GatherFrms[n] = frm
        end
    end

    local level = (self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET
    local px, py = self.PlyrX, self.PlyrY
    -- Node glow (Settings > Map > Gathered nodes): one pulse value for
    -- every node this tick, GatherGlowSpeed pulses a second.
    local prof = AzerothAtlas.db and AzerothAtlas.db.profile
    -- Off: the data says where a node can spawn, not whether one is up, so
    -- every spot pulsed. Parked until live nodes can be told apart (GitHub
    -- issue #2); GATHER_GLOW_ENABLED turns it back on.
    local glowOn = GATHER_GLOW_ENABLED and (not prof or prof.GatherGlow ~= false)
    local glowNearOnly = prof and prof.GatherGlowNearOnly
    local pulse = 0
    if glowOn then
        local speed = (prof and prof.GatherGlowSpeed) or 1
        pulse = 0.2 + 0.6 * (0.5 + 0.5 * math.sin(GetTime() * speed * 2 * math.pi))
    end
    for i, pt in ipairs(pts) do
        local frm = self.GatherFrms[i]
        if frm.svcTex ~= pt.tex then
            frm.texture:SetTexture(pt.tex)
            frm.svcTex = pt.tex
        end
        frm.gatherDbType, frm.gatherNodeID, frm.gatherMine = pt.dbType, pt.nodeID, pt.mine
        -- The point's group decides its size, opacity and backdrop.
        local g = GATHER_GROUP_OF[pt.dbType] or MinimapEngine.GATHER_GROUPS[1]
        local size = GATHER_ICON_SIZE * (self[g.scale] or 1)
        local opacity = self[g.opacity] or 1
        if self:ClipFrameW(frm, pt.x, pt.y, size, size) then
            frm:SetFrameLevel(level)
            local near = px and py
                and ((pt.x - px) ^ 2 + (pt.y - py) ^ 2) <= GATHER_NEARBY_RANGE_SQ
            local alpha = (near and 1 or GATHER_DIM_ALPHA) * opacity
            frm.texture:SetAlpha(alpha)
            frm.backdrop:ClearAllPoints()
            frm.backdrop:SetPoint("TOPLEFT", frm, "TOPLEFT", -GATHER_BACKDROP_PAD, GATHER_BACKDROP_PAD)
            frm.backdrop:SetPoint("BOTTOMRIGHT", frm, "BOTTOMRIGHT", GATHER_BACKDROP_PAD, -GATHER_BACKDROP_PAD)
            frm.backdrop:SetFrameLevel(math.max(1, level - 1))
            frm.backdrop:SetAlpha(alpha * (self[g.backdrop] or DEFAULT_GATHER_BACKDROP_OPACITY))
            frm.backdrop:Show()
            if glowOn and (near or not glowNearOnly) then
                frm.glow:SetSize(size * 2.4, size * 2.4)
                frm.glow:SetAlpha(pulse * opacity)
                frm.glow:Show()
            else
                frm.glow:Hide()
            end
        else
            frm.backdrop:Hide()
        end
    end
    for n = #pts + 1, #self.GatherFrms do
        self.GatherFrms[n]:Hide()
        self.GatherFrms[n].backdrop:Hide()
    end
end

-- /aatlas scanblips: a diagnostic. Lists every distinct texture or atlas
-- path on the real Minimap, grouped with a count. Run it on a node and
-- away from one, and compare.
local function ScanMinimapBlipTextures()
    local counts, order = {}, {}
    for _, region in ipairs({ Minimap:GetRegions() }) do
        if region.GetObjectType and region:GetObjectType() == "Texture" then
            local path = region:GetTexture()
            local key = path and tostring(path) or "<no texture>"
            local atlas = region.GetAtlas and region:GetAtlas()
            if atlas and atlas ~= "" then
                key = key .. " (atlas: " .. atlas .. ")"
            end
            if not counts[key] then
                counts[key] = 0
                order[#order + 1] = key
            end
            counts[key] = counts[key] + 1
        end
    end
    table.sort(order, function(a, b) return counts[a] > counts[b] end)
    return order, counts
end

-- Also reports IsVisible/IsShown and raw region and child counts. Blips on
-- this client are child frames, not texture regions.
AzerothAtlas.Core.SlashCommands:Register("scanblips", function()
    local Logger = AzerothAtlas.Core.Logger:Get("Map")
    local numRegions = select("#", Minimap:GetRegions())
    local numChildren = select("#", Minimap:GetChildren())
    Logger:info("Minimap:IsShown()=%s IsVisible()=%s regions=%d children=%d",
        tostring(Minimap:IsShown()), tostring(Minimap:IsVisible()), numRegions, numChildren)
    local order, counts = ScanMinimapBlipTextures()
    Logger:info("Minimap texture regions: %d distinct path(s)", #order)
    for _, key in ipairs(order) do
        Logger:info("  x%d  %s", counts[key], key)
    end
end, "dump real Minimap texture regions, grouped by path (gathering-node active-detection research)")

-- /aatlas diffblips start, then /aatlas diffblips: snapshots the Minimap's
-- children (stand away from any node), then lists the children added or
-- removed since, each described by name and the textures inside it.
-- Snapshot keys are the frames themselves; most blips are anonymous.
local blipSnapshot

-- Describes a child: recurses a few levels for a texture, and gives its
-- pixel size and offset from the Minimap's centre (blips are small and off
-- centre).
local function DescribeMinimapChild(child)
    local parts = {}
    local name = child.GetName and child:GetName()
    parts[#parts + 1] = name or tostring(child)

    if child.GetSize then
        local w, h = child:GetSize()
        parts[#parts + 1] = ("size:%.0fx%.0f"):format(w or 0, h or 0)
    end
    if child.GetCenter and Minimap.GetCenter then
        local cx, cy = child:GetCenter()
        local mx, my = Minimap:GetCenter()
        if cx and mx then
            parts[#parts + 1] = ("offset:%.0f,%.0f"):format(cx - mx, cy - my)
        end
    end

    local seen = {}
    local function scanRegions(frame, remaining)
        if seen[frame] then return end
        seen[frame] = true
        if frame.GetRegions then
            for _, r in ipairs({ frame:GetRegions() }) do
                if r.GetObjectType and r:GetObjectType() == "Texture" then
                    local atlas = r.GetAtlas and r:GetAtlas()
                    local tex = r.GetTexture and r:GetTexture()
                    if atlas and atlas ~= "" then
                        parts[#parts + 1] = "atlas:" .. atlas
                    elseif tex then
                        parts[#parts + 1] = "tex:" .. tostring(tex)
                    end
                end
            end
        end
        if remaining > 0 and frame.GetChildren then
            for _, sub in ipairs({ frame:GetChildren() }) do
                scanRegions(sub, remaining - 1)
            end
        end
    end
    scanRegions(child, 3)

    return table.concat(parts, "  ")
end

AzerothAtlas.Core.SlashCommands:Register("diffblips", function(rest)
    local Logger = AzerothAtlas.Core.Logger:Get("Map")

    if rest == "start" then
        blipSnapshot = {}
        local n = 0
        for _, child in ipairs({ Minimap:GetChildren() }) do
            blipSnapshot[child] = true
            n = n + 1
        end
        Logger:info("diffblips: snapshot taken (%d children) - now walk to a node and run '/aatlas diffblips'", n)
        return
    end

    if not blipSnapshot then
        Logger:warn("diffblips: no snapshot yet - run '/aatlas diffblips start' first, away from any node")
        return
    end

    local current, added, removed = {}, {}, {}
    for _, child in ipairs({ Minimap:GetChildren() }) do
        current[child] = true
        if not blipSnapshot[child] then
            added[#added + 1] = child
        end
    end
    for child in pairs(blipSnapshot) do
        if not current[child] then
            removed[#removed + 1] = child
        end
    end

    Logger:info("diffblips: %d added, %d removed since snapshot", #added, #removed)
    for _, child in ipairs(added) do
        Logger:info("  + %s", DescribeMinimapChild(child))
    end
    for _, child in ipairs(removed) do
        Logger:info("  - %s", DescribeMinimapChild(child))
    end
end, "diff Minimap's child frames vs. a snapshot ('/aatlas diffblips start' first) - gathering-node active-detection research")

-- /aatlas mmpassengers: every shown descendant of Minimap (frames and
-- regions), and whether the live-blip hide pass caught it. Only useful
-- while live blips are shown (self.MMOwn).
AzerothAtlas.Core.SlashCommands:Register("mmpassengers", function()
    local Logger = AzerothAtlas.Core.Logger:Get("Map")
    local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine
    if not MinimapEngine.MMOwn or not MinimapEngine.MMFrm then
        Logger:warn("mmpassengers: live patch isn't shown right now (MMOwn=%s) - turn on gathering tracking first",
            tostring(MinimapEngine.MMOwn))
        return
    end

    -- Only shown entries are logged: there can be thousands of descendants.
    local hidden = MinimapEngine.MMHiddenChildren or {}
    local n, shownCount = 0, 0
    local function walk(frm, depth)
        for _, region in ipairs({ frm:GetRegions() }) do
            n = n + 1
            if region:IsShown() then
                shownCount = shownCount + 1
                Logger:info("  [region]%s shown:true hidden-by-us:%s  %s",
                    ("  "):rep(depth), tostring(hidden[region] == true),
                    DescribeMinimapChild(region))
            end
        end
        for _, child in ipairs({ frm:GetChildren() }) do
            n = n + 1
            if child:IsShown() then
                shownCount = shownCount + 1
                Logger:info("  [frame] %s shown:true hidden-by-us:%s  %s",
                    ("  "):rep(depth), tostring(hidden[child] == true),
                    DescribeMinimapChild(child))
            end
            walk(child, depth + 1)
        end
    end
    Logger:info("mmpassengers: walking Minimap's full descendant tree (shown-only)...")
    walk(MinimapEngine.MMFrm, 0)
    Logger:info("mmpassengers: %d shown out of %d total descendant(s)", shownCount, n)
end, "dump only the SHOWN frames/regions under the live Minimap patch, hidden-by-us state (build-order step 17 diagnostic)")

---------------------------------------------------------------------------------------
-- "What map should we show": our own glue, built from the same primitives
-- as Carbonite's MapIDs.lua.
---------------------------------------------------------------------------------------

-- Carbonite's CanonicalizeMapID (MapIDs.lua), without its alias cache.
function MinimapEngine:CanonicalizeMapID(mapID)
    if not mapID or mapID == 0 then return mapID end
    local worldInfo = self.MapWorldInfo
    if not worldInfo then return mapID end
    for canonicalID, info in pairs(worldInfo) do
        local aliases = info and info.PlayerMapID
        if aliases == mapID then
            return canonicalID
        elseif type(aliases) == "table" then
            for _, aliasID in pairs(aliases) do
                if aliasID == mapID then return canonicalID end
            end
        end
    end
    return mapID
end

-- Carbonite's GetDisplayableMapForPlayer (MapIDs.lua), without its
-- instance-floor and old-MapID handling.
-- In some open-world caves (Maraudon's outer caves) the game has no zone map
-- and reports the continent, which the catalog doesn't hold. Then the zone
-- under the player (C_Map.GetMapInfoAtPosition) is shown, and
-- PositionViaContinent places the player on it. Nil when the map isn't a
-- continent, in an instance, or no catalogued zone is there.
local CONTINENT_TYPE = Enum and Enum.UIMapType and Enum.UIMapType.Continent
if type(CONTINENT_TYPE) ~= "number" then CONTINENT_TYPE = 2 end

function MinimapEngine:ZoneUnderPlayer(contMap)
    if not contMap or contMap == 0 or IsInInstance() then return nil end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(contMap)
    if not info or info.mapType ~= CONTINENT_TYPE or not C_Map.GetMapInfoAtPosition then return nil end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, contMap, "player")
    if not ok or not p then return nil end
    local x, y = p:GetXY()
    if not x or (x == 0 and y == 0) then return nil end
    local ok2, at = pcall(C_Map.GetMapInfoAtPosition, contMap, x, y)
    local zone = ok2 and at and at.mapID and self:CanonicalizeMapID(at.mapID)
    if zone and zone ~= contMap and self:FindContinent(zone) then return zone end
    return nil
end

-- The player's 0-1 position on `zone`, worked out from the continent
-- map the game reports (its position -> world -> the zone's map), for
-- when the zone's own GetPlayerMapPosition gives nothing. Or nil.
function MinimapEngine:PositionViaContinent(zone)
    local contMap = self.ContinentMap
    if not contMap or not C_Map.GetWorldPosFromMapPos or not C_Map.GetMapPosFromWorldPos then return nil end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, contMap, "player")
    if not ok or not p then return nil end
    local ok2, instanceID, world = pcall(C_Map.GetWorldPosFromMapPos, contMap, p)
    if not ok2 or not world then return nil end
    local ok3, _, zp = pcall(C_Map.GetMapPosFromWorldPos, instanceID, world, zone)
    if ok3 and zp then return zp end
    return nil
end

function MinimapEngine:GetDisplayableMapForPlayer()
    local rawMapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local displayableMapID = rawMapID or 0
    if MapUtil and MapUtil.GetDisplayableMapForPlayer then
        local ok, mapID = pcall(MapUtil.GetDisplayableMapForPlayer)
        if ok and mapID then displayableMapID = mapID end
    end
    local zone = self:ZoneUnderPlayer(displayableMapID)
    if zone then
        self.ContinentMap, self.ContinentZone = displayableMapID, zone
        return zone
    end
    self.ContinentMap, self.ContinentZone = nil, nil
    return self:CanonicalizeMapID(displayableMapID) or 0
end

-- Which continent a map is on. MapWorldInfo rows have no .Cont field;
-- membership lives in MapZones[1..ContCnt] (Carbonite's IsNormalMap search).
function MinimapEngine:FindContinent(mapId)
    for cont = 1, self.ContCnt or 0 do
        local list = self.MapZones and self.MapZones[cont]
        if list then
            for _, zoneId in ipairs(list) do
                if zoneId == mapId then return cont end
            end
        end
    end
    -- Dungeon floors registered by RegisterInstanceMap.
    local inst = self.MapZones and self.MapZones[self.DUNGEON_CONT]
    if inst then
        for _, zoneId in ipairs(inst) do
            if zoneId == mapId then return self.DUNGEON_CONT end
        end
    end
    return nil
end

-- Detects a zone change and reacts: recompute Cont/Zone and pan (not snap)
-- to the new zone. Cheap every tick: it returns early when nothing changed.
function MinimapEngine:RefreshCurrentZone()
    -- The big map can browse Azeroth, a continent, a zone or a dungeon
    -- (BrowseTo). The viewed map is MapId/Cont/Zone; the player's own map is
    -- PlyrMapId/PlyrCont/PlyrZone.
    local browsing = self:IsBrowsing()
    local mapId
    if browsing then
        local raw = self:GetDisplayableMapForPlayer()
        if raw ~= self.PlyrMapId then
            self.PlyrMapId = raw
            self.PlyrCont = raw and raw ~= 0 and self:FindContinent(raw) or nil
            self.PlyrZone = self.PlyrCont and raw or nil
        end
        if self.BrowseInstance then
            mapId = self:ResolveDungeonMap(nil)
            if not mapId then
                -- Nothing to draw for that dungeon: back to the player.
                self.BrowseFailed = self.BrowseName
                self:StopBrowse()
                return
            end
        else
            mapId = self.BrowseMapId
        end
    else
        mapId = self:GetDisplayableMapForPlayer()
        -- Inside a dungeon, the floor the player is on (for a Forever dungeon,
        -- possibly one of ResolveDungeonMap's made-up art floors).
        mapId = self:ResolveDungeonMap(mapId) or mapId
        -- The map can be named a moment before the game says we're in an instance
        -- (battleground load-in). A map that found no home gets another try
        -- instead of staying blank.
        if mapId and mapId ~= 0 and mapId == self.MapId and not self.Cont
                and self:RegisterInstanceMap(mapId) then
            self.MapId = nil
        end
    end
    if not mapId or mapId == 0 or mapId == self.MapId then
        if not browsing then
            self.PlyrMapId, self.PlyrCont, self.PlyrZone = self.MapId, self.Cont, self.Zone
        end
        return
    end

    local cont, zone, wide, allConts
    if browsing and mapId == self.AZEROTH_MAP then
        cont = (self.PlyrCont and self.PlyrCont >= 1 and self.PlyrCont <= 2) and self.PlyrCont or 2
        zone = self.MapZones[0][cont]
        wide, allConts = true, true
    elseif browsing and self:ContinentForRoot(mapId) then
        cont = self:ContinentForRoot(mapId)
        zone = mapId
        wide = true
    else
        cont = self:FindContinent(mapId) or self:RegisterInstanceMap(mapId)
        zone = cont and mapId or nil
    end
    self.MapId = mapId
    self.Cont = cont
    self.PlyrPosUnknown = nil
    self.Zone = zone
    self.WideView, self.ShowAllConts = wide, allConts
    if not browsing then
        self.PlyrMapId, self.PlyrCont, self.PlyrZone = mapId, cont, self.Zone
    end

    -- Static per-map icons are resolved on zone change, not every tick.
    self:RefreshServiceIcons()

    -- Quest icons refresh at once on entry, so the last zone's list doesn't
    -- linger until the throttle.
    self:RefreshQuestIcons()

    self:RefreshGatherIcons()
    -- Rare spawns (Map/RarePins.lua).
    if self.RefreshRareIcons then pcall(self.RefreshRareIcons, self) end

    if not cont then
        -- Not in the catalog (an instance, or Forever-only content): clear the
        -- tile pool rather than show the last zone's art.
        self:HideZoneTileFrames(self.TileFrms, true)
        self.CurWorldUpdateMapId = nil
        self.AreaArtMapId = nil     -- textures just cleared; reload on return
        return
    end

    -- Pan to the zone's centre, not GetWorldZoneInfo's x, y (the zone's
    -- top-left anchor): that left most of the window blank. Same as
    -- Carbonite's CenterMap via GetWorldPos(mapId, 50, 50).
    local _, x, y, zw, zh = self:GetWorldZoneInfo(cont, mapId)
    if allConts then x, y, zw, zh = self:GetAzerothRect() end
    -- A cave opened from its pin fits the cave, not the zone.
    local cr = browsing and self.BrowseCave and self:BrowsedCave()
    if cr then x, y, zw, zh = cr.x, cr.y, cr.w, cr.h end
    local ZoomController = AzerothAtlas.Modules.Map.ZoomController
    if ZoomController and x and browsing and self.MapW and self.MapH and zw > 0 then
        -- Browsing: fit what was picked into the window - or, back from a
        -- cave (CloseCave), the zoom and spot from before it.
        local back = self.CaveRestore
        self.CaveRestore = nil
        if back then
            ZoomController:Move(back.x, back.y, back.scale, 15)
        else
            ZoomController:Move(x + zw / 2, y + zh / 2, min(self.MapW / zw, self.MapH / zh) * .9, 15)
        end
    elseif ZoomController and x then
        -- A dungeon floor opens zoomed to fit the window (the outdoor zoom would
        -- show it as a speck); the outdoor zoom comes back on leaving.
        local scale
        if cont == self.DUNGEON_CONT and self.MapW and self.MapH and zw > 0 then
            if not self.ScaleBeforeDungeon then self.ScaleBeforeDungeon = self.Scale end
            scale = MinimapEngine.DungeonOpenScale(self.MapW, self.MapH, zw, zh)
        else
            if self.ScaleBeforeDungeon then
                scale = self.ScaleBeforeDungeon
                self.ScaleBeforeDungeon = nil
            end
            -- A main city zooms in from the zoom you came in with (once: back from a
            -- city's dungeon, Ragefire Chasm, it keeps the city's), and leaving gives
            -- that zoom back.
            local clicks = MinimapEngine.CityClicks()
            if MinimapEngine.CITY_MAPS and MinimapEngine.CITY_MAPS[mapId] and clicks > 0 then
                if not self.ScaleBeforeCity then
                    self.ScaleBeforeCity = scale or self.Scale
                    scale = MinimapEngine.CityOpenScale(self.ScaleBeforeCity, clicks)
                end
            elseif self.ScaleBeforeCity then
                scale = self.ScaleBeforeCity
                self.ScaleBeforeCity = nil
            end
        end
        ZoomController:Move(x + zw / 2, y + zh / 2, scale, 15)
    end
    -- Back from browsing ("My Map"): land on the player, not the zone's
    -- middle, even with Center off.
    if self.ReturnToPlayer and not browsing then
        self.ReturnToPlayer = nil
        if ZoomController and self.PlyrX and not self.PlyrPosUnknown then
            ZoomController:Move(self.PlyrX, self.PlyrY, nil, 15)
        end
    end
end

---------------------------------------------------------------------------------------
-- Browsing (the big map's buttons):
--   BrowseTo("azeroth")             every continent at once
--   BrowseTo("map", mapId)          a continent root (12 / 13) or a zone
--   BrowseTo("dungeon", instanceID) a dungeon's floors, from outside
--   BrowseTo("cave", ...)           a cave's own map over its zone
--   StopBrowse()                    back to the player's own map
-- While browsing the map doesn't follow the player; the player marker
-- still draws wherever the player is.
---------------------------------------------------------------------------------------

MinimapEngine.AZEROTH_MAP = 947

function MinimapEngine:IsBrowsing()
    return (self.BrowseMapId or self.BrowseInstance) and true or false
end

-- Continent index for a continent root map (MapZones[0]: 12, 13), or nil.
function MinimapEngine:ContinentForRoot(mapId)
    local roots = self.MapZones and self.MapZones[0]
    for cont = 1, self.ContCnt or 0 do
        if roots and roots[cont] == mapId and self.MapInfo[cont] and self.MapInfo[cont].FileName then
            return cont
        end
    end
    return nil
end

-- World rectangle (x, y, w, h) holding every continent's drawn art.
function MinimapEngine:GetAzerothRect()
    local x1, y1, x2, y2
    for cont = 1, self.ContCnt or 0 do
        local info = self.MapInfo[cont]
        local _, x, y, w, h = self:GetWorldZoneInfo(cont, 0)
        if info and info.FileName and x then
            -- Only the middle columns of a continent image are drawn
            -- (ContBlks), so only they count.
            local mask = self.ContBlks and self.ContBlks[cont]
            local c1, c2 = 4, 1
            for col = 1, 4 do
                if not mask or mask[col] ~= 0 then
                    c1, c2 = min(c1, col), max(c2, col)
                end
            end
            local lx, rx = x + w * (c1 - 1) / 4, x + w * c2 / 4
            x1 = x1 and min(x1, lx) or lx
            x2 = x2 and max(x2, rx) or rx
            y1 = y1 and min(y1, y) or y
            y2 = y2 and max(y2, y + h) or (y + h)
        end
    end
    if not x1 then return nil end
    return x1, y1, x2 - x1, y2 - y1
end

function MinimapEngine:MapName(mapId)
    if mapId == self.AZEROTH_MAP then return "Azeroth" end
    local cont = self:ContinentForRoot(mapId)
    if cont then return self.MapInfo[cont].Name end
    local winfo = self.MapWorldInfo and self.MapWorldInfo[mapId]
    if winfo and winfo.Name then return winfo.Name end
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(mapId)
    return info and info.name or ("Map " .. tostring(mapId))
end

function MinimapEngine:BrowseTo(kind, id, name, wing)
    -- "cave": a cave's own map over its zone, zoomed to it.
    if kind == "cave" then
        local cave
        for _, c in ipairs(AzerothAtlas.CaveMaps or {}) do if c.id == id then cave = c end end
        if not cave then return end
        -- What to go back to when the cave's X is clicked (CloseCave):
        -- kept from the first cave opened, not one cave to the next.
        if not self.BrowseCave then
            self.CaveReturn = {
                mapId = self.BrowseMapId, instance = self.BrowseInstance, name = self.BrowseName,
                x = self.MapPosX, y = self.MapPosY, scale = self.Scale,
            }
        end
        self.BrowseCave = id
        kind, id, name = "map", cave.zone, name or cave.floor or cave.name
    else
        self.BrowseCave, self.CaveReturn = nil, nil
    end
    if kind ~= "dungeon" then self.BrowseWing = nil end
    if kind == "azeroth" then
        self.BrowseMapId, self.BrowseInstance = self.AZEROTH_MAP, nil
    elseif kind == "dungeon" then
        self.BrowseMapId, self.BrowseInstance = nil, id
        -- Lower or Upper Blackrock Spire (WING_SPLIT): the floors are built
        -- again so the wing's first level is the one shown.
        self.BrowseWing = WING_SPLIT[id] and wing or nil
        self.DungeonKey = nil
    else
        self.BrowseMapId, self.BrowseInstance = id, nil
    end
    self.BrowseName = name or (kind == "azeroth" and "Azeroth") or (id and self:MapName(id))
    self.BrowseFailed = nil
    if not self.BrowseSavedScale then self.BrowseSavedScale = self.Scale end
    self.MapId = nil            -- RefreshCurrentZone redraws on the next tick
    self.ViewFloor = nil
end

function MinimapEngine:StopBrowse()
    if not self:IsBrowsing() then return end
    self.BrowseMapId, self.BrowseInstance, self.BrowseName = nil, nil, nil
    self.BrowseWing = nil
    self.BrowseCave, self.CaveReturn = nil, nil
    self.WideView, self.ShowAllConts = nil, nil
    self.MapId = nil
    self.ViewFloor = nil
    local scale = self.BrowseSavedScale
    self.BrowseSavedScale = nil
    self.ReturnToPlayer = true
    local ZoomController = AzerothAtlas.Modules.Map.ZoomController
    if ZoomController and self.PlyrX then
        ZoomController:Move(self.PlyrX, self.PlyrY, scale, 15)
    end
end

-- Back to the player: stop browsing, and re-centre even when not browsing
-- (after a manual pan).
-- CloseCave: the big map's X while a cave is open. Back to what was up
-- before the cave (a zone being looked at, at its zoom and spot, or your
-- own map).
function MinimapEngine:CloseCave()
    if not self.BrowseCave then return end
    local back = self.CaveReturn
    if back and back.mapId then
        self:BrowseTo("map", back.mapId, back.name)
        self.CaveRestore = back.x and back
    elseif back and back.instance then
        self:BrowseTo("dungeon", back.instance, back.name)
        self.CaveRestore = back.x and back
    else
        self:StopBrowse()
    end
end

function MinimapEngine:ShowPlayer()
    if self:IsBrowsing() then
        self:StopBrowse()
        return
    end
    self:SetViewFloor(nil)
    local ZoomController = AzerothAtlas.Modules.Map.ZoomController
    if ZoomController and self.PlyrX and not self.PlyrPosUnknown then
        ZoomController:Move(self.PlyrX, self.PlyrY, nil, 10)
    end
end

-- Zones to list for a continent: { {id, name, city}, ... } sorted by name.
local CITY_MAPS = { [1453] = true, [1454] = true, [1455] = true, [1456] = true, [1457] = true, [1458] = true }
MinimapEngine.CITY_MAPS = CITY_MAPS
function MinimapEngine:GetContinentZones(cont)
    local list = {}
    for _, id in ipairs(self.MapZones and self.MapZones[cont] or {}) do
        local winfo = self.MapWorldInfo[id]
        if winfo and winfo.X and winfo.Scale then
            list[#list + 1] = { id = id, name = self:MapName(id), city = CITY_MAPS[id] }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- Dungeons and raids that have something to draw: { {id, name}, ... }.
function MinimapEngine:GetBrowseDungeons()
    local seen, list = {}, {}
    local Instances = AzerothAtlas.QuestData and AzerothAtlas.QuestData.Instances or {}
    local Catalog = AzerothAtlas.Modules.Map.QuestLink:Get("Catalog")
    local rooms = AzerothAtlas.DungeonRoomData or {}
    local fdjNames = AzerothAtlas.DungeonJournal and AzerothAtlas.DungeonJournal.INSTANCE_ID_TO_DUNGEON or {}
    local function nameOf(id)
        local key = Catalog and Catalog.InstanceKey and Catalog:InstanceKey(id)
        local packed = key and Instances[key]
        local n = packed and packed:match("^([^|]+)")
        if n then return n end
        if type(fdjNames[id]) == "string" then return fdjNames[id] end
        local first = rooms.ClientFloors and rooms.ClientFloors[id] and rooms.ClientFloors[id][1]
        local info = first and C_Map.GetMapInfo and C_Map.GetMapInfo(first)
        if info and info.name then return info.name end
        return BUNDLED_ART[id] and BUNDLED_ART[id][1].name or nil
    end
    local function add(id)
        id = tonumber(id)
        if not id or seen[id] then return end
        seen[id] = true
        -- Lower and Upper Blackrock Spire: an entry each, side by side.
        if WING_SPLIT[id] then
            for w, def in ipairs(WING_SPLIT[id]) do
                list[#list + 1] = { id = id, wing = w, name = def.name, aliases = def.aliases }
            end
            return
        end
        local n = nameOf(id)
        if n then list[#list + 1] = { id = id, name = n } end
    end
    for id in pairs(rooms.ClientFloors or {}) do add(id) end
    for id in pairs(rooms.TileFloors or {}) do add(id) end
    for id in pairs(fdjNames) do add(id) end
    for id in pairs(Instances) do if id > 2000 then add(id) end end
    for id in pairs(BUNDLED_ART) do add(id) end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

---------------------------------------------------------------------------------------
-- Coordinates
---------------------------------------------------------------------------------------

-- Zone percent (0-100) of a world point on mapId's map, or nil.
function MinimapEngine:WorldToZone(mapId, wx, wy)
    if not mapId or not wx then return nil end
    local cont = self:FindContinent(mapId)
    local info = cont and self.MapInfo[cont]
    local winfo = self.MapWorldInfo[mapId]
    if not info or not winfo or not winfo.X or not winfo.Scale or winfo.Scale == 0 then return nil end
    return (wx - info.X - winfo.X) / winfo.Scale, (wy - info.Y - winfo.Y) * 1.5 / winfo.Scale
end

-- The zone under a world point (the smallest one, so a city wins over
-- the zone around it) and its percent coordinates.
function MinimapEngine:ZoneAtWorld(wx, wy)
    local best, bx, by, bscale
    local conts = self.ShowAllConts and { 1, 2, 3 } or { self.Cont }
    for _, cont in ipairs(conts) do
        for _, id in ipairs(cont and self.MapZones[cont] or {}) do
            local zx, zy = self:WorldToZone(id, wx, wy)
            if zx and zx >= 0 and zx <= 100 and zy >= 0 and zy <= 100 then
                local sc = self.MapWorldInfo[id].Scale
                if not bscale or sc < bscale then best, bx, by, bscale = id, zx, zy, sc end
            end
        end
    end
    return best, bx, by
end

-- World position under the cursor, or nil when it's off the map.
function MinimapEngine:CursorWorldPos()
    local f = self.Frm
    if not f or not f:IsVisible() or not f:IsMouseOver() then return nil end
    local cx, cy = GetCursorPosition()
    local es = f:GetEffectiveScale()
    local left, top = f:GetLeft(), f:GetTop()
    if not left or not top then return nil end
    local fx, fy = cx / es - left, top - cy / es
    if fy < (self.TitleH or 0) then return nil end
    local wx = self.MapPosXDraw + (fx - self.MapW / 2) / self.ScaleDraw
    local wy = self.MapPosYDraw + (fy - (self.TitleH or 0) - self.MapH / 2) / self.ScaleDraw
    return wx, wy
end

---------------------------------------------------------------------------------------
-- Mouse-wheel zoom, centred on the cursor (Carbonite's Nx.Map:MouseWheel),
-- wired straight to our content frame. No docked-minimap or View3D
-- branches; no PadX (our content frame has no padding).
---------------------------------------------------------------------------------------

function MinimapEngine:MouseWheel(value)
    local frm = self.Frm
    -- MapW/H exist only after Update() has ticked once; a scroll right after
    -- opening would hit nil.
    if not frm or not self.MapW or not self.MapH then return end

    local x, y = GetCursorPosition()
    x = x / frm:GetEffectiveScale()
    y = y / frm:GetEffectiveScale()

    local left = frm:GetLeft()
    local top = frm:GetTop()
    if not left or not top then return end

    -- World position under the cursor before zoom.
    local fx, fy = x - left, top - y
    local ox = self.MapPosX + (fx - self.MapW / 2) / self.Scale
    local oy = self.MapPosY + (fy - self.TitleH - self.MapH / 2) / self.Scale

    local ScrollScale = AzerothAtlas.Modules.Map.ScrollScale
    if not ScrollScale then return end
    self.Scale = ScrollScale:Compute(self.Scale, value)
    self.StepTime = 10

    -- World position under the cursor after zoom.
    local nx = self.MapPosX + (fx - self.MapW / 2) / self.Scale
    local ny = self.MapPosY + (fy - self.TitleH - self.MapH / 2) / self.Scale

    -- Keep the world point under the cursor fixed on screen.
    self.MapPosX = self.MapPosX + ox - nx
    self.MapPosY = self.MapPosY + oy - ny
end

---------------------------------------------------------------------------------------
-- Pan-drag (Carbonite's OnMouseDown/OnMouseUp, left button).
---------------------------------------------------------------------------------------

-- Where the last click was (frame-local pixels), for actions that work
-- "here" (SetGotoAtClick).
function MinimapEngine:CaptureClick()
    local frm = self.Frm
    if frm and self.MapW and self.MapH then
        local cx, cy = GetCursorPosition()
        local effScale = frm:GetEffectiveScale()
        cx, cy = cx / effScale, cy / effScale
        local left, top = frm:GetLeft(), frm:GetTop()
        if left and top then
            self.ClickFrmX, self.ClickFrmY = cx - left, top - cy
        end
    end
end

-- A click with a job set in Settings > Map (Map/MouseActions.lua) does that
-- instead.
local function RunMouseAction(engine, button)
    local MouseActions = AzerothAtlas.Modules.Map.MouseActions
    return MouseActions and MouseActions:Run(engine, button)
end

function MinimapEngine:OnMouseDown(button)
    if button ~= "LeftButton" then return end
    if RunMouseAction(self, button) then
        self.MouseActionDown = true
        return
    end

    -- A left-click on the map closes the right-click menu before a pan starts
    -- (on top of the menu's own outside-click check).
    local MapContextMenu = AzerothAtlas.Modules.Map.MapContextMenu
    if MapContextMenu and MapContextMenu:IsShown() then
        MapContextMenu:Close()
    end

    local frm = self.Frm
    if not frm then return end

    local x, y = GetCursorPosition()
    x = x / frm:GetEffectiveScale()
    y = y / frm:GetEffectiveScale()

    self.LClickTime = GetTime()
    self.Scrolling = true
    self.ScrollingX = x
    self.ScrollingY = y
end

function MinimapEngine:OnMouseUp(button)
    if button == "LeftButton" then
        self.Scrolling = false
        self.MouseActionDown = nil
    elseif button ~= "RightButton" then
        RunMouseAction(self, button)     -- middle, 4, 5: only what you set
    elseif RunMouseAction(self, button) then
        return
    elseif button == "RightButton" then
        -- Our own right-click menu (MapContextMenu.lua), not Carbonite's. A second
        -- right-click closes it.

        -- Capture the click's position now, before the menu opens, so "Set goto
        -- here" uses where you clicked, not where the menu is (Carbonite's
        -- CalcClick).
        local frm = self.Frm
        if frm and self.MapW and self.MapH then
            local cx, cy = GetCursorPosition()
            local effScale = frm:GetEffectiveScale()
            cx, cy = cx / effScale, cy / effScale
            local left, top = frm:GetLeft(), frm:GetTop()
            if left and top then
                self.ClickFrmX, self.ClickFrmY = cx - left, top - cy
            end
        end

        local MapContextMenu = AzerothAtlas.Modules.Map.MapContextMenu
        if MapContextMenu then
            if MapContextMenu:IsShown() then
                MapContextMenu:Close()
            else
                MapContextMenu:Open()
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- Right-click goto and its ant trail (Carbonite's goto, MapEngine.lua):
-- - The click position is captured on mouse-up, before the menu opens
--   (OnMouseUp). FramePosToWorldPos inverts ClipFrameW using the logical
--   (not animated) Scale/MapPosX/Y, the same inversion as MouseWheel.
-- - One in-memory point (GotoWX/WY/GotoCont), never saved, as Carbonite's
--   Nx.Map.Targets. Several waypoints: Map/Waypoints.lua.
-- - The trail: pooled arrows every 15 world units (at most 40) along a
--   straight line, rotated with SetRotation. When standing still a small
--   creep (ArrowScroll) keeps them flowing; only then, or it doubles up
--   with real movement.
-- - Yards: dist * 4.575 (Carbonite's formula). Don't use Coords:YardsBetween:
--   it applies the zone scale twice.
-- - Arrival: within GOTO_ARRIVAL_YARDS (Carbonite's default radius) it
--   clears, with a message and a sound.
---------------------------------------------------------------------------------------

local GOTO_ICON_SIZE = 16
-- The goto dot and trail arrow textures are Style choices (StyleOptions,
-- our own copies in Gfx/Map/), read at each SetTexture call;
-- ApplyStyleChange updates existing frames.
local TRAIL_ARROW_SIZE = 16
-- World units per arrow and the arrow cap (Carbonite's, without its
-- IconNavScale slider).
local TRAIL_ARROW_SPACING = 15
local TRAIL_ARROW_MAX = 40
-- Carbonite's default arrival radius.
local GOTO_ARRIVAL_YARDS = 7
MinimapEngine.GOTO_ARRIVAL_YARDS = GOTO_ARRIVAL_YARDS     -- Quest/HUDArrow.lua
-- Yards per world unit, as in Update()'s speed block. Shared with
-- UpdateCorpseTrack.
local YARDS_PER_WORLDUNIT = 4.575

-- The ant trail, shared by goto, corpse and quest route (Carbonite's
-- DrawTracking). Each caller owns its pool, so trails can show together.
-- r, g, b, a tint the arrows (corpse: red). ArrowScroll is advanced once
-- per tick in Update(), not here.
function MinimapEngine:DrawAntTrail(pool, dx, dy, dist, r, g, b, a)
    local cnt = dist / TRAIL_ARROW_SPACING
    if cnt < 5 then cnt = cnt + .5 end
    cnt = math.min(math.floor(cnt), TRAIL_ARROW_MAX)

    if cnt < 1 then
        for n = 1, #pool do
            pool[n]:Hide()
        end
        return
    end

    if #pool < cnt then
        for n = #pool + 1, cnt do
            local f = self:CreateMiniFrame()
            AzerothAtlas.UI.StyleOptions:ApplyIcon(f.texture, "TrailArrow")
            pool[n] = f
        end
    end

    -- Arrow direction for SetRotation (texture points up unrotated).
    local dir = math.atan2(-dx, -dy)
    local stepX, stepY = dx / cnt, dy / cnt
    local scroll = self.ArrowScroll or 0
    local ox, oy = stepX * scroll, stepY * scroll
    local level = (self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET
    for n = 1, cnt do
        local f = pool[n]
        local wx, wy = self.PlyrX + ox, self.PlyrY + oy
        if self:ClipFrameW(f, wx, wy, TRAIL_ARROW_SIZE, TRAIL_ARROW_SIZE, dir) then
            f.texture:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
            f:SetFrameLevel(level)
        end
        ox, oy = ox + stepX, oy + stepY
    end
    for n = cnt + 1, #pool do
        pool[n]:Hide()
    end
end

function MinimapEngine:FramePosToWorldPos(fx, fy)
    local wx = self.MapPosX + (fx - self.MapW / 2) / self.Scale
    local wy = self.MapPosY + (fy - self.TitleH - self.MapH / 2) / self.Scale
    return wx, wy
end

-- "Set goto here" (MapContextMenu): uses the position captured at
-- right-click (ClickFrmX/Y), not the cursor now.
function MinimapEngine:SetGotoAtClick()
    if not self.ClickFrmX or not self.ClickFrmY then return end
    local wx, wy = self:FramePosToWorldPos(self.ClickFrmX, self.ClickFrmY)
    self.GotoWX, self.GotoWY = wx, wy
    self.GotoCont = self.Cont
    self.GotoName, self.GotoUid = nil, nil
    self.ArrowScroll = 0
end

-- "Clear goto", and on arrival.
function MinimapEngine:ClearGoto()
    local uid = self.GotoUid
    self.GotoWX, self.GotoWY, self.GotoCont = nil, nil, nil
    self.GotoName, self.GotoUid = nil, nil
    -- A waypoint (/way, TomTom: Map/Waypoints.lua) is done with, and the
    -- closest of the rest becomes the goto.
    local Waypoints = AzerothAtlas.Modules.Map.Waypoints
    if Waypoints then Waypoints:OnGotoCleared(uid) end
end

-- The waypoints that aren't the goto, as dimmer goto markers.
function MinimapEngine:UpdateWaypointPins()
    local Waypoints = AzerothAtlas.Modules.Map.Waypoints
    local pool = self.WaypointPinFrms
    if not pool then
        pool = {}
        self.WaypointPinFrms = pool
    end
    local used = 0
    if Waypoints and self.Cont then
        local level = (self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET
        for _, uid in ipairs(Waypoints.List) do
            if uid ~= self.GotoUid and Waypoints:Resolve(uid) and uid.cont == self.Cont then
                used = used + 1
                local f = pool[used]
                if not f then
                    f = self:CreateMiniFrame()
                    AzerothAtlas.UI.StyleOptions:ApplyIcon(f.texture, "GotoMarker")
                    pool[used] = f
                end
                if self:ClipFrameW(f, uid.wx, uid.wy, GOTO_ICON_SIZE * .8, GOTO_ICON_SIZE * .8, 0) then
                    f.texture:SetVertexColor(1, 1, 1, .55)
                    f:SetFrameLevel(level)
                end
            end
        end
    end
    for n = used + 1, #pool do pool[n]:Hide() end
end

-- The next step of a travel route (Map/Travel.lua) for a destination, or
-- nil to head straight there.
local function TravelLeg(dest)
    local Travel = AzerothAtlas.Modules.Map.Travel
    return Travel and Travel:NextLeg(dest)
end

-- UpdateGoto with a travel leg: the goto dot (if it's on this map) and
-- the trail to the leg (if that is) - no arrival check, that is the
-- goto's own.
function MinimapEngine:UpdateGotoLeg(leg)
    if self.GotoFrm and self.Cont == self.GotoCont
            and self:ClipFrameW(self.GotoFrm, self.GotoWX, self.GotoWY, GOTO_ICON_SIZE, GOTO_ICON_SIZE, 0) then
        self.GotoFrm:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET)
        if self.GotoYdLabel then self.GotoYdLabel:Hide() end
    else
        if self.GotoFrm then self.GotoFrm:Hide() end
        if self.GotoYdLabel then self.GotoYdLabel:Hide() end
    end
    if self.Cont ~= leg.cont then
        for i = 1, #self.GotoTrailFrms do self.GotoTrailFrms[i]:Hide() end
        return
    end
    local dx, dy = leg.x - self.PlyrX, leg.y - self.PlyrY
    self:DrawAntTrail(self.GotoTrailFrms, dx, dy, (dx * dx + dy * dy) ^ .5)
end

function MinimapEngine:HideGotoFrames()
    if self.GotoFrm then self.GotoFrm:Hide() end
    if self.GotoYdLabel then self.GotoYdLabel:Hide() end
    for i = 1, #self.GotoTrailFrms do
        self.GotoTrailFrms[i]:Hide()
    end
end

-- Every tick: places the dot, label and trail. Only on the goto's
-- continent (world coordinates are per continent); otherwise hidden.
function MinimapEngine:UpdateGoto()
    self:UpdateWaypointPins()
    -- Travel routing (Map/Travel.lua): when a flight or boat is quicker, the
    -- trail leads to where it starts; the goto dot stays put.
    if self.GotoWX then
        local dest = self.GotoDest or {}
        self.GotoDest = dest
        dest.x, dest.y, dest.cont, dest.kind = self.GotoWX, self.GotoWY, self.GotoCont, "goto"
        dest.name = self.GotoName or "Goto marker"
        local leg = TravelLeg(dest)
        if leg then
            self:UpdateGotoLeg(leg)
            return
        end
    end
    if not self.GotoWX or self.Cont ~= self.GotoCont then
        self:HideGotoFrames()
        return
    end

    local dx = self.GotoWX - self.PlyrX
    local dy = self.GotoWY - self.PlyrY
    local dist = (dx * dx + dy * dy) ^ .5
    local yards = dist * YARDS_PER_WORLDUNIT

    -- Arrived: clear rather than leave the dot on the player.
    if yards < GOTO_ARRIVAL_YARDS then
        self:ClearGoto()
        self:HideGotoFrames()
        UIErrorsFrame:AddMessage("Goto reached", 1, 1, 1, 1)
        PlaySoundFile(567455)
        return
    end

    -- The dot and its yards label, created here on first use (see
    -- TakeOwnership). The label is the dot's child, so it moves with it.
    if not self.GotoFrm then
        self.GotoFrm = self:CreateMiniFrame()
        AzerothAtlas.UI.StyleOptions:ApplyIcon(self.GotoFrm.texture, "GotoMarker")
        local lbl = self.GotoFrm:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("BOTTOM", self.GotoFrm, "TOP", 0, 2)
        self.GotoYdLabel = lbl
    end
    local dotShown = self:ClipFrameW(self.GotoFrm, self.GotoWX, self.GotoWY, GOTO_ICON_SIZE, GOTO_ICON_SIZE, 0)
    if dotShown then
        self.GotoFrm:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET)
        self.GotoYdLabel:SetText(("%dyd"):format(math.ceil(yards)))
        self.GotoYdLabel:Show()
    else
        self.GotoYdLabel:Hide()
    end

    -- The ant trail (untinted for a goto).
    self:DrawAntTrail(self.GotoTrailFrms, dx, dy, dist)
end

---------------------------------------------------------------------------------------
-- Corpse recovery (Carbonite's corpse tracking):
-- - Only while UnitIsDeadOrGhost("player").
-- - Position: C_DeathInfo.GetCorpseMapPosition(mapId), 0-1, so *100 for
--   GetWorldPos. Skipped in battlegrounds (instanceType "pvp").
-- - Icon: Interface\Minimap\POIIcons, cropped with the texcoords of
--   Blizzard's own CorpsePinTemplate (DeathMapDataProvider.xml). Other
--   addons' coordinates crop the wrong cell. Set after ClipFrameW, which
--   resets texcoords.
-- - Trail: DrawAntTrail tinted red, as Carbonite does for its death mode.
-- - No arrival clear: it points at the corpse until you're alive.
-- - A yards label like the goto's.
---------------------------------------------------------------------------------------

local CORPSE_ICON_SIZE = 16
local CORPSE_TEX = "Interface\\Minimap\\POIIcons"
-- Blizzard's CorpsePinTemplate (DeathMapDataProvider.xml). If the icon is
-- ever wrong, fix these four numbers.
local CORPSE_TEX_U1, CORPSE_TEX_U2 = 0.56640625, 0.6328125
local CORPSE_TEX_V1, CORPSE_TEX_V2 = 0.001953125, 0.03515625

function MinimapEngine:HideCorpseFrames()
    self.CorpseWX, self.CorpseWY, self.CorpseCont = nil, nil, nil
    if self.CorpseFrm then self.CorpseFrm:Hide() end
    if self.CorpseYdLabel then self.CorpseYdLabel:Hide() end
    for i = 1, #self.CorpseTrailFrms do
        self.CorpseTrailFrms[i]:Hide()
    end
end

-- Called every tick from Update(), with UpdateGoto.
-- Dying inside an instance leaves the corpse where no outdoor map shows it,
-- and the game gives no corpse position once you release outside. So the
-- instance you died in is remembered (per character, so it survives a
-- relog as a ghost) and, while you're a ghost outside it, the corpse marker
-- and trail lead to its entrance (Catalog:GetInstanceEntrance). Forgotten
-- once you're alive.
local function deathStore()
    local Core = AzerothAtlas.Modules.Map.QuestLink:Get("Core")
    local ok, t = pcall(function() return Core:Char("DeathInstance") end)
    return ok and t or nil
end

local function noteDeathInstance()
    if not IsInInstance() then return end
    local name, instanceType, _, _, _, _, _, id = GetInstanceInfo()
    id = tonumber(id)
    if not id or instanceType == "pvp" or instanceType == "arena" then return end
    local t = deathStore()
    if t then t.id, t.name = id, name end
end

do
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_DEAD")
    f:RegisterEvent("PLAYER_ALIVE")
    f:RegisterEvent("PLAYER_UNGHOST")
    f:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_DEAD" then
            pcall(noteDeathInstance)
        elseif not UnitIsDeadOrGhost("player") then
            -- Alive again (resurrected or back in your body): forget it.
            local t = deathStore()
            if t then t.id, t.name = nil, nil end
        end
    end)
end

-- Entrance of the instance you died in, while you're a ghost outside
-- it: worldX, worldY, label - or nil.
function MinimapEngine:GetDeathEntrance()
    local t = deathStore()
    if not t or not t.id then return nil end
    if IsInInstance() then
        local id = tonumber((select(8, GetInstanceInfo())))
        if id == t.id then return nil end   -- back inside: the run is over
    end
    local Catalog = AzerothAtlas.Modules.Map.QuestLink:Get("Catalog")
    if not Catalog or not Catalog.GetInstanceEntrance then return nil end
    local key = Catalog.InstanceKey and Catalog:InstanceKey(t.id) or t.id
    -- The nearest way back in (Uldaman has a back entrance).
    local name, owner, wx, wy
    if Catalog.GetNearestInstanceEntrance then
        name, owner, wx, wy = Catalog:GetNearestInstanceEntrance(key, self.PlyrX, self.PlyrY, self.Cont)
    else
        name, owner, wx, wy = Catalog:GetInstanceEntrance(key)
    end
    if not wx or self:FindContinent(owner) ~= self.Cont then return nil end
    return wx, wy, (name or t.name or "Dungeon") .. " entrance"
end

-- Fallback: a ghost outdoors whose corpse the game can't place died inside
-- an instance (e.g. before this was remembered): lead to the nearest
-- entrance on this continent. Entrances per continent are built once.
function MinimapEngine:GetNearestEntrance()
    -- No continent yet on a fresh load-in as a ghost: try a later tick.
    if IsInInstance() or not self.PlyrX or not self.Cont then return nil end
    local Catalog = AzerothAtlas.Modules.Map.QuestLink:Get("Catalog")
    local all = AzerothAtlas.QuestData and AzerothAtlas.QuestData.Instances
    if not Catalog or not Catalog.GetInstanceEntrance or not all then return nil end
    self.EntranceCache = self.EntranceCache or {}
    local list = self.EntranceCache[self.Cont]
    if not list then
        list = {}
        for id in pairs(all) do
            local ways = Catalog.GetInstanceEntrances and Catalog:GetInstanceEntrances(id)
            if not ways then
                local name, owner, wx, wy = Catalog:GetInstanceEntrance(id)
                ways = wx and { { name, owner, wx, wy } } or {}
            end
            for _, e in ipairs(ways) do
                if self:FindContinent(e[2]) == self.Cont then
                    list[#list + 1] = { wx = e[3], wy = e[4], name = e[1] }
                end
            end
        end
        self.EntranceCache[self.Cont] = list
    end
    local best, bestD
    for _, e in ipairs(list) do
        local dx, dy = e.wx - self.PlyrX, e.wy - self.PlyrY
        local d = dx * dx + dy * dy
        if not bestD or d < bestD then best, bestD = e, d end
    end
    if not best then return nil end
    return best.wx, best.wy, (best.name or "Dungeon") .. " entrance"
end

function MinimapEngine:UpdateCorpseTrack()
    -- The navigation arrow (Quest/HUDArrow.lua) reads the corpse spot, so it
    -- only exists while there's one to show.
    self.CorpseWX, self.CorpseWY, self.CorpseCont, self.CorpseLabel = nil, nil, nil, nil
    if not UnitIsDeadOrGhost("player") then
        local t = deathStore()
        if t and t.id then t.id, t.name = nil, nil end
        self:HideCorpseFrames()
        return
    end

    local _, instanceType = GetInstanceInfo()
    if instanceType == "pvp" then
        self:HideCorpseFrames()
        return
    end
    -- Dead inside an instance without a PLAYER_DEAD seen (reload while
    -- dead): remember it now.
    if IsInInstance() then
        local t = deathStore()
        if t and not t.id then pcall(noteDeathInstance) end
    end

    local wx, wy, label = self:GetDeathEntrance()
    if not wx then
        local mapId = C_Map.GetBestMapForUnit("player")
        local info = mapId and C_DeathInfo.GetCorpseMapPosition(mapId)
        if info then
            wx, wy = self:GetWorldPos(mapId, info.x * 100, info.y * 100)
        end
        if not wx and UnitIsGhost and UnitIsGhost("player") then
            wx, wy, label = self:GetNearestEntrance()
        end
        if not wx then
            self:HideCorpseFrames()
            return
        end
    end

    if not self.CorpseFrm then
        self.CorpseFrm = self:CreateMiniFrame()
        self.CorpseFrm.texture:SetTexture(CORPSE_TEX)
        -- Yards label, as on the goto dot; the dot's child, so it moves with it.
        local lbl = self.CorpseFrm:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("BOTTOM", self.CorpseFrm, "TOP", 0, 2)
        self.CorpseYdLabel = lbl
    end

    -- Kept for auto-scale; cleared in HideCorpseFrames. The player's continent,
    -- not the one on show (the big map can be browsing another).
    self.CorpseWX, self.CorpseWY, self.CorpseCont = wx, wy, self.PlyrCont or self.Cont
    self.CorpseLabel = label

    local dx = wx - self.PlyrX
    local dy = wy - self.PlyrY
    local dist = (dx * dx + dy * dy) ^ .5

    local dotShown = self:ClipFrameW(self.CorpseFrm, wx, wy, CORPSE_ICON_SIZE, CORPSE_ICON_SIZE, 0)
    if dotShown then
        self.CorpseFrm.texture:SetTexCoord(CORPSE_TEX_U1, CORPSE_TEX_U2, CORPSE_TEX_V1, CORPSE_TEX_V2)
        self.CorpseFrm:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET)
        local yd = ("%dyd"):format(math.ceil(dist * YARDS_PER_WORLDUNIT))
        self.CorpseYdLabel:SetText(label and (label .. "  " .. yd) or yd)
        self.CorpseYdLabel:Show()
    else
        self.CorpseYdLabel:Hide()
    end

    self:DrawAntTrail(self.CorpseTrailFrms, dx, dy, dist, 1, 0, 0, 1)
end

---------------------------------------------------------------------------------------
-- The routed quest destination: a marker where the Quest module's arrow
-- leads, and an ant trail to it (a third DrawAntTrail user, its own pool).
-- The destination comes from Quest/QuestRouting.lua (Routing.Target,
-- already in world space). Tinted gold. Nothing is drawn while the player
-- is inside the objective's area (Target.inside) or when the destination
-- is on another continent.
---------------------------------------------------------------------------------------

local QUEST_ROUTE_ICON_SIZE = 18
local QUEST_ROUTE_R, QUEST_ROUTE_G, QUEST_ROUTE_B = 1, 0.82, 0.2

function MinimapEngine:HideQuestRouteFrames()
    if self.QuestRouteFrm then self.QuestRouteFrm:Hide() end
    if self.QuestRouteYdLabel then self.QuestRouteYdLabel:Hide() end
    for i = 1, #self.QuestTrailFrms do
        self.QuestTrailFrms[i]:Hide()
    end
end

-- Called every tick from Update(), with UpdateGoto/UpdateCorpseTrack.
function MinimapEngine:UpdateQuestRoute()
    local Routing, Core = AzerothAtlas.Modules.Map.QuestLink:Get("Routing"), AzerothAtlas.Modules.Map.QuestLink:Get("Core")
    local t = Routing and Routing.Target
    -- Travel routing: the trail leads to the flight master or boat first
    -- (Map/Travel.lua).
    t = (t and TravelLeg(t)) or t
    if not t or not self.Cont or t.cont ~= self.Cont or t.inside
        or (Core and Core:Opt("RouteTrail") == false) then
        self:HideQuestRouteFrames()
        return
    end

    local dx = t.x - self.PlyrX
    local dy = t.y - self.PlyrY
    local dist = (dx * dx + dy * dy) ^ .5

    if not self.QuestRouteFrm then
        self.QuestRouteFrm = self:CreateMiniFrame()
        AzerothAtlas.UI.StyleOptions:ApplyIcon(self.QuestRouteFrm.texture, "GotoMarker")
        local lbl = self.QuestRouteFrm:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        lbl:SetPoint("BOTTOM", self.QuestRouteFrm, "TOP", 0, 2)
        self.QuestRouteYdLabel = lbl
    end

    if self:ClipFrameW(self.QuestRouteFrm, t.x, t.y, QUEST_ROUTE_ICON_SIZE, QUEST_ROUTE_ICON_SIZE, 0) then
        self.QuestRouteFrm.texture:SetVertexColor(QUEST_ROUTE_R, QUEST_ROUTE_G, QUEST_ROUTE_B, 1)
        self.QuestRouteFrm:SetFrameLevel((self.Frm:GetFrameLevel() or 1) + SERVICE_LEVEL_OFFSET)
        self.QuestRouteYdLabel:SetText(("%dyd"):format(math.ceil(dist * YARDS_PER_WORLDUNIT)))
        self.QuestRouteYdLabel:Show()
    else
        self.QuestRouteYdLabel:Hide()
    end

    self:DrawAntTrail(self.QuestTrailFrms, dx, dy, dist, QUEST_ROUTE_R, QUEST_ROUTE_G, QUEST_ROUTE_B, 1)
end

---------------------------------------------------------------------------------------
-- Debug overlay, shown while Debug mode is on (Logger.minLevel, set by the
-- Settings checkbox or /aatlas debug).
---------------------------------------------------------------------------------------

local debugFrm, debugText

-- Its dragged position, saved on the root profile (AzerothAtlas.db.profile):
-- the overlay isn't a registered Module.
local function saveDebugOverlayPosition()
    if not (AzerothAtlas.db and AzerothAtlas.db.profile) then return end
    local point, _, relPoint, x, y = debugFrm:GetPoint()
    if not point then return end
    AzerothAtlas.db.profile.DebugOverlay = { point = point, relPoint = relPoint, x = x, y = y }
end

local function ensureDebugOverlay()
    if debugFrm then return end
    debugFrm = CreateFrame("Frame", "AzerothAtlasMapDebug", UIParent, "BackdropTemplate")
    debugFrm:SetSize(460, 320)

    local saved = AzerothAtlas.db and AzerothAtlas.db.profile and AzerothAtlas.db.profile.DebugOverlay
    if saved and saved.point and saved.x and saved.y then
        debugFrm:SetPoint(saved.point, UIParent, saved.relPoint or saved.point, saved.x, saved.y)
    else
        debugFrm:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 10, -10)
    end

    debugFrm:SetFrameStrata("TOOLTIP")
    debugFrm:SetBackdrop({
        bgFile = "Interface\\Buttons\\White8x8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 9, edgeSize = 9,
        insets = { left = 1, right = 1, top = 1, bottom = 1 },
    })
    debugFrm:SetBackdropColor(0, 0, 0, 0.85)

    -- Movable; its position is saved on every drag stop.
    debugFrm:SetMovable(true)
    debugFrm:EnableMouse(true)
    debugFrm:RegisterForDrag("LeftButton")
    debugFrm:SetScript("OnDragStart", debugFrm.StartMoving)
    debugFrm:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        saveDebugOverlayPosition()
    end)

    debugText = debugFrm:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    debugText:SetPoint("TOPLEFT", 6, -6)
    debugText:SetPoint("BOTTOMRIGHT", -6, 6)
    debugText:SetJustifyH("LEFT")
    debugText:SetJustifyV("TOP")
    debugText:SetWordWrap(true)
end

-- Formats a possibly-nil field: Cont/Zone are nil by design in instances.
local function fmtNum(v, fmt)
    if type(v) ~= "number" then return tostring(v) end
    return (fmt or "%.2f"):format(v)
end

local DEBUG_HEADER_COLOR = "|cffffd100%s|r"

-- Grouped by what each test watches. `Animating` is derived: whether
-- Scale is still catching up to ScaleDraw.
function MinimapEngine:UpdateDebugOverlay()
    -- Off hides the overlay and stops updating it.
    local Logger = AzerothAtlas.Core.Logger
    if Logger.minLevel ~= Logger.LEVEL.DEBUG then
        if debugFrm then debugFrm:Hide() end
        return
    end

    ensureDebugOverlay()
    debugFrm:Show()

    local animating = math.abs((self.ScaleDraw or 0) - (self.Scale or 0)) > 0.001
        or (self.MapPosXDraw or 0) ~= (self.MapPosX or 0)
        or (self.MapPosYDraw or 0) ~= (self.MapPosY or 0)

    local lines = {}

    tinsert(lines, DEBUG_HEADER_COLOR:format("Pan / Zoom  (Phase 5, 6, 7)"))
    tinsert(lines, ("Scale: %s   ScaleDraw: %s   Animating: %s"):format(
        fmtNum(self.Scale), fmtNum(self.ScaleDraw), tostring(animating)))
    tinsert(lines, ("StepTime: %s"):format(fmtNum(self.StepTime, "%.3f")))
    tinsert(lines, ("MapPosX: %s   MapPosY: %s"):format(fmtNum(self.MapPosX, "%.1f"), fmtNum(self.MapPosY, "%.1f")))
    tinsert(lines, ("MapPosXDraw: %s   MapPosYDraw: %s"):format(
        fmtNum(self.MapPosXDraw, "%.1f"), fmtNum(self.MapPosYDraw, "%.1f")))
    tinsert(lines, ("Scrolling: %s   Ttl: %s"):format(tostring(self.Scrolling), fmtNum(self.Ttl, "%.2f")))

    tinsert(lines, "")
    tinsert(lines, DEBUG_HEADER_COLOR:format("Window Size  (Phase 7)"))
    tinsert(lines, ("MapW: %s   MapH: %s"):format(tostring(self.MapW), tostring(self.MapH)))

    tinsert(lines, "")
    tinsert(lines, DEBUG_HEADER_COLOR:format("World / Position  (Phase 8)"))
    tinsert(lines, ("MapId: %s   Cont: %s   Zone: %s"):format(
        tostring(self.MapId), tostring(self.Cont), tostring(self.Zone)))
    tinsert(lines, ("CurWorldUpdateMapId: %s   Tiles: %s"):format(
        tostring(self.CurWorldUpdateMapId), tostring(self.CurWorldTileCount)))
    tinsert(lines, ("PlyrX: %s   PlyrY: %s   PlyrDir: %s"):format(
        fmtNum(self.PlyrX, "%.1f"), fmtNum(self.PlyrY, "%.1f"), fmtNum(self.PlyrDir, "%.2f")))

    tinsert(lines, "")
    tinsert(lines, DEBUG_HEADER_COLOR:format("Goto  (Build-order step 10)"))
    if self.GotoWX then
        local dx = self.GotoWX - (self.PlyrX or 0)
        local dy = self.GotoWY - (self.PlyrY or 0)
        local yd = ((dx * dx + dy * dy) ^ .5) * 4.575
        tinsert(lines, ("GotoWX: %s   GotoWY: %s   Dist: %dyd"):format(
            fmtNum(self.GotoWX, "%.1f"), fmtNum(self.GotoWY, "%.1f"), math.ceil(yd)))
    else
        tinsert(lines, "GotoWX: nil   (no goto set)")
    end

    tinsert(lines, "")
    tinsert(lines, DEBUG_HEADER_COLOR:format("Corpse Track  (Build-order step 10 follow-up)"))
    local dead = UnitIsDeadOrGhost("player")
    if not dead then
        tinsert(lines, "UnitIsDeadOrGhost: false   (alive)")
    elseif self.CorpseFrm and self.CorpseFrm:IsShown() then
        tinsert(lines, "UnitIsDeadOrGhost: true   Corpse: tracked")
    else
        tinsert(lines, "UnitIsDeadOrGhost: true   Corpse: not tracked (pvp map, or no corpse info yet)")
    end

    tinsert(lines, "")
    tinsert(lines, DEBUG_HEADER_COLOR:format("Live Blips  (Build-order step 17)"))
    if self.MMOwn then
        local mm = self.MMFrm
        tinsert(lines, ("MMOwn: true   Zoom: %s/%s"):format(
            tostring(mm and mm:GetZoom()), tostring(mm and mm.GetZoomLevels and mm:GetZoomLevels())))
        tinsert(lines, ("LiveFit (worldunits): %s   MMScale: %s"):format(
            fmtNum(self.MMLiveFit, "%.2f"), fmtNum(self.MMScale, "%.3f")))
        tinsert(lines, ("MM px size: %s   ZoomType: %s"):format(
            tostring(mm and mm:GetWidth()), tostring(self.MMZoomType)))
    else
        tinsert(lines, ("MMOwn: false   (tracking %s)"):format(
            tostring(self.Frm and IsGatherTrackingActive())))
    end

    debugText:SetText(table.concat(lines, "\n"))
end

function MinimapEngine:Update(elapsed)
    if not self.Frm then return end

    -- Throttle, as Carbonite's OnUpdate does (.05 s). Update() is driven by the
    -- content frame's OnUpdate (MinimapWindow.lua), so `elapsed` is real frame
    -- time and this is the only cap. A timer instead made zoom and pan jerky.
    self.Ttl = (self.Ttl or 0) + (elapsed or 0)
    if self.Ttl < 0.05 then return end
    self.Ttl = 0
    -- How far the last tick got (/aatlas where).
    self.LastTickAt = GetTime()
    self.TickStage = "start"

    -- Retry a ShowLiveBlips that was deferred by combat.
    if self.MMApplyPending and not InCombatLockdown() then
        self:ShowLiveBlips()
    end

    -- Apply an active drag (Carbonite's "Scroll map with mouse"). Runs before
    -- the zoom animation so a drag always wins: it sets MapPosX/Y and Scale to
    -- the dragged draw values, leaving the animation nothing to do.
    if self.Scrolling then
        local cx, cy = GetCursorPosition()
        cx = cx / self.Frm:GetEffectiveScale()
        cy = cy / self.Frm:GetEffectiveScale()
        local dx = cx - self.ScrollingX
        local dy = cy - self.ScrollingY

        if dx ~= 0 or dy ~= 0 then
            self.LClickTime = 0
        end

        self.ScrollingX = cx
        self.ScrollingY = cy

        local mx = dx / self.ScaleDraw
        local my = dy / self.ScaleDraw
        self.MapPosXDraw = self.MapPosXDraw - mx
        self.MapPosYDraw = self.MapPosYDraw + my

        self.MapPosX = self.MapPosXDraw
        self.MapPosY = self.MapPosYDraw
        self.Scale = self.ScaleDraw
    end

    -- Animate ScaleDraw/MapPosXDraw/Y toward Scale/MapPosX/Y (Carbonite's
    -- "Adjust draw scale and position"): what makes ZoomController's zoom
    -- smooth. Works in inverse scale (1/scale) so the snap threshold (gap
    -- < 0.01) means the same at every zoom.
    local scaleDiff = math.abs(self.ScaleDraw - self.Scale)
    local xDiff = self.MapPosXDraw - self.MapPosX
    local yDiff = self.MapPosYDraw - self.MapPosY

    if self.StepTime ~= 0 and (scaleDiff > 0 or xDiff ~= 0 or yDiff ~= 0) then
        if self.StepTime > 0 then
            self.StepTime = -self.StepTime
            self.ScaleDrawW = 1 / self.ScaleDraw
            self.ScaleW = 1 / self.Scale
        end

        local st = -self.StepTime

        self.MapPosXDraw = Nx.Util_StepValue(self.MapPosXDraw, self.MapPosX, math.abs(xDiff) / st)
        self.MapPosYDraw = Nx.Util_StepValue(self.MapPosYDraw, self.MapPosY, math.abs(yDiff) / st)
        self.ScaleDrawW = Nx.Util_StepValue(self.ScaleDrawW, self.ScaleW, math.abs(self.ScaleDrawW - self.ScaleW) / st)
        self.ScaleDraw = 1 / self.ScaleDrawW

        self.StepTime = self.StepTime + 1
    end

    self.MapW = self.Frm:GetWidth()
    self.MapH = self.Frm:GetHeight()

    -- Resolve the zone (a no-op when it hasn't changed).
    self.TickStage = "zone"
    self:RefreshCurrentZone()
    self.TickStage = "position"
    -- The player's position always comes from their own map (PlyrMapId/
    -- PlyrCont/PlyrZone), which is the viewed map unless browsing.
    if self.PlyrCont then
        -- Player world position: zx + px * zw, zy + py * zh (Carbonite's
        -- GetWorldPos). zx/zy is the zone's top-left anchor; no 0.5 recentring and
        -- no Y flip (GetPlayerMapPosition's Y already runs top to bottom).
        local _, zx, zy, zw, zh = self:GetWorldZoneInfo(self.PlyrCont, self.PlyrZone)
        -- Requires PlyrCont as well as zx: GetWorldZoneInfo returns 0 for zx (truthy
        -- in Lua) for a zone not in the catalog. Without the check, indoors the
        -- player jumped to a meaningless position. Indoors, the position freezes at
        -- the last good outdoor one.
        if self.PlyrCont and zx then
            -- A Forever art floor reads the client map it matches, if any
            -- (GetPositionMap); pcall, since a dungeon map can refuse the call.
            local posMap = self:GetPositionMap(self.PlyrMapId)
            local pos
            if posMap and C_Map and C_Map.GetPlayerMapPosition then
                local ok, p = pcall(C_Map.GetPlayerMapPosition, posMap, "player")
                if ok then pos = p end
            end
            local px, py
            if pos then px, py = pos:GetXY() end
            -- On a zone standing in for the continent the game reports (Maraudon's
            -- outer caves: ZoneUnderPlayer).
            if (not px or (px == 0 and py == 0)) and self.ContinentZone and self.ContinentZone == self.PlyrMapId then
                local zp = self:PositionViaContinent(self.ContinentZone)
                if zp then px, py = zp:GetXY() end
            end
            if px and py and (px ~= 0 or py ~= 0) then
                local newX = zx + px * zw
                local newY = zy + py * zh
                self.PlyrRZX = px * 100
                self.PlyrRZY = py * 100

                -- Run speed %, sampled at most every 0.5 s (frame deltas are too noisy),
                -- 4.575 yards per world unit (Carbonite's). Must run before PlyrX/Y are
                -- overwritten: it compares with the previous tick's position.
                if newX == self.PlyrX and newY == self.PlyrY then
                    self.PlyrSpeed = 0
                    self.PlyrSpeedCalcTime = GetTime()
                    self.PlyrSpeedX, self.PlyrSpeedY = newX, newY
                elseif self.PlyrSpeedCalcTime then
                    local tmDif = GetTime() - self.PlyrSpeedCalcTime
                    if tmDif > .5 then
                        self.PlyrSpeed = ((newX - self.PlyrSpeedX) ^ 2 + (newY - self.PlyrSpeedY) ^ 2) ^ .5 * 4.575 / tmDif
                        self.PlyrSpeedCalcTime = GetTime()
                        self.PlyrSpeedX, self.PlyrSpeedY = newX, newY
                    end
                else
                    self.PlyrSpeedCalcTime = GetTime()
                    self.PlyrSpeedX, self.PlyrSpeedY = newX, newY
                end

                self.PlyrX = newX
                self.PlyrY = newY

                -- Facing in radians, 0 = north, fed straight to SetRotation.
                self.PlyrDir = GetPlayerFacing() or 0

                -- (Title and speed readout: UpdateTitle.)

                local ZoomController = AzerothAtlas.Modules.Map.ZoomController
                local followWin = AzerothAtlas.Modules.Map.MinimapWindow
                local autoFollow = not (followWin and followWin:DB().profile.AutoFollow == false)
                -- Two independent header switches. "Follow" (saved as AutoScale) is
                -- Carbonite's auto-scale: while there's somewhere to go it owns the view.
                -- Otherwise "Center" (saved as AutoFollow) keeps the player in the middle.
                if ZoomController and not self.Scrolling and self:IsViewingPlayerFloor()
                        and not self:IsBrowsing() then
                    if not self:AutoScaleTarget() and autoFollow then
                        ZoomController:Move(self.PlyrX, self.PlyrY, nil, 30)
                    end
                end
                self.PlyrPosUnknown = nil
            elseif self.PlyrCont == self.DUNGEON_CONT then
                -- This dungeon's map doesn't report where the player is (some don't): show
                -- the map, hide the marker.
                self.PlyrPosUnknown = true
            end
        end
    end
    self.TickStage = "title"
    self:UpdateTitle()
    self.TickStage = "art"
    -- Layer gates. Terrain (UpdateMiniFrames) runs every tick at every zoom.
    -- ScaleDraw <= DETAIL_SCALE only decides whether the coarser layers are
    -- also drawn (zoomed out: MoveCurZoneTiles and the overlay) or hidden
    -- (zoomed in). Layer order comes from frame levels, not from call order.
    --
    -- Each layer's switch (DebugHideBase/Art/Terrain, from Settings > Map or
    -- /aatlas hide*) is checked on its own: hiding one takes the same path as
    -- "zoomed past where this layer shows", and never hides another.
    -- MoveCurZoneTiles decides Base; Art Map (the overlay) is gated here.
    if self.ScaleDraw <= DETAIL_SCALE then
        self:MoveCurZoneTiles()
        if self.DebugHideArt then
            self:HideAllOverlayFrames()
        else
            self:UpdateZoneOverlays()
        end
    else
        self:HideContinentFrames()
        self:HideAllOverlayFrames()
    end
    if self.DebugHideTerrain then
        self:HideMiniFrames()
    else
        self:UpdateMiniFrames()
    end

    -- City / Dungeon map layer (UpdateAreaMap). Not zoom-gated: inside a city
    -- or dungeon its art is the main map at every zoom.
    self.TickStage = "area map"
    self:UpdateAreaMap()
    -- Cave and mine maps over the zone (UpdateCaveMap).
    self.TickStage = "cave map"
    self:UpdateCaveMap()
    -- Subzone names (UpdateAreaLabels).
    self.TickStage = "icons"
    self:UpdateAreaLabels()

    self:UpdatePlayerMarker()
    -- Where you've walked (UpdateTrail).
    self:UpdateTrail()

    -- Goto, corpse and quest trails. ArrowScroll advances once here for all of
    -- them (DrawAntTrail only reads it); advancing it per trail would double
    -- its speed when two show.
    if not self.PlyrSpeed or self.PlyrSpeed == 0 then
        local scroll = (self.ArrowScroll or 0) + .01
        self.ArrowScroll = scroll > 1 and 0 or scroll
    end
    self:UpdateGoto()
    self:UpdateCorpseTrack()
    -- Marker and trail to the routed quest destination.
    self:UpdateQuestRoute()

    -- Static service icons, placed for the current view.
    self:UpdateServiceIcons()

    -- Quest icons: state changes without a zone change (a turn-in), so
    -- re-resolve on a 2 s GetTime() throttle - and at once when a cave's
    -- map opens or closes (its quests move between its doorway and inside).
    local now = GetTime()
    if not self.QuestRefreshAt or now >= self.QuestRefreshAt or self.QuestCaveKey ~= (self.CaveDrawnKey or "") then
        self.QuestRefreshAt, self.QuestCaveKey = now + 2, self.CaveDrawnKey or ""
        self:RefreshQuestIcons()
    end
    self:UpdateQuestIcons()

    -- Shaded quest areas and patrol lines, under the pins. What to draw
    -- and how is Quest/QuestOverlay.lua's business; it reads this
    -- engine's pan/zoom and skips the work when neither has changed.
    local QuestOverlay = AzerothAtlas.Modules.Map.QuestLink:Get("Overlay")
    if QuestOverlay and QuestOverlay.Draw then
        local ok, err = pcall(QuestOverlay.Draw, QuestOverlay, self)
        if not ok and self.QuestOverlayError ~= err then
            self.QuestOverlayError = err
            AzerothAtlas.Core.Logger:Get("Map"):error("quest overlay failed: %s", tostring(err))
        end
    end

    -- Gathering nodes, on their own 0.1 s throttle (UpdateGatherIcons).
    if not self.GatherUpdateAt or now >= self.GatherUpdateAt then
        self.GatherUpdateAt = now + 0.1
        self:UpdateGatherIcons()
        if self.UpdateRareIcons then
            local ok, err = pcall(self.UpdateRareIcons, self)
            if not ok and self.RarePinError ~= err then
                self.RarePinError = err
                AzerothAtlas.Core.Logger:Get("Map"):error("rare pins failed: %s", tostring(err))
            end
        end
    end

    -- Live blips: whether gathering tracking is on, polled every 1 s. Only once
    -- the window has been opened this session (self.Frm exists).
    if not self.GatherTrackingCheckAt or now >= self.GatherTrackingCheckAt then
        self.GatherTrackingCheckAt = now + 1
        local active = self.Frm and IsGatherTrackingActive()
        if active and not self.MMOwn then
            self:ShowLiveBlips()
        elseif not active and self.MMOwn then
            self:HideLiveBlips()
        end
    end
    if self.MMOwn then
        self:UpdateLiveBlips()
    end

    -- Bosses, level exits, entrance and quest targets on a Forever dungeon's
    -- map (DungeonPins.lua).
    if self.UpdateDungeonPins then
        local ok, err = pcall(self.UpdateDungeonPins, self)
        if not ok and self.DungeonPinError ~= err then
            self.DungeonPinError = err
            AzerothAtlas.Core.Logger:Get("Map"):error("dungeon pins failed: %s", tostring(err))
        end
    end

    -- Other addons' world map pins (AddonPins.lua).
    if self.UpdateAddonPins then
        local ok, err = pcall(self.UpdateAddonPins, self)
        if not ok and self.AddonPinError ~= err then
            self.AddonPinError = err
            AzerothAtlas.Core.Logger:Get("Map"):error("addon pins failed: %s", tostring(err))
        end
    end

    -- You and your group where the game won't say where (battlegrounds), drawn
    -- by the game itself (UpdateUnitPositions).
    do
        local ok, err = pcall(self.UpdateUnitPositions, self)
        if not ok then
            self.UnitPosFrm = false             -- don't try again this session
            if self.UnitPosClip then self.UnitPosClip:Hide() end
            self.UnitPosError = tostring(err)
            AzerothAtlas.Core.Logger:Get("Map"):error("unit positions failed: %s", tostring(err))
        end
    end
    self.TickStage = "done"

    -- Party, raid, guild and enemy players (PlayerBlips.lua).
    if self.UpdatePlayerBlips then
        local ok, err = pcall(self.UpdatePlayerBlips, self)
        if not ok and self.PlayerBlipError ~= err then
            self.PlayerBlipError = err
            AzerothAtlas.Core.Logger:Get("Map"):error("player blips failed: %s", tostring(err))
        end
    end

    -- Keep the map above other addons (MinimapWindow's SyncStrata); re-asserted
    -- every tick, it's only string compares.
    local MinimapWindow = AzerothAtlas.Modules.Map.MinimapWindow
    if MinimapWindow and MinimapWindow.SyncStrata then MinimapWindow:SyncStrata() end
    if MinimapWindow and MinimapWindow.UpdateLevelBar then MinimapWindow:UpdateLevelBar() end
    local BigMap = AzerothAtlas.Modules.Map.BigMap
    if BigMap and BigMap.Win then
        local ok, err = pcall(BigMap.Update, BigMap)
        if not ok and self.BigMapError ~= err then
            self.BigMapError = err
            AzerothAtlas.Core.Logger:Get("Map"):error("big map failed: %s", tostring(err))
        end
    end

    self:UpdateDebugOverlay()
end

---------------------------------------------------------------------------------------
-- /aatlas where: what the client reports about where the player is.
-- Inside a dungeon it decides whether a position marker can be drawn at
-- all, and it differs per dungeon, so it's printed rather than guessed.
---------------------------------------------------------------------------------------

AzerothAtlas.Core.SlashCommands:Register("where", function()
    local function say(...) DEFAULT_CHAT_FRAME:AddMessage(string.format(...)) end
    local function pos(map, unit)
        if not map then return "no map" end
        local ok, p = pcall(C_Map.GetPlayerMapPosition, map, unit or "player")
        if not ok then return "error" end
        if not p then return "nil" end
        local x, y = p:GetXY()
        return ("%.1f, %.1f"):format((x or 0) * 100, (y or 0) * 100)
    end
    local E = MinimapEngine
    local inInstance, instType = IsInInstance()
    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    say("|cffffd100Azeroth Atlas - where am I|r")
    say("  instance: %s (%s) id %s, type %s", tostring(inInstance), tostring(name),
        tostring(instanceID), tostring(instType))
    local best = C_Map.GetBestMapForUnit("player")
    local info = best and C_Map.GetMapInfo(best)
    say("  best map: %s %s - position %s", tostring(best), tostring(info and info.name), pos(best))
    say("  displayable map: %s", tostring(E:GetDisplayableMapForPlayer()))
    if E.ContinentZone then
        local zp = E:PositionViaContinent(E.ContinentZone)
        local zx, zy
        if zp then zx, zy = zp:GetXY() end
        say("  continent %s reported: showing zone %s - its own position %s, via the continent %s",
            tostring(E.ContinentMap), tostring(E.ContinentZone), pos(E.ContinentZone),
            zx and ("%.1f, %.1f"):format(zx * 100, zy * 100) or "nil")
    end
    local okU, ux, uy, _, uc = pcall(UnitPosition, "player")
    say("  UnitPosition: %s", okU and ux and ("%.1f, %.1f (instance %s)"):format(ux, uy, tostring(uc)) or "nil")
    say("  Leatrix Maps art: %s", leatrixInstalled() and "found" or "not found")
    local f1 = E.DungeonFloors and E.DungeonFloors[1]
    if E.DescribeRoom then say("  room: %s", E:DescribeRoom()) end
    do
        local Core = AzerothAtlas.Modules.Map.QuestLink:Get("Core")
        local ok, t = pcall(function() return Core:Char("DeathInstance") end)
        local bm = C_Map.GetBestMapForUnit("player")
        local cp = bm and C_DeathInfo.GetCorpseMapPosition(bm)
        local ex, _, elabel = E:GetDeathEntrance()
        local nx, _, nlabel = E:GetNearestEntrance()
        say("  death: dead %s, ghost %s, died in %s, corpse from game %s, died-in entrance %s, nearest entrance %s",
            tostring(UnitIsDeadOrGhost("player")), tostring(UnitIsGhost and UnitIsGhost("player")),
            ok and t and t.id and (tostring(t.name) .. " " .. t.id) or "none",
            cp and ("%.1f, %.1f"):format(cp.x * 100, cp.y * 100) or "none",
            ex and elabel or "none", nx and nlabel or "none")
    end
    -- Cave and mine maps (UpdateCaveMap).
    do
        local here = E:CavesAtPlayer()
        local names = {}
        for _, r in ipairs(here or {}) do
            names[#names + 1] = (r.cave.floor or r.cave.name) .. " (" .. r.cave.id .. ")"
        end
        say("  cave: indoors %s, %s here%s, showing %s", tostring(IsIndoors and IsIndoors() or false),
            #names > 0 and table.concat(names, ", ") or "none", E.HideDungeonArt and " (dungeon maps off)" or "",
            E.CaveShown and (E.CaveShown.cave.floor or E.CaveShown.cave.name) or "none")
    end
    say("  dungeon floors: %s", not f1 and "none"
        or (f1.spec and f1.spec.fdjName and "Forever Dungeon Journal art")
        or (f1.spec and "Leatrix art") or (f1.blank and "blank (no art)") or "client maps")
    say("  map: zone %s, continent %s, floor %s of %s (showing %s)%s",
        tostring(E.MapId), tostring(E.Cont), tostring(E.PlayerFloor),
        tostring(E.DungeonFloors and #E.DungeonFloors), tostring(E:GetViewFloorIndex()),
        E.PlyrPosUnknown and " - position unknown" or "")
    if C_Map.GetMapArtLayerTextures and best then
        local ok, t = pcall(C_Map.GetMapArtLayerTextures, best, 1)
        say("  client map art for %s: %s", tostring(best), (ok and t and #t > 0) and (#t .. " tiles") or "none")
    end
    -- Is the map window updating, and how far did it get?
    local win = E.Win
    say("  map window: %s, content %s, last update %s, got to: %s",
        win and win.Frm and (win.Frm:IsShown() and "open" or "closed") or "never opened",
        E.Frm and (E.Frm:IsVisible() and "visible" or "hidden") or "none",
        E.LastTickAt and ("%.1fs ago"):format(GetTime() - E.LastTickAt) or "never",
        tostring(E.TickStage))
    say("  game-drawn positions: %s", E.UnitPosShowing and ("on, map " .. E.UnitPosShowing)
        or (E.UnitPosError and ("off - " .. E.UnitPosError)) or "off")
end, "print what the game reports about your position (for dungeon maps)")
