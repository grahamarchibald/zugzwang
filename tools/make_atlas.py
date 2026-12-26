#!/usr/bin/env python3
"""The title screen's map (0.72): an engraved atlas sheet of the game's coast and mountains, drawn from a height field.
Places follow the story's directions (the Abbey on the west coast, Dornfeld and the Eichwald inland to the east,
Eisenfurt upriver, the Aschenberg behind it). Written to assets/art/ui/brand/atlas.jpg, 2560 x 1440. A Gemini painting (art/gemini/brand/atlas.png, cut by tools/cut_icons.py)
replaces it. The middle is kept pale: the menu lies there.

    python3 tools/make_atlas.py
"""
import io
import math
import os

import cairosvg
import contourpy
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "art", "ui", "brand", "atlas.jpg")
FONTS = os.path.join(ROOT, "assets", "fonts")
W, H = 1280, 720          # drawn in these units, printed at 2x
INK, BROWN = "#2b221a", "#6b5236"
rng = np.random.default_rng(72)


def fbm(seed, octaves=5, base=5.0):
    r = np.random.default_rng(seed)
    out = np.zeros((H, W))
    for o in range(octaves):
        n = ndimage.gaussian_filter(r.standard_normal((H, W)), 150 / base / 2 ** o * 5, mode="reflect")
        out += n / n.std() * 0.5 ** o
    return out / out.std()


yy, xx = np.mgrid[0:H, 0:W].astype(float)


def bump(x, y, rx, ry, h):
    return h * np.exp(-(((xx - x) / rx) ** 2 + ((yy - y) / ry) ** 2))


# --- the land: sea in the west, a cliff cape in the north-west, a bay for the harbour, mountains north-east
coast = 235 + 70 * np.sin(yy / 95.0 + 0.6) + 30 * np.sin(yy / 37.0) - 60 * np.exp(-((yy - 190) / 70) ** 2) \
    + 70 * np.exp(-((yy - 420) / 45) ** 2)
height = (xx - coast) / 260.0
height = np.where(height > 0, 0.5 * np.tanh(height * 1.2), height)
height += 0.085 * fbm(3) + 0.02 * fbm(9, 5, 16)
height += bump(1075, 185, 105, 80, 1.05) + bump(985, 120, 130, 50, 0.3) + bump(1190, 260, 120, 90, 0.35) \
    + bump(560, 150, 110, 60, 0.34) + bump(880, 640, 150, 70, 0.22) + bump(300, 610, 60, 50, 0.12)
height -= bump(130, 610, 150, 110, 0.35)
height = ndimage.gaussian_filter(height, 1.6)
SEA = 0.0

parts = []


def add(s):
    parts.append(s)


def path(pts, close=False):
    return "M" + " L".join("%.1f %.1f" % (x, y) for x, y in pts) + (" Z" if close else "")


gen = contourpy.contour_generator(z=height)

# sea lines: the shore repeated outwards, fainter each time (the engraver's water)
dist = ndimage.distance_transform_edt(height < SEA)
dist = ndimage.gaussian_filter(dist, 1.5)
dg = contourpy.contour_generator(z=dist)
for i, d in enumerate([4, 8.5, 13.5, 19, 25.5, 33, 42, 53, 66]):
    for ln in dg.lines(d):
        if len(ln) > 14:
            add('<path d="%s" fill="none" stroke="#3f5d80" stroke-width="%.2f" opacity="%.2f"/>' % (path(ln[::2]), 0.75 - i * 0.045, 0.75 - i * 0.072))
# contour lines
for lv in np.arange(0.12, 1.7, 0.08):
    for ln in gen.lines(lv):
        if len(ln) > 30:
            heavy = round(lv / 0.08) % 4 == 0
            add('<path d="%s" fill="none" stroke="%s" stroke-width="%.2f" opacity="%.2f"/>' % (path(ln[::3]), BROWN, 0.8 if heavy else 0.45, 0.42 if heavy else 0.3))
for ln in gen.lines(SEA):
    if len(ln) > 20:
        add('<path d="%s" fill="none" stroke="%s" stroke-width="1.7" stroke-linejoin="round"/>' % (path(ln), INK))


def land(x, y):
    return 0 <= int(y) < H and 0 <= int(x) < W and height[int(y), int(x)] > SEA + 0.03


