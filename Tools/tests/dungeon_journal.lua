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
    -- 2026-12-04: the arrow's recalc with a quest to pick up first called
    -- PickupRes before its local was declared ("QuestRouting.lua:595:
    -- attempt to call a nil value", thousands of times a session).
    -- The order is given (Route.Get), the player standing by a pickup in it
    -- that has a place.
    local Routing = Q.Routing
    local realPos, realGet = Routing.GetPlayerPos, Route.Get
    local placed
    for _, s in ipairs(route and route.stops or {}) do
        if s.kind == "pickup" and s.res and not s.res.inside then placed = s break end
    end
    check("ST Horde: the order has a pickup with a place", placed ~= nil)
    if placed then
        Routing.GetPlayerPos = function() return placed.res.x + 5, placed.res.y + 5, placed.res.cont, 1444 end
        local function arrowWith(stops)
            Route.Get = function() return { stops = stops } end
            Routing.ManualQuestID, Routing.ManualPoint, Routing.Target = nil, nil, nil
            Routing:Recalc()
            local t = Routing.Target
            return t and t.kind == "pickup" and t.questID == placed.questID and t.route == true,
                t and (tostring(t.kind) .. " " .. tostring(t.questID) .. " route=" .. tostring(t.route))
        end
        local pass, got
        ok("the arrow takes the Fastest order's pickup", function() pass, got = arrowWith({ placed }) end)
        check("the arrow points at that pickup", pass, got)
        -- The Glowing Shard (3366) has no pickup place anywhere in the data:
        -- the arrow goes on to the next stop it can point at, not to
        -- Auto-track's nearest quest.
        check("The Glowing Shard has no pickup place", Routing.PickupRes(3366, placed.res.x, placed.res.y, placed.res.cont) == nil)
        ok("a first stop with no place", function()
            pass, got = arrowWith({ { key = "p:3366", kind = "pickup", questID = 3366 },
                { key = "t:3366", kind = "turnin", questID = 3366 }, placed })
        end)
        check("the arrow passes over it (and its turn-in) to the next stop", pass, got)
    end
    Route.Get, Routing.GetPlayerPos = realGet, realPos
    Routing.ManualQuestID, Routing.ManualPoint, Routing.Target = nil, nil, nil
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

-- 2026-12-04 (user: "in the dungeon journal in the quest to gather list,
-- lets out right from the player any quest they cant get because of race
-- class or faction or profession the only quest we should show are the
-- ones out of level but grey them out and keep them at the bottom as
-- reference only"). Sunken Temple, a level 38 Horde warrior.
do
    local savedFaction, savedLevel = PLAYER.faction, PLAYER.level
    PLAYER.faction, PLAYER.level = "Horde", 38
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local st = Index:Get(810)
    local plan = Plan:Evaluate(st)
    local stateOf = {}
    for _, r in ipairs(plan.quests) do stateOf[r.id] = r.state end
    -- Dragonscale Leatherworking: level 40 AND Leatherworking. Not "Level 40".
    check("too high and needs a profession: blocked, not level", stateOf[5145] == "blocked", stateOf[5145])
    local n = { pickup = 0, level = 0, rep = 0, blocked = 0 }
    -- (Too high but picked up inside: under Pick up inside instead.)
    local pickInside = {}
    -- (One card for the quests sharing a step: row.dupOf ones aren't listed.)
    for _, r in ipairs(plan.quests) do
        if r.dupOf then
        elseif r.pickInside then pickInside[r.id] = true
        elseif n[r.state] then n[r.state] = n[r.state] + 1 end
    end
    check("ST at 38: quests to pick up, too high, and closed", n.pickup > 0 and n.level > 1 and n.blocked > 0,
        ("%d pickup, %d level, %d blocked"):format(n.pickup, n.level, n.blocked))
    for _, tab in ipairs({ "overview", "quests" }) do
        Q.DungeonFocus:SetJournal(st.id)
        DJ:SetTab(tab)
        ok("journal " .. tab .. ": renders", function() DJ:Render() end)
        -- The rows under "Quests to gather", in order.
        local inGather, gather = false, {}
        local inInside, insideRows = false, {}
        for i = 1, #DJ.Rows do
            local r = DJ.Rows[i]
            if r:IsShown() then
                if r.kind == "section" then
                    inGather = r.section and r.section:find("gather") ~= nil
                    inInside = r.section and r.section:find("_inside$") ~= nil
                elseif inGather and r.kind == "quest" then
                    gather[#gather + 1] = r
                elseif inInside and r.kind == "quest" then
                    insideRows[#insideRows + 1] = r
                end
            end
        end
        -- Too high but picked up inside the dungeon: under Pick up inside,
        -- greyed, not in the gathering list (the user, 2026-12-04).
        local want, got, grey = 0, 0, true
        for _ in pairs(pickInside) do want = want + 1 end
        for _, r in ipairs(insideRows) do
            if pickInside[r.goal] then
                got = got + 1
                if not (r.text:GetText() or ""):find("^|cff7f7f7f") then grey = false end
            end
        end
        check(tab .. ": too-high quests picked up inside are under Pick up inside, greyed", want > 0 and got == want and grey,
            ("%d of %d"):format(got, want))
        local blocked, order, greyed, lastNeed, sorted = 0, true, true, 0, true
        local seenLevel, seenRep = false, false
        for _, r in ipairs(gather) do
            if r.state == "blocked" then blocked = blocked + 1 end
            if r.state == "level" or r.state == "rep" then
                seenLevel = true
                local text = r.text:GetText() or ""
                if not text:find("^|cff7f7f7f") then greyed = false end
            end
            if r.state == "level" then
                if not (r.text:GetText() or ""):find(" - needs level %d+") then greyed = false end
                if seenRep then order = false end
                local need
                for _, pr in ipairs(plan.quests) do if pr.id == r.goal then need = tonumber(pr.detail) end end
                if need and need < lastNeed then sorted = false end
                lastNeed = need or lastNeed
            elseif r.state == "rep" then
                seenRep = true
            elseif seenLevel then
                order = false
            end
        end
        check(tab .. ": no quest you can't get in the gathering list", blocked == 0, blocked)
        check(tab .. ": the gathering list has its pickups and later ones", #gather == n.pickup + n.level + n.rep,
            ("%d rows, %d + %d + %d expected"):format(#gather, n.pickup, n.level, n.rep))
        check(tab .. ": too-high quests at the bottom", order)
        check(tab .. ": too-high quests greyed, \"- needs level nn\" in the title", greyed)
        check(tab .. ": too-high quests, the soonest first", sorted)
    end
    -- The summary counts only what's listed.
    local summary = DJ.Summary:GetText() or ""
    local total = summary:match("of (%d+) in your log")
    check("summary: the quests you can't get aren't counted", tonumber(total) == #plan.quests - (plan.counts.done or 0) - n.blocked,
        summary)
    PLAYER.faction, PLAYER.level = savedFaction, savedLevel
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-04 (user: "for quest locked by rep show those greyed out as
-- well and show what rep we need and our standing"). Blackrock Depths'
-- Favor Amongst the Brotherhood quests need Thorium Brotherhood (59)
-- reputation; Corruption-style profession quests stay out.
do
    local savedFaction, savedLevel = PLAYER.faction, PLAYER.level
    for _, lvl in ipairs({ 60, 30 }) do
        PLAYER.faction, PLAYER.level = "Horde", lvl
        AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
        local brd = Index:Get(811)
        local plan = Plan:Evaluate(brd)
        local row
        for _, r in ipairs(plan.quests) do if r.id == 6642 then row = r end end
        local d = row and type(row.detail) == "table" and row.detail or {}
        check(("level %d: reputation-locked quest kept as rep"):format(lvl), row and row.state == "rep", row and row.state)
        check(("level %d: it knows the faction and the standing"):format(lvl), d.faction == 59 and tonumber(d.need) ~= nil,
            tostring(d.faction) .. " " .. tostring(d.need))
        check(("level %d: and the level, when that's missing too"):format(lvl), (lvl < 60) == (d.level ~= nil), tostring(d.level))
        local stateOf = {}
        for _, r in ipairs(plan.quests) do stateOf[r.id] = r.state end
        check(("level %d: a profession quest stays out (The Spectral Chalice)"):format(lvl),
            stateOf[4083] == nil or stateOf[4083] == "blocked", stateOf[4083])
        Q.DungeonFocus:SetJournal(brd.id)
        DJ:SetTab("quests")
        ok(("level %d: journal renders"):format(lvl), function() DJ:Render() end)
        local text, right
        if plan.phase == "gather" then
            -- Its card in Quests to gather.
            local card
            for i = 1, #DJ.Rows do
                local r = DJ.Rows[i]
                if r:IsShown() and r.kind == "quest" and r.goal == 6642 then card = r end
            end
            text = card and card.text:GetText() or ""
            right = card and card.right and card.right:GetText() or ""
        else
            -- (Nothing to gather yet at this level: the section starts
            -- folded, so its lines as the card would show them.)
            local sub
            right, sub = DJ:StateText(row)
            text = "- " .. DJ:NeedText(row) .. "\n" .. (sub or "")
            right = right or ""
        end
        if plan.phase == "gather" then
            check(("level %d: its card is greyed"):format(lvl), text:find("^|cff7f7f7f") ~= nil, text)
        end
        -- The title says what it needs; the line under it, where you stand
        -- (the user: "in the title it should be noted").
        local title, under = text:match("^([^\n]*)\n(.*)$")
        check(("level %d: the title says the reputation needed"):format(lvl),
            title ~= nil and title:find("- needs Neutral 1/3000 with ", 1, true) ~= nil, text)
        check(("level %d: the line under it says yours"):format(lvl), under ~= nil
            and (under:find("You're ", 1, true) ~= nil or under:find("You haven't met", 1, true) ~= nil), text)
        if lvl < 60 then
            check("level 30: and the level too, in the title", title ~= nil and title:find("and level 60", 1, true) ~= nil, text)
        else
            check("level 60: no level in it", title ~= nil and title:find("and level", 1, true) == nil, text)
        end
        check(("level %d: Reputation on the right"):format(lvl), right:find("Reputation", 1, true) ~= nil, right)
    end
    -- Standings in words.
    check("standing: 3000 is Friendly", DJ:StandingText(3000) == "Friendly", DJ:StandingText(3000))
    check("standing: 1200 is Neutral 1200/3000", DJ:StandingText(1200, true) == "Neutral 1200/3000", DJ:StandingText(1200, true))
    check("standing: 10500 is Honored 1500/12000", DJ:StandingText(10500, true) == "Honored 1500/12000", DJ:StandingText(10500, true))
    PLAYER.faction, PLAYER.level = savedFaction, savedLevel
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-04 (user: "YOU KIND OF MISSED ON THE HIDING QUEST I CANT DO ...
-- things like race class faction or profession should be hidden from the
-- gather list entirely"). Asked again at the level it needs, a quest that
-- also needed an earlier quest stopped at "needs quest" and was kept as
-- "Level nn", whatever else barred it; and a quest whose earlier step only
-- another race can take was offered as that chain's first pickup.
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    local function setChar(faction, race, class, level)
        PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = faction, race, class, level
        Q.Rules._raceBit = nil
        AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    end
    local function byName(name)
        for _, e in ipairs(Index:List()) do if e.name == name then return e end end
    end
    local function stateIn(e, id)
        local plan = e and Plan:Evaluate(e)
        for _, r in ipairs(plan and plan.quests or {}) do if r.id == id then return r.state, r end end
    end
    -- No professions (the harness lists no skills): Blacksmithing's quests
    -- stay out below their level too.
    setChar("Horde", 2, "WARRIOR", 40)
    local lbrs, ubrs = byName("Lower Blackrock Spire"), byName("Upper Blackrock Spire")
    local st = stateIn(lbrs, 5124)
    check("level 40, no Blacksmithing: Fiery Plate Gauntlets left out (not Level)", st == nil or st == "blocked", st)
    st = stateIn(ubrs, 5127)
    check("level 40, no Blacksmithing: The Demon Forge left out (not Level)", st == nil or st == "blocked", st)
    -- Ones that only need the level stay, with it in the title.
    local _, seal = stateIn(lbrs, 4742)
    check("level 40: Seal of Ascension kept as Level", seal and seal.state == "level", seal and seal.state)
    -- The Wrath of Rath'mael needs Rear Guard Patrol's follow-up, which only
    -- Orcs and Undead get.
    local ruins = byName("Ruins of Lordaeron")
    setChar("Horde", 6, "DRUID", 60)
    st = stateIn(ruins, 92422)
    check("Tauren: The Wrath of Rath'mael left out (its chain is Orc and Undead only)", st == nil or st == "blocked", st)
    setChar("Horde", 5, "PRIEST", 60)
    st = stateIn(ruins, 92422)
    check("Undead: The Wrath of Rath'mael kept", st ~= nil and st ~= "blocked", st)
    -- Another class's version is never listed, at any level.
    -- (The Greatest Race of Hunters, Dire Maul North; Just Compensation,
    -- the first example, is the Tier 0.5 page's only now.)
    setChar("Alliance", 3, "HUNTER", 40)
    st = stateIn(byName("Dire Maul (North)"), 7503)
    check("Hunter, level 40: its own The Greatest Race of Hunters kept as Level", st == "level", st)
    setChar("Alliance", 1, "PALADIN", 40)
    st = stateIn(byName("Dire Maul (North)"), 7503)
    check("Paladin, level 40: the Hunter's The Greatest Race of Hunters left out", st == nil or st == "blocked", st)
    -- A Horde player's recording of a quest says nothing about which of its
    -- "any one of" quests came first: the Alliance's stay Alliance's.
    check("The Sunken Temple (Alliance) isn't Horde's for a recorded follow-up",
        not Q.Rules:RecordedForFaction(3445, "Horde"))
    check("Argent Dawn Commission (Alliance) isn't Horde's either", not Q.Rules:RecordedForFaction(5401, "Horde"))
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-04, the user: "operative bijou is marked leads to lower black
-- rock spire, but the turn in is inside of lbrs and it leads to another
-- quest inside, it should be under the turn in inside section", and "sewl
-- of accencsion can be picked up inside lbrs show it there despite being
-- greyed out it should still be greyed out".
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 2, "WARRIOR", 56
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local lbrs
    for _, e in ipairs(Index:List()) do if e.name == "Lower Blackrock Spire" then lbrs = e end end
    local F = Q.DungeonFocus
    -- Operative Bijou (4981): no objectives, handed in to Bijou inside;
    -- leads to Bijou's Belongings and Bijou's Reconnaissance Report (4983).
    LOG[#LOG + 1] = { questID = 4981, title = "Operative Bijou", objectives = {}, level = 59, ready = true }
    Q.State.Serial = Q.State.Serial + 1
    local plan = Plan:Evaluate(lbrs)
    local row
    for _, r in ipairs(plan.quests) do if r.id == 4983 then row = r end end
    check("Bijou's Reconnaissance Report: its step in the log, to hand in", row and row.state == "turnin" and row.step == 4981,
        row and (tostring(row.state) .. " " .. tostring(row.step)))
    check("Operative Bijou: handed in inside", row and row.turnInInside == true)
    check("it isn't gathering left", (plan.gatherLeft or 0) == (plan.counts.pickup or 0) + (plan.counts.chain or 0)
        + (plan.counts.turnin or 0) - 1, plan.gatherLeft)
    check("the tracker keeps it in every phase", plan.allow[4981] == true)
    local q = Q.State:GetQuest(4981)
    check("tracker heading: Turn in inside", F:GroupFor(q, plan) == "Turn in inside " .. lbrs.name, F:GroupFor(q, plan))
    F:SetJournal(lbrs.id)
    DJ:SetTab("quests")
    ok("journal with Operative Bijou in the log", function() DJ:Render() end)
    -- Operative Bijou is on Lower Blackrock Spire's list itself too: one
    -- card for it (the user: "we have operative bijou twice keep the one
    -- that shows the chain on expand").
    local section, card
    local where, bijou = {}, 0
    for i = 1, #DJ.Rows do
        local r = DJ.Rows[i]
        if r:IsShown() then
            if r.kind == "section" then section = r.section
            elseif r.kind == "quest" then
                if r.questID == 4981 then bijou = bijou + 1; card = r; where[4981] = section end
                if r.goal == 4742 then where[4742] = section end
            end
        end
    end
    check("journal: Operative Bijou once", bijou == 1, bijou)
    check("journal: Operative Bijou under Turn in inside", where[4981] == "q_turninside", where[4981])
    -- Opened, as a Leads to card shows its chain.
    if card and card.cardFold and DJ:IsFolded(card.cardFold, true) then
        DJ:ToggleFold(card.cardFold, true)
        DJ:Render()
    end
    local steps = {}
    local after = false
    for i = 1, #DJ.Rows do
        local r = DJ.Rows[i]
        if r:IsShown() then
            if r.kind == "quest" then
                after = r.questID == 4981
                if after then card = r end
            elseif after and r.kind == "step" then
                steps[#steps + 1] = r.questID
            end
        end
    end
    check("journal: opened, the chain's steps: Operative Bijou, Bijou's Belongings, the report",
        table.concat(steps, ",") == "4981,4982,4983", table.concat(steps, ","))
    local text = card and card.text:GetText() or ""
    check("journal: it shows the step, where it's handed in and what it leads to",
        text:find("Operative Bijou", 1, true) ~= nil and text:find("Bijou", 1, true) ~= nil
        and text:find("leads to Bijou's Reconnaissance Report", 1, true) ~= nil and text:find("step 1 of", 1, true) ~= nil, text)
    check("journal: Turn in inside on the right", card and (card.right:GetText() or ""):find("Turn in inside", 1, true) ~= nil,
        card and card.right:GetText())
    -- Seal of Ascension (4742), from Vaelan inside: too high at 56, so
    -- greyed, under Pick up inside.
    local seal
    for _, r in ipairs(plan.quests) do if r.id == 4742 then seal = r end end
    check("Seal of Ascension at 56: too high, picked up inside", seal and seal.state == "level" and seal.pickInside == true,
        seal and tostring(seal.state))
    check("journal: Seal of Ascension under Pick up inside, not Quests to gather", where[4742] == "q_inside", where[4742])
    -- The Fast order (Dungeon mode on it) stops before the turn-in inside.
    local Route = Q.DungeonRoute
    F:SetDungeon(lbrs.id, true)
    F:SetMode("dungeon")
    Route.cache = nil
    local built = Route:Get()
    local inside, any = false, false
    for _, st in ipairs(built and built.stops or {}) do
        any = true
        if st.questID == 4981 or st.questID == 4982 then inside = true end
    end
    check("Fast order: other stops, but none for Operative Bijou's turn-in or after it", any and not inside)
    F:SetMode("quests")
    LOG[#LOG] = nil
    Q.State.Serial = Q.State.Serial + 1
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-04, the user: "gathering for lower and upper both show breast
-- plate and legplates of the chromatic defier the real deal is this quest
-- starts inside upper from a dragonsapwn named awbee ... just mark this as
-- picked up inside and mark the start of the chain".
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 2, "WARRIOR", 55
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local lbrs, ubrs
    for _, e in ipairs(Index:List()) do
        if e.name == "Lower Blackrock Spire" then lbrs = e end
        if e.name == "Upper Blackrock Spire" then ubrs = e end
    end
    local function rowIn(e, id)
        for _, r in ipairs(Plan:Evaluate(e).quests) do if r.id == id then return r end end
    end
    check("Chromatic armour off Lower Blackrock Spire's list", rowIn(lbrs, 5166) == nil and rowIn(lbrs, 5167) == nil)
    for _, id in ipairs({ 5166, 5167 }) do
        local r = rowIn(ubrs, id)
        check(("%d: too high, its chain starting with The Matron Protectorate, picked up inside"):format(id),
            r and r.state == "level" and r.step == 5160 and r.pickInside == true,
            r and (tostring(r.state) .. " step " .. tostring(r.step)))
    end
    Q.DungeonFocus:SetJournal(ubrs.id)
    DJ:SetTab("quests")
    ok("journal on Upper Blackrock Spire", function() DJ:Render() end)
    -- One card, for the quest the chain starts with (the user: "it should
    -- show the quest that starts the chain not these 2").
    local r1, r2 = rowIn(ubrs, 5166), rowIn(ubrs, 5167)
    check("one card for the pair: Legplates goes with Breastplate's", r2 and r2.dupOf == 5166 and r1
        and r1.leadsToAll and table.concat(r1.leadsToAll, ",") == "5166,5167")
    local section, where, text, cards, card = nil, nil, "", 0, nil
    for i = 1, #DJ.Rows do
        local r = DJ.Rows[i]
        if r:IsShown() then
            if r.kind == "section" then section = r.section
            elseif r.kind == "quest" and (r.goal == 5166 or r.goal == 5167 or r.questID == 5160) then
                cards = cards + 1
                where, text, card = section, r.text:GetText() or "", r
            end
        end
    end
    check("journal: one card", cards == 1, cards)
    check("journal: it's The Matron Protectorate", card and card.questID == 5160, card and card.questID)
    check("journal: under Pick up inside, greyed", where == "q_inside" and text:find("^|cff7f7f7f") ~= nil, where)
    check("journal: its title says what it needs", text:find("The Matron Protectorate", 1, true) ~= nil
        and text:find(" - needs level 57", 1, true) ~= nil, text)
    check("journal: folded, it still says who gives it and what it leads to",
        text:find("Awbee - leads to Breastplate of the Chromatic Flight and Legplates of the Chromatic Defier", 1, true) ~= nil, text)
    -- "n later" counts cards: the pair once.
    local plan, cardsLater = Plan:Evaluate(ubrs), 0
    for _, r in ipairs(plan.quests) do
        if (r.state == "level" or r.state == "rep") and not r.dupOf then cardsLater = cardsLater + 1 end
    end
    check("journal: 'n later' counts the pair once", plan.later == cardsLater
        and plan.later < (plan.counts.level or 0) + (plan.counts.rep or 0)
        and (DJ.Summary:GetText() or ""):find(cardsLater .. " later", 1, true) ~= nil, DJ.Summary:GetText())
    -- Opened: the chain, then both quests.
    if card and card.cardFold and DJ:IsFolded(card.cardFold, true) then
        DJ:ToggleFold(card.cardFold, true)
        DJ:Render()
    end
    local steps, after = {}, false
    for i = 1, #DJ.Rows do
        local r = DJ.Rows[i]
        if r:IsShown() then
            if r.kind == "quest" then after = r.questID == 5160
            elseif after and r.kind == "step" then steps[#steps + 1] = r.questID end
        end
    end
    check("journal: opened, the chain to both", table.concat(steps, ",") == "5160,5161,5162,5164,5166,5167", table.concat(steps, ","))
    -- Only those two (the user, 2026-12-05: "i only wanted you t touch the
    -- quest i named in the prompts"): nothing else is a card for its
    -- chain's first quest, or merged into one; greyed quests are
    -- themselves.
    local others, notSelf = {}, {}
    local named = { ["Egg Collection"] = 1, ["Menethil's Gift"] = 1, ["Cap of the Scarlet Savant"] = 1,
        ["Leggings of Arcana"] = 1, ["Breastplate of Bloodthirst"] = 1, ["Libram of Rapidity"] = 1,
        ["The Lich, Ras Frostwhisper"] = 1, ["Dawn's Gambit"] = 1 }
    for _, e in ipairs(Index:List()) do
        for _, row in ipairs(Plan:Evaluate(e).quests) do
            if (row.startCard or row.leadsToAll or (row.dupOf and not row.leadsTo and Q.Catalog:JournalStart(row.id) == nil
                and not (Q.State:IsInLog(row.dupOf)))) and row.id ~= 5166 and row.id ~= 5167 then
                others[#others + 1] = e.name .. ":" .. row.id
            end
            local h = Q.Catalog:GetHeader(row.id)
            if h and named[h.name] and (row.state == "level" or row.state == "rep") and row.step ~= row.id then
                notSelf[#notSelf + 1] = h.name .. ">" .. tostring(row.step)
            end
        end
    end
    check("only the Chromatic armour has a card for its chain's first quest", #others == 0, table.concat(others, ","))
    check("Egg Collection, Menethil's Gift, Stratholme's armour, ... greyed as themselves", #notSelf == 0,
        table.concat(notSelf, ","))
    -- A step in the log: the row is that step's, even with the armour too
    -- high (Leads to, not a greyed Level row).
    LOG[#LOG + 1] = { questID = 5160, title = "The Matron Protectorate", objectives = {}, level = 60, ready = true }
    Q.State.Serial = Q.State.Serial + 1
    local r = rowIn(ubrs, 5166)
    check("with The Matron Protectorate in the log: that step, to hand in", r and r.state == "turnin" and r.step == 5160,
        r and (tostring(r.state) .. " step " .. tostring(r.step)))
    LOG[#LOG] = nil
    Q.State.Serial = Q.State.Serial + 1
    -- Another class's step on the chain's path names the quest itself.
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 2, "WARRIOR", 50
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local bad = {}
    for _, e in ipairs(Index:List()) do
        for _, row in ipairs(Plan:Evaluate(e).quests) do
            if (row.state == "level" or row.state == "rep") and row.step ~= row.id and Q.Catalog:OtherClassQuest(row.step) then
                bad[#bad + 1] = row.id .. ">" .. row.step
            end
        end
    end
    check("no greyed row names another class's step to start with", #bad == 0, table.concat(bad, ","))
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-04, the user: "urok doomhowl on lowers is marked ot the side
-- turn in inside but it should say in your log, the quest isnt done at my
-- state i still need to collect the mojo".
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 2, "WARRIOR", 56
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local lbrs
    for _, e in ipairs(Index:List()) do if e.name == "Lower Blackrock Spire" then lbrs = e end end
    LOG[#LOG + 1] = { questID = 4867, title = "Urok Doomhowl", objectives = { { text = "Omokk's Head: 0/1", finished = false } },
        level = 60, ready = false }
    Q.State.Serial = Q.State.Serial + 1
    local function urok()
        Q.DungeonFocus:SetJournal(lbrs.id)
        DJ:SetTab("quests")
        DJ:Render()
        local section
        for i = 1, #DJ.Rows do
            local r = DJ.Rows[i]
            if r:IsShown() then
                if r.kind == "section" then section = r.section
                elseif r.kind == "quest" and r.questID == 4867 then return r, section end
            end
        end
    end
    local card, section = urok()
    local right = card and (card.right:GetText() or "") or ""
    check("Urok Doomhowl not done: under Inside, 'In your log'", section == "q_held",
        section)
    check("Urok Doomhowl not done: not 'Turn in inside'", card and not right:find("Turn in inside", 1, true)
        and right:find("In your log", 1, true) ~= nil, right)
    LOG[#LOG].ready = true
    Q.State.Serial = Q.State.Serial + 1
    card, section = urok()
    right = card and (card.right:GetText() or "") or ""
    check("Urok Doomhowl done: Turn in inside", section == "q_turninside" and right:find("Turn in inside", 1, true) ~= nil,
        tostring(section) .. " " .. right)
    LOG[#LOG] = nil
    Q.State.Serial = Q.State.Serial + 1
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

do
    local C = Q.Catalog
    local goals = AzerothAtlas.QuestData.DungeonGoals or {}
    -- Then (2026-12-05) the whole chain: "we only want to show this entire
    -- chain in the tier 0.5 quest chain, we have a whole section just for
    -- those". Every quest of the page's chains, and each class's version
    -- of a step (the same name), in no dungeon's list; the page keeps its
    -- own.
    local DI = Index
    local t05ids, t05names, page = {}, {}, nil
    for _, e in ipairs(DI:Chains()) do if e.name == "Tier 0.5" then page = e end end
    local function addT05(id)
        t05ids[id] = true
        local h = C:GetHeader(id)
        if h and h.name then t05names[h.name] = true end
    end
    for _, q in ipairs(page and page.data.quests or {}) do
        addT05(q.id)
        for _, id in ipairs(DI:Chain(q.id)) do addT05(id) end
        for _, id in ipairs((AzerothAtlas.QuestData.UnlockChains or {})[q.id] or {}) do addT05(id) end
    end
    local t05, onPage = {}, 0
    for entry, list in pairs(goals) do
        for _, g in ipairs(list) do
            local h = C:GetHeader(g)
            local inChain = t05ids[g] or (h and t05names[h.name])
            if tostring(entry):find("^chain:") then
                if inChain then onPage = onPage + 1 end
            elseif inChain then
                t05[#t05 + 1] = entry .. ":" .. g
            end
        end
    end
    check("Tier 0.5 page found, its chain known", page ~= nil and t05names["Final Preparations"]
        and t05names["Three Kings of Flame"] and t05names["Just Compensation"])
    check("no Tier 0.5 quest in a dungeon's list (Final Preparations, Return to Bodley, ...)", #t05 == 0,
        table.concat(t05, ","))
    check("the Tier 0.5 page keeps its own", onPage > 0, onPage)
    check("...still quests in the game", not C:IsBlacklisted(8996) and not C:IsBlacklisted(8940) and C.Quests[8996] ~= nil
        and not C:IsBlacklisted(8994))
end

-- 2026-12-05, the user: "for upper the quest blackhands command is showing
-- to pick up from just outisde the brs entrance, this quest is not in game
-- yet hide it"; "for lower the quest mothers milk ... should not be under
-- outside dungeon ... we want it under the inside list ... add notes on
-- this to make players understand to get posioned form the boss then
-- hurry to flames crest".
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 2, "WARRIOR", 58
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local lbrs, ubrs
    for _, e in ipairs(Index:List()) do
        if e.name == "Lower Blackrock Spire" then lbrs = e end
        if e.name == "Upper Blackrock Spire" then ubrs = e end
    end
    local function rowIn(e, id)
        for _, r in ipairs(Plan:Evaluate(e).quests) do if r.id == id then return r end end
    end
    check("Blackhand's Command: not in game, hidden", Q.Catalog:IsBlacklisted(7761) and rowIn(ubrs, 7761) == nil
        and rowIn(lbrs, 7761) == nil)
    LOG[#LOG + 1] = { questID = 4866, title = "Mother's Milk", objectives = { { text = "Milked: 0/1", finished = false } },
        level = 60, ready = false }
    Q.State.Serial = Q.State.Serial + 1
    local r = rowIn(lbrs, 4866)
    check("Mother's Milk in the log: an inside quest, not outside", r and r.state == "packed" and not r.outside,
        r and (tostring(r.state) .. " outside " .. tostring(r.outside)))
    check("Mother's Milk: Lower Blackrock Spire's only", rowIn(ubrs, 4866) == nil)
    Q.DungeonFocus:SetJournal(lbrs.id)
    DJ:SetTab("quests")
    DJ:Render()
    local section
    for i = 1, #DJ.Rows do
        local row = DJ.Rows[i]
        if row:IsShown() then
            if row.kind == "section" then section = row.section
            elseif row.kind == "quest" and row.questID == 4866 then break end
        end
    end
    check("journal: Mother's Milk under Inside Lower Blackrock Spire", section == "q_held", section)
    local group = Q.DungeonFocus:GroupFor(Q.State:GetQuest(4866), Plan:Evaluate(lbrs)) or ""
    check("tracker: Mother's Milk with the inside quests", group:find("^Inside") ~= nil, group)
    local note = Q.Catalog:ObjectiveNote(4866, "Milked: 0/1")
    local text = note and ((note.note or "") .. " " .. (note.tip or "")) or ""
    check("its note: get poisoned by Mother Smolderweb, hurry to Ragged John in Flame Crest",
        text:find("Mother Smolderweb", 1, true) ~= nil and text:find("Flame Crest", 1, true) ~= nil
        and text:find("Kargath", 1, true) ~= nil and note.gotoPlace ~= nil, text)
    LOG[#LOG] = nil
    Q.State.Serial = Q.State.Serial + 1
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-05, the user, level 56 Horde with For The Horde! (kill Rend,
-- in Upper Blackrock Spire; step 4 of Blood of the Black Dragon
-- Champion's chain): "the tracker on the gather section it has 8+ steps
-- going through this chain ... at my current state do quest inside
-- dungeon hide rest of chain from the fast tracker steps, once the quest
-- is done move it to the turn in state, after the quest is turned in, show
-- all the next steps to get to blood of the back dragon champion in the
-- fast tracker".
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 2, "WARRIOR", 56
    DONE[98325], DONE[4903], DONE[4941] = true, true, true
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local ubrs
    for _, e in ipairs(Index:List()) do if e.name == "Upper Blackrock Spire" then ubrs = e end end
    local F, Route = Q.DungeonFocus, Q.DungeonRoute
    local chainIds = { [4974] = 1, [6602] = 1 }
    for _, id in ipairs(Index:Chain(6602)) do chainIds[id] = 1 end
    local function state()
        Q.State.Serial = Q.State.Serial + 1
        local plan = Plan:Evaluate(ubrs)
        local rows = {}
        for _, r in ipairs(plan.quests) do rows[r.id] = r end
        F:SetDungeon(ubrs.id, true)
        F:SetMode("dungeon")
        Route.cache = nil
        local built = Route:Get()
        local chainStops = 0
        for _, st in ipairs(built and (built.stops or built) or {}) do
            if type(st) == "table" and st.questID and chainIds[st.questID] and st.questID ~= 4974 then
                chainStops = chainStops + 1
            end
        end
        return plan, rows, chainStops
    end
    -- As the user has it: Operative Bijou in the log too, to hand in inside.
    LOG[#LOG + 1] = { questID = 4981, title = "Operative Bijou", objectives = {}, level = 59, ready = true }
    LOG[#LOG + 1] = { questID = 4974, title = "For The Horde!",
        objectives = { { text = "Head of Rend Blackhand: 0/1", finished = false } }, level = 60, ready = false }
    local plan, rows, stops = state()
    check("For The Horde!, Rend alive: an inside quest", rows[4974] and rows[4974].state == "packed" and not rows[4974].outside)
    check("...Blood of the Black Dragon Champion waits for it", rows[6602] and rows[6602].dupHeld == true)
    check("...nothing to gather: Ready", plan.gatherLeft == 0 and plan.phase == "ready",
        tostring(plan.gatherLeft) .. " " .. tostring(plan.phase))
    check("...no Fast order steps through the chain", stops == 0, stops)
    LOG[#LOG].ready = true
    LOG[#LOG].objectives[1].finished = true
    plan, rows, stops = state()
    check("For The Horde! done: to turn in (Thrall)", rows[4974] and rows[4974].state == "ready" and not rows[4974].turnInInside)
    check("...the chain still waits", rows[6602] and rows[6602].dupHeld == true and stops == 0 and plan.gatherLeft == 0,
        tostring(plan.gatherLeft) .. " " .. stops)
    local group = F:GroupFor(Q.State:GetQuest(4974), plan) or ""
    check("...tracker: not with the inside quests", not group:find("^Inside"), group)
    LOG[#LOG] = nil
    DONE[4974] = true
    plan, rows, stops = state()
    check("handed in: on to Blood of the Black Dragon Champion, What the Wind Carries first",
        rows[6602] and rows[6602].step == 6566 and not rows[6602].dupHeld, rows[6602] and tostring(rows[6602].step))
    check("...its steps in the Fast order", plan.phase == "gather" and stops > 0, tostring(plan.phase) .. " " .. stops)
    LOG[#LOG] = nil
    DONE[98325], DONE[4903], DONE[4941], DONE[4974] = nil, nil, nil, nil
    Q.State.Serial = Q.State.Serial + 1
    Route.cache = nil
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-05, the user, Blackmaw Hold, level 56 Horde: "You land by some
-- quest givers and the fast routing sends you way off to a further quest
-- giver ... right by the flight path where you land ... picking that one up
-- step 1". And, The Legashi Threat handed in, Blackmaw Pouches picked up:
-- "fast tracker tells us turn in black maw pouches pick up black maw
-- pouches pick up report rageroar and the fast tracker gets stuck there
-- because i would need to go to dungeon and do quest to turn it in, then
-- also i wouldnt be able to pick it up again this is a glitch".
-- 2026-12-06, the user: "I cannot pick up report to rageroar on the twin
-- bears until I am neutral with timbermaw hold, reflec this in journal and
-- tracker and track the rep status"; Feeding Time! is picked up from the
-- Flesh-Eating Lasher near the end of the dungeon (Wowhead); "make the pick
-- up inside dungeon section collapsable like the rest".
do
    -- Stops near where you stand come first. The cheapest walk alone left
    -- the near one (n, ~90 yards) for the way back to the dungeon.
    local function node(key, x, y)
        return { key = key, kind = "pickup", questID = 1, res = { x = x, y = y, cont = 1 }, pre = {} }
    end
    local seq = Q.DungeonRoute._order({ node("far", 300, 0), node("near", 0, 20) }, 0, 0, 1, { x = 0, y = 25, cont = 1 })
    check("order: the quest giver by you first", seq[1] and seq[1].key == "near", seq[1] and seq[1].key)
    seq = Q.DungeonRoute._order({ node("far", 300, 0), node("past", 0, 40) }, 0, 0, 1, { x = 0, y = 45, cont = 1 })
    check("order: one farther off (180 yards) can still wait", seq[1] and seq[1].key == "far", seq[1] and seq[1].key)

    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 5, "PRIEST", 56
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local bmh
    for _, e in ipairs(Index:List()) do if e.name == "Blackmaw Hold" then bmh = e end end
    check("Blackmaw Hold found", bmh ~= nil)
    local goals = {}
    for _, id in ipairs(Index:Goals(bmh)) do goals[id] = true end
    check("one Blackmaw Pouches: not the second (96246)", goals[97327] and not goals[96246])
    check("Blackmaw Pouches is done inside Blackmaw Hold", Q.Catalog:GetQuestDungeon(97327) == bmh.key,
        tostring(Q.Catalog:GetQuestDungeon(97327)))
    local at = {}
    for i, id in ipairs(Index:Chain(92065)) do at[id] = i end
    check("Blackmaw Reclamation: Forever Dungeon Journal's chain (Report to Rageroar after The Legashi Threat)",
        at[86746] and at[86752] and at[86746] < at[86752] and not at[97327])
    local F, Route = Q.DungeonFocus, Q.DungeonRoute
    local function stops()
        Q.State.Serial = Q.State.Serial + 1
        local plan = Plan:Evaluate(bmh)
        F:SetDungeon(bmh.id, true)
        F:SetMode("dungeon")
        Route.cache = nil
        local built = Route:Get()
        local keys = {}
        for _, st in ipairs(built and built.stops or {}) do keys[st.key] = true end
        local rows = {}
        for _, r in ipairs(plan.quests) do rows[r.id] = r end
        return keys, rows
    end
    DONE[86746] = true
    REP[576] = -1500     -- Unfriendly 1500/3000 with Timbermaw Hold
    local keys, rows = stops()
    check("Legashi Threat handed in: pick up Blackmaw Pouches", keys["p:97327"])
    check("...not handed in before the run, no second one",
        not keys["t:97327"] and not keys["p:96246"])
    -- Report to Rageroar and The Twin Bears wait for Neutral with Timbermaw
    -- Hold: no stops, greyed in the journal with where you stand.
    check("Unfriendly: Report to Rageroar isn't offered", not Q.Catalog:IsAvailableNow(86752, Plan:Opts()))
    check("...no stops for it or The Twin Bears", not keys["p:86752"] and not keys["p:92066"])
    local r65, r66 = rows[92065], rows[92066]
    check("...Blackmaw Reclamation waits on the reputation, at Report to Rageroar",
        r65 and r65.state == "rep" and r65.step == 86752 and type(r65.detail) == "table"
        and r65.detail.faction == 576 and r65.detail.need == 0, r65 and r65.state)
    check("...The Twin Bears too", r66 and r66.state == "rep", r66 and r66.state)
    Q.DungeonFocus:SetJournal(bmh.id)
    local _, sub = DJ:StateText(r65)
    check("journal: needs Neutral, and where you stand",
        DJ:NeedText(r65):find("needs Neutral", 1, true) ~= nil and (sub or ""):find("Unfriendly 1500/3000", 1, true) ~= nil,
        DJ:NeedText(r65) .. " / " .. tostring(sub))
    local plan = Plan:Evaluate(bmh)
    local needs = Panel.RepNeeds(plan)
    check("tracker: one Timbermaw Hold line for both quests",
        #needs == 1 and needs[1].faction == 576 and needs[1].need == 0 and #needs[1].quests == 2, #needs)
    local text, right = Panel.RepRowText(needs[1] or { faction = 576 })
    check("tracker: its standing, and what it needs",
        text:find("Unfriendly 1500/3000", 1, true) ~= nil and right:find("needs Neutral", 1, true) ~= nil, text .. " | " .. right)
    local prow = {}
    local function addPanel(dp, font, t, dist)
        local r = NEW_FRAME()
        r.dp, r.text, r.active, r.label = dp, NEW_FRAME(), NEW_FRAME(), t
        prow[#prow + 1] = r
        return r
    end
    Panel:Render(addPanel, 230)
    local repRow
    for _, r in ipairs(prow) do if r.dp.what == "rep" then repRow = r end end
    check("tracker: the reputation row is there", repRow ~= nil)
    ok("tracker: its tooltip and click", function() if repRow then Panel:Enter(repRow); Panel:Click(repRow, "LeftButton") end end)
    REP[576] = 300
    Q.Rules.Serial = Q.Rules.Serial + 1
    keys, rows = stops()
    check("Neutral: Report to Rageroar and The Twin Bears to pick up", keys["p:86752"] and keys["p:92066"])
    check("...and no reputation line", #Panel.RepNeeds(Plan:Evaluate(bmh)) == 0)
    REP[576] = -1500
    Q.Rules.Serial = Q.Rules.Serial + 1
    LOG[#LOG + 1] = { questID = 97327, title = "Blackmaw Pouches",
        objectives = { { text = "Blackmaw Pouch: 0/5", finished = false } }, level = 60, ready = false }
    keys, rows = stops()
    check("Blackmaw Pouches in the log: inside", rows[97327] and rows[97327].state == "packed")
    check("...no stops for it or Report to Rageroar", not keys["t:97327"] and not keys["p:86752"])
    LOG[#LOG] = nil
    -- Feeding Time!: picked up inside, from the Flesh-Eating Lasher near the
    -- end; not a pickup outside with no place.
    local r67 = rows[92067]
    check("Feeding Time!: picked up inside", r67 and r67.state == "inside", r67 and r67.state)
    check("...no Fast order stop for it", not keys["p:92067"])
    local where = Panel.InsideWhere(bmh, 92067) or ""
    check("...near the end, and what to bring", where:find("near the end", 1, true) ~= nil
        and where:find("Fel-Tainted Flesh", 1, true) ~= nil, where)
    _, sub = DJ:StateText(r67)
    check("journal: says the same", (sub or ""):find("near the end", 1, true) ~= nil, sub)
    -- The Pick up inside section folds.
    plan = Plan:Evaluate(bmh)
    local function inside()
        prow = {}
        Panel:InsideRows(addPanel, bmh, plan.insidePickups)
        return prow
    end
    local open = inside()
    check("pick up inside: '-' and its quests", open[1] and open[1].label:find("^|cffa0a0a0%-") ~= nil and #open > 1,
        open[1] and open[1].label)
    Panel:Click(open[1], "LeftButton")
    local shut = inside()
    check("click: folded, '+' and nothing under it", Panel:IsInsideFolded() and #shut == 1
        and shut[1].label:find("^|cffa0a0a0%+") ~= nil, #shut)
    check("folded: room kept for the heading only", Panel:AfterRows() < 1 + #plan.insidePickups * 2)
    ok("pick up inside heading's tooltip and right-click", function() Panel:Enter(shut[1]); Panel:Click(shut[1], "RightButton") end)
    check("right-click doesn't fold it back", Panel:IsInsideFolded())
    Panel:Click(shut[1], "LeftButton")
    check("click again: open", not Panel:IsInsideFolded() and #inside() > 1)
    DONE[86746], REP[576] = nil, nil
    Q.State.Serial = Q.State.Serial + 1
    Route.cache = nil
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-07, the user, Scholomance: "dungeon tracker has us pick up the
-- invaders sourge stone quest ( 3 times from all three quest givers as if
-- they are sepearte, in forever its just Argent Officer Garush that gives
-- the quest as far as i know ) Further more this is not a quest you pick
-- up, you just collect the items and turn them in the quest are repeatable
-- too so there is no pick up these quest not for any of the 3 stone types
-- thes quest are also showing up for dire maul quest line gathering".
-- fixes/scourgestones.toml, not-in-game.toml (Light's Hope's).
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    local savedCount = _G.GetItemCount
    local BAG = {}
    _G.GetItemCount = function(id) return BAG[id] or 0 end
    local function as(faction, race, class)
        PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = faction, race, class, 60
        Q.Rules._raceBit = nil
        AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    end
    local scholo
    for _, e in ipairs(Index:List()) do if e.name == "Scholomance" then scholo = e end end
    check("Scholomance found", scholo ~= nil)
    local STONES = { 5402, 5403, 5404, 5406, 5407, 5408, 5508, 5509, 5510 }
    -- Off Scholomance's list (hand fix journal_drop; the user, 2026-12-09:
    -- "for scholomance there are quest listed for corrupters and invaders
    -- scourgestones ... black list these").
    do
        local _, set = Index:Goals(scholo)
        local any = {}
        for _, id in ipairs(STONES) do if set[id] then any[#any + 1] = id end end
        check("Scholomance: no Scourgestones on its list", #any == 0, table.concat(any, ","))
    end
    -- How a stone turn-in behaves on a dungeon's list (turn_in_only), on
    -- Scholomance's list with Garush's and Pureheart's put back for the test.
    local function putBack()
        local goals = Index:Goals(scholo)
        local list, set = {}, {}
        for _, id in ipairs(goals) do list[#list + 1] = id; set[id] = true end
        for _, id in ipairs({ 5403, 5404, 5406, 5407 }) do
            if not set[id] then list[#list + 1] = id; set[id] = true end
        end
        scholo.goals, scholo.goalSet = list, set
    end
    local F, Route = Q.DungeonFocus, Q.DungeonRoute
    local function look(e)
        Q.State.Serial = Q.State.Serial + 1
        local plan = Plan:Evaluate(e)
        F:SetDungeon(e.id, true)
        F:SetMode("dungeon")
        Route.cache = nil
        local built = Route:Get()
        local keys = {}
        for _, st in ipairs(built and built.stops or {}) do keys[st.key] = true end
        local rows, stones = {}, {}
        for _, r in ipairs(plan.quests) do
            rows[r.id] = r
            for _, id in ipairs(STONES) do if r.id == id then stones[#stones + 1] = id end end
        end
        return plan, rows, stones, keys
    end

    as("Horde", 5, "PRIEST")
    putBack()
    -- No commission yet: Garush's is the quest to pick up first (not
    -- Pureheart's, nor Zverenhoff's, not in the game).
    local plan, rows, stones, keys = look(scholo)
    -- (Either commission opens the stones: Garush's at The Bulwark, or Duke
    -- Zverenhoff's at the old Light's Hope Chapel, back on 2026-12-09.)
    check("no commission: an Argent Dawn Commission to pick up first, Garush's or Zverenhoff's",
        rows[5407] and rows[5407].state == "pickup" and (rows[5407].step == 5405 or rows[5407].step == 5503),
        rows[5407] and (tostring(rows[5407].state) .. " " .. tostring(rows[5407].step)))
    local giver = Q.Catalog:GetEndpoints(5405, false)
    check("...Garush's at The Bulwark", giver and giver[1]:find("^10839|1420|") ~= nil, giver and giver[1])
    giver = Q.Catalog:GetEndpoints(5503, false)
    check("...Zverenhoff's at the old Light's Hope Chapel", giver and giver[1]:find("^11039|1423|32|71.62|50.05") ~= nil,
        giver and giver[1])
    DONE[5405] = true       -- Garush's Argent Dawn Commission
    plan, rows, stones, keys = look(scholo)
    table.sort(stones)
    check("Horde: one Invader's and one Corruptor's, Garush's (5406, 5407)",
        #stones == 2 and stones[1] == 5406 and stones[2] == 5407, table.concat(stones, ","))
    giver = Q.Catalog:GetEndpoints(5407, false)
    check("...Invader's is Garush's, at The Bulwark", giver and giver[1]:find("^10839|1420|") ~= nil, giver and giver[1])
    check("...nothing to pick up: Collect", rows[5407] and rows[5407].state == "collect"
        and rows[5406] and rows[5406].state == "collect", rows[5407] and rows[5407].state)
    check("...not gathering: no pickups, no Fast order stops",
        not plan.pickups[5407] and not plan.pickups[5406] and not keys["p:5407"] and not keys["p:5406"])
    local gatherRows = 0
    for _, r in ipairs(plan.quests) do
        if r.state == "pickup" or r.state == "chain" or r.state == "turnin" then gatherRows = gatherRows + 1 end
    end
    check("...not counted as left to gather", plan.gatherLeft <= gatherRows, plan.gatherLeft)
    Q.DungeonFocus:SetJournal(scholo.id)
    local right, sub = DJ:StateText(rows[5407])
    check("journal: who takes them, as often as you like",
        (sub or ""):find("Nothing to pick up", 1, true) ~= nil and (sub or ""):find("Argent Officer Garush", 1, true) ~= nil
        and (sub or ""):find("as often as you like", 1, true) ~= nil, sub)
    check("journal: Collect", (right or ""):find("Collect", 1, true) ~= nil, right)
    BAG[12841] = 7
    right = DJ:StateText(rows[5407])
    check("journal: the stones in your bags", (right or ""):find("7 in bags", 1, true) ~= nil, right)
    ok("journal: Scholomance renders, with its stones to collect", function() DJ:Render() end)
    BAG[12841] = nil
    -- Repeatable: handed in once, still one to collect for.
    DONE[5407] = true
    plan, rows = look(scholo)
    check("handed in before: still Collect", rows[5407] and rows[5407].state == "collect", rows[5407] and rows[5407].state)
    DONE[5407], DONE[5405] = nil, nil

    as("Alliance", 1, "WARRIOR")
    putBack()
    DONE[5401] = true       -- Pureheart's Argent Dawn Commission
    plan, rows, stones = look(scholo)
    table.sort(stones)
    check("Alliance: Pureheart's (5403, 5404)", #stones == 2 and stones[1] == 5403 and stones[2] == 5404,
        table.concat(stones, ","))
    giver = Q.Catalog:GetEndpoints(5403, false)
    check("...Invader's is Pureheart's, at Chillwind Camp", giver and giver[1]:find("^10840|1422|") ~= nil, giver and giver[1])
    DONE[5401] = nil
    scholo.goals, scholo.goalSet = nil, nil

    -- Dire Maul: its only Corruptor's Scourgestone is a Scourge Invasion boss.
    for _, e in ipairs(Index:List()) do
        if e.inst == 429 then
            local _, set = Index:Goals(e)
            local any = false
            for _, id in ipairs(STONES) do if set[id] then any = true end end
            check(e.name .. ": no Scourgestones", not any)
        end
    end
    -- Light's Hope's turn-ins are in the game after all (the user,
    -- 2026-12-09: "this is at the old lights hope chapel tiny now not the
    -- new subzone"): never picked up, with where, and on no dungeon's list.
    check("Light's Hope's turn-ins back, never picked up", not Q.Catalog:IsBlacklisted(5508)
        and not Q.Catalog:IsBlacklisted(5509) and not Q.Catalog:IsBlacklisted(5510) and not Q.Catalog:IsBlacklisted(5503)
        and Q.Catalog:TurnInOnly(5508) and Q.Catalog:TurnInOnly(5509) and Q.Catalog:TurnInOnly(5510))
    check("...handed in at the old chapel", (Q.Catalog:TurnInNote(5509) or ""):find("old Light's Hope Chapel", 1, true) ~= nil,
        Q.Catalog:TurnInNote(5509))
    local listed = {}
    for _, e in ipairs(Index:List()) do
        local _, set = Index:Goals(e)
        for _, id in ipairs({ 5508, 5509, 5510 }) do if set[id] then listed[#listed + 1] = e.name .. ":" .. id end end
    end
    check("...on no dungeon's list", #listed == 0, table.concat(listed, ", "))

    _G.GetItemCount = savedCount
    Q.State.Serial = Q.State.Serial + 1
    Route.cache = nil
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-07, the user, Scholomance's Dawn's Gambit line: "when we turn in
-- return to tinkee we can directly pick up egg freezing after no need to go
-- back to winterspring"; then "do not direct to complete egg freezing before
-- proceeding on the scholomance line just mention in the scholomance
-- tracker that we need to complete the querst in egg freezing in upper
-- black rock spire to proceed further on this chain do not making a
-- requirement for the fast gathering tracker part"; then "doing egg
-- freezing should stay in the leads to scholo category just note that that
-- step and the next step egg collection both happen in upper black rock".
do
    local savedFaction, savedLevel, savedRace, savedClass = PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class
    PLAYER.faction, PLAYER.race, PLAYER.class, PLAYER.level = "Horde", 2, "WARRIOR", 58
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
    local Route = Q.DungeonRoute
    local savedOpt = Q.Core.Opt
    Q.Core.Opt = function(self, k) if k == "DungeonFastest" then return true end return savedOpt(self, k) end
    local scholo, ubrs
    for _, e in ipairs(Index:List()) do
        if e.name == "Scholomance" then scholo = e end
        if e.name == "Upper Blackrock Spire" then ubrs = e end
    end
    local function has(list, x) for _, v in ipairs(list) do if v == x then return true end end return false end
    check("Dawn's Gambit: no Tinkee Steamboil (4907) in its chain", not has(Index:Chain(4771), 4907)
        and has(Index:Chain(4771), 4734), table.concat(Index:Chain(4771), ","))
    check("Egg Collection: no Tinkee Steamboil either", not has(Index:Chain(4735), 4907))
    local function look(e)
        Q.State.Serial = Q.State.Serial + 1
        local plan = Plan:Evaluate(e)
        local byId = {}
        for _, r in ipairs(plan.quests) do byId[r.id] = r end
        Focus:SetDungeon(e.id, true)
        Focus:SetMode("dungeon")
        Route.cache = nil
        local built = Route:Get()
        local keys = {}
        for _, s in ipairs(built and built.stops or {}) do keys[s.key] = true end
        return plan, byId, keys
    end
    -- The tracker, drawn: its lines' text, colours taken out.
    local T = Q.Tracker
    local win = NEW_FRAME()
    win.content = NEW_FRAME()
    win.GetWidth = function() return 260 end
    win.GetHeight = function() return 4000 end
    win.SetTitle = function() end
    local origAcquire = T.AcquireRow
    T.AcquireRow = function(self, i)
        local row = origAcquire(self, i)
        if not rawget(row, "_wrapped") then
            rawset(row, "_wrapped", true)
            rawset(row, "Show", function(f) rawset(f, "_hidden", false) end)
            rawset(row, "Hide", function(f) rawset(f, "_hidden", true) end)
            rawset(row.text, "SetText", function(f, t) rawset(f, "_t", t) end)
        end
        return row
    end
    local function trackerLines()
        T.Win = win
        T:Render()
        local out = {}
        for i = 1, #T.Rows do
            local row = T.Rows[i]
            if not rawget(row, "_hidden") then
                out[#out + 1] = (rawget(row.text, "_t") or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
            end
        end
        T.Win = nil
        return out
    end
    local function lineAt(lines, text)
        for i, l in ipairs(lines) do if l:find(text, 1, true) then return i end end
    end
    for _, id in ipairs({ 4726, 4808, 4809, 4810 }) do DONE[id] = true end
    local plan, byId, keys = look(scholo)
    local r = byId[4771]
    check("Return to Tinkee handed in: Egg Freezing next, from Tinkee", r and r.state == "pickup" and r.step == 4734,
        r and (tostring(r.state) .. " " .. tostring(r.step)))
    check("...Fast order: pick it up, nothing after it, no Winterspring",
        keys["p:4734"] and not keys["t:4734"] and not keys["p:4907"] and not keys["p:4735"])
    local before = plan.gatherLeft
    LOG[#LOG + 1] = { questID = 4734, title = "Egg Freezing",
        objectives = { { text = "Test the Eggscilliscope Prototype", finished = false } }, level = 60 }
    plan, byId, keys = look(scholo)
    r = byId[4771]
    check("Egg Freezing in the log: Dawn's Gambit waits on it in Upper Blackrock Spire",
        r and r.state == "chain" and r.waitsIn == "Upper Blackrock Spire", r and tostring(r.waitsIn))
    check("...not gathering", plan.gatherLeft == before - 1, tostring(before) .. " -> " .. tostring(plan.gatherLeft))
    local any = false
    for _, id in ipairs({ 4734, 4735, 5522, 5531, 4771 }) do
        if keys["p:" .. id] or keys["t:" .. id] then any = true end
    end
    check("...no Fast order stops for the chain, the others still there", not any and keys["p:5382"] ~= nil)
    check("...it stays under Leads to Scholomance", plan.allow[4734] == true
        and Focus:GroupFor(Q.State:GetQuest(4734), plan) == "Leads to Scholomance",
        Focus:GroupFor(Q.State:GetQuest(4734), plan))
    local note = Panel.ElsewhereNote(4734, plan)
    check("...noting it and Egg Collection are done in Upper Blackrock Spire",
        note == "This step and the next, Egg Collection, are both done in Upper Blackrock Spire.", note)
    local lines = trackerLines()
    local head, title, under = lineAt(lines, "Leads to Scholomance"), lineAt(lines, "Egg Freezing"),
        lineAt(lines, "This step and the next, Egg Collection")
    check("...the tracker: under its title, in Leads to Scholomance", head and title and under
        and head < title and under == title + 1, table.concat(lines, " | "))
    -- (The user, 2026-12-07: "have a flag in the journal and tracker saying
    -- that this step happens in uppers".) The journal's card says it too.
    local function eggCard(e, id)
        Q.DungeonFocus:SetJournal(e.id)
        DJ:SetTab("quests")
        DJ:Render()
        local section
        for i = 1, #DJ.Rows do
            local row = DJ.Rows[i]
            if row.kind == "section" then section = row.section end
            if row.kind == "quest" and row.questID == (id or 4734) then return row.text:GetText() or "", section end
        end
    end
    local card, sec = eggCard(scholo)
    check("...the journal: Egg Freezing's card flags Upper Blackrock Spire, under Leads to",
        card and card:find("This step and the next, Egg Collection, are both done in Upper Blackrock Spire.", 1, true)
        and sec == "q_leads", tostring(sec) .. " " .. tostring(card))
    card, sec = eggCard(ubrs)
    check("...Upper Blackrock Spire's journal: Egg Freezing under Inside, no flag", card
        and not card:find("done in Upper Blackrock Spire", 1, true) and sec == "q_held", tostring(sec) .. " " .. tostring(card))
    -- Upper Blackrock Spire's own Egg Collection: Egg Freezing, its step, is
    -- done in there, so it's inside work, not Leads to (the user,
    -- 2026-12-09: "move egg freezing from leads to upper black spire to
    -- inside upper black rock spire").
    local ubPlan, ub, ubKeys = look(ubrs)
    check("Upper Blackrock Spire: Egg Collection doesn't wait elsewhere, no note", ub[4735] and ub[4735].state == "chain"
        and not ub[4735].waitsIn and Panel.ElsewhereNote(4734, ubPlan) == nil)
    check("Upper Blackrock Spire: Egg Freezing is inside work, under Inside on the tracker",
        ub[4735] and ub[4735].workInside == true and ubPlan.allow[4734] == true
        and Focus:GroupFor(Q.State:GetQuest(4734), ubPlan) == "Inside Upper Blackrock Spire",
        Focus:GroupFor(Q.State:GetQuest(4734), ubPlan))
    -- (In game the data's objective sat at Searing Gorge's Sea of Cinders,
    -- outside: work outside, so Leads to. The user, 2026-12-09: "it still
    -- says leads to".)
    local geo = C:GetObjectiveGeo(4734, 1)
    check("Egg Freezing's objective: no outdoor spot, inside Blackrock Spire", geo and geo.n == 0 and geo.dungeons
        and geo.dungeons[1] == 250 and not Plan.WorkOutside(Q.State:GetQuest(4734)), geo and geo.n)
    check("...on Upper Blackrock Spire's list, not Lower's", Index:Goals(ubrs) and select(2, Index:Goals(ubrs))[4734]
        and not select(2, Index:Goals(Index.byId[812]))[4734])
    check("...not gathering, and no Fast order stops for it (handed in after the run)",
        not ubKeys["t:4734"] and not ubKeys["p:4735"], tostring(ubPlan.gatherLeft))
    -- Scholomance, again after Upper Blackrock Spire: unchanged.
    plan = look(scholo)
    check("...Scholomance still has it under Leads to", Focus:GroupFor(Q.State:GetQuest(4734), plan) == "Leads to Scholomance",
        Focus:GroupFor(Q.State:GetQuest(4734), plan))
    -- Egg Freezing needs no quest before it: held without Broodling
    -- Essence's line flagged done, the chain still stands at it (it said
    -- "pick up Broodling Essence" on both; the user, 2026-12-09: "egg
    -- freezing is still showing leads to black rock spire").
    for _, id in ipairs({ 4726, 4808, 4809, 4810 }) do DONE[id] = nil end
    ubPlan, ub = look(ubrs)
    check("Egg Freezing held, its earlier steps not flagged: Upper Blackrock Spire, inside at Egg Freezing",
        ub[4735] and ub[4735].state == "chain" and ub[4735].step == 4734 and ub[4735].workInside == true,
        ub[4735] and (tostring(ub[4735].state) .. " " .. tostring(ub[4735].step)))
    plan, byId = look(scholo)
    check("...Scholomance: waits on it in Upper Blackrock Spire", byId[4771] and byId[4771].step == 4734
        and byId[4771].waitsIn == "Upper Blackrock Spire", byId[4771] and (tostring(byId[4771].state) .. " " .. tostring(byId[4771].step)))
    for _, id in ipairs({ 4726, 4808, 4809, 4810 }) do DONE[id] = true end
    LOG[#LOG].ready = true
    LOG[#LOG].objectives[1].finished = true
    plan, byId, keys = look(scholo)
    check("Egg Freezing done: hand it in, pick up Egg Collection, then wait",
        keys["t:4734"] and keys["p:4735"] and not keys["t:4735"] and not keys["p:5522"])
    -- Done: Upper Blackrock Spire's Turn in elsewhere (Tinkee); Scholomance's
    -- Leads to (the user, 2026-12-09: "if the objective was complete it
    -- should appear on turn in section").
    check("...on Scholomance, still Leads to", Focus:GroupFor(Q.State:GetQuest(4734), plan) == "Leads to Scholomance",
        Focus:GroupFor(Q.State:GetQuest(4734), plan))
    ubPlan = look(ubrs)
    check("...on Upper Blackrock Spire, Turn in elsewhere", Focus:GroupFor(Q.State:GetQuest(4734), ubPlan) == "Turn in elsewhere",
        Focus:GroupFor(Q.State:GetQuest(4734), ubPlan))
    card, sec = eggCard(ubrs)
    check("...its journal card too", sec == "q_turnin", tostring(sec))
    plan, byId, keys = look(scholo)
    LOG[#LOG] = nil
    DONE[4734] = true
    LOG[#LOG + 1] = { questID = 4735, title = "Egg Collection",
        objectives = { { text = "Collected Dragon Egg: 0/8", finished = false } }, level = 60 }
    plan, byId, keys = look(scholo)
    note = Panel.ElsewhereNote(4735, plan)
    check("Egg Collection in the log: waits too, its note", byId[4771] and byId[4771].waitsIn ~= nil
        and not keys["t:4735"] and note == "Done in Upper Blackrock Spire.", note)
    check("...under Leads to Scholomance", Focus:GroupFor(Q.State:GetQuest(4735), plan) == "Leads to Scholomance",
        Focus:GroupFor(Q.State:GetQuest(4735), plan))
    card, sec = eggCard(scholo, 4735)
    check("...the journal: under Leads to, flagged", sec == "q_leads" and card and card:find("Done in Upper Blackrock Spire.", 1, true),
        tostring(sec) .. " " .. tostring(card))
    -- On Upper Blackrock Spire it's the dungeon's own quest: Inside.
    ubPlan = look(ubrs)
    check("Upper Blackrock Spire: Egg Collection under Inside", Focus:GroupFor(Q.State:GetQuest(4735), ubPlan)
        == "Inside Upper Blackrock Spire", Focus:GroupFor(Q.State:GetQuest(4735), ubPlan))
    card, sec = eggCard(ubrs, 4735)
    check("...the journal: under Inside, no flag", sec == "q_held" and card and not card:find("Done in Upper", 1, true),
        tostring(sec) .. " " .. tostring(card))
    LOG[#LOG] = nil
    for _, id in ipairs({ 4726, 4808, 4809, 4810, 4734 }) do DONE[id] = nil end
    T.AcquireRow = origAcquire
    Q.Core.Opt = savedOpt
    Q.State.Serial = Q.State.Serial + 1
    Route.cache = nil
    PLAYER.faction, PLAYER.level, PLAYER.race, PLAYER.class = savedFaction, savedLevel, savedRace, savedClass
    Q.Rules._raceBit = nil
    AzerothAtlas.Core.EventBus:Fire("QUEST_CATALOG_READY")
end

-- 2026-12-10: the raids (Quest/Data/RaidData.lua), the journal's Raids tab.
do
    local raids = Index:Raids()
    check("raids: three", #raids == 3, #raids)
    local ony, barrow, hyjal = Index:Get(838), Index:Get(3052), Index:Get(2981)
    check("raids: found by id", ony and ony.raid and barrow and barrow.raid and hyjal and hyjal.raid and true)
    local inList = false
    for _, e in ipairs(Index:List()) do if e.raid then inList = true end end
    check("raids: not in the dungeon list", not inList)
    check("Onyxia's Lair: the quest data's instance key", ony.key == 248, ony.key)
    check("raid sizes 40 / 10 / 20", ony.size == 40 and barrow.size == 10 and hyjal.size == 20)
    local rlo, rhi = Index:Levels(hyjal)
    check("a raid the group finder lacks: our levels", rlo == 60 and rhi == 60, rlo .. "-" .. rhi)
    check("Hyjal Summit: 13 bosses", #Index:Bosses(hyjal) == 13, #Index:Bosses(hyjal))
    check("the Barrow Deeps: 8 bosses", #Index:Bosses(barrow) == 8, #Index:Bosses(barrow))
    check("a raid boss by one of its names", Index:BossFor(barrow, nil, "Darlissa") ~= nil)
    local _, oset = Index:Goals(ony)
    check("Onyxia's Lair: Quel'Serrar (hand fix) and the Head of Onyxia turn-ins",
        oset[7509] and oset[7490] and oset[7495] and true)
    check("Onyxia's portrait: its own display id", DJ:DisplayID(ony, Index:Bosses(ony)[1]) == 8570)

    -- The sub-tabs: each list comes back to the entry it showed.
    local fd = Q.Core:Char("DungeonFocus")
    local savedJ, savedR, savedD, savedLevel = fd.journal, fd.djRaid, fd.djDungeon, PLAYER.level
    fd.djRaid, fd.djDungeon = nil, nil
    PLAYER.level = 60
    DJ:SetEntry(wc.id)
    check("sub-tabs: a dungeon is on Dungeons", DJ:Kind() == "dungeons")
    DJ:SetKind("raids")
    check("Raids: the first raid", DJ:Entry() == raids[1] and DJ:Kind() == "raids", DJ:Entry().name)
    DJ:SetEntry(hyjal.id)
    DJ:SetKind("dungeons")
    check("back on Dungeons: the dungeon it showed", DJ:Entry() == wc, DJ:Entry().name)
    DJ:SetKind("raids")
    check("back on Raids: the raid it showed", DJ:Entry() == hyjal, DJ:Entry().name)
    fd.djRaid = nil
    DJ:SetEntry(wc.id)
    INST = 249
    DJ:SetKind("raids")
    check("in Onyxia's Lair, Raids opens on it", DJ:Entry() == ony, DJ:Entry().name)
    check("...and it's the raid you're in", Index:ForInstance() == ony)
    INST = nil
    MENUS = {}
    DJ:OpenDungeonMenu(NEW_FRAME())
    local menu = MENUS[#MENUS] or {}
    check("the Raids menu: a heading and the three raids", #menu == 4 and tostring(menu[1][1]):find("^Raids") ~= nil,
        #menu)
    check("a raid's label: its size", tostring(menu[3][1]):find("10 players", 1, true) ~= nil, menu[3] and menu[3][1])

    -- The Barrow Deeps' page: its three ways in, a waypoint on click.
    DJ:SetEntry(barrow.id)
    local wayRows, pageRow = {}, nil
    local function scan()
        wayRows, pageRow = {}, nil
        for i = 1, #DJ.Rows do
            local r = DJ.Rows[i]
            if r.shownNow and r.kind == "waypoint" then wayRows[#wayRows + 1] = r end
            if r.shownNow and r.kind == "page" then pageRow = r end
        end
    end
    local realAcq = DJ.AcquireRow
    DJ.AcquireRow = function(self, i)
        local r = realAcq(self, i)
        r.shownNow = true
        return r
    end
    for _, r in ipairs(DJ.Rows) do r.shownNow = nil end
    ok("a raid's overview renders", function() DJ:SetTab("overview") end)
    scan()
    check("the Barrow Deeps: two ways in on the map", #wayRows == 2, #wayRows)
    local added
    local savedW = AzerothAtlas.Modules.Map.Waypoints
    AzerothAtlas.Modules.Map.Waypoints = { Add = function(_, m, x, y, opts) added = { m, x, y, opts } end }
    if wayRows[1] then DJ:RowClick(wayRows[1], "LeftButton") end
    check("clicking a way in sets a waypoint (Mount Hyjal 68.87, 62.47)", added and added[1] == 2482
        and math.abs(added[2] - 0.6887) < 1e-9 and math.abs(added[3] - 0.6247) < 1e-9, added and added[2])
    AzerothAtlas.Modules.Map.Waypoints = savedW
    for _, tab in ipairs({ "quests", "enemies", "loot", "runs" }) do
        ok("a raid's " .. tab .. " tab renders", function() DJ:SetTab(tab) end)
    end
    -- Onyxia's Lair: the attunement chain, one click away.
    DJ:SetEntry(ony.id)
    for _, r in ipairs(DJ.Rows) do r.shownNow = nil end
    DJ:SetTab("overview")
    scan()
    check("Onyxia's Lair links its attunement", pageRow and pageRow.page == "chain:Onyxia Attunement",
        pageRow and pageRow.page)
    if pageRow then DJ:RowClick(pageRow, "LeftButton") end
    check("...which opens the chain page (on Dungeons)", DJ:Entry() and DJ:Entry().id == "chain:Onyxia Attunement"
        and DJ:Kind() == "dungeons")
    DJ.AcquireRow = realAcq
    fd.journal, fd.djRaid, fd.djDungeon, PLAYER.level = savedJ, savedR, savedD, savedLevel
end

-- 2026-12-10: Forever Dungeon Journal 3.0.5, and the key and attunement pages.
do
    local function named(n)
        for _, e in ipairs(Index:List()) do if e.fdj == n or e.name == n then return e end end
    end
    local function pageNames(e)
        local t = {}
        for _, c in ipairs(Index:PagesFor(e)) do t[#t + 1] = c.name end
        return table.concat(t, ", ")
    end
    local scholo, brd, zf = Index:Get(797), named("Blackrock Depths"), named("Zul'Farrak")
    local lbrs, ubrs, krol = named("Lower Blackrock Spire"), named("Upper Blackrock Spire"), named("Krol'dok Stronghold")
    check("Scholomance links the Key to Scholomance page", pageNames(scholo) == "Key to Scholomance", pageNames(scholo))
    check("Blackrock Depths: Shadowforge Key and Molten Core Attunement",
        pageNames(brd) == "Shadowforge Key, Molten Core Attunement", pageNames(brd))
    check("both Blackrock Spires: Seal of Ascension", pageNames(lbrs) == "Seal of Ascension"
        and pageNames(ubrs) == "Seal of Ascension", pageNames(lbrs) .. " / " .. pageNames(ubrs))
    check("Krol'dok Stronghold: its compound key", pageNames(krol) == "Krol'dok Compound Key", pageNames(krol))
    check("Zul'Farrak: its mallet (FDJ's page, by its parent)", pageNames(zf) == "Mallet of Zul'Farrak", pageNames(zf))
    check("Wailing Caverns: none", #Index:PagesFor(wc) == 0)
    local key = Index:Get("chain:Key to Scholomance")
    local _, kset = Index:Goals(key)
    local _, sset = Index:Goals(scholo)
    check("the key quests on their page, not on Scholomance's list", kset[5505] and kset[5511]
        and not sset[5505] and not sset[5511] and true)
    check("...with the chain before them", #Index:Chain(5505) >= 5, #Index:Chain(5505))
    check("Seal of Ascension: Vaelan's first quest before it", Index:Chain(4743)[1] == 4742, Index:Chain(4743)[1])

    -- Scholomance's overview: the link, and a click opens the page.
    local realAcq = DJ.AcquireRow
    DJ.AcquireRow = function(self, i)
        local r = realAcq(self, i)
        r.shownNow = true
        return r
    end
    local savedJ = Q.Core:Char("DungeonFocus").journal
    DJ:SetEntry(scholo.id)
    for _, r in ipairs(DJ.Rows) do r.shownNow = nil end
    ok("Scholomance's overview renders", function() DJ:SetTab("overview") end)
    local link
    for i = 1, #DJ.Rows do
        local r = DJ.Rows[i]
        if r.shownNow and r.kind == "page" then link = r end
    end
    check("Scholomance's overview: a link to the key page", link and link.page == "chain:Key to Scholomance",
        link and link.page)
    if link then DJ:RowClick(link, "LeftButton") end
    check("...which opens it", DJ:Entry() == key, DJ:Entry() and DJ:Entry().name)
    for _, name in ipairs({ "Key to Scholomance", "Seal of Ascension", "Shadowforge Key", "Molten Core Attunement",
            "Krol'dok Compound Key" }) do
        ok("the " .. name .. " page renders", function() DJ:SetEntry("chain:" .. name); DJ:Render() end)
    end
    DJ.AcquireRow = realAcq
    Q.Core:Char("DungeonFocus").journal = savedJ

    -- 3.0.5's loot, notes and fight name.
    local function drops(e, boss, item)
        local b = Index:BossFor(e, nil, boss)
        for _, it in ipairs(b and Index:BossLoot(b) or {}) do if it[1] == item then return true end end
        return false
    end
    check("Fineous Darkvire: Master Builder's Shirt", drops(brd, "Fineous Darkvire", 11840))
    check("Warder Stilgiss: Verek's Loyal Wraps", drops(brd, "Warder Stilgiss", 276884))
    check("Phalanx: no Rockfist", not drops(brd, "Phalanx", 11743))
    check("Cookie: Cat Carrier (Siamese)", drops(named("The Deadmines"), "Cookie", 8490))
    local info = Index:QuestInfo(4866)
    check("Mother's Milk: hearth to Kargath", info and tostring(info.warning):find("Kargath", 1, true) ~= nil,
        info and info.warning)
    local st, izha = Index:BossForEncounter(3499)
    check("Shaper's Terrace: the game's Ravasaur Hunters fight is Izha'Rel and Tor'Rel",
        izha and izha.name == "Izha'Rel and Tor'Rel", izha and izha.name)
    check("...by that name too", Index:BossFor(st, nil, "Ravasaur Hunters") == izha)
end

print(("%d passed, %d failed"):format(pass, fail))
