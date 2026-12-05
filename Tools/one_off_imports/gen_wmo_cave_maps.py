"""Build cave maps for open-world caves Blizzard never drew one for, from the
game's own indoor minimap pictures. Writes Map/Data/CaveMapsBuilt.lua (added
to AzerothAtlas.CaveMaps) and the art in Gfx/Caves/<Key>/.

2026-12-03 (user: Felwood's Shadow Hold "should have a cave map", two quests
down there: Dousing the Flames of Protection and A Strange Red Key). The
Blizzard cave maps (gen_cave_maps.py) exist only where Blizzard drew one, and
nobody drew Shadow Hold: no art in Forever's files, no map in MoP Classic's
tables. What every indoor place does have is its minimap, the pictures the
minimap shows while you're inside, one set per part of the cave model
(world/minimaps/wmo/<model>_<part>_<x>_<y>.blp).

How a cave is built (all from Forever's own client files, by wago.tools):
  1. Where the model sits. The map tile under the cave mouth (its ADT
     _obj0 file) lists every model placed there (MODF: file id, position,
     rotation). The cave is the one using the cave's model file, nearest
     the mouth.
  2. The model (WMO root file): its parts ("groups"), each part's box
     (MOGI) and their files (GFID).
  3. The minimap pictures. Each indoor part has its own set, at 2 pixels
     per yard. A set is drawn from the part box's bottom-left corner
     (model x to the right, y up) in 256-pixel tiles counted from there;
     a small part gets one smaller picture. Laid together they make the
     cave in the model's own coordinates. Checked on Shadow Hold against
     a drawing of the model's own floors: they match.
  4. Into the world. world = position + the model's coordinates turned by
     (yaw + 180) degrees. The 180 is there because the map tile's axes run
     opposite the world's (x = 17066.67 - world Y, z = 17066.67 -
     world X). Checked on Shadow Hold: 117 of AzerothCore's creature and
     object spawns there stand on its floors, 0.0 yards off on average.
     No other turn fits (5 at most).
  5. Levels. The model's floors in a 2-yard grid. Where two walkable
     floors lie over each other more than LEVEL_GAP yards apart, one
     level is over another. This is reported, so a cave that winds back
     under itself can get one map per level. Shadow Hold: 7.5% of its
     floor, and all of it is bridges over its two underground rivers and
     the stair at the mouth. So it's one map, like the minimap's own.
  6. The art. Turned north-up at 2 pixels per yard, with a dark edge
     around the cave so it reads over the zone map, and cut into
     256-pixel tiles (<key>1_<n>.tga, numbered row by row). Tiles with
     nothing in them aren't written; they're listed in `empty`. The
     rectangle in zone percent comes from Forever's own zone rectangle,
     as for the Blizzard caves.
  7. The cave's footprint, `mask`: MASK_YD-yard cells holding cave art,
     with no slack added. The engine uses it twice. The player counts as
     inside only on it, give or take MASK_SLACK cells (8 yards round its
     edge and doorway). Without it, being indoors anywhere in the rectangle
     (Jaedenar's ruins are over Shadow Hold) would bring the cave up. And
     an item that drops in the cave is shaded on the cave's own cells
     instead of in round patches over the rock (the Blood Red Key, user
     2026-12-03: "refine its shade area to closer match the cave").
It then prints which of the quest database's points in the rectangle land
on the cave. --preview <png> draws them on the art.

Run:  python Tools/one_off_imports/gen_wmo_cave_maps.py   (needs Pillow and numpy)
Reads the snapshot (snapshots/wago/wowf-<build>/: files-*.json, and casc/
for the client files); nothing is downloaded.
      python Tools/one_off_imports/gen_wmo_cave_maps.py --download
fetches what the pinned build's snapshot lacks (a new cave in CAVES: about
4 MB a cave). Unlike the other tools it doesn't move to a newer build.
      python Tools/one_off_imports/gen_wmo_cave_maps.py --near 1448 39.1 59.4
lists the models placed near a spot (zone, x, y), nearest first, to name
a new cave's "model" in CAVES. Builds nothing.
How to add a cave: Docs/Architecture/12-Cave-Maps.md.
"""
import io
import math
import re
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

