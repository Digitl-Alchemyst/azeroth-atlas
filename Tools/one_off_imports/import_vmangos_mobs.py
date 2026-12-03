"""Dungeon enemies for the Dungeon Journal's Enemies tab (2026-11-28).

User: "on the bosses tab make it enemies tab, show all the trash mobs and
their loot tables put an ! on the picture of any one of them that has
dangerous abilities like cc heals or enrages".

Source: the VMaNGOS world database (classic 1.12 server data; the public
facts of the game - who spawns where, what they cast, what they drop), as
the SQLite dump its project publishes:
    https://github.com/vmangos/core/releases/tag/db_latest  (db-sqlite-*.zip)

    python Tools/one_off_imports/import_vmangos_mobs.py <path to mangos.sqlite>

Writes Quest/Data/DungeonMobData.lua:
    AzerothAtlas.DungeonMobs = {
      Spells = { [spellID] = { name, tag ("cc" | "heal" | "enrage" | nil), text } },
      Mobs   = { [npcID] = { name, levelMin, levelMax, rank, spells = {ids}, loot = {
                   {itemID, quality, slot, name, chance%, quest = true} }, d = displayID } },
      Trash  = { [activity id] = { {npcID, spawns}, ... } },   dungeon / wing
      Bosses = { [npcID] = {spell ids} },                     FDJ's bosses' casts
    }
Classic dungeons only: Forever's own dungeons aren't in it (the journal
learns their enemies from your runs).
"""
import pathlib, re, sqlite3, sys, math
from lupa.lua51 import LuaRuntime

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "Quest/Data/DungeonMobData.lua"
PATCH = 10          # 1.12

# --- spell classification -----------------------------------------------------------
CC_AURAS = {2, 5, 6, 7, 12, 26, 27, 60}          # possess confuse charm fear stun root silence pacify
CC_MECH = {1, 2, 5, 7, 9, 10, 12, 13, 14, 17, 18, 20, 24}
HEAL_EFFECTS = {10, 67}                            # heal, heal max health
HEAL_AURAS = {8}                                   # periodic heal
ENRAGE = re.compile(r"\b(enrage|frenzy|berserk)\b", re.I)
SELF = {1}                                         # TARGET_SELF

INV = {1: "Head", 2: "Neck", 3: "Shoulder", 4: "Shirt", 5: "Chest", 6: "Waist", 7: "Legs", 8: "Feet", 9: "Wrist",
       10: "Hands", 11: "Finger", 12: "Trinket", 13: "One-Hand", 14: "Off Hand", 15: "Ranged", 16: "Back",
       17: "Two-Hand", 18: "Bag", 19: "Tabard", 20: "Chest", 21: "Main Hand", 22: "Off Hand", 23: "Held In Off-hand",
       24: "Ammo", 25: "Thrown", 26: "Ranged", 28: "Relic"}
ARMOR = {1: "Cloth", 2: "Leather", 3: "Mail", 4: "Plate", 6: "Shield"}
WEAPON = {0: "Axe", 1: "Axe", 2: "Bow", 3: "Gun", 4: "Mace", 5: "Mace", 6: "Polearm", 7: "Sword", 8: "Sword",
          10: "Staff", 13: "Fist Weapon", 15: "Dagger", 16: "Thrown", 18: "Crossbow", 19: "Wand"}
CLASS = {0: "Consumable", 1: "Bag", 5: "Reagent", 6: "Projectile", 7: "Trade Goods", 9: "Recipe", 11: "Quiver",
         12: "Quest Item", 13: "Key", 15: "Miscellaneous"}

NOT_ENEMY = re.compile(r"trigger|bunny|invisible|\bdnd\b|\[|stalker|target dummy|visual|controller", re.I)


def latest(rows, key, ver):
    out = {}
    for r in rows:
        k = r[key]
        if r[ver] is not None and r[ver] > PATCH and ver == "patch":
            continue
        if k not in out or (r[ver] or 0) > (out[k][ver] or 0):
            out[k] = r
    return out


