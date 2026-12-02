-- Azeroth Atlas | Quest / QuestCollector
---------------------------------------------------------------------------------------
-- Quest field data (2026-11-22, user: "a system that will collect data on
-- the quest a user is on while they are doing them, and use the data to
-- refine our own data and systems ... item collection location, quest
-- mob, item drop rates, quest giver location").
--
-- What it watches, while you quest:
--   * Givers and turn-ins - every quest dialog (QUEST_DETAIL, QUEST_PROGRESS,
--     QUEST_COMPLETE): the NPC or object you're talking to and where you
--     stand. Unlike Catalog:LearnPosition, which only fills a quest with no
--     position, every one is kept, so a giver the data puts in the wrong
--     place shows up.
--   * Objective spots - when an objective's count goes up (3/10 -> 4/10):
--     where you are, what did it (the corpse or object you just looted, the
--     mob you were fighting, the object you just used), and the dungeon
--     you're in, if any.
--   * Drop rates - every corpse you loot while an item objective is
--     unfinished counts as a try for that mob, and the quest item being in
--     its loot counts as a drop.
--   * Quests the database doesn't have at all: name, level and the above.
--
-- Stored account-wide (every character adds to it) in
-- AzerothAtlasDB.global.QuestCollect - see Collector:Store for the shape.
-- No player names are stored.
--
-- What it does with it (Collector:Apply, run by Catalog:FinishLoad and
-- again shortly after each new observation):
--   * a quest with no giver / turn-in position gets the one seen;
--   * a giver / turn-in seen well away from every position the data has
--     becomes one more place the quest is picked up / handed in;
--   * an objective with no location gets the spots recorded for it, and
--     one with locations gets the recorded spots that are well away from
--     all of them (shown as small areas, the same 0.5% squares Carbonite's
--     data uses);
--   * an objective done inside a dungeon gets that dungeon;
--   * the tracker's drop rate falls back to ours ("~25%") for items the
--     shipped drop tables don't have;
--   * a quest no source has gets a row of its own.
--
-- The same shape also ships with the addon: Quest/Data/QuestDBCollected.lua,
-- built by Tools/import_collected.py from any number of SavedVariables
-- files (ours and testers'). Both are merged here, shipped first.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest
local Map = AzerothAtlas.Map
local QuestData = AzerothAtlas.QuestData or {}

local Collector = {}
Q.Collector = Collector

local strsplit, tonumber, floor, pairs, ipairs, type = strsplit, tonumber, math.floor, pairs, ipairs, type

Collector.VERSION = 1
-- How long after a loot / target / cast an objective tick is put down to it.
local CONTEXT_SECONDS = 6
-- Recorded spots are 0.5% of the zone square (CELL = 2 cells per percent),
-- the size of most of Carbonite's objective rectangles.
local CELL = 2
local MAX_CELLS = 150          -- per objective
local MAX_ADDED_CELLS = 40     -- added to one objective on the map
local MAX_DROP_MOBS = 40       -- mobs counted per item
local MAX_ROOMS = 3            -- dungeon rooms shaded per objective
-- World units (1 = 4.575 yards, GatherRecorder.lua): a recorded spot this
-- close to one the data has is already covered; a giver this far from
-- every known position is somewhere new.
local NEAR_OBJECTIVE = 20      -- ~90 yards
local FAR_ENDPOINT = 15        -- ~70 yards
-- A drop rate is shown from this many looted corpses of the mobs that drop it.
local MIN_LOOTS = 8

local function secret(v)
    return issecretvalue ~= nil and v ~= nil and issecretvalue(v)
end

local function now()
    return GetTime and GetTime() or 0
end

-- Is the unit dead? false when the game won't say (a secret value can't be tested).
local function isDead(unit)
    if not UnitIsDead then return false end
    local ok, dead = pcall(UnitIsDead, unit)
    if not ok or secret(dead) then return false end
    return dead and true or false
end

---------------------------------------------------------------------------------------
-- The store
--
-- QuestCollect = {
--   version = 1,
--   quests = { [questID] = {
--       name =, level =          (quests the database doesn't have)
--       side = { A = true, H = true }   the factions that did it
--       start / finish = { ["npc:123" | "obj:45"] = { map=, x=, y=, n= } }
--       startItem = true          picked up from an item
--       obj = { [index] = {
--           text =, type =        the objective, counts stripped ("Kobold Vermin slain")
--           cells = { [cellKey] = count }   see cellKey
--           src = { ["npc:123" | "obj:45"] = count }   what each tick came from
--           inst = { [instance] = count }   ticks inside a dungeon
--           rooms = { ["instanceID|room"] = count }   the dungeon room they were in
--       } },
--   } },
--   drops = { [itemName] = { id = itemID, q = { [questID] = true },
--                            m = { [npcID] = { k = looted, d = dropped } } } },
--   names = { ["npc:123"] = "Kobold Vermin", ["obj:45"] = "Battered Chest" },
-- }
---------------------------------------------------------------------------------------

local function newStore()
    return { version = Collector.VERSION, quests = {}, drops = {}, names = {} }
end

function Collector:Store()
    local db = AzerothAtlas.db
    if not db or type(db.global) ~= "table" then return nil end
    local s = db.global.QuestCollect
    if type(s) ~= "table" or s.version ~= Collector.VERSION then
        s = newStore()
        db.global.QuestCollect = s
    end
    s.quests, s.drops, s.names = s.quests or {}, s.drops or {}, s.names or {}
    -- A random id for this store (2026-11-22): Tools/import_collected.py
    -- files each player's data under it, so importing their file again -
    -- the live one or an export - replaces it instead of counting it twice.
    if type(s.id) ~= "string" then
        s.id = ("%08x%08x"):format(math.random(0, 0x7fffffff), (time and time() or 0) % 0x7fffffff)
    end
    return s
end

-- The stores that feed the map: what ships with the addon, then ours.
function Collector:Sources()
    local list = {}
    local shipped = QuestData.Collected
    if type(shipped) == "table" and type(shipped.quests) == "table" then list[#list + 1] = shipped end
    if Q.Core:Opt("UseCollected") ~= false then
        local db = AzerothAtlas.db
        local mine = db and type(db.global) == "table" and db.global.QuestCollect
        if type(mine) == "table" and type(mine.quests) == "table" then list[#list + 1] = mine end
    end
    return list
end

-- 2026-12-02 (user: "dont mark it alliance only if my horde brother did
-- the quest"): whether the recordings show a player of this faction ("A" or
-- "H") with the quest. QuestRules.lua lets that beat a race limit that
-- shuts the faction out - QuestieDB 1.1.9 made Hyjal quests a Horde player
-- had done Alliance-only.
function Collector:FactionDid(questID, side)
    if not side then return false end
    for _, store in ipairs(self:Sources()) do
        local e = store.quests[questID]
        if type(e) == "table" and type(e.side) == "table" and e.side[side] then return true end
    end
    return false
end

local function recording()
    return Q.Core:Opt("CollectData") ~= false
end

-- cellKey = map * 1e6 + column * 1000 + row; a cell is 1 / CELL percent square.
function Collector.CellKey(map, x, y)
    local cx = floor(x * CELL)
    local cy = floor(y * CELL)
    if cx < 0 then cx = 0 elseif cx > 999 then cx = 999 end
    if cy < 0 then cy = 0 elseif cy > 999 then cy = 999 end
    return map * 1000000 + cx * 1000 + cy
end

-- map, x, y of a cell's top-left corner (0-100 zone percent).
function Collector.DecodeCell(key)
    local map = floor(key / 1000000)
    local rest = key - map * 1000000
    return map, floor(rest / 1000) / CELL, (rest % 1000) / CELL
end

-- "Kobold Vermin slain: 3/10" / "3/10 Kobold Vermin slain" -> "Kobold Vermin slain".
function Collector.CleanText(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("^%s*%d+%s*/%s*%d+%s+", "")
    text = text:gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "")
    text = text:gsub("%s*%(.-%)%s*$", "")
    return text
end

-- How far along an objective is, as a number that only goes up.
local function progress(o)
    if type(o.numFulfilled) == "number" then return o.numFulfilled end
    local n = type(o.text) == "string" and o.text:match("(%d+)%s*/%s*%d+")
    if n then return tonumber(n) end
    return o.finished and 1 or 0
end

-- kind ("npc" / "obj"), id for a GUID; nil for players, pets, items, secrets.
function Collector.ParseGUID(guid)
    if type(guid) ~= "string" or secret(guid) then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    id = tonumber(id)
    if not id then return nil end
    if kind == "Creature" or kind == "Vehicle" then return "npc", id end
    if kind == "GameObject" then return "obj", id end
    return nil
end

-- map, x, y (0-100) of the player, and the dungeon they're in (or nil).
local function playerPlace()
    local inst
    local Catalog = Q.Catalog
    if IsInInstance and IsInInstance() then
        inst = Catalog and Catalog:CurrentInstance()
        if not inst and GetInstanceInfo then inst = tonumber((select(8, GetInstanceInfo()))) end
    end
    local mapId = Map and Map.GetDisplayableMapForPlayer and Map:GetDisplayableMapForPlayer()
    if not mapId or mapId == 0 or not C_Map or not C_Map.GetPlayerMapPosition then return nil, nil, nil, inst end
    -- 2026-11-25 (first export): a tick while zoning into Maraudon was put
    -- on the Kalimdor continent map. Only zone-sized maps or smaller
    -- (UIMapType Zone = 3 and up) are fine enough to be any use.
    if C_Map.GetMapInfo then
        local okInfo, info = pcall(C_Map.GetMapInfo, mapId)
        if okInfo and type(info) == "table" and type(info.mapType) == "number" and not secret(info.mapType)
            and info.mapType < 3 then
            return nil, nil, nil, inst
        end
    end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mapId, "player")
    if not ok or not pos then return nil, nil, nil, inst end
    local x, y = pos:GetXY()
    if not x or (x == 0 and y == 0) or secret(x) then return nil, nil, nil, inst end
    return mapId, x * 100, y * 100, inst
end

-- "instanceID|room" inside a dungeon, from the game's own instance id
-- (the key DungeonObjectiveRooms uses) and the subzone text; nil outside
-- one or where the game names no room.
function Collector.DungeonRoom()
    if not IsInInstance or not IsInInstance() or not GetInstanceInfo then return nil end
    local id = tonumber((select(8, GetInstanceInfo())))
    local text = GetSubZoneText and GetSubZoneText()
    if not id or type(text) ~= "string" or text == "" or secret(text) then return nil end
    return id .. "|" .. text:gsub("|", "/")
end

local function faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Alliance" and "A" or (f == "Horde" and "H" or nil)
end

local function questEntry(store, questID)
    local e = store.quests[questID]
    if not e then
        e = {}
        store.quests[questID] = e
    end
    return e
end

local function inCatalog(questID)
    return Q.Catalog and Q.Catalog.Quests[questID] ~= nil and not Q.Catalog.Quests[questID]._collected
end

-- A quest the (fully loaded) database has no row for.
local function missing(questID)
    return Q.Catalog ~= nil and Q.Catalog.Ready and not inCatalog(questID)
end

---------------------------------------------------------------------------------------
-- Recording: givers and turn-ins
---------------------------------------------------------------------------------------

function Collector:RecordEndpoint(questID, useEnd)
    if not recording() or not questID or questID == 0 then return end
    local store = self:Store()
    if not store then return end
    local guid = UnitGUID and UnitGUID("npc")
    local kind, id = self.ParseGUID(guid)
    local e = questEntry(store, questID)
    local side = faction()
    if side then
        e.side = e.side or {}
        if not e.side[side] then Collector.SideSerial = (Collector.SideSerial or 0) + 1 end
        e.side[side] = true
    end
    if missing(questID) and GetTitleText then
        local title = GetTitleText()
        if type(title) == "string" and title ~= "" and not secret(title) then e.name = title end
    end
    if not kind then
        -- No NPC or object: a quest started from an item in the bags.
        if not useEnd and type(guid) ~= "string" then e.startItem = true end
        return
    end
    local key = kind .. ":" .. id
    local name = UnitName and UnitName("npc")
    if type(name) == "string" and name ~= "" and not secret(name) then store.names[key] = name end
    local map, x, y = playerPlace()
    if not map then return end
    local field = useEnd and "finish" or "start"
    local list = e[field] or {}
    e[field] = list
    local p = list[key]
    if not p or p.map ~= map then
        list[key] = { map = map, x = x, y = y, n = 1 }
    else
        -- Averaged: the NPC stands still, where you stand to talk varies.
        local w = math.min(p.n, 20)
        p.x = (p.x * w + x) / (w + 1)
        p.y = (p.y * w + y) / (w + 1)
        p.n = p.n + 1
    end
    self:Changed(questID)
end

---------------------------------------------------------------------------------------
-- Recording: what you're doing (for objective ticks)
---------------------------------------------------------------------------------------

Collector.Context = { loot = nil, target = nil, left = nil, cast = nil }

function Collector:NoteTarget()
    local guid = UnitGUID and UnitGUID("target")
    local kind, id = self.ParseGUID(guid)
    local ctx, t = self.Context, now()
    local key = kind == "npc" and ("npc:" .. id) or nil
    -- What you were fighting until a moment ago (2026-11-25): a mob that
    -- dies often clears or changes your target before the kill credit
    -- comes, and a fight outlasts CONTEXT_SECONDS from when you first
    -- targeted it - the first export had no source on any "slain" tick.
    if ctx.target and ctx.target.key ~= key then
        ctx.left = { key = ctx.target.key, t = t }
    end
    if not key then
        ctx.target = nil
        return
    end
    local name = UnitName("target")
    if type(name) == "string" and not secret(name) then
        local store = self:Store()
        if store and recording() then store.names[key] = name end
    end
    ctx.target = { key = key, t = t }
end

function Collector:NoteCast(targetName)
    if type(targetName) ~= "string" or targetName == "" or secret(targetName) then return end
    self.Context.cast = { name = targetName, t = now() }
end

-- What an objective tick came from: "npc:123" / "obj:45", or nil.
-- Candidates go in order of likelihood; one whose name the objective
-- names ("Rowdy Rose slain") wins over the order.
function Collector:TickSource(objType, text)
    local t, ctx = now(), self.Context
    local function fresh(c) return c and t - c.t <= CONTEXT_SECONDS and c.key or nil end
    local kind, id = self.ParseGUID(UnitGUID and UnitGUID("target"))
    local current = kind == "npc" and ("npc:" .. id) or nil
    local list = {}
    local function add(key)
        if key then list[#list + 1] = key end
    end
    if objType == "monster" then
        if current and isDead("target") then add(current) end
        add(fresh(ctx.left))
        add(current)            -- still targeted: what you're fighting
        add(fresh(ctx.loot))
    else
        add(fresh(ctx.loot))
        if objType ~= "object" then
            add(fresh(ctx.target))
            add(fresh(ctx.left))
        end
    end
    if not list[1] then return nil end
    if type(text) == "string" and text ~= "" then
        local lower = text:lower()
        for _, key in ipairs(list) do
            local name = self:Name(key)
            if type(name) == "string" and name ~= "" and lower:find(name:lower(), 1, true) then return key end
        end
    end
    return list[1]
end

---------------------------------------------------------------------------------------
-- Recording: loot (drop rates, and what an item tick came from)
---------------------------------------------------------------------------------------

-- Unfinished item objectives in the log: { [lower-case item name] = { name=, quests={ id, ... } } }.
local function wantedItems()
    local wanted = {}
    local State = Q.State
    for _, q in ipairs(State and State.Quests or {}) do
        if not q.ready and not q.simulated then
            for _, o in ipairs(q.objectives or {}) do
                local countable = o.type == "item" or (o.type == nil and type(o.text) == "string" and o.text:find("%d+%s*/%s*%d+"))
                if countable and not o.finished then
                    local name = Collector.CleanText(o.text)
                    if name ~= "" then
                        local w = wanted[name:lower()]
                        if not w then
                            w = { name = name, quests = {} }
                            wanted[name:lower()] = w
                        end
                        w.quests[#w.quests + 1] = q.questID
                    end
                end
            end
        end
    end
    return wanted
end

local looted, lootedCount = {}, 0

local function itemIdOf(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end

-- The open loot window: { [guid] = { [lower-case item name] = itemID or true } }.
local function lootBySource()
    local by = {}
    local n = GetNumLootItems and GetNumLootItems() or 0
    for slot = 1, n do
        local _, name = GetLootSlotInfo(slot)
        if type(name) == "string" and not secret(name) then
            local lname = name:lower()
            local itemId = GetLootSlotLink and itemIdOf(GetLootSlotLink(slot)) or true
            local sources = GetLootSourceInfo and { GetLootSourceInfo(slot) }
            if sources and sources[1] then
                for i = 1, #sources, 2 do
                    local guid = sources[i]
                    if type(guid) == "string" and not secret(guid) then
                        by[guid] = by[guid] or {}
                        by[guid][lname] = itemId
                    end
                end
            else
                -- A client without GetLootSourceInfo loots one corpse at a time.
                local guid = UnitGUID and UnitGUID("target")
                if not isDead("target") then guid = nil end
                guid = guid or "unknown"
                by[guid] = by[guid] or {}
                by[guid][lname] = itemId
            end
        end
    end
    return by
end

function Collector:OnLoot()
    local by = lootBySource()
    local wanted = wantedItems()
    local store = recording() and self:Store()
    local t = now()
    local firstKey, wantedKey
    for guid, items in pairs(by) do
        local kind, id = self.ParseGUID(guid)
        if kind then
            local key = kind .. ":" .. id
            firstKey = firstKey or key
            for lname in pairs(items) do
                if wanted[lname] then wantedKey = key end
            end
            -- A corpse is counted once, however often its loot is opened.
            if kind == "npc" and store and not looted[guid] then
                looted[guid] = true
                lootedCount = lootedCount + 1
                if lootedCount > 2000 then looted, lootedCount = {}, 0 end
                for lname, w in pairs(wanted) do
                    local d = store.drops[w.name]
                    if not d then
                        d = { q = {}, m = {} }
                        store.drops[w.name] = d
                    end
                    for _, qid in ipairs(w.quests) do d.q[qid] = true end
                    local got = items[lname]
                    if type(got) == "number" then d.id = got end
                    local m = d.m[id]
                    if not m then
                        -- Full: every corpse you loot counts for every
                        -- unfinished item, wherever it is, so the list
                        -- fills with mobs that never drop it (2026-11-25:
                        -- Theradric Crystal Carving's 40 slots were full of
                        -- Zul'Farrak trolls before Maraudon). Make room by
                        -- forgetting the least-looted one that never has.
                        local count, spare = 0, nil
                        for npc, x in pairs(d.m) do
                            count = count + 1
                            if (x.d or 0) == 0 and (not spare or (x.k or 0) < (d.m[spare].k or 0)) then spare = npc end
                        end
                        if count >= MAX_DROP_MOBS and spare then
                            d.m[spare] = nil
                            count = count - 1
                        end
                        if count < MAX_DROP_MOBS then
                            m = { k = 0, d = 0 }
                            d.m[id] = m
                        end
                    end
                    if m then
                        m.k = m.k + 1
                        if got then m.d = m.d + 1 end
                    end
                    for _, qid in ipairs(w.quests) do self:DropsChanged(qid) end
                end
            end
        end
    end
    local key = wantedKey or firstKey
    if key then
        self.Context.loot = { key = key, t = t }
        local cast = self.Context.cast
        if key:sub(1, 4) == "obj:" and cast and t - cast.t <= CONTEXT_SECONDS and store then
            store.names[key] = cast.name
        end
    end
end

---------------------------------------------------------------------------------------
-- Recording: objective ticks
---------------------------------------------------------------------------------------

Collector.Last = {}     -- [questID] = { [index] = { n = highest progress, text = } } this session

function Collector:RecordTick(questID, index, o, delta)
    local store = self:Store()
    if not store then return end
    local e = questEntry(store, questID)
    local side = faction()
    if side then
        e.side = e.side or {}
        if not e.side[side] then Collector.SideSerial = (Collector.SideSerial or 0) + 1 end
        e.side[side] = true
    end
    if missing(questID) and not e.name then
        local q = Q.State and Q.State:GetQuest(questID)
        if q then
            e.name = q.title
            if (q.level or 0) > 0 then e.level = q.level end
        end
    end
    e.obj = e.obj or {}
    local rec = e.obj[index]
    if not rec then
        rec = { cells = {}, src = {} }
        e.obj[index] = rec
    end
    rec.text = self.CleanText(o.text)
    rec.type = type(o.type) == "string" and o.type or rec.type
    local map, x, y, inst = playerPlace()
    if inst then
        rec.inst = rec.inst or {}
        rec.inst[inst] = (rec.inst[inst] or 0) + delta
        -- The room (2026-11-25, user: record dungeon positions too). Inside
        -- a dungeon the game gives addons no position, only the room's
        -- name (Map/DungeonRooms.lua) - kept as "instanceID|room".
        local room = Collector.DungeonRoom()
        if room then
            rec.rooms = rec.rooms or {}
            rec.rooms[room] = (rec.rooms[room] or 0) + delta
        end
    end
    if map and not inst then
        local key = self.CellKey(map, x, y)
        if rec.cells[key] then
            rec.cells[key] = rec.cells[key] + delta
        else
            local count = 0
            for _ in pairs(rec.cells) do count = count + 1 end
            if count < MAX_CELLS then rec.cells[key] = delta end
        end
    end
    local src = self:TickSource(rec.type, rec.text)
    if src then rec.src[src] = (rec.src[src] or 0) + delta end
    self:Changed(questID)
end

function Collector:OnQuestState()
    local State = Q.State
    if not State or not State.Scanned then return end
    local seen = {}
    local rec = recording()
    for _, q in ipairs(State.Quests) do
      -- Debug mode's simulated quests (QuestDebug.lua) aren't really being done.
      if not q.simulated then
        local id = q.questID
        seen[id] = true
        local prev = self.Last[id]
        local cur = {}
        for i, o in ipairs(q.objectives or {}) do
            -- The highest count seen this session, not the last one
            -- (2026-11-25): the first export had 372 ticks for a single
            -- objective of Mountain of Bones: the count must have dipped
            -- and come back (likely reading low for a moment while
            -- looting), and every recovery counted again. Keyed by the
            -- objective's text too, so a quest whose objectives change
            -- part-way starts afresh.
            local p, text = progress(o), self.CleanText(o.text)
            local before = prev and prev[i]
            if before and before.text ~= text then before = nil end
            if rec and before and p > before.n then
                local ok, err = pcall(self.RecordTick, self, id, i, o, p - before.n)
                if not ok then Q.Core.log:error("recording quest %d failed: %s", id, tostring(err)) end
            end
            cur[i] = { n = before and math.max(before.n, p) or p, text = text }
        end
        self.Last[id] = cur
        -- A quest the database doesn't have: keep its name and level.
        if rec and not prev and missing(id) then
            local store = self:Store()
            if store then
                local e = questEntry(store, id)
                e.name = q.title or e.name
                if (q.level or 0) > 0 then e.level = q.level end
                self:Changed(id)
            end
        end
      end
    end
    for id in pairs(self.Last) do
        if not seen[id] then self.Last[id] = nil end
    end
end

---------------------------------------------------------------------------------------
-- Merging the stores
---------------------------------------------------------------------------------------

local function mergeCounts(into, from)
    for k, n in pairs(from or {}) do
        if type(n) == "number" then into[k] = (into[k] or 0) + n end
    end
end

-- Everything known about one quest, every store added up (nil if nothing).
function Collector:Combined(questID)
    local out
    for _, store in ipairs(self:Sources()) do
        local e = store.quests[questID]
        if type(e) == "table" then
            out = out or { start = {}, finish = {}, obj = {}, side = {} }
            out.name = out.name or e.name
            out.level = out.level or e.level
            out.startItem = out.startItem or e.startItem
            for s in pairs(e.side or {}) do out.side[s] = true end
            for _, field in ipairs({ "start", "finish" }) do
                for key, p in pairs(e[field] or {}) do
                    local have = out[field][key]
                    if not have then
                        out[field][key] = { map = p.map, x = p.x, y = p.y, n = p.n or 1 }
                    elseif have.map == p.map then
                        local n = have.n + (p.n or 1)
                        have.x = (have.x * have.n + p.x * (p.n or 1)) / n
                        have.y = (have.y * have.n + p.y * (p.n or 1)) / n
                        have.n = n
                    end
                end
            end
            for index, o in pairs(e.obj or {}) do
                local r = out.obj[index]
                if not r then
                    r = { cells = {}, src = {}, inst = {}, rooms = {} }
                    out.obj[index] = r
                end
                r.text = r.text or o.text
                r.type = r.type or o.type
                mergeCounts(r.cells, o.cells)
                mergeCounts(r.src, o.src)
                mergeCounts(r.inst, o.inst)
                mergeCounts(r.rooms, o.rooms)
            end
        end
    end
    return out
end

-- Every quest any store knows something about.
function Collector:QuestIDs()
    local ids = {}
    for _, store in ipairs(self:Sources()) do
        for id in pairs(store.quests) do ids[id] = true end
    end
    return ids
end

function Collector:Name(key)
    local sources = self:Sources()
    for i = #sources, 1, -1 do
        local n = sources[i].names
        if n and n[key] then return n[key] end
    end
    return nil
end

---------------------------------------------------------------------------------------
-- Using it: the catalog
---------------------------------------------------------------------------------------

local function hasPosition(se)
    if type(se) ~= "string" then return false end
    local _, zone, _, x, y = strsplit("|", se)
    return (tonumber(zone) or 0) ~= 0 and ((tonumber(x) or 0) > 0 or (tonumber(y) or 0) > 0)
end

local function worldOf(se)
    local _, zone, _, x, y = strsplit("|", se)
    zone, x, y = tonumber(zone), tonumber(x), tonumber(y)
    if not zone or not x or not y or (x == 0 and y == 0) then return nil end
    return Map:GetWorldPos(zone, x, y)
end

local function endpointString(key, p)
    local id = tonumber(key:match(":(%d+)$"))
    return ("%d|%d|32|%.2f|%.2f"):format(id or 0, p.map, p.x, p.y)
end

-- Endpoints sorted most-seen first.
local function sortedEndpoints(list)
    local out = {}
    for key, p in pairs(list or {}) do out[#out + 1] = { key = key, p = p } end
    table.sort(out, function(a, b)
        if a.p.n ~= b.p.n then return a.p.n > b.p.n end
        return a.key < b.key
    end)
    return out
end

-- Untouched copies of what the collector changes, so it can be applied again.
Collector.Orig = { start = {}, finish = {}, alts = { s = {}, e = {} }, obj = {} }
Collector.Touched = {}
Collector.Rows = {}     -- [questID] = true: rows the collector made

local function copyList(list)
    local out = {}
    for i, v in ipairs(list or {}) do out[i] = v end
    return out
end

local function applyEndpoints(questID, row, c, useEnd)
    local Orig = Collector.Orig
    local field = useEnd and "finish" or "start"
    local rowKey = useEnd and "End" or "Start"
    local altsTable = QuestData.StartAlts
    if useEnd then altsTable = QuestData.EndAlts end
    local altKey = useEnd and "e" or "s"

    if Orig[field][questID] == nil then Orig[field][questID] = row[rowKey] or false end
    if altsTable and Orig.alts[altKey][questID] == nil then Orig.alts[altKey][questID] = altsTable[questID] or false end
    local orig = Orig[field][questID] or nil
    local origAlts = altsTable and (Orig.alts[altKey][questID] or nil)
    -- Collected endpoints may have filled the row earlier; Learned may
    -- have since (only when the data had none).
    if not hasPosition(orig) and row[rowKey] ~= orig and not Collector.Filled[field][questID] then
        orig = row[rowKey]
    end

    local seen = sortedEndpoints(c and c[field])
    local filled = nil
    if not hasPosition(orig) and seen[1] then
        filled = endpointString(seen[1].key, seen[1].p)
        row[rowKey] = filled
        Collector.Filled[field][questID] = true
    else
        row[rowKey] = orig
        Collector.Filled[field][questID] = nil
    end

    -- Somewhere new: well away from every position the data has.
    local known = {}
    local function addKnown(se)
        local wx, wy = worldOf(se)
        if wx then known[#known + 1] = { wx, wy } end
    end
    if hasPosition(row[rowKey]) then addKnown(row[rowKey]) end
    for entry in tostring(origAlts or ""):gmatch("[^;]+") do addKnown(entry) end
    local extra = {}
    for i = 1, #seen do
        local se = endpointString(seen[i].key, seen[i].p)
        if se ~= filled then
            local wx, wy = worldOf(se)
            if wx then
                local far = true
                for _, k in ipairs(known) do
                    if (k[1] - wx) ^ 2 + (k[2] - wy) ^ 2 < FAR_ENDPOINT * FAR_ENDPOINT then far = false end
                end
                if far then
                    extra[#extra + 1] = se
                    known[#known + 1] = { wx, wy }
                end
            end
        end
    end
    if altsTable then
        if #extra > 0 then
            local base = origAlts and (origAlts .. ";") or ""
            altsTable[questID] = base .. table.concat(extra, ";")
        else
            altsTable[questID] = origAlts
        end
    end
    -- Names for the pins' tooltips.
    local Names = QuestData.Names
    if Names then
        for i = 1, #seen do
            local id = tonumber(seen[i].key:match("^%a+:(%d+)$"))
            local name = Collector:Name(seen[i].key)
            if id and name and not Names[id] then Names[id] = name end
        end
    end
end

-- World-space centres of an objective's locations.
local function locationCentres(list)
    local out = {}
    for _, s in ipairs(list or {}) do
        local _, zone, typ, x, y, w, h = strsplit("|", s)
        zone, x, y = tonumber(zone), tonumber(x), tonumber(y)
        if zone and x and y and (x > 0 or y > 0) then
            if (tonumber(typ) or 35) > 33 then
                x = x + (tonumber(w) or 0) / 1002 * 50
                y = y + (tonumber(h) or 0) / 668 * 50
            end
            local wx, wy = Map:GetWorldPos(zone, x, y)
            if wx then out[#out + 1] = { wx, wy } end
        end
    end
    return out
end

-- Does QuestData.ObjectiveDungeons ("1=230;2=242,250") already put this
-- objective inside this instance?
local function knownDungeon(questID, index, inst)
    local packed = (QuestData.ObjectiveDungeons or {})[questID]
    if type(packed) ~= "string" then return false end
    for i, ids in packed:gmatch("(%d+)=([%d,]+)") do
        if tonumber(i) == tonumber(index) then
            for id in ids:gmatch("%d+") do
                if tonumber(id) == tonumber(inst) then return true end
            end
        end
    end
    return false
end

-- Is this objective (by its recorded text) placed by hand in
-- QuestDBManual's ManualObjectivesByText? Those quests' objective order
-- differs between the data and the log (2026-11-25: Powering the
-- Pylons' recorded sieve spot landed on a pylon), and the hand-placed
-- spots are checked ones - they win, nothing recorded is added by index.
local function matchesText(entries, text, flag)
    if type(entries) ~= "table" or type(text) ~= "string" then return false end
    local lower = text:lower():gsub("^%d+%s*/%s*%d+%s+", "")
    for _, e in ipairs(entries) do
        if type(e.match) == "string" and lower:sub(1, #e.match) == e.match and (not flag or e[flag]) then
            return true
        end
    end
    return false
end

local function placedByText(questID, text)
    return matchesText((QuestData.ManualObjectivesByText or {})[questID], text)
end

-- 2026-12-02 (QuestDataSuggestions.md item A): hand data wins. Nothing
-- recorded is added to an objective QuestDBManual's ManualObjectives sets
-- (emptied or not: Gahz'ridian and Tanaris Field Sampling were emptied on
-- purpose, and the recordings would have shaded Tanaris again), nor to one
-- whose ObjectiveNotes entry says it's zone-wide (`zone`).
local function setByHand(questID, index, text)
    local manual = (QuestData.ManualObjectives or {})[questID]
    if type(manual) == "table" and manual[index] ~= nil then return true end
    return matchesText((QuestData.ObjectiveNotes or {})[questID], text, "zone")
end

local function applyObjectives(questID, row, c)
    local Orig = Collector.Orig
    local Instances = QuestData.Instances or {}
    Orig.obj[questID] = Orig.obj[questID] or {}
    local origs = Orig.obj[questID]
    local indexes = {}
    for index in pairs(origs) do indexes[index] = true end
    for index in pairs(c and c.obj or {}) do indexes[index] = true end

    local changed = false
    for index in pairs(indexes) do
        if origs[index] == nil then
            origs[index] = (row.Objectives and row.Objectives[index]) or false
        end
        local orig = origs[index] or nil
        local o = c and c.obj[index]
        if o and (placedByText(questID, o.text) or setByHand(questID, index, o.text)) then o = nil end
        local list = copyList(orig)
        local added = 0
        if o then
            local name = orig and orig[1] and strsplit("|", orig[1])
            if not name or name == "" then name = (o.text and o.text ~= "" and o.text) or "?" end
            name = name:gsub("|", "/")
            -- Busiest spots first.
            local cells = {}
            for key, n in pairs(o.cells) do cells[#cells + 1] = { key = key, n = n } end
            table.sort(cells, function(a, b)
                if a.n ~= b.n then return a.n > b.n end
                return a.key < b.key
            end)
            local known = locationCentres(orig)
            local empty = #known == 0
            for _, cell in ipairs(cells) do
                if added >= MAX_ADDED_CELLS then break end
                local map, x, y = Collector.DecodeCell(cell.key)
                local wx, wy = Map:GetWorldPos(map, x + .5 / CELL, y + .5 / CELL)
                if wx then
                    local covered = false
                    if not empty then
                        for _, k in ipairs(known) do
                            if (k[1] - wx) ^ 2 + (k[2] - wy) ^ 2 < NEAR_OBJECTIVE * NEAR_OBJECTIVE then
                                covered = true
                                break
                            end
                        end
                    end
                    if not covered then
                        list[#list + 1] = ("%s|%d|35|%s|%s|5.01|3.34"):format(name, map, x, y)
                        added = added + 1
                    end
                end
            end
            -- Done inside a dungeon the data doesn't say.
            local hasDungeon = false
            for _, s in ipairs(orig or {}) do
                local _, zone = strsplit("|", s)
                if Instances[tonumber(zone)] then hasDungeon = true end
            end
            if not hasDungeon and not (QuestData.QuestDungeons or {})[questID] then
                for inst in pairs(o.inst or {}) do
                    -- ObjectiveDungeons already has most classic dungeon
                    -- objectives (2026-11-25: 9 of the first export's 13).
                    if Instances[inst] and not knownDungeon(questID, index, inst) then
                        list[#list + 1] = ("%s|%d|32|0|0"):format(name, inst)
                        added = added + 1
                    end
                end
            end
        end
        local want = (added > 0 and list) or orig
        local have = row.Objectives and row.Objectives[index]
        if want ~= have then
            if want then
                row.Objectives = row.Objectives or {}
                row.Objectives[index] = want
            elseif row.Objectives then
                row.Objectives[index] = nil
            end
            changed = true
        end
    end
    if changed then row._geo = nil end
end

Collector.Filled = { start = {}, finish = {} }

---------------------------------------------------------------------------------------
-- Using it: dungeons (2026-11-25)
---------------------------------------------------------------------------------------

-- The room data's own spelling of a room of this instance, or nil.
local function knownRoom(instanceID, room)
    local data = AzerothAtlas.DungeonRoomData
    local rooms = data and data.Rooms and data.Rooms[instanceID]
    local lower = room:lower()
    for _, r in ipairs(rooms or {}) do
        if type(r[1]) == "string" and r[1]:lower() == lower then return r[1] end
    end
    return nil
end

-- Does a hand-made dungeon table already say where this objective is?
local function curatedInDungeon(instanceID, text)
    for _, key in ipairs({ "DungeonObjectiveRooms", "DungeonObjectiveHints", "DungeonObjectiveAreas" }) do
        local defs = QuestData[key] and QuestData[key][instanceID]
        for _, d in ipairs(defs or {}) do
            if not d._collected and type(d.match) == "string" and text:find(d.match, 1, true) then return true end
        end
    end
    return false
end

-- Recorded dungeon rooms become QuestData.DungeonObjectiveRooms entries
-- (shaded on the dungeon map by Map/DungeonRooms.lua), for objectives no
-- hand-made entry places. Entries made here carry _collected = questID,
-- so applying again replaces them.
function Collector:ApplyRooms(questID, c)
    local all = QuestData.DungeonObjectiveRooms
    if type(all) ~= "table" then
        all = {}
        QuestData.DungeonObjectiveRooms = all
    end
    for _, defs in pairs(all) do
        for i = #defs, 1, -1 do
            if defs[i]._collected == questID then table.remove(defs, i) end
        end
    end
    for _, o in pairs(c and c.obj or {}) do
        local text = type(o.text) == "string" and o.text:lower() or ""
        if text ~= "" and o.rooms and next(o.rooms) then
            local list = {}
            for key, n in pairs(o.rooms) do
                local id, room = tostring(key):match("^(%d+)|(.+)$")
                id = tonumber(id)
                local name = id and knownRoom(id, room)
                if name and not curatedInDungeon(id, text) then list[#list + 1] = { id = id, room = name, n = n } end
            end
            table.sort(list, function(a, b)
                if a.n ~= b.n then return a.n > b.n end
                return a.room < b.room
            end)
            for i = 1, math.min(#list, MAX_ROOMS) do
                local r = list[i]
                all[r.id] = all[r.id] or {}
                local defs = all[r.id]
                defs[#defs + 1] = { match = text, room = r.room, _collected = questID,
                    text = ("Recorded in %s by players (%d)"):format(r.room, r.n) }
                self.Touched[questID] = true    -- so turning it off takes it away again
            end
        end
    end
end

-- { [npcID] = true } for the mobs an objective (by its text) was
-- recorded coming from, at least half the time - the boss that drops a
-- dungeon quest item (Map/DungeonPins.lua lights that boss up). nil if none.
function Collector:SourceNpcs(questID, text)
    local c = self:Combined(questID)
    if not c or type(text) ~= "string" then return nil end
    local want = self.CleanText(text):lower()
    local out
    for _, o in pairs(c.obj) do
        if type(o.text) == "string" and o.text:lower() == want then
            local total = 0
            for _, n in pairs(o.src) do total = total + n end
            for key, n in pairs(o.src) do
                local id = tonumber(tostring(key):match("^npc:(%d+)$"))
                if id and n * 2 >= total then
                    out = out or {}
                    out[id] = true
                end
            end
        end
    end
    return out
end

-- Brings one quest's row in line with what has been collected for it.
function Collector:Apply(questID)
    local Catalog = Q.Catalog
    if not Catalog then return end
    local c = self:Combined(questID)
    self:ApplyRooms(questID, c)
    local row = Catalog.Quests[questID]

    -- A quest no source has: a row of its own, once there's somewhere to send you.
    local usable = c and c.name and (next(c.start) or next(c.finish))
    if c and c.name and not usable then
        for _, o in pairs(c.obj) do usable = usable or next(o.cells) or next(o.inst) end
    end
    if self.Rows[questID] and not usable then
        Catalog.Quests[questID] = nil
        Catalog.Count = Catalog.Count - 1
        self.Rows[questID] = nil
        self.Touched[questID] = nil
        return
    end
    if not row and not usable then return end
    if not row or self.Rows[questID] then
        local side = 0
        if c.side.A and not c.side.H then side = 1 elseif c.side.H and not c.side.A then side = 2 end
        local name = c.name:gsub("|", "/")
        local header = ("%s|%d|%d|0|0|0|0"):format(name, side, c.level or 0)
        if not row then
            row = { _collected = true }
            Catalog.Quests[questID] = row
            Catalog.Count = Catalog.Count + 1
            self.Rows[questID] = true
        end
        row.Quest, row._h = header, nil
    end

    self.Touched[questID] = true
    applyEndpoints(questID, row, c, false)
    applyEndpoints(questID, row, c, true)
    applyObjectives(questID, row, c)
    row._startDungeons, row._endDungeons = nil, nil
    self.dropCache[questID] = nil
end

-- Every quest: at load, after clearing, or when the option changes.
function Collector:ApplyAll()
    local ids = self:QuestIDs()
    for id in pairs(self.Touched) do ids[id] = true end
    for id in pairs(ids) do
        local ok, err = pcall(self.Apply, self, id)
        if not ok then Q.Core.log:error("applying collected data for quest %d failed: %s", id, tostring(err)) end
    end
end

-- A new observation: applied a moment later, with the others that came with it.
Collector.Pending = {}
function Collector:Changed(questID)
    self.Pending[questID] = true
    if self.FlushQueued then return end
    self.FlushQueued = true
    Q.Core:After(1.5, function() self:Flush() end)
end

function Collector:DropsChanged(questID)
    self.dropCache[questID] = nil
end

function Collector:Flush()
    self.FlushQueued = false
    local Catalog = Q.Catalog
    if not Catalog or not Catalog.Ready then return end
    local any = false
    for id in pairs(self.Pending) do
        self.Pending[id] = nil
        local ok, err = pcall(self.Apply, self, id)
        if not ok then Q.Core.log:error("applying collected data for quest %d failed: %s", id, tostring(err)) end
        any = true
    end
    if any then
        Catalog.Version = (Catalog.Version or 0) + 1
        Catalog:BuildGiverIndex()
        EventBus:Fire("QUEST_CATALOG_READY")
    end
end

-- Re-applies everything and tells the map (the option changed, data cleared).
function Collector:Reapply()
    local Catalog = Q.Catalog
    if not Catalog or not Catalog.Ready then return end
    self.dropCache = {}
    self:ApplyAll()
    Catalog:ApplyLearned()
    Catalog.Version = (Catalog.Version or 0) + 1
    Catalog:BuildGiverIndex()
    EventBus:Fire("QUEST_CATALOG_READY")
end

---------------------------------------------------------------------------------------
-- Using it: drop rates
---------------------------------------------------------------------------------------

Collector.dropCache = {}

-- { { name=, rate=, loots= }, ... } for a quest's items, from every store.
function Collector:DropRates(questID)
    local list = self.dropCache[questID]
    if list ~= nil then return list or nil end
    local totals = {}
    for _, store in ipairs(self:Sources()) do
        for name, d in pairs(store.drops or {}) do
            if type(d) == "table" and d.q and d.q[questID] then
                local t = totals[name] or { k = 0, d = 0, m = {} }
                totals[name] = t
                for npc, m in pairs(d.m or {}) do
                    local tm = t.m[npc] or { k = 0, d = 0 }
                    t.m[npc] = tm
                    tm.k, tm.d = tm.k + (m.k or 0), tm.d + (m.d or 0)
                end
            end
        end
    end
    list = {}
    for name, t in pairs(totals) do
        -- Over the mobs that have dropped it; the rest don't drop it at all.
        local k, d = 0, 0
        for _, m in pairs(t.m) do
            if m.d > 0 then k, d = k + m.k, d + m.d end
        end
        if k >= MIN_LOOTS then
            list[#list + 1] = { name = name, rate = d / k * 100, loots = k }
        end
    end
    table.sort(list, function(a, b) return #a.name > #b.name end)
    self.dropCache[questID] = #list > 0 and list or false
    return #list > 0 and list or nil
end

-- "~25" for an objective line's item, or nil.
function Collector:DropRateFor(questID, text)
    local list = questID and self:DropRates(questID)
    if not list or type(text) ~= "string" then return nil end
    for _, e in ipairs(list) do
        local s, en = text:find(e.name, 1, true)
        if s then
            local rate = e.rate
            return (rate >= 10 or rate == 0) and ("~%d"):format(floor(rate + .5)) or ("~%.1f"):format(rate), s, en,
                rate, e.loots
        end
    end
    return nil
end

---------------------------------------------------------------------------------------
-- Status, /aatlas collect
---------------------------------------------------------------------------------------

function Collector:Counts(store)
    local c = { quests = 0, givers = 0, spots = 0, ticks = 0, items = 0, loots = 0 }
    if not store then return c end
    for _, e in pairs(store.quests or {}) do
        c.quests = c.quests + 1
        for _, field in ipairs({ "start", "finish" }) do
            for _ in pairs(e[field] or {}) do c.givers = c.givers + 1 end
        end
        for _, o in pairs(e.obj or {}) do
            for _, n in pairs(o.cells or {}) do
                c.spots = c.spots + 1
                c.ticks = c.ticks + n
            end
        end
    end
    for _, d in pairs(store.drops or {}) do
        c.items = c.items + 1
        for _, m in pairs(d.m or {}) do c.loots = c.loots + (m.k or 0) end
    end
    return c
end

-- How many quests the collected data changed on the map.
function Collector:Improved()
    local n = 0
    for _ in pairs(self.Touched) do n = n + 1 end
    return n
end

function Collector:StatusText()
    local db = AzerothAtlas.db
    local c = self:Counts(db and type(db.global) == "table" and db.global.QuestCollect)
    return ("%d quests, %d givers / turn-ins, %d objective spots (%d ticks), %d items from %d looted corpses")
        :format(c.quests, c.givers, c.spots, c.ticks, c.items, c.loots)
end

function Collector:DumpQuest(questID, say)
    local c = self:Combined(questID)
    if not c then
        say("  collected: nothing yet")
        return
    end
    for _, field in ipairs({ "start", "finish" }) do
        for _, s in ipairs(sortedEndpoints(c[field])) do
            say("  collected %s: %s (%s) map %d  %.2f, %.2f  seen %d", field == "start" and "giver" or "turn-in",
                tostring(self:Name(s.key) or "?"), s.key, s.p.map, s.p.x, s.p.y, s.p.n)
        end
    end
    for index, o in pairs(c.obj) do
        local spots, ticks = 0, 0
        for _, n in pairs(o.cells) do spots, ticks = spots + 1, ticks + n end
        local srcs = {}
        for key, n in pairs(o.src) do srcs[#srcs + 1] = ("%s x%d"):format(self:Name(key) or key, n) end
        local insts = {}
        for inst, n in pairs(o.inst) do insts[#insts + 1] = ("%s x%d"):format(tostring(inst), n) end
        say("  collected objective %d (%s): %d spots, %d ticks%s%s", index, tostring(o.text), spots, ticks,
            #srcs > 0 and (", from " .. table.concat(srcs, ", ")) or "",
            #insts > 0 and (", inside " .. table.concat(insts, ", ")) or "")
    end
    for _, d in ipairs(self:DropRates(questID) or {}) do
        say("  collected drop rate: %s %.1f%% over %d corpses", d.name, d.rate, d.loots)
    end
end

function Collector:Slash(rest)
    local say = Q.Core.Say
    rest = (rest or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local cmd, arg = rest:match("^(%S*)%s*(.-)$")
    cmd = (cmd or ""):lower()
    if cmd == "" or cmd == "status" then
        say("quest data collection %s; using it on the map %s", recording() and "on" or "off",
            Q.Core:Opt("UseCollected") ~= false and "on" or "off")
        say("recorded (every character): %s", self:StatusText())
        local shipped = QuestData.Collected
        if type(shipped) == "table" and type(shipped.quests) == "table" then
            say("shipped with the addon: %s", (function()
                local c = self:Counts(shipped)
                return ("%d quests, %d objective spots, %d items"):format(c.quests, c.spots, c.items)
            end)())
        end
        say("quests improved on the map: %d", self:Improved())
    elseif cmd == "on" or cmd == "off" then
        Q.Core:SetOpt("CollectData", cmd == "on")
        say("quest data collection %s", cmd)
    elseif cmd == "use" then
        Q.Core:SetOpt("UseCollected", Q.Core:Opt("UseCollected") == false)
        say("using recorded quest data on the map: %s", Q.Core:Opt("UseCollected") ~= false and "on" or "off")
    elseif cmd == "quest" and tonumber(arg) then
        local id = tonumber(arg)
        say("quest %d: %s", id, tostring(Q.Catalog and Q.Catalog:GetName(id) or "?"))
        self:DumpQuest(id, say)
    elseif cmd == "clear" then
        if arg == "yes" then
            self:Clear()
            say("recorded quest data cleared")
        else
            say("this forgets everything every character recorded, and any export - /aatlas collect clear yes")
        end
    else
        say("/aatlas collect - what has been recorded")
        say("/aatlas collect on | off - record quest data as you play")
        say("/aatlas collect use - toggle using it on the map and tracker")
        say("/aatlas collect quest <questID> - what was recorded for one quest")
        say("/aatlas collect clear yes - forget it all")
        say("/aatlas export - write it all to a file to send (Settings > Debug)")
    end
end

function Collector:Clear()
    local db = AzerothAtlas.db
    if db and type(db.global) == "table" then db.global.QuestCollect = newStore() end
    -- The exports too, so nothing old is left to send or import again.
    if Q.Export and Q.Export.Clear then Q.Export:Clear() end
    self:Reapply()
end

---------------------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------------------

local function guarded(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then Q.Core.log:error("quest data collection: %s", tostring(err)) end
end

function Collector:Start()
    if self.Frame then return end
    local frame = CreateFrame("Frame")
    self.Frame = frame
    for _, event in ipairs({ "QUEST_DETAIL", "QUEST_PROGRESS", "QUEST_COMPLETE", "LOOT_READY", "LOOT_OPENED",
                             "PLAYER_TARGET_CHANGED", "UNIT_SPELLCAST_SENT" }) do
        Q.Core:SafeRegisterEvent(frame, event)
    end
    frame:SetScript("OnEvent", function(_, event, a1, a2)
        if event == "UNIT_SPELLCAST_SENT" then
            if secret(a1) or secret(a2) or a1 ~= "player" then return end
            self:NoteCast(a2)
            return
        end
        if not recording() and event ~= "PLAYER_TARGET_CHANGED" then return end
        if event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
            local questID = GetQuestID and GetQuestID()
            if questID and questID ~= 0 and not secret(questID) then
                guarded(self.RecordEndpoint, self, questID, event ~= "QUEST_DETAIL")
            end
        elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
            guarded(self.OnLoot, self)
        elseif event == "PLAYER_TARGET_CHANGED" then
            guarded(self.NoteTarget, self)
        end
    end)
    EventBus:Subscribe("QUEST_STATE_CHANGED", function() guarded(self.OnQuestState, self) end)
    EventBus:Subscribe("QUEST_OPTION_CHANGED", function(_, key)
        if key == "UseCollected" then
            self:Reapply()
        end
    end)
    local Slash = AzerothAtlas.Core.SlashCommands
    if Slash and Slash.Register then
        Slash:Register("collect", function(rest) self:Slash(rest) end,
            "quest data recorded as you play (try /aatlas collect help)")
    end
end
