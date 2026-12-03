"""Quest chains: "part 2 of 5" for the quest list, tracker and details,
and the way a chain leads on (to a dungeon). 2026-11-19.

    python Tools/one_off_imports/gen_quest_chains.py [--report ZONE_MAP_ID]

Writes Quest/Data/QuestDBChains.lua from QuestieDB's links between quests
(Questie's community-checked data): each quest's prerequisites (any one of
/ all of) and its next quest in the chain - the same links Wowhead's
"Series" box is built from. Carbonite's links (QuestPrev, the header's
next quest) miss most of WoW Forever's own chains, which is why most of
Riverglades showed no part (user, 2026-11-19).

Counted per faction, so a neutral quest both sides' chains lead into
(Smuggler's Paradise) doesn't join the Horde and Alliance branches into
one. Every quest has a number of its own, as Forever Dungeon Journal counts
them (user, 2026-11-19: "i just did the twilight quest 4 and 5 of 20
something" - Encroaching Twilight and Twilight Missives, done side by
side, are 4 and 5, and Digging for Answers after them 6, not "3, 3, 4"):
  total   the quests needed for the furthest end the quest leads to, that
          end included (where a step can be any one of several quests, only
          one counts)
  part    the quest's place among those, in the order they're done (side
          by side ones by quest id)
so a side branch counts to its own end, not the main line's.
"""
import argparse
import re
import sys
from pathlib import Path

from questie_db import QuestieDB

ROOT = Path(__file__).resolve().parents[2]
ADDONS = ROOT.parent
# 2026-12-02: QuestieDB as installed in the game (kept up to date there).
import addon_sources  # noqa: E402
# The addons' saved copies (addon_sources.py); --installed reads the game folder's.
GAME_ADDONS = addon_sources.root("QuestieDB")
OUT = ROOT / "Quest" / "Data" / "QuestDBChains.lua"

PRE_SINGLE, PRE_GROUP, NEXT = 13, 12, 22

# Quests that start a series of their own, though they need quests of
# another (Wowhead counts them that way).
CHAIN_STARTS = {
    94668,  # Bloodmaster's Ring (Horde, Bolder'ok): needs two Krol'dok
            # quests, but Wowhead's series starts here - 11 quests.
}

# Links QuestieDB doesn't have: quest -> the quests it follows.
EXTRA_LINKS = {
    94982: [94890],  # Eye of Mugg (Alliance) opens with Bring Me His Head
                     # handed in (Forever Dungeon Journal's Krol'dok notes,
                     # from Wowhead Forever and players' quest logs).
}

MAX_STEPS = 40  # a loop in the data can't run away


def our_rows():
    rows = {}
    for f in sorted((ROOT / "Quest" / "Data").glob("QuestDB[0-9]*.lua")):
        for m in re.finditer(r"^\[(\d+)\]=\{Quest=\[=\[([^\]]*)\]=\](.*)$", f.read_text(encoding="utf-8"), re.M):
            head = m.group(2).split("|")
            side = int(head[1]) if len(head) > 1 and head[1].isdigit() else 3
            rows[int(m.group(1))] = (head[0], side if side in (1, 2) else 3, m.group(3))
    # Sides corrected in game (QuestDBManual.lua's ManualSide: 0 both).
    manual = (ROOT / "Quest" / "Data" / "QuestDBManual.lua").read_text(encoding="utf-8")
    block = manual.split("QuestData.ManualSide = {", 1)[1].split("\n}", 1)[0]
    for qid, side in re.findall(r"^\s*\[(\d+)\]\s*=\s*(\d)", block, re.M):
        qid, side = int(qid), int(side)
        if qid in rows:
            rows[qid] = (rows[qid][0], side if side in (1, 2) else 3, rows[qid][2])
    return rows


def ids(v):
    out = []
    if isinstance(v, list):
        for x in v:
            out += ids(x)
    elif isinstance(v, int):
        out.append(v)
    return out


def build(rows, q):
    any_of, all_of = {}, {}
    for i in rows:
        any_of[i] = set(p for p in ids(q.value("Quest", i, PRE_SINGLE)) if p in rows and p != i)
        all_of[i] = set(p for p in ids(q.value("Quest", i, PRE_GROUP)) if p in rows and p != i)
    for i in rows:
        n = (q.scalars("Quest", i) or {}).get(NEXT) or 0
        if n in rows and n != i and i not in all_of[n]:
            any_of[n].add(i)
    for i, ps in EXTRA_LINKS.items():
        if i in rows:
            any_of[i].update(p for p in ps if p in rows)
    for i in CHAIN_STARTS:
        any_of[i], all_of[i] = set(), set()
    return any_of, all_of


