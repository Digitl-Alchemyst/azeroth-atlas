"""Hand fixes to the quest database, kept as data (2026-12-02).

Every correction no source gets right lives in Tools/quest_db/fixes/ as a
TOML file: one per zone or dungeon (zones/, dungeons/), plus npcs.toml and
chains.toml. Each fix says what it changes and, in `why`, the reason
(who reported it, what was checked in game). Tools/quest_db/build.py
applies them when it builds Quest/Data; the game never sees this folder.

    [quest.4293]                       # a quest's fixes
    title = "A Sample of Slime..."     # for reading only

    [quest.4293.start]                 # one fix: replaces the giver
    why = "Checked in game: ..."
    value = "4489|1458|32|47.8|73.5"

Fields (KINDS below): what each holds, and the table the build fills from
it. This module reads and checks them (load, check), writes them
(dump_file, used once to convert QuestDBManual.lua), and turns them into the
Lua tables the build applies (lua_source).
"""
import math, pathlib, re, tomllib

HERE = pathlib.Path(__file__).resolve().parent
FIXES = HERE / "fixes"

NUM = r"-?\d+(?:\.\d+)?"
# A giver or turn-in: an NPC id, or the name of an object ("Perfumed Note").
ENDPOINT = re.compile(r"^([^|]+)\|(\d+)\|32\|(%s)\|(%s)$" % (NUM, NUM))
LOCATION = re.compile(r"^([^|]*)\|(\d+)\|(32|35)\|(%s)\|(%s)(?:\|(%s)\|(%s))?$" % (NUM, NUM, NUM, NUM))
POSITION = re.compile(r"^(\d+)\|(%s)\|(%s)$" % (NUM, NUM))
ENTRANCE = re.compile(r"^([^|]+)\|(\d+)\|(%s)\|(%s)$" % (NUM, NUM))
POINTS = re.compile(r"^\d+:%s,%s(?:;%s,%s)*$" % (NUM, NUM, NUM, NUM))
RULE = re.compile(r"^(\?|(?:[a-zA-Z]=[^;=]+;?)+)$")
# Carbonite's header; side 3 is both factions in its rows.
HEADER = re.compile(r"^[^|]*\|[0-3]?\|\d+\|\d+\|\d+\|\d+\|\d+$")

