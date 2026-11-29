---------------------------------------------------------------------------------------
-- Azeroth Atlas | Map/DungeonPins.lua
--
-- 2026-11-16 (user request: "show all the quest locations on the
-- dungeon map"). Marks drawn over a dungeon level:
--   bosses       the boss's portrait (skull when none can be drawn);
--                gold and larger when a quest in your log needs it
--   transitions  the way to another level: an arrow, click to look at
--                that level
--   entrance     where you come in
--   quests       givers and turn-ins standing inside the dungeon
--
-- 2026-11-17 (user request: "mark the entrance with the Leatrix icons",
-- "it still shows the skulls not the boss portraits", "1 quest is not
-- showing, a quest I can pick up here is not showing"):
--   * Leatrix Maps' own pins come first (Map/Data/LeatrixDungeonPins.lua,
--     keyed by the game map of the level): every classic dungeon level's
--     entrance, level arrows and bosses - with each boss's display ID,
--     so its portrait can always be drawn. Forever Dungeon Journal's
--     DUNGEON_MAPS is the fallback (WoW Forever's own dungeons).
--   * Icons are Leatrix's: the game's Dungeon / Raid map pin for the
--     entrance, Garr_LevelUpgradeArrow for the level arrows.
--   * A boss without a display ID is matched by name to FDJ's journal
--     record (FDJ.DB[dungeon].bosses: its NPC id), which is what
--     FDJ.SetBossPortrait needs - the map's own boss rows have only a
--     name and a spot, which is why the skulls stayed.
--   * A quest needs a boss when an unfinished objective names it, or FDJ's
--     journal text for the quest does ("kill Amnennar the Coldbringer and
--     return his skull" - the objective itself only says "Skull of the
--     Coldbringer").
--   * Quest givers and turn-ins inside the dungeon come from FDJ's
--     MAP_QUEST_PINS (Belnistrasz in Razorfen Downs): a turn-in for a
--     quest in your log, a pickup for one you can take.
-- Positions are 0-1 on the level's art, the same art drawn under them,
-- so they line up whether or not the game reports where you are.
---------------------------------------------------------------------------------------

local AzerothAtlas = _G.AzerothAtlas
local MinimapEngine = AzerothAtlas.Modules.Map.MinimapEngine

local BOSS_SIZE, QUEST_SIZE, LEVEL_SIZE, ENTRANCE_SIZE, SPOT_SIZE = 24, 30, 22, 24, 22
local RING_EXTRA = 8                      -- the quest ring round a quest boss
local PORTRAIT_RETRY = 3                  -- seconds before asking FDJ again
local PORTRAIT_MASK = "Interface\\CharacterFrame\\TempPortraitAlphaMask"
local GFX = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Map\\"
local COLLECT_INTERVAL = 0.5

-- Icon specs (UI/StyleOptions.lua's shape: tex / atlas / coords).
local SPEC = {
    boss     = { tex = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull" },
    entrance = { atlas = "Dungeon", fallback = "Interface\\Icons\\INV_Misc_Bone_Skull_02" },
    raid     = { atlas = "Raid", fallback = "Interface\\Icons\\INV_Misc_Bone_Skull_02" },
    level    = { atlas = "Garr_LevelUpgradeArrow", fallback = "Interface\\Icons\\INV_Misc_Map_01" },
    ring     = { tex = GFX .. "IconRing" },
    tick     = { tex = "Interface\RaidFrame\ReadyCheck-Ready" },
}
local DOWN_ALPHA = 0.55                   -- a boss killed this run (2026-11-28)
-- 2026-11-19 (user: "put a gold dragon around bosses and silver dragon
-- around rares"). The game's own target-frame dragons, which are only
-- the dragon (no frame): gold for an elite / boss, silver for a rare
-- elite. Placed the way the target frame places them: the atlas's top
-- right 8 right / 7 down of the frame's top right corner, round a 58
-- pixel portrait whose top right is 26 left / 19 down of it - so the
-- portrait's centre sits 63 left / 41 down of the atlas's top right.
-- (First try, the classic frame's dragon cut out of its frame art, lost
-- the dragon's head to the cut - user screenshot.)
local DRAGON_ATLAS = {
    boss = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Gold",
    rare = "UI-HUD-UnitFrame-Target-PortraitOn-Boss-Rare-Silver",
}
-- The pin's width in atlas units: 58 is the target frame's portrait;
-- 53 draws the dragon ~10% bigger round the pin, so its coil clears the
-- picture instead of covering its right edge (user screenshot).
local DRAGON_PORTRAIT = 53
-- Portrait centre -> atlas top right (right, up). The target frame's
-- 63 / 41 left the coil about 18 right / 6 below the portrait on the
-- map pins (user screenshot, measured enlarged); 45 / 47 then covered
-- the picture's right edge a little; 50 / 47.
local DRAGON_TR_X, DRAGON_TR_Y = 50, 47
local dragonGeo = {}
-- { spec, w, h, ox, oy } in portrait pixels, or nil when this client
-- lacks the atlas (then no dragon is drawn).
local function dragonFor(kind)
    local atlas = DRAGON_ATLAS[kind]
    local g = dragonGeo[atlas]
    if g == nil then
        g = false
        local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)
        local w, h = info and tonumber(info.width), info and tonumber(info.height)
        if w and h and w > 0 and h > 0 then
            -- Atlas centre relative to the portrait's centre, screen pixels
            -- (x right, y down).
            g = { spec = { atlas = atlas }, w = w, h = h,
                  ox = DRAGON_TR_X - w / 2, oy = h / 2 - DRAGON_TR_Y }
        end
        dragonGeo[atlas] = g
    end
    return g or nil
end

-- 2026-11-19: rares the dungeon data doesn't mark, and ones it doesn't
-- have at all, by FDJ dungeon name. Source: the user (a Drowned City
-- route guide): Umbra by a staircase in the naga section on the way to
-- Var'Taka; Gill in the flooded central ring, near the way down to the
-- Primeval Elemental (back wall, before the tunnel) - placed by that
-- description between the Flooded Shrine and FDJ's swim-down point,
-- approximate; "Pyromancer" Braxton in the pirate area toward Captain
-- Dreadrise.
local DUNGEON_RARES = {
    ["The Drowned City"] = {
        rares = { ["Umbra"] = true, ["Gill"] = true, ["\"Pyromancer\" Braxton"] = true },
        extra = {
            { name = "Gill", floor = 1, x = 0.560, y = 0.585,
              note = "Approximate: the flooded central ring, near the way down to the Primeval Elemental" },
        },
    },
    -- 2026-11-20: FDJ's map of Zul'Farrak lists 8 of its bosses; the five
    -- the quests need beside them (Theka's tablet and the Spider God's
    -- name, Velratha's Tiara and tablet, Bly's rod, Nekrum's medallion)
    -- were missing. Positions from Leatrix Maps' pins for ZF's map (219),
    -- which share FDJ's frame - Antu'sul, Zum'rah and Gahz'rilla sit on
    -- the same spot in both.
    -- 2026-11-20: Krol'dok Stronghold's two quest mobs, positions from
    -- Forever Dungeon Journal 2.1.1 (20 Nov 2026, newer than our snapshot):
    -- Tunk, the ogre blacksmith at his forge east of War Handler Ashka,
    -- drops the Krol'dok Moulding that starts Krol'dok Moulding (94973
    -- Horde / 94980 Alliance), then Key Ingredients - everyone in the
    -- group can loot it; Zalfan Moonshadow (Vengeance of the Highborne)
    -- up the ramp toward Nar'gurk, where he paths.
    -- 2026-11-22 (user: "valfan moonshadow is showing a skull on the map
    -- instead of his portrait"): the added pins had no portrait to draw.
    -- displayID from FDJ 2.1.1's Data/Bosses.lua (268423 -> 145448,
    -- 259256 -> 144671); both have a baked picture (BakedPortraits.lua).
    -- Same day: FDJ 2.1.1 also moved Nar'gurk to the spot its testers
    -- marked ("move Nar'gurk to the green dot"; our snapshot predates it).
    ["Krol'dok Stronghold"] = {
        moved = { ["Nar'gurk"] = { x = 0.381, y = 0.526 } },
        extra = {
            { name = "Tunk", floor = 1, x = 0.691, y = 0.493, displayID = 144671,
              item = "Krol'dok Moulding", starts = { 94973, 94980 },
              note = "Drops Krol'dok Moulding, which starts a quest (then Key Ingredients) - everyone in the group can loot it" },
            { name = "Zalfan Moonshadow", floor = 1, x = 0.430, y = 0.495, displayID = 145448,
              note = "Paths up the ramp toward Nar'gurk - turn right going up" },
        },
    },
    -- 2026-11-29 (user: "lets get portraits and dragons for the 6 altar
    -- bosses and place them where they go"). FDJ's map of Sunken Temple has
    -- no pin for them, Leatrix stacks all six on one spot. Each stands at one
    -- of the six altars round the balcony ring (the emblems in the art):
    -- which troll at which, from the vmangos world database's spawns (all
    -- six at the balcony height, z -67), turned into map positions by
    -- fitting the six Atal'ai Statues' spawns to their spots on this map
    -- (FDJ's statue markers, within 0.6%) - each troll lands out from one
    -- altar, so the pin sits on that altar's emblem. displayID: Leatrix's.
    ["Sunken Temple"] = {
        -- 2026-11-29 (user: "2 of the 4 dragons are not on the map"): FDJ
        -- pins each pair once; the four get a pin each (below), FDJ's
        -- combined pin goes. Spots: vmangos spawns on the upper level,
        -- fitted to this map through Jammal'an, Ogom, Eranikus and the
        -- Morphaz/Hazzas pair (within 3%). Then (user: "still only showing
        -- 2/4 of the dragon bosses that are in the bottom room") all four in
        -- the bottom room, two by two, as the game's own map has them -
        -- Dreamscythe and Weaver are fought there; in the database they
        -- start out flying the circle round the ring. displayID: Leatrix's.
        split = { ["Dreamscythe & Weaver"] = true, ["Morphaz & Hazzas"] = true },
        extra = {
            { name = "Dreamscythe", floor = 1, x = 0.482, y = 0.835, displayID = 7553, npcID = 5721,
              of = "Dreamscythe & Weaver", note = "With Weaver - they fly round the ring until you come down here" },
            { name = "Weaver", floor = 1, x = 0.516, y = 0.835, displayID = 6375, npcID = 5720,
              of = "Dreamscythe & Weaver", note = "With Dreamscythe - they fly round the ring until you come down here" },
            { name = "Morphaz", floor = 1, x = 0.482, y = 0.893, displayID = 7975, npcID = 5719,
              of = "Morphaz & Hazzas", note = "With Hazzas, before the Shade of Eranikus" },
            { name = "Hazzas", floor = 1, x = 0.516, y = 0.893, displayID = 9584, npcID = 5722,
              of = "Morphaz & Hazzas", note = "With Morphaz, before the Shade of Eranikus" },
            { name = "Mijan", floor = 1, x = 0.449, y = 0.324, displayID = 6707, npcID = 5717,
              note = "One of the six Altar Bosses: the north-west altar" },
            { name = "Hukku", floor = 1, x = 0.551, y = 0.324, displayID = 6702, npcID = 5715,
              note = "One of the six Altar Bosses: the north-east altar" },
            { name = "Zul'Lor", floor = 1, x = 0.396, y = 0.459, displayID = 6701, npcID = 5716,
              note = "One of the six Altar Bosses: the west altar" },
            { name = "Loro", floor = 1, x = 0.604, y = 0.459, displayID = 6700, npcID = 5714,
              note = "One of the six Altar Bosses: the east altar" },
            { name = "Zolo", floor = 1, x = 0.450, y = 0.592, displayID = 6699, npcID = 5712,
              note = "One of the six Altar Bosses: the south-west altar" },
            { name = "Gasher", floor = 1, x = 0.553, y = 0.592, displayID = 6698, npcID = 5713,
              note = "One of the six Altar Bosses: the south-east altar" },
        },
    },
    ["Zul'Farrak"] = {
        rares = { ["Zerillis"] = true, ["Sandarr Dunereaver"] = true, ["Dustwraith"] = true },
        extra = {
            { name = "Theka the Martyr", floor = 1, x = 0.527, y = 0.261 },
            { name = "Sergeant Bly", floor = 1, x = 0.255, y = 0.130 },
            { name = "Hydromancer Velratha", floor = 1, x = 0.313, y = 0.408 },
            { name = "Ruuzlu", floor = 1, x = 0.423, y = 0.333 },
            { name = "Nekrum Gutchewer", floor = 1, x = 0.235, y = 0.183 },
        },
    },
}

-- 2026-11-29 (user: "i do not see where to pick up essence of eranikus"):
-- bosses whose drop starts a quest, by name, whichever list the map's
-- bosses come from (DUNGEON_RARES' `extra` covers only the ones it adds).
local BOSS_STARTS = {
    ["Shade of Eranikus"] = { item = "Essence of Eranikus", starts = { 3373 },
        note = "Loot the Essence of Eranikus from him; it starts a quest you hand in at the Essence Font next door" },
}

-- 2026-11-22 (user: "for zf the entrance icon should sit on 56.5 90.0"):
-- entrances moved off the data's spot, in the order the data lists them
-- (0-1 on the level's map): Leatrix's by the game map of the level, Forever
-- Dungeon Journal's by its dungeon name. Zul'Farrak is drawn from FDJ's
-- own picture, so FDJ's entrance is the one shown (first fix moved only
-- Leatrix's - user screenshot: still at 55.2, 88.0).
local ENTRANCE_MOVED = {
    [219] = { { 0.565, 0.900 } },              -- Zul'Farrak, Leatrix (55.2, 88.0)
    ["Zul'Farrak"] = { { 0.565, 0.900 } },     -- Zul'Farrak, FDJ (55.2, 88.0)
}

-- 2026-11-22 (user: "when we have our map and quest journal open we want to
-- hover a quest and highlight it on the map even if its on a boss icon").
-- The quest hovered in the Quest Journal (Quest Pins:SetFocus): its pins
-- grow and pulse over a glow, everything else on the level fades back.
local FOCUS_SCALE = 1.35
local FOCUS_GLOW = 2.2       -- the glow behind a hovered pin, times the pin
local FOCUS_DIM = 0.35       -- alpha of the other pins meanwhile
local PULSE_SPEED = 5        -- radians a second
local NEVER_DIM = { you = true, member = true, room = true }

-- The hovered quest, and the hovered objective ("questID:index", nil
-- when the quest's own row is hovered).
-- 2026-11-22 (user, The Prophecy of Mosh'aru: "hovering the quest name
-- [should] highlight both items at both bosses ... hovering the
-- individual [objective should] only highlight that boss/item"). Pins
-- carry objKeys, the objectives they're for, beside questIDs.
local function focusQuest()
    local Quest = AzerothAtlas.Modules.Quest
    local Pins = Quest and Quest.Pins
    if not Pins then return nil end
    return Pins.FocusQuest, Pins.FocusObjective
end

local function objKey(questID, index)
    return questID .. ":" .. index
end

-- Whether a pin is for the hovered quest (and objective, when one is).
local function isFocused(p, fq, fo)
    if not (p.questIDs and p.questIDs[fq]) then return false end
    return not fo or (p.objKeys and p.objKeys[fo]) and true or false
end

local texSpecs = {}   -- plain-texture specs for pins that only name a texture (room pins)
local function specFor(pt)
    if pt.iconSpec then return pt.iconSpec end
    local s = texSpecs[pt.tex or ""]
    if not s then
        s = { tex = pt.tex }
        texSpecs[pt.tex or ""] = s
    end
    return s
end

-- 2026-11-19 (user: "we dont want to rely on any other addons"): FDJ's
-- data comes from our snapshot of it (Map/Data/DungeonJournalData.lua),
-- not from the addon. Its transitions carry their text already (label /
-- tip) and its bosses the portrait FDJ drew (portrait = { d = display
-- id } or { f = file }) - Map/DungeonJournalSnapshot.lua.
local function fdj()
    local t = AzerothAtlas.DungeonJournal
    return type(t) == "table" and t or nil
end

-- 2026-11-22: a portrait photographed in game (FDJ's baked pictures,
-- Map/Data/BakedPortraits.lua) instead of the game's live render, which
-- garbled Nar'gurk (user screenshot: grey shapes, a black notch, a dark
-- square round the pin). True when drawn.
local BAKED_PATH = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Dungeons\\FDJ\\Portraits\\"
local function bakedPortrait(texture, displayID)
    local baked = AzerothAtlas.BakedPortraits
    if not displayID or type(baked) ~= "table" or not baked[displayID] then return false end
    texture:SetTexture(BAKED_PATH .. displayID)
    texture:SetTexCoord(0, 1, 0, 1)
    return true
end

-- A boss's portrait from the snapshot onto a texture. True when drawn.
local function snapshotPortrait(texture, rec)
    local p = type(rec) == "table" and rec.portrait
    if type(p) ~= "table" then return false end
    if p.d and bakedPortrait(texture, p.d) then return true end
    if p.d and SetPortraitTextureFromCreatureDisplayID then
        texture:SetTexCoord(0, 1, 0, 1)
        return (pcall(SetPortraitTextureFromCreatureDisplayID, texture, p.d))
    elseif p.f then
        texture:SetTexture(p.f)
        texture:SetTexCoord(0, 1, 0, 1)
        return true
    end
    return false
end

-- "Oggleflint <Ragefire Chieftain>" -> "Oggleflint"; "Sneed's Shredder /
-- Sneed" -> the shown name plus each name a quest might use.
local function bossNames(name)
    name = tostring(name or "?"):gsub("%s*<.->", "")
    local names = {}
    for part in (name .. " / "):gmatch("(.-) / ") do
        if part ~= "" then names[#names + 1] = part end
    end
    if #names == 0 then names[1] = name end
    -- 2026-11-29 (user, Sunken Temple: none of the quests needing a boss
    -- were flagged): "Morphaz & Hazzas" is two bosses in one pin ("Blood of
    -- Morphaz"), and "Head of Jammal'an" names Jammal'an the Prophet by his
    -- name alone - each half, and the name before " the ", match too.
    local n = #names
    local function also(s)
        if s and #s >= 4 then
            for _, have in ipairs(names) do if have == s then return end end
            names[#names + 1] = s
        end
    end
    for i = 1, n do
        if names[i]:find(" & ", 1, true) then
            for part in (names[i] .. " & "):gmatch("(.-) & ") do also(part) end
        end
    end
    for i = 1, #names do also(names[i]:match("^(.-) the ")) end
    return name, names
end

-- A boss's npc id by name (lower case), from FDJ's journal entries -
-- the map lists (DUNGEON_MAPS) carry no ids. For matching what players'
-- recordings say an item came from (2026-11-25). Built once.
local journalNpcIDs
local function journalNpcID(name)
    if not journalNpcIDs then
        journalNpcIDs = {}
        local t = fdj()
        for _, d in pairs(t and type(t.DB) == "table" and t.DB or {}) do
            for _, b in ipairs(type(d) == "table" and type(d.bosses) == "table" and d.bosses or {}) do
                if type(b) == "table" and type(b.npcID) == "number" then
                    for _, n in ipairs(type(b.aliases) == "table" and b.aliases or {}) do
                        if type(n) == "string" then journalNpcIDs[n:lower()] = b.npcID end
                    end
                    if type(b.name) == "string" then journalNpcIDs[b.name:lower()] = b.npcID end
                end
            end
        end
    end
    return type(name) == "string" and journalNpcIDs[name:lower()] or nil
end

-- FDJ's journal text for a quest (lower case), by quest id, built once.
local journalObjective
local function journalText(questID)
    if not journalObjective then
        local t = fdj()
        if not t or type(t.DB) ~= "table" then return nil end
        journalObjective = {}
        for _, d in pairs(t.DB) do
            if type(d) == "table" and type(d.quests) == "table" then
                for _, q in ipairs(d.quests) do
                    if type(q) == "table" and q.id and type(q.objective) == "string" then
                        journalObjective[q.id] = q.objective:lower()
                    end
                end
            end
        end
    end
    return journalObjective[questID]
end

-- FDJ's journal record for a boss (it has the NPC id the portrait needs).
local function journalBoss(dungeon, names)
    local t = fdj()
    local d = t and type(t.DB) == "table" and t.DB[dungeon]
    if type(d) ~= "table" or type(d.bosses) ~= "table" then return nil end
    for _, b in ipairs(d.bosses) do
        if type(b) == "table" and type(b.name) == "string" then
            local lname = b.name:lower()
            for _, n in ipairs(names or {}) do
                if lname == n:lower() then return b end
            end
        end
    end
    return nil
end

-- Lower-cased boss name -> { "Quest title: objective", ... } for every
-- unfinished objective in the log that needs that boss: the objective
-- names it, QuestData.DungeonQuestBosses says it drops the item, FDJ's
-- journal text for the quest names it, or - by
-- QuestData.DungeonObjectiveHints - the objective is found near it (the
-- Tablets of I'lalai, which no addon or database has a position for), or
-- players' recordings say the item came from it (2026-11-25,
-- QuestCollector:SourceNpcs - by npc id, since the game hides mob names
-- inside dungeons).
local function questNeeds(bosses, instanceID)
    local Quest = AzerothAtlas.Modules.Quest
    local State = Quest and Quest.State
    local Collector = Quest and Quest.Collector
    local QD = AzerothAtlas.QuestData or {}
    local drops = QD.DungeonQuestBosses or {}
    local hints = instanceID and QD.DungeonObjectiveHints and QD.DungeonObjectiveHints[instanceID] or {}
    local needs = {}
    if not State or not State.Quests then return needs end
    -- list.q / list.o: the quest ids and objectives behind the lines (for
    -- the journal's hover).
    local function add(lname, line, qid, okey)
        local list = needs[lname] or { q = {}, o = {} }
        needs[lname] = list
        if qid then list.q[qid] = true end
        if okey then list.o[okey] = true end
        for _, l in ipairs(list) do
            if l == line then return end
        end
        list[#list + 1] = line
    end
    for _, q in ipairs(State.Quests) do
        local first, firstKey
        for oi, o in ipairs(q.objectives or {}) do
            if not o.finished and o.text ~= "" then
                local okey = objKey(q.questID, oi)
                if not first then first, firstKey = o, okey end
                local text = o.text:lower()
                local recorded = Collector and Collector.SourceNpcs and Collector:SourceNpcs(q.questID, o.text)
                for _, b in ipairs(bosses) do
                    local fromIt = recorded and b.npcID and recorded[b.npcID]
                    for _, n in ipairs(b.names) do
                        local lname = n:lower()
                        if text:find(lname, 1, true) or drops[q.questID] == n or (fromIt and n == b.names[1]) then
                            add(lname, q.title .. ": " .. o.text, q.questID, okey)
                        end
                    end
                end
                for _, h in ipairs(hints) do
                    if text:find(h.match, 1, true) then
                        add(h.boss:lower(), q.title .. ": " .. o.text, q.questID, okey)
                        add(h.boss:lower(), "|cffa0a0a0" .. h.text .. "|r", q.questID, okey)
                    end
                end
            end
        end
        local jt = first and journalText(q.questID)
        if jt then
            for _, b in ipairs(bosses) do
                for _, n in ipairs(b.names) do
                    local lname = n:lower()
                    if jt:find(lname, 1, true) then add(lname, q.title .. ": " .. first.text, q.questID, firstKey) end
                end
            end
        end
    end
    return needs
end

-- The tooltip lines for a boss, and the sets of quest ids and
-- objectives behind them.
local function needsFor(needs, b)
    local all, ids, keys
    for _, n in ipairs(b.names) do
        local list = needs[n:lower()]
        if list then
            all, ids, keys = all or {}, ids or {}, keys or {}
            for _, l in ipairs(list) do
                local dup = false
                for _, have in ipairs(all) do if have == l then dup = true break end end
                if not dup then all[#all + 1] = l end
            end
            for id in pairs(list.q or {}) do ids[id] = true end
            for k in pairs(list.o or {}) do keys[k] = true end
        end
    end
    return all, ids, keys
end

-- The objectives of a quest in the log a loot spot is for: those naming
-- its item, else every unfinished one.
local function spotObjectives(keys, inLog, itemName)
    local item = type(itemName) == "string" and itemName:lower() or nil
    local found = false
    if item then
        for oi, o in ipairs(inLog.objectives or {}) do
            if type(o.text) == "string" and o.text:lower():find(item, 1, true) then
                keys[objKey(inLog.questID, oi)] = true
                found = true
            end
        end
    end
    if not found then
        for oi, o in ipairs(inLog.objectives or {}) do
            if not o.finished then keys[objKey(inLog.questID, oi)] = true end
        end
    end
end

-- Whether a quest could be picked up now (not done, not in the log, its
-- prerequisites met).
local function canPickUp(questID)
    local Quest = AzerothAtlas.Modules.Quest
    local Api, Rules = Quest and Quest.Api, Quest and Quest.Rules
    if Api and Api.IsFlaggedCompleted and Api:IsFlaggedCompleted(questID) then return false end
    if Rules and Rules.Check then
        local ok = Rules:Check(questID)
        return ok and true or false
    end
    return true
end

-- 2026-11-20 (user: "a mob called tunk drops Krol'dok moulding that starts
-- a quest, flag tunk on the map"). Tooltip lines for the quests a mob's
-- drop starts that this character could take now (not done, not in the
-- log, its faction and prerequisites), or nil: the pin then turns gold.
local function startsFor(questIDs, item)
    local Quest = AzerothAtlas.Modules.Quest
    local Catalog, State = Quest and Quest.Catalog, Quest and Quest.State
    local _, class = UnitClass("player")
    local opts = { faction = UnitFactionGroup("player"), class = class, level = UnitLevel("player") or 1,
        showLowLevel = true, showEvents = true }
    local lines
    for _, id in ipairs(questIDs) do
        local inLog = State and State.IsInLog and State:IsInLog(id)
        local eligible = not (Catalog and Catalog.IsEligible) or Catalog:IsEligible(id, opts)
        if not inLog and eligible and canPickUp(id) then
            lines = lines or {}
            local name = Catalog and Catalog.GetName and Catalog:GetName(id) or ("quest " .. id)
            lines[#lines + 1] = "|cffffd100Drops " .. tostring(item or "an item") .. ":|r starts " .. name
        end
    end
    return lines
end

-- 2026-11-20: whether FDJ's "loot" spot for a quest in the log still
-- matters: the objective naming its item is unfinished (any unfinished
-- objective when the spot names no item, or none matches).
local function spotOpen(inLog, itemName)
    local item = type(itemName) == "string" and itemName:lower() or nil
    local any, named = false, nil
    for _, o in ipairs(inLog.objectives or {}) do
        local text = type(o.text) == "string" and o.text:lower() or ""
        if item and text:find(item, 1, true) then named = not o.finished end
        if not o.finished then any = true end
    end
    if named ~= nil then return named end
    return any or #(inLog.objectives or {}) == 0
end

-- Quest givers and turn-ins inside the dungeon (FDJ.MAP_QUEST_PINS).
-- 2026-11-20 (user: "if it happens separate from the boss like ... pick
-- ups around the dungeon ... highlight the room and the quest"): FDJ's
-- spots where something is looted, used or explored for a quest in the
-- log too (Uldaman's Shadowforge Cache, Conspicuous Urn, Tablet of Will,
-- the Hidden Chamber; BRD's Dark Coffer; ...) - the room round the spot
-- shaded in the quest's colour (or a disc where no room is known), with
-- a ring carrying the tooltip, as for QuestDBManual's objective rooms.
local OBJECTIVE_ACTS = { loot = true, use = true, explore = true, kill = true }
local SPOT_RADIUS = 0.035     -- of the map's width, where no room is known
local ITEM_SPOT_SIZE = 24

-- An item's icon as a pin spec (the icon's border cropped), or nil.
local itemSpecs = {}
local function itemIconSpec(itemID)
    local spec = itemSpecs[itemID]
    if not spec then
        -- Not kept when the game has no icon yet (item not cached): asked
        -- again on the next collect, half a second later.
        local fn = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
        local ok, icon = false, nil
        if type(fn) == "function" then ok, icon = pcall(fn, itemID) end
        if ok and icon then
            spec = { tex = icon, coords = { 0.08, 0.92, 0.08, 0.92 } }
            itemSpecs[itemID] = spec
        end
    end
    return spec
end

-- 2026-11-24 (user: "make sure the maraudon maps support all quest the 2
-- inside quest pick up"). Quest givers inside dungeons that Forever
-- Dungeon Journal's MAP_QUEST_PINS lacks, in its shape and frame (0-1 on
-- the game's map of the level); added to its list, so a new FDJ snapshot
-- doesn't drop them. Maraudon: Celebras the Redeemed appears where
-- Celebras the Cursed falls (FDJ's own turn-in spot for him) - Legends of
-- Maraudon is handed in and The Scepter of Celebras picked up and handed
-- in there; Zaetar's Spirit appears where Princess Theradras dies and
-- gives Seed of Life (warcraft.wiki.gg: Zaetar's Grave).
local EXTRA_QUEST_PINS = {
    ["Maraudon"] = {
        { floor = 2, x = 0.245, y = 0.143, spots = {
            { name = "Celebras the Redeemed", quests = {
                { id = 7044, name = "Legends of Maraudon", dungeon = "Maraudon", acts = { "end" } },
                { id = 7046, name = "The Scepter of Celebras", dungeon = "Maraudon", acts = { "start", "end" } },
            } },
        } },
        { floor = 2, x = 0.258, y = 0.788, spots = {
            { name = "Zaetar's Spirit", quests = {
                { id = 7066, name = "Seed of Life", dungeon = "Maraudon", acts = { "start" } },
            } },
        } },
    },
    -- 2026-11-27 (user: "quest are not showing properly in the dungeon map
    -- for alcaz prison"). FDJ has no quest spots here at all. Everything
    -- below is on the Maximum Security level (FDJ's level 2), placed from
    -- what the guides say, so approximate: Warcraft Tavern - "Behind
    -- Katerina, you'll see Commander Folkar. This chained orc is a quest
    -- giver for the Horde"; "One of the cells in Zarla's room contains
    -- Mason Connery"; after Blazeroar "a note on the ground by her".
    -- wowforever.gg puts the note's quests at the "Window beyond Zarla
    -- Ober". Quests and chains: FDJ 2.1.7 (Data/QuestUpdates.lua,
    -- alcazquests2) and DungeonGuideForever. `faction`: only that side's
    -- players see the quest here.
    ["Alcaz Prison"] = {
        { floor = 2, x = 0.375, y = 0.785, note = "Approximate: chained up behind Katerina the Cleaner",
          spots = {
            { name = "Commander Folkar", quests = {
                { id = 95309, name = "No Orc Left Behind", faction = "Horde", acts = { "end" } },
                { id = 95454, name = "The Honor of the Kor'kron", faction = "Horde", acts = { "start" } },
                { id = 96369, name = "Bad News for Folkar", faction = "Horde", acts = { "end" } },
                { id = 95483, name = "Thrall Needs to Know", faction = "Horde", acts = { "start" } },
            } },
        } },
        { floor = 2, x = 0.661, y = 0.600, note = "Approximate: in one of the cells of Zarla's (Blazeroar's) room",
          spots = {
            { name = "Mason Connery", quests = {
                { id = 96335, name = "The Man in the Iron Chains", acts = { "start", "end" } },
                { id = 96337, name = "More Valuable Than Gold", acts = { "start" } },
            } },
        } },
        { floor = 2, x = 0.745, y = 0.714, note = "On the ground past Blazeroar, by the window - after she dies",
          spots = {
            { name = "Perfumed Note", quests = {
                { id = 95454, name = "The Honor of the Kor'kron", faction = "Horde", acts = { "end" } },
                { id = 96369, name = "Bad News for Folkar", faction = "Horde", acts = { "start" } },
                { id = 95262, name = "The Secret Prison", faction = "Alliance", acts = { "end" } },
                { id = 95263, name = "Somber News", faction = "Alliance", acts = { "start" } },
            } },
        } },
    },
}

-- A quest spot's quest for the other faction only (EXTRA_QUEST_PINS'
-- `faction`).
local function otherFaction(q)
    if type(q.faction) ~= "string" then return false end
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    return type(mine) == "string" and mine ~= q.faction
end

local function questSpots(pts, fdjName, floor, place, engine, level, zw)
    local t = fdj()
    local base = fdjName and t and type(t.MAP_QUEST_PINS) == "table" and t.MAP_QUEST_PINS[fdjName]
    local extra = fdjName and EXTRA_QUEST_PINS[fdjName]
    local list = base
    if extra then
        list = {}
        for _, g in ipairs(type(base) == "table" and base or {}) do list[#list + 1] = g end
        for _, g in ipairs(extra) do list[#list + 1] = g end
    end
    if type(list) ~= "table" then return end
    local Quest = AzerothAtlas.Modules.Quest
    local State = Quest and Quest.State
    local StyleOptions = AzerothAtlas.UI.StyleOptions
    -- 2026-11-17: a quest that ends somewhere other than its giver (FDJ
    -- lists Extinguishing the Idol as ending at Belnistrasz and at his
    -- brazier; the escort ends at the brazier, the bonfire) is handed in
    -- only there.
    local endsElsewhere = {}
    for _, g in ipairs(list) do
        for _, s in ipairs(type(g) == "table" and type(g.spots) == "table" and g.spots or {}) do
            for _, q in ipairs(type(s.quests) == "table" and s.quests or {}) do
                local st, en = false, false
                for _, a in ipairs(q.acts or {}) do
                    if a == "start" then st = true elseif a == "end" then en = true end
                end
                if en and not st and q.id then endsElsewhere[q.id] = true end
            end
        end
    end
    for _, g in ipairs(list) do
        if type(g) == "table" and (g.floor or 1) == floor and type(g.x) == "number" and type(g.y) == "number" then
            local lines, names, rank = {}, {}, 0     -- rank: 3 ready to hand in, 2 can pick up, 1 in progress
            local giverIDs, objIDs, objKeys = {}, {}, {}   -- quest ids / objectives, for the journal's hover
            local objLines, objQuest = {}, nil       -- loot / use / explore spots of quests in the log
            local objItem                            -- the item looted there (its icon is the pin)
            for _, s in ipairs(type(g.spots) == "table" and g.spots or {}) do
                local shown = false
                for _, q in ipairs(type(s.quests) == "table" and s.quests or {}) do
                    local acts = {}
                    if not otherFaction(q) then
                        for _, a in ipairs(q.acts or {}) do acts[a] = true end
                    end
                    if acts.start and acts["end"] and endsElsewhere[q.id] then acts["end"] = nil end
                    local inLog = q.id and State and State.GetQuest and State:GetQuest(q.id)
                    local objAct
                    for a in pairs(acts) do
                        if OBJECTIVE_ACTS[a] then objAct = a end
                    end
                    if inLog and objAct and not acts.start and not acts["end"] then
                        if not inLog.ready and spotOpen(inLog, q.itemName) then
                            local what = q.itemName or s.name
                            local verb = (objAct == "explore" and "Explore here")
                                or (objAct == "use" and ("Use: " .. tostring(what or "?")))
                                or (objAct == "kill" and ("Kill: " .. tostring(what or "?")))
                                or ("Loot: " .. tostring(what or "?")
                                    .. ((s.name and q.itemName and s.name ~= q.itemName) and (" (" .. s.name .. ")") or ""))
                            objLines[#objLines + 1] = (q.name or inLog.title or "?") .. ": " .. verb
                            objQuest = objQuest or q.id
                            if q.id then objIDs[q.id] = true end
                            if inLog.questID then spotObjectives(objKeys, inLog, q.itemName) end
                            if objAct == "loot" and type(q.item) == "number" then objItem = objItem or q.item end
                        end
                    elseif inLog and acts["end"] then
                        if inLog.ready then
                            lines[#lines + 1] = "|cff40ff40Turn in:|r " .. (q.name or inLog.title or "?")
                            rank = math.max(rank, 3)
                            giverIDs[q.id] = true
                        else
                            lines[#lines + 1] = "|cffa0a0a0In progress:|r " .. (q.name or inLog.title or "?")
                            rank = math.max(rank, 1)
                            giverIDs[q.id] = true
                        end
                        shown = true
                    elseif not inLog and acts.start and q.id and canPickUp(q.id) then
                        lines[#lines + 1] = "|cffffd100Pick up:|r " .. (q.name or "?")
                        rank = math.max(rank, 2)
                        giverIDs[q.id] = true
                        shown = true
                    end
                end
                if shown and s.name then names[#names + 1] = s.name end
            end
            if rank > 0 then
                if type(g.note) == "string" then lines[#lines + 1] = "|cffa0a0a0" .. g.note .. "|r" end
                local wx, wy = place(g.x, g.y)
                pts[#pts + 1] = {
                    x = wx, y = wy, kind = "quest", size = SPOT_SIZE,
                    iconSpec = StyleOptions:GetOption(rank == 2 and "QuestGiverIcon" or "QuestIcon"),
                    desat = rank == 1 or nil, r = 1, g = 1, b = 1,
                    title = table.concat(names, ", "), lines = lines, quest = true, plain = true,
                    questIDs = giverIDs,
                }
            end
            if objQuest then
                local Pins = Quest and Quest.Pins
                local cr, cg, cb = 1, 0.82, 0
                if Pins and Pins.QuestColor then cr, cg, cb = Pins:QuestColor(objQuest) end
                local u, v, r, roomName
                if engine and engine.GetRoomShapeAt then u, v, r, roomName = engine:GetRoomShapeAt(level, g.x, g.y) end
                if not u then u, v, r = g.x, g.y, SPOT_RADIUS end
                local dx, dy = place(u, v)
                pts[#pts + 1] = {
                    x = dx, y = dy, kind = "questroom", tex = GFX .. "IconCircleFade",
                    worldSize = 2 * r * zw, minSize = 28, r = cr, g = cg, b = cb, alpha = 0.5,
                    title = roomName or "Quest", under = true, questIDs = objIDs, objKeys = objKeys,
                }
                if roomName then objLines[#objLines + 1] = "|cffa0a0a0In " .. roomName .. "|r" end
                local wx, wy = place(g.x, g.y)
                -- 2026-11-22 (user: Uldaman's Find the Gems - "the topaz gem
                -- is not marked on the map, ruby too"): a loot spot shows the
                -- item itself, ringed in the quest's colour, as big as a
                -- quest boss - the small ring alone was easy to miss next to
                -- the gold boss pins for the sapphire and the power source.
                local icon = objItem and itemIconSpec(objItem)
                if icon then
                    local dot = {
                        x = wx, y = wy, kind = "questroomdot", iconSpec = icon, size = ITEM_SPOT_SIZE,
                        r = 1, g = 1, b = 1, quest = true, title = "Quest objective", lines = objLines,
                        questIDs = objIDs, objKeys = objKeys,
                    }
                    pts[#pts + 1] = dot
                    pts[#pts + 1] = {
                        x = wx, y = wy, kind = "ring", iconSpec = SPEC.ring, size = ITEM_SPOT_SIZE + RING_EXTRA,
                        r = cr, g = cg, b = cb, nomouse = true, quest = true, anchor = dot,
                    }
                else
                    pts[#pts + 1] = {
                        x = wx, y = wy, kind = "questroomdot", tex = GFX .. "IconRing", size = 18,
                        r = cr, g = cg, b = cb, quest = true, title = "Quest objective", lines = objLines,
                        questIDs = objIDs, objKeys = objKeys,
                    }
                end
            end
        end
    end
end

-- 2026-11-22 (user: "the addon is not showing which room the player is in
-- inside of kroldok stronghold ... it only shows inside kroldok
-- stronghold no matter where the player is"). Krol'dok's map has no
-- rooms in any data, and the game names none: every spot inside is
-- "Krol'dok Stronghold", and it gives no position (UnitPosition nil,
-- no best map). So where no room is known, the pin falls back to the
-- last boss or quest mob on this map that you saw up close - its
-- nameplate showed, you targeted or moused over it, or its encounter
-- began - shaded round its spot. Units whose names the game keeps
-- secret are skipped.
local NEAR_RADIUS = 0.05          -- of the map's width
local NEAR_TTL = 15 * 60          -- seconds a sighting stays useful
local sightings = { instance = nil, byName = {} }

local function readable(v)
    if issecretvalue and issecretvalue(v) then return false end
    return v ~= nil
end

local function currentInstance()
    if not (IsInInstance and IsInInstance()) then return nil end
    return tonumber((select(8, GetInstanceInfo())))
end

local function noteSighting(name)
    if not readable(name) or type(name) ~= "string" or name == "" then return end
    local id = currentInstance()
    if not id then return end
    if sightings.instance ~= id then
        sightings.instance, sightings.byName = id, {}
    end
    sightings.byName[name:lower()] = GetTime()
end

local function noteUnit(unit)
    if not (UnitExists and UnitExists(unit)) then return end
    local isPlayer = UnitIsPlayer and UnitIsPlayer(unit)
    if not readable(isPlayer) or isPlayer then return end
    noteSighting((UnitName(unit)))
end

do
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT",
                         "ENCOUNTER_START", "ENCOUNTER_END" }) do
        pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function(_, event, arg1, arg2)
        if event == "NAME_PLATE_UNIT_ADDED" then
            pcall(noteUnit, arg1)
        elseif event == "PLAYER_TARGET_CHANGED" then
            pcall(noteUnit, "target")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            pcall(noteUnit, "mouseover")
        else
            pcall(noteSighting, arg2)      -- encounterID, encounterName
        end
    end)
end

-- For tests and debugging: as if `name` had just been seen.
function MinimapEngine:NoteDungeonSighting(name)
    noteSighting(name)
end

-- Adds the "near" pins for the boss / quest mob in `blist` seen last, on
-- the level of the dungeon you are in. Returns the ring (for centring) or
-- nil.
local function nearPins(pts, engine, blist, place, zw)
    if not engine.PlyrPosUnknown or engine.BrowseInstance then return nil end
    if not (engine.IsViewingPlayerFloor and engine:IsViewingPlayerFloor()) then return nil end
    local id = currentInstance()
    if not id or id ~= sightings.instance or id ~= engine.DungeonInstance then return nil end
    local now = GetTime()
    local best, bestT
    for _, b in ipairs(blist) do
        for _, n in ipairs(b.names or { b.name }) do
            local t = sightings.byName[tostring(n):lower()]
            if t and now - t <= NEAR_TTL and (not bestT or t > bestT) then best, bestT = b, t end
        end
    end
    if not best then return nil end
    local wx, wy = place(best.x, best.y)
    local ago = math.floor((now - bestT) / 60 + 0.5)
    local when = ago < 1 and "just now" or (ago .. " min ago")
    pts[#pts + 1] = {
        x = wx, y = wy, kind = "room", tex = GFX .. "IconCircleFade",
        worldSize = 2 * NEAR_RADIUS * zw, minSize = 28, r = 0.3, g = 1, b = 0.3, alpha = 0.35,
        title = "You are near " .. best.name, under = true,
    }
    local you = {
        x = wx, y = wy, kind = "you", near = true, tex = GFX .. "IconRing", size = 22,
        r = 0.3, g = 1, b = 0.3, title = "You (near " .. best.name .. ")",
        lines = { "Seen " .. when .. ".",
            "The game gives no position or room name here, so this is",
            "the last boss or quest mob you saw (nameplate, target,",
            "mouseover or its fight)." },
    }
    pts[#pts + 1] = you
    return you
end

-- 2026-11-22 (user, Zul'Farrak: "the troll tempers come from trolls
-- everywhere ... flash an overlay that covers most of the dungeon", "the
-- scarabs are in a large area but not the whole dungeon"). Objectives found
-- across an area of a dungeon our room data doesn't cover
-- (QuestData.DungeonObjectiveAreas): an ellipse shaded in the quest's
-- colour while the objective is unfinished. One marked `hover` covers most
-- of the level, so it shows only while its quest is hovered in the Quest
-- Journal - pulsing, like every hovered area. `maps`: the game map ids
-- this level is drawn from. 2026-11-27: or `floor` instead of `map`, a
-- level of Forever Dungeon Journal's own art (Alcaz Prison's levels are
-- no game map), 0-1 on that picture like its boss spots; `fdjFloor` is
-- the level shown, nil when it isn't FDJ's.
local function objectiveAreas(pts, engine, place, zw, zh, maps, fdjFloor)
    local QD = AzerothAtlas.QuestData or {}
    local defs = engine.DungeonInstance and QD.DungeonObjectiveAreas and QD.DungeonObjectiveAreas[engine.DungeonInstance]
    local Quest = AzerothAtlas.Modules.Quest
    local State, Pins = Quest and Quest.State, Quest and Quest.Pins
    if type(defs) ~= "table" or not State or not State.Quests then return end
    local onLevel = {}
    for i = 1, 4 do
        if maps[i] then onLevel[maps[i]] = true end
    end
    local fq, fo = focusQuest()
    for _, q in ipairs(State.Quests) do
        -- 2026-11-27 (user, Alcaz Prison's naga: "we can just do one area dot
        -- for the 2 mobs they are in the same place, 2 next to each other
        -- doesnt really work"): one area per entry and quest; each further
        -- objective it covers joins its tooltip and hover keys.
        local made = {}
        for oi, o in ipairs(q.objectives or {}) do
            if not o.finished and type(o.text) == "string" and o.text ~= "" then
                local text = o.text:lower()
                local okey = objKey(q.questID, oi)
                for _, d in ipairs(defs) do
                    local here = (d.map and onLevel[d.map]) or (d.floor and d.floor == fdjFloor)
                    local focused = fq == q.questID and (not fo or fo == okey)
                    -- 2026-11-29 (user, Sunken Temple: the trash collections
                    -- weren't "flagged in any way"): `pin` = { x, y } - a
                    -- hover-only area still keeps a marker there, always.
                    if here and d.pin and d.hover and not focused and text:find(d.match, 1, true) and not made[d] then
                        local cr, cg, cb = 1, 0.82, 0
                        if Pins and Pins.QuestColor then cr, cg, cb = Pins:QuestColor(q.questID) end
                        local px, py = place(d.pin[1], d.pin[2])
                        local keys = { [okey] = true }
                        local m = { keys = keys, lines = { o.text, d.text } }
                        made[d] = m
                        pts[#pts + 1] = {
                            x = px, y = py, kind = "questroomdot", tex = GFX .. "IconRing", size = 18,
                            r = cr, g = cg, b = cb, quest = true, title = q.title,
                            lines = m.lines, questIDs = { [q.questID] = true }, objKeys = keys,
                        }
                    end
                    local hit = here and text:find(d.match, 1, true)
                        and (not d.hover or focused)
                    local m = hit and made[d]
                    if m then
                        m.keys[okey] = true
                        if m.lines then table.insert(m.lines, d.text and #m.lines or #m.lines + 1, o.text) end
                    elseif hit then
                        local cr, cg, cb = 1, 0.82, 0
                        if Pins and Pins.QuestColor then cr, cg, cb = Pins:QuestColor(q.questID) end
                        local ids, keys = { [q.questID] = true }, { [okey] = true }
                        local wx, wy = place(d.x, d.y)
                        pts[#pts + 1] = {
                            x = wx, y = wy, kind = "questroom", tex = GFX .. "IconCircleFade",
                            worldW = d.w * zw, worldH = d.h * zh, worldSize = d.w * zw, minSize = 28,
                            r = cr, g = cg, b = cb, alpha = 0.5, title = q.title, under = true,
                            questIDs = ids, objKeys = keys,
                        }
                        m = { keys = keys }
                        made[d] = m
                        -- A hover-only area needs no tooltip: its quest is
                        -- under the cursor in the journal already.
                        if not d.hover then
                            m.lines = { o.text, d.text }
                            pts[#pts + 1] = {
                                x = wx, y = wy, kind = "questroomdot", tex = GFX .. "IconRing", size = 18,
                                r = cr, g = cg, b = cb, quest = true, title = q.title,
                                lines = m.lines, questIDs = ids, objKeys = keys,
                            }
                        end
                    end
                end
            end
        end
    end
end

-- 2026-11-29 (user: "my blizzard map shows all statues on the map and the
-- order"): numbered spots for a quest in the log (QuestData.DungeonQuestMarks,
-- by instance): Secret of the Circle's six statues, numbered in the order
-- they're lit. `map`: the game map of the level, 0-1 on it.
local function questMarks(pts, engine, place, maps)
    local QD = AzerothAtlas.QuestData or {}
    local defs = engine.DungeonInstance and QD.DungeonQuestMarks and QD.DungeonQuestMarks[engine.DungeonInstance]
    local Quest = AzerothAtlas.Modules.Quest
    local State, Pins = Quest and Quest.State, Quest and Quest.Pins
    if type(defs) ~= "table" or not State or not State.GetQuest then return end
    -- 2026-11-29: a setting (Dungeon maps, settings window).
    if Quest.Core and Quest.Core.Opt and Quest.Core:Opt("DungeonQuestMarks") == false then return end
    local onLevel = {}
    for i = 1, 4 do
        if maps[i] then onLevel[maps[i]] = true end
    end
    for _, set in ipairs(defs) do
        local q = State:GetQuest(set.quest)
        if q and onLevel[set.map] then
            local cr, cg, cb = 1, 0.82, 0
            if Pins and Pins.QuestColor then cr, cg, cb = Pins:QuestColor(set.quest) end
            for i, m in ipairs(set.marks) do
                local wx, wy = place(m[1], m[2])
                local lines = {}
                if m[3] then lines[1] = "|cffffd100" .. i .. ":|r the " .. m[3] .. " statue" end
                if set.text then lines[#lines + 1] = "|cffa0a0a0" .. set.text .. "|r" end
                pts[#pts + 1] = {
                    x = wx, y = wy, kind = "questmark", tex = GFX .. "IconRing", size = 20,
                    r = cr, g = cg, b = cb, quest = true, label = tostring(i),
                    title = (set.title or q.title or "?") .. " " .. i, lines = lines,
                    questIDs = { [set.quest] = true },
                }
            end
        end
    end
end

-- FDJ's data for a classic dungeon level drawn from the game's own map:
-- the entry and level index whose floor names that uiMapID.
local setPinArt   -- defined above UpdateDungeonPins

local function collect(engine)
    local pts = {}
    local mapId = engine:GetViewMapId()
    local level = engine:GetViewFloorIndex()
    local winfo = mapId and engine.MapWorldInfo[mapId]
    if not winfo or engine.HideDungeonArt then return pts end
    local _, zx, zy, zw, zh = engine:GetWorldZoneInfo(engine.DUNGEON_CONT, mapId)
    if not zx then return pts end
    local function place(x, y)
        return zx + x * zw, zy + y * zh
    end

    local spec = winfo.CustomArt
    local data, floor, fdjName
    if spec and spec.fdjName and spec.fdjFloor then
        local t = fdj()
        data, floor, fdjName = t and t.DUNGEON_MAPS and t.DUNGEON_MAPS[spec.fdjName], spec.fdjFloor, spec.fdjName
    elseif not spec and not winfo.Blank then
        -- FDJ's spots are on the game's own map art only.
        data, floor, fdjName = MinimapEngine:GetFDJForClientMap(mapId)
    end
    if type(data) ~= "table" then data = {} end
    floor = floor or 0

    -- Leatrix's pins: on any drawing of the game's own map of the level
    -- (C_Map art, the game's map tiles FDJ points at, Leatrix's art) -
    -- not on FDJ's own picture of a level (spec.path), whose spots differ.
    -- 2026-11-17: FDJ's Razorfen Downs is the game's tiles, and FDJ's list
    -- there lacks Plaguemaw (the quilboar at the bonfire) - Leatrix has him.
    local all = AzerothAtlas.LeatrixDungeonPins
    local lkey = all and ((all[mapId] and mapId) or (spec and spec.clientMap and all[spec.clientMap] and spec.clientMap)
        or (winfo.PosMap and all[winfo.PosMap] and winfo.PosMap))
    local lrows = not (spec and spec.path) and lkey and all[lkey]

    -- Bosses: { x, y, name, names, level, displayID, rare, fdjBoss }.
    local blist = {}
    if lrows then
        for _, r in ipairs(lrows) do
            if r[1] == "boss" then
                local name, names = bossNames(r[5])
                blist[#blist + 1] = {
                    x = r[2], y = r[3], name = name, names = names, level = r[6], displayID = r[7], npcID = r[4],
                    rare = (r[8] == 2 or r[8] == 4) or nil, skullLevel = (r[8] == 3) or nil,
                }
            end
        end
    else
        local extras = fdjName and DUNGEON_RARES[fdjName]
        local rares = extras and extras.rares or {}
        local have = {}
        local moved = extras and extras.moved or {}
        local split = extras and extras.split or {}
        local byName = {}
        for _, b in ipairs(type(data.bosses) == "table" and data.bosses or {}) do
            byName[b.name] = b
            if (b.floor or 1) == floor and type(b.x) == "number" and type(b.y) == "number" and not split[b.name] then
                local name, names = bossNames(b.name)
                have[name] = true
                local at = moved[name] or b
                blist[#blist + 1] = { x = at.x, y = at.y, name = name, names = names, fdjBoss = b, npcID = b.npcID or journalNpcID(name),
                    rare = rares[name] or nil }
            end
        end
        for _, e in ipairs(extras and extras.extra or {}) do
            if e.floor == floor and not have[e.name] then
                blist[#blist + 1] = { x = e.x, y = e.y, name = e.name, names = { e.name }, npcID = e.npcID or journalNpcID(e.name),
                    rare = rares[e.name] or nil, note = e.note, starts = e.starts, item = e.item,
                    displayID = e.displayID, fdjBoss = e.of and byName[e.of] or nil }
            end
        end
    end

    local needs = questNeeds(blist, engine.DungeonInstance)
    for _, b in ipairs(blist) do
        local wx, wy = place(b.x, b.y)
        local need, needIDs, needKeys = needsFor(needs, b)
        -- 2026-11-20: a mob whose drop starts a quest you can still take.
        local bs = BOSS_STARTS[b.name]
        if bs and not b.starts then b.starts, b.item, b.note = bs.starts, bs.item, b.note or bs.note end
        local starts = b.starts and startsFor(b.starts, b.item)
        if starts then
            local all = {}
            for _, l in ipairs(need or {}) do all[#all + 1] = l end
            for _, l in ipairs(starts) do all[#all + 1] = l end
            need = all
        end
        local size = need and QUEST_SIZE or BOSS_SIZE
        local lines = need
        if b.note then
            lines = {}
            for _, l in ipairs(need or {}) do lines[#lines + 1] = l end
            lines[#lines + 1] = "|cffa0a0a0" .. b.note .. "|r"
        end
        local bossPt = {
            x = wx, y = wy, kind = "boss", iconSpec = SPEC.boss, size = size,
            r = 1, g = need and 0.82 or 1, b = need and 0 or 1,
            title = b.name, names = b.names, lines = lines, quest = need and true or nil,
            boss = b.fdjBoss or { name = b.name }, fdjName = fdjName, displayID = b.displayID,
            level = b.level, rare = b.rare, skullLevel = b.skullLevel, questIDs = needIDs, objKeys = needKeys,
        }
        pts[#pts + 1] = bossPt
        -- 2026-11-28 (user: "we also want to gray out downed bosses on our
        -- map"): killed this run (Quest/DungeonRun.lua) - grey, faded, ticked.
        local Run = AzerothAtlas.Modules.Quest.DungeonRun
        local downAt = Run and Run.BossDownByNames and Run:BossDownByNames(engine.DungeonInstance, b.names, b.name)
        if downAt then
            bossPt.down, bossPt.desat, bossPt.alpha = downAt, true, DOWN_ALPHA
            pts[#pts + 1] = {
                x = wx, y = wy, kind = "tick", iconSpec = SPEC.tick, size = size * 0.55,
                ox = size * 0.32, oy = size * 0.32, nomouse = true, levelUp = 3, anchor = bossPt,
            }
        end
        bossPt.inst = engine.DungeonInstance
        -- Gold dragon round a boss, silver round a rare, over the portrait
        -- (the frame's hole shows it), letting the mouse through to it.
        -- The dragon and the quest ring go wherever the boss is drawn
        -- (anchor: sized and moved with it).
        local dg = dragonFor(b.rare and "rare" or "boss")
        if dg then
            local s = size / DRAGON_PORTRAIT
            bossPt.dragon = true
            pts[#pts + 1] = {
                x = wx, y = wy, kind = "dragon", iconSpec = dg.spec,
                w = dg.w * s, h = dg.h * s, ox = dg.ox * s, oy = dg.oy * s,
                nomouse = true, levelUp = need and 2 or 1, anchor = bossPt,
                desat = downAt and true or nil, alpha = downAt and DOWN_ALPHA or nil,
            }
        end
        if need then
            pts[#pts + 1] = {
                x = wx, y = wy, kind = "ring", iconSpec = SPEC.ring, size = size + RING_EXTRA,
                r = 1, g = 0.82, b = 0, nomouse = true, quest = true, anchor = bossPt,
            }
        end
    end

    -- Level arrows (the arrow points up for the level above).
    if lrows then
        for _, r in ipairs(lrows) do
            if r[1] == "level" and type(r[4]) == "number" then
                local wx, wy = place(r[2], r[3])
                local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(r[4])
                pts[#pts + 1] = {
                    x = wx, y = wy, kind = "level", iconSpec = SPEC.level, size = LEVEL_SIZE,
                    rot = r[5] and 0 or math.pi, r = 1, g = 1, b = 1,
                    title = (info and info.name) or (r[5] and "Way up" or "Way down"),
                    lines = { "Click to look at that level" }, toMap = r[4],
                }
            end
        end
    else
        for _, tr in ipairs(type(data.transitions) == "table" and data.transitions or {}) do
            if (tr.floor or 1) == floor and type(tr.x) == "number" and type(tr.y) == "number" and tr.to then
                local wx, wy = place(tr.x, tr.y)
                local label = tr.label or tr.tip
                local c = tr.color
                pts[#pts + 1] = {
                    x = wx, y = wy, kind = "level", iconSpec = SPEC.level, size = LEVEL_SIZE,
                    rot = (tr.to < floor) and 0 or math.pi,
                    r = c and c[1] or 1, g = c and c[2] or 1, b = c and c[3] or 1,
                    title = label or ((tr.to > floor) and "Way down" or "Way up"),
                    lines = { "Click to look at that level" }, to = tr.to,
                    toMap = type(data.floors) == "table" and type(data.floors[tr.to]) == "table"
                        and data.floors[tr.to].uiMapID or nil,
                }
            end
        end
    end

    -- Entrance(s): the game's Dungeon / Raid pin, as Leatrix draws it.
    if lrows then
        local moved, n = ENTRANCE_MOVED[lkey] or {}, 0
        for _, r in ipairs(lrows) do
            if r[1] == "entrance" then
                n = n + 1
                local at = moved[n]
                local wx, wy = place(at and at[1] or r[2], at and at[2] or r[3])
                local raid = r[4] == "raid"
                pts[#pts + 1] = {
                    x = wx, y = wy, kind = "entrance", iconSpec = raid and SPEC.raid or SPEC.entrance,
                    size = ENTRANCE_SIZE, r = 1, g = 1, b = 1, title = raid and "Raid entrance" or "Entrance",
                }
            end
        end
    else
        local e = data.entrance
        if type(e) == "table" and (e.floor or 1) == floor and type(e.x) == "number" then
            local at = fdjName and ENTRANCE_MOVED[fdjName] and ENTRANCE_MOVED[fdjName][1]
            local wx, wy = place(at and at[1] or e.x, at and at[2] or e.y)
            pts[#pts + 1] = {
                x = wx, y = wy, kind = "entrance", iconSpec = SPEC.entrance, size = ENTRANCE_SIZE,
                r = 1, g = 1, b = 1, title = "Entrance",
            }
        end
    end

    -- Quest givers and turn-ins inside.
    questSpots(pts, fdjName, floor, place, engine, level, zw)

    -- 2026-11-19: rooms a quest's objective is found in, shaded.
    if engine.GetQuestRoomPins then
        for _, p in ipairs(engine:GetQuestRoomPins(level, place, zw)) do pts[#pts + 1] = p end
    end

    -- 2026-11-22: areas of a dungeon with no rooms in our data.
    objectiveAreas(pts, engine, place, zw, zh, { mapId, lkey, spec and spec.clientMap, winfo.PosMap },
        fdjName and floor or nil)
    questMarks(pts, engine, place, { mapId, lkey, spec and spec.clientMap, winfo.PosMap })

    -- The quest (or one objective of it) hovered in the Quest Journal: its
    -- pins stand out over a glow, the rest fade - only when it has
    -- something on this level.
    local fq, fo = focusQuest()
    if fq then
        local hit = false
        for _, p in ipairs(pts) do
            if isFocused(p, fq, fo) then hit = true break end
        end
        if hit then
            for i = 1, #pts do
                local p = pts[i]
                if isFocused(p, fq, fo) then
                    p.focus = true
                    if not p.under and not p.anchor and not p.worldSize then
                        pts[#pts + 1] = {
                            x = p.x, y = p.y, kind = "focusglow", tex = GFX .. "IconCircleFade",
                            size = (p.size or 24) * FOCUS_GLOW, r = 1, g = 0.9, b = 0.45,
                            under = true, anchor = p, pulse = true,
                        }
                    end
                elseif not p.anchor and not NEVER_DIM[p.kind] then
                    p.dim = true
                end
            end
        end
    end

    -- You and your group, by the room the game names (DungeonRooms.lua).
    if engine.GetRoomPins then
        local you
        for _, p in ipairs(engine:GetRoomPins(level, place, zw)) do
            pts[#pts + 1] = p
            if p.kind == "you" then you = p end
        end
        -- No room named: near the last boss or quest mob you saw.
        if not you then you = nearPins(pts, engine, blist, place, zw) end
        -- Center on: bring a newly entered room into the middle.
        local room = you and you.title
        if room and room ~= engine.RoomCentered and engine:IsViewingPlayerFloor() then
            local win = AzerothAtlas.Modules.Map.MinimapWindow
            local ZoomController = AzerothAtlas.Modules.Map.ZoomController
            if ZoomController and not (win and win:DB().profile.AutoFollow == false) then
                ZoomController:Move(you.x, you.y, nil, 10)
            end
        end
        engine.RoomCentered = room
    end
    return pts
end

local function PinOnEnter(frm)
    local pt = frm.pin
    if not pt then return end
    GameTooltip:SetOwner(frm, "ANCHOR_CURSOR")
    GameTooltip:SetText(pt.title or "?", 1, 0.82, 0)
    if pt.kind == "boss" then
        if pt.rare then
            GameTooltip:AddLine("Rare", 0.7, 0.8, 1)
        else
            GameTooltip:AddLine("Boss", 1, 0.5, 0.25)
        end
        if pt.level then
            if pt.skullLevel or pt.level >= (UnitLevel("player") or 1) + 10 then
                GameTooltip:AddLine("Level ??", 1, 0.1, 0.1)
            else
                local c = GetCreatureDifficultyColor and GetCreatureDifficultyColor(pt.level)
                GameTooltip:AddLine("Level " .. pt.level, c and c.r or 1, c and c.g or 1, c and c.b or 1)
            end
        end
    end
    if pt.kind == "you" and not pt.near then
        GameTooltip:AddLine("The game names the room you're in, not the spot.", 0.9, 0.9, 0.9, true)
    end
    -- 2026-11-28: its loot - or, killed this run, what dropped and who won it.
    if pt.kind == "boss" then
        local DJ = AzerothAtlas.Modules.Quest.DungeonJournal
        if DJ and DJ.AddBossTooltip then
            pcall(DJ.AddBossTooltip, DJ, GameTooltip, { inst = pt.inst, fdj = pt.fdjName, names = pt.names, name = pt.title })
        end
    end
    for _, line in ipairs(pt.lines or {}) do
        if pt.plain then
            GameTooltip:AddLine(line, 1, 1, 1, true)
        else
            GameTooltip:AddLine(line, pt.quest and 1 or 0.9, pt.quest and 0.82 or 0.9, pt.quest and 0 or 0.9, true)
        end
    end
    GameTooltip:Show()
end

local function PinOnLeave()
    GameTooltip:Hide()
end

local function PinOnMouseUp(frm, button)
    local pt = frm.pin
    if button == "LeftButton" and pt and (pt.to or pt.toMap) then
        -- A game map level: find it by map id (the game's level order
        -- may differ from FDJ's). FDJ art levels: same numbering.
        local engine = MinimapEngine
        local floors = engine.DungeonFloors
        if not floors then return end
        if pt.toMap then
            for i, f in ipairs(floors) do
                if f.mapId == pt.toMap then engine:SetViewFloor(i) return end
            end
            return
        end
        if floors[pt.to] then engine:SetViewFloor(pt.to) end
    end
end

---------------------------------------------------------------------------------------
-- Pin art
---------------------------------------------------------------------------------------

-- Round portraits: a mask texture on the pin, the way Leatrix rounds
-- its own (Texture:SetMask, used before, can leave the texture blank).
local function roundMask(frm, on)
    if not frm.CreateMaskTexture then return end
    if on then
        if not frm.portraitMask then
            local m = frm:CreateMaskTexture()
            m:SetTexture(PORTRAIT_MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
            m:SetAllPoints(frm.texture)
            frm.portraitMask = m
        end
        if not frm.maskOn then
            frm.texture:AddMaskTexture(frm.portraitMask)
            frm.maskOn = true
        end
    elseif frm.maskOn then
        frm.texture:RemoveMaskTexture(frm.portraitMask)
        frm.maskOn = nil
    end
end

-- Lets go of a boss portrait on this frame.
local function releasePortrait(frm)
    roundMask(frm, false)
    frm.portraitFor, frm.portraitShown, frm.portraitSrc, frm.pinSpec = nil, nil, nil, nil
end

-- The pin's picture: a boss's portrait when one can be drawn, else its
-- icon. True when a portrait is shown.
function setPinArt(frm, pt, now)   -- the local declared above collect
    if pt.kind == "boss" then
        if pt.displayID then
            -- A display ID (Leatrix's, or a hand-added pin's): the baked
            -- picture where there is one, else the game draws the portrait.
            local key = "d" .. pt.displayID
            if frm.portraitFor ~= key then
                if frm.portraitFor then releasePortrait(frm) end
                frm.texture.azaAtlas, frm.texture.azaTC = nil, nil
                frm.texture:SetTexCoord(0, 1, 0, 1)
                local ok = bakedPortrait(frm.texture, pt.displayID)
                if not ok and SetPortraitTextureFromCreatureDisplayID then
                    ok = pcall(SetPortraitTextureFromCreatureDisplayID, frm.texture, pt.displayID)
                end
                frm.portraitFor, frm.portraitShown, frm.portraitSrc, frm.pinSpec = key, ok, "display", nil
                roundMask(frm, ok)
            end
            if frm.portraitShown then return true end
        else
            if pt.fdjName and fdj() then
                local key = pt.fdjName .. "\0" .. tostring(pt.title)
                if frm.portraitFor ~= key or (not frm.portraitShown and now >= (frm.portraitRetry or 0)) then
                    if frm.portraitFor and frm.portraitFor ~= key then releasePortrait(frm) end
                    frm.texture.azaAtlas, frm.texture.azaTC = nil, nil
                    -- The journal record's portrait, else the map row's.
                    local rec = journalBoss(pt.fdjName, pt.names)
                    local shown = snapshotPortrait(frm.texture, rec)
                    if not shown and pt.boss then shown = snapshotPortrait(frm.texture, pt.boss) end
                    frm.portraitFor, frm.portraitSrc, frm.pinSpec = key, "fdj", nil
                    frm.portraitShown = shown == true
                    frm.portraitRetry = now + PORTRAIT_RETRY
                    roundMask(frm, frm.portraitShown)
                end
                if frm.portraitShown then return true end
            end
        end
    elseif frm.portraitFor then
        releasePortrait(frm)
    end
    local spec = specFor(pt)
    if frm.pinSpec ~= spec then
        AzerothAtlas.UI.StyleOptions:ApplyIconSpec(frm.texture, spec)
        frm.pinSpec = spec
    end
    return false
end

-- 2026-11-22 (user, Zul'Farrak next to Leatrix Maps: "several things stack
-- up"). Pins drawn on top of each other - Ruuzlu on Chief Ukorz, Gahz'rilla
-- on Hydromancer Velratha, a quest giver on a loot spot - are spread side
-- by side round their shared spot, the way Leatrix lays them out, in rows
-- of up to SPREAD_ROW. Worked out in screen pixels, so it follows the zoom
-- and the size sliders: pins that stop overlapping when you zoom in go
-- back to their own spots. A pin's dragon and ring move with it (anchor).
-- You and your group are never moved - they show where people are.
local SPREAD_OVERLAP = 0.8     -- closer than this share of their sizes = stacked
local SPREAD_GAP = 3           -- pixels between spread pins
local SPREAD_ROW = 4
local SPREAD_FIXED = { you = true, member = true }
local DRAGON_REACH = 1.3       -- a boss's dragon makes it this much wider

-- Size multiplier for a pin: the boss slider for a boss and its dragon /
-- ring, the icon slider for the rest, bigger while its quest is hovered
-- in the journal; room shading keeps its size.
local function pinScale(engine, pt)
    local root = pt.anchor or pt
    if root.worldSize then return 1 end
    local s = (root.kind == "boss") and (engine.DungeonBossScale or 1) or (engine.DungeonIconScale or 1)
    if root.focus then s = s * FOCUS_SCALE end
    return s
end

-- pin -> { dx, dy } world offset for each pin that has to move, or {}.
local function spreadPins(engine, pts)
    local sc = engine.ScaleDraw or 1
    local list = {}
    for i, pt in ipairs(pts) do
        if not pt.anchor and not pt.worldSize and not pt.under and not pt.nomouse
            and pt.size and not SPREAD_FIXED[pt.kind] then
            local s = pt.size * pinScale(engine, pt)
            list[#list + 1] = { pt = pt, i = i, sx = pt.x * sc, sy = pt.y * sc, s = s,
                foot = pt.dragon and s * DRAGON_REACH or s }
        end
    end
    local parent = {}
    for a = 1, #list do parent[a] = a end
    local function find(a)
        while parent[a] ~= a do
            parent[a] = parent[parent[a]]
            a = parent[a]
        end
        return a
    end
    for a = 1, #list do
        local A = list[a]
        for b = a + 1, #list do
            local B = list[b]
            local lim = (A.s + B.s) * 0.5 * SPREAD_OVERLAP
            local dx, dy = A.sx - B.sx, A.sy - B.sy
            if dx * dx + dy * dy < lim * lim then
                local ra, rb = find(a), find(b)
                if ra ~= rb then parent[rb] = ra end
            end
        end
    end
    local groups = {}
    for a = 1, #list do
        local r = find(a)
        groups[r] = groups[r] or {}
        local g = groups[r]
        g[#g + 1] = list[a]
    end
    local off = {}
    for _, g in pairs(groups) do
        local n = #g
        if n > 1 then
            -- Left to right as they stand, so each keeps its side.
            table.sort(g, function(p, q)
                if p.sx ~= q.sx then return p.sx < q.sx end
                return p.i < q.i
            end)
            local cx, cy, step = 0, 0, 0
            for _, m in ipairs(g) do
                cx, cy = cx + m.sx, cy + m.sy
                step = math.max(step, m.foot)
            end
            cx, cy = cx / n, cy / n
            step = step + SPREAD_GAP
            local perRow = math.min(n, SPREAD_ROW)
            local rows = math.ceil(n / perRow)
            for k, m in ipairs(g) do
                local row, col = math.floor((k - 1) / perRow), (k - 1) % perRow
                local inRow = math.min(perRow, n - row * perRow)
                local x = cx + (col - (inRow - 1) / 2) * step
                local y = cy + (row - (rows - 1) / 2) * step
                off[m.pt] = { (x - m.sx) / sc, (y - m.sy) / sc }
            end
        end
    end
    return off
end

function MinimapEngine:UpdateDungeonPins()
    local frms = self.DungeonPinFrms
    if not self.Frm or self.Cont ~= self.DUNGEON_CONT then
        if frms then
            for _, f in ipairs(frms) do f:Hide() end
        end
        self.DungeonPinPts = nil
        return
    end
    frms = frms or {}
    self.DungeonPinFrms = frms

    local now = GetTime()
    local viewMap = self:GetViewMapId()
    -- Collected again at once when the journal's hovered quest changes.
    local fq, fo = focusQuest()
    local focus = fq and (fq .. "/" .. (fo or "")) or nil
    if not self.DungeonPinAt or now >= self.DungeonPinAt or self.DungeonPinMap ~= viewMap
        or self.DungeonPinFocus ~= focus then
        self.DungeonPinAt, self.DungeonPinMap, self.DungeonPinFocus = now + COLLECT_INTERVAL, viewMap, focus
        local ok, res = pcall(collect, self)
        if ok then
            self.DungeonPinPts = res
        else
            self.DungeonPinPts = {}
            if self.DungeonPinError ~= res then
                self.DungeonPinError = res
                AzerothAtlas.Core.Logger:Get("Map"):error("dungeon map pins: %s", tostring(res))
            end
        end
    end
    local pts = self.DungeonPinPts or {}

    for n = #frms + 1, #pts do
        local frm = self:CreateMiniFrame()
        frm:EnableMouse(true)
        frm:SetScript("OnEnter", PinOnEnter)
        frm:SetScript("OnLeave", PinOnLeave)
        frm:SetScript("OnMouseUp", PinOnMouseUp)
        frms[n] = frm
    end

    -- Same tier as the Service layer: over the level art, under the
    -- player dots and the player marker.
    local level = (self.Frm:GetFrameLevel() or 1) + (self.SERVICE_LEVEL_OFFSET or 6)
    -- Spread stacked pins; worked out again only when the pins, the zoom
    -- or a size slider changes.
    local sc = self.ScaleDraw or 1
    local bs, is = self.DungeonBossScale or 1, self.DungeonIconScale or 1
    if self.SpreadFor ~= pts or self.SpreadSc ~= sc or self.SpreadBs ~= bs or self.SpreadIs ~= is then
        local okSpread, res = pcall(spreadPins, self, pts)
        self.SpreadOff = okSpread and res or {}
        self.SpreadFor, self.SpreadSc, self.SpreadBs, self.SpreadIs = pts, sc, bs, is
    end
    local spread = self.SpreadOff or {}
    for i, pt in ipairs(pts) do
        local frm = frms[i]
        local okArt, portrait = pcall(setPinArt, frm, pt, now)
        if not okArt then
            if self.DungeonPinError ~= portrait then
                self.DungeonPinError = portrait
                AzerothAtlas.Core.Logger:Get("Map"):error("dungeon pin art: %s", tostring(portrait))
            end
            portrait = false
        end
        frm.pin = pt
        -- 2026-11-29: a number on the pin (the statues' order).
        if pt.label then
            if not frm.label then
                frm.label = frm:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
                frm.label:SetPoint("CENTER", frm, "CENTER", 0, 0)
            end
            frm.label:SetText(pt.label)
            frm.label:Show()
        elseif frm.label then
            frm.label:Hide()
        end
        local mul = pinScale(self, pt)
        local size = pt.size and pt.size * mul
        if pt.worldSize then size = math.max(pt.minSize or 16, pt.worldSize * sc) end
        -- 2026-11-19: a pin of its own shape (the boss dragons), placed
        -- off its point by ox / oy screen pixels.
        local w, h = pt.w and pt.w * mul or size, pt.h and pt.h * mul or size
        -- 2026-11-22: an area drawn as an ellipse (DungeonObjectiveAreas).
        if pt.worldW then
            w = math.max(pt.minSize or 16, pt.worldW * sc)
            h = math.max(pt.minSize or 16, pt.worldH * sc)
        end
        local px, py = pt.x, pt.y
        if pt.ox then
            px, py = px + pt.ox * mul / sc, py + pt.oy * mul / sc
        end
        local moved = spread[pt.anchor or pt]
        if moved then px, py = px + moved[1], py + moved[2] end
        if self:ClipFrameW(frm, px, py, w, h, pt.rot) then
            -- The room glow sits under the pins and lets clicks through
            -- (it can cover much of the map); people sit over them.
            local up = pt.levelUp or (pt.under and -1)
                or ((pt.kind == "you" or pt.kind == "member" or pt.kind == "ring") and 2)
                or (pt.quest and 1) or 0
            frm:SetFrameLevel(level + up)
            frm:EnableMouse(not (pt.under or pt.nomouse))
            -- The journal's hovered quest: its glow and areas pulse, the
            -- other pins fade back.
            local root = pt.anchor or pt
            local alpha = pt.alpha or 1
            if pt.pulse or (pt.focus and pt.under) then
                alpha = alpha * (0.55 + 0.45 * math.sin(now * PULSE_SPEED))
            elseif root.dim then
                alpha = alpha * FOCUS_DIM
            end
            frm:SetAlpha(alpha)
            frm.texture:SetDesaturated(pt.desat and true or false)
            if portrait then
                frm.texture:SetVertexColor(1, 1, 1, 1)
            else
                frm.texture:SetVertexColor(pt.r or 1, pt.g or 1, pt.b or 1, 1)
            end
        end
    end
    for n = #pts + 1, #frms do
        frms[n]:Hide()
    end
end
