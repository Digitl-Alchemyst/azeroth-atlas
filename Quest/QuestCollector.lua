-- Azeroth Atlas | Quest / QuestCollector
---------------------------------------------------------------------------------------
-- Puts quest data recorded while questing on the map, to refine the
-- shipped data.
--
-- The recording itself is the Azeroth Atlas Collector's
-- (Companion/AzerothAtlas_Collector, shipped in the same zip and installed
-- beside this addon, as QuestieTrace is beside Questie): it watches quest
-- dialogs, objective counts and loot, and writes it all to its own file,
-- SavedVariables\AzerothAtlas_Collector.lua - the file
-- Tools/import_collected.py reads. One copy of the recording code, so the
-- two can't drift apart. Here, on Start, Azeroth Atlas lends it the map
-- you're on (Map:GetDisplayableMapForPlayer, caves included) and listens
-- for each new recording. Without the Collector enabled nothing new is
-- recorded; what was recorded is still used, and /aatlas collect and the
-- settings page say it's off.
--
-- What everyone recorded so far (ours and testers', imported by
-- Tools/import_collected.py into Tools/quest_db/recordings) is applied by
-- the quest database build (Tools/quest_db/build.py runs this same code
-- on it, with QuestData.Collected set) and ships in the database itself.
-- In game the player's own stores are merged here (Sources) and folded
-- in on top of the database by the same rules: whatever they show that it
-- doesn't have yet is added, at once - not only where it has nothing:
--   * AzerothAtlasDB.global.QuestCollect: what this addon recorded itself
--     before 2026-12-02, read but no longer written;
--   * the Collector's AzerothAtlasCollectorDB.QuestCollect. Its dungeon
--     counts (`inst`) use the game's instance ids (instRaw), turned into
--     the catalog's keys (Catalog:InstanceKey) when merged.
-- The shape is the Collector's (see the top of its Collector.lua).
-- No player names are stored.
--
-- What it does with them (Collector:Apply, run by Catalog:FinishLoad and
-- shortly after each new recording):
--   * a quest with no giver / turn-in position gets the one seen;
--   * a giver / turn-in seen well away from every known position becomes
--     one more place the quest is picked up / handed in;
--   * an objective with no location gets the recorded spots; one with
--     locations gets the recorded spots well away from all of them (as
--     0.5% squares, like Carbonite's data);
--   * an objective done inside a dungeon gets that dungeon, and the rooms
--     it was done in are shaded (with the rooms everyone's recordings shade);
--   * the tracker's drop rate falls back to ours ("~25%");
--   * a quest no source has gets a row of its own.
-- Hand-placed data always wins over recordings (setByHand, matchesText).
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest
local Map = AzerothAtlas.Map
local QuestData = AzerothAtlas.QuestData or {}

local Collector = {}
Q.Collector = Collector

local strsplit, tonumber, floor, pairs, ipairs, type = strsplit, tonumber, math.floor, pairs, ipairs, type

-- Recorded spots are 0.5% of the zone square (CELL = 2 cells per percent),
-- the size of most of Carbonite's objective rectangles. The Collector's
-- CellKey uses the same CELL.
local CELL = 2
local MAX_ADDED_CELLS = 40     -- added to one objective on the map
local MAX_ROOMS = 3            -- dungeon rooms shaded per objective
-- World units (1 = 4.575 yards, GatherRecorder.lua): a recorded spot this
-- close to one the data has is already covered; a giver this far from
-- every known position is somewhere new.
local NEAR_OBJECTIVE = 20      -- ~90 yards
local FAR_ENDPOINT = 15        -- ~70 yards
-- A drop rate is shown from this many looted corpses of the mobs that drop it.
-- 2026-12-02: 5, not 8. For items no source has a rate for (Forever's own
-- quests: A Sampling of Putrescence) the recordings are all there is, and a
-- rough "~40%" partway through the quest beats none until it's nearly done.
-- Only for items the shipped table has no rate for: recordings refine that
-- table at build time (Tools/gen_drop_rates.py), never overrule it live.
local MIN_LOOTS = 5

---------------------------------------------------------------------------------------
-- The stores
---------------------------------------------------------------------------------------

-- The Collector addon, when it's installed and enabled; else nil.
function Collector:Recorder()
    local R = _G.AzerothAtlasCollector
    if type(R) == "table" and type(R.Store) == "function" then return R end
    return nil
end

-- The Collector's store (what's being recorded now), or nil without it.
function Collector:Store()
    local R = self:Recorder()
    return R and R:Store() or nil
end

-- What this addon recorded itself before the Collector took over, or nil.
function Collector:OldStore()
    local db = AzerothAtlas.db
    local s = db and type(db.global) == "table" and db.global.QuestCollect
    if type(s) == "table" and type(s.quests) == "table" then return s end
    return nil
end

local function isStore(s)
    return type(s) == "table" and type(s.quests) == "table"
end

-- The stores that feed the map: the player's own (QuestData.Collected,
-- everyone's recordings, only exists while the build runs).
-- `always`: the player's own recordings even with "Use what was recorded"
-- off. Drop rates take them always (2026-12-02: the switch had been left off
-- and A Sampling of Putrescence never got a rate); it's there to compare quest
-- spots on the map with and without recordings, not to hide drop rates.
function Collector:Sources(always)
    local list = {}
    local everyone = QuestData.Collected      -- only while the database is built
    if isStore(everyone) then list[#list + 1] = everyone end
    if always or Q.Core:Opt("UseCollected") ~= false then
        local old = self:OldStore()
        if old then list[#list + 1] = old end
        local R = self:Recorder()
        local mine = R and type(AzerothAtlasCollectorDB) == "table" and AzerothAtlasCollectorDB.QuestCollect
        if isStore(mine) then list[#list + 1] = mine end
    end
    return list
end

-- Recording now? (The Collector is enabled and not paused.)
function Collector:Recording()
    local R = self:Recorder()
    return R ~= nil and R:IsRecording()
end

function Collector:SetRecording(on)
    local R = self:Recorder()
    if R then R:SetRecording(on) end
end

-- Whether the recordings show a player of this faction ("A" or "H") with
-- the quest. QuestRules.lua lets that beat a race limit that shuts the
-- faction out (QuestieDB marks some Hyjal quests Alliance-only that Horde
-- players do).
function Collector:FactionDid(questID, side)
    if not side then return false end
    -- Everyone's recordings: the build's RecordedSides ("A", "H", "AH").
    local everyone = (QuestData.RecordedSides or {})[questID]
    if everyone and everyone:find(side, 1, true) then return true end
    for _, store in ipairs(self:Sources()) do
        local e = store.quests[questID]
        if type(e) == "table" and type(e.side) == "table" and e.side[side] then return true end
    end
    return false
end

-- map, x, y of a cell's top-left corner (0-100 zone percent); the
-- Collector's CellKey made it.
function Collector.DecodeCell(key)
    local map = floor(key / 1000000)
    local rest = key - map * 1000000
    return map, floor(rest / 1000) / CELL, (rest % 1000) / CELL
end

-- "Kobold Vermin slain: 3/10" / "3/10 Kobold Vermin slain" -> "Kobold Vermin slain".
-- The same as the Collector's CleanText, which cleaned the recorded text
-- this is compared with (Tools/tests/collector.lua checks they agree).
function Collector.CleanText(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("^%s*%d+%s*/%s*%d+%s+", "")
    text = text:gsub("%s*:%s*%d+%s*/%s*%d+%s*$", "")
    text = text:gsub("%s*%(.-%)%s*$", "")
    return text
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
                local inst = o.inst
                if store.instRaw and inst then
                    -- The game's instance ids, as the catalog keys dungeons.
                    inst = {}
                    for id, n in pairs(o.inst) do
                        local k = Q.Catalog and Q.Catalog:InstanceKey(id) or id
                        inst[k] = (inst[k] or 0) + n
                    end
                end
                local r = out.obj[index]
                if not r then
                    r = { cells = {}, src = {}, inst = {}, rooms = {} }
                    out.obj[index] = r
                end
                r.text = r.text or o.text
                r.type = r.type or o.type
                mergeCounts(r.cells, o.cells)
                mergeCounts(r.src, o.src)
                mergeCounts(r.inst, inst)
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
-- the hand fixes' ManualObjectivesByText? Those quests' objective order
-- differs between the data and the log, and hand-placed spots are checked
-- ones: they win, nothing recorded is added by index.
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

-- Hand data wins. Nothing recorded is added to an objective the hand fixes
-- place (fixes field `objectives`, even emptied: some are emptied on
-- purpose; the build lists them in HandObjectives), nor to one whose
-- ObjectiveNotes entry says it's zone-wide (`zone`).
local function setByHand(questID, index, text)
    local hand = (QuestData.HandObjectives or {})[questID]
    if type(hand) == "table" and hand[index] then return true end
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
                    -- ObjectiveDungeons already has most classic dungeon objectives.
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
-- Using it: dungeons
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
-- Rooms from recordings don't count: the player's own (_collected) and
-- everyone's, which the build marks _recorded - the player's own rooms are
-- added to those (2026-12-03, user: their recordings "should not just fill
-- the gaps but be folded in").
local function curatedInDungeon(instanceID, text)
    for _, key in ipairs({ "DungeonObjectiveRooms", "DungeonObjectiveHints", "DungeonObjectiveAreas" }) do
        local defs = QuestData[key] and QuestData[key][instanceID]
        for _, d in ipairs(defs or {}) do
            if not d._collected and not d._recorded and type(d.match) == "string" and text:find(d.match, 1, true) then
                return true
            end
        end
    end
    return false
end

-- The rooms everyone's recordings already shade for this objective:
-- { ["instanceID|room"] = true }, and how many.
local function recordedRooms(all, questID, text)
    local have, n = {}, 0
    for id, defs in pairs(all) do
        for _, d in ipairs(defs) do
            if d._recorded == questID and d.match == text then
                have[id .. "|" .. d.room] = true
                n = n + 1
            end
        end
    end
    return have, n
end

-- Recorded dungeon rooms become QuestData.DungeonObjectiveRooms entries
-- (shaded on the dungeon map by Map/DungeonRooms.lua), for objectives no
-- hand-made entry places - nor one the hand fixes describe in words (an
-- ObjectiveNotes or ManualObjectivesByText entry: 2026-11-29, user: "no
-- need to mark these 2 on the map ... just note on the tracker", Fetish
-- of Hakkar and Atal'ai Haze, drops from all over the Sunken Temple).
-- Entries made here carry _collected = questID, so applying again
-- replaces them. In game they join the rooms everyone's recordings shaded
-- (the build's _recorded entries): a room already shaded isn't added again,
-- and an objective gets MAX_ROOMS rooms at most, theirs and yours together.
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
        local described = placedByText(questID, o.text)
            or matchesText((QuestData.ObjectiveNotes or {})[questID], o.text)
        if text ~= "" and o.rooms and next(o.rooms) and not described then
            local have, shaded = recordedRooms(all, questID, text)
            local list = {}
            for key, n in pairs(o.rooms) do
                local id, room = tostring(key):match("^(%d+)|(.+)$")
                id = tonumber(id)
                local name = id and knownRoom(id, room)
                if name and not have[id .. "|" .. name] and not curatedInDungeon(id, text) then
                    list[#list + 1] = { id = id, room = name, n = n }
                end
            end
            table.sort(list, function(a, b)
                if a.n ~= b.n then return a.n > b.n end
                return a.room < b.room
            end)
            for i = 1, math.min(#list, MAX_ROOMS - shaded) do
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
-- Everyone's recordings: the build's ObjectiveSources; then the player's own.
function Collector:SourceNpcs(questID, text)
    if type(text) ~= "string" then return nil end
    local want = self.CleanText(text):lower()
    local out
    local baked = (QuestData.ObjectiveSources or {})[questID]
    for _, id in ipairs(baked and baked[want] or {}) do
        out = out or {}
        out[id] = true
    end
    local c = self:Combined(questID)
    if not c then return out end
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
    for _, store in ipairs(self:Sources(true)) do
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

-- Everything the player recorded: the Collector's store and this addon's old one.
function Collector:StatusText()
    local c = self:Counts(self:Store())
    local old = self:Counts(self:OldStore())
    for k, n in pairs(old) do c[k] = c[k] + n end
    return ("%d quests, %d givers / turn-ins, %d objective spots (%d ticks), %d items from %d looted corpses")
        :format(c.quests, c.givers, c.spots, c.ticks, c.items, c.loots)
end

-- A line for chat and the settings page when nothing is being recorded, else nil.
function Collector:OffReason()
    if not self:Recorder() then
        return "The Azeroth Atlas Collector addon isn't enabled, so no quest data is being recorded."
            .. " Turn it on in the AddOns list at character select."
    end
    if not self:Recording() then return "Recording is paused." end
    return nil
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
        say("quest data recording %s; using it on the map %s", self:Recording() and "on" or "off",
            Q.Core:Opt("UseCollected") ~= false and "on" or "off")
        local why = self:OffReason()
        if why then say("%s", why) end
        say("recorded (every character): %s", self:StatusText())
        if self:Recorder() then
            say("the file to send: %sAzerothAtlas_Collector.lua (written when you log out or /reload)",
                Q.Export and Q.Export.FOLDER or "")
        end
        local shipped = QuestData.Collected
        if isStore(shipped) then
            local c = self:Counts(shipped)
            say("shipped with the addon: %d quests, %d objective spots, %d items", c.quests, c.spots, c.items)
        end
        say("quests improved on the map: %d", self:Improved())
    elseif cmd == "on" or cmd == "off" then
        if not self:Recorder() then
            say("%s", self:OffReason())
            return
        end
        self:SetRecording(cmd == "on")
        say("quest data recording %s", cmd)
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
        say("/aatlas collect on | off - record quest data as you play (the Collector addon)")
        say("/aatlas collect use - toggle using it on the map and tracker")
        say("/aatlas collect quest <questID> - what was recorded for one quest")
        say("/aatlas collect clear yes - forget it all")
        say("/aatlas export - write it all to a file to send (Settings > Debug)")
    end
end

-- Forgets the Collector's recordings, this addon's old ones and any export.
function Collector:Clear()
    local db = AzerothAtlas.db
    if db and type(db.global) == "table" then db.global.QuestCollect = nil end
    if Q.Export and Q.Export.Clear then Q.Export:Clear() end
    local R = self:Recorder()
    if R then
        R:Clear()           -- tells us "cleared": Reapply
    else
        self:Reapply()
    end
end

---------------------------------------------------------------------------------------
-- Start: hook into the Collector
---------------------------------------------------------------------------------------

-- A new recording from the Collector.
function Collector:Heard(what, questID)
    if what == "cleared" then
        self:Reapply()
    elseif what == "drops" then
        self:DropsChanged(questID)
    elseif questID then
        -- QuestRules.lua's faction cache keys off this.
        if what == "side" then self.SideSerial = (self.SideSerial or 0) + 1 end
        self:Changed(questID)
    end
end

function Collector:Start()
    if self.Started then return end
    self.Started = true
    local R = self:Recorder()
    if R then
        R.MapForPlayer = function()
            return Map and Map.GetDisplayableMapForPlayer and Map:GetDisplayableMapForPlayer() or nil
        end
        R:Listen(function(what, questID)
            local ok, err = pcall(self.Heard, self, what, questID)
            if not ok then Q.Core.log:error("quest data collection: %s", tostring(err)) end
        end)
        -- Before 2026-12-02 the switch was this addon's CollectData option;
        -- a player who had turned it off stays off.
        if Q.Core:Opt("CollectData") == false then
            R:SetRecording(false)
            Q.Core:SetOpt("CollectData", nil)
        end
    else
        Q.Core:After(8, function() Q.Core.Say("%s", self:OffReason()) end)
    end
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