# field -> (scope, the Lua table the build fills, what it holds).
# scope: quest (keyed by quest id), npc, dungeon (instance id), chain.
KINDS = {
    # Quests: where they start and end.
    "start": ("quest", "ManualStartOverride", "the giver, REPLACING the data's: \"npcId|mapId|32|x|y\" (zone percent)"),
    "turnin": ("quest", "ManualEndOverride", "the turn-in, replacing the data's (same shape)"),
    "start_if_missing": ("quest", "ManualStart", "the giver, only when the data has no position for it"),
    "turnin_if_missing": ("quest", "ManualEnd", "the turn-in, only when the data has none"),
    "more_givers": ("quest", "ManualStartAlts", "more places it's picked up: endpoints joined by \";\""),
    "side": ("quest", "ManualSide", "faction: 0 both, 1 Alliance, 2 Horde (wins over Wowhead's and the data's)"),
    "row": ("quest", "ManualRows", "a whole row, for a quest no source has: { Quest = header, Start, End }"),
    "rule": ("quest", "ManualRules", "the pickup rule, replacing QuestieDB's (Quest/QuestRules.lua's packed string)"),
    "classes": ("quest", "ManualRequiredClasses", "class bit mask for a class quest no source marks"),
    "keep": ("quest", "BlacklistKeep", "true: offered although Questie's blacklist drops it"),
    "not_in_game": ("quest", "NotInGame", "true: in the data but not on WoW Forever yet: put on the blacklist, "
                    "so nothing shows it (fixes/not-in-game.toml; delete the fix when it comes out)"),
    # Quests: objectives.
    "objectives": ("quest", "ManualObjectives", "objective index -> its locations, REPLACING the data's (\"name|mapId|32|x|y\" or \"...|35|x|y|w|h\")"),
    "objective_steps": ("quest", "ManualObjectivesByText", "spots matched by the objective's text while the quest is in the log, with conditions (see README)"),
    "objective_notes": ("quest", "ObjectiveNotes", "tracker notes for objectives no data places (hold, zone, bagItem, map, gotoPlace)"),
    "quest_items": ("quest", "ManualQuestItems", "item buttons: { item, tip, near, open }"),
    "provided_items": ("quest", "ManualProvidedItems", "items the player brings: \"itemId:vendor:name,...\""),
    "route": ("quest", "ManualRoutes", "an escort or walk route { kind, objective, points, ... }, or false to drop the generated one"),
    "map_steps": ("quest", "StepQuests", "true, or \"letters\": the map numbers its steps and joins them"),
    "no_shading": ("quest", "UnshadedQuests", "true: its objectives get their pins but no shaded areas (the spots are exact)"),
    "cave": ("quest", "CaveParts", "the parts done inside a cave { s = giver, e = turn-in, [\"n\"] = objective n "
             "= a cave id or a list }, or false for none (replaces gen_cave_insides.py's)"),
    "pickup_needs": ("quest", "PickupNeeds", "an item the giver wants first: { item, name, bring, where, spots }"),
    "turnin_note": ("quest", "TurnInNotes", "a note on where it's handed in"),
    "turn_in_only": ("quest", "TurnInOnly", "true: never picked up and never in the log: you bring the items and "
                     "the giver hands it in at once (the Scourgestone turn-ins); the Dungeon Journal lists it as "
                     "one to collect for, not to pick up"),
    # Quests and dungeons.
    "dungeons": ("quest", "QuestDungeons", "instance ids the objectives are done inside, \"280\" or \"230,231\""),
    "dungeon_boss": ("quest", "DungeonQuestBosses", "the boss that drops its item, when the text doesn't name it"),
    "journal_add": ("quest", "JournalAdd", "Dungeon Journal entries that list it although no source does: "
                    "activity ids (Quest/Data/DungeonList.lua), a raid's id (Quest/Data/RaidData.lua) "
                    "or \"chain:<page name>\""),
    "journal_drop": ("quest", "JournalDrop", "Dungeon Journal entries that must not list it (same ids)"),
    "journal_start": ("quest", "JournalStarts", "the quest its Dungeon Journal card shows until it's started: "
                      "the first of its chain (the quests sharing one are one card)"),
    "journal_chain": ("quest", "JournalChains", "the quests before it in its Dungeon Journal chain, in order, "
                      "REPLACING Forever Dungeon Journal's (UnlockChains)"),
    "journal_pickup": ("quest", "JournalPickups", "where it's picked up, in words, for the Dungeon Journal and the "
                       "tracker's Pick up inside, REPLACING Forever Dungeon Journal's"),
    "chain_waits": ("quest", "ChainWaits", "the dungeon it's done in, by its Dungeon Journal name, \"Upper "
                    "Blackrock Spire\": a step of another dungeon's chain; while it's in the log that chain "
                    "waits for it (no gathering, no Fast order stops), and that dungeon's tracker notes where "
                    "it's done under Leads to"),
    # NPCs.
    "name_if_missing": ("npc", "Names", "the NPC's name, when the data has none"),
    "position": ("npc", "ManualNpcPositions", "where it really stands, for every quest it gives or takes: \"mapId|x|y\""),
    "patrol": ("npc", "ManualPatrols", "the path it walks: \"mapId:x,y;x,y;...\""),
    "wanders": ("npc", "WanderingNpcs", "true: no fixed spot, it walks its patrol path (the blue line): no pin "
                "at the data's spot, routing heads for the nearest point of the line"),
    # Dungeons (instance id).
    "objective_areas": ("dungeon", "DungeonObjectiveAreas", "areas shaded on the dungeon map for an objective"),
    "objective_hints": ("dungeon", "DungeonObjectiveHints", "objectives tied to the boss they're near"),
    "objective_rooms": ("dungeon", "DungeonObjectiveRooms", "objectives tied to a room of the dungeon map"),
    "quest_marks": ("dungeon", "DungeonQuestMarks", "numbered spots on the dungeon map for a quest"),
    "more_entrances": ("dungeon", "ExtraEntrances", "more ways in: \"label|ownerMapId|x|y\""),
    # Chains.
    "chain": ("chain", "ManualChains", "a chain the generated links get wrong: { steps = { id or {ids}, ... } }"),
}
TABLE_KIND = {t: k for k, (_, t, _) in KINDS.items()}