# --- rivers: smooth hand-set courses
RIVERS = [[(1040, 215), (1005, 262), (965, 300), (905, 318), (850, 330), (800, 372), (735, 392), (660, 388), (590, 410), (510, 408), (430, 420), (330, 424), (270, 418), (150, 420)],
          [(885, 600), (842, 560), (820, 500), (790, 440), (770, 392)], [(446, 170), (470, 225), (462, 300), (486, 360), (478, 410)]]


def smooth(pts, n=16):
    p = np.array([pts[0]] + list(pts) + [pts[-1]], float)
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            out.append(0.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t ** 2
                              + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t ** 3))
    return out + [p[-1]]


river_px = np.zeros((H, W), bool)
for rv in RIVERS:
    s = [(x + 2.2 * math.sin(i * 0.55), y + 2.2 * math.cos(i * 0.4)) for i, (x, y) in enumerate(smooth(rv))]
    s = [q for q in s if land(*q)]
    add('<path d="%s" fill="none" stroke="%s" stroke-width="3.6" stroke-linecap="round" opacity=".85"/>' % (path(s), INK))
    add('<path d="%s" fill="none" stroke="#9db4c4" stroke-width="2" stroke-linecap="round"/>' % path(s))
    for x, y in s:
        river_px[int(y), int(x)] = True
near_river = ndimage.distance_transform_edt(~river_px)

# --- places: name (0.72.1: clear of the title screen's crest, name, seal and character cards, x 480-800 and y > 540)
# --- name, x, y, kind, label offset, anchor
PLACES = [("Sankt Wendel", 262, 178, "abbey", (22, 2), "l"), ("Möwenspitz", 192, 352, "light", (18, -6), "l"),
          ("Mühlbach", 262, 446, "town", (46, 24), "m"), ("Goldberg", 440, 158, "mine", (0, 40), "m"),
          ("Dornfeld", 392, 482, "village", (0, 30), "m"), ("Eichwald", 880, 440, "wood", (72, 62), "m"),
          ("Eisenfurt", 846, 322, "city", (0, -55), "m"), ("Aschenberg", 1075, 172, "volcano", (0, 66), "m")]
taken = [(x, y, 62 if k in ("volcano", "wood") else 40) for _n, x, y, k, _o, _a in PLACES]
taken += [(x + o[0] + (50 if a == "l" else 0), y + o[1], 44) for _n, x, y, _k, o, a in PLACES]


def free(x, y, r=0):
    return land(x, y) and near_river[int(y), int(x)] > 11 and all(math.hypot(x - a, (y - b) * 1.3) > c + r for a, b, c in taken)


# --- hills: engraved molehills with hatching on the lee side, denser and taller on high ground
glyphs = []
for _ in range(9000):
    x, y = rng.uniform(60, W - 60), rng.uniform(60, H - 60)
    if not free(x, y, -14):
        continue
    h = height[int(y), int(x)]
    if h < 0.60 or any(math.hypot(x - a, (y - b) * 1.5) < 23 + 8 * h for a, b, *_ in glyphs):
        continue
    glyphs.append((x, y, "hill", 9 + 12 * min(h, 1.35)))
# --- woods: small round trees around the Eichwald, some elsewhere
for _ in range(12000):
    x, y = rng.uniform(60, W - 60), rng.uniform(60, H - 60)
    den = math.exp(-((x - 885) / 150) ** 2 - ((y - 455) / 72) ** 2) + 0.5 * math.exp(-((x - 640) / 60) ** 2 - ((y - 610) / 40) ** 2) \
        + 0.5 * math.exp(-((x - 400) / 60) ** 2 - ((y - 290) / 40) ** 2) + 0.4 * math.exp(-((x - 1130) / 60) ** 2 - ((y - 420) / 70) ** 2)
    if rng.random() > den * 1.2 or not land(x, y) or near_river[int(y), int(x)] < 10 \
            or any(math.hypot(x - a, (y - b) * 1.4) < 12 for a, b, *_ in glyphs) \
            or any(math.hypot(x - a, (y - b) * 1.6) < (30 if k != "wood" else 0) for _n, a, b, k, _o, _q in PLACES) \
            or any(math.hypot((x - a - o[0]) / 1.8, y - b - o[1]) < 24 for _n, a, b, _k, o, _q in PLACES):
        continue
    glyphs.append((x, y, "tree", rng.uniform(5.2, 7.2)))


