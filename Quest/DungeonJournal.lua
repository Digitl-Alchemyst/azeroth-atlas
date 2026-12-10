-- Azeroth Atlas | Quest / DungeonJournal
-- The Quest Journal window's second tab (QuestList.lua hands the window
-- over while it's selected): everything about one dungeon in one place,
-- bosses, rares, loot and quests inside and out.
--
--   [Dungeons][Raids]                         which list the menu below
--                                             holds (the raids: Quest/Data/
--                                             RaidData.lua)
--   [Maraudon 46-55 v]                        the dungeon, or a quest chain
--                                             page, from a list in level
--                                             order; grey dungeons and ones
--                                             whose quests are too high are
--                                             hidden until "Show all"
--   [Track on tracker] [x] Ready             Dungeon mode on the tracker;
--                                             manual "done gathering"
--   Gathering - 2 of 9 in your log ...
--   [Overview][Quests][Bosses][Loot][Runs]
--
-- Overview: the dungeon's description, its quests, bosses and best loot.
-- Quests:   a card per quest (objective, pickup, turn-in, rewards, notes)
--           with its chain's steps under it.
-- Bosses:   portrait, level, rare / killed tags, the quest that needs it, the
--           game's own description; its loot under it (click: fold).
-- Loot:     every item by boss, as icon cards, with filters (All / For me /
--           Recipes / Blue+), shared and probable tags, and how often it
--           dropped in your runs and whether you won it.
-- Runs:     totals, then each run (click: its kills and drops).
--
-- Clicks: a quest to pick up routes the arrow to its giver; one in the log
-- routes to it; Shift-click links it in chat. An item: Shift-click links it,
-- Ctrl-click tries it on.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Widget = AzerothAtlas.UI.Widget
local Q = AzerothAtlas.Modules.Quest

local DJ = {}
Q.DungeonJournal = DJ

DJ.Rows = {}
DJ.OpenBosses = {}      -- Overview: unused; kept for callers
DJ.ClosedBosses = {}    -- Bosses tab: loot folded away
DJ.ShownRun = nil       -- Runs tab: the run shown in the side panel

local KIND_H = 20       -- the Dungeons / Raids sub-tabs
local TOP = KIND_H + 2  -- the rest of the header starts under them
local HEADER_H = 64 + TOP   -- sub-tabs, dropdown, buttons, summary
local TABS_H = 22
local FILTER_H = 22
local SCROLLBAR_W = 26
local EMPTY = {}
local BAKED_PATH = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Dungeons\\FDJ\\Portraits\\"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local TICK = "Interface\\RaidFrame\\ReadyCheck-Ready"
local TICK_TAG = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t"
local QMARK = "Interface\\Icons\\INV_Misc_QuestionMark"
local WHITE = "Interface\\Buttons\\WHITE8X8"

local TABS = {
    { id = "overview", label = "Overview" },
    { id = "quests", label = "Quests" },
    { id = "enemies", label = "Enemies" },
    { id = "loot", label = "Loot" },
    { id = "runs", label = "Runs" },
}

