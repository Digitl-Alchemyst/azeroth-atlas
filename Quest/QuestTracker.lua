-- Azeroth Atlas | Quest / QuestTracker
-- The on-screen quest list that stands in for Blizzard's tracker (hidden
-- by TrackerHider.lua), on the small-window chrome (UI/SmallWindow.lua).
-- Behaviour borrowed from Carbonite's WatchWindow and Questie's tracker:
-- quests grouped under their zone or dungeon, nearest first, per-quest
-- collapse, click to route, and a "+N more" line instead of running off
-- the window.
--
--   Click a quest          route the arrow to it (click again to release)
--   Right-click            the quest menu (QuestMenu.lua)
--   Shift-click            take it off the tracker
--   Shift-right-click      put its link in chat
--   Click a zone heading   fold / unfold that zone's quests
--   Shift-click a heading  take the whole zone off the tracker
--   Title bar, right to left: close, roll up, Dungeon mode (skull),
--   Journal, Auto (route to the closest tracked quest), Fast (Dungeon
--   mode's fastest order)
--
-- Usable quest items get a button beside their quest; those are
-- QuestItems.lua's, which this file only tells where the rows are.
-- In Dungeon mode (DungeonFocus.lua) the top rows are DungeonPanel.lua's.
--
-- Reads QuestState (what to list) and QuestRouting (distances, which quest
-- the arrow is on). Redraws when either says something changed, plus a
-- slow tick while visible so distances and nearest-first order keep up.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Tracker = {}
Q.Tracker = Tracker

Tracker.Rows = {}

local SWATCH_W = 3
local TEXT_X = SWATCH_W + 4
local DIST_W = 44
local OBJECTIVE_INDENT = 10
local ROW_GAP = 1
local QUEST_GAP = 4
local FOOTER_H = 14
local ZONE_GAP = 2
local CONTENT_TOP = 28      -- SmallWindow.lua: content starts this far below the window's top
local COLLAPSED_H = 32      -- window height when rolled up: the title bar and its border
local CHROME_H = 36         -- title bar above the content and border below it
local TRACKER_LEVEL = 10    -- frame level in HIGH
local REFRESH_EVERY = 2     -- seconds between distance/order refreshes
local TIMER_REFRESH = 1     -- ... while a timed quest's countdown is shown
local TIMER_WARN = 300      -- the countdown turns red under 5 minutes

local floor = math.floor

local function rowOnClick(row, button)
    local State, Routing, Core = Q.State, Q.Routing, Q.Core
    -- Dungeon mode's rows (DungeonPanel.lua).
    if row.kind == "dpanel" then return Q.DungeonPanel:Click(row, button) end
    if row.kind == "footer" then
        if row.restores then State:WatchAll() end
        return
    end
    if row.kind == "zone" then
        if IsShiftKeyDown() then
            State:SetGroupWatched(row.zone, false)
        else
            local folded = Core:Char("CollapsedZones")
            folded[row.zone] = (not folded[row.zone]) and true or nil
            Tracker:Render()
        end
        return
    end
    local questID = row.questID
    if not questID then return end

    if button == "RightButton" and IsShiftKeyDown() and Q.Links then
        Q.Links:InsertInChat(questID)       -- link in chat
    elseif button == "RightButton" then
        -- The quest menu (Quest/QuestMenu.lua): collapse,
        -- route, track, share, abandon.
        local collapsed = Core:Char("Collapsed")
        -- A quest handed in inside with a note: show / hide it.
        local q = State:GetQuest(questID)
        local note = q and q.ready and Q.Catalog.TurnInNote and Q.Catalog:TurnInNote(questID)
        Q.Menu:Open(questID, {
            foldText = note and (Core:NoteOpen(questID) and "Hide where to turn in" or "Show where to turn in")
                or (collapsed[questID] and "Expand" or "Collapse"),
            onFold = function()
                if note then
                    Core:ToggleNote(questID)
                else
                    collapsed[questID] = (not collapsed[questID]) and true or nil
                end
                Tracker:Render()
            end,
            redraw = function() Tracker:Render() end,
        })
    elseif IsShiftKeyDown() then
        State:SetWatched(questID, false)
    elseif Routing then
        Routing:ToggleManualQuest(questID)
        Tracker:Render()
    end
end

local function rowOnEnter(row)
    if row.kind == "dpanel" then return Q.DungeonPanel:Enter(row) end
    if row.kind == "footer" then
        if not row.restores then return end
        GameTooltip:SetOwner(row, "ANCHOR_LEFT")
        GameTooltip:SetText("Untracked quests")
        GameTooltip:AddLine("Click to put every quest back on the tracker.", 1, 1, 1, true)
        GameTooltip:Show()
        return
    end
    if row.kind == "zone" then
        GameTooltip:SetOwner(row, "ANCHOR_LEFT")
        GameTooltip:SetText(row.zone)
        GameTooltip:AddLine("Click: fold / unfold", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Shift-click: stop tracking every quest here", 0.6, 0.6, 0.6)
        GameTooltip:Show()
        return
    end
    local q = row.questID and Q.State:GetQuest(row.questID)
    if not q then return end

    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    GameTooltip:SetText(q.title)
    if q.header and q.header ~= "" then
        GameTooltip:AddLine(q.header, 0.7, 0.7, 0.7)
    end
    local other = Q.Catalog and Q.Catalog:OtherClassQuest(q.questID)
    if other then
        GameTooltip:AddLine(("%s quest - shared with you; it may not be completable as your class"):format(other),
            1, 0.4, 0.4, true)
    end
    -- Dungeon quest / chain to a dungeon (QuestList.lua).
    if Q.List and Q.List.AddDungeonTooltip then Q.List.AddDungeonTooltip(q.questID) end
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
    -- The turn-in note, hidden on the tracker by default.
    local turnNote = q.ready and Q.Catalog and Q.Catalog.TurnInNote and Q.Catalog:TurnInNote(q.questID)
    if turnNote then GameTooltip:AddLine("Turn in: " .. turnNote, 0.4, 0.8, 1, true) end
    local t = Q.Routing and Q.Routing.Target
    if t and t.kind == "quest" and t.questID == q.questID and t.detail then
        GameTooltip:AddLine("Arrow: " .. t.detail, 1, 0.82, 0.2, true)
    end
    if Q.Party then Q.Party:AddTooltip(q.questID) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: route here    Right-click: menu (collapse, share, abandon)", 0.6, 0.6, 0.6, true)
    GameTooltip:AddLine("Shift-click: stop tracking    Shift-right-click: link in chat", 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

local function rowOnLeave()
    GameTooltip:Hide()
end

local function createRow(parent)
    local row = CreateFrame("Button", nil, parent)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    local active = row:CreateTexture(nil, "BACKGROUND")
    active:SetAllPoints()
    active:Hide()
    row.active = active

    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.08)

    local swatch = row:CreateTexture(nil, "ARTWORK")
    swatch:SetPoint("TOPLEFT", 0, -1)
    swatch:SetPoint("BOTTOMLEFT", 0, 1)
    swatch:SetWidth(SWATCH_W)
    row.swatch = swatch

    local text = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetJustifyH("LEFT")
    text:SetJustifyV("TOP")
    if text.SetWordWrap then text:SetWordWrap(true) end
    row.text = text

    local dist = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    dist:SetPoint("TOPRIGHT", 0, -1)
    dist:SetWidth(DIST_W)
    dist:SetJustifyH("RIGHT")
    dist:SetJustifyV("TOP")
    dist:SetTextColor(0.65, 0.65, 0.65)
    -- One line, as wide as it needs (placeRow): wanted loot's "drops
    -- from" would otherwise wrap over the rows below.
    if dist.SetWordWrap then dist:SetWordWrap(false) end
    if dist.SetMaxLines then dist:SetMaxLines(1) end
    row.dist = dist

    -- The "+" / "-" before a title is its own button over the
    -- mark: open / close what's folded (Tracker:SetFold).
    local fold = CreateFrame("Button", nil, row)
    fold:SetSize(12, 14)
    fold:SetFrameLevel((tonumber(row:GetFrameLevel()) or 1) + 2)
    fold:SetScript("OnClick", function() if row.onFold then row.onFold() end end)
    fold:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:SetText(row.foldTip or "Show / hide")
        GameTooltip:Show()
    end)
    fold:SetScript("OnLeave", function() GameTooltip:Hide() end)
    fold:Hide()
    row.fold = fold

    -- On an objective line whose step has a place to go (Catalog:
    -- ObjectiveGoto): sets the goto there (a waypoint, so the arrow and the
    -- map's goto marker take it, and it clears on arrival).
    local go = CreateFrame("Button", nil, row)
    go:SetSize(14, 14)
    go:SetFrameLevel((tonumber(row:GetFrameLevel()) or 1) + 2)
    local goTex = go:CreateTexture(nil, "ARTWORK")
    goTex:SetAllPoints()
    if AzerothAtlas.UI.StyleOptions and AzerothAtlas.UI.StyleOptions.ApplyIcon then
        AzerothAtlas.UI.StyleOptions:ApplyIcon(goTex, "GotoMarker")
    end
    go:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    go:SetScript("OnClick", function() Tracker:GoTo(row.goto_) end)
    go:SetScript("OnEnter", function(b)
        local t = row.goto_
        if not t then return end
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:SetText("Set the goto here", 1, 1, 1)
        GameTooltip:AddLine(("%s (%.1f, %.1f)"):format(t.title or "This step", t.x, t.y), 0.9, 0.9, 0.9, true)
        GameTooltip:AddLine("The arrow and the map's goto marker point there.", 0.65, 0.65, 0.65, true)
        GameTooltip:Show()
    end)
    go:SetScript("OnLeave", function() GameTooltip:Hide() end)
    go:Hide()
    row.go = go

    row:SetScript("OnClick", rowOnClick)
    row:SetScript("OnEnter", rowOnEnter)
    row:SetScript("OnLeave", rowOnLeave)
    return row
end

-- The "+" / "-" at the start of a row's text (indent as placeRow's) as a
-- button: fn on click, tip on hover.
function Tracker:SetFold(row, indent, fn, tip)
    row.onFold, row.foldTip = fn, tip
    row.fold:ClearAllPoints()
    row.fold:SetPoint("TOPLEFT", row, "TOPLEFT", TEXT_X + (indent or 0) - 2, 0)
    row.fold:Show()
end

function Tracker:AcquireRow(index)
    local row = self.Rows[index]
    if not row then
        row = createRow(self.Win.content)
        self.Rows[index] = row
    end
    return row
end

-- Sets the goto on a step's place (Catalog:ObjectiveGoto's { map, x, y,
-- title }): a waypoint, the way "/way" makes one.
function Tracker:GoTo(t)
    local Waypoints = AzerothAtlas.Modules.Map and AzerothAtlas.Modules.Map.Waypoints
    if not (t and Waypoints and Waypoints.Add) then return end
    Waypoints:Add(t.map, t.x / 100, t.y / 100, { title = t.title, from = "quest step" })