def numbers(rows, any_of, all_of, side):
    """{quest: (part, total)} for one faction (side 1 or 2)."""
    mine = {i for i, r in rows.items() if r[1] in (3, side)}
    a = {i: {p for p in any_of[i] if p in mine} for i in mine}
    g = {i: {p for p in all_of[i] if p in mine} for i in mine}
    kids = {i: set() for i in mine}
    for i in mine:
        for p in a[i] | g[i]:
            kids[p].add(i)

    depth = {}

    def d(i, stack=()):
        if i in depth:
            return depth[i]
        if i in stack or len(stack) > MAX_STEPS:
            return 1
        stack = stack + (i,)
        best = 0
        if a[i]:
            best = min(d(p, stack) for p in a[i])
        if g[i]:
            best = max(best, max(d(p, stack) for p in g[i]))
        depth[i] = best + 1
        return depth[i]

    last = {}

    def t(i, stack=()):
        """The last step of the chain reached from here (its own if none)."""
        if i in last:
            return last[i]
        if i in stack or len(stack) > MAX_STEPS:
            return d(i)
        stack = stack + (i,)
        # Only followers that really come after it (the loop guard aside).
        best = max([t(k, stack) for k in kids[i] if d(k) > d(i)] or [d(i)])
        last[i] = best
        return best

    anc = {}

    def before(i, stack=()):
        """The quests needed before i (any one of: the earliest of them)."""
        if i in anc:
            return anc[i]
        if i in stack or len(stack) > MAX_STEPS:
            return frozenset()
        stack = stack + (i,)
        need = set(g[i])
        if a[i]:
            need.add(min(a[i], key=lambda p: (d(p, stack), p)))
        out = set(need)
        for p in need:
            out |= before(p, stack)
        out.discard(i)
        anc[i] = frozenset(out)
        return anc[i]

    after = {}

    def later(i, stack=()):
        """Every quest that comes after i (the loop guard aside)."""
        if i in after:
            return after[i]
        if i in stack or len(stack) > MAX_STEPS:
            return set()
        stack = stack + (i,)
        out = set()
        for k in kids[i]:
            if d(k) > d(i):
                out.add(k)
                out |= later(k, stack)
        after[i] = out
        return out

    def before_via(i, via, stack=()):
        """As before(i), but where via is one of the any-one-of quests, it's
        the one taken (for a quest that isn't the earliest of those)."""
        if i in stack or len(stack) > MAX_STEPS:
            return set()
        stack = stack + (i,)
        need = set(g[i])
        if a[i]:
            need.add(via if via in a[i] else min(a[i], key=lambda p: (d(p), p)))
        out = set(need)
        for p in need:
            out |= before(p) if via not in later(p) and p != via else before_via(p, via, stack) | ({p} if p != via else set())
        out.discard(i)
        return out

    out = {}
    for i in mine:
        if not (a[i] or g[i] or kids[i]):
            continue
        # The furthest end that needs i: the most quests in all.
        ends = [k for k in later(i) if i in before(k)]
        if ends:
            best = max(ends, key=lambda k: (len(before(k)), -k))
            steps = before(best) | {best}
        elif later(i):
            # i is only ever one of an any-one-of choice: count the way
            # through it.
            ways = [before_via(k, i) | {k, i} | before(i) for k in later(i)]
            steps = max(ways, key=len)
        else:
            steps = before(i) | {i}
        steps = sorted(steps, key=lambda k: (d(k), k))
        if len(steps) >= 2 and i in steps:
            out[i] = (steps.index(i) + 1, len(steps))
    return out, kids


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--report", type=int, metavar="MAP_ID")
    args = ap.parse_args()
    q = QuestieDB(GAME_ADDONS / "QuestieDB")
    rows = our_rows()
    any_of, all_of = build(rows, q)
    ally, kids_a = numbers(rows, any_of, all_of, 1)
    horde, kids_h = numbers(rows, any_of, all_of, 2)

    lines = [
        "-- AUTO-GENERATED by Tools/one_off_imports/gen_quest_chains.py. Do not edit by hand;",
        "-- hand-written chains go in QuestDBManual.lua's ManualChains (they win).",
        "-- Source: QuestieDB's links between quests (prerequisites, next quest).",
        "--",
        "-- Chains: quest id -> \"part/total\", or \"A part/total|H part/total\"",
        "-- where the factions' branches differ. ChainNext: quest id -> the",
        "-- quests that follow it, for where a chain leads (a dungeon).",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "AzerothAtlas.QuestData = AzerothAtlas.QuestData or {}",
        "local QuestData = AzerothAtlas.QuestData",
        "",
        "QuestData.Chains = {",
    ]
    count = 0
    for i in sorted(set(ally) | set(horde)):
        pa, ph = ally.get(i), horde.get(i)
        if pa and ph and pa != ph:
            v = "A%d/%d|H%d/%d" % (pa + ph)
        else:
            v = "%d/%d" % (pa or ph)
            if pa and not ph and rows[i][1] == 3:
                v = "A" + v
            elif ph and not pa and rows[i][1] == 3:
                v = "H" + v
        lines.append('[%d]="%s",' % (i, v))
        count += 1
    lines += ["}", "", "QuestData.ChainNext = {"]
    for i in sorted(set(kids_a) | set(kids_h)):
        ks = sorted(kids_a.get(i, set()) | kids_h.get(i, set()))
        if ks:
            lines.append('[%d]="%s",' % (i, ",".join(map(str, ks))))
    lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print("quests with a chain part: %d" % count)
    totals = sorted(max((ally.get(i) or (0, 0))[1], (horde.get(i) or (0, 0))[1]) for i in set(ally) | set(horde))
    print("longest chains:", totals[-10:])

    if args.report:
        here = sorted(i for i, r in rows.items() if "|%d|" % args.report in r[2])
        for i in here:
            pa, ph = ally.get(i), horde.get(i)
            side = {1: "A", 2: "H", 3: "-"}[rows[i][1]]
            print("  %6d %s %-36s %s" % (i, side, rows[i][0][:36],
                  ("A %d/%d " % pa if pa else "") + ("H %d/%d" % ph if ph else "") or "no chain"))


if __name__ == "__main__":
    main()
