-- Azeroth Atlas | UI / Mixins / Resizable
-- Adds bottom-right corner resizing to any Frame. Stores width/height
-- in `dbSize` so the user's resize persists across reloads.
--
-- Ported verbatim (namespace rename only) from AlchemyNavigation's
-- own already-proven UI/Mixins/Resizable.lua. Not used by the
-- Settings window (fixed size), but Window.lua references this
-- module unconditionally at file scope, so it's ported alongside it.
--
-- 2026-11-22 (user: "sometimes when i resize the tracker when i grab on
-- the size jumps and the window gets a little buggy after that other
-- times the experience is smooth"). The grip used the game's
-- StartSizing, which puts the window's corner on the cursor: grabbed
-- anywhere but the grip's very corner (it's 20 pixels square), the
-- window jumped by that much, then trailed the cursor at that offset,
-- and clamping to the screen fought it near an edge. Now the size is
-- worked out here: the corner moves exactly as far as the cursor has
-- since the grab, within the resize bounds. The top-left corner stays
-- put, and is saved to the window's dbAnchor like a drag, so the window
-- reopens where it was left.

local AzerothAtlas = _G.AzerothAtlas
local Resizable = {}
AzerothAtlas.UI.Mixins = AzerothAtlas.UI.Mixins or {}
AzerothAtlas.UI.Mixins.Resizable = Resizable

-- The cursor in the frame's own units.
local function cursor(frame)
    local x, y = GetCursorPosition()
    local s = frame:GetEffectiveScale()
    return x / s, y / s
end

function Resizable:EnableResizing(dbSize, minW, minH, maxW, maxH, onResizeStop)
    self.dbSize = dbSize
    minW, minH, maxW, maxH = minW or 80, minH or 60, maxW or 4096, maxH or 4096

    self:SetResizable(true)
    if self.SetResizeBounds then
        self:SetResizeBounds(minW, minH, maxW, maxH)
    else
        if self.SetMinResize then self:SetMinResize(minW, minH) end
        if self.SetMaxResize then self:SetMaxResize(maxW, maxH) end
    end

    local grip = CreateFrame("Button", nil, self)
    grip:SetSize(20, 20)
    grip:SetPoint("BOTTOMRIGHT", 0, 0)
    grip:SetFrameLevel(self:GetFrameLevel() + 10)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")

    local sizing         -- { cx, cy, w, h } at the grab, while dragging

    local function stop()
        if not sizing then return end
        sizing = nil
        grip:SetScript("OnUpdate", nil)
        if self.dbSize then
            self.dbSize.w = self:GetWidth()
            self.dbSize.h = self:GetHeight()
        end
        if self.dbAnchor then
            local point, _, relPoint, x, y = self:GetPoint(1)
            self.dbAnchor.point, self.dbAnchor.relPoint = point, relPoint
            self.dbAnchor.x, self.dbAnchor.y = x, y
        end
        if onResizeStop then onResizeStop() end
    end

    grip:SetScript("OnMouseDown", function(_, button)
        if button ~= "LeftButton" then return end
        -- Pin the top-left corner, so only the bottom-right one moves.
        local left, top = self:GetLeft(), self:GetTop()
        if left and top then
            self:ClearAllPoints()
            self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
        end
        local cx, cy = cursor(self)
        sizing = { cx = cx, cy = cy, w = self:GetWidth(), h = self:GetHeight() }
        grip:SetScript("OnUpdate", function()
            if not sizing then return end
            -- Let go somewhere the grip didn't hear it: stop here.
            if not IsMouseButtonDown("LeftButton") then return stop() end
            local x, y = cursor(self)
            -- Not past the screen's right / bottom edge: the window is
            -- kept on screen, so the game would shove it back instead.
            local scale = UIParent:GetEffectiveScale() / self:GetEffectiveScale()
            local roomW = GetScreenWidth() * scale - (self:GetLeft() or 0)
            local roomH = self:GetTop() or maxH
            local w = math.min(maxW, roomW, math.max(minW, sizing.w + (x - sizing.cx)))
            local h = math.min(maxH, roomH, math.max(minH, sizing.h - (y - sizing.cy)))
            if math.abs(w - self:GetWidth()) >= 0.5 or math.abs(h - self:GetHeight()) >= 0.5 then
                self:SetSize(w, h)
            end
        end)
    end)
    grip:SetScript("OnMouseUp", stop)
    grip:SetScript("OnHide", stop)
    self.resizeGrip = grip
end

function Resizable:RestoreSize(fallback)
    local s = self.dbSize or fallback
    if s and s.w and s.h then self:SetSize(s.w, s.h) end
end
