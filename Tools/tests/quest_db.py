"""Tests for the quest database build (Tools/quest_db), run by run.py.

The build is where the hand fixes and the recordings are applied, so the
rules that decide "why is this quest here?" are tested here, in Python, on
real builds (about a second each).
"""
import contextlib, io, pathlib, re, sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "Tools" / "quest_db"))
import build as B   # noqa: E402
import fixes as F   # noqa: E402

ALL_A = 1 + 4 + 8 + 64 + 1024 + 2 ** 32
ALL_H = 2 + 16 + 32 + 128 + 512 + 2 ** 33


def check():
    lines, counts = [], [0, 0]

    def ok(name, cond, detail=""):
        if cond:
            counts[0] += 1
        else:
            counts[1] += 1
            lines.append("FAIL %s %s" % (name, detail))

    fx, errors = F.load()
    ok("fixes: every file reads", not errors, errors[:3])
    b = B.Build(fixes=fx)
    problems = b.check_fixes()
    ok("fixes: every fix passes its checks", not problems, problems[:3])
    keys = [(f.kind, f.key) for f in fx if f.kind != "chain"]
    ok("fixes: one entry per quest and field", len(keys) == len(set(keys)))

    # The game loads exactly what the build makes, in this order.
    files = b.files()
    stale = [f for f, text in files.items() if (B.OUT / f).read_text(encoding="utf-8") != text]
    ok("Quest/Data is what the build makes (run Tools/quest_db/build.py)", not stale, stale)
    xml = (ROOT / "Quest" / "Quest.xml").read_text(encoding="utf-8")
    listed = ["Quest/Data/" + m for m in re.findall(r'<Script file="Data\\(QuestDB[^"]*\.lua)"', xml)]
    ok("Quest.xml loads the built files in order", listed == B.GAME_FILES, listed)
    gone = [f for f in ("QuestDBManual.lua", "QuestDBImported.lua", "QuestDBWowhead.lua", "QuestDBCollected.lua")
            if (B.OUT / f).exists() or f in xml]
    ok("the old layered files are gone", not gone, gone)

    # The fixes as Lua give back their own values.
    lua = b.lua
    from lupa.lua51 import LuaRuntime
    l2 = LuaRuntime(unpack_returned_tuples=True)
    l2.execute("AzerothAtlas = { QuestData = {} }")
    l2.execute(F.lua_source(fx))
    ltype = l2.eval("type")
    qd = l2.eval("AzerothAtlas.QuestData")
    want = F.tables(fx)
    bad = [t for t, v in want.items() if v and _empty_as_list(F.from_lua(qd[t], ltype)) != _empty_as_list(_keyed(v))]
    ok("fixes -> Lua -> the same values", not bad, bad)

    # Hand data beats the recordings (Stemming the Demon Tide, 95793: the
    # recordings add spots outside the data's areas).
    probe = B.Build(fixes=fx, watch=95793)
    steps = dict(probe.steps)
    seed_n = _count(steps["seed"].get("Objectives[1]"))
    rec_n = _count(steps["recordings"].get("Objectives[1]"))
    ok("recordings add spots to an objective", rec_n > seed_n, "%d -> %d" % (seed_n, rec_n))
    first = re.match(r'\{\[1\]="((?:[^"\\]|\\.)*)"', steps["seed"]["Objectives[1]"]).group(1)
    held = B.Build(fixes=fx + [F.Fix("objectives", 95793, [[first]], "test", "test")], watch=95793)
    got = dict(held.steps)["recordings"].get("Objectives[1]")
    ok("an objectives fix keeps every recorded spot off", _count(got) == 1, got)
    text = lua.eval("AzerothAtlas.Modules.Quest.Collector:Combined(95793)")
    ok("(the probe has a recorded objective text)", text is not None)
    noted = B.Build(fixes=fx + [F.Fix("objective_notes", 95793, [{"match": "", "zone": True, "note": "x"}], "test", "test")],
                    watch=95793)
    got = dict(noted.steps)["recordings"].get("Objectives[1]")
    ok("a zone-wide note keeps recorded spots off", _count(got) == seed_n, got)

    # Wowhead Forever's side opens a race mask only where it shuts out a
    # whole faction.
    l3 = LuaRuntime(unpack_returned_tuples=True)
    l3.execute("AzerothAtlas = { QuestData = { Rules = {}, WowheadSide = {} } }; strsplit = function() end")
    l3.execute((ROOT / "Tools" / "quest_db" / "apply.lua").read_text(encoding="utf-8"))
    l3.execute("""
        local QD = AzerothAtlas.QuestData
        QD.Rules[1] = "l=10;r=%d;s=5"; QD.WowheadSide[1] = 0      -- Alliance races only, Wowhead: both
        QD.Rules[2] = "r=%d"; QD.WowheadSide[2] = 1               -- Alliance races, Wowhead: Alliance
        QD.Rules[3] = "r=%d"; QD.WowheadSide[3] = 2               -- Undead / Troll only, Wowhead: Horde
        QD.Rules[4] = "r=%d"                                       -- no Wowhead entry
        BUILD.faction()
    """ % (ALL_A, ALL_A, 16 + 128, ALL_A))
    rules = l3.eval("AzerothAtlas.QuestData.Rules")
    ok("Wowhead 'both' opens an Alliance-only mask to Horde", rules[1] == "l=10;r=%d;s=5" % (ALL_A + ALL_H), rules[1])
    ok("Wowhead's own faction changes nothing", rules[2] == "r=%d" % ALL_A, rules[2])
    ok("a race limit within the faction stays", rules[3] == "r=%d" % (16 + 128), rules[3])
    ok("no Wowhead entry, no change", rules[4] == "r=%d" % ALL_A, rules[4])

    # Fixes that remove: a kept blacklist entry, a route that's wrong.
    built = lua.eval("AzerothAtlas.QuestData")
    black = set(re.findall(r"\d+", str(built["Blacklist"])))
    kept = [f.key for f in fx if f.kind == "keep"]
    ok("blacklist: kept quests are out of it", kept and not any(str(k) in black for k in kept), kept)
    no_route = [f.key for f in fx if f.kind == "route" and f.value is False]
    ok("routes: a false route removes the generated one", no_route and all(built["Routes"][k] is None for k in no_route),
       no_route)

    # The Dungeon Journal's lists are built here too: Wailing Caverns (796)
    # lists Dungeon Questie's 1489; hand fixes add The Defias Brotherhood (166)
    # and take 1489 off.
    goals = built["DungeonGoals"]
    wc = set(goals[796].values()) if goals and goals[796] is not None else set()
    Index = lua.eval("AzerothAtlas.Modules.Quest.DungeonIndex")
    entries = (len(list(Index.List(Index).values())) + len(list(Index.Chains(Index).values()))
               + len(list(Index.Raids(Index).values())))
    ok("every journal entry's list reaches the database", 1489 in wc and len(list(goals.keys())) == entries,
       (len(list(goals.keys())), entries))
    hand = B.Build(fixes=fx + [F.Fix("journal_add", 166, [796], "test", "test"),
                               F.Fix("journal_drop", 1489, [796], "test", "test")])
    hw = set(hand.lua.eval("AzerothAtlas.QuestData.DungeonGoals")[796].values())
    ok("journal_add lists a quest under an entry", 166 in hw)
    ok("journal_drop takes one off", 1489 not in hw and hw - {166} == wc - {1489})
    bad = B.Build(fixes=fx + [F.Fix("journal_add", 166, [123456, "chain:Nope"], "test", "test")]).check_fixes()
    ok("journal fixes name real entries", len([e for e in bad if "journal_add" in e]) == 2, bad)

    # Who players were recorded as stays as recorded (not folded into the side).
    sides = built["RecordedSides"]
    ok("recorded factions reach the database", sides is not None and len(list(sides.keys())) > 100)

    # --why answers from the build.
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        B.why(1445)
    text = out.getvalue()
    ok("--why names the fix file and its reason", "fixes/dungeons/sunken-temple.toml" in text and "hidden from map" in text,
       text[:200])
    # A quest in no chain (Corruption, 5307) answers too (2026-12-03: it crashed).
    out = io.StringIO()
    with contextlib.redirect_stdout(out):
        B.why(5307)
    text = out.getvalue()
    ok("--why on a quest in no chain", "fixes/dungeons/stratholme.toml" in text and "Stratholme (Service Gate)" in text,
       text[-300:])
    return counts[0], counts[1], lines


def _count(ser):
    return len(re.findall(r'\[\d+\]="', ser or ""))


def _empty_as_list(v):
    """An empty Lua table reads back as {}: the same as [] here (an objective
    emptied on purpose, fixes field `objectives`)."""
    if isinstance(v, dict):
        return {k: _empty_as_list(x) for k, x in v.items()} if v else []
    if isinstance(v, list):
        return [_empty_as_list(x) for x in v]
    return v


def _keyed(v):
    """F.tables' {id: value} as from_lua gives a Lua table back."""
    if isinstance(v, list):
        return v
    ks = sorted(v)
    if ks and ks == list(range(1, len(ks) + 1)):
        return [v[k] for k in ks]
    return {str(k): x for k, x in v.items()}


if __name__ == "__main__":
    p, f, lines = check()
    print("\n".join(lines))
    print("%d passed, %d failed" % (p, f))