def hill(x, y, s):
    w, h = s * 1.25, s * 1.15
    k = rng.uniform(-0.2, 0.2) * w
    b = '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f Q%.1f %.1f %.1f %.1f" fill="#e6d3a8" stroke="%s" stroke-width="1.2" stroke-linecap="round"/>' % (
        x - w, y, x - w * 0.45, y - h * 0.75, x + k, y - h, x + w * 0.5, y - h * 0.7, x + w, y, INK)
    for i in range(5):
        t = i / 5
        b += '<path d="M%.1f %.1f q%.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width=".7" opacity=".8"/>' % (
            x + k + (w - k) * t * 0.8 + 1, y - h * (1 - t) ** 0.8 + 2, 1, h * 0.25, 2.4, h * (0.62 - t * 0.4), INK)
    return b


def tree(x, y, s):
    b = '<path d="M%.1f %.1f v%.1f" stroke="%s" stroke-width="1.2"/>' % (x, y - s * 0.6, s * 0.7, INK)
    b += '<path d="M%.1f %.1f a%.1f %.1f 0 1 1 %.1f 0 Z" fill="#7f8f63" stroke="%s" stroke-width="1"/>' % (x - s * 0.62, y - s * 0.5, s * 0.72, s * 0.8, s * 1.24, INK)
    return b + '<path d="M%.1f %.1f v%.1f M%.1f %.1f v%.1f" stroke="%s" stroke-width=".7" opacity=".8"/>' % (
        x + s * 0.15, y - s * 1.35, s * 0.75, x + s * 0.4, y - s * 1.2, s * 0.6, INK)


def house(x, y, w, h, roof="#c0543c"):
    return ('<path d="M%g %g h%g v%g h%g Z" fill="#f3e7c9" stroke="%s" stroke-width="1"/><path d="M%g %g l%g %g l%g %g Z" fill="%s" stroke="%s" stroke-width="1" stroke-linejoin="round"/>'
            % (x, y - h, w, h, -w, INK, x - 1.2, y - h, w / 2 + 1.2, -h * 0.75, w / 2 + 1.2, h * 0.75, roof, INK))


def tower(x, y, w, h, roof="#3f5d80", spire=1.4):
    return ('<rect x="%g" y="%g" width="%g" height="%g" fill="#f3e7c9" stroke="%s" stroke-width="1"/><path d="M%g %g l%g %g l%g %g Z" fill="%s" stroke="%s" stroke-width="1" stroke-linejoin="round"/>'
            % (x, y - h, w, h, INK, x - 1, y - h, w / 2 + 1, -w * spire, w / 2 + 1, w * spire, roof, INK))


