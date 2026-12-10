-- Azeroth Atlas | Tools/quest_db/apply.lua
-- The quest database build's own steps (Tools/quest_db/build.py runs them in
-- Lua 5.1, on the test harness). They used to run in the game at every
-- login, layered over the imported data (QuestCatalog's ApplyManual and
-- the merges at the top of QuestCatalog.lua / QuestRules.lua); now they
-- run once, here, and the game loads the result.
--
--   BUILD.tables()   the hand fixes that change whole tables, before the
--                    addon's code loads (as the merges at its top did)
--   BUILD.rows()     the hand fixes that change quest rows (ApplyManual)
--   (the catalog's own FinishLoad then applies the shipped recordings)
--   BUILD.faction()  folds Wowhead Forever's side into the race mask
--   BUILD.recorded() what the recordings decided that isn't in a row:
--                    who did each quest, the mobs an objective drops
--                    from, recorded rooms
--   BUILD.dungeons() the Dungeon Journal's quests: each entry's list,
--                    pickup words and pins, unlock chains
--   BUILD.FACTS(id)  one quest's facts, for build.py --why

local AzerothAtlas = _G.AzerothAtlas
local QuestData = AzerothAtlas.QuestData
local EMPTY = {}
local floor = math.floor

BUILD = {}

---------------------------------------------------------------------------------------
-- Whole tables
---------------------------------------------------------------------------------------

function BUILD.tables()
    -- Hand-traced escort routes win over the generated ones; false: the
    -- quest has no route at all (the generated one was wrong).
    QuestData.Routes = QuestData.Routes or {}
    for questID, route in pairs(QuestData.ManualRoutes or EMPTY) do
        if route == false then QuestData.Routes[questID] = nil else QuestData.Routes[questID] = route end
    end
    -- More givers, added to the generated ones.
    QuestData.StartAlts = QuestData.StartAlts or {}
    local StartAlts = QuestData.StartAlts
    for questID, packed in pairs(QuestData.ManualStartAlts or EMPTY) do
        StartAlts[questID] = StartAlts[questID] and (StartAlts[questID] .. ";" .. packed) or packed
    end
    -- Class quests no source marks, items the player brings, rules and
    -- patrols: the hand-written ones replace the generated ones.
    for _, pair in ipairs({ { "ManualRequiredClasses", "RequiredClasses" }, { "ManualProvidedItems", "ProvidedItems" },
        { "ManualRules", "Rules" }, { "ManualPatrols", "Patrols" } }) do
        QuestData[pair[2]] = QuestData[pair[2]] or {}
        for id, v in pairs(QuestData[pair[1]] or EMPTY) do QuestData[pair[2]][id] = v end
    end
    -- Quests Questie's blacklist drops that this server has after all.
    local keep = QuestData.BlacklistKeep or EMPTY
    if QuestData.Blacklist and next(keep) then
        local ids = {}
        for id in tostring(QuestData.Blacklist):gmatch("%d+") do
            if not keep[tonumber(id)] then ids[#ids + 1] = id end
        end
        QuestData.Blacklist = table.concat(ids, ",")
    end
    -- Quests in the data that WoW Forever doesn't have yet (fixes field
    -- `not_in_game`, fixes/not-in-game.toml): on the blacklist, so no pin,
    -- journal line or Dungeon mode stop shows them. Deleting the fix brings
    -- the quest back on the next build.
    local notYet = {}
    for id, on in pairs(QuestData.NotInGame or EMPTY) do
        if on then notYet[#notYet + 1] = id end
    end
    if notYet[1] then
        table.sort(notYet)
        local ids, have = {}, {}
        for id in tostring(QuestData.Blacklist or ""):gmatch("%d+") do
            ids[#ids + 1] = id
            have[tonumber(id)] = true
        end
        for _, id in ipairs(notYet) do
            if not have[id] then ids[#ids + 1] = tostring(id) end
        end
        QuestData.Blacklist = table.concat(ids, ",")
    end
    -- Which objectives hand data placed (or emptied): recordings add
    -- nothing to them (Collector's setByHand), here and in game.
    local hand = {}
    for questID, objs in pairs(QuestData.ManualObjectives or EMPTY) do
        hand[questID] = {}
        for index in pairs(objs) do hand[questID][index] = true end
    end
    QuestData.HandObjectives = hand
end

-- The imported rows, as the catalog builds them at login; which seed
-- chunk each came from (build.py writes it back to the same file).
function BUILD.seedRows()
    local Catalog = AzerothAtlas.Modules.Quest.Catalog
    local from = {}
    for index, build in ipairs(QuestData.Chunks or EMPTY) do
        for id, row in pairs(build()) do
            Catalog.Quests[id] = row
            Catalog.Count = Catalog.Count + 1
            from[id] = index
        end
    end
    QuestData.Chunks = nil
    BUILD.From = from
end

---------------------------------------------------------------------------------------
-- Rows (what Catalog:ApplyManual did at login until 2026-12-02)
---------------------------------------------------------------------------------------

local function hasPosition(se)
    if type(se) ~= "string" then return false end
    local _, zone, _, x, y = strsplit("|", se)
    return (tonumber(zone) or 0) ~= 0 and ((tonumber(x) or 0) > 0 or (tonumber(y) or 0) > 0)
end

function BUILD.rows()
    local Catalog = AzerothAtlas.Modules.Quest.Catalog
    local Quests = Catalog.Quests
    -- Whole rows no source has (A New Need for Shadow Protection).
    for questID, row in pairs(QuestData.ManualRows or EMPTY) do
        if not Quests[questID] then
            Quests[questID] = row
            Catalog.Count = Catalog.Count + 1
        end
    end
    -- Wowhead Forever's faction for the quest, then the hand-set ones,
    -- which win. The side is the header's second field.
    for questID, side in pairs(QuestData.WowheadSide or EMPTY) do
        local row = Quests[questID]
        if row and type(row.Quest) == "string" and not (QuestData.ManualSide or EMPTY)[questID] then
            row.Quest = row.Quest:gsub("^([^|]*)|[^|]*", "%1|" .. (side == 0 and "" or side), 1)
        end
    end
    for questID, side in pairs(QuestData.ManualSide or EMPTY) do
        local row = Quests[questID]
        if row and type(row.Quest) == "string" then
            row.Quest = row.Quest:gsub("^([^|]*)|[^|]*", "%1|" .. side, 1)
        end
    end
    -- Givers / turn-ins the rows lack.
    for questID, se in pairs(QuestData.ManualStart or EMPTY) do
        local row = Quests[questID]
        if row and not hasPosition(row.Start) then row.Start = se end
    end
    for questID, se in pairs(QuestData.ManualEnd or EMPTY) do
        local row = Quests[questID]
        if row and not hasPosition(row.End) then row.End = se end
    end
    -- An NPC the rows place wrongly on all their quests (Ketharas), moved
    -- wherever a Start or End names them; before the per-quest overrides,
    -- which still win.
    local npcPos = QuestData.ManualNpcPositions or EMPTY
    if next(npcPos) then
        for _, row in pairs(Quests) do
            for _, key in ipairs({ "Start", "End" }) do
                local se = row[key]
                local id = type(se) == "string" and se:match("^(%d+)|")
                local pos = id and npcPos[tonumber(id)]
                if pos then
                    local m, x, y = pos:match("^(%d+)|([%d.]+)|([%d.]+)$")
                    if m then row[key] = ("%s|%s|32|%s|%s"):format(id, m, x, y) end
                end
            end
        end
    end
    -- A pickup / turn-in the row places wrongly: replaced.
    for questID, se in pairs(QuestData.ManualStartOverride or EMPTY) do
        if Quests[questID] then Quests[questID].Start = se end
    end
    for questID, se in pairs(QuestData.ManualEndOverride or EMPTY) do
        if Quests[questID] then Quests[questID].End = se end
    end
    -- Objectives: replace what the row has (some emptied on purpose).
    for questID, objs in pairs(QuestData.ManualObjectives or EMPTY) do
        local row = Quests[questID]
        if row then
            row.Objectives = row.Objectives or {}
            for index, list in pairs(objs) do row.Objectives[index] = list end
        end
    end
    for _, row in pairs(Quests) do
        row._h, row._geo, row._startDungeons, row._endDungeons = nil, nil, nil, nil
    end
end

---------------------------------------------------------------------------------------
-- Faction
--
-- Wowhead Forever's side lets a faction past a QuestieDB race mask that
-- shuts out ALL of its races (QuestieDB does that to some quests Wowhead
-- shows for both, e.g. Blackthorne Blackout); a mask that keeps some of
-- the faction's races is a real race limit and stays. The game checked
-- that at every eligibility test until 2026-12-02; folded in here, the
-- mask gains the faction's races.
--
-- What players were recorded doing is NOT folded into the side or mask:
-- the game's own check (Rules:RecordedForFaction) also counts a quest's
-- later quests, and the Dungeon Journal picks a faction's copy of a quest
-- by its side (Argent Dawn Commission 5401 / 5503), so a folded side would
-- send Horde to the Alliance copy. The build writes who was recorded
-- doing each quest (RecordedSides, BUILD.recorded) and the game checks it
-- as before.
---------------------------------------------------------------------------------------

local FACTION_RACES = {
    Alliance = { 1, 4, 8, 64, 1024, 2 ^ 32 },     -- Human, Dwarf, Night Elf, Gnome, Draenei, race 95
    Horde = { 2, 16, 32, 128, 512, 2 ^ 33 },      -- Orc, Undead, Tauren, Troll, Blood Elf, race 96
}
local FACTION_SIDE = { Alliance = 1, Horde = 2 }

local function wowheadAllows(questID, mask, faction)
    local side = (QuestData.WowheadSide or EMPTY)[questID]
    if side == nil then return false end
    for _, b in ipairs(FACTION_RACES[faction]) do
        if floor(mask / b) % 2 == 1 then return false end
    end
    return side == 0 or side == FACTION_SIDE[faction]
end

BUILD.Folded = {}       -- [questID] = { mask = "old -> new", why = "..." }

function BUILD.faction()
    for id, packed in pairs(QuestData.Rules or EMPTY) do
        local mask = type(packed) == "string" and tonumber(packed:match("r=(%d+)")) or nil
        if mask then
            local add, whys = 0, {}
            for _, f in ipairs({ "Alliance", "Horde" }) do
                if wowheadAllows(id, mask, f) then
                    for _, b in ipairs(FACTION_RACES[f]) do add = add + b end
                    whys[#whys + 1] = "Wowhead Forever shows it for " .. (QuestData.WowheadSide[id] == 0 and "both factions" or f)
                end
            end
            if add > 0 then
                local new = ("%.0f"):format(mask + add)
                QuestData.Rules[id] = packed:gsub("r=%d+", "r=" .. new, 1)
                BUILD.Folded[id] = { mask = ("%.0f -> %s"):format(mask, new), why = table.concat(whys, "; ") }
            end
        end
    end
end

---------------------------------------------------------------------------------------
-- What the recordings decided outside the rows
---------------------------------------------------------------------------------------

function BUILD.recorded()
    local Collector = AzerothAtlas.Modules.Quest.Collector
    -- The mobs each objective (by its text) was recorded dropping from
    -- (Collector:SourceNpcs; Map/DungeonPins.lua lights that boss up).
    local sources = {}
    for questID in pairs(Collector:QuestIDs()) do
        local c = Collector:Combined(questID)
        for _, o in pairs(c and c.obj or EMPTY) do
            if type(o.text) == "string" then
                local npcs = Collector:SourceNpcs(questID, o.text)
                if npcs then
                    local list = {}
                    for npc in pairs(npcs) do list[#list + 1] = npc end
                    table.sort(list)
                    sources[questID] = sources[questID] or {}
                    sources[questID][Collector.CleanText(o.text):lower()] = list
                end
            end
        end
    end
    QuestData.ObjectiveSources = sources
    -- Who was recorded doing each quest: "A", "H" or "AH" (the game's
    -- Rules:RecordedForFaction; see Faction above).
    local sides = {}
    for questID in pairs(Collector:QuestIDs()) do
        local s = (Collector:FactionDid(questID, "A") and "A" or "") .. (Collector:FactionDid(questID, "H") and "H" or "")
        if s ~= "" then sides[questID] = s end
    end
    QuestData.RecordedSides = sides
    -- Recorded dungeon rooms (Collector:ApplyRooms) carry _collected, which a
    -- player's own recordings would replace; marked as shipped instead.
    for _, defs in pairs(QuestData.DungeonObjectiveRooms or EMPTY) do
        for _, d in ipairs(defs) do
            if d._collected then d._recorded, d._collected = d._collected, nil end
        end
    end
end

---------------------------------------------------------------------------------------
-- The Dungeon Journal's quests
--
-- Which quests each journal entry (dungeon, wing, chain page) lists, and
-- what it says about where they're picked up. Until 2026-12-02
-- DungeonIndex:Goals worked this out at every login from five sources;
-- the same code runs here, once:
--   * Forever Dungeon Journal's list for the entry (Quest/Data/DungeonLootData.lua,
--     and the older in-game snapshot, Map/Data/DungeonJournalData.lua);
--   * quests done inside it (Catalog:GetQuestDungeon) and picked up inside
--     (Catalog.GiversByDungeon) - for a dungeon with wings, not the ones
--     FDJ files under another wing;
--   * Dungeon Questie's reviewed lists (seed DungeonQuestsDGF.lua), by wing
--     and by whole dungeon;
--   * last, the hand fixes journal_add / journal_drop (JournalAdd /
--     JournalDrop: quest -> entry ids).
-- Written: DungeonGoals[entry id] (sorted as the journal shows them),
-- DungeonPickups[entry id][questID] (FDJ's words), DungeonQuests[questID]
-- (Dungeon Questie's pickup words, giver pin and reviewed prerequisites)
-- and UnlockChains[questID] (FDJ's "required to unlock" chains).
---------------------------------------------------------------------------------------

function BUILD.dungeons()
    local Q = AzerothAtlas.Modules.Quest
    local Index, Catalog = Q.DungeonIndex, Q.Catalog
    local loot = AzerothAtlas.DungeonLoot or EMPTY
    local snap = AzerothAtlas.DungeonJournal and AzerothAtlas.DungeonJournal.DB
    local dgf = QuestData.DGF or EMPTY
    local function fdjQuests(e)
        local ids = {}
        for _, q in ipairs((e.data and e.data.quests) or EMPTY) do ids[q.id] = q end
        for _, q in ipairs((snap and snap[e.fdj] and snap[e.fdj].quests) or EMPTY) do
            if q.id and not ids[q.id] then ids[q.id] = { id = q.id } end
        end
        return ids
    end
    local entries = {}
    for _, e in ipairs(Index:List()) do entries[#entries + 1] = e end
    for _, e in ipairs(Index:Chains()) do entries[#entries + 1] = e end
    for _, e in ipairs(Index:Raids() or EMPTY) do entries[#entries + 1] = e end
    local byKey = Index:ByKey()
    local handAdd, handDrop = {}, {}
    for name, into in pairs({ JournalAdd = handAdd, JournalDrop = handDrop }) do
        for qid, ids in pairs(QuestData[name] or EMPTY) do
            for _, id in ipairs(ids) do
                into[id] = into[id] or {}
                into[id][qid] = true
            end
        end
    end
    local goals, pickups = {}, {}
    BUILD.JournalWhy = {}   -- [entry id][questID] = { source, ... }, for --why
    for _, e in ipairs(entries) do
        local set, why = {}, {}
        BUILD.JournalWhy[e.id] = why
        local function add(id, source)
            if id and Catalog.Quests[id] and not Catalog:IsBlacklisted(id) then
                set[id] = true
                why[id] = why[id] or {}
                table.insert(why[id], source)
            end
        end
        local mine = fdjQuests(e)
        for id in pairs(mine) do add(id, "Forever Dungeon Journal lists it") end
        -- Done inside, or picked up inside. A dungeon with wings: what Forever
        -- Dungeon Journal files under another wing stays there; the rest is
        -- listed under every wing ("unknown wing" quests are shared).
        local claimed = {}
        for _, w in ipairs(e.wings or EMPTY) do
            if w ~= e then
                for id in pairs(fdjQuests(w)) do claimed[id] = true end
            end
        end
        if e.key then
            for _, id in ipairs(byKey[e.key] or EMPTY) do
                if not claimed[id] then add(id, "done inside (Catalog:GetQuestDungeon)") end
            end
            for _, id in ipairs((Catalog.GiversByDungeon and Catalog.GiversByDungeon[e.key]) or EMPTY) do
                if not claimed[id] then add(id, "picked up inside") end
            end
        end
        -- Dungeon Questie's lists: this dungeon's or wing's, and, for a dungeon
        -- it doesn't split into wings (Dire Maul, Stratholme), the whole
        -- dungeon's minus what FDJ files under another wing.
        for _, id in ipairs((dgf.ByActivity and dgf.ByActivity[e.id]) or EMPTY) do
            add(id, "Dungeon Questie lists it here")
        end
        for _, id in ipairs((dgf.ByInstance and dgf.ByInstance[e.inst]) or EMPTY) do
            if not claimed[id] then add(id, "Dungeon Questie lists it for the whole dungeon") end
        end
        for id in pairs(handAdd[e.id] or EMPTY) do add(id, "hand fix journal_add") end
        for id in pairs(handDrop[e.id] or EMPTY) do
            set[id] = nil
            why[id] = { "taken off by hand fix journal_drop" }
        end
        local list = {}
        for id in pairs(set) do list[#list + 1] = id end
        -- A chain page: its own order; else by level.
        local order = {}
        if e.chain then
            for i, q in ipairs((e.data and e.data.quests) or EMPTY) do order[q.id] = order[q.id] or i end
        end
        table.sort(list, function(a, b)
            if e.chain and order[a] and order[b] and order[a] ~= order[b] then return order[a] < order[b] end
            local ha, hb = Catalog:GetHeader(a), Catalog:GetHeader(b)
            if ha.level ~= hb.level then return ha.level < hb.level end
            return a < b
        end)
        goals[e.id] = list
        for id, q in pairs(mine) do
            if q.pickup then
                pickups[e.id] = pickups[e.id] or {}
                pickups[e.id][id] = q.pickup
            end
        end
    end
    QuestData.DungeonGoals, QuestData.DungeonPickups = goals, pickups
    QuestData.DungeonQuests = dgf.Quests or {}
    -- Hand fix journal_chain (JournalChains): a chain FDJ has wrong, in
    -- its place.
    local chains = {}
    for qid, list in pairs(loot.PrereqChains or EMPTY) do chains[qid] = list end
    for qid, list in pairs(QuestData.JournalChains or EMPTY) do chains[qid] = list end
    QuestData.UnlockChains = chains
end

---------------------------------------------------------------------------------------
-- One quest's facts, for --why
---------------------------------------------------------------------------------------

local FACT_TABLES = { "StartAlts", "EndAlts", "Rules", "Routes", "RequiredClasses", "ProvidedItems", "StartItems",
    "QuestItems", "Repeatable", "Prev", "Chains", "ChainNext", "DropRates", "ObjectiveDungeons", "EndpointDungeons" }

function BUILD.FACTS(questID)
    local row = AzerothAtlas.Modules.Quest.Catalog.Quests[questID]
    local out = {}
    if row then
        out.Quest = VIEW_SER(row.Quest)
        out.Start = VIEW_SER(row.Start)
        out.End = VIEW_SER(row.End)
        for index, list in pairs(row.Objectives or EMPTY) do out["Objectives[" .. index .. "]"] = VIEW_SER(list) end
    end
    for _, name in ipairs(FACT_TABLES) do
        local t = QuestData[name]
        if type(t) == "table" and t[questID] ~= nil then out[name] = VIEW_SER(t[questID]) end
    end
    local blacklisted = false
    for id in tostring(QuestData.Blacklist or ""):gmatch("%d+") do
        if tonumber(id) == questID then blacklisted = true end
    end
    out.Blacklisted = tostring(blacklisted)
    return out
end
