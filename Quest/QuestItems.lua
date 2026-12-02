-- Azeroth Atlas | Quest / QuestItems
-- Quest items you have to use (a totem to plant, a horn to blow):
--
--   * a button for each, beside its quest on the tracker, and
--   * one key binding - "use the nearest quest's item" - that always
--     fires the item belonging to whichever tracked quest is closest,
--     so standing where a quest wants its item used and pressing the
--     key uses the right one.
--
-- Which item belongs to a quest comes from the client where it says
-- (GetQuestLogSpecialItemInfo), otherwise from the items QuestieDB
-- lists for the quest (Quest/Data/QuestDBRules.lua's QuestItems),
-- keeping the first one that is in the bags and can be used.
--
-- Using an item is a protected action, so these are secure buttons, and
-- a secure button can't be created, moved, shown, hidden or re-aimed
-- while in combat. Two consequences shape this file:
--
--   * The buttons are children of UIParent placed at screen positions
--     that match the tracker's rows, NOT anchored to the tracker. A
--     frame with a secure button anchored to it becomes protected
--     itself, and the tracker - which re-lays-out its rows constantly -
--     would start throwing "action blocked" errors in every fight.
--   * Nothing here changes during combat. What was wanted is remembered
--     and applied when combat ends; until then the buttons stay as they
--     were, which is still the right item nearly always.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Items = {}
Q.Items = Items

Items.Buttons = {}
Items.Serial = 0            -- bumps when the bags change

local SIZE = 18
local NEAREST_NAME = "AzerothAtlasQuestItemNearest"
local BINDING = "CLICK " .. NEAREST_NAME .. ":LeftButton"

-- Key Bindings menu text (Bindings.xml names the binding itself).
_G.BINDING_HEADER_AZEROTHATLAS = "Azeroth Atlas"
_G["BINDING_NAME_" .. BINDING] = "Use the nearest quest's item"

local function locked()
    return InCombatLockdown and InCombatLockdown()
end

---------------------------------------------------------------------------------------
-- Which item
---------------------------------------------------------------------------------------

local function call(fn, ...)
    if type(fn) ~= "function" then return nil end
    local ok, a, b, c = pcall(fn, ...)
    if ok then return a, b, c end
    return nil
end

local function itemCount(itemId)
    return call((_G.C_Item and _G.C_Item.GetItemCount) or _G.GetItemCount, itemId) or 0
end

local function itemUsable(itemId)
    return call((_G.C_Item and _G.C_Item.GetItemSpell) or _G.GetItemSpell, itemId) ~= nil
end

local function itemIcon(itemId)
    return call((_G.C_Item and _G.C_Item.GetItemIconByID) or _G.GetItemIcon, itemId)
        or "Interface\\Icons\\INV_Misc_QuestionMark"
end

-- true / false: whether the current target is in range of the item;
-- nil when there is no target or range doesn't apply to it.
local function itemInRange(itemId)
    if not UnitExists("target") then return nil end
    local fn = (_G.C_Item and _G.C_Item.IsItemInRange) or _G.IsItemInRange
    local inRange = call(fn, itemId, "target")
    if inRange == 1 then return true elseif inRange == 0 then return false end
    if inRange == nil then return nil end
    return inRange and true or false
end

local function itemCooldown(itemId)
    local fn = (_G.C_Container and _G.C_Container.GetItemCooldown) or _G.GetItemCooldown
    return call(fn, itemId)
end

-- 2026-11-22: whether an item in the bags opens (a lockbox, a crate) -
-- right-clicking it loots it, but it has no "Use:" spell, so
-- itemUsable says no.
local function itemOpenable(itemId)
    local C = _G.C_Container
    if not (C and C.GetContainerNumSlots and C.GetContainerItemInfo) then return false end
    for bag = 0, (_G.NUM_BAG_SLOTS or 4) do
        for slot = 1, call(C.GetContainerNumSlots, bag) or 0 do
            local info = call(C.GetContainerItemInfo, bag, slot)
            if type(info) == "table" and info.itemID == itemId then
                return info.hasLoot and true or false
            end
        end
    end
    return false
end

-- 2026-12-02 (Seeping Corruption: four vials, each filled at its own
-- tide pool). ManualQuestItems' `near` = "mapId|x|y": where the item is
-- used, as world coordinates (cached), or nil when it can't be placed.
local nearCache = {}
local function nearWorld(near)
    local hit = nearCache[near]
    if hit == nil then
        local mapId, x, y = near:match("^(%d+)|([%d.]+)|([%d.]+)$")
        local Map = AzerothAtlas.Map
        mapId = tonumber(mapId)
        local wx, wy
        if mapId and Map and Map.GetWorldPos then
            wx, wy = Map:GetWorldPos(mapId, tonumber(x), tonumber(y))
        end
        hit = wx and wy and { wx, wy, Q.Catalog and Q.Catalog:GetContinent(mapId) } or false
        nearCache[near] = hit
    end
    return hit or nil
end

-- Squared world distance from the player to a `near` spot, or nil when
-- either can't be placed or they're on different continents.
local function nearDist(near)
    local spot = nearWorld(near)
    local Routing = Q.Routing
    if not spot or not Routing then return nil end
    local px, py, cont = Routing:GetPlayerPos()
    if not px or (spot[3] and cont ~= spot[3]) then return nil end
    return (spot[1] - px) ^ 2 + (spot[2] - py) ^ 2
end

-- ManualQuestItems' pick for a quest: the first entry in the bags, except
-- that entries with `near` go by distance - the closest one wins.
-- Second return: true when the pick depends on where the player is.
local function pickManual(list)
    local first, best, bestDist, placed
    for _, e in ipairs(list) do
        local id = type(e) == "table" and e.item or e
        local near = type(e) == "table" and e.near
        if itemCount(id) > 0 and (type(e) == "table" and (e.open or near) or itemUsable(id) or itemOpenable(id)) then
            first = first or id
            if near then
                placed = true
                local d = nearDist(near)
                if d and (not bestDist or d < bestDist) then best, bestDist = id, d end
            end
        end
    end
    return best or first, placed
end

-- The item to use for a quest in the log, or nil.
function Items:GetItem(q)
    local key = (Q.State.Serial or 0) .. ":" .. self.Serial
    if self._cacheKey ~= key then
        self._cacheKey, self._cache = key, {}
    end
    local cached = self._cache[q.questID]
    if cached ~= nil then return cached or nil end

    local found = false
    -- 2026-11-22 (user: Badlands Reagent Run II - "use the box to open for
    -- 3 vessels then use the vessel on the dragons, both of these ...
    -- should have the clickable item on tracker; monitor the inventory to
    -- know which to use"). QuestDBManual's ManualQuestItems: the quest's
    -- items in the order to use them, the first one in the bags wins, so
    -- the button follows the bags (BAG_UPDATE) from step to step. Asked
    -- before the client's own item, which can't know the steps.
    local manual = AzerothAtlas.QuestData and AzerothAtlas.QuestData.ManualQuestItems
    manual = manual and manual[q.questID]
    if manual and not q.ready then
        local placed
        found, placed = pickManual(manual)
        found = found or false
        -- Items:CheckNear re-asks these as the player moves.
        self._near = self._near or {}
        self._near[q.questID] = placed or nil
    end
    if not found and _G.GetQuestLogSpecialItemInfo and q.logIndex and q.logIndex > 0 then
        -- link, icon, charges, showItemWhenComplete
        local ok, link, _, _, showWhenComplete = pcall(_G.GetQuestLogSpecialItemInfo, q.logIndex)
        local id = ok and type(link) == "string" and tonumber(link:match("item:(%d+)"))
        if id and (not q.ready or showWhenComplete) then found = id end
    end
    if not found and not q.ready and Q.Rules then
        for _, id in ipairs(Q.Rules:GetQuestItems(q.questID) or {}) do
            if itemCount(id) > 0 and (itemUsable(id) or itemOpenable(id)) then
                found = id
                break
            end
        end
    end
    self._cache[q.questID] = found
    return found or nil
end

-- The tracked quest closest to the player that has an item: questID, itemId.
function Items:GetNearest()
    local State, Routing = Q.State, Q.Routing
    if not State or not State.Scanned then return nil end
    local info = (Routing and Routing.QuestInfo) or {}
    local target = Routing and Routing.Target
    local routed = target and target.kind == "quest" and target.questID or nil

    local bestQuest, bestItem, bestDist
    for _, q in ipairs(State:GetWatchedQuests()) do
        local itemId = self:GetItem(q)
        if itemId then
            local entry = info[q.questID]
            -- No known distance sorts last; the routed quest breaks ties.
            local dist = (entry and entry.dist) or math.huge
            if not bestQuest or dist < bestDist or (dist == bestDist and q.questID == routed) then
                bestQuest, bestItem, bestDist = q.questID, itemId, dist
            end
        end
    end
    return bestQuest, bestItem
end

---------------------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------------------

local function buttonOnEnter(btn)
    if not btn.itemId then return end
    GameTooltip:SetOwner(btn, "ANCHOR_LEFT")
    if not pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. btn.itemId) then
        GameTooltip:SetText("Quest item")
    end
    local q = btn.questID and Q.State:GetQuest(btn.questID)
    if q then GameTooltip:AddLine(q.title, 1, 0.82, 0.2) end
    -- ManualQuestItems' word on this step ("Open it for 3 vessels").
    local manual = AzerothAtlas.QuestData and AzerothAtlas.QuestData.ManualQuestItems
    for _, e in ipairs(manual and btn.questID and manual[btn.questID] or {}) do
        if type(e) == "table" and e.item == btn.itemId and e.tip then
            GameTooltip:AddLine(e.tip, 0.4, 1, 0.4, true)
        end
    end
    local key = _G.GetBindingKey and _G.GetBindingKey(BINDING)
    GameTooltip:AddLine(key and ("Nearest quest's item: " .. key)
        or "Bind a key for the nearest quest's item in Key Bindings > Azeroth Atlas", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
end

local function createButton(name)
    local btn = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    btn:SetSize(SIZE, SIZE)
    -- With the tracker (HIGH, over raid frames - QuestTracker.lua).
    btn:SetFrameStrata("HIGH")
    btn:SetFrameLevel(20)
    -- Both, as Questie does on this client: which of the two the secure
    -- handler acts on depends on a client setting, and it only acts on one.
    btn:RegisterForClicks("AnyUp", "AnyDown")

    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    btn.icon = icon

    local hover = btn:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.25)

    local count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    count:SetPoint("BOTTOMRIGHT", 1, 0)
    btn.count = count

    -- Range dot, top right: red when the target is out of range for the
    -- item, green when in range, hidden with no target (or an item that
    -- isn't used on one). The icon dims red when out of range too, the
    -- way action buttons do.
    -- A text dot, as Questie's tracker draws it.
    local range = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    range:SetPoint("TOPRIGHT", 3, 2)
    range:SetText("\226\151\143")     -- U+25CF BLACK CIRCLE, as UTF-8 bytes
    range:Hide()
    btn.rangeDot = range

    local ok, cooldown = pcall(CreateFrame, "Cooldown", nil, btn, "CooldownFrameTemplate")
    if ok and cooldown then
        cooldown:SetAllPoints()
        btn.cooldown = cooldown
    end

    btn:SetScript("OnEnter", buttonOnEnter)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    btn:Hide()
    return btn
end

local function aim(btn, itemId, questID)
    if btn.itemId ~= itemId then
        btn:SetAttribute("type", itemId and "item" or nil)
        btn:SetAttribute("item", itemId and ("item:" .. itemId) or nil)
        btn.itemId = itemId
    end
    btn.questID = questID
end

local function refreshLook(btn)
    if not btn.itemId or not btn.icon then return end
    btn.icon:SetTexture(itemIcon(btn.itemId))
    local n = itemCount(btn.itemId)
    btn.count:SetText(n > 1 and n or "")
    if btn.cooldown then
        local start, duration, enable = itemCooldown(btn.itemId)
        if start and duration and duration > 0 and enable ~= 0 then
            btn.cooldown:SetCooldown(start, duration)
        else
            btn.cooldown:Hide()
        end
    end
end

-- Called by the tracker after it lays out: `rows` is
--   { {questID=, y=}, ... }   y = the quest row's offset below `win`'s top
-- or nil to hide every button. Safe to call at any time; in combat it
-- only remembers that it was asked.
function Items:Layout(win, rows)
    self.Wanted = { win = win, rows = rows }
    if locked() then
        self.Pending = true
        return
    end
    self.Pending = false

    local used = 0
    local left, right, top = win and win:GetLeft(), win and win:GetRight(), win and win:GetTop()
    if rows and left and top and Q.Core:Opt("TrackerItemButtons") then
        -- Outside the tracker's left edge, or its right one when the
        -- tracker sits against the left of the screen.
        local onRight = left < SIZE + 6
        for _, entry in ipairs(rows) do
            local q = Q.State:GetQuest(entry.questID)
            local itemId = q and self:GetItem(q)
            if itemId then
                used = used + 1
                local btn = self.Buttons[used]
                if not btn then
                    btn = createButton("AzerothAtlasQuestItem" .. used)
                    self.Buttons[used] = btn
                end
                aim(btn, itemId, entry.questID)
                refreshLook(btn)
                btn:ClearAllPoints()
                if onRight then
                    btn:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", right + 2, top - entry.y)
                else
                    btn:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", left - 2, top - entry.y)
                end
                btn:Show()
            end
        end
    end
    for n = used + 1, #self.Buttons do
        self.Buttons[n]:Hide()
    end
    self.LaidLeft, self.LaidTop = left, top
    self.LaidRight = right
    self.LaidWidth, self.LaidHeight = win and win:GetWidth(), win and win:GetHeight()

    self:AimNearest()
end

-- True when the tracker has moved or changed size since the buttons were
-- placed. 2026-11-24 (user: an item button "got loose after a resize on
-- the tracker window ... floating attached to nothing", until it "finally
-- moved back"): only the top-left corner was checked, so a resize - which
-- re-wraps the rows (moving them up or down) and moves the right edge the
-- buttons sit against near the screen's left - left them where they were
-- until the next 2-second redraw.
function Items:IsStale(win)
    -- In combat nothing can be moved anyway; asking again every frame
    -- would just redraw the tracker for nothing.
    if locked() or not self.Wanted or not self.Wanted.rows then return false end
    return win:GetLeft() ~= self.LaidLeft or win:GetTop() ~= self.LaidTop
        or win:GetRight() ~= self.LaidRight
        or win:GetWidth() ~= self.LaidWidth or win:GetHeight() ~= self.LaidHeight
end

function Items:AimNearest()
    if locked() then
        self.Pending = true
        return
    end
    local btn = self.Nearest
    if not btn then
        btn = CreateFrame("Button", NEAREST_NAME, UIParent, "SecureActionButtonTemplate")
        btn:RegisterForClicks("AnyUp", "AnyDown")
        -- Never shown: a key binding clicks it whether it is or not.
        btn:SetScript("PostClick", function(b)
            if b.itemId then return end
            local now = GetTime()
            if (b.toldAt or 0) + 2 < now then
                b.toldAt = now
                Q.Core.Say("%s", "No tracked quest has an item to use right now.")
            end
        end)
        self.Nearest = btn
    end
    local questID, itemId = self:GetNearest()
    aim(btn, itemId, questID)
end

---------------------------------------------------------------------------------------
-- The key
---------------------------------------------------------------------------------------

-- /aatlas quest key [KEY | none]
function Items:SlashKey(arg)
    local say = function(text) Q.Core.Say("%s", text) end
    arg = (arg or ""):upper():gsub("%s+", "")
    if arg == "" then
        local key = _G.GetBindingKey and _G.GetBindingKey(BINDING)
        say(key and ("Nearest quest item is on " .. key .. ".")
            or "No key set. Use /aatlas quest key <KEY> (for example F or SHIFT-F), or Key Bindings > Azeroth Atlas.")
        return
    end
    if locked() then
        say("Key bindings can't be changed in combat.")
        return
    end
    local old = { _G.GetBindingKey(BINDING) }
    for _, key in ipairs(old) do _G.SetBinding(key) end
    if arg ~= "NONE" then
        if not _G.SetBinding(arg, BINDING) then
            say("\"" .. arg .. "\" isn't a key the game accepts.")
            return
        end
    end
    local save = _G.SaveBindings or _G.AttemptToSaveBindings
    if save and _G.GetCurrentBindingSet then pcall(save, _G.GetCurrentBindingSet()) end
    say(arg == "NONE" and "Nearest quest item: key cleared." or ("Nearest quest item is now on " .. arg .. "."))
end

---------------------------------------------------------------------------------------

-- Range dots, a few times a second while any button is up. Only
-- textures change here, which is allowed in combat.
local RANGE_EVERY = 0.2
local NEAR_EVERY = 1

-- True when a quest whose item goes by where the player is
-- (ManualQuestItems' `near`) now wants a different one than its button
-- holds - the player has walked over to another tide pool.
function Items:CheckNear()
    if locked() or not self._near or not next(self._near) then return false end
    local manual = AzerothAtlas.QuestData and AzerothAtlas.QuestData.ManualQuestItems or {}
    local changed = false
    for questID in pairs(self._near) do
        local q = Q.State:GetQuest(questID)
        if not q or q.ready or not manual[questID] then
            self._near[questID] = nil
        else
            local cached = self._cache and self._cache[questID]
            if cached ~= nil and (pickManual(manual[questID]) or false) ~= cached then
                changed = true
            end
        end
    end
    return changed
end

function Items:UpdateRange()
    for _, btn in ipairs(self.Buttons) do
        if btn:IsShown() and btn.itemId and btn.rangeDot then
            local inRange = itemInRange(btn.itemId)
            if inRange == nil then
                btn.rangeDot:Hide()
                btn.icon:SetVertexColor(1, 1, 1)
            elseif inRange then
                btn.rangeDot:SetTextColor(0.2, 1, 0.2)
                btn.rangeDot:Show()
                btn.icon:SetVertexColor(1, 1, 1)
            else
                btn.rangeDot:SetTextColor(1, 0.15, 0.15)
                btn.rangeDot:Show()
                btn.icon:SetVertexColor(1, 0.45, 0.45)
            end
        end
    end
end

function Items:Start()
    if self.Frame then return end
    local frame = CreateFrame("Frame")
    self.Frame = frame
    for _, event in ipairs({ "BAG_UPDATE", "BAG_UPDATE_COOLDOWN", "PLAYER_REGEN_ENABLED" }) do
        Q.Core:SafeRegisterEvent(frame, event)
    end

    local function refresh()
        self.Queued = false
        -- 2026-11-25: a hand-placed objective that depends on the bags
        -- (QuestDBManual's withItem / withoutItem) moves the map and
        -- routing on when that item comes or goes.
        if Q.Catalog and Q.Catalog.CheckItemConditions then Q.Catalog:CheckItemConditions() end
        -- The tracker lays the buttons out as part of drawing itself;
        -- with it closed there is still the key binding to keep aimed.
        local Tracker = Q.Tracker
        if Tracker and Tracker.Win and Tracker.Win:IsShown() then
            Tracker:Render()
        else
            self:AimNearest()
        end
    end

    -- Looting fires BAG_UPDATE in bursts.
    local function queue()
        if not self.Queued then
            self.Queued = true
            Q.Core:After(0.5, refresh)
        end
    end

    local sinceRange, sinceNear = 0, 0
    frame:SetScript("OnUpdate", function(_, elapsed)
        sinceRange = sinceRange + elapsed
        if sinceRange >= RANGE_EVERY then
            sinceRange = 0
            self:UpdateRange()
        end
        sinceNear = sinceNear + elapsed
        if sinceNear >= NEAR_EVERY then
            sinceNear = 0
            if self:CheckNear() then
                self.Serial = self.Serial + 1
                queue()
            end
        end
    end)

    frame:SetScript("OnEvent", function(_, event)
        if event == "BAG_UPDATE_COOLDOWN" then
            for _, btn in ipairs(self.Buttons) do
                if btn:IsShown() then refreshLook(btn) end
            end
            return
        end
        if event == "BAG_UPDATE" then
            self.Serial = self.Serial + 1
        elseif not self.Pending then
            return      -- combat ended with nothing waiting
        end
        queue()
    end)

    local function aimSoon() self:AimNearest() end
    EventBus:Subscribe("QUEST_ROUTE_CHANGED", aimSoon)
    EventBus:Subscribe("QUEST_STATE_CHANGED", aimSoon)
end
