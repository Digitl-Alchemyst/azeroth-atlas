"""Builds Quest/Data/DungeonLootData.lua from Forever Dungeon Journal's data files (2026-11-28).

    python Tools/one_off_imports/import_fdj_loot.py                  the saved copy (addon_sources.py)
    python Tools/one_off_imports/import_fdj_loot.py --installed      the game folder's
    python Tools/one_off_imports/import_fdj_loot.py "<AddOns>/ForeverDungeonJournal"

Made from FDJ 3.0.5 (2026-12-10: loot on Fineous Darkvire, Warder
Stilgiss, Cookie and Phalanx, Shaper's Terrace's trash drops confirmed,
quest warnings, The Key to Scholomance, the "Ravasaur Hunters" fight name).
FDJ 3.0.1 (2026-12-03) added one boss to 3.0.0: Black
Guard Swordsmith, Stratholme (optional, summoned from the Blacksmithing
Plans by Baroness Anastari's ziggurat). Checked against Wowhead Forever: the
same four drops lead its loot (Black Guard Skullcap 34%, Swordsmith Mitts
32%, Plague Defiled Buckler 32%, Armorsmithing Volume III 20% of 2,706
kills), and it has no abilities of its own (only Dazed, which every melee
mob has), so the journal lists none. Level 61-62 (FDJ and Wowhead).

For the Dungeon Journal (Quest/DungeonJournal.lua) and the run recorder
(Quest/DungeonRun.lua): each boss's loot, the quests FDJ lists for each
dungeon or wing, its "required to unlock" quest chains, encounter ids and
boss levels. All of it is the game's own public data (2026-11-28, user: "the
boss loot is public data we dont need permission to publish it"), free to
ship - and to fill out from Dungeon Questie or Wowhead too.

FDJ's Data/*.lua files are run in a bare Lua 5.1 (lupa) with no Python
objects reachable from Lua (register_eval / register_builtins off) and every
missing global a do-nothing stub - only its own data tables come out. UI,
most of Systems and Core/Journal.lua are not loaded (the three Systems files
that build quest chain pages are).
"""
import pathlib, sys
import addon_sources  # noqa: E402  the saved copies; --installed reads the game folder's
from lupa.lua51 import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "Quest" / "Data" / "DungeonLootData.lua"
CHAIN_SYSTEMS = ("Systems/Tier05Chain.lua", "Systems/OnyxiaAttunement.lua", "Systems/PvPQuests.lua")

SANDBOX = """
STUB = setmetatable({}, { __call = function() return STUB end, __index = function() return STUB end,
                          __newindex = function() end })
setmetatable(_G, { __index = function() return STUB end })
NS = {}
ForeverDungeonJournal_NS = NS
"""

# Facts Forever Dungeon Journal doesn't carry, filled out by hand from Wowhead
# Forever and guides, by boss npc id: `note` (shown under the boss's
# description) and `abilities` ({spell id, name, what it does}) for a boss
# the mob data (DungeonMobData.lua, vMaNGOS) has none for. Runs in the sandbox.
FILL = r"""
FILL = {
  -- Black Guard Swordsmith, Stratholme (Service Gate), FDJ 3.0.1. 2026-12-03:
  -- Wowhead Forever npc=11121 (level 61-62 elite; its Abilities tab lists
  -- only Dazed, four times: spells 1604, 5101, 13496, 15571, all physical,
  -- 1604 = run speed -50% for 4 sec and dismount) and the user's guide notes
  -- ("He doesn't have any mechanics", summoned from the Blacksmithing Plans
  -- right of Baroness Anastari; the Armorsmithing half for Blacksmiths).
  [11121] = {
    note = "Summoned when you touch the Blacksmithing Plans on the ground to the right of the stairs up to "
      .. "Baroness Anastari's ziggurat. No mechanics: a plain melee fight. For Blacksmiths: Bottom Half of "
      .. "Advanced Armorsmithing: Volume III (with the top half, for Plans: Enchanted Thorium Helm); "
      .. "Insignia of the Black Guard only for the Master Swordsmith quest Corruption.",
    abilities = {
      { 1604, "Dazed", "A hit from behind can daze you: 50% slower for 4 sec, and off your mount. "
        .. "Any melee mob does this; it's all Wowhead lists for him (four versions of it)." },
    },
  },
}
"""

