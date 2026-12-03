-- Azeroth Atlas | Quest / QuestExport
---------------------------------------------------------------------------------------
-- Exporting the recorded quest data to a file, for improving the addon.
--
-- An addon can't write files. The one file it gets is its SavedVariables,
-- which the game writes when the UI reloads or you log out. So exporting:
--   1. loads the companion addon AzerothAtlas_Export (load-on-demand,
--      Companion/AzerothAtlas_Export in the repo), whose only SavedVariable
--      is AzerothAtlasExport, so the export gets a file of its own,
--      SavedVariables\AzerothAtlas_Export.lua, without your settings;
--      without the companion it goes into AzerothAtlasDB.global.Export,
--      in AzerothAtlas.lua;
--   2. fills it with Export:Build: a readable summary (quests by id with
--      names, zones and positions as text, drop rates worked out) plus
--      `raw`, an exact copy of the store for Tools/import_collected.py;
--   3. offers to reload, and after the reload says where the file is.
-- No character names go in; the account's folder name is only in the path.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local Q = AzerothAtlas.Modules.Quest

local Export = {}
Q.Export = Export

local COMPANION = "AzerothAtlas_Export"
local MAX_SPOTS = 25        -- per objective in the readable part (raw has all)
Export.FOLDER = "World of Warcraft\\_forever_\\WTF\\Account\\<your account>\\SavedVariables\\"

local function addonLoaded(name)
    if C_AddOns and C_AddOns.IsAddOnLoaded then return C_AddOns.IsAddOnLoaded(name) end
    return IsAddOnLoaded and IsAddOnLoaded(name)
end

local function loadAddon(name)
    if addonLoaded(name) then return true end
    local load = (C_AddOns and C_AddOns.LoadAddOn) or LoadAddOn
    if not load then return false end
    local ok, loaded = pcall(load, name)
    return ok and loaded and true or false
end

local function copy(v)
    if type(v) ~= "table" then return v end
    local out = {}
    for k, x in pairs(v) do out[k] = copy(x) end
    return out
end

local zoneNames = {}
local function zone(map)
    local name = zoneNames[map]
    if not name then
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(map)
        name = info and info.name or ("map " .. tostring(map))
        zoneNames[map] = name
    end
    return name
end

