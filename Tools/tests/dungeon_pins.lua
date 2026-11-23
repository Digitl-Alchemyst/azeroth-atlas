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

print(("%d passed, %d failed"):format(pass, fail))
