-- Azeroth Atlas | Quest / DungeonPodium
-- 2026-11-28 (user: "i have this podium addon that gives awards at the end
-- of each dungeon run, on the run tab can we add support for this addon and
-- just log its awards to each run ... optional dependency so anyone with
-- this addon will get logs of all run awards not just the 5 you can save in
-- that addon").
--
-- Dalorrian's Podium keeps its last 5 end screens per character in
-- PodiumCharDB.history ({ kind = "pve", inst = "<mapID>:<difficulty>",
-- when = time(), title, sub, banner, slots / mentions / rest = { { name,
-- class, me, center, award = { id, name, desc }, stat } } }). It has no API,
-- so this reads that table: every few seconds, a screen that's new or was
-- resent is copied onto the run of ours it belongs to - same map, its time
-- inside the run (or just after) - as run.podium. Kept with the run, for as
-- long as the run is kept (100 runs). Without Podium: nothing happens.

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Podium = {}
Q.DungeonPodium = Podium

local EMPTY = {}
local AFTER = 45 * 60      -- a screen can come up to this long after the run's last kill

local function plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

function Podium:Available()
    return type(_G.PodiumCharDB) == "table"
end

local function copySlot(sl, center)
    if type(sl) ~= "table" or type(sl.award) ~= "table" then return nil end
    return {
        player = plain(sl.name) and tostring(sl.name) or "?",
        class = type(sl.class) == "string" and sl.class or nil,
        me = sl.me and true or nil,
        center = (center or sl.center) and true or nil,
        award = plain(sl.award.name) and tostring(sl.award.name) or "?",
        desc = type(sl.award.desc) == "string" and sl.award.desc or nil,
        stat = type(sl.stat) == "string" and sl.stat or nil,
    }
end

-- Our compact copy of one end screen.
function Podium:Copy(res)
    local out = {
        when = res.when, title = type(res.title) == "string" and res.title or nil,
        sub = type(res.sub) == "string" and res.sub or nil,
        banner = type(res.banner) == "string" and res.banner or nil,
        kicker = type(res.kicker) == "string" and res.kicker or nil,
        sender = type(res.sender) == "string" and res.sender or nil,
        awards = {},
    }
    for i, sl in ipairs(res.slots or EMPTY) do
        local a = copySlot(sl, i == (res.mid or 1))
        if a then out.awards[#out.awards + 1] = a end
    end
    for _, list in ipairs({ res.mentions or EMPTY, res.rest or EMPTY }) do
        for _, sl in ipairs(list) do
            local a = copySlot(sl, false)
            if a then
                a.mention = true
                out.awards[#out.awards + 1] = a
            end
        end
    end
    -- The gold one first.
    table.sort(out.awards, function(a, b)
        if (a.center and 1 or 0) ~= (b.center and 1 or 0) then return a.center ~= nil end
        if (a.mention and 1 or 0) ~= (b.mention and 1 or 0) then return a.mention == nil end
        return false
    end)
    return out
end

-- Our run a screen belongs to: the same map, the screen made during the run
-- or soon after its last kill; the nearest such one.
function Podium:RunFor(res)
    local Run = Q.DungeonRun
    local inst = type(res.inst) == "string" and tonumber(res.inst:match("^(%d+):")) or nil
    local when = tonumber(res.when)
    if not when then return nil end
    local best, bestD
    for _, r in ipairs(Run:Runs()) do
        local same = (inst and r.inst == inst)
            or (not inst and res.title and r.name and r.name == res.title)
        if same and r.start then
            local last = math.max(r.finish or 0, r.last or 0, r.start)
            if when >= r.start - 60 and when <= last + AFTER then
                local d = math.abs(when - last)
                if not bestD or d < bestD then best, bestD = r, d end
            end
        end
    end
    return best
end

-- Copies every screen Podium holds onto its run. True when anything changed.
function Podium:Scan()
    if not self:Available() then return false end
    local hist = _G.PodiumCharDB.history
    if type(hist) ~= "table" then return false end
    local changed = false
    for _, res in ipairs(hist) do
        if type(res) == "table" and res.kind == "pve" and not res.test and res.when then
            local r = self:RunFor(res)
            if r then
                local have = r.podium
                -- New, or the same screen resent / remade (it replaces).
                local stamp = tostring(res.when) .. ":" .. tostring(res.t or "") .. ":" .. #(res.slots or EMPTY)
                if not have or have.stamp ~= stamp then
                    local copy = self:Copy(res)
                    copy.stamp = stamp
                    r.podium = copy
                    changed = true
                end
            end
        end
    end
    if changed then
        Q.DungeonRun.Serial = (Q.DungeonRun.Serial or 0) + 1
        EventBus:Fire("DUNGEON_RUN_CHANGED")
    end
    return changed
end

-- Awards a run's Podium screen gave you: { award, ... }.
function Podium:MyAwards(run)
    local out = {}
    for _, a in ipairs((run and run.podium and run.podium.awards) or EMPTY) do
        if a.me then out[#out + 1] = a end
    end
    return out
end

function Podium:Start()
    local frame = CreateFrame("Frame")
    local lastKey
    local function key()
        local h = _G.PodiumCharDB and _G.PodiumCharDB.history
        if type(h) ~= "table" then return nil end
        local top = h[1]
        return #h .. ":" .. tostring(top and top.when) .. ":" .. tostring(top and top.t) .. ":" .. tostring(top and #(top.slots or EMPTY))
    end
    local function check()
        local k = key()
        if k and k ~= lastKey then
            lastKey = k
            pcall(self.Scan, self)
        end
    end
    Q.Core:SafeRegisterEvent(frame, "ADDON_LOADED")
    Q.Core:SafeRegisterEvent(frame, "PLAYER_ENTERING_WORLD")
    frame:SetScript("OnEvent", function(_, event, name)
        if event == "ADDON_LOADED" and name ~= "Podium" then return end
        Q.Core:After(3, check)
    end)
    local elapsed = 0
    frame:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 3 then return end
        elapsed = 0
        check()
    end)
    Q.Core:After(5, check)
end
