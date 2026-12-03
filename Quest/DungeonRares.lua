-- Azeroth Atlas | Quest / DungeonRares
-- Detecting rares, in dungeons and the open world, with a popup to target
-- one that's nearby. Done the way RareScanner does it (RSEventHandler.lua),
-- with our own code and data, none of its tables:
--   - vignettes (VIGNETTE_MINIMAP_UPDATED / VIGNETTES_UPDATED): the
--     minimap's rare skulls, where a dungeon has them; the vignette's
--     objectGUID gives the npc id
--   - nameplates (NAME_PLATE_UNIT_ADDED), mouseover and target: the unit's
--     GUID -> npc id -> is it one of this dungeon's rares?
--   - secret values (12.x clients hide some unit data in instances):
--     skipped with issecretvalue, falling back to the unit's name
--   - the popup is a SecureActionButton whose macro is
--     "/cleartarget /targetexact <name>". Its attributes can't change in
--     combat, so a rare found in combat pops up when combat ends (the
--     alert itself comes at once).
-- Ours on top:
--   - which npcs are rares: Forever Dungeon Journal's rares (npc ids), the
--     mob data's rare ranks, and anything the game calls "rare" /
--     "rareelite" (UnitClassification), learned so the next run knows it
--   - a nameplate sweep every second while inside, so a rare whose plate
--     was already up is "nearby" right now
--   - each run keeps which rares were seen (run.rares = { [name] = time }),
--     so the tracker shows each as killed / nearby / seen / not seen
--   - a learned rare's kill counts as a rare kill, not trash (DungeonRun.lua)

local AzerothAtlas = _G.AzerothAtlas
local EventBus = AzerothAtlas.Core.EventBus
local Q = AzerothAtlas.Modules.Quest

local Rares = {}
Q.DungeonRares = Rares

local EMPTY = {}
local NEAR_FOR = 4            -- seconds a rare stays "nearby" after its plate went away
local POPUP_STALE = 120       -- a popup that waited out a fight: only if seen this recently
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
local REALERT = 300        -- out of sight this long, then seen again: tell again
local FRESH = 1800         -- "seen" / "killed" on the map for half an hour
local SPOT_NEAR = 4        -- zone percent: a sighting this close to a known spawn is that spawn

local function plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function lower(s) return type(s) == "string" and s:lower() or nil end

local function npcOf(guid)
    guid = plain(guid)
    if type(guid) ~= "string" then return nil end
    local kind, _, _, _, _, id = strsplit("-", guid)
    if kind ~= "Creature" and kind ~= "Vehicle" then return nil end
    return tonumber(id)
end
Rares.NpcOf = npcOf

local function opt(k) return Q.Core:Opt(k) ~= false end
local function inCombat() return InCombatLockdown ~= nil and InCombatLockdown() and true or false end

---------------------------------------------------------------------------------------
-- Which npcs are rares
---------------------------------------------------------------------------------------

local function learnedStore()
    local s = Q.Core:Char("DungeonRares")
    s.learned = s.learned or {}
    return s.learned
end

-- A learned rare's record (one table per rare, so run.bosses keys stay put).
local learnedRec = {}
function Rares:LearnedRecord(inst, npc, name)
    local list = learnedStore()[inst]
    if not list then return nil end
    local hit = (npc and list[npc]) or nil
    if not hit and name then
        for _, r in pairs(list) do if lower(r.name) == lower(name) then hit = r break end end
    end
    if not hit then return nil end
    local key = inst .. ":" .. (hit.npc or hit.name)
    local rec = learnedRec[key]
    if not rec then
        rec = { name = hit.name, npc = hit.npc, rare = true, learned = true, aliases = { hit.name }, loot = EMPTY }
        learnedRec[key] = rec
    end
    return rec
end

function Rares:Learn(inst, npc, name, level)
    if not inst or not (npc or name) then return end
    local list = learnedStore()
    list[inst] = list[inst] or {}
    local k = npc or name
    local r = list[inst][k]
    if not r then
        r = { npc = npc, name = name, first = (GetServerTime and GetServerTime()) or time() }
        list[inst][k] = r
    end
    r.name = name or r.name
    r.level = level or r.level
    r.seen = (r.seen or 0) + 1
end

-- The dungeon's rare (a boss record) this npc / name is, or nil; and its entry.
function Rares:Match(inst, npc, name)
    local Index = Q.DungeonIndex
    Index:List()
    for _, e in ipairs((Index.byInst and Index.byInst[inst]) or EMPTY) do
        local b = Index:BossFor(e, npc, name)
        if b and b.rare then return b, e end
    end
    local rec = self:LearnedRecord(inst, npc, name)
    if rec then
        local list = Index.byInst and Index.byInst[inst]
        return rec, list and list[1]
    end
    return nil