end

-- Lays one row out at vertical offset y and returns its height.
local function placeRow(row, parent, y, width, indent, fontObject, text, distText)
    if row.fold then
        row.fold:Hide()
        row.onFold, row.foldTip = nil, nil
    end
    if row.go then
        row.go:Hide()
        row.goto_ = nil
    end
    row.text:SetFontObject(fontObject)
    row.text:ClearAllPoints()
    row.text:SetPoint("TOPLEFT", TEXT_X + indent, -1)
    -- The right column grows left for longer text (a boss name), up to
    -- about half the row; the title wraps in what's left.
    local dw = DIST_W
    row.dist:SetWidth(0)
    row.dist:SetText(distText or "")
    if distText and distText ~= "" then
        local sw = row.dist:GetStringWidth() or 0
        dw = math.min(math.max(DIST_W, math.ceil(sw) + 4), math.floor(width * 0.5))
    end
    row.dist:SetWidth(dw)
    row.text:SetWidth(math.max(40, width - TEXT_X - indent - (distText and (dw + 4) or 0)))
    row.text:SetText(text)

    local h = floor((row.text:GetStringHeight() or 10) + 0.5) + 2
    if h < 12 then h = 12 end
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, -y)
    row:SetSize(width, h)
    row:Show()
    return h
end

