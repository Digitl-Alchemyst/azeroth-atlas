-- Azeroth Atlas | Tools/quest_db/view.lua
-- The quest database as the game's own code sees it, written out entry by
-- entry so two builds can be compared (Tools/quest_db/view.py). Runs inside
-- lupa after the quest data and code are loaded and the catalog is built.
--
-- VIEW_SECTION(name) returns { [key] = "canonical text" } for one section:
--   rows      every catalog row after the game has applied all its layers
--   data      every table in AzerothAtlas.QuestData, entry by entry
--   dungeon   the Dungeon Journal's tables (DungeonLoot, the FDJ snapshot,
--             DungeonRoomData) entry by entry
--   derived   per quest, what the catalog, rules and recordings answer
--   dungeons  per Dungeon Journal entry: its quests, each one's chain as
--             Horde and as Alliance, pickup text and pin
-- Keys starting with "_" are caches and are left out.

local Q = AzerothAtlas.Modules.Quest
local QuestData = AzerothAtlas.QuestData

local function ser(v, depth, seen)
    local t = type(v)
    if t == "string" then return string.format("%q", v) end
    if t == "number" then
        if v == math.floor(v) and math.abs(v) < 1e15 then return string.format("%d", v) end
        return string.format("%.10g", v)
    end
    if t == "boolean" or t == "nil" then return tostring(v) end
    if t ~= "table" then return "<" .. t .. ">" end
    if seen[v] then return "<cycle>" end
    if depth > 14 then return "<deep>" end
    seen[v] = true
    local keys = {}
    for k, val in pairs(v) do
        if not (type(k) == "string" and k:sub(1, 1) == "_") and type(val) ~= "function" then
            keys[#keys + 1] = k
        end
    end
    table.sort(keys, function(a, b)
        local ta, tb = type(a), type(b)
        if ta ~= tb then return ta < tb end
        if ta == "boolean" then return tostring(a) < tostring(b) end
        return a < b
    end)
    local parts = {}
    for _, k in ipairs(keys) do
        parts[#parts + 1] = "[" .. ser(k, depth + 1, seen) .. "]=" .. ser(v[k], depth + 1, seen)
    end
    seen[v] = nil
    return "{" .. table.concat(parts, ",") .. "}"
end
function VIEW_SER(v) return ser(v, 0, {}) end

local function pack(...) return { n = select("#", ...), ... } end
local function call(fn, ...)
    local r = pack(pcall(fn, ...))
    if not r[1] then return "ERROR " .. tostring(r[2]) end
    local out = {}
    for i = 2, r.n do out[i - 1] = r[i] end
    out.n = r.n - 1
    return ser(out, 0, {})
end

-- One table, entry by entry, under prefix.
local function entries(out, prefix, t)
    if type(t) ~= "table" then
        out[prefix] = ser(t, 0, {})
        return
    end
    for k, v in pairs(t) do
        if not (type(k) == "string" and k:sub(1, 1) == "_") and type(v) ~= "function" then
            out[prefix .. "." .. tostring(k)] = ser(v, 0, {})
        end
    end
end

local RACES = {     -- id, faction
    { 1, "Alliance" }, { 3, "Alliance" }, { 4, "Alliance" }, { 7, "Alliance" },
    { 2, "Horde" }, { 5, "Horde" }, { 6, "Horde" }, { 8, "Horde" },
}
local RACE_BIT = { [22] = 2 ^ 21, [24] = 2 ^ 23, [25] = 2 ^ 24, [26] = 2 ^ 25, [95] = 2 ^ 32, [96] = 2 ^ 33 }
local function raceBit(id) return RACE_BIT[id] or (id <= 11 and 2 ^ (id - 1)) end

-- Who may take the quest, by faction and race, as the game decides it:
-- the row's side and the rule's race mask, each with its way round them
-- (the recordings, Wowhead's side). VIEW_SIDE_RULES = "built" checks only
-- the side and mask (the build folded the rest into them).
local FACTION_RACES = {
    Alliance = { 1, 4, 8, 64, 1024, 2 ^ 32 },
    Horde = { 2, 16, 32, 128, 512, 2 ^ 33 },
}
local FACTION_SIDE = { Alliance = 1, Horde = 2 }
local function wowheadAllows(questID, mask, faction)
    local side = (QuestData.WowheadSide or {})[questID]
    if side == nil then return false end
    for _, b in ipairs(FACTION_RACES[faction]) do
        if math.floor(mask / b) % 2 == 1 then return false end
    end
    return side == 0 or side == FACTION_SIDE[faction]
end
local function access(questID)
    local Catalog, Rules = Q.Catalog, Q.Rules
    local h = Catalog:GetHeader(questID)
    local packed = (QuestData.Rules or {})[questID]
    local mask = type(packed) == "string" and tonumber(packed:match("r=(%d+)")) or nil
    local out = {}
    for _, f in ipairs({ "Alliance", "Horde" }) do
        local sideOK = not (h and ((h.side == 1 and f == "Horde") or (h.side == 2 and f == "Alliance")))
        if not sideOK and VIEW_SIDE_RULES ~= "built" then sideOK = Rules:RecordedForFaction(questID, f) end
        out[f] = sideOK
    end
    for _, r in ipairs(RACES) do
        local ok = true
        if mask then
            ok = math.floor(mask / raceBit(r[1])) % 2 == 1
            if not ok and VIEW_SIDE_RULES ~= "built" then
                ok = Rules:RecordedForFaction(questID, r[2]) or wowheadAllows(questID, mask, r[2])
            end
        end
        out["race" .. r[1]] = ok
    end
    return ser(out, 0, {})
end

local function questIds()
    local ids, seen = {}, {}
    local function add(id) if type(id) == "number" and not seen[id] then seen[id] = true; ids[#ids + 1] = id end end
    for id in pairs(Q.Catalog.Quests) do add(id) end
    for id in pairs(QuestData.Rules or {}) do add(id) end
    table.sort(ids)
    return ids
end

-- The objective texts the recordings know for a quest (for SourceNpcs).
local function recordedTexts(questID)
    local c = Q.Collector and Q.Collector:Combined(questID)
    local texts = {}
    for _, o in pairs(c and c.obj or {}) do
        if type(o.text) == "string" then texts[#texts + 1] = o.text end
    end
    table.sort(texts)
    return texts
end

local SECTIONS = {}

function SECTIONS.rows()
    local out = {}
    for id, row in pairs(Q.Catalog.Quests) do out[tostring(id)] = ser(row, 0, {}) end
    return out
end

function SECTIONS.data()
    local out = {}
    for name, t in pairs(QuestData) do
        if name ~= "Chunks" and name ~= "Collected" then entries(out, name, t) end
    end
    return out
end

function SECTIONS.dungeon()
    local out = {}
    for name, t in pairs(AzerothAtlas.DungeonLoot or {}) do entries(out, "DungeonLoot." .. name, t) end
    local dj = AzerothAtlas.DungeonJournal
    if dj and dj.DB then entries(out, "DungeonJournal.DB", dj.DB) end
    for name, t in pairs(AzerothAtlas.DungeonRoomData or {}) do entries(out, "DungeonRoomData." .. name, t) end
    return out
end

function SECTIONS.derived()
    local Catalog, Rules, Collector = Q.Catalog, Q.Rules, Q.Collector
    local out = {}
    for _, id in ipairs(questIds()) do
        local d = {}
        d.header = call(Catalog.GetHeader, Catalog, id)
        d.name = call(Catalog.GetName, Catalog, id)
        d.start = call(Catalog.GetEndpoints, Catalog, id, false)
        d["end"] = call(Catalog.GetEndpoints, Catalog, id, true)
        d.startDungeons = call(Catalog.GetEndpointDungeons, Catalog, id, false)
        d.endDungeons = call(Catalog.GetEndpointDungeons, Catalog, id, true)
        d.route = call(Catalog.GetRoute, Catalog, id)
        d.blacklisted = call(Catalog.IsBlacklisted, Catalog, id)
        d.kind = call(Catalog.QuestKind, Catalog, id)
        d.chainPart = call(Catalog.GetChainPart, Catalog, id)
        d.prerequisite = call(Catalog.GetPrerequisite, Catalog, id)
        d.questDungeon = call(Catalog.GetQuestDungeon, Catalog, id)
        d.chainDungeon = call(Catalog.GetChainDungeon, Catalog, id)
        d.chainDungeonParts = call(Catalog.GetChainDungeonParts, Catalog, id)
        d.turnInNote = call(Catalog.TurnInNote, Catalog, id)
        d.holdNote = call(Catalog.QuestHoldNote, Catalog, id)
        d.otherClass = call(Catalog.OtherClassQuest, Catalog, id)
        d.numObjectives = call(Catalog.GetNumObjectives, Catalog, id)
        local n = tonumber((Catalog.GetNumObjectives and select(2, pcall(Catalog.GetNumObjectives, Catalog, id))) or 0) or 0
        for i = 1, math.max(n, 6) do d["geo" .. i] = call(Catalog.GetObjectiveGeo, Catalog, id, i) end
        d.prereqs = call(Rules.Prereqs, Rules, id)
        d.minLevel = call(Rules.GetMinLevel, Rules, id)
        d.startItem = call(Rules.GetStartItem, Rules, id)
        d.questItems = call(Rules.GetQuestItems, Rules, id)
        d.access = access(id)
        d.dropRates = call(Collector.DropRates, Collector, id)
        for _, text in ipairs(recordedTexts(id)) do
            d["sourceNpcs:" .. text] = call(Collector.SourceNpcs, Collector, id, text)
        end
        out[tostring(id)] = ser(d, 0, {})
    end
    -- The catalog's indexes.
    for _, name in ipairs({ "GiversByMap", "GiversByDungeon", "DungeonsByOwner" }) do
        entries(out, "index." .. name, Catalog[name])
    end
    return out
end

function SECTIONS.dungeons()
    local Index = Q.DungeonIndex
    local EventBus = AzerothAtlas.Core.EventBus
    local out = {}
    if not Index then return out end
    local list = Index:List()
    local all = {}
    for _, e in ipairs(list) do all[#all + 1] = e end
    for _, e in ipairs(Index:Chains()) do all[#all + 1] = e end
    for _, f in ipairs({ "Horde", "Alliance" }) do
        PLAYER.faction = f
        PLAYER.race = (f == "Horde") and 2 or 1
        Q.Rules._raceBit = nil
        EventBus:Fire("QUEST_CATALOG_READY")     -- clears the chain cache
        for _, e in ipairs(all) do
            e.goals = nil
            local goals = Index:Goals(e)
            local d = { goals = goals, pickup = {}, chain = {} }
            for _, q in ipairs(goals) do
                d.chain[q] = Index:Chain(q)
                d.pickup[q] = Index:PickupText(e, q)
            end
            out[tostring(e.id) .. "@" .. f] = ser(d, 0, {})
        end
    end
    PLAYER.faction, PLAYER.race = "Horde", 2
    Q.Rules._raceBit = nil
    EventBus:Fire("QUEST_CATALOG_READY")
    for _, id in ipairs(questIds()) do
        local pin = pack(Index:PickupPin(id))
        local info = Index:QuestInfo(id)
        local dgf = Index:DGFQuest(id)
        if pin[1] or info or dgf then
            out["quest." .. id] = ser({ pin = pin, info = info, dgf = dgf }, 0, {})
        end
    end
    return out
end

function VIEW_SECTION(name)
    return SECTIONS[name]()
end