import wago
import wmo
from wmo import wmo_floors, wmo_root

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "Map" / "Data" / "CaveMapsBuilt.lua"
GFX = ROOT / "Gfx" / "Caves"
GFX_GAME = "Interface\\AddOns\\AzerothAtlas\\Gfx\\Caves"
DOWNLOAD = "--download" in sys.argv
PREVIEW = sys.argv[sys.argv.index("--preview") + 1] if "--preview" in sys.argv else None
NEAR = sys.argv[sys.argv.index("--near") + 1:sys.argv.index("--near") + 4] if "--near" in sys.argv else None
NEAR_YD = 300          # --near lists models this close
CAVE_MODELS = "world/wmo/dungeon/md_"   # where the open-world caves' and mines' models are
CONTINENTS = {0: "azeroth", 1: "kalimdor"}

# The caves to build. key: the art folder and the cave's id; zone: Forever
# uiMap; continent: the map tiles' folder; model: the cave's WMO; mouth:
# zone percent of its way in (picks the right copy of a model used twice,
# and becomes its cave exit).
CAVES = [
    {
        "key": "ShadowHold", "name": "Shadow Hold", "zone": 1448, "continent": "kalimdor",
        "model": "world/wmo/dungeon/md_barrowdens/barrowdens_c.wmo",
        # Where the user stood in its doorway (screenshot 2026-12-03,
        # Felwood 35.37, 58.44); the model's own origin is 3 yards off.
        "mouth": (35.37, 58.44),
    },
    {
        # 2026-12-03 (user: "try running it on the cave near by shring of
        # the decieveer"; its way in "is at 39.1 59.3", then "maybe more
        # 39.1 59.6"). A one-room barrow den beside Shadow Hold's mouth.
        "key": "ShrineOfTheDeceiver", "name": "Shrine of the Deceiver", "zone": 1448, "continent": "kalimdor",
        "model": "world/wmo/dungeon/md_barrowdensonerm/corruptbarrowdensoneroom.wmo",
        "mouth": (39.1, 59.3),
    },
    {
        # 2026-12-03 (user: "FOR FELWOOD RUN CAV MAPPING FOR IRON TREE
        # CAVERN"). Irontree Woods, north Felwood. Forever's tables give the
        # area "Irontree Cavern" (1768) to model id 1552, this model, placed
        # once in Felwood (55.75, 17.51). Mouth: the model's one doorway
        # (wmo.doorways), not yet stood in.
        "key": "IrontreeCavern", "name": "Irontree Cavern", "zone": 1448, "continent": "kalimdor",
        "model": "world/wmo/dungeon/md_mountaincave/md_mushroomcave05.wmo",
        "mouth": (56.27, 17.37),
    },
]

PX = 2               # pixels per yard: the minimap pictures' own scale
TILE_PX = 256
LEVEL_GAP = 10       # yards between floors that make a level over another
HALO_YD = 6          # the dark edge around the cave
MASK_YD = 4          # footprint cells
MASK_SLACK = 2       # cells round the footprint that still count as inside (MinimapEngine's CAVE_MASK_SLACK)
ART_ALPHA = 16       # alpha above which a pixel is cave


def build():
    """Always the pinned build: --download here only fills the snapshot."""
    return wago.PINNED["wowf"]


def files(search, version):
    return wago.files(search, "wowf", version, DOWNLOAD)


def casc(fdid, version):
    return wago.casc(fdid, "wowf", version, DOWNLOAD)


def zone_rect(zone, version):
    """(continent map id, world X min, Y min, X max, Y max) of a zone."""
    for r in wago.table("UiMapAssignment", "wowf", version, DOWNLOAD):
        if r["UiMapID"] == str(zone) and (r["UiMin_0"], r["UiMin_1"], r["UiMax_0"], r["UiMax_1"]) == ("0", "0", "1", "1"):
            return (int(r["MapID"]), float(r["Region_0"]), float(r["Region_1"]),
                    float(r["Region_3"]), float(r["Region_4"]))
    raise SystemExit("no world rectangle for zone %s" % zone)