local function sortedPairs(t, cmp)
    local keys = {}
    for k in pairs(t or {}) do keys[#keys + 1] = k end
    table.sort(keys, cmp or function(a, b)
        if type(a) == type(b) then return a < b end
        return type(a) == "number"
    end)
    local i = 0
    return function()
        i = i + 1
        local k = keys[i]
        if k ~= nil then return k, t[k] end
    end
end

local function byCount(t)
    local list = {}
    for k, n in pairs(t or {}) do list[#list + 1] = { k = k, n = n } end
    table.sort(list, function(a, b)
        if a.n ~= b.n then return a.n > b.n end
        return tostring(a.k) < tostring(b.k)
    end)
    return list
end

-- "Deputy Willem (npc 823)" for "npc:823".
local function who(store, key)
    local kind, id = tostring(key):match("^(%a+):(%d+)$")
    local name = store.names and store.names[key]
    local label = kind == "obj" and "object" or (kind or "?")
    return ("%s (%s %s)"):format(name or "?", label, id or tostring(key))
end

local function endpoints(store, list)
    local out = {}
    local sorted = {}
    for key, p in pairs(list or {}) do sorted[#sorted + 1] = { key = key, p = p } end
    table.sort(sorted, function(a, b) return (a.p.n or 0) > (b.p.n or 0) end)
    for _, e in ipairs(sorted) do
        out[#out + 1] = ("%s - %s %.1f, %.1f (map %d) - seen %d"):format(who(store, e.key), zone(e.p.map),
            e.p.x or 0, e.p.y or 0, e.p.map or 0, e.p.n or 1)
    end
    return out
end

-- The export: readable parts first, then `raw`.
function Export:Build(store)
    local Collector, Catalog = Q.Collector, Q.Catalog
    local counts = Collector:Counts(store)
    local build, buildNum = "", ""
    if GetBuildInfo then build, buildNum = GetBuildInfo() end
    local exp = {
        about = "Azeroth Atlas quest data export. Send this file to the addon's author, or run"
            .. " Tools/import_collected.py on it. No character names are in it.",
        format = 1,
        addon = AzerothAtlas.VERSION_STRING,
        exported = date and date("%Y-%m-%d %H:%M") or "",
        game = ("%s (%s)"):format(tostring(build), tostring(buildNum)),
        summary = {
            quests = counts.quests,
            giversAndTurnIns = counts.givers,
            objectiveSpots = counts.spots,
            objectiveTicks = counts.ticks,
            items = counts.items,
            corpsesLooted = counts.loots,
            notInDatabase = 0,
        },
        quests = {},
        drops = {},
    }
    for questID, e in sortedPairs(store.quests) do
        local row = Catalog and Catalog.Quests[questID]
        local known = row ~= nil and not row._collected
        if not known then exp.summary.notInDatabase = exp.summary.notInDatabase + 1 end
        local q = {
            id = questID,
            name = (known and Catalog:GetName(questID)) or e.name or "?",
            inDatabase = known,
            level = e.level or (known and Catalog:GetHeader(questID).level) or nil,
        }
        local sides = {}
        for s in sortedPairs(e.side) do sides[#sides + 1] = s == "A" and "Alliance" or "Horde" end
        if #sides > 0 then q.doneBy = table.concat(sides, ", ") end
        if e.startItem then q.startedFromItem = true end
        if e.start and next(e.start) then q.givers = endpoints(store, e.start) end
        if e.finish and next(e.finish) then q.turnIns = endpoints(store, e.finish) end
        if e.obj and next(e.obj) then
            q.objectives = {}
            for index, o in sortedPairs(e.obj) do
                local ticks = 0
                for _, n in pairs(o.cells or {}) do ticks = ticks + n end
                local spots = {}
                for i, c in ipairs(byCount(o.cells)) do
                    if i > MAX_SPOTS then
                        spots[#spots + 1] = ("... %d more (in raw)"):format(#byCount(o.cells) - MAX_SPOTS)
                        break
                    end
                    local map, x, y = Collector.DecodeCell(c.k)
                    spots[#spots + 1] = ("%s %.1f, %.1f (map %d) x%d"):format(zone(map), x + .25, y + .25, map, c.n)
                end
                local from = {}
                for _, s in ipairs(byCount(o.src)) do from[#from + 1] = ("%s x%d"):format(who(store, s.k), s.n) end
                local inside = {}
                for _, s in ipairs(byCount(o.inst)) do
                    -- The Collector keeps the game's instance ids (instRaw).
                    local k = store.instRaw and Catalog and Catalog:InstanceKey(s.k) or s.k
                    local packed = AzerothAtlas.QuestData.Instances and AzerothAtlas.QuestData.Instances[k]
                    inside[#inside + 1] = ("%s (instance %s) x%d"):format(packed and packed:match("^[^|]+") or "?",
                        tostring(s.k), s.n)
                end
                q.objectives[#q.objectives + 1] = {
                    index = index, text = o.text, type = o.type, ticks = ticks,
                    spots = #spots > 0 and spots or nil,
                    from = #from > 0 and from or nil,
                    insideDungeon = #inside > 0 and inside or nil,
                }
            end
        end
        exp.quests[#exp.quests + 1] = q
    end
    for item, d in sortedPairs(store.drops) do
        local k, got, mobs = 0, 0, {}
        local list = {}
        for npc, m in pairs(d.m or {}) do list[#list + 1] = { npc = npc, k = m.k or 0, d = m.d or 0 } end
        table.sort(list, function(a, b)
            if a.d ~= b.d then return a.d > b.d end
            return a.k > b.k
        end)
        for _, m in ipairs(list) do
            if m.d > 0 then k, got = k + m.k, got + m.d end
            mobs[#mobs + 1] = ("%s: dropped %d of %d"):format(who(store, "npc:" .. m.npc), m.d, m.k)
        end
        local quests = {}
        for qid in sortedPairs(d.q) do quests[#quests + 1] = tostring(qid) end
        exp.drops[#exp.drops + 1] = {
            item = item, itemId = d.id, quests = table.concat(quests, ", "),
            rate = k > 0 and ("%.1f%% over %d corpses of the mobs that drop it"):format(got / k * 100, k)
                or "never dropped yet",
            mobs = mobs,
        }
    end
    exp.raw = copy(store)
    return exp
end

-- Prepares the export; returns ok, message.
function Export:Run()
    local db = AzerothAtlas.db
    -- The Collector's recordings; this addon's own from before it took
    -- over (2026-12-02) when it has none yet.
    local function empty(s) return type(s) ~= "table" or (not next(s.quests or {}) and not next(s.drops or {})) end
    local Collector = Q.Collector
    local store = Collector:Store()
    if empty(store) then store = Collector:OldStore() end
    if empty(store) then
        local why = Collector:OffReason()
        if why then return false, why end
        return false, "Nothing has been recorded yet - do some quests first."
    end
    local data = self:Build(store)
    local file
    if loadAddon(COMPANION) then
        _G.AzerothAtlasExport = data
        db.global.Export = nil
        file = COMPANION .. ".lua"
    else
        db.global.Export = data
        file = "AzerothAtlas.lua"
    end
    db.global.ExportPending = { file = file, when = time and time() or 0, quests = data.summary.quests }
    local msg = ("Export ready: %d quests, %d items. The game writes it to\n%s%s\nwhen the UI reloads or you log out.")
        :format(data.summary.quests, data.summary.items, self.FOLDER, file)
    Q.Core.Say("%s", (msg:gsub("\n", " ")))
    if file ~= COMPANION .. ".lua" then
        Q.Core.Say("(The AzerothAtlas_Export addon isn't installed or enabled, so the export went into "
            .. "AzerothAtlas.lua, with your settings.)")
    end
    if StaticPopup_Show then StaticPopup_Show("AZEROTHATLAS_EXPORT_RELOAD", msg) end
    return true, msg
end

-- Forgets every export copy (with Collector:Clear). The companion's file
-- is only rewritten when the companion is loaded, so it's loaded here
-- (Clear runs from a click or a slash command, like Run) and its variable
-- emptied.
function Export:Clear()
    local db = AzerothAtlas.db
    if db and type(db.global) == "table" then
        db.global.Export, db.global.ExportPending, db.global.LastExport = nil, nil, nil
    end
    if loadAddon(COMPANION) then _G.AzerothAtlasExport = nil end
end

-- The last export written to disk: { file, when } or nil.
function Export:Last()
    local db = AzerothAtlas.db
    return db and type(db.global) == "table" and db.global.LastExport or nil
end

function Export:Path(file)
    return self.FOLDER .. (file or (COMPANION .. ".lua"))
end

if StaticPopupDialogs then
    StaticPopupDialogs["AZEROTHATLAS_EXPORT_RELOAD"] = {
        text = "%s\n\nReload now to write the file?",
        button1 = "Reload",
        button2 = "Later",
        OnAccept = function() ReloadUI() end,
        timeout = 0,
        whileDead = true,
        hideOnEscape = true,
    }
end

function Export:Start()
    -- After the reload that wrote it: say where it is.
    local db = AzerothAtlas.db
    local pending = db and type(db.global) == "table" and db.global.ExportPending
    if type(pending) == "table" then
        db.global.ExportPending = nil
        db.global.LastExport = { file = pending.file, when = pending.when }
        Q.Core:After(3, function()
            Q.Core.Say("quest data export written (%d quests): %s", pending.quests or 0, self:Path(pending.file))
        end)
    end
    local Slash = AzerothAtlas.Core.SlashCommands
    if Slash and Slash.Register then
        Slash:Register("export", function() self:Run() end, "export recorded quest data to a file")
    end
end
