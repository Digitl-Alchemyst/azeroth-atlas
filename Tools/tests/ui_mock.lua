-- A stand-in for game frames (2026-11-28): every method returns the frame
-- itself, sizes are 100, so UI code runs end to end offline. Catches Lua
-- mistakes (nil fields, bad arithmetic), not layout - that needs the game.
local NUM = { GetWidth = 300, GetHeight = 400, GetStringWidth = 60, GetStringHeight = 12, GetNumPoints = 0 }
local BOOL = { IsShown = true, IsVisible = true, GetChecked = false, IsMouseOver = false }
local mt = {}
local function newFrame()
    local f = { scripts = {}, texts = {} }
    return setmetatable(f, mt)
end
mt.__index = function(f, k)
    -- Game methods are CamelCase; a lowercase key is a field the code set (or cleared).
    if type(k) == "string" and k:find("^%l") then return nil end
    if NUM[k] then return function() return NUM[k] end end
    if BOOL[k] ~= nil then return function() return BOOL[k] end end
    if k == "SetScript" or k == "HookScript" then return function(self, ev, fn) self.scripts[ev] = fn end end
    if k == "GetScript" then return function(self, ev) return self.scripts[ev] end end
    if k == "SetText" or k == "AddLine" or k == "AddDoubleLine" then
        return function(self, t) self.texts[#self.texts + 1] = tostring(t) end
    end
    if k == "GetText" then return function(self) return self.texts[#self.texts] end end
    if k == "CreateTexture" or k == "CreateFontString" then return function() return newFrame() end end
    if k == "GetFontString" then return function() return newFrame() end end
    return function(self) return self end
end
NEW_FRAME = newFrame
function CreateFrame() return newFrame() end
GameTooltip = newFrame()
function IsShiftKeyDown() return SHIFT or false end
function IsControlKeyDown() return CTRL or false end
StaticPopupDialogs = StaticPopupDialogs or {}
UISpecialFrames = UISpecialFrames or {}
function StaticPopup_Show(...) STATIC_POPUP = { ... } return {} end
GameFontNormal, GameFontNormalSmall, GameFontHighlightSmall = {}, {}, {}
AzerothAtlas.UI.Widget = {
    CreateScrollFrame = function() local s = newFrame(); s.ScrollChild = newFrame(); return s end,
}
MENUS = {}
AzerothAtlas.Modules.Map.BigMap = { OpenMenu = function(_, items) MENUS[#MENUS + 1] = items end }