def zone_converters(zone, version):
    """to_world(x, y) and to_pct(wx, wy) between a zone's percent and the world."""
    _, zx0, zy0, zx1, zy1 = zone_rect(zone, version)

    def to_world(px, py):
        return zx1 - py / 100 * (zx1 - zx0), zy1 - px / 100 * (zy1 - zy0)

    def to_pct(wx, wy):
        return 100 * (zy1 - wy) / (zy1 - zy0), 100 * (zx1 - wx) / (zx1 - zx0)
    return to_world, to_pct


def find_placement(cave, version):
    """Step 1: the cave model's placement nearest its mouth, in the mouth's
    map tile (a model is listed in every tile it reaches) or one next to it.
    Returns (wmo.Placement, model file id)."""
    to_world, _ = zone_converters(cave["zone"], version)
    model_path = cave["model"].lower()
    model_fdid = next(int(k) for k, v in files(model_path, version).items() if v == model_path)
    mx, my = to_world(*cave["mouth"])
    tx, ty = wmo.tile_of(mx, my)
    found = []
    for dx, dy in [(0, 0)] + [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1) if (a, b) != (0, 0)]:
        for p in wmo.models_placed(wmo.obj0(cave["continent"], tx + dx, ty + dy, version, DOWNLOAD)):
            if p.get("fdid") == model_fdid or p.get("path") == model_path:
                found.append(p)
        if found:
            break
    if not found:
        raise SystemExit("%s: its model isn't placed near %s" % (cave["name"], cave["mouth"]))
    p = min(found, key=lambda p: (p["x"] - mx) ** 2 + (p["y"] - my) ** 2)
    try:
        return wmo.Placement(p), model_fdid
    except ValueError as e:
        raise SystemExit("%s: %s; the top-down turn below doesn't handle that" % (cave["name"], e))


def levels_report(tris):
    """Share of the floor (2-yard cells) with another floor LEVEL_GAP+ yards above or below."""
    cells = {}
    for a, b, c in tris:
        det = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if det == 0:
            continue
        for ix in range(math.floor(min(a[0], b[0], c[0]) / 2), math.ceil(max(a[0], b[0], c[0]) / 2)):
            for iy in range(math.floor(min(a[1], b[1], c[1]) / 2), math.ceil(max(a[1], b[1], c[1]) / 2)):
                px, py = ix * 2 + 1, iy * 2 + 1
                l1 = ((b[1] - c[1]) * (px - c[0]) + (c[0] - b[0]) * (py - c[1])) / det
                l2 = ((c[1] - a[1]) * (px - c[0]) + (a[0] - c[0]) * (py - c[1])) / det
                if min(l1, l2, 1 - l1 - l2) >= -0.02:
                    cells.setdefault((ix, iy), []).append(l1 * a[2] + l2 * b[2] + (1 - l1 - l2) * c[2])
    stacked = [k for k, zs in cells.items()
               if any(b - a > LEVEL_GAP for a, b in zip(sorted(zs), sorted(zs)[1:]))]
    return len(cells), stacked


def quest_points(zone):
    """The quest database's points in a zone: [(quest id, title, what, x, y)]."""
    data = ROOT / "Quest" / "Data"
    titles, out = {}, []
    pat = re.compile(r'"([^"|]*)\|%d\|\d+\|([\d.]+)\|([\d.]+)' % zone)
    for p in sorted(data.glob("QuestDB[0-9]*.lua")):
        for line in p.read_text(encoding="utf-8").splitlines():
            m = re.match(r'\[(\d+)\]=\{Quest="([^|"]*)', line)
            if not m:
                continue
            qid = int(m.group(1))
            titles[qid] = m.group(2)
            for what, x, y in pat.findall(line):
                out.append((qid, m.group(2), what, float(x), float(y)))
    spots = re.compile(r"%d:([\d.,;]+)" % zone)
    for name in ("QuestDBRules.lua", "QuestDBRoutes.lua"):
        for line in (data / name).read_text(encoding="utf-8").splitlines():
            m = re.match(r"\[(\d+)\]=", line)
            if not m:
                continue
            qid = int(m.group(1))
            what = "drop" if name == "QuestDBRules.lua" else "route"
            for s in spots.findall(line):
                for xy in s.strip(";").split(";"):
                    x, y = xy.split(",")
                    out.append((qid, titles.get(qid, "?"), what, float(x), float(y)))
    return out


