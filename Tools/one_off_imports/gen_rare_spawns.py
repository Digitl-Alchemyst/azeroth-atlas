"""World rares and where they spawn, for the map's rare layer and the rare
scanner (2026-11-28).

    python Tools/one_off_imports/gen_rare_spawns.py [mangos.sqlite]

User: "enable rare scanning across the entire map and add rare spawn
locations to the world zone maps".

Writes Map/Data/RareSpawns.lua:
    AzerothAtlasRareDB = {
      Npcs  = { [npc] = { name, levelMin, levelMax, rank, d = display id,
                          loot = { {item, quality, slot, name, chance%} } } },
      Zones = { [uiMapID] = { [npc] = { x1, y1, x2, y2, ... } } },  -- 0-100
    }

Sources:
  - QuestieDB's Forever data (QuestieDB_Forever.toc, GPL-3.0, read through
    Tools/one_off_imports/questie_db.py): every NPC of rank 2 (rare elite) or 4 (rare), with
    its spawn points in zone percent, by area id -> uiMapID. Forever's own
    new rares are in it too. Spawns inside dungeons are left to
    Quest/DungeonRares.lua's dungeon lists.
  - The vmangos world database (optional, the SQLite dump from vmangos/core's
    db_latest release - same one Tools/one_off_imports/import_vmangos_mobs.py reads): the
    rare's display id (its 3D model in the popup) and its notable loot.
Spawn points of one rare closer than CLUSTER percent are merged into one.
"""
import re
import sqlite3
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from questie_db import QuestieDB, NPC_SPAWNS  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
import addon_sources  # noqa: E402
# The addons' saved copies (addon_sources.py); --installed reads the game folder's.
ADDONS = addon_sources.root("QuestieDB")
OUT = ROOT / "Map" / "Data" / "RareSpawns.lua"
CLUSTER = 1.5
PATCH = 10
SKIP_NAME = re.compile(r"^unknown$|trigger|bunny|\[|dnd", re.I)

INV = {1: "Head", 2: "Neck", 3: "Shoulder", 5: "Chest", 6: "Waist", 7: "Legs", 8: "Feet", 9: "Wrist",
       10: "Hands", 11: "Finger", 12: "Trinket", 13: "One-Hand", 14: "Off Hand", 15: "Ranged", 16: "Back",
       17: "Two-Hand", 18: "Bag", 20: "Chest", 21: "Main Hand", 22: "Off Hand", 23: "Held In Off-hand",
       25: "Thrown", 26: "Ranged"}
ARMOR = {1: "Cloth", 2: "Leather", 3: "Mail", 4: "Plate", 6: "Shield"}


def lua_str(s):
    s = str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\r", "").replace("\n", "\\n")
    return '"' + s + '"'


def slot_of(it):
    if it["class"] == 4:
        a, b = INV.get(it["inventory_type"], ""), ARMOR.get(it["subclass"])
        return f"{a}, {b}" if a and b and it["inventory_type"] not in (2, 11, 12, 16, 23) else (a or b or "")
    if it["class"] == 2:
        return INV.get(it["inventory_type"], "Weapon")
    return {9: "Recipe", 12: "Quest Item", 7: "Trade Goods", 0: "Consumable", 1: "Bag"}.get(it["class"], "")


def vmangos(path):
    """npc -> (display id, loot list) from the vmangos dump."""
    db = sqlite3.connect(path)
    db.row_factory = sqlite3.Row
    q = lambda sql, *a: db.execute(sql, a).fetchall()

    def latest(rows, key, ver):
        out = {}
        for r in rows:
            if ver == "patch" and r[ver] is not None and r[ver] > PATCH:
                continue
            if r[key] not in out or (r[ver] or 0) > (out[r[key]][ver] or 0):
                out[r[key]] = r
        return out

    tmpl = latest(q("select entry, patch, display_id1, loot_id from creature_template"), "entry", "patch")
    items = latest(q("select entry, patch, class, subclass, name, quality, inventory_type from item_template"),
                   "entry", "patch")
    ref_users = {}
    for r in q("select entry, mincountOrRef from creature_loot_template where mincountOrRef < 0"):
        ref_users.setdefault(-r["mincountOrRef"], set()).add(r["entry"])

    def rows(table, entry):
        return [r for r in q(f"select * from {table} where entry = ?", entry)
                if (r["patch_min"] or 0) <= PATCH <= (r["patch_max"] if r["patch_max"] is not None else 99)]

    def expand(table, entry, mult, depth, out):
        rs = rows(table, entry)
        groups = {}
        for r in rs:
            if r["mincountOrRef"] >= 0 and r["groupid"]:
                groups.setdefault(r["groupid"], []).append(r)
        zero = {}
        for g, grp in groups.items():
            explicit = sum(abs(r["ChanceOrQuestChance"]) for r in grp if r["ChanceOrQuestChance"] != 0)
            zs = [r for r in grp if r["ChanceOrQuestChance"] == 0]
            if zs:
                zero[g] = max(0.0, 100 - explicit) / len(zs)
        for r in rs:
            ch = r["ChanceOrQuestChance"]
            if r["mincountOrRef"] < 0:
                ref = -r["mincountOrRef"]
                if depth > 2 or len(rows("reference_loot_template", ref)) > 40 or len(ref_users.get(ref, ())) > 40:
                    continue
                expand("reference_loot_template", ref, mult * (abs(ch) or 100) / 100, depth + 1, out)
                continue
            pct = (abs(ch) if ch != 0 else zero.get(r["groupid"], 100.0)) * mult
            if ch >= 0 and (r["item"] not in out or pct > out[r["item"]]):
                out[r["item"]] = pct

    def info(npc):
        t = tmpl.get(npc)
        if not t:
            return 0, []
        raw = {}
        if t["loot_id"]:
            expand("creature_loot_template", t["loot_id"], 1.0, 0, raw)
        loot = []
        for iid, pct in raw.items():
            it = items.get(iid)
            if not it or it["quality"] < 2 or pct < 0.5:
                continue
            loot.append((iid, it["quality"], slot_of(it), it["name"], round(pct, 1) if pct < 10 else round(pct)))
        loot.sort(key=lambda x: (-x[1], -x[4]))
        return t["display_id1"] or 0, loot[:8]

    return info


