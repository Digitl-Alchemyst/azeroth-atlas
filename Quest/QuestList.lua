-- Azeroth Atlas | Quest / QuestList
-- The full quest list: every quest in the log - tracked or not - under
-- its zone or dungeon, with a tick box per quest and per zone that
-- decides what the tracker shows. The tracker is the short "what am I
-- doing now" view and only lists what fits; this is the whole log.
--
--   Tick box on a quest    track / untrack it
--   Tick box on a zone     track / untrack everything in that zone
--   Click a quest          route the arrow to it (click again to release)
--   Right-click a quest    show / hide its objectives
--   Click a zone heading   fold / unfold it
--   Track all / none       every quest in the log
--
-- New UI on the small-window chrome (UI/SmallWindow.lua), like the
-- tracker. Opened from the tracker's "List" button, the Settings
-- window, or /aatlas quest list. Reads QuestState; tracking changes go
-- through QuestState too, so the tracker, map pins and arrow follow.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Widget = AzerothAtlas.UI.Widget
local Q = AzerothAtlas.Modules.Quest

local List = {}
Q.List = List

List.Rows = {}

local TOP_BAR_H = 50        -- buttons, then the search box (2026-11-18)
local CHECK = 14
local TEXT_X = CHECK + 6
local RIGHT_W = 70
local QUEST_INDENT = 10
-- 2026-11-18: a quest's +/- sits right of its tick box, where a zone's
-- sits (user screenshot); the title moves over by this much.
local EXPAND_W = 13
local OBJECTIVE_INDENT = 46
-- Every row starts this far in: the zones' tick boxes touched the
-- window's left border and were cut off by it (user screenshot).
local LEFT_PAD = 4
local SCROLLBAR_W = 26

local floor = math.floor

-- Zone headings that are dungeons or raids, by name.
local function dungeonNames()
    local names = List._dungeonNames
    if not names then
        names = {}
        for _, packed in pairs((AzerothAtlas.QuestData and AzerothAtlas.QuestData.Instances) or {}) do
            local name = packed:match("^([^|]+)")
            if name then names[name] = true end
        end
        List._dungeonNames = names
    end
    return names
end

---------------------------------------------------------------------------------------
-- Rows
---------------------------------------------------------------------------------------

local function checkOnClick(check)
    local row = check:GetParent()
    local State = Q.State
    if row.kind == "zone" then
        -- Anything untracked in the zone: track it all. Otherwise none.
        State:SetGroupWatched(row.zone, row.tracked < row.count)
    elseif row.kind == "quest" then
        State:SetWatched(row.questID, not State:IsWatched(row.questID))
    elseif row.kind == "dquest" or row.kind == "dchain" then
        List:DebugTick(row)
    end
end

local function rowOnClick(row, button)
    local Core, Routing, State = Q.Core, Q.Routing, Q.State
    if row.kind == "dquest" or row.kind == "dchain" then
        return List:DebugClick(row, button)
    end
    if row.kind == "zone" or row.kind == "member" then
        local folded = Core:Char("ListFolded")
        folded[row.zone] = (not folded[row.zone]) and true or nil
        List:Render()
    elseif row.kind == "pquest" then
        -- A party member's quest: clicks like ours when it's in our log.
        if State:GetQuest(row.questID) and button ~= "RightButton" then
            List:QuestClick(row.questID)
        end
    elseif row.kind == "quest" or row.kind == "objective" or row.kind == "text" then
        local questID = row.questID
        if button == "RightButton" and IsShiftKeyDown() and Q.Links then
            Q.Links:InsertInChat(questID)       -- 2026-11-18: link in chat
        elseif button == "RightButton" then
            -- 2026-11-16: the quest menu (Quest/QuestMenu.lua) - quest
            -- text, objectives, route, track, share, abandon.
            local open, text = Core:Char("ListOpen"), Core:Char("ListText")
            -- 2026-11-18: the quest text opens in the side panel
            -- (Quest/QuestDetails.lua) unless it's set to open under
            -- the quest.
            local Details = Q.Details
            local side = Details and Details:SidePanelOn()
            Q.Menu:Open(questID, {
                textShown = (side and Details:IsShowing(questID)) or (not side and text[questID]),
                onText = function()
                    if side then
                        Details:Toggle(questID)
                        return
                    end
                    text[questID] = (not text[questID]) and true or nil
                    List:Render()
                end,
                foldText = open[questID] and "Hide objectives" or "Show objectives",
                onFold = function()
                    open[questID] = (not open[questID]) and true or nil
                    List:Render()
                end,
                redraw = function() List:Render() end,
            })
        else
            List:QuestClick(questID)
        end
    end
end

-- 2026-11-18 (user): left-click on a quest -
--   click        its quest text (the side panel, or under the quest)
--   Shift-click  route the arrow there / stop
--   Ctrl-click   track / untrack
function List:QuestClick(questID)
    local Core, Routing, State = Q.Core, Q.Routing, Q.State
    if IsShiftKeyDown() then
        if Routing then Routing:ToggleManualQuest(questID) end
        self:Render()
    elseif IsControlKeyDown() then
        State:SetWatched(questID, not State:IsWatched(questID))
    else
        local Details = Q.Details
        if Details and Details:SidePanelOn() then
            Details:Toggle(questID)
        else
            local text = Core:Char("ListText")
            text[questID] = (not text[questID]) and true or nil
            self:Render()
        end
    end
end

-- 2026-11-18 (user): the +/- beside a quest with objectives folds them
-- open or shut - the same as the menu's "Show objectives".
local function expandOnClick(btn)
    local questID = btn:GetParent().questID
    if not questID then return end
    local open = Q.Core:Char("ListOpen")
    open[questID] = (not open[questID]) and true or nil
    List:Render()
end

