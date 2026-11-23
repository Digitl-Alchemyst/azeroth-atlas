-- Quest debug mode (Quest/QuestDebug.lua), 2026-11-22.
local Q = AzerothAtlas.Modules.Quest
local C, D = Q.Catalog, Q.Debug
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
Q.State.ById = Q.State.ById or {}

-- 1. The index ------------------------------------------------------------------
local index = D:Index()
check("index built", index ~= nil and next(index.zones) ~= nil)
local n = 0
for _ in pairs(index.byQuest) do n = n + 1 end
check("most quests placed", n > C.Count * 0.9, n .. " of " .. C.Count)
check("blacklisted quests left out", index.byQuest[73] == nil)
local zf = index.byQuest[2770]       -- Gahz'rilla: done in Zul'Farrak
check("dungeon quest listed under its dungeon", zf and zf:sub(1, 1) == "d", zf)
check("dungeon in the dungeons region", zf and index.zones[zf].region == D.DUNGEONS)
local tanaris = index.byQuest[2781]  -- WANTED: Caliph Scorpidsting, Tanaris poster
check("zone quest listed under its zone", tanaris == "m1446", tanaris)

-- 2. Chains, by level ----------------------------------------------------------------
local key, chainGroup
for k, z in pairs(index.zones) do
    if not chainGroup and k:sub(1, 1) == "m" then
        for _, g in ipairs((D:ZoneGroups(k, true))) do
            if not chainGroup and #g.quests >= 3 then key, chainGroup = k, g end
        end
    end
end
check("a zone with a 3+ quest chain", chainGroup ~= nil)
local ordered = true
for i = 2, #(chainGroup and chainGroup.quests or {}) do
    local a, b = chainGroup.quests[i - 1], chainGroup.quests[i]
    local pa, pb = C:GetChainPart(a), C:GetChainPart(b)
    if pa and pb and pa > pb then ordered = false end
end
check("chain in part order", ordered)
local groups = D:ZoneGroups(key, true)
local sorted = true
for i = 2, #groups do
    if groups[i].minLevel < groups[i - 1].minLevel then sorted = false end
end
check("groups by level", sorted)
local mine, all = select(2, D:ZoneGroups(key, false)), select(2, D:ZoneGroups(key, true))
check("my side is a subset", mine <= all, mine .. " / " .. all)
local found = false
for _, z in ipairs(D:ZonesIn(D.OTHER, true)) do if z.key == key then found = true end end
check("zone in its region's menu", found)
local s = D:ZoneGroups(key, true, groups[1] and C:GetHeader(groups[1].quests[1]).name:lower())
check("search narrows the zone", #s >= 1 and #s <= #groups)

-- 3. Simulated quests ---------------------------------------------------------------------
local quests, byId = {}, {}
D:SetSimulated(2781, true, "Tanaris")
D:Inject(quests, byId)
check("off: nothing simulated", #quests == 0)
D:SetOn(true)
D:Inject(quests, byId)
local q = byId[2781]
check("on: the quest is in the list", q ~= nil and q.simulated and q.title == C:GetName(2781))
check("filed under the zone picked", q and q.group == "Tanaris")
check("one objective per data objective", q and #q.objectives == C:GetNumObjectives(2781), q and #q.objectives)
check("not done yet", q and not q.ready and q.objectives[1] and not q.objectives[1].finished)
D:SetReady(2781, true)
quests, byId = {}, {}
D:Inject(quests, byId)
check("objectives done: ready to turn in", byId[2781].ready and byId[2781].objectives[1].finished)
local real = { questID = 2781, title = "real" }
quests, byId = { real }, { [2781] = real }
D:Inject(quests, byId)
check("a real quest in the log wins", #quests == 1 and byId[2781] == real)
D:SetSimulated(2781, false)
quests, byId = {}, {}
D:Inject(quests, byId)
check("ticked off: gone", #quests == 0)
D:SetSimulated(2781, true)
D:SetSimulated(2770, true)
check("two ticked", D:NumTicked() == 2)
D:ClearAll()
check("clear all", D:NumTicked() == 0)
D:SetOn(false)
check("debug off", not D:IsOn())

print(("%d passed, %d failed"):format(pass, fail))