def place(kind, x, y):
    if kind == "abbey":
        return house(x - 16, y, 22, 11) + tower(x + 5, y, 8, 20) + tower(x - 20, y, 6, 14)
    if kind == "light":
        rays = "".join('<path d="M%.1f %.1f L%.1f %.1f" stroke="#c0543c" stroke-width="1"/>' % (
            x + 9 * math.cos(a), y - 25 + 9 * math.sin(a), x + 15 * math.cos(a), y - 25 + 15 * math.sin(a)) for a in np.linspace(math.pi, math.tau, 6))
        return ('<path d="M%g %g l2.4 -22 h5.2 l2.4 22 Z" fill="#f8efd8" stroke="%s" stroke-width="1.1"/><path d="M%g %g h8" stroke="#c0543c" stroke-width="3"/>'
                '<rect x="%g" y="%g" width="6" height="5" fill="#e0b04a" stroke="%s" stroke-width="1"/>') % (x - 5, y, INK, x - 4, y - 10, x - 3, y - 27, INK) + rays
    if kind == "town":
        return house(x - 24, y, 13, 8) + house(x - 9, y - 4, 12, 9) + tower(x + 4, y - 3, 7, 17) + house(x + 12, y, 14, 8) + \
            '<g transform="translate(%g %g)"><circle r="6.5" fill="none" stroke="%s" stroke-width="1.4"/><path d="M-6 0h12M0 -6v12M-4 -4l8 8M4 -4l-8 8" stroke="%s" stroke-width=".9"/></g>' % (x + 30, y - 3, INK, INK)
    if kind == "village":
        return house(x - 16, y, 12, 8) + house(x + 1, y - 2, 13, 8) + "".join(
            '<path d="M%g %g h34" stroke="%s" stroke-width=".8" stroke-dasharray="2.5 1.5"/>' % (x - 18 + i * 3, y + 4 + i * 3, "#8a6a2c") for i in range(3))
    if kind == "mine":
        return ('<path d="M%g %g q4 -26 22 -27 q18 1 24 27 Z" fill="#dfc58d" stroke="%s" stroke-width="1.3"/><path d="M%g %g v-9 q6 -8 12 0 v9 Z" fill="%s"/>'
                '<path d="M%g %g l11 -11 m-11 0 l11 11" stroke="%s" stroke-width="1.8"/>') % (x - 23, y, INK, x - 5, y, INK, x - 5, y - 32, INK)
    if kind == "city":
        b = ""
        for i, (dx, h, w) in enumerate([(-34, 15, 9), (-20, 24, 8), (-7, 31, 9), (8, 22, 8), (21, 27, 7), (31, 14, 9)]):
            b += tower(x + dx, y - 5, w, h, ["#3f5d80", "#c0543c"][i % 2], 1.3)
        b += '<rect x="%g" y="%g" width="82" height="9" fill="#e9dab4" stroke="%s" stroke-width="1.1"/>' % (x - 38, y - 9, INK)
        return b + "".join('<path d="M%g %g v-3 a4 4 0 0 1 8 0 v3 Z" fill="%s"/>' % (x - 33 + i * 14, y, INK) for i in range(6))
    if kind == "volcano":
        b = '<path d="M%g %g Q%g %g %g %g l6 4 l7 -5 l8 5 l6 -3 Q%g %g %g %g Z" fill="#cbb189" stroke="%s" stroke-width="1.6"/>' % (
            x - 72, y + 42, x - 30, y + 18, x - 14, y - 46, x + 32, y + 16, x + 76, y + 42, INK)
        for i in range(15):
            t = i / 15
            b += '<path d="M%.1f %.1f q%.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width=".9" opacity=".85"/>' % (
                x + 8 + t * 46, y - 40 + t * 64, 2 + t * 4, 8, 6 + t * 7, 24 - t * 8, INK)
        b += '<path d="M%g %g q6 14 2 24 q-4 9 4 18" fill="none" stroke="#c83e2b" stroke-width="2.6" stroke-linecap="round"/>' % (x - 1, y - 40)
        for i, (dx, dy, r) in enumerate([(0, -58, 9), (11, -70, 12), (27, -80, 14), (47, -86, 13), (66, -89, 9)]):
            b += '<circle cx="%g" cy="%g" r="%g" fill="#b9ab94" stroke="%s" stroke-width="1.1"/><path d="M%g %g a%g %g 0 0 0 %g %g" fill="none" stroke="%s" stroke-width=".7"/>' % (
                x + dx, y + dy, r, INK, x + dx + r * 0.6, y + dy - r * 0.1, r * 0.7, r * 0.7, -r * 0.8, r * 0.7, INK)
        return b + tower(x - 46, y + 28, 6, 13, "#c0543c") + tower(x - 39, y + 26, 7, 19, "#2b221a") + tower(x - 31, y + 27, 6, 12, "#c0543c")
    return ""


for x, y, k, s in glyphs:
    pass
items = [(y, (hill if k == "hill" else tree)(x, y, s)) for x, y, k, s in glyphs] + [(y + (42 if k == "volcano" else 0), place(k, x, y)) for _n, x, y, k, _o, _a in PLACES]

# rhumb lines from two roses, under everything on land
rhumb = ""
for cx, cy in ((1128, 566), (118, 250)):
    for i in range(32):
        a = i * math.tau / 32
        rhumb += '<path d="M%g %g L%.1f %.1f" stroke="%s" stroke-width=".55" opacity="%.2f"/>' % (
            cx, cy, cx + 1600 * math.cos(a), cy + 1600 * math.sin(a), "#a8432f" if i % 4 == 0 else BROWN, 0.34 if i % 4 == 0 else 0.2)
# the road from the harbour to the mountain
road = smooth([(284, 450), (340, 478), (392, 484), (480, 486), (560, 478), (680, 440), (790, 350), (846, 330), (900, 380), (985, 350), (1040, 260), (1046, 214)])
road_s = '<path d="%s" fill="none" stroke="#a8432f" stroke-width="1.7" stroke-dasharray="6 4.5" opacity=".9"/>' % path(road)


