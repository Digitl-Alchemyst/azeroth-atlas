-- Azeroth Atlas | UI / Widget
-- Base "create a skinned frame" factory: a trimmed copy of Carbonite's
-- UI/Widget.lua (by way of AlchemyNavigation), with only what's used: the
-- Frame factory, the backdrop helper and CreateScrollFrame. Mixins are
-- plain direct assignment, as in UI/Mixins.

local AzerothAtlas = _G.AzerothAtlas
local Widget = {}
AzerothAtlas.UI = AzerothAtlas.UI or {}
AzerothAtlas.UI.Widget = Widget

-- Wraps SetBackdrop with sensible defaults. On 9.x+ a Frame needs the
-- BackdropTemplate to expose SetBackdrop; CreateFrame below handles
-- that template selection.
local function setCarbBackdrop(self, bgFile, edgeFile, tile, tileSize, edgeSize, insets)
    if not self.SetBackdrop then return end
    self:SetBackdrop({
        bgFile   = bgFile or "Interface\\DialogFrame\\UI-DialogBox-Background",
        edgeFile = edgeFile or "Interface\\Tooltips\\UI-Tooltip-Border",
        tile     = tile ~= false,
        tileSize = tileSize or 16,
        edgeSize = edgeSize or 16,
        insets   = insets or { left = 4, right = 4, top = 4, bottom = 4 },
    })
end

-- Frame creator. Selects the BackdropTemplate when present so
-- :SetBackdrop is available; older clients have it on every Frame.
function Widget.CreateFrame(parent, name)
    local template = "BackdropTemplate"
    if not _G.BackdropTemplateMixin then template = nil end
    local f = CreateFrame("Frame", name, parent or UIParent, template)
    f.SetCarbBackdrop = setCarbBackdrop
    return f
end

-- Stock Blizzard scroll chrome (scrollbar + up/down buttons) wrapping
-- a single child frame (`sf.ScrollChild`) that holds the actual
-- content and must be sized explicitly by the caller (its height is
-- what determines how far the frame can scroll).
function Widget.CreateScrollFrame(parent, name)
    local sf = CreateFrame("ScrollFrame", name, parent or UIParent, "UIPanelScrollFrameTemplate")
    local child = CreateFrame("Frame", nil, sf)
    sf:SetScrollChild(child)
    sf.ScrollChild = child
    return sf
end