# The fields allowed inside the table-shaped values ("list" is the table's
# numbered part: an objective's locations).
FIELDS = {
    "objective_steps": {"match", "only", "first", "after", "withItem", "withoutItem", "itemPerNeeded",
                        "label", "drops", "gotoButton", "list"},
    "objective_steps.drops": {"name", "item", "npcs"},
    "objective_notes": {"match", "note", "tip", "hold", "zone", "map", "bagItem", "bagLabel", "gotoPlace",
                        "gotoWithItem", "gotoWithoutItem", "list"},
    "quest_items": {"item", "tip", "near", "open"},
    "pickup_needs": {"item", "name", "bring", "where", "spots"},
    "route": {"ambush", "who", "list"},
    "row": {"Quest", "Start", "End", "Objectives"},
    "chain": {"steps"},
    "objective_areas": {"match", "text", "map", "floor", "x", "y", "w", "h", "hover"},
    "objective_hints": {"match", "boss", "text"},
    "objective_rooms": {"match", "room", "text", "withItem", "withoutItem"},
    "quest_marks": {"quest", "title", "text", "map", "marks"},
}
RECORD_KEYS = {"title"}         # beside the fixes in a record: for reading only
FIX_KEYS = {"why", "value"}


# ---------------------------------------------------------------------------
# Lua values <-> Python values
#
# A Lua table whose keys are exactly 1..n becomes a list; any other table a
# dict, its numbered part (1..n) under "list" and its other number keys as
# strings of digits ("3"). Python -> Lua undoes that.
# ---------------------------------------------------------------------------

def from_lua(v, lua_type):
    t = lua_type(v)
    if t == "number":
        return int(v) if float(v).is_integer() else float(v)
    if t in ("string", "boolean"):
        return v
    if t != "table":
        raise ValueError("can't keep a %s as data" % t)
    keys = list(v.keys())
    n = 0
    while v[n + 1] is not None:
        n += 1
    if keys and len(keys) == n:
        return [from_lua(v[i], lua_type) for i in range(1, n + 1)]
    out = {}
    if n:
        out["list"] = [from_lua(v[i], lua_type) for i in range(1, n + 1)]
    for k in keys:
        if lua_type(k) == "number":
            k = int(k) if float(k).is_integer() else float(k)
            if isinstance(k, int) and 1 <= k <= n:
                continue
            out[str(k)] = from_lua(v[k], lua_type)
        else:
            if k == "list":
                raise ValueError("a table with a real key 'list'")
            out[k] = from_lua(v[k], lua_type)
    return out


def _lua_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n") + '"'


def to_lua(v, indent=""):
    """Python value -> Lua source."""
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        return repr(v)
    if isinstance(v, str):
        return _lua_str(v)
    inner = indent + "  "
    if isinstance(v, list):
        if not v:
            return "{}"
        return "{\n" + "".join(inner + to_lua(x, inner) + ",\n" for x in v) + indent + "}"
    parts = []
    for x in v.get("list", []):
        parts.append(inner + to_lua(x, inner) + ",\n")
    for k, x in v.items():
        if k == "list":
            continue
        if re.fullmatch(r"-?\d+", k):
            key = "[%s]" % k
        elif re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", k):
            key = k
        else:
            key = "[%s]" % _lua_str(k)
        parts.append("%s%s = %s,\n" % (inner, key, to_lua(x, inner)))
    if not parts:
        return "{}"
    return "{\n" + "".join(parts) + indent + "}"


# ---------------------------------------------------------------------------
# Reading
# ---------------------------------------------------------------------------