-- A timed quest's time left after its title, "(1:52:07)", red in its
-- last 5 minutes.
local function timerText(left)
    left = math.floor(left + 0.5)
    local h, m, s = math.floor(left / 3600), math.floor(left % 3600 / 60), left % 60
    local text = h > 0 and ("%d:%02d:%02d"):format(h, m, s) or ("%d:%02d"):format(m, s)
    return (left < TIMER_WARN and " |cffff4040(%s)|r" or " |cffffcc00(%s)|r"):format(text)
end

local function distanceText(entry)
    if not entry or not entry.res then return "" end
    if entry.far then return "far" end
    if not entry.yards then return "" end
    if entry.res.inside then return "here" end
    if entry.yards >= 1000 then
        return ("%.1fk"):format(entry.yards / 1000)
    end
    return ("%d yd"):format(floor(entry.yards + .5))
end

-- Nearest first; quests with no known distance after those with one.
local function sortByDistance(quests, info)
    table.sort(quests, function(a, b)
        local ia, ib = info[a.questID], info[b.questID]
        local da, db = ia and ia.dist, ib and ib.dist
        if da and db then
            if da ~= db then return da < db end
        elseif da or db then
            return da ~= nil
        end
        if a.level ~= b.level then return a.level < b.level end
        return a.questID < b.questID
    end)
end

