-- Azeroth Atlas | Quest / DungeonWishlist
-- 2026-11-28 (user: "for the loot section lets be able to track any piece of
-- gear the player might want from the run, give it a check box add it to the
-- tracker window give notifications via sound and chat alert, make the
-- player auto say in party or raid that they are rolling need on it and pop
-- up a small window on screen saying this item dropped you want and give a
-- roll need button").
--
-- The list is per character: Quest.DungeonWishlist = { items = { [itemID] =
-- { id, q (quality), slot, name, entry (the dungeon's id), from (boss / mob),
-- t } } }. The Dungeon Journal's loot rows tick items on and off; the
-- tracker's Dungeon mode lists the focused dungeon's (DungeonPanel.lua).
--
-- When a wanted item comes up for a roll (START_LOOT_ROLL), once per roll:
--   - a sound and a chat line (and the raid-warning text in the middle)
--   - "Rolling Need on [item]" to the group, if that's on (DungeonWishAnnounce)
--   - a small window: the item, Need / Greed / Pass, the time left
-- Seen in the loot window (LOOT_OPENED) - no roll: the same alert, no window
-- buttons but the item. Once you get it ("You receive loot: [item]") it's off
-- the list.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Wish = {}
Q.DungeonWishlist = Wish

local EMPTY = {}
local ALERT_ICON = "Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew"

local function plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function store()
    local s = Q.Core:Char("DungeonWishlist")
    s.items = s.items or {}
    s.got = s.got or {}         -- [itemID] = the record, with .gotAt: off the list
    return s
end

local function itemIdOf(link)
    link = plain(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end
Wish.ItemIdOf = itemIdOf

local function changed()
    Wish.Serial = (Wish.Serial or 0) + 1
    EventBus:Fire("DUNGEON_WISHLIST_CHANGED")
end

function Wish:IsWanted(id)
    return id ~= nil and store().items[id] ~= nil
end

function Wish:Get(id) return store().items[id] end

-- it = { itemID, quality, slot, name }; entryId: the dungeon; from: who drops it.
function Wish:Add(it, entryId, from)
    if not it or not it[1] then return end
    store().items[it[1]] = { id = it[1], q = it[2], slot = it[3], name = it[4], entry = entryId, from = from,
        t = (GetServerTime and GetServerTime()) or time() }
    changed()
end

function Wish:Remove(id)
    if store().items[id] then
        store().items[id] = nil
        changed()
    end
end

function Wish:Toggle(it, entryId, from)
    if self:IsWanted(it[1]) then self:Remove(it[1]) else self:Add(it, entryId, from) end
    return self:IsWanted(it[1])
end

-- Every wanted item, or those of one dungeon entry: { item record, ... }, by name.
function Wish:List(entryId)
    local out = {}
    for _, w in pairs(store().items) do
        if not entryId or w.entry == entryId then out[#out + 1] = w end
    end
    table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    return out
end

function Wish:Count(entryId) return #self:List(entryId) end

-- 2026-11-29 (user: "add icons for the want list of gear to the live
-- tracker too, keep them in the regular tracker as well; once the boss is
-- killed grey them out, if the loot dropped make the name red, if we won
-- make the name gold"). The wanted loot of a dungeon for a run: the list,
-- and what you got off it during that run.
function Wish:RunList(entryId, run)
    local out = self:List(entryId)
    local since = run and run.start
    if since then
        for _, w in pairs(store().got) do
            if w.entry == entryId and (w.gotAt or 0) >= since then out[#out + 1] = w end
        end
        table.sort(out, function(a, b) return tostring(a.name) < tostring(b.name) end)
    end
    return out
end

-- How a wanted item stands in a run: "won" (you got it), "dropped" (it
-- dropped - someone else's, or not rolled yet), "missed" (its boss is down,
-- it didn't drop), or nil (still to come).
function Wish:State(w, run, inst)
    if not w then return nil end
    if w.gotAt and run and run.start and w.gotAt >= run.start then return "won" end
    if not run then return nil end
    local Run = Q.DungeonRun
    local dropped
    for _, d in ipairs(run.drops or {}) do
        if d.id == w.id then
            if d.w and Run.IsMe and Run.IsMe(d.w) then return "won" end
            dropped = true
        end
    end
    if dropped then return "dropped" end
    if w.from then
        local down = run.bosses and run.bosses[w.from]
        if not down and Run.BossDownByNames then
            down = Run:BossDownByNames(inst or run.inst, nil, w.from)
        end
        if down then return "missed" end
    end
    return nil
end

-- The name's colour for a state ("|cff......"), or nil for the item's own.
Wish.STATE_HEX = { won = "|cffffd100", dropped = "|cffff3030", missed = "|cff707070" }
Wish.STATE_TEXT = {
    won = "You won it",
    dropped = "It dropped - not to you",
    missed = "Its boss is down - it didn't drop",
}

local function itemLink(id, fallback)
    local link
    if GetItemInfo then link = select(2, GetItemInfo(id)) end
    return link or fallback or ("item " .. id)
end

---------------------------------------------------------------------------------------
-- Alerts
---------------------------------------------------------------------------------------

local alerted = {}      -- rollID or "loot:<item>" -> time

local function chatChannel()
    if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

-- "Rolling Need on [item]" to the group (some clients refuse addon chat in
-- places: then nothing).
function Wish:Announce(link)
    if Q.Core:Opt("DungeonWishAnnounce") == false then return false end
    local ch = chatChannel()
    if not ch then return false end
    local text = ("Rolling Need on %s - it's on my list."):format(link)
    local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or SendChatMessage
    if not send then return false end
    local ok = pcall(send, text, ch)
    return ok
end

function Wish:Alert(link, how)
    if Q.Core:Opt("DungeonWishSound") ~= false and PlaySound then
        pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
    end
    local text = how == "roll" and ("Wanted loot up for a roll: %s - roll Need!"):format(link)
        or ("Wanted loot dropped: %s"):format(link)
    Q.Core.Say(text)
    if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
        pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
    end
end

-- A roll started (START_LOOT_ROLL).
function Wish:OnRoll(rollID, rollTime)
    rollID = plain(rollID)
    if not rollID or alerted[rollID] then return end
    local link = GetLootRollItemLink and plain(GetLootRollItemLink(rollID))
    local id = itemIdOf(link)
    if not id or not self:IsWanted(id) then return end
    alerted[rollID] = GetTime()
    alerted["loot:" .. id] = GetTime()
    self:Alert(link, "roll")
    self:Announce(link)
    self:ShowPopup({ rollID = rollID, link = link, id = id, rollTime = plain(rollTime) })
end

-- The loot window opened: anything wanted in it.
function Wish:OnLootOpened()
    if not GetNumLootItems then return end
    for slot = 1, (plain(GetNumLootItems()) or 0) do
        local link = GetLootSlotLink and plain(GetLootSlotLink(slot))
        local id = itemIdOf(link)
        if id and self:IsWanted(id) then
            local key = "loot:" .. id
            if not alerted[key] or GetTime() - alerted[key] > 60 then
                alerted[key] = GetTime()
                self:Alert(link, "loot")
                self:ShowPopup({ link = link, id = id })
            end
        end
    end
end

-- Chat: "You receive loot: [item]" - got it, off the list.
function Wish:OnLootChat(msg)
    msg = plain(msg)
    if type(msg) ~= "string" then return end
    local Run = Q.DungeonRun
    self.patterns = self.patterns or {
        Run.MakePattern(_G.LOOT_ITEM_SELF), Run.MakePattern(_G.LOOT_ITEM_SELF_MULTIPLE),
        Run.MakePattern(_G.LOOT_ITEM_PUSHED_SELF), Run.MakePattern(_G.LOOT_ITEM_PUSHED_SELF_MULTIPLE),
    }
    local mine = false
    for _, p in pairs(self.patterns) do
        if p and msg:match(p.pattern) then mine = true break end
    end
    if not mine then return end
    local id = itemIdOf(msg)
    if id and self:IsWanted(id) then
        -- Kept aside, so the run you got it in still shows it (in gold).
        local w = store().items[id]
        w.gotAt = (GetServerTime and GetServerTime()) or time()
        store().got[id] = w
        self:Remove(id)
        Q.Core.Say("Got %s - off your wanted loot.", itemLink(id, msg:match("(|c.-|r)")))
        if self.Popup and self.Popup.id == id then self.Popup:Hide() end
    end
end

---------------------------------------------------------------------------------------
-- The popup
---------------------------------------------------------------------------------------

local function button(parent, label, w)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, 22)
    b:SetText(label)
    return b
end

function Wish:CreatePopup()
    if self.Frm then return self.Frm end
    local f = CreateFrame("Frame", "AzerothAtlasWantedLoot", UIParent, "BackdropTemplate")
    f:SetSize(300, 104)
    f:SetPoint("TOP", UIParent, "TOP", 0, -180)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.06, 0.05, 0.03, 0.95)
        f:SetBackdropBorderColor(1, 0.6, 0.1, 1)
    end
    f:Hide()

    local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    head:SetPoint("TOPLEFT", 10, -8)
    head:SetText("|T" .. ALERT_ICON .. ":14|t A wanted item dropped!")
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() f:Hide() end)

    local icon = CreateFrame("Button", nil, f)
    icon:SetSize(36, 36)
    icon:SetPoint("TOPLEFT", 10, -26)
    icon.tex = icon:CreateTexture(nil, "ARTWORK")
    icon.tex:SetAllPoints()
    icon:SetScript("OnEnter", function(b)
        if not f.link then return end
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        pcall(GameTooltip.SetHyperlink, GameTooltip, f.link)
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    icon:SetScript("OnClick", function()
        if IsShiftKeyDown() and f.link and Q.Menu and Q.Menu.InsertText then Q.Menu.InsertText(f.link) end
    end)
    f.icon = icon

    local name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 8, -1)
    name:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    name:SetJustifyH("LEFT")
    if name.SetWordWrap then name:SetWordWrap(false) end
    f.name = name
    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -3)
    sub:SetPoint("RIGHT", f, "RIGHT", -10, 0)
    sub:SetJustifyH("LEFT")
    f.sub = sub

    f.need = button(f, "Need", 80)
    f.need:SetPoint("BOTTOMLEFT", 10, 10)
    f.greed = button(f, "Greed", 80)
    f.greed:SetPoint("LEFT", f.need, "RIGHT", 6, 0)
    f.pass = button(f, "Pass", 70)
    f.pass:SetPoint("LEFT", f.greed, "RIGHT", 6, 0)
    local function roll(kind)
        if f.rollID and RollOnLoot then pcall(RollOnLoot, f.rollID, kind) end
        f:Hide()
    end
    f.need:SetScript("OnClick", function() roll(1) end)
    f.greed:SetScript("OnClick", function() roll(2) end)
    f.pass:SetScript("OnClick", function() roll(0) end)

    f:SetScript("OnUpdate", function(_, dt)
        f.tick = (f.tick or 0) + dt
        if f.tick < 0.25 then return end
        f.tick = 0
        if f.rollID and GetLootRollTimeLeft then
            local ms = plain(GetLootRollTimeLeft(f.rollID))
            if type(ms) == "number" then
                if ms <= 0 then f:Hide() return end
                f.sub:SetText(f.subText .. ("  |cffa0a0a0%ds left|r"):format(math.ceil(ms / 1000)))
            end
        elseif f.until_ and GetTime() > f.until_ then
            f:Hide()
        end
    end)
    self.Frm = f
    self.Popup = f
    return f
end

-- o = { rollID, link, id, rollTime }
function Wish:ShowPopup(o)
    local f = self:CreatePopup()
    f.rollID, f.link, f.id = o.rollID, o.link, o.id
    f.icon.tex:SetTexture((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(o.id))
        or (GetItemIcon and GetItemIcon(o.id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.name:SetText(o.link or ("item " .. o.id))
    local w = self:Get(o.id)
    f.subText = w and w.from and ("from " .. w.from) or "on your wanted list"
    f.sub:SetText(f.subText)
    local canNeed, canGreed = true, true
    if o.rollID and GetLootRollItemInfo then
        local ok, _, _, _, _, _, cn, cg = pcall(GetLootRollItemInfo, o.rollID)
        if ok then
            if plain(cn) == false then canNeed = false end
            if plain(cg) == false then canGreed = false end
        end
    end
    local rolling = o.rollID ~= nil
    f.need:SetShown(rolling)
    f.greed:SetShown(rolling)
    f.pass:SetShown(rolling)
    f.need:SetEnabled(canNeed)
    f.greed:SetEnabled(canGreed)
    if rolling and not canNeed then f.subText = f.subText .. " - |cffff6060you can't Need it|r" end
    if not rolling then
        f.subText = f.subText .. " - |cffffd100in the loot window|r"
        f.until_ = GetTime() + 20
    else
        f.until_ = nil
    end
    f.sub:SetText(f.subText)
    f:Show()
end

function Wish:Start()
    local frame = CreateFrame("Frame")
    for _, ev in ipairs({ "START_LOOT_ROLL", "CANCEL_LOOT_ROLL", "LOOT_OPENED", "CHAT_MSG_LOOT" }) do
        Q.Core:SafeRegisterEvent(frame, ev)
    end
    frame:SetScript("OnEvent", function(_, event, a, b)
        if event == "START_LOOT_ROLL" then
            pcall(self.OnRoll, self, a, b)
        elseif event == "CANCEL_LOOT_ROLL" then
            if self.Frm and self.Frm.rollID == plain(a) then self.Frm:Hide() end
        elseif event == "LOOT_OPENED" then
            pcall(self.OnLootOpened, self)
        elseif event == "CHAT_MSG_LOOT" then
            pcall(self.OnLootChat, self, a)
        end
    end)
end
