-- Azeroth Atlas | Quest / DungeonIndex
-- What belongs to each dungeon, for the Dungeon Journal (DungeonJournal.lua),
-- the planner (DungeonPlan.lua) and the run recorder (DungeonRun.lua).
--
--   Index:List()        every dungeon and wing, by level (Quest/Data/DungeonList.lua,
--                       from the game's GroupFinderActivity table)
--   Index:Get(id)       one entry by activity id
--   Index:Goals(e)      the quests for it, as the quest database build worked
--                       them out (QuestData.DungeonGoals): done inside it, the
--                       ones Forever Dungeon Journal and Dungeon Questie list for
--                       it, the ones picked up inside
--   Index:Chain(id)     the quests that must be done before one, first step first
--   Index:Bosses(e)     bosses and rares, with loot (Quest/Data/DungeonLootData.lua)
--   Index:ForInstance() the entry for the dungeon the player is standing in
--
-- Entry: { id, name, inst, min, max, fdj, wing, base, key (QuestData.Instances
-- key: what the map and the quest data call the dungeon), data (FDJ's record) }.
--
--   Index:Raids()       the raids (Quest/Data/RaidData.lua), the journal's Raids
--                       tab: entries with raid = true, size, and data = the
--                       raid's record. Get and ForInstance find them too; they
--                       aren't in List(), so nothing that walks the dungeons
--                       (level order, defaults, the planner's lists) meets one.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Index = {}
Q.DungeonIndex = Index

local EMPTY = {}

local function questData() return AzerothAtlas.QuestData or EMPTY end
local function lootData() return AzerothAtlas.DungeonLoot or EMPTY end

local function plain(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end

---------------------------------------------------------------------------------------
-- The list
---------------------------------------------------------------------------------------

function Index:List()
    if self.list then return self.list end
    local Catalog = Q.Catalog
    local list, byId = {}, {}
    local dungeons = lootData().Dungeons or EMPTY
    for _, row in ipairs(questData().DungeonList or EMPTY) do
        local key = Catalog and Catalog:InstanceKey(row.inst)
        local data = dungeons[row.fdj]
        if key or data then
            local e = {
                id = row.id, name = row.name, inst = row.inst, min = row.min, max = row.max,
                fdj = row.fdj, wing = row.wing, key = key, data = data,
                base = row.wing and (row.name:match("^(.-) %- ") or row.name:match("^(.-) %(")
                    or row.name:gsub("^%a+ ", "")) or row.name,
            }
            list[#list + 1] = e
            byId[e.id] = e
        end
    end
    -- Wings of one instance know each other (shared quests, "which wing am I in").
    local byInst = {}
    for _, e in ipairs(list) do
        byInst[e.inst] = byInst[e.inst] or {}
        table.insert(byInst[e.inst], e)
    end
    for _, e in ipairs(list) do
        local wings = byInst[e.inst]
        e.wings = (#wings > 1) and wings or nil
    end
    -- Forever Dungeon Journal's quest chain pages (Cozy Sleeping Bag, Onyxia
    -- Attunement, Tier 0.5, ...), in the same dropdown: entries with
    -- chain = true and no instance.
    local chains = {}
    for name, d in pairs(lootData().Chains or EMPTY) do
        local lo, hi = tostring(d.level or ""):match("^(%d+)%-(%d+)")
        lo = tonumber(lo) or tonumber(tostring(d.level or ""):match("^(%d+)")) or 1
        hi = tonumber(hi) or 60
        -- links: the dungeon pages that link to it (our key and attunement
        -- pages name them; else the dungeon it's for).
        local e = { id = "chain:" .. name, name = name, chain = true, min = lo, max = hi, fdj = name, data = d,
            base = name, parent = d.parent, links = d.dungeons or (d.parent and { d.parent }) or nil }
        chains[#chains + 1] = e
        byId[e.id] = e
    end
    table.sort(chains, function(a, b)
        if a.min ~= b.min then return a.min < b.min end
        return a.name < b.name
    end)
    -- The raids, in the file's order (Quest/Data/RaidData.lua).
    local raids = {}
    for _, r in ipairs(AzerothAtlas.RaidData or EMPTY) do
        local e = {
            id = r.id, name = r.name, inst = r.inst, min = r.min, max = r.max, raid = true, size = r.size,
            activity = r.activity, fdj = r.name, base = r.name, data = r,
            key = Catalog and Catalog:InstanceKey(r.inst),
        }
        raids[#raids + 1] = e
        byId[e.id] = e
        byInst[e.inst] = byInst[e.inst] or { e }
    end
    self.list, self.byId, self.byInst, self.chains, self.raids = list, byId, byInst, chains, raids
    return list
end

-- The raids (the journal's Raids tab).
function Index:Raids()
    self:List()
    return self.raids
end

-- The quest chain pages, by level.
function Index:Chains()
    self:List()
    return self.chains
end

-- The key and attunement pages a dungeon's page links to (Key to
-- Scholomance, Seal of Ascension, ...; 2026-12-10), in level order.
function Index:PagesFor(e)
    local out = {}
    if not e or e.chain then return out end
    for _, c in ipairs(self:Chains()) do
        for _, name in ipairs(c.links or EMPTY) do
            if name == e.fdj or name == e.base or name == e.name then
                out[#out + 1] = c
                break
            end
        end
    end
    return out
end

-- Everything Forever Dungeon Journal knows about a quest (objective, pickup,
-- turn-in, note, warning, rewards, xp, rewardSummary), from any dungeon or
-- chain page - or nil.
function Index:QuestInfo(questID)
    if not self.questInfo then
        local map = {}
        for _, group in ipairs({ lootData().Dungeons or EMPTY, lootData().Chains or EMPTY }) do
            for _, d in pairs(group) do
                for _, q in ipairs(d.quests or EMPTY) do
                    if q.id and not map[q.id] then map[q.id] = q end
                end
            end
        end
        self.questInfo = map
    end
    return self.questInfo[questID]
end

function Index:Get(id)
    self:List()
    return self.byId[id]
end

-- The game's own suggested levels (C_LFGList), where it has them, else ours.
function Index:Levels(e)
    if not e then return nil end
    -- A raid the group finder doesn't list: its id is no activity of the game's.
    if e.raid and not e.activity then return e.min, e.max end
    if e.liveMin == nil then
        e.liveMin = false
        local api = C_LFGList and C_LFGList.GetActivityInfoTable
        if type(api) == "function" then
            local ok, info = pcall(api, e.activity or e.id)
            if ok and type(info) == "table" then
                local lo, hi = plain(info.minLevelSuggestion), plain(info.maxLevelSuggestion)
                if type(lo) == "number" and type(hi) == "number" and lo > 0 and hi >= lo then
                    e.liveMin, e.liveMax = lo, hi
                end
            end
        end
    end
    if e.liveMin then return e.liveMin, e.liveMax end
    return e.min, e.max
end

-- The entry for the dungeon the player is in, or nil. For a dungeon with
-- wings: the focused wing when it's this instance, else the wing the run
-- recorder settled on, else the first.
function Index:ForInstance()
    if not IsInInstance or not IsInInstance() then return nil end
    local inst = GetInstanceInfo and tonumber(plain((select(8, GetInstanceInfo()))))
    if not inst then return nil end
    self:List()
    local wings = self.byInst[inst]
    if not wings then return nil end
    if #wings == 1 then return wings[1] end
    local Focus = Q.DungeonFocus
    local focused = Focus and self:Get(Focus:Dungeon())
    if focused and focused.inst == inst then return focused end
    local Run = Q.DungeonRun
    local wing = Run and Run:Wing(inst)
    if wing and self.byId[wing] then return self.byId[wing] end
    return wings[1]
end

---------------------------------------------------------------------------------------
-- Quests
---------------------------------------------------------------------------------------

-- [instances key] = { questID, ... } for every quest done inside a dungeon,
-- built once per catalog (it asks every quest; QuestDebug's index does too).
function Index:ByKey()
    local Catalog = Q.Catalog
    if not (Catalog and Catalog.Ready) then return EMPTY end
    if self.byKey and self.byKeyCount == Catalog.Count then return self.byKey end
    local byKey = {}
    for id in pairs(Catalog.Quests) do
        if not Catalog:IsBlacklisted(id) then
            local ok, key = pcall(Catalog.GetQuestDungeon, Catalog, id)
            if ok and key then
                byKey[key] = byKey[key] or {}
                table.insert(byKey[key], id)
            end
        end
    end
    self.byKey, self.byKeyCount = byKey, Catalog.Count
    return byKey
end

-- The quests for a dungeon entry: { questID, ... } in the journal's order,
-- and a set. Every faction's - DungeonPlan leaves out the other side's.
-- Worked out by the quest database build (Tools/quest_db/apply.lua,
-- BUILD.dungeons: Forever Dungeon Journal's lists, quests done or picked
-- up inside, Dungeon Questie's reviewed lists).
function Index:Goals(e)
    local Catalog = Q.Catalog
    if not e or not (Catalog and Catalog.Ready) then return EMPTY, EMPTY end
    if e.goals then return e.goals, e.goalSet end
    local list, set = {}, {}
    for _, id in ipairs((questData().DungeonGoals or EMPTY)[e.id] or EMPTY) do
        list[#list + 1] = id
        set[id] = true
    end
    e.goals, e.goalSet = list, set
    return list, set
end

-- Where a quest is picked up, in words: Forever Dungeon Journal's for this
-- entry ("Thom Filch, by the bridge"), else Dungeon Questie's - or nil.
function Index:PickupText(e, questID)
    local hand = self:HandPickupText(questID)
    if hand then return hand end
    local fdj = e and (questData().DungeonPickups or EMPTY)[e.id]
    if fdj and fdj[questID] then return fdj[questID] end
    local d = self:DGFQuest(questID)
    return d and d.pickup or nil
end

-- Our own words for where a quest is picked up (hand fix journal_pickup,
-- Tools/quest_db/fixes: Feeding Time!, from the Flesh-Eating Lasher near the
-- end of Blackmaw Hold, and what to bring), or nil.
function Index:HandPickupText(questID)
    return (questData().JournalPickups or EMPTY)[questID]
end

-- Dungeon Questie's record of a quest: { pickup, pin = { map, x, y, giver }, prereqs }.
function Index:DGFQuest(questID)
    return (questData().DungeonQuests or EMPTY)[questID]
end

-- A place in words, "Zone - Subzone": the zone map's name and the subzone
-- whose area (the map's area labels, Map/Data/AreaLabels.lua) holds the
-- point, else the nearest.
local SUBZONE_NEAR = 12      -- zone percent: a label centre this close counts
function Index.PlaceName(map, x, y)
    if not map then return nil end
    local zone
    if C_Map and C_Map.GetMapInfo then
        local ok, info = pcall(C_Map.GetMapInfo, map)
        zone = ok and type(info) == "table" and info.name or nil
    end
    local Map = AzerothAtlas.Map
    zone = (zone ~= "" and zone) or (Map and Map.ZoneNames and Map.ZoneNames[map]) or nil
    local sub
    local labels = x and y and Map and Map.AreaLabels and Map.AreaLabels[map]
    if labels then
        local best, bestArea, near, nearD
        for _, l in ipairs(labels) do
            local dx, dy = math.abs(x - l[2]), math.abs(y - l[3])
            if dx <= l[4] / 2 and dy <= l[5] / 2 then
                local area = l[4] * l[5]
                if not best or area < bestArea then best, bestArea = l, area end
            end
            local d = dx * dx + dy * dy
            if d <= SUBZONE_NEAR * SUBZONE_NEAR and (not near or d < nearD) then near, nearD = l, d end
        end
        local l = best or near
        if l and C_Map and C_Map.GetAreaInfo then
            local ok, n = pcall(C_Map.GetAreaInfo, l[1])
            if ok and type(n) == "string" and n ~= "" and n ~= zone then sub = n end
        end
    end
    if zone and sub then return zone .. " - " .. sub end
    return zone or sub
end

-- For an NPC with no fixed spot (Catalog:WanderPaths: Rexxar), in place
-- of a place name.
local BLUE_LINE = "walks the blue line on the map"

-- Where to pick a quest up, as "Zone - Subzone" (its nearest giver), or nil
-- for one picked up inside a dungeon or not placed.
local whereCache = {}
function Index:WhereText(questID)
    if not questID then return nil end
    local c = whereCache[questID]
    if c and (c.text or GetTime() - c.at < 30) then return c.text end
    local text
    local Routing, Map = Q.Routing, AzerothAtlas.Map
    if Routing and Routing.PickupRes and Map and Map.WorldToZone then
        local px, py, cont
        if Routing.GetPlayerPos then px, py, cont = Routing:GetPlayerPos() end
        local ok, res, inside = pcall(Routing.PickupRes, questID, px or 0, py or 0, cont)
        if ok and res and res.patrol then
            text = BLUE_LINE
        elseif ok and res and res.mId and not res.inside and not res.entrance and not inside then
            local zx, zy = Map:WorldToZone(res.mId, res.x, res.y)
            text = Index.PlaceName(res.mId, zx, zy)
        end
    end
    if not text then
        local m, x, y = self:PickupPin(questID)
        if m then text = Index.PlaceName(m, x, y) end
    end
    whereCache[questID] = { text = text, at = GetTime() }
    return text
end

-- Where a quest in your log takes you next, as "Zone - Subzone": the
-- arrow's own answer for it (its objective, or its turn-in when done),
-- else where it's turned in.
function Index:QuestPlaceText(questID)
    local Routing, Map, Catalog = Q.Routing, AzerothAtlas.Map, Q.Catalog
    local entry = Routing and Routing.QuestInfo and Routing.QuestInfo[questID]
    local res = entry and entry.res
    if res and res.entrance then return res.name end
    if res and res.patrol then return BLUE_LINE end
    if res and res.mId and not res.inside and Map and Map.WorldToZone then
        local ok, zx, zy = pcall(Map.WorldToZone, Map, res.mId, res.x, res.y)
        local t = ok and zx and Index.PlaceName(res.mId, zx, zy)
        if t then return t end
    end
    local list = Catalog and Catalog:GetEndpoints(questID, true)
    if list then
        local _, zone, x, y = Catalog:UnpackSE(list[1])
        if zone and (x > 0 or y > 0) then return Index.PlaceName(zone, x, y) end
    end
    return nil
end

-- Where a quest's giver stands by Dungeon Questie: map, x, y (0-100), giver - or nil.
function Index:PickupPin(questID)
    local d = self:DGFQuest(questID)
    local pin = d and d.pin
    if not pin then return nil end
    return pin[1], pin[2], pin[3], pin[4]
end

-- The quests that must be done before questID, first step first (questID
-- itself not included). Forever Dungeon Journal's "required to unlock"
-- chains win (they leave out optional breadcrumbs); otherwise the
-- prerequisites are followed back (QuestieDB's rules, Carbonite's QuestPrev),
-- taking the first of "any of" lists.
local chainCache = {}
EventBus:Subscribe("QUEST_CATALOG_READY", function()
    for k in pairs(chainCache) do chainCache[k] = nil end
    Index.byKey = nil
    for _, e in ipairs(Index.list or EMPTY) do e.goals = nil end
    for _, e in ipairs(Index.raids or EMPTY) do e.goals = nil end
end)

-- The other faction's quest (never for this character)?
local function otherSide(id)
    local h = Q.Catalog and Q.Catalog:GetHeader(id)
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return h and ((h.side == 1 and f == "Horde") or (h.side == 2 and f == "Alliance")) or false
end

-- This faction's twin of a one-faction quest: one of the "any of" quests
-- before `after` (QuestieDB's preQuestSingle lists both sides), else a quest
-- of the same name leading to the same next quest.
local byName
function Index.Counterpart(id, after)
    local Rules, Catalog = Q.Rules, Q.Catalog
    if after and Rules and Rules.Prereqs then
        local _, any = Rules:Prereqs(after)
        for _, p in ipairs(any or EMPTY) do
            if p ~= id and Catalog.Quests[p] and not otherSide(p) then return p end
        end
    end
    local h = Catalog:GetHeader(id)
    if not (h and h.name) then return nil end
    if not byName or byName.count ~= Catalog.Count then
        byName = { count = Catalog.Count }
        for qid in pairs(Catalog.Quests) do
            local hh = Catalog:GetHeader(qid)
            if hh and hh.name then
                local l = byName[hh.name]
                if not l then l = {}; byName[hh.name] = l end
                l[#l + 1] = qid
            end
        end
    end
    for _, p in ipairs(byName[h.name] or EMPTY) do
        local ph = Catalog:GetHeader(p)
        if p ~= id and ph and not otherSide(p) and (ph.nextId or 0) == (h.nextId or 0) and (h.nextId or 0) ~= 0 then
            return p
        end
    end
    return nil
end

function Index:Chain(questID)
    local hit = chainCache[questID]
    if hit then return hit end
    local list = {}
    local fixed = (questData().UnlockChains or EMPTY)[questID]
    if fixed then
        -- What the quest data says comes before FDJ's first step too: FDJ
        -- leaves out "optional" introductory quests the game still asks for
        -- (Sunken Temple's Cenarion Aid).
        local first = fixed[1]
        local seen = { [questID] = true }
        for _, id in ipairs(fixed) do seen[id] = true end
        if first and first ~= questID then
            chainCache[questID] = EMPTY   -- a loop in the data can't recurse forever
            for _, id in ipairs(self:Chain(first)) do
                if not seen[id] then
                    seen[id] = true
                    list[#list + 1] = id
                end
            end
        end
        -- FDJ's chains name one faction's quest (The Sunken Temple 3445,
        -- Alliance); the other side's twin (3380, Camp Mojache) takes its
        -- place.
        for i, id in ipairs(fixed) do
            local alt = otherSide(id) and Index.Counterpart(id, fixed[i + 1] or questID)
            if alt and not seen[alt] then
                seen[alt] = true
                for _, pre in ipairs(self:Chain(alt)) do
                    if not seen[pre] then
                        seen[pre] = true
                        list[#list + 1] = pre
                    end
                end
                list[#list + 1] = alt
            else
                list[#list + 1] = id
            end
        end
    else
        local Rules, Catalog = Q.Rules, Q.Catalog
        local seen, order = { [questID] = true }, {}
        local function walk(id, depth)
            if depth > 25 then return end
            local all, any
            if Rules and Rules.Prereqs then
                all, any = Rules:Prereqs(id)
            else
                local p = Catalog:GetPrerequisite(id)
                all = p and { p } or nil
            end
            -- Nothing known here: Dungeon Questie's reviewed prerequisites.
            if not (all and all[1]) and not (any and any[1]) then
                local d = Index:DGFQuest(id)
                all = d and d.prereqs or nil
            end
            local need = {}
            for _, p in ipairs(all or EMPTY) do need[#need + 1] = p end
            if any and any[1] then
                -- "Any of": the one already done, else the first this side can do
                -- (not one the game doesn't have: Zverenhoff's Argent Dawn
                -- Commission, for the Scourgestone turn-ins, 2026-12-07).
                local pick
                for _, p in ipairs(any) do
                    if Rules and Rules.IsMet and Rules:IsMet(p) then pick = p break end
                end
                if not pick then
                    local faction = UnitFactionGroup and UnitFactionGroup("player")
                    for _, p in ipairs(any) do
                        local h = not Catalog:IsBlacklisted(p) and Catalog:GetHeader(p)
                        if h and not ((h.side == 1 and faction == "Horde") or (h.side == 2 and faction == "Alliance")) then
                            pick = p
                            break
                        end
                    end
                end
                need[#need + 1] = pick or any[1]
            end
            for _, p in ipairs(need) do
                if not seen[p] and Catalog.Quests[p] then
                    seen[p] = true
                    walk(p, depth + 1)
                    order[#order + 1] = p
                end
            end
        end
        walk(questID, 0)
        list = order
    end
    chainCache[questID] = list
    return list
end

---------------------------------------------------------------------------------------
-- Bosses
---------------------------------------------------------------------------------------

-- The order a usual run meets the bosses, by the journal's name (e.fdj),
-- with Sunken Temple's groups kept together. Bosses not named keep their
-- place after these.
local BOSS_ORDER = {
    ["Sunken Temple"] = {
        "Atal'alarion",                 -- the statue ring, first in
        "Altar Bosses",                 -- the six trolls on the balconies
        "Jammal'an the Prophet",        -- the Lair of the Chosen: both trolls
        "Ogom the Wretched",
        "Avatar of Hakkar",             -- the egg (optional)
        "Dreamscythe & Weaver",         -- the four dragons
        "Morphaz & Hazzas",
        "Shade of Eranikus",            -- last
    },
}
local function ordered(e, list)
    local order = BOSS_ORDER[e.fdj or ""] or BOSS_ORDER[e.name or ""]
    if not order then return list end
    local rank = {}
    for i, n in ipairs(order) do rank[n] = i end
    local pos = {}
    for i, b in ipairs(list) do pos[b] = i end
    table.sort(list, function(a, b)
        local ra, rb = rank[a.name] or (#order + pos[a]), rank[b.name] or (#order + pos[b])
        return ra < rb
    end)
    return list
end

-- { { name, npc, rare, level, aliases, loot = { {id, quality, slot, name}, ... } }, ... }
-- in the journal's order, trash and hidden ones left out.
function Index:Bosses(e)
    if not e then return EMPTY end
    if e.bosses then return e.bosses end
    local list = {}
    for _, b in ipairs((e.data and e.data.bosses) or EMPTY) do
        if not b.trash and not b.hidden then list[#list + 1] = b end
    end
    -- Rares the mob data has that Forever Dungeon Journal doesn't.
    local data = AzerothAtlas.DungeonMobs
    if data and data.Trash and e.id then
        local have = {}
        for _, b in ipairs(list) do
            if b.npc then have[b.npc] = true end
            have[b.name] = true
            for _, a in ipairs(b.aliases or EMPTY) do have[a] = true end
        end
        for _, row in ipairs(data.Trash[e.id] or EMPTY) do
            local m = data.Mobs and data.Mobs[row[1]]
            if m and (m[4] == 2 or m[4] == 4) and not have[row[1]] and not have[m[1]] then
                local loot = {}
                for _, it in ipairs(m.loot or EMPTY) do loot[#loot + 1] = { it[1], it[2], it[3], it[4] } end
                list[#list + 1] = { name = m[1], npc = row[1], rare = true, level = m[3], aliases = { m[1] },
                    loot = loot, mob = m }
            end
        end
    end
    if #list == 0 then
        local snap = AzerothAtlas.DungeonJournal and AzerothAtlas.DungeonJournal.DB
        for _, b in ipairs((snap and snap[e.fdj] and snap[e.fdj].bosses) or EMPTY) do
            if not b.trash and b.name then
                list[#list + 1] = { name = b.name, npc = b.npcID, aliases = b.aliases, loot = EMPTY }
            end
        end
    end
    e.bosses = ordered(e, list)
    return e.bosses
end

-- The trash-drops record (FDJ's "Trash Drops"), if any.
function Index:TrashLoot(e)
    for _, b in ipairs((e and e.data and e.data.bosses) or EMPTY) do
        if b.trash then return b end
    end
    return nil
end

local function lower(s)
    return type(s) == "string" and (s:lower():gsub("\226\128\153", "'")) or nil
end

-- The boss record of entry e matching an npc id or a name (or alias), or nil.
function Index:BossFor(e, npc, name)
    local want = lower(name)
    for _, b in ipairs(self:Bosses(e)) do
        if npc and b.npc == npc then return b end
    end
    if want then
        for _, b in ipairs(self:Bosses(e)) do
            if lower(b.name) == want then return b end
            for _, a in ipairs(b.aliases or EMPTY) do
                if lower(a) == want then return b end
            end
        end
    end
    -- One of a group shown as one boss (Gasher, of Sunken Temple's
    -- Altar Bosses): a boss kill of its own, not trash.
    for _, b in ipairs((e and e.data and e.data.bosses) or EMPTY) do
        if b.childOf and ((npc and b.npc == npc) or (want and lower(b.name) == want)) then return b end
        if b.childOf and want then
            for _, a in ipairs(b.aliases or EMPTY) do
                if lower(a) == want then return b end
            end
        end
    end
    return nil
end

-- The bosses a group stands for (Sunken Temple's Altar Bosses: the six
-- troll guardians), or EMPTY; it's down when they all are.
function Index:Children(e, b)
    if not (e and b and b.name) then return EMPTY end
    local out
    for _, c in ipairs((e.data and e.data.bosses) or EMPTY) do
        if c.childOf == b.name then
            out = out or {}
            out[#out + 1] = c
        end
    end
    return out or EMPTY
end

-- The boss an encounter id stands for: entry, boss - from FDJ's encounter
-- table, else the game's own (DungeonEncounter) by name.
function Index:BossForEncounter(encounterID, inst)
    self:List()
    local fdjEnc = lootData().Encounters and lootData().Encounters[encounterID]
    if fdjEnc then
        for _, e in ipairs(self.list) do
            if e.fdj == fdjEnc[1] then
                local b = self:BossFor(e, nil, fdjEnc[2])
                if b then return e, b end
            end
        end
    end
    local game = questData().Encounters and questData().Encounters[encounterID]
    if game then
        for _, e in ipairs(self.byInst[game[1]] or EMPTY) do
            local b = self:BossFor(e, nil, game[2])
            if b then return e, b end
        end
    end
    return nil
end

-- Every item a boss can drop, its own loot then the shared list.
function Index:BossLoot(b)
    if not b then return EMPTY end
    if b._all then return b._all end
    local all, seen = {}, {}
    for _, list in ipairs({ b.loot or EMPTY, b.shared or EMPTY, b.probable or EMPTY }) do
        for _, it in ipairs(list) do
            if not seen[it[1]] then
                seen[it[1]] = true
                all[#all + 1] = it
            end
        end
    end
    b._all = all
    return all
end

---------------------------------------------------------------------------------------
-- Enemies: trash mobs, their loot, and "!" on dangerous abilities (CC,
-- heals, enrages); bosses' abilities too. Quest/Data/DungeonMobData.lua
-- (Tools/one_off_imports/import_vmangos_mobs.py): classic dungeons' spawns, casts and
-- drops; Forever's own dungeons only have what your runs saw.
---------------------------------------------------------------------------------------

local function mobData() return AzerothAtlas.DungeonMobs or EMPTY end

Index.DANGER_LABEL = { cc = "CC", heal = "Heals", enrage = "Enrages" }
Index.DANGER_COLOR = { cc = "|cffff60ff", heal = "|cff40ff80", enrage = "|cffff4020" }

-- { id, name, tag, text } for a spell id, or nil.
function Index:Spell(id)
    local s = (mobData().Spells or EMPTY)[id]
    if not s then return nil end
    return { id = id, name = s[1], tag = s[2], text = s[3] ~= "" and s[3] or nil }
end

-- The spells of a list of ids, and the danger set { cc = true, ... }.
function Index:Abilities(ids)
    local out, danger = {}, {}
    for _, id in ipairs(ids or EMPTY) do
        local s = self:Spell(id)
        if s then
            out[#out + 1] = s
            if s.tag then danger[s.tag] = true end
        end
    end
    return out, danger
end

-- A boss's abilities (by its npc, else by name among the mob data's bosses).
function Index:BossAbilities(b)
    if not b then return EMPTY, EMPTY end
    if b._abil then return b._abil, b._danger end
    local ids = (b.npc and (mobData().Bosses or EMPTY)[b.npc]) or (b.mob and b.mob.spells)
    b._abil, b._danger = self:Abilities(ids)
    -- None in the mob data: the ones filled out from Wowhead
    -- (DungeonLootData's `abilities`: { spell id, name, text }).
    if #b._abil == 0 and type(b.abilities) == "table" then
        for _, s in ipairs(b.abilities) do
            b._abil[#b._abil + 1] = { id = s[1], name = s[2], text = s[3] ~= "" and s[3] or nil }
        end
    end
    return b._abil, b._danger
end

local function dangerKey(d)
    local n = 0
    for _ in pairs(d) do n = n + 1 end
    return n
end

-- The dungeon's trash: { { npc, name, min, max, elite, rare, spawns, abilities,
-- danger, loot, display, learned, killed } }, dangerous ones first, then by level.
function Index:Trash(e)
    if not e or e.chain then return EMPTY end
    local Run = Q.DungeonRun
    local key = Run and (tostring(Run.Serial or 0) .. ":" .. #Run:Runs()) or "0"
    if e._trash and e._trashKey == key then return e._trash end
    local data = mobData()
    local list, seen = {}, {}
    local bossNpc, bossName = {}, {}
    for _, b in ipairs(self:Bosses(e)) do
        if b.npc then bossNpc[b.npc] = true end
        bossName[b.name] = true
        for _, a in ipairs(b.aliases or EMPTY) do bossName[a] = true end
    end
    for _, row in ipairs((data.Trash or EMPTY)[e.id] or EMPTY) do
        local npc, spawns = row[1], row[2]
        local m = (data.Mobs or EMPTY)[npc]
        if m and not bossNpc[npc] and not bossName[m[1]] then
            local abil, danger = self:Abilities(m.spells)
            local loot = {}
            for _, it in ipairs(m.loot or EMPTY) do
                loot[#loot + 1] = { it[1], it[2], it[3], it[4], chance = it[5], quest = it[6] }
            end
            list[#list + 1] = { npc = npc, name = m[1], min = m[2], max = m[3], elite = m[4] == 1 or m[4] == 2,
                rare = m[4] == 2 or m[4] == 4, spawns = spawns, abilities = abil, danger = danger, loot = loot,
                display = (m.d or 0) > 0 and m.d or nil }
            seen[npc] = list[#list]
            seen[m[1]] = list[#list]
        end
    end
    -- What your runs killed here that the data doesn't know (Forever's
    -- dungeons): name and count.
    if Run then
        for _, r in ipairs(Run:Runs()) do
            if r.entry == e.id or (not e.wings and r.inst == e.inst) then
                for _, k in ipairs(r.kills or EMPTY) do
                    if not k.b and k.m and not bossName[k.m] and not (k.n and bossNpc[k.n]) then
                        local x = (k.n and seen[k.n]) or seen[k.m]
                        if not x then
                            x = { npc = k.n, name = k.m, abilities = EMPTY, danger = {}, loot = EMPTY, learned = true, killed = 0 }
                            list[#list + 1] = x
                            seen[k.m] = x
                            if k.n then seen[k.n] = x end
                        end
                        x.killed = (x.killed or 0) + 1
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        local da, db = dangerKey(a.danger), dangerKey(b.danger)
        if (da > 0) ~= (db > 0) then return da > 0 end
        if (a.min or 99) ~= (b.min or 99) then return (a.min or 99) < (b.min or 99) end
        return a.name < b.name
    end)
    e._trash, e._trashKey = list, key
    return list
end

-- The boss of entry e that is the only one to drop itemID, or nil.
function Index:OnlyDropper(e, itemID)
    if not e or not itemID then return nil end
    e.owners = e.owners or {}
    local hit = e.owners[itemID]
    if hit == nil then
        hit = false
        for _, b in ipairs(self:Bosses(e)) do
            for _, it in ipairs(b.loot or EMPTY) do
                if it[1] == itemID and not tostring(it[3]):find("^Recipe") then
                    if hit == false then hit = b elseif hit ~= b then hit = 0 end
                end
            end
            for _, it in ipairs(b.shared or EMPTY) do
                if it[1] == itemID then hit = 0 end
            end
        end
        if hit == 0 then hit = false end
        e.owners[itemID] = hit
    end
    return hit or nil
end

function Index:Start()
    -- Built on first use; nothing to do at login.
end
