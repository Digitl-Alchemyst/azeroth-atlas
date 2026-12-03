"""Reading the game's map tiles and models (WMOs) for the cave tools:
gen_wmo_cave_maps.py (cave maps built from the game's minimap pictures) and
gen_cave_insides.py (cave doorways and which quests happen inside).

Client files come from wago.tools by FileDataID (wago.casc), kept in the
snapshot (snapshots/wago/<product>-<build>/casc/).

Coordinates. A map tile (ADT) is 1600/3 yards a side; the world's corner is
32 tiles from its middle. A model placed in a tile's _obj0 file (MODF) sits
at world X = MID - pos[2], Y = MID - pos[0], Z = pos[1], and its own
coordinates turn into the world's by (yaw + 180) degrees: the tile's axes run
opposite the world's. Checked on Shadow Hold (2026-12-03): 117 of
AzerothCore's spawns there stand on the model's floors, 0.0 yards off on
average.
"""
import math
import struct

import wago

ADT_YD = 1600 / 3    # yards per map tile
MID = 32 * ADT_YD    # map tile coordinates run from the world's corner
INDOOR, OUTDOOR = 0x2000, 0x8   # a model part's (group's) flags


def chunks(b):
    """(magic, data) for each chunk of a client file (magics are stored reversed)."""
    i = 0
    while i + 8 <= len(b):
        size = int.from_bytes(b[i + 4:i + 8], "little")
        yield b[i:i + 4][::-1].decode("latin-1"), b[i + 8:i + 8 + size]
        i += 8 + size


def tile_of(wx, wy):
    """The map tile (x, y) holding world X, Y."""
    return int(32 - wy / ADT_YD), int(32 - wx / ADT_YD)


def obj0(continent, tx, ty, version, download):
    """A map tile's _obj0 file (the models placed on it), or None."""
    name = "world/maps/%s/%s_%d_%d_obj0.adt" % (continent, continent, tx, ty)
    hits = [k for k, v in wago.files(name, "wowf", version, download).items() if v == name]
    return wago.casc(int(hits[0]), "wowf", version, download) if hits else None