# 2026-12-10 (user: "give the key to scholo and any other atunment their own
# section like ony attunment"): our own chain pages for the keys and
# attunements FDJ lists among a dungeon's quests, beside its Onyxia
# Attunement page. Each takes FDJ's own record of its last quest (by id, from
# any dungeon page; the steps before it are FDJ's prerequisite chain, as on
# the Onyxia page). `parent` is what it opens (the menu says "- for
# <parent>"); `dungeons`, the journal pages that link to it. Runs in the
# sandbox, after FDJ's files.
ATTUNEMENTS = r"""
ATTUNEMENTS = {
  { name = "Key to Scholomance", parent = "Scholomance", dungeons = { "Scholomance" }, level = "55+",
    location = "Western Plaguelands",
    description = "The Skeleton Key opens Scholomance's gate. You don't need it to get in: the gate is "
      .. "usually open, and you can die nearby and come back to life inside.",
    quests = { 5505, 5511 } },
  { name = "Seal of Ascension", parent = "Upper Blackrock Spire",
    dungeons = { "Upper Blackrock Spire", "Lower Blackrock Spire" }, level = "57+",
    location = "Lower Blackrock Spire; the Wyrmbog, Dustwallow Marsh",
    description = "The Seal of Ascension opens the door to Upper Blackrock Spire. Vaelan, inside Lower "
      .. "Blackrock Spire, sends you for the three generals' gemstones, then to Emberstrife in the Wyrmbog "
      .. "to forge it.",
    quests = { 4743 } },
  { name = "Shadowforge Key", parent = "Blackrock Depths", dungeons = { "Blackrock Depths" }, level = "48+",
    location = "Blackrock Mountain",
    description = "The Shadowforge Key opens shortcuts inside Blackrock Depths. Speak to Franclorn "
      .. "Forgewright's ghost while dead, then take Ironfel from Fineous Darkvire to his monument.",
    quests = { 3802 } },
  { name = "Molten Core Attunement", parent = "Molten Core", dungeons = { "Blackrock Depths" }, level = "55+",
    location = "Blackrock Mountain",
    description = "Lets Lothos Riftwaker teleport you to Molten Core. The Core Fragment lies beside the "
      .. "Molten Core portal deep inside Blackrock Depths.",
    quests = { 7848 } },
  { name = "Krol'dok Compound Key", parent = "Krol'dok Stronghold", dungeons = { "Krol'dok Stronghold" },
    level = "38+", location = "Riverglades",
    description = "The Krol'dok Compound Key opens a shortcut to the last boss. Keep any Krol'dok Moulding "
      .. "you loot: it starts the quest before Key Ingredients.",
    quests = { 94981, 94974 } },
}
local records = {}
for _, d in pairs(NS.DB or {}) do
  if type(d) == "table" and not d.questChainPage then
    for _, qu in ipairs(d.quests or {}) do
      if type(qu) == "table" and tonumber(qu.id) and not records[tonumber(qu.id)] then records[tonumber(qu.id)] = qu end
    end
  end
end
MISSING = {}
for _, a in ipairs(ATTUNEMENTS) do
  local qs = {}
  for _, id in ipairs(a.quests) do
    if records[id] then qs[#qs + 1] = records[id] else MISSING[#MISSING + 1] = a.name .. ": " .. id end
  end
  NS.DB[a.name] = { questChainPage = true, parentDungeon = a.parent, linkedFrom = a.dungeons, level = a.level,
    location = a.location, description = a.description, quests = qs }
end
"""

