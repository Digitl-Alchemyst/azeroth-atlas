---------------------------------------------------------------------------------------
-- Azeroth Atlas | Quest/QuestMenu.lua
--
-- 2026-11-16 (user request: "need to be able to share and abandon quest
-- in our menus both the list and the tracker"; "see the quest text of
-- each quest in the list like blizzards quest menu"). The right-click
-- menu of a quest row in the quest list and the tracker:
--   Show / hide quest text    (list: opens the quest's text under it)
--   <the window's own fold>   (list: objectives; tracker: collapse)
--   Route here / Stop routing
--   Track / Untrack
--   Share with group          (greyed when the game says it can't be)
--   Abandon quest...          (asks first)
-- Same look as the map's right-click menu (Map/MapContextMenu.lua).
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local Q = AzerothAtlas.Modules.Quest

local Menu = {}
Q.Menu = Menu

local ROW_H, ROW_GAP, PAD, WIDTH = 16, 2, 10, 190
local menu

local function close()
    if menu then menu:Hide() end
end
Menu.Close = close

StaticPopupDialogs["AZEROTHATLAS_ABANDON_QUEST"] = {
    text = "Abandon \"%s\"?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data)
        if data and Q.Api:Abandon(data) then
            UIErrorsFrame:AddMessage(("Abandoned: %s"):format(Q.State:GetQuest(data) and Q.State:GetQuest(data).title or data),
                1, 0.82, 0)
        end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
}

local function createRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:SetHeight(ROW_H)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints(row)
    hl:SetColorTexture(0.4, 0.4, 0.8, 0.35)
    row:SetHighlightTexture(hl)
    local fs = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetPoint("LEFT", row, "LEFT", 4, 0)
    fs:SetJustifyH("LEFT")
    row.text = fs
    row:SetScript("OnClick", function(self)
        if self.action then self.action() end
        close()
    end)
    return row
end

local function create()
    if menu then return menu end
    menu = CreateFrame("Frame", "AzerothAtlasQuestMenu", UIParent, "BackdropTemplate")
    menu:SetFrameStrata("TOOLTIP")
    menu:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    menu:SetBackdropColor(0, 0, 0, 0.9)
    menu:EnableMouse(true)
    menu:SetClampedToScreen(true)
    menu.rows = {}
    local titleFs = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    titleFs:SetPoint("TOPLEFT", PAD + 4, -PAD)
    titleFs:SetPoint("TOPRIGHT", -PAD - 4, -PAD)
    titleFs:SetJustifyH("LEFT")
    titleFs:SetWordWrap(false)
    menu.title = titleFs
    -- Close when the mouse has been off the menu for a moment, like a
    -- dropdown, and on Escape.
    menu:SetScript("OnUpdate", function(self, elapsed)
        if self:IsMouseOver(4, -4, -4, 4) then
            self.away = 0
        else
            self.away = (self.away or 0) + elapsed
            if self.away > 1.5 then close() end
        end
    end)
    tinsert(UISpecialFrames, "AzerothAtlasQuestMenu")
    menu:Hide()
    return menu
end

-- items: { { text, action, disabled, tip }, ... }
local function show(title, items)
    local m = create()
    m.title:SetText(title)
    local y = -PAD - 16
    for i, it in ipairs(items) do
        local row = m.rows[i] or createRow(m)
        m.rows[i] = row
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", m, "TOPLEFT", PAD, y)
        row:SetPoint("TOPRIGHT", m, "TOPRIGHT", -PAD, y)
        row.text:SetText(it[1])
        row.action = it[2]
        row:SetEnabled(not it[3])
        row.text:SetTextColor(it[3] and 0.5 or 1, it[3] and 0.5 or 0.82, it[3] and 0.5 or 0)
        row:Show()
        y = y - ROW_H - ROW_GAP
    end
    for i = #items + 1, #m.rows do m.rows[i]:Hide() end
    m:SetSize(WIDTH, -y + PAD - ROW_GAP)
    local x, cy = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 8, cy / s + 8)
    m.away = 0
    m:Show()
end

---------------------------------------------------------------------------------------
-- Links (2026-11-18, user request, from Carbonite: "Shift-right-click
-- puts a quest link in chat. Quest links can carry level and part
-- number. You can also copy a Wowhead link" - "make work for both list
-- and tracker"). Both windows' Shift-right-click and this menu's two
-- rows call these. The level and chain part go AFTER the link as plain
-- text - the server may refuse a link whose own text was changed.
---------------------------------------------------------------------------------------

local Links = {}
Q.Links = Links

local WOWHEAD = "https://www.wowhead.com/classic/quest=%d"

function Links:Get(questID)
    local q = Q.State:GetQuest(questID)
    local get = _G.GetQuestLink
    if get then
        local ok, link = pcall(get, questID)
        if ok and type(link) == "string" and link:find("|Hquest:") then return link end
        local idx = Q.Api.GetLogIndexForQuestID and Q.Api:GetLogIndexForQuestID(questID)
        if idx then
            ok, link = pcall(get, idx)
            if ok and type(link) == "string" and link:find("|Hquest:") then return link end
        end
    end
    local title = (q and q.title) or (Q.Api.GetTitle and Q.Api:GetTitle(questID))
        or (Menu.QuestTitle and Menu.QuestTitle(questID)) or ("Quest " .. questID)
    return ("|cffffff00|Hquest:%d:%d|h[%s]|h|r"):format(questID, (q and q.level) or 0, title)
end

-- The link, plus " (level 12, part 2/4)" when that's switched on.
function Links:ChatText(questID)
    local text = self:Get(questID)
    if Q.Core:Opt("QuestLinkExtras") ~= false then
        local q = Q.State:GetQuest(questID)
        local bits = {}
        if q and q.level and q.level > 0 then bits[#bits + 1] = "level " .. q.level end
        local part, total
        if Q.Catalog then part, total = Q.Catalog:GetChainPart(questID) end
        if part then bits[#bits + 1] = ("part %d/%d"):format(part, total) end
        if #bits > 0 then text = text .. " (" .. table.concat(bits, ", ") .. ")" end
    end
    return text
end

-- Into the chat box being typed in, or a new one.
function Links:InsertInChat(questID)
    if Menu.InsertText then Menu.InsertText(self:ChatText(questID)) end
end

StaticPopupDialogs["AZEROTHATLAS_COPY_URL"] = {
    text = "%s\n\nPress Ctrl+C to copy.",
    button1 = CLOSE or "Close",
    hasEditBox = true,
    editBoxWidth = 320,
    OnShow = function(self, data)
        local box = self.editBox or self.EditBox
        if box then
            box:SetText(data or "")
            box:HighlightText()
            box:SetFocus()
        end
    end,
    EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function Links:CopyWowhead(questID)
    StaticPopup_Show("AZEROTHATLAS_COPY_URL", Menu.QuestTitle and Menu.QuestTitle(questID) or ("Quest " .. questID), nil,
        WOWHEAD:format(questID))
end

-- Opens the menu for a quest. opts:
--   textShown      the quest's text is open in the list (nil: no text row)
--   onText         toggles it
--   foldText/onFold  the window's own fold row (objectives / collapse)
--   redraw         the window's re-render
function Menu:Open(questID, opts)
    local State, Routing, Api = Q.State, Q.Routing, Q.Api
    local q = questID and State:GetQuest(questID)
    -- 2026-11-28: one not in your log (a dungeon quest to gather) has a menu too.
    if not q then return questID and self:OpenAny(questID, opts) end
    opts = opts or {}
    local items = {}
    if opts.onText then
        items[#items + 1] = { opts.textShown and "Hide quest text" or "Show quest text", opts.onText }
    end
    if opts.onFold then
        items[#items + 1] = { opts.foldText, opts.onFold }
    end
    if Routing and Routing.ToggleManualQuest then
        local routed = Routing.Target and Routing.Target.kind == "quest" and Routing.Target.questID == questID
        items[#items + 1] = { routed and "Stop routing here" or "Route here", function()
            Routing:ToggleManualQuest(questID)
            if opts.redraw then opts.redraw() end
        end }
    end
    local watched = State:IsWatched(questID)
    items[#items + 1] = { watched and "Untrack" or "Track", function()
        State:SetWatched(questID, not watched)
    end }
    items[#items + 1] = { "Link in chat  |cff9d9d9d(Shift-right-click)|r", function()
        Links:InsertInChat(questID)
    end }
    items[#items + 1] = { "Copy Wowhead link", function() Links:CopyWowhead(questID) end }
    -- 2026-11-22: a debug mode quest (QuestDebug.lua) isn't in the log.
    if q.simulated and Q.Debug then
        local ready = Q.Debug:IsReady(questID)
        items[#items + 1] = { ready and "Debug: objectives not done" or "Debug: objectives done", function()
            Q.Debug:SetReady(questID, not ready)
        end }
        items[#items + 1] = { "|cffff6060Debug: stop simulating|r", function()
            Q.Debug:SetSimulated(questID, false)
        end }
        show(q.title .. " (debug)", items)
        return
    end
    local canShare = Api:CanShare(questID)
    items[#items + 1] = { IsInGroup() and "Share with group" or "Share with group (not in a group)",
        function() Api:Share(questID) end, not canShare }
    items[#items + 1] = { "|cffff6060Abandon quest...|r", function()
        local dialog = StaticPopup_Show("AZEROTHATLAS_ABANDON_QUEST", q.title)
        if dialog then dialog.data = questID end
    end }
    show(q.title, items)
end

---------------------------------------------------------------------------------------
-- 2026-11-28 (user: "make sure we can do the same things with a quest from
-- right clicking them and shift control click all the mods like that as we
-- can with the quest journal and then support linking for items and support
-- right clicking and an option to copy info about mobs ... give a copy option
-- and a share mob info to chat option"). Shared by the Dungeon Journal, the
-- tracker's Dungeon mode and the map's rare spawns.
---------------------------------------------------------------------------------------

Menu.Show = show

local function questTitle(questID)
    local q = Q.State:GetQuest(questID)
    if q and q.title then return q.title end
    local name = Q.Catalog and Q.Catalog.GetName and Q.Catalog:GetName(questID)
    if name and name ~= "" then return name end
    local info = Q.DungeonIndex and Q.DungeonIndex:QuestInfo(questID)
    return (info and info.name) or ("Quest " .. tostring(questID))
end
Menu.QuestTitle = questTitle

-- Where to pick a quest up, as the arrow's point (on / off).
local function routePickup(questID)
    local Routing = Q.Routing
    if not Routing then return end
    if Q.State:IsInLog(questID) then
        Routing:ToggleManualQuest(questID)
        return
    end
    local point = Routing.PickupPoint and Routing:PickupPoint(questID)
    if point then
        Routing:ToggleManualPoint(point)
    else
        Q.Core.Say("No place is known for %s.", questTitle(questID))
    end
end
Menu.RoutePickup = routePickup

-- The menu of a quest that isn't in your log (yet): its text, the way to its
-- giver, links.
function Menu:OpenAny(questID, opts)
    opts = opts or {}
    local Details = Q.Details
    local items = {}
    if Details and Details.ToggleAny then
        local showing = Details.IsShowing and Details:IsShowing(questID)
        items[#items + 1] = { showing and "Hide quest text" or "Show quest text", function() Details:ToggleAny(questID) end }
    end
    items[#items + 1] = { "Route to its giver  |cff9d9d9d(Shift-click)|r", function()
        (opts.route or routePickup)(questID)
        if opts.redraw then opts.redraw() end
    end }
    items[#items + 1] = { "Link in chat  |cff9d9d9d(Shift-right-click)|r", function() Links:InsertInChat(questID) end }
    items[#items + 1] = { "Copy Wowhead link", function() Links:CopyWowhead(questID) end }
    items[#items + 1] = { "Track (not in your log)", nil, true }
    show(questTitle(questID), items)
end

-- A quest row's clicks, the Quest Journal's way (QuestList.lua):
--   click               quest text (the side panel)
--   Shift-click         route the arrow there (its giver, when not in your log) / stop
--   Ctrl-click          track / untrack
--   right-click         the menu
--   Shift-right-click   link in chat
-- opts: route (function(questID), the way to it when not in the log), redraw.
function Menu:QuestClick(questID, button, opts)
    if not questID or questID <= 0 then return end
    opts = opts or {}
    local State, Details = Q.State, Q.Details
    local inLog = State:GetQuest(questID) ~= nil
    if button == "RightButton" then
        if IsShiftKeyDown() then return Links:InsertInChat(questID) end
        if inLog then
            local showing = Details and Details.IsShowing and Details:IsShowing(questID)
            return self:Open(questID, {
                textShown = showing,
                onText = Details and function() Details:ToggleAny(questID) end or nil,
                redraw = opts.redraw,
            })
        end
        return self:OpenAny(questID, opts)
    end
    if IsShiftKeyDown() then
        if inLog and Q.Routing then Q.Routing:ToggleManualQuest(questID) else (opts.route or routePickup)(questID) end
        if opts.redraw then opts.redraw() end
    elseif IsControlKeyDown() then
        if inLog then
            State:SetWatched(questID, not State:IsWatched(questID))
        else
            Q.Core.Say("%s isn't in your log - pick it up first.", questTitle(questID))
        end
    elseif Details and Details.ToggleAny then
        Details:ToggleAny(questID)
    end
end

-- Items ------------------------------------------------------------------------------

local WOWHEAD_ITEM = "https://www.wowhead.com/classic/item=%d"

-- 2026-11-28 (user: "Chat loot links do not work"): the journal's loot rows
-- carry the item's name, not a link, and the game only hands out a link for
-- an item it has loaded - most loot you've never seen it hasn't. Now: the
-- game's link when it has one (C_Item, the old global as a fallback), else
-- one built from the id, quality and name (and the item asked for, so the
-- next click has the real one).
local function getItemInfo(id)
    if C_Item and C_Item.GetItemInfo then return C_Item.GetItemInfo(id) end
    if GetItemInfo then return GetItemInfo(id) end
end
Menu.GetItemInfo = getItemInfo

local function plainName(s)
    if type(s) ~= "string" then return nil end
    s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h%[?(.-)%]?|h", "%1")
    return s ~= "" and s or nil
end

local function itemLink(itemID, fallback, quality)
    if not itemID then return nil end
    local name, link, q = getItemInfo(itemID)
    if link then return link end
    if type(fallback) == "string" and fallback:find("|Hitem:") then return fallback end
    if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, itemID) end
    name = name or plainName(fallback)
    if not name then return nil end
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or quality or 1]
    local hex = (c and c.hex) or "|cffffffff"
    return ("%s|Hitem:%d::::::::::::|h[%s]|h|r"):format(hex, itemID, name)
end
Menu.ItemLink = itemLink

-- Into the chat box being typed in, else a new one opened with it - the
-- 12.x ChatFrameUtil names first, the older globals after.
local function insertText(text)
    if not text or text == "" then return false end
    local CFU = _G.ChatFrameUtil
    for _, f in ipairs({ CFU and CFU.InsertLink or false, _G.ChatEdit_InsertLink or false }) do
        if f then
            local ok, done = pcall(f, text)
            if ok and done then return true end
        end
    end
    local open = (CFU and CFU.OpenChat) or _G.ChatFrame_OpenChat
    if open then
        local ok = pcall(open, text)
        if ok then return true end
    end
    local box = _G.DEFAULT_CHAT_FRAME and _G.DEFAULT_CHAT_FRAME.editBox
    if box then
        box:Show()
        box:Insert(text)
        box:SetFocus()
        return true
    end
    return false
end
Menu.InsertText = insertText

-- it: { itemID, quality, slot, name or link }. opts: wish = { entry, from }
-- (the wanted-loot box), name, onChanged.
function Menu:ItemMenu(it, opts)
    opts = opts or {}
    local id = it[1]
    local name = opts.name or (getItemInfo(id)) or plainName(it[4]) or ("Item " .. id)
    local link = itemLink(id, it[4] or name, it[2])
    local items = {}
    items[#items + 1] = { "Link in chat  |cff9d9d9d(Shift-click)|r", function()
        insertText(itemLink(id, it[4] or name, it[2]) or ("[" .. name .. "]"))
    end }
    items[#items + 1] = { "Try it on  |cff9d9d9d(Ctrl-click)|r", function()
        if link and DressUpItemLink then pcall(DressUpItemLink, link) end
    end, not (link and DressUpItemLink) }
    local Wish = Q.DungeonWishlist
    if Wish then
        local wanted = Wish:IsWanted(id)
        items[#items + 1] = { (wanted and "Stop wanting it" or "Want it (tell me when it drops)")
            .. (opts.wish and "  |cff9d9d9d(Shift-right-click)|r" or ""), function()
            local w = opts.wish or {}
            Wish:Toggle({ id, it[2], it[3], name }, w.entry, w.from)
            if opts.onChanged then opts.onChanged() end
        end }
    end
    items[#items + 1] = { "Copy Wowhead link", function()
        StaticPopup_Show("AZEROTHATLAS_COPY_URL", name, nil, WOWHEAD_ITEM:format(id))
    end }
    show(name, items)
end

-- An item row's clicks: Shift-click (left or right) link, Ctrl-click try
-- on, right-click menu. True when the click was taken.
function Menu:ItemClick(it, button, opts)
    if not it or not it[1] then return false end
    -- 2026-11-29 (user: "in journal on loot tab shift right click should
    -- flag loot as wanted"): where the row knows its dungeon (opts.wish -
    -- the Dungeon Journal's loot), Shift-right-click ticks it on or off.
    local Wish = Q.DungeonWishlist
    if IsShiftKeyDown() and button == "RightButton" and opts and opts.wish and Wish then
        local name = it[4]
        if type(name) == "string" and name:find("|H") then
            name = name:match("|h%[?(.-)%]?|h") or name
        end
        local w = opts.wish
        local on = Wish:Toggle({ it[1], it[2], it[3], name }, w.entry, w.from)
        -- The name plain, not a link: a link here read as "it linked the
        -- item" (user, 2026-11-29).
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it[2] or 1]
        local shown = ((c and c.hex) or "|cffffffff") .. tostring(name or ("item " .. it[1])) .. "|r"
        Q.Core.Say(on and "Added %s to your wanted loot - it shows on the tracker in Dungeon mode and in the Dungeon Run window."
            or "Took %s off your wanted loot.", shown)
        if opts.onChanged then opts.onChanged() end
        return true
    end
    if IsShiftKeyDown() then
        local link = itemLink(it[1], it[4], it[2])
        if not insertText(link) then Q.Core.Say("Couldn't link that item.") end
        return true
    elseif IsControlKeyDown() then
        local link = itemLink(it[1], it[4], it[2])
        if link and DressUpItemLink then pcall(DressUpItemLink, link) end
        return true
    elseif button == "RightButton" then
        self:ItemMenu(it, opts)
        return true
    end
    return false
end

-- Mobs -------------------------------------------------------------------------------

StaticPopupDialogs["AZEROTHATLAS_COPY_TEXT"] = {
    text = "%s\n\nPress Ctrl+C to copy.",
    button1 = CLOSE or "Close",
    hasEditBox = true,
    editBoxWidth = 420,
    maxLetters = 4000,
    OnShow = function(self, data)
        local box = self.editBox or self.EditBox
        if box then
            if box.SetMaxLetters then box:SetMaxLetters(4000) end
            box:SetText(data or "")
            box:HighlightText()
            box:SetFocus()
        end
    end,
    EditBoxOnEnterPressed = function(self) self:GetParent():Hide() end,
    EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function Menu:CopyText(title, text)
    StaticPopup_Show("AZEROTHATLAS_COPY_TEXT", title or "Copy", nil, text or "")
end

-- Chat lines are 255 characters at most: split at "; " (else at spaces).
local CHAT_MAX = 250
function Menu.SplitChat(text)
    local out = {}
    text = tostring(text or "")
    while #text > CHAT_MAX do
        local cut
        local from = 1
        while true do
            local s = text:find("; ", from, true)
            if not s or s > CHAT_MAX then break end
            cut, from = s, s + 2
        end
        if not cut then
            from = 1
            while true do
                local s = text:find(" ", from, true)
                if not s or s > CHAT_MAX then break end
                cut, from = s, s + 1
            end
        end
        cut = cut or CHAT_MAX
        out[#out + 1] = text:sub(1, cut):gsub("[;%s]+$", "")
        text = text:sub(cut + 1):gsub("^[;%s]+", "")
    end
    if text ~= "" then out[#out + 1] = text end
    return out
end

local function groupChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

-- To your group's chat (line by line); out of a group, into the chat box to
-- send where you like.
function Menu:ShareText(text)
    local lines = self.SplitChat(text)
    local channel = groupChannel()
    if not channel then
        insertText(lines[1])
        if #lines > 1 then Q.Core.Say("Not in a group: the first line is in your chat box. Copy info has all of it.") end
        return nil
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    for _, line in ipairs(lines) do
        local ok = send and pcall(send, line, channel)
        if not ok then
            insertText(line)
            return nil
        end
    end
    return channel
end

-- 2026-11-29 (user: "in both trackers and the journal can our right click
-- menu also have an option to link the loot table to chat"). A boss's loot
-- as chat lines of item links: "Lord Cobrahn loot: [a] [b] ...", each line
-- under the chat limit and never cut inside a link. items: { {itemID,
-- quality, slot, name}, ... }.
local LINK_LINE_MAX = 250
function Menu.LootLines(title, items)
    local lines, cur = {}, nil
    local head = (title or "Loot") .. " loot:"
    for _, it in ipairs(items or {}) do
        local link = itemLink(it[1], it[4], it[2])
        if link then
            if not cur then
                cur = head .. " " .. link
            elseif #cur + 1 + #link > LINK_LINE_MAX then
                lines[#lines + 1] = cur
                cur = link
            else
                cur = cur .. " " .. link
            end
        end
    end
    if cur then lines[#lines + 1] = cur end
    return lines
end

-- Lines to your group's chat, one message each; out of a group (or when
-- sending fails), the first into the chat box.
function Menu:ShareLines(lines)
    if not lines or #lines == 0 then return nil end
    local channel = groupChannel()
    if not channel then
        insertText(lines[1])
        if #lines > 1 then Q.Core.Say("Not in a group: the first line of links is in your chat box (%d lines in all).", #lines) end
        return nil
    end
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    for _, line in ipairs(lines) do
        local ok = send and pcall(send, line, channel)
        if not ok then
            insertText(line)
            return nil
        end
    end
    return channel
end

-- info: { title, text, loot = { item, ... }, extra = { {label, fn}, ... } }
function Menu:MobMenu(info)
    local items = {}
    items[#items + 1] = { IsInGroup and IsInGroup() and "Share info with the group" or "Share info in chat",
        function() Menu:ShareText(info.text) end }
    items[#items + 1] = { "Put info in the chat box", function() insertText(self.SplitChat(info.text)[1]) end }
    items[#items + 1] = { "Copy info", function() Menu:CopyText(info.title, info.text) end }
    if info.loot and #info.loot > 0 then
        local inGroup = IsInGroup and IsInGroup()
        items[#items + 1] = { inGroup and "Link the loot table to the group" or "Link the loot table in chat", function()
            Menu:ShareLines(Menu.LootLines(info.title, info.loot))
        end }
        if inGroup then
            items[#items + 1] = { "Put the loot table in the chat box", function()
                insertText(Menu.LootLines(info.title, info.loot)[1])
            end }
        end
    end
    for _, x in ipairs(info.extra or {}) do items[#items + 1] = x end
    show(info.title, items)
end
