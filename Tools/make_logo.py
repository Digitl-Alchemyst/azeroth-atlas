import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

S = 2048
C = S / 2
OUT = sys.argv[1]

def radial(size, cx, cy, r, inner, outer):
    y, x = np.mgrid[0:size, 0:size]
    d = np.clip(np.hypot(x - cx, y - cy) / r, 0, 1)[..., None]
    a = np.array(inner, float); b = np.array(outer, float)
    return Image.fromarray((a + (b - a) * d).astype(np.uint8), "RGB")

def disk_mask(r, cx=C, cy=C):
    m = Image.new("L", (S, S), 0)
    ImageDraw.Draw(m).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    return m

img = radial(S, C, C * 0.9, S * 0.75, (30, 46, 64), (8, 12, 20)).convert("RGBA")

R = S * 0.385          # globe radius
RING_IN, RING_OUT = R, S * 0.455

# --- bezel shadow
sh = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(sh).ellipse([C - RING_OUT, C - RING_OUT + 30, C + RING_OUT, C + RING_OUT + 30], fill=(0, 0, 0, 170))
img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(40)))

# --- gold bezel (radial-ish gold gradient, lit from top-left)
gold = radial(S, C * 0.7, C * 0.6, S * 0.9, (246, 214, 140), (120, 80, 30)).convert("RGBA")
ring = Image.new("L", (S, S), 0)
dr = ImageDraw.Draw(ring)
dr.ellipse([C - RING_OUT, C - RING_OUT, C + RING_OUT, C + RING_OUT], fill=255)
dr.ellipse([C - RING_IN, C - RING_IN, C + RING_IN, C + RING_IN], fill=0)
img.paste(gold, (0, 0), ring)

d = ImageDraw.Draw(img)
dark = (70, 45, 15, 255)
# bezel edge lines
for rr, w in ((RING_OUT, 10), (RING_IN, 10), ((RING_IN + RING_OUT) / 2 + 26, 5)):
    d.ellipse([C - rr, C - rr, C + rr, C + rr], outline=dark, width=w)
# ticks
mid_r = (RING_IN + RING_OUT) / 2 + 26
for i in range(72):
    a = math.radians(i * 5)
    long_ = i % 9 == 0
    r1 = RING_IN + 8
    r2 = mid_r - (0 if long_ else 30)
    w = 10 if long_ else 5
    d.line([(C + r1 * math.cos(a), C + r1 * math.sin(a)), (C + r2 * math.cos(a), C + r2 * math.sin(a))], fill=dark, width=w)
# small diamonds on the outer band at the 8 compass directions
for i in range(8):
    a = math.radians(i * 45 - 90)
    rr = (mid_r + RING_OUT) / 2
    px, py = C + rr * math.cos(a), C + rr * math.sin(a)
    k = 22 if i % 2 == 0 else 14
    ux, uy = math.cos(a), math.sin(a); vx, vy = -uy, ux
    d.polygon([(px + ux * k * 1.4, py + uy * k * 1.4), (px + vx * k, py + vy * k),
               (px - ux * k * 1.4, py - uy * k * 1.4), (px - vx * k, py - vy * k)], fill=dark)

# --- globe
globe = radial(S, C - R * 0.35, C - R * 0.4, R * 1.6, (40, 112, 138), (8, 34, 54)).convert("RGBA")
img.paste(globe, (0, 0), disk_mask(R - 4))

grid = Image.new("RGBA", (S, S), (0, 0, 0, 0))
g = ImageDraw.Draw(grid)
line = (150, 210, 220, 85)
for k in range(1, 6):                     # meridians
    rx = R * math.cos(k * math.pi / 12)
    g.ellipse([C - rx, C - R, C + rx, C + R], outline=line, width=5)
g.line([(C, C - R), (C, C + R)], fill=line, width=5)
for k in range(-5, 6):                    # parallels
    lat = k * math.pi / 12
    y = C + R * math.sin(lat)
    hw = R * math.cos(lat)
    g.line([(C - hw, y), (C + hw, y)], fill=line, width=5 if k else 7)
