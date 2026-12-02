local E = AzerothAtlas.Map
local Q = AzerothAtlas.Modules.Quest
local pass, fail = 0, 0
local function check(name, ok, detail)
    if ok then pass = pass + 1 else fail = fail + 1 end
    print((ok and "PASS " or "FAIL ") .. name .. (detail and ("  [" .. tostring(detail) .. "]") or ""))
end
E.MapInfo = E.MapInfo or {}; E.MapWorldInfo = E.MapWorldInfo or {}; E.MapZones = E.MapZones or {}
local collect
for i = 1, 80 do
    local n, v = debug.getupvalue(E.UpdateDungeonPins, i)
    if not n then break end
    if n == "collect" then collect = v end
end
check("found collect", collect ~= nil)
function IsInInstance() return false end
local function browse(inst, level)
    E.BrowseInstance, E.DungeonKey, E.ViewFloor = inst, nil, nil
    E:ResolveDungeonMap(nil)
    E.Cont = E.DUNGEON_CONT
    E.PlayerFloor = nil
    if level and level > 1 then E.ViewFloor = level end
    return collect(E)
end
local function setLog(list)
    for i = #LOG, 1, -1 do LOG[i] = nil end
    for _, e in ipairs(list) do
        local q = { questID = e[1], title = e[2], objectives = {} }
        for i = 3, #e do
            local t = e[i]
            q.objectives[#q.objectives + 1] = { text = t:gsub("^%+", ""), finished = t:sub(1, 1) == "+" }
        end
        LOG[#LOG + 1] = q
    end
end
local function boss(pts, name)
    for _, p in ipairs(pts) do if p.kind == "boss" and p.title == name then return p end end
end
local function spots(pts, kind)
    local out = {}
    for _, p in ipairs(pts) do if p.kind == kind then out[#out + 1] = p end end
    return out
end
local function anyLine(list, pat)
    for _, p in ipairs(list) do
        for _, l in ipairs(p.lines or {}) do if l:find(pat) then return true, p end end
    end
    return false
end

-- Uldaman ---------------------------------------------------------------------
setLog({
    { 2201, "Find the Gems", "Shattered Necklace Ruby: 0/1", "Shattered Necklace Sapphire: 0/1", "Shattered Necklace Topaz: 0/1" },
    { 1139, "The Lost Tablets of Will", "Tablet of Will: 0/1" },
    { 2240, "The Hidden Chamber", "Explore the hidden chamber" },
    { 2204, "Restoring the Necklace", "Shattered Necklace Power Source: 0/1" },
    { 1956, "Power in Uldaman", "Obsidian Power Source: 0/1" },
})
local pts = browse(70, 1)
local dots = spots(pts, "questroomdot")
check("Uldaman: Ruby spot", anyLine(dots, "Loot: Shattered Necklace Ruby %(Shadowforge Cache%)"))
check("Uldaman: Topaz spot", anyLine(dots, "Loot: Shattered Necklace Topaz %(Conspicuous Urn%)"))
check("Uldaman: Tablet of Will spot", anyLine(dots, "Loot: Tablet of Will"))
check("Uldaman: Hidden Chamber explore spot", anyLine(dots, "The Hidden Chamber: Explore here"))
local rooms = spots(pts, "questroom")
check("Uldaman: shaded areas under the spots", #rooms == #dots and #rooms >= 3, #rooms .. "/" .. #dots)
local named = 0
for _, r in ipairs(rooms) do if r.title ~= "Quest" then named = named + 1 end end
print("  spots inside a named room:", named, "of", #rooms)
for _, r in ipairs(rooms) do print("   ", r.title) end
local g = boss(pts, "Grimlok")
check("Uldaman: Grimlok gold for the sapphire", g and g.quest, g and table.concat(g.lines or {}, " | "))
local ir = boss(pts, "Ironaya")
check("Uldaman: Ironaya gold for the Obsidian Power Source", ir and ir.quest)
check("Uldaman: Revelosh not gold", not boss(pts, "Revelosh").quest)
-- The ruby looted: its spot goes, the topaz stays.
LOG[1].objectives[1].finished = true
pts = browse(70, 1)
dots = spots(pts, "questroomdot")
check("Uldaman: looted Ruby spot gone", not anyLine(dots, "Ruby"))
check("Uldaman: Topaz still there", anyLine(dots, "Topaz"))
pts = browse(70, 2)
local a = boss(pts, "Archaedas")
check("Uldaman level 2: Archaedas gold for the power source", a and a.quest)

-- Zul'Farrak ------------------------------------------------------------------
setLog({
    { 2846, "Tiara of the Deep", "Tiara of the Deep: 0/1" },
    { 2768, "Divino-matic Rod", "Divino-matic Rod: 0/1" },
    { 3527, "The Prophecy of Mosh'aru", "First Mosh'aru Tablet: 0/1", "Second Mosh'aru Tablet: 0/1" },
    { 2770, "Gahz'rilla", "Gahz'rilla's Electrified Scale: 0/1" },
    { 2991, "Nekrum's Medallion", "Nekrum's Medallion: 0/1" },
    { 2936, "The Spider God", "Find the Spider God's Name" },
    { 82084, "A Lesson in Literacy", "Farraki Papyrus: 0/5" },
    { 96775, "Zum'rah's Head", "Zum'rah's Head: 0/1" },
})
pts = browse(209, 1)
local nb = #spots(pts, "boss")
check("ZF: 13 boss pins (8 FDJ + 5 added)", nb == 13, nb)
for _, n in ipairs({ "Hydromancer Velratha", "Sergeant Bly", "Theka the Martyr", "Gahz'rilla", "Nekrum Gutchewer",
                     "Witch Doctor Zum'rah" }) do
    local b = boss(pts, n)
    check("ZF: " .. n .. " gold", b and b.quest, b and table.concat(b.lines or {}, " | "))
end
check("ZF: Antu'sul not gold", not boss(pts, "Antu'sul").quest)
-- 2026-11-25: a boss players' recordings say an item came from (by npc
-- id - QuestCollector:SourceNpcs) is lit up too.
local realCollector = Q.Collector
Q.Collector = { SourceNpcs = function(_, qid, text)
    if qid == 999101 and text:find("Mystery Idol", 1, true) then return { [8127] = true } end
end }
setLog({ { 999101, "A Recorded Drop", "Mystery Idol: 0/1" } })
pts = browse(209, 1)
local antu = boss(pts, "Antu'sul")
check("ZF: Antu'sul gold from a recorded drop", antu and antu.quest, antu and table.concat(antu.lines or {}, " | "))
check("ZF: Sergeant Bly not gold for it", not boss(pts, "Sergeant Bly").quest)
Q.Collector = realCollector
check("ZF: Dustwraith a rare (silver)", boss(pts, "Dustwraith").rare)

-- Maraudon --------------------------------------------------------------------
setLog({
    { 7044, "Legends of Maraudon", "Celebrian Rod: 0/1", "Celebrian Diamond: 0/1" },
    { 93404, "Rot and Regret", "Vial of Earth Song Water: 0/1" },
    { 7064, "Corruption of Earth and Seed", "Princess Theradras slain: 0/1" },
    { 7046, "The Scepter of Celebras", "Scepter of Celebras: 0/1" },
})
pts = browse(349, 1)
check("Maraudon 1: Noxxion gold (rod)", boss(pts, "Noxxion").quest)
check("Maraudon 1: Lord Vyletongue gold (diamond)", boss(pts, "Lord Vyletongue").quest)
check("Maraudon 1: Razorlash not gold", not boss(pts, "Razorlash").quest)
local p1 = #spots(pts, "questroom")
pts = browse(349, 2)
check("Maraudon 2: Princess Theradras gold", boss(pts, "Princess Theradras").quest)
check("Maraudon 2: Celebras gold (scepter)", boss(pts, "Celebras the Cursed").quest)
local esf = spots(pts, "questroom")
check("Maraudon: Earth Song Falls shaded on level 2 (or 1)", #esf + p1 >= 1, #esf .. "+" .. p1)

-- Krol'dok --------------------------------------------------------------------
setLog({
    { 94975, "A Token of Vengeance", "Cultist Ear: 0/15" },
    { 94984, "Tome of Twilight", "Tome of Twilight: 0/1" },
    { 94982, "Eye of Mugg", "Eye of Mugg: 0/1" },
})
pts = browse(3039, 1)
check("Krol'dok: Zarmok gold (ears)", boss(pts, "Twilight Commander Zarmok").quest)
check("Krol'dok: Nar'gurk gold (tome)", boss(pts, "Nar'gurk").quest)
check("Krol'dok: Overlord Mugg gold", boss(pts, "Overlord Mugg").quest)
check("Krol'dok: Bossman Toof not gold", not boss(pts, "Bossman Toof").quest)
setLog({})
pts = browse(3039, 1)
check("Krol'dok: nothing gold with an empty log", not boss(pts, "Overlord Mugg").quest)
-- Tunk and Zalfan (2026-11-20) ---------------------------------------------------
for k in pairs(DONE) do DONE[k] = nil end
PLAYER.faction = "Horde"
setLog({})
pts = browse(3039, 1)
local tunk = boss(pts, "Tunk")
check("Krol'dok: Tunk pin", tunk ~= nil)
local tl = tunk and table.concat(tunk.lines or {}, " | ") or ""
check("Krol'dok: Tunk gold while the moulding quest can be taken", tunk and tunk.quest, tl)
check("Krol'dok: Tunk says he drops Krol'dok Moulding", tl:find("Drops Krol'dok Moulding:|r starts Krol'dok Moulding", 1, true) and tl:find("which starts a quest", 1, true))
local _, count = tl:gsub("starts Krol'dok Moulding", "")
check("Krol'dok: only this faction's moulding quest", count == 1, count)
DONE[94973] = true
pts = browse(3039, 1)
tunk = boss(pts, "Tunk")
check("Krol'dok: Tunk not gold once it's done, note kept", tunk and not tunk.quest
    and table.concat(tunk.lines or {}, " "):find("Drops Krol'dok Moulding", 1, true))
DONE[94973] = nil
setLog({ { 96771, "Vengeance of the Highborne", "Zalfan Moonshadow slain: 0/1" } })
pts = browse(3039, 1)
local zal = boss(pts, "Zalfan Moonshadow")
check("Krol'dok: Zalfan Moonshadow pin, gold for his quest", zal and zal.quest)
-- 2026-11-22 ------------------------------------------------------------------------
-- Zalfan / Tunk portraits, Nar'gurk's new spot.
setLog({})
pts = browse(3039, 1)
zal = boss(pts, "Zalfan Moonshadow")
check("Krol'dok: Zalfan has a portrait (display 145448)", zal and zal.displayID == 145448)
check("Krol'dok: Tunk has a portrait (display 144671)", boss(pts, "Tunk").displayID == 144671)
check("baked portraits listed for Nar'gurk, Zalfan, Tunk", AzerothAtlas.BakedPortraits[141215]
    and AzerothAtlas.BakedPortraits[145448] and AzerothAtlas.BakedPortraits[144671])
local grox, mugg, nar = boss(pts, "Slavecrusher Grox"), boss(pts, "Overlord Mugg"), boss(pts, "Nar'gurk")
local u = 0.331 + (nar.x - grox.x) / (mugg.x - grox.x) * (0.688 - 0.331)
local v = 0.703 + (nar.y - grox.y) / (mugg.y - grox.y) * (0.242 - 0.703)
check("Krol'dok: Nar'gurk at FDJ 2.1.1's spot (0.381, 0.526)", math.abs(u - 0.381) < 0.002 and math.abs(v - 0.526) < 0.002,
    ("%.3f, %.3f"):format(u, v))

-- Uldaman, Horde's Find the Gems and Power Source: all four gems placed,
-- the looted ones with the item's own icon.
C_Item = { GetItemIconByID = function(id) return 100000 + id end }
setLog({ { 2339, "Find the Gems and Power Source", "Shattered Necklace Ruby: 0/1", "Shattered Necklace Sapphire: 0/1",
    "Shattered Necklace Topaz: 0/1", "Shattered Necklace Power Source: 0/1" } })
pts = browse(70, 1)
dots = spots(pts, "questroomdot")
local ok, ruby = anyLine(dots, "Ruby")
check("Uldaman (Horde): Ruby spot", ok)
check("Uldaman (Horde): Ruby pin is the ruby's icon", ruby and ruby.iconSpec and ruby.iconSpec.tex == 107669)
local ok2, topaz = anyLine(dots, "Topaz")
check("Uldaman (Horde): Topaz spot", ok2)
check("Uldaman (Horde): Topaz pin is the topaz's icon", topaz and topaz.iconSpec and topaz.iconSpec.tex == 107671)
g = boss(pts, "Grimlok")
check("Uldaman (Horde): Grimlok gold (sapphire)", g and g.quest, g and table.concat(g.lines or {}, " | "))
pts = browse(70, 2)
a = boss(pts, "Archaedas")
check("Uldaman (Horde) level 2: Archaedas gold (power source)", a and a.quest)

-- No room named: near the last boss seen.
local realIn, realInfo = IsInInstance, GetInstanceInfo
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "Krol'dok Stronghold", "party", 1, "", 5, 0, false, 3039 end
setLog({})
browse(3039, 1)
E.BrowseInstance = nil
E.PlyrPosUnknown = true
local realView = E.IsViewingPlayerFloor
E.IsViewingPlayerFloor = function() return true end
pts = collect(E)
local function youPin(list)
    for _, p in ipairs(list) do if p.kind == "you" then return p end end
end
check("Krol'dok: no 'you' pin before anything is seen", youPin(pts) == nil)
E:NoteDungeonSighting("Nar'gurk")
pts = collect(E)
local you = youPin(pts)
check("Krol'dok: near Nar'gurk once his nameplate showed", you and you.near and you.title == "You (near Nar'gurk)",
    you and you.title)
check("Krol'dok: the 'near' pin sits on Nar'gurk", you and nar and math.abs(you.x - nar.x) < 1e-6)
NOW = NOW + 5
E:NoteDungeonSighting("Tunk")
you = youPin(collect(E))
check("Krol'dok: a newer sighting moves it (Tunk)", you and you.title == "You (near Tunk)", you and you.title)
NOW = NOW + 16 * 60
check("Krol'dok: forgotten after 15 minutes", youPin(collect(E)) == nil)
IsInInstance, GetInstanceInfo, E.IsViewingPlayerFloor, E.PlyrPosUnknown = realIn, realInfo, realView, nil

-- Maraudon (2026-11-24 audit): the quest givers inside, the vines and the
-- Earth Song Falls quests.
local realLevel = PLAYER.level
PLAYER.level = 51
setLog({
    { 7044, "Legends of Maraudon", "+1/1 Celebrian Diamond", "+1/1 Celebrian Rod" },
    { 7029, "Vyletongue Corruption", "0/8 Vylestem Vines healed", "0/1 Filled Cerulean Vial" },
    { 93404, "Rot and Regret", "0/1 Vial of Earth Song Water", "0/1 Woodwyrd extinguished" },
    { 96776, "An'she's Radiance", "0/1 An'she's Radiance" },
})
LOG[1].ready = true
local function questPin(list, name)
    for _, p in ipairs(list) do if p.kind == "quest" and p.title == name then return p end end
end
local m1, m2 = browse(349, 1), browse(349, 2)
local cel = questPin(m2, "Celebras the Redeemed")
check("Maraudon: Legends of Maraudon turned in at Celebras the Redeemed", cel and cel.lines[1]:find("Turn in"), cel and cel.lines[1])
local z = questPin(m2, "Zaetar's Spirit")
check("Maraudon: Seed of Life picked up from Zaetar's Spirit", z and z.lines[1]:find("Seed of Life"), z and z.lines[1])
check("Maraudon: vines in the orange wing", anyLine(spots(m1, "questroomdot"), "Vylestem Vines"))
check("Maraudon: Earth Song Water in Earth Song Falls", anyLine(spots(m2, "questroomdot"), "Earth Song Water"))
check("Maraudon: An'she's Radiance past Earth Song Falls", anyLine(spots(m2, "questroomdot"), "An'she's Radiance"))
-- 2026-11-27: the Spirit of Veng in The Noxious Hollow, only with the
-- Amulet of Spirits in the bags and his gem not yet.
setLog({ { 7067, "The Pariah's Instructions", "0/1 Amulet of Union" } })
local bags = {}
C_Item = { GetItemCount = function(id) return bags[id] or 0 end }
local function veng()
    for _, level in ipairs({ 1, 2 }) do
        if anyLine(spots(browse(349, level), "questroomdot"), "Veng %- the Gem") then return true end
    end
    return false
end
check("Maraudon: no Veng room before the amulet", not veng())
bags[17757] = 1
check("Maraudon: Veng in The Noxious Hollow with the amulet", veng())
bags[17765] = 1
check("Maraudon: no Veng room once his gem is in", not veng())
local function maraudos()
    for _, level in ipairs({ 1, 2 }) do
        if anyLine(spots(browse(349, level), "questroomdot"), "Maraudos roams") then return true end
    end
    return false
end
check("Maraudon: Maraudos's room, The Wicked Grotto, with the amulet", maraudos())
bags[17764] = 1
check("Maraudon: no Maraudos room once his gem is in", not maraudos())
C_Item = nil

-- Alcaz Prison (2026-11-27: "quest are not showing properly in the dungeon
-- map for alcaz prison"): the bosses the items drop from, the naga and
-- Defias areas on level 1, the quest givers on Maximum Security.
setLog({
    { 96332, "A Little Payback", "Strashaz Soldier slain: 0/15", "Strashaz Enchantress slain: 0/8", "Ca'zass's Head: 0/1" },
    { 96334, "Blood Red Bandanas", "Blood Red Bandana: 0/8" },
    { 96335, "The Man in the Iron Chains", "Ornate Shackle Key: 0/1" },
    { 96772, "The Dragon's Journal", "Zarla's Journal: 0/1" },
    { 95309, "No Orc Left Behind", "Commander Folkar found: 0/1" },
})
local a1, a2 = browse(2994, 1), browse(2994, 2)
check("Alcaz: Ca'zass gold (her head)", boss(a1, "Tidemistress Ca'zass") and boss(a1, "Tidemistress Ca'zass").quest)
check("Alcaz: The Questioner gold (Ornate Shackle Key)", boss(a1, "The Questioner") and boss(a1, "The Questioner").quest)
check("Alcaz: Overseer Wrex not gold", boss(a1, "Overseer Wrex") and not boss(a1, "Overseer Wrex").quest)
check("Alcaz: Blazeroar gold (Zarla's Journal)", boss(a2, "Blazeroar") and boss(a2, "Blazeroar").quest)
check("Alcaz: Katerina not gold", boss(a2, "Katerina the Cleaner") and not boss(a2, "Katerina the Cleaner").quest)
local nagaOk, naga = anyLine(spots(a1, "questroomdot"), "Strashaz naga")
check("Alcaz: the naga's corridor shaded on level 1", nagaOk and naga.questIDs[96332])
check("Alcaz: the Defias wing shaded on level 1", anyLine(spots(a1, "questroomdot"), "Defias guards"))
-- One area for both naga objectives, not two rings side by side.
local nagaRings, nagaDiscs = 0, 0
for _, p in ipairs(spots(a1, "questroomdot")) do
    if p.questIDs[96332] and anyLine({ p }, "Strashaz naga") then nagaRings = nagaRings + 1 end
end
for _, p in ipairs(spots(a1, "questroom")) do
    if p.questIDs[96332] and p.worldW then nagaDiscs = nagaDiscs + 1 end
end
check("Alcaz: one naga area for both objectives", nagaRings == 1 and nagaDiscs == 1, nagaRings .. "/" .. nagaDiscs)
check("Alcaz: its tooltip names both", naga and anyLine({ naga }, "Soldier") and anyLine({ naga }, "Enchantress")
    and naga.lines[#naga.lines]:find("Strashaz naga hold", 1, true))
check("Alcaz: hovering either naga objective lights it", naga and naga.objKeys["96332:1"] and naga.objKeys["96332:2"])
check("Alcaz: no level-1 areas on Maximum Security", not anyLine(spots(a2, "questroomdot"), "Strashaz naga")
    and not anyLine(spots(a2, "questroomdot"), "Defias guards"))
local folkar = questPin(a2, "Commander Folkar")
check("Alcaz: No Orc Left Behind handed in at Commander Folkar", folkar and folkar.lines[1]:find("No Orc Left Behind", 1, true),
    folkar and folkar.lines[1])
check("Alcaz: Folkar's spot says it is approximate", folkar and anyLine({ folkar }, "behind Katerina"))
local mason = questPin(a2, "Mason Connery")
check("Alcaz: The Man in the Iron Chains at Mason Connery", mason and mason.lines[1]:find("Iron Chains", 1, true))
check("Alcaz: More Valuable Than Gold not offered before the key", mason and not anyLine({ mason }, "Valuable"))
check("Alcaz: no quest pins on level 1", questPin(a1, "Commander Folkar") == nil and questPin(a1, "Mason Connery") == nil)
check("Alcaz: the note has nothing for the Horde yet", questPin(a2, "Perfumed Note") == nil)
-- The Alliance side: The Secret Prison at the note, nothing at Folkar.
PLAYER.faction = "Alliance"
setLog({ { 95262, "The Secret Prison", "+Explore Alcaz Prison", "Learn what became of Varian Wrynn: 0/1" } })
a2 = browse(2994, 2)
local note = questPin(a2, "Perfumed Note")
check("Alcaz: The Secret Prison at the Perfumed Note", note and note.lines[1]:find("The Secret Prison", 1, true), note and note.lines[1])
check("Alcaz: no Horde quests at the note for the Alliance", note and not anyLine({ note }, "Kor'kron") and not anyLine({ note }, "Folkar"))
check("Alcaz: Folkar offers the Alliance nothing", questPin(a2, "Commander Folkar") == nil)
check("Alcaz: Mason Connery offers The Man in the Iron Chains", questPin(a2, "Mason Connery")
    and anyLine({ questPin(a2, "Mason Connery") }, "Pick up:|r The Man in the Iron Chains"))
PLAYER.faction = "Horde"
setLog({})
PLAYER.level = realLevel


-- 2026-11-29 (user, in Sunken Temple: "the only quests showing on the map
-- are the 2 turn in ones ... I do not see where to pick up essence of
-- eranikus"; the statues and their order).
function UnitLevel() return 52 end
function UnitFactionGroup() return "Horde" end
function UnitClass() return "Priest", "PRIEST" end
setLog({
    { 1445, "The Temple of Atal'Hakkar", "Fetish of Hakkar: 0/20" },
    { 4146, "Zapper Fuel", "Atal'ai Haze: 0/5" },
    { 8257, "Blood of Morphaz", "Blood of Morphaz: 0/1" },
    { 1446, "Jammal'an the Prophet", "Head of Jammal'an: 0/1" },
    { 3528, "The God Hakkar", "Filled Egg of Hakkar: 0/1" },
})
LOG[#LOG + 1] = { questID = 3446, title = "Into the Depths", ready = true, objectives = {} }
LOG[#LOG + 1] = { questID = 3447, title = "Secret of the Circle", ready = true, objectives = {} }
pts = browse(109, 1)
for _, n in ipairs({ "Morphaz & Hazzas", "Jammal'an the Prophet", "Avatar of Hakkar", "Shade of Eranikus" }) do
    local b = boss(pts, n)
    check("ST: " .. n .. " gold", b and b.quest, b and table.concat(b.lines or {}, " | "))
end
check("ST: Shade says it starts the Essence", anyLine({ boss(pts, "Shade of Eranikus") }, "starts The Essence of Eranikus"))
check("ST: Ogom not gold", not boss(pts, "Ogom the Wretched").quest)
-- 2026-11-29 (user: "no need to mark these 2 on the map ... just note on the tracker").
check("ST: Fetish of Hakkar not on the map", not anyLine(spots(pts, "questroomdot"), "Fetish of Hakkar"))
check("ST: Atal'ai Haze not on the map", not anyLine(spots(pts, "questroomdot"), "Atal'ai Haze"))
local marks = spots(pts, "questmark")
check("ST: six numbered statues", #marks == 6 and marks[1].label == "1" and marks[6].label == "6", #marks)
check("ST: statue 1 south, 2 north", marks[1] and marks[2] and marks[1].y > marks[2].y)
-- 2026-11-29 (user: "portraits and dragons for the 6 altar bosses and place
-- them where they go").
local altarSpots = 0
for _, n in ipairs({ "Gasher", "Hukku", "Loro", "Mijan", "Zolo", "Zul'Lor" }) do
    local bp = boss(pts, n)
    -- (the dragon is every boss pin's; the harness has no atlas to draw it)
    if bp and bp.displayID then altarSpots = altarSpots + 1 end
end
check("ST: the six altar trolls, each with a portrait", altarSpots == 6, altarSpots)
local mj, gs = boss(pts, "Mijan"), boss(pts, "Gasher")
check("ST: Mijan north-west of Gasher", mj and gs and mj.x < gs.x and mj.y < gs.y)
-- 2026-11-29 (user: "they are fought in pairs give each pair 1 icon").
local dw, mh = boss(pts, "Dreamscythe & Weaver"), boss(pts, "Morphaz & Hazzas")
check("ST: one pin per dragon pair", dw and mh)
check("ST: no single dragon pins", not boss(pts, "Dreamscythe") and not boss(pts, "Weaver")
    and not boss(pts, "Morphaz") and not boss(pts, "Hazzas"))
check("ST: Morphaz & Hazzas in the bottom room", mh and mh.y - 100000 > 85, mh and mh.y)
-- (user: "dreamscythe and weaver are more about ... the edge of the main room
-- and that tunnel"): the south tunnel's mouth, between ring and bottom room.
-- (the harness map is 150 x 100 world units, offset by 100000)
check("ST: Dreamscythe & Weaver at the tunnel mouth", dw and math.abs(dw.x - 100075.15) < 0.5
    and math.abs(dw.y - 100059.1) < 0.5, dw and (dw.x .. "," .. dw.y))
check("ST: Morphaz & Hazzas gold for Blood of Morphaz", mh and mh.quest)
check("ST: a pair says it's fought together", anyLine({ dw }, "Fought together"))
-- 2026-11-29 (user: "the boss icon size is moving the ? quest turn in").
do
    local spreadPins
    for i = 1, 80 do
        local n, v = debug.getupvalue(E.UpdateDungeonPins, i)
        if not n then break end
        if n == "spreadPins" then spreadPins = v end
    end
    local b1 = { kind = "boss", x = 0, y = 0, size = 24 }
    local b2 = { kind = "boss", x = 5, y = 0, size = 24 }
    local q1 = { kind = "quest", x = 2, y = 0, size = 22 }
    local q2 = { kind = "quest", x = 3, y = 0, size = 22 }
    E.ScaleDraw, E.DungeonBossScale = 1, 3
    local off = spreadPins(E, { b1, b2, q1, q2 })
    check("spread: stacked bosses still spread", off[b1] and off[b2])
    check("spread: stacked quest pins still spread", off[q1] and off[q2])
    off = spreadPins(E, { b1, q1 })
    check("spread: a big boss doesn't move a quest pin", not off[q1] and not off[b1])
    E.DungeonBossScale = 1
end
LOG[#LOG] = nil
check("ST: no statues without Secret of the Circle", #spots(browse(109, 1), "questmark") == 0)
setLog({})
check("ST: nothing gold with an empty log", not boss(browse(109, 1), "Morphaz & Hazzas").quest)

print(("%d passed, %d failed"):format(pass, fail))
