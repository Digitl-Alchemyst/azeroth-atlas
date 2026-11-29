-- Azeroth Atlas | Map/RarePins.lua
---------------------------------------------------------------------------------------
-- Rare spawns on the zone maps (2026-11-28, user: "add rare spawn locations
-- to the world zone maps with option to turn off resize and change opacity
-- in the right click menu").
--
-- Where: AzerothAtlasRareDB.Zones (Map/Data/RareSpawns.lua, from QuestieDB by
-- Tools/gen_rare_spawns.py), plus the spots where you saw a rare the data had
-- no spawn near (Quest/DungeonRares.lua's world scanner learns them).
-- Which zones: every zone of the continent you're on, drawn once the view is
-- zoomed in to about one zone; zoomed out to the continent, only your zone's.
-- How it looks: the game's own rare star (silver) / rare elite star (gold).
-- Nearby now: a green pulse. Seen in the last half hour: a yellow glow.
-- Killed in the last half hour: grey.
-- Hover: name, level, last seen / killed, loot. Click: a waypoint there.
-- Switches: the map's Filter menu ("Rare Spawns") and the right-click menu
-- (on/off, "Rare icons" opacity, "Rare icon size"); Settings > Map has both.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local MinimapEngine = AzerothAtlas.Map

local EMPTY = {}
local SIZE = 14
local ZOOMED_IN_PX = 450       -- a zone at least this wide on screen: draw the neighbours too
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local GLOW = "Interface\\Cooldown\\star4"

local function rares()
    local Q = AzerothAtlas.Modules.Quest
    return Q and Q.DungeonRares
end

local function filterOn()
    local FilterMenu = AzerothAtlas.Modules.Map.FilterMenu
    return not FilterMenu or FilterMenu.IsFilterOn("Rares")
end

local atlasOK = {}
local function hasAtlas(name)
    if atlasOK[name] == nil then
        atlasOK[name] = (C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)) and true or false
    end
    return atlasOK[name]
end

local function setIcon(frm, elite)
    local want = elite and "VignetteKillElite" or "VignetteKill"
    if frm.rareIcon == want then return end
    frm.rareIcon = want
    if hasAtlas(want) then
        frm.texture:SetAtlas(want)
    elseif elite and hasAtlas("VignetteKill") then
        frm.texture:SetAtlas("VignetteKill")
    else
        frm.texture:SetTexture(SKULL)
    end
end

local function recordOf(pt)
    local R = rares()
    if not R then return nil end
    if type(pt.key) == "number" then return R:WorldRecord(pt.key) end
    return R:WorldRecord(nil, pt.key)
end

local function onEnter(frm)
    local pt = frm.rarePt
    local b = pt and recordOf(pt)
    if not b then return end
    GameTooltip:SetOwner(frm, "ANCHOR_CURSOR")
    GameTooltip:SetText(b.name, 0.75, 0.5, 1)
    rares():WorldTooltip(GameTooltip, b)
    if pt.learned then GameTooltip:AddLine("You saw it here.", 0.6, 0.8, 1) end
    GameTooltip:AddLine(("%.1f, %.1f - click: waypoint here"):format(pt.zx, pt.zy), 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Right-click: share or copy its info", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function onLeave() GameTooltip:Hide() end

local function waypoint(pt, b)
    local W = AzerothAtlas.Modules.Map.Waypoints
    if b and W then
        W:Add(pt.zone, pt.zx / 100, pt.zy / 100, { title = b.name .. " (rare)", from = "rare" })
    end
end

-- Click: a waypoint. Right-click (2026-11-28): share / copy its info, waypoint.
local function onClick(frm, button)
    local pt = frm.rarePt
    local b = pt and recordOf(pt)
    if not b then return end
    if button == "RightButton" then
        local Q = AzerothAtlas.Modules.Quest
        local DJ = Q and Q.DungeonJournal
        if not (DJ and Q.Menu) then return end
        local text = DJ:MobInfoText(b, nil, true)
        local where = Q.DungeonIndex and Q.DungeonIndex.PlaceName(pt.zone, pt.zx, pt.zy)
        if where and not text:find("last seen", 1, true) then
            text = text .. (" - spawns at %s %.1f, %.1f"):format(where, pt.zx, pt.zy)
        end
        local loot = {}
        for i, it in ipairs(b.loot or {}) do
            if i > 4 then break end
            loot[#loot + 1] = it[4] .. (it.chance and (" " .. it.chance .. "%") or "")
        end
        if #loot > 0 then text = text .. "; drops: " .. table.concat(loot, ", ") end
        Q.Menu:MobMenu({ title = b.name, text = text, extra = {
            { "Waypoint here", function() waypoint(pt, b) end } } })
        return
    end
    if button == "LeftButton" then waypoint(pt, b) end
end

function MinimapEngine:HideRareFrames()
    for _, f in ipairs(self.RareFrms or EMPTY) do f:Hide() end
end

-- The spawn points of the continent you're on (zone change, filter switch,
-- a newly learned spot).
function MinimapEngine:RefreshRareIcons()
    local pts = {}
    self.RarePts = pts
    if not filterOn() or not self.MapId then return end
    local db = _G.AzerothAtlasRareDB
    local R = rares()
    local done = {}
    local function addZone(id)
        if not id or done[id] then return end
        done[id] = true
        local function put(key, list, learned)
            for i = 1, #list - 1, 2 do
                local wx, wy = self:GetWorldPos(id, list[i], list[i + 1])
                if wx then
                    pts[#pts + 1] = { x = wx, y = wy, key = key, zone = id, zx = list[i], zy = list[i + 1], learned = learned }
                end
            end
        end
        for npc, list in pairs((db and db.Zones and db.Zones[id]) or EMPTY) do put(npc, list) end
        for key, list in pairs((R and R:LearnedSpots(id)) or EMPTY) do put(key, list, true) end
    end
    addZone(self.MapId)
    for _, id in ipairs((self.Cont and self.MapZones and self.MapZones[self.Cont]) or EMPTY) do addZone(id) end
end

function MinimapEngine:UpdateRareIcons()
    local pts = self.RarePts
    self.RareFrms = self.RareFrms or {}
    local frms = self.RareFrms
    if not pts or #pts == 0 or not self.Frm then
        self:HideRareFrames()
        return
    end
    local R = rares()
    local size = SIZE * (self.RareIconScale or 1)
    local opacity = self.RareOpacity or 1
    local level = (self.Frm:GetFrameLevel() or 1) + (self.SERVICE_LEVEL_OFFSET or 6) + 1
    local all = true
    local winfo = self.MapWorldInfo and self.MapWorldInfo[self.MapId]
    if winfo and winfo.Scale and self.ScaleDraw then
        all = winfo.Scale * 100 * self.ScaleDraw >= ZOOMED_IN_PX
    end
    local pulse = 0.45 + 0.55 * (0.5 + 0.5 * math.sin(GetTime() * 5))
    local n = 0
    for _, pt in ipairs(pts) do
        if all or pt.zone == self.MapId then
            n = n + 1
            local frm = frms[n]
            if not frm then
                frm = self:CreateMiniFrame()
                frm:EnableMouse(true)
                frm:SetScript("OnEnter", onEnter)
                frm:SetScript("OnLeave", onLeave)
                frm:SetScript("OnMouseUp", onClick)
                frm.glow = frm:CreateTexture(nil, "BACKGROUND")
                frm.glow:SetTexture(GLOW)
                frm.glow:SetBlendMode("ADD")
                frm.glow:SetPoint("CENTER")
                frms[n] = frm
            end
            frm.rarePt = pt
            local b = recordOf(pt)
            setIcon(frm, b and b.elite)
            if self:ClipFrameW(frm, pt.x, pt.y, size, size) then
                frm:SetFrameLevel(level)
                local st = R and b and R:State(b)
                frm.texture:SetDesaturated(st == "killed")
                frm.texture:SetAlpha((st == "killed" and 0.55 or 1) * opacity)
                if st == "near" or st == "seen" then
                    frm.glow:SetSize(size * 2.6, size * 2.6)
                    if st == "near" then
                        frm.glow:SetVertexColor(0.3, 1, 0.3, 1)
                        frm.glow:SetAlpha(pulse * opacity)
                    else
                        frm.glow:SetVertexColor(1, 0.85, 0.2, 1)
                        frm.glow:SetAlpha(0.5 * opacity)
                    end
                    frm.glow:Show()
                else
                    frm.glow:Hide()
                end
            end
        end
    end
    for i = n + 1, #frms do frms[i]:Hide() end
end

-- A spot learned, a rare seen / killed: redraw.
AzerothAtlas.Core.EventBus:Subscribe("RARE_SPOTS_CHANGED", function()
    if MinimapEngine.Frm then MinimapEngine:RefreshRareIcons() end
end)