def slot_of(it):
    cls, sub, inv = it["class"], it["subclass"], it["inventory_type"]
    if cls == 4:
        a = INV.get(inv, "")
        b = ARMOR.get(sub)
        if sub == 6:
            return "Off Hand, Shield"
        if b and inv not in (2, 11, 12, 16, 23):
            return f"{a}, {b}" if a else b
        return a
    if cls == 2:
        a = INV.get(inv, "")
        b = WEAPON.get(sub, "")
        if sub == 19:
            return "Ranged, Wand"
        return f"{a}, {b}" if b else a
    return CLASS.get(cls, "")


def lua_str(s):
    s = str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\r", "").replace("\n", "\\n")
    return '"' + s + '"'


def main(dbpath):
    lua = LuaRuntime(unpack_returned_tuples=True)
    lua.execute("AzerothAtlas = {}")
    for f in ("Quest/Data/DungeonList.lua", "Quest/Data/DungeonLootData.lua"):
        lua.execute((ROOT / f).read_text(encoding="utf-8"))
    G = lua.globals()
    entries = []
    for _, e in G.AzerothAtlas.QuestData.DungeonList.items():
        entries.append({"id": e.id, "name": e.name, "inst": e.inst, "fdj": e.fdj, "wing": e.wing})
    fdj = G.AzerothAtlas.DungeonLoot.Dungeons

    def bosses_of(e):
        d = fdj[e["fdj"]] if e["fdj"] else None
        out = []
        if d and d.bosses:
            for _, b in d.bosses.items():
                if b.trash:
                    continue
                names = {b.name}
                if b.aliases:
                    for _, a in b.aliases.items():
                        names.add(a)
                out.append({"npc": b.npc, "names": names})
        return out

    db = sqlite3.connect(dbpath)
    db.row_factory = sqlite3.Row
    q = lambda sql, *a: db.execute(sql, a).fetchall()

    tmpl = latest(q("select * from creature_template"), "entry", "patch")
    items = latest(q("select entry, patch, class, subclass, name, quality, inventory_type from item_template"), "entry", "patch")
    spells = latest(q("select * from spell_template"), "entry", "build")
    spell_lists = {r["entry"]: r for r in q("select * from creature_spells")}
    ai_events = {}
    for r in q("select creature_id, action1_script, action2_script, action3_script from creature_ai_events"):
        ai_events.setdefault(r["creature_id"], []).extend(x for x in (r[1], r[2], r[3]) if x)
    ai_casts = {}
    for r in q("select id, datalong from creature_ai_scripts where command = 15"):
        ai_casts.setdefault(r["id"], []).append(r["datalong"])

    # How many creatures share a reference table: the world drops (shared by
    # hundreds) are left out - they aren't this dungeon's.
    ref_users = {}
    for r in q("select entry, mincountOrRef from creature_loot_template where mincountOrRef < 0"):
        ref_users.setdefault(-r["mincountOrRef"], set()).add(r["entry"])

    def loot_rows(table, entry):
        return [r for r in q(f"select * from {table} where entry = ?", entry)
                if (r["patch_min"] or 0) <= PATCH <= (r["patch_max"] if r["patch_max"] is not None else 99)]

    def expand(table, entry, mult, depth, out):
        rows = loot_rows(table, entry)
        groups = {}
        for r in rows:
            if r["mincountOrRef"] >= 0 and r["groupid"]:
                groups.setdefault(r["groupid"], []).append(r)
        group_zero = {}
        for g, rs in groups.items():
            explicit = sum(abs(r["ChanceOrQuestChance"]) for r in rs if r["ChanceOrQuestChance"] != 0)
            zeros = [r for r in rs if r["ChanceOrQuestChance"] == 0]
            if zeros:
                group_zero[g] = max(0.0, 100 - explicit) / len(zeros)
        for r in rows:
            ch = r["ChanceOrQuestChance"]
            if r["mincountOrRef"] < 0:
                if depth > 2:
                    continue
                ref = -r["mincountOrRef"]
                size = len(loot_rows("reference_loot_template", ref))
                if size > 40 or len(ref_users.get(ref, ())) > 40:   # world drops
                    continue
                expand("reference_loot_template", ref, mult * (abs(ch) or 100) / 100, depth + 1, out)
                continue
            quest = ch < 0
            pct = abs(ch) if ch != 0 else group_zero.get(r["groupid"], 100.0)
            pct *= mult
            prev = out.get(r["item"])
            if not prev or pct > prev[0]:
                out[r["item"]] = (pct, quest)

    def mob_loot(t):
        if not t["loot_id"]:
            return []
        raw = {}
        expand("creature_loot_template", t["loot_id"], 1.0, 0, raw)
        res = []
        for iid, (pct, quest) in raw.items():
            it = items.get(iid)
            if not it:
                continue
            qual = it["quality"]
            keep = quest or qual >= 2 or it["class"] == 9 or (qual == 1 and pct >= 4)
            if not keep or (qual == 0) or (pct < 0.2 and not quest):
                continue
            res.append((iid, qual, slot_of(it), it["name"], round(pct, 1) if pct < 10 else round(pct), quest))
        res.sort(key=lambda x: (-x[1], -x[4]))
        return res[:14]

    def spell_tag(sid, seen=None):
        s = spells.get(sid)
        if not s:
            return None
        seen = seen or set()
        if sid in seen:
            return None
        seen.add(sid)
        if ENRAGE.search(s["name"] or "") and "stance" not in (s["name"] or "").lower():
            return "enrage"
        heal = False
        for i in (1, 2, 3):
            eff, aura, tgt = s[f"effect{i}"], s[f"effectApplyAuraName{i}"], s[f"effectImplicitTargetA{i}"]
            mech = s[f"effectMechanic{i}"]
            if eff == 6 and aura in CC_AURAS and tgt not in SELF:
                return "cc"
            if mech in CC_MECH and tgt not in SELF and eff in (6, 2, 3, 0):
                if eff == 6:
                    return "cc"
            if eff in HEAL_EFFECTS or (eff == 6 and aura in HEAL_AURAS) or (eff == 35 and aura in HEAL_AURAS):
                heal = True
        if s["mechanic"] in CC_MECH and not any(s[f"effectImplicitTargetA{i}"] in SELF for i in (1,)):
            return "cc"
        if heal:
            return "heal"
        for i in (1, 2, 3):
            trig = s[f"effectTriggerSpell{i}"]
            if trig:
                t = spell_tag(trig, seen)
                if t:
                    return t
        return None

    def spell_text(s):
        d = s["description"] or ""
        def num(m):
            i = int(m.group(2))
            bp = s[f"effectBasePoints{i}"] if i in (1, 2, 3) else None
            if bp is None:
                return ""
            die = s[f"effectDieSides{i}"] or 0
            lo = abs(bp + 1)
            hi = abs(bp + die)
            return str(lo) if die <= 1 or hi == lo else f"{lo} to {hi}"
        d = re.sub(r"\$(s|m)(\d)", num, d)
        d = re.sub(r"\$\d*[a-zA-Z]\d?", "", d)
        d = re.sub(r"\s+", " ", d).strip()
        return d[:200]

    def casts(t):
        ids = []
        sl = spell_lists.get(t["spell_list_id"]) if t["spell_list_id"] else None
        if sl:
            for i in range(1, 9):
                v = sl[f"spellId_{i}"]
                if v:
                    ids.append(v)
        for script in ai_events.get(t["entry"], []):
            ids.extend(ai_casts.get(script, []))
        seen, out = set(), []
        for sid in ids:
            s = spells.get(sid)
            if sid in seen or not s or not (s["name"] or "").strip():
                continue
            seen.add(sid)
            out.append(sid)
        return out

    by_inst = {}
    for e in entries:
        by_inst.setdefault(e["inst"], []).append(e)

    mobs, trash, boss_spells, used_spells = {}, {}, {}, set()
    for inst, ents in sorted(by_inst.items()):
        spawns = q("select id, id2, id3, id4, id5, position_x x, position_y y, position_z z, patch_min, patch_max from creature where map = ?", inst)
        spawns = [s for s in spawns if (s["patch_min"] or 0) <= PATCH <= (s["patch_max"] if s["patch_max"] is not None else 99)]
        if not spawns:
            continue
        # Bosses per entry; boss spawn spots for the wings.
        boss_npcs, boss_names = set(), set()
        anchors = {}
        for e in ents:
            for b in bosses_of(e):
                if b["npc"]:
                    boss_npcs.add(b["npc"])
                boss_names |= b["names"]
        name_of = {k: t["name"] for k, t in tmpl.items()}
        for e in ents:
            pts = []
            for b in bosses_of(e):
                for s in spawns:
                    nid = s["id"]
                    if nid == b["npc"] or name_of.get(nid) in b["names"]:
                        pts.append((s["x"], s["y"], s["z"]))
            anchors[e["id"]] = pts
        for s in spawns:
            nid = s["id"]
            t = tmpl.get(nid)
            if not t:
                continue
            if nid in boss_npcs or t["name"] in boss_names:
                c = casts(t)
                if c:
                    boss_spells[nid] = c
                    used_spells.update(c)
                continue
            if t["npc_flags"] or t["type"] in (8, 11, 12) or NOT_ENEMY.search(t["name"] or "") or t["faction"] in (35, 31, 188):
                continue
            if len(ents) > 1:
                best, bd = None, None
                for e in ents:
                    for (x, y, z) in anchors[e["id"]]:
                        d = math.dist((x, y, z), (s["x"], s["y"], s["z"]))
                        if bd is None or d < bd:
                            best, bd = e["id"], d
                target = best or ents[0]["id"]
            else:
                target = ents[0]["id"]
            trash.setdefault(target, {})
            trash[target][nid] = trash[target].get(nid, 0) + 1
            if nid not in mobs:
                c = casts(t)
                used_spells.update(c)
                mobs[nid] = {"t": t, "spells": c, "loot": mob_loot(t)}

    # Write.
    L = []
    L.append("-- Azeroth Atlas | Quest/Data/DungeonMobData.lua")
    L.append("-- GENERATED by Tools/one_off_imports/import_vmangos_mobs.py from the VMaNGOS world database")
    L.append("-- (classic 1.12: who spawns in each dungeon, what they cast, what they drop).")
    L.append("-- Do not edit by hand. The game's own public data (2026-11-28).")
    L.append("--   Spells [id] = { name, tag (cc / heal / enrage), text }")
    L.append("--   Mobs [npc]  = { name, levelMin, levelMax, rank, spells = {ids}, loot = { {item, quality, slot, name, chance%, quest} }, d = display id }")
    L.append("--   Trash [activity id] = { {npc, spawns}, ... }    Bosses [npc] = {spell ids}")
    L.append("")
    L.append("local AzerothAtlas = _G.AzerothAtlas")
    L.append("AzerothAtlas.DungeonMobs = {")
    L.append("Spells = {")
    tags = {}
    for sid in sorted(used_spells):
        s = spells[sid]
        tag = spell_tag(sid)
        tags[sid] = tag
        L.append(f"  [{sid}] = {{ {lua_str(s['name'])}, {lua_str(tag) if tag else 'nil'}, {lua_str(spell_text(s))} }},")
    L.append("},")
    L.append("Mobs = {")
    for nid in sorted(mobs):
        m = mobs[nid]
        t = m["t"]
        sp = ",".join(str(x) for x in m["spells"])
        loot = ",".join("{%d,%d,%s,%s,%s%s}" % (i, ql, lua_str(sl), lua_str(nm), repr(pc), ",true" if qu else "")
                        for (i, ql, sl, nm, pc, qu) in m["loot"])
        L.append(f"  [{nid}] = {{ {lua_str(t['name'])}, {t['level_min']}, {t['level_max']}, {t['rank']}, spells = {{{sp}}}, loot = {{{loot}}}, d = {t['display_id1'] or 0} }},")
    L.append("},")
    L.append("Trash = {")
    for eid in sorted(trash):
        lst = sorted(trash[eid].items(), key=lambda kv: (tmpl[kv[0]]["level_min"], -kv[1]))
        L.append(f"  [{eid}] = {{ " + ", ".join("{%d,%d}" % kv for kv in lst) + " },")
    L.append("},")
    L.append("Bosses = {")
    for nid in sorted(boss_spells):
        L.append(f"  [{nid}] = {{{','.join(str(x) for x in boss_spells[nid])}}},")
    L.append("},")
    L.append("}")
    OUT.write_text("\n".join(L) + "\n", encoding="utf-8")
    nd = sum(1 for m in mobs.values() if any(tags.get(s) for s in m["spells"]))
    print(f"wrote {OUT} ({OUT.stat().st_size // 1024} KB): {len(mobs)} mobs ({nd} dangerous), "
          f"{len(trash)} dungeons/wings, {len(boss_spells)} bosses with casts, {len(used_spells)} spells")


if __name__ == "__main__":
    main(sys.argv[1])
