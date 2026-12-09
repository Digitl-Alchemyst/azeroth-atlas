-- Azeroth Atlas | Quest / DungeonPanel
-- The top of the Quest Tracker in Dungeon mode (DungeonFocus.lua).
-- QuestTracker.lua draws these rows with its own, then the focused
-- dungeon's quests (already filtered by QuestState:GetWatchedQuests)
-- grouped by what they're for (DungeonFocus:GroupQuests).
--
--   Maraudon - Gathering                  click: Dungeon Journal
--   ! Pick up: Shadowshard Fragments  320 yd    click: the arrow takes you there
--   > Entrance: Maraudon               1.2k     (Ready, nothing to pick up)
--   Rep: Timbermaw Hold, Unfriendly 1250/3000  needs Neutral   (a quest waits on it)
--
-- The run itself and rares are in the Dungeon Run window
-- (DungeonRunWindow.lua). Rows are the tracker's (kind "dpanel", row.dp =
-- what it is); clicks and hovers come back here.

local AzerothAtlas = _G.AzerothAtlas
local Q = AzerothAtlas.Modules.Quest

local Panel = {}
Q.DungeonPanel = Panel

local EMPTY = {}
local MAX_PICKUPS = 6
local MAX_VISITS = 8
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local TICK = "|TInterface\\RaidFrame\\ReadyCheck-Ready:12|t"

local function yardsText(entry)
    if not entry then return "" end
    if entry.far then return "far" end
    if not entry.yards then return "" end
    if entry.res and entry.res.inside then return "here" end
    if entry.yards >= 1000 then return ("%.1fk"):format(entry.yards / 1000) end
    return ("%d yd"):format(math.floor(entry.yards + 0.5))
end

local function bigNumber(n)
    n = n or 0
    if n >= 10000 then return ("%.1fk"):format(n / 1000) end
    return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n)
end