end

-- Every rare of a dungeon entry: its own, then learned ones of the instance.
function Rares:Known(e)
    if not e then return EMPTY end
    local out, seen = {}, {}
    for _, b in ipairs(Q.DungeonIndex:Bosses(e)) do
        if b.rare then
            out[#out + 1] = b
            seen[b.name] = true
            if b.npc then seen[b.npc] = true end
        end
    end
    for k, r in pairs(learnedStore()[e.inst] or EMPTY) do
        if not seen[k] and not seen[r.name or ""] then
            local rec = self:LearnedRecord(e.inst, r.npc, r.name)
            if rec then out[#out + 1] = rec end
        end
    end
    return out
end

---------------------------------------------------------------------------------------
-- Seen / nearby
---------------------------------------------------------------------------------------

Rares.near = {}       -- [name] = { clock, unit, how, npc, b }
local alerted = {}    -- [inst .. ":" .. name] = true, until you leave

-- "killed" (time), "near", "seen" (time), or nil, for a rare in the run on show.
function Rares:State(b, run)
    if not b then return nil end
    if b.world then return self:WorldState(b) end
    run = run or Q.DungeonRun:Current()
    if run and run.bosses and run.bosses[b.name] then return "killed", run.bosses[b.name] end
    local n = self.near[b.name]
    if n and (n.unit or GetTime() - n.clock <= NEAR_FOR) then return "near" end
    local seenAt = (run and run.rares and run.rares[b.name]) or (self.seenHere and self.seenHere[b.name])
    if seenAt then return "seen", seenAt end
    return nil
end

local function noteSeen(b)
    local t = (GetServerTime and GetServerTime()) or time()
    Rares.seenHere = Rares.seenHere or {}
    Rares.seenHere[b.name] = Rares.seenHere[b.name] or t
    local run = Q.DungeonRun:Current()
    if run then
        run.rares = run.rares or {}
        run.rares[b.name] = run.rares[b.name] or t
    end
end

-- A unit we can see (nameplate, mouseover, target): one of the rares?
function Rares:Consider(unit, how)
    local Run = Q.DungeonRun
    if not (unit and UnitExists and plain(UnitExists(unit))) then return nil end
    if plain(UnitIsPlayer(unit)) then return nil end
    if not Run:IsInside() then return self:ConsiderWorld(unit, how) end
    local inst = Run:Instance()
    if not inst then return nil end
    local guid = UnitGUID(unit)
    local npc = npcOf(guid)
    local name = plain(UnitName(unit))
    if name == "" or name == UNKNOWNOBJECT then name = nil end
    if not (npc or name) then return nil end
    local class = UnitClassification and plain(UnitClassification(unit))
    local gameRare = class == "rare" or class == "rareelite"
    local b = self:Match(inst, npc, name)
    if not b and gameRare then
        -- The game says rare; our lists didn't know it.
        local canAttack = UnitCanAttack and plain(UnitCanAttack("player", unit))
        if canAttack == false then return nil end
        self:Learn(inst, npc, name, plain(UnitLevel(unit)))
        b = self:Match(inst, npc, name)
    end
    if not b then return nil end
    -- A rare the data knew by name only: its npc, for next time.
    if npc and not b.npc and not b.learned then b.npc = npc end
    if plain(UnitIsDead(unit)) then return b end
    local n = self.near[b.name] or {}
    n.clock, n.unit, n.how, n.npc, n.b = GetTime(), unit, how, npc, b
    self.near[b.name] = n
    noteSeen(b)
    self:Spotted(b, inst, unit, how)
    return b
end

-- A vignette on the minimap: a rare's?
function Rares:ConsiderVignette(id)
    local Run = Q.DungeonRun
    if not (C_VignetteInfo and C_VignetteInfo.GetVignetteInfo) then return end
    local ok, info = pcall(C_VignetteInfo.GetVignetteInfo, id)
    if not ok or type(info) ~= "table" then return end
    if not Run:IsInside() then return self:ConsiderWorldVignette(id, info) end
    local inst = Run:Instance()
    local npc = npcOf(info.objectGUID)
    local name = plain(info.name)
    local b = inst and self:Match(inst, npc, name)
    local atlas = plain(info.atlasName)
    if not b and type(atlas) == "string" and atlas:find("VignetteKill") and name and inst then
        self:Learn(inst, npc, name)
        b = self:Match(inst, npc, name)
    end
    if not b then return end
    local n = self.near[b.name] or {}
    n.clock, n.how, n.npc, n.b = GetTime(), "vignette", npc, b
    n.unit = n.unit   -- a vignette gives no unit
    self.near[b.name] = n
    noteSeen(b)
    self:Spotted(b, inst, nil, "vignette")
end

-- Once per visit: sound, chat, the raid-warning line, the popup.
function Rares:Spotted(b, inst, unit, how)
    local world = inst == "world"
    if not world then
        local run = Q.DungeonRun:Current()
        if run and run.bosses and run.bosses[b.name] then return end
    end
    local key = inst .. ":" .. b.name
    local last = alerted[key]
    if last and (not world or GetTime() - last < REALERT) then
        -- Already told: the popup follows it (a unit for its model, the latest time).
        if world then alerted[key] = GetTime() end
        if self.Frm and self.Frm.rareName == b.name then self.Frm.lastSeen = GetTime() end
        return
    end
    alerted[key] = GetTime()
    EventBus:Fire("DUNGEON_RARE_SPOTTED", b.name)
    if world then EventBus:Fire("RARES_CHANGED") end
    if opt("DungeonRareAlert") then
        local text = ("Rare nearby: %s"):format(b.name)
        Q.Core.Say("%s%s", text, inCombat() and " - the target window opens after the fight." or " - click the window to target it.")
        if RaidNotice_AddMessage and RaidWarningFrame and ChatTypeInfo then
            pcall(RaidNotice_AddMessage, RaidWarningFrame, text, ChatTypeInfo["RAID_WARNING"])
        end
        if opt("DungeonRareSound") and PlaySound then
            pcall(PlaySound, (SOUNDKIT and SOUNDKIT.READY_CHECK) or 8960, "Master")
        end
    end
    if opt("DungeonRarePopup") then self:ShowPopup(b, unit) end
    Q.DungeonRun.Serial = (Q.DungeonRun.Serial or 0) + 1
    EventBus:Fire("DUNGEON_RUN_CHANGED")
end

function Rares:Sweep()
    local Run = Q.DungeonRun
    if not Run:IsInside() and not opt("RareScanWorld") then return end
    local seenNow = {}
    if C_NamePlate and C_NamePlate.GetNamePlates then
        local ok, plates = pcall(C_NamePlate.GetNamePlates)
        for _, plate in ipairs((ok and plates) or EMPTY) do
            local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
            if unit then
                local b = self:Consider(unit, "nameplate")
                if b then seenNow[b.name] = true end
            end
        end
    end
    for _, u in ipairs({ "target", "mouseover", "focus" }) do
        local b = self:Consider(u, u)
        if b then seenNow[b.name] = true end
    end
    -- Plates gone: no unit any more (still "nearby" for a moment).
    local changedAny = false
    for name, n in pairs(self.near) do
        if not seenNow[name] and n.unit then n.unit = nil; changedAny = true end
        if not n.unit and GetTime() - n.clock > NEAR_FOR then self.near[name] = nil; changedAny = true end
    end
    if changedAny then EventBus:Fire("DUNGEON_RUN_CHANGED") end
end


---------------------------------------------------------------------------------------
-- The open world
---------------------------------------------------------------------------------------
-- The same detection, against AzerothAtlasRareDB (Map/Data/RareSpawns.lua,
-- Tools/one_off_imports/gen_rare_spawns.py: QuestieDB's rares) and whatever the game calls
-- rare. Kept per character (survives a reload; rares take hours to come
-- back):
--   world[npc]  = a rare the data didn't have { npc, name, level, rank }
--   status[npc] = { seen = time, killed = time, map, x, y }: last sighting
--   spots[npc]  = { [uiMap] = { x, y, ... } }: where you saw one the data
--                 had no spawn point near
-- The map layer (Map/RarePins.lua) draws the data's spawns and these spots.


local function worldDB() return _G.AzerothAtlasRareDB end
local function now() return (GetServerTime and GetServerTime()) or time() end

local function worldStore()
    local s = Q.Core:Char("DungeonRares")
    s.world = s.world or {}
    s.status = s.status or {}
    s.spots = s.spots or {}
    return s
end
Rares.WorldStore = worldStore

local byName
local function npcByName(name)
    if not name then return nil end
    if not byName then
        byName = {}
        local db = worldDB()
        for id, m in pairs((db and db.Npcs) or EMPTY) do
            local k = lower(m[1])
            if k and not byName[k] then byName[k] = id end
        end
    end
    return byName[lower(name)]
end

local worldRec = {}
-- A world rare's record (one table per rare), from the data or learned; nil
-- when it isn't one.
function Rares:WorldRecord(npc, name)
    if not npc and name then npc = npcByName(name) end
    local key = npc or name
    if not key then return nil end
    local rec = worldRec[key]
    if rec then return rec end
    local db = worldDB()
    local m = npc and db and db.Npcs and db.Npcs[npc]
    if m then
        local loot = {}
        for _, it in ipairs(m.loot or EMPTY) do
            loot[#loot + 1] = { it[1], it[2], it[3], it[4], chance = it[5] }
        end
        local lv = (m[2] or 0) > 0 and m[2] or nil
        if lv and (m[3] or 0) > m[2] then lv = m[2] .. "-" .. m[3] end
        rec = { name = m[1], npc = npc, rare = true, world = true, level = lv, elite = m[4] == 2,
            loot = loot, mob = { d = m.d or 0 }, aliases = { m[1] } }
    else
        local l = worldStore().world[key]
        if not l and npc and name then l = worldStore().world[name] end
        if not l then return nil end
        rec = { name = l.name, npc = l.npc, rare = true, world = true, learned = true, level = l.level,
            elite = l.rank == "rareelite", loot = EMPTY, mob = { d = 0 }, aliases = { l.name } }
    end
    worldRec[key] = rec
    return rec
end

function Rares:LearnWorld(npc, name, level, class)
    if not (npc or name) then return end
    local s = worldStore().world
    local k = npc or name
    local r = s[k]
    if not r then
        r = { npc = npc, name = name, first = now() }
        s[k] = r
    end
    r.name = name or r.name
    r.level = level or r.level
    r.rank = class or r.rank
    worldRec[k] = nil
end

local function statusKey(b) return b.npc or b.name end

function Rares:WorldStatus(b)
    return worldStore().status[statusKey(b)]
end

-- Where you are: uiMap, x, y (0-100), or nil.
local function playerPos()
    if not (C_Map and C_Map.GetBestMapForUnit) then return nil end
    local map = plain(C_Map.GetBestMapForUnit("player"))
    if not map then return nil end
    if not C_Map.GetPlayerMapPosition then return map end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, map, "player")
    if not ok or not pos then return map end
    local x, y
    if pos.GetXY then x, y = pos:GetXY() else x, y = pos.x, pos.y end
    x, y = plain(x), plain(y)
    if not x or not y then return map end
    return map, x * 100, y * 100
end
Rares.PlayerPos = playerPos

-- Learned spots of every rare on a zone map: { [npc or name] = { x, y, ... } }.
function Rares:LearnedSpots(map)
    local out
    for k, maps in pairs(worldStore().spots) do
        local list = maps[map]
        if list and #list > 0 then
            out = out or {}
            out[k] = list
        end
    end
    return out
end

local function nearKnown(list, x, y)
    for i = 1, #(list or EMPTY) - 1, 2 do
        if math.abs(list[i] - x) <= SPOT_NEAR and math.abs(list[i + 1] - y) <= SPOT_NEAR then return true end
    end
    return false
end

function Rares:SeenWorld(b, map, x, y)
    local s = worldStore()
    local k = statusKey(b)
    local st = s.status[k] or {}
    s.status[k] = st
    st.seen = now()
    if map and x then
        st.map, st.x, st.y = map, math.floor(x * 10 + .5) / 10, math.floor(y * 10 + .5) / 10
        local db = worldDB()
        local known = db and db.Zones and db.Zones[map] and b.npc and db.Zones[map][b.npc]
        local mine = s.spots[k] and s.spots[k][map]
        if not nearKnown(known, x, y) and not nearKnown(mine, x, y) then
            s.spots[k] = s.spots[k] or {}
            s.spots[k][map] = s.spots[k][map] or {}
            local l = s.spots[k][map]
            l[#l + 1] = st.x
            l[#l + 1] = st.y
            EventBus:Fire("RARE_SPOTS_CHANGED")
        end
    end
end

function Rares:MarkKilled(b)
    local s = worldStore()
    local k = statusKey(b)
    local st = s.status[k] or {}
    s.status[k] = st
    self.near[b.name] = nil
    if st.killed and st.killed >= (st.seen or 0) then return end
    st.killed = now()
    if self.Frm and self.Frm.rareName == b.name and not inCombat() then self.Frm:Hide() end
    EventBus:Fire("RARES_CHANGED")
end

-- "near", "killed" (time), "seen" (time) or nil, for a world rare.
function Rares:WorldState(b)
    local n = self.near[b.name]
    if n and (n.unit or GetTime() - n.clock <= NEAR_FOR) then return "near" end
    local st = worldStore().status[statusKey(b)] or EMPTY
    local t = now()
    local heard = self:Heard(b)
    if st.killed and st.killed >= math.max(st.seen or 0, heard or 0) and t - st.killed <= FRESH then
        return "killed", st.killed
    end
    if st.seen and t - st.seen <= FRESH and st.seen >= (heard or 0) then return "seen", st.seen end
    if heard and t - heard <= FRESH then return "seen", heard end
    return nil
end

function Rares:ConsiderWorld(unit, how)
    if not opt("RareScanWorld") then return nil end
    local npc = npcOf(UnitGUID(unit))
    local name = plain(UnitName(unit))
    if name == "" or name == UNKNOWNOBJECT then name = nil end
    if not (npc or name) then return nil end
    local class = UnitClassification and plain(UnitClassification(unit))
    local gameRare = class == "rare" or class == "rareelite"
    local b = self:WorldRecord(npc, name)
    if not b and not gameRare then return nil end
    -- A friendly "rare" (an event NPC): not one to hunt.
    local canAttack = UnitCanAttack and plain(UnitCanAttack("player", unit))
    if canAttack == false then return nil end
    if not b then
        self:LearnWorld(npc, name, plain(UnitLevel(unit)), class)
        b = self:WorldRecord(npc, name)
        if not b then return nil end
        EventBus:Fire("RARE_SPOTS_CHANGED")
    end
    if plain(UnitIsDead(unit)) then
        self:MarkKilled(b)
        return b
    end
    self:SeenWorld(b, playerPos())
    local n = self.near[b.name] or {}
    n.clock, n.unit, n.how, n.npc, n.b = GetTime(), unit, how, npc, b
    self.near[b.name] = n
    self:Spotted(b, "world", unit, how)
    return b
end

function Rares:ConsiderWorldVignette(id, info)
    if not opt("RareScanWorld") then return end
    local npc = npcOf(info.objectGUID)
    local name = plain(info.name)
    local atlas = plain(info.atlasName)
    local kill = type(atlas) == "string" and atlas:find("VignetteKill") ~= nil
    local b = self:WorldRecord(npc, name)
    if not b and kill and name then
        self:LearnWorld(npc, name, nil, atlas:find("Elite") and "rareelite" or "rare")
        b = self:WorldRecord(npc, name)
        if b then EventBus:Fire("RARE_SPOTS_CHANGED") end
    end
    if not b then return end
    local map, x, y = playerPos()
    if map and C_VignetteInfo.GetVignettePosition then
        local ok, pos = pcall(C_VignetteInfo.GetVignettePosition, info.vignetteGUID or id, map)
        if ok and pos then
            local vx, vy
            if pos.GetXY then vx, vy = pos:GetXY() else vx, vy = pos.x, pos.y end
            vx, vy = plain(vx), plain(vy)
            if vx and vy then x, y = vx * 100, vy * 100 end
        end
    end
    self:SeenWorld(b, map, x, y)
    local n = self.near[b.name] or {}
    n.clock, n.how, n.npc, n.b = GetTime(), "vignette", npc, b
    self.near[b.name] = n
    self:Spotted(b, "world", nil, "vignette")
end

local function ago(t)
    local d = math.max(0, now() - t)
    if d < 60 then return "just now" end
    if d < 3600 then return ("%d min ago"):format(math.floor(d / 60)) end
    return ("%dh %dm ago"):format(math.floor(d / 3600), math.floor(d % 3600 / 60))
end
Rares.Ago = ago

-- A world rare's tooltip lines (after its name).
function Rares:WorldTooltip(tt, b)
    local kind = b.elite and "Rare Elite" or "Rare"
    tt:AddLine(b.level and ("Level %s %s"):format(b.level, kind) or kind, 0.75, 0.5, 1)
    local st, at = self:WorldState(b)
    if st == "near" then tt:AddLine("Nearby now", 0.25, 1, 0.25)
    elseif st == "killed" then tt:AddLine("Killed " .. ago(at), 0.6, 0.6, 0.6)
    elseif st == "seen" then tt:AddLine("Seen " .. ago(at), 1, 0.82, 0)
    else
        local old = self:WorldStatus(b)
        if old and old.killed then tt:AddLine("Last killed " .. ago(old.killed), 0.6, 0.6, 0.6)
        elseif old and old.seen then tt:AddLine("Last seen " .. ago(old.seen), 0.6, 0.6, 0.6) end
    end
    local heard = self:Heard(b)
    if heard and now() - heard <= FRESH then
        tt:AddLine("A guild / group member saw it spawn " .. ago(heard), 1, 0.82, 0)
        tt:AddLine("  (RareScanner; maybe on another layer)", 0.6, 0.6, 0.6)
    end
    local respawn = self:RespawnTime(b)
    if respawn then
        local mins = math.floor(respawn / 60 + 0.5)
        local killed = self:WorldStatus(b) and self:WorldStatus(b).killed
        local due = killed and killed + respawn - now()
        if due and due > 0 and (not heard or heard < killed) then
            tt:AddLine(("Respawns in about %d min"):format(math.max(1, math.floor(due / 60 + 0.5))), 0.8, 0.8, 1)
        else
            tt:AddLine(("Respawn: about %d min"):format(math.max(1, mins)), 0.6, 0.6, 0.6)
        end
    end
    if b.learned then tt:AddLine("Learned: the game called it rare.", 0.6, 0.6, 0.6) end
    local Wish = Q.DungeonWishlist
    for i, it in ipairs(b.loot or EMPTY) do
        if i > 8 then break end
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[it[2] or 1]
        local wanted = Wish and Wish:IsWanted(it[1])
        local left = (wanted and "|cffffd100*|r " or "") .. (it[4] or ("item " .. it[1]))
        local right = it.chance and (it.chance .. "%") or ""
        if it[3] and it[3] ~= "" then right = it[3] .. (right ~= "" and ("  " .. right) or "") end
        tt:AddDoubleLine(left, right, c and c.r or 1, c and c.g or 1, c and c.b or 1, 0.7, 0.7, 0.7)
    end
end

---------------------------------------------------------------------------------------
-- RareScanner's shared spawns (prefix "RSTelemetry2")
---------------------------------------------------------------------------------------
-- RareScanner users tell their guild and group when they see a rare alive
-- after seeing it die, as "|"-joined items; a sighting is
--   S,npcID,spawnTime,respawnSeconds,shard[,gap][,offlineSeconds][,L]
-- spawnTime: server time it was seen alive again; respawnSeconds: since
-- the kill (an upper limit: it may have been up a while). gap 1 or any
-- offline time: they left between the two, so the time is not used.
-- Whispers are RareScanner's sync answers (old history): ignored. Read
-- only for rares we know (the data or learned), switch RareScanRead.
-- Docs/Architecture/11-Addon-Messages.md, "RareScanner".

local RS_PREFIX = "RSTelemetry2"
local RESPAWN_KEEP = 5            -- respawn times remembered per rare
local RESPAWN_MIN, RESPAWN_MAX = 60, 6 * 3600
Rares.heard = {}                  -- [npc] = spawnTime: this session only

function Rares:Heard(b)
    return b and b.npc and self.heard[b.npc] or nil
end

-- The middle of the respawn times heard for this rare, in seconds, or nil.
function Rares:RespawnTime(b)
    local list = b and b.npc and worldStore().respawn and worldStore().respawn[b.npc]
    if not list or #list == 0 then return nil end
    local sorted = {}
    for i, v in ipairs(list) do sorted[i] = v end
    table.sort(sorted)
    return sorted[math.floor((#sorted + 1) / 2)]
end

local function rsSample(text)
    local kind, npc, spawn, respawn, _, gap, offline = strsplit(",", text)
    if kind ~= "S" then return end
    npc, spawn = tonumber(npc), tonumber(spawn)
    if not npc or not spawn or npc <= 0 then return end
    local b = Rares:WorldRecord(npc)
    if not b then return end
    local t = now()
    if spawn > t + 300 or t - spawn > FRESH then spawn = nil end      -- clock nonsense, or old news
    local changed = false
    if spawn and spawn > (Rares.heard[npc] or 0) then
        Rares.heard[npc] = spawn
        changed = true
    end
    respawn = tonumber(respawn)
    local clean = (gap == nil or gap == "") and (offline == nil or offline == "" or offline == "L")
    if respawn and clean and respawn >= RESPAWN_MIN and respawn <= RESPAWN_MAX then
        local s = worldStore()
        s.respawn = s.respawn or {}
        local list = s.respawn[npc] or {}
        s.respawn[npc] = list
        list[#list + 1] = math.floor(respawn)
        while #list > RESPAWN_KEEP do table.remove(list, 1) end
    end
    return changed
end

function Rares:OnRareScanner(prefix, msg, channel, sender)
    if prefix ~= RS_PREFIX or not opt("RareScanRead") or not opt("RareScanWorld") then return end
    if channel ~= "GUILD" and not AzerothAtlas.GROUP_CHANNELS[channel] then return end
    if not plain(msg) or type(msg) ~= "string" or #msg > 255 or not plain(sender) then return end
    local me = UnitName("player")
    if sender == me or (type(sender) == "string" and sender:match("^([^%-]+)") == me) then return end
    local changed = false
    for item in msg:gmatch("[^|]+") do
        if rsSample(item) then changed = true end
    end
    if changed then EventBus:Fire("RARES_CHANGED") end
end

---------------------------------------------------------------------------------------
-- The popup: click to target
---------------------------------------------------------------------------------------

function Rares:CreatePopup()
    if self.Frm then return self.Frm end
    local f = CreateFrame("Button", "AzerothAtlasRarePopup", UIParent, "SecureActionButtonTemplate, BackdropTemplate")
    f:SetSize(250, 70)
    f:SetPoint("TOP", UIParent, "TOP", 0, -120)
    f:SetFrameStrata("HIGH")
    f:SetClampedToScreen(true)
    f:SetMovable(true)
    f:RegisterForClicks("AnyUp", "AnyDown")
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) if not inCombat() and IsShiftKeyDown() then self:StartMoving() end end)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetAttribute("type1", "macro")
    if f.SetBackdrop then
        f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
        f:SetBackdropColor(0.05, 0.03, 0.06, 0.95)
        f:SetBackdropBorderColor(0.7, 0.45, 1, 1)
    end
    local hl = f:CreateTexture(nil, "HIGHLIGHT")
    hl:SetPoint("TOPLEFT", 3, -3)
    hl:SetPoint("BOTTOMRIGHT", -3, 3)
    hl:SetColorTexture(1, 1, 1, 0.08)
    f:Hide()

    local model = CreateFrame("PlayerModel", nil, f)
    model:SetSize(60, 60)
    model:SetPoint("LEFT", 5, 0)
    f.model = model
    local pic = f:CreateTexture(nil, "ARTWORK")
    pic:SetSize(44, 44)
    pic:SetPoint("LEFT", 13, 0)
    f.pic = pic

    local head = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    head:SetPoint("TOPLEFT", 70, -8)
    head:SetText("|cffc080ffRare nearby!|r")
    f.head = head
    local name = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    name:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, -2)
    name:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    name:SetJustifyH("LEFT")
    if name.SetWordWrap then name:SetWordWrap(false) end
    f.name = name
    local sub = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    sub:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -2)
    sub:SetPoint("RIGHT", f, "RIGHT", -8, 0)
    sub:SetJustifyH("LEFT")
    f.sub = sub
    local hint = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", 70, 6)
    hint:SetText("Click: target    Right-click: close")
    f.hint = hint

    f:SetScript("PostClick", function(self, button)
        if button == "RightButton" and not inCombat() then self:Hide() end
    end)
    f:SetScript("OnEnter", function(self)
        if not self.rare then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.rare.name, 0.75, 0.5, 1)
        local DJ = Q.DungeonJournal
        if self.rare.world then Rares:WorldTooltip(GameTooltip, self.rare)
        elseif DJ then DJ:AddBossTooltip(GameTooltip, { entry = self.entry, boss = self.rare }) end
        GameTooltip:AddLine("Shift-drag: move", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- Gone: killed, or not seen for a while.
    f:SetScript("OnUpdate", function(self, dt)
        self.tick = (self.tick or 0) + dt
        if self.tick < 1 then return end
        self.tick = 0
        if inCombat() or not self.rare then return end
        local st = Rares:State(self.rare)
        if st == "killed" or GetTime() - (self.lastSeen or 0) > 90 then self:Hide() end
    end)
    self.Frm = f
    return f
end

local function displayOf(e, b)
    local DJ = Q.DungeonJournal
    if DJ and DJ.DisplayID then return DJ:DisplayID(e, b) end
    return nil
end

function Rares:ShowPopup(b, unit)
    if inCombat() then
        self.pending = { b = b, unit = unit, clock = GetTime() }
        return
    end
    local f = self:CreatePopup()
    local Run = Q.DungeonRun
    local _, e
    if not b.world then _, e = self:Match(Run:Instance(), b.npc, b.name) end
    f.rare, f.entry, f.rareName, f.lastSeen = b, e, b.name, GetTime()
    -- The same macro RareScanner uses.
    f:SetAttribute("macrotext1", "/cleartarget\n/targetexact " .. b.name)
    f.name:SetText(b.name)
    local parts = {}
    if b.level then parts[#parts + 1] = "Level " .. b.level end
    if b.world then parts[#parts + 1] = b.elite and "Rare Elite" or "Rare" end
    local Index = Q.DungeonIndex
    local _, danger = Index:BossAbilities(b)
    local tags = Q.DungeonJournal and Q.DungeonJournal.DangerTags and Q.DungeonJournal:DangerTags(danger)
    if tags then parts[#parts + 1] = tags end
    local loot = Index:BossLoot(b)
    if #loot > 0 then parts[#parts + 1] = #loot .. " items" end
    local Wish = Q.DungeonWishlist
    if Wish then
        for _, it in ipairs(loot) do
            if Wish:IsWanted(it[1]) then parts[#parts + 1] = "|cffffd100drops wanted loot|r" break end
        end
    end
    f.sub:SetText(table.concat(parts, " - "))
    -- The rare itself when there's a unit, else its display, else a skull.
    local shown = false
    f.model:ClearModel()
    if unit and plain(UnitExists(unit)) then
        shown = pcall(f.model.SetUnit, f.model, unit)
    end
    if not shown then
        local d = displayOf(e, b)
        if d then shown = pcall(f.model.SetDisplayInfo, f.model, d) end
    end
    f.model:SetShown(shown)
    f.pic:SetShown(not shown)
    if not shown then
        local DJ = Q.DungeonJournal
        if not (DJ and e and DJ:SetPortrait(f.pic, e, b)) then f.pic:SetTexture(SKULL) end
    end
    f:Show()
end

function Rares:OnCombatEnd()
    local p = self.pending
    self.pending = nil
    if not p then return end
    if GetTime() - p.clock > POPUP_STALE then return end
    if self:State(p.b) == "killed" then return end
    local n = self.near[p.b.name]
    self:ShowPopup(p.b, n and n.unit or nil)
end

---------------------------------------------------------------------------------------

function Rares:Reset()
    for k in pairs(alerted) do alerted[k] = nil end
    for k in pairs(self.near) do self.near[k] = nil end
    self.seenHere = nil
    self.pending = nil
    if self.Frm and not inCombat() then self.Frm:Hide() end
end

function Rares:Start()
    local frame = CreateFrame("Frame")
    for _, ev in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "UPDATE_MOUSEOVER_UNIT", "PLAYER_TARGET_CHANGED",
        "VIGNETTE_MINIMAP_UPDATED", "VIGNETTES_UPDATED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD",
        "CHAT_MSG_ADDON" }) do
        Q.Core:SafeRegisterEvent(frame, ev)
    end
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        pcall(C_ChatInfo.RegisterAddonMessagePrefix, RS_PREFIX)
    end
    local lastInst, lastRun, leftAt = nil, nil, nil
    frame:SetScript("OnEvent", function(_, event, a, ...)
        if event == "CHAT_MSG_ADDON" then
            if a == RS_PREFIX then pcall(self.OnRareScanner, self, a, ...) end
        elseif event == "NAME_PLATE_UNIT_ADDED" then
            pcall(self.Consider, self, a, "nameplate")
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            for _, n in pairs(self.near) do if n.unit == a then n.unit = nil end end
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            pcall(self.Consider, self, "mouseover", "mouseover")
        elseif event == "PLAYER_TARGET_CHANGED" then
            pcall(self.Consider, self, "target", "target")
        elseif event == "VIGNETTE_MINIMAP_UPDATED" then
            pcall(self.ConsiderVignette, self, a)
        elseif event == "VIGNETTES_UPDATED" then
            if C_VignetteInfo and C_VignetteInfo.GetVignettes then
                local ok, list = pcall(C_VignetteInfo.GetVignettes)
                for _, id in ipairs((ok and list) or EMPTY) do pcall(self.ConsiderVignette, self, id) end
            end
        elseif event == "PLAYER_REGEN_ENABLED" then
            pcall(self.OnCombatEnd, self)
        end
    end)
    local elapsed = 0
    frame:SetScript("OnUpdate", function(_, dt)
        elapsed = elapsed + dt
        if elapsed < 1 then return end
        elapsed = 0
        local Run = Q.DungeonRun
        local inside, inst = Run:IsInside(), Run:Instance()
        local cur = Run:Current()
        -- Another dungeon, a new run, or 10 minutes out: tell again. (A
        -- corpse run back in is the same visit.)
        if inside then
            local runId = cur and cur.id
            if (lastInst and inst ~= lastInst) or (leftAt and GetTime() - leftAt > 600)
                or (lastRun and runId and runId ~= lastRun) then
                self:Reset()
            end
            lastInst, leftAt = inst, nil
            lastRun = runId or lastRun
            pcall(self.Sweep, self)
        elseif lastInst and not leftAt then
            leftAt = GetTime()
        end
    end)
end
