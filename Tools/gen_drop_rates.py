"""Writes Tools/quest_db/seed/QuestDBDropRates.lua (the quest database
build makes Quest/Data from it): how often a quest's objective
items drop, for the tracker's "(12%)" after the item name. 2026-11-22.

    python -I Tools/gen_drop_rates.py [path\\to\\QuestieDB]

Source: QuestieDB's Forever drop tables (GPL-3.0, like the rest of the
quest data): support/Forever/DropTables/classicItemDrops.lua - Wowhead's
drop rates, item -> NPC -> percent - with itemDropCorrections.lua's
numeric corrections on top. 2026-12-01: that file holds two tables -
wowheadData (what players saw) and cmangosData (the server emulator's
loot-table chances, which put a flat 100 on hundreds of quest items
players see drop far less often - the Ravasaur Pheromone Gland: Wowhead
87%, cmangos 100, so the tracker showed no rate at all). Wowhead's rate
wins for every mob it has; cmangos only fills mobs and items it lacks.
An item dropped by several mobs gets the
median of their rates (one rare mob with a 100% drop shouldn't speak for
the twenty that drop it 8% of the time). Only items that are some
quest's objective are kept, keyed by quest so a name can't be confused
between quests.

2026-12-02: then what players recorded with the Collector addon
(Tools/collected/*.json, archived by import_collected.py), so the shipped
table gets better as people play - the user: "the goal of the collector is
to use live play data to refine our quest database". An item no source
has a rate for gets the recorded one from MIN_LOOTS corpses of the mobs
that dropped it (A Sampling of Putrescence's organs: Forever's own quest,
nothing anywhere knows them); a rate the recordings put TRUSTED_RATIO or
more off over TRUSTED_LOOTS corpses is replaced (Theradric Crystal
Carving: Wowhead 6.2%, Forever ~78%). In game a player's own recordings
only fill what this table lacks.
"""
import glob
import json
import os
import re
import statistics
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, ".."))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, "one_off_imports"))   # questie_db
import questie_db as qdb  # noqa: E402

import addon_sources  # noqa: E402
# The addons' saved copies (addon_sources.py); --installed reads the game folder's.
GAME_QDB = str(addon_sources.folder("QuestieDB"))
OUT = os.path.join(ROOT, "Tools", "quest_db", "seed", "QuestDBDropRates.lua")
COLLECTED = os.path.join(HERE, "collected")
MIN_LOOTS = 5          # as Quest/QuestCollector.lua's, for a rate nothing else has
TRUSTED_LOOTS, TRUSTED_RATIO = 20, 1.5   # to replace a Wowhead/cmangos rate

SECTION_RE = re.compile(r"^\w+\.(\w+)\s*=\s*\[\[return\s*\{")
ITEM_RE = re.compile(r"^\s*\[(\d+)\]\s*=\s*\{(?:\s*--.*)?$")
RATE_RE = re.compile(r"^\s*\[(\d+)\]\s*=\s*([0-9.]+)\s*,")
END_RE = re.compile(r"^\s*\},?\s*$")


def read_rates(path):
    """item -> {npc: percent} from a drop table file (numeric entries only).
    With several tables in the file (wowheadData, cmangosData), Wowhead's
    rate wins wherever it has one; the others only fill the gaps."""
    sections, cur = {}, None
    rates, item = {}, None
    with open(path, encoding="utf-8") as f:
        for line in f:
            m = SECTION_RE.match(line)
            if m:
                cur = m.group(1)
                rates = sections.setdefault(cur, {})
                item = None
                continue
            if cur is None and not sections:
                rates = sections.setdefault("", {})
                cur = ""
            m = ITEM_RE.match(line)
            if m:
                item = int(m.group(1))
                continue
            if item is None:
                continue
            m = RATE_RE.match(line)
            if m:
                rates.setdefault(item, {})[int(m.group(1))] = float(m.group(2))
            elif END_RE.match(line):
                item = None
    order = sorted(sections, key=lambda k: (k != "wowheadData", k))
    merged = {}
    for name in order:
        for it, by_npc in sections[name].items():
            dst = merged.setdefault(it, {})
            for npc, rate in by_npc.items():
                dst.setdefault(npc, rate)
    return merged


def fmt(p):
    if p >= 10:
        return "%d" % round(p)
    if p >= 1:
        return ("%.1f" % p).rstrip("0").rstrip(".")
    return ("%.2f" % p).rstrip("0").rstrip(".")