class Fix:
    """One fix: kind, key (quest / npc / instance id, or chain number), value, why, file."""
    __slots__ = ("kind", "key", "value", "why", "file")

    def __init__(self, kind, key, value, why, file):
        self.kind, self.key, self.value, self.why, self.file = kind, key, value, why, file


def load(folder=FIXES):
    """Every fix in the folder, and the errors found reading them."""
    fixes, errors = [], []
    for path in sorted(pathlib.Path(folder).rglob("*.toml")):
        rel = path.relative_to(folder).as_posix()
        try:
            data = tomllib.loads(path.read_text(encoding="utf-8"))
        except tomllib.TOMLDecodeError as e:
            errors.append("%s: %s" % (rel, e))
            continue
        for scope, records in data.items():
            if scope == "chain":
                for i, c in enumerate(records, 1):
                    value = {k: v for k, v in c.items() if k != "why"}
                    fixes.append(Fix("chain", "%s#%d" % (rel, i), value, c.get("why"), rel))
                continue
            if scope not in ("quest", "npc", "dungeon"):
                errors.append("%s: unknown section [%s]" % (rel, scope))
                continue
            for key, record in records.items():
                if not re.fullmatch(r"\d+", key):
                    errors.append("%s: [%s.%s]: the key must be an id" % (rel, scope, key))
                    continue
                for field, fix in record.items():
                    if field in RECORD_KEYS:
                        continue
                    kind = KINDS.get(field)
                    if not kind or kind[0] != scope:
                        errors.append("%s: [%s.%s] unknown field %r" % (rel, scope, key, field))
                        continue
                    if not isinstance(fix, dict) or "value" not in fix or set(fix) - FIX_KEYS:
                        errors.append("%s: [%s.%s.%s] needs `value` (and may have `why`), nothing else"
                                      % (rel, scope, key, field))
                        continue
                    fixes.append(Fix(field, int(key), fix["value"], fix.get("why"), rel))
    return fixes, errors


def tables(fixes):
    """{ Lua table name: { key: value } } (chains: a list), for the build."""
    out = {t: {} for _, t, _ in KINDS.values()}
    out["ManualChains"] = []
    for f in fixes:
        t = KINDS[f.kind][1]
        if f.kind == "chain":
            out[t].append(f.value)
        else:
            out[t][f.key] = f.value
    return out


def lua_source(fixes):
    """The fixes as Lua: AzerothAtlas.QuestData.<table> = { ... } for each."""
    lines = ["local QuestData = AzerothAtlas.QuestData"]
    for name, t in sorted(tables(fixes).items()):
        if isinstance(t, list):
            lines.append("QuestData.%s = %s" % (name, to_lua(t)))
            continue
        lines.append("QuestData.%s = QuestData.%s or {}" % (name, name))
        # A name fills in only where the imports have none (name_if_missing).
        keep = " QuestData.%s[%%d] or" % name if name == "Names" else ""
        for key in sorted(t):
            lines.append("QuestData.%s[%d] =%s %s" % (name, key, keep % key if keep else "", to_lua(t[key])))
    return "\n".join(lines) + "\n"


# ---------------------------------------------------------------------------
# Checking
# ---------------------------------------------------------------------------

def _coord(x):
    return 0 <= float(x) <= 100


