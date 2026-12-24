#!/usr/bin/env python3
"""Paints the side-on exploration screens in the game's art style (B · Oil Painting, see docs/ART.md):

    python3 tools/make_scenes.py            # regenerate art/scenes/*.svg and bundle them
    python3 tools/make_scenes.py abbey_yard # only these screens, then bundle
    python3 tools/make_scenes.py --bundle   # only re-bundle (after editing an SVG by hand)

- art/scenes/<screen>.svg    one painting per screen in data/maps.json (the editable source)
- assets/art/scenes.json     the same SVGs plus canvas size and battle stand line (scripts/ui/scenery.gd reads it)

Canvas: 1280 x 900, like the battle backdrops (it reuses their painting helpers from make_backdrops.py). The world shows
the canvas from y ~180 down; the HUD bar covers y > ~800. Characters walk on the floor band (y ~640..790, see
data/maps.json), so the back of the floor is painted from y ~600 and the band itself is kept fairly calm.
Doorways are painted exactly where data/maps.json puts the door rectangles. Battles on a screen use its painting too,
with the fighters standing at y = 700.
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import make_backdrops as B  # noqa: E402
from make_backdrops import (W, H, Canvas, brush, catmull, cloud, crown, dots, ground, gulls, haze, lantern,  # noqa: E402
                            oak, pine, poly, rect, ridge, road, rock, sky, sky_brush, smooth, tufts, vignette, wavy_band, blob)
from make_art import ellipse, mixhex  # noqa: E402

SRC = os.path.join(HERE, "..", "art", "scenes")
OUT = os.path.join(HERE, "..", "assets", "art", "scenes.json")
# The screens' doors and exits come from data/maps.json, edited by hand since 0.53 (tools/build_world.py was retired).
with open(os.path.join(HERE, "..", "data", "maps.json"), encoding="utf-8") as _fh:
    SCREENS = json.load(_fh)["maps"]
STAND = 700


def f(x):
    return "%.1f" % x


class Scene(Canvas):
    def write(self, name):
        text = ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n<defs>%s</defs>\n%s\n</svg>\n'
                % (W, H, W, H, "".join(self.defs), "\n".join(self.body)))
        os.makedirs(SRC, exist_ok=True)
        with open(os.path.join(SRC, name + ".svg"), "w") as fh:
            fh.write(text)


def door_rect(screen, to):
    for e in SCREENS[screen]["exits"]:
        if e["side"] == "door" and e["to"] == to:
            return e["rect"]
    raise KeyError("%s has no door to %s" % (screen, to))


# --------------------------------------------------------------------------- skies and distance

SKIES = {
    "dawn": ([(0, "#2a3456"), (0.45, "#6a6a96"), (0.8, "#e0a8a0"), (1, "#f6d0a0")], "#fff0cc", ["#f4c896", "#8a7aa6", "#3a4466"]),
    "day": ([(0, "#3a5a8a"), (0.5, "#7a9ac0"), (0.85, "#d8d0c0"), (1, "#f0dcb0")], "#fffbe8", ["#e8e0d0", "#6a88b0", "#4a6690"]),
    "dusk": ([(0, "#18213c"), (0.4, "#39446c"), (0.8, "#a46d86"), (1, "#f4ae78")], "#fff0cc", ["#f4b48a", "#5a5a8a", "#22284a"]),
    "gold": ([(0, "#2a3456"), (0.42, "#5a6a94"), (0.78, "#d4a080"), (1, "#f4c88a")], "#fff4d0", ["#f4cc96", "#7a7aa0", "#2a3456"]),
    "grey": ([(0, "#2e3444"), (0.5, "#5a6070"), (0.85, "#9a9488"), (1, "#c0b49a")], "#f0e8d8", ["#b0a898", "#4a5060", "#3a4050"]),
}


def heaven(c, rng, kind, sun=(260, 470), y1=560, clouds=4):
    stops, core, cols = SKIES[kind]
    sky(c, stops, y1)
    sky_brush(c, rng, y1 - 20, cols)
    warm = stops[-1][1]
    c.glow(sun[0], sun[1], 620, 360, warm, 0.55)
    c.glow(sun[0], sun[1], 60, 56, core, 0.95, 0.3)
    for i in range(clouds):
        cx, cy = rng.uniform(150, 1150), rng.uniform(200, 380)
        cloud(c, rng, cx, cy, rng.uniform(200, 380), rng.uniform(20, 36), mixhex(warm, "#ffffff", 0.3), cols[1], cols[2], 0.75, warm)


def sea(c, rng, y0, y1, glint_x, top="#c8a090", deep="#26324c", glint="#ffd8a0"):
    band = rect(-10, y0, W + 20, y1 - y0)
    c.lin(band, [(0, top, 1), (0.15, mixhex(top, deep, 0.45), 1), (1, deep, 1)])
    brush(c, rng, band, (-20, y0, W + 20, y1), [mixhex(deep, "#ffffff", 0.3), mixhex(deep, "#000000", 0.3), top], 80, (2, 5), (40, 160), 0.22)
    lines = []
    for _ in range(70):
        y = rng.uniform(y0 + 4, y1 - 4)
        x = glint_x + rng.uniform(-1, 1) * (40 + (y - y0) * 1.6)
        ln = rng.uniform(8, 24) * (1 - (y - y0) / (y1 - y0 + 40))
        lines.append("M %s %s L %s %s" % (f(x - ln), f(y), f(x + ln), f(y)))
    c.stroke(" ".join(lines), glint, 1.5, 0.55)


def hills(c, rng, y, amp, near, far, step=120):
    d = ridge(rng, y, amp, step)
    c.lin(d, [(0, far, 1), (1, near, 1)])
    brush(c, rng, d, (-20, y - amp, W + 20, y + 80), [mixhex(near, "#ffd9a0", 0.2), mixhex(near, "#121830", 0.3)], 50, (5, 12),
          (60, 160), 0.12)


def treeline(c, rng, y, n, dark, mid, lit, rmin=24, rmax=46):
    for _ in range(n):
        x = rng.uniform(-40, W + 40)
        r = rng.uniform(rmin, rmax)
        crown(c, rng, x, y - r * 0.4, r * 1.3, r, dark, mid, lit, None, 5)


# --------------------------------------------------------------------------- floors

def grass_floor(c, rng, y=604, top="#71803f", mid="#56662f", low="#1c2412", flowers=True):
    fg = ground(rng, y)
    c.lin(fg, [(0, top, 1), (0.2, mid, 1), (1, low, 1)])
    brush(c, rng, fg, (-20, y - 10, W + 20, 910), [mixhex(top, "#ffe0a0", 0.2), mixhex(low, "#000000", 0.2), mid], 150, (4, 10), (60, 200), 0.1)
    tufts(c, rng, y + 6, y + 40, 140, mixhex(top, "#ffe0a0", 0.25), 0.5, 5, 10)
    if flowers:
        dots(c, rng, y + 20, 800, 90, ["#f2e6c0", "#d8a0c8", "#f0c860"], (1.4, 2.6), alpha=0.7)
    tufts(c, rng, 800, 900, 160, mixhex(low, "#000000", 0.1), 0.8, 14, 34, width=2.0)


def dirt_path(c, rng, y=708, half=52, col="#8a6c4a", edge="#3a2a1c"):
    road(c, rng, col, edge, y=y, half=half)


def cobbles(c, rng, y0=604, dark="#4a4238", lit="#7a6e5e", base=("#6a6052", "#544a3e", "#1c1916")):
    area = rect(-10, y0, W + 20, H - y0 + 10)
    c.lin(area, [(0, base[0], 1), (0.12, base[1], 1), (1, base[2], 1)])
    lc, dc = [], []
    for row in range(14):
        y = y0 + 8 + row * (8 + row * 2.4)
        ry = (5 + row * 1.5) * 0.5
        size = 20 + row * 4.5
        off = rng.uniform(0, size)
        for i in range(int(W / size) + 2):
            if rng.random() < 0.12:
                continue
            x = -20 + off + i * size + rng.uniform(-0.15, 0.15) * size
            k = rng.uniform(0.75, 1.15)
            (lc if rng.random() < 0.5 else dc).append(ellipse(x, y + rng.uniform(-1, 1) * ry * 0.3, size * 0.4 * k, ry * k))
    c.fill(" ".join(dc), dark, 0.85)
    c.fill(" ".join(lc), lit, 0.7)
    c.lin(area, [(0, "#000000", 0), (0.3, "#000000", 0.12), (1, "#000000", 0.7)])


def flagstones(c, rng, y0=606, col="#8a8070", seam="#3a342c"):
    area = rect(-10, y0, W + 20, H - y0 + 10)
    c.lin(area, [(0, mixhex(col, "#ffe0b0", 0.15), 1), (0.2, col, 1), (1, mixhex(col, "#000000", 0.75), 1)])
    seams = []
    y, row = y0, 0
    while y < H:
        hgt = 14 + row * 7
        y2 = y + hgt
        seams.append("M -10 %s L %s %s" % (f(y2), W + 10, f(y2)))
        size = 50 + row * 22
        x = rng.uniform(-size, 0)
        while x < W + 10:
            seams.append("M %s %s L %s %s" % (f(x), f(y), f(x + rng.uniform(-4, 4)), f(y2)))
            x += size * rng.uniform(0.7, 1.3)
        y, row = y2, row + 1
    c.stroke(" ".join(seams), seam, 1.6, 0.55)
    brush(c, rng, area, (-20, y0, W + 20, H), [mixhex(col, "#ffe0b0", 0.3), mixhex(col, "#000000", 0.4)], 90, (3, 8), (30, 120), 0.12)
    c.lin(area, [(0, "#000000", 0), (0.4, "#000000", 0.1), (1, "#000000", 0.6)])


def planks(c, rng, y0=612, col="#6a4a30"):
    area = rect(-10, y0, W + 20, H - y0 + 10)
    c.lin(area, [(0, mixhex(col, "#ffd090", 0.2), 1), (0.3, col, 1), (1, mixhex(col, "#000000", 0.7), 1)])
    lines, y, row = [], y0, 0
    while y < H:
        y += 12 + row * 6
        row += 1
        lines.append("M -10 %s L %s %s" % (f(y), W + 10, f(y)))
        for _ in range(4):
            x = rng.uniform(0, W)
            lines.append("M %s %s L %s %s" % (f(x), f(y - 12 - row * 6), f(x), f(y)))
    c.stroke(" ".join(lines), "#24160c", 1.5, 0.6)
    brush(c, rng, area, (-20, y0, W + 20, H), [mixhex(col, "#ffd090", 0.3), mixhex(col, "#000000", 0.4)], 120, (2, 5), (60, 220), 0.14)


def rock_floor(c, rng, y=600, col="#4a3c2e", low="#120e0b"):
    fl = ground(rng, y)
    c.lin(fl, [(0, col, 1), (0.3, mixhex(col, low, 0.3), 1), (1, low, 1)])
    brush(c, rng, fl, (-20, y - 10, W + 20, 910), [mixhex(col, "#ffd9a0", 0.15), low, mixhex(col, "#ffd9a0", 0.05)], 140, (4, 10), (40, 140), 0.1)
    dots(c, rng, y + 20, 820, 60, [mixhex(col, "#000000", 0.4), mixhex(col, "#ffd9a0", 0.2)], (1.5, 4), alpha=0.6)


# --------------------------------------------------------------------------- buildings and openings

def window(c, x, y, w, h, lit=True, frame="#3a2a1e"):
    c.obj(rect(x - 4, y - 4, w + 8, h + 8), frame, "v", "wood", False)
    if lit:
        c.glow(x + w / 2, y + h / 2, w * 2.2, h * 1.6, "#ffb860", 0.35)
        c.lin(rect(x, y, w, h), [(0, "#ffe0a0", 1), (1, "#e8933c", 1)])
    else:
        c.lin(rect(x, y, w, h), [(0, "#3a4458", 1), (1, "#141820", 1)])
    c.stroke("M %s %s L %s %s M %s %s L %s %s" % (f(x + w / 2), f(y), f(x + w / 2), f(y + h), f(x), f(y + h * 0.45), f(x + w), f(y + h * 0.45)),
             frame, 2, 0.9)
    c.obj(rect(x - 6, y + h + 2, w + 12, 6), "#8a7a66", "h", "cloth", False)


def facade(c, rng, x0, x1, base, wall_h, roof_h, wall, roof, timber=False, windows=(), roof_kind="side", chimney=None, stone=False):
    w = x1 - x0
    top = base - wall_h
    body = rect(x0, top, w, wall_h)
    c.obj(body, wall, "v")
    brush(c, rng, body, (x0, top, x1, base), [mixhex(wall, "#ffd9a0", 0.3), mixhex(wall, "#121830", 0.3)], int(w / 5) + 8, (3, 7),
          (14, 40), 0.22, math.pi / 2)
    if stone:
        courses = []
        for i, y in enumerate(range(int(top) + 18, int(base), 18)):
            courses.append("M %s %d L %s %d" % (f(x0), y, f(x1), y))
            for x in range(int(x0) + (0 if i % 2 else 16), int(x1), 34):
                courses.append("M %d %d L %d %d" % (x, y - 18, x, y))
        c.stroke(" ".join(courses), mixhex(wall, "#000000", 0.55), 1.1, 0.4)
    if timber:
        beams = [rect(x0, top, w, 9), rect(x0, top + wall_h * 0.42, w, 8), rect(x0, base - 8, w, 8)]
        n = max(2, int(w / 70))
        for i in range(n + 1):
            bx = x0 + i * (w - 10) / n
            beams.append(rect(bx, top, 10, wall_h))
        c.obj(" ".join(beams), "#3a2a1e", "v", "wood", False)
        braces = []
        for i in range(n):
            bx = x0 + i * (w - 10) / n + 10
            bw = (w - 10) / n - 10
            braces.append("M %s %s L %s %s" % (f(bx), f(top + wall_h * 0.42), f(bx + bw), f(top + 8)))
        c.stroke(" ".join(braces), "#3a2a1e", 7, 1)
    if roof_kind == "side":
        rp = poly([(x0 - 16, top), (x0 + 22, top - roof_h), (x1 - 22, top - roof_h), (x1 + 16, top)])
        c.obj(rp, roof, "h")
        rows = []
        for i in range(1, 6):
            yy = top - roof_h * i / 6
            inset = 38 * i / 6
            rows.append("M %s %s L %s %s" % (f(x0 - 16 + inset), f(yy), f(x1 + 16 - inset), f(yy)))
        c.stroke(" ".join(rows), mixhex(roof, "#121830", 0.45), 1.4, 0.55)
    else:
        rp = poly([(x0 - 16, top), ((x0 + x1) / 2, top - roof_h), (x1 + 16, top)])
        c.obj(rp, roof, "v")
    c.stroke("M %s %s L %s %s" % (f(x0 - 16), f(top), f(x1 + 16), f(top)), "#120e10", 3, 0.4)
    if chimney:
        cx = chimney
        c.obj(rect(cx, top - roof_h * 0.95, 26, roof_h * 0.6), mixhex(wall, "#5a4a40", 0.5), "v")
    for wx, wy, ww, wh, lit in windows:
        window(c, wx, wy, ww, wh, lit)


def wood_door(c, x, y, w, h, col="#5a3a22", arch=True):
    d = ("M %s %s L %s %s Q %s %s %s %s L %s %s Z" % (f(x), f(y + h), f(x), f(y + w * 0.4), f(x + w / 2), f(y - w * 0.15), f(x + w), f(y + w * 0.4),
                                                      f(x + w), f(y + h)) if arch else rect(x, y, w, h))
    c.obj(d, col, "v", "wood")
    c.stroke(" ".join("M %s %s L %s %s" % (f(x + w * t), f(y + 6), f(x + w * t), f(y + h)) for t in (0.25, 0.5, 0.75)), "#24160c", 1.5, 0.6)
    c.stroke("M %s %s L %s %s M %s %s L %s %s" % (f(x + 2), f(y + h * 0.3), f(x + w - 2), f(y + h * 0.3), f(x + 2), f(y + h * 0.75),
                                                  f(x + w - 2), f(y + h * 0.75)), "#2a2622", 3, 0.8)
    c.fill(ellipse(x + w * 0.78, y + h * 0.55, 3, 3), "#d0b070")


def stone_arch(c, rng, x, y, w, h, wall="#8a8070", inside="#0c0a0a", depth=None):
    """An archway: a dark (or `depth`-painted) opening with a voussoir ring around it."""
    hole = "M %s %s L %s %s Q %s %s %s %s L %s %s Z" % (f(x), f(y + h), f(x), f(y + w * 0.45), f(x + w / 2), f(y - w * 0.18), f(x + w),
                                                         f(y + w * 0.45), f(x + w), f(y + h))
    ring = "M %s %s L %s %s Q %s %s %s %s L %s %s L %s %s L %s %s Q %s %s %s %s L %s %s Z" % (
        f(x - 18), f(y + h), f(x - 18), f(y + w * 0.42), f(x + w / 2), f(y - w * 0.42), f(x + w + 18), f(y + w * 0.42), f(x + w + 18), f(y + h),
        f(x + w), f(y + h), f(x + w), f(y + w * 0.45), f(x + w / 2), f(y - w * 0.18), f(x), f(y + w * 0.45), f(x), f(y + h))
    if depth:
        c.raw('<g clip-path="url(#%s)">' % c.clip(hole))
        depth()
        c.raw("</g>")
    else:
        c.lin(hole, [(0, inside, 1), (1, mixhex(inside, "#000000", 0.5), 1)])
    c.obj(ring, wall, "v")
    c.stroke(" ".join("M %s %s L %s %s" % (f(x + w / 2 + math.cos(a) * (w / 2 + 2)), f(y + w * 0.3 - math.sin(a) * w * 0.5),
                                           f(x + w / 2 + math.cos(a) * (w / 2 + 18)), f(y + w * 0.3 - math.sin(a) * w * 0.68))
                      for a in [0.35 + i * 0.4 for i in range(7)]), mixhex(wall, "#000000", 0.5), 1.4, 0.6)


def timber_frame(c, rng, x, y, w, h, glow=None):
    """A mine adit or gallery mouth: two posts and a cap, darkness behind (or a glow)."""
    c.lin(rect(x + 10, y + 16, w - 20, h - 16), [(0, "#060505", 1), (1, "#141010", 1)])
    if glow:
        c.glow(x + w / 2, y + h * 0.7, w * 0.55, h * 0.4, glow, 0.5)
    posts = rect(x, y + 8, 18, h - 8) + " " + rect(x + w - 18, y + 8, 18, h - 8)
    c.obj(posts, "#5a3e26", "v", "wood")
    c.obj(rect(x - 12, y, w + 24, 20), "#4e3420", "h", "wood")
    c.stroke("M %s %s L %s %s M %s %s L %s %s" % (f(x + 18), f(y + 40), f(x + 40), f(y + 20), f(x + w - 18), f(y + 40), f(x + w - 40), f(y + 20)),
             "#4e3420", 7)


def barrel(c, x, y, s=1.0, col="#6a4a30"):
    c.obj("M %s %s Q %s %s %s %s L %s %s Q %s %s %s %s Z" % (f(x - 17 * s), f(y), f(x - 26 * s), f(y - 26 * s), f(x - 16 * s), f(y - 52 * s),
                                                            f(x + 16 * s), f(y - 52 * s), f(x + 26 * s), f(y - 26 * s), f(x + 17 * s), f(y)), col, "v", "wood")
    c.stroke("M %s %s L %s %s M %s %s L %s %s" % (f(x - 21 * s), f(y - 10 * s), f(x + 21 * s), f(y - 10 * s), f(x - 21 * s), f(y - 42 * s),
                                                  f(x + 21 * s), f(y - 42 * s)), "#2a2a2a", 2.4 * s, 0.8)


def crate(c, x, y, s=44, col="#7a5a3a"):
    c.obj(rect(x - s / 2, y - s, s, s), col, "v", "wood")
    c.stroke("M %s %s L %s %s M %s %s L %s %s" % (f(x - s / 2), f(y - s), f(x + s / 2), f(y), f(x + s / 2), f(y - s), f(x - s / 2), f(y)),
             "#3a2818", 2, 0.6)


def fence(c, rng, x0, x1, y, h=46, col="#6a5238"):
    posts = " ".join(rect(x, y - h + rng.uniform(-3, 3), 7, h) for x in range(int(x0), int(x1), 56))
    c.obj(posts, col, "v", "wood", False)
    c.stroke("M %s %s L %s %s M %s %s L %s %s" % (f(x0), f(y - h * 0.75), f(x1), f(y - h * 0.72), f(x0), f(y - h * 0.38), f(x1), f(y - h * 0.36)),
             mixhex(col, "#ffd9a0", 0.1), 4, 1)


def post_lantern(c, x, y, h=190, red=False):
    c.obj(rect(x - 4, y - h, 8, h), "#2a2622", "v", "metal")
    c.stroke("M %s %s L %s %s" % (f(x), f(y - h + 8), f(x + 24), f(y - h + 8)), "#2a2622", 3)
    if red:
        red_lantern(c, x + 24, y - h + 26)
    else:
        lantern(c, x + 24, y - h + 26, 1.1)


def red_lantern(c, x, y, s=1.0):
    c.glow(x, y, 120 * s, 100 * s, "#ff4a30", 0.3)
    c.glow(x, y, 34 * s, 34 * s, "#ff7a50", 0.6)
    c.obj(poly([(x - 7 * s, y - 9 * s), (x + 7 * s, y - 9 * s), (x + 6 * s, y + 9 * s), (x - 6 * s, y + 9 * s)]), "#3a2c22", "v")
    c.fill(rect(x - 4.5 * s, y - 6 * s, 9 * s, 13 * s), "#ff6a4a")
    c.obj(poly([(x - 9 * s, y - 9 * s), (x, y - 16 * s), (x + 9 * s, y - 9 * s)]), "#3a2c22", "v")


def signpost(c, x, y, boards=((-1, "#8a6a4a"), (1, "#7a5a3a"))):
    c.obj(rect(x - 5, y - 120, 10, 120), "#5a4030", "v", "wood")
    for i, (d, col) in enumerate(boards):
        yy = y - 108 + i * 30
        tip = x + d * 70
        c.obj(poly([(x, yy), (tip - d * 12, yy), (tip, yy + 11), (tip - d * 12, yy + 22), (x, yy + 22)]), col, "h", "wood")


def stairs_up(c, x, y, w, h, col="#8a8070"):
    """Steps climbing away to the upper left inside a door rectangle, lit from above."""
    c.lin(rect(x, y, w, h), [(0, "#f0d8a0", 0.9), (0.4, "#8a7050", 1), (1, "#1a1410", 1)])
    for i in range(7):
        t = i / 7
        sy = y + h - t * h * 0.8
        sx = x + t * w * 0.3
        c.obj(rect(sx, sy - h * 0.12, w - t * w * 0.3, h * 0.12), mixhex(col, "#000000", 0.3 * (1 - t)), "h", "cloth", False)


def mossy_wall(c, rng, x0, x1, y_top, base, col="#8a8272"):
    wall = rect(x0, y_top, x1 - x0, base - y_top)
    c.obj(wall, col, "h")
    stones = []
    for _ in range(int((x1 - x0) * (base - y_top) / 900)):
        x, y = rng.uniform(x0, x1), rng.uniform(y_top + 4, base - 4)
        stones.append(blob(rng, x, y, rng.uniform(12, 22), rng.uniform(7, 11), 7, 0.2))
    c.fill(" ".join(stones), mixhex(col, "#ffe0b0", 0.15), 0.45)
    c.stroke(" ".join(stones), mixhex(col, "#000000", 0.5), 1, 0.4)
    brush(c, rng, wall, (x0, y_top, x1, y_top + 30), ["#5a6a30", "#3a4a20"], 30, (3, 7), (20, 60), 0.5)


def hedge(c, rng, x0, x1, base, h, dark="#26341c", mid="#3e5228", lit="#7a8a44"):
    x = x0
    while x < x1:
        r = rng.uniform(40, 70)
        crown(c, rng, x, base - h * 0.5, r, h * 0.6, dark, mid, lit, None, 6)
        x += r * 1.1


# --------------------------------------------------------------------------- the screens

def abbey_garden(c, rng):
    heaven(c, rng, "dawn", (300, 470), 560, 3)
    sea(c, rng, 470, 600, 300, "#e0b0a0", "#2e3a58")
    gulls(c, rng, 5, 380, 900, 280, 380)
    # The Abbey's east range on the right, behind its garden wall.
    facade(c, rng, 980, 1300, 560, 220, 70, "#a49684", "#4e5a74", windows=[(1040, 400, 30, 46, True), (1150, 400, 30, 46, False)], stone=True)
    c.obj(rect(1230, 210, 60, 360), "#9a8c7a", "v")
    c.obj(poly([(1222, 210), (1260, 140), (1298, 210)]), "#4e5a74", "v")
    grass_floor(c, rng, 596, "#7a8a46", "#5a6a32", "#1c2412")
    # The garden wall, with the kobold's hole at its foot.
    mossy_wall(c, rng, -10, 1290, 520, 612)
    c.fill(ellipse(180, 606, 44, 22), "#0c0a08")
    c.fill(ellipse(180, 614, 70, 12), "#3a2a1a", 0.8)
    # Apple tree, beehives (skeps), the hen house.
    oak(c, rng, 620, 600, 70, "#2a3a1e", "#44582a", "#8a9a4a", rim="#c0d0ff")
    for x in (60, 120):
        c.obj("M %s 640 Q %s 590 %s 586 Q %s 590 %s 640 Z" % (x - 26, x - 26, x, x + 26, x + 26), "#c09a4a", "v", "cloth")
        c.stroke(" ".join("M %s %s L %s %s" % (x - 24, y, x + 24, y) for y in (602, 616, 630)), "#7a5a2a", 1.6, 0.7)
    facade(c, rng, 380, 520, 626, 60, 34, "#8a6a4a", "#6a4a30", roof_kind="gable")
    c.fill(rect(436, 600, 26, 26), "#1a120c")
    fence(c, rng, 350, 560, 640, 30)
    # Herb beds in the foreground band.
    for x0, x1, y in [(240, 520, 676), (700, 1000, 672), (60, 400, 770), (820, 1220, 772)]:
        bed = smooth([(x0, y), ((x0 + x1) / 2, y - 14), (x1, y), (x1 - 6, y + 14), ((x0 + x1) / 2, y + 20), (x0 + 6, y + 14)])
        c.obj(bed, "#4a3a24", "h", "cloth", False)
        for _ in range(int((x1 - x0) / 18)):
            crown(c, rng, rng.uniform(x0 + 14, x1 - 14), y - 6, rng.uniform(10, 16), rng.uniform(7, 11), "#2a3a1e", "#4a6a2e",
                  rng.choice(["#8aa050", "#a0b070", "#9a7ab0"]), None, 3)
    vignette(c, 0.5)


def abbey_yard(c, rng):
    heaven(c, rng, "dawn", (1080, 470), 560, 3)
    hills(c, rng, 560, 60, "#6a7450", "#8a88a0")
    flagstones(c, rng, 600, "#9a8e78")
    # The cellar annex on the left: a low stone building with a stout door.
    x, y, w, h = door_rect("abbey_yard", "abbey_cellar")
    facade(c, rng, 200, 520, 644, 170, 60, "#a49684", "#4e5a74", windows=[(450, 540, 26, 34, False)], stone=True)
    stone_arch(c, rng, x, y, w, h, "#8a7e6c")
    wood_door(c, x + 8, y + 12, w - 16, h - 12, "#5a3a22")
    lantern(c, x - 30, y + 20, 0.9)
    # The chapel front: tall gable, rose window, bell tower.
    facade(c, rng, 560, 980, 640, 330, 150, "#b0a28c", "#4e5a74", roof_kind="gable", stone=True,
           windows=[(620, 440, 34, 70, True), (880, 440, 34, 70, True)])
    c.glow(770, 290, 80, 80, "#ffd080", 0.5)
    c.obj(ellipse(770, 290, 46, 46), "#5a4a3a", "v", "metal")
    c.lin(ellipse(770, 290, 36, 36), [(0, "#ffe0a0", 1), (1, "#c86a3a", 1)])
    c.stroke(" ".join("M 770 290 L %s %s" % (f(770 + math.cos(a) * 36), f(290 + math.sin(a) * 36)) for a in [i * math.pi / 4 for i in range(8)]),
             "#3a2a1e", 2.4)
    stone_arch(c, rng, 720, 520, 100, 120, "#8a7e6c", "#2a1a10")
    wood_door(c, 730, 532, 80, 108, "#6a3a22")
    c.obj(rect(1010, 200, 120, 440), "#a49684", "v")
    c.obj(poly([(1000, 200), (1070, 80), (1140, 200)]), "#4e5a74", "v")
    stone_arch(c, rng, 1046, 236, 48, 70, "#8a7e6c", "#1a1410")
    c.obj(ellipse(1070, 280, 14, 18), "#b08a3a", "v", "metal")
    # A well and a cart at the edges.
    c.obj(rect(1160, 600, 90, 50), "#8a8070", "h")
    c.obj(rect(1166, 520, 8, 84) + " " + rect(1236, 520, 8, 84), "#4a3424", "v", "wood")
    c.obj(poly([(1150, 524), (1205, 494), (1260, 524)]), "#6a4a30", "v")
    for x, y in [(60, 680), (110, 690)]:
        barrel(c, x, y, 1.1)
    vignette(c, 0.5)


def abbey_cellar(c, rng):
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#14100c", 1), (0.5, "#2a2219", 1), (1, "#0c0a08", 1)])
    # Vaults: a run of arches with darker bays behind.
    for i, x in enumerate(range(240, 1300, 260)):
        c.lin("M %s 640 L %s 360 Q %s 250 %s 360 L %s 640 Z" % (x, x, x + 110, x + 220, x + 220), [(0, "#0a0807", 1), (1, "#1a1410", 1)])
        c.obj(rect(x - 22, 300, 26, 340), "#5a4e40", "v")
        c.stroke("M %s 360 Q %s 240 %s 360" % (x, x + 110, x + 220), "#6a5e4e", 18, 1)
        c.stroke("M %s 360 Q %s 240 %s 360" % (x, x + 110, x + 220), "#2a2219", 2, 0.6)
    brush(c, rng, back, (-20, 200, W + 20, 640), ["#4a3e30", "#14100c"], 140, (4, 10), (20, 70), 0.18, 0.9, 0.3)
    # Racks of oil casks.
    for x0 in (420, 680, 940):
        for row, y in enumerate((610, 560)):
            for k in range(3):
                cx = x0 + k * 56 + (row * 28)
                c.obj(ellipse(cx, y - 24, 26, 24), "#6a4a30", "v", "wood")
                c.fill(ellipse(cx, y - 24, 13, 12), "#3a2818")
        c.obj(rect(x0 - 30, 610, 210, 12), "#4a3020", "h", "wood")
    flagstones(c, rng, 630, "#6a6050", "#24201a")
    x, y, w, h = door_rect("abbey_cellar", "abbey_yard")
    stairs_up(c, x, y, w, h)
    c.glow(x + w * 0.4, y + 20, 160, 120, "#ffe0a0", 0.35)
    for lx in (560, 1050):
        c.glow(lx, 470, 200, 160, "#ffb257", 0.3)
        c.obj(rect(lx - 3, 480, 6, 22), "#f0e0c0", "v")
        c.fill(ellipse(lx, 474, 4, 7), "#ffd070")
    c.glow(760, 720, 300, 70, "#ffb257", 0.12)
    vignette(c, 0.75)


def mb_road(c, rng):
    heaven(c, rng, "day", (220, 440), 560, 4)
    sea(c, rng, 500, 600, 220, "#c0c8d0", "#2e4a68", "#ffffff")
    hills(c, rng, 560, 120, "#6a7a46", "#8a90a8", 140)
    grass_floor(c, rng, 600, "#7a8a46", "#5a6a32", "#1a2010")
    dirt_path(c, rng, 712, 56, "#9a7c56")
    # The Kupferberg track climbing away up the hill, with its signpost.
    x, y, w, h = door_rect("mb_road", "mine_mouth")
    c.fill("M %s %s L %s %s L %s %s L %s %s Z" % (x, y + h, x + w, y + h, x + w * 0.62, y + 20, x + w * 0.44, y + 20), "#8a6c4a", 0.9)
    hedge(c, rng, x - 140, x - 10, y + h, 60)
    hedge(c, rng, x + w + 10, x + w + 160, y + h, 60)
    signpost(c, x + w + 26, y + h + 4)
    # The town wall and its gate on the right.
    mossy_wall(c, rng, 900, 1290, 470, 646, "#9a8e7a")
    c.obj(rect(940, 380, 110, 266) + " " + rect(1170, 380, 110, 266), "#a49684", "v")
    c.obj(poly([(930, 380), (995, 330), (1060, 380)]) + " " + poly([(1160, 380), (1225, 330), (1290, 380)]), "#a8553a", "v")
    stone_arch(c, rng, 1060, 450, 110, 196, "#9a8e7a", "#2a3a2a")
    c.lin(rect(1060, 530, 110, 116), [(0, "#c0b090", 1), (1, "#6a5a3a", 1)])
    for x0 in (960, 1190):
        window(c, x0 + 30, 420, 20, 30, True)
    lantern(c, 1050, 470, 0.9)
    oak(c, rng, 90, 640, 60, "#26341c", "#3e5228", "#7a8a44")
    vignette(c, 0.45)


def mb_square(c, rng):
    heaven(c, rng, "day", (640, 380), 520, 3)
    x, y, w, h = door_rect("mb_square", "tf_lane")
    # The north road between two houses: a glimpse of hills and fields beyond.
    hills(c, rng, 560, 40, "#6a7a46", "#8a98a0")
    cobbles(c, rng, 604)
    c.lin(rect(x - 10, 540, w + 20, 104), [(0, "#8a9a56", 1), (1, "#6a7a40", 1)])
    c.fill("M %s %s L %s %s L %s %s L %s %s Z" % (x + 10, y + h, x + w - 10, y + h, x + w * 0.56, 560, x + w * 0.46, 560), "#9a7c56")
    terra, slate, plaster, stone = "#a8553a", "#4e5a74", "#d3c09c", "#a49684"
    facade(c, rng, 60, 300, 640, 260, 90, plaster, terra, timber=True, windows=[(110, 440, 30, 40, True), (220, 440, 30, 40, False)], chimney=240)
    facade(c, rng, 320, x - 20, 640, 300, 80, stone, slate, stone=True, windows=[(380, 400, 30, 44, True), (470, 400, 30, 44, True)])
    facade(c, rng, x + w + 20, 960, 640, 280, 90, plaster, terra, timber=True, windows=[(770, 420, 30, 42, True), (870, 420, 30, 42, False)],
           chimney=900)
    facade(c, rng, 980, 1290, 640, 250, 80, stone, terra, stone=True, windows=[(1040, 450, 30, 40, False), (1180, 450, 30, 40, True)])
    # Market stalls under striped awnings, and the well.
    for sx, col in [(150, "#b04a3a"), (1110, "#3a6a8a")]:
        c.obj(rect(sx - 80, 610, 160, 40), "#6a4a30", "h", "wood")
        c.obj(rect(sx - 86, 560, 8, 90) + " " + rect(sx + 78, 560, 8, 90), "#4a3424", "v", "wood")
        aw = poly([(sx - 100, 570), (sx - 80, 540), (sx + 80, 540), (sx + 100, 570)])
        c.obj(aw, col, "h")
        c.stroke(" ".join("M %s 540 L %s 570" % (f(sx - 80 + i * 32), f(sx - 100 + i * 40)) for i in range(1, 5)), "#f0e0c0", 9, 0.8)
        dots(c, rng, 596, 608, 14, ["#e0a040", "#c04030", "#80a040"], (5, 8), sx - 70, sx + 70, 1)
    c.obj(ellipse(380, 690, 60, 18) + " " + rect(320, 640, 120, 50), "#9a8e7a", "h")
    c.obj(rect(330, 560, 8, 90) + " " + rect(422, 560, 8, 90), "#4a3424", "v", "wood")
    c.obj(poly([(314, 566), (380, 530), (446, 566)]), "#a8553a", "v")
    gulls(c, rng, 3, 300, 900, 200, 300)
    vignette(c, 0.45)


def mb_quay(c, rng):
    heaven(c, rng, "dusk", (700, 480), 520, 4)
    gulls(c, rng, 7, 420, 900, 250, 360)
    # Möwenspitz far off to the right, its lighthouse dark.
    head = smooth([(900, 520), (980, 470), (1100, 440), (1200, 436), (1320, 450), (1320, 520)])
    c.lin(head, [(0, "#4e4a6a", 1), (1, "#6e5e78", 1)])
    c.fill(rect(1150, 370, 14, 70) + " " + rect(1146, 362, 22, 10), "#3c3854")
    sea(c, rng, 500, 606, 700)
    # A cog moored at the quay.
    sx, sy = 880, 600
    c.obj("M %s %s L %s %s Q %s %s %s %s Z" % (sx - 160, sy - 50, sx + 170, sy - 56, sx + 40, sy + 10, sx - 160, sy - 50), "#4a3020", "v", "wood")
    c.stroke("M %s %s L %s %s M %s %s L %s %s" % (sx, sy - 52, sx, sy - 330, sx - 120, sy - 220, sx + 130, sy - 230), "#2e2418", 5)
    c.obj(poly([(sx - 4, sy - 320), (sx + 110, sy - 300), (sx + 104, sy - 120), (sx - 4, sy - 100)]), "#d0c0a8", "v", "cloth")
    for i in range(5):
        c.stroke("M %s %s L %s %s" % (sx, sy - 320 + i * 4, sx + 150 - i * 30, sy - 56), "#2e2418", 1.2, 0.6)
    # The Tatzelwurm on the left.
    x, y, w, h = door_rect("mb_quay", "mb_inn")
    facade(c, rng, 40, 470, 644, 290, 90, "#d3c09c", "#4e5a74", timber=True,
           windows=[(90, 440, 34, 44, True), (380, 440, 34, 44, True), (380, 560, 34, 40, True)], chimney=110)
    wood_door(c, x + 10, y + 10, w - 20, h - 10, "#6a3a22")
    c.glow(x + w / 2, y + h / 2, 100, 80, "#ffb257", 0.3)
    c.stroke("M %s %s L %s %s" % (x + w + 6, y - 20, x + w + 70, y - 20), "#2a2622", 4)
    c.obj(rect(x + w + 20, y - 16, 56, 40), "#8a6a3a", "v", "wood")
    c.obj("M %s %s Q %s %s %s %s Q %s %s %s %s Z" % (x + w + 32, y + 10, x + w + 48, y - 14, x + w + 64, y + 10, x + w + 48, y + 18, x + w + 32,
                                                    y + 10), "#3a3634", "v", "metal")
    # The sea wall and cobbled quay.
    c.obj(rect(470, 600, 830, 14), "#857a6c", "h")
    cobbles(c, rng, 612)
    for bx in (560, 1180):
        c.obj("M %s 660 L %s 636 Q %s 622 %s 636 L %s 660 Z" % (bx - 12, bx - 11, bx, bx + 11, bx + 12), "#3a3634", "v", "metal")
    c.stroke("M 571 640 Q 700 680 840 612", "#9a8458", 2.4, 0.9)
    for x0, y0, s in [(1240, 700, 50), (1200, 660, 44)]:
        crate(c, x0, y0, s)
    barrel(c, 520, 660)
    post_lantern(c, 620, 640, 200)
    vignette(c, 0.5, 0.55)


def mb_inn(c, rng):
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#2a1c12", 1), (0.6, "#4a3222", 1), (1, "#1a120c", 1)])
    # Plaster and timber walls, ceiling beams.
    c.lin(rect(-10, 260, W + 20, 380), [(0, "#8a7458", 1), (1, "#5a4630", 1)])
    brush(c, rng, rect(-10, 260, W + 20, 380), (-20, 260, W + 20, 640), ["#a08a6a", "#3a2a1c"], 120, (4, 10), (30, 90), 0.18, math.pi / 2)
    c.obj(" ".join(rect(x, 240, 22, 400) for x in range(60, W, 240)), "#3a2616", "v", "wood")
    c.obj(rect(-10, 230, W + 20, 30), "#2e1e12", "h", "wood")
    for x in range(120, W, 240):
        c.obj(rect(x, 180, 20, 60), "#2e1e12", "v", "wood")
    # The hearth.
    c.obj(rect(520, 380, 260, 260), "#7a6e60", "v")
    c.lin(rect(560, 470, 180, 170), [(0, "#1a0e08", 1), (1, "#3a1a0a", 1)])
    c.glow(650, 600, 300, 200, "#ff9a40", 0.45)
    c.glow(650, 610, 90, 50, "#ffd070", 0.9)
    for dx in (-30, 0, 30):
        c.fill("M %s 630 Q %s 580 %s 560 Q %s 590 %s 630 Z" % (650 + dx - 18, 650 + dx - 8, 650 + dx, 650 + dx + 10, 650 + dx + 18), "#ffb040", 0.9)
    c.obj(rect(500, 360, 300, 26), "#4a3020", "h", "wood")
    c.obj(ellipse(600, 350, 14, 12) + " " + ellipse(700, 348, 10, 14), "#8a7a6a", "v", "metal")
    # The bar on the right, with kegs.
    c.obj(rect(940, 560, 300, 84), "#5a3a22", "h", "wood")
    c.obj(rect(930, 548, 320, 16), "#3a2616", "h", "wood")
    for x in (980, 1060, 1140):
        barrel(c, x, 440, 0.9, "#6a4a30")
    c.obj(rect(950, 440, 290, 10), "#3a2616", "h", "wood")
    x, y, w, h = door_rect("mb_inn", "mb_quay")
    c.lin(rect(x, y, w, h), [(0, "#6a7aa0", 1), (1, "#2a3448", 1)])
    c.obj(rect(x - 12, y - 12, w + 24, 14) + " " + rect(x - 12, y, 12, h) + " " + rect(x + w, y, 12, h), "#3a2616", "v", "wood")
    window(c, 320, 380, 60, 80, False)
    planks(c, rng, 640)
    for tx in (330, 1000):
        c.obj(ellipse(tx, 700, 90, 22), "#6a4a30", "h", "wood")
        c.obj(rect(tx - 10, 700, 20, 50), "#3a2616", "v", "wood")
    c.glow(650, 700, 500, 140, "#ff9a40", 0.15)
    vignette(c, 0.6)


def mine_mouth(c, rng):
    heaven(c, rng, "grey", (300, 420), 560, 3)
    # Mühlbach's roofs and the sea far below, to the left.
    sea(c, rng, 520, 600, 260, "#a8a8a0", "#2e3a50", "#f0f0e0")
    hills(c, rng, 540, 220, "#5a5a46", "#7a7a88", 160)
    # The hillside with the mine.
    slope = smooth([(500, 650), (620, 420), (780, 330), (1000, 300), (1300, 280), (1300, 650)])
    c.obj(slope, "#6a5e4e", "v")
    brush(c, rng, slope, (500, 270, 1300, 650), ["#8a7a62", "#3a3026", "#5a5040"], 150, (4, 10), (20, 70), 0.3, math.pi / 2, 0.3)
    x, y, w, h = door_rect("mine_mouth", "mine_gallery")
    timber_frame(c, rng, x, y, w, h, "#ffb257")
    lantern(c, x + w / 2, y + 40, 0.9)
    rock_floor(c, rng, 604, "#6a5a46", "#14100c")
    dirt_path(c, rng, 712, 50, "#7a6448", "#2a1e14")
    # Rails out of the mine, a cart, spoil heaps.
    c.stroke("M %s 644 Q 1000 700 1290 760 M %s 644 Q 1030 690 1290 740" % (x + 40, x + w - 40), "#7a726a", 4, 0.9)
    c.obj("M 1100 712 L 1200 712 L 1190 670 L 1110 670 Z", "#5a4a3a", "v", "metal")
    c.fill(ellipse(1125, 716, 10, 10) + " " + ellipse(1175, 716, 10, 10), "#2a2622")
    for x0, r in [(640, 60), (1230, 80)]:
        c.obj(smooth([(x0 - r, 650), (x0 - r * 0.3, 650 - r * 0.7), (x0 + r * 0.4, 650 - r * 0.6), (x0 + r, 650)]), "#5a4a3a", "v")
    for x0 in (100, 220):
        pine(c, rng, x0, 650, 200, "#2a3a2a")
    vignette(c, 0.5)


def mine_gallery(c, rng):
    B.cave(c, rng)
    x, y, w, h = door_rect("mine_gallery", "mine_mouth")
    c.lin(rect(x, y, w, h), [(0, "#e0e0d0", 1), (0.6, "#9a9a88", 1), (1, "#3a3026", 1)])
    c.glow(x + w / 2, y + h * 0.6, 260, 200, "#f0f0d8", 0.35)
    timber_frame(c, rng, x - 6, y - 10, w + 12, h + 10)
    c.lin(rect(x + 4, y + 10, w - 8, h - 10), [(0, "#e8e8d8", 0.9), (1, "#7a7a6a", 0.6)])


def mine_vein(c, rng):
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#100c0a", 1), (0.45, "#2a2018", 1), (1, "#0c0a08", 1)])
    for _ in range(50):
        x, y = rng.uniform(-40, W + 40), rng.uniform(220, 620)
        c.fill(blob(rng, x, y, rng.uniform(40, 120), rng.uniform(26, 80), 8, 0.25), rng.choice(["#3a3026", "#1e1915", "#342a21"]), 0.55)
    # Veins of copper and the cold blue-green glow of the deep.
    for _ in range(12):
        x, y = rng.uniform(0, W), rng.uniform(260, 560)
        a = rng.uniform(-0.5, 0.5)
        pts = [(x, y)]
        for _ in range(5):
            x, y = x + math.cos(a) * rng.uniform(20, 40), y + math.sin(a) * 30 + rng.uniform(-12, 12)
            pts.append((x, y))
        d = "M " + " L ".join("%s %s" % (f(px), f(py)) for px, py in pts)
        c.stroke(d, "#b07038", 4, 0.7)
        c.stroke(d, "#ffc080", 1.2, 0.7)
    for x, y in [(200, 420), (640, 360), (1080, 440)]:
        c.glow(x, y, 220, 160, "#4fc0b0", 0.3)
        for k in range(4):
            a = -0.6 + k * 0.4
            c.obj(poly([(x - 10 + k * 8, y + 40), (x + math.sin(a) * 60, y + 40 - math.cos(a) * 70), (x + 10 + k * 8, y + 40)]), "#4ab0a0", "v", "metal")
    rock_floor(c, rng, 610, "#4a3c2e", "#0e0b08")
    # The Tunnel-boss's hoard: pots, pans, oil jars.
    for _ in range(26):
        hx, hy = rng.uniform(980, 1230), rng.uniform(600, 650)
        if rng.random() < 0.5:
            c.obj(ellipse(hx, hy, rng.uniform(12, 20), rng.uniform(9, 14)), rng.choice(["#8a6a4a", "#b08a5a", "#6a6a6a"]), "v", "metal")
        else:
            c.obj(rect(hx - 8, hy - 22, 16, 22), "#a07040", "v")
    lantern(c, 1100, 560, 1.0)
    for x, h in [(80, 110), (380, 60), (1250, 90)]:
        c.obj(poly([(x - 30, 640), (x - 6, 640 - h), (x + 4, 640 - h - 6), (x + 32, 640)]), "#3e3328", "v")
    vignette(c, 0.72)


def tf_lane(c, rng):
    heaven(c, rng, "gold", (980, 450), 560, 4)
    hills(c, rng, 540, 70, "#8a9a50", "#a0a0a8")
    # Fields of barley, then the lane between hedgerows.
    field = ridge(rng, 584, 20, 160)
    c.lin(field, [(0, "#d8b860", 1), (1, "#a08a40", 1)])
    brush(c, rng, field, (-20, 540, W + 20, 640), ["#f0d080", "#8a7030"], 90, (2, 5), (14, 40), 0.4, -math.pi / 2, 0.2)
    grass_floor(c, rng, 612, "#7a8a46", "#5a6a32", "#1a2010")
    hedge(c, rng, -40, 420, 640, 90)
    hedge(c, rng, 900, 1320, 640, 100)
    oak(c, rng, 640, 612, 64, "#2a3a1e", "#44582a", "#8a9a4a")
    dirt_path(c, rng, 712, 56)
    c.obj("M 300 700 L 300 650 Q 320 630 340 650 L 340 700 Z", "#9a9488", "v")
    vignette(c, 0.45)


def tf_tull(c, rng):
    heaven(c, rng, "gold", (300, 430), 560, 3)
    hills(c, rng, 560, 60, "#8a9a50", "#a0a0a8")
    grass_floor(c, rng, 604, "#8a8a46", "#6a6a32", "#1a1c10")
    # The farmhouse.
    facade(c, rng, 160, 520, 630, 200, 110, "#d3c09c", "#c0a050", windows=[(220, 500, 34, 40, True), (420, 500, 34, 40, False)], chimney=440)
    wood_door(c, 310, 548, 56, 82, "#6a4a30", arch=False)
    # The barn, its big doors open.
    facade(c, rng, 820, 1220, 640, 230, 140, "#8a4030", "#5a4a40", roof_kind="gable")
    c.lin(rect(950, 470, 140, 170), [(0, "#1a1008", 1), (1, "#3a2414", 1)])
    c.obj(rect(900, 470, 50, 170) + " " + rect(1090, 470, 50, 170), "#9a5040", "v", "wood")
    c.stroke("M 900 470 L 950 640 M 950 470 L 900 640 M 1090 470 L 1140 640 M 1140 470 L 1090 640", "#e0d0b0", 4, 0.8)
    # Haystacks, a cart, the fence.
    for x0, r in [(620, 50), (690, 40)]:
        c.obj(smooth([(x0 - r, 630), (x0 - r * 0.8, 630 - r * 1.2), (x0, 630 - r * 1.6), (x0 + r * 0.8, 630 - r * 1.2), (x0 + r, 630)]), "#d0a850", "v")
    fence(c, rng, 0, 150, 640)
    fence(c, rng, 1220, 1290, 640)
    c.obj("M 700 700 L 830 700 L 820 660 L 710 660 Z", "#7a5a3a", "v", "wood")
    c.obj(ellipse(720, 704, 22, 22) + " " + ellipse(810, 704, 22, 22), "#4a3424", "v", "wood")
    dirt_path(c, rng, 716, 46, "#8a6c4a")
    vignette(c, 0.45)


def tf_orchard(c, rng):
    heaven(c, rng, "gold", (900, 440), 560, 3)
    hills(c, rng, 556, 50, "#7a8a46", "#9a98a8")
    grass_floor(c, rng, 604, "#7a8a46", "#5a6a32", "#1a2010", flowers=False)
    # The Eschbach cottage, half hidden at the left.
    facade(c, rng, -20, 200, 630, 170, 90, "#c8b49a", "#4e5a74", windows=[(60, 520, 30, 36, True)], chimney=140)
    # Rows of apple trees.
    for x0 in (330, 560, 1180):
        oak(c, rng, x0, 612, 54, "#2a3a1e", "#44582a", "#8a9a4a")
        dots(c, rng, 470, 560, 10, ["#c03a2a", "#e05a3a"], (4, 6), x0 - 50, x0 + 50, 1)
    # Scarecrows on their posts at the back of the field.
    # Two different scarecrows: an upright one in a pointed hat and a crow perched on its arm, and an older one
    # leaning on its post in a wide-brimmed hat, coat ragged, straw poking out.
    sx = 760
    c.obj(rect(sx - 4, 470, 8, 160), "#5a4030", "v", "wood")
    c.obj(rect(sx - 50, 520, 100, 8), "#5a4030", "h", "wood")
    c.obj(poly([(sx - 30, 520), (sx + 30, 520), (sx + 24, 590), (sx - 24, 590)]), "#6a5a40", "v")
    c.obj(poly([(sx - 24, 590), (sx - 16, 604), (sx - 10, 590), (sx - 2, 606), (sx + 6, 590), (sx + 14, 602), (sx + 24, 590)]), "#6a5a40", "v")
    c.obj(ellipse(sx, 500, 18, 20), "#c0a870", "v")
    c.obj(poly([(sx - 26, 488), (sx, 462), (sx + 26, 488)]), "#3a3024", "v")
    c.obj(ellipse(sx + 44, 512, 9, 6), "#1c1a1e", "v")          # the crow on the arm
    c.obj(poly([(sx + 50, 510), (sx + 58, 508), (sx + 51, 513)]), "#c8a040", "v")
    sx, tilt = 1010, 9
    def lean(pts):
        return [(x + (520 - y) * tilt / 100.0, y) for x, y in pts]
    c.obj(poly(lean([(sx - 4, 480), (sx + 4, 480), (sx + 4, 630), (sx - 4, 630)])), "#4e3828", "v", "wood")
    c.obj(poly(lean([(sx - 46, 528), (sx + 46, 532), (sx + 46, 539), (sx - 46, 535)])), "#4e3828", "h", "wood")
    c.obj(poly(lean([(sx - 28, 528), (sx + 28, 530), (sx + 30, 584), (sx + 8, 576), (sx - 6, 590), (sx - 26, 580)])), "#4a5a5a", "v")
    for dx in (-44, 44):
        c.stroke("M %s %s l %s 9 M %s %s l %s 7" % (f(sx + dx + 1), f(533), "-6" if dx < 0 else "6", f(sx + dx + 2), f(531), "-2" if dx < 0 else "3"), "#c8a860", 2)
    c.obj(ellipse(sx + 3, 508, 17, 18), "#b49c66", "v")
    c.obj(ellipse(sx + 5, 492, 32, 6), "#5a4a2a", "v")           # wide brim
    c.obj(poly(lean([(sx - 12, 492), (sx + 14, 490), (sx + 10, 474), (sx - 10, 476)])), "#5a4a2a", "v")
    # Pumpkins across the floor.
    for _ in range(22):
        px, py = rng.uniform(380, 1250), rng.choice([rng.uniform(640, 660), rng.uniform(770, 800)])
        r = rng.uniform(12, 22)
        c.obj(ellipse(px, py - r * 0.7, r * 1.25, r * 0.8), "#d07020", "v")
        c.stroke("M %s %s L %s %s" % (f(px), f(py - r * 1.4), f(px + 3), f(py - r * 1.8)), "#3a4a1a", 3)
    fence(c, rng, 220, 380, 640)
    vignette(c, 0.45)


def forest_back(c, rng, light="#c0d090", glow_x=640):
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#1a2418", 1), (0.5, "#3a4a2a", 1), (1, "#1a2012", 1)])
    c.glow(glow_x, 380, 520, 300, light, 0.35)
    for _ in range(22):
        x = rng.uniform(-40, W + 40)
        c.obj(rect(x - 14, 180, 28, 460), rng.choice(["#2a3024", "#343a2a", "#22281e"]), "v", "wood", False)
    for _ in range(9):
        crown(c, rng, rng.uniform(-40, W + 40), rng.uniform(160, 300), rng.uniform(140, 220), rng.uniform(70, 110),
              "#1a2414", "#2e3e22", "#5a6a3a", None, 8)
    haze(c, 430, 640, light, 0.18)


def big_trunk(c, rng, x, w=70, col="#3a2a1e"):
    t = poly([(x - w / 2 - 20, 660), (x - w / 2, 600), (x - w / 2 + 6, 120), (x + w / 2 - 6, 120), (x + w / 2, 600), (x + w / 2 + 24, 660)])
    c.obj(t, col, "v", "wood")
    brush(c, rng, t, (x - w, 120, x + w, 660), ["#5a4430", "#1a120c"], 30, (2, 4), (40, 120), 0.4, math.pi / 2, 0.02)


def ferns(c, rng, x0, x1, y0, y1, n, col="#3a5a2a"):
    d = []
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        for a in (-2.4, -1.9, -1.2, -0.7):
            ln = rng.uniform(20, 40)
            d.append("M %s %s Q %s %s %s %s" % (f(x), f(y), f(x + math.cos(a) * ln * 0.6), f(y + math.sin(a) * ln * 0.9),
                                                f(x + math.cos(a) * ln), f(y + math.sin(a) * ln * 0.6)))
    c.stroke(" ".join(d), col, 3, 0.85)


def lw_path(c, rng):
    forest_back(c, rng)
    grass_floor(c, rng, 604, "#4a5a2e", "#34421e", "#10160a", flowers=False)
    dirt_path(c, rng, 712, 54, "#6a5438", "#2a1e14")
    big_trunk(c, rng, 90, 90)
    big_trunk(c, rng, 1200, 100)
    big_trunk(c, rng, 470, 50, "#2e2218")
    c.stroke("M 1160 300 Q 1080 280 1000 300", "#3a2a1e", 16)
    c.stroke("M 1012 302 L 1012 340", "#2a2622", 2)
    red_lantern(c, 1012, 352)
    ferns(c, rng, -20, 380, 600, 660, 16)
    ferns(c, rng, 880, 1300, 600, 660, 16)
    dots(c, rng, 300, 600, 40, ["#e0f0b0"], (1, 2), 300, 1000, 0.5)
    vignette(c, 0.55)


def lw_camp(c, rng):
    forest_back(c, rng, "#e0a070", 760)
    grass_floor(c, rng, 604, "#4a5030", "#34381e", "#10120a", flowers=False)
    rock_floor(c, rng, 650, "#5a4a36", "#14100a")
    # Tents.
    for x0, w, h, col in [(120, 220, 150, "#8a7a5a"), (820, 300, 200, "#7a5a4a")]:
        c.obj(poly([(x0, 640), (x0 + w / 2, 640 - h), (x0 + w, 640)]), col, "v", "cloth")
        c.fill(poly([(x0 + w / 2 - 26, 640), (x0 + w / 2, 640 - h * 0.6), (x0 + w / 2 + 26, 640)]), "#1a120c")
    # The campfire and lines of red lanterns.
    c.glow(560, 640, 260, 120, "#ff8a40", 0.4)
    c.fill("M 530 650 Q 545 600 560 586 Q 575 610 590 650 Z", "#ffb040")
    c.obj(rect(520, 646, 80, 10), "#3a2616", "h", "wood")
    c.stroke("M 0 420 Q 320 470 640 430 Q 960 400 1280 440", "#2a2622", 2)
    for x in (160, 330, 500, 780, 950, 1120):
        red_lantern(c, x, 450 + (10 if x < 640 else -4), 0.8)
    for x0 in (380, 700, 1180):
        crate(c, x0, 650, 46, "#6a4a30")
        c.fill(rect(x0 - 12, 618, 24, 10), "#e05040", 0.8)
    vignette(c, 0.6)


def lw_den(c, rng):
    forest_back(c, rng, "#a0b080", 820)
    rock_floor(c, rng, 604, "#4a4030", "#100c08")
    # A rocky hollow with the den's black mouth.
    c.obj(smooth([(500, 650), (560, 470), (720, 380), (920, 390), (1060, 480), (1120, 650)]), "#5a5040", "v")
    c.fill(smooth([(660, 650), (690, 540), (800, 500), (900, 540), (930, 650)]), "#0a0806")
    for x, y, r in [(420, 650, 50), (1180, 660, 64), (240, 670, 30), (980, 670, 26)]:
        rock(c, rng, x, y, r, "#6a6050")
    c.stroke("M 560 690 L 600 676 M 610 700 L 640 690", "#e0d8c0", 4, 0.8)
    big_trunk(c, rng, 120, 80, "#2e2218")
    ferns(c, rng, -20, 300, 600, 660, 12, "#2e4a22")
    vignette(c, 0.65)


def gp_cliffs(c, rng):
    heaven(c, rng, "dusk", (980, 480), 520, 4)
    gulls(c, rng, 8, 500, 1100, 240, 380)
    sea(c, rng, 500, 640, 980)
    # The cliff top, falling away to the sea on the right.
    top = smooth([(-40, 600), (300, 590), (700, 596), (1000, 600), (1140, 610), (1320, 640), (1320, 910), (-40, 910)])
    c.lin(top, [(0, "#6a7a40", 1), (0.2, "#4a5a2a", 1), (1, "#141a0c", 1)])
    brush(c, rng, top, (-20, 580, W + 20, 910), ["#8a9a4a", "#2e3a1a"], 140, (4, 10), (60, 200), 0.1)
    tufts(c, rng, 610, 650, 120, "#9aa060", 0.5, 6, 12)
    # The lighthouse.
    lx = 300
    c.obj(poly([(lx - 70, 640), (lx - 46, 230), (lx + 46, 230), (lx + 70, 640)]), "#e0d8c8", "v")
    c.fill(poly([(lx - 62, 520), (lx + 62, 520), (lx + 66, 580), (lx - 66, 580)]) + " " + poly([(lx - 54, 380), (lx + 54, 380), (lx + 58, 440), (lx - 58, 440)]),
           "#b04a3a", 0.9)
    c.obj(rect(lx - 60, 214, 120, 18), "#3a3634", "h", "metal")
    c.lin(rect(lx - 36, 150, 72, 64), [(0, "#3a4458", 1), (1, "#1a2030", 1)])
    c.obj(poly([(lx - 44, 150), (lx, 110), (lx + 44, 150)]), "#3a3634", "v", "metal")
    wood_door(c, lx - 26, 560, 52, 80, "#4a3020")
    # The path down to the cave: steps cut into the cliff edge.
    x, y, w, h = door_rect("gp_cliffs", "gp_cave")
    c.obj(smooth([(x - 30, y + h), (x + 10, y + 30), (x + w * 0.6, y), (x + w + 40, y + 20), (x + w + 60, y + h)]), "#6a5e54", "v")
    for i in range(5):
        sy = y + h - 10 - i * 20
        c.obj(rect(x + 20 + i * 18, sy - 10, w - 40 - i * 18, 12), "#9a8e7a", "h", "cloth", False)
    post_lantern(c, x - 20, y + h, 150)
    c.obj(rect(700, 600, 12, 50), "#5a4030", "v", "wood")
    c.stroke("M 706 600 L 706 560", "#5a4030", 4)
    red_lantern(c, 716, 572, 0.7)
    vignette(c, 0.5)


def sea_cave_back(c, rng, mouth_x=760):
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#0e1014", 1), (0.5, "#22262c", 1), (1, "#0a0c0e", 1)])
    # The mouth of the cave, open to the evening sea.
    mouth = smooth([(mouth_x - 220, 600), (mouth_x - 160, 380), (mouth_x, 300), (mouth_x + 170, 360), (mouth_x + 230, 600)])
    c.raw('<g clip-path="url(#%s)">' % c.clip(mouth))
    sky(c, SKIES["dusk"][0], 520)
    sea(c, rng, 500, 610, mouth_x)
    c.raw("</g>")
    c.glow(mouth_x, 520, 360, 200, "#f4ae78", 0.25)
    for _ in range(46):
        x, y = rng.uniform(-40, W + 40), rng.uniform(120, 640)
        if abs(x - mouth_x) < 200 and 320 < y < 600:
            continue
        c.fill(blob(rng, x, y, rng.uniform(40, 110), rng.uniform(26, 70), 8, 0.25), rng.choice(["#2a2e34", "#1a1d22", "#343840"]), 0.6)
    brush(c, rng, back, (-20, 100, W + 20, 640), ["#4a5058", "#101216", "#3a4048"], 120, (4, 10), (20, 70), 0.08, 0.9, 0.3)


def gp_cave(c, rng):
    sea_cave_back(c, rng, 700)
    rock_floor(c, rng, 606, "#3e4248", "#0c0d10")
    # A tide pool and wet glints.
    c.lin(ellipse(640, 780, 260, 30), [(0, "#4a6a8a", 0.8), (1, "#1a2a3a", 0.9)])
    c.stroke("M 440 776 L 520 776 M 600 786 L 700 786", "#f4ae78", 1.6, 0.5)
    # The path up to the Point.
    x, y, w, h = door_rect("gp_cave", "gp_cliffs")
    c.lin(rect(x, y, w, h), [(0, "#f0d0a0", 0.85), (0.5, "#6a5a4a", 1), (1, "#1a1a1a", 1)])
    for i in range(6):
        c.obj(rect(x + 6 + i * 10, y + h - 14 - i * 26, w - 12 - i * 20, 14), "#5a5a5a", "h", "cloth", False)
    # Chains on the rock where the keeper was held.
    c.obj(smooth([(960, 650), (980, 520), (1060, 480), (1130, 520), (1150, 650)]), "#3a3e44", "v")
    c.stroke("M 1010 560 Q 1030 600 1040 640 M 1090 560 Q 1080 600 1070 640", "#8a8a8a", 3, 0.9)
    lantern(c, 1200, 470, 0.9)
    vignette(c, 0.7)


def gp_hold(c, rng):
    sea_cave_back(c, rng, 420)
    rock_floor(c, rng, 606, "#3e3a34", "#0c0b0a")
    # Salvage: crates, barrels and the broken bow of a ship.
    c.obj("M 900 650 L 960 400 Q 1100 330 1300 360 L 1300 650 Z", "#4a3020", "v", "wood")
    c.stroke(" ".join("M %d 650 L %d 380" % (x, x + 30) for x in range(940, 1300, 50)), "#2a1a10", 2, 0.6)
    c.stroke("M 960 400 L 880 250", "#3a2616", 14)
    for x0, y0, s in [(140, 650, 54), (200, 650, 46), (170, 604, 44), (760, 650, 40)]:
        crate(c, x0, y0, s)
    for x0 in (60, 820):
        barrel(c, x0, 650, 1.1)
    for x in (250, 620, 1000):
        red_lantern(c, x, 460, 0.9)
    dots(c, rng, 640, 660, 20, ["#d0b060"], (2, 4), 100, 300, 0.9)   # spilled coin
    vignette(c, 0.7)


# --------------------------------------------------------------------------- Eisenfurt

def chess_piece(c, kind, x, base, s, col, edge="#1a1614"):
    """A chess piece silhouette standing on `base` (pawn, knight, bishop, rook, queen, king)."""
    foot = poly([(x - 18 * s, base), (x - 14 * s, base - 8 * s), (x + 14 * s, base - 8 * s), (x + 18 * s, base)])
    body = poly([(x - 11 * s, base - 8 * s), (x - 6 * s, base - 34 * s), (x + 6 * s, base - 34 * s), (x + 11 * s, base - 8 * s)])
    parts = [foot, body]
    if kind == "pawn":
        parts.append(ellipse(x, base - 42 * s, 9 * s, 9 * s))
    elif kind == "rook":
        parts.append(rect(x - 11 * s, base - 50 * s, 22 * s, 16 * s))
        parts.append(rect(x - 11 * s, base - 56 * s, 6 * s, 7 * s) + " " + rect(x - 3 * s, base - 56 * s, 6 * s, 7 * s) + " "
                     + rect(x + 5 * s, base - 56 * s, 6 * s, 7 * s))
    elif kind == "bishop":
        parts.append("M %s %s Q %s %s %s %s Q %s %s %s %s Z" % (f(x - 9 * s), f(base - 34 * s), f(x - 12 * s), f(base - 52 * s), f(x), f(base - 62 * s),
                                                               f(x + 12 * s), f(base - 52 * s), f(x + 9 * s), f(base - 34 * s)))
    elif kind == "knight":
        parts.append(poly([(x - 10 * s, base - 34 * s), (x - 12 * s, base - 52 * s), (x - 2 * s, base - 64 * s), (x + 4 * s, base - 62 * s),
                           (x + 14 * s, base - 48 * s), (x + 10 * s, base - 44 * s), (x + 2 * s, base - 48 * s), (x + 8 * s, base - 34 * s)]))
    elif kind in ("queen", "king"):
        parts.append(poly([(x - 10 * s, base - 34 * s), (x - 14 * s, base - 56 * s), (x - 6 * s, base - 48 * s), (x, base - 60 * s),
                           (x + 6 * s, base - 48 * s), (x + 14 * s, base - 56 * s), (x + 10 * s, base - 34 * s)]))
        if kind == "king":
            parts.append(rect(x - 2 * s, base - 72 * s, 4 * s, 14 * s) + " " + rect(x - 6 * s, base - 68 * s, 12 * s, 4 * s))
    c.obj(" ".join(parts), col, "v", "metal")
    c.stroke(" ".join(parts), edge, 1.2, 0.5)


def checker_banner(c, x, y, w, h, light="#e8e4dc", dark="#2a2a30", n=4):
    """A hanging banner of black and white squares with a pointed tail."""
    c.stroke("M %s %s L %s %s" % (f(x - 8), f(y), f(x + w + 8), f(y)), "#3a2616", 6)
    c.obj(poly([(x, y), (x + w, y), (x + w, y + h), (x + w / 2, y + h + w * 0.4), (x, y + h)]), dark, "v", "cloth")
    sq = w / n
    cells = []
    for row in range(int(h / sq)):
        for col in range(n):
            if (row + col) % 2 == 0:
                cells.append(rect(x + col * sq, y + row * sq, sq, sq))
    c.fill(" ".join(cells), light, 0.9)


def checker_floor(c, rng, y0=612, light="#d8ccb4", dark="#3a3430", horizon=300):
    """A chessboard floor in perspective, vanishing towards (640, horizon)."""
    area = rect(-10, y0, W + 20, H - y0 + 10)
    c.lin(area, [(0, dark, 1), (1, mixhex(dark, "#000000", 0.5), 1)])
    vx = 640
    rows = []
    y = y0
    k = 0
    while y < H + 40:
        hgt = 16 + k * 9
        rows.append((y, y + hgt))
        y += hgt
        k += 1
    cols = list(range(-14, 15))
    cells = []
    for ri, (ya, yb) in enumerate(rows):
        for ci in cols:
            if (ri + ci) % 2:
                continue
            def px(col, yy):
                return vx + col * 92 * (yy - horizon) / (y0 + 200 - horizon)
            cells.append(poly([(px(ci, ya), ya), (px(ci + 1, ya), ya), (px(ci + 1, yb), yb), (px(ci, yb), yb)]))
    c.fill(" ".join(cells), light, 0.85)
    brush(c, rng, area, (-20, y0, W + 20, H), [mixhex(light, "#ffe0b0", 0.3), mixhex(dark, "#000000", 0.4)], 90, (3, 8), (30, 120), 0.1)
    c.lin(area, [(0, "#000000", 0), (0.35, "#000000", 0.12), (1, "#000000", 0.65)])


def ef_quay(c, rng):
    heaven(c, rng, "gold", (900, 430), 540, 3)
    # The city across the river: towers, guild houses and the long bridge.
    far = "#8a8aa0"
    for x0, w, h in [(40, 70, 170), (140, 90, 120), (420, 60, 210), (520, 110, 140), (700, 80, 190), (820, 120, 120), (1180, 90, 160)]:
        c.obj(rect(x0, 520 - h, w, h), far, "v")
        c.obj(poly([(x0 - 6, 520 - h), (x0 + w / 2, 520 - h - 40), (x0 + w + 6, 520 - h)]), "#6a6a86", "v")
    for x0 in (450, 735):
        c.obj(rect(x0, 300, 22, 60), "#7a7a92", "v")
        c.obj(poly([(x0 - 4, 300), (x0 + 11, 250), (x0 + 26, 300)]), "#5a5a78", "v")
    c.glow(640, 500, 600, 60, "#f4c88a", 0.25)
    sea(c, rng, 520, 610, 900, "#c8b090", "#2e4058", "#ffe8b0")
    # The stone bridge of many arches.
    c.obj(rect(-10, 452, W + 20, 26), "#9a9080", "h")
    holes = []
    for i in range(9):
        x = -40 + i * 160
        holes.append("M %s 610 L %s 520 Q %s 478 %s 520 L %s 610 Z" % (f(x + 20), f(x + 20), f(x + 80), f(x + 140), f(x + 140)))
    c.obj(rect(-10, 476, W + 20, 134), "#857a6c", "v")
    c.lin(" ".join(holes), [(0, "#4a5a70", 1), (1, "#2a3448", 1)])
    c.stroke(" ".join("M %d 452 L %d 432" % (x, x) for x in range(10, W, 40)), "#6a6050", 5, 0.8)
    # The barge home, moored on the left.
    x, y, w, h = door_rect("ef_quay", "mb_quay")
    hull_y = 572
    c.obj(rect(x + 30, hull_y - 44, 100, 46), "#6a4a30", "v", "wood")
    c.obj(poly([(x + 22, hull_y - 44), (x + 80, hull_y - 64), (x + 138, hull_y - 44)]), "#4a3424", "v", "wood")
    window(c, x + 60, hull_y - 36, 18, 16, True)
    c.stroke("M %s %s L %s %s" % (x + 170, hull_y, x + 170, hull_y - 210), "#2e2418", 5)
    c.stroke("M %s %s L %s %s" % (x + 170, hull_y - 200, x + 40, hull_y - 44), "#2e2418", 1.5, 0.7)
    c.obj("M %s %s L %s %s Q %s %s %s %s L %s %s Q %s %s %s %s Z" % (x - 40, hull_y, x + w + 60, hull_y, x + w + 40, hull_y + 30, x + w, hull_y + 34,
                                                                    x - 10, hull_y + 34, x - 34, hull_y + 26, x - 40, hull_y), "#4a3020", "v", "wood")
    c.stroke("M %s %s L %s %s" % (x - 30, hull_y + 12, x + w + 50, hull_y + 12), "#2a1a10", 2, 0.7)
    # The Duel Hall: a tall stone front with a checkered banner and its great door.
    x, y, w, h = door_rect("ef_quay", "ef_hall")
    facade(c, rng, 760, 1290, 650, 330, 80, "#a49a8a", "#3a3a48", stone=True, roof_kind="gable",
           windows=[(800, 380, 30, 60, True), (1180, 380, 30, 60, True), (1230, 520, 26, 44, False)])
    stone_arch(c, rng, x, y, w, h, "#8a8070", "#1a120c")
    wood_door(c, x + 8, y + 12, w - 16, h - 12, "#3a2616")
    for bx in (830, 1110):
        checker_banner(c, bx, 400, 44, 110)
    chess_piece(c, "rook", x + w / 2, y - 40, 0.9, "#2a2a30", "#e8e4dc")
    lantern(c, x - 20, y + 20, 0.9)
    lantern(c, x + w + 20, y + 20, 0.9)
    # The quay itself.
    c.obj(rect(-10, 606, W + 20, 12), "#857a6c", "h")
    cobbles(c, rng, 616)
    for x0, y0, s in [(620, 700, 40), (660, 700, 34)]:
        crate(c, x0, y0, s)
    barrel(c, 300, 664)
    gulls(c, rng, 3, 200, 700, 220, 300)
    vignette(c, 0.45)


def ef_hall(c, rng):
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#1a1614", 1), (0.6, "#3a3230", 1), (1, "#141010", 1)])
    # Stone walls, tall windows and the gallery.
    wall = rect(-10, 200, W + 20, 420)
    c.lin(wall, [(0, "#7a7266", 1), (1, "#4a443c", 1)])
    brush(c, rng, wall, (-20, 200, W + 20, 620), ["#9a9284", "#2a2620"], 110, (4, 10), (30, 90), 0.16, math.pi / 2)
    courses = []
    for i, y in enumerate(range(212, 620, 22)):
        courses.append("M -10 %d L %d %d" % (y, W + 10, y))
        for x in range(-10 + (0 if i % 2 else 22), W, 44):
            courses.append("M %d %d L %d %d" % (x, y - 22, x, y))
    c.stroke(" ".join(courses), "#2a2620", 1.1, 0.35)
    for wx in (330, 640, 950):
        c.lin("M %s 470 L %s 290 Q %s 230 %s 290 L %s 470 Z" % (wx - 40, wx - 40, wx, wx + 40, wx + 40), [(0, "#f0dcb0", 1), (1, "#a08a60", 1)])
        c.glow(wx, 400, 160, 220, "#ffe0a0", 0.25)
        c.stroke("M %s 230 L %s 470 M %s 350 L %s 350" % (wx, wx, wx - 40, wx + 40), "#2a2620", 3, 0.9)
    # Sunbeams onto the ring.
    for wx in (330, 640, 950):
        c.fill(poly([(wx - 40, 470), (wx + 40, 470), (wx + 160, 760), (wx - 20, 760)]), "#ffe8b8", 0.07)
    # The six ranks, as pieces on a shelf over the ring, and banners between them.
    c.obj(rect(160, 196, 960, 16), "#3a2616", "h", "wood")
    for i, kind in enumerate(["pawn", "knight", "bishop", "rook", "queen", "king"]):
        chess_piece(c, kind, 250 + i * 156, 196, 1.15, "#e8e4dc" if i % 2 == 0 else "#2a2a30", "#1a1614")
    for bx in (470, 780):
        checker_banner(c, bx, 230, 40, 100)
    # The gallery rail with the onlookers' heads.
    c.obj(rect(-10, 540, W + 20, 20), "#4a3020", "h", "wood")
    c.stroke(" ".join("M %d 560 L %d 610" % (x, x) for x in range(0, W, 36)), "#3a2616", 6)
    heads = " ".join(ellipse(x + rng.uniform(-8, 8), 526 + rng.uniform(-4, 4), 13, 15) for x in range(260, 1240, 46) if rng.random() < 0.75)
    c.fill(heads, "#1e1814", 0.85)
    # The door back out.
    x, y, w, h = door_rect("ef_hall", "ef_quay")
    stone_arch(c, rng, x, y, w, h, "#8a8070", "#c8b088")
    c.lin(rect(x, y + h * 0.4, w, h * 0.6), [(0, "#e0c898", 1), (1, "#8a7a5a", 1)])
    checker_floor(c, rng, 616)
    # The ring's rope and posts.
    for px in (180, 1110):
        c.obj(rect(px, 590, 16, 110), "#3a2616", "v", "wood")
    c.stroke("M 188 600 Q 640 630 1118 600 M 188 640 Q 640 670 1118 640", "#b09060", 4, 0.8)
    c.glow(640, 700, 520, 140, "#ffd890", 0.12)
    vignette(c, 0.55)


SCREEN_FUNCS = {
    "abbey_garden": abbey_garden, "abbey_yard": abbey_yard, "abbey_cellar": abbey_cellar,
    "mb_road": mb_road, "mb_square": mb_square, "mb_quay": mb_quay, "mb_inn": mb_inn,
    "mine_mouth": mine_mouth, "mine_gallery": mine_gallery, "mine_vein": mine_vein,
    "tf_lane": tf_lane, "tf_tull": tf_tull, "tf_orchard": tf_orchard,
    "lw_path": lw_path, "lw_camp": lw_camp, "lw_den": lw_den,
    "gp_cliffs": gp_cliffs, "gp_cave": gp_cave, "gp_hold": gp_hold,
    "ef_quay": ef_quay, "ef_hall": ef_hall,
}


# --------------------------------------------------------------------------- output


def generate(names):
    for name in names:
        c = Scene(seed=11)
        SCREEN_FUNCS[name](c, random.Random(name))
        c.write(name)


def bundle():
    out = {"size": [W, H], "stand": STAND, "scenes": {}}
    for name in SCREENS:
        with open(os.path.join(SRC, name + ".svg")) as fh:
            out["scenes"][name] = fh.read()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
    print("wrote %s: %d scenes, %d KB" % (os.path.relpath(OUT), len(out["scenes"]), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    missing = [s for s in SCREENS if s not in SCREEN_FUNCS]
    assert not missing, "no painting for: %s" % missing
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--bundle" not in sys.argv:
        generate(args or list(SCREEN_FUNCS))
    bundle()