local function rowOnEnter(row)
    if row.kind == "dquest" or row.kind == "dchain" then return List:DebugTooltip(row) end
    -- 2026-11-17: hovering a quest lights it up on the map.
    local Pins = Q.Pins
    -- 2026-11-22: an objective's row lights up only that objective.
    if Pins and Pins.SetFocus and row.kind ~= "zone" and row.questID then
        Pins:SetFocus(row.questID, row.kind == "objective" and row.objIndex or nil)
    end
    if row.kind == "zone" then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetText(row.zone)
        GameTooltip:AddLine(("%d of %d tracked"):format(row.tracked, row.count), 1, 1, 1)
        GameTooltip:AddLine("Click: fold / unfold    Tick box: track all / none here", 0.6, 0.6, 0.6)
        GameTooltip:Show()
        return
    end
    if row.kind == "text" or row.kind == "note" then return end
    if row.kind == "member" then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetText(row.memberName or "?")
        if row.full then
            GameTooltip:AddLine("Runs Azeroth Atlas: their whole quest log", 1, 1, 1)
        else
            GameTooltip:AddLine("Only the quests you share are known", 1, 1, 1)
        end
        GameTooltip:AddLine("Click: fold / unfold", 0.6, 0.6, 0.6)
        GameTooltip:Show()
        return
    end
    if row.kind == "pquest" and not Q.State:GetQuest(row.questID) then
        GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
        GameTooltip:SetText(row.title or ("Quest " .. tostring(row.questID)))
        GameTooltip:AddLine("Not in your quest log", 0.8, 0.8, 0.8)
        if Q.Party then Q.Party:AddTooltip(row.questID) end
        GameTooltip:Show()
        return
    end
    local q = row.questID and Q.State:GetQuest(row.questID)
    if not q then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    GameTooltip:SetText(q.title)
    local other = Q.Catalog and Q.Catalog:OtherClassQuest(q.questID)
    if other then
        GameTooltip:AddLine(("%s quest - shared with you; it may not be completable as your class"):format(other),
            1, 0.4, 0.4, true)
    end
    for _, o in ipairs(q.objectives) do
        if o.text ~= "" then
            if o.finished then
                GameTooltip:AddLine(o.text, 0.5, 0.75, 0.5)
            else
                GameTooltip:AddLine(o.text, 1, 1, 1)
                local note = Q.Catalog and Q.Catalog:ObjectiveNote(q.questID, o.text)
                if note then GameTooltip:AddLine("  " .. note.tip, 0.4, 0.8, 1, true) end
            end
        end
    end
    if q.ready then GameTooltip:AddLine("Ready to turn in", 0.4, 1, 0.4) end
    local part, total
    if Q.Catalog then part, total = Q.Catalog:GetChainPart(q.questID) end
    if part then GameTooltip:AddLine(("Part %d of %d in a chain"):format(part, total), 0.7, 0.7, 0.7) end
    List.AddDungeonTooltip(q.questID)
    if List.IsDaily(q) then GameTooltip:AddLine("Daily quest", 0.4, 0.7, 1) end
    GameTooltip:AddLine("Quest ID " .. q.questID, 0.6, 0.6, 0.6)
    if Q.Party then Q.Party:AddTooltip(q.questID) end
    if Pins and Pins.MapShown and Pins:MapShown() and (Pins.FocusCount or 0) == 0 then
        GameTooltip:AddLine("Not on the map on show", 0.6, 0.6, 0.6)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: quest text    Shift-click: route here", 0.6, 0.6, 0.6, true)
    GameTooltip:AddLine("Ctrl-click or tick box: track / untrack", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("+ / -: show / hide objectives", 0.6, 0.6, 0.6)
    GameTooltip:AddLine("Right-click: menu    Shift-right-click: link in chat", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function rowOnLeave()
    GameTooltip:Hide()
    if Q.Pins and Q.Pins.SetFocus then Q.Pins:SetFocus(nil) end
end

local function createRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local active = row:CreateTexture(nil, "BACKGROUND")
    active:SetAllPoints()
    active:SetColorTexture(1, 0.82, 0, 0.16)
    active:Hide()
    row.active = active

    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)

    -- A plain tick box: the stock check-button template drags a label
    -- and a 32px hit box along with it.
    local check = CreateFrame("Button", nil, row)
    check:SetSize(CHECK, CHECK)
    local box = check:CreateTexture(nil, "BACKGROUND")
    box:SetAllPoints()
    box:SetColorTexture(0, 0, 0, 0.55)
    local edge = check:CreateTexture(nil, "BORDER")
    edge:SetPoint("TOPLEFT", -1, 1)
    edge:SetPoint("BOTTOMRIGHT", 1, -1)
    edge:SetColorTexture(0.5, 0.5, 0.5, 0.6)
    edge:SetDrawLayer("BACKGROUND", -1)
    local tick = check:CreateTexture(nil, "ARTWORK")
    tick:SetPoint("TOPLEFT", -3, 3)
    tick:SetPoint("BOTTOMRIGHT", 3, -3)
    tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check.tick = tick
    check:SetScript("OnClick", checkOnClick)
    check:SetScript("OnEnter", function(c) rowOnEnter(c:GetParent()) end)
    check:SetScript("OnLeave", rowOnLeave)
    row.check = check

    -- 2026-11-18: +/- left of a quest's tick box (List:Render shows it).
    local expand = CreateFrame("Button", nil, row)
    expand:SetSize(EXPAND_W, CHECK)
    expand:SetPoint("TOPLEFT", 0, -2)
    local sign = expand:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    sign:SetPoint("CENTER", 0, 1)
    sign:SetTextColor(0.75, 0.75, 0.75)
    expand.sign = sign
    local glow = expand:CreateTexture(nil, "HIGHLIGHT")
    glow:SetAllPoints()
    glow:SetColorTexture(1, 1, 1, 0.12)
    expand:SetScript("OnClick", expandOnClick)
    expand:Hide()
    row.expand = expand

    local text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    if text.SetWordWrap then text:SetWordWrap(true) end
    row.text = text

    local right = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    right:SetPoint("TOPRIGHT", -2, -2)
    right:SetWidth(RIGHT_W)
    right:SetJustifyH("RIGHT")
    right:SetTextColor(0.65, 0.65, 0.65)
    row.right = right

    row:SetScript("OnClick", rowOnClick)
    row:SetScript("OnEnter", rowOnEnter)
    row:SetScript("OnLeave", rowOnLeave)
    return row
end

function List:AcquireRow(index)
    local row = self.Rows[index]
    if not row then
        row = createRow(self.Child)
        self.Rows[index] = row
    end
    return row
end

-- Lays a row out at offset y; returns its height. `state` for the tick
-- box: true, false, "some", or nil for no box.
-- `gap`: extra room between the tick box and the text (a quest's +/-).
local function placeRow(row, parent, y, width, indent, fontObject, text, rightText, state, gap)
    row.expand:Hide()
    width = width - LEFT_PAD
    local check = row.check
    if state == nil then
        check:Hide()
    else
        check:ClearAllPoints()
        check:SetPoint("TOPLEFT", indent, -2)
        check:Show()
        if state then
            check.tick:Show()
            check.tick:SetDesaturated(state == "some")
            check.tick:SetAlpha(state == "some" and 0.5 or 1)
        else
            check.tick:Hide()
        end
    end

    local textX = indent + (state ~= nil and TEXT_X or 0) + (gap or 0)
    row.text:SetFontObject(fontObject)
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", textX, -2)
    row.text:SetWidth(math.max(40, width - textX - (rightText and RIGHT_W or 0) - 2))
    row.text:SetText(text)
    row.right:SetText(rightText or "")

    local h = floor((row.text:GetStringHeight() or 10) + 0.5) + 5
    if h < CHECK + 4 then h = CHECK + 4 end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", LEFT_PAD, -y)
    row:SetSize(width, h)
    row:Show()
    return h
end

local function distanceText(entry)
    if not entry or not entry.res then return nil end
    if entry.far then return "far" end
    if not entry.yards then return nil end
    if entry.res.inside then return "here" end
    if entry.yards >= 1000 then return ("%.1fk"):format(entry.yards / 1000) end
    return ("%d yd"):format(floor(entry.yards + .5))
end

---------------------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------------------

---------------------------------------------------------------------------------------
-- Party view (2026-11-18, user request, from Carbonite's quest list
-- Party tab: "See your party members' quest logs, or only the quests
-- you share"). One foldable header per group member, then their quests
-- (Party:GetMemberLogs). "Shared only" keeps just the quests you have
-- too. A quest you have is clickable like on your own list.
---------------------------------------------------------------------------------------

-- 2026-11-18 (user request, from Carbonite: quest IDs, chain parts,
-- dailies).
local DAILY = (Enum and Enum.QuestFrequency and Enum.QuestFrequency.Daily) or _G.LE_QUEST_FREQUENCY_DAILY or 1
local function isDaily(q)
    return q and (q.frequency == DAILY or q.frequency == true)
end
List.IsDaily = isDaily

-- A quest whose chain leads to a dungeon (2026-11-19, user: "put a leatrix
-- dungeon icon and a chain icon on its title line after the quest title"):
-- Leatrix's dungeon icon (the game's "Dungeon" atlas, as
-- Map/DungeonPins.lua draws entrances) and our chain (Gfx/QuestChain.tga,
-- Tools/make_chain_icon.py) after the title; the dungeon's name is in the
-- row's tooltip. Settings > Quests, "Flag quest chains..." (ListShowDungeon).
-- 2026-11-22 (user: "no dont use this get rid of it, its also buggy and
-- shows different for different quest on different loads. we will make
-- notes to dungeon quest if they are done outside the dungeon only"): quests
-- done in a dungeon are no longer flagged - the key before the title and
-- the [Dungeon] after it are gone. Most dungeon quests are done inside;
-- the ones that aren't get a note (QuestDBManual.lua's ObjectiveNotes).
local CHAIN_ICONS
local function chainIcons()
    if not CHAIN_ICONS then
        local atlas = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo("Dungeon")
        local dungeon = atlas and "|A:Dungeon:14:14|a"
            or "|TInterface\\Icons\\INV_Misc_Bone_Skull_02:14:14:0:0:64:64:5:59:5:59|t"
        CHAIN_ICONS = " " .. dungeon .. "|TInterface\\AddOns\\AzerothAtlas\\Gfx\\QuestChain:14:14|t"
    end
    return CHAIN_ICONS
end
-- "chain", dungeon name for a quest whose chain leads to a dungeon, or nil.
local function dungeonFlags(questID)
    if Q.Core:Opt("ListShowDungeon") == false or not Q.Catalog or not Q.Catalog.GetChainDungeon then return nil end
    local _, name = Q.Catalog:GetChainDungeon(questID)
    if name then return "chain", name end
    return nil
end
List.DungeonFlags = dungeonFlags

-- The chain's dungeon for a quest row's tooltip (journal and tracker).
function List.AddDungeonTooltip(questID)
    local kind, dname = dungeonFlags(questID)
    if kind == "chain" then
        GameTooltip:AddLine("Part of the chain to " .. dname, 0.75, 0.6, 1)
    end
end

-- " (part 2/4)", " #1234", " (Daily)" after a title, as set.
local function titleExtras(questID, q)
    local s = ""
    if dungeonFlags(questID) == "chain" then s = s .. chainIcons() end
    -- 2026-11-18: a class quest shared with another class.
    local other = Q.Catalog and Q.Catalog:OtherClassQuest(questID)
    if other then s = s .. (" |cffff6060(%s quest)|r"):format(other) end
    if isDaily(q) then s = s .. " |cff66b3ff(Daily)|r" end
    if Q.Core:Opt("ListShowChain") ~= false and Q.Catalog then
        local part, total = Q.Catalog:GetChainPart(questID)
        if part then s = s .. (" |cff9d9d9d(part %d/%d)|r"):format(part, total) end
        -- 2026-11-28 (user): which parts are done in the dungeon, for a chain
        -- that leads to one - "(part 4 in dungeon)", "(part 4-5 in dungeon)".
        if part and Q.Catalog.GetChainDungeonParts and dungeonFlags(questID) == "chain" then
            local a, b = Q.Catalog:GetChainDungeonParts(questID)
            if a then
                s = s .. (a == b and " |cff9d9d9d(part %d in dungeon)|r" or " |cff9d9d9d(part %d-%d in dungeon)|r"):format(a, b)
            end
        end
    end
    if Q.Core:Opt("ListShowIDs") then s = s .. (" |cff9d9d9d#%d|r"):format(questID) end
    return s
end
-- The tracker uses the same extras (2026-11-18, user: "on the tracker its
-- not showing part # of #").
List.TitleExtras = titleExtras

local function formatSeconds(sec)
    sec = math.floor(sec or 0)
    local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
    if h > 0 then return ("%dh %dm"):format(h, m) end
    return ("%dm"):format(m)
end

-- "Dailies: 3 done today, reset in 5h 12m", or nil when there's nothing
-- daily to speak of (no daily in the log and none done).
function List:DailyLine()
    local done = _G.GetDailyQuestsCompleted and _G.GetDailyQuestsCompleted() or 0
    local inLog = 0
    for _, q in ipairs(Q.State.Quests) do
        if isDaily(q) then inLog = inLog + 1 end
    end
    if done == 0 and inLog == 0 then return nil end
    local reset = (C_DateAndTime and C_DateAndTime.GetSecondsUntilDailyReset and C_DateAndTime.GetSecondsUntilDailyReset())
        or (_G.GetQuestResetTime and _G.GetQuestResetTime())
    local s = ("Dailies: %d done today, %d in your log"):format(done, inLog)
    if reset and reset > 0 then s = s .. ", reset in " .. formatSeconds(reset) end
    return s
end

-- 2026-11-18 (user request, from Carbonite): the search box. True when
-- the quest matches what's typed (no search: everything matches) -
-- its title, its zone heading or any objective, ignoring case.
local function matches(search, title, group, objectives)
    if not search then return true end
    if title and title:lower():find(search, 1, true) then return true end
    if group and group:lower():find(search, 1, true) then return true end
    for _, o in ipairs(objectives or {}) do
        if o.text and o.text:lower():find(search, 1, true) then return true end
    end
    return false
end

local function questTitleAndLevel(questID)
    local q = Q.State:GetQuest(questID)
    if q then return q.title, q.level end
    local Catalog = Q.Catalog
    local h = Catalog and Catalog.GetHeader and Catalog:GetHeader(questID)
    local title = Q.Api:GetTitle(questID) or (h and h.name)
    return title or ("Quest #" .. questID), h and h.level or 0
end

function List:RenderParty(width)
    local Core, Pins, State, Party = Q.Core, Q.Pins, Q.State, Q.Party
    local child = self.Child
    local folded = Core:Char("ListFolded")
    local sharedOnly = Core:Opt("ListPartySharedOnly") == true
    local used, y = 0, 2

    local function note(text)
        used = used + 1
        local row = self:AcquireRow(used)
        row.kind, row.zone, row.questID = "note", nil, nil
        y = y + placeRow(row, child, y, width, QUEST_INDENT, GameFontHighlightSmall, text, nil, nil)
        row.text:SetTextColor(0.65, 0.65, 0.65)
        row.text:SetAlpha(1)
        row.active:Hide()
    end

    local members = Party and Party:GetMemberLogs() or {}
    if #members == 0 then
        note(IsInGroup() and "Waiting for your group..." or "You're not in a group.")
    end
    for _, m in ipairs(members) do
        local key = "party:" .. m.name
        local quests = {}
        for _, id in ipairs(m.quests) do
            local mine = State:GetQuest(id)
            if (not sharedOnly or mine) and matches(self.Search, questTitleAndLevel(id), nil,
                mine and mine.objectives) then
                quests[#quests + 1] = id
            end
        end

        used = used + 1
        local row = self:AcquireRow(used)
        row.kind, row.zone, row.questID = "member", key, nil
        row.memberName, row.full = m.name, m.full
        local c = m.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[m.class]
        local name = c and ("|cff%02x%02x%02x%s|r"):format(c.r * 255, c.g * 255, c.b * 255, m.name) or m.name
        local label = ("|cffa0a0a0%s|r %s"):format(folded[key] and "+" or "-", name)
        if m.level and m.level > 0 then label = label .. (" |cffa0a0a0%d|r"):format(m.level) end
        y = y + placeRow(row, child, y, width, 0, GameFontNormal, label,
            ("%d %s"):format(#quests, (sharedOnly or not m.full) and "shared" or "quests"), nil)
        row.text:SetTextColor(1, 0.82, 0)
        row.active:Hide()

        if not folded[key] or self.Search then
            if not m.full then note("Not running Azeroth Atlas - only the quests you share.") end
            if #quests == 0 then note("No quests to show.") end
            -- Sorted by level, then title.
            local rows = {}
            for _, id in ipairs(quests) do
                local title, level = questTitleAndLevel(id)
                rows[#rows + 1] = { id = id, title = title, level = level or 0 }
            end
            table.sort(rows, function(a, b)
                if a.level ~= b.level then return a.level < b.level end
                return a.title < b.title
            end)
            for _, r in ipairs(rows) do
                used = used + 1
                local qrow = self:AcquireRow(used)
                qrow.kind, qrow.zone, qrow.questID, qrow.title = "pquest", nil, r.id, r.title
                local mine = State:GetQuest(r.id) ~= nil
                y = y + placeRow(qrow, child, y, width, QUEST_INDENT, GameFontNormalSmall,
                    Pins:ColoredTitle(r.level, r.title, r.id) .. titleExtras(r.id, State:GetQuest(r.id)),
                    mine and "|cff66ff66you too|r" or nil, nil)
                qrow.text:SetAlpha(mine and 1 or 0.7)
                qrow.active:Hide()
            end
        end
        y = y + 4
    end

    for n = used + 1, #self.Rows do self.Rows[n]:Hide() end
    child:SetHeight(math.max(y, 1))
    self.Summary:SetText(("%d in your group"):format(#members))
    self.Win:SetTitle("Quest Journal - Party")
end

function List:SetView(view)
    Q.Core:SetOpt("ListView", view)
    self:UpdateBar()
    self:Render()
end

function List:UpdateTrackerButton()
    local b = self.TrackerBtn
    if not b then return end
    local up = Q.Core:Opt("TrackerShown") and not Q.Core:Opt("TrackerCollapsed")
    if up then b.text:SetTextColor(1, 0.82, 0) else b.text:SetTextColor(0.6, 0.6, 0.6) end
end

-- 2026-11-28: the window's tabs - "Quest Journal" (everything below) and
-- "Dungeon Journal" (DungeonJournal.lua, which takes the window's content
-- over while it's selected).
function List:Tab()
    return Q.Core:Opt("ListTab") == "dungeons" and "dungeons" or "quests"
end

function List:PaintTabs()
    for _, tab in ipairs(self.Tabs or {}) do
        local on = tab.id == self:Tab()
        if tab.SetBackdropColor then
            tab:SetBackdropColor(on and 0.16 or 0.05, on and 0.14 or 0.05, on and 0.08 or 0.05, 0.95)
            tab:SetBackdropBorderColor(on and 0.8 or 0.35, on and 0.65 or 0.35, on and 0.2 or 0.35, 1)
        end
        if on then tab.text:SetTextColor(1, 0.82, 0) else tab.text:SetTextColor(0.65, 0.65, 0.65) end
    end
end

function List:SetTab(id)
    id = (id == "dungeons") and "dungeons" or "quests"
    if Q.Core:Opt("ListTab") ~= id then Q.Core:SetOpt("ListTab", id) end
    if not self.Win then return end
    self:PaintTabs()
    local dj = Q.DungeonJournal and Q.DungeonJournal:Build(self.Win.content)
    local quests = id == "quests"
    for _, w in ipairs(self.QuestWidgets or {}) do w:SetShown(quests) end
    if dj then dj:SetShown(not quests) end
    if quests then
        self:UpdateBar()
        self:Render()
    else
        self.Win:SetTitle("Dungeon Journal")
        Q.DungeonJournal:Render()
    end
end

function List:UpdateBar()
    if self:Tab() == "dungeons" then return end
    local debug = Q.Debug and Q.Debug:IsOn()
    local party = not debug and Q.Core:Opt("ListView") == "party"
    if self.TrackAllBtn then self.TrackAllBtn:SetShown(not party and not debug) end
    if self.TrackNoneBtn then self.TrackNoneBtn:SetShown(not party and not debug) end
    if self.SharedBtn then
        self.SharedBtn:SetShown(party)
        self.SharedBtn:SetText(Q.Core:Opt("ListPartySharedOnly") and "Show all" or "Shared only")
    end
    if self.ViewBtn then
        self.ViewBtn:SetShown(not debug)
        self.ViewBtn:SetText(party and "My quests" or "Party")
    end
    if self.Summary then self.Summary:SetShown(not debug) end
    for _, b in ipairs(self.DebugButtons or {}) do b:SetShown(debug and true or false) end
    if debug and self.DebugZoneBtn then
        local key = Q.Debug:CurrentZone()
        self.DebugZoneBtn:SetText((key and Q.Debug:ZoneName(key) or "Pick a zone") .. " |cffa0a0a0v|r")
        self.DebugFactionBtn:SetText(Q.Debug:Settings().both and "All sides" or "My side")
        local n = Q.Debug:NumTicked()
        self.DebugClearBtn:SetText(n > 0 and ("Clear " .. n) or "Clear")
        self.DebugClearBtn:SetEnabled(n > 0)
    end
    if self.SearchBox and self.SearchBox.Instructions then
        self.SearchBox.Instructions:SetText(debug and "Search this zone, or type a quest ID"
            or "Search quests, zones, objectives")
    end
end

function List:Render()
    local win = self.Win
    if not win or not win:IsShown() then return end
    if self:Tab() == "dungeons" then return end
    -- 2026-11-22: quest debug mode (QuestDebug.lua) browses the database instead.
    if Q.Debug and Q.Debug:IsOn() then
        local width = win:GetWidth() - 16 - SCROLLBAR_W
        self.Child:SetWidth(width)
        return self:RenderDebug(width)
    end
    if Q.Core:Opt("ListView") == "party" then
        local width = win:GetWidth() - 16 - SCROLLBAR_W
        self.Child:SetWidth(width)
        return self:RenderParty(width)
    end

    local State, Routing, Core, Pins = Q.State, Q.Routing, Q.Core, Q.Pins
    local child = self.Child
    local width = win:GetWidth() - 16 - SCROLLBAR_W
    child:SetWidth(width)

    local quests = {}
    local search = self.Search
    for _, q in ipairs(State.Quests) do
        if matches(search, q.title, q.group, q.objectives) then quests[#quests + 1] = q end
    end
    table.sort(quests, function(a, b)
        if a.level ~= b.level then return a.level < b.level end
        if a.title ~= b.title then return a.title < b.title end
        return a.questID < b.questID
    end)
    local groups = State:GroupQuests(quests)
    table.sort(groups, function(a, b)
        -- "Other" (no heading known) goes last.
        if (a.name == State.NO_GROUP) ~= (b.name == State.NO_GROUP) then return b.name == State.NO_GROUP end
        return a.name < b.name
    end)

    local info = (Routing and Routing.QuestInfo) or {}
    local target = Routing and Routing.Target
    local activeQuest = target and target.kind == "quest" and target.questID or nil
    local folded = Core:Char("ListFolded")
    local open = Core:Char("ListOpen")
    local textOpen = Core:Char("ListText")
    local dungeons = dungeonNames()

    local used, y, trackedTotal = 0, 2, 0
    local daily = self:DailyLine()
    if daily then
        used = used + 1
        local row = self:AcquireRow(used)
        row.kind, row.zone, row.questID = "note", nil, nil
        y = y + placeRow(row, child, y, width, 0, GameFontHighlightSmall, daily, nil, nil) + 2
        row.text:SetTextColor(0.4, 0.7, 1)
        row.text:SetAlpha(1)
        row.active:Hide()
    end
    for _, group in ipairs(groups) do
        local tracked = 0
        for _, q in ipairs(group.quests) do
            if State:IsWatched(q.questID) then tracked = tracked + 1 end
        end
        trackedTotal = trackedTotal + tracked
        local count = #group.quests

        used = used + 1
        local row = self:AcquireRow(used)
        row.kind, row.zone, row.questID, row.count, row.tracked = "zone", group.name, nil, count, tracked
        local state = (tracked == count) or (tracked > 0 and "some") or false
        local label = ("|cffa0a0a0%s|r %s%s"):format(folded[group.name] and "+" or "-", group.name,
            dungeons[group.name] and " |cff66b3ff(dungeon)|r" or "")
        y = y + placeRow(row, child, y, width, 0, GameFontNormal, label,
            ("%d / %d"):format(tracked, count), state)
        row.text:SetTextColor(1, 0.82, 0)
        row.active:Hide()

        -- While searching every heading with a match is open.
        if not folded[group.name] or search then
            for _, q in ipairs(group.quests) do
                local questID = q.questID
                local watched = State:IsWatched(questID)
                used = used + 1
                local qrow = self:AcquireRow(used)
                qrow.kind, qrow.zone, qrow.questID = "quest", nil, questID

                local title = Pins:ColoredTitle(q.level, q.title, questID)
                if q.isFailed then
                    title = title .. " |cffff4040(Failed)|r"
                elseif q.ready then
                    title = title .. " |cff66ff66(Complete)|r"
                end
                title = title .. titleExtras(questID, q)
                if Q.Party then title = title .. Q.Party:Badge(questID) end
                y = y + placeRow(qrow, child, y, width, QUEST_INDENT, GameFontNormalSmall, title,
                    distanceText(info[questID]) or (not watched and "untracked") or nil, watched, EXPAND_W)
                qrow.text:SetAlpha(watched and 1 or 0.6)
                if questID == activeQuest or (Q.Details and Q.Details:IsShowing(questID)) then
                    qrow.active:Show()
                else
                    qrow.active:Hide()
                end
                -- +/- when the quest has objectives to show.
                local hasObjectives = false
                for _, o in ipairs(q.objectives) do
                    if o.text ~= "" then hasObjectives = true break end
                end
                if hasObjectives then
                    qrow.expand:ClearAllPoints()
                    qrow.expand:SetPoint("TOPLEFT", qrow, "TOPLEFT", QUEST_INDENT + TEXT_X - 4, -2)
                    qrow.expand.sign:SetText(open[questID] and "-" or "+")
                    qrow.expand:Show()
                end

                if open[questID] then
                    local any = false
                    for oi, o in ipairs(q.objectives) do
                        if o.text ~= "" then
                            any = true
                            used = used + 1
                            local orow = self:AcquireRow(used)
                            orow.kind, orow.zone, orow.questID = "objective", nil, questID
                            orow.objIndex = oi
                            local tag = (not o.finished and Q.Catalog) and Q.Catalog:ObjectiveTag(questID, o.text) or ""
                            y = y + placeRow(orow, child, y, width, OBJECTIVE_INDENT,
                                GameFontHighlightSmall, o.text .. tag, nil, nil) - 3
                            if o.finished then
                                orow.text:SetTextColor(0.5, 0.7, 0.5)
                            else
                                orow.text:SetTextColor(0.9, 0.9, 0.9)
                            end
                            orow.text:SetAlpha(1)
                            orow.active:Hide()
                        end
                    end
                    if not any then
                        used = used + 1
                        local orow = self:AcquireRow(used)
                        orow.kind, orow.zone, orow.questID = "objective", nil, questID
                        orow.objIndex = nil
                        y = y + placeRow(orow, child, y, width, OBJECTIVE_INDENT, GameFontHighlightSmall,
                            q.ready and "Ready to turn in." or "No listed objectives.", nil, nil) - 3
                        orow.text:SetTextColor(0.7, 0.7, 0.7)
                        orow.text:SetAlpha(1)
                        orow.active:Hide()
                    end
                    y = y + 4
                end

                -- 2026-11-16: the quest's own text, as Blizzard's quest
                -- log shows it (opened from the quest menu).
                if textOpen[questID] and not (Q.Details and Q.Details:SidePanelOn()) then
                    local desc, summary = Q.Api:GetQuestText(questID)
                    local function textRow(s, font, r, g, b, after)
                        used = used + 1
                        local trow = self:AcquireRow(used)
                        trow.kind, trow.zone, trow.questID = "text", nil, questID
                        y = y + placeRow(trow, child, y, width, OBJECTIVE_INDENT, font, s, nil, nil) + after
                        trow.text:SetTextColor(r, g, b)
                        trow.text:SetAlpha(1)
                        trow.active:Hide()
                    end
                    textRow("Quest Objectives", GameFontNormalSmall, 1, 0.82, 0, -4)
                    textRow(summary or "-", GameFontHighlightSmall, 0.92, 0.88, 0.78, 2)
                    textRow("Description", GameFontNormalSmall, 1, 0.82, 0, -4)
                    textRow(desc or "The game gave no text for this quest.", GameFontHighlightSmall,
                        0.92, 0.88, 0.78, 6)
                end
            end
        end
        y = y + 4
    end

    for n = used + 1, #self.Rows do self.Rows[n]:Hide() end
    child:SetHeight(math.max(y, 1))

    local total = #State.Quests
    if total == 0 then
        self.Summary:SetText(State.Scanned and "No quests in your log" or "Reading quest log...")
    elseif search then
        self.Summary:SetText(("%d of %d match"):format(#quests, total))
    else
        self.Summary:SetText(("%d quests, %d tracked"):format(total, trackedTotal))
    end
    win:SetTitle("Quest Journal")
end

---------------------------------------------------------------------------------------
-- Quest debug mode (2026-11-22, QuestDebug.lua): the database by zone,
-- chains together, a tick box per quest to simulate having it.
---------------------------------------------------------------------------------------

function List:OpenDebugRegions(btn)
    local BigMap = AzerothAtlas.Modules.Map.BigMap
    local Debug = Q.Debug
    local index = Debug and Debug:Index()
    if not (BigMap and BigMap.OpenMenu and index) then return end
    local both = Debug:Settings().both
    local current = Debug:CurrentZone()
    local currentRegion = current and Debug:RegionOfZone(current)
    local items = { { "Pick a region", nil, false, true } }
    for _, region in ipairs(index.regions) do
        local zones = Debug:ZonesIn(region, both)
        if #zones > 0 then
            items[#items + 1] = { ("%s (%d)"):format(region, #zones), function()
                self:OpenDebugZones(btn, region)
            end, region == currentRegion }
        end
    end
    BigMap.OpenMenu(btn, items)
end

function List:OpenDebugZones(btn, region)
    local BigMap = AzerothAtlas.Modules.Map.BigMap
    local Debug = Q.Debug
    local current = Debug:CurrentZone()
    local items = { { "< Regions", function() self:OpenDebugRegions(btn) end }, { region, nil, false, true } }
    for _, z in ipairs(Debug:ZonesIn(region, Debug:Settings().both)) do
        items[#items + 1] = { ("%s (%d)"):format(z.name, z.count), function()
            if self.SearchBox then self.SearchBox:SetText("") end
            Debug:SetZone(z.key)
        end, z.key == current }
    end
    BigMap.OpenMenu(btn, items)
end

-- Tick box: a quest on / off; a chain heading: the whole chain here.
function List:DebugTick(row)
    local Debug = Q.Debug
    if row.kind == "dchain" then
        local all = true
        for _, id in ipairs(row.quests) do
            if not Debug:IsTicked(id) then all = false end
        end
        local sims = Debug:Sims()
        for _, id in ipairs(row.quests) do
            if all then sims[id] = nil else sims[id] = sims[id] or { zone = row.zone } end
        end
        Debug:SetSimulated(row.quests[1], not all, row.zone)
    else
        Debug:SetSimulated(row.questID, not Debug:IsTicked(row.questID), row.zone)
    end
end

--   Click / tick box     simulate the quest (or stop)
--   Shift-click          route the arrow to it
--   Right-click          its objectives done / not done
function List:DebugClick(row, button)
    local Debug, Routing = Q.Debug, Q.Routing
    if row.kind == "dchain" then return self:DebugTick(row) end
    local id = row.questID
    if button == "RightButton" then
        if not Debug:IsTicked(id) then Debug:SetSimulated(id, true, row.zone) end
        Debug:SetReady(id, not Debug:IsReady(id))
    elseif IsShiftKeyDown() then
        if not Debug:IsTicked(id) then Debug:SetSimulated(id, true, row.zone) end
        if Routing then Routing:ToggleManualQuest(id) end
    else
        self:DebugTick(row)
    end
end

local function endpointLine(label, questID, useEnd)
    local Catalog = Q.Catalog
    local list = Catalog:GetEndpoints(questID, useEnd)
    if not list then
        GameTooltip:AddLine(label .. ": |cffff6060no position|r", 0.9, 0.9, 0.9)
        return
    end
    for i, se in ipairs(list) do
        local name, zone, x, y = Catalog:UnpackSE(se)
        local where = (zone ~= 0 and (x > 0 or y > 0)) and ("%d  %.1f, %.1f"):format(zone, x, y)
            or "|cffff6060no position|r"
        GameTooltip:AddLine(("%s: %s  |cff9d9d9d%s|r"):format(i == 1 and label or "  or", tostring(name), where),
            0.9, 0.9, 0.9)
    end
end

function List:DebugTooltip(row)
    local Catalog = Q.Catalog
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    if row.kind == "dchain" then
        GameTooltip:SetText(row.label or "Chain")
        GameTooltip:AddLine(("%d quests here, %d in the chain in all"):format(#row.quests, row.size or #row.quests), 1, 1, 1)
        GameTooltip:AddLine("Click or tick box: simulate them all / none", 0.6, 0.6, 0.6)
        GameTooltip:Show()
        return
    end
    local id = row.questID
    local h = Catalog:GetHeader(id)
    if not h then return end
    -- Hovering lights the quest up on the map, as in the normal list.
    if Q.Pins and Q.Pins.SetFocus then Q.Pins:SetFocus(id) end
    GameTooltip:SetText(h.name)
    local side = (h.side == 1 and "Alliance") or (h.side == 2 and "Horde") or "both sides"
    GameTooltip:AddLine(("Level %d (from %d), %s, quest %d"):format(h.level, h.minLevel, side, id), 1, 1, 1)
    local part, total = Catalog:GetChainPart(id)
    if part then GameTooltip:AddLine(("Part %d of %d in a chain"):format(part, total), 0.7, 0.7, 0.7) end
    List.AddDungeonTooltip(id)
    if Q.Api:IsFlaggedCompleted(id) then GameTooltip:AddLine("You've done this quest", 0.4, 1, 0.4) end
    local live = Q.State.ById[id]
    if live and not live.simulated then
        GameTooltip:AddLine("In your quest log - the real one is shown", 1, 0.82, 0)
    end
    GameTooltip:AddLine(" ")
    endpointLine("Giver", id, false)
    endpointLine("Turn-in", id, true)
    local n = Catalog:GetNumObjectives(id)
    if n == 0 then
        local hold = Catalog:QuestHoldNote(id)
        GameTooltip:AddLine(hold and ("No objectives; note: " .. hold.note) or "No objectives in the data",
            0.9, 0.9, 0.9, true)
    end
    for i = 1, n do
        local geo = Catalog:GetObjectiveGeo(id, i)
        local where
        if geo and geo.n > 0 then
            where = ("%d location%s"):format(geo.n, geo.n == 1 and "" or "s")
        elseif geo and geo.dungeons then
            where = "inside a dungeon"
        else
            where = "|cffff6060no location|r"
        end
        GameTooltip:AddLine(("Objective %d: %s - %s"):format(i, tostring(geo and geo.name or "?"), where),
            0.9, 0.9, 0.9, true)
    end
    local c = Q.Collector and Q.Collector:Combined(id)
    if c then
        local spots, givers = 0, 0
        for _, o in pairs(c.obj) do for _ in pairs(o.cells) do spots = spots + 1 end end
        for _ in pairs(c.start) do givers = givers + 1 end
        for _ in pairs(c.finish) do givers = givers + 1 end
        GameTooltip:AddLine(("Recorded: %d givers / turn-ins, %d objective spots"):format(givers, spots), 0.4, 0.8, 1)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: simulate having it    Shift-click: route there", 0.6, 0.6, 0.6, true)
    GameTooltip:AddLine("Right-click: objectives done / not done", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function yardsText(entry)
    if not entry or not entry.yards then return nil end
    if entry.yards >= 1000 then return ("%.1fk"):format(entry.yards / 1000) end
    return ("%d yd"):format(floor(entry.yards + .5))
end

function List:RenderDebug(width)
    local Debug, Catalog, Pins, Api, State = Q.Debug, Q.Catalog, Q.Pins, Q.Api, Q.State
    local child = self.Child
    local used, y = 0, 2
    local function note(text)
        used = used + 1
        local row = self:AcquireRow(used)
        row.kind, row.zone, row.questID = "note", nil, nil
        y = y + placeRow(row, child, y, width, 0, GameFontHighlightSmall, text, nil, nil) + 2
        row.text:SetTextColor(0.8, 0.8, 0.8)
        row.text:SetAlpha(1)
        row.active:Hide()
    end

    local index = Debug:Index()
    local settings = Debug:Settings()
    local key = Debug:CurrentZone()
    local search = self.Search
    -- A quest ID typed in: that quest alone, wherever it is.
    local searchId = search and tonumber(search:match("^%s*(%d+)%s*$"))
    if searchId and index and index.byQuest[searchId] then key = index.byQuest[searchId] end
    local title = "Quest Journal - Debug"
    if not index then
        note("The quest database is still loading.")
    elseif not key then
        note("Pick a zone or dungeon with the button above. Every quest started there is listed by level, "
            .. "chains together. Tick a quest to see the map, tracker and arrow as if you had it.")
    else
        local zoneName = Debug:ZoneName(key)
        local groups, total = Debug:ZoneGroups(key, settings.both or searchId ~= nil, (not searchId) and search or nil)
        if searchId then
            total = 0
            for _, g in ipairs(groups) do
                local keep = {}
                for _, id in ipairs(g.quests) do
                    if id == searchId then keep[1] = id; total = 1 end
                end
                g.quests = keep
            end
        end
        local info = (Q.Routing and Q.Routing.QuestInfo) or {}
        local target = Q.Routing and Q.Routing.Target
        local activeQuest = target and target.kind == "quest" and target.questID or nil
        local ticked = 0
        for _, g in ipairs(groups) do
            if #g.quests > 0 then
                local indent = 0
                if g.size > 1 then
                    local on = 0
                    for _, id in ipairs(g.quests) do
                        if Debug:IsTicked(id) then on = on + 1 end
                    end
                    local first = Catalog:GetHeader(g.quests[1])
                    used = used + 1
                    local row = self:AcquireRow(used)
                    row.kind, row.zone, row.questID = "dchain", zoneName, nil
                    row.quests, row.size, row.label = g.quests, g.size, first and first.name
                    local state = (on == #g.quests) or (on > 0 and "some") or false
                    local count = g.size > #g.quests and ("%d of %d"):format(#g.quests, g.size) or tostring(#g.quests)
                    y = y + placeRow(row, child, y, width, 0, GameFontNormalSmall,
                        ("|cffa0a0a0Chain:|r %s"):format(first and first.name or "?"), count, state)
                    row.text:SetTextColor(0.75, 0.6, 1)
                    row.text:SetAlpha(1)
                    row.active:Hide()
                    indent = QUEST_INDENT
                end
                for _, id in ipairs(g.quests) do
                    local h = Catalog:GetHeader(id)
                    local on = Debug:IsTicked(id)
                    if on then ticked = ticked + 1 end
                    local text = Pins:ColoredTitle(h.level, h.name, id) .. titleExtras(id, nil)
                    if settings.both or searchId then
                        if h.side == 1 then
                            text = text .. " |cff4080ff(A)|r"
                        elseif h.side == 2 then
                            text = text .. " |cffff4040(H)|r"
                        end
                    end
                    if on and Debug:IsReady(id) then text = text .. " |cff66ff66(objectives done)|r" end
                    local right
                    local live = State.ById[id]
                    if live and not live.simulated then
                        right = "in log"
                    elseif Api:IsFlaggedCompleted(id) then
                        right = "done"
                    elseif on then
                        right = yardsText(info[id])
                    end
                    used = used + 1
                    local row = self:AcquireRow(used)
                    row.kind, row.zone, row.questID = "dquest", zoneName, id
                    y = y + placeRow(row, child, y, width, indent, GameFontNormalSmall, text, right, on)
                    row.text:SetAlpha(on and 1 or 0.75)
                    if right == "done" then
                        row.right:SetTextColor(0.4, 0.9, 0.4)
                    else
                        row.right:SetTextColor(0.65, 0.65, 0.65)
                    end
                    if id == activeQuest then row.active:Show() else row.active:Hide() end
                end
                y = y + 3
            end
        end
        if total == 0 then note(search and "Nothing here matches." or "No quests for your side here.") end
        title = ("Quest Journal - Debug: %s (%d, %d on)"):format(zoneName or "?", total, ticked)
    end
    for n = used + 1, #self.Rows do self.Rows[n]:Hide() end
    child:SetHeight(math.max(y, 1))
    self.Win:SetTitle(title)
end

---------------------------------------------------------------------------------------

function List:Create()
    if self.Win then return self.Win end
    local Core = Q.Core

    local anchor = Core:ProfileTable("ListAnchor")
    if not anchor.point then
        anchor.point, anchor.relPoint, anchor.x, anchor.y = "CENTER", "CENTER", 0, 20
    end

    local win = AzerothAtlas.UI.Window:Create{
        name = "AzerothAtlasQuestList",
        title = "Quest Journal",
        width = 340,
        height = 460,
        -- Above the map, which sits in DIALOG strata (2026-11-16).
        strata = "FULLSCREEN_DIALOG",
        dbAnchor = anchor,
        dbSize = Core:ProfileTable("ListSize"),
        resizable = true,
        minWidth = 260,
        minHeight = 180,
        onResizeStop = function() self:Render() end,
    }
    self.Win = win
    AzerothAtlas.UI.Mixins.Resizable.RestoreSize(win)
    AzerothAtlas.UI.Mixins.Draggable.RestoreAnchor(win, UIParent)

    -- 2026-11-22 (user: "give the journal a button to open the tracker"):
    -- "Tracker" in the title bar, beside the close button - as the tracker
    -- has "Journal" in its own. Gold while the tracker is up, grey when not.
    local trackerBtn = CreateFrame("Button", nil, win)
    trackerBtn:SetSize(48, 16)
    trackerBtn:SetPoint("TOPRIGHT", -26, -8)
    trackerBtn.text = trackerBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    trackerBtn.text:SetPoint("CENTER")
    trackerBtn.text:SetText("Tracker")
    trackerBtn:SetScript("OnClick", function()
        if Core:Opt("TrackerShown") and not Core:Opt("TrackerCollapsed") then
            Core:SetOpt("TrackerShown", false)
        else
            Core:SetOpt("TrackerCollapsed", false)
            Core:SetOpt("TrackerShown", true)
        end
    end)
    trackerBtn:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:SetText("Quest Tracker")
        GameTooltip:AddLine("Open the Quest Tracker, or close it if it's open.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    trackerBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    self.TrackerBtn = trackerBtn
    self:UpdateTrackerButton()
    -- Long titles ("Quest Journal - Debug: Elwynn Forest (40, 3 on)") stop
    -- short of the button instead of running under it.
    if win.titleText then
        win.titleText:SetPoint("RIGHT", trackerBtn, "LEFT", -4, 0)
        win.titleText:SetJustifyH("LEFT")
        if win.titleText.SetWordWrap then win.titleText:SetWordWrap(false) end
    end

    local content = win.content

    local function barButton(x, label, onClick)
        local but = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        but:SetSize(76, 20)
        but:SetPoint("TOPLEFT", x, 0)
        but:SetText(label)
        but:SetScript("OnClick", onClick)
        return but
    end
    self.TrackAllBtn = barButton(0, "Track all", function() Q.State:SetGroupWatched(nil, true) end)
    self.TrackNoneBtn = barButton(80, "Track none", function() Q.State:SetGroupWatched(nil, false) end)
    -- 2026-11-18: the party view (List:RenderParty) and its filter.
    self.SharedBtn = barButton(0, "Shared only", function()
        Core:SetOpt("ListPartySharedOnly", not Core:Opt("ListPartySharedOnly"))
        self:UpdateBar()
        self:Render()
    end)
    self.ViewBtn = barButton(160, "Party", function()
        self:SetView(Core:Opt("ListView") == "party" and "mine" or "party")
    end)
    -- 2026-11-22: quest debug mode's bar (QuestDebug.lua).
    self.DebugZoneBtn = barButton(0, "Pick a zone", function(btn) self:OpenDebugRegions(btn) end)
    self.DebugZoneBtn:SetWidth(150)
    self.DebugFactionBtn = barButton(154, "My side", function()
        local s = Q.Debug:Settings()
        s.both = (not s.both) and true or nil
        self:UpdateBar()
        self:Render()
    end)
    self.DebugFactionBtn:SetWidth(62)
    self.DebugClearBtn = barButton(218, "Clear", function() Q.Debug:ClearAll() end)
    self.DebugClearBtn:SetWidth(56)
    local exit = barButton(276, "Exit", function() Q.Debug:SetOn(false) end)
    exit:SetWidth(44)
    self.DebugButtons = { self.DebugZoneBtn, self.DebugFactionBtn, self.DebugClearBtn, exit }
    self:UpdateBar()

    -- 2026-11-18 (user request, from Carbonite): type to filter the list.
    local search = CreateFrame("EditBox", "AzerothAtlasQuestListSearch", content, "SearchBoxTemplate")
    search:SetHeight(20)
    search:SetPoint("TOPLEFT", 6, -24)
    search:SetPoint("TOPRIGHT", -6, -24)
    search:SetAutoFocus(false)
    search:HookScript("OnTextChanged", function(box)
        local text = strtrim(box:GetText() or "")
        local want = text ~= "" and text:lower() or nil
        if want ~= self.Search then
            self.Search = want
            self:Render()
        end
    end)
    search:HookScript("OnEscapePressed", function(box) box:ClearFocus() end)
    search:HookScript("OnEnterPressed", function(box) box:ClearFocus() end)
    if search.Instructions then search.Instructions:SetText("Search quests, zones, objectives") end
    self.SearchBox = search

    local summary = content:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    summary:SetPoint("TOPRIGHT", -4, -5)
    summary:SetPoint("TOPLEFT", 240, -5)     -- clear of the bar's buttons
    summary:SetJustifyH("RIGHT")
    if summary.SetWordWrap then summary:SetWordWrap(false) end
    summary:SetTextColor(0.7, 0.7, 0.7)
    self.Summary = summary

    local scroll = Widget.CreateScrollFrame(content, "AzerothAtlasQuestListScroll")
    scroll:SetPoint("TOPLEFT", 0, -TOP_BAR_H)
    scroll:SetPoint("BOTTOMRIGHT", -SCROLLBAR_W, 4)
    self.Scroll = scroll
    self.Child = scroll.ScrollChild

    -- 2026-11-28: the tabs, hanging under the window as the game's own do.
    self.QuestWidgets = { search, summary, scroll }
    for _, b in ipairs({ self.TrackAllBtn, self.TrackNoneBtn, self.SharedBtn, self.ViewBtn }) do
        table.insert(self.QuestWidgets, b)
    end
    for _, b in ipairs(self.DebugButtons) do table.insert(self.QuestWidgets, b) end
    -- 2026-11-28 (user: "tabs overlap"): our own fixed-width tabs - the
    -- game's PanelTabButtonTemplate sized them wrong on this client.
    self.Tabs = {}
    local TAB_W, TAB_H = 118, 22
    local prevTab
    for _, spec in ipairs({ { id = "quests", label = "Quest Journal" }, { id = "dungeons", label = "Dungeon Journal" } }) do
        local tab = CreateFrame("Button", nil, win, "BackdropTemplate")
        tab:SetSize(TAB_W, TAB_H)
        if prevTab then
            tab:SetPoint("LEFT", prevTab, "RIGHT", 4, 0)
        else
            tab:SetPoint("TOPLEFT", win, "BOTTOMLEFT", 8, 1)
        end
        if tab.SetBackdrop then
            tab:SetBackdrop({
                bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8",
                edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 },
            })
        end
        tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        tab.text:SetPoint("CENTER", 0, 1)
        tab.text:SetText(spec.label)
        local hl = tab:CreateTexture(nil, "HIGHLIGHT")
        hl:SetPoint("TOPLEFT", 1, -1)
        hl:SetPoint("BOTTOMRIGHT", -1, 1)
        hl:SetColorTexture(1, 1, 1, 0.08)
        tab.id = spec.id
        tab:SetScript("OnClick", function() self:SetTab(spec.id) end)
        self.Tabs[#self.Tabs + 1] = tab
        prevTab = tab
    end
    self:PaintTabs()

    win:HookScript("OnShow", function()
        if self:Tab() == "dungeons" then self:SetTab("dungeons") else self:Render() end
    end)
    return win
end

---------------------------------------------------------------------------------------
-- Docking (2026-11-17, user request: a button on the big map "that will
-- pop out an attached quest list"). Dock(frame) shows the list beside
-- the frame, full height - outside its right edge when there's room on
-- screen, else inside it. Dock(nil) puts it back where it was saved.
---------------------------------------------------------------------------------------

function List:IsDocked()
    return self.DockedTo ~= nil
end

function List:Dock(frame)
    local win = self:Create()
    self.DockedTo = frame
    if frame then
        win:ClearAllPoints()
        local right, screenRight = frame:GetRight(), UIParent:GetRight()
        local scale = frame:GetEffectiveScale() / win:GetEffectiveScale()
        local w = win:GetWidth()
        if right and screenRight and right * scale + w + 4 <= screenRight then
            win:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, 0)
            win:SetHeight(math.max(180, frame:GetHeight() * scale))
        else
            win:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -48)
            win:SetHeight(math.max(180, frame:GetHeight() * scale - 80))
        end
        win:Show()
        self:Render()
    else
        AzerothAtlas.UI.Mixins.Resizable.RestoreSize(win)
        AzerothAtlas.UI.Mixins.Draggable.RestoreAnchor(win, UIParent)
    end
end

function List:Toggle()
    local win = self:Create()
    if win:IsShown() then
        win:Hide()
    else
        win:Show()
        self:Render()
    end
end

function List:Start()
    local function redraw() self:Render() end
    EventBus:Subscribe("QUEST_DEBUG_CHANGED", function()
        self:UpdateBar()
        self:Render()
    end)
    EventBus:Subscribe("QUEST_STATE_CHANGED", redraw)
    EventBus:Subscribe("QUEST_PARTY_CHANGED", redraw)
    -- 2026-11-18: quest IDs / chain parts shown or not.
    EventBus:Subscribe("QUEST_OPTION_CHANGED", function(_, key)
        if key == "ListShowIDs" or key == "ListShowChain" or key == "ListShowDungeon" then redraw() end
        if key == "TrackerShown" or key == "TrackerCollapsed" then self:UpdateTrackerButton() end
    end)
    EventBus:Subscribe("QUEST_ROUTE_CHANGED", redraw)
    EventBus:Subscribe("QUEST_CATALOG_READY", redraw)
end