def check(fixes, known):
    """Errors in the fixes. known: {"quests": set, "maps": set, "instances": set,
    "journal": set of Dungeon Journal entry ids, "dungeon_keys": the
    QuestData.Instances keys `dungeons` may name (default: instances)}."""
    errors = []
    seen = {}
    quests, maps, instances = known["quests"], known["maps"], known["instances"]
    journal = known.get("journal", set())
    # Quest/QuestCatalog.lua GetQuestDungeon drops a `dungeons` value that
    # isn't a QuestData.Instances key: Mother's Milk's "229" (Blackrock
    # Spire's map instance, not its key 250) passed the looser check and
    # tied the quest to no dungeon.
    dungeon_keys = known.get("dungeon_keys", instances)
    added = {f.key for f in fixes if f.kind == "row"}

    def err(f, msg):
        errors.append("%s: %s %s: %s" % (f.file, f.kind, f.key, msg))

    def endpoint(f, s):
        m = ENDPOINT.match(s) if isinstance(s, str) else None
        if not m:
            return err(f, "not \"npcId|mapId|32|x|y\": %r" % (s,))
        if int(m.group(2)) not in maps:
            err(f, "unknown map %s" % m.group(2))
        if not (_coord(m.group(3)) and _coord(m.group(4))):
            err(f, "position outside 0-100: %r" % s)

    def location(f, s):
        m = LOCATION.match(s) if isinstance(s, str) else None
        if not m:
            return err(f, "not a location \"name|mapId|32|x|y\": %r" % (s,))
        if int(m.group(2)) not in maps:
            err(f, "unknown map %s in %r" % (m.group(2), s))
        if not (_coord(m.group(4)) and _coord(m.group(5))):
            err(f, "position outside 0-100: %r" % s)

    def fields(f, d, name):
        if not isinstance(d, dict):
            return err(f, "expected a table, got %r" % (d,))
        extra = set(d) - FIELDS[name]
        if extra:
            err(f, "unknown field(s) %s" % ", ".join(sorted(extra)))
        if name in ("objective_steps", "objective_notes"):
            for loc in d.get("list", []):
                location(f, loc)
        if name == "objective_notes" and "gotoPlace" in d:
            location(f, d["gotoPlace"])
            for k in ("gotoWithItem", "gotoWithoutItem"):
                if k in d and not isinstance(d[k], int):
                    err(f, "%s is an item id" % k)

    for f in fixes:
        if f.kind != "chain":
            k = (f.kind, f.key)
            if k in seen:
                err(f, "also set in %s" % seen[k])
            seen[k] = f.file
        scope = KINDS[f.kind][0]
        if scope == "quest" and f.key not in quests and f.key not in added:
            err(f, "no such quest")
        v = f.value
        if f.kind in ("start", "turnin", "start_if_missing", "turnin_if_missing"):
            endpoint(f, v)
        elif f.kind == "more_givers":
            for s in str(v).split(";"):
                endpoint(f, s)
        elif f.kind == "side":
            if v not in (0, 1, 2):
                err(f, "side must be 0, 1 or 2")
        elif f.kind == "row":
            fields(f, v, "row")
            if not HEADER.match(str(v.get("Quest", ""))):
                err(f, "Quest must be \"name|side|level|minLevel|nextId|category|xp\"")
            for k in ("Start", "End"):
                if k in v:
                    endpoint(f, v[k])
        elif f.kind == "rule":
            if not (isinstance(v, str) and RULE.match(v)):
                err(f, "not a rule string: %r" % (v,))
        elif f.kind == "classes":
            if not (isinstance(v, int) and v > 0):
                err(f, "classes must be a bit mask")
        elif f.kind == "keep":
            if v is not True:
                err(f, "keep must be true")
        elif f.kind == "not_in_game":
            if v is not True:
                err(f, "not_in_game must be true (delete the fix to bring the quest back)")
        elif f.kind == "objectives":
            # A list (objectives 1..n) or a table of objective index -> locations.
            groups = v if isinstance(v, list) else None
            if groups is None and isinstance(v, dict):
                groups = list(v.get("list", []))
                for idx, locs in v.items():
                    if idx != "list":
                        if not re.fullmatch(r"\d+", idx):
                            err(f, "objective index %r" % idx)
                        groups.append(locs)
            if groups is None:
                err(f, "objective index -> locations")
            for locs in groups or []:
                if locs in ({}, []):
                    continue        # emptied on purpose: no locations
                for s in (locs if isinstance(locs, list) else [locs]):
                    location(f, s)
        elif f.kind in ("objective_steps", "objective_notes", "quest_items"):
            if not isinstance(v, list):
                err(f, "expected a list")
            else:
                for e in v:
                    fields(f, e, f.kind)
                    if f.kind != "quest_items" and not isinstance(e.get("match"), str):
                        err(f, "every entry needs `match` (the objective's text, lower case)")
                    if f.kind == "objective_steps" and isinstance(e.get("drops"), dict):
                        extra = set(e["drops"]) - FIELDS["objective_steps.drops"]
                        if extra:
                            err(f, "unknown drops field(s) %s" % ", ".join(sorted(extra)))
        elif f.kind == "provided_items":
            if not re.fullmatch(r"\d+:[^,]*:[^,]*(,\d+:[^,]*:[^,]*)*", str(v)):
                err(f, "not \"itemId:vendor:name,...\": %r" % (v,))
        elif f.kind == "route":
            if v is not False:
                fields(f, v, "route")
                kind_, index, points = (list(v.get("list", [])) + [None, None, None])[:3]
                if not (isinstance(kind_, str) and isinstance(index, int) and isinstance(points, str)
                        and all(POINTS.match(part) for part in points.split("|"))):
                    err(f, "a route is { kind, objective index, \"mapId:x,y;x,y\" (paths split by |), ... }")
        elif f.kind == "map_steps":
            if v not in (True, "letters"):
                err(f, "true or \"letters\"")
        elif f.kind in ("no_shading", "turn_in_only", "wanders"):
            if v is not True:
                err(f, "true")
        elif f.kind == "cave":
            caves = known.get("caves", set())
            if v is not False:
                if not isinstance(v, dict):
                    err(f, "a table of parts, or false")
                else:
                    for part, ids in v.items():
                        if part not in ("s", "e") and not re.fullmatch(r"\d+", str(part)):
                            err(f, "part %r: s, e or an objective number" % (part,))
                        for i in (ids if isinstance(ids, list) else [ids]):
                            if i not in caves:
                                err(f, "no cave %r (an id in Map/Data/CaveMaps*.lua)" % (i,))
        elif f.kind == "pickup_needs":
            fields(f, v, "pickup_needs")
            if not POINTS.match(str(v.get("spots", ""))):
                err(f, "spots must be \"mapId:x,y;x,y\"")
        elif f.kind in ("turnin_note", "dungeon_boss", "name_if_missing", "journal_pickup", "chain_waits"):
            if not (isinstance(v, str) and v):
                err(f, "expected text")
        elif f.kind == "dungeons":
            for i in str(v).split(","):
                if not (i.isdigit() and int(i) in dungeon_keys):
                    err(f, "unknown instance %r (`dungeons` takes QuestData.Instances keys)" % i)
        elif f.kind in ("journal_add", "journal_drop"):
            if not isinstance(v, list) or not v:
                err(f, "expected a list of Dungeon Journal entries")
            for e in (v if isinstance(v, list) else []):
                if e not in journal:
                    err(f, "no Dungeon Journal entry %r (an activity id, or \"chain:<page name>\")" % (e,))
        elif f.kind == "position":
            m = POSITION.match(str(v))
            if not m or int(m.group(1)) not in maps or not (_coord(m.group(2)) and _coord(m.group(3))):
                err(f, "not \"mapId|x|y\" on a known map: %r" % (v,))
        elif f.kind == "patrol":
            for part in str(v).split("|"):
                if not POINTS.match(part):
                    err(f, "not \"mapId:x,y;x,y\": %r" % part)
        elif f.kind in ("objective_areas", "objective_hints", "objective_rooms", "quest_marks"):
            if f.key not in instances:
                err(f, "unknown instance")
            for e in (v if isinstance(v, list) else [v]):
                fields(f, e, f.kind)
        elif f.kind == "more_entrances":
            if f.key not in instances:
                err(f, "unknown instance")
            for s in v:
                m = ENTRANCE.match(str(s))
                if not m or int(m.group(2)) not in maps:
                    err(f, "not \"label|ownerMapId|x|y\": %r" % (s,))
        elif f.kind == "journal_start":
            if not (isinstance(v, int) and not isinstance(v, bool) and (v in quests or v in added)):
                err(f, "expected a quest id, got %r" % (v,))
        elif f.kind == "journal_chain":
            if not (isinstance(v, list) and v):
                err(f, "expected a list of quest ids, got %r" % (v,))
            else:
                for q in v:
                    if not (isinstance(q, int) and not isinstance(q, bool) and (q in quests or q in added)):
                        err(f, "no such quest %r" % (q,))
        elif f.kind == "chain":
            fields(f, v, "chain")
            for step in v.get("steps", []):
                for q in (step if isinstance(step, list) else [step]):
                    if q not in quests and q not in added:
                        err(f, "no such quest %r" % (q,))
    return errors