-- The phase section folded (its header's "-" / "+").
function Panel:IsFolded()
    return Q.Core:Char("DungeonPanel").folded == true
end

function Panel:SetFolded(on)
    Q.Core:Char("DungeonPanel").folded = on and true or nil
    if Q.Tracker then Q.Tracker:Render() end
end

-- The Pick up inside section folded, as the quest groups fold (its
-- header's "-" / "+"; the user, 2026-12-06: "make the pick up inside
-- dungeon section collapsable like the rest").
function Panel:IsInsideFolded()
    return Q.Core:Char("DungeonPanel").insideFolded == true
end

function Panel:SetInsideFolded(on)
    Q.Core:Char("DungeonPanel").insideFolded = on and true or nil
    if Q.Tracker then Q.Tracker:Render() end
end

-- The factions the dungeon's quests wait on (DungeonPlan's "rep" rows),
-- one each, in the journal's order: { faction, need = the lowest standing
-- still missing, quests = { { id, step, need, level }, ... } }.
function Panel.RepNeeds(plan)
    local out, byFaction = {}, {}
    for _, r in ipairs(plan and plan.quests or EMPTY) do
        local d = r.state == "rep" and not r.dupOf and type(r.detail) == "table" and r.detail or nil
        if d and d.faction then
            local f = byFaction[d.faction]
            if not f then
                f = { faction = d.faction, quests = {} }
                byFaction[d.faction] = f
                out[#out + 1] = f
            end
            if d.need and (not f.need or d.need < f.need) then f.need = d.need end
            f.quests[#f.quests + 1] = { id = r.id, step = r.step, need = d.need, level = d.level }
        end
    end
    return out
end

-- A faction's tracker row: "Rep: Timbermaw Hold, Unfriendly 1250/3000", and
-- on the right the standing it needs, "needs Neutral".
function Panel.RepRowText(f)
    local DJ = Q.DungeonJournal
    local name = DJ and DJ.FactionName and DJ.FactionName(f.faction) or ("faction " .. tostring(f.faction))
    local have = Q.Rules and Q.Rules.Standing and Q.Rules:Standing(f.faction)
    local at = have and DJ and DJ:StandingText(have, true) or "not met yet"
    local need = f.need and DJ and DJ:StandingText(f.need) or nil
    return ("|cffff8040Rep:|r %s, %s"):format(name, at), need and ("|cffff8040needs %s|r"):format(need) or ""
end

-- The note under a quest on the tracker's Leads to list that's done in
-- another dungeon (hand fix chain_waits): "This step and the next, Egg
-- Collection, are both done in Upper Blackrock Spire." (Egg Freezing, for
-- Dawn's Gambit in Scholomance; the user, 2026-12-07: "doing egg freezing
-- should stay in the leads to scholo category just note that that step and
-- the next step egg collection both happen in upper black rock"), or nil.
function Panel.ElsewhereNote(questID, plan)
    local Catalog, Index = Q.Catalog, Q.DungeonIndex
    local place = Catalog:ChainWaits(questID)
    local e = plan and plan.entry
    if not place or (e and e.name == place) then return nil end
    -- The step after it, in the chain of one of this dungeon's quests.
    local nextId
    for _, r in ipairs(plan and plan.quests or EMPTY) do
        local chain = Index:Chain(r.id)
        for i, id in ipairs(chain) do
            if id == questID then nextId = chain[i + 1] or r.id break end
        end
        if nextId then break end
    end
    if nextId and Catalog:ChainWaits(nextId) == place then
        return ("This step and the next, %s, are both done in %s."):format(Catalog:GetName(nextId) or "?", place)
    end
    return ("Done in %s."):format(place)
end

-- Where inside a quest picked up in there is: its giver, and Forever
-- Dungeon Journal's / Dungeon Questie's words for the spot.
function Panel.InsideWhere(e, step)
    local Catalog, Index = Q.Catalog, Q.DungeonIndex
    local list = Catalog:GetEndpoints(step, false)
    local giver = list and (Catalog:UnpackSE(list[1])) or nil
    if giver == "?" or giver == "" then giver = nil end
    local text = Index:PickupText(e, step)
    if text and giver and not text:find(giver, 1, true) then return giver .. " - " .. text end
    return text or giver
end

-- Quests to pick up inside, and where inside: drawn by the tracker among
-- its quest groups, after the outside quests (see QuestTracker's section
-- order).
function Panel:InsideSection(addRow)
    local Focus = Q.DungeonFocus
    local e = Focus:Entry()
    local plan = e and Focus:Plan()
    local list = plan and plan.insidePickups or EMPTY
    if #list > 0 then self:InsideRows(addRow, e, list) end
end

-- Wanted loot: last, under everything else.
function Panel:WantedSection(addRow)
    if Q.Core:Opt("TrackerWantedLoot") == false then return end
    local e = Q.DungeonFocus:Entry()
    if e then self:WantedRows(addRow, e) end
end

-- Both, in order (the tests; a caller with no quest groups).
function Panel:RenderAfter(addRow, width)
    self:InsideSection(addRow)
    self:WantedSection(addRow)
end

-- How many rows RenderAfter will draw (the tracker keeps room for them).
function Panel:AfterRows()
    local Focus = Q.DungeonFocus
    local e = Focus:Entry()
    local plan = e and Focus:Plan()
    if not plan then return 0 end
    local n = 0
    local list = plan.insidePickups or EMPTY
    if #list > 0 then n = n + 1 + (self:IsInsideFolded() and 0 or #list * 2) end
    local Wish = Q.DungeonWishlist
    local wanted = Wish and Wish:List(e.id) or EMPTY
    if #wanted > 0 then n = n + 1 + #wanted end
    return n
end

function Panel:InsideRows(addRow, e, list)
    local Catalog = Q.Catalog
    local folded = self:IsInsideFolded()
    local ih = addRow({ what = "insidehead" }, GameFontNormalSmall,
        ("|cffa0a0a0%s|r Pick up inside %s |cff808080(%d)|r"):format(folded and "+" or "-", e.name, #list), nil)
    ih.text:SetTextColor(0.6, 0.8, 1)
    if folded then return end
    -- Where it is shows when opened (click the quest); hover always shows it.
    for _, p in ipairs(list) do
        local h = Catalog:GetHeader(p.step)
        local title = h and Q.Pins:ColoredTitle(h.level, h.name, p.step) or Q.Menu.QuestTitle(p.step)
        local where = Panel.InsideWhere(e, p.step)
        local k = "p" .. p.step
        local shown = where and Q.Core:NoteOpen(k)
        local row = addRow({ what = "pickup", questID = p.step, goal = p.goal, inside = true }, GameFontNormalSmall,
            (where and ("|cffa0a0a0" .. (shown and "-" or "+") .. "|r ") or "") .. "|cff66b3ff!|r " .. title, "", 4)
        if where and Q.Tracker and Q.Tracker.SetFold and row.fold then
            Q.Tracker:SetFold(row, 4, function()
                Q.Core:ToggleNote(k)
                Q.Tracker:Render()
            end, shown and "Hide where it is" or "Show where it is")
        end
        if shown then
            local w = addRow({ what = "pickup", questID = p.step, goal = p.goal, inside = true }, GameFontHighlightSmall, where, nil, 14)
            w.text:SetTextColor(0.65, 0.65, 0.65)
        end
    end
end

-- The loot you want from this dungeon.
function Panel:WantedRows(addRow, e)
    local Run = Q.DungeonRun
    -- The loot you want from here (DungeonWishlist.lua).
    local Wish = Q.DungeonWishlist
    local cur = Run:Current()
    local wanted = Wish and Wish:RunList(e.id, cur) or EMPTY
    if #wanted > 0 then
        local wh = addRow({ what = "wishhead" }, GameFontNormalSmall, ("Wanted loot (%d)"):format(#wanted), nil)
        wh.text:SetTextColor(1, 0.82, 0)
        for _, w in ipairs(wanted) do
            local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(w.id))
                or (GetItemIcon and GetItemIcon(w.id)) or "Interface\\Icons\\INV_Misc_QuestionMark"
            local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[w.q or 1]
            local name = (GetItemInfo and (GetItemInfo(w.id))) or w.name or ("item " .. w.id)
            -- Greyed once its boss is down without it, red when it dropped, gold
            -- when you won it (Wish:State).
            local st = Wish:State(w, cur, e.inst)
            local hex = Wish.STATE_HEX[st] or (q and q.hex) or "|cffffffff"
            local tex = st == "missed" and ("|T%s:14:14:0:0:64:64:4:60:4:60:110:110:110|t"):format(icon)
                or ("|T%s:14:14|t"):format(icon)
            local label = ("%s %s%s|r"):format(tex, hex, name)
            local down = st == "missed" or (cur and w.from and cur.bosses and cur.bosses[w.from])
            local right = w.from and ((down and "|cff808080" or "|cffa0a0a0") .. w.from .. (down and " (down)" or "") .. "|r") or ""
            addRow({ what = "wish", wish = w }, GameFontHighlightSmall, label, right, 4)
        end
    end
end

function Panel:Title(total)
    local Focus = Q.DungeonFocus
    local e = Focus:Entry()
    if not e then return nil end
    return ("|cff66b3ff%s|r%s"):format(e.name, total > 0 and (" (%d)"):format(total) or "")
end

-- Draws the panel's rows with addRow(dp, font, text, dist, indent), the
-- tracker's row helper (returns the row).
function Panel:Render(addRow, width)
    local Focus, Plan, Run, Index, Routing, DJ =
        Q.DungeonFocus, Q.DungeonPlan, Q.DungeonRun, Q.DungeonIndex, Q.Routing, Q.DungeonJournal
    local Catalog = Q.Catalog
    local e = Focus:Entry()
    if not e then return end
    local plan = Focus:Plan()
    if not plan then
        addRow({ what = "header" }, GameFontNormalSmall, e.name .. " |cffa0a0a0- loading...|r")
        return
    end
    local phaseText = DJ and DJ.PHASE_TEXT[plan.phase] or plan.phase
    local manual = Focus:IsManualReady(e.id) and " |cffa0a0a0(manual)|r" or ""
    -- No dungeon name before "- Gathering" (the title bar names it); the
    -- dash folds the section.
    local folded = Panel:IsFolded()
    local hrow = addRow({ what = "header" }, GameFontNormalSmall,
        ("|cffa0a0a0%s|r %s%s"):format(folded and "+" or "-", phaseText, manual), nil)
    hrow.text:SetTextColor(0.4, 0.7, 1)

    -- The Fastest order (DungeonRoute.lua) in place of the nearest-first
    -- pickups.
    local Route = Q.DungeonRoute
    local route = not folded and plan.phase == "gather" and Route and Route:IsOn() and Route:Get() or nil
    if route then
        local info = Routing and Routing.PickupInfo or EMPTY
        local qinfo = Routing and Routing.QuestInfo or EMPTY
        local target = Routing and Routing.Target
        local yd = route.yards or 0
        local head = addRow({ what = "routehead" }, GameFontHighlightSmall,
            ("Fastest order - %d stop%s, ~%s%s"):format(#route.stops, #route.stops == 1 and "" or "s",
                yd >= 1000 and ("%.1fk yd"):format(yd / 1000) or ("%d yd"):format(math.floor(yd + 0.5)),
                (route.crossings or 0) > 0 and (", %d sea trip%s"):format(route.crossings, route.crossings == 1 and "" or "s") or ""), nil)
        head.text:SetTextColor(0.55, 0.85, 1)
        for i, v in ipairs(route.visits) do
            if i > MAX_VISITS then
                local more = addRow({ what = "more" }, GameFontHighlightSmall,
                    ("+%d more stops"):format(#route.visits - MAX_VISITS), nil)
                more.text:SetTextColor(0.6, 0.6, 0.6)
                break
            end
            local first = v.stops[1]
            local where = v.where and (" |cff909090(" .. v.where .. ")|r") or ""
            local dist = ""
            if i == 1 then
                local en = first.kind == "pickup" and info[first.questID] or qinfo[first.questID]
                dist = yardsText(en)
            end
            local row = addRow({ what = "visit", visit = v, questID = first.questID, index = i }, GameFontNormalSmall,
                ("|cffffd100%d.|r %s%s"):format(i, v.text, where), dist)
            row.text:SetTextColor(i == 1 and 1 or 0.85, i == 1 and 1 or 0.85, i == 1 and 1 or 0.85)
            if i == 1 and target and target.questID == first.questID then
                row.active:SetColorTexture(1, 0.82, 0, 0.10)
                row.active:Show()
            end
        end
    end

    -- Pickups, nearest first.
    if plan.phase == "gather" and not folded and not route then
        local info = Routing and Routing.PickupInfo or EMPTY
        local list = {}
        for step, goal in pairs(plan.pickups or EMPTY) do list[#list + 1] = { step = step, goal = goal } end
        table.sort(list, function(a, b)
            local da, db = info[a.step] and info[a.step].dist, info[b.step] and info[b.step].dist
            if da and db and da ~= db then return da < db end
            if (da ~= nil) ~= (db ~= nil) then return da ~= nil end
            return a.step < b.step
        end)
        local target = Routing and Routing.Target
        -- Quests picked up in the dungeon get their own section; outside ones
        -- show their giver's (zone - subzone).
        local stateOf = {}
        for _, r in ipairs(plan.quests or EMPTY) do stateOf[r.id] = r.state end
        local outside = {}
        for _, p in ipairs(list) do
            if stateOf[p.goal] ~= "inside" then outside[#outside + 1] = p end
        end
        local function pickupRows(rows, here)
            for i, p in ipairs(rows) do
                if i > MAX_PICKUPS then
                    local more = addRow({ what = "more" }, GameFontHighlightSmall,
                        ("+%d more to pick up (Dungeon Journal)"):format(#rows - MAX_PICKUPS), nil)
                    more.text:SetTextColor(0.6, 0.6, 0.6)
                    break
                end
                local h = Catalog:GetHeader(p.step)
                local title = Q.Pins:ColoredTitle(h.level, h.name, p.step)
                -- The chain icons and "(part 2/4)", as the Quest Journal.
                if Q.List and Q.List.TitleExtras then title = title .. Q.List.TitleExtras(p.step, nil) end
                local where = not here and Q.DungeonIndex:WhereText(p.step)
                if where then title = title .. " |cff909090(" .. where .. ")|r" end
                local row = addRow({ what = "pickup", questID = p.step, goal = p.goal }, GameFontNormalSmall,
                    "|cff40ff40!|r " .. title, here and "" or yardsText(info[p.step]))
                if target and target.kind == "pickup" and target.questID == p.step then
                    row.active:SetColorTexture(1, 0.82, 0, 0.10)
                    row.active:Show()
                end
            end
        end
        pickupRows(outside, false)
        -- Quests you can't get (too high, or any other reason) aren't listed
        -- here; the header's tooltip and the journal still count them.
    end

    -- The way in.
    if plan.phase == "ready" and e.key and not folded then
        local t = Routing and Routing.Target
        local dist = ""
        if t and t.kind == "entrance" and t.name == e.name then
            local yd = Q.HUD and Q.HUD.GetDistanceYards and Q.HUD:GetDistanceYards() or 0
            if yd > 0 then dist = yardsText({ yards = yd }) end
        end
        addRow({ what = "entrance" }, GameFontNormalSmall, "|cffffd100>|r Entrance: " .. e.name, dist)
    end

    -- Where you stand with each faction a quest here waits on, so it can be
    -- watched as it climbs (Timbermaw Hold, for Report to Rageroar and The
    -- Twin Bears in Blackmaw Hold; the user, 2026-12-06: "reflec this in
    -- journal and tracker and track the rep status"). Every phase: the
    -- dungeon's own mobs may give it.
    if not folded then
        for _, f in ipairs(Panel.RepNeeds(plan)) do
            local text, need = Panel.RepRowText(f)
            addRow({ what = "rep", rep = f }, GameFontNormalSmall, text, need)
        end
    end


    -- The run and the rares are in the Dungeon Run window
    -- (DungeonRunWindow.lua).
end

function Panel:Enter(row)
    local dp = row.dp or EMPTY
    local Focus, DJ, Catalog = Q.DungeonFocus, Q.DungeonJournal, Q.Catalog
    local e = Focus:Entry()
    GameTooltip:SetOwner(row, "ANCHOR_LEFT")
    if dp.what == "header" then
        local plan = Focus:Plan()
        GameTooltip:SetText(e and e.name or "Dungeon")
        if plan then
            local c = plan.counts
            GameTooltip:AddLine(("%d of the dungeon's quests in your log"):format(plan.held), 1, 1, 1)
            if (c.pickupSteps or 0) > 0 then GameTooltip:AddLine(("%d to pick up"):format(c.pickupSteps), 0.25, 1, 0.25) end
            if (c.chain or 0) + (c.turnin or 0) > 0 then
                GameTooltip:AddLine(("%d chains in progress"):format((c.chain or 0) + (c.turnin or 0)), 1, 0.82, 0)
            end
            if (c.level or 0) > 0 then GameTooltip:AddLine(("%d need a higher level"):format(c.level), 1, 0.5, 0.25) end
            if (c.rep or 0) > 0 then GameTooltip:AddLine(("%d need more reputation"):format(c.rep), 1, 0.5, 0.25) end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("The tracker shows only this dungeon. Click the skull in the title bar for all quests.", 0.6, 0.6, 0.6, true)
        GameTooltip:AddLine("Click: fold / unfold    Right-click: Dungeon Journal    Shift-click: Ready on / off", 0.6, 0.6, 0.6, true)
    elseif dp.what == "routehead" then
        GameTooltip:SetText("Fastest order")
        GameTooltip:AddLine("Every pickup, objective and turn-in still to do for this dungeon, in the order that walks the least - each chain's steps in their own order, a trip to the other continent counted as a long walk, ending near the entrance. The arrow follows it. Turn it off with Fast in the title bar.", 1, 1, 1, true)
    elseif dp.what == "visit" then
        local v = dp.visit
        GameTooltip:SetText(("Stop %d%s"):format(dp.index, v.who and (": " .. v.who) or ""), 1, 0.82, 0)
        if v.where then GameTooltip:AddLine(v.where, 0.7, 0.7, 0.7) end
        for _, s in ipairs(v.stops) do GameTooltip:AddLine(Q.DungeonRoute.StopText(s), 1, 1, 1, true) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click: route the arrow here    Right-click: the quest's menu", 0.6, 0.6, 0.6, true)
    elseif dp.what == "pickup" then
        local h = Catalog:GetHeader(dp.questID)
        GameTooltip:SetText(h and h.name or "Quest", 1, 0.82, 0)
        local giver = DJ and DJ.GiverText(dp.questID)
        if giver then GameTooltip:AddLine("Picked up from: " .. giver, 1, 1, 1, true) end
        if dp.goal and dp.goal ~= dp.questID then
            GameTooltip:AddLine("Leads to: " .. (Catalog:GetName(dp.goal) or "?"), 0.4, 0.7, 1, true)
        end
        if dp.inside then
            local where = e and Panel.InsideWhere(e, dp.questID)
            if where then GameTooltip:AddLine("Inside: " .. where, 0.6, 0.8, 1, true) end
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(dp.inside and "Click: show / hide where it is    Right-click: the quest's menu    Ctrl-click: its text" or "Click: route the arrow here", 0.6, 0.6, 0.6, true)
    elseif dp.what == "insidehead" then
        GameTooltip:SetText("Picked up inside")
        GameTooltip:AddLine("Quests for this dungeon whose givers are inside it, and where to find them.", 1, 1, 1, true)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click: fold / unfold    Right-click: Dungeon Journal", 0.6, 0.6, 0.6, true)
    elseif dp.what == "rep" then
        local f = dp.rep
        GameTooltip:SetText(DJ and DJ.FactionName and DJ.FactionName(f.faction) or "Reputation", 1, 0.82, 0)
        if DJ then GameTooltip:AddLine(DJ:RepText({ faction = f.faction }) .. ".", 1, 1, 1, true) end
        GameTooltip:AddLine("Quests here that wait for it:", 0.6, 0.6, 0.6)
        for _, q in ipairs(f.quests) do
            local name = Catalog:GetName(q.step or q.id) or "?"
            if q.step and q.step ~= q.id then name = ("%s, for %s"):format(name, Catalog:GetName(q.id) or "?") end
            local need = (q.need and DJ) and DJ:StandingText(q.need) or "More"
            if q.level then need = ("%s and level %d"):format(need, q.level) end
            GameTooltip:AddLine(("%s: %s"):format(need, name), 1, 0.5, 0.25, true)
        end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click: Dungeon Journal", 0.6, 0.6, 0.6)
    elseif dp.what == "entrance" then
        GameTooltip:SetText(e and e.name or "Dungeon")
        GameTooltip:AddLine("Click: route the arrow to the entrance", 0.6, 0.6, 0.6)
    elseif dp.what == "boss" or dp.what == "rare" then
        GameTooltip:SetText(dp.boss.name, dp.what == "rare" and 0.75 or 1, dp.what == "rare" and 0.5 or 0.82, dp.what == "rare" and 1 or 0)
        if dp.what == "rare" then
            local st, at = Q.DungeonRares:State(dp.boss, dp.run)
            local words = { near = "Nearby now", seen = "Seen this run", killed = "Killed" }
            GameTooltip:AddLine(words[st or ""] or "Not seen yet - rares don't spawn every time", 1, 1, 1)
            if dp.boss.learned then GameTooltip:AddLine("Learned: the game called it rare here.", 0.6, 0.6, 0.6) end
            if st == "near" or st == "seen" then GameTooltip:AddLine("Click: the target window", 0.6, 0.6, 0.6) end
        end
        if DJ then DJ:AddBossTooltip(GameTooltip, { entry = dp.entry, boss = dp.boss, run = dp.run }) end
    elseif dp.what == "rarehead" then
        GameTooltip:SetText("Rares")
        GameTooltip:AddLine("Found by nameplate, mouseover, target and minimap, the way RareScanner does. A rare nearby pops a window: click it to target the rare.", 1, 1, 1, true)
    elseif dp.what == "run" then
        if DJ and Q.DungeonRun:Current() then DJ:RunTooltip(GameTooltip, Q.DungeonRun:Current()) end
    elseif dp.what == "wish" then
        pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. dp.wish.id)
        if dp.wish.from then GameTooltip:AddLine("Drops from: " .. dp.wish.from, 1, 0.82, 0) end
        GameTooltip:AddLine("On your wanted list: you're told when it drops.", 0.6, 0.8, 1, true)
        GameTooltip:AddLine("Click: Dungeon Journal    Right-click: take it off the list", 0.6, 0.6, 0.6, true)
    elseif dp.what == "wishhead" then
        GameTooltip:SetText("Wanted loot")
        GameTooltip:AddLine("Tick items in the Dungeon Journal's Loot and Enemies tabs to add them.", 1, 1, 1, true)
    elseif dp.what == "more" or dp.what == "later" then
        GameTooltip:SetText("Click: open the Dungeon Journal")
    else
        GameTooltip:Hide()
        return
    end
    GameTooltip:Show()
end

function Panel:Click(row, button)
    local dp = row.dp or EMPTY
    local Focus, Routing, DJ = Q.DungeonFocus, Q.Routing, Q.DungeonJournal
    local e = Focus:Entry()
    if dp.what == "header" then
        if IsShiftKeyDown() and e then
            Focus:SetManualReady(e.id, not Focus:IsManualReady(e.id))
        elseif button == "RightButton" then
            if DJ and e then DJ:Open(e.id) end
        else
            self:SetFolded(not self:IsFolded())
        end
    elseif dp.what == "visit" then
        local s = dp.visit.stops[1]
        if button == "RightButton" then
            Q.Menu:QuestClick(s.questID, button, { redraw = function() if Q.Tracker then Q.Tracker:Render() end end })
        elseif s.kind == "pickup" and not Q.State:IsInLog(s.questID) then
            Q.Menu.RoutePickup(s.questID)
        elseif Routing then
            Routing:ToggleManualQuest(s.questID)
        end
    elseif dp.what == "routehead" then
        -- Work it out again from here.
        if Q.DungeonRoute then Q.DungeonRoute.cache = nil end
        if Routing then Routing:RequestRecalc() end
        if Q.Tracker then Q.Tracker:Render() end
    elseif dp.what == "insidehead" then
        if button == "RightButton" then
            if DJ and e then DJ:Open(e.id) end
        else
            self:SetInsideFolded(not self:IsInsideFolded())
        end
    elseif dp.what == "rep" then
        if DJ and e then DJ:Open(e.id) end
    elseif dp.what == "pickup" and dp.inside and button ~= "RightButton" and not IsControlKeyDown() then
        Q.Core:ToggleNote("p" .. dp.questID)
        if Q.Tracker then Q.Tracker:Render() end
    elseif dp.what == "pickup" then
        -- The tracker's own clicks: click routes; right-click the menu;
        -- Shift-right-click a link; Ctrl-click its quest text.
        if button == "RightButton" then
            Q.Menu:QuestClick(dp.questID, button, { redraw = function() if Q.Tracker then Q.Tracker:Render() end end })
        elseif IsControlKeyDown() and Q.Details and Q.Details.ToggleAny then
            Q.Details:ToggleAny(dp.questID)
        else
            Q.Menu.RoutePickup(dp.questID)
        end
    elseif dp.what == "entrance" and e then
        local point = Routing:EntrancePoint(e.key, e.name)
        if point then Routing:ToggleManualPoint(point) end
    elseif (dp.what == "more" or dp.what == "later") and DJ and e then
        DJ:Open(e.id)
    elseif (dp.what == "boss" or dp.what == "rare") and button == "RightButton" and DJ then
        DJ:MobMenu(dp.boss, dp.entry or e, true)
    elseif dp.what == "boss" and DJ and e then
        DJ:Open(e.id)
    elseif dp.what == "rare" then
        local st = Q.DungeonRares:State(dp.boss, dp.run)
        if (st == "near" or st == "seen") and not (InCombatLockdown and InCombatLockdown()) then
            local n = Q.DungeonRares.near[dp.boss.name]
            Q.DungeonRares:ShowPopup(dp.boss, n and n.unit)
        elseif DJ and e then
            DJ:Open(e.id)
            DJ:SetTab("enemies")
        end
    elseif dp.what == "wish" then
        local w = dp.wish
        if Q.Menu:ItemClick({ w.id, w.q, w.slot, w.name }, button, { wish = { entry = w.entry, from = w.from } }) then
            GameTooltip:Hide()
        elseif DJ and e then
            DJ:Open(e.id)
            DJ:SetTab("loot")
        end
    elseif dp.what == "wishhead" and DJ and e then
        DJ:Open(e.id)
        DJ:SetTab("loot")
    end
end
