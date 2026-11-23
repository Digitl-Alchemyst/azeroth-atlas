---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/DungeonJournalSnapshot.lua
--
-- 2026-11-19 (user: "we dont want to rely on any other addons (except for
-- our linkage with tomtom)"; chose "bundle a snapshot" of Forever
-- Dungeon Journal). We used to read the Dungeon Journal (FDJ, by Exehn)
-- live: dungeon level art, boss / entrance / level-exit spots, quest
-- givers inside dungeons, boss portraits. This file makes the snapshot
-- that replaces it.
--
--   /aatlas fdjsnapshot   (with ForeverDungeonJournal enabled) copies what
--                         we use into AzerothAtlasDB.global.FDJSnapshot.
--                         /reload afterwards so the game writes it to disk.
--   Tools/import_fdj_snapshot.py  turns that into Map/Data/
--                         DungeonJournalData.lua and copies the art it
--                         names into Gfx/Dungeons/FDJ/.
--
-- What is copied, from the Journal's finished tables (so everything its
-- many files add at load time is in):
--   DUNGEON_MAPS            level art, entrance, transitions, bosses
--   INSTANCE_ID_TO_DUNGEON  instance id -> its dungeon name
--   MAP_QUEST_PINS          quest givers / turn-ins inside dungeons
--   DB[dungeon].bosses      boss records (name, ids) - no loot
--   DB[dungeon].quests      quest id + objective text
-- plus, worked out here so the snapshot needs none of its code:
--   transitions' label / tip  its translated text ("Shark exit")
--   portrait on each boss     what its portrait code would draw: a
--                             display ID ({d = id}) or a picture file
--                             ({f = path}) - caught by standing in for
--                             FDJ.AcquirePortrait and a texture's SetTexture
--                             while FDJ.SetBossPortrait runs.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas

local function say(fmt, ...)
    if DEFAULT_CHAT_FRAME then
        DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffAzeroth Atlas:|r " .. fmt:format(...))
    end
end

-- A plain copy: tables, strings, numbers, booleans. Functions and frames
-- are left out; a table met twice is copied once.
local function copy(v, seen)
    local tv = type(v)
    if tv == "string" or tv == "number" or tv == "boolean" then return v end
    if tv ~= "table" then return nil end
    seen = seen or {}
    if seen[v] then return seen[v] end
    if v.GetObjectType then return nil end      -- a frame / texture
    local out = {}
    seen[v] = out
    for k, x in pairs(v) do
        local tk = type(k)
        if tk == "string" or tk == "number" then
            local c = copy(x, seen)
            if c ~= nil then out[k] = c end
        end
    end
    return out
end

-- FDJ's text for a key ("MAP_SHARK_EXIT"), with the level number filled in.
local function text(fdj, key, ...)
    if not key then return nil end
    local L = fdj.L
    if type(L) == "function" then
        local ok, s = pcall(L, key, ...)
        if ok and type(s) == "string" and s ~= key then return s end
    elseif type(L) == "table" and type(L[key]) == "string" then
        local ok, s = pcall(string.format, L[key], ...)
        return ok and s or L[key]
    end
    return nil
end

-- What FDJ.SetBossPortrait would draw for a boss: { d = displayID } or
-- { f = file }, or nil.
local function portraitOf(fdj, dungeon, rec)
    if type(fdj.SetBossPortrait) ~= "function" or type(rec) ~= "table" then return nil end
    local got
    local fake = {}
    function fake.SetTexture(_, file)
        if file ~= nil and not got then got = { f = file } end
    end
    function fake.SetTexCoord() end
    function fake.SetAlpha() end
    function fake.Show() end
    function fake.Hide() end
    function fake.IsShown() return true end
    function fake.IsVisible() return true end
    local acquire = fdj.AcquirePortrait
    fdj.AcquirePortrait = function(_, displayID)
        if type(displayID) == "number" and displayID > 0 then
            if not got then got = { d = displayID } end
            return true
        end
        return false
    end
    pcall(fdj.SetBossPortrait, fake, dungeon, rec)
    fdj.AcquirePortrait = acquire
    return got
end

local function snapshot()
    local fdj = _G.FDJ or _G.ForeverDungeonJournal_NS
    if type(fdj) ~= "table" or type(fdj.DUNGEON_MAPS) ~= "table" then
        say("the Dungeon Journal (ForeverDungeonJournal) has to be enabled for this.")
        return
    end
    local snap = {
        made = date and date("%Y-%m-%d %H:%M") or "?",
        DUNGEON_MAPS = copy(fdj.DUNGEON_MAPS),
        INSTANCE_ID_TO_DUNGEON = copy(fdj.INSTANCE_ID_TO_DUNGEON),
        MAP_QUEST_PINS = copy(fdj.MAP_QUEST_PINS),
        DB = {},
    }
    local nMaps, nBosses, nPortraits = 0, 0, 0

    -- Level transitions: their text now, so the snapshot needs no FDJ.L.
    for name, data in pairs(snap.DUNGEON_MAPS or {}) do
        nMaps = nMaps + 1
        for _, tr in ipairs(type(data.transitions) == "table" and data.transitions or {}) do
            tr.label = text(fdj, tr.labelKey, tr.to)
            tr.tip = text(fdj, tr.tipKey, tr.to)
        end
        -- The map's own boss rows: their portrait too (used when the
        -- journal has no record of that name).
        local live = fdj.DUNGEON_MAPS[name]
        for i, b in ipairs(type(data.bosses) == "table" and data.bosses or {}) do
            local p = portraitOf(fdj, name, live and live.bosses and live.bosses[i])
            if p then b.portrait = p; nPortraits = nPortraits + 1 end
        end
    end

    -- Journal records: bosses (no loot) and quest text.
    for name, d in pairs(type(fdj.DB) == "table" and fdj.DB or {}) do
        if type(d) == "table" then
            local out = { bosses = {}, quests = {} }
            for _, b in ipairs(type(d.bosses) == "table" and d.bosses or {}) do
                if type(b) == "table" then
                    local rec = {}
                    for k, v in pairs(b) do
                        local tv = type(v)
                        if tv == "string" or tv == "number" or tv == "boolean" then rec[k] = v end
                    end
                    if type(b.aliases) == "table" then rec.aliases = copy(b.aliases) end
                    rec.portrait = portraitOf(fdj, name, b)
                    if rec.portrait then nPortraits = nPortraits + 1 end
                    out.bosses[#out.bosses + 1] = rec
                    nBosses = nBosses + 1
                end
            end
            for _, q in ipairs(type(d.quests) == "table" and d.quests or {}) do
                if type(q) == "table" and q.id then
                    out.quests[#out.quests + 1] = { id = q.id, objective = type(q.objective) == "string" and q.objective or nil }
                end
            end
            snap.DB[name] = out
        end
    end

    AzerothAtlas.db.global.FDJSnapshot = snap
    say("Dungeon Journal snapshot: %d dungeon maps, %d bosses, %d portraits. Now /reload so it's saved to disk.",
        nMaps, nBosses, nPortraits)
end

AzerothAtlas.Core.SlashCommands:Register("fdjsnapshot", snapshot,
    "copy what we use from the Dungeon Journal into a snapshot (maintenance)")
