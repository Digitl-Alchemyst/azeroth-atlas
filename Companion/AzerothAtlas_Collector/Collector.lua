---------------------------------------------------------------------------------------
-- Azeroth Atlas Collector | Collector.lua
--
-- Records quest data while you quest, to improve Azeroth Atlas's quest
-- locations. The only recorder: Azeroth Atlas ships with this addon
-- (both folders in one release zip, like Questie and QuestieTrace) and
-- reads what it records (Quest/QuestCollector.lua); it can also run on
-- its own, with no map and no tracker (2026-11-25, for players who can't
-- run the full addon). It records:
--   * givers and turn-ins - the NPC or object and where you stand;
--   * objective spots - where you are when an objective's count goes up,
--     what it came from (the corpse or object looted, the mob fought),
--     and inside a dungeon which dungeon and which room;
--   * drop rates - each corpse looted while an item objective is
--     unfinished, and whether the item was on it.
-- No player names are stored.
--
-- Everything goes into this addon's own SavedVariables file:
--   WTF\Account\<ACCOUNT>\SavedVariables\AzerothAtlas_Collector.lua
-- which the game writes on logout or /reload. That file is the data:
-- Azeroth Atlas's Tools/import_collected.py reads it (as data, never
-- running it) and bakes it into the addon's shipped quest data.
--
-- The store (AzerothAtlasCollectorDB.QuestCollect):
--   version = 1, id = random (so a re-import replaces, never adds twice),
--   instRaw = true (`inst` holds the game's own instance ids),
--   quests = { [questID] = {
--       name =, level =                 from the quest log
--       side = { A = true, H = true }   the factions that had it
--       start / finish = { ["npc:123" | "obj:45"] = { map=, x=, y=, n= } }
--       startItem = true                picked up from an item
--       obj = { [index] = {
--           text =, type =              the objective, counts stripped
--           cells = { [cellKey] = count }   CellKey below
--           src = { ["npc:123" | "obj:45"] = count }   what each tick came from
--           inst = { [instanceID] = count }   ticks inside a dungeon
--           rooms = { ["instanceID|room"] = count }
--       } },
--   } },
--   drops = { [itemName] = { id = itemID, q = { [questID] = true },
--                            m = { [npcID] = { k = looted, d = dropped } } } },
--   names = { ["npc:123"] = "Kobold Vermin", ["obj:45"] = "Battered Chest" },
--
-- What Azeroth Atlas hooks in, when it's loaded:
--   Collector.MapForPlayer   its own "which map are you on" (caves too)
--   Collector:Listen(fn)     fn(what, questID) after each new recording:
--                            "quest", "side", "drops", or "cleared"
---------------------------------------------------------------------------------------

local Collector = {}
_G.AzerothAtlasCollector = Collector

local strsplit, tonumber, floor, pairs, ipairs, type = strsplit, tonumber, math.floor, pairs, ipairs, type

Collector.VERSION = 1
local CONTEXT_SECONDS = 6      -- how long a loot / target / cast explains a tick
local CELL = 2                 -- cells per zone percent (0.5% squares)
local MAX_CELLS = 150          -- per objective
local MAX_DROP_MOBS = 40       -- mobs counted per item
local SCAN_DELAY = 0.3         -- quest log scans are batched this long

local function secret(v)
    return issecretvalue ~= nil and v ~= nil and issecretvalue(v)
end

local function now()
    return GetTime and GetTime() or 0
end

local function say(fmt, ...)
    local msg = select("#", ...) > 0 and fmt:format(...) or fmt
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffAzeroth Atlas Collector:|r " .. msg) end
end

local function isDead(unit)
    if not UnitIsDead then return false end
    local ok, dead = pcall(UnitIsDead, unit)
    if not ok or secret(dead) then return false end
    return dead and true or false
end

local function atlasLoaded()
    local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
    return loaded and loaded("AzerothAtlas") and true or false
end

---------------------------------------------------------------------------------------
-- Who's listening (Azeroth Atlas, to put new recordings on the map)
---------------------------------------------------------------------------------------

local listeners = {}

function Collector:Listen(fn)
    listeners[#listeners + 1] = fn
end

local function tell(what, questID)
    for _, fn in ipairs(listeners) do pcall(fn, what, questID) end
end

---------------------------------------------------------------------------------------
-- The store: AzerothAtlasCollectorDB.QuestCollect
---------------------------------------------------------------------------------------

local function newStore()
    return { version = Collector.VERSION, quests = {}, drops = {}, names = {}, instRaw = true }
end

function Collector:Store()
    AzerothAtlasCollectorDB = type(AzerothAtlasCollectorDB) == "table" and AzerothAtlasCollectorDB or {}
    local db = AzerothAtlasCollectorDB
    local s = db.QuestCollect
    if type(s) ~= "table" or s.version ~= Collector.VERSION then
        s = newStore()
        db.QuestCollect = s
    end
    s.quests, s.drops, s.names, s.instRaw = s.quests or {}, s.drops or {}, s.names or {}, true
    -- A random id: re-importing this player's file replaces their data
    -- instead of counting it twice.
    if type(s.id) ~= "string" then
        s.id = ("%08x%08x"):format(math.random(0, 0x7fffffff), (time and time() or 0) % 0x7fffffff)
    end
    return s
end

-- Switched on (the player can pause it)?
function Collector:IsRecording()
    return not (type(AzerothAtlasCollectorDB) == "table" and AzerothAtlasCollectorDB.off)
end

function Collector:SetRecording(on)
    AzerothAtlasCollectorDB = type(AzerothAtlasCollectorDB) == "table" and AzerothAtlasCollectorDB or {}
    AzerothAtlasCollectorDB.off = not on or nil
end

local function recording()
    return Collector.Active and Collector:IsRecording()
end

-- Forgets everything recorded.
function Collector:Clear()
    AzerothAtlasCollectorDB = type(AzerothAtlasCollectorDB) == "table" and AzerothAtlasCollectorDB or {}
    AzerothAtlasCollectorDB.QuestCollect = newStore()
    self.Last = {}
    self:Store()
    tell("cleared")
end

-- cellKey = map * 1e6 + column * 1000 + row; a cell is 1 / CELL percent
-- square. Azeroth Atlas decodes it (Collector.DecodeCell there).
function Collector.CellKey(map, x, y)
    local cx, cy = floor(x * CELL), floor(y * CELL)
    if cx < 0 then cx = 0 elseif cx > 999 then cx = 999 end
    if cy < 0 then cy = 0 elseif cy > 999 then cy = 999 end
    return map * 1000000 + cx * 1000 + cy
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

---------------------------------------------------------------------------------------
-- Where you are
---------------------------------------------------------------------------------------

local function mapType(map)
    if not C_Map or not C_Map.GetMapInfo then return nil, nil end
    local ok, info = pcall(C_Map.GetMapInfo, map)
    if not ok or type(info) ~= "table" or secret(info.mapType) then return nil, nil end
    return info.mapType, info.parentMapID
end

-- The game's own instance id inside a dungeon, else nil.
local function instanceID()
    if not IsInInstance or not IsInInstance() or not GetInstanceInfo then return nil end
    local id = tonumber((select(8, GetInstanceInfo())))
    if id and not secret(id) then return id end
    return nil
end

-- "instanceID|room" inside a dungeon (the subzone text - the game gives
-- addons no position in there), else nil.
function Collector.DungeonRoom()
    local id = instanceID()
    local text = GetSubZoneText and GetSubZoneText()
    if not id or type(text) ~= "string" or text == "" or secret(text) then return nil end
    return id .. "|" .. text:gsub("|", "/")
end

-- The map to record on, or nil. With Azeroth Atlas loaded, the map it
-- shows you (cave maps included, and the zone under you in caves the game
-- reports as the continent). On its own: the game's map, with caves and
-- other small maps taken up to their zone. Never a continent or world map
-- (UIMapType: 0-2 world/continent, 3 zone, 4+ smaller).
local function recordMap()
    if Collector.MapForPlayer then
        local ok, map = pcall(Collector.MapForPlayer)
        if not ok or not map or map == 0 or secret(map) then return nil end
        local kind = mapType(map)
        if kind and kind < 3 then return nil end
        return map
    end
    local map = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if MapUtil and MapUtil.GetDisplayableMapForPlayer then
        local ok, m = pcall(MapUtil.GetDisplayableMapForPlayer)
        if ok and m then map = m end
    end
    for _ = 1, 4 do
        if not map or map == 0 or secret(map) then return nil end
        local kind, parent = mapType(map)
        if kind and kind < 3 then return nil end
        if kind == nil or kind == 3 or not parent or parent == 0 then break end
        map = parent
    end
    return map
end

-- map, x, y (0-100) where you stand, and the instance id inside a dungeon.
local function playerPlace()
    local inst = instanceID()
    if not C_Map or not C_Map.GetPlayerMapPosition then return nil, nil, nil, inst end
    local map = recordMap()
    if not map then return nil, nil, nil, inst end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or not pos then return nil, nil, nil, inst end
    local x, y = pos:GetXY()
    if not x or secret(x) or (x == 0 and y == 0) then return nil, nil, nil, inst end
    return map, x * 100, y * 100, inst
end

local function faction()
    local f = UnitFactionGroup and UnitFactionGroup("player")
    return f == "Alliance" and "A" or (f == "Horde" and "H" or nil)
end

-- The quest's entry, with your faction noted on it.
local function questEntry(store, questID)
    local e = store.quests[questID]
    if not e then
        e = {}
        store.quests[questID] = e
    end
    local side = faction()
    if side and not (e.side and e.side[side]) then
        e.side = e.side or {}
        e.side[side] = true
        -- Azeroth Atlas lets a faction that did a quest beat a race limit
        -- in its data (QuestRules.lua).
        Collector.SideSerial = (Collector.SideSerial or 0) + 1
        tell("side", questID)
    end
    return e
end

---------------------------------------------------------------------------------------
-- The quest log
---------------------------------------------------------------------------------------

local function questLog()
    local list = {}
    local QL = C_QuestLog
    local num = (QL and QL.GetNumQuestLogEntries and QL.GetNumQuestLogEntries())
        or (GetNumQuestLogEntries and GetNumQuestLogEntries()) or 0
    for i = 1, num do
        local info
        if QL and QL.GetInfo then
            local ok, r = pcall(QL.GetInfo, i)
            info = ok and r or nil
        elseif GetQuestLogTitle then
            local title, level, _, isHeader, _, isComplete, _, questID = GetQuestLogTitle(i)
            if title then info = { title = title, level = level, isHeader = isHeader, isComplete = isComplete, questID = questID } end
        end
        if type(info) == "table" and not info.isHeader and not info.isHidden and info.questID and info.questID > 0 then
            local objectives
            if QL and QL.GetQuestObjectives then
                local ok, r = pcall(QL.GetQuestObjectives, info.questID)
                if ok and type(r) == "table" then objectives = r end
            end
            if not objectives and GetNumQuestLeaderBoards and GetQuestLogLeaderBoard then
                objectives = {}
                for j = 1, GetNumQuestLeaderBoards(i) or 0 do
                    local text, kind, finished = GetQuestLogLeaderBoard(j, i)
                    objectives[j] = { text = text, type = kind, finished = finished }
                end
            end
            local complete = info.isComplete == true or info.isComplete == 1
            list[#list + 1] = { questID = info.questID, title = info.title, level = info.level,
                ready = complete or (type(objectives) == "table" and #objectives == 0), objectives = objectives or {} }
        end
    end
    return list
end

---------------------------------------------------------------------------------------
-- Givers and turn-ins
---------------------------------------------------------------------------------------

function Collector:RecordEndpoint(questID, useEnd)
    if not recording() or not questID or questID == 0 then return end
    local store = self:Store()
    local guid = UnitGUID and UnitGUID("npc")
    local kind, id = self.ParseGUID(guid)
    local e = questEntry(store, questID)
    if not e.name and GetTitleText then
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
    tell("quest", questID)
end

---------------------------------------------------------------------------------------
-- What you're doing (for objective ticks)
---------------------------------------------------------------------------------------

Collector.Context = { loot = nil, target = nil, left = nil, cast = nil }

function Collector:NoteTarget()
    local kind, id = self.ParseGUID(UnitGUID and UnitGUID("target"))
    local ctx, t = self.Context, now()
    local key = kind == "npc" and ("npc:" .. id) or nil
    -- What you were fighting a moment ago: a dying mob often changes your
    -- target before the kill credit comes.
    if ctx.target and ctx.target.key ~= key then ctx.left = { key = ctx.target.key, t = t } end
    if not key then
        ctx.target = nil
        return
    end
    local name = UnitName and UnitName("target")
    if type(name) == "string" and not secret(name) and recording() then self:Store().names[key] = name end
    ctx.target = { key = key, t = t }
end

function Collector:NoteCast(targetName)
    if type(targetName) ~= "string" or targetName == "" or secret(targetName) then return end
    self.Context.cast = { name = targetName, t = now() }
end

-- "npc:123" / "obj:45" an objective tick came from, or nil; one the
-- objective names ("Rowdy Rose slain") wins over the order.
function Collector:TickSource(objType, text)
    local t, ctx = now(), self.Context
    local function fresh(c) return c and t - c.t <= CONTEXT_SECONDS and c.key or nil end
    local kind, id = self.ParseGUID(UnitGUID and UnitGUID("target"))
    local current = kind == "npc" and ("npc:" .. id) or nil
    local list = {}
    local function add(key) if key then list[#list + 1] = key end end
    if objType == "monster" then
        if current and isDead("target") then add(current) end
        add(fresh(ctx.left))
        add(current)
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
        local lower, names = text:lower(), self:Store().names
        for _, key in ipairs(list) do
            local name = names[key]
            if type(name) == "string" and name ~= "" and lower:find(name:lower(), 1, true) then return key end
        end
    end
    return list[1]
end

---------------------------------------------------------------------------------------
-- Loot: drop rates, and what an item tick came from
---------------------------------------------------------------------------------------

local function wantedItems()
    local wanted = {}
    for _, q in ipairs(Collector.Log or {}) do
        if not q.ready then
            for _, o in ipairs(q.objectives) do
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

local function lootBySource()
    local by = {}
    for slot = 1, GetNumLootItems and GetNumLootItems() or 0 do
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
                        -- Full: every corpse counts for every unfinished item,
                        -- so the list fills with mobs that never drop it. Make
                        -- room by forgetting the least-looted one that never has.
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
                    for _, qid in ipairs(w.quests) do tell("drops", qid) end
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
-- Objective ticks
---------------------------------------------------------------------------------------

Collector.Last = {}     -- [questID] = { [index] = { n = highest progress, text = } } this session

function Collector:RecordTick(questID, index, o, delta)
    local store = self:Store()
    local e = questEntry(store, questID)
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
        local room = self.DungeonRoom()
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
    tell("quest", questID)
end

function Collector:Scan()
    local log = questLog()
    self.Log = log
    local rec = recording()
    local seen = {}
    for _, q in ipairs(log) do
        local id = q.questID
        seen[id] = true
        if rec then
            local e = questEntry(self:Store(), id)
            local named = e.name ~= nil
            if type(q.title) == "string" and q.title ~= "" and not secret(q.title) then e.name = q.title end
            if type(q.level) == "number" and q.level > 0 then e.level = q.level end
            -- A quest Azeroth Atlas's data doesn't have gets a row from this.
            if not named and e.name then tell("quest", id) end
        end
        local prev = self.Last[id]
        local cur = {}
        for i, o in ipairs(q.objectives) do
            -- The highest count seen this session: a count that dips and
            -- comes back isn't counted twice. Keyed by the objective's text
            -- too, so a quest whose objectives change part-way starts afresh.
            local p, text = progress(o), self.CleanText(o.text)
            local before = prev and prev[i]
            if before and before.text ~= text then before = nil end
            if rec and before and p > before.n then
                local ok, err = pcall(self.RecordTick, self, id, i, o, p - before.n)
                if not ok and not self.Warned then
                    self.Warned = true
                    say("couldn't record quest %d: %s", id, tostring(err))
                end
            end
            cur[i] = { n = before and math.max(before.n, p) or p, text = text }
        end
        self.Last[id] = cur
    end
    for id in pairs(self.Last) do
        if not seen[id] then self.Last[id] = nil end
    end
end

---------------------------------------------------------------------------------------
-- Status, /aacollect
---------------------------------------------------------------------------------------

function Collector:Counts()
    local c = { quests = 0, givers = 0, spots = 0, rooms = 0, items = 0, loots = 0 }
    local s = AzerothAtlasCollectorDB and AzerothAtlasCollectorDB.QuestCollect
    if type(s) ~= "table" then return c end
    for _, e in pairs(s.quests or {}) do
        c.quests = c.quests + 1
        for _, field in ipairs({ "start", "finish" }) do
            for _ in pairs(e[field] or {}) do c.givers = c.givers + 1 end
        end
        for _, o in pairs(e.obj or {}) do
            for _ in pairs(o.cells or {}) do c.spots = c.spots + 1 end
            for _ in pairs(o.rooms or {}) do c.rooms = c.rooms + 1 end
        end
    end
    for _, d in pairs(s.drops or {}) do
        c.items = c.items + 1
        for _, m in pairs(d.m or {}) do c.loots = c.loots + (m.k or 0) end
    end
    return c
end

function Collector:Slash(msg)
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" or cmd == "status" then
        local c = self:Counts()
        say("recording %s. %d quests, %d givers / turn-ins, %d objective spots, %d dungeon rooms, %d items from %d looted corpses.",
            self:IsRecording() and "on" or "paused", c.quests, c.givers, c.spots, c.rooms, c.items, c.loots)
        say("to send it: log out (or /reload), then send WTF\\Account\\<your account>\\SavedVariables\\AzerothAtlas_Collector.lua")
    elseif cmd == "on" or cmd == "off" then
        self:SetRecording(cmd == "on")
        say("recording %s", cmd == "off" and "paused" or "on")
    elseif cmd == "clear" then
        if arg == "yes" then
            self:Clear()
            say("recorded data cleared")
        else
            say("this forgets everything recorded - /aacollect clear yes")
        end
    else
        say("/aacollect - what has been recorded, and how to send it")
        say("/aacollect on | off - record, or pause")
        say("/aacollect clear yes - forget it all")
    end
end

---------------------------------------------------------------------------------------
-- Start
---------------------------------------------------------------------------------------

local function guarded(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok and not Collector.Warned then
        Collector.Warned = true
        say("error: %s", tostring(err))
    end
end

local frame = CreateFrame("Frame")
Collector.Frame = frame

function Collector:Start()
    if self.Active then return end
    self.Active = true
    self:Store()
    for _, e in ipairs({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "QUEST_WATCH_UPDATE", "QUEST_DETAIL",
                         "QUEST_PROGRESS", "QUEST_COMPLETE", "LOOT_READY", "LOOT_OPENED", "PLAYER_TARGET_CHANGED",
                         "UNIT_SPELLCAST_SENT" }) do
        pcall(frame.RegisterEvent, frame, e)
    end
    -- On its own it says so at login; beside Azeroth Atlas, /aatlas collect does.
    if not atlasLoaded() then
        local c = self:Counts()
        say("recording quest data (%d quests so far). /aacollect for more.", c.quests)
    end
    self.ScanQueued = true
    C_Timer.After(2, function() Collector.ScanQueued = false; guarded(Collector.Scan, Collector) end)
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, a1, a2)
    if event == "PLAYER_LOGIN" then
        guarded(Collector.Start, Collector)
        return
    end
    if not Collector.Active then return end
    if event == "UNIT_SPELLCAST_SENT" then
        if secret(a1) or secret(a2) or a1 ~= "player" then return end
        Collector:NoteCast(a2)
    elseif event == "PLAYER_TARGET_CHANGED" then
        guarded(Collector.NoteTarget, Collector)
    elseif not recording() then
        return
    elseif event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" or event == "QUEST_COMPLETE" then
        local questID = GetQuestID and GetQuestID()
        if questID and questID ~= 0 and not secret(questID) then
            guarded(Collector.RecordEndpoint, Collector, questID, event ~= "QUEST_DETAIL")
        end
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        guarded(Collector.OnLoot, Collector)
    elseif not Collector.ScanQueued then
        -- Quest log changes come in bursts: one scan for the lot.
        Collector.ScanQueued = true
        C_Timer.After(SCAN_DELAY, function()
            Collector.ScanQueued = false
            guarded(Collector.Scan, Collector)
        end)
    end
end)

SLASH_AZEROTHATLASCOLLECTOR1 = "/aacollect"
SlashCmdList.AZEROTHATLASCOLLECTOR = function(msg) Collector:Slash(msg) end