# Writes the tables we keep as Lua source. Runs inside the sandbox.
SERIALIZE = r"""
local out = {}
local function w(s) out[#out + 1] = s end
local function q(s) return string.format("%q", tostring(s)) end
local function sortedKeys(t)
  local k = {} for key in pairs(t) do k[#k + 1] = key end
  table.sort(k, function(a, b) return tostring(a) < tostring(b) end) return k
end
local function itemList(list)
  local parts = {}
  for _, it in ipairs(list or {}) do
    if type(it) == "table" and tonumber(it[1]) and tonumber(it[1]) > 0 then
      parts[#parts + 1] = string.format("{%d,%d,%s,%s}", tonumber(it[1]), tonumber(it[4]) or 1,
        q(it[3] or ""), q(it[2] or ""))
    end
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

-- 2026-11-28: a quest with what the journal's Quests tab shows: objective,
-- where it's turned in, notes, rewards (items: {id, quality, "name"}), XP.
local function str(v) return type(v) == "string" and v ~= "" end
function questLine(qu)
  if type(qu) ~= "table" or not tonumber(qu.id) then return nil end
  local f = { "id = " .. tonumber(qu.id) }
  if str(qu.name) then f[#f + 1] = "name = " .. q(qu.name) end
  if type(qu.faction) == "string" and qu.faction ~= "Both" then f[#f + 1] = "faction = " .. q(qu.faction) end
  if tonumber(qu.requires) then f[#f + 1] = "requires = " .. tonumber(qu.requires) end
  if tonumber(qu.level) then f[#f + 1] = "level = " .. tonumber(qu.level) end
  for _, k in ipairs({ "pickup", "turnin", "objective", "note", "warning", "rewardSummary", "classOnly" }) do
    if str(qu[k]) then f[#f + 1] = k .. " = " .. q(qu[k]) end
  end
  if tonumber(qu.liveXPFallback) then f[#f + 1] = "xp = " .. tonumber(qu.liveXPFallback) end
  if qu.rewardChoice then f[#f + 1] = "rewardChoice = true" end
  if qu.startsInDungeon then f[#f + 1] = "startsInDungeon = true" end
  if qu.noPickUp then f[#f + 1] = "noPickUp = true" end
  if type(qu.rewardItems) == "table" and #qu.rewardItems > 0 then
    local r = {}
    for _, it in ipairs(qu.rewardItems) do
      if type(it) == "table" and tonumber(it[1]) then
        r[#r + 1] = string.format("{%d,%d,%s}", tonumber(it[1]), tonumber(it[3]) or 1, q(it[2] or ""))
      end
    end
    if #r > 0 then f[#f + 1] = "rewards = {" .. table.concat(r, ",") .. "}" end
  end
  return "{ " .. table.concat(f, ", ") .. " }"
end

w("Dungeons = {")
for _, name in ipairs(sortedKeys(NS.DB or {})) do
  local d = NS.DB[name]
  if type(d) == "table" and type(d.bosses) == "table" and #d.bosses > 0 and not d.questChainPage then
    w("  [" .. q(name) .. "] = {")
    w("    level = " .. q(d.level or "") .. ",")
    if str(d.description) then w("    description = " .. q(d.description) .. ",") end
    if str(d.location) then w("    location = " .. q(d.location) .. ",") end
    w("    bosses = {")
    for _, b in ipairs(d.bosses) do
      if type(b) == "table" and type(b.name) == "string" and not b.listHidden then
        local f = { "name = " .. q(b.name) }
        if tonumber(b.npcID) then f[#f + 1] = "npc = " .. tonumber(b.npcID) end
        if b.rare then f[#f + 1] = "rare = true" end
        if b.trash then f[#f + 1] = "trash = true" end
        if b.optional then f[#f + 1] = "optional = true" end
        if b.trackerHidden then f[#f + 1] = "hidden = true" end
        -- 2026-11-29: one of a group the journal shows as one boss
        -- (Sunken Temple's six Altar Bosses).
        if type(b.childOf) == "string" then f[#f + 1] = "childOf = " .. q(b.childOf) end
        if type(b.aliases) == "table" and #b.aliases > 0 then
          local a = {} for _, s in ipairs(b.aliases) do if type(s) == "string" then a[#a + 1] = q(s) end end
          f[#f + 1] = "aliases = {" .. table.concat(a, ",") .. "}"
        end
        local level = NS.BOSS_LEVELS and NS.BOSS_LEVELS[name] and NS.BOSS_LEVELS[name][b.name]
        -- A range stays as FDJ writes it, like a dungeon's level ("61-62":
        -- Black Guard Swordsmith). Only shown, never compared.
        if tonumber(level) then f[#f + 1] = "level = " .. tonumber(level)
        elseif type(level) == "string" and level:match("^%d+%-%d+$") then f[#f + 1] = "level = " .. q(level) end
        local fill = FILL[tonumber(b.npcID) or 0]
        if fill and fill.note then f[#f + 1] = "note = " .. q(fill.note) end
        if fill and fill.abilities then
          local a = {}
          for _, s in ipairs(fill.abilities) do a[#a + 1] = string.format("{%d,%s,%s}", s[1], q(s[2]), q(s[3])) end
          f[#f + 1] = "abilities = {" .. table.concat(a, ",") .. "}"
        end
        f[#f + 1] = "loot = " .. itemList(b.loot)
        if type(b.probableLoot) == "table" and #b.probableLoot > 0 then f[#f + 1] = "probable = " .. itemList(b.probableLoot) end
        local ok, shared = pcall(NS.GetBossSharedLoot, name, b)
        if ok and type(shared) == "table" and #shared > 0 then f[#f + 1] = "shared = " .. itemList(shared) end
        w("      { " .. table.concat(f, ", ") .. " },")
      end
    end
    w("    },")
    local qs = {}
    for _, qu in ipairs(d.quests or {}) do
      local line = questLine(qu)
      if line then qs[#qs + 1] = line end
    end
    w("    quests = {")
    for _, s in ipairs(qs) do w("      " .. s .. ",") end
    w("    },")
    w("  },")
  end
end
w("},")

-- 2026-11-28 (user: "display chains in the same drop down"): FDJ's quest
-- chain pages (Cozy Sleeping Bag, Onyxia Attunement, Tier 0.5, ...), their
-- quests in order.
w("Chains = {")
for _, name in ipairs(sortedKeys(NS.DB or {})) do
  local d = NS.DB[name]
  if type(d) == "table" and d.questChainPage then
    w("  [" .. q(name) .. "] = {")
    w("    level = " .. q(d.level or "") .. ",")
    if str(d.parentDungeon) then w("    parent = " .. q(d.parentDungeon) .. ",") end
    if type(d.linkedFrom) == "table" then
      local l = {} for _, s in ipairs(d.linkedFrom) do l[#l + 1] = q(s) end
      w("    dungeons = {" .. table.concat(l, ",") .. "},")
    end
    if str(d.location) then w("    location = " .. q(d.location) .. ",") end
    if str(d.description) then w("    description = " .. q(d.description) .. ",") end
    w("    quests = {")
    for _, qu in ipairs(d.quests or {}) do
      local line = questLine(qu)
      if line then w("      " .. line .. ",") end
    end
    w("    },")
    w("  },")
  end
end
w("},")

w("PrereqChains = {")
for _, goal in ipairs(sortedKeys(NS.QUEST_PREREQ_CHAINS or {})) do
  local steps = NS.QUEST_PREREQ_CHAINS[goal]
  if tonumber(goal) and type(steps) == "table" then
    local ids = {}
    for _, s in ipairs(steps) do
      local id = type(s) == "table" and tonumber(s.id) or tonumber(s)
      if id then ids[#ids + 1] = tostring(id) end
    end
    if #ids > 0 then w("  [" .. tonumber(goal) .. "] = {" .. table.concat(ids, ",") .. "},") end
  end
end
w("},")

w("Encounters = {")
for _, id in ipairs(sortedKeys(NS.RUNLOG_ENCOUNTERS or {})) do
  local e = NS.RUNLOG_ENCOUNTERS[id]
  if tonumber(id) and type(e) == "table" and type(e[1]) == "string" and type(e[2]) == "string" then
    w("  [" .. tonumber(id) .. "] = {" .. q(e[1]) .. "," .. q(e[2]) .. "},")
  end
end
w("},")

w("WingGroups = {")
for _, inst in ipairs(sortedKeys(NS.RunLogWingGroups or {})) do
  local g = NS.RunLogWingGroups[inst]
  if tonumber(inst) and type(g) == "table" then
    local names = {} for _, s in ipairs(g) do names[#names + 1] = q(s) end
    w("  [" .. tonumber(inst) .. "] = {" .. table.concat(names, ",") .. "},")
  end
end
w("},")
return table.concat(out, "\n")
"""


