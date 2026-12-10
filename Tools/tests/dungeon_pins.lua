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

-- 2026-12-07 (user: Blackrock Depths, the three Dire Mauls, Blackmaw Hold,
-- Lower and Upper Blackrock Spire, Scholomance, both Stratholmes and
-- Shaper's Terrace "are missing bosses and quest mapping").
function UnitLevel() return PLAYER.level end
function UnitFactionGroup() return PLAYER.faction end
function UnitClass() return "Warrior", PLAYER.class end
PLAYER.level, PLAYER.faction = 60, "Horde"
setLog({})
-- Blackmaw Hold and Shaper's Terrace: our snapshot has no bosses for FDJ's
-- pictures of them, so the levels take Leatrix's.
for lv, n in ipairs({ "Impaan the Imprisoner", "Withermaw", "Unbound Spirit", "Elder Shaman Bloodmane",
        "Blackmaw Behemoth", "Varrox Bleakhoof" }) do
    check("Blackmaw: " .. n .. " on level " .. lv, boss(browse(2974, lv), n) ~= nil)
end
local gortek = boss(browse(2974, 5), "Gortek the Apprentice")
check("Blackmaw: Gortek the Apprentice, a rare, in the Burrow", gortek and gortek.rare)
local bm1 = browse(2974, 1)
local arrows = spots(bm1, "level")
check("Blackmaw: level 1's arrows lead to levels 2 and 3", #arrows == 2
    and ((arrows[1].to == 2 and arrows[2].to == 3) or (arrows[1].to == 3 and arrows[2].to == 2)), #arrows)
check("Blackmaw: one entrance", #spots(bm1, "entrance") == 1)
-- 2026-12-10 (user): a way into the Barrow Deeps raid behind Varrox
-- Bleakhoof, on the last level only.
local bm6 = spots(browse(2974, 6), "entrance")
check("Blackmaw: the Barrow Deeps' raid entrance behind Varrox", #bm6 == 1
    and bm6[1].title == "Raid entrance: The Barrow Deeps", bm6[1] and bm6[1].title)
check("Blackmaw: no raid entrance on the other levels", #spots(browse(2974, 5), "entrance") == 0
    and #spots(bm1, "entrance") == 1)
-- The world map's entrance icons for Forever's new raids.
local guide = AzerothAtlas.Map.GuideData and AzerothAtlas.Map.GuideData.DungeonEntrance or {}
check("world map: Hyjal Summit's entrance on Mount Hyjal", tostring(guide[2482]):find("0,85,33,Hyjal Summit", 1, true) ~= nil,
    guide[2482])
check("world map: the Barrow Deeps on Mount Hyjal and in Winterspring",
    tostring(guide[2482]):find("0,68.87,62.47,The Barrow Deeps", 1, true) ~= nil
    and tostring(guide[1452]):find("0,49.79,47.16,The Barrow Deeps", 1, true) ~= nil, guide[1452])
-- The Barrow Deeps' map: the user's picture of the whole raid (no game map).
local barrowListed
for _, d in ipairs(E:GetBrowseDungeons()) do
    if d.id == 3052 then barrowListed = d.name end
end
check("Dungeons menu: The Barrow Deeps", barrowListed == "The Barrow Deeps", barrowListed)
local bf = E:BuildDungeonFloors(3052, nil)
check("the Barrow Deeps: one level, our picture", bf and #bf == 1 and bf[1].spec
    and tostring(bf[1].spec.path):find("BarrowDeeps$") ~= nil
    and math.abs(bf[1].spec.v2 - 848 / 1024) < 1e-9, bf and bf[1] and bf[1].spec and bf[1].spec.path)
local st = browse(3001, 1)
check("Shaper's Terrace: ten bosses", #spots(st, "boss") == 10, #spots(st, "boss"))
check("Shaper's Terrace: Nanaya", boss(st, "Nanaya") ~= nil)
check("Shaper's Terrace: an entrance", #spots(st, "entrance") == 1)
-- Upper Blackrock Spire's tile levels (7-9) had no pins at all.
check("UBRS: Goraluk Anvilcrack in Dragonspire Hall", boss(browse(229, 7), "Goraluk Anvilcrack") ~= nil)
check("UBRS: Pyroguard Emberseer in the Hall of Binding", boss(browse(229, 8), "Pyroguard Emberseer") ~= nil)
local ub9 = browse(229, 9)
for _, n in ipairs({ "Warchief Rend Blackhand", "Gyth", "The Beast", "General Drakkisath" }) do
    check("UBRS: " .. n, boss(ub9, n) ~= nil)
end
check("LBRS: Bannok Grimaxe, a rare, by Vosh'gajin", boss(browse(229, 2), "Bannok Grimaxe")
    and boss(browse(229, 2), "Bannok Grimaxe").rare)
-- Quests tied to the boss that drops what they need.
setLog({
    { 4134, "Lost Thunderbrew Recipe", "Lost Thunderbrew Recipe: 0/1" },
    { 3907, "Disharmony of Fire", "Lord Incendius slain: 0/1", "Tablet of Kurniya: 0/1" },
})
local brd2 = browse(230, 2)
check("BRD: Hurley Blackbreath gold for the recipe", boss(brd2, "Hurley Blackbreath") and boss(brd2, "Hurley Blackbreath").quest)
check("BRD: Hurley says how he's called", anyLine({ boss(brd2, "Hurley Blackbreath") }, "Thunderbrew Lager"))
check("BRD: Ever After picked up from the Rugged Traveler", questPin(brd2, "Rugged Traveler")
    and anyLine({ questPin(brd2, "Rugged Traveler") }, "Pick up:|r Ever After"))
local brd1 = browse(230, 1)
check("BRD: Incendius says he drops the Tablet of Kurniya", anyLine({ boss(brd1, "Lord Incendius") }, "Tablet of Kurniya"))
setLog({ { 4282, "A Shred of Hope", "Marshal Windsor's Lost Information: 0/1", "Marshal Windsor's Lost Information: 0/1" } })
brd2 = browse(230, 2)
check("BRD: Angerforge and Argelmach gold for Windsor's information",
    boss(brd2, "General Angerforge").quest and boss(brd2, "Golem Lord Argelmach").quest)
setLog({ { 4742, "Seal of Ascension", "Gemstone of Spirestone: 0/1", "Gemstone of Smolderthorn: 0/1", "Gemstone of Bloodaxe: 0/1" } })
check("LBRS: Voone gold for the Gemstone of Smolderthorn", boss(browse(229, 1), "War Master Voone").quest)
check("LBRS: Omokk gold for the Gemstone of Spirestone", boss(browse(229, 3), "Highlord Omokk").quest)
check("LBRS: Wyrmthalak gold for the Gemstone of Bloodaxe", boss(browse(229, 6), "Overlord Wyrmthalak").quest)
setLog({ { 4903, "Warlord's Command", "Important Blackrock Documents: 0/1" } })
check("LBRS: a spot the documents can be at, by Omokk", anyLine(spots(browse(229, 3), "questroomdot"), "Important Blackrock Documents"))
-- Leatrix has no entrance for Lower Blackrock Spire: ours, on level 4 (map
-- 253, where you zone in), and only there.
do
    local p4 = browse(229, 4)
    local e4 = spots(p4, "entrance")
    -- Its 0-1 spot, from two bosses of known spots on the same level.
    local urok, felg = boss(p4, "Urok Doomhowl"), boss(p4, "Burning Felguard")
    local u = e4[1] and urok and felg and 0.454 + (e4[1].x - urok.x) / (felg.x - urok.x) * (0.520 - 0.454)
    local v = e4[1] and urok and felg and 0.550 + (e4[1].y - urok.y) / (felg.y - urok.y) * (0.345 - 0.550)
    check("LBRS: the entrance on level 4, on the portal (36.9, 42.0)", #e4 == 1 and u and v
        and math.abs(u - 0.369) < 0.002 and math.abs(v - 0.420) < 0.002, u and (u .. ", " .. v))
    -- The entrance room the game names on zone-in, and so the green "you",
    -- on the same spot.
    local room
    for _, r in ipairs(AzerothAtlas.DungeonRoomData.Rooms[229]) do if r[1] == "Blackrock Spire" then room = r end end
    local box = room and room[2]
    check("LBRS: the entrance room moved onto the portal", box and box[1] == 253
        and math.abs(box[2] - 0.369) < 1e-6 and math.abs(box[3] - 0.420) < 1e-6, box and (box[2] .. ", " .. box[3]))
    local others = 0
    for _, lv in ipairs({ 1, 2, 3, 5, 6, 7, 8, 9 }) do others = others + #spots(browse(229, lv), "entrance") end
    check("LBRS: no entrance on the other levels", others == 0, others)
end
setLog({ { 8258, "The Darkreaver Menace", "Darkreaver's Head: 0/1" } })
local sc3 = browse(289, 3)
check("Scholomance: Death Knight Darkreaver gold", boss(sc3, "Death Knight Darkreaver") and boss(sc3, "Death Knight Darkreaver").quest)
-- 2026-12-07 (user: Scholomance's boss icons "in empty places around the
-- map", and the deeds and hatchlings show nowhere): the game's maps for it
-- are the Pandaria redesign's, so the map draws Leatrix's classic levels, or
-- without Leatrix Atlas's classic picture we ship.
local leatrixInstalled
for i = 1, 80 do
    local n, v = debug.getupvalue(E.BuildDungeonFloors, i)
    if not n then break end
    if n == "leatrixInstalled" then leatrixInstalled = v end
end
local function setLeatrix(on)
    for i = 1, 10 do
        local n = debug.getupvalue(leatrixInstalled, i)
        if n == "leatrixState" then debug.setupvalue(leatrixInstalled, i, on) end
    end
end
local function deedLog()
    setLog({ { 5341, "Barov Family Fortune", "The Deed to Brill: 0/1", "The Deed to Caer Darrow: 0/1",
        "The Deed to Southshore: 0/1", "The Deed to Tarren Mill: 0/1" } })
end
local function roomOf(pts, pat)
    local _, dot = anyLine(spots(pts, "questroomdot"), pat)
    if not dot then return nil end
    for _, p in ipairs(pts) do
        if p.kind == "questroom" and p.x == dot.x and p.y == dot.y then return p.title end
    end
    for _, l in ipairs(dot.lines or {}) do
        local r = l:match("In (.-)|r") if r then return r end
    end
end
check("found leatrixInstalled", leatrixInstalled ~= nil)
setLeatrix(false)
setLog({})
local sa = browse(289, 1)
local fl = E.DungeonFloors or {}
check("Scholomance, no Leatrix: one level, Atlas's picture", #fl == 1 and fl[1].spec and fl[1].spec.pinKey == "Scholomance (Atlas)"
    and fl[1].spec.path:find("Gfx\\Dungeons\\Atlas\\Scholomance", 1, true) ~= nil, #fl)
check("Scholomance, no Leatrix: all 15 bosses", #spots(sa, "boss") == 15, #spots(sa, "boss"))
check("Scholomance, no Leatrix: an entrance", #spots(sa, "entrance") == 1)
for _, n in ipairs({ "Kirtonos the Herald", "Jandice Barov", "Rattlegore", "Marduk Blackpool", "Vectus", "Ras Frostwhisper",
        "Darkmaster Gandling", "Lord Alexei Barov" }) do
    check("Scholomance, no Leatrix: " .. n, boss(sa, n) ~= nil)
end
deedLog()
local sd = spots(browse(289, 1), "questroomdot")
for _, d in ipairs({ "Brill", "Caer Darrow", "Southshore", "Tarren Mill" }) do
    check("Scholomance, no Leatrix: the Deed to " .. d .. " spot", anyLine(sd, "Loot: The Deed to " .. d))
end
setLog({ { 5529, "Plagued Hatchlings", "Plagued Hatchling slain: 0/20" } })
check("Scholomance, no Leatrix: the whelp room spot", anyLine(spots(browse(289, 1), "questroomdot"), "Kill: Plagued Hatchling"))

setLeatrix(true)
setLog({})
local s1, s2, s3, s4 = browse(289, 1), browse(289, 2), browse(289, 3), browse(289, 4)
fl = E.DungeonFloors or {}
check("Scholomance, Leatrix: four levels from its art, in 306-309's frame", #fl == 4
    and fl[1].spec.path:find("Leatrix_Maps_Dungeon_Art", 1, true) and fl[1].spec.clientMap == 306
    and fl[4].spec.clientMap == 309 and fl[2].posMap == 307
    and math.abs(fl[2].spec.u1 - 1024.5 / 4096) < 1e-6 and math.abs(fl[3].spec.v1 - 683.5 / 4096) < 1e-6, #fl)
check("Scholomance, Leatrix: Kirtonos on level 2", boss(s2, "Kirtonos the Herald") ~= nil)
check("Scholomance, Leatrix: Marduk and Vectus in the Viewing Room (level 2), not level 3",
    boss(s2, "Marduk Blackpool") and boss(s2, "Vectus") and not boss(s3, "Marduk Blackpool") and not boss(s3, "Vectus"))
check("Scholomance, Leatrix: Jandice on level 3, not level 2", boss(s3, "Jandice Barov") and not boss(s2, "Jandice Barov"))
check("Scholomance, Leatrix: Gandling on level 4, not level 3", boss(s4, "Darkmaster Gandling") and not boss(s3, "Darkmaster Gandling"))
check("Scholomance, Leatrix: Rattlegore and Darkreaver on level 3", boss(s3, "Rattlegore") and boss(s3, "Death Knight Darkreaver"))
check("Scholomance, Leatrix: Ras and Kormok on level 4", boss(s4, "Ras Frostwhisper") and boss(s4, "Kormok"))
check("Scholomance, Leatrix: the entrance on level 1", #spots(s1, "entrance") == 1)
deedLog()
s1, s2, s4 = browse(289, 1), browse(289, 2), browse(289, 4)
check("Scholomance, Leatrix: the Deed to Southshore in the Reliquary", roomOf(s1, "Deed to Southshore") == "The Reliquary",
    roomOf(s1, "Deed to Southshore"))
check("Scholomance, Leatrix: the Deed to Tarren Mill on level 2", anyLine(spots(s2, "questroomdot"), "Loot: The Deed to Tarren Mill"))
check("Scholomance, Leatrix: the Deed to Brill in the Laboratory", roomOf(s4, "Deed to Brill") == "The Laboratory", roomOf(s4, "Deed to Brill"))
check("Scholomance, Leatrix: the Deed to Caer Darrow in the Barov Family Vault",
    roomOf(s4, "Deed to Caer Darrow") == "Barov Family Vault", roomOf(s4, "Deed to Caer Darrow"))
check("Scholomance, Leatrix: no deed on level 3", not anyLine(spots(browse(289, 3), "questroomdot"), "Deed to"))
setLog({ { 5529, "Plagued Hatchlings", "Plagued Hatchling slain: 0/20" } })
check("Scholomance, Leatrix: the whelp room shaded on level 2",
    anyLine(spots(browse(289, 2), "questroomdot"), "on the way to Rattlegore"))
setLeatrix(false)
E.DungeonKey = nil
setLog({ { 5305, "Sweet Serenity", "Crimson Hammersmith's Apron: 0/1" } })
local sh = boss(browse(329, 1), "Crimson Hammersmith")
check("Stratholme: the Crimson Hammersmith pinned, gold for his apron", sh and sh.quest)
setLog({ { 5526, "Shards of the Felvine", "Sealed Reliquary of Purity: 0/1" } })
check("Dire Maul: Alzzin gold for the Felvine shard", boss(browse(429, 2), "Alzzin the Wildshaper").quest)
setLog({ { 7481, "Elven Legends", "Master Kariel Winthalus Found: 0/1" } })
check("Dire Maul: Kariel Winthalus' remains by Lydros", anyLine(spots(browse(429, 5), "questroomdot"), "Skeletal Remains of Kariel Winthalus"))
setLog({ { 92069, "Claws That Rend, Tusks that Gore", "Claws of the Great Bear: 0/1", "Tusks of the Unbroken: 0/1" } })
check("Blackmaw: Withermaw gold for the claws", boss(browse(2974, 2), "Withermaw").quest)
check("Blackmaw: Bonesnout gold for the tusks", boss(browse(2974, 1), "Bonesnout the Unbroken").quest)
setLog({ { 92066, "The Twin Bears", "Totem of Ursol: 0/1", "Totem of Ursoc: 0/1" } })
check("Blackmaw: the Totem of Ursol in the Depths of the Elders", anyLine(spots(browse(2974, 4), "questroomdot"), "Totem of Ursol"))
setLog({})
check("Blackmaw: nothing gold with an empty log", not boss(browse(2974, 2), "Withermaw").quest)
PLAYER.level = realLevel

print(("%d passed, %d failed"):format(pass, fail))