def rose(cx, cy, r):
    b = '<circle cx="%g" cy="%g" r="%g" fill="#eadbb8" stroke="%s" stroke-width="1.3"/><circle cx="%g" cy="%g" r="%g" fill="none" stroke="%s" stroke-width=".6"/>' % (cx, cy, r, INK, cx, cy, r * 0.9, INK)
    for i in range(72):
        a = i * math.tau / 72
        b += '<path d="M%.1f %.1f L%.1f %.1f" stroke="%s" stroke-width=".6"/>' % (cx + r * 0.9 * math.cos(a), cy + r * 0.9 * math.sin(a), cx + r * math.cos(a), cy + r * math.sin(a), INK)
    for ring, ln, wd, cols in ((1, 0.62, 0.15, ("#b88e44", "#f3e7c9")), (0, 1.12, 0.17, ("#c83e2b", "#f3e7c9"))):
        for i in range(4):
            a = i * math.pi / 2 + ring * math.pi / 4 - math.pi / 2
            tip = (cx + r * ln * math.cos(a), cy + r * ln * math.sin(a))
            for sgn, col in ((1, cols[0]), (-1, cols[1])):
                sh = (cx + r * wd * 1.4 * math.cos(a + sgn * math.pi / 4), cy + r * wd * 1.4 * math.sin(a + sgn * math.pi / 4))
                b += '<path d="M%g %g L%.1f %.1f L%.1f %.1f Z" fill="%s" stroke="%s" stroke-width="1" stroke-linejoin="round"/>' % (cx, cy, *tip, *sh, col, INK)
    return b + '<circle cx="%g" cy="%g" r="%g" fill="#c83e2b" stroke="%s"/>' % (cx, cy, r * 0.07, INK)


def ship(x, y, s):
    return ('<g transform="translate(%g %g) scale(%g)" stroke="%s" stroke-width="1.2" stroke-linejoin="round"><path d="M-17 0 q3 10 9 11 h17 q7 -3 9 -13 l-7 3 h-20 Z" fill="#9a7142"/>'
            '<path d="M0 -1 V-29 M-9 -1 V-20" fill="none"/><path d="M0 -27 q13 6 2 19 q-9 2 -11 0 q7 -9 9 -19Z" fill="#f6ecd2"/><path d="M-9 -19 q7 4 2 12 q-6 1 -8 0 q5 -6 6 -12Z" fill="#f6ecd2"/>'
            '<path d="M0 -29 l9 2 l-9 3 Z" fill="#c83e2b"/><path d="M-22 15 q5 -4 10 0 t10 0 t10 0 t10 0" fill="none" stroke="#3f5d80"/></g>') % (x, y, s, INK)


border = '<rect x="0" y="0" width="1280" height="720" fill="none" stroke="#e5d7b8" stroke-width="44"/>'
border += '<rect x="22" y="22" width="1236" height="676" fill="none" stroke="%s" stroke-width="2.4"/><rect x="32" y="32" width="1216" height="656" fill="none" stroke="%s" stroke-width=".9"/>' % (INK, INK)
n, m = 52, 27
for i in range(n):
    x = 32 + 1216 * i / n
    if i % 2:
        border += "".join('<rect x="%.2f" y="%g" width="%.2f" height="8.6" fill="%s"/>' % (x, y, 1216 / n, INK) for y in (22.8, 688.6))
for i in range(m):
    y = 32 + 656 * i / m
    if i % 2:
        border += "".join('<rect x="%g" y="%.2f" width="8.6" height="%.2f" fill="%s"/>' % (x, y, 656 / m, INK) for x in (22.8, 1248.6))
border += '<rect x="8" y="8" width="1264" height="704" fill="none" stroke="%s" stroke-width="1"/>' % INK

body = rhumb + "".join(parts) + road_s + "".join(s for _y, s in sorted(items, key=lambda q: q[0])) \
    + ship(74, 330, 1.2) + ship(64, 560, 0.95) + rose(1128, 566, 64) + rose(118, 250, 27) + border
png = cairosvg.svg2png(bytestring=('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d">%s</svg>' % (W, H, body)).encode(), output_width=2 * W, output_height=2 * H)
lines = Image.open(io.BytesIO(png)).convert("RGBA")