gm = Image.new("RGBA", (S, S), (0, 0, 0, 0))
gm.paste(grid, (0, 0), disk_mask(R - 4))
img.alpha_composite(gm)

# globe inner shading (rim darken + highlight)
y, x = np.mgrid[0:S, 0:S]
dist = np.hypot(x - C, y - C) / R
rim = (np.clip((dist - 0.7) / 0.3, 0, 1) ** 2 * 150).astype(np.uint8)
rim_l = Image.fromarray(rim, "L")
rim_img = Image.new("RGBA", (S, S), (0, 8, 16, 0)); rim_img.putalpha(rim_l)
rm = Image.new("RGBA", (S, S), (0, 0, 0, 0)); rm.paste(rim_img, (0, 0), disk_mask(R - 4))
img.alpha_composite(rm)
hl = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(hl).ellipse([C - R * 0.75, C - R * 0.85, C + R * 0.05, C - R * 0.2], fill=(255, 255, 255, 40))
img.alpha_composite(hl.filter(ImageFilter.GaussianBlur(60)))

# --- compass rose
def star(draw, length, width, angles, light, darkc, north=None):
    for i, deg in enumerate(angles):
        a = math.radians(deg)
        tip = (C + length * math.cos(a), C + length * math.sin(a))
        s1 = (C + width * math.cos(a - math.pi / 2), C + width * math.sin(a - math.pi / 2))
        s2 = (C + width * math.cos(a + math.pi / 2), C + width * math.sin(a + math.pi / 2))
        lc, dc = (north if (north and deg == -90) else (light, darkc))
        draw.polygon([(C, C), tip, s1], fill=lc)
        draw.polygon([(C, C), tip, s2], fill=dc)

main_angles = [-90, 0, 90, 180]
diag_angles = [-45, 45, 135, 225]
LM, WM = R * 0.98, R * 0.17
LD, WD = R * 0.62, R * 0.12

shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
sd = ImageDraw.Draw(shadow)
star(sd, LD, WD, diag_angles, (0, 0, 0, 200), (0, 0, 0, 200))
star(sd, LM, WM, main_angles, (0, 0, 0, 200), (0, 0, 0, 200))
shadow = shadow.filter(ImageFilter.GaussianBlur(24))
img.alpha_composite(shadow, (18, 30))

rose = ImageDraw.Draw(img)
def outline(length, width, angles):
    for deg in angles:
        a = math.radians(deg)
        tip = (C + length * math.cos(a), C + length * math.sin(a))
        s1 = (C + width * math.cos(a - math.pi / 2), C + width * math.sin(a - math.pi / 2))
        s2 = (C + width * math.cos(a + math.pi / 2), C + width * math.sin(a + math.pi / 2))
        rose.line([s1, tip, s2], fill=(60, 38, 12, 255), width=6, joint="curve")
        hub = R * 0.1
        rose.line([(C + hub * math.cos(a), C + hub * math.sin(a)), tip], fill=(60, 38, 12, 140), width=3)
star(rose, LD, WD, diag_angles, (236, 230, 214, 255), (150, 142, 128, 255))
outline(LD, WD, diag_angles)
star(rose, LM, WM, main_angles, (250, 218, 140, 255), (176, 124, 50, 255),
     north=((222, 70, 58, 255), (140, 32, 28, 255)))
outline(LM, WM, main_angles)

# hub
for rr, col in ((R * 0.10, (60, 38, 12, 255)), (R * 0.085, (246, 214, 140, 255)), (R * 0.04, (120, 80, 30, 255))):
    rose.ellipse([C - rr, C - rr, C + rr, C + rr], fill=col)

os.makedirs(OUT, exist_ok=True)
for size in (1024, 512):
    img.resize((size, size), Image.LANCZOS).convert("RGB").save(os.path.join(OUT, f"AzerothAtlas-Logo-{size}.png"), optimize=True)
img.resize((128, 128), Image.LANCZOS).convert("RGB").save(os.path.join(OUT, "preview-128.png"))
print("done")