function Tracker:Render()
    local win = self.Win
    if not win or not win:IsShown() then return end

    local State, Routing, Core, Pins, Items = Q.State, Q.Routing, Q.Core, Q.Pins, Q.Items
    local content = win.content
    local quests = State:GetWatchedQuests()
    local total = #quests
    -- Dungeon mode (DungeonFocus.lua): only the focused dungeon's quests
    -- (GetWatchedQuests already filtered them), under the dungeon's own rows
    -- (DungeonPanel.lua).
    local Focus = Q.DungeonFocus
    local dungeonMode = Focus and Focus:IsActive() and Q.DungeonPanel ~= nil
    self:UpdateModeButton()

    -- Say so when debug mode's simulated quests are in the list.
    local simulated = 0
    self.Timed = false     -- set again below while a timed quest is listed
    for _, q in ipairs(quests) do
        if q.simulated then simulated = simulated + 1 end
    end
    if dungeonMode then
        win:SetTitle(Q.DungeonPanel:Title(total) or "Dungeon")
    elseif simulated > 0 then
        win:SetTitle(("Quest Tracker (%d, |cffff9933%d debug|r)"):format(total, simulated))
    else
        win:SetTitle(total > 0 and ("Quest Tracker (%d)"):format(total) or "Quest Tracker")
    end
    self:UpdateAutoButton()
    if Core:Opt("TrackerCollapsed") then
        for n = 1, #self.Rows do self.Rows[n]:Hide() end
        if Items then Items:Layout(win, nil) end
        return
    end

    -- From the window's own explicit size, not content:GetWidth(): a
    -- frame sized purely by anchors hasn't always resolved its rect yet.
    local width = win:GetWidth() - 16
    -- The height the player set; the quests fill it and the rest fold
    -- into "+N more" - they never resize the window.
    local height = win:GetHeight() - CHROME_H

    local info = (Routing and Routing.QuestInfo) or {}
    sortByDistance(quests, info)

    -- One group per zone / dungeon heading, the group holding the
    -- nearest quest first - or a single unnamed group with the option off.
    local groups
    if dungeonMode then
        groups = Focus:GroupQuests(quests)
    elseif Core:Opt("TrackerGroupByZone") then
        groups = State:GroupQuests(quests)      -- keeps the nearest-first order
    else
        groups = { { quests = quests } }
    end

    local target = Routing and Routing.Target
    local activeQuest = target and target.kind == "quest" and target.questID or nil
    local collapsed = Core:Char("Collapsed")
    local folded = Core:Char("CollapsedZones")
    local unwatched = dungeonMode and 0 or State:GetNumUnwatched()
    local maxQuests = Core:Opt("TrackerMaxQuests") or 12

    local used, y, shown, hidden = 0, 0, 0, 0
    local itemRows = {}
    local full = false

    local function addPanelRow(dp, font, text, dist, indent)
        used = used + 1
        local row = self:AcquireRow(used)
        row.kind, row.questID, row.restores, row.zone, row.dp = "dpanel", nil, nil, nil, dp
        y = y + placeRow(row, content, y, width, indent or 0, font, text, dist) + ROW_GAP
        row.text:SetTextColor(1, 1, 1)
        row.swatch:Hide()
        row.active:Hide()
        return row
    end
    if dungeonMode then
        local addRow = addPanelRow
        local ok, err = pcall(Q.DungeonPanel.Render, Q.DungeonPanel, addRow, width)
        if not ok and Core.log then Core.log:error("DungeonPanel: %s", tostring(err)) end
        y = y + QUEST_GAP
    end

    -- Dungeon mode's sections sit among the quest groups in a fixed order
    -- (gathering, leads to, outside quests, pick up inside, inside quests,
    -- turn in inside, turn in elsewhere, loot want list). A row that doesn't
    -- fit ends the list there, so a short window loses from the bottom.
    local function sectionRow(dp, font, text, dist, indent)
        if full then return self:AcquireRow(used + 1) end
        local startUsed, startY = used, y
        local row = addPanelRow(dp, font, text, dist, indent)
        if y > height then
            row:Hide()
            used, y = startUsed, startY
            full = true
        end
        return row
    end
    local function section(fn)
        if full or not (dungeonMode and Q.DungeonPanel[fn]) then return end
        local ok, err = pcall(Q.DungeonPanel[fn], Q.DungeonPanel, sectionRow, width)
        if not ok and Core.log then Core.log:error("DungeonPanel: %s", tostring(err)) end
        if not full and used > 0 then y = y + QUEST_GAP end
    end
    local pickInsideDone = false

    for _, group in ipairs(groups) do
        -- Quests picked up inside: after "Outside", before "Inside".
        if not pickInsideDone and (group.rank or 0) >= 3 then
            pickInsideDone = true
            section("InsideSection")
        end
        if full then break end
        local groupUsed, groupY, groupShown = used, y, 0

        if group.name then
            used = used + 1
            local row = self:AcquireRow(used)
            row.kind, row.questID, row.restores, row.zone = "zone", nil, nil, group.name
            local mark = folded[group.name] and "+" or "-"
            y = y + placeRow(row, content, y, width, 0, GameFontNormalSmall,
                ("|cffa0a0a0%s|r %s |cff808080(%d)|r"):format(mark, group.name, #group.quests), nil) + ROW_GAP
            row.text:SetTextColor(1, 0.82, 0)
            row.swatch:Hide()
            row.active:Hide()
        end

        if group.name and folded[group.name] then
            -- Still tracked and routed to, just not listed.
            hidden = hidden + #group.quests
            y = y + ZONE_GAP
        else
            for _, q in ipairs(group.quests) do
                if shown >= maxQuests then full = true; break end
                local startUsed, startY = used, y
                local questID = q.questID

                used = used + 1
                local row = self:AcquireRow(used)
                row.kind, row.questID, row.restores, row.zone = "quest", questID, nil, nil

                local title = Pins:ColoredTitle(q.level, q.title, questID)
                -- (Daily), (part 2/4), #ID - same settings as the quest list.
                if Q.List and Q.List.TitleExtras then
                    title = title .. Q.List.TitleExtras(questID, q)
                end
                if q.simulated then title = title .. " |cffff9933(debug)|r" end
                local timeLeft = not q.isFailed and not q.simulated and Q.Api and Q.Api.GetTimeLeft
                    and Q.Api:GetTimeLeft(questID)
                if timeLeft then
                    title = title .. timerText(timeLeft)
                    self.Timed = true
                end
                if q.isFailed then
                    title = title .. " |cffff4040(Failed)|r"
                elseif q.ready and Q.Catalog.TurnInInside and Q.Catalog:TurnInInside(questID) then
                    -- Handed in inside a dungeon.
                    title = title .. " |cff66b3ff(turn in inside)|r"
                elseif q.ready then
                    title = title .. " |cff66ff66(Complete)|r"
                end
                if Q.Party then title = title .. Q.Party:Badge(questID) end
                -- (zone - subzone): where a "Leads to" step takes you, or where a
                -- "Turn in elsewhere" quest is handed in.
                if dungeonMode and group.name and (group.name:find("^Leads to") or group.name == "Turn in elsewhere")
                        and Q.DungeonIndex.QuestPlaceText then
                    local where = Q.DungeonIndex:QuestPlaceText(questID)
                    if where then title = title .. " |cff909090(" .. where .. ")|r" end
                end
                -- A turn-in note shows only when opened (right-click
                -- menu); "+" says there's one, hover shows it.
                local turnNote = q.ready and Q.Catalog.TurnInNote and Q.Catalog:TurnInNote(questID)
                local noteOpen = Core:NoteOpen(questID)
                local foldFn, foldTip
                if collapsed[questID] and not q.ready and #q.objectives > 0 then
                    title = "|cffa0a0a0+|r " .. title
                    foldFn, foldTip = function() collapsed[questID] = nil; self:Render() end, "Show its objectives"
                elseif turnNote then
                    title = "|cffa0a0a0" .. (noteOpen and "-" or "+") .. "|r " .. title
                    foldFn = function() Core:ToggleNote(questID); self:Render() end
                    foldTip = noteOpen and "Hide where to turn in" or "Show where to turn in"
                end
                local titleY = y
                y = y + placeRow(row, content, y, width, 0, GameFontNormalSmall, title,
                    distanceText(info[questID])) + ROW_GAP
                if foldFn then self:SetFold(row, 0, foldFn, foldTip) end

                local r, g, b = Pins:QuestColor(questID)
                row.swatch:SetColorTexture(r, g, b, 0.9)
                row.swatch:Show()
                if questID == activeQuest then
                    if Routing:IsManualQuest(questID) then
                        row.active:SetColorTexture(1, 0.82, 0, 0.22)
                    else
                        row.active:SetColorTexture(1, 0.82, 0, 0.10)
                    end
                    row.active:Show()
                else
                    row.active:Hide()
                end

                -- Where in the dungeon it's handed in, under it.
                if turnNote and noteOpen then
                    used = used + 1
                    local orow = self:AcquireRow(used)
                    orow.kind, orow.questID, orow.restores, orow.zone = "objective", questID, nil, nil
                    y = y + placeRow(orow, content, y, width, OBJECTIVE_INDENT, GameFontHighlightSmall, turnNote, nil) + ROW_GAP
                    orow.text:SetTextColor(0.6, 0.8, 1)
                    orow.swatch:Hide()
                    orow.active:Hide()
                end
                -- A step that leads here but is done in another dungeon
                -- (hand fix chain_waits: Egg Freezing, for Dawn's Gambit in
                -- Scholomance): where, under it (DungeonPanel.ElsewhereNote).
                local elsewhere = dungeonMode and group.name and group.name:find("^Leads to")
                    and Q.DungeonPanel.ElsewhereNote(questID, Focus:Plan())
                if elsewhere then
                    used = used + 1
                    local orow = self:AcquireRow(used)
                    orow.kind, orow.questID, orow.restores, orow.zone = "objective", questID, nil, nil
                    y = y + placeRow(orow, content, y, width, OBJECTIVE_INDENT, GameFontHighlightSmall, elsewhere, nil) + ROW_GAP
                    orow.text:SetTextColor(1, 0.5, 0.25)
                    orow.swatch:Hide()
                    orow.active:Hide()
                end
                -- A finished quest's objectives are all ticked; the title's
                -- "(Complete)" already says so.
                if not q.ready and not collapsed[questID] then
                    for _, o in ipairs(q.objectives) do
                        if o.text ~= "" then
                            used = used + 1
                            local orow = self:AcquireRow(used)
                            orow.kind, orow.questID, orow.restores, orow.zone = "objective", questID, nil, nil
                            local tag = (not o.finished and Q.Catalog) and Q.Catalog:ObjectiveTag(questID, o.text) or ""
                            -- The item's drop rate after its name.
                            local line = (not o.finished and Q.Catalog and Q.Catalog.WithDropRate)
                                and Q.Catalog:WithDropRate(questID, o.text) or o.text
                            -- A step with somewhere to go: the goto button
                            -- in the right column ("" keeps that room).
                            local goto_ = (not o.finished and Q.Catalog and Q.Catalog.ObjectiveGoto)
                                and Q.Catalog:ObjectiveGoto(questID, o.text) or nil
                            y = y + placeRow(orow, content, y, width, OBJECTIVE_INDENT,
                                GameFontHighlightSmall, line .. tag, goto_ and "" or nil) + ROW_GAP
                            if goto_ then
                                orow.goto_ = goto_
                                orow.go:ClearAllPoints()
                                orow.go:SetPoint("TOPRIGHT", orow, "TOPRIGHT", -2, 0)
                                orow.go:Show()
                            end
                            if o.finished then
                                orow.text:SetTextColor(0.5, 0.7, 0.5)
                            else
                                orow.text:SetTextColor(0.9, 0.9, 0.9)
                            end
                            orow.swatch:Hide()
                            orow.active:Hide()
                        end
                    end
                end
                y = y + QUEST_GAP

                -- Doesn't fit (leaving room for the footer if one will be
                -- needed)? Give this quest's rows back and stop - taking
                -- the zone heading too if it would be left with nothing
                -- under it - but always show at least one quest, however
                -- small the window.
                local needsFooter = (total - hidden - (shown + 1)) > 0 or unwatched > 0
                if shown > 0 and y + (needsFooter and FOOTER_H or 0) > height then
                    if groupShown == 0 then startUsed, startY = groupUsed, groupY end
                    for n = startUsed + 1, used do self.Rows[n]:Hide() end
                    used, y = startUsed, startY
                    full = true
                    break
                end
                shown = shown + 1
                groupShown = groupShown + 1
                itemRows[#itemRows + 1] = { questID = questID, y = CONTENT_TOP + titleY }
            end
            -- Stopped before listing anything under this heading (the
            -- quest limit): don't leave the heading on its own.
            if full and groupShown == 0 and group.name and used > groupUsed then
                for n = groupUsed + 1, used do self.Rows[n]:Hide() end
                used, y = groupUsed, groupY
            end
        end
    end

    if not pickInsideDone then section("InsideSection") end
    -- Wanted loot: always last.
    section("WantedSection")

    local more = total - hidden - shown
    local footer
    if dungeonMode and total == 0 then
        footer = nil
    elseif total == 0 and unwatched == 0 then
        footer = State.Scanned and "No quests in your log" or "Reading quest log..."
    elseif more > 0 and unwatched > 0 then
        footer = ("+%d more, %d untracked (click to restore)"):format(more, unwatched)
    elseif more > 0 then
        footer = ("+%d more"):format(more)
    elseif unwatched > 0 then
        footer = ("%d untracked (click to restore)"):format(unwatched)
    end
    if footer then
        used = used + 1
        local row = self:AcquireRow(used)
        row.kind, row.questID, row.restores, row.zone = "footer", nil, unwatched > 0, nil
        placeRow(row, content, y, width, 0, GameFontHighlightSmall, footer, nil)
        row.text:SetTextColor(0.6, 0.6, 0.6)
        row.swatch:Hide()
        row.active:Hide()
    end

    for n = used + 1, #self.Rows do
        self.Rows[n]:Hide()
    end

    if Items then Items:Layout(win, itemRows) end
end

-- The skull in the title bar: Dungeon mode on or off.
function Tracker:UpdateModeButton()
    local b = self.ModeBut
    if not b then return end
    local on = Q.DungeonFocus and Q.DungeonFocus:Mode() == "dungeon"
    b.icon:SetDesaturated(not on)
    b.icon:SetAlpha(on and 1 or 0.6)
end

function Tracker:UpdateAutoButton()
    local but = self.AutoBut
    if not but then return end
    if Q.Core:Opt("AutoTrack") then
        but.text:SetTextColor(0.4, 1, 0.4)
    else
        but.text:SetTextColor(0.55, 0.55, 0.55)
    end
    -- Fast: Dungeon mode only.
    local fast = self.FastBut
    if fast then
        local dungeon = Q.DungeonFocus and Q.DungeonFocus:IsActive()
        fast:SetShown(dungeon and true or false)
        if Q.Core:Opt("DungeonFastest") then fast.text:SetTextColor(0.4, 1, 0.4) else fast.text:SetTextColor(0.55, 0.55, 0.55) end
        local title = self.Win and self.Win.titleText
        if title then title:SetPoint("RIGHT", dungeon and fast or but, "LEFT", -4, 0) end
    end
end

function Tracker:ApplyLock()
    local win = self.Win
    if not win then return end
    local locked = Q.Core:Opt("TrackerLocked")
    if locked then
        win:RegisterForDrag()
    else
        win:RegisterForDrag("LeftButton")
    end
    if win.resizeGrip then
        if locked or Q.Core:Opt("TrackerCollapsed") then win.resizeGrip:Hide() else win.resizeGrip:Show() end
    end
end

-- Rolls the tracker up to its title bar, or back down. The top-left
-- corner is pinned first so the title bar stays where it is and the
-- body opens downward from it, wherever the window was anchored.
function Tracker:ApplyCollapsed()
    local win = self.Win
    if not win then return end
    local collapsed = Q.Core:Opt("TrackerCollapsed")

    local left, top = win:GetLeft(), win:GetTop()
    if left and top then
        win:ClearAllPoints()
        win:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    end
    if collapsed then
        win:SetHeight(COLLAPSED_H)
        win.content:Hide()
    else
        win:SetHeight(Q.Core:ProfileTable("TrackerSize").h or 300)
        win.content:Show()
    end
    if self.FoldBut then self.FoldBut:SetFolded(collapsed) end
    self:ApplyLock()
    self:Render()
end

-- The game's own minimize / expand button, the same family of art as
-- the close button (UIPanelCloseButton): its red atlases on clients that
-- draw the X that way, else the classic panel button files.
local function hasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

local function foldButton(win, onClick)
    local but = CreateFrame("Button", nil, win)
    local close = win.closeButton
    but:SetSize(close and close:GetWidth() or 20, close and close:GetHeight() or 20)
    if close then
        but:SetPoint("RIGHT", close, "LEFT", 2, 0)
    else
        but:SetPoint("TOPRIGHT", -24, -4)
    end
    -- The close button drawn from atlases (newer clients): the matching ones.
    local closeTex = close and close.GetNormalTexture and close:GetNormalTexture()
    local closeAtlas = closeTex and closeTex.GetAtlas and closeTex:GetAtlas()
    local useAtlas = type(closeAtlas) == "string" and closeAtlas:find("^RedButton")
        and hasAtlas("RedButton-Condense") and hasAtlas("RedButton-Expand")
    function but:SetFolded(folded)
        if useAtlas then
            local base = folded and "RedButton-Expand" or "RedButton-Condense"
            self:SetNormalAtlas(base)
            self:SetPushedAtlas(base .. "-Pressed")
            if hasAtlas(base .. "-Disabled") then self:SetDisabledAtlas(base .. "-Disabled") end
            self:SetHighlightAtlas("RedButton-Highlight", "ADD")
        else
            local base = folded and "Interface\\Buttons\\UI-Panel-BiggerButton-"
                or "Interface\\Buttons\\UI-Panel-MinimizeButton-"
            self:SetNormalTexture(base .. "Up")
            self:SetPushedTexture(base .. "Down")
            self:SetHighlightTexture("Interface\\Buttons\\UI-Panel-MinimizeButton-Highlight", "ADD")
        end
        self.folded = folded
    end
    but:SetScript("OnClick", onClick)
    but:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:SetText(b.folded and "Roll down" or "Roll up")
        GameTooltip:AddLine("Roll the tracker up to its title bar, or back down.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    but:SetScript("OnLeave", function() GameTooltip:Hide() end)
    but:SetFolded(false)
    return but
end

-- A small text button in the title bar, `x` in from the right edge.
local function titleButton(win, x, w, label, tipTitle, tipText, onClick)
    local but = CreateFrame("Button", nil, win)
    but:SetSize(w, 16)
    but:SetPoint("TOPRIGHT", x, -8)
    local text = but:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    text:SetPoint("CENTER")
    text:SetText(label)
    but.text = text
    but:SetScript("OnClick", onClick)
    but:SetScript("OnEnter", function(b)
        GameTooltip:SetOwner(b, "ANCHOR_LEFT")
        GameTooltip:SetText(tipTitle)
        GameTooltip:AddLine(tipText, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    but:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return but
end

function Tracker:Create()
    if self.Win then return self.Win end
    local Core = Q.Core

    local anchor = Core:ProfileTable("TrackerAnchor")
    if not anchor.point then
        anchor.point, anchor.relPoint, anchor.x, anchor.y = "RIGHT", "RIGHT", -30, 40
    end

    local win = AzerothAtlas.UI.Window:Create{
        name = "AzerothAtlasQuestTracker",
        title = "Quest Tracker",
        width = 250,
        height = 300,
        -- HIGH: over raid and unit frames (VuhDo draws over MEDIUM), under the
        -- map (DIALOG) and the quest list above it.
        strata = "HIGH",
        dbAnchor = anchor,
        dbSize = Core:ProfileTable("TrackerSize"),
        resizable = true,
        minWidth = 170,
        minHeight = 90,
        onResizeStop = function() self:Render() end,
        noEscClose = true,
        onClose = function() Core:SetOpt("TrackerShown", false) end,
    }
    self.Win = win
    -- Clear of HIGH's bottom levels; its children move up with it.
    win:SetFrameLevel(TRACKER_LEVEL)

    AzerothAtlas.UI.Mixins.Resizable.RestoreSize(win)
    AzerothAtlas.UI.Mixins.Draggable.RestoreAnchor(win, UIParent)

    -- Title bar, right to left: close, roll up, Dungeon mode (skull),
    -- Journal, Auto.
    self.FoldBut = foldButton(win,
        function() Core:SetOpt("TrackerCollapsed", not Core:Opt("TrackerCollapsed")) end)
    self.AutoBut = titleButton(win, -110, 34, "Auto", "Auto-track",
        "On: the arrow follows whichever tracked quest is closest. Off: it only follows a quest you click.",
        function() Core:SetOpt("AutoTrack", not Core:Opt("AutoTrack")) end)
    -- Dungeon mode's Fastest order (DungeonRoute.lua).
    self.FastBut = titleButton(win, -144, 30, "Fast", "Fastest order",
        "Dungeon mode, gathering: works out the order to pick up, do and turn in every quest leading to the dungeon that walks the least - no going back to the same quest giver when it can be helped - and the arrow follows it.",
        function()
            if Q.DungeonRoute then Q.DungeonRoute:SetOn(not Core:Opt("DungeonFastest")) end
        end)
    local listBut = titleButton(win, -64, 44, "Journal", "Quest Journal",
        "Every quest in your log by zone, with tracking on or off for each one or for a whole zone.",
        function() if Q.List then Q.List:Toggle() end end)
    listBut.text:SetTextColor(0.8, 0.8, 0.8)
    -- Dungeon mode (DungeonFocus.lua). Right-click: the journal.
    local modeBut = titleButton(win, -46, 16, "", "Dungeon mode",
        "On: only the focused dungeon's quests - the ones to gather, then (Ready) its own - and the run inside. Off: all your quests, as always. Right-click: the Dungeon Journal.",
        function(_, button)
            if button == "RightButton" then
                if Q.DungeonJournal then Q.DungeonJournal:Open() end
            elseif Q.DungeonFocus then
                Q.DungeonFocus:ToggleMode()
            end
        end)
    modeBut:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    modeBut.icon = modeBut:CreateTexture(nil, "ARTWORK")
    modeBut.icon:SetSize(14, 14)
    modeBut.icon:SetPoint("CENTER")
    modeBut.icon:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull")
    self.ModeBut = modeBut
    self:UpdateModeButton()
    -- The longer "Quest Tracker (12)" title stops short of the buttons on a
    -- narrow tracker instead of running under them.
    if win.titleText then
        win.titleText:SetPoint("RIGHT", self.AutoBut, "LEFT", -4, 0)
        win.titleText:SetJustifyH("LEFT")
        if win.titleText.SetWordWrap then win.titleText:SetWordWrap(false) end
    end

    local elapsedTotal = 0
    win:SetScript("OnUpdate", function(_, elapsed)
        elapsedTotal = elapsedTotal + elapsed
        if elapsedTotal >= (self.Timed and TIMER_REFRESH or REFRESH_EVERY) then
            elapsedTotal = 0
            self:Render()
        elseif Q.Items and Q.Items:IsStale(win) then
            -- Dragged: the item buttons aren't attached to the window
            -- (see QuestItems.lua), so they are moved after it.
            self:Render()
        end
    end)
    -- With the window hidden the buttons would be left floating.
    win:HookScript("OnHide", function()
        if Q.Items then Q.Items:Layout(win, nil) end
    end)

    self:ApplyLock()
    if Core:Opt("TrackerCollapsed") then self:ApplyCollapsed() end
    return win
end

function Tracker:ApplyShown()
    if Q.Core:Opt("TrackerShown") then
        self:Create():Show()
        self:Render()
    elseif self.Win then
        self.Win:Hide()
    end
end

function Tracker:Start()
    self:ApplyShown()

    local function redraw() self:Render() end
    EventBus:Subscribe("QUEST_STATE_CHANGED", redraw)
    EventBus:Subscribe("QUEST_PARTY_CHANGED", redraw)
    EventBus:Subscribe("QUEST_ROUTE_CHANGED", redraw)
    EventBus:Subscribe("QUEST_CATALOG_READY", redraw)
    EventBus:Subscribe("DUNGEON_FOCUS_CHANGED", redraw)
    EventBus:Subscribe("DUNGEON_RUN_CHANGED", redraw)
    EventBus:Subscribe("DUNGEON_WISHLIST_CHANGED", redraw)
    EventBus:Subscribe("QUEST_OPTION_CHANGED", function(_, key)
        if key == "TrackerShown" then
            self:ApplyShown()
        elseif key == "TrackerLocked" then
            self:ApplyLock()
        elseif key == "TrackerCollapsed" then
            self:ApplyCollapsed()
        else
            self:Render()
        end
    end)
end