# ---------------------------------------------------------------------------
# Writing (TOML)
# ---------------------------------------------------------------------------

def _toml_str(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\t", "\\t") + '"'


def _toml_scalar(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, int):
        return str(v)
    if isinstance(v, float):
        if math.isfinite(v) and v.is_integer():
            return "%.1f" % v
        return repr(v)
    if isinstance(v, str):
        return _toml_str(v)
    raise TypeError(v)


def _key(k):
    return k if re.fullmatch(r"[A-Za-z0-9_-]+", k) else _toml_str(k)


def _inline(v):
    if isinstance(v, dict):
        return "{ " + ", ".join("%s = %s" % (_key(k), _inline(x)) for k, x in v.items()) + " }" if v else "{}"
    if isinstance(v, list):
        return "[" + ", ".join(_inline(x) for x in v) + "]"
    return _toml_scalar(v)


def _value(v, indent="    "):
    """A value after `key = `: inline when short, else one element a line."""
    s = _inline(v)
    if len(s) <= 90 or not isinstance(v, list):
        return s
    return "[\n" + "".join(indent + _inline(x) + ",\n" for x in v) + "]"


def _big(v):
    return len(_inline(v)) > 90


def _why(text):
    text = text.rstrip("\n")
    if "\n" not in text and len(text) <= 80:
        return _toml_str(text)
    if "'''" not in text:
        return "'''\n" + text + "\n'''"
    return '"""\n' + text.replace("\\", "\\\\").replace('"""', '\\"""') + '\n"""'


def _table(lines, path, d):
    """d as the table at `path`: its short keys, then its long ones as
    sub-tables or arrays of tables."""
    later = []
    for k, v in d.items():
        if isinstance(v, dict) and v and _big(v):
            later.append((k, v, "table"))
        elif isinstance(v, list) and v and all(isinstance(x, dict) for x in v) and _big(v) \
                and any(_big(x) for x in v):
            later.append((k, v, "array"))
        else:
            lines.append("%s = %s" % (_key(k), _value(v)))
    for k, v, how in later:
        sub = "%s.%s" % (path, _key(k))
        if how == "table":
            lines.append("")
            lines.append("[%s]" % sub)
            _table(lines, sub, v)
        else:
            for x in v:
                lines.append("")
                lines.append("[[%s]]" % sub)
                _table(lines, sub, x)


def dump_file(header, records, chains=None):
    """A fixes file. records: [(scope, id, title, [(field, value, why)])];
    chains: [(value, why)]."""
    lines = ["# " + l if l else "#" for l in header.splitlines()]
    for scope, key, title, fixes in records:
        lines.append("")
        lines.append("[%s.%d]" % (scope, key))
        if title:
            lines.append("title = %s" % _toml_str(title))
        for field, value, why in fixes:
            path = "%s.%d.%s" % (scope, key, field)
            lines.append("")
            lines.append("[%s]" % path)
            if why:
                lines.append("why = %s" % _why(why))
            if isinstance(value, dict) and value and _big(value):
                lines.append("")
                lines.append("[%s.value]" % path)
                _table(lines, path + ".value", value)
            elif isinstance(value, list) and value and all(isinstance(x, dict) for x in value) \
                    and any(_big(x) for x in value):
                for x in value:
                    lines.append("")
                    lines.append("[[%s.value]]" % path)
                    _table(lines, path + ".value", x)
            else:
                lines.append("value = %s" % _value(value))
    for value, why in chains or []:
        lines.append("")
        lines.append("[[chain]]")
        if why:
            lines.append("why = %s" % _why(why))
        _table(lines, "chain", value)
    return "\n".join(lines) + "\n"