def recorded_rates():
    """{questID: {item name: (percent, corpses)}} from every archived
    recording: over the mobs that have dropped the item (the rest don't
    drop it at all), counts added up across players."""
    totals = {}
    for path in sorted(glob.glob(os.path.join(COLLECTED, "*.json"))):
        with open(path, encoding="utf-8") as f:
            store = json.load(f)
        for name, d in (store.get("drops") or {}).items():
            if not isinstance(d, dict) or "=" in name or ";" in name:
                continue
            t = totals.setdefault(name, {"q": set(), "m": {}})
            t["q"].update(int(q) for q in (d.get("q") or {}))
            for npc, m in (d.get("m") or {}).items():
                tm = t["m"].setdefault(npc, [0, 0])
                tm[0] += int(m.get("k", 0))
                tm[1] += int(m.get("d", 0))
    out = {}
    for name, t in totals.items():
        k = sum(m[0] for m in t["m"].values() if m[1] > 0)
        d = sum(m[1] for m in t["m"].values() if m[1] > 0)
        if k > 0:
            for qid in t["q"]:
                out.setdefault(qid, {})[name] = (d / k * 100, k)
    return out


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else GAME_QDB
    tables = os.path.join(base, "support", "Forever", "DropTables")
    rates = read_rates(os.path.join(tables, "classicItemDrops.lua"))
    for item, by_npc in read_rates(os.path.join(tables, "itemDropCorrections.lua")).items():
        rates.setdefault(item, {}).update(by_npc)

    db = qdb.QuestieDB(base)
    median = {}
    rows = {}
    for qid in db.quest_ids():
        objs = db.table("Quest", qid, qdb.QUEST_OBJECTIVES)
        items = objs.get(3) if isinstance(objs, dict) else None
        if not items:
            continue
        parts = []
        for entry in items:
            item = entry[0] if isinstance(entry, list) and entry else None
            if not isinstance(item, int) or item not in rates:
                continue
            if item not in median:
                by_npc = rates[item]
                droppers = db.table("Item", item, qdb.ITEM_NPC_DROPS)
                if isinstance(droppers, list) and droppers:
                    known = [by_npc[n] for n in droppers if n in by_npc]
                    vals = known or list(by_npc.values())
                else:
                    vals = list(by_npc.values())
                median[item] = statistics.median(vals) if vals else None
            name = db.name("Item", item)
            if median[item] is None or not name or "=" in name or ";" in name:
                continue
            parts.append([name, fmt(median[item])])
        if parts:
            rows[qid] = parts

    added, replaced = [], []
    for qid, items in sorted(recorded_rates().items()):
        parts = rows.setdefault(qid, [])
        for name, (rate, k) in sorted(items.items()):
            have = next((p for p in parts if p[0] == name), None)
            if have is None:
                if k >= MIN_LOOTS:
                    parts.append([name, fmt(rate)])
                    added.append("%d %s: %s%% (%d corpses)" % (qid, name, fmt(rate), k))
            else:
                shipped = float(have[1])
                if k >= TRUSTED_LOOTS and shipped > 0 and rate > 0 and                         (rate / shipped >= TRUSTED_RATIO or shipped / rate >= TRUSTED_RATIO):
                    replaced.append("%d %s: %s%% -> %s%% (%d corpses)" % (qid, name, have[1], fmt(rate), k))
                    have[1] = fmt(rate)
        if not parts:
            del rows[qid]

    lines = [
        "---------------------------------------------------------------------------------------",
        "-- Azeroth Atlas | Tools/quest_db/seed/QuestDBDropRates.lua",
        "--",
        "-- GENERATED by Tools/gen_drop_rates.py from QuestieDB's Forever drop tables",
        "-- (Wowhead drop rates first, cmangos loot chances only where Wowhead has",
        "-- none; GPL-3.0), then rates players recorded with the Collector addon",
        "-- (Tools/collected) - do not edit by hand.",
        "-- [questID] = \"Item Name=percent;...\": the median drop rate of each objective",
        "-- item over the mobs that drop it. Read by Catalog:DropRate (QuestCatalog.lua).",
        "---------------------------------------------------------------------------------------",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.QuestData = AzerothAtlas.QuestData or {}",
        "AzerothAtlas.QuestData.DropRates = {",
    ]
    for qid in sorted(rows):
        packed = ";".join("%s=%s" % (n, r) for n, r in rows[qid])
        lines.append("[%d]=%s," % (qid, '"' + packed.replace("\\", "\\\\").replace('"', '\\"') + '"'))
    lines.append("}")
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")
    print("%d quests with drop rates (%d items with data)" % (len(rows), len(median)))
    for line in added:
        print("  recorded, new:      " + line)
    for line in replaced:
        print("  recorded, replaced: " + line)


if __name__ == "__main__":
    main()
