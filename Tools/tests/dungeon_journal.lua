-- The Dungeon Journal (2026-11-28): DungeonIndex, DungeonPlan, DungeonFocus,
-- DungeonRun - on the real dungeon list, FDJ loot and quest data.
local Q = AzerothAtlas.Modules.Quest
local C, Index, Plan, Focus, Run = Q.Catalog, Q.DungeonIndex, Q.DungeonPlan, Q.DungeonFocus, Q.DungeonRun
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end

-- 1. The index ---------------------------------------------------------------------
local list = Index:List()
check("dungeons listed", #list >= 30, #list)
local sorted = true
for i = 2, #list do if list[i].min < list[i - 1].min then sorted = false end end
check("ordered by level", sorted)
local wc, mara
for _, e in ipairs(list) do
    if e.name == "Wailing Caverns" then wc = e end
    if e.name == "Maraudon" then mara = e end
end
check("Wailing Caverns known", wc ~= nil and wc.data ~= nil)
check("Maraudon known", mara ~= nil and mara.data ~= nil)
local sm = Index.byInst[189]
check("Scarlet Monastery's four wings share an instance", sm and #sm == 4, sm and #sm)
check("a wing knows the others", sm and sm[1].wings == sm)
local lo, hi = Index:Levels(wc)
check("levels without the game's list: ours", lo == 15 and hi == 24, lo .. "-" .. hi)
check("Get by activity id", Index:Get(wc.id) == wc)

local cob = Index:BossFor(wc, 3669, nil)
check("boss by npc id", cob and cob.name == "Lord Cobrahn")
check("boss by name, any case", Index:BossFor(wc, nil, "lord cobrahn") == cob)
local e2, b2 = Index:BossForEncounter(586)
check("boss by encounter id", e2 == wc and b2 == cob)
check("boss loot", #Index:BossLoot(cob) >= 3, #Index:BossLoot(cob))
check("only that boss drops it", Index:OnlyDropper(wc, 6460) == cob)
check("a recipe is no proof of the boss", Index:OnlyDropper(wc, 252782) == nil)
local bosses = Index:Bosses(wc)
local trashListed = false
for _, b in ipairs(bosses) do if b.trash then trashListed = true end end
check("bosses without the trash entry", #bosses >= 6 and not trashListed, #bosses)

-- 2. The dungeon's quests and chains ---------------------------------------------------
PLAYER.level = 18
local goals, set = Index:Goals(wc)
check("Wailing Caverns has quests", #goals >= 4, #goals)
local ordered = true
for _, id in ipairs(goals) do
    local chain = Index:Chain(id)
    for i, step in ipairs(chain) do if step == id then ordered = false end end
    local _ = i
end
check("a quest is never its own chain step", ordered)

-- Dungeon Questie's lists (2026-11-28).
check("Dungeon Questie's quest added", set[1489] == true)
check("a quest added by hand from Dungeon Questie", set[3366] == true)
local dmWing
for _, e in ipairs(list) do if e.inst == 429 then dmWing = e break end end
local _, dmSet = Index:Goals(dmWing)
local dmAny = false
-- Dungeon Questie's whole-Dire Maul list (seed DungeonQuestsDGF.lua, ByInstance[429]).
for _, id in ipairs({ 5518, 5525, 5526, 5528, 7441, 7461, 7463, 7481, 7482, 7488, 7489, 7507, 7703 }) do
    if dmSet[id] then dmAny = true end
end
check("whole-dungeon list reaches a Dire Maul wing", dmAny)
check("pickup text from Dungeon Questie", Index:PickupText(wc, 5728) ~= nil or Index:DGFQuest(5728).pickup ~= nil)
local pm, px, py = Index:PickupPin(5728)
check("giver pin", pm == 1454 and px == 31.7, pm)

local plan = Plan:Evaluate(wc)
check("plan evaluated", plan ~= nil and plan.phase ~= nil, plan and plan.phase)
local valid = true
for _, r in ipairs(plan.quests) do if not Plan.LABELS[r.state] then valid = false end end
check("every quest has a known state", valid)
check("outside, not done: gather or ready", plan.phase == "gather" or plan.phase == "ready", plan.phase)
local mine = true
for _, r in ipairs(plan.quests) do if Plan:NotForMe(r.id) then mine = false end end
check("no other-faction quests", mine)
local pickups = 0
for step in pairs(plan.pickups) do
    pickups = pickups + 1
    local ok = C:IsAvailableNow(step, Plan:Opts())
    if not ok then valid = false end
end
check("something to pick up at 18", pickups > 0, pickups)
check("every pickup can be picked up", valid)

-- One of its quests in the log: held, shown in Dungeon mode.
local goal
for _, r in ipairs(plan.quests) do if r.state == "pickup" and r.step == r.id then goal = r.id break end end
check("a quest with no chain before it", goal ~= nil)
LOG[#LOG + 1] = { questID = goal, title = "goal", objectives = { { text = "x", finished = false } }, level = 18 }
LOG[#LOG + 1] = { questID = 99999901, title = "unrelated", objectives = {}, level = 18 }
Q.State.Serial = Q.State.Serial + 1
plan = Plan:Evaluate(wc)
local row
for _, r in ipairs(plan.quests) do if r.id == goal then row = r end end
check("in the log: packed", row and row.state == "packed", row and row.state)
check("allowed in Dungeon mode", plan.allow[goal] == true)
check("unrelated quest not allowed", not plan.allow[99999901])
check("held count", Plan:HeldCount(wc) >= 1)

-- 3. Focus -----------------------------------------------------------------------------
check("quests mode: nothing filtered", Focus:Allows(99999901) and not Focus:IsActive())
Focus:SetDungeon(wc.id, true)
check("a dungeon picked, still Quests mode", not Focus:IsActive())
Focus:SetMode("dungeon")
check("Dungeon mode on", Focus:IsActive())
check("its quest shows", Focus:Allows(goal))
check("other quests don't", not Focus:Allows(99999901))
local wasPhase = Focus:Phase()
Focus:SetManualReady(wc.id, true)
check("manual Ready", Focus:Phase() == "ready" or Focus:Phase() == "handin", wasPhase .. " -> " .. tostring(Focus:Phase()))
check("Ready: nothing more to pick up", next(Focus:PickupSet() or {}) == nil)
Focus:SetManualReady(wc.id, false)
local groups = Focus:GroupQuests({ Q.State:GetQuest(goal) })
check("tracker heading names the dungeon", groups[1] and groups[1].name:find("Wailing Caverns", 1, true) ~= nil,
    groups[1] and groups[1].name)
Focus:SetMode("quests")
check("back to Quests mode", Focus:Allows(99999901) and not Focus:IsActive())
LOG[#LOG] = nil
LOG[#LOG] = nil

-- 4. The run recorder ---------------------------------------------------------------------
check("positional format to pattern", (function()
    local p = Run.MakePattern("%2$s gets %1$d")
    local caps = { ("Bob gets 12"):match(p.pattern) }
    return p.order[1] == 2 and p.order[2] == 1 and caps[1] == "Bob" and caps[2] == "12"
end)())
check("time format", Run.FormatTime(75) == "1:15" and Run.FormatTime(3725) == "1:02:05")
check("money format", Run.FormatMoney(12345) == "1g 23s 45c" and Run.FormatMoney(99) == "99c")

UNITDIESOTHER = "%s dies."
COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
LOOT_ROLL_WON = "%s won: %s"
LOOT_ROLL_ROLLED_NEED = "Need Roll - %d for %s by %s"
LOOT_ROLL_ROLLED_GREED = "Greed Roll - %d for %s by %s"
LOOT_ROLL_NEED = "%s has selected Need for: %s"
INSTANCE_RESET_SUCCESS = "%s has been reset."
SERVER_T = 50000
function GetServerTime() return SERVER_T end
function UnitName() return "Tester" end
local XP = { xp = 1000, max = 5000, level = 18 }
function UnitXP() return XP.xp end
function UnitXPMax() return XP.max end
INST = 43
function IsInInstance() return INST ~= nil, INST and "party" or "none" end
function GetInstanceInfo() return "Wailing Caverns", "party", 1, "", 5, 0, false, INST end

check("XP over a level-up", (function()
    Run:XPDelta(4900, 5000, 18)
    return Run:XPDelta(150, 5200, 19) == 250
end)())

Run:CheckZone()
check("inside", Run:IsInside())
check("no run before the first kill", Run:Current() == nil)
Run:AddKill({ name = "Lord Cobrahn", boss = cob }, "corpse")
check("an old corpse starts no run", Run:Current() == nil)
local GUID = "Creature-0-1-43-77-3669-0001"
Run:OnEncounterEnd(586, "Lord Cobrahn", 1)
local run = Run:Current()
check("first kill starts the run", run ~= nil and run.entry == wc.id)
check("boss down", run and run.bosses["Lord Cobrahn"] ~= nil)
check("boss down on the map", Run:BossDownByNames(43, { "Lord Cobrahn" }) ~= nil)
check("another boss still up", Run:BossDownByNames(43, { "Mutanus the Devourer" }) == nil)
Run:OnChat("Lord Cobrahn dies, you gain 120 experience.")
Run:AddKill({ guid = GUID }, "guid")
check("one death told three ways counts once", #run.kills == 1 and run.trash == 0, #run.kills .. " kills, " .. run.trash .. " trash")
check("the kill learns its npc", run.kills[1].n == 3669)
NOW = NOW + 10
Run:OnChat("Deviate Slayer dies, you gain 40 experience.")
Run:OnChat("Deviate Slayer dies.")
check("trash, merged with its death line", run.trash == 1, run.trash)
NOW = NOW + 10
Run:OnChat("Deviate Slayer dies.")
check("a second one is another kill", run.trash == 2, run.trash)
-- 2026-11-29 (user: "live dungeon tracker is not counting trash mobs"):
-- inside, PARTY_KILL hides who died - still a kill, once.
issecretvalue = function(v) return v == "SECRET" end
NOW = NOW + 10
Run:OnEvent("PARTY_KILL", "SECRET", "SECRET")
check("hidden kill: counted as trash", run.trash == 3, run.trash)
Run:OnChat("Deviate Slayer dies, you gain 40 experience.")
check("hidden kill + its XP line: one kill", run.trash == 3, run.trash)
NOW = NOW + 10
Run:OnEvent("PARTY_KILL", "SECRET", "SECRET")
Run:OnEvent("PARTY_KILL", "SECRET", "SECRET")
Run:OnChat("Deviate Slayer dies, you gain 40 experience.")
Run:OnChat("Deviate Lasher dies, you gain 40 experience.")
check("two hidden kills at once + their XP lines: two kills", run.trash == 5, run.trash)
NOW = NOW + 10
Run:OnChat("Deviate Slayer dies, you gain 40 experience.")
Run:OnEvent("PARTY_KILL", "SECRET", "SECRET")
check("XP line first, then the hidden kill: one kill", run.trash == 6, run.trash)
issecretvalue = nil
-- 2026-11-29 (user: "we killed hukku ... its not tracking"): the XP line in a
-- group has the group bonus after it.
NOW = NOW + 10
local trashBeforeGroup = run.trash
Run:OnChat("Deviate Slayer dies, you gain 1,040 experience. (+104 exp group bonus)")
check("group XP line: a named kill", run.trash == trashBeforeGroup + 1 and run.kills[#run.kills].m == "Deviate Slayer"
    and run.kills[#run.kills].x == 1040, run.kills[#run.kills].m)
-- 2026-11-29 (user: the gold "not matching"): any coin gained inside counts,
-- however the chat line comes - not a vendor's.
do
    local MONEY = 1000
    GetMoney = function() return MONEY end
    Run:OnMoney()
    local m0 = run.money or 0
    MONEY = 1050
    Run:OnEvent("PLAYER_MONEY")
    check("gold: coin looted counts without a chat line", run.money == m0 + 50, run.money)
    Run:OnEvent("MERCHANT_SHOW")
    MONEY = 5000
    Run:OnEvent("PLAYER_MONEY")
    Run:OnEvent("MERCHANT_CLOSED")
    check("gold: not what you sell to a vendor", run.money == m0 + 50, run.money)
    MONEY = 5010
    Run:OnEvent("PLAYER_MONEY")
    check("gold: counting again after the vendor", run.money == m0 + 60, run.money)
    GetMoney = nil
end

-- XP from a kill
XP.xp = 1000
Run:XPDelta(1000, 5000, 18)
XP.xp = 1120
Run:OnXP()
check("XP counted", run.xp == 120, run.xp)

-- A drop, the rolls, the winner
local link = "|cff0070dd|Hitem:6460::::::::18:::::|h[Cobrahn's Grasp]|h|r"
Run:OnLootChat("Bob has selected Need for: " .. link)
Run:OnLootChat("Need Roll - 87 for " .. link .. " by Bob")
Run:OnLootChat("Need Roll - 12 for " .. link .. " by Tester")
Run:OnLootChat("Bob won: " .. link)
local drops = Run:DropsOf(run, "Lord Cobrahn")
check("drop put on its boss", #drops == 1, #drops)
local d = drops[1] or {}
check("winner", d.w == "Bob", d.w)
check("need", d.c == "need", d.c)
check("winning roll", d.n == 87, d.n)
check("everyone's rolls, best first", d.rolls and #d.rolls == 2 and d.rolls[1].name == "Bob")

-- A boss kill another Azeroth Atlas user in the group heard ("K"): taken
-- from the group channels only (Docs/Architecture/11-Addon-Messages.md).
do
    local MUT = "Mutanus the Devourer"
    Run:OnAddonMessage("AzerothAtlas1", "K|43|0|" .. MUT, "GUILD", "Bob-Realm")
    Run:OnAddonMessage("AzerothAtlas1", "K|43|0|" .. MUT, "WHISPER", "Bob-Realm")
    check("group kill: not from guild or whisper", run.bosses[MUT] == nil)
    Run:OnAddonMessage("AzerothAtlas1", "K|43|0|" .. MUT, "PARTY", "Bob-Realm")
    check("group kill: taken from the party", run.bosses[MUT] ~= nil)
    run.bosses[MUT] = nil   -- put back for the tests below
    for i = #run.kills, 1, -1 do
        if run.kills[i].b == MUT then table.remove(run.kills, i) end
    end
end

-- Leave and come back: the same run. A reset: a new one.
INST = nil
Run:CheckZone()
check("outside", not Run:IsInside())
SERVER_T = SERVER_T + 600
INST = 43
Run:CheckZone()
check("back within the hour: the same run carries on", Run:Current() == run, #Run:Runs())
NOW = NOW + 10
Run:OnChat("Deviate Slayer dies.")
check("still one run", #Run:Runs() == 1, #Run:Runs())
check("time outside logged", #run.outside == 1)
Run:OnSystem("Wailing Caverns has been reset.")
INST = nil
Run:CheckZone()
INST = 43
Run:CheckZone()
NOW = NOW + 10
Run:OnChat("Deviate Slayer dies.")
check("after a reset, a new run", Run:Current() ~= run and #Run:Runs() == 2, #Run:Runs())
check("the boss is up again", Run:BossDownByNames(43, { "Lord Cobrahn" }) == nil)
-- 2026-11-29 (user: "does not reset on its own after leaving a dungeon and
-- coming back to a fresh one, still showing old run with timer running").
do
    local U = {}
    local savedG, savedD, savedP = UnitGUID, UnitIsDead, UnitPlayerControlled
    UnitGUID = function(u) return U[u] and U[u].guid end
    UnitIsDead = function(u) return U[u] and U[u].dead or false end
    UnitPlayerControlled = function() return false end
    local copyRun = Run:Current()
    U.target = { guid = "Creature-0-1-43-500-3636-0009" }
    Run:NoteUnit("target")
    check("copy: learnt from a living mob", copyRun.zone == "1:500", copyRun.zone)
    -- out, and into a fresh copy (no reset message)
    INST = nil
    Run:CheckZone()
    SERVER_T = SERVER_T + 300
    INST = 43
    Run:CheckZone()
    check("copy: back in, the run carries on at first", Run:Current() == copyRun)
    U.target = { guid = "Creature-0-1-43-777-3636-0002" }
    Run:NoteUnit("target")
    check("copy: another copy - the old run is over", Run:Current() == nil and copyRun.closed == true)
    NOW = NOW + 10
    Run:OnChat("Deviate Slayer dies.")
    local fresh = Run:Current()
    check("copy: the next kill starts a new run", fresh ~= nil and fresh ~= copyRun)
    -- a boss of this run standing alive again: a fresh copy too
    Run:OnEncounterEnd(586, "Lord Cobrahn", 1)
    SERVER_T = SERVER_T + 120
    U.target = { guid = "Creature-0-1-43-777-3669-0001" }
    Run:NoteUnit("target")
    check("copy: a downed boss alive again - a new run", Run:Current() == nil and fresh.closed == true)
    -- a finished run you walked out of is over
    NOW = NOW + 10
    Run:OnChat("Deviate Slayer dies.")
    local done = Run:Current()
    done.finish = SERVER_T
    INST = nil
    Run:CheckZone()
    SERVER_T = SERVER_T + 60
    INST = 43
    Run:CheckZone()
    check("finished and left: going back in is a new run", Run:Current() == nil and done.closed == true)
    UnitGUID, UnitIsDead, UnitPlayerControlled = savedG, savedD, savedP
end
INST = nil
Run:CheckZone()

-- 4b. User reports, 2026-11-28 ---------------------------------------------------------------
check("Scarlet Monastery has its quest key", Index:Get(829).key == 435, Index:Get(829).key)
check("Dire Maul has its quest key", Q.Catalog:InstanceKey(429) == 234)
-- "it doesnt show the sm quest ive already done as completed": Final Passage
-- in the log means Test of Lore, before it, is done.
PLAYER.level = 40
local lib = Index:Get(829)
LOG[#LOG + 1] = { questID = 1394, title = "Final Passage", objectives = {}, level = 36 }
Q.State.Serial = Q.State.Serial + 1
local lp = Plan:Evaluate(lib)
local lore, passage
for _, r in ipairs(lp.quests) do if r.id == 1160 then lore = r end if r.id == 1394 then passage = r end end
-- 2026-11-28 ("hide the first parts of the chains that are done"): it folds
-- into the later quest instead of a row of its own.
check("an earlier quest of a held one folds into it", lore == nil and lp.folded[1160] == 1394 and passage ~= nil,
    lore and lore.state)
LOG[#LOG] = nil
Q.State.Serial = Q.State.Serial + 1

-- "for the sunken temple dungeon there is a priest quest it starts with
-- cenarion aid and moves into of course we know ... the journal shows
-- cenarion aid as done": Cenarion Aid done, Of Coursers We Know in the log.
do
    local st = Index:Get(810)
    local savedClass, savedFaction, savedLevel = PLAYER.class, PLAYER.faction, PLAYER.level
    PLAYER.class, PLAYER.level = "PRIEST", 52
    DONE[8254] = true
    LOG[#LOG + 1] = { questID = 8255, title = "Of Coursers We Know", objectives = { { text = "Healthy Courser Gland: 0/5", finished = false } }, level = 52 }
    Q.State.Serial = Q.State.Serial + 1
    local sp = Plan:Evaluate(st)
    local aid, morphaz
    for _, r in ipairs(sp.quests) do
        if r.id == 8254 then aid = r end
        if r.id == 8257 then morphaz = r end
    end
    check("ST: Cenarion Aid isn't a row of its own", aid == nil, aid and aid.state)
    check("ST: Blood of Morphaz is on its way, at the quest in the log", morphaz and morphaz.state == "chain" and morphaz.step == 8255,
        morphaz and (tostring(morphaz.state) .. " " .. tostring(morphaz.step)))
    DONE[8254] = nil
    LOG[#LOG] = nil
    Q.State.Serial = Q.State.Serial + 1
    PLAYER.class, PLAYER.faction, PLAYER.level = savedClass, savedFaction, savedLevel
end

-- Enemies (2026-11-28): Sunken Temple's trash, with the dangerous ones flagged.
do
    local st = Index:Get(810)
    local trash = Index:Trash(st)
    check("ST has its trash", #trash > 10, #trash)
    local doctor
    for _, m in ipairs(trash) do if m.name == "Atal'ai Witch Doctor" then doctor = m end end
    check("the Witch Doctor heals and hexes", doctor and doctor.danger.heal and doctor.danger.cc)
    check("dangerous trash first", trash[1] and next(trash[1].danger) ~= nil)
    local noBoss = true
    for _, m in ipairs(trash) do for _, b in ipairs(Index:Bosses(st)) do if b.name == m.name then noBoss = false end end end
    check("no boss among the trash", noBoss)
    local withAbil = 0
    for _, b in ipairs(Index:Bosses(st)) do if #Index:BossAbilities(b) > 0 then withAbil = withAbil + 1 end end
    check("ST's bosses have abilities", withAbil >= 3, withAbil)
    local fetish = false
    for _, m in ipairs(trash) do for _, it in ipairs(m.loot) do if it[1] == 6181 and it.quest then fetish = true end end end
    check("trash loot: the Fetish of Hakkar quest drop", fetish)
end

-- Black Guard Swordsmith (2026-12-03): Forever Dungeon Journal 3.0.1's new
-- Stratholme boss, optional, with its loot and its level range.
do
    local found, where
    for _, e in ipairs(Index:List()) do
        for _, b in ipairs(Index:Bosses(e)) do
            if b.npc == 11121 then found, where = b, e end
        end
    end
    check("Black Guard Swordsmith is in the journal", found ~= nil)
    check("... in a Stratholme entry", where and tostring(where.name):find("Stratholme") ~= nil, where and where.name)
    local loot = found and Index:BossLoot(found) or {}
    local skullcap = false
    for _, it in ipairs(loot) do if it[1] == 276434 then skullcap = true end end
    check("... with its loot (Black Guard Skullcap among 5)", #loot == 5 and skullcap, #loot)
    check("... level 61-62, optional", found and found.level == "61-62" and found.optional == true, found and found.level)
    -- 2026-12-03: what Wowhead and the guides add (the generator's FILL).
    local abil, danger = Index:BossAbilities(found or {})
    check("... his one ability: Dazed (Wowhead), no danger tag", #abil == 1 and abil[1].name == "Dazed" and abil[1].id == 1604
        and next(danger) == nil, #abil)
    local desc = found and Q.DungeonJournal:BossDescription(found) or ""
    check("... his card says how he's summoned", desc:find("Blacksmithing Plans", 1, true) ~= nil, desc)
    check("... and Corruption needs him", (AzerothAtlas.QuestData.DungeonQuestBosses or {})[5307] == "Black Guard Swordsmith")
    local main, service = false, false
    for _, qid in ipairs(AzerothAtlas.QuestData.DungeonGoals[816] or {}) do if qid == 5307 then main = true end end
    for _, qid in ipairs(AzerothAtlas.QuestData.DungeonGoals[1603] or {}) do if qid == 5307 then service = true end end
    check("... Corruption listed under the Service Gate, not the Main Gate", service and not main)
end

-- Podium's end screens onto our runs (2026-11-28).
do
    local Podium, Run = Q.DungeonPodium, Q.DungeonRun
    local r = Run:Runs()[1]
    PodiumCharDB = { history = { {
        kind = "pve", inst = tostring(r.inst) .. ":1", when = (r.last or r.start) + 30, title = r.name, sub = "3 bosses down",
        slots = {
            { name = "Bob", class = "WARRIOR", award = { id = "tank", name = "Unbreakable", desc = "Took the most hits" }, stat = "12,000 taken" },
            { name = "Tester", me = true, class = "PRIEST", award = { id = "heal", name = "Lifeline", desc = "Most healing" }, stat = "30,000 healed" },
        }, mid = 2,
    } } }
    check("Podium screen copied onto its run", Podium:Scan() and r.podium and #r.podium.awards == 2)
    check("the gold award first", r.podium and r.podium.awards[1].award == "Lifeline" and r.podium.awards[1].center)
    check("your awards", #Podium:MyAwards(r) == 1)
    check("a second scan changes nothing", not Podium:Scan())
    PodiumCharDB.history[1].when = -999999
    PodiumCharDB.history[1].t = 5
    Podium:Scan()
    check("a screen of no run of ours is left alone", r.podium.stamp ~= nil)
    PodiumCharDB = nil
end

-- 5. The journal tab, the tracker's panel, boss tooltips (on mock frames) -----------------
local DJ, Panel = Q.DungeonJournal, Q.DungeonPanel
local function ok(name, fn, ...)
    local good, err = pcall(fn, ...)
    check(name, good, not good and err or nil)
end
Q.Core.Say = function() end
ok("journal builds", function() DJ:Build(NEW_FRAME()) end)
-- "default dungeon it shows me is sm lib but im lvl 50 its grey to me"
PLAYER.level = 50
local fd = Q.Core:Char("DungeonFocus")
local savedD, savedJ = fd.dungeon, fd.journal
fd.dungeon, fd.journal = nil, nil
local def = DJ:Entry()
fd.dungeon, fd.journal = savedD, savedJ
local dlo, dhi = Index:Levels(def)
check("at 50 the default dungeon is in range", dlo <= 50 and dhi >= 50, def.name)
check("SM Library is grey at 50", DJ:IsGrey(Index:Get(829)) and not DJ:Visible(Index:Get(829)))
PLAYER.level = 18
DJ.OpenBosses = DJ.OpenBosses or {}
Q.DungeonFocus:SetJournal(wc.id)
ok("journal renders a dungeon", function() DJ:Render() end)
check("journal shows rows", #DJ.Rows > 5, #DJ.Rows)
-- every boss opened: its loot rows
for _, b in ipairs(Index:Bosses(wc)) do DJ.OpenBosses[b.name] = true end
ok("journal renders open loot", function() DJ:Render() end)
-- 2026-11-28: the five tabs.
local function kindsOf()
    local k = {}
    for _, r in ipairs(DJ.Rows) do if r.kind and r.shownNow then k[r.kind] = (k[r.kind] or 0) + 1 end end
    return k
end
local realAcquire = DJ.AcquireRow
DJ.AcquireRow = function(self, i)
    local r = realAcquire(self, i)
    r.shownNow = true
    return r
end
local function renderTab(id)
    for _, r in ipairs(DJ.Rows) do r.shownNow = nil end
    DJ:SetTab(id)
    return kindsOf()
end
local kinds = renderTab("overview")
check("overview: quest, boss and item rows", (kinds.quest or 0) > 0 and (kinds.boss or 0) > 0 and (kinds.item or 0) > 0, kinds)
check("overview: a link to the runs", (kinds["goto"] or 0) >= 1)
kinds = renderTab("quests")
check("quests tab: quest cards", (kinds.quest or 0) > 0 and not kinds.boss)
kinds = renderTab("enemies")
check("enemies tab: bosses with their loot", (kinds.boss or 0) > 0 and (kinds.item or 0) > (kinds.boss or 0))
check("enemies tab: abilities and trash", (kinds.spell or 0) > 0 and (kinds.mob or 0) > 0, kinds)
check("enemies tab: folds", (kinds.fold or 0) > 0)
kinds = renderTab("loot")
local allItems = kinds.item or 0
check("loot tab: every item", allItems > 0)
Q.Core:Char("DungeonFocus").lootFilter = "recipe"
kinds = renderTab("loot")
check("loot filter narrows the list", (kinds.item or 0) < allItems, kinds.item)
Q.Core:Char("DungeonFocus").lootFilter = nil
Q.Core:Char("DungeonFocus").lootBlue = true
kinds = renderTab("loot")
check("Blue+ narrows the list", (kinds.item or 0) < allItems, kinds.item)
Q.Core:Char("DungeonFocus").lootBlue = nil
kinds = renderTab("runs")
check("the run is listed", (kinds.run or 0) >= 1, kinds.run)
for _, r in ipairs(DJ.Rows) do if r.kind == "run" and r.shownNow and r.run == run then DJ:RowClick(r, "LeftButton") break end end
-- 2026-11-29 (user: "instead of showing all the info below like a
-- collapsable show it to the side like the quest text does"): a click
-- shows the run in the panel beside the journal, not under it.
local listed = kindsOf()
check("a run's details aren't under it", (listed.note or 0) == (kinds.note or 0), listed.note)
local panelUp = true
rawset(DJ.RunFrm, "Show", function() panelUp = true end)
rawset(DJ.RunFrm, "Hide", function() panelUp = false end)
check("a click shows the run beside the journal", DJ.ShownRun == run and DJ.RunFrm ~= nil)
local side = {}
for _, r in ipairs(DJ.RunFrm.host.Rows) do if r.shownNow and r.kind then side[r.kind] = (side[r.kind] or 0) + 1 end end
check("the side panel has its summary and kills", (side.note or 0) >= 2, side.note)
local summary
for _, r in ipairs(DJ.RunFrm.host.Rows) do if r.shownNow and r.kind == "note" then summary = r.text:GetText() break end end
check("the side panel: deaths, trash, gold, loot value", summary and summary:find("Deaths") and summary:find("Trash")
    and summary:find("Gold") and summary:find("Loot value"), summary)
for _, r in ipairs(DJ.Rows) do if r.kind == "run" and r.shownNow and r.run == run then DJ:RowClick(r, "LeftButton") break end end
check("the same run again closes it", DJ.ShownRun == nil and not panelUp)
for _, r in ipairs(DJ.Rows) do if r.kind == "run" and r.shownNow and r.run == run then DJ:RowClick(r, "LeftButton") break end end
check("a click opens it again", DJ.ShownRun == run and panelUp)
renderTab("loot")
check("another tab closes it", DJ.ShownRun == nil and not panelUp)
for _, tab in ipairs({ "overview", "quests", "enemies", "loot", "runs" }) do
    renderTab(tab)
    ok("every row's tooltip and click on " .. tab, function()
        for _, r in ipairs(DJ.Rows) do
            if r.kind and r.shownNow and r.kind ~= "run" and r.kind ~= "goto" and r.kind ~= "section" and r.kind ~= "fold" then
                DJ:RowEnter(r)
            end
        end
    end)
end
DJ.AcquireRow = realAcquire
DJ:SetTab("bosses")
check("the old Bosses tab opens as Enemies", DJ:Tab() == "enemies")
DJ:SetTab("overview")
check("why: an earlier quest", DJ:WhyText("needs quest 1160"):find("Test of Lore", 1, true) ~= nil, DJ:WhyText("needs quest 1160"))
check("why: a profession", DJ:WhyText("needs profession 171") == "Needs Alchemy.")
-- 2026-12-03: State Secrets wants the Document Box in the bags or bank.
check("why: an item to own", DJ:WhyText("needs item 274041"):find("in your bags or bank", 1, true) ~= nil,
    DJ:WhyText("needs item 274041"))
check("why: nothing known", DJ:WhyText(nil):find("no reason", 1, true) ~= nil)
check("Classify: armor / weapon / recipe", DJ.Classify("Waist, Mail") == "armor" and select(2, DJ.Classify("One-Hand, Sword")) == "Sword"
    and DJ.Classify("Pattern: Black Silk Pack") == "recipe")
-- Quest chain pages in the dropdown.
local chains = Index:Chains()
check("FDJ's chain pages are indexed", #chains >= 4, #chains)
local bag
for _, c in ipairs(chains) do if c.name == "Cozy Sleeping Bag" then bag = c end end
check("Cozy Sleeping Bag is a chain page", bag and bag.chain and #(bag.data.quests or {}) > 0)
if bag then
    Q.DungeonFocus:SetJournal(bag.id)
    ok("a chain page renders", function() DJ:Render() end)
    check("a chain page keeps to Overview / Quests", DJ:Tab() == "overview" or DJ:Tab() == "quests")
    DJ:SetTab("loot")
    check("a chain page has no loot tab", DJ:Tab() == "quests")
    DJ:SetTab("overview")
    Q.DungeonFocus:SetJournal(wc.id)
end
check("QuestInfo has FDJ's objective", (Index:QuestInfo(1486) or {}).objective ~= nil or (Index:QuestInfo(914) or {}).objective ~= nil)
ok("boss tooltip after the kill shows the drop", function()
    GameTooltip.texts = {}
    DJ:AddBossTooltip(GameTooltip, { entry = wc, boss = cob, run = run })
    local all = table.concat(GameTooltip.texts, "\n")
    assert(all:find("Cobrahn's Grasp", 1, true), all)
end)
ok("boss tooltip before a kill lists loot", function()
    GameTooltip.texts = {}
    DJ:AddBossTooltip(GameTooltip, { inst = 43, names = { "Mutanus the Devourer" } })
    assert(#GameTooltip.texts > 0)
end)
ok("dungeon menu", function() DJ:OpenDungeonMenu(NEW_FRAME()) end)
local menu = MENUS[#MENUS] or {}
check("menu hides dungeons out of range at 18", #menu > 2 and #menu < #list + 1, #menu .. " of " .. #list)
Q.Core:Char("DungeonFocus").showAll = true
DJ:OpenDungeonMenu(NEW_FRAME())
check("Show all lists every dungeon and the chains", #MENUS[#MENUS] == #list + 2 + (#Index:Chains() > 0 and #Index:Chains() + 1 or 0), #MENUS[#MENUS])
Q.Core:Char("DungeonFocus").showAll = nil
for _, e in ipairs(list) do
    ok("journal renders " .. e.name, function() Q.DungeonFocus:SetJournal(e.id); DJ:Render() end)
end
Q.DungeonFocus:SetJournal(wc.id)

-- The tracker panel, gathering and in a run.
local rows = {}
local function addRow(dp, font, text, dist)
    local r = NEW_FRAME()
    r.dp, r.text, r.active = dp, NEW_FRAME(), NEW_FRAME()
    r.label = text
    rows[#rows + 1] = r
    return r
end
Focus:SetDungeon(wc.id, true)
Focus:SetMode("dungeon")
ok("panel renders outside", function() Panel:Render(addRow, 230) end)
check("panel: header first", rows[1] and rows[1].dp.what == "header")
ok("panel rows' tooltips and clicks", function()
    for _, r in ipairs(rows) do Panel:Enter(r) end
    for _, r in ipairs(rows) do if r.dp.what ~= "header" then Panel:Click(r, "LeftButton") end end
end)
INST = 43
Run:CheckZone()
NOW = NOW + 10
Run:OnEncounterEnd(586, "Lord Cobrahn", 1)
rows = {}
ok("panel renders in a run", function() Panel:Render(addRow, 230) end)
local inTracker = false
for _, r in ipairs(rows) do
    if r.dp.what == "boss" or r.dp.what == "run" or r.dp.what == "rare" then inTracker = true end
end
-- 2026-11-29 (user: "the active run dungeon tracker should be in its own
-- window not the regular tracker ... look similar to the one in dungeon
-- journal"): the Dungeon Run window, drawn with the journal's rows.
check("tracker: the run isn't in it any more", not inTracker)
local RW = Q.DungeonRunWindow
-- 2026-11-29 (user: "style the live dungeon tracker way more like dungeon
-- journal, this is too much - portraits only, info on hover").
local function runWindowRows()
    local win = NEW_FRAME()
    win.content = NEW_FRAME()
    win.GetWidth = function() return 230 end
    win.SetTitle = function(_, t) win._title = t end
    win.SetHeight = function(_, h) win._h = h end
    RW.Win, RW.Btns, RW.Strips = win, nil, {}
    RW.Stats = NEW_FRAME()
    RW.TimeL, RW.TimeV = NEW_FRAME(), NEW_FRAME()
    RW.XPL, RW.XPV = NEW_FRAME(), NEW_FRAME()
    RW.GoldL, RW.GoldV = NEW_FRAME(), NEW_FRAME()
    RW.TrashL, RW.TrashV = NEW_FRAME(), NEW_FRAME()
    RW.TrashV.SetText = function(f, v) rawset(f, "_t", v) end
    RW.LootL, RW.LootV = NEW_FRAME(), NEW_FRAME()
    RW.LootV.SetText = function(f, v) rawset(f, "_t", v) end
    RW.Line = NEW_FRAME()
    local ok, err = pcall(RW.Render, RW)
    local L = RW.Last or { main = {}, groups = {}, rares = {} }
    local out = { ok = ok, err = err, L = L, bosses = {}, count = RW.Count or 0, title = win._title, h = win._h,
        trash = rawget(RW.TrashV, "_t"), loot = rawget(RW.LootV, "_t") }
    for _, p in ipairs(L.main) do out.bosses[p.boss.name] = p end
    for _, p in ipairs(L.rares) do out.bosses[p.boss.name] = p end
    for _, g in ipairs(L.groups) do for _, p in ipairs(g.pins) do out.bosses[p.boss.name] = p end end
    return out
end
check("run window: wanted inside", RW:Wanted())
local rw = runWindowRows()
check("run window: draws", rw.ok, tostring(rw.err))
check("run window: titled with the dungeon and bosses down",
    rw.title and rw.title:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):find("^Wailing Caverns  %d+/%d+$") ~= nil, rw.title)
check("run window: a portrait for each boss", #rw.L.main >= 6 and rw.count >= #rw.L.main, #rw.L.main)
check("run window: Cobrahn down", rw.bosses["Lord Cobrahn"] and rw.bosses["Lord Cobrahn"].down == true)
check("run window: its height fits", rw.h and rw.h > 60, rw.h)
-- 2026-11-29 (user: "keep the trash mob count", "add a reset button").
check("run window: the trash count", rw.trash == tostring(Run:Current().trash or 0), rw.trash)
check("run window: title in the tracker's Dungeon-mode blue", rw.title and rw.title:find("^|cff66b3ff") ~= nil, rw.title)
-- 2026-11-29 (user: "add loot value, separate it from gold").
do
    local savedGII = C_Item and C_Item.GetItemInfo
    C_Item = C_Item or {}
    C_Item.GetItemInfo = function(id)
        local price = ({ [2589] = 13, [4306] = 150 })[id]
        return "x", nil, 1, 1, 1, "", "", 20, "", "", price
    end
    local cur = Run:Current()
    local coinBefore = cur.money or 0
    LOOT_ITEM_SELF, LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %s.", "You receive loot: %sx%d."
    Run.ResetPatterns()
    Run:OnLootChat(LOOT_ITEM_SELF_MULTIPLE:format("|cffffffff|Hitem:2589::::::::::::|h[Linen Cloth]|h|r", 3))
    Run:OnLootChat(LOOT_ITEM_SELF:format("|cffffffff|Hitem:4306::::::::::::|h[Silk Cloth]|h|r"))
    check("loot value: what the items sell for", Run:LootValue(cur) == 3 * 13 + 150, Run:LootValue(cur))
    check("loot value: apart from coin", (cur.money or 0) == coinBefore)
    local rw3 = runWindowRows()
    check("run window: loot value shown", rw3.loot == Run.FormatMoney(3 * 13 + 150), rw3.loot)
    C_Item.GetItemInfo = savedGII
end
-- 2026-11-29 (user: wanted gear "grey them out" once the boss is down,
-- "red" when it dropped, "gold" when we won).
do
    local Wish = Q.DungeonWishlist
    local cur = Run:Current()
    local cob = Index:BossFor(wc, nil, "Lord Cobrahn")
    local other = Index:BossFor(wc, nil, "Lady Anacondra")
    local cobIt, otherIt = cob.loot[1], other.loot[1]
    Wish:Add(cobIt, wc.id, cob.name)
    Wish:Add(otherIt, wc.id, other.name)
    cur.bosses[other.name] = nil
    local saved = cur.drops
    cur.drops = {}
    check("want: Cobrahn down, not dropped: grey", Wish:State(Wish:Get(cobIt[1]), cur, wc.inst) == "missed",
        tostring(Wish:State(Wish:Get(cobIt[1]), cur, wc.inst)))
    check("want: its boss still up: nothing yet", Wish:State(Wish:Get(otherIt[1]), cur, wc.inst) == nil)
    cur.drops = { { id = cobIt[1], b = cob.name, w = "Bob" } }
    check("want: dropped to someone else: red", Wish:State(Wish:Get(cobIt[1]), cur, wc.inst) == "dropped")
    cur.drops = { { id = cobIt[1], b = cob.name, w = Run.PlayerName() } }
    check("want: won: gold", Wish:State(Wish:Get(cobIt[1]), cur, wc.inst) == "won")
    local L = RW:Layout(wc, cur)
    local inWin = {}
    for _, it in ipairs(L.wanted) do inWin[it.wish.id] = it.state end
    check("run window: the wanted loot, with its state", inWin[cobIt[1]] == "won" and inWin[otherIt[1]] == nil
        and #L.wanted >= 2, #L.wanted)
    local rw4 = runWindowRows()
    check("run window: draws the wanted loot", rw4.ok, tostring(rw4.err))
    -- Looted: off the list, but this run still shows it, in gold.
    Wish.patterns = nil
    LOOT_ITEM_SELF = "You receive loot: %s."
    local link = "|cff1eff00|Hitem:" .. cobIt[1] .. "::::::::18:::::|h[x]|h|r"
    cur.drops = {}
    Wish:OnLootChat("You receive loot: " .. link .. ".")
    check("want: looted - off the list", not Wish:IsWanted(cobIt[1]))
    local still
    for _, w in ipairs(Wish:RunList(wc.id, cur)) do if w.id == cobIt[1] then still = Wish:State(w, cur, wc.inst) end end
    check("want: looted - still shown this run, gold", still == "won", tostring(still))
    cur.drops = saved
    Wish:Remove(otherIt[1])
    Q.Core:Char("DungeonWishlist").got = {}
end
ok("run window: portraits' tooltips and clicks", function()
    for _, b in ipairs(RW.Btns or {}) do
        b:GetScript("OnEnter")(b)
    end
end)
RW.Closed = true
check("run window: closed stays closed inside", not RW:Wanted())
RW.Closed = nil
local savedOpt = Q.Core.Opt
Q.Core.Opt = function(self2, k) if k == "DungeonRunPanel" then return false end return savedOpt(self2, k) end
check("run window: off with the option", not RW:Wanted())
Q.Core.Opt = savedOpt

-- Rares (2026-11-28, "the dungeon journal tracker does not accurately track
-- rares ... pop up a window like rare scanner"), inside Wailing Caverns.
do
    local Rares = Q.DungeonRares
    local UNITS = {}
    local savedGUID, savedName = UnitGUID, UnitName
    local saved = { UnitExists, UnitClassification, UnitIsDead, UnitIsPlayer, UnitCanAttack, UnitLevel, InCombatLockdown }
    UnitExists = function(u) return UNITS[u] ~= nil end
    UnitGUID = function(u) return UNITS[u] and UNITS[u].guid end
    UnitName = function(u) return UNITS[u] and UNITS[u].name end
    UnitClassification = function(u) return UNITS[u] and UNITS[u].class or "normal" end
    UnitIsDead = function(u) return UNITS[u] and UNITS[u].dead or false end
    UnitIsPlayer = function() return false end
    UnitCanAttack = function() return true end
    UnitLevel = function() return 20 end
    local combat = false
    InCombatLockdown = function() return combat end
    local said = {}
    local savedSay = Q.Core.Say
    Q.Core.Say = function(fmt, ...) said[#said + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
    local f = Rares:CreatePopup()
    f.attrs = {}
    f.SetAttribute = function(self, k, v) self.attrs[k] = v end
    Rares:Reset()
    local dragon = Index:BossFor(wc, 5912)
    check("rares: the Deviate Faerie Dragon is one", dragon and dragon.rare)
    check("rares: not seen yet", Rares:State(dragon) == nil)
    -- Its nameplate comes up.
    UNITS.nameplate3 = { guid = "Creature-0-1-43-77-5912-0009", name = "Deviate Faerie Dragon", class = "rareelite" }
    Rares:Consider("nameplate3", "nameplate")
    check("rares: nearby", Rares:State(dragon) == "near")
    check("rares: told", said[#said] and said[#said]:find("Rare nearby: Deviate Faerie Dragon", 1, true) ~= nil, said[#said])
    check("rares: the window targets it", f.rareName == "Deviate Faerie Dragon"
        and f.attrs.macrotext1 == "/cleartarget\n/targetexact Deviate Faerie Dragon", f.attrs.macrotext1)
    local n = #said
    Rares:Consider("nameplate3", "nameplate")
    check("rares: told once", #said == n)
    -- Its plate goes: seen, not nearby.
    UNITS.nameplate3 = nil
    Rares:Sweep()
    Rares.near["Deviate Faerie Dragon"].clock = -100
    Rares:Sweep()
    check("rares: seen after it's out of sight", Rares:State(dragon) == "seen")
    -- A secret GUID: matched by its name instead.
    Rares:Reset()
    UNITS.target = { guid = nil, name = "Deviate Faerie Dragon" }
    Rares:Consider("target", "target")
    check("rares: found by name when the GUID is hidden", Rares:State(dragon) == "near")
    UNITS.target = nil
    -- One the lists don't know, but the game calls rare: learned, and its
    -- kill is a rare kill.
    Rares:Reset()
    combat = true
    UNITS.nameplate4 = { guid = "Creature-0-1-43-77-99001-0001", name = "Mystery Raptor", class = "rare" }
    Rares:Consider("nameplate4", "nameplate")
    local mystery = Rares:LearnedRecord(43, 99001)
    check("rares: learned from the game", mystery and mystery.name == "Mystery Raptor")
    local inList = false
    for _, b in ipairs(Rares:Known(wc)) do if b == mystery then inList = true end end
    check("rares: listed with the dungeon's rares", inList)
    check("rares: in combat the window waits", f.rareName ~= "Mystery Raptor" and Rares.pending ~= nil)
    combat = false
    Rares:OnCombatEnd()
    check("rares: after the fight it opens", f.rareName == "Mystery Raptor"
        and f.attrs.macrotext1 == "/cleartarget\n/targetexact Mystery Raptor")
    local trashBefore = Run:Current().trash
    Run:AddKill({ guid = "Creature-0-1-43-77-99001-0001", name = "Mystery Raptor" }, "guid")
    check("rares: a learned rare's kill is a rare kill", Run:Current().bosses["Mystery Raptor"] ~= nil
        and Run:Current().trash == trashBefore)
    check("rares: killed", Rares:State(mystery) == "killed")
    -- The Dungeon Run window shows them all, killed ones ticked.
    local rw2 = runWindowRows()
    check("run window: every rare", rw2.bosses["Deviate Faerie Dragon"] ~= nil and rw2.bosses["Mystery Raptor"] ~= nil)
    check("run window: a killed rare is down", rw2.bosses["Mystery Raptor"] and rw2.bosses["Mystery Raptor"].down == true)
    -- Out in the world (2026-11-28, "enable rare scanning across the entire map").
    local savedInside, savedMap = Run.IsInside, C_Map
    Run.IsInside = function() return false end
    C_Map = { GetBestMapForUnit = function() return 1429 end,
        GetPlayerMapPosition = function() return { x = 0.70, y = 0.10 } end }
    Rares:Reset()
    local db = AzerothAtlasRareDB
    check("world: rare data loaded", db and db.Npcs[61] and db.Zones[1429] and db.Zones[1429][61])
    local thuros = Rares:WorldRecord(61)
    check("world: a record from the data", thuros and thuros.name == "Thuros Lightfingers" and thuros.world)
    check("world: found by name too", Rares:WorldRecord(nil, "thuros lightfingers") == thuros)
    UNITS.nameplate5 = { guid = "Creature-0-1-0-12-61-0001", name = "Thuros Lightfingers", class = "rare" }
    n = #said
    Rares:Consider("nameplate5", "nameplate")
    check("world: nearby", Rares:State(thuros) == "near")
    check("world: told", #said == n + 1 and said[#said]:find("Thuros", 1, true) ~= nil, said[#said])
    check("world: popup targets it", f.rareName == "Thuros Lightfingers"
        and f.attrs.macrotext1 == "/cleartarget\n/targetexact Thuros Lightfingers")
    local st = Rares:WorldStatus(thuros)
    check("world: where it was seen", st and st.map == 1429 and st.x == 70 and st.y == 10)
    local learnedSpot = Rares:LearnedSpots(1429)
    check("world: a sighting away from its spawns is learned", learnedSpot and learnedSpot[61] and learnedSpot[61][1] == 70)
    Rares:Consider("nameplate5", "nameplate")
    check("world: told once while in sight", #said == n + 1)
    UNITS.nameplate5.dead = true
    Rares:Consider("nameplate5", "nameplate")
    check("world: killed", Rares:State(thuros) == "killed")
    UNITS.nameplate5 = nil
    -- One the data doesn't have, the game calls rare elite: learned.
    UNITS.nameplate6 = { guid = "Creature-0-1-0-12-99555-0001", name = "Forever Beast", class = "rareelite" }
    Rares:Consider("nameplate6", "nameplate")
    local beast = Rares:WorldRecord(99555)
    check("world: learned", beast and beast.learned and beast.elite)
    UNITS.nameplate6 = nil
    -- Not a rare: nothing.
    UNITS.nameplate7 = { guid = "Creature-0-1-0-12-299-0001", name = "Young Wolf", class = "normal" }
    check("world: a normal mob isn't one", Rares:Consider("nameplate7", "nameplate") == nil)
    UNITS.nameplate7 = nil
    ok("world: tooltip", function()
        local tt = setmetatable({}, { __index = function() return function() end end })
        Rares:WorldTooltip(tt, thuros)
        Rares:WorldTooltip(tt, beast)
    end)
    local savedOpt = Q.Core.Opt
    Q.Core.Opt = function(self, k) if k == "RareScanWorld" then return false end return savedOpt(self, k) end
    UNITS.nameplate8 = { guid = "Creature-0-1-0-12-79-0001", name = "Narg the Taskmaster", class = "rare" }
    check("world: off in settings", Rares:Consider("nameplate8", "nameplate") == nil)
    Q.Core.Opt = savedOpt
    UNITS.nameplate8 = nil
    Run.IsInside, C_Map = savedInside, savedMap
    local ws = Rares.WorldStore()
    ws.world, ws.status, ws.spots = {}, {}, {}
    Q.Core.Say = savedSay
    UnitGUID, UnitName = savedGUID, savedName
    UnitExists, UnitClassification, UnitIsDead, UnitIsPlayer, UnitCanAttack, UnitLevel, InCombatLockdown =
        saved[1], saved[2], saved[3], saved[4], saved[5], saved[6], saved[7]
    Q.Core:Char("DungeonRares").learned = {}
    Rares:Reset()
end
ok("panel boss tooltip", function() for _, r in ipairs(rows) do Panel:Enter(r) end end)
INST = nil
Run:CheckZone()

-- Wanted loot (2026-11-28): tick it, it's on the tracker, a roll for it
-- alerts, tells the group and pops the Need window; looting it takes it off.
do
    local Wish = Q.DungeonWishlist
    local cobLoot = Index:BossLoot(cob)[1]
    Wish:Toggle(cobLoot, wc.id, cob.name)
    check("wanted: ticked on", Wish:IsWanted(cobLoot[1]) and Wish:Count(wc.id) == 1)
    rows = {}
    Panel:Render(addRow, 230)
    local wishRow
    for _, r in ipairs(rows) do if r.dp.what == "wish" then wishRow = r end end
    check("wanted: not in the top panel", wishRow == nil)
    -- 2026-11-29 (user: "wanted loot list should be at the bottom of the tracker").
    rows = {}
    Panel:RenderAfter(addRow, 230)
    for _, r in ipairs(rows) do if r.dp.what == "wish" then wishRow = r end end
    check("wanted: at the bottom of the tracker", wishRow ~= nil and wishRow.dp.wish.id == cobLoot[1] and rows[#rows] == wishRow)
    check("wanted: room kept for it", Panel:AfterRows() >= 2, Panel:AfterRows())
    ok("wanted: tracker row tooltip", function() Panel:Enter(wishRow) end)
    local said, sounds = {}, 0
    local savedSay = Q.Core.Say
    Q.Core.Say = function(fmt, ...) said[#said + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
    PlaySound = function() sounds = sounds + 1 end
    local sent = {}
    SendChatMessage = function(text, ch) sent[#sent + 1] = { text, ch } end
    IsInGroup = function() return true end
    IsInRaid = function() return false end
    local link = "|cff1eff00|Hitem:" .. cobLoot[1] .. "::::::::18:::::|h[" .. tostring(cobLoot[4]) .. "]|h|r"
    GetLootRollItemLink = function(id) return id == 7 and link or nil end
    GetLootRollItemInfo = function() return "tex", "name", 1, 2, false, true, true end
    local rolled
    RollOnLoot = function(id, kind) rolled = { id, kind } end
    Wish:OnRoll(7, 60000)
    check("wanted: a sound", sounds == 1)
    check("wanted: a chat alert", said[1] and said[1]:find("roll Need", 1, true) ~= nil, said[1])
    check("wanted: the group is told", sent[1] and sent[1][2] == "PARTY" and sent[1][1]:find("Rolling Need", 1, true) ~= nil)
    check("wanted: the window has its roll", Wish.Frm and Wish.Frm.rollID == 7)
    Wish.Frm.need:GetScript("OnClick")()
    check("wanted: Need rolls need", rolled and rolled[1] == 7 and rolled[2] == 1)
    Wish:OnRoll(7, 60000)
    check("wanted: one alert per roll", sounds == 1)
    GetLootRollItemLink = function() return "|cff1eff00|Hitem:999999::::::::18:::::|h[Junk]|h|r" end
    Wish:OnRoll(8, 60000)
    check("wanted: other items don't alert", sounds == 1)
    LOOT_ITEM_SELF = "You receive loot: %s."
    Wish.patterns = nil
    Wish:OnLootChat("Bob receives loot: " .. link .. ".")
    check("wanted: someone else's loot keeps it", Wish:IsWanted(cobLoot[1]))
    Wish:OnLootChat("You receive loot: " .. link .. ".")
    check("wanted: looting it takes it off", not Wish:IsWanted(cobLoot[1]))
    Q.Core.Say = savedSay
    SendChatMessage, IsInGroup, IsInRaid, GetLootRollItemLink, GetLootRollItemInfo, RollOnLoot = nil, nil, nil, nil, nil, nil
    -- The loot tab's Wanted filter.
    Wish:Toggle(cobLoot, wc.id, cob.name)
    Q.Core:Char("DungeonFocus").lootFilter = "wanted"
    for _, r in ipairs(DJ.Rows) do r.shownNow = nil end
    local realAcquire2 = DJ.AcquireRow
    DJ.AcquireRow = function(self, i) local r = realAcquire2(self, i); r.shownNow = true; return r end
    DJ:SetTab("loot")
    local n = 0
    for _, r in ipairs(DJ.Rows) do if r.shownNow and r.kind == "item" then n = n + 1 end end
    check("Wanted filter: only the wanted item", n == 1, n)
    DJ.AcquireRow = realAcquire2
    Q.Core:Char("DungeonFocus").lootFilter = nil
    Wish:Remove(cobLoot[1])
    DJ:SetTab("overview")
end
Focus:SetMode("quests")

-- Where to pick quests up, and the dungeon's own pickups apart (2026-11-28,
-- "(zone - subzone)"; "separate out ... quests that are picked up in dungeon").
do
    local savedMap = C_Map
    AzerothAtlas.Map.AreaLabels = AzerothAtlas.Map.AreaLabels or {}
    local savedLabels = AzerothAtlas.Map.AreaLabels[1429]
    AzerothAtlas.Map.AreaLabels[1429] = { { 87, 42.0, 65.0, 10, 10 }, { 88, 70.0, 80.0, 6, 6 } }
    C_Map = { GetMapInfo = function(m) return m == 1429 and { name = "Elwynn Forest" } or nil end,
        GetAreaInfo = function(id) return ({ [87] = "Goldshire", [88] = "Tower of Azora" })[id] end }
    local Index = Q.DungeonIndex
    check("place: zone - subzone", Index.PlaceName(1429, 43, 66) == "Elwynn Forest - Goldshire", Index.PlaceName(1429, 43, 66))
    check("place: the nearest subzone", Index.PlaceName(1429, 66, 77) == "Elwynn Forest - Tower of Azora", Index.PlaceName(1429, 66, 77))
    check("place: far from any, just the zone", Index.PlaceName(1429, 10, 10) == "Elwynn Forest", Index.PlaceName(1429, 10, 10))
    AzerothAtlas.Map.AreaLabels[1429] = savedLabels
    C_Map = savedMap
    -- A dungeon with a quest picked up inside: its own section.
    local found
    for _, e in ipairs(Index:List()) do
        local pl = Plan:Evaluate(e)
        for _, r in ipairs(pl and pl.quests or {}) do
            if r.state == "inside" then found = e break end
        end
        if found then break end
    end
    if found then
        DJ:Open(found.id)
        DJ:SetTab("quests")
        local headers = {}
        ok("journal: renders with an inside quest", function() DJ:Render() end)
        for _, r in ipairs(DJ.Rows or {}) do
            if r.kind == "section" and r.shownNow and r.section then headers[r.section] = true end
        end
        local list = {}
        for k in pairs(headers) do list[#list + 1] = k end
        local inside = false
        for k in pairs(headers) do if k:find("inside$") then inside = true end end
        check("journal: quests picked up inside have their own section", inside, found.name .. ": " .. table.concat(list, ","))
    else
        check("some dungeon has a quest picked up inside", false)
    end
end

-- Clicks and menus like the Quest Journal's; item links; mob info to chat
-- (2026-11-28).
do
    local M = Q.Menu
    local shown
    local savedShow = M.Show
    -- The menu itself: what it would list.
    for i = 1, 60 do
        local n, v = debug.getupvalue(M.OpenAny, i)
        if not n then break end
        if n == "show" then
            debug.setupvalue(M.OpenAny, i, function(title, items) shown = { title = title, items = items } end)
            break
        end
    end
    local function labels()
        local out = {}
        for _, it in ipairs(shown and shown.items or {}) do out[#out + 1] = it[1] end
        return table.concat(out, " | ")
    end
    -- A quest not in the log: right-click opens its menu.
    local notInLog
    for _, r in ipairs(Plan:Evaluate(wc).quests) do
        if not Q.State:IsInLog(r.id) then notInLog = r.id break end
    end
    if notInLog then
        shown = nil
        M:QuestClick(notInLog, "RightButton")
        check("quest menu for one not in the log", shown and labels():find("Route to its giver", 1, true) ~= nil
            and labels():find("Link in chat", 1, true) ~= nil and labels():find("Copy Wowhead", 1, true) ~= nil, labels())
        local said = {}
        local savedSay = Q.Core.Say
        Q.Core.Say = function(fmt, ...) said[#said + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
        CTRL = true
        M:QuestClick(notInLog, "LeftButton")
        CTRL = nil
        check("Ctrl-click on one not in the log: says why it can't be tracked", said[1] and said[1]:find("isn't in your log", 1, true) ~= nil, said[1])
        Q.Core.Say = savedSay
        local linked
        local savedOpen = ChatFrame_OpenChat
        ChatFrame_OpenChat = function(t) linked = t end
        SHIFT = true
        M:QuestClick(notInLog, "RightButton")
        SHIFT = nil
        ChatFrame_OpenChat = savedOpen
        check("Shift-right-click: a quest link in chat", linked and linked:find("|Hquest:" .. notInLog, 1, true) ~= nil, linked)
    else
        check("WC has a quest not in the log", false)
    end
    -- Mob info, in words.
    local mobs = Index:Trash(wc)
    local danger
    for _, m in ipairs(mobs) do if next(m.danger or {}) then danger = m break end end
    if danger then
        local text = DJ:MobInfoText(danger, wc, false)
        check("mob info: name, dungeon, danger", text:find(danger.name, 1, true) == 1 and text:find("in Wailing Caverns", 1, true)
            and text:find("DANGER:", 1, true) ~= nil, text)
    end
    local cob = Index:BossFor(wc, 3669)
    local btext = DJ:MobInfoText(cob, wc, true)
    check("boss info", btext:find("Lord Cobrahn", 1, true) == 1 and btext:find("boss", 1, true) ~= nil, btext)
    -- Long info: chat-sized pieces.
    local long = "Name - DANGER: " .. string.rep("Spell Name (CC); ", 30)
    local parts = M.SplitChat(long)
    local fits = #parts > 1
    for _, l in ipairs(parts) do if #l > 255 then fits = false end end
    check("long info split into chat lines", fits, #parts)
    -- Shared with the group: every line to party chat.
    local sent = {}
    local savedSend, savedGroup = SendChatMessage, IsInGroup
    C_ChatInfo = nil
    SendChatMessage = function(msg, ch) sent[#sent + 1] = ch .. ":" .. msg end
    IsInGroup = function(cat) return cat == nil end
    IsInRaid = function() return false end
    check("shared to party", M:ShareText(long) == "PARTY" and #sent == #parts, #sent)
    IsInGroup = function() return false end
    local boxed
    local savedOpen = ChatFrame_OpenChat
    ChatFrame_OpenChat = function(t) boxed = t end
    check("solo: into the chat box", M:ShareText("short info") == nil and boxed == "short info", boxed)
    ChatFrame_OpenChat = savedOpen
    SendChatMessage, IsInGroup = savedSend, savedGroup
    -- Copy: the copy box with the text.
    STATIC_POPUP = nil
    M:CopyText("Lord Cobrahn", btext)
    check("copy info opens the copy box", STATIC_POPUP and STATIC_POPUP[1] == "AZEROTHATLAS_COPY_TEXT" and STATIC_POPUP[4] == btext)
    -- Items: Shift-click links.
    local linked
    local savedInsert, savedActive = ChatEdit_InsertLink, ChatEdit_GetActiveWindow
    ChatEdit_GetActiveWindow = function() return {} end
    ChatEdit_InsertLink = function(t) linked = t; return true end
    SHIFT = true
    local took = M:ItemClick({ 6460, 3, "Waist", "|cff0070dd|Hitem:6460::::::::|h[Cobrahn's Grasp]|h|r" }, "LeftButton")
    check("item Shift-click: its link in chat", took and linked and linked:find("|Hitem:6460", 1, true) ~= nil, linked)
    -- 2026-11-28 (user: "Chat loot links do not work"): a loot row has only
    -- the name, and the game hasn't loaded the item - a link is built.
    linked = nil
    took = M:ItemClick({ 6460, 3, "Waist", "Cobrahn's Grasp" }, "RightButton")
    check("item Shift-right-click on a name-only row: a built link", took and linked
        and linked:find("|Hitem:6460:", 1, true) ~= nil and linked:find("[Cobrahn's Grasp]", 1, true) ~= nil, linked)
    -- No chat box open: one is opened with it.
    local opened
    local savedOpen = ChatFrame_OpenChat
    ChatEdit_InsertLink = function() return false end
    ChatFrame_OpenChat = function(t) opened = t end
    M:ItemClick({ 6460, 3, "Waist", "Cobrahn's Grasp" }, "LeftButton")
    check("item link with no chat box open: opens one", opened and opened:find("|Hitem:6460:", 1, true) ~= nil, opened)
    ChatFrame_OpenChat = savedOpen
    SHIFT = nil
    ChatEdit_InsertLink, ChatEdit_GetActiveWindow = savedInsert, savedActive
    ok("item right-click menu", function() M:ItemClick({ 6460, 3, "Waist", "Cobrahn's Grasp" }, "RightButton") end)
    ok("mob right-click menu", function() DJ:MobMenu(cob, wc, true) end)
end


-- 2026-11-29, the user's Sunken Temple test notes.
do
    local Route = Q.DungeonRoute
    local st = Index:Get(810)
    local savedFaction, savedLevel = PLAYER.faction, PLAYER.level
    PLAYER.faction, PLAYER.level = "Horde", 50
    ok("catalog re-read as Horde", function() AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY") end)
    -- "the start in feralas and the entire chain was missed" (Witch Doctor
    -- Uzer'i had no "!"): FDJ's chain names the Alliance Sunken Temple.
    local chain = Index:Chain(3446)
    local has = {}
    for _, id in ipairs(chain) do has[id] = true end
    check("ST Horde: Into the Depths starts at The Sunken Temple (3380, Feralas)", has[3380] and not has[3445], table.concat(chain, ","))
    local sp = Plan:Evaluate(st)
    check("ST Horde: Uzer'i's quest is one to pick up (the map's !)", sp.pickups[3380] ~= nil)
    -- "(part 3/3) ... (part # in dungeon)": Pool of Tears' chain ends inside.
    local a, b = Q.Catalog:GetChainDungeonParts(1424)
    check("Pool of Tears: part 4 is in the dungeon", a == 4 and b == 4, tostring(a) .. "-" .. tostring(b))
    -- Pool of Tears and The Ancient Egg: their places.
    local spots = Q.Catalog.Quests[1424].Objectives[1]
    check("Pool of Tears: artifacts all round the lake", #spots >= 60, #spots)
    local egg = Q.Catalog:GetObjectiveGeo(4787, 1)
    check("The Ancient Egg: cave mouth and the egg", egg and egg.n == 2, egg and egg.n)

    -- The Fastest order.
    Focus:SetDungeon(st.id, true)
    Focus:SetMode("dungeon")
    local savedOpt = Q.Core.Opt
    Q.Core.Opt = function(self, k) if k == "DungeonFastest" then return true end return savedOpt(self, k) end
    Route.cache = nil
    local route
    ok("ST Horde: the Fastest order", function() route = Route:Get() end)
    check("the order has stops", route and #route.stops > 0, route and #route.stops)
    local at, dup = {}, false
    for i, s in ipairs(route and route.stops or {}) do
        if at[s.key] then dup = true end
        at[s.key] = i
    end
    check("each stop once (shared steps merged)", not dup)
    check("each chain in its own order", at["p:3380"] and at["t:3380"] and at["p:3444"] and at["t:3444"]
        and at["p:3380"] < at["t:3380"] and at["t:3380"] < at["p:3444"] and at["p:3444"] < at["t:3444"]
        and (not at["p:3446"] or at["t:3444"] < at["p:3446"]))
    check("the arrow's next stop is the first", Route:Next() == (route and route.stops[1]))
    rows = {}
    ok("panel renders the Fastest order", function() Panel:Render(addRow, 230) end)
    local head, visit = false, 0
    for _, r in ipairs(rows) do
        if r.dp.what == "routehead" then head = true end
        if r.dp.what == "visit" then visit = visit + 1 end
    end
    check("panel: Fastest heading and its stops", head and visit > 0, visit)
    ok("Fastest rows' tooltips and clicks", function()
        for _, r in ipairs(rows) do
            if r.dp.what == "visit" or r.dp.what == "routehead" then Panel:Enter(r); Panel:Click(r, "LeftButton") end
        end
    end)
    check("panel: no dungeon name in the header", rows[1] and rows[1].label and not rows[1].label:find(st.name, 1, true), rows[1] and rows[1].label)
    Q.Core.Opt = savedOpt
    Route.cache = nil
    -- The header's "-" folds the section.
    Panel:SetFolded(true)
    rows = {}
    Panel:Render(addRow, 230)
    local pickups = 0
    for _, r in ipairs(rows) do if r.dp.what == "pickup" then pickups = pickups + 1 end end
    check("folded: no pickups listed", pickups == 0 and rows[1].label:find("+", 1, true) ~= nil, rows[1] and rows[1].label)
    Panel:SetFolded(false)
    -- Picked up inside: after the quests, with where.
    rows = {}
    ok("panel's after-the-quests section", function() Panel:RenderAfter(addRow, 230) end)
    ok("inside rows' tooltips", function() for _, r in ipairs(rows) do Panel:Enter(r) end end)
    Focus:SetMode("quests")
    PLAYER.faction, PLAYER.level = savedFaction, savedLevel
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- The order search itself: two chains, A far east, B near; the walk is
-- B first then A, not back and forth.
do
    local function node(key, x, pre)
        return { key = key, kind = "pickup", questID = 1, res = { x = x, y = 0, cont = 1 }, pre = pre or {} }
    end
    local nodes = { node("a1", 100), node("a2", 110, { [1] = true }), node("b1", 5), node("b2", 10, { [3] = true }) }
    local seq, cost = Q.DungeonRoute._order(nodes, 0, 0, 1, nil)
    local keys = {}
    for _, s in ipairs(seq) do keys[#keys + 1] = s.key end
    check("order: near chain first, no doubling back", table.concat(keys, ",") == "b1,b2,a1,a2", table.concat(keys, ","))
    local far = node("c1", 0)
    far.res.cont = 2
    seq = Q.DungeonRoute._order({ node("a1", 50), far, node("a2", 60) }, 0, 0, 1, nil)
    keys = {}
    for _, s in ipairs(seq) do keys[#keys + 1] = s.key end
    check("order: one sea trip, at the end", keys[3] == "c1", table.concat(keys, ","))
    -- The user's Sunken Temple state (2026-11-29): standing at Marvon in
    -- Tanaris; Return to Fel'Zerul done (turn in, then Fel'Zerul's next quest,
    -- Swamp of Sorrows); The Stone Circle's chest in Ratchet, back to Marvon.
    -- World units: Ratchet is ~1300 (6000 yd) from Gadgetzan; the dungeon is
    -- in the Swamp of Sorrows. One sea trip, Kalimdor first.
    local function at(key, x, y, c, pre)
        return { key = key, kind = "turnin", questID = 1, res = { x = x, y = y, cont = c }, pre = pre or {} }
    end
    local st = {
        at("t:3380", 0, 0, 1),                       -- 1 Marvon
        at("p:3444", 0, 0, 1, { [1] = true }),       -- 2 Marvon
        at("t:1444", 500, 500, 2),                   -- 3 Fel'Zerul
        at("p:1445", 500, 500, 2, { [3] = true }),   -- 4 Fel'Zerul
        at("o:3444:1", 300, -1300, 1, { [2] = true }), -- 5 Ratchet
        at("t:3444", 0, 0, 1, { [5] = true }),       -- 6 Marvon
    }
    seq = Q.DungeonRoute._order(st, 0, 0, 1, { x = 520, y = 520, cont = 2 })
    keys = {}
    local hops, last = 0, 1
    for _, s in ipairs(seq) do
        keys[#keys + 1] = s.key
        if s.res.cont ~= last then hops = hops + 1 end
        last = s.res.cont
    end
    check("ST order: one sea trip, Kalimdor first, Fel'Zerul's two together", hops == 1
        and keys[#keys - 1] == "t:1444" and keys[#keys] == "p:1445", table.concat(keys, ","))
end


-- 2026-11-29 (user: "when they complete the final one announce to the chat
-- all dungeon quests have been completed ... before the group disbands").
do
    local F = Q.DungeonFocus
    INST = 43
    Run:CheckZone()
    local wp = Plan:Evaluate(wc)
    -- Two of Wailing Caverns' quests done inside, held and unfinished.
    local held = {}
    for _, r in ipairs(wp.quests) do
        if #held < 2 and r.state ~= "done" and not Q.State:IsInLog(r.id) then
            local q = { questID = r.id, title = "wc" .. r.id, objectives = { { text = "x: 0/1", finished = false } }, level = 20 }
            if not (F:GroupFor(q, wp) or ""):find("^Outside") then held[#held + 1] = q end
        end
    end
    check("two inside quests to hold", #held == 2, #held)
    for _, q in ipairs(held) do LOG[#LOG + 1] = q end
    Q.State.Serial = Q.State.Serial + 1
    local sent, said = {}, {}
    local savedSend, savedGroup, savedSay = SendChatMessage, IsInGroup, Q.Core.Say
    SendChatMessage = function(text, ch) sent[#sent + 1] = { text, ch } end
    IsInGroup = function() return true end
    Q.Core.Say = function(fmt, ...) said[#said + 1] = select("#", ...) > 0 and fmt:format(...) or fmt end
    F:CheckQuestsDone()
    check("not done yet: nothing said", #sent == 0)
    held[1].ready = true
    Q.State.Serial = Q.State.Serial + 1
    F:CheckQuestsDone()
    check("one of two done: nothing said", #sent == 0)
    held[2].ready = true
    Q.State.Serial = Q.State.Serial + 1
    F:CheckQuestsDone()
    check("the last one done: the group is told", #sent == 1 and sent[1][1]:find("quests are done", 1, true) ~= nil,
        sent[1] and sent[1][1])
    check("... and you are", #said >= 1 and said[#said]:find("group's been told", 1, true) ~= nil, said[#said])
    F:CheckQuestsDone()
    check("only once", #sent == 1, #sent)
    -- Everything already done on the way in: nothing to say.
    INST = nil
    Run:CheckZone()
    F:CheckQuestsDone()
    INST = 43
    Run:CheckZone()
    F:CheckQuestsDone()
    check("back in with all done: quiet", #sent == 1, #sent)
    SendChatMessage, IsInGroup, Q.Core.Say = savedSend, savedGroup, savedSay
    for _ = 1, 2 do LOG[#LOG] = nil end
    Q.State.Serial = Q.State.Serial + 1
    INST = nil
    Run:CheckZone()
end


-- 2026-11-29 (user: Into the Depths and Secret of the Circle "showing done
-- not quite to actually turn them in"; "show them in a turn in section or a
-- turn in inside the dungeon section").
do
    local st = Index:Get(810)
    local F = Q.DungeonFocus
    local savedFaction, savedLevel = PLAYER.faction, PLAYER.level
    PLAYER.faction, PLAYER.level = "Horde", 51
    DONE[3380], DONE[3444] = true, true
    LOG[#LOG + 1] = { questID = 3446, title = "Into the Depths", objectives = {}, level = 51, ready = true }
    LOG[#LOG + 1] = { questID = 3447, title = "Secret of the Circle", objectives = {}, level = 51, ready = true }
    Q.State.Serial = Q.State.Serial + 1
    local list, note = Q.Catalog:TurnInInside(3446, st.key)
    check("Into the Depths: handed in inside", list ~= nil and note ~= nil and note:find("Altar of Hakkar", 1, true) ~= nil)
    local sp = Plan:Evaluate(st)
    local row
    for _, r in ipairs(sp.quests) do if r.id == 3447 then row = r end end
    check("Secret of the Circle: ready, to hand in inside", row and row.state == "ready" and row.turnInInside == true,
        row and tostring(row.state))
    check("not 'Hand in' outside while these wait inside", sp.phase ~= "handin", sp.phase)
    local q = Q.State:GetQuest(3447)
    check("tracker heading: Turn in inside", F:GroupFor(q, sp) == "Turn in inside " .. st.name, F:GroupFor(q, sp))
    -- The journal: its own section, before "In your log".
    Q.DungeonFocus:SetJournal(st.id)
    DJ:SetTab("quests")
    local labels = {}
    ok("journal quests tab with inside turn-ins", function() DJ:Render() end)
    for i = 1, #DJ.Rows do
        local r = DJ.Rows[i]
        if r:IsShown() and r.kind == "section" then labels[#labels + 1] = r.section end
    end
    local found = false
    for _, id in ipairs(labels) do if id:find("turninside$") then found = true end end
    check("journal: a Turn in inside section", found, table.concat(labels, ","))
    for _ = 1, 2 do LOG[#LOG] = nil end
    DONE[3380], DONE[3444] = nil, nil
    Q.State.Serial = Q.State.Serial + 1
    PLAYER.faction, PLAYER.level = savedFaction, savedLevel
    Q.DungeonFocus:SetJournal(wc.id)
end


-- 2026-12-03 (user: "for corrupted sabers before we corrupt the cat add a
-- button to the tracker that will set go to to that way point where the
-- moonwell is"): the objective's line carries a goto button while Winna's
-- Kitten Carrier is in the bags; clicking it adds the waypoint.
do
    local T, F = Q.Tracker, Q.DungeonFocus
    local savedMode = F:Mode()
    F:SetMode("quests")
    -- Quests mode reaches modules this suite doesn't load: stand-ins for
    -- what's missing, taken away again at the end.
    local restore = {}
    local function need(mod, method, fn)
        local t = Q[mod]
        if not t then
            t = {}
            Q[mod] = t
            restore[#restore + 1] = function() Q[mod] = nil end
        end
        if t[method] == nil then
            t[method] = fn
            restore[#restore + 1] = function() t[method] = nil end
        end
    end
    need("State", "GetNumUnwatched", function() return 0 end)
    need("State", "GroupQuests", function(_, qs) return { { name = "Felwood", quests = qs } } end)
    need("Pins", "ColoredTitle", function(_, q) return q.title end)
    need("Pins", "QuestColor", function() return 1, 1, 1 end)
    need("Routing", "IsManualQuest", function() return false end)
    need("Items", "Layout", function() end)
    need("Api", "GetTimeLeft", function() return nil end)
    local savedLog, savedItem, savedBags = {}, C_Item, BAGS
    for i = #LOG, 1, -1 do savedLog[i] = LOG[i]; LOG[i] = nil end
    LOG[1] = { questID = 4506, title = "Corrupted Sabers", level = 54, objectives = {
        { text = "Return the corrupted cat to Winna Hazzard: 0/1", finished = false } } }
    BAGS = { [12565] = 1 }
    C_Item = { GetItemCount = function(id) return (BAGS or {})[id] or 0 end }
    Q.State.Serial = Q.State.Serial + 1
    local win = NEW_FRAME()
    win.content = NEW_FRAME()
    win.GetWidth = function() return 260 end
    win.GetHeight = function() return 2000 end
    win.SetTitle = function() end
    local savedWin = T.Win
    T.Win = win
    local function goRow()
        for i = 1, #T.Rows do
            local r = T.Rows[i]
            if rawget(r, "goto_") then return r end
        end
    end
    ok("tracker renders Corrupted Sabers", function() T:Render() end)
    local r = goRow()
    check("tracker: goto button on the moonwell step", r and r.goto_.map == 1448 and r.goto_.x == 32.6, r and r.goto_.x)
    local added
    local W = AzerothAtlas.Modules.Map.Waypoints
    local savedW = W
    AzerothAtlas.Modules.Map.Waypoints = { Add = function(_, m, x, y, opts) added = { m, x, y, opts } end }
    if r then r.go.scripts.OnClick(r.go) end
    check("tracker: the button sets the goto (a waypoint at 32.6, 66.6)", added and added[1] == 1448
        and math.abs(added[2] - 0.326) < 1e-9 and math.abs(added[3] - 0.666) < 1e-9, added and added[2])
    AzerothAtlas.Modules.Map.Waypoints = savedW
    BAGS[12565] = nil
    ok("tracker renders after the carrier is used", function() T:Render() end)
    check("tracker: no goto button once the cat is out", goRow() == nil)
    T.Win = savedWin
    for i = #LOG, 1, -1 do LOG[i] = nil end
    for i, q in ipairs(savedLog) do LOG[i] = q end
    C_Item, BAGS = savedItem, savedBags
    for i = #restore, 1, -1 do restore[i]() end
    F:SetMode(savedMode)
    Q.State.Serial = Q.State.Serial + 1
end

-- 2026-11-29 (user: tracker and journal top to bottom "gathering, leads to,
-- outside dungeon, inside dungeon, pick up quest inside, turn in inside,
-- turn in elsewhere, loot want list"; "in a smaller window it should eat up
-- from the bottom always - currently it eats quests before loot").
do
    local T, F, Wish = Q.Tracker, Q.DungeonFocus, Q.DungeonWishlist
    local st = Index:Get(810)
    local savedFaction, savedLevel = PLAYER.faction, PLAYER.level
    PLAYER.faction, PLAYER.level = "Horde", 52
    local savedLog = {}
    for i = #LOG, 1, -1 do savedLog[i] = LOG[i]; LOG[i] = nil end
    DONE[3380], DONE[3444] = true, true
    Q.State.Serial = Q.State.Serial + 1
    local sp = Plan:Evaluate(st)
    -- One quest for each heading, picked from the dungeon's own.
    local function quest(id, ready, objText)
        return { questID = id, title = "q" .. id, level = 52, ready = ready or nil,
            objectives = objText and { { text = objText, finished = ready or false } } or {} }
    end
    LOG[#LOG + 1] = quest(4787, false, "Ancient Egg: 0/1")                 -- leads to (The God Hakkar's chain)
    LOG[#LOG + 1] = quest(3447, true)                                       -- turn in inside (the Idol)
    local insideQ, elseQ
    for _, r in ipairs(sp.quests) do
        local id = r.id
        if id ~= 3446 and id ~= 3447 and not Q.Catalog:TurnInInside(id) and r.state ~= "done" then
            local q = quest(id, false, "x: 0/1")
            if not insideQ and not Plan.WorkOutside(q) then insideQ = id
            elseif not elseQ then elseQ = id end
        end
    end
    LOG[#LOG + 1] = quest(insideQ, false, "x: 0/1")                         -- inside
    LOG[#LOG + 1] = quest(elseQ, true, "x: 1/1")                            -- turn in elsewhere
    Q.State.Serial = Q.State.Serial + 1
    local boss = Index:Bosses(st)[1]
    local loot = boss and Index:BossLoot(boss)[1]
    if loot and not Wish:IsWanted(loot[1]) then Wish:Toggle(loot, st.id, boss.name) end
    F:SetDungeon(st.id, true)
    F:SetMode("dungeon")
    -- A window to draw in; rows remember their text and whether they show.
    local H = 2000
    local win = NEW_FRAME()
    win.content = NEW_FRAME()
    win.GetWidth = function() return 260 end
    win.GetHeight = function() return H end
    win.SetTitle = function() end
    T.Win = win
    local origAcquire = T.AcquireRow
    T.AcquireRow = function(self, i)
        local r = origAcquire(self, i)
        if not rawget(r, "_wrapped") then
            rawset(r, "_wrapped", true)
            rawset(r, "Show", function(f) rawset(f, "_hidden", false) end)
            rawset(r, "Hide", function(f) rawset(f, "_hidden", true) end)
            rawset(r.text, "SetText", function(f, t) rawset(f, "_t", t) end)
        end
        return r
    end
    local function shown()
        local out = {}
        for i = 1, #T.Rows do
            local r = T.Rows[i]
            if not rawget(r, "_hidden") then out[#out + 1] = (rawget(r.text, "_t") or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
        end
        return out
    end
    local function firstAt(lines, pat)
        for i, l in ipairs(lines) do if l:find(pat) then return i end end
    end
    ok("tracker renders in Dungeon mode", function() T:Render() end)
    local lines = shown()
    -- (corrected by the user: "pick up quest inside" before "inside dungeon quest")
    local order = { "Gathering", "Leads to", "Pick up inside", "Inside Sunken", "Turn in inside", "Turn in elsewhere", "Wanted loot" }
    local at, inOrder, missing = {}, true, {}
    for i, pat in ipairs(order) do
        at[i] = firstAt(lines, pat)
        if not at[i] then missing[#missing + 1] = pat end
        if i > 1 and at[i] and at[i - 1] and at[i] < at[i - 1] then inOrder = false end
    end
    check("tracker: every heading there", #missing == 0, table.concat(missing, ", "))
    check("tracker: gathering, leads to, pick up inside, inside, turn in inside, turn in elsewhere, wanted loot", inOrder,
        table.concat(lines, " | "))
    -- 2026-11-29 (user: "on the turn in else where quest on the title line add
    -- (zone - subzone)").
    do
        local realPlace = Index.QuestPlaceText
        Index.QuestPlaceText = function() return "Swamp of Sorrows - Stonard" end
        T:Render()
        local l2 = shown()
        local h = firstAt(l2, "Turn in elsewhere")
        check("tracker: turn in elsewhere says where", h and l2[h + 1] and l2[h + 1]:find("(Swamp of Sorrows - Stonard)", 1, true),
            h and l2[h + 1])
        Index.QuestPlaceText = realPlace
        T:Render()
        lines = shown()
    end
    -- 2026-11-29 (user: the notes "collapsible hidden by default"): the
    -- Idol's turn-in note and the inside pickup's "where" stay folded.
    check("turn-in note hidden by default", not firstAt(lines, "Idol of Hakkar") and firstAt(lines, "^%+ ") ~= nil,
        table.concat(lines, " | "))
    local pickRow = firstAt(lines, "Pick up inside")
    check("pick-up-inside section there", pickRow ~= nil, table.concat(lines, " | "))
    pickRow = pickRow or 0
    check("pick-up-inside 'where' hidden by default", pickRow > 0 and lines[pickRow + 1] and lines[pickRow + 1]:find("^%+ ") ~= nil
        and not (lines[pickRow + 2] or ""):find("drops from", 1, true), lines[pickRow + 1])
    -- User: "the + button doesnt work" - click it (the row's fold button).
    local function clickFold(pat)
        for i = 1, #T.Rows do
            local r = T.Rows[i]
            local t = rawget(r.text, "_t") or ""
            if not rawget(r, "_hidden") and t:find(pat) and rawget(r, "onFold") then r.onFold() return true end
        end
        return false
    end
    check("the + is a button", clickFold("q3447"))
    check("clicked +: the note shows", firstAt(shown(), "Idol of Hakkar") ~= nil)
    check("clicked -: hidden again", clickFold("q3447") and not firstAt(shown(), "Idol of Hakkar"))
    check("pick up inside: + opens where it is", clickFold("Essence of Eranikus") and firstAt(shown(), "drops from") ~= nil)
    clickFold("Essence of Eranikus")
    T:Render()
    lines = shown()
    -- A small window: the bottom goes first - wanted loot before quests.
    local full = #lines
    H = 36 + 15 * (full - 3)
    T:Render()
    local small = shown()
    check("small window: the bottom goes - wanted loot cut, the quests above it kept",
        not firstAt(small, "Wanted loot") and firstAt(small, "Leads to") ~= nil and firstAt(small, "Inside Sunken") ~= nil,
        table.concat(small, " | "))
    H = 36 + 15 * 8
    T:Render()
    small = shown()
    check("smaller: the top stays", firstAt(small, "Gathering") == 1 and not firstAt(small, "Wanted loot"), table.concat(small, " | "))
    -- 2026-12-01 (user: "show the timer in the tracker"): a timed quest's
    -- countdown after its title, red under 5 minutes; ticks every second.
    do
        H = 2000
        local function has(lns, text)
            for _, l in ipairs(lns) do if l:find(text, 1, true) then return true end end
            return false
        end
        local realLeft = Q.Api.GetTimeLeft
        Q.Api.GetTimeLeft = function(_, id) if id == insideQ then return 4327 end end
        T:Render()
        check("tracker: timed quest shows (1:12:07)", has(shown(), "q" .. insideQ .. " (1:12:07)"), table.concat(shown(), " | "))
        check("tracker: ticks every second while a timer shows", T.Timed == true)
        Q.Api.GetTimeLeft = function(_, id) if id == insideQ then return 125 end end
        T:Render()
        local raw
        for i = 1, #T.Rows do
            local t = rawget(T.Rows[i].text, "_t") or ""
            if t:find("(2:05)", 1, true) then raw = t end
        end
        check("tracker: under 5 minutes, in red", raw and raw:find("|cffff4040(2:05)", 1, true) ~= nil, raw)
        Q.Api.GetTimeLeft = realLeft
        T:Render()
        check("tracker: no timer, back to the slow refresh", T.Timed == false)
        H = 36 + 15 * 8
        T:Render()
    end
    -- The journal, the same order.
    Q.DungeonFocus:SetJournal(st.id)
    DJ:SetTab("quests")
    DJ:Render()
    local secs = {}
    for i = 1, #DJ.Rows do
        local r = DJ.Rows[i]
        if r.kind == "section" and type(r.section) == "string" then secs[#secs + 1] = r.section:gsub("^q_", ""):gsub(":ready$", "") end
    end
    local want = { gather = 1, leads = 2, inside = 3, held = 4, turninside = 5, turnin = 6, wanted = 7, done = 8 }
    local last, good = 0, true
    for _, id in ipairs(secs) do
        if want[id] then
            if want[id] < last then good = false end
            last = want[id]
        end
    end
    check("journal: the same order", good and #secs >= 5, table.concat(secs, ","))
    Q.DungeonFocus:SetJournal(wc.id)
    T.AcquireRow = origAcquire
    T.Win = nil
    F:SetMode("quests")
    if loot then Wish:Toggle(loot, st.id, boss.name) end
    for i = #LOG, 1, -1 do LOG[i] = nil end
    for i, q in ipairs(savedLog) do LOG[i] = q end
    DONE[3380], DONE[3444] = nil, nil
    Q.State.Serial = Q.State.Serial + 1
    PLAYER.faction, PLAYER.level = savedFaction, savedLevel
end

-- 2026-11-29 (user: on the Quests tab "all the quest text and reward stuff
-- should collapse so we can only see the quest name and expand back").
do
    local st = Index:Get(810)
    Q.DungeonFocus:SetJournal(st.id)
    DJ:SetTab("quests")
    -- Sections open (they fold by phase); the cards keep their own state.
    local origFolded = DJ.IsFolded
    DJ.IsFolded = function(self2, id, default)
        if not tostring(id):find("^card:") then return false end
        return origFolded(self2, id, default)
    end
    local cards
    local origQC = DJ.QuestCard
    DJ.QuestCard = function(self2, c, r, full, ind)
        local before = c.used
        origQC(self2, c, r, full, ind)
        cards[#cards + 1] = { id = r.id, rows = c.used - before, fold = rawget(DJ.Rows[before + 1], "cardFold") }
    end
    local function render()
        cards = {}
        DJ:Render()
        local items = 0
        for _, cd in ipairs(cards) do items = items + cd.rows - 1 end
        return items
    end
    local extra = render()
    check("quest cards drawn, foldable", #cards > 0 and cards[1].fold ~= nil, #cards)
    check("folded by default: just the name", extra == 0, extra)
    local keys = {}
    for _, cd in ipairs(cards) do if cd.fold then keys[#keys + 1] = cd.fold end end
    for _, k in ipairs(keys) do DJ:ToggleFold(k, true) end
    check("opened: details, rewards and steps show", render() > 0)
    for _, k in ipairs(keys) do DJ:ToggleFold(k, true) end
    check("closed again", render() == 0)
    -- 2026-11-29 (user: "collapse all the quest text in the quest tab").
    local function switch()
        for i = 1, 400 do
            local r = DJ.Rows[i]
            if not r then break end
            if rawget(r, "kind") == "foldall" then return r end
        end
    end
    local sw = switch()
    check("collapse all: a switch at the top", sw ~= nil and rawget(sw, "cardKeys") and #rawget(sw, "cardKeys") == #keys,
        sw and rawget(sw, "cardKeys") and #rawget(sw, "cardKeys"))
    check("all folded: it offers Expand", sw and rawget(sw, "collapse") == false)
    DJ:RowClick(sw, "LeftButton")
    check("expand all: every card open", render() > 0)
    local opened = 0
    for _, k in ipairs(keys) do if not DJ:IsFolded(k, true) then opened = opened + 1 end end
    check("expand all: each one", opened == #keys, opened)
    DJ:ToggleFold(keys[1], true)
    sw = switch()
    check("one open is enough to offer Collapse", sw and rawget(sw, "collapse") == true)
    DJ:RowClick(sw, "LeftButton")
    check("collapse all: just the names again", render() == 0)
    DJ.QuestCard = origQC
    DJ.IsFolded = origFolded
    -- The Overview tab is unchanged (compact, no fold).
    DJ:SetTab("overview")
    DJ.QuestCard = function(self2, c, r, full, ind)
        local before = c.used
        origQC(self2, c, r, full, ind)
        cards[#cards + 1] = { fold = rawget(DJ.Rows[before + 1], "cardFold") }
    end
    cards = {}
    DJ:Render()
    DJ.QuestCard = origQC
    local anyFold = false
    for _, cd in ipairs(cards) do if cd.fold then anyFold = true end end
    check("overview cards don't fold", not anyFold)
    Q.DungeonFocus:SetJournal(wc.id)
end

-- 2026-11-29 (user: "make the altar bosses in st function the same as in
-- dungeon journal"): the six troll guardians are one boss, down when all are.
do
    local st = Index:Get(810)
    local altar
    for _, b in ipairs(Index:Bosses(st)) do if b.name == "Altar Bosses" then altar = b end end
    check("ST: Altar Bosses is one boss", altar ~= nil)
    -- 2026-11-29 (user: keep the groups together, "in the typical common order").
    local names = {}
    for _, b in ipairs(Index:Bosses(st)) do if not b.rare then names[#names + 1] = b.name end end
    local want = { "Atal'alarion", "Altar Bosses", "Jammal'an the Prophet", "Ogom the Wretched", "Avatar of Hakkar",
        "Dreamscythe & Weaver", "Morphaz & Hazzas", "Shade of Eranikus" }
    local same = #names >= #want
    for i, n in ipairs(want) do if names[i] ~= n then same = false end end
    check("ST: bosses in the usual order, groups together", same, table.concat(names, ", "))
    local kids = Index:Children(st, altar)
    check("ST: its six trolls", #kids == 6, #kids)
    local g = Index:BossFor(st, 5713)
    check("ST: Gasher's kill is a boss kill", g and g.name == "Gasher" and g.childOf == "Altar Bosses")
    local hk = Index:BossFor(st, nil, "Hukku")
    check("ST: a kill named Hukku is the Altar Boss", hk and hk.name == "Hukku", hk and hk.name)
    local run = { entry = st.id, inst = st.inst, bosses = { Gasher = 100, Hukku = 120 } }
    local down, total = Run:ChildrenDown(run, "Altar Bosses")
    check("ST: 2 of 6 down", #down == 2 and total == 6)
    for _, k in ipairs(kids) do run.bosses[k.name] = run.bosses[k.name] or 130 end
    local down2, total2, last = Run:ChildrenDown(run, "Altar Bosses")
    check("ST: all six down, last at 130", #down2 == 6 and total2 == 6 and last == 130)
    check("ST: not a group", select(2, Run:ChildrenDown(run, "Morphaz & Hazzas")) == 0)
    -- The run window: the six as a group strip of their own.
    local L = RW:Layout(st, run)
    check("run window ST: one group of six", #L.groups == 1 and #L.groups[1].pins == 6, #L.groups)
    local inMain = false
    for _, p in ipairs(L.main) do if p.boss.name == "Altar Bosses" then inMain = true end end
    check("run window ST: the group isn't a portrait itself", not inMain)
    -- The journal's card, partway: "2/6 down".
    Q.DungeonFocus:SetJournal(st.id)
    DJ:SetTab("enemies")
    ok("ST: enemies page with the Altar Bosses", function() DJ:Render() end)
    Q.DungeonFocus:SetJournal(wc.id)
end

-- 2026-11-29 (user: "add a reset button"): the run closes, the next kill
-- starts a new one.
do
    local before = Run:Current()
    if before then
        Run:ResetCurrent()
        check("reset: no run until the next kill", Run:Current() == nil)
        check("reset: the old run is kept, closed", before.closed == true)
    end
end

-- 2026-11-29 (user: a find group button for the game's group finder, and
-- one for LFG Forever "if installed otherwise hide the button").
do
    local saved = _G.LFGForever
    _G.LFGForever = nil
    check("lfg: no LFG Forever, none found", DJ.LFGForever() == nil)
    local searched, toggled
    _G.LFGForever = {
        Toggle = function() toggled = true end,
        SearchActivity = function(id) searched = id end,
        GetCategories = function() return { { id = 2, name = "Dungeons" } } end,
        GetActivities = function(c)
            if c ~= 2 then return {} end
            return { { id = 796, name = "Wailing Caverns" }, { id = 810, name = "The Temple of Atal'Hakkar" } }
        end,
    }
    check("lfg: LFG Forever found", DJ.LFGForever() ~= nil)
    DJ:OpenLFGForever(wc)
    check("lfg: searches the dungeon", searched == 796, tostring(searched))
    local stE
    for _, x in ipairs(Index:List()) do if x.name == "Sunken Temple" then stE = x end end
    searched = nil
    if stE then
        DJ:OpenLFGForever(stE)
        check("lfg: Sunken Temple is the Temple of Atal'Hakkar", searched == 810, tostring(searched))
    end
    searched, toggled = nil, nil
    DJ:OpenLFGForever({ name = "Nowhere Keep" })
    check("lfg: no listing - just the window", searched == nil and toggled == true)
    local opened
    _G.ToggleGroupFinderFrame = function() opened = true end
    ok("lfg: the game's finder", function() DJ.OpenGroupFinder() end)
    check("lfg: the game's finder opened", opened == true)
    _G.ToggleGroupFinderFrame = nil
    _G.LFGForever = saved
end

-- 2026-11-29 (user: "add the ability to delete runs from the runs log").
do
    local runs = Run:Runs()
    local a = { id = "delA", entry = wc.id, inst = wc.inst, start = 1, bosses = {}, drops = {} }
    local b = { id = "delB", entry = wc.id, inst = wc.inst, start = 2, bosses = {}, drops = {} }
    local other = { id = "delC", entry = "elsewhere", inst = -5, start = 3, bosses = {}, drops = {} }
    table.insert(runs, a); table.insert(runs, b); table.insert(runs, other)
    local savedPopup = StaticPopup_Show
    StaticPopup_Show = function() return nil end   -- no popup: straight through
    DJ:DeleteRun(a)
    local has = function(r) for _, x in ipairs(Run:Runs()) do if x == r then return true end end return false end
    check("delete: the one run goes", not has(a) and has(b) and has(other))
    DJ:DeleteRunsOf(wc)
    check("delete: every run of the dungeon goes, others stay", not has(b) and has(other) and #DJ:RunsOf(wc) == 0)
    -- with the popup: nothing until it's accepted
    local shown
    StaticPopup_Show = function(which, text) shown = { which = which, text = text }; return {} end
    DJ:DeleteRun(other)
    check("delete: asks first", shown and shown.which == "AZEROTHATLAS_DELETE_RUNS" and has(other))
    StaticPopupDialogs.AZEROTHATLAS_DELETE_RUNS.OnAccept(nil, { fn = function() Run:Delete(other) end })
    check("delete: gone once accepted", not has(other))
    StaticPopup_Show = savedPopup
end

-- 2026-11-29 (user: right-click "an option to link the loot table to chat").
do
    local cob = Index:BossFor(wc, nil, "Lord Cobrahn")
    local lines = Q.Menu.LootLines(cob.name, cob.loot)
    check("loot links: a line", #lines >= 1 and lines[1]:find("^Lord Cobrahn loot: ") ~= nil, lines[1])
    local links = 0
    for _, l in ipairs(lines) do for _ in l:gmatch("|Hitem:") do links = links + 1 end end
    check("loot links: every item", links == #cob.loot, links)
    -- many items: split under the limit, never inside a link
    local many = {}
    for i = 1, 30 do many[i] = { 1000 + i, 3, "x", "Some Long Item Name Number " .. i } end
    local ml = Q.Menu.LootLines("Big", many)
    local okLen, okLinks, n = true, true, 0
    for _, l in ipairs(ml) do
        if #l > 255 then okLen = false end
        local opens = select(2, l:gsub("|H", "")); local closes = select(2, l:gsub("|h|r", ""))
        if opens ~= closes then okLinks = false end
        for _ in l:gmatch("|Hitem:") do n = n + 1 end
    end
    check("loot links: lines under the chat limit", #ml > 1 and okLen, #ml)
    check("loot links: no link cut in two, none lost", okLinks and n == 30, n)
    -- the menu has it
    local shown
    local realShow = Q.Menu.MobMenu
    Q.Menu.MobMenu = function(_, info) shown = info end
    DJ:MobMenu(cob, wc, true)
    check("menu: the boss's loot goes with it", shown and shown.loot and #shown.loot == #cob.loot)
    local st
    for _, x in ipairs(Index:List()) do if x.name == "Sunken Temple" then st = x end end
    local altar = st and Index:BossFor(st, nil, "Altar Bosses")
    if altar then
        DJ:MobMenu(altar, st, true)
        local uniq, n = {}, 0
        for _, it in ipairs(altar.loot or {}) do if not uniq[it[1]] then uniq[it[1]] = true; n = n + 1 end end
        for _, c in ipairs(Index:Children(st, altar)) do
            for _, it in ipairs(c.loot or {}) do if not uniq[it[1]] then uniq[it[1]] = true; n = n + 1 end end
        end
        check("menu: a group's loot includes its members', once each", shown.loot and #shown.loot == n, (shown.loot and #shown.loot or 0) .. "/" .. n)
    end
    Q.Menu.MobMenu = realShow
    local sent = {}
    IsInGroup = function() return true end
    SendChatMessage = function(msg, ch) sent[#sent + 1] = { msg, ch } end
    Q.Menu:ShareLines(ml)
    check("share: each line to the party", #sent == #ml and sent[1][2] == "PARTY", #sent)
    IsInGroup, SendChatMessage = nil, nil
end

-- 2026-11-29 (user: "in journal on loot tab shift right click should flag loot as wanted").
do
    local Wish = Q.DungeonWishlist
    local cob = Index:BossFor(wc, nil, "Lord Cobrahn")
    local it = cob.loot[2]
    Wish:Remove(it[1])
    local savedSay = Q.Core.Say
    Q.Core.Say = function() end
    SHIFT = true
    local changed = false
    Q.Menu:ItemClick(it, "RightButton", { wish = { entry = wc.id, from = cob.name }, onChanged = function() changed = true end })
    check("shift-right-click: wanted", Wish:IsWanted(it[1]) and changed)
    check("shift-right-click: knows its boss", Wish:Get(it[1]) and Wish:Get(it[1]).from == cob.name)
    Q.Menu:ItemClick(it, "RightButton", { wish = { entry = wc.id, from = cob.name } })
    check("shift-right-click again: not wanted", not Wish:IsWanted(it[1]))
    -- without a dungeon to file it under: Shift still links
    local linked
    local realInsert = Q.Menu.InsertText
    Q.Menu:ItemClick(it, "RightButton", {})
    check("shift-right-click elsewhere: not wanted", not Wish:IsWanted(it[1]))
    SHIFT = false
    Q.Core.Say = savedSay
end

-- The real Loot tab: a rendered row, Shift-right-clicked.
do
    local Wish = Q.DungeonWishlist
    Q.DungeonFocus:SetJournal(wc.id)
    Q.Core:Char("DungeonFocus").lootFilter = "all"
    for _, r in ipairs(DJ.Rows) do r.kind = nil end
    DJ:SetTab("loot")
    DJ:Render()
    local row
    for _, r in ipairs(DJ.Rows) do if r.kind == "item" and r.item and not row then row = r end end
    check("loot tab: an item row", row ~= nil)
    if row then
        Wish:Remove(row.item[1])
        local savedSay, said = Q.Core.Say, nil
        Q.Core.Say = function(fmt, ...) said = fmt:format(...) end
        local inserted
        local realInsert = Q.Menu.InsertText
        SHIFT = true
        DJ:RowClick(row, "RightButton")
        SHIFT = false
        check("loot tab: shift-right-click wants it", Wish:IsWanted(row.item[1]))
        check("loot tab: filed under this dungeon", Wish:Get(row.item[1]) and Wish:Get(row.item[1]).entry == wc.id)
        check("loot tab: the message isn't a link", said and said:find("wanted loot") and not said:find("|H", 1, true), said)
        Wish:Remove(row.item[1])
        Q.Core.Say = savedSay
    end
end

-- 2026-11-29 (user: "the left click menu ... linking the bosses entire loot table").
do
    local cob = Index:BossFor(wc, nil, "Lord Cobrahn")
    local shown
    local realMob = Q.Menu.MobMenu
    Q.Menu.MobMenu = function(_, info) shown = info end
    DJ:SetTab("loot")
    DJ:RowClick({ kind = "boss", boss = cob, entry = wc }, "LeftButton")
    check("loot tab: left-click a boss - no menu (user: \"left click should not open the right click menu\")",
        shown == nil and DJ:Tab() == "enemies", DJ:Tab())
    DJ:SetTab("loot")
    DJ:RowClick({ kind = "boss", boss = cob, entry = wc }, "RightButton")
    check("loot tab: right-click a boss - its menu", shown and shown.title == cob.name)
    check("menu: the entire loot table", shown and #shown.loot == #Index:BossLoot(cob), shown and #shown.loot)
    Q.Menu.MobMenu = realMob
end

-- World rares RareScanner users share ("RSTelemetry2"): a spawn seen
-- shows as "seen", and clean respawn times are kept.
do
    local Rares = Q.DungeonRares
    local thuros = Rares:WorldRecord(61)
    local t0 = SERVER_T
    local function hear(msg, channel, sender)
        Rares:OnRareScanner("RSTelemetry2", msg, channel or "GUILD", sender or "Guild Mate")
    end
    check("rs: Thuros is a world rare we know", thuros ~= nil)
    hear("S,61," .. (t0 - 120) .. ",900,0-0-0,,,L|S,999999," .. t0 .. ",600,0-0-0")
    local st, at = Rares:WorldState(thuros)
    check("rs: a guildmate's spawn shows as seen", st == "seen" and at == t0 - 120, tostring(st))
    check("rs: a clean respawn time kept", Rares:RespawnTime(thuros) == 900, Rares:RespawnTime(thuros))
    check("rs: an npc that isn't a rare ignored", Rares.heard[999999] == nil)
    hear("S,61," .. (t0 - 60) .. ",5000,0-0-0,1,,L")
    check("rs: a respawn with a gap not kept", Rares:RespawnTime(thuros) == 900, Rares:RespawnTime(thuros))
    check("rs: but the newer sighting is", Rares.heard[61] == t0 - 60)
    hear("S,61," .. t0 .. ",300,0-0-0", "WHISPER")
    check("rs: whispers (sync history) ignored", Rares.heard[61] == t0 - 60)
    hear("S,61," .. (t0 - 30) .. ",1000,0-0-0", "PARTY")
    check("rs: from the group too; middle respawn time", Rares.heard[61] == t0 - 30
        and Rares:RespawnTime(thuros) == 900, Rares:RespawnTime(thuros))
    hear("S,61," .. (t0 - 5000) .. ",400,0-0-0", "GUILD")
    check("rs: old news doesn't move the sighting", Rares.heard[61] == t0 - 30)
    hear("garbage|S,abc,1,2|Q|C,ffff", "GUILD")
    check("rs: rubbish ignored", Rares.heard[61] == t0 - 30)
    local lines = {}
    local tt = { AddLine = function(_, l) lines[#lines + 1] = l end, AddDoubleLine = function() end }
    Rares:WorldTooltip(tt, thuros)
    local text = table.concat(lines, " | ")
    check("rs: tooltip says a member saw it", text:find("saw it spawn", 1, true) ~= nil, text)
    check("rs: tooltip gives the respawn time", text:find("Respawn: about 15 min", 1, true) ~= nil, text)
    Rares:MarkKilled(thuros)
    SERVER_T = t0 + 300
    lines = {}
    Rares:WorldTooltip(tt, thuros)
    text = table.concat(lines, " | ")
    check("rs: killed: when it's back", text:find("Respawns in about 10 min", 1, true) ~= nil, text)
    SERVER_T = t0
    for k in pairs(Rares.heard) do Rares.heard[k] = nil end
    Rares.WorldStore().respawn = nil
    Rares.WorldStore().status[61] = nil
end

print(("%d passed, %d failed"):format(pass, fail))