# --- the paper: vellum washed blue along the coast, green on the wood, ochre inland, stained at the edges
big = lambda a: np.asarray(Image.fromarray(a.astype(np.float32), "F").resize((2 * W, 2 * H), Image.BICUBIC))
col = lambda h: np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], float)
paper = np.ones((2 * H, 2 * W, 3)) * col("#e9dcbd")


def wash(mask, colour, amount):
    global paper
    a = np.clip(big(mask) * amount, 0, 1)[..., None]
    paper = paper * (1 - a) + paper * col(colour) / 255 * a


sea = ndimage.gaussian_filter((height < SEA).astype(float), 1.2)
wash(sea * (0.45 + 0.55 * np.exp(-dist / 34)), "#8fb0c0", 0.8)
wash((height >= SEA) * np.exp(-ndimage.distance_transform_edt(height >= SEA) / 16), "#d9b26a", 0.55)
wash(np.exp(-((xx - 885) / 170) ** 2 - ((yy - 455) / 85) ** 2) * (height >= SEA), "#a9b98a", 0.6)
wash(np.clip(height - 0.55, 0, 1), "#cfa877", 0.6)
wash(np.exp(-((xx - 1075) / 120) ** 2 - ((yy - 175) / 90) ** 2), "#c9a392", 0.45)
stain = ndimage.zoom(fbm(21, 4, 3), 2, order=1)
paper *= (1 + 0.022 * stain)[..., None]
grain = ndimage.gaussian_filter(rng.standard_normal((2 * H, 2 * W)), (0.6, 2.2))
paper *= (1 + 0.03 * grain / grain.std() * 0.5)[..., None]
gy, gx = np.mgrid[-1:1:complex(2 * H), -1:1:complex(2 * W)]
paper *= (1 - 0.2 * np.clip(np.hypot(gx, gy) - 0.75, 0, 1) ** 1.2)[..., None]
for fx in (1 / 3, 2 / 3):   # the folds
    d = np.abs(np.arange(2 * W) - fx * 2 * W)
    paper *= (1 - 0.055 * np.exp(-d / 5) + 0.02 * np.exp(-np.abs(d - 9) / 5))[None, :, None]
d = np.abs(np.arange(2 * H) - H)
paper *= (1 - 0.055 * np.exp(-d / 5) + 0.02 * np.exp(-np.abs(d - 9) / 5))[:, None, None]
img = Image.fromarray(paper.clip(0, 255).astype(np.uint8)).convert("RGBA")
img.alpha_composite(lines)


# --- names: capitals for the great places, italics for the small, water in blue
def font(name, size):
    f = ImageFont.truetype(os.path.join(FONTS, name), size)
    try:
        f.set_variation_by_axes([600])
    except OSError:
        pass
    return f


def text(s, x, y, f, fill, anchor="m", spacing=0.0, angle=0.0):
    ws = [f.getlength(ch) for ch in s]
    w = sum(ws) + spacing * (len(s) - 1)
    t = Image.new("RGBA", (int(w) + 40, int(f.size * 2)), (0, 0, 0, 0))
    d = ImageDraw.Draw(t)
    cx = 20.0
    for ch, cw in zip(s, ws):
        d.text((cx, f.size), ch, font=f, fill=fill, anchor="lm", stroke_width=5, stroke_fill="#eadfc3c8")
        cx += cw + spacing
    cx = 20.0
    for ch, cw in zip(s, ws):
        d.text((cx, f.size), ch, font=f, fill=fill, anchor="lm")
        cx += cw + spacing
    t = t.rotate(angle, expand=True, resample=Image.BICUBIC)
    img.alpha_composite(t, (max(0, int(2 * x - (20 if anchor == "l" else t.width / 2))), max(0, int(2 * y - t.height / 2))))


for name, x, y, kind, off, anchor in PLACES:
    great = kind in ("city", "volcano", "wood")
    text(name.upper() if great else name, x + off[0], y + off[1], font("Cinzel.ttf", 34 if great else 28), INK, anchor, 5 if great else 1)
text("Mare Septentrionis", 150, 660, font("Alegreya-Italic.ttf", 38), "#35557a", "m", 5, 0)
text("die Steinach", 392, 398, font("Alegreya-Italic.ttf", 25), "#35557a", "m", 3, 2)
os.makedirs(os.path.dirname(OUT), exist_ok=True)
img.convert("RGB").save(OUT, quality=88)
print("wrote", os.path.relpath(OUT, ROOT), os.path.getsize(OUT) // 1024, "KB")