local QUALITY = {
    [0] = "ff9d9d9d", [1] = "ffffffff", [2] = "ff1eff00", [3] = "ff0070dd", [4] = "ffa335ee", [5] = "ffff8000",
}
local QUALITY_RGB = {
    [0] = { 0.62, 0.62, 0.62 }, [1] = { 1, 1, 1 }, [2] = { 0.12, 1, 0 }, [3] = { 0, 0.44, 0.87 },
    [4] = { 0.64, 0.21, 0.93 }, [5] = { 1, 0.5, 0 },
}
local function qualityHex(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if c and c.hex then return c.hex end
    return "|c" .. (QUALITY[q] or QUALITY[1])
end

local CHOICE = { need = "|cff40ff40Need|r", greed = "|cffffd100Greed|r", de = "|cffb070ffDisenchant|r",
    looted = "|cffa0a0a0looted|r", pass = "|cffa0a0a0Pass|r", passed = "|cffa0a0a0everyone passed|r" }
DJ.CHOICE = CHOICE

local PHASE_TEXT = {
    gather = "|cffffd100Gathering|r", ready = "|cff40ff40Ready|r", run = "|cff66b3ffIn the dungeon|r",
    handin = "|cff40ff40Turn in|r",
}
DJ.PHASE_TEXT = PHASE_TEXT

local function settings() return Q.Core:Char("DungeonFocus") end

---------------------------------------------------------------------------------------
-- Which dungeon is on show
---------------------------------------------------------------------------------------

function DJ:Entry()
    local Index, Focus = Q.DungeonIndex, Q.DungeonFocus
    local e = Index:Get(Focus:Journal())
    if e then return e end
    e = Index:ForInstance() or Focus:Entry()
    if e then return e end
    return self:DefaultDungeon()
end

-- The default dungeon: the one whose range your level sits best in, never
-- a grey one; else the next one up.
function DJ:DefaultDungeon()
    local Index = Q.DungeonIndex
    local level = UnitLevel("player") or 1
    local best, bestD
    for _, x in ipairs(Index:List()) do
        if not self:IsGrey(x) and self:Visible(x) then
            local lo, hi = Index:Levels(x)
            local d = (level < lo) and (100 + lo - level) or math.abs((lo + hi) / 2 - level)
            if not bestD or d < bestD then best, bestD = x, d end
        end
    end
    return best or Index:List()[#Index:List()]
end

-- Grey to you, as the game's dungeon finder shows it: you're past its top level.
function DJ:IsGrey(e)
    if e.chain then return false end
    local _, hi = Q.DungeonIndex:Levels(e)
    return (UnitLevel("player") or 1) > hi
end

function DJ:SetEntry(id)
    Q.DungeonFocus:SetJournal(id)
    if self.Scroll and self.Scroll.SetVerticalScroll then pcall(self.Scroll.SetVerticalScroll, self.Scroll, 0) end
    self:Render()
end

-- The two lists, Dungeons (with the quest chain pages) and Raids: the one
-- on show is the shown entry's.
function DJ:Kind()
    local e = self:Entry()
    return (e and e.raid) and "raids" or "dungeons"
end

-- Swaps lists, back to the entry each one last showed: else, for Raids, the
-- raid you're in or the first; for Dungeons, the focused dungeon or the
-- default one.
function DJ:SetKind(kind)
    if kind == self:Kind() then return end
    local s, Index, Focus = settings(), Q.DungeonIndex, Q.DungeonFocus
    local cur = self:Entry()
    if cur then
        if cur.raid then s.djRaid = cur.id else s.djDungeon = cur.id end
    end
    local want
    if kind == "raids" then
        local here = Index:ForInstance()
        want = Index:Get(s.djRaid) or (here and here.raid and here) or (Index:Raids() or EMPTY)[1]
    else
        local focus = Focus:Entry()
        want = Index:Get(s.djDungeon)
        if want and want.raid then want = nil end
        want = want or (focus and not focus.raid and focus) or self:DefaultDungeon()
    end
    if want then self:SetEntry(want.id) end
end

-- Shown in the list without "Show all"? Hidden: grey to you, or none of
-- its quests can be picked up at your level yet. Always shown: the focused
-- one, the one you're in, and any you hold a quest for.
function DJ:Visible(e)
    local Index, Focus, Plan = Q.DungeonIndex, Q.DungeonFocus, Q.DungeonPlan
    if Focus:Dungeon() == e.id then return true end
    if e.chain then return true end
    local here = Index:ForInstance()
    if here and here.inst == e.inst then return true end
    if Plan:HeldCount(e) > 0 then return true end
    local level = UnitLevel("player") or 1
    if self:IsGrey(e) then return false end
    local lo = Index:Levels(e)
    local low = Plan:LowestPickup(e)
    if (low or lo) > level and lo > level then return false end
    return true
end

local function levelColor(lo, hi)
    local mid = math.floor((lo + hi) / 2)
    local r, g, b = Q.Core:Difficulty(mid, nil)
    return ("|cff%02x%02x%02x"):format(r * 255, g * 255, b * 255)
end

function DJ:DungeonLabel(e)
    local lo, hi = Q.DungeonIndex:Levels(e)
    if e.raid then
        return ("%s%s|r |cffa0a0a0%d - %d players|r"):format(levelColor(lo, hi), e.name, lo, e.size or 0)
    end
    if e.chain then
        local level = UnitLevel("player") or 1
        local color = (lo > level) and "|cffff8040" or "|cffffd100"
        return ("%s%s|r |cffa0a0a0%d+|r"):format(color, e.name, lo)
    end
    local color = self:IsGrey(e) and "|cff9d9d9d" or levelColor(lo, hi)
    return ("%s%s|r |cffa0a0a0%d-%d|r"):format(color, e.name, lo, hi)
end

function DJ:OpenDungeonMenu(btn)
    local BigMap = AzerothAtlas.Modules.Map.BigMap
    if not (BigMap and BigMap.OpenMenu) then return end
    local Index, Focus, Plan = Q.DungeonIndex, Q.DungeonFocus, Q.DungeonPlan
    local showAll = settings().showAll
    local cur = self:Entry()
    if self:Kind() == "raids" then
        local items = { { ("Raids - you are level %d"):format(UnitLevel("player") or 1), nil, false, true } }
        for _, e in ipairs(Index:Raids() or EMPTY) do
            local label = self:DungeonLabel(e)
            if Focus:Dungeon() == e.id then label = label .. " |cffffd100*|r" end
            items[#items + 1] = { label, function() self:SetEntry(e.id) end, cur == e }
        end
        BigMap.OpenMenu(btn, items)
        return
    end
    local items = { { ("Dungeons - you are level %d"):format(UnitLevel("player") or 1), nil, false, true } }
    local hidden = 0
    local function item(e, vis)
        local label = self:DungeonLabel(e)
        if not vis then label = "|cff808080" .. e.name .. "|r |cff606060" .. ("%d-%d"):format(Index:Levels(e)) .. "|r" end
        local held = Plan:HeldCount(e)
        if held > 0 then label = label .. (" |cff80c8ff[%d]|r"):format(held) end
        if Focus:Dungeon() == e.id then label = label .. " |cffffd100*|r" end
        items[#items + 1] = { label, function() self:SetEntry(e.id) end, cur == e }
    end
    for _, e in ipairs(Index:List()) do
        local vis = self:Visible(e)
        if vis or showAll then item(e, vis) else hidden = hidden + 1 end
    end
    -- The quest chain pages, under the dungeons.
    local chains = Index:Chains()
    if #chains > 0 then
        items[#items + 1] = { "Quest chains", nil, false, true }
        for _, e in ipairs(chains) do item(e, true) end
    end
    items[#items + 1] = { showAll and "Hide grey / too-high dungeons" or ("Show all (%d hidden)"):format(hidden), function()
        local d = settings()
        d.showAll = (not d.showAll) and true or nil
        self:Render()
        Q.Core:After(0, function() self:OpenDungeonMenu(btn) end)
    end }
    BigMap.OpenMenu(btn, items)
end

---------------------------------------------------------------------------------------
-- Boss portraits, descriptions and the loot / drops tooltip (also the map's
-- boss pins and the tracker's boss strip)
---------------------------------------------------------------------------------------

local function snapshotBoss(e, b)
    local snap = AzerothAtlas.DungeonJournal and AzerothAtlas.DungeonJournal.DB
    local d = snap and e and snap[e.fdj]
    if not d then return nil end
    local want = {}
    want[b.name] = true
    for _, a in ipairs(b.aliases or EMPTY) do want[a] = true end
    for _, rec in ipairs(d.bosses or EMPTY) do
        if want[rec.name] then return rec end
        for _, a in ipairs(rec.aliases or EMPTY) do if want[a] then return rec end end
    end
    return nil
end

-- Draws a boss's portrait on a texture (skull when there's none). True when a
-- portrait was drawn.
function DJ:SetPortrait(tex, e, b)
    local rec = b and (snapshotBoss(e, b) or (b.portrait and b))
    local p = rec and rec.portrait
    tex:SetTexCoord(0, 1, 0, 1)
    if type(p) == "table" then
        local baked = AzerothAtlas.BakedPortraits
        if p.d and baked and baked[p.d] then
            tex:SetTexture(BAKED_PATH .. p.d)
            return true
        elseif p.d and SetPortraitTextureFromCreatureDisplayID then
            if pcall(SetPortraitTextureFromCreatureDisplayID, tex, p.d) then return true end
        elseif p.f then
            tex:SetTexture(p.f)
            return true
        end
    end
    tex:SetTexture(SKULL)
    return false
end

-- A boss's creature display id (for a 3D model), or nil.
function DJ:DisplayID(e, b)
    if not b then return nil end
    if b.mob and (b.mob.d or 0) > 0 then return b.mob.d end
    local rec = snapshotBoss(e, b) or (b.portrait and b)
    local p = rec and rec.portrait
    if type(p) == "table" and p.d then return p.d end
    return nil
end

-- A boss's portrait as a file for an inline |T texture (the baked ones), or nil.
function DJ:PortraitFile(e, b)
    local rec = b and (snapshotBoss(e, b) or (b.portrait and b))
    local p = rec and rec.portrait
    if type(p) ~= "table" then return nil end
    local baked = AzerothAtlas.BakedPortraits
    if p.d and baked and baked[p.d] then return BAKED_PATH .. p.d end
    if type(p.f) == "string" then return p.f end
    return nil
end

-- The game's own Encounter Journal text for a boss, where the client has one
-- (read once, the way Forever Dungeon Journal does), then its `note` (filled
-- out from Wowhead: Quest/Data/DungeonLootData.lua), else nil.
local ejText
function DJ:BossDescription(b)
    if ejText == nil then
        ejText = {}
        if type(EJ_GetInstanceByIndex) == "function" and type(EJ_SelectInstance) == "function"
            and type(EJ_GetEncounterInfoByIndex) == "function" then
            pcall(function()
                local tiers = 1
                if type(EJ_GetNumTiers) == "function" then
                    local ok, n = pcall(EJ_GetNumTiers)
                    if ok and type(n) == "number" and n > 0 then tiers = n end
                end
                for tier = 1, tiers do
                    if type(EJ_SelectTier) == "function" then pcall(EJ_SelectTier, tier) end
                    for i = 1, 200 do
                        local ok, instID = pcall(EJ_GetInstanceByIndex, i, false)
                        if not ok or not instID then break end
                        pcall(EJ_SelectInstance, instID)
                        for j = 1, 40 do
                            local ok2, name, desc = pcall(EJ_GetEncounterInfoByIndex, j, instID)
                            if not ok2 or type(name) ~= "string" then break end
                            if type(desc) == "string" and desc ~= "" then ejText[name:lower()] = desc end
                        end
                    end
                end
            end)
        end
    end
    local t = ejText[b.name:lower()]
    for _, a in ipairs(b.aliases or EMPTY) do t = t or ejText[a:lower()] end
    if type(b.note) == "string" then t = t and (t .. "\n" .. b.note) or b.note end
    return t
end

local function entryForTip(o)
    local Index = Q.DungeonIndex
    if o.entry then return o.entry end
    Index:List()
    if o.fdj then
        for _, e in ipairs(Index.list) do
            if e.fdj == o.fdj then return e end
        end
    end
    if o.inst then
        local list = Index.byInst[o.inst]
        if list then return list[1] end
    end
    return nil
end

local function itemName(it)
    local live = GetItemInfo and GetItemInfo(it[1])
    return live or it[4] or ("item " .. it[1])
end

local function itemLine(it)
    return qualityHex(it[2]) .. itemName(it) .. "|r", it[3]
end

local function itemIcon(id)
    local icon = C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)
    if not icon and GetItemIcon then icon = GetItemIcon(id) end
    return icon or QMARK
end
DJ.ItemIcon = itemIcon

-- o = { entry | fdj | inst, boss | name, names, run }: loot before the kill,
-- the drops after it.
function DJ:AddBossTooltip(tip, o)
    local Index, Run = Q.DungeonIndex, Q.DungeonRun
    local e = entryForTip(o)
    if not e then return end
    local b = o.boss or Index:BossFor(e, nil, o.name)
    if not b then
        for _, n in ipairs(o.names or EMPTY) do b = b or Index:BossFor(e, nil, n) end
    end
    if not b then return end
    local downAt, run = Run:BossDownByNames(o.inst or e.inst, b.aliases or o.names, b.name)
    if o.run then run, downAt = o.run, o.run.bosses and o.run.bosses[b.name] end
    if downAt and run then
        tip:AddLine(("Killed %s into the run"):format(Run.FormatTime(downAt - (run.start or downAt))), 0.5, 1, 0.5)
        local drops = Run:DropsOf(run, b.name)
        if #drops == 0 then
            tip:AddLine("No drops recorded yet.", 0.7, 0.7, 0.7)
        end
        for _, d in ipairs(drops) do
            tip:AddDoubleLine(d.link or ("item " .. d.id), self:WinnerText(d), 1, 1, 1, 1, 1, 1)
            if IsShiftKeyDown() and d.rolls then
                for _, r in ipairs(d.rolls) do
                    tip:AddDoubleLine("    " .. r.name, (CHOICE[r.k] or r.k or "?") .. " " .. tostring(r.n), 0.8, 0.8, 0.8, 0.8, 0.8, 0.8)
                end
            end
        end
        if not IsShiftKeyDown() then
            for _, d in ipairs(drops) do
                if d.rolls and #d.rolls > 1 then tip:AddLine("Hold Shift: everyone's rolls", 0.6, 0.6, 0.6) break end
            end
        end
        return
    end
    -- What it does, the dangerous parts marked.
    local abil = Index:BossAbilities(b)
    if #abil > 0 and not o.noAbilities then
        local names = {}
        for _, sp in ipairs(abil) do
            names[#names + 1] = (sp.tag and (Index.DANGER_COLOR[sp.tag] .. "! ") or "|cffd0d0d0") .. sp.name .. "|r"
        end
        tip:AddLine("Abilities: " .. table.concat(names, ", "), 1, 1, 1, true)
    end
    local loot = Index:BossLoot(b)
    if #loot == 0 then return end
    tip:AddLine("Loot", 1, 0.82, 0)
    local shown = 0
    for _, it in ipairs(loot) do
        if shown >= 14 then
            tip:AddLine(("... and %d more (Dungeon Journal)"):format(#loot - shown), 0.6, 0.6, 0.6)
            break
        end
        local left, right = itemLine(it)
        tip:AddDoubleLine("|T" .. itemIcon(it[1]) .. ":14:14|t " .. left, right or "", 1, 1, 1, 0.6, 0.6, 0.6)
        shown = shown + 1
    end
end

-- "Bob - Need (87)", "everyone passed", "rolling...".
function DJ:WinnerText(d)
    if d.w then
        return d.w .. (d.c and (" - " .. (CHOICE[d.c] or d.c)) or "") .. (d.n and (" (" .. d.n .. ")") or "")
    elseif d.c == "passed" then
        return CHOICE.passed
    end
    return "|cffa0a0a0rolling...|r"
end

---------------------------------------------------------------------------------------
-- Items: what kind, and whether it's for you
---------------------------------------------------------------------------------------

local ARMOR = { Cloth = true, Leather = true, Mail = true, Plate = true }
local WEAPON_SLOT = { ["One-Hand"] = true, ["Two-Hand"] = true, ["Main Hand"] = true, ["Off Hand"] = true,
    Ranged = true, Thrown = true, Wand = true, ["Main-Hand"] = true, ["Off-Hand"] = true }
local RECIPE = { Recipe = true, Pattern = true, Plans = true, Formula = true, Schematic = true, Blueprint = true,
    Manual = true, Book = true }
local JEWEL = { Neck = true, Finger = true, Trinket = true, Back = true }
local CASTER = { PRIEST = true, MAGE = true, WARLOCK = true, DRUID = true, SHAMAN = true, PALADIN = true }
local SHIELD = { WARRIOR = true, PALADIN = true, SHAMAN = true }
local WEAPONS = {
    WARRIOR = { Sword = 1, Mace = 1, Axe = 1, Dagger = 1, Fist = 1, Polearm = 1, Staff = 1, Bow = 1, Gun = 1, Crossbow = 1, Thrown = 1 },
    PALADIN = { Sword = 1, Mace = 1, Axe = 1, Polearm = 1 },
    HUNTER = { Sword = 1, Axe = 1, Dagger = 1, Fist = 1, Polearm = 1, Staff = 1, Bow = 1, Gun = 1, Crossbow = 1, Thrown = 1 },
    ROGUE = { Sword = 1, Mace = 1, Dagger = 1, Fist = 1, Bow = 1, Gun = 1, Crossbow = 1, Thrown = 1 },
    PRIEST = { Mace = 1, Dagger = 1, Staff = 1, Wand = 1 },
    SHAMAN = { Mace = 1, Axe = 1, Dagger = 1, Fist = 1, Staff = 1 },
    MAGE = { Sword = 1, Dagger = 1, Staff = 1, Wand = 1 },
    WARLOCK = { Sword = 1, Dagger = 1, Staff = 1, Wand = 1 },
    DRUID = { Mace = 1, Dagger = 1, Fist = 1, Staff = 1, Polearm = 1 },
}

-- "Waist, Mail" -> "armor", "Mail"; "One-Hand, Sword" -> "weapon", "Sword".
function DJ.Classify(slot)
    slot = tostring(slot or "")
    local a, b = slot:match("^([^,]+),%s*(.+)$")
    a = a or slot
    if RECIPE[a] or RECIPE[slot:match("^(%a+)") or ""] then return "recipe" end
    if b and ARMOR[b] then return "armor", b end
    if b == "Shield" then return "shield" end
    if a == "Held In Off-hand" or a == "Held In Off-Hand" then return "offhand" end
    if WEAPON_SLOT[a] or (b and (b:find("Weapon") or b == "Wand" or b == "Bow" or b == "Gun" or b == "Crossbow")) then
        b = b and b:gsub(" Weapon$", "") or nil
        return "weapon", b
    end
    if JEWEL[a] then return "jewel" end
    return "other"
end

local function myArmor(class, level)
    if class == "WARRIOR" or class == "PALADIN" then return level >= 40 and "Plate" or "Mail" end
    if class == "HUNTER" or class == "SHAMAN" then return level >= 40 and "Mail" or "Leather" end
    if class == "ROGUE" or class == "DRUID" then return "Leather" end
    return "Cloth"
end

-- Could your class use it (best armor type only)?
function DJ.ForMe(slot)
    local _, class = UnitClass("player")
    local level = UnitLevel("player") or 1
    local kind, sub = DJ.Classify(slot)
    if kind == "armor" then return sub == myArmor(class, level) end
    if kind == "weapon" then return (WEAPONS[class] or EMPTY)[sub or ""] ~= nil end
    if kind == "shield" then return SHIELD[class] == true end
    if kind == "offhand" then return CASTER[class] == true end
    if kind == "jewel" then return true end
    return false
end

local LOOT_FILTERS = {
    { id = "all", label = "All" },
    { id = "me", label = "For me" },
    { id = "recipe", label = "Recipes" },
    { id = "wanted", label = "Wanted" },
}

local function lootMatches(it)
    local s = settings()
    local f = s.lootFilter or "all"
    if s.lootBlue and (it[2] or 1) < 3 then return false end
    if f == "me" then return DJ.ForMe(it[3]) end
    if f == "recipe" then return DJ.Classify(it[3]) == "recipe" end
    if f == "wanted" then return Q.DungeonWishlist ~= nil and Q.DungeonWishlist:IsWanted(it[1]) end
    return true
end

-- [itemID] = { seen = n, won = n } over all your runs.
function DJ:DropStats()
    local Run = Q.DungeonRun
    local key = tostring(Run.Serial or 0) .. ":" .. #Run:Runs()
    if self._dropKey == key then return self._drops end
    local me = UnitName and UnitName("player")
    local t = {}
    for _, r in ipairs(Run:Runs()) do
        for _, d in ipairs(r.drops or EMPTY) do
            local s = t[d.id] or { seen = 0, won = 0 }
            t[d.id] = s
            s.seen = s.seen + 1
            if me and d.w == me then s.won = s.won + 1 end
        end
    end
    self._drops, self._dropKey = t, key
    return t
end

---------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------

local function rowOnEnter(row)
    if DJ.RowEnter then DJ:RowEnter(row) end
end
local function rowOnLeave(row)
    GameTooltip:Hide()
    if (row.kind == "quest" or row.kind == "step") and Q.Pins and Q.Pins.SetFocus then pcall(Q.Pins.SetFocus, Q.Pins, nil) end
end
local function rowOnClick(row, button)
    if DJ.RowClick then DJ:RowClick(row, button) end
end

local function createRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.bg = row:CreateTexture(nil, "BACKGROUND")
    row.bg:SetAllPoints()
    row.edge = row:CreateTexture(nil, "BORDER")
    row.edge:SetPoint("TOPLEFT")
    row.edge:SetPoint("BOTTOMLEFT")
    row.edge:SetWidth(2)
    local hl = row:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.iconBorder = row:CreateTexture(nil, "OVERLAY")
    row.badge = row:CreateTexture(nil, "OVERLAY", nil, 2)
    row.badge:SetSize(12, 12)
    row.badge:SetTexture(TICK)
    -- "!" on a dangerous enemy's picture (CC, heals, enrages).
    row.alert = row:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    row.alert:SetText("!")
    row.alert:SetTextColor(1, 0.25, 0.1)
    row.text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.text:SetJustifyH("LEFT")
    row.text:SetJustifyV("TOP")
    if row.text.SetWordWrap then row.text:SetWordWrap(true) end
    row.right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    row.right:SetJustifyH("RIGHT")
    if row.right.SetWordWrap then row.right:SetWordWrap(false) end
    row.right:SetPoint("TOPRIGHT", -4, -3)
    -- "Track" a piece of loot (DungeonWishlist.lua).
    row.check = CreateFrame("CheckButton", nil, row, "UICheckButtonTemplate")
    row.check:SetSize(20, 20)
    row.check:SetPoint("RIGHT", row, "RIGHT", -2, 0)
    row.check:SetScript("OnClick", function(cb)
        if DJ.WishClick then DJ:WishClick(row, cb) end
    end)
    row.check:SetScript("OnEnter", function(cb)
        GameTooltip:SetOwner(cb, "ANCHOR_RIGHT")
        GameTooltip:SetText("Want this")
        GameTooltip:AddLine("Track it: it shows on the tracker, and when it drops you get a sound, a chat alert, your group is told you're rolling Need, and a window with a Need button.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    row.check:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.check:Hide()
    -- The "+" / "-" before a quest card's name opens / closes it.
    row.cardFoldBtn = CreateFrame("Button", nil, row)
    row.cardFoldBtn:SetSize(14, 16)
    row.cardFoldBtn:SetScript("OnClick", function()
        if row.cardFold then DJ:ToggleFold(row.cardFold, Q.Core:Opt("DJCardsFolded") ~= false) end
    end)
    row.cardFoldBtn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText(DJ:IsFolded(row.cardFold, Q.Core:Opt("DJCardsFolded") ~= false) and "Show the quest's details" or "Hide the quest's details")
        GameTooltip:Show()
    end)
    row.cardFoldBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    row.cardFoldBtn:Hide()
    row:SetScript("OnEnter", rowOnEnter)
    row:SetScript("OnLeave", rowOnLeave)
    row:SetScript("OnClick", rowOnClick)
    return row
end

local ROW_FIELDS = { "kind", "questID", "step", "state", "boss", "entry", "item", "run", "section", "sectionDefault",
    "goto", "info", "fromBoss", "mob", "fold", "spell", "goal", "award", "cardFold", "cardKeys", "collapse" }

function DJ:AcquireRow(i)
    local row = self.Rows[i]
    if not row then
        row = createRow(self.Child)
        self.Rows[i] = row
    end
    for _, k in ipairs(ROW_FIELDS) do row[k] = nil end
    row.icon:Hide()
    row.iconBorder:Hide()
    row.badge:Hide()
    row.alert:Hide()
    row.check:Hide()
    row.cardFoldBtn:Hide()
    row.wishEntry, row.wishFrom = nil, nil
    row.bg:Hide()
    row.edge:Hide()
    row.icon:SetDesaturated(false)
    row.icon:SetAlpha(1)
    row.icon:SetTexCoord(0, 1, 0, 1)
    row.text:SetAlpha(1)
    row.text:SetTextColor(1, 0.82, 0)
    return row
end

-- Lays a row out at y; returns its height. o = { indent, font, text, right,
-- icon = size, bg = {r,g,b,a}, edge = {r,g,b}, pad }
local function place(row, y, width, o)
    local indent = o.indent or 0
    local x = indent + 4
    local pad = o.pad or 2
    if o.icon then
        row.icon:ClearAllPoints()
        row.icon:SetPoint("TOPLEFT", indent + 3, -pad)
        row.icon:SetSize(o.icon, o.icon)
        row.icon:Show()
        x = indent + o.icon + 8
    end
    row.right:SetText(o.right or "")
    row.right:ClearAllPoints()
    row.right:SetPoint("TOPRIGHT", o.check and -24 or -4, -3)
    local rw = (o.right and math.min(120, (row.right:GetStringWidth() or 40) + 8) or 0) + (o.check and 22 or 0)
    row.text:SetFontObject(o.font or GameFontNormalSmall)
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", x, -pad - 1)
    row.text:SetWidth(math.max(40, width - x - rw - 4))
    row.text:SetText(o.text or "")
    local h = math.max(math.floor((row.text:GetStringHeight() or 10) + 0.5) + pad * 2 + 2, (o.icon or 0) + pad * 2, 15)
    if o.bg then
        row.bg:SetColorTexture(o.bg[1], o.bg[2], o.bg[3], o.bg[4] or 0.5)
        row.bg:Show()
    end
    if o.edge then
        row.edge:SetColorTexture(o.edge[1], o.edge[2], o.edge[3], 1)
        row.edge:Show()
    end
    if o.check ~= nil then
        row.check:SetChecked(o.check == true)
        row.check:Show()
    end
    row:ClearAllPoints()
    -- Its own frame's top (the journal's, or the Dungeon Run window's).
    row:SetPoint("TOPLEFT", row:GetParent() or DJ.Child, "TOPLEFT", indent, -y)
    row:SetSize(width - indent, h)
    row:Show()
    return h
end

---------------------------------------------------------------------------------------
-- Quest text
---------------------------------------------------------------------------------------

local STATE_COLOR = {
    pickup = "|cff40ff40", turnin = "|cff40ff40", chain = "|cffffd100", inside = "|cff66b3ff",
    packed = "|cff80c8ff", ready = "|cff40ff40", level = "|cffff8040", rep = "|cffff8040", blocked = "|cffff4040", done = "|cff808080",
    info = "|cffa0a0a0", collect = "|cff80c8ff",
}

-- How many of the items a turn-in-only quest wants are in the bags (its
-- QuestItems), or nil when it knows none or there are none.
local function bagCount(questID)
    local items = (AzerothAtlas.QuestData or EMPTY).QuestItems
    local packed = items and items[questID]
    if not (packed and GetItemCount) then return nil end
    local n = 0
    for id in tostring(packed):gmatch("%d+") do
        local ok, c = pcall(GetItemCount, tonumber(id))
        if ok and type(c) == "number" then n = n + c end
    end
    return n > 0 and n or nil
end

local function giverText(questID)
    local Catalog = Q.Catalog
    local list = Catalog:GetEndpoints(questID, false)
    if not list then return nil end
    local name, zone, x, y = Catalog:UnpackSE(list[1])
    local mapName
    local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(zone)
    mapName = info and info.name
    if not mapName then
        local inst = Catalog:GetInstanceEntrance(zone)
        mapName = inst
    end
    if (x > 0 or y > 0) and mapName then
        return ("%s - %s %.1f, %.1f"):format(name or "?", mapName, x, y)
    end
    return name ~= "?" and name or mapName
end
DJ.GiverText = giverText

-- Where a quest is picked up, for its row and tooltip: the giver and where
-- it stands, else the journal's words; our own words first, where a hand
-- fix has some (journal_pickup: Feeding Time!, whose Flesh-Eating Lasher
-- has no spot known).
local function pickupText(e, questID)
    local Index = Q.DungeonIndex
    return Index:HandPickupText(questID) or giverText(questID) or Index:PickupText(e, questID)
end

local function questName(id)
    local h = Q.Catalog:GetHeader(id)
    if h and h.name and h.name ~= "" then return h.name end
    local info = Q.DungeonIndex:QuestInfo(id)
    return info and info.name or ("quest " .. tostring(id))
end

-- What a quest row says on its right, and under its title.
-- The dungeon quests a card leads to: "Breastplate of the Chromatic Flight
-- and Legplates of the Chromatic Defier" (a name twice, once).
function DJ:GoalsText(goals)
    local names, seen = {}, {}
    for _, id in ipairs(goals) do
        local n = questName(id)
        if not seen[n] then seen[n] = true; names[#names + 1] = n end
    end
    if #names == 1 then return names[1] end
    return table.concat(names, ", ", 1, #names - 1) .. " and " .. names[#names]
end

-- The dungeon quests a row's card stands for: one, or the ones sharing its
-- step (DungeonPlan's row.leadsToAll).
local function goalsOf(row)
    return row.leadsToAll or { row.id }
end

-- "leads to Bijou's Reconnaissance Report in Lower Blackrock Spire - step 1
-- of 3": where a step of a dungeon quest's chain takes you. (goal: one
-- quest, or a list.)
function DJ:LeadsText(goal, step, noWhere)
    local goals = type(goal) == "table" and goal or { goal }
    local e = self:Entry()
    local text = ("leads to %s%s"):format(self:GoalsText(goals), (e and e.name and not noWhere) and (" in " .. e.name) or "")
    local part = self:StepPart(goals, step)
    return part and (text .. " - " .. part) or text
end

-- "step 1 of 3": a step's place in the (one) dungeon quest's chain.
function DJ:StepPart(goals, step)
    if #goals ~= 1 then return nil end
    local chain = Q.DungeonIndex:Chain(goals[1])
    for i, id in ipairs(chain) do
        if id == step then return ("step %d of %d"):format(i, #chain + 1) end
    end
end

function DJ:StateText(row)
    local Plan = Q.DungeonPlan
    local color = STATE_COLOR[row.state] or "|cffffffff"
    local right = color .. (Plan.LABELS[row.state] or "") .. "|r"
    local sub
    local stepName = row.step and row.step ~= row.id and questName(row.step) or nil
    -- A card for the quest its chain starts with (hand fix journal_start,
    -- the Chromatic armour only; the user, 2026-12-04: "it should show the
    -- quest that starts the chain"): who gives it, and the dungeon quests
    -- it leads to. (Open already, a greyed one's title names the dungeon
    -- quests; then just who and which step.)
    local leads
    local starts = row.startCard and stepName and (row.state == "pickup" or row.state == "inside"
        or row.state == "level" or row.state == "rep")
    if starts then
        local giver = giverText(row.step)
        local named = (row.state == "level" or row.state == "rep") and not self:StepNeedText(row)
        local rest
        if named then rest = self:StepPart(goalsOf(row), row.step) else rest = self:LeadsText(goalsOf(row), row.step, true) end
        leads = (giver and rest) and (giver .. " - " .. rest) or giver or rest
    end
    if row.state == "level" then
        right = color .. "Level " .. tostring(row.detail or "?") .. "|r"
        if starts then
            -- The level is the dungeon quest's; the title has the step's
            -- own (or, the step open already, the dungeon quest's).
            local need, stepNeed = self:NeedText(row), self:StepNeedText(row)
            sub = leads
            if stepNeed and need ~= stepNeed then sub = (sub and (sub .. " - ") or "") .. need end
        elseif stepName then
            sub = "first: " .. stepName
        end
    elseif row.state == "rep" then
        -- What it needs is in the title (NeedText); this says where you stand.
        sub = self:RepText(row.detail)
        if starts then
            local need, stepNeed = self:NeedText(row), self:StepNeedText(row)
            local first = leads
            if stepNeed and need ~= stepNeed then first = (first and (first .. " - ") or "") .. need end
            if first then sub = first .. ". " .. sub end
        elseif stepName then
            sub = sub .. " (first: " .. stepName .. ")"
        end
    elseif row.state == "blocked" then
        sub = "|cffff8080Why:|r " .. self:WhyText(row.detail)
        if stepName then sub = sub .. " (first: " .. stepName .. ")" end
    elseif row.state == "pickup" or row.state == "inside" then
        if starts then
            sub = leads
        elseif stepName then
            sub = "first: " .. stepName .. (giverText(row.step) and (" - " .. giverText(row.step)) or "")
            right = color .. "Pick up first|r"
        else
            sub = pickupText(self:Entry(), row.id)
        end
    elseif row.state == "chain" or row.state == "turnin" then
        -- Shown as the step in your log; this says where it goes.
        sub = self:LeadsText(goalsOf(row), row.step)
        right = color .. (row.state == "turnin" and "Turn in" or "In your log") .. "|r"
    elseif row.state == "collect" then
        -- Never picked up (hand fix turn_in_only: the Scourgestones): who
        -- takes the items, and how many you have.
        local ends = Q.Catalog:GetEndpoints(row.id, true)
        local who = ends and (Q.Catalog:UnpackSE(ends[1])) or nil
        if who == "?" or who == "" then who = nil end
        local again = ((AzerothAtlas.QuestData or EMPTY).Repeatable or EMPTY)[row.id] == true
        sub = "Nothing to pick up: hand the items in to " .. (who or "its giver")
            .. (again and ", as often as you like" or "")
        local n = bagCount(row.id)
        if n then right = color .. n .. " in bags|r" end
    elseif row.leadsTo then
        -- A dungeon quest in your log that's a step of another one's chain.
        sub = self:LeadsText(row.leadsTo, row.id)
    end
    return right, sub
end

-- Section order, journal and tracker alike: gathering, leads to, outside
-- quests, pick up inside, inside quests, [collect inside: journal only],
-- turn in inside, turn in elsewhere, loot want list. A quest whose chain you're partway through shows under
-- "Leads to <dungeon>" as the step in your log, unless that step is handed
-- in inside the dungeon: then under "Turn in inside" (ready) or "Inside"
-- (its work inside too). `outside` / `inside` pick
-- rows by where the work is (DungeonPlan's row.outside) or where it's
-- handed in (row.turnInInside).
-- Quests this character can't get at all (race, class, faction,
-- profession, ...: DungeonPlan's "blocked") aren't listed anywhere; ones
-- that only need a higher level, or reputation, close the gathering list,
-- greyed, for reference (the user, 2026-12-04).
local SECTIONS = {
    { id = "gather", label = "Quests to gather", states = { pickup = 1, level = 1, rep = 1, info = 1 }, levelLast = true,
        match = function(r) return r.pickInside ~= true end },
    -- A step in your log done inside the dungeon goes with the inside
    -- quests or turn-ins instead (Operative Bijou: Turn in inside).
    { id = "leads", label = "Leads to %s", states = { chain = 1, turnin = 1 },
        match = function(r) return not (r.turnInInside or r.workInside) end },
    { id = "outside", label = "Outside %s", states = { packed = 1 }, match = function(r) return r.outside == true end },
    -- Quests picked up in the dungeon get their own section; the ones still
    -- too high (or the reputation) there too, greyed, last (Seal of
    -- Ascension in Lower Blackrock Spire).
    { id = "inside", label = "Pick up inside %s", states = { inside = 1, level = 1, rep = 1 }, levelLast = true,
        match = function(r) return r.state == "inside" or r.pickInside == true end },
    { id = "held", label = "Inside %s", states = { packed = 1, chain = 1 },
        match = function(r) if r.state == "chain" then return r.workInside == true end return r.outside ~= true end },
    -- Never picked up: collect the items in there and hand them in (hand
    -- fix turn_in_only: the Scourgestones; the user, 2026-12-07: "this is
    -- not a quest you pick up, you just collect the items and turn them in").
    { id = "collect", label = "Collect inside %s", states = { collect = 1 } },
    -- Turn-ins inside the dungeon get their own section, so they aren't missed.
    { id = "turninside", label = "Turn in inside %s", states = { ready = 1, turnin = 1 }, match = function(r) return r.turnInInside == true end },
    { id = "turnin", label = "Turn in elsewhere", states = { ready = 1 }, match = function(r) return r.turnInInside ~= true end },
    { id = "wanted", label = "Wanted loot", wanted = true },
    { id = "done", label = "Done", states = { done = 1 } },
}

-- Why a quest isn't available, in words.
local PROFESSION = { [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy", [182] = "Herbalism",
    [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting", [393] = "Skinning",
    [129] = "First Aid", [185] = "Cooking", [356] = "Fishing", [755] = "Jewelcrafting" }
local function factionName(id)
    id = tonumber(id)
    if not id then return "a faction" end
    if C_Reputation and C_Reputation.GetFactionDataByID then
        local ok, d = pcall(C_Reputation.GetFactionDataByID, id)
        if ok and type(d) == "table" and d.name then return d.name end
    end
    if GetFactionInfoByID then
        local ok, name = pcall(GetFactionInfoByID, id)
        if ok and type(name) == "string" then return name end
    end
    return "faction " .. id
end
DJ.FactionName = factionName

-- Reputation standings by the value each starts at, as the game counts them.
local STANDINGS = { { -42000, "Hated" }, { -6000, "Hostile" }, { -3000, "Unfriendly" }, { 0, "Neutral" },
    { 3000, "Friendly" }, { 9000, "Honored" }, { 21000, "Revered" }, { 42000, "Exalted" } }

-- A standing value in words: "Friendly"; with into, how far into it,
-- "Neutral 1200/3000". The game's own (translated) names when it has them.
function DJ:StandingText(value, into)
    value = tonumber(value) or 0
    local i = 1
    for k, st in ipairs(STANDINGS) do if value >= st[1] then i = k end end
    local name = _G["FACTION_STANDING_LABEL" .. i] or STANDINGS[i][2]
    local from = STANDINGS[i][1]
    local to = STANDINGS[i + 1] and STANDINGS[i + 1][1] or 43000
    if into or value ~= from then return ("%s %d/%d"):format(name, value - from, to - from) end
    return name
end

-- What a greyed quest is waiting for, for the end of its title: "needs
-- level 58", "needs Friendly with Thorium Brotherhood" (" and level 60"
-- when that's missing too). nil for any other row.
function DJ:NeedText(row)
    if row.state == "level" then return "needs level " .. tostring(row.detail or "?") end
    if row.state ~= "rep" then return nil end
    local d = type(row.detail) == "table" and row.detail or EMPTY
    local text = ("needs %s with %s"):format(d.need and self:StandingText(d.need) or "more reputation", factionName(d.faction))
    if d.level then text = text .. (" and level %d"):format(d.level) end
    return text
end

-- A chain-start card's own need, in its title: the step's (The Matron
-- Protectorate: level 57), or nothing when it's open already.
function DJ:StepNeedText(row)
    if not (row.startCard and row.step and row.step ~= row.id) then return self:NeedText(row) end
    if row.stepState ~= "level" and row.stepState ~= "rep" then return nil end
    return self:NeedText({ state = row.stepState, detail = row.stepDetail })
end

-- Where you stand with a "rep" quest's faction (detail = { faction, need,
-- level }): "You're Neutral 1200/3000 with Thorium Brotherhood".
function DJ:RepText(d)
    d = type(d) == "table" and d or EMPTY
    local have = d.faction and Q.Rules and Q.Rules.Standing and Q.Rules:Standing(d.faction)
    if not have then return ("You haven't met %s yet"):format(factionName(d.faction)) end
    return ("You're %s with %s"):format(self:StandingText(have, true), factionName(d.faction))
end

function DJ:WhyText(why)
    if why == nil or why == "" then
        return "The game doesn't offer it to you yet, and no reason is known."
    end
    why = tostring(why)
    local function qn(id) return "\"" .. questName(tonumber(id)) .. "\"" end
    local id = why:match("^needs quest (%d+)")
    if id then return "Needs " .. qn(id) .. " done first." end
    id = why:match("^exclusive with quest (%d+)")
    if id then return "You took " .. qn(id) .. ", which rules this one out." end
    id = why:match("^part of quest (%d+)")
    if id then return "Only while " .. qn(id) .. " is in your log." end
    id = why:match("^follow%-up (%d+) already taken")
    if id then return "Already past it: " .. qn(id) .. " comes after it." end
    id = why:match("^leads to quest (%d+), already taken")
    if id then return "Already past it: you have " .. qn(id) .. "." end
    local lv = why:match("^needs level (%d+)")
    if lv then return "Needs level " .. lv .. "." end
    lv = why:match("^only up to level (%d+)")
    if lv then return "Only offered up to level " .. lv .. "." end
    if why == "wrong race" then return "Not offered to your race." end
    local prof = why:match("^needs profession (%d+)")
    if prof then return "Needs " .. (PROFESSION[tonumber(prof)] or "a profession") .. "." end
    local fac = why:match("^needs reputation with (%d+)")
    if fac then return "Needs more reputation with " .. factionName(fac) .. "." end
    fac = why:match("^too much reputation with (%d+)")
    if fac then return "Your reputation with " .. factionName(fac) .. " is past it." end
    local item = why:match("^needs item (%d+)")
    if item then
        item = tonumber(item)
        local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(item))
            or (GetItemInfo and (GetItemInfo(item)))
        return "Needs " .. (name and ("the " .. name) or "an item you don't have") .. " in your bags or bank."
    end
    if why == "needs a spell" then return "Needs a spell or form you don't have." end
    if why == "ruled out by a spell" then return "Something you know rules it out." end
    if why == "not eligible" then return "Not for your class, race or faction." end
    if why == "not offered" then return "Not offered on WoW Forever." end
    if why == "hidden" then return "Hidden by your quest filters." end
    return why:sub(1, 1):upper() .. why:sub(2)
end

function DJ:IsFolded(id, default)
    local f = settings().folded or {}
    if f[id] == nil then return default and true or false end
    return f[id]
end

function DJ:ToggleFold(id, default)
    local d = settings()
    d.folded = d.folded or {}
    d.folded[id] = not self:IsFolded(id, default)
    self:Render()
end

---------------------------------------------------------------------------------------
-- Tabs
---------------------------------------------------------------------------------------

function DJ:Tab()
    local e = self:Entry()
    local t = settings().djTab or "overview"
    if t == "bosses" then t = "enemies" end
    if e and e.chain and t ~= "overview" and t ~= "quests" then t = "quests" end
    return t
end

function DJ:SetTab(id)
    settings().djTab = id
    if self.Scroll and self.Scroll.SetVerticalScroll then pcall(self.Scroll.SetVerticalScroll, self.Scroll, 0) end
    self:Render()
end

function DJ:LayoutTabs()
    local panel = self.Panel
    if not panel or not self.TabButtons then return end
    local w = panel:GetWidth()
    local tw = math.floor((w - 4 * 3) / #TABS)
    local cur = self:Tab()
    local e = self:Entry()
    local kind = self:Kind()
    for _, b in ipairs(self.KindButtons or EMPTY) do
        local on = b.id == kind
        if b.SetBackdropColor then
            b:SetBackdropColor(on and 0.16 or 0.05, on and 0.14 or 0.05, on and 0.08 or 0.05, 0.95)
            b:SetBackdropBorderColor(on and 0.8 or 0.35, on and 0.65 or 0.35, on and 0.2 or 0.35, 1)
        end
        if on then b.text:SetTextColor(1, 0.82, 0) else b.text:SetTextColor(0.75, 0.75, 0.75) end
    end
    for i, b in ipairs(self.TabButtons) do
        b:SetWidth(tw)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", panel, "TOPLEFT", (i - 1) * (tw + 3), -HEADER_H)
        local on = b.id == cur
        local usable = not (e and e.chain) or b.id == "overview" or b.id == "quests"
        if b.SetBackdropColor then
            b:SetBackdropColor(on and 0.16 or 0.05, on and 0.14 or 0.05, on and 0.08 or 0.05, 0.95)
            b:SetBackdropBorderColor(on and 0.8 or 0.35, on and 0.65 or 0.35, on and 0.2 or 0.35, 1)
        end
        if on then b.text:SetTextColor(1, 0.82, 0)
        elseif usable then b.text:SetTextColor(0.75, 0.75, 0.75)
        else b.text:SetTextColor(0.35, 0.35, 0.35) end
        b:SetEnabled(usable)
    end
    -- The Loot tab's filters under the tabs; the list below them.
    local lootTab = cur == "loot"
    self.FilterBar:SetShown(lootTab)
    local top = HEADER_H + TABS_H + 4 + (lootTab and FILTER_H or 0)
    self.Scroll:ClearAllPoints()
    self.Scroll:SetPoint("TOPLEFT", 0, -top)
    self.Scroll:SetPoint("BOTTOMRIGHT", -SCROLLBAR_W, 4)
    if lootTab then
        local s = settings()
        for _, c in ipairs(self.FilterChips) do
            local on = (c.id == "blue" and s.lootBlue) or (c.id ~= "blue" and (s.lootFilter or "all") == c.id)
            c.text:SetTextColor(on and 1 or 0.6, on and 0.82 or 0.6, on and 0 or 0.6)
            if c.SetBackdropBorderColor then
                c:SetBackdropBorderColor(on and 0.8 or 0.3, on and 0.65 or 0.3, on and 0.2 or 0.3, 1)
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- Render
---------------------------------------------------------------------------------------

local CARD_BG = { 0.08, 0.07, 0.05, 0.55 }
local BOSS_BG = { 0.12, 0.09, 0.05, 0.75 }
local DOWN_BG = { 0.06, 0.06, 0.06, 0.6 }

function DJ:Render()
    local panel = self.Panel
    if not panel or not panel:IsShown() then return end
    local Plan, Focus = Q.DungeonPlan, Q.DungeonFocus
    local Catalog = Q.Catalog
    local width = panel:GetWidth() - SCROLLBAR_W - 4
    self.Child:SetWidth(width)
    if Q.List and Q.List.Win then Q.List.Win:SetTitle("Dungeon Journal") end
    local e = self:Entry()
    self:LayoutTabs()
    if not e or not (Catalog and Catalog.Ready) then
        self.DungeonBtn:SetText("Loading...")
        for _, r in ipairs(self.Rows) do r:Hide() end
        return
    end
    self.DungeonBtn:SetText(self:DungeonLabel(e) .. " |cffa0a0a0v|r")
    local plan = Plan:Evaluate(e)
    local focused = Focus:Dungeon() == e.id and Focus:Mode() == "dungeon"
    self.TrackBtn:SetText(focused and "Stop tracking" or "Track on tracker")
    self.ReadyCheck:SetChecked(Focus:IsManualReady(e.id))
    -- LFG Forever's button only with the addon; Find group to its left.
    local hasLFGF = DJ.LFGForever() ~= nil and Q.Core:Opt("DJLFGForeverButton") ~= false
    self.LFGForeverBtn:SetShown(hasLFGF)
    self.FindGroupBtn:SetShown(Q.Core:Opt("DJFindGroupButton") ~= false)
    self.FindGroupBtn:ClearAllPoints()
    if hasLFGF then
        self.FindGroupBtn:SetPoint("RIGHT", self.LFGForeverBtn, "LEFT", -4, 0)
    else
        self.FindGroupBtn:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -SCROLLBAR_W, -(TOP + 22))
    end
    local c = plan.counts
    local gatherLeft = plan.gatherLeft or 0
    if e.chain then
        self.Summary:SetText(("|cffffd100Quest chain|r  |cffa0a0a0%d steps - %d done%s|r"):format(
            #((e.data and e.data.quests) or EMPTY), c.done or 0, e.parent and (" - for " .. e.parent) or ""))
    elseif e.raid and (plan.total or 0) == 0 then
        self.Summary:SetText(("|cffffd100Raid|r  |cffa0a0a0%d players - %d bosses - no quests known|r"):format(
            e.size or 0, #Q.DungeonIndex:Bosses(e)))
    else
        -- Out of the quests listed: the ones you can't get aren't.
        self.Summary:SetText(("%s  |cffa0a0a0%d of %d in your log - %d to gather%s|r"):format(
            PHASE_TEXT[plan.phase] or plan.phase, plan.held, plan.total - (c.blocked or 0), gatherLeft,
            (plan.later or 0) > 0 and (" - %d later"):format(plan.later) or ""))
    end

    -- The page.
    local ctx = self:NewCtx(self, e, plan, width)

    local tab = self:Tab()
    local page = self["Page_" .. tab] or self.Page_overview
    local ok, err = pcall(page, self, ctx)
    if not ok then
        ctx.note("|cffff6060Couldn't draw this page:|r " .. tostring(err))
        if Q.Core.log then Q.Core.log:error("Dungeon Journal %s: %s", tab, tostring(err)) end
    end

    for n = ctx.used + 1, #self.Rows do self.Rows[n]:Hide() end
    self.Child:SetHeight(math.max(ctx.y, 1))
    if self.RunFrm then self:RenderRunPanel() end
end

-- The journal's way of laying out rows, for any frame (`host` has Rows,
-- Child and AcquireRow: DJ.RowHost).
function DJ.RowHost(child)
    return { Rows = {}, Child = child, AcquireRow = DJ.AcquireRow }
end

function DJ:NewCtx(host, e, plan, width)
    local ctx = { e = e, plan = plan, width = width, used = 0, y = 2 }
    function ctx.add(fields, o)
        ctx.used = ctx.used + 1
        local row = host:AcquireRow(ctx.used)
        for k, v in pairs(fields) do row[k] = v end
        ctx.y = ctx.y + place(row, ctx.y, width, o) + (o.gap or 1)
        return row
    end
    function ctx.header(id, label, count, default)
        local folded = self:IsFolded(id, default)
        local row = ctx.add({ kind = "section", section = id, sectionDefault = default }, {
            font = GameFontNormal, text = ("|cffa0a0a0%s|r %s"):format(folded and "+" or "-", label),
            right = count and ("|cffa0a0a0" .. count .. "|r") or nil, edge = { 0.8, 0.65, 0.2 },
            bg = { 0.2, 0.15, 0.05, 0.35 }, gap = 3 })
        row.text:SetTextColor(1, 0.82, 0)
        return folded
    end
    function ctx.note(text, indent)
        local row = ctx.add({ kind = "note" }, { indent = indent or 6, font = GameFontHighlightSmall, text = text })
        row.text:SetTextColor(0.7, 0.7, 0.7)
        return row
    end
    function ctx.gap(n) ctx.y = ctx.y + (n or 6) end
    return ctx
end

-- Text in grey: its own colours taken off (icons stay).
local function greyText(text)
    local plain = tostring(text):gsub("|c%x%x%x%x%x%x%x%x", "")
    plain = plain:gsub("|r", "")
    return "|cff7f7f7f" .. plain .. "|r"
end

-- The plan's row for a quest, or one made up for a quest only FDJ's chain
-- pages know (no row in our quest data: the Mallet of Zul'Farrak).
local function rowFor(plan, id)
    for _, r in ipairs(plan.quests) do if r.id == id then return r end end
    local done = id > 0 and Q.Api:IsFlaggedCompleted(id)
    return { id = id, state = done and "done" or "info" }
end

-- One quest: compact (title, state, one line under it) or full (objective,
-- where, rewards, notes, chain steps).
function DJ:QuestCard(ctx, r, full, indent)
    local Catalog, Index = Q.Catalog, Q.DungeonIndex
    -- Partway through its chain: the card is the step in your log.
    -- Not started, its card the quest its chain starts with (hand fix
    -- journal_start, the Chromatic armour only): that quest.
    local shown = r.id
    if r.step and r.step ~= r.id and (r.state == "chain" or r.state == "turnin" or (r.startCard
        and (r.state == "pickup" or r.state == "inside" or r.state == "level" or r.state == "rep"))) then
        shown = r.step
    end
    local h = Catalog:GetHeader(shown)
    local info = Index:QuestInfo(shown)
    local name = questName(shown)
    local level = (h and h.level and h.level > 0 and h.level) or (info and info.level) or nil
    local title = h and Q.Pins:ColoredTitle(h.level, h.name, shown) or ("|cffffd100" .. name .. "|r")
    if level and not h then title = title .. (" |cffa0a0a0(%d)|r"):format(level) end
    local right, sub = self:StateText(r)
    if r.state == "info" then right = info and info.noPickUp and "|cffa0a0a0No quest to pick up|r" or "" end
    -- Handed in inside the dungeon: say so, and where. A step of the chain
    -- (Operative Bijou) keeps what it leads to, as under Leads to.
    if r.turnInInside then
        -- (Still to finish, it's "In your log": Urok Doomhowl, the user,
        -- 2026-12-04: "the quest isnt done at my state i still need to
        -- collect the mojo".)
        if r.state == "ready" or r.state == "turnin" then right = "|cff66b3ffTurn in inside|r" end
        local note = Catalog:TurnInNote(shown)
        local ends = Catalog:GetEndpoints(shown, true)
        local who = ends and (Catalog:UnpackSE(ends[1])) or nil
        if who == "?" or who == "" then who = nil end
        local at = note or (who and ("at " .. who)) or ("inside " .. ((self:Entry() or {}).name or "the dungeon"))
        sub = (sub and (shown ~= r.id or r.leadsTo)) and (at .. " - " .. sub) or at
    end
    -- (zone - subzone) of its giver (or its chain's first giver), and the
    -- step's dungeon chain icons and (part #/#), as the Quest Journal shows.
    local extras = Q.List and Q.List.TitleExtras
    if r.state == "pickup" or r.state == "level" or r.state == "rep" or r.state == "blocked" then
        local step = r.step or r.id
        if extras then title = title .. extras(step, Q.State:GetQuest(step)) end
        local where = Index:WhereText(step)
        if where then title = title .. " |cff909090(" .. where .. ")|r" end
        -- Greyed: what it's waiting for, in the title (the user, 2026-12-04);
        -- a chain's first quest, its own, or, open already, what the
        -- dungeon quest needs ("- needs level 57 for Menethil's Gift").
        local need = self:StepNeedText(r)
        if not need and r.startCard and shown ~= r.id and self:NeedText(r) then
            need = self:NeedText(r) .. " for " .. self:GoalsText(goalsOf(r))
        end
        if need then title = title .. " - " .. need end
    elseif (r.state == "ready" and not r.turnInInside and not r.leadsTo) or r.state == "collect" then
        -- (zone - subzone) where it's handed in.
        local where = Index.QuestPlaceText and Index:QuestPlaceText(shown)
        if where then title = title .. " |cff909090(" .. where .. ")|r" end
    elseif r.state == "chain" or r.state == "turnin" or r.leadsTo then
        -- "Leads to <dungeon>": where the step in your log takes you.
        if extras then title = title .. extras(shown, Q.State:GetQuest(shown)) end
        local where = Index.QuestPlaceText and Index:QuestPlaceText(shown)
        if where then title = title .. " |cff909090(" .. where .. ")|r" end
    end
    if r.state == "done" then
        title = TICK_TAG .. " |cff909090" .. name .. "|r"
        sub = nil
        full = false
    end
    -- Folded by default, one line; "+" / "-" opens and closes it.
    local foldKey
    if full then
        foldKey = "card:" .. tostring(r.id)
        local isFolded = self:IsFolded(foldKey, Q.Core:Opt("DJCardsFolded") ~= false)
        if ctx.cardKeys then
            ctx.cardKeys[#ctx.cardKeys + 1] = foldKey
            if not isFolded then ctx.anyCardOpen = true end
        end
        if isFolded then
            full = false
            -- (A reputation one keeps its line, your standing; a card for
            -- the quest its chain starts with, who gives it and what it
            -- leads to.)
            local starts = r.startCard and shown ~= r.id and r.state ~= "chain" and r.state ~= "turnin"
            if r.state ~= "rep" and not starts then sub = nil end
            title = "|cffa0a0a0+|r " .. title
        else
            title = "|cffa0a0a0-|r " .. title
        end
    end
    local lines = { title }
    -- A step of this dungeon's chain done in another dungeon (Egg Freezing and
    -- Egg Collection, in Upper Blackrock Spire, on Scholomance's line): said
    -- under its title, as on the tracker (the user, 2026-12-07: "have a flag
    -- in the journal and tracker saying that this step happens in uppers").
    -- Not on that dungeon's own journal.
    local Panel = Q.DungeonPanel
    local stepId = (r.state == "pickup" and r.step) or shown
    local elsewhere = r.state ~= "done" and Panel and Panel.ElsewhereNote and Panel.ElsewhereNote(stepId, ctx.plan)
    if elsewhere then lines[#lines + 1] = "|cffff8040" .. elsewhere .. "|r" end
    if sub then lines[#lines + 1] = "|cffb0b0b0" .. sub .. "|r" end
    if full and info then
        if info.warning then lines[#lines + 1] = "|cffff5050" .. info.warning .. "|r" end
        if info.objective then lines[#lines + 1] = "|cffe0e0e0" .. info.objective .. "|r" end
        if info.pickup and not sub then lines[#lines + 1] = "|cff80c080Pick up:|r |cffc0c0c0" .. info.pickup .. "|r" end
        if info.turnin then lines[#lines + 1] = "|cff80c080Turn in:|r |cffc0c0c0" .. info.turnin .. "|r" end
        local reward = info.rewardSummary and info.rewardSummary:gsub("\n", " - ") or nil
        if reward and reward ~= "" then lines[#lines + 1] = "|cffffd100Rewards:|r |cffc0c0c0" .. reward .. "|r" end
        if info.note then
            local note = info.note
            if #note > 220 then note = note:sub(1, 217) .. "..." end
            lines[#lines + 1] = "|cff909090" .. note .. "|r"
        end
    end
    if shown ~= r.id and full then
        -- Its progress, from the log.
        for _, o in ipairs((Q.State:GetQuest(shown) or EMPTY).objectives or EMPTY) do
            if o.text and o.text ~= "" then
                lines[#lines + 1] = (o.finished and "|cff60c060- " or "|cffe0e0e0- ") .. o.text .. "|r"
            end
        end
    end
    -- Too high, or the reputation isn't there yet: greyed, for reference.
    local greyed = r.state == "level" or r.state == "rep"
    if greyed then
        for i, line in ipairs(lines) do lines[i] = greyText(line) end
        right = greyText(right or "")
    end
    local card = ctx.add({ kind = "quest", questID = shown, goal = r.id, step = r.step, state = r.state, info = info,
        cardFold = foldKey }, {
        indent = indent or 0, font = GameFontNormalSmall, text = table.concat(lines, "\n"), right = right,
        bg = full and CARD_BG or nil, edge = full and (greyed and { 0.3, 0.3, 0.3 } or { 0.45, 0.35, 0.15 }) or nil,
        pad = full and 4 or 2,
        gap = full and 2 or 1 })
    if foldKey and card.cardFoldBtn then
        card.cardFoldBtn:ClearAllPoints()
        card.cardFoldBtn:SetPoint("TOPLEFT", card, "TOPLEFT", (indent or 0) + 1, full and -2 or 0)
        card.cardFoldBtn:Show()
    end
    if not full then return end
    -- Reward items, each its own row (hover: the item).
    for _, it in ipairs((info and info.rewards) or EMPTY) do
        local row = ctx.add({ kind = "item", item = { it[1], it[2], nil, it[3] } }, {
            indent = (indent or 0) + 14, icon = 16, font = GameFontHighlightSmall,
            text = qualityHex(it[2]) .. (GetItemInfo and GetItemInfo(it[1]) or it[3]) .. "|r",
            right = info.rewardChoice and "|cff909090choice|r" or nil })
        row.icon:SetTexture(itemIcon(it[1]))
    end
    -- The chain's steps; the ones already done fold into one line. (A
    -- dungeon quest that's a step of another one's chain: that chain; a
    -- card for several: each one's, a step shared once.)
    local targets = r.leadsTo and { r.leadsTo } or goalsOf(r)
    local isTarget = {}
    for _, id in ipairs(targets) do isTarget[id] = true end
    local chain = Index:Chain(targets[1])
    if #chain > 0 and r.state ~= "done" then
        local opts = { implied = {} }
        local doneCount, last = 0, 0
        for i, id in ipairs(chain) do
            if Q.Api:IsFlaggedCompleted(id) or Q.State:IsInLog(id) then last = i end
        end
        for i = 1, last - 1 do opts.implied[chain[i]] = true end
        local steps, listed = {}, {}
        for i, id in ipairs(chain) do
            if Q.Api:IsFlaggedCompleted(id) or opts.implied[id] then doneCount = doneCount + 1
            else steps[#steps + 1] = id; listed[id] = true end
        end
        for n, goal in ipairs(targets) do
            if n > 1 then
                for _, id in ipairs(Index:Chain(goal)) do
                    if not listed[id] and not opts.implied[id] and not Q.Api:IsFlaggedCompleted(id) then
                        steps[#steps + 1] = id; listed[id] = true
                    end
                end
            end
            if shown ~= goal and not listed[goal] then steps[#steps + 1] = goal; listed[goal] = true end
        end
        if doneCount > 0 then
            local drow = ctx.add({ kind = "note" }, { indent = (indent or 0) + 14, font = GameFontHighlightSmall,
                text = ("%s |cff909090%d earlier quest%s of the chain done|r"):format(TICK_TAG, doneCount, doneCount == 1 and "" or "s") })
            drow.text:SetTextColor(0.6, 0.6, 0.6)
        end
        for _, id in ipairs(steps) do
            local done = false
            local inLog = Q.State:IsInLog(id)
            local mark = done and TICK_TAG or (inLog and "|cffffd100>|r" or (id == r.step and "|cff40ff40!|r" or "|cff606060-|r"))
            local text = mark .. " " .. (done and ("|cff909090" .. questName(id) .. "|r") or questName(id))
            local right = inLog and "|cffffd100in your log|r" or (id == r.step and "|cff40ff40next|r" or (isTarget[id] and "|cff80c8ffthe dungeon quest|r" or ""))
            local row = ctx.add({ kind = "step", questID = id }, {
                indent = (indent or 0) + 14, font = GameFontHighlightSmall, text = text, right = right })
            if done then row.text:SetTextColor(0.6, 0.6, 0.6) else row.text:SetTextColor(0.9, 0.9, 0.9) end
        end
    end
    ctx.gap(4)
end

-- The quest sections (to gather / in your log / done).
function DJ:QuestSections(ctx, full, prefix)
    local plan = ctx.plan
    local listed = 0
    for _, sec in ipairs(SECTIONS) do
        local rows, later = {}, {}
        for _, r in ipairs(sec.states and plan.quests or EMPTY) do
            -- (r.dupOf: shown by the dungeon quest in your log it's at.)
            if sec.states[r.state] and (not sec.match or sec.match(r)) and not r.dupOf then
                if sec.levelLast and (r.state == "level" or r.state == "rep") then
                    later[#later + 1] = r
                else
                    rows[#rows + 1] = r
                end
            end
        end
        -- Not yet: last. Too high, the soonest first; then the ones that
        -- need reputation (by the level they also need).
        local at = {}
        for i, r in ipairs(later) do at[r] = i end
        local function laterKey(r)
            if r.state == "level" then return 0, tonumber(r.detail) or 0 end
            return 1, type(r.detail) == "table" and r.detail.level or 0
        end
        table.sort(later, function(a, b)
            local ga, la = laterKey(a)
            local gb, lb = laterKey(b)
            if ga ~= gb then return ga < gb end
            if la ~= lb then return la < lb end
            return at[a] < at[b]
        end)
        for _, r in ipairs(later) do rows[#rows + 1] = r end
        listed = listed + #rows
        if sec.wanted then
            self:WantedSection(ctx, (prefix or "") .. sec.id)
        elseif #rows > 0 then
            local id = (prefix or "") .. sec.id
            local label = sec.label:find("%%s") and sec.label:format(ctx.e.name or "the dungeon") or sec.label
            -- The gathering section folds once Ready (or inside).
            local foldDefault = (sec.id == "done" and full == false) or (sec.id == "gather" and plan.phase ~= "gather")
            if not ctx.header(id .. (sec.id == "gather" and plan.phase ~= "gather" and ":ready" or ""), label, tostring(#rows), foldDefault) then
                for _, r in ipairs(rows) do self:QuestCard(ctx, r, full, 6) end
            end
            ctx.gap(4)
        end
    end
    if #plan.quests == 0 then
        ctx.note("No quests for this dungeon are known for your faction.")
        ctx.gap(4)
    elseif listed == 0 then
        ctx.note("None of this dungeon's quests are open to you (race, class, profession or the like).")
        ctx.gap(4)
    end
end

-- The loot you want from this dungeon, after the quests (the tracker's
-- order too).
function DJ:WantedSection(ctx, id)
    local Wish = Q.DungeonWishlist
    local list = Wish and ctx.e and Wish:List(ctx.e.id) or EMPTY
    if #list == 0 then return end
    if not ctx.header(id, "Wanted loot", tostring(#list)) then
        for _, w in ipairs(list) do
            self:LootCard(ctx, { w.id, w.q, w.slot, w.name }, { compact = true, indent = 6,
                boss = w.from and { name = w.from } or nil, right = w.from and ("|cff909090" .. w.from .. "|r") or nil })
        end
    end
    ctx.gap(4)
end

-- Bosses that a quest you hold (or could hold) needs: [boss name] = quest name.
function DJ:QuestBosses(e, plan)
    local out = {}
    local hints = AzerothAtlas.QuestData and AzerothAtlas.QuestData.DungeonQuestBosses or EMPTY
    for _, r in ipairs(plan.quests) do
        -- (Not one you can't get: race, class, profession, ...)
        if r.state ~= "done" and r.state ~= "blocked" then
            local text = {}
            for _, o in ipairs((Q.State:GetQuest(r.id) or EMPTY).objectives or EMPTY) do text[#text + 1] = o.text or "" end
            local h = hints[r.id]
            if type(h) == "string" then text[#text + 1] = h end
            if type(h) == "table" then for _, s in ipairs(h) do text[#text + 1] = tostring(s) end end
            local info = Q.DungeonIndex:QuestInfo(r.id)
            if info and info.objective then text[#text + 1] = info.objective end
            local all = table.concat(text, " "):lower()
            for _, b in ipairs(Q.DungeonIndex:Bosses(e)) do
                if all ~= "" and all:find(b.name:lower(), 1, true) then out[b.name] = out[b.name] or questName(r.id) end
            end
        end
    end
    return out
end

local function bossLists(e)
    local bosses, rares = {}, {}
    for _, b in ipairs(Q.DungeonIndex:Bosses(e)) do
        if not b.rare then bosses[#bosses + 1] = b end
    end
    -- With the ones the game itself called rare (DungeonRares.lua).
    if Q.DungeonRares then
        for _, b in ipairs(Q.DungeonRares:Known(e)) do rares[#rares + 1] = b end
    else
        for _, b in ipairs(Q.DungeonIndex:Bosses(e)) do if b.rare then rares[#rares + 1] = b end end
    end
    return bosses, rares
end

-- One loot item as a card: icon, name, slot, what your runs saw.
function DJ:LootCard(ctx, it, o)
    o = o or {}
    local stats = self:DropStats()[it[1]]
    local extra = {}
    if o.tag then extra[#extra + 1] = o.tag end
    if o.showForMe and DJ.ForMe(it[3]) then extra[#extra + 1] = "|cff40ff40for you|r" end
    if stats and stats.seen > 0 then extra[#extra + 1] = ("|cffa0a0a0dropped %dx|r"):format(stats.seen) end
    if stats and stats.won > 0 then extra[#extra + 1] = ("|cffffd100you won %d|r"):format(stats.won) end
    local slot = it[3] and it[3] ~= "" and ("|cff909090" .. it[3] .. "|r") or nil
    local second = slot
    if #extra > 0 then second = (slot and (slot .. "  ") or "") .. table.concat(extra, "  ") end
    local text = qualityHex(it[2]) .. itemName(it) .. "|r" .. (o.compact and "" or (second and ("\n" .. second) or ""))
    local rgb = QUALITY_RGB[it[2] or 1] or QUALITY_RGB[1]
    local Wish = Q.DungeonWishlist
    local wanted = Wish and Wish:IsWanted(it[1]) or false
    if wanted then text = "|cffffd100*|r " .. text end
    local row = ctx.add({ kind = "item", item = it, fromBoss = o.boss }, {
        indent = o.indent or 18, icon = o.compact and 16 or 26, font = GameFontHighlightSmall, text = text,
        right = o.right, bg = wanted and { 0.25, 0.2, 0.02, 0.7 } or { rgb[1] * 0.12, rgb[2] * 0.12, rgb[3] * 0.12, 0.6 },
        edge = rgb, pad = o.compact and 1 or 3, check = Wish and (o.noCheck ~= true) and wanted or nil })
    row.wishEntry = ctx.e and ctx.e.id
    row.wishFrom = (o.boss and o.boss.name) or (o.mob and o.mob.name) or nil
    row.icon:SetTexture(itemIcon(it[1]))
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return row
end

-- The checkbox on a loot row: want it / don't.
function DJ:WishClick(row, cb)
    local Wish = Q.DungeonWishlist
    if not (Wish and row.item) then return end
    local it = row.item
    local now = Wish:Toggle({ it[1], it[2], it[3], itemName(it) }, row.wishEntry, row.wishFrom)
    cb:SetChecked(now)
    if now then
        Q.Core.Say("Wanted: %s%s - you'll be told when it drops.", itemName(it), row.wishFrom and (" (" .. row.wishFrom .. ")") or "")
    end
    self:Render()
end

-- A boss as a card: portrait, name, level, tags, description.
function DJ:BossCard(ctx, b, o)
    o = o or {}
    local e, Run, Index = ctx.e, Q.DungeonRun, Q.DungeonIndex
    local downAt, run = Run:BossDownByNames(e.inst, b.aliases, b.name)
    local loot = Index:BossLoot(b)
    local lines = {}
    local title = (downAt and "|cff909090" or "|cffffffff") .. b.name .. "|r"
    if b.rare then title = title .. " |cff8080ffRARE|r" end
    if b.rare and Q.DungeonRares and Q.DungeonRun:IsInside() then
        local st = Q.DungeonRares:State(b)
        if st == "near" then title = title .. " |cff40ff40nearby|r"
        elseif st == "seen" then title = title .. " |cffffd100seen|r" end
    end
    if b.learned then title = title .. " |cff909090(learned)|r" end
    lines[1] = title
    local meta = {}
    if b.level then meta[#meta + 1] = "Level " .. b.level end
    if #loot > 0 then meta[#meta + 1] = #loot .. " items" end
    if downAt and run then meta[#meta + 1] = ("|cff60ff60killed %s in|r"):format(Run.FormatTime(downAt - (run.start or downAt))) end
    if #meta > 0 then lines[#lines + 1] = "|cffa0a0a0" .. table.concat(meta, " - ") .. "|r" end
    -- A group (Sunken Temple's Altar Bosses): which are down.
    local kids = Index:Children(e, b)
    if #kids > 0 and not downAt then
        local cur = Run:Current()
        local down = (cur and Run:IsInside() and cur.inst == e.inst) and Run:ChildrenDown(cur, b.name) or EMPTY
        local names = {}
        for _, c in ipairs(kids) do names[#names + 1] = c.name end
        lines[#lines + 1] = ("|cffa0a0a0%d/%d down|r %s"):format(#down, #kids,
            #down > 0 and ("|cff909090(" .. table.concat(down, ", ") .. ")|r") or ("|cff707070" .. table.concat(names, ", ") .. "|r"))
    end
    if o.quest then lines[#lines + 1] = "|cffffd100Needed for:|r |cffe0e0e0" .. o.quest .. "|r" end
    local _, danger = Index:BossAbilities(b)
    local tags = self:DangerTags(danger)
    if tags then lines[1] = lines[1] .. "  " .. tags end
    if not o.compact then
        local desc = self:BossDescription(b)
        if desc then lines[#lines + 1] = "|cffb0a080" .. desc .. "|r" end
    end
    local right
    if o.compact then
        right = downAt and TICK_TAG or nil
    else
        right = "|cffa0a0a0" .. (self.ClosedBosses[b.name] and "+" or "-") .. "|r"
    end
    local row = ctx.add({ kind = "boss", boss = b, entry = e }, {
        indent = o.indent or 0, icon = o.compact and 22 or 40, font = o.compact and GameFontHighlightSmall or GameFontNormal,
        text = table.concat(lines, "\n"), right = right, bg = downAt and DOWN_BG or BOSS_BG,
        edge = b.rare and { 0.5, 0.5, 1 } or { 0.8, 0.6, 0.2 }, pad = o.compact and 2 or 4, gap = 2 })
    self:SetPortrait(row.icon, e, b)
    if tags then self:Alert(row) end
    if downAt then
        row.icon:SetDesaturated(true)
        row.icon:SetAlpha(0.6)
        row.badge:ClearAllPoints()
        row.badge:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", 3, -3)
        row.badge:Show()
    end
    return row
end

-- "CC Heals Enrages", coloured, or nil.
function DJ:DangerTags(danger)
    local Index = Q.DungeonIndex
    local out = {}
    for _, k in ipairs({ "cc", "heal", "enrage" }) do
        if danger and danger[k] then out[#out + 1] = Index.DANGER_COLOR[k] .. Index.DANGER_LABEL[k] .. "|r" end
    end
    return #out > 0 and table.concat(out, " ") or nil
end

-- The "!" on a dangerous enemy's picture.
function DJ:Alert(row)
    row.alert:ClearAllPoints()
    row.alert:SetPoint("TOPLEFT", row.icon, "TOPLEFT", -2, 3)
    row.alert:Show()
end

-- A sub-section under an enemy that folds by itself ("Abilities", "Loot").
DJ.Folds = {}
function DJ:FoldRow(ctx, key, label, count, default, indent)
    local open = self.Folds[key]
    if open == nil then open = default end
    local row = ctx.add({ kind = "fold", fold = key, sectionDefault = default }, {
        indent = indent or 18, font = GameFontHighlightSmall,
        text = ("|cffa0a0a0%s|r |cffd0b060%s|r |cff808080(%d)|r"):format(open and "-" or "+", label, count) })
    row.text:SetTextColor(0.85, 0.7, 0.35)
    return open
end

-- An ability row: name, what makes it dangerous, what it does.
function DJ:AbilityRow(ctx, s, indent)
    local Index = Q.DungeonIndex
    local tag = s.tag and (" " .. Index.DANGER_COLOR[s.tag] .. "[" .. Index.DANGER_LABEL[s.tag] .. "]|r") or ""
    local name = (s.tag and Index.DANGER_COLOR[s.tag] or "|cffffffff") .. s.name .. "|r" .. tag
    local text = name .. (s.text and ("\n|cffa0a0a0" .. s.text .. "|r") or "")
    local row = ctx.add({ kind = "spell", spell = s }, { indent = indent or 26, icon = 16, font = GameFontHighlightSmall, text = text, pad = 1 })
    local icon = (C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(s.id))
        or (GetSpellTexture and GetSpellTexture(s.id)) or QMARK
    row.icon:SetTexture(icon)
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    return row
end

-- A trash mob's card.
function DJ:MobCard(ctx, m)
    local lines = {}
    local title = "|cffffffff" .. m.name .. "|r"
    if m.elite then title = title .. " |cffffd100Elite|r" end
    if m.rare then title = title .. " |cff8080ffRare|r" end
    local tags = self:DangerTags(m.danger)
    if tags then title = title .. "  " .. tags end
    lines[1] = title
    local meta = {}
    if m.min then meta[#meta + 1] = (m.max and m.max ~= m.min) and ("Level %d-%d"):format(m.min, m.max) or ("Level " .. m.min) end
    if m.spawns then meta[#meta + 1] = m.spawns .. (m.spawns == 1 and " spawn" or " spawns") end
    if m.killed then meta[#meta + 1] = ("you killed %d"):format(m.killed) end
    if m.learned then meta[#meta + 1] = "seen in your runs" end
    if #meta > 0 then lines[#lines + 1] = "|cffa0a0a0" .. table.concat(meta, " - ") .. "|r" end
    if #m.abilities > 0 then
        local names = {}
        local Index = Q.DungeonIndex
        for _, s in ipairs(m.abilities) do
            names[#names + 1] = (s.tag and Index.DANGER_COLOR[s.tag] or "|cffd0d0d0") .. s.name .. "|r"
        end
        lines[#lines + 1] = table.concat(names, ", ")
    end
    local row = ctx.add({ kind = "mob", mob = m, entry = ctx.e }, { indent = 6, icon = 30, font = GameFontHighlightSmall,
        text = table.concat(lines, "\n"), bg = CARD_BG, edge = tags and { 1, 0.3, 0.1 } or { 0.45, 0.35, 0.15 }, pad = 3, gap = 1 })
    local drawn = false
    if m.display and SetPortraitTextureFromCreatureDisplayID then
        drawn = pcall(SetPortraitTextureFromCreatureDisplayID, row.icon, m.display)
    end
    if not drawn then row.icon:SetTexture(SKULL) end
    if tags then self:Alert(row) end
    return row
end

-- Overview: everything at once, short.
function DJ:Page_overview(ctx)
    local e, plan = ctx.e, ctx.plan
    local info = e.data or EMPTY
    if info.description or info.location then
        local text = (info.location and ("|cffffd100" .. info.location .. "|r\n") or "") ..
            (info.description and ("|cffc0b090" .. info.description .. "|r") or "")
        ctx.add({ kind = "note" }, { font = GameFontHighlightSmall, text = text, bg = CARD_BG, pad = 4, gap = 6 })
    end
    if e.chain then return self:Page_quests(ctx) end
    if e.raid then self:RaidCard(ctx, e) else self:KeysCard(ctx, e) end

    -- Quests (to gather and in the log; done ones counted).
    self:QuestSections(ctx, false, "o_")

    -- Bosses
    local bosses, rares = bossLists(e)
    local needs = self:QuestBosses(e, plan)
    if #bosses + #rares > 0 then
        if not ctx.header("o_bosses", "Bosses", tostring(#bosses) .. (#rares > 0 and (" + " .. #rares .. " rare") or "")) then
            for _, b in ipairs(bosses) do self:BossCard(ctx, b, { compact = true, indent = 6, quest = needs[b.name] }) end
            for _, b in ipairs(rares) do self:BossCard(ctx, b, { compact = true, indent = 6, quest = needs[b.name] }) end
        end
        ctx.gap(4)
    end

    -- The trash to watch out for.
    local bad = {}
    for _, m in ipairs(Q.DungeonIndex:Trash(e)) do
        if next(m.danger) then bad[#bad + 1] = m end
    end
    if #bad > 0 then
        local names = {}
        for i, m in ipairs(bad) do
            if i > 6 then names[#names + 1] = ("+%d more"):format(#bad - 6) break end
            names[#names + 1] = m.name .. " " .. (self:DangerTags(m.danger) or "")
        end
        local row = ctx.add({ kind = "goto", ["goto"] = "enemies" }, { font = GameFontHighlightSmall, icon = 16,
            text = "|cffff6020Dangerous trash:|r " .. table.concat(names, ", ") .. "  |cff80c8ffEnemies tab >|r",
            bg = CARD_BG, edge = { 1, 0.3, 0.1 }, pad = 3, gap = 6 })
        row.icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")
        row.text:SetTextColor(0.9, 0.9, 0.9)
    end

    -- The best loot: rare and better, from the bosses.
    local best, total = {}, 0
    for _, list in ipairs({ bosses, rares }) do
        for _, b in ipairs(list) do
            for _, it in ipairs(Q.DungeonIndex:BossLoot(b)) do
                total = total + 1
                if (it[2] or 1) >= 3 then best[#best + 1] = { it = it, boss = b } end
            end
        end
    end
    table.sort(best, function(a, b)
        if (a.it[2] or 1) ~= (b.it[2] or 1) then return (a.it[2] or 1) > (b.it[2] or 1) end
        return false
    end)
    if total > 0 then
        if not ctx.header("o_loot", "Best loot", tostring(#best) .. " of " .. total) then
            for i, x in ipairs(best) do
                if i > 12 then break end
                self:LootCard(ctx, x.it, { compact = true, indent = 6, boss = x.boss,
                    right = "|cff909090" .. x.boss.name .. "|r" })
            end
            local more = ctx.add({ kind = "goto", ["goto"] = "loot" }, { indent = 6, font = GameFontHighlightSmall,
                text = ("|cff80c8ffAll %d items: the Loot tab >|r"):format(total) })
            more.text:SetTextColor(0.5, 0.78, 1)
        end
        ctx.gap(4)
    end

    -- Runs, one line.
    local runs = self:RunsOf(e)
    if #runs > 0 then
        local best, sum = nil, 0
        for _, r in ipairs(runs) do
            local t = Q.DungeonRun:Elapsed(r)
            sum = sum + t
            if r.finish and (not best or t < best) then best = t end
        end
        local row = ctx.add({ kind = "goto", ["goto"] = "runs" }, { font = GameFontHighlightSmall,
            text = ("|cffffd100Your runs:|r %d%s  |cff80c8ffRuns tab >|r"):format(#runs,
                best and (" - best " .. Q.DungeonRun.FormatTime(best)) or ""), bg = CARD_BG, pad = 4 })
        row.text:SetTextColor(0.9, 0.9, 0.9)
    end
end

-- A raid's size, its ways in (click: a waypoint) and the quest chain that
-- lets you in (click: that page).
function DJ:RaidCard(ctx, e)
    local info = e.data or EMPTY
    local lo, hi = Q.DungeonIndex:Levels(e)
    local row = ctx.add({ kind = "note" }, { font = GameFontHighlightSmall, bg = CARD_BG, pad = 4, gap = 2,
        text = ("|cffffd100Raid|r  %d players, level %s"):format(e.size or 0, lo == hi and tostring(lo) or (lo .. "-" .. hi)) })
    row.text:SetTextColor(0.9, 0.9, 0.9)
    local ways = info.entrances or EMPTY
    if #ways > 0 then
        ctx.add({ kind = "note" }, { font = GameFontNormalSmall, indent = 4, gap = 1,
            text = (#ways > 1) and ("Ways in (%d)"):format(#ways) or "Way in" })
        for _, w in ipairs(ways) do
            if w[1] then
                local place = Q.DungeonIndex.PlaceName(w[1], w[2], w[3]) or "?"
                local r = ctx.add({ kind = "waypoint", map = w[1], x = w[2], y = w[3], title = e.name .. " entrance" }, {
                    font = GameFontHighlightSmall, indent = 10, gap = 1,
                    text = ("|cff80c8ff%s %.1f, %.1f|r  |cffa0a0a0%s|r"):format(place, w[2], w[3], w[4] or "") })
                r.text:SetTextColor(0.9, 0.9, 0.9)
            else
                local r = ctx.add({ kind = "note" }, { font = GameFontHighlightSmall, indent = 10, gap = 1,
                    text = "|cffa0a0a0" .. (w.where or w.dungeon or "") .. "|r" })
                r.text:SetTextColor(0.9, 0.9, 0.9)
            end
        end
    end
    local chain = info.attunement and Q.DungeonIndex:Get(info.attunement)
    if chain then
        ctx.add({ kind = "page", page = chain.id }, { font = GameFontHighlightSmall, indent = 4, gap = 1,
            text = ("|cffffd100Attunement:|r |cff80c8ff%s >|r"):format(chain.name) })
    end
    ctx.gap(6)
end

-- The dungeon's key and attunement pages (Key to Scholomance, Seal of
-- Ascension, Shadowforge Key, ...; 2026-12-10). Click: that page.
function DJ:KeysCard(ctx, e)
    local pages = Q.DungeonIndex:PagesFor(e)
    if #pages == 0 then return end
    ctx.add({ kind = "note" }, { font = GameFontNormalSmall, gap = 1, text = "|cffffd100Keys and attunements|r" })
    for _, c in ipairs(pages) do
        local for_ = (c.parent and c.parent ~= e.fdj and c.parent ~= e.base and c.parent ~= e.name)
            and (" |cffa0a0a0(for " .. c.parent .. ")|r") or ""
        ctx.add({ kind = "page", page = c.id }, { font = GameFontHighlightSmall, indent = 4, gap = 1,
            text = ("|cff80c8ff%s >|r%s"):format(c.name, for_) })
    end
    ctx.gap(6)
end

-- Quests: full cards. A chain page: its quests in its own order. One
-- switch folds every quest card on the page; a folded card is its title
-- and, on the right, its state.
local FOLD_ALL_TEXT = { [true] = "|cffa0a0a0-|r Collapse all quests", [false] = "|cffa0a0a0+|r Expand all quests" }

function DJ:Page_quests(ctx)
    local e, plan = ctx.e, ctx.plan
    ctx.cardKeys, ctx.anyCardOpen = {}, false
    local switch = ctx.add({ kind = "foldall" }, { font = GameFontHighlightSmall, indent = 4, gap = 4,
        text = FOLD_ALL_TEXT[true] })
    if e.chain then
        for _, q in ipairs((e.data and e.data.quests) or EMPTY) do
            local _, class = UnitClass("player")
            local f = q.faction
            local side = UnitFactionGroup and UnitFactionGroup("player")
            if not (f and side and f ~= side) and not (q.classOnly and class and not q.classOnly:upper():find(class, 1, true)) then
                self:QuestCard(ctx, rowFor(plan, q.id), true, 0)
            end
        end
    else
        self:QuestSections(ctx, true, "q_")
    end
    -- Collapse while any card is open; else Expand. Cards in a folded
    -- section count too, once they've been drawn.
    switch.cardKeys, switch.collapse = ctx.cardKeys, ctx.anyCardOpen
    if #ctx.cardKeys == 0 then
        switch.text:SetText("|cff707070- Collapse all quests|r")
    else
        switch.text:SetText(FOLD_ALL_TEXT[ctx.anyCardOpen])
    end
    ctx.cardKeys = nil
end

-- Folds (or opens) every quest card of the last Quests page.
function DJ:FoldAllCards(keys, fold)
    local d = settings()
    d.folded = d.folded or {}
    for _, k in ipairs(keys or EMPTY) do d.folded[k] = fold and true or false end
    self:Render()
end

-- Enemies: the bosses (abilities and loot, each folding by itself), the
-- rares, then the trash with their abilities and drops.
function DJ:Page_enemies(ctx)
    local e, plan = ctx.e, ctx.plan
    local Index = Q.DungeonIndex
    local bosses, rares = bossLists(e)
    local needs = self:QuestBosses(e, plan)
    local function list(id, label, bs)
        if #bs == 0 then return end
        if not ctx.header(id, label, tostring(#bs)) then
            for _, b in ipairs(bs) do
                self:BossCard(ctx, b, { quest = needs[b.name] })
                if not self.ClosedBosses[b.name] then
                    local abil = Index:BossAbilities(b)
                    if #abil > 0 and self:FoldRow(ctx, "a:" .. b.name, "Abilities", #abil, true) then
                        for _, sp in ipairs(abil) do self:AbilityRow(ctx, sp) end
                    end
                    local loot = Index:BossLoot(b)
                    if #loot > 0 and self:FoldRow(ctx, "l:" .. b.name, "Loot", #loot, true) then
                        local shared = {}
                        for _, it in ipairs(b.shared or EMPTY) do shared[it[1]] = true end
                        local probable = {}
                        for _, it in ipairs(b.probable or EMPTY) do probable[it[1]] = true end
                        for _, it in ipairs(loot) do
                            local tag = (shared[it[1]] and "|cffffd100shared, low %|r") or (probable[it[1]] and "|cffffd100probable|r") or nil
                            self:LootCard(ctx, it, { boss = b, tag = tag, showForMe = true, indent = 26 })
                        end
                    end
                end
                ctx.gap(6)
            end
        end
        ctx.gap(4)
    end
    list("b_bosses", "Bosses", bosses)
    list("b_rares", "Rares", rares)
    -- Trash.
    local trash = Index:Trash(e)
    if #trash > 0 then
        local bad = 0
        for _, m in ipairs(trash) do if next(m.danger) then bad = bad + 1 end end
        if not ctx.header("b_trash", "Trash", ("%d%s"):format(#trash, bad > 0 and (" - |cffff6020" .. bad .. " dangerous|r") or "")) then
            for _, m in ipairs(trash) do
                self:MobCard(ctx, m)
                local key = "m:" .. tostring(m.npc or m.name)
                if #m.abilities > 0 and self:FoldRow(ctx, "a" .. key, "Abilities", #m.abilities, false) then
                    for _, sp in ipairs(m.abilities) do self:AbilityRow(ctx, sp) end
                end
                if #m.loot > 0 and self:FoldRow(ctx, "l" .. key, "Loot", #m.loot, false) then
                    for _, it in ipairs(m.loot) do
                        local tag = it.quest and "|cffffd100quest item|r" or nil
                        self:LootCard(ctx, it, { tag = tag, showForMe = true, indent = 26, compact = true, mob = m,
                            right = it.chance and ("|cffa0a0a0%s%%|r"):format(it.chance) or nil })
                    end
                end
                ctx.gap(3)
            end
        end
        ctx.gap(4)
    elseif e.inst and e.inst > 2000 then
        ctx.note(("One of Forever's own %s: its trash shows here once your runs have met it."):format(
            e.raid and "raids" or "dungeons"))
    end
    if #bosses + #rares + #trash == 0 then ctx.note("No enemies known for this dungeon.") end
end

-- Loot: every item, by boss, filtered.
function DJ:Page_loot(ctx)
    local e = ctx.e
    local Index = Q.DungeonIndex
    local bosses, rares = bossLists(e)
    local groups = {}
    for _, b in ipairs(bosses) do groups[#groups + 1] = { boss = b } end
    for _, b in ipairs(rares) do groups[#groups + 1] = { boss = b } end
    local trash = Index:TrashLoot(e)
    if trash then groups[#groups + 1] = { boss = trash, trash = true } end
    -- What the trash mobs themselves drop (DungeonMobData.lua).
    local mobItems, seenItem = {}, {}
    for _, m in ipairs(Index:Trash(e)) do
        for _, it in ipairs(m.loot or EMPTY) do
            local x = seenItem[it[1]]
            if not x then
                x = { it = it, mobs = {} }
                seenItem[it[1]] = x
                mobItems[#mobItems + 1] = x
            end
            if #x.mobs < 3 then x.mobs[#x.mobs + 1] = m.name end
        end
    end
    table.sort(mobItems, function(a, b) return (a.it[2] or 1) > (b.it[2] or 1) end)
    local shown = 0
    for _, g in ipairs(groups) do
        local items = {}
        for _, it in ipairs(Index:BossLoot(g.boss)) do
            if lootMatches(it) then items[#items + 1] = it end
        end
        if #items > 0 then
            local label = g.trash and "Trash drops" or g.boss.name
            local row = ctx.add({ kind = g.trash and "note" or "boss", boss = not g.trash and g.boss or nil, entry = e }, {
                icon = 18, font = GameFontNormal, text = label, right = "|cffa0a0a0" .. #items .. "|r",
                bg = { 0.2, 0.15, 0.05, 0.35 }, edge = { 0.8, 0.65, 0.2 }, gap = 3 })
            row.text:SetTextColor(1, 0.82, 0)
            if g.trash then row.icon:SetTexture(QMARK) else self:SetPortrait(row.icon, e, g.boss) end
            local shared = {}
            for _, it in ipairs(g.boss.shared or EMPTY) do shared[it[1]] = true end
            for _, it in ipairs(items) do
                self:LootCard(ctx, it, { boss = g.boss, indent = 8, showForMe = (settings().lootFilter or "all") == "all",
                    tag = shared[it[1]] and "|cffffd100shared|r" or nil })
                shown = shown + 1
            end
            ctx.gap(6)
        end
    end
    local items = {}
    for _, x in ipairs(mobItems) do if lootMatches(x.it) then items[#items + 1] = x end end
    if #items > 0 then
        local row = ctx.add({ kind = "goto", ["goto"] = "enemies" }, { icon = 18, font = GameFontNormal, text = "Trash mobs",
            right = "|cffa0a0a0" .. #items .. "|r", bg = { 0.2, 0.15, 0.05, 0.35 }, edge = { 0.8, 0.65, 0.2 }, gap = 3 })
        row.text:SetTextColor(1, 0.82, 0)
        row.icon:SetTexture(SKULL)
        for _, x in ipairs(items) do
            self:LootCard(ctx, x.it, { indent = 8, mob = { name = x.mobs[1] }, showForMe = (settings().lootFilter or "all") == "all",
                tag = (x.it.quest and "|cffffd100quest item|r" or "") .. " |cff909090" .. table.concat(x.mobs, ", ") .. "|r",
                right = x.it.chance and ("|cffa0a0a0%s%%|r"):format(x.it.chance) or nil })
            shown = shown + 1
        end
    end
    if shown == 0 then
        local any = trash ~= nil or #mobItems > 0
        for _, g in ipairs(groups) do if #Index:BossLoot(g.boss) > 0 then any = true end end
        ctx.note(any and "Nothing here matches this filter." or
            ("No loot list for this %s yet."):format(e.raid and "raid" or "dungeon"))
    end
end

function DJ:RunsOf(e)
    local Run = Q.DungeonRun
    local runs = {}
    for i = #Run:Runs(), 1, -1 do
        local r = Run:Runs()[i]
        if r.entry == e.id or (not e.wings and r.inst == e.inst) then runs[#runs + 1] = r end
    end
    return runs
end

-- A run's Podium end screen (Quest/DungeonPodium.lua): every award.
function DJ:PodiumRows(ctx, pod)
    local head = "|cffffd100Podium|r" .. (pod.banner and ("  |cffff8000" .. pod.banner .. "|r") or "")
        .. (pod.sub and ("\n|cffa0a0a0" .. pod.sub .. "|r") or "")
    local hrow = ctx.add({ kind = "note" }, { indent = 14, icon = 16, font = GameFontHighlightSmall, text = head, pad = 2 })
    hrow.icon:SetTexture("Interface\\Icons\\Achievement_BG_winWSG")
    for _, a in ipairs(pod.awards or EMPTY) do
        local color = RAID_CLASS_COLORS and a.class and RAID_CLASS_COLORS[a.class]
        local who = color and color.colorStr and ("|c" .. color.colorStr .. a.player .. "|r") or a.player
        if a.me then who = who .. " |cff40ff40(you)|r" end
        local award = (a.center and "|cffffd100" or (a.mention and "|cffa0a0a0" or "|cff80c8ff")) .. a.award .. "|r"
        local text = award .. " - " .. who .. (a.stat and ("\n|cffa0a0a0" .. a.stat .. "|r") or "")
        local row = ctx.add({ kind = "award", award = a }, { indent = 28, font = GameFontHighlightSmall, text = text, pad = 1 })
        row.text:SetTextColor(1, 1, 1)
    end
end

-- Right-click a run: delete it, or every run of the dungeon; both ask first.
StaticPopupDialogs["AZEROTHATLAS_DELETE_RUNS"] = {
    text = "%s",
    button1 = DELETE or "Delete",
    button2 = CANCEL or "Cancel",
    OnAccept = function(_, data)
        if data and data.fn then data.fn() end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
    showAlert = true,
    preferredIndex = 3,
}

function DJ:ConfirmDelete(text, fn)
    if StaticPopup_Show then
        local dlg = StaticPopup_Show("AZEROTHATLAS_DELETE_RUNS", text)
        if dlg then dlg.data = { fn = fn } return end
    end
    fn()
end

function DJ:DeleteRun(r)
    local Run = Q.DungeonRun
    local when = date and date("%b %d %H:%M", r.start or 0) or ""
    self:ConfirmDelete(("Delete the %s run of %s?"):format(when, r.name or "this dungeon"), function()
        Run:Delete(r)
        if self.ShownRun == r then self.ShownRun = nil end
        self:Render()
    end)
end

function DJ:DeleteRunsOf(e)
    local Run = Q.DungeonRun
    local mine = {}
    for _, r in ipairs(self:RunsOf(e)) do mine[r] = true end
    local n = 0
    for _ in pairs(mine) do n = n + 1 end
    if n == 0 then return end
    self:ConfirmDelete(("Delete all %d runs of %s? This can't be undone."):format(n, e.name), function()
        Run:DeleteWhere(function(r) return mine[r] end)
        self:Render()
    end)
end

function DJ:RunMenu(row)
    local BigMap = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.BigMap
    local r, e = row.run, self:Entry()
    if not (BigMap and BigMap.OpenMenu) then return self:DeleteRun(r) end
    BigMap.OpenMenu(row, {
        { self.ShownRun == r and "Hide its details" or "Show its details", function() self:ShowRun(r) end },
        { "|cffff6060Delete this run|r", function() self:DeleteRun(r) end },
        e and { ("|cffff6060Delete every %s run|r"):format(e.name), function() self:DeleteRunsOf(e) end } or nil,
    })
end

-- Runs: totals, then each run (click: its details, beside the journal).
function DJ:Page_runs(ctx)
    local Run = Q.DungeonRun
    local runs = self:RunsOf(ctx.e)
    if #runs == 0 then
        ctx.note("No runs here yet. A run starts with the first kill inside, and is kept here with its time, XP, gold, kills and drops.")
        return
    end
    local me = UnitName and UnitName("player")
    local best, sum, done, xp, money, won, awards = nil, 0, 0, 0, 0, 0, 0
    for _, r in ipairs(runs) do
        local t = Run:Elapsed(r)
        if r.finish then
            done = done + 1
            sum = sum + t
            if not best or t < best then best = t end
        end
        xp, money = xp + (r.xp or 0), money + (r.money or 0)
        for _, d in ipairs(r.drops or EMPTY) do if me and d.w == me then won = won + 1 end end
        for _, a in ipairs((r.podium and r.podium.awards) or EMPTY) do if a.me then awards = awards + 1 end end
    end
    local big = function(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
    ctx.add({ kind = "note" }, { font = GameFontHighlightSmall, bg = CARD_BG, edge = { 0.45, 0.35, 0.15 }, pad = 4, gap = 8,
        text = ("|cffffd100%d runs|r, %d finished\n|cffa0a0a0Best|r %s   |cffa0a0a0Average|r %s\n|cffa0a0a0XP|r %s   |cffa0a0a0Gold|r %s   |cffa0a0a0Items won|r %d"):format(
            #runs, done, best and Run.FormatTime(best) or "-", done > 0 and Run.FormatTime(sum / done) or "-",
            big(xp), Run.FormatMoney(money), won) .. (awards > 0 and ("   |cffa0a0a0Podium awards|r %d"):format(awards) or "") })
    ctx.add({ kind = "delruns" }, { font = GameFontHighlightSmall, indent = 4,
        text = ("|cffff6060Delete all %d runs here|r  |cffa0a0a0(or right-click one run)|r"):format(#runs), gap = 4 })
    for _, r in ipairs(runs) do
        local secs = Run:Elapsed(r)
        local nb = 0
        for _ in pairs(r.bosses or EMPTY) do nb = nb + 1 end
        local when = date and date("%b %d %H:%M", r.start or 0) or ""
        local live = (r == Run:Current()) and " |cff66b3ff(now)|r" or ""
        local open = self.ShownRun == r
        local text = ("%s %s%s\n|cffffffff%s|r - %d bosses - %d deaths"):format(open and "|cffffd100>|r" or "|cffa0a0a0>|r",
            when, live, Run.FormatTime(secs), nb, r.deaths or 0)
        local mine = Q.DungeonPodium and Q.DungeonPodium:MyAwards(r) or EMPTY
        if mine[1] then
            text = text .. "\n|TInterface\\Icons\\Achievement_BG_winWSG:12|t |cffffd100" .. mine[1].award .. "|r"
                .. (mine[1].stat and (" |cffa0a0a0(" .. mine[1].stat .. ")|r") or "")
        elseif r.podium then
            text = text .. "\n|TInterface\\Icons\\Achievement_BG_winWSG:12|t |cffa0a0a0Podium: " .. #r.podium.awards .. " awards|r"
        end
        local right = ("%s XP\n%s"):format(big(r.xp or 0), Run.FormatMoney(r.money or 0))
        -- The run shown beside the journal stands out.
        local bg = open and { 0.25, 0.2, 0.05, 0.7 } or (r.finish and CARD_BG or { 0.05, 0.08, 0.12, 0.6 })
        local edge = open and { 1, 0.82, 0 } or (r.finish and { 0.4, 0.8, 0.4 } or { 0.4, 0.6, 0.9 })
        local row = ctx.add({ kind = "run", run = r }, { font = GameFontHighlightSmall, text = text, right = right,
            bg = bg, edge = edge, pad = 3, gap = 2 })
        row.text:SetTextColor(0.9, 0.9, 0.9)
    end
end

-- A run's details: what it took, each boss with its time and drops, the
-- podium, other drops. Drawn in the side panel (DJ:RenderRunPanel).
function DJ:RunDetailRows(ctx, r)
    local Run = Q.DungeonRun
    local big = function(n) return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
    local nb = 0
    for _ in pairs(r.bosses or EMPTY) do nb = nb + 1 end
    local when = date and date("%b %d %H:%M", r.start or 0) or ""
    local live = (r == Run:Current()) and "  |cff66b3ff(now)|r" or ""
    local loot = Run.LootValue and Run:LootValue(r) or 0
    ctx.add({ kind = "note" }, { font = GameFontHighlightSmall, bg = CARD_BG, edge = { 0.45, 0.35, 0.15 }, pad = 4, gap = 8,
        text = ("|cffffd100%s|r%s\n|cffa0a0a0Time|r |cffffffff%s|r   |cffa0a0a0Bosses|r %d   |cffa0a0a0Deaths|r %d   |cffa0a0a0Trash|r %d\n|cffa0a0a0XP|r %s   |cffa0a0a0Gold|r %s   |cffa0a0a0Loot value|r %s"):format(
            when, live, Run.FormatTime((Run:Elapsed(r))), nb, r.deaths or 0, r.trash or 0,
            big(r.xp or 0), Run.FormatMoney(r.money or 0), Run.FormatMoney(loot)) })
    local kills = {}
    for name, t in pairs(r.bosses or EMPTY) do kills[#kills + 1] = { name, t } end
    table.sort(kills, function(a, b) return a[2] < b[2] end)
    for _, k in ipairs(kills) do
        local krow = ctx.add({ kind = "note" }, { indent = 2, font = GameFontHighlightSmall,
            text = TICK_TAG .. " |cffffffff" .. k[1] .. "|r", right = "|cffa0a0a0" .. Run.FormatTime(k[2] - (r.start or k[2])) .. "|r" })
        krow.text:SetTextColor(1, 1, 1)
        for _, d in ipairs(Run:DropsOf(r, k[1])) do
            local drow = ctx.add({ kind = "item", item = { d.id, 1, nil, d.link } }, { indent = 16, icon = 14,
                font = GameFontHighlightSmall, text = d.link or ("item " .. d.id), right = self:WinnerText(d) })
            drow.icon:SetTexture(itemIcon(d.id))
        end
    end
    if #kills == 0 then ctx.note("No bosses down yet.", 4) end
    if r.podium then ctx.gap(4); self:PodiumRows(ctx, r.podium) end
    local other = {}
    for _, d in ipairs(r.drops or EMPTY) do if not d.b then other[#other + 1] = d end end
    if #other > 0 then
        ctx.gap(4)
        ctx.add({ kind = "note" }, { indent = 2, font = GameFontHighlightSmall, text = "|cffa0a0a0Other drops|r" })
        for _, d in ipairs(other) do
            local drow = ctx.add({ kind = "item", item = { d.id, 1, nil, d.link } }, { indent = 16, icon = 14,
                font = GameFontHighlightSmall, text = d.link or ("item " .. d.id), right = self:WinnerText(d) })
            drow.icon:SetTexture(itemIcon(d.id))
        end
    end
end

-- A clicked run shows in a panel stuck to the journal's side, where the
-- quest text goes (QuestDetails.lua): right of it, or left when the screen
-- has no room. Another run replaces it; the same one again, or the close
-- button, hides it. It also goes with the Runs tab, the journal, or the run
-- itself (deleted).
local RUN_PANEL_W = 340

function DJ:RunPanel()
    if self.RunFrm then return self.RunFrm end
    local f = CreateFrame("Frame", "AzerothAtlasRunDetails", UIParent, "BackdropTemplate")
    f:SetSize(RUN_PANEL_W, 400)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16,
        insets = { left = 4, right = 4, top = 4, bottom = 4 } })
    f:EnableMouse(true)
    f:Hide()
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetPoint("TOPLEFT", 4, -4)
    bg:SetPoint("BOTTOMRIGHT", -4, 4)
    f.bg = bg
    local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 0, 0)
    close:SetScript("OnClick", function() self:ShowRun(nil) end)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetPoint("RIGHT", close, "LEFT", -2, 0)
    f.title:SetJustifyH("LEFT")
    local scroll = Widget.CreateScrollFrame(f, "AzerothAtlasRunDetailsScroll")
    scroll:SetPoint("TOPLEFT", 8, -32)
    scroll:SetPoint("BOTTOMRIGHT", -30, 8)
    f.scroll = scroll
    f.host = DJ.RowHost(scroll.ScrollChild)
    if self.Panel then self.Panel:HookScript("OnHide", function() self:ShowRun(nil) end) end
    self.RunFrm = f
    return f
end

-- Shows a run beside the journal (the shown one again, or nil: closes it).
function DJ:ShowRun(r)
    if r and self.ShownRun == r then r = nil end
    if not r and not self.ShownRun then return end
    self.ShownRun = r
    if r then
        local f = self:RunPanel()
        -- one panel at the journal's side at a time
        if Q.Details and Q.Details.IsShowing and Q.Details:IsShowing() then Q.Details:Hide() end
        if f.scroll.SetVerticalScroll then pcall(f.scroll.SetVerticalScroll, f.scroll, 0) end
    end
    self:Render()       -- draws the panel too (DJ:RenderRunPanel)
end

function DJ:RenderRunPanel()
    local f, r = self.RunFrm, self.ShownRun
    if not f then return end
    local e = self:Entry()
    local list = (Q.List and Q.List.Win) or self.Panel
    local still = false
    if r and e and list and self.Panel and self.Panel:IsShown() and self:Tab() == "runs" then
        for _, x in ipairs(self:RunsOf(e)) do if x == r then still = true end end
    end
    if not still then
        self.ShownRun = nil
        f:Hide()
        return
    end
    -- Beside the journal, its height.
    f:ClearAllPoints()
    local function num(v) return type(v) == "number" and v or nil end
    f:SetHeight(math.max(200, num(list:GetHeight()) or 0))
    local es, fs = num(list:GetEffectiveScale()), num(f:GetEffectiveScale())
    local scale = (es and fs and fs > 0) and es / fs or 1
    local right, edge = num(list:GetRight()), UIParent and num(UIParent:GetRight())
    if right and edge and right * scale + RUN_PANEL_W + 2 > edge then
        f:SetPoint("TOPRIGHT", list, "TOPLEFT", -2, 0)
    else
        f:SetPoint("TOPLEFT", list, "TOPRIGHT", 2, 0)
    end
    -- The quest text panel's dark look: its parchment dimmed, or black.
    if Q.Core:Opt("DetailsParchment") ~= false then
        f.bg:SetTexture("Interface\\QuestFrame\\QuestBG")
        f.bg:SetTexCoord(0, 0.586, 0, 0.65)
        if f.bg.SetDesaturated then f.bg:SetDesaturated(true) end
        f.bg:SetVertexColor(0.36, 0.36, 0.36, 1)
    else
        f.bg:SetColorTexture(0, 0, 0, 0.88)
        f.bg:SetTexCoord(0, 1, 0, 1)
    end
    f:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    f.title:SetText(r.name or "Run")
    f:Show()
    local child = f.scroll.ScrollChild
    local width = f:GetWidth() - 38
    child:SetWidth(width)
    local ctx = self:NewCtx(f.host, e, nil, width)
    local ok, err = pcall(self.RunDetailRows, self, ctx, r)
    if not ok then ctx.note("|cffff6060Couldn't draw this run:|r " .. tostring(err)) end
    for n = ctx.used + 1, #f.host.Rows do f.host.Rows[n]:Hide() end
    child:SetHeight(math.max(ctx.y, 1))
end

---------------------------------------------------------------------------------------
-- Row behaviour
---------------------------------------------------------------------------------------

function DJ:QuestTooltip(row)
    local Catalog, Index = Q.Catalog, Q.DungeonIndex
    local id = row.questID
    local h = Catalog:GetHeader(id)
    local info = row.info or Index:QuestInfo(id)
    GameTooltip:SetText(questName(id), 1, 0.82, 0)
    local level = (h and h.level) or (info and info.level) or 0
    local minLevel = (h and h.minLevel) or (info and info.requires) or 0
    GameTooltip:AddLine(("Level %d, from level %d - quest %d"):format(level, minLevel, id), 0.7, 0.7, 0.7)
    if row.state == "done" and id > 0 and not Q.Api:IsFlaggedCompleted(id) then
        GameTooltip:AddLine("Counted as done: a later quest of its chain is done or in your log.", 0.6, 0.8, 0.6, true)
    end
    if row.state == "blocked" then
        GameTooltip:AddLine("Not available: " .. self:WhyText(row.detail), 1, 0.5, 0.5, true)
    elseif row.state == "level" then
        GameTooltip:AddLine(("Not available yet: needs level %s."):format(tostring(row.detail or "?")), 1, 0.6, 0.3, true)
    elseif row.state == "rep" then
        GameTooltip:AddLine("Not available yet: " .. self:NeedText(row) .. ".", 1, 0.6, 0.3, true)
        GameTooltip:AddLine(self:RepText(row.detail) .. ".", 1, 0.6, 0.3, true)
    end
    if info and info.objective then GameTooltip:AddLine(info.objective, 1, 1, 1, true) end
    local giver = pickupText(self:Entry(), id)
    if giver then GameTooltip:AddLine("Picked up from: " .. giver, 0.8, 1, 0.8, true) end
    if info and info.turnin then GameTooltip:AddLine("Turned in to: " .. info.turnin, 0.8, 1, 0.8, true) end
    if info and info.note then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(info.note, 0.7, 0.7, 0.7, true)
    end
    local chain = Index:Chain(id)
    if #chain > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Chain", 1, 0.82, 0)
        for _, step in ipairs(chain) do
            local done = Q.Api:IsFlaggedCompleted(step)
            local inLog = Q.State:IsInLog(step)
            local mark = done and (TICK_TAG .. " ") or (inLog and "|cffffd100>|r " or "   ")
            GameTooltip:AddLine(mark .. questName(step), done and 0.5 or 1, done and 0.8 or 1, done and 0.5 or 1)
        end
        GameTooltip:AddLine("|cffffd100>|r " .. questName(id), 1, 1, 1)
    end
    GameTooltip:AddLine(" ")
    if Q.State:IsInLog(id) then
        GameTooltip:AddLine("Click: its quest text    Right-click: route the arrow to it    Shift-click: link in chat", 0.6, 0.6, 0.6, true)
        if Q.Pins and Q.Pins.SetFocus then pcall(Q.Pins.SetFocus, Q.Pins, id) end
    else
        GameTooltip:AddLine("Click: its quest text    Right-click: route the arrow to where to go    Shift-click: link in chat", 0.6, 0.6, 0.6, true)
    end
end

-- An enemy's abilities in a tooltip, the dangerous ones first.
function DJ:AbilitiesTooltip(abil)
    if not abil or #abil == 0 then return end
    local Index = Q.DungeonIndex
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Abilities", 1, 0.82, 0)
    local sorted = {}
    for _, sp in ipairs(abil) do sorted[#sorted + 1] = sp end
    table.sort(sorted, function(a, b) return (a.tag and 0 or 1) < (b.tag and 0 or 1) end)
    for _, sp in ipairs(sorted) do
        local head = (sp.tag and (Index.DANGER_COLOR[sp.tag] .. "! ") or "|cffffffff") .. sp.name .. "|r"
        GameTooltip:AddLine(head .. (sp.tag and (" " .. Index.DANGER_COLOR[sp.tag] .. "[" .. Index.DANGER_LABEL[sp.tag] .. "]|r") or ""), 1, 1, 1)
        if sp.text then GameTooltip:AddLine("    " .. sp.text, 0.65, 0.65, 0.65, true) end
    end
end

function DJ:RowEnter(row)
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if row.kind == "quest" or row.kind == "step" then
        self:QuestTooltip(row)
    elseif row.kind == "waypoint" then
        GameTooltip:SetText(row.title or "Entrance", 1, 0.82, 0)
        GameTooltip:AddLine("Click: set a waypoint here", 0.6, 0.6, 0.6)
    elseif row.kind == "page" then
        local p = Q.DungeonIndex:Get(row.page)
        GameTooltip:SetText(p and p.name or "", 1, 0.82, 0)
        GameTooltip:AddLine("Click: open its page", 0.6, 0.6, 0.6)
    elseif row.kind == "boss" then
        GameTooltip:SetText(row.boss.name, 1, 0.82, 0)
        if row.boss.rare then GameTooltip:AddLine("Rare", 0.7, 0.8, 1) end
        local desc = self:BossDescription(row.boss)
        if desc then GameTooltip:AddLine(desc, 0.8, 0.75, 0.6, true) end
        self:AddBossTooltip(GameTooltip, { entry = row.entry, boss = row.boss, noAbilities = true })
        local abil = Q.DungeonIndex:BossAbilities(row.boss)
        self:AbilitiesTooltip(abil)
        -- Left click never opens the right-click menu.
        GameTooltip:AddLine((self:Tab() == "enemies" and "Click: fold / unfold" or "Click: the Enemies tab")
            .. "    Right-click: menu (link its loot table)", 0.6, 0.6, 0.6)
    elseif row.kind == "mob" then
        local m = row.mob
        GameTooltip:SetText(m.name, 1, 0.82, 0)
        if m.min then GameTooltip:AddLine(("Level %s%s"):format(m.max and m.max ~= m.min and (m.min .. "-" .. m.max) or m.min,
            m.elite and " Elite" or ""), 0.8, 0.8, 0.8) end
        self:AbilitiesTooltip(m.abilities)
        if m.learned then GameTooltip:AddLine("Known only from your runs: no ability or loot data for it.", 0.6, 0.6, 0.6, true) end
    elseif row.kind == "spell" then
        local sp = row.spell
        local ok = pcall(GameTooltip.SetSpellByID, GameTooltip, sp.id)
        if not ok or (GameTooltip.NumLines and GameTooltip:NumLines() == 0) then
            GameTooltip:SetText(sp.name, 1, 1, 1)
            if sp.text then GameTooltip:AddLine(sp.text, 1, 0.82, 0, true) end
        end
        if sp.tag then
            local Index = Q.DungeonIndex
            GameTooltip:AddLine(Index.DANGER_COLOR[sp.tag] .. "Dangerous: " .. Index.DANGER_LABEL[sp.tag] .. "|r")
        end
    elseif row.kind == "fold" then
        GameTooltip:SetText("Click: fold / unfold")
    elseif row.kind == "award" then
        local a = row.award
        GameTooltip:SetText(a.award, 1, 0.82, 0)
        GameTooltip:AddLine(a.player, 1, 1, 1)
        if a.desc then GameTooltip:AddLine(a.desc, 0.8, 0.8, 0.8, true) end
        if a.stat then GameTooltip:AddLine(a.stat, 0.6, 0.8, 1, true) end
        GameTooltip:AddLine("From Dalorrian's Podium", 0.5, 0.5, 0.5)
    elseif row.kind == "item" then
        GameTooltip:SetHyperlink("item:" .. row.item[1])
        if row.fromBoss then GameTooltip:AddLine("Drops from: " .. row.fromBoss.name, 1, 0.82, 0) end
        local stats = self:DropStats()[row.item[1]]
        if stats and stats.seen > 0 then
            GameTooltip:AddLine(("Dropped %d times in your runs%s"):format(stats.seen,
                stats.won > 0 and (", you won it " .. stats.won) or ""), 0.7, 0.7, 0.7)
        end
        GameTooltip:AddLine("Shift-click: link    Ctrl-click: try it on", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Shift-right-click: want it / stop wanting it", 0.6, 0.6, 0.6)
        if IsShiftKeyDown() and GameTooltip_ShowCompareItem then pcall(GameTooltip_ShowCompareItem, GameTooltip) end
    elseif row.kind == "run" then
        self:RunTooltip(GameTooltip, row.run)
    elseif row.kind == "section" then
        GameTooltip:SetText("Click: fold / unfold")
    elseif row.kind == "goto" then
        GameTooltip:SetText("Click: open the tab")
    else
        GameTooltip:Hide()
        return
    end
    GameTooltip:Show()
end

function DJ:RunTooltip(tip, r)
    local Run = Q.DungeonRun
    local secs, out = Run:Elapsed(r)
    tip:SetText(r.name or "Run", 1, 0.82, 0)
    tip:AddDoubleLine("Time", Run.FormatTime(secs) .. (out > 0 and (" (%s outside)"):format(Run.FormatTime(out)) or ""), 0.8, 0.8, 0.8, 1, 1, 1)
    tip:AddDoubleLine("XP from mobs", BreakUpLargeNumbers and BreakUpLargeNumbers(r.xp or 0) or tostring(r.xp or 0), 0.8, 0.8, 0.8, 1, 1, 1)
    if (r.qxp or 0) > 0 then tip:AddDoubleLine("XP from quests", tostring(r.qxp), 0.8, 0.8, 0.8, 1, 1, 1) end
    tip:AddDoubleLine("Money looted", Run.FormatMoney(r.money or 0), 0.8, 0.8, 0.8, 1, 1, 1)
    tip:AddDoubleLine("Deaths", tostring(r.deaths or 0), 0.8, 0.8, 0.8, 1, 1, 1)
    tip:AddDoubleLine("Trash killed", tostring(r.trash or 0), 0.8, 0.8, 0.8, 1, 1, 1)
    local kills = {}
    for name, t in pairs(r.bosses or EMPTY) do kills[#kills + 1] = { name, t } end
    table.sort(kills, function(a, b) return a[2] < b[2] end)
    if #kills > 0 then
        tip:AddLine(" ")
        for _, k in ipairs(kills) do
            tip:AddDoubleLine(k[1], Run.FormatTime(k[2] - (r.start or k[2])), 1, 1, 1, 0.7, 0.7, 0.7)
            for _, d in ipairs(Run:DropsOf(r, k[1])) do
                tip:AddDoubleLine("   " .. (d.link or ("item " .. d.id)),
                    d.w and (d.w .. (d.c and (" " .. (CHOICE[d.c] or d.c)) or "")) or "", 1, 1, 1, 0.8, 0.8, 0.8)
            end
        end
    end
    if r.podium and r.podium.awards and #r.podium.awards > 0 then
        tip:AddLine(" ")
        tip:AddLine("Podium", 1, 0.82, 0)
        for _, a in ipairs(r.podium.awards) do
            tip:AddDoubleLine(a.award, a.player .. (a.me and " (you)" or ""), a.center and 1 or 0.5, a.center and 0.82 or 0.78, a.center and 0 or 1, 1, 1, 1)
        end
    end
    tip:AddLine(" ")
    tip:AddLine("Click: details    Right-click: menu (delete)", 0.6, 0.6, 0.6)
end


-- A mob or boss in one line, to share in chat: "Name (level 24-25 elite) in
-- Wailing Caverns - DANGER: Druid's Slumber (CC), Healing Touch (heals);
-- also: Lightning Bolt".
function DJ:MobInfoText(m, e, isBoss)
    local Index = Q.DungeonIndex
    local name, lvl, kind, abil
    if isBoss then
        name = m.name
        lvl = m.level
        kind = m.rare and (m.elite and "rare elite" or "rare") or "boss"
        abil = Index:BossAbilities(m)
    else
        name = m.name
        if m.min and m.max and m.max > m.min then lvl = m.min .. "-" .. m.max else lvl = m.min end
        kind = (m.rare and "rare") or (m.elite and "elite") or nil
        abil = m.abilities or EMPTY
    end
    local head = {}
    if lvl and lvl ~= 0 then head[#head + 1] = "level " .. lvl end
    if kind then head[#head + 1] = kind end
    local text = name .. (#head > 0 and (" (" .. table.concat(head, " ") .. ")") or "")
    if e and e.name and not e.chain then text = text .. " in " .. e.name end
    local danger, other = {}, {}
    local LABEL = { cc = "CC", heal = "heals", enrage = "enrage" }
    for _, s in ipairs(abil or EMPTY) do
        if s.tag then
            danger[#danger + 1] = ("%s (%s)"):format(s.name, LABEL[s.tag] or s.tag)
        elseif #other < 6 then
            other[#other + 1] = s.name
        end
    end
    if #danger > 0 then text = text .. " - DANGER: " .. table.concat(danger, "; ") end
    if #other > 0 then text = text .. (#danger > 0 and "; also: " or " - abilities: ") .. table.concat(other, ", ") end
    if #danger == 0 and #other == 0 then text = text .. " - no dangerous abilities known" end
    if isBoss and m.world and Q.DungeonRares then
        local st = Q.DungeonRares:WorldStatus(m)
        if st and st.map then
            local where = Index.PlaceName(st.map, st.x, st.y)
            if where then text = text .. (" - last seen at %s %.1f, %.1f"):format(where, st.x or 0, st.y or 0) end
        end
    end
    return text
end

function DJ:MobMenu(m, e, isBoss, extra)
    -- Its loot, to link in chat (a group's: all its members' too).
    local loot = {}
    local seen = {}
    local function add(list)
        for _, it in ipairs(list or EMPTY) do
            if it[1] and not seen[it[1]] then seen[it[1]] = true; loot[#loot + 1] = it end
        end
    end
    -- The whole table: its own drops, shared and probable ones, as the journal
    -- lists them.
    local Index = Q.DungeonIndex
    add(isBoss and Index.BossLoot and Index:BossLoot(m) or m.loot)
    if isBoss and e and Index.Children then
        for _, c in ipairs(Index:Children(e, m)) do add(Index.BossLoot and Index:BossLoot(c) or c.loot) end
    end
    Q.Menu:MobMenu({ title = m.name, text = self:MobInfoText(m, e, isBoss), loot = loot, extra = extra })
end

function DJ:RowClick(row, button)
    local Routing = Q.Routing
    if row.kind == "section" then
        return self:ToggleFold(row.section, row.sectionDefault)
    elseif row.kind == "goto" then
        return self:SetTab(row["goto"])
    elseif row.kind == "page" then
        return self:SetEntry(row.page)
    elseif row.kind == "waypoint" then
        local W = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.Waypoints
        if W and W.Add and row.map then
            W:Add(row.map, row.x / 100, row.y / 100, { title = row.title, from = "dungeon journal" })
        end
        return
    elseif row.kind == "quest" or row.kind == "step" then
        if not row.questID or row.questID <= 0 then return end
        -- QuestMenu.lua's QuestClick: click text, Shift route, Ctrl track,
        -- right-click menu, Shift-right-click link. Routing a quest not in the log
        -- goes to the giver of its chain's step to pick up first.
        local step = row.step
        Q.Menu:QuestClick(row.questID, button, {
            route = function(id)
                local target = id
                if step and step ~= id and not Q.State:IsInLog(id) then target = step end
                Q.Menu.RoutePickup(target)
            end,
            redraw = function() self:Render() end,
        })
    elseif row.kind == "boss" then
        if button == "RightButton" then
            return self:MobMenu(row.boss, row.entry or self:Entry(), true)
        end
        if self:Tab() == "enemies" then
            self.ClosedBosses[row.boss.name] = not self.ClosedBosses[row.boss.name] or nil
            self:Render()
        else
            self:SetTab("enemies")
        end
    elseif row.kind == "fold" then
        local open = self.Folds[row.fold]
        if open == nil then open = row.sectionDefault end
        self.Folds[row.fold] = not open
        self:Render()
    elseif row.kind == "mob" then
        if button == "RightButton" then
            return self:MobMenu(row.mob, row.entry or self:Entry(), false)
        end
        local key = "m:" .. tostring(row.mob.npc or row.mob.name)
        local a, l = self.Folds["a" .. key], self.Folds["l" .. key]
        local open = (a == true) or (l == true)
        self.Folds["a" .. key], self.Folds["l" .. key] = not open, not open
        self:Render()
    elseif row.kind == "spell" then
        if IsShiftKeyDown() then
            local link = (C_Spell and C_Spell.GetSpellLink and C_Spell.GetSpellLink(row.spell.id)) or (GetSpellLink and GetSpellLink(row.spell.id))
            if link then Q.Menu.InsertText(link) end
        end
    elseif row.kind == "item" then
        -- Shift-click link, Ctrl-click try on, right-click menu (link, try on, want
        -- it, Wowhead).
        Q.Menu:ItemClick(row.item, button, {
            wish = { entry = row.wishEntry or (self:Entry() and self:Entry().id), from = row.wishFrom or row.fromBoss and row.fromBoss.name },
            onChanged = function() self:Render() end,
        })
    elseif row.kind == "foldall" then
        if row.cardKeys and #row.cardKeys > 0 then self:FoldAllCards(row.cardKeys, row.collapse) end
    elseif row.kind == "delruns" then
        local e = self:Entry()
        if e then self:DeleteRunsOf(e) end
    elseif row.kind == "run" then
        if button == "RightButton" then
            GameTooltip:Hide()
            if IsShiftKeyDown() then self:DeleteRun(row.run) else self:RunMenu(row) end
        else
            self:ShowRun(row.run)
        end
    end
end

---------------------------------------------------------------------------------------
-- The panel (built inside the Quest Journal window by QuestList.lua)
---------------------------------------------------------------------------------------

local function flatButton(parent, w, h, label)
    local b = CreateFrame("Button", nil, parent, "BackdropTemplate")
    b:SetSize(w, h)
    if b.SetBackdrop then
        b:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
        b:SetBackdropColor(0.05, 0.05, 0.05, 0.95)
        b:SetBackdropBorderColor(0.35, 0.35, 0.35, 1)
    end
    b.text = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    b.text:SetPoint("CENTER", 0, 0)
    b.text:SetText(label)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 1, -1)
    hl:SetPoint("BOTTOMRIGHT", -1, 1)
    hl:SetColorTexture(1, 1, 1, 0.08)
    return b
end

---------------------------------------------------------------------------------------
-- Finding a group
---------------------------------------------------------------------------------------

-- Find group: Blizzard's group finder, and LFG Forever's when installed
-- (that button hides otherwise).

-- The game's Looking For Group window (Forever: LFGParentFrame, opened
-- through whichever of these the client has). Stops once it's up, so a
-- toggle further down the list can't shut it again.
local function lfgShown()
    local f = _G.LFGParentFrame or _G.PVEFrame
    return f and f.IsVisible and f:IsVisible() or false
end
function DJ.OpenGroupFinder()
    if lfgShown() then return true end
    local G = _G
    local tries = {
        G.GroupFinderVanillaStyle_LoadUI,
        G.LFGVanilla_ToggleFrame,
        G.ToggleGroupFinderFrame,
        G.ToggleLFGParentFrame,
        G.PVEFrame_ToggleFrame,
        G.LFGParentFrame and function() ShowUIPanel(G.LFGParentFrame) end,
        G.LFGParentFrame and function() G.LFGParentFrame:Show() end,
    }
    for i = 1, 7 do
        local fn = tries[i]
        if type(fn) == "function" then
            pcall(fn)
            if lfgShown() then return true end
        end
    end
    return lfgShown()
end

-- LFG Forever (the addon), if it's loaded.
function DJ.LFGForever()
    local ns = _G.LFGForever
    if type(ns) == "table" and type(ns.Toggle) == "function" then return ns end
    return nil
end

local function norm(s)
    if type(s) ~= "string" then return "" end
    return (s:lower():gsub("^the ", ""):gsub("[^%w]", ""))
end

-- The group finder's activity for a dungeon: { id, name } from LFG Forever's
-- lists, by name ("The Temple of Atal'Hakkar" for Sunken Temple too).
function DJ.FindActivity(ns, e)
    if not ns or not e or type(ns.GetCategories) ~= "function" or type(ns.GetActivities) ~= "function" then return nil end
    local want = {}
    for _, n in ipairs({ e.name, e.fdj, e.zone }) do
        local k = norm(n)
        if #k >= 4 then want[#want + 1] = k end
    end
    if e.name == "Sunken Temple" then want[#want + 1] = norm("Temple of Atal'Hakkar") end
    local okC, cats = pcall(ns.GetCategories)
    local loose
    for _, c in ipairs(okC and type(cats) == "table" and cats or EMPTY) do
        local okA, acts = pcall(ns.GetActivities, c.id)
        for _, a in ipairs(okA and type(acts) == "table" and acts or EMPTY) do
            local an = norm(a.name)
            for _, k in ipairs(want) do
                if an == k then return a end
                if not loose and #k >= 6 and (an:find(k, 1, true) or k:find(an, 1, true)) and #an >= 6 then loose = a end
            end
        end
    end
    return loose
end

-- LFG Forever: a search for this dungeon (a click, as it needs), else
-- just its window.
function DJ:OpenLFGForever(e)
    local ns = DJ.LFGForever()
    if not ns then return false end
    local a = DJ.FindActivity(ns, e)
    if a and type(ns.SearchActivity) == "function" then
        local ok = pcall(ns.SearchActivity, a.id)
        if ok then return true, a end
    end
    if not (ns.frame and ns.frame:IsShown()) then pcall(ns.Toggle) end
    return true
end

function DJ:Build(content)
    if self.Panel then return self.Panel end
    local panel = CreateFrame("Frame", nil, content)
    panel:SetAllPoints()
    panel:Hide()
    self.Panel = panel

    -- The Dungeons / Raids sub-tabs.
    self.KindButtons = {}
    local prevKind
    for _, k in ipairs({ { id = "dungeons", label = "Dungeons" }, { id = "raids", label = "Raids" } }) do
        local b = flatButton(panel, 80, KIND_H, k.label)
        b.id = k.id
        if prevKind then b:SetPoint("LEFT", prevKind, "RIGHT", 3, 0) else b:SetPoint("TOPLEFT", panel, "TOPLEFT", 0, 0) end
        b:SetScript("OnClick", function() self:SetKind(k.id) end)
        self.KindButtons[#self.KindButtons + 1] = b
        prevKind = b
    end

    local dbtn = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    dbtn:SetSize(230, 20)
    dbtn:SetPoint("TOPLEFT", 0, -TOP)
    dbtn:SetScript("OnClick", function(b) self:OpenDungeonMenu(b) end)
    if dbtn.GetFontString and dbtn:GetFontString() then dbtn:GetFontString():SetWordWrap(false) end
    self.DungeonBtn = dbtn

    local track = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    track:SetSize(120, 20)
    track:SetPoint("TOPLEFT", 0, -(TOP + 22))
    track:SetText("Track on tracker")
    track:SetScript("OnClick", function()
        local Focus = Q.DungeonFocus
        local e = self:Entry()
        if not e then return end
        if Focus:Dungeon() == e.id and Focus:Mode() == "dungeon" then
            Focus:SetMode("quests")
        else
            Focus:SetDungeon(e.id, true)
            Focus:SetMode("dungeon")
            Q.Core:SetOpt("TrackerCollapsed", false)
            Q.Core:SetOpt("TrackerShown", true)
            Q.Core.Say("Tracker: Dungeon mode for %s.", e.name)
        end
        self:Render()
    end)
    track:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText("Dungeon mode on the Quest Tracker")
        GameTooltip:AddLine("The tracker, map and arrow follow only this dungeon: first the quests to gather and the chains leading to it, then (Ready) only its own quests, then the run inside.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    track:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.TrackBtn = track

    local ready = CreateFrame("CheckButton", nil, panel, "UICheckButtonTemplate")
    ready:SetSize(22, 22)
    ready:SetPoint("LEFT", track, "RIGHT", 6, 0)
    ready:SetScript("OnClick", function(b)
        local e = self:Entry()
        if e then Q.DungeonFocus:SetManualReady(e.id, b:GetChecked()) end
        self:Render()
    end)
    ready:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText("Ready for the dungeon")
        GameTooltip:AddLine("Done gathering: show only this dungeon's own quests. It turns on by itself once nothing you can get is left to gather.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    ready:SetScript("OnLeave", function() GameTooltip:Hide() end)
    local rl = ready:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    rl:SetPoint("LEFT", ready, "RIGHT", 0, 1)
    rl:SetText("Ready")
    self.ReadyCheck = ready

    -- Find a group: the game's window, and LFG Forever's (only when loaded).
    local lfgf = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    lfgf:SetSize(92, 20)
    lfgf:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -SCROLLBAR_W, -(TOP + 22))
    lfgf:SetText("LFG Forever")
    lfgf:SetScript("OnClick", function()
        local e = self:Entry()
        local _, a = self:OpenLFGForever(e)
        if e and not a then Q.Core.Say("LFG Forever: no listing for %s - pick it in the window.", e.name) end
    end)
    lfgf:SetScript("OnEnter", function(b)
        local e = self:Entry()
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText("LFG Forever")
        GameTooltip:AddLine(("Search for %s groups in LFG Forever."):format(e and e.name or "dungeon"), 1, 1, 1, true)
        GameTooltip:Show()
    end)
    lfgf:SetScript("OnLeave", function() GameTooltip:Hide() end)
    lfgf:Hide()
    self.LFGForeverBtn = lfgf

    local find = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    find:SetSize(84, 20)
    find:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -SCROLLBAR_W, -(TOP + 22))
    find:SetText("Find group")
    find:SetScript("OnClick", function()
        if not DJ.OpenGroupFinder() then Q.Core.Say("The game's group finder didn't open.") end
    end)
    find:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
        GameTooltip:SetText("Find group")
        GameTooltip:AddLine("Opens the game's Looking For Group window.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    find:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.FindGroupBtn = find

    local summary = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summary:SetPoint("TOPLEFT", 2, -(TOP + 47))
    summary:SetPoint("TOPRIGHT", -2, -(TOP + 47))
    summary:SetJustifyH("LEFT")
    if summary.SetWordWrap then summary:SetWordWrap(false) end
    self.Summary = summary

    -- The five tabs.
    self.TabButtons = {}
    for _, t in ipairs(TABS) do
        local b = flatButton(panel, 60, TABS_H, t.label)
        b.id = t.id
        b:SetScript("OnClick", function() self:SetTab(t.id) end)
        self.TabButtons[#self.TabButtons + 1] = b
    end

    -- The Loot tab's filters.
    local bar = CreateFrame("Frame", nil, panel)
    bar:SetHeight(FILTER_H)
    bar:SetPoint("TOPLEFT", 0, -(HEADER_H + TABS_H + 3))
    bar:SetPoint("TOPRIGHT", -SCROLLBAR_W, -(HEADER_H + TABS_H + 3))
    bar:Hide()
    self.FilterBar = bar
    self.FilterChips = {}
    local prev
    local chips = {}
    for _, f in ipairs(LOOT_FILTERS) do chips[#chips + 1] = f end
    chips[#chips + 1] = { id = "blue", label = "Blue+" }
    for _, f in ipairs(chips) do
        local c = flatButton(bar, f.id == "me" and 58 or 52, FILTER_H - 4, f.label)
        c.id = f.id
        if prev then c:SetPoint("LEFT", prev, "RIGHT", 3, 0) else c:SetPoint("LEFT", bar, "LEFT", 0, 0) end
        c:SetScript("OnClick", function()
            local s = settings()
            if f.id == "blue" then s.lootBlue = (not s.lootBlue) and true or nil else s.lootFilter = f.id end
            self:Render()
        end)
        c:SetScript("OnEnter", function(b)
            GameTooltip:SetOwner(b, "ANCHOR_BOTTOM")
            local tips = {
                all = "Every item.", me = "Your best armor type, weapons your class uses, jewelry, cloaks and trinkets.",
                recipe = "Recipes, patterns, plans and the like.", blue = "Only rare (blue) and better.",
                wanted = "Only the items you've ticked: your wanted loot.",
            }
            GameTooltip:SetText(f.label)
            GameTooltip:AddLine(tips[f.id], 1, 1, 1, true)
            GameTooltip:Show()
        end)
        c:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.FilterChips[#self.FilterChips + 1] = c
        prev = c
    end

    local scroll = Widget.CreateScrollFrame(panel, "AzerothAtlasDungeonJournalScroll")
    scroll:SetPoint("TOPLEFT", 0, -(HEADER_H + TABS_H + 4))
    scroll:SetPoint("BOTTOMRIGHT", -SCROLLBAR_W, 4)
    self.Scroll = scroll
    self.Child = scroll.ScrollChild

    panel:SetScript("OnShow", function() self:Render() end)
    panel:SetScript("OnSizeChanged", function() self:Render() end)
    local elapsed = 0
    panel:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed > 2 then elapsed = 0; self:Render() end
    end)
    return panel
end

-- Opens the Quest Journal on this tab.
function DJ:Open(entryId)
    if entryId then Q.DungeonFocus:SetJournal(entryId) end
    local List = Q.List
    if not List then return end
    local win = List:Create()
    List:SetTab("dungeons")
    win:Show()
    self:Render()
end

function DJ:Start()
    local function redraw() self:Render() end
    EventBus:Subscribe("QUEST_STATE_CHANGED", redraw)
    EventBus:Subscribe("QUEST_CATALOG_READY", redraw)
    EventBus:Subscribe("DUNGEON_FOCUS_CHANGED", redraw)
    EventBus:Subscribe("DUNGEON_RUN_CHANGED", redraw)
    EventBus:Subscribe("DUNGEON_WISHLIST_CHANGED", redraw)
    -- Item names and icons the client hadn't loaded yet: redraw once they come.
    local frame = CreateFrame("Frame")
    Q.Core:SafeRegisterEvent(frame, "GET_ITEM_INFO_RECEIVED")
    local pending = false
    frame:SetScript("OnEvent", function()
        if pending or not (self.Panel and self.Panel:IsShown()) then return end
        pending = true
        Q.Core:After(0.3, function() pending = false; self:Render() end)
    end)
end
