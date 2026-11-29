---------------------------------------------------------------------------------------
-- Azeroth Atlas | Quest/DungeonRunWindow.lua
--
-- 2026-11-29 (user: "the active run dungeon tracker should be in its own
-- window not the regular tracker where all the quests are, we want it to
-- look similar to the one in dungeon journal"; then "style the live dungeon
-- tracker way more like dungeon journal, this is too much - portraits only,
-- info on hover"). A small window of its own while you're inside a
-- dungeon, laid out like Forever Dungeon Journal's live tracker:
--
--   Sunken Temple  3/8                             [reset][x]
--   Time      XP        Trash
--   9:00      745       14
--   Gold      Loot value
--   2s 28c    1g 4s 7c
--   ( )( )( )( )( )          the bosses - round portraits, greyed and
--   ( )( )( )                ticked once down
--   [( )( )( )( )( )( )]     a group's members (the six Altar Bosses)
--   ( )( )                   the rares - a dot says what's known of them
--   [] [] []                 the wanted loot - icons; hover for the item
--
-- 2026-11-29 (user: "no rings, bigger portraits, add a reset button, keep
-- the trash mob count, color should match our regular quest tracker
-- window"): the tracker's colours - its Dungeon-mode light-blue title, its
-- gold headings, white numbers.
--
-- Everything else is on hover: kill time, drops, a rare's state. Click a
-- portrait for the boss in the Dungeon Journal; right-click for its menu.
-- The height fits what's in it; drag it by the title, its width from the
-- corner (both saved). Shown inside a dungeon while the "Dungeon Run
-- window" option is on; its close button hides it until you next go in.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local Q = AzerothAtlas.Modules.Quest

local RW = {}
Q.DungeonRunWindow = RW

local EMPTY = {}
local REFRESH_EVERY = 1     -- seconds: the time ticks, kills and drops come in
local WINDOW_LEVEL = 10
local TOP, BOTTOM = 28, 8   -- UI/Window.lua: the content frame's insets
local PAD = 4
local BOSS_SIZE, MEMBER_SIZE, RARE_SIZE = 46, 38, 36
local GAP = 5
local STAT_ROW_H = 28
local STATS_H = STAT_ROW_H * 2
-- The quest tracker's colours (QuestTracker.lua / DungeonPanel.lua).
local TITLE_HEX = "66b3ff"                 -- Dungeon mode's title
local HEADING = { 1, 0.82, 0 }             -- its section headings
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local DOT = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\IconCircleFade"
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local RESET = "Interface\\Buttons\\UI-RefreshButton"

-- A rare's dot: what's known of it this run.
local RARE_STATE = {
    near = { 0.3, 1, 0.3 },
    seen = { 1, 0.85, 0.2 },
}

---------------------------------------------------------------------------------------
-- Portraits
---------------------------------------------------------------------------------------

local function portraitEnter(btn)
    local p = btn.pin
    if not p then return end
    local DJ, Run = Q.DungeonJournal, Q.DungeonRun
    GameTooltip:SetOwner(btn, "ANCHOR_RIGHT")
    GameTooltip:SetText(p.boss.name, 1, 0.82, 0)
    if p.member then GameTooltip:AddLine("One of the " .. p.member, 0.7, 0.7, 0.7) end
    if p.rare then
        local words = { near = "Nearby now", seen = "Seen this run", killed = "Killed" }
        GameTooltip:AddLine("Rare - " .. (words[p.state] or "not seen yet"), 0.7, 0.8, 1)
    end
    if p.group then
        local down, total = Run:ChildrenDown(p.run, p.boss.name)
        GameTooltip:AddLine(("%d/%d down"):format(#down, total), 0.8, 0.8, 0.8)
    end
    if DJ and DJ.AddBossTooltip then
        pcall(DJ.AddBossTooltip, DJ, GameTooltip, { entry = p.entry, boss = p.boss, run = p.run })
    end
    GameTooltip:AddLine("Click: in the Dungeon Journal    Right-click: menu", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function portraitClick(btn, button)
    local p = btn.pin
    local DJ = Q.DungeonJournal
    if not p or not DJ then return end
    if button == "RightButton" then
        return DJ:MobMenu(p.boss, p.entry, true)
    end
    DJ:Open(p.entry and p.entry.id)
    if DJ.ClosedBosses then DJ.ClosedBosses[(p.parent or p.boss).name] = nil end
    DJ:SetTab("enemies")
end

local function newPortrait(parent)
    local b = CreateFrame("Button", nil, parent)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetPoint("TOPLEFT", 2, -2)
    b.tex:SetPoint("BOTTOMRIGHT", -2, 2)
    local mask = b.CreateMaskTexture and b:CreateMaskTexture()
    if mask then
        mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(b.tex)
        b.tex:AddMaskTexture(mask)
    end
    b.dot = b:CreateTexture(nil, "OVERLAY")
    b.dot:SetSize(12, 12)
    b.dot:SetPoint("TOPRIGHT", 1, 1)
    b.dot:SetTexture(DOT)
    b.tick = b:CreateTexture(nil, "OVERLAY", nil, 2)
    b.tick:SetSize(16, 16)
    b.tick:SetPoint("BOTTOMRIGHT", 2, -2)
    b.tick:SetTexture(TICK)
    b:SetScript("OnEnter", portraitEnter)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", portraitClick)
    return b
end

function RW:Portrait(i)
    self.Btns = self.Btns or {}
    local b = self.Btns[i]
    if not b then
        b = newPortrait(self.Win.content)
        self.Btns[i] = b
    end
    return b
end

-- One portrait at x, y (from the content's top-left): `p` = { boss, entry,
-- run, size, down, rare, state, group, member, parent }.
function RW:Place(i, p, x, y)
    local b = self:Portrait(i)
    b.pin = p
    b:SetSize(p.size, p.size)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", self.Win.content, "TOPLEFT", x, -y)
    local DJ = Q.DungeonJournal
    local ok = DJ and DJ.SetPortrait and DJ:SetPortrait(b.tex, p.entry, p.boss)
    if not ok then
        b.tex:SetTexture(SKULL)
        b.tex:SetTexCoord(0, 1, 0, 1)
    end
    local c = p.rare and not p.down and RARE_STATE[p.state]
    if c then
        b.dot:SetVertexColor(c[1], c[2], c[3], 1)
        b.dot:Show()
    else
        b.dot:Hide()
    end
    local dim = p.down or (p.rare and not p.state)
    b.tex:SetDesaturated(p.down and true or false)
    b.tex:SetAlpha(p.down and 0.45 or (dim and 0.6 or 1))
    if p.down then b.tick:Show() else b.tick:Hide() end
    b:Show()
end

---------------------------------------------------------------------------------------
-- The window
---------------------------------------------------------------------------------------

local function statColumn(parent, label)
    local l = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    l:SetText(label)
    l:SetTextColor(HEADING[1], HEADING[2], HEADING[3])
    l:SetJustifyH("LEFT")
    local v = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    v:SetJustifyH("LEFT")
    v:SetPoint("TOPLEFT", l, "BOTTOMLEFT", 0, -1)
    return l, v
end

function RW:Create()
    if self.Win then return self.Win end
    local Core = Q.Core
    local anchor = Core:ProfileTable("RunWindowAnchor")
    if not anchor.point then
        anchor.point, anchor.relPoint, anchor.x, anchor.y = "RIGHT", "RIGHT", -290, 40
    end
    local win = AzerothAtlas.UI.Window:Create{
        name = "AzerothAtlasDungeonRun",
        title = "Dungeon Run",
        width = 260,
        height = 180,
        strata = "HIGH",                 -- as the tracker: over unit and raid frames
        dbAnchor = anchor,
        dbSize = Core:ProfileTable("RunWindowSize"),
        resizable = true,
        minWidth = 170,
        minHeight = 80,
        onResizeStop = function() self:Render() end,
        noEscClose = true,
        -- Closed: hidden until you next go into a dungeon.
        onClose = function() self.Closed = true end,
    }
    self.Win = win
    win:SetFrameLevel(WINDOW_LEVEL)
    local Mixins = AzerothAtlas.UI.Mixins
    if Mixins and Mixins.Resizable then Mixins.Resizable.RestoreSize(win) end
    if Mixins and Mixins.Draggable then Mixins.Draggable.RestoreAnchor(win, UIParent) end

    -- The numbers, in columns; hover: the run's summary.
    local stats = CreateFrame("Frame", nil, win.content)
    stats:SetPoint("TOPLEFT", PAD, -PAD)
    stats:SetPoint("TOPRIGHT", -PAD, -PAD)
    stats:SetHeight(STATS_H)
    stats:EnableMouse(true)
    stats:SetScript("OnEnter", function(f)
        local run = Q.DungeonRun:Current()
        GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
        if run and Q.DungeonJournal and Q.DungeonJournal.RunTooltip then
            pcall(Q.DungeonJournal.RunTooltip, Q.DungeonJournal, GameTooltip, run)
        else
            GameTooltip:SetText("Not started")
            GameTooltip:AddLine("The run starts with the first kill.", 0.8, 0.8, 0.8, true)
        end
        GameTooltip:Show()
    end)
    stats:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.Stats = stats
    self.TimeL, self.TimeV = statColumn(stats, "Time")
    self.XPL, self.XPV = statColumn(stats, "XP")
    self.TrashL, self.TrashV = statColumn(stats, "Trash")
    -- 2026-11-29 (user: "add loot value, separate it from gold"): coin looted,
    -- and what the items you received sell for.
    self.GoldL, self.GoldV = statColumn(stats, "Gold")
    self.LootL, self.LootV = statColumn(stats, "Loot value")
    -- Reset (left of the close button): a new run from the next kill.
    local reset = CreateFrame("Button", nil, win)
    reset:SetSize(16, 16)
    if win.closeButton then
        reset:SetPoint("RIGHT", win.closeButton, "LEFT", -2, 0)
    else
        reset:SetPoint("TOPRIGHT", -26, -7)
    end
    reset:SetNormalTexture(RESET)
    reset:SetHighlightTexture(RESET, "ADD")
    reset:SetScript("OnClick", function()
        Q.DungeonRun:ResetCurrent()
        self:Render()
    end)
    reset:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:SetText("Reset the run")
        GameTooltip:AddLine("Ends this run - it stays in the Dungeon Journal's Runs tab - and starts a new one with the next kill: after an instance reset, or to start the clock over.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    reset:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.ResetBut = reset
    if win.titleText then
        win.titleText:SetPoint("RIGHT", reset, "LEFT", -4, 0)
        win.titleText:SetJustifyH("LEFT")
        if win.titleText.SetWordWrap then win.titleText:SetWordWrap(false) end
    end
    self.Line = win.content:CreateTexture(nil, "ARTWORK")
    self.Line:SetHeight(1)
    self.Line:SetColorTexture(HEADING[1], HEADING[2], HEADING[3], 0.35)
    -- The strip behind a group's members.
    self.Strips = {}
    win:HookScript("OnSizeChanged", function() self:Render() end)
    win:Hide()
    return win
end

-- 2026-11-29 (user: "add icons for the want list of gear to the live
-- tracker too ... once the boss is killed grey them out, if the loot
-- dropped make the name red, if we won make the name gold"; then "just loot
-- icons for the wanted list, we can hover over for the full item info"):
-- a row of item icons. With no name to colour, the edge says it: the
-- item's quality, red when it dropped to someone else, gold when you won
-- it; greyed out once its boss is down without it. Hover: the item.
local WANT_SIZE = 32
local WANT_EDGE = {
    won = { 1, 0.82, 0 },
    dropped = { 1, 0.19, 0.19 },
    missed = { 0.35, 0.35, 0.35 },
}
local function wantEnter(f)
    local w = f.wish
    if not w then return end
    GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then GameTooltip:SetItemByID(w.id) else GameTooltip:SetText(w.name or "") end
    local Wish = Q.DungeonWishlist
    local txt = f.state and Wish.STATE_TEXT[f.state]
    if w.from then GameTooltip:AddLine("Drops from " .. w.from, 0.7, 0.7, 0.7) end
    if txt then
        local c = WANT_EDGE[f.state] or { 1, 1, 1 }
        GameTooltip:AddLine(txt, c[1], c[2], c[3])
    end
    GameTooltip:Show()
end

function RW:WantIcon(i)
    self.Wants = self.Wants or {}
    local f = self.Wants[i]
    if not f then
        f = CreateFrame("Button", nil, self.Win.content)
        f:SetSize(WANT_SIZE, WANT_SIZE)
        f.edge = f:CreateTexture(nil, "BACKGROUND")
        f.edge:SetAllPoints()
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetPoint("TOPLEFT", 2, -2)
        f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
        f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        f:SetScript("OnEnter", wantEnter)
        f:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.Wants[i] = f
    end
    return f
end

function RW:Strip(i)
    local s = self.Strips[i]
    if not s then
        s = self.Win.content:CreateTexture(nil, "BACKGROUND")
        s:SetColorTexture(0, 0, 0, 0.35)
        self.Strips[i] = s
    end
    return s
end

-- 2026-11-29 (the settings window): show it now, though closed; put it
-- back where it starts.
function RW:ShowNow()
    self.Closed = nil
    self:Tick()
end
function RW:ResetPosition()
    local anchor = Q.Core:ProfileTable("RunWindowAnchor")
    anchor.point, anchor.relPoint, anchor.x, anchor.y = "RIGHT", "RIGHT", -290, 40
    local size = Q.Core:ProfileTable("RunWindowSize")
    for k in pairs(size) do size[k] = nil end
    if self.Win then
        self.Win:ClearAllPoints()
        self.Win:SetPoint("RIGHT", UIParent, "RIGHT", -290, 40)
        self.Win:SetWidth(260)
        self:Render()
    end
end

-- The dungeon you're in: the run's, else the one the game says.
function RW:Entry()
    local Run = Q.DungeonRun
    local run = Run:Current()
    return (run and Run.EntryFor(run)) or Q.DungeonIndex:ForInstance()
end

-- Whether the window should be up now.
function RW:Wanted()
    if Q.Core:Opt("DungeonRunPanel") == false then return false end
    if not Q.DungeonRun:IsInside() then return false end
    return not self.Closed and self:Entry() ~= nil
end

-- Show / hide as you go in and out; redraw while it's up.
function RW:Tick()
    if not Q.DungeonRun:IsInside() then self.Closed = nil end
    local want = self:Wanted()
    if want then
        local win = self:Create()
        if not win:IsShown() then win:Show() end
        self:Render()
    elseif self.Win and self.Win:IsShown() then
        self.Win:Hide()
    end
end

-- What to draw: { main = {pins}, groups = { {name, pins} }, rares = {pins},
-- down, total } - also what the tests read.
function RW:Layout(e, run)
    local Index, Run = Q.DungeonIndex, Q.DungeonRun
    local out = { main = {}, groups = {}, rares = {}, down = 0, total = 0 }
    -- 2026-11-29: the settings window's portrait size.
    local k = tonumber(Q.Core:Opt("RunWinPortraitScale")) or 1
    if k < 0.5 or k > 2 then k = 1 end
    local function isDown(b)
        if not run then return false end
        if run.bosses and run.bosses[b.name] then return true end
        return Run:BossDownByNames(e.inst, b.aliases, b.name) ~= nil
    end
    for _, b in ipairs(Index:Bosses(e)) do
        if not b.rare then
            local down = isDown(b)
            if not b.optional then
                out.total = out.total + 1
                if down then out.down = out.down + 1 end
            end
            local kids = Index:Children(e, b)
            if #kids > 0 then
                local g = { name = b.name, pins = {} }
                for _, c in ipairs(kids) do
                    g.pins[#g.pins + 1] = { boss = c, entry = e, run = run, size = math.floor(MEMBER_SIZE * k + 0.5),
                        down = isDown(c), member = b.name, parent = b }
                end
                out.groups[#out.groups + 1] = g
            else
                out.main[#out.main + 1] = { boss = b, entry = e, run = run, size = math.floor(BOSS_SIZE * k + 0.5), down = down }
            end
        end
    end
    local Opt = function(k) return Q.Core:Opt(k) ~= false end
    local Wish = Q.DungeonWishlist
    out.wanted = {}
    for _, w in ipairs(Opt("RunWinWanted") and Wish and Wish:RunList(e.id, run) or EMPTY) do
        out.wanted[#out.wanted + 1] = { wish = w, state = Wish:State(w, run, e.inst) }
    end
    local Rares = Q.DungeonRares
    local list = Opt("RunWinRares") and Rares and Rares:Known(e) or EMPTY
    for _, b in ipairs(list) do
        local st = Rares:State(b, run)
        if st == "none" then st = nil end
        out.rares[#out.rares + 1] = { boss = b, entry = e, run = run, size = math.floor(RARE_SIZE * k + 0.5), rare = true,
            state = st, down = st == "killed" }
    end
    return out
end

function RW:Render()
    local win = self.Win
    if not win or not win:IsShown() then return end
    local e = self:Entry()
    local Run = Q.DungeonRun
    local run = Run:Current()
    if run and e and run.entry ~= e.id and run.inst ~= e.inst then run = nil end
    for _, b in ipairs(self.Btns or EMPTY) do b:Hide() end
    for _, s in ipairs(self.Strips or EMPTY) do s:Hide() end
    for _, f in ipairs(self.Wants or EMPTY) do f:Hide() end
    if not e then return end

    local L = self:Layout(e, run)
    self.Last = L
    if win.SetTitle then
        win:SetTitle(("|cff%s%s|r  |cffa0a0a0%d/%d|r"):format(TITLE_HEX, e.name or "Dungeon Run", L.down, L.total))
    end
    local width = math.max(150, (win:GetWidth() or 230) - 16)

    -- Numbers.
    local colW = (width - PAD * 2) / 3
    self.TimeL:SetPoint("TOPLEFT", self.Stats, "TOPLEFT", 0, 0)
    self.XPL:SetPoint("TOPLEFT", self.Stats, "TOPLEFT", colW, 0)
    self.TrashL:SetPoint("TOPLEFT", self.Stats, "TOPLEFT", colW * 2, 0)
    self.GoldL:SetPoint("TOPLEFT", self.Stats, "TOPLEFT", 0, -STAT_ROW_H)
    self.LootL:SetPoint("TOPLEFT", self.Stats, "TOPLEFT", colW, -STAT_ROW_H)
    local big = function(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n or 0) or tostring(n or 0) end
    self.TimeV:SetText(run and Run.FormatTime(Run:Elapsed(run)) or "-")
    self.XPV:SetText(run and big(run.xp) or "-")
    self.GoldV:SetText(run and Run.FormatMoney(run.money or 0) or "-")
    self.TrashV:SetText(run and tostring(run.trash or 0) or "-")
    self.LootV:SetText(run and Run.FormatMoney(Run:LootValue(run)) or "-")
    if run and run.finish then self.TimeV:SetTextColor(0.4, 1, 0.4) else self.TimeV:SetTextColor(1, 1, 1) end

    -- 2026-11-29: the numbers can be switched off in the settings.
    local stats = Q.Core:Opt("RunWinStats") ~= false
    self.Stats:SetShown(stats)
    self.Line:SetShown(stats)
    local y = PAD
    if stats then
        y = PAD + STATS_H + 4
        self.Line:ClearAllPoints()
        self.Line:SetPoint("TOPLEFT", win.content, "TOPLEFT", PAD, -y)
        self.Line:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", -PAD, -y)
        y = y + 6
    end

    -- Portrait rows, wrapping at the window's width.
    local n = 0
    local function grid(pins, size, left)
        if #pins == 0 then return end
        local x0 = (left or PAD)
        local perRow = math.max(1, math.floor((width - x0 - PAD + GAP) / (size + GAP)))
        for i, p in ipairs(pins) do
            local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
            n = n + 1
            self:Place(n, p, x0 + col * (size + GAP), y + row * (size + GAP))
        end
        y = y + math.ceil(#pins / perRow) * (size + GAP)
    end
    grid(L.main, L.main[1] and L.main[1].size or BOSS_SIZE)
    for i, g in ipairs(L.groups) do
        local top = y
        y = y + 3
        grid(g.pins, g.pins[1] and g.pins[1].size or MEMBER_SIZE, PAD + 3)
        local s = self:Strip(i)
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", win.content, "TOPLEFT", PAD, -top)
        s:SetPoint("TOPRIGHT", win.content, "TOPRIGHT", -PAD, -top)
        s:SetHeight(y - top)
        s:Show()
        y = y + GAP
    end
    if #L.rares > 0 then
        y = y + 2
        grid(L.rares, L.rares[1].size or RARE_SIZE)
    end
    -- The wanted loot: icons, wrapping like the portraits.
    local wanted = L.wanted or EMPTY
    if #wanted > 0 then
        y = y + 4
        local perRow = math.max(1, math.floor((width - PAD * 2 + GAP) / (WANT_SIZE + GAP)))
        for i, it in ipairs(wanted) do
            local w = it.wish
            local f = self:WantIcon(i)
            f.wish, f.state = w, it.state
            local col, row = (i - 1) % perRow, math.floor((i - 1) / perRow)
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", self.Win.content, "TOPLEFT", PAD + col * (WANT_SIZE + GAP), -(y + row * (WANT_SIZE + GAP)))
            local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(w.id))
                or (GetItemIcon and GetItemIcon(w.id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
            f.icon:SetTexture(icon)
            local missed = it.state == "missed"
            f.icon:SetDesaturated(missed)
            f.icon:SetAlpha(missed and 0.5 or 1)
            local c = WANT_EDGE[it.state]
            if not c then
                local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[w.q or 1]
                c = q and { q.r, q.g, q.b } or { 0.6, 0.6, 0.6 }
            end
            f.edge:SetColorTexture(c[1], c[2], c[3], 1)
            f:Show()
        end
        y = y + math.ceil(#wanted / perRow) * (WANT_SIZE + GAP)
    end
    self.Count = n
    -- The height fits; the width is the player's.
    local h = math.floor(TOP + y + BOTTOM + 0.5)
    if math.abs((win:GetHeight() or 0) - h) > 1 then win:SetHeight(h) end
end

-- A slow heartbeat: the window comes and goes with the dungeon, and its
-- clock ticks.
local driver = CreateFrame("Frame")
local since = 0
driver:SetScript("OnUpdate", function(_, dt)
    since = since + dt
    if since < REFRESH_EVERY then return end
    since = 0
    local ok, err = pcall(RW.Tick, RW)
    if not ok and Q.Core and Q.Core.log and RW.LastError ~= err then
        RW.LastError = err
        Q.Core.log:error("Dungeon Run window: %s", tostring(err))
    end
end)