def models_placed(adt):
    """Every model placement in an _obj0 file: [{uid, fdid or path, x, y, z, rot, scale}]."""
    names, offsets, out = b"", (), []
    for magic, d in chunks(adt or b""):
        if magic == "MWMO":
            names = d
        elif magic == "MWID":
            offsets = struct.unpack("<%dI" % (len(d) // 4), d)
        elif magic == "MODF":
            for k in range(len(d) // 64):
                e = struct.unpack_from("<II3f3f6fHHHH", d, k * 64)
                nid, uid, pos, rot, flags, scale = e[0], e[1], e[2:5], e[5:8], e[14], e[17]
                p = {"uid": uid, "x": MID - pos[2], "y": MID - pos[0], "z": pos[1], "rot": rot, "scale": scale / 1024}
                if flags & 0x8:
                    p["fdid"] = nid
                else:
                    o = offsets[nid]
                    p["path"] = names[o:names.index(b"\0", o)].decode("latin-1").lower().replace("\\", "/")
                out.append(p)
    return out


class Placement:
    """A model placed in the world: turns its coordinates into the world's and back."""

    def __init__(self, p):
        self.p = p
        if abs(p["rot"][0]) > 1 or abs(p["rot"][2]) > 1 or abs(p["scale"] - 1) > 0.01:
            raise ValueError("placement %d is tilted or scaled (%s, %s)" % (p["uid"], p["rot"], p["scale"]))
        a = math.radians(p["rot"][1] + 180)
        self.ca, self.sa = math.cos(a), math.sin(a)

    def world(self, lx, ly, lz=0.0):
        p = self.p
        return p["x"] + self.ca * lx - self.sa * ly, p["y"] + self.sa * lx + self.ca * ly, p["z"] + lz

    def local(self, wx, wy, wz=0.0):
        p = self.p
        dx, dy = wx - p["x"], wy - p["y"]
        return self.ca * dx + self.sa * dy, -self.sa * dx + self.ca * dy, wz - p["z"]


def wmo_root(b):
    """A model's root file: wmoId, its parts (groups: flags, box in model
    coordinates), their files, and its portals (the openings between parts:
    vertices and the parts on each side)."""
    out = {"groups": [], "files": (), "portals": []}
    verts, refs = [], []
    for magic, d in chunks(b):
        if magic == "MOHD":
            out["wmoId"] = struct.unpack_from("<I", d, 32)[0]
        elif magic == "MOGI":
            for k in range(len(d) // 32):
                flags, *box, _ = struct.unpack_from("<I6fi", d, k * 32)
                out["groups"].append({"flags": flags, "box": box})
        elif magic == "GFID":
            out["files"] = struct.unpack("<%dI" % (len(d) // 4), d)
        elif magic == "MOPT":
            out["portals"] = [{"first": s, "count": c, "groups": set()}
                              for s, c, *_ in (struct.unpack_from("<HH4f", d, k * 20) for k in range(len(d) // 20))]
        elif magic == "MOPV":
            f = struct.unpack("<%df" % (len(d) // 4), d)
            verts = [f[i:i + 3] for i in range(0, len(f), 3)]
        elif magic == "MOPR":
            # Each part lists the portals out of it, naming the part on the
            # other side; a portal is listed by both its parts.
            refs = [struct.unpack_from("<HHhH", d, k * 8) for k in range(len(d) // 8)]
    for portal_i, group, _, _ in refs:
        if portal_i < len(out["portals"]):
            out["portals"][portal_i]["groups"].add(group)
    for pt in out["portals"]:
        vs = verts[pt["first"]:pt["first"] + pt["count"]]
        pt["centre"] = tuple(sum(v[k] for v in vs) / max(1, len(vs)) for k in range(3))
    return out


def wmo_floors(b):
    """A part file's up-facing triangles: [(a, b, c)] in model coordinates."""
    verts, idx = None, None
    for magic, d in chunks(b):
        if magic != "MOGP":
            continue
        for m2, d2 in chunks(d[68:]):
            if m2 == "MOVT":
                f = struct.unpack("<%df" % (len(d2) // 4), d2)
                verts = [f[i:i + 3] for i in range(0, len(f), 3)]
            elif m2 == "MOVI":
                idx = struct.unpack("<%dH" % (len(d2) // 2), d2)
            elif m2 == "MOVX":
                idx = struct.unpack("<%dI" % (len(d2) // 4), d2)
    out = []
    for t in range(len(idx or ()) // 3):
        a, b2, c = (verts[idx[3 * t + k]] for k in range(3))
        ux, uy, uz = b2[0] - a[0], b2[1] - a[1], b2[2] - a[2]
        wx, wy, wz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
        nx, ny, nz = uy * wz - uz * wy, uz * wx - ux * wz, ux * wy - uy * wx
        n = math.sqrt(nx * nx + ny * ny + nz * nz)
        if n > 0 and nz / n >= 0.6:
            out.append((a, b2, c))
    return out


def doorways(root):
    """The model's ways out: the centres (model coordinates) of the portals
    between an indoor part and an outdoor one. That's where the game's
    indoors flag flips, which is what the addon's cave-mouth recorder
    marks too."""
    g = root["groups"]
    out = []
    for pt in root["portals"]:
        kinds = {("in" if g[i]["flags"] & INDOOR else "out") for i in pt["groups"] if i < len(g)}
        if kinds == {"in", "out"}:
            out.append(pt["centre"])
    return out


def inside_part(root, lx, ly, lz, margin=1.0):
    """The indoor part whose box holds model point lx, ly, lz (give or take
    `margin` yards round it and 2 below), or None. A spawn standing in the
    cave is inside one; one on the ground above it is over every part's
    ceiling."""
    best = None
    for i, info in enumerate(root["groups"]):
        if not info["flags"] & INDOOR:
            continue
        b = info["box"]
        if (b[0] - margin <= lx <= b[3] + margin and b[1] - margin <= ly <= b[4] + margin
                and b[2] - 2 <= lz <= b[5]):
            vol = (b[3] - b[0]) * (b[4] - b[1]) * (b[5] - b[2])
            if best is None or vol < best[1]:
                best = (i, vol)
    return best and best[0]