def cluster(points):
    out = []
    for x, y in points:
        for c in out:
            if abs(c[0] / c[2] - x) <= CLUSTER and abs(c[1] / c[2] - y) <= CLUSTER:
                c[0] += x
                c[1] += y
                c[2] += 1
                break
        else:
            out.append([x, y, 1])
    return [(round(c[0] / c[2], 1), round(c[1] / c[2], 1)) for c in out]


def main():
    q = QuestieDB(ADDONS / "QuestieDB")
    vm = vmangos(sys.argv[1]) if len(sys.argv) > 1 else None
    ids = sorted({int(m.group(1)) for k in q.raw for m in [re.match(r"X-Npc-(\d+)-", k)] if m})
    npcs, zones = {}, {}
    for npc in ids:
        s = q.scalars("Npc", npc)
        rank, name = s.get(6), s.get(1) or ""
        if rank not in (2, 4) or not name or SKIP_NAME.search(name):
            continue
        spawns = q.table("Npc", npc, NPC_SPAWNS)
        if isinstance(spawns, list):
            spawns = {1: spawns}
        if not isinstance(spawns, dict):
            continue
        placed = False
        for area, pts in spawns.items():
            if not isinstance(area, int) or q.dungeon_of(area):
                continue
            ui = q.ui_map(area)
            if not ui:
                continue
            flat = []

            def walk(v, depth=0):
                if isinstance(v, dict):
                    v = [v[k] for k in sorted(v)]
                if not isinstance(v, list) or depth > 3:
                    return
                if len(v) >= 2 and all(isinstance(c, (int, float)) for c in v[:2]):
                    flat.append(v)
                    return
                for c in v:
                    walk(c, depth + 1)
            walk(pts)
            good = [(float(p[0]), float(p[1])) for p in flat if 0 <= p[0] <= 100 and 0 <= p[1] <= 100]
            if not good:
                continue
            zones.setdefault(ui, {}).setdefault(npc, []).extend(good)
            placed = True
        if placed:
            npcs[npc] = (name, s.get(4) or 0, s.get(5) or s.get(4) or 0, rank)
    L = ["-- Azeroth Atlas | Map/Data/RareSpawns.lua",
         "-- GENERATED by Tools/one_off_imports/gen_rare_spawns.py - don't edit by hand.",
         "-- World rares (QuestieDB Forever, GPL-3.0) and their spawn points by zone map;",
         "-- display ids and loot from the vmangos world database. See the tool's header.",
         "AzerothAtlasRareDB = {", "Npcs = {"]
    count = 0
    for npc in sorted(npcs):
        name, lmin, lmax, rank = npcs[npc]
        d, loot = vm(npc) if vm else (0, [])
        lt = ", ".join("{%d,%d,%s,%s,%s}" % (i, ql, lua_str(sl), lua_str(nm), ch) for i, ql, sl, nm, ch in loot)
        L.append(f"  [{npc}] = {{ {lua_str(name)}, {lmin}, {lmax}, {rank}, d = {d}, loot = {{{lt}}} }},")
    L.append("},")
    L.append("Zones = {")
    for ui in sorted(zones):
        parts = []
        for npc in sorted(zones[ui]):
            pts = cluster(zones[ui][npc])
            count += len(pts)
            parts.append("[%d]={%s}" % (npc, ",".join("%s,%s" % p for p in pts)))
        L.append("  [%d] = { %s }," % (ui, ", ".join(parts)))
    L.append("},")
    L.append("}")
    OUT.write_text("\n".join(L) + "\n", encoding="utf-8")
    print(f"{len(npcs)} rares, {count} spawn points, {len(zones)} zone maps -> {OUT}")


if __name__ == "__main__":
    main()