def make_cave(cave, version):
    to_world, to_pct = zone_converters(cave["zone"], version)

    # 1. The placement.
    pl, model_fdid = find_placement(cave, version)
    px0, py0, pz0, uid = pl.p["x"], pl.p["y"], pl.p["z"], pl.p["uid"]
    mx, my = to_world(*cave["mouth"])
    print("%s: model %d placed at %.1f, %.1f, %.1f (uid %d), yaw %.1f, %.0f yards from the mouth"
          % (cave["name"], model_fdid, px0, py0, pz0, uid, pl.p["rot"][1], math.hypot(px0 - mx, py0 - my)))
    ca, sa = pl.ca, pl.sa
    model_path = cave["model"].lower()

    def world(lx, ly):
        return px0 + ca * lx - sa * ly, py0 + sa * lx + ca * ly

    # 2. The model.
    root = wmo_root(casc(model_fdid, version))
    indoor = [g for g, info in enumerate(root["groups"]) if info["flags"] & 0x2000]

    # 5. Levels (from the indoor parts' floors).
    tris = []
    for g in indoor:
        tris += wmo_floors(casc(root["files"][g], version))
    n_cells, stacked = levels_report(tris)
    print("  levels: %.1f%% of the floor has another %d+ yards above or below it"
          % (100 * len(stacked) / max(1, n_cells), LEVEL_GAP))

    # 3. The minimap pictures, laid out in model coordinates.
    base = "world/minimaps/wmo/" + model_path[len("world/wmo/"):-len(".wmo")] + "_"
    tiles = []
    for k, v in files(base, version).items():
        m = re.fullmatch(re.escape(base) + r"(\d{3})_(\d{2})_(\d{2})\.blp", v)
        if m:
            tiles.append((int(m.group(1)), int(m.group(2)), int(m.group(3)), int(k)))
    if not tiles:
        raise SystemExit("%s: no minimap pictures under %s" % (cave["name"], base))
    placed = []
    for g, bx, by, fdid in sorted(tiles):
        im = Image.open(io.BytesIO(casc(fdid, version))).convert("RGBA")
        box = root["groups"][g]["box"]
        left, bottom = box[0] + bx * TILE_PX / PX, box[1] + by * TILE_PX / PX
        placed.append((im, left, bottom + im.size[1] / PX))
    lx0 = math.floor(min(p[1] for p in placed))
    ly1 = math.ceil(max(p[2] for p in placed))
    lx1 = math.ceil(max(p[1] + p[0].size[0] / PX for p in placed))
    ly0 = math.floor(min(p[2] - p[0].size[1] / PX for p in placed))
    local = Image.new("RGBA", ((lx1 - lx0) * PX, (ly1 - ly0) * PX), (0, 0, 0, 0))
    for im, left, top in placed:
        local.alpha_composite(im, (round((left - lx0) * PX), round((ly1 - top) * PX)))
    print("  %d minimap pictures over %d indoor parts" % (len(tiles), len({t[0] for t in tiles})))

    # 6. North-up in the world: the cave's extent, a margin, whole tiles.
    alpha = np.asarray(local)[:, :, 3]
    vs, us = np.nonzero(alpha > ART_ALPHA)
    wx, wy = world(lx0 + us / PX, ly1 - vs / PX)
    margin = HALO_YD + 4
    north, south = wx.max() + margin, wx.min() - margin
    west, east = wy.max() + margin, wy.min() - margin
    cols = math.ceil((west - east) * PX / TILE_PX)
    rows = math.ceil((north - south) * PX / TILE_PX)
    w_yd, h_yd = cols * TILE_PX / PX, rows * TILE_PX / PX
    west += (w_yd - (west - east)) / 2
    north += (h_yd - (north - south)) / 2
    # output pixel (u, v) -> world (north - v/PX, west - u/PX) -> model -> local picture pixel
    a0, b0 = north - px0, west - py0
    affine = (-sa, -ca, PX * (ca * a0 + sa * b0 - lx0), ca, -sa, PX * (ly1 + sa * a0 - ca * b0))
    size = (cols * TILE_PX, rows * TILE_PX)
    art = local.convert("RGBa").transform(size, Image.Transform.AFFINE, affine, Image.Resampling.BICUBIC).convert("RGBA")
    cave_px = np.asarray(art)[:, :, 3] > ART_ALPHA
    halo = Image.fromarray((cave_px * 255).astype(np.uint8))
    halo = halo.filter(ImageFilter.MaxFilter(2 * (HALO_YD * PX // 2) + 1)).filter(ImageFilter.MaxFilter(2 * (HALO_YD * PX // 2) + 1))
    halo = halo.filter(ImageFilter.GaussianBlur(HALO_YD * PX / 3))
    out = Image.new("RGBA", size, (8, 6, 4, 0))
    out.putalpha(halo.point(lambda v: int(v * 0.8)))
    out.alpha_composite(art)

    folder = GFX / cave["key"]
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob("*.tga"):
        old.unlink()
    stem = cave["key"].lower() + "1"
    empty = []
    for i in range(cols * rows):
        r, c = divmod(i, cols)
        tile = out.crop((c * TILE_PX, r * TILE_PX, (c + 1) * TILE_PX, (r + 1) * TILE_PX))
        if np.asarray(tile)[:, :, 3].max() == 0:
            empty.append(i + 1)
        else:
            tile.save(folder / ("%s_%d.tga" % (stem, i + 1)), orientation=1)
    print("  art: %d x %d tiles (%d empty, not written) -> %s" % (cols, rows, len(empty), folder.relative_to(ROOT)))

    # 7. The footprint, MASK_YD-yard cells holding cave art.
    cell = MASK_YD * PX
    mc, mr = size[0] // cell, size[1] // cell
    grid = cave_px[:mr * cell, :mc * cell].reshape(mr, cell, mc, cell).any(axis=(1, 3))
    mask = ["".join("#" if v else "." for v in row) for row in grid]

    l, t = to_pct(north, west)
    r_, b = to_pct(north - h_yd, west - w_yd)
    rect = (round(l, 3), round(t, 3), round(r_, 3), round(b, 3))

    # The quest points in the rectangle: on the cave (as the engine
    # counts it, with MASK_SLACK) or off it.
    def on_mask(x, y):
        fx, fy = (x - rect[0]) / (rect[2] - rect[0]), (y - rect[1]) / (rect[3] - rect[1])
        if not (0 <= fx < 1 and 0 <= fy < 1):
            return None
        i, j = int(fx * mc), int(fy * mr)
        return bool(grid[max(0, j - MASK_SLACK):j + MASK_SLACK + 1, max(0, i - MASK_SLACK):i + MASK_SLACK + 1].any())

    on, off = [], []
    for q in quest_points(cave["zone"]):
        hit = on_mask(q[3], q[4])
        if hit is not None:
            (on if hit else off).append(q)
    print("  quest points in the rectangle: %d on the cave, %d off it (outdoors over it)" % (len(on), len(off)))
    for qid in sorted({q[0] for q in on}):
        mine = [q for q in on if q[0] == qid]
        print("    on  %d %s: %s" % (qid, mine[0][1], ", ".join(sorted({q[2] for q in mine}))))

    if PREVIEW:
        prev = Image.new("RGBA", size, (40, 60, 40, 255))
        prev.alpha_composite(out)
        d = ImageDraw.Draw(prev)
        for q in on + off:
            u = (q[3] - rect[0]) / (rect[2] - rect[0]) * size[0]
            v = (q[4] - rect[1]) / (rect[3] - rect[1]) * size[1]
            col = {"drop": (255, 80, 80), "route": (80, 200, 255)}.get(q[2], (255, 220, 0))
            if q not in on:
                col = (150, 150, 150)
            d.ellipse((u - 5, v - 5, u + 5, v + 5), outline=col, width=2)
        mu = (cave["mouth"][0] - rect[0]) / (rect[2] - rect[0]) * size[0]
        mv = (cave["mouth"][1] - rect[1]) / (rect[3] - rect[1]) * size[1]
        d.rectangle((mu - 6, mv - 6, mu + 6, mv + 6), outline=(0, 255, 0), width=3)
        prev.save(PREVIEW)
        print("  preview ->", PREVIEW)

    return {"key": cave["key"], "name": cave["name"], "zone": cave["zone"], "art": GFX_GAME + "\\" + cave["key"] + "\\" + stem,
            "rect": rect, "cols": cols, "rows": rows, "empty": empty, "mask": mask, "uid": uid, "model": cave["model"]}


def near(zone, x, y, version):
    """--near: every model placed within NEAR_YD yards of zone percent x, y,
    nearest first, named where it's one of the caves' and mines' models
    (CAVE_MODELS). The one at the cave's mouth is the cave."""
    cont, *_ = zone_rect(zone, version)
    to_world, to_pct = zone_converters(zone, version)
    mx, my = to_world(x, y)
    tx, ty = wmo.tile_of(mx, my)
    names = files(CAVE_MODELS, version)
    seen, missing = {}, 0
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            try:
                adt = wmo.obj0(CONTINENTS[cont], tx + dx, ty + dy, version, DOWNLOAD)
            except SystemExit:
                if (dx, dy) == (0, 0):
                    raise
                missing += 1      # a tile next to it the snapshot hasn't got
                continue
            for p in wmo.models_placed(adt):
                d = math.hypot(p["x"] - mx, p["y"] - my)
                if d <= NEAR_YD:
                    seen[p["uid"]] = (d, p)
    print("models within %d yards of %s %.2f, %.2f:" % (NEAR_YD, zone, x, y))
    if missing:
        print("  (%d map tiles next to it aren't in the snapshot: --download looks there too)" % missing)
    for d, p in sorted(seen.values(), key=lambda e: e[0]):
        px, py = to_pct(p["x"], p["y"])
        name = p.get("path") or names.get(p.get("fdid")) or "file %s (not under %s)" % (p.get("fdid"), CAVE_MODELS)
        print("  %4d yd  at %.2f, %.2f  %s" % (d, px, py, name))


def main():
    version = build()
    print("Forever", version, "(downloading what's missing)" if DOWNLOAD else "(snapshot)")
    if NEAR:
        return near(int(NEAR[0]), float(NEAR[1]), float(NEAR[2]), version)
    built = [make_cave(c, version) for c in CAVES]

    def q(s):
        return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'

    lines = [
        "---------------------------------------------------------------------------------------",
        "-- Azeroth Atlas | Map/Data/CaveMapsBuilt.lua",
        "--",
        "-- GENERATED by Tools/one_off_imports/gen_wmo_cave_maps.py (see its header). Do not edit by",
        "-- hand - re-run the tool. Caves Blizzard drew no map for, made from the game's own indoor",
        "-- minimap pictures (2026-12-03); added to the Blizzard ones (Map/Data/CaveMaps.lua) and",
        "-- read by Map/MinimapEngine.lua the same way.",
        f"-- Forever build {version}.",
        "--   { id, zone = Forever uiMap, name, floor, art = tile path without \"_n\",",
        "--     l, t, r, b = zone percent, cols x rows = 256-pixel tiles filling the rectangle,",
        "--     empty = tiles with nothing in them (not shipped),",
        f"--     mask = the cave's footprint: rows of {MASK_YD}-yard cells over the rectangle, \"#\" = cave art",
        f"--     (the engine adds {MASK_SLACK} cells of slack where it asks whether you're inside) }}",
        "---------------------------------------------------------------------------------------",
        "",
        "local AzerothAtlas = _G.AzerothAtlas",
        "local caves = AzerothAtlas.CaveMaps or {}",
        "AzerothAtlas.CaveMaps = caves",
    ]
    for c in built:
        l, t, r, b = c["rect"]
        lines.append(f"-- {c['model']}, placement {c['uid']}")
        lines.append(f"caves[#caves + 1] = {{ id = {q(c['key'])}, zone = {c['zone']}, name = {q(c['name'])}, floor = nil,")
        lines.append(f"\tart = {q(c['art'])},")
        lines.append(f"\tl = {l:g}, t = {t:g}, r = {r:g}, b = {b:g},")
        lines.append(f"\tcols = {c['cols']}, rows = {c['rows']}, empty = {{ {', '.join(map(str, c['empty']))} }},")
        lines.append("\tmask = {")
        for row in c["mask"]:
            lines.append(f"\t\t\"{row}\",")
        lines.append("\t},")
        lines.append("}")
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")
    print(f"{len(built)} built cave map(s) -> {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
