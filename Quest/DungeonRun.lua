-- Azeroth Atlas | Quest / DungeonRun
-- 2026-11-28 (user: "once we enter the dungeon and make our first kill want
-- to start a dungeon tracker just like dungeon journal does where it tracks
-- what bosses are up ... we want to track the gold and xp and time ... show
-- the loots on bosses ... and after they are defeated we want a hover to
-- show what actually dropped and who won it. if it was need or greed").
--
-- Records each dungeon run of this character. Our own code; the approach is
-- the one Forever Dungeon Journal's Run Log showed works on this client:
-- WoW Forever closes COMBAT_LOG_EVENT_* to addons, and much of what the
-- client hands over inside a dungeon is a secret value (issecretvalue) -
-- every value is checked before it's used. Kills come from:
--   ENCOUNTER_END          a boss fight won, by encounter id (best: any language)
--   PARTY_KILL / UNIT_DIED a death, by GUID (when the GUID can be read)
--   the XP and death chat  "X dies, you gain N experience." / "X dies."
--   a boss's corpse        on the target or a nameplate
--   a boss's own loot      an item only that boss drops, rolled on or looted
--   the group              another Azeroth Atlas in the group saw it (K message)
-- One death told by several of these within a few seconds is counted once.
--
-- A run is one copy of the dungeon (the zone part of the creatures' GUIDs).
-- It starts with the first kill inside. Going back in within 90 minutes (20
-- once the last boss is dead) carries on the same run - corpse runs and
-- vendor trips; "<dungeon> has been reset." or a new copy starts a new one.
--
-- Saved per character in Quest.DungeonRuns = { runs = { newest last }, nextId }.
-- A run: { id, inst, entry (activity id), name, zone, entered, start, last,
--   finish, kills = { {t, n = npc, m = name, b = boss, r = rare, x = xp} },
--   bosses = { [boss name] = time }, xp, qxp, money, deaths, trash,
--   drops = { {id, link, b = boss, w = winner, c = choice, n = roll,
--   rolls = { {name, k, n} }, t} }, outside = { {from, to} } }

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Run = {}
Q.DungeonRun = Run

local MAX_RUNS = 100
local RESUME_OPEN = 90 * 60
local RESUME_DONE = 20 * 60
local MERGE_WINDOW = 3
local XP_WINDOW = 4
local ROLL_BOSS_WINDOW = 180
local PREFIX = "AzerothAtlas1"
local EMPTY = {}

local function plain(v)
    if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
    return v
end
Run.Plain = plain

local function now() return (GetServerTime and GetServerTime()) or time() end
local function clock() return GetTime and GetTime() or 0 end

local function say(fmt, ...)
    if Q.Core and Q.Core.Say then Q.Core.Say(fmt, ...) end
end

local function store()
    local s = Q.Core:Char("DungeonRuns")
    s.runs = s.runs or {}
    s.nextId = s.nextId or 1
    return s
end

function Run:Runs() return store().runs end

local function changed()
    Run.Serial = (Run.Serial or 0) + 1
    EventBus:Fire("DUNGEON_RUN_CHANGED")
end

-- Creature-0-server-map-zoneUID-npcID-spawnUID: npc, "server:zone", spawn key.
local function parseGUID(guid)
    guid = plain(guid)
    if type(guid) ~= "string" then return nil end
    local kind, _, server, _, zone, npc, spawn = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    npc = tonumber(npc)
    if not npc then return nil end
    return npc, tostring(server) .. ":" .. tostring(zone), npc .. ":" .. tostring(spawn)
end
Run.ParseGUID = parseGUID

local function itemIdOf(link)
    return type(link) == "string" and tonumber(link:match("item:(%d+)")) or nil
end
Run.ItemIdOf = itemIdOf

local function lower(s)
    s = plain(s)
    return type(s) == "string" and s ~= "" and (s:lower():gsub("\226\128\153", "'")) or nil
end

---------------------------------------------------------------------------------------
-- Chat patterns, from the game's own format strings (so any language works)
---------------------------------------------------------------------------------------

-- openEnd: anything may follow (the XP line in a group ends "(+N exp group
-- bonus)").
local function makePattern(fmt, openEnd)
    if type(fmt) ~= "string" or fmt == "" then return nil end
    local out, order, i, auto = {}, {}, 1, 0
    while i <= #fmt do
        local c = fmt:sub(i, i)
        if c == "%" then
            local pos, conv = fmt:match("^%%(%d)%$([sd])", i)
            local skip = 4
            if not conv then conv = fmt:match("^%%([sd])", i); skip = 2 end
            if conv then
                auto = auto + 1
                order[#order + 1] = tonumber(pos) or auto
                out[#out + 1] = conv == "d" and "([%d%.,]+)" or "(.-)"
                i = i + skip
            else
                out[#out + 1] = "%%"
                i = i + ((fmt:sub(i + 1, i + 1) == "%") and 2 or 1)
            end
        elseif c:find("[%(%)%.%+%-%*%?%[%]%^%$]") then
            out[#out + 1] = "%" .. c
            i = i + 1
        else
            out[#out + 1] = c
            i = i + 1
        end
    end
    return { pattern = "^" .. table.concat(out) .. (openEnd and "" or "$"), order = order }
end
Run.MakePattern = makePattern

local function match(p, text)
    if not p or type(text) ~= "string" then return nil end
    local caps = { text:match(p.pattern) }
    if #caps == 0 then return nil end
    local args = {}
    for k, argIndex in ipairs(p.order) do args[argIndex] = caps[k] end
    return args
end

local function number(s)
    if type(s) ~= "string" then return tonumber(s) end
    return tonumber((s:gsub("[^%d]", "")))
end

local patterns
-- (Tests: the game's strings set after the patterns were first built.)
function Run.ResetPatterns() patterns = nil end

local function P()
    if patterns then return patterns end
    local G = _G
    patterns = {
        -- 2026-11-29 (user: "we killed hukku one of the 6 sub bosses and its
        -- not tracking", Trash 0): in a group the line goes on "(+N exp group
        -- bonus)" and never matched - no kill was named, so only bosses the
        -- game reports a fight for (ENCOUNTER_END) counted.
        xp = makePattern(G.COMBATLOG_XPGAIN_FIRSTPERSON, true),
        dies = makePattern(G.UNITDIESOTHER),
        slain = makePattern(G.SELFKILLOTHER),
        youWon = makePattern(G.LOOT_ROLL_YOU_WON),
        won = makePattern(G.LOOT_ROLL_WON),
        allPassed = makePattern(G.LOOT_ROLL_ALL_PASSED),
        needSelf = makePattern(G.LOOT_ROLL_NEED_SELF),
        greedSelf = makePattern(G.LOOT_ROLL_GREED_SELF),
        passSelf = makePattern(G.LOOT_ROLL_PASSED_SELF),
        deSelf = makePattern(G.LOOT_ROLL_DISENCHANT_SELF),
        need = makePattern(G.LOOT_ROLL_NEED),
        greed = makePattern(G.LOOT_ROLL_GREED),
        pass = makePattern(G.LOOT_ROLL_PASSED),
        de = makePattern(G.LOOT_ROLL_DISENCHANT),
        rolledNeed = makePattern(G.LOOT_ROLL_ROLLED_NEED),
        rolledNeedBonus = makePattern(G.LOOT_ROLL_ROLLED_NEED_ROLE_BONUS),
        rolledGreed = makePattern(G.LOOT_ROLL_ROLLED_GREED),
        rolledDE = makePattern(G.LOOT_ROLL_ROLLED_DE),
        lootSelfMulti = makePattern(G.LOOT_ITEM_SELF_MULTIPLE),
        lootSelf = makePattern(G.LOOT_ITEM_SELF),
        lootMulti = makePattern(G.LOOT_ITEM_MULTIPLE),
        loot = makePattern(G.LOOT_ITEM),
        reset = makePattern(G.INSTANCE_RESET_SUCCESS),
    }
    return patterns
end

---------------------------------------------------------------------------------------
-- Where we are
---------------------------------------------------------------------------------------

local inside, insideInst = false, nil
local current                  -- the run being recorded
local recent = {}              -- kills of the last seconds: { clock, kill, key, src }
local killedGUID = {}          -- [spawn key] = true, this session
local pendingXP = {}           -- XP gains waiting for their kill: { clock, amount }
local lastXP, lastXPMax, lastLevel
local lastMoney, atMerchant = nil, false
local rollLinks = {}           -- [rollID] = link
local choices = {}             -- [itemID] = { [lower name] = "need"/"greed"/"pass"/"de" }
local rollNums = {}            -- [itemID] = { [lower name] = n }
local rollNames = {}           -- [itemID] = { [lower name] = name as written }

local function entryFor(run)
    return run and Q.DungeonIndex and Q.DungeonIndex:Get(run.entry) or nil
end
Run.EntryFor = entryFor

function Run:Current() return current end
function Run:IsInside() return inside end
-- The instance (map) id you're in, or nil.
function Run:Instance() return inside and insideInst or nil end

-- The wing the current run of an instance settled on (activity id), or nil.
function Run:Wing(inst)
    if current and current.inst == inst and current.wingSure then return current.entry end
    return nil
end

local function playerInstance()
    if not IsInInstance then return nil end
    local isIn, kind = IsInInstance()
    if not plain(isIn) or (kind ~= "party" and kind ~= "raid") then return nil end
    local inst = GetInstanceInfo and tonumber(plain((select(8, GetInstanceInfo()))))
    return inst
end

local function lastOpenRun(inst)
    local runs = store().runs
    for i = #runs, 1, -1 do
        local r = runs[i]
        if r.inst == inst and not r.closed then return r end
    end
    return nil
end

-- A run still open but too old to carry on: closed.
local function closeStale()
    local t = now()
    for _, r in ipairs(store().runs) do
        if not r.closed then
            local limit = r.finish and RESUME_DONE or RESUME_OPEN
            local lastSeen = r.left or r.last or r.start or 0
            if t - lastSeen > limit and not (inside and r == current) then r.closed = true end
        end
    end
end

local function trim()
    local runs = store().runs
    while #runs > MAX_RUNS do table.remove(runs, 1) end
end

local function newRun(inst, zone)
    local s = store()
    local e = Q.DungeonIndex and Q.DungeonIndex:ForInstance()
    local run = {
        id = s.nextId, inst = inst, entry = e and e.id, name = e and e.name or (GetInstanceInfo and plain(GetInstanceInfo())) or "?",
        zone = zone, entered = Run.enteredAt or now(), start = now(),
        kills = {}, bosses = {}, xp = 0, qxp = 0, money = 0, deaths = 0, trash = 0, drops = {}, outside = {},
    }
    s.nextId = s.nextId + 1
    table.insert(s.runs, run)
    trim()
    return run
end

-- The run a kill belongs to, started on the first one.
local function ensureRun(zone)
    if not inside then return nil end
    if current and zone and current.zone and current.zone ~= zone then
        -- Another copy of the dungeon: the old run is over.
        current.closed = true
        current = nil
    end
    if not current then
        current = newRun(insideInst, zone)
        changed()
    elseif zone and not current.zone then
        current.zone = zone
    end
    return current
end

local function enter(inst)
    inside, insideInst = true, inst
    Run.enteredAt = now()
    closeStale()
    local r = lastOpenRun(inst)
    -- 2026-11-29: a run you finished (its last boss down) and walked out of
    -- is over - going in again is a new one (as Forever Dungeon Journal).
    if r and r.finish and r.left then
        r.closed = true
        r = nil
    end
    if r then
        -- Back in: the time outside is logged.
        if r.left then
            r.outside = r.outside or {}
            table.insert(r.outside, { r.left, now() })
            r.left = nil
        end
        current = r
    else
        current = nil
    end
    lastMoney = GetMoney and plain(GetMoney()) or nil
    changed()
end

-- 2026-11-29 (user: "add a reset button" on the Dungeon Run window): the
-- run so far is closed (kept in the journal's Runs tab as it is) and the
-- next kill starts a new one - after an instance reset, a wipe you'd
-- rather not count, a new group.
function Run:ResetCurrent()
    if current then
        current.closed = true
        current = nil
    end
    for k in pairs(killedGUID) do killedGUID[k] = nil end
    for i = #recent, 1, -1 do recent[i] = nil end
    lastMoney = GetMoney and plain(GetMoney()) or nil
    changed()
end

local function leave()
    if current then current.left = now() end
    inside, insideInst = false, nil
    current = nil
    changed()
end

function Run:CheckZone()
    local inst = playerInstance()
    if inst and (not inside or inst ~= insideInst) then
        if inside then leave() end
        enter(inst)
    elseif not inst and inside then
        leave()
    end
end

---------------------------------------------------------------------------------------
-- Kills
---------------------------------------------------------------------------------------

-- The boss record a kill stands for in this run's dungeon (any wing of it).
local function bossOf(run, npc, name)
    local Index = Q.DungeonIndex
    if not Index then return nil end
    local e = entryFor(run)
    local b = e and Index:BossFor(e, npc, name)
    if b then return b, e end
    Index:List()
    for _, w in ipairs((Index.byInst and Index.byInst[run.inst]) or EMPTY) do
        b = Index:BossFor(w, npc, name)
        if b then return b, w end
    end
    -- 2026-11-28: a rare the game called rare that our lists didn't have
    -- (DungeonRares.lua learns them): a rare kill, not trash.
    local Rares = Q.DungeonRares
    local lr = Rares and Rares:LearnedRecord(run.inst, npc, name)
    if lr then return lr, e end
    return nil
end

-- The bosses this run needs, in order (rares and optional ones apart).
function Run:BossList(run)
    local e = entryFor(run or current)
    return e and Q.DungeonIndex:Bosses(e) or EMPTY
end

local function isFinal(run, b)
    local list = Run:BossList(run)
    for i = #list, 1, -1 do
        local x = list[i]
        if not x.rare and not x.optional then return x == b end
    end
    return false
end

local function allBossesDown(run)
    local any = false
    for _, b in ipairs(Run:BossList(run)) do
        if not b.rare and not b.optional then
            any = true
            if not run.bosses[b.name] then return false end
        end
    end
    return any
end

local function summary(run)
    local secs = (run.finish or run.last or now()) - (run.start or now())
    return ("%s done in %s - %d deaths - %d trash - %s XP - %s"):format(
        run.name or "Dungeon", Run.FormatTime(secs), run.deaths or 0, run.trash or 0,
        BreakUpLargeNumbers and BreakUpLargeNumbers(run.xp or 0) or tostring(run.xp or 0),
        Run.FormatMoney(run.money or 0))
end

local function markBoss(run, b, e, t, how)
    if not b or run.bosses[b.name] then return false end
    run.bosses[b.name] = t or now()
    -- A dungeon with wings: the boss tells which one this is.
    if e and e.id ~= run.entry and e.inst == run.inst then
        run.entry, run.name = e.id, e.name
    end
    if e then run.wingSure = true end
    if allBossesDown(run) and not run.finish then
        run.finish = t or now()
        if Q.Core:Opt("DungeonRunSummary") ~= false then say("%s", summary(run)) end
    end
    if how ~= "group" then Run:SendKill(run, b) end
    return true
end

local function takeXP(kill)
    local c = clock()
    for i = #pendingXP, 1, -1 do
        local p = pendingXP[i]
        if c - p.clock <= XP_WINDOW then
            kill.x = (kill.x or 0) + p.amount
            table.remove(pendingXP, i)
            return
        end
    end
end

-- One death, from any source. how: "boss" | "guid" | "party" (hidden) | "xp" | "chat" | "corpse" | "loot" | "group".
-- Returns the kill record (new or merged).
function Run:AddKill(info, how)
    if not inside then return nil end
    local npc, zone, key = parseGUID(info.guid)
    local name = plain(info.name)
    if type(name) ~= "string" or name == "" then name = nil end
    if key and killedGUID[key] then return nil end
    local run
    if how == "corpse" or how == "loot" or how == "group" then
        -- Never starts a run: an old corpse on entry is no kill.
        run = current
        if not run then return nil end
    else
        run = ensureRun(zone)
    end
    if not run then return nil end
    local b, e = info.boss, info.entry
    if not b then b, e = bossOf(run, npc or info.npc, name) end
    -- A boss fight our lists don't know: still a boss, by the game's name.
    if not b and how == "boss" and name then b = { name = name } end
    local c = clock()

    -- The same death told again?
    for i = #recent, 1, -1 do
        local r = recent[i]
        if c - r.clock > MERGE_WINDOW then break end
        local k = r.kill
        local same = false
        if key and r.key then
            same = r.key == key
        elseif not r.src[how] then
            if b and k.b == b.name then same = true
            elseif name and k.m and lower(name) == lower(k.m) then same = true
            elseif not k.m and not k.b and name then same = true
            elseif not name and not b and key and not r.key then same = true
            -- 2026-11-29: a kill the game hid (PARTY_KILL inside a dungeon
            -- names no one) is the death another source just told of.
            elseif not name and not b and not key and how == "party" then same = true
            end
        end
        if same then
            r.src[how] = true
            if key and not r.key then r.key = key; killedGUID[key] = true end
            k.n = k.n or npc or info.npc
            k.m = k.m or name
            if b and not k.b then
                k.b = b.name
                k.r = b.rare or nil
                if k.wasTrash then run.trash = math.max(0, (run.trash or 0) - 1); k.wasTrash = nil end
                markBoss(run, b, e, k.t, how)
            end
            if info.xp and not k.x then k.x = info.xp end
            changed()
            return k
        end
    end

    if b and run.bosses[b.name] and how ~= "boss" then
        -- Its loot or corpse after it was already counted.
        return nil
    end
    local kill = { t = now(), n = npc or info.npc, m = name }
    if b then
        kill.b, kill.r = b.name, b.rare or nil
        markBoss(run, b, e, kill.t, how)
    else
        run.trash = (run.trash or 0) + 1
        kill.wasTrash = true
    end
    if info.xp then kill.x = info.xp else takeXP(kill) end
    if key then killedGUID[key] = true end
    table.insert(run.kills, kill)
    run.last = kill.t
    table.insert(recent, { clock = c, kill = kill, key = key, src = { [how] = true } })
    while #recent > 40 do table.remove(recent, 1) end
    changed()
    return kill
end

-- Is this boss down in the run on show (the current one, else the last run
-- of the dungeon you're looking at while it's still open)? time or nil.
function Run:BossDown(inst, bossName)
    local run = current
    if not run or (inst and run.inst ~= inst) then
        run = inst and lastOpenRun(inst) or nil
    end
    return run and run.bosses and run.bosses[bossName] or nil, run
end

-- The same for a boss known by several names (the map's pins use Leatrix's
-- or the journal's name): time or nil, and the run.
function Run:BossDownByNames(inst, names, name)
    local run = current
    if not run or (inst and run.inst ~= inst) then run = inst and lastOpenRun(inst) or nil end
    if not run or not next(run.bosses or EMPTY) then return nil end
    local want = {}
    if name then want[lower(name) or ""] = true end
    for _, n in ipairs(names or EMPTY) do want[lower(n) or ""] = true end
    for killed, t in pairs(run.bosses) do
        if want[lower(killed) or ""] then return t, run end
        local b = bossOf(run, nil, killed)
        for _, a in ipairs((b and b.aliases) or EMPTY) do
            if want[lower(a) or ""] then return t, run end
        end
    end
    -- 2026-11-29: a group (the Altar Bosses) is down when all of it is.
    local down, total, last = Run:ChildrenDown(run, name)
    if total > 0 and #down == total then return last, run end
    return nil
end

-- A group boss's members killed in a run: { names }, how many it has, and
-- the last kill's time. total 0: not a group.
function Run:ChildrenDown(run, groupName)
    local Index = Q.DungeonIndex
    local e = entryFor(run)
    local g = e and Index and groupName and Index:BossFor(e, nil, groupName)
    local kids = g and Index:Children(e, g) or EMPTY
    local down, last = {}, nil
    for _, c in ipairs(kids) do
        local t = run and run.bosses and run.bosses[c.name]
        if t then
            down[#down + 1] = c.name
            if not last or t > last then last = t end
        end
    end
    return down, #kids, last
end

-- The kill record of a boss in a run, for its drops.
function Run:KillOf(run, bossName)
    for _, k in ipairs((run and run.kills) or EMPTY) do
        if k.b == bossName then return k end
    end
    return nil
end

function Run:DropsOf(run, bossName)
    local list = {}
    for _, d in ipairs((run and run.drops) or EMPTY) do
        if d.b == bossName then list[#list + 1] = d end
    end
    return list
end

---------------------------------------------------------------------------------------
-- XP, money, deaths
---------------------------------------------------------------------------------------

local function readXP()
    local xp, max, level = plain(UnitXP and UnitXP("player")), plain(UnitXPMax and UnitXPMax("player")),
        plain(UnitLevel and UnitLevel("player"))
    if type(xp) ~= "number" or type(max) ~= "number" or type(level) ~= "number" then return nil end
    return xp, max, level
end

-- The XP gained since the last look (over a level-up too).
function Run:XPDelta(xp, max, level)
    if not lastXP then
        lastXP, lastXPMax, lastLevel = xp, max, level
        return 0
    end
    local gain
    if level > lastLevel then
        gain = (lastXPMax - lastXP) + xp
    else
        gain = xp - lastXP
    end
    lastXP, lastXPMax, lastLevel = xp, max, level
    return gain > 0 and gain or 0
end

function Run:OnXP()
    local xp, max, level = readXP()
    if not xp then return end
    local gain = self:XPDelta(xp, max, level)
    if gain <= 0 or not inside then return end
    local run = current
    if self.questXPAt and clock() - self.questXPAt < 2 then
        if run then run.qxp = (run.qxp or 0) + gain; changed() end
        self.questXPAt = nil
        return
    end
    run = run or ensureRun(nil)
    if not run then return end
    run.xp = (run.xp or 0) + gain
    -- Give it to the kill it came with (or the next one, a moment later).
    local c = clock()
    local r = recent[#recent]
    if r and c - r.clock <= XP_WINDOW and not r.kill.x then
        r.kill.x = gain
    else
        table.insert(pendingXP, { clock = c, amount = gain })
        while #pendingXP > 10 do table.remove(pendingXP, 1) end
    end
    changed()
end

-- 2026-11-29 (user: the gold "not matching ... what dungeon journal
-- shows"): any coin gained inside counts - looted, a share of the group's,
-- a quest's - except selling at a vendor. It waited for the money chat line
-- before, which this client can send after the coin arrives: none counted.
function Run:OnMoney()
    local m = GetMoney and plain(GetMoney())
    if type(m) ~= "number" then return end
    local before = lastMoney
    lastMoney = m
    if not inside or not before or atMerchant then return end
    local gain = m - before
    if gain > 0 then
        local run = current
        if run then
            run.money = (run.money or 0) + gain
            changed()
        end
    end
end

---------------------------------------------------------------------------------------
-- Loot and rolls
---------------------------------------------------------------------------------------

local function playerName()
    local n = plain(UnitName and UnitName("player"))
    return type(n) == "string" and n or (_G.YOU or "You")
end

Run.PlayerName = playerName

local function isMe(name)
    name = lower(name)
    if not name then return false end
    local me = lower(playerName())
    if name == me or name == lower(_G.YOU or "You") then return true end
    return name:sub(1, #me + 1) == me .. "-"
end
Run.IsMe = isMe

local function setChoice(link, name, kind)
    local id = itemIdOf(link)
    if not id or type(name) ~= "string" then return end
    if isMe(name) then name = playerName() end
    choices[id] = choices[id] or {}
    choices[id][lower(name)] = kind
end

local function setRoll(link, name, n)
    local id = itemIdOf(link)
    n = tonumber(n)
    if not id or not n or type(name) ~= "string" then return end
    if isMe(name) then name = playerName() end
    rollNums[id] = rollNums[id] or {}
    rollNames[id] = rollNames[id] or {}
    rollNums[id][lower(name)] = n
    rollNames[id][lower(name)] = name
end

-- Everyone's rolls on an item, Need before Greed, then the higher number.
local function rollList(id)
    local vals = rollNums[id]
    if not vals then return nil end
    local list = {}
    for low, n in pairs(vals) do
        list[#list + 1] = { name = rollNames[id][low] or low, k = choices[id] and choices[id][low] or nil, n = n }
    end
    local rank = { need = 3, greed = 2, de = 1 }
    table.sort(list, function(a, b)
        local ra, rb = rank[a.k] or 0, rank[b.k] or 0
        if ra ~= rb then return ra > rb end
        return a.n > b.n
    end)
    return list
end

-- The boss an item came from: its source npc, else the only boss that
-- drops it, else (a good item, rolled on) the last boss killed lately.
local function bossForItem(run, id, sourceNpc, rolled)
    if sourceNpc then
        local b = bossOf(run, sourceNpc, nil)
        if b then return b, "source" end
        return nil, "trash"
    end
    local Index = Q.DungeonIndex
    local e = entryFor(run)
    local only = e and Index and Index:OnlyDropper(e, id)
    if not only and Index then
        for _, w in ipairs((Index.byInst and Index.byInst[run.inst]) or EMPTY) do
            only = only or Index:OnlyDropper(w, id)
        end
    end
    if only then return only, "only" end
    if rolled then
        for i = #run.kills, 1, -1 do
            local k = run.kills[i]
            if k.b then
                if now() - (k.t or 0) <= ROLL_BOSS_WINDOW then return bossOf(run, k.n, k.b), "recent" end
                break
            end
        end
    end
    return nil
end

-- A drop seen (loot window, roll, chat), with what's known about it so far.
function Run:AddDrop(link, opts)
    local run = current
    local id = itemIdOf(link)
    if not run or not id then return nil end
    opts = opts or {}
    local d
    for i = #run.drops, 1, -1 do
        local x = run.drops[i]
        if x.id == id and (not x.w or not opts.winner or x.w == opts.winner) and now() - (x.t or 0) < 900 then
            d = x
            break
        end
    end
    if not d then
        local b, why = bossForItem(run, id, opts.npc, opts.rolled)
        -- Trash loot only when it was rolled on or is good: no grey vendor junk.
        if not b and not opts.rolled and not opts.npcIsBoss then
            local q = (C_Item and C_Item.GetItemQualityByID and plain(C_Item.GetItemQualityByID(id))) or nil
            if not q or q < 3 then return nil end
        end
        d = { id = id, link = link, t = now(), b = b and b.name or nil }
        table.insert(run.drops, d)
        -- An item only that boss drops: it's dead, whatever else was missed.
        if b and why == "only" and not run.bosses[b.name] then
            self:AddKill({ boss = b, name = b.name, npc = b.npc }, "loot")
        end
    end
    if opts.winner and not d.w then
        d.w = isMe(opts.winner) and playerName() or opts.winner
    end
    if d.w then
        local low = lower(d.w)
        d.c = d.c or (choices[id] and choices[id][low]) or opts.choice
        d.n = d.n or (rollNums[id] and rollNums[id][low])
    end
    d.rolls = rollList(id) or d.rolls
    changed()
    return d
end

function Run:OnLootWindow()
    if not inside or not current or not GetNumLootItems then return end
    local ok, n = pcall(GetNumLootItems)
    n = ok and plain(n)
    if type(n) ~= "number" then return end
    for slot = 1, n do
        local okL, link = pcall(GetLootSlotLink, slot)
        link = okL and plain(link)
        if type(link) == "string" then
            local npc
            if GetLootSourceInfo then
                local okS, guid = pcall(GetLootSourceInfo, slot)
                npc = parseGUID(okS and guid or nil)
            end
            local b = npc and bossOf(current, npc, nil)
            self:AddDrop(link, { npc = npc, npcIsBoss = b ~= nil })
        end
    end
end

function Run:OnStartRoll(rollID)
    local ok, link = pcall(GetLootRollItemLink, rollID)
    link = ok and plain(link)
    if type(link) ~= "string" then return end
    rollLinks[rollID] = link
    self:AddDrop(link, { rolled = true })
end

function Run:OnLootChat(text)
    text = plain(text)
    if type(text) ~= "string" or not inside then return end
    local p = P()
    local a = match(p.youWon, text)
    if a then return self:AddDrop(a[1], { winner = playerName(), rolled = true }) end
    a = match(p.won, text)
    if a then return self:AddDrop(a[2], { winner = a[1], rolled = true }) end
    a = match(p.allPassed, text)
    if a then
        local d = self:AddDrop(a[1], { rolled = true })
        if d then d.c = "passed"; d.w = d.w or false end
        return
    end
    a = match(p.needSelf, text)
    if a then return setChoice(a[1], playerName(), "need") end
    a = match(p.greedSelf, text)
    if a then return setChoice(a[1], playerName(), "greed") end
    a = match(p.deSelf, text)
    if a then return setChoice(a[1], playerName(), "de") end
    a = match(p.passSelf, text)
    if a then return setChoice(a[1], playerName(), "pass") end
    a = match(p.need, text)
    if a then return setChoice(a[2], a[1], "need") end
    a = match(p.greed, text)
    if a then return setChoice(a[2], a[1], "greed") end
    a = match(p.de, text)
    if a then return setChoice(a[2], a[1], "de") end
    a = match(p.pass, text)
    if a then return setChoice(a[2], a[1], "pass") end
    local kind
    a = match(p.rolledNeedBonus, text) or match(p.rolledNeed, text)
    if a then kind = "need" else
        a = match(p.rolledGreed, text)
        if a then kind = "greed" else
            a = match(p.rolledDE, text)
            if a then kind = "de" end
        end
    end
    if a then
        setChoice(a[2], a[3], kind)
        setRoll(a[2], a[3], number(a[1]))
        local id = itemIdOf(a[2])
        for _, d in ipairs((current and current.drops) or EMPTY) do
            if d.id == id then
                d.rolls = rollList(id)
                if d.w and not d.n then d.n = rollNums[id] and rollNums[id][lower(d.w)] end
            end
        end
        changed()
        return
    end
    -- Who received it: free-for-all and master loot have no roll.
    a = match(p.lootSelfMulti, text) or match(p.lootSelf, text)
    if a then
        -- 2026-11-29 (user: "add loot value, separate it from gold"): every
        -- item you receive, for what it sells for (Run:LootValue).
        local id = itemIdOf(a[1])
        if current and id then
            current.looted = current.looted or {}
            table.insert(current.looted, { id = id, n = number(a[2]) or 1 })
            changed()
        end
        local d = self:AddDrop(a[1], { winner = playerName() })
        if d and not d.c then d.c = "looted" end
        return
    end
    a = match(p.lootMulti, text) or match(p.loot, text)
    if a then
        local d = self:AddDrop(a[2], { winner = a[1] })
        if d and not d.c then d.c = "looted" end
    end
end

---------------------------------------------------------------------------------------
-- Kill sources
---------------------------------------------------------------------------------------

function Run:OnEncounterEnd(encounterID, name, success)
    if plain(success) ~= 1 or not inside then return end
    encounterID = tonumber(plain(encounterID))
    local e, b
    if encounterID and Q.DungeonIndex then e, b = Q.DungeonIndex:BossForEncounter(encounterID) end
    self:AddKill({ boss = b, entry = e, name = b and b.name or plain(name), encounter = encounterID }, "boss")
end

function Run:OnChat(text)
    text = plain(text)
    if type(text) ~= "string" or not inside then return end
    local p = P()
    local a = match(p.xp, text)
    -- The XP line and the death line are two events about one death: two
    -- sources, so they merge.
    if a then return self:AddKill({ name = a[1], xp = number(a[2]) }, "xp") end
    a = match(p.dies, text) or match(p.slain, text)
    if a then return self:AddKill({ name = a[1] }, "chat") end
end

-- A kill whose victim the game hides. Not a run's first kill when it's a
-- critter on your target (FDJ's check too).
function Run:OnHiddenKill()
    if not inside then return end
    if not current and UnitExists and plain(UnitExists("target")) and plain(UnitIsDead and UnitIsDead("target"))
            and plain(UnitCreatureType and UnitCreatureType("target")) == "Critter" then
        return
    end
    return self:AddKill({}, "party")
end

-- A dead boss on the target or a nameplate that we never counted.
-- 2026-11-29 (user: "live dungeon tracker does not reset on its own after
-- leaving a dungeon and coming back to a fresh one, still showing old run
-- with timer running"): a living creature tells which copy of the dungeon
-- this is (the zone part of its GUID - Forever Dungeon Journal reads it the
-- same way). Kills inside hide their GUIDs, so the run never learned its
-- copy and a fresh one looked like the old. Now the target, the mouseover
-- and nameplates teach it; another copy - or a boss of this run standing
-- alive again - is a new run, from the next kill.
function Run:NewCopy(why)
    if not current then return end
    local name = current.name or "dungeon"
    current.closed = true
    current = nil
    recent = {}
    say("A fresh %s - a new run starts with the next kill.", name)
    changed()
end

function Run:NoteUnit(unit)
    if not inside then return end
    local guid = UnitGUID and plain(UnitGUID(unit))
    local npc, zone = parseGUID(guid)
    if not npc then return end
    local dead = UnitIsDead and plain(UnitIsDead(unit))
    if not dead then
        if not current or (UnitPlayerControlled and plain(UnitPlayerControlled(unit))) then return end
        if zone and current.zone and zone ~= current.zone then return self:NewCopy("copy") end
        if zone and not current.zone then current.zone = zone; changed() end
        local b = bossOf(current, npc, nil)
        if b and not b.rare and current.bosses[b.name] and (now() - (current.bosses[b.name] or 0)) > 60 then
            return self:NewCopy("boss")
        end
        return
    end
    if not current or (current.zone and zone ~= current.zone) then return end
    local b = bossOf(current, npc, nil)
    if b and not current.bosses[b.name] then
        self:AddKill({ guid = guid, boss = b, name = b.name }, "corpse")
    end
end

---------------------------------------------------------------------------------------
-- The group (2026-11-28): boss kills shared, so a member who missed one
-- still sees it down. "K|inst|npc|boss name".
---------------------------------------------------------------------------------------

local function groupChannel()
    if LE_PARTY_CATEGORY_INSTANCE and IsInGroup and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
    if IsInRaid and IsInRaid() then return "RAID" end
    if IsInGroup and IsInGroup() then return "PARTY" end
    return nil
end

function Run:SendKill(run, b)
    if Q.Core:Opt("DungeonShareKills") == false then return end
    local channel = groupChannel()
    if not channel or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return end
    pcall(C_ChatInfo.SendAddonMessage, PREFIX, ("K|%d|%d|%s"):format(run.inst or 0, b.npc or 0, b.name), channel)
end

function Run:OnAddonMessage(prefix, msg, channel, sender)
    if prefix ~= PREFIX or not plain(msg) or not inside or not current then return end
    local kind, inst, npc, name = strsplit("|", msg)
    if kind ~= "K" or tonumber(inst) ~= current.inst then return end
    local s = plain(sender)
    if type(s) == "string" and isMe(s:match("^([^%-]+)")) then return end
    local b, e = bossOf(current, tonumber(npc), name)
    if b and not current.bosses[b.name] then
        self:AddKill({ boss = b, entry = e, name = b.name }, "group")
    end
end

---------------------------------------------------------------------------------------
-- Formatting
---------------------------------------------------------------------------------------

function Run.FormatTime(secs)
    secs = math.max(0, math.floor(secs or 0))
    local h, m, s = math.floor(secs / 3600), math.floor(secs / 60) % 60, secs % 60
    if h > 0 then return ("%d:%02d:%02d"):format(h, m, s) end
    return ("%d:%02d"):format(m, s)
end

-- What the items you received this run sell to a vendor for, in copper
-- (coin looted is run.money, apart). An item the client hasn't described
-- yet counts once it has.
local function sellPrice(id)
    local fn = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    if type(fn) ~= "function" then return nil end
    local ok, price = pcall(function() return select(11, fn(id)) end)
    price = ok and plain(price) or nil
    return type(price) == "number" and price or nil
end
function Run:LootValue(run)
    local total = 0
    for _, l in ipairs((run and run.looted) or EMPTY) do
        if not l.v then l.v = sellPrice(l.id) end
        total = total + (l.v or 0) * (l.n or 1)
    end
    return total
end

function Run.FormatMoney(copper)
    copper = math.floor(copper or 0)
    local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    if g > 0 then return ("%dg %ds %dc"):format(g, s, c) end
    if s > 0 then return ("%ds %dc"):format(s, c) end
    return ("%dc"):format(c)
end

-- Seconds since the run's first kill (to the last boss when done).
function Run:Elapsed(run)
    run = run or current
    if not run or not run.start then return 0 end
    local stop = run.finish or (inside and run == current and now()) or run.last or run.start
    local out = 0
    for _, span in ipairs(run.outside or EMPTY) do
        if span[2] and span[1] >= run.start then out = out + (span[2] - span[1]) end
    end
    return math.max(0, stop - run.start), out
end

function Run:Delete(run)
    local runs = store().runs
    for i, r in ipairs(runs) do
        if r == run then
            table.remove(runs, i)
            if current == r then current = nil end
            changed()
            return
        end
    end
end

-- 2026-11-29 (user: "add the ability to delete runs from the runs log"):
-- every run `drop(run)` says to drop (all of them, without one); how many.
function Run:DeleteWhere(drop)
    local runs = store().runs
    local n = 0
    for i = #runs, 1, -1 do
        local r = runs[i]
        if not drop or drop(r) then
            table.remove(runs, i)
            if current == r then current = nil end
            n = n + 1
        end
    end
    if n > 0 then changed() end
    return n
end

-- The game says the dungeon was reset: its runs are over.
function Run:OnSystem(text)
    text = plain(text)
    local a = match(P().reset, text)
    if not a then return end
    local name = lower(a[1])
    for _, r in ipairs(store().runs) do
        if not r.closed and lower(r.name) and name and (lower(r.name) == name or name:find(lower(r.name), 1, true)) then
            r.closed = true
        end
    end
    changed()
end

---------------------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------------------

local EVENTS = {
    "PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ENCOUNTER_END", "PARTY_KILL", "UNIT_DIED",
    "CHAT_MSG_COMBAT_XP_GAIN", "CHAT_MSG_COMBAT_HOSTILE_DEATH", "PLAYER_XP_UPDATE", "PLAYER_LEVEL_UP",
    "PLAYER_MONEY", "CHAT_MSG_MONEY", "PLAYER_DEAD", "LOOT_READY", "LOOT_OPENED", "START_LOOT_ROLL",
    "CHAT_MSG_LOOT", "CHAT_MSG_SYSTEM", "PLAYER_TARGET_CHANGED", "NAME_PLATE_UNIT_ADDED", "QUEST_TURNED_IN",
    "CHAT_MSG_ADDON", "MERCHANT_SHOW", "MERCHANT_CLOSED", "UPDATE_MOUSEOVER_UNIT",
}

function Run:OnEvent(event, ...)
    if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
        self:CheckZone()
        local xp, max, level = readXP()
        if xp and not lastXP then lastXP, lastXPMax, lastLevel = xp, max, level end
        if not lastMoney then lastMoney = GetMoney and plain(GetMoney()) or nil end
    elseif event == "ENCOUNTER_END" then
        local id, name, _, _, success = ...
        self:OnEncounterEnd(id, name, success)
    elseif event == "PARTY_KILL" then
        local _, guid = ...
        if plain(guid) then
            self:AddKill({ guid = guid }, "guid")
        else
            -- 2026-11-29 (user: "live dungeon tracker is not counting trash
            -- mobs"): inside a dungeon this client hides who died - the kill
            -- still counts (as Forever Dungeon Journal counts it), merged
            -- with the XP or death line for the same mob when one comes.
            self:OnHiddenKill()
        end
    elseif event == "UNIT_DIED" then
        local guid = ...
        if plain(guid) and parseGUID(guid) then self:AddKill({ guid = guid }, "guid") end
    elseif event == "CHAT_MSG_COMBAT_XP_GAIN" or event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
        self:OnChat(...)
    elseif event == "PLAYER_XP_UPDATE" or event == "PLAYER_LEVEL_UP" then
        self:OnXP()
    elseif event == "QUEST_TURNED_IN" then
        self.questXPAt = clock()
    elseif event == "CHAT_MSG_MONEY" then
        Q.Core:After(0.2, function() self:OnMoney() end)
    elseif event == "PLAYER_MONEY" then
        self:OnMoney()
    elseif event == "PLAYER_DEAD" then
        if inside and current then current.deaths = (current.deaths or 0) + 1; changed() end
    elseif event == "LOOT_READY" or event == "LOOT_OPENED" then
        self:OnLootWindow()
    elseif event == "START_LOOT_ROLL" then
        self:OnStartRoll(...)
    elseif event == "CHAT_MSG_LOOT" then
        self:OnLootChat(...)
    elseif event == "CHAT_MSG_SYSTEM" then
        self:OnSystem(...)
    elseif event == "PLAYER_TARGET_CHANGED" then
        self:NoteUnit("target")
    elseif event == "UPDATE_MOUSEOVER_UNIT" then
        self:NoteUnit("mouseover")
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        self:NoteUnit(...)
    elseif event == "CHAT_MSG_ADDON" then
        self:OnAddonMessage(...)
    elseif event == "MERCHANT_SHOW" or event == "MERCHANT_CLOSED" then
        atMerchant = event == "MERCHANT_SHOW"
        lastMoney = GetMoney and plain(GetMoney()) or lastMoney
    end
end

function Run:Start()
    if self.Frame then return end
    local frame = CreateFrame("Frame")
    self.Frame = frame
    for _, ev in ipairs(EVENTS) do Q.Core:SafeRegisterEvent(frame, ev) end
    frame:SetScript("OnEvent", function(_, event, ...)
        local ok, err = pcall(self.OnEvent, self, event, ...)
        if not ok and Q.Core.log then Q.Core.log:error("DungeonRun %s: %s", event, tostring(err)) end
    end)
    if hooksecurefunc and RollOnLoot then
        hooksecurefunc("RollOnLoot", function(rollID, rollType)
            local link = rollLinks[rollID]
            local kind = ({ [0] = "pass", [1] = "need", [2] = "greed", [3] = "de" })[rollType]
            if link and kind then pcall(setChoice, link, playerName(), kind) end
        end)
    end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX)
    end
    closeStale()
    self:CheckZone()
end