def main():
    fdj = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else addon_sources.folder("ForeverDungeonJournal"))
    toc = next(fdj.glob("*.toc"))
    version = "?"
    files = []
    for line in toc.read_text(encoding="utf-8", errors="replace").splitlines():
        line = line.strip()
        if line.startswith("## Version:"):
            version = line.split(":", 1)[1].strip()
        if not line or line.startswith("#"):
            continue
        f = line.replace("\\", "/")
        if f.startswith(("Libs/", "UI/", "Core/Journal")):
            continue
        # Systems: only the ones that build chain pages from data.
        if f.startswith("Systems/") and f not in CHAIN_SYSTEMS:
            continue
        files.append(f)

    lua = LuaRuntime(unpack_returned_tuples=True, register_eval=False, register_builtins=False)
    lua.execute(SANDBOX)
    run = lua.eval("function(s, n) local f, e = loadstring(s, n) if not f then return e end "
                   "local ok, err = pcall(f, 'ForeverDungeonJournal', NS) if not ok then return err end end")
    for f in files:
        err = run((fdj / f).read_text(encoding="utf-8", errors="replace").lstrip("﻿"), "@" + f)
        if err:
            print("warning:", f, str(err)[:160])
    lua.execute(FILL)
    lua.execute(ATTUNEMENTS)
    missing = list(lua.eval("MISSING").values())
    if missing:
        sys.exit("attunement pages: no FDJ record for %s" % ", ".join(missing))
    body = lua.execute(SERIALIZE)

    header = [
        "---------------------------------------------------------------------------------------",
        "-- Azeroth Atlas | Quest/Data/DungeonLootData.lua",
        "--",
        "-- GENERATED by Tools/one_off_imports/import_fdj_loot.py from Forever Dungeon Journal %s (by Exehn)." % version,
        "-- Do not edit by hand. Boss loot, each dungeon's / wing's quests, the quest chains",
        "-- that unlock them, encounter ids and boss levels, for the Dungeon Journal; a boss's",
        "-- `note` and `abilities` are filled out by hand from Wowhead (the tool's FILL);",
        "-- the key and attunement chain pages are ours (the tool's ATTUNEMENTS).",
        "-- The game's own public data: free to ship (2026-11-28).",
        "--   loot rows: { itemID, quality, slot, name }",
        "---------------------------------------------------------------------------------------",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.DungeonLoot = {",
    ]
    OUT.write_text("\n".join(header) + "\n" + body + "\n}\n", encoding="utf-8")
    check = LuaRuntime()
    err = check.eval("function(s) local f, e = loadstring(s) return e end")(OUT.read_text(encoding="utf-8"))
    if err:
        sys.exit("generated file does not compile: %s" % err)
    print("wrote", OUT, "(%d KB)" % (OUT.stat().st_size // 1024))


if __name__ == "__main__":
    main()
