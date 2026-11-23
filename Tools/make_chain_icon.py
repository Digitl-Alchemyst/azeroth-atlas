"""Draws Gfx/QuestChain.tga: a small two-link chain, silver with a dark
outline, for the quest list / tracker's "this quest's chain leads to a
dungeon" flag (2026-11-19). Our own art - no image library needed.

    python Tools/make_chain_icon.py
"""
import math
import os
import struct

SIZE = 32
SS = 4                      # supersampling per axis
ANGLE = math.radians(-45)   # links run bottom-left to top-right

# Each link: a stadium ring. centre (cx, cy) in the unrotated frame, half
# length of the straight part, outer and inner radius.
LINKS = [(-6.6, 0.0), (6.6, 0.0)]
HALF = 3.4
R_OUT = 4.7
R_IN = 2.3
OUTLINE = 1.3


def seg_dist(px, py, cx, cy):
    """Distance from (px, py) to the link's centre segment."""
    x = min(max(px - cx, -HALF), HALF)
    return math.hypot(px - cx - x, py - cy)


def sample(px, py):
    """(r, g, b, a) at a point of the unrotated frame, origin = icon centre."""
    best = None
    for i, (cx, cy) in enumerate(LINKS):
        d = seg_dist(px, py, cx, cy)
        if R_IN <= d <= R_OUT:
            # Interlock: the right link is on top where y < 0, under where y > 0.
            on_top = (i == 1) == (py < 0)
            mid = (R_IN + R_OUT) / 2
            t = abs(d - mid) / ((R_OUT - R_IN) / 2)
            light = 0.95 - 0.45 * t * t
            # A little light from the top left.
            light += 0.08 * (-(px + py) / 12)
            light = max(0.35, min(1.0, light))
            c = (light * 0.92, light * 0.94, light)
            if best is None or on_top:
                best = c + (1.0,)
    if best:
        return best
    for cx, cy in LINKS:
        d = seg_dist(px, py, cx, cy)
        if R_IN - OUTLINE <= d <= R_OUT + OUTLINE:
            return (0.05, 0.05, 0.07, 0.85)
    return (0, 0, 0, 0)


def render():
    ca, sa = math.cos(-ANGLE), math.sin(-ANGLE)
    pixels = []
    for y in range(SIZE):
        for x in range(SIZE):
            acc = [0.0, 0.0, 0.0, 0.0]
            for sy in range(SS):
                for sx in range(SS):
                    ux = x + (sx + 0.5) / SS - SIZE / 2
                    uy = y + (sy + 0.5) / SS - SIZE / 2
                    rx, ry = ux * ca - uy * sa, ux * sa + uy * ca
                    r, g, b, a = sample(rx, ry)
                    acc[0] += r * a
                    acc[1] += g * a
                    acc[2] += b * a
                    acc[3] += a
            n = SS * SS
            a = acc[3] / n
            if a > 0:
                r, g, b = (acc[i] / acc[3] for i in range(3))
            else:
                r = g = b = 0
            pixels.append((r, g, b, a))
    return pixels


def write_tga(path, pixels):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    body = bytearray()
    for r, g, b, a in pixels:
        body += bytes((round(b * 255), round(g * 255), round(r * 255), round(a * 255)))
    with open(path, "wb") as f:
        f.write(header + bytes(body))


if __name__ == "__main__":
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Gfx", "QuestChain.tga")
    write_tga(os.path.normpath(out), render())
    print("wrote", os.path.normpath(out))
