#!/usr/bin/env python3
"""Writes the battle backdrops in the game's art style (B · Oil Painting, see docs/ART.md):

    python3 tools/make_backdrops.py            # regenerate art/backdrops/*.svg and bundle them
    python3 tools/make_backdrops.py --bundle   # only re-bundle (after editing an SVG by hand)

- art/backdrops/<scene>.svg   one painting per battle scene (the editable source)
- assets/art/backdrops.json   the same SVGs plus the canvas size and stand line, which the game reads (scripts/ui/scenery.gd)

Canvas: 1280 x 900. The fighters' feet go on the stand line (y = 635). The game scales a backdrop to cover the battle
area and shifts it so the stand line meets the fighters' feet, so on a 16:9 screen roughly y 180..900 shows; the extra
sky at the top is for taller screens, and everything below ~y 650 sits behind the action bar. Keep the band between
the fighters (x ~280..1000, y ~270..640) calm; put busy detail at the sides.
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from make_art import Svg, fixed, ellipse, mixhex  # noqa: E402  (shared SVG writer and B shading)

SRC = os.path.join(HERE, "..", "art", "backdrops")
OUT = os.path.join(HERE, "..", "assets", "art", "backdrops.json")
W, H, STAND = 1280, 900, 635
SCENES = ["meadow", "town", "forest", "cave", "fields", "ruins", "crypt"]


def f(x):
    return "%.1f" % x


# --------------------------------------------------------------------------- canvas


class Canvas(Svg):
    def raw(self, s):
        self.body.append(s)

    def lin(self, d, stops, axis="h"):
        """Path filled with a gradient; axis "h" runs top to bottom, "v" left to right. stops: (offset, colour, alpha)."""
        self.raw('<path d="%s" fill="url(#%s)"/>' % (d, self.grad(stops, axis)))

    def fill(self, d, col, alpha=1.0):
        self.raw('<path d="%s" fill="%s" fill-opacity="%g"/>' % (d, col, alpha))

    def stroke(self, d, col, width, alpha=1.0):
        self.raw('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g" stroke-linecap="round" '
                 'stroke-linejoin="round"/>' % (d, col, width, alpha))

    def glow(self, cx, cy, rx, ry, col, alpha=0.5, core=0.0):
        """A soft radial light (no filters): fades from `alpha` at the centre to nothing at the edge."""
        gid = self.uid("r")
        self.defs.append('<radialGradient id="%s" cx="0.5" cy="0.5" r="0.5"><stop offset="%g" stop-color="%s" stop-opacity="%g"/>'
                         '<stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (gid, core, col, alpha, col))
        self.raw('<ellipse cx="%s" cy="%s" rx="%s" ry="%s" fill="url(#%s)"/>' % (f(cx), f(cy), f(rx), f(ry), gid))

    def obj(self, d, col, axis="v", kind="cloth", outline=True):
        """A solid form in the B treatment (lit from the upper left, cool shade, rim light)."""
        self.shape(d, fixed(col), axis, kind, outline)

    def write(self, name):
        text = ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 %d %d">\n<defs>%s</defs>\n%s\n</svg>\n'
                % (W, H, W, H, "".join(self.defs), "\n".join(self.body)))
        os.makedirs(SRC, exist_ok=True)
        with open(os.path.join(SRC, name + ".svg"), "w") as fh:
            fh.write(text)


# --------------------------------------------------------------------------- shapes


def catmull(points, closed=False):
    """Smooth cubic segments through the points (Catmull-Rom), as "C ..." commands from points[0]."""
    n = len(points)
    out = []
    for i in range(n if closed else n - 1):
        p0 = points[(i - 1) % n] if closed else points[max(i - 1, 0)]
        p1, p2 = points[i], points[(i + 1) % n]
        p3 = points[(i + 2) % n] if closed else points[min(i + 2, n - 1)]
        c1 = (p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6)
        c2 = (p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6)
        out.append("C %s %s %s %s %s %s" % (f(c1[0]), f(c1[1]), f(c2[0]), f(c2[1]), f(p2[0]), f(p2[1])))
    return " ".join(out)


def smooth(points):
    return "M %s %s %s Z" % (f(points[0][0]), f(points[0][1]), catmull(points, True))


def poly(points):
    return "M " + " L ".join("%s %s" % (f(x), f(y)) for x, y in points) + " Z"


def rect(x, y, w, h):
    return poly([(x, y), (x + w, y), (x + w, y + h), (x, y + h)])


def blob(rng, cx, cy, rx, ry, n=9, jit=0.16):
    return smooth([(cx + math.cos(2 * math.pi * i / n) * rx * (1 + rng.uniform(-jit, jit)),
                    cy + math.sin(2 * math.pi * i / n) * ry * (1 + rng.uniform(-jit, jit))) for i in range(n)])


def ridge(rng, y, amp, step, bottom=H + 10, x0=-30, x1=W + 30, freq=0.006):
    """A smooth line of hills: `y` is the base, peaks rise up to `amp` above it."""
    phase = rng.uniform(0, 6.28)
    pts, x = [], x0
    while x < x1 + step:
        pts.append((x, y - amp * (0.5 + 0.5 * math.sin(phase + x * freq)) * rng.uniform(0.7, 1.0)))
        x += step * rng.uniform(0.75, 1.25)
    return "M %s %s %s L %s %s L %s %s Z" % (f(pts[0][0]), f(pts[0][1]), catmull(pts), f(pts[-1][0]), bottom, f(pts[0][0]), bottom)


def wavy_band(rng, y0, y1, amp=6, step=90):
    """A band across the canvas with gently wavy top and bottom edges."""
    top, bot, x = [], [], -30
    while x < W + 30 + step:
        top.append((x, y0 + rng.uniform(-amp, amp)))
        bot.append((x, y1 + rng.uniform(-amp, amp)))
        x += step
    bot.reverse()
    return "M %s %s %s L %s %s %s Z" % (f(top[0][0]), f(top[0][1]), catmull(top), f(bot[0][0]), f(bot[0][1]), catmull(bot))


# --------------------------------------------------------------------------- shared layers
# (ThorVG, Godot's SVG rasterizer, drops a filled path whose long, nearly flat cubic bends both ways. Ground lines are
# therefore splines through several points (`ground`), never one hand-written S-curve across the canvas.)


def ground(rng, y, amp=5, bottom=H + 10):
    pts = [(x, y + rng.uniform(-amp, amp)) for x in (-30, 180, 420, 660, 900, 1120, 1310)]
    return "M %s %s %s L 1310 %d L -30 %d Z" % (f(pts[0][0]), f(pts[0][1]), catmull(pts), bottom, bottom)


def sky(c, stops, y1):
    c.lin(rect(-10, -10, W + 20, y1 + 10), [(o, col, 1) for o, col in stops])


# How much loose brushwork texture to lay down (0.15: a cleaner, smoother finish). Strokes at alpha >= 0.3 draw
# things (wheat, moss, bark, scree) rather than texture and are left alone.
CLEAN = {"count": 0.45, "alpha": 0.5}


def brush(c, rng, clip_d, box, cols, n, width=(6, 18), length=(60, 200), alpha=0.08, angle=0.0, bend=0.15):
    """Oil-paint texture: translucent brush strokes in nearby colours, optionally clipped to a shape."""
    if alpha < 0.3:
        n = max(1, int(n * CLEAN["count"]))
        alpha *= CLEAN["alpha"]
    x0, y0, x1, y1 = box
    per = {}
    widths = [width[0], (width[0] + width[1]) / 2, width[1]]
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        ln = rng.uniform(*length)
        a = angle + rng.uniform(-0.08, 0.08)
        dx, dy = math.cos(a) * ln / 2, math.sin(a) * ln / 2
        b = rng.uniform(-bend, bend)
        per.setdefault((rng.choice(cols), rng.choice(widths)), []).append(
            "M %s %s Q %s %s %s %s" % (f(x - dx), f(y - dy), f(x - dy * b * 2), f(y + dx * b * 2), f(x + dx), f(y + dy)))
    body = "".join('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g" stroke-linecap="round"/>'
                   % (" ".join(ds), col, w, alpha) for (col, w), ds in per.items())
    c.raw('<g clip-path="url(#%s)">%s</g>' % (c.clip(clip_d), body) if clip_d else body)


def cloud(c, rng, cx, cy, w, h, lit, mid, shade, alpha=0.85, under=None):
    """A drifting bank of cloud: overlapping wide ellipses heaped in the middle, lit on top, shaded underneath,
    with a few streaks of brushwork through it."""
    els = []
    for _ in range(int(w / 36) + 5):
        t = rng.uniform(0.04, 0.96)
        rx = w * rng.uniform(0.1, 0.22)
        ry = h * (0.3 + 0.7 * math.sin(math.pi * t)) * rng.uniform(0.7, 1.1)
        els.append((cx - w / 2 + t * w, cy - ry * 0.45 + rng.uniform(-0.08, 0.08) * h, rx, ry))
    body = " ".join(ellipse(*e) for e in els)
    c.lin(body, [(0, lit, alpha), (0.4, mid, alpha), (1, shade, alpha * 0.9)])
    tops = [e for e in els if e[0] < cx + w * 0.2]
    c.fill(" ".join(ellipse(x - rx * 0.12, y - ry * 0.3, rx * 0.66, ry * 0.5) for x, y, rx, ry in tops), lit, alpha * 0.35)
    brush(c, rng, body, (cx - w / 2 - 20, cy - h * 1.4, cx + w / 2 + 20, cy + h * 0.6), [lit, shade, mid], int(w / 8) + 6,
          (2, 6), (30, max(40, w * 0.35)), 0.22, 0.0, 0.08)
    if under:
        c.fill(ellipse(cx + w * 0.05, cy + h * 0.32, w * 0.4, h * 0.08), under, alpha * 0.6)


def haze(c, y0, y1, col, peak=0.3):
    c.lin(rect(-10, y0, W + 20, y1 - y0), [(0, col, 0), (0.5, col, peak), (1, col, 0)])


def vignette(c, strength=0.6, cy=0.5):
    gid = c.uid("r")
    c.defs.append('<radialGradient id="%s" cx="0.5" cy="%g" r="0.72"><stop offset="0.5" stop-color="#000" stop-opacity="0"/>'
                  '<stop offset="1" stop-color="#000" stop-opacity="%g"/></radialGradient>' % (gid, cy, strength))
    c.raw('<rect x="0" y="0" width="%d" height="%d" fill="url(#%s)"/>' % (W, H, gid))


def tufts(c, rng, y0, y1, n, col, alpha=0.6, hmin=8, hmax=22, x0=-10, x1=W + 10, width=1.4):
    d = []
    for _ in range(n):
        x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
        h = rng.uniform(hmin, hmax) * (0.6 + 0.4 * (y - y0) / max(1, y1 - y0))
        for k in (-1, 0, 1):
            d.append("M %s %s Q %s %s %s %s" % (f(x + k * 2), f(y), f(x + k * 3), f(y - h * 0.6), f(x + k * h * 0.35), f(y - h)))
    c.stroke(" ".join(d), col, width, alpha)


def dots(c, rng, y0, y1, n, cols, r=(1.5, 3.0), x0=0, x1=W, alpha=0.9):
    per = {}
    for _ in range(n):
        col = rng.choice(cols)
        rr = rng.uniform(*r)
        per.setdefault(col, []).append(ellipse(rng.uniform(x0, x1), rng.uniform(y0, y1), rr, rr * 0.8))
    for col, ds in per.items():
        c.fill(" ".join(ds), col, alpha)


def road(c, rng, col, edge, y=STAND, half=34, stones=True):
    """The worn path the fighters stand on."""
    band = wavy_band(rng, y - half, y + half + 8, 5, 110)
    c.lin(band, [(0, mixhex(col, "#ffd9a0", 0.12), 1), (0.5, col, 1), (1, mixhex(col, "#121830", 0.3), 1)])
    brush(c, rng, band, (-20, y - half, W + 20, y + half + 8), [mixhex(col, "#ffd9a0", 0.25), mixhex(col, "#121830", 0.4)], 90,
          (3, 8), (40, 140), 0.18)
    ruts = []
    for dy in (-12, 10):
        x, pts = -20, []
        while x < W + 40:
            pts.append((x, y + dy + rng.uniform(-3, 3)))
            x += 120
        ruts.append("M %s %s %s" % (f(pts[0][0]), f(pts[0][1]), catmull(pts)))
    c.stroke(" ".join(ruts), mixhex(col, "#121830", 0.35), 5, 0.3)
    c.stroke(wavy_band(rng, y - half, y + half + 8, 5, 110), edge, 1.4, 0.3)
    if stones:
        dots(c, rng, y - half + 4, y + half + 6, 70, [mixhex(col, "#121830", 0.4), mixhex(col, "#ffd9a0", 0.3)], (1.2, 3.2), alpha=0.6)


def rock(c, rng, x, y, r, col, kind="cloth"):
    c.obj(blob(rng, x, y - r * 0.45, r, r * 0.55, 8, 0.2), col, "v", kind)


def crown(c, rng, cx, cy, rx, ry, dark, mid, lit, rim=None, n=14):
    """Painterly foliage: a lumpy dark mass, mid-tone clumps, and lit clumps towards the upper left (plus an optional
    cool rim on the right)."""
    sil = []
    for i in range(7):
        a = 2 * math.pi * i / 7 + rng.uniform(-0.25, 0.25)
        r = rng.uniform(0.42, 0.6)
        sil.append(blob(rng, cx + math.cos(a) * rx * 0.55, cy + math.sin(a) * ry * 0.5, rx * r, ry * r, 9, 0.15))
    sil.append(blob(rng, cx, cy, rx * 0.72, ry * 0.72, 9, 0.1))
    mass = " ".join(sil)
    c.lin(mass, [(0, mid, 1), (0.55, dark, 1), (1, mixhex(dark, "#000000", 0.35), 1)])
    inner = []
    for _ in range(n):
        a, r = rng.uniform(math.pi * 0.8, math.pi * 2.1), rng.uniform(0.1, 0.62)
        s = rng.uniform(0.2, 0.32)
        inner.append('<path d="%s" fill="%s" fill-opacity="0.9"/>' % (
            blob(rng, cx + math.cos(a) * r * rx - rx * 0.1, cy + math.sin(a) * r * ry - ry * 0.12, rx * s, ry * s * 0.8, 8, 0.22), mid))
    for _ in range(n // 2 + 2):
        a, r = rng.uniform(math.pi * 1.0, math.pi * 1.7), rng.uniform(0.25, 0.75)
        s = rng.uniform(0.12, 0.22)
        inner.append('<path d="%s" fill="%s" fill-opacity="0.85"/>' % (
            blob(rng, cx + math.cos(a) * r * rx, cy + math.sin(a) * r * ry, rx * s, ry * s * 0.75, 7, 0.25), lit))
    if rim:
        for _ in range(5):
            a = rng.uniform(-1.0, 0.5)
            inner.append('<path d="%s" fill="%s" fill-opacity="0.3"/>' % (
                blob(rng, cx + math.cos(a) * rx * 0.85, cy + math.sin(a) * ry * 0.8, rx * 0.16, ry * 0.12, 7, 0.2), rim))
    c.raw('<g clip-path="url(#%s)">%s</g>' % (c.clip(mass), "".join(inner)))


def oak(c, rng, x, y, s, dark, mid, lit, bark="#3a2a1e", rim=None):
    """A broadleaf tree standing at (x, y); `s` is about the crown's radius."""
    trunk = poly([(x - s * 0.2, y + 4), (x - s * 0.1, y - s * 0.4), (x - s * 0.08, y - s * 1.0), (x + s * 0.08, y - s * 1.0),
                  (x + s * 0.11, y - s * 0.4), (x + s * 0.24, y + 4)])
    c.obj(trunk, bark, "v")
    c.stroke("M %s %s Q %s %s %s %s M %s %s Q %s %s %s %s" % (
        f(x), f(y - s * 0.8), f(x + s * 0.3), f(y - s * 1.0), f(x + s * 0.55), f(y - s * 1.25),
        f(x), f(y - s * 0.7), f(x - s * 0.3), f(y - s * 0.95), f(x - s * 0.5), f(y - s * 1.2)), bark, s * 0.08)
    crown(c, rng, x, y - s * 1.45, s * 1.1, s * 0.8, dark, mid, lit, rim, 16)


def pine(c, rng, x, y, h, col, outline=False):
    w = h * 0.32
    pts = [(x, y - h)]
    for i in range(1, 5):
        t = i / 4
        pts += [(x + w * t * 0.8, y - h + h * t * 0.85 - h * 0.05), (x + w * t * 0.45, y - h + h * t * 0.85)]
    right = pts[1:]
    left = [(2 * x - px, py) for px, py in reversed(right)]
    c.obj(poly([pts[0]] + right + [(x + w * 0.1, y), (x - w * 0.1, y)] + left), col, "v", "cloth", outline)


def cypress(c, rng, x, y, h, col, outline=True):
    c.obj(smooth([(x, y - h), (x + h * 0.1, y - h * 0.6), (x + h * 0.11, y - h * 0.2), (x + h * 0.04, y), (x - h * 0.04, y),
                  (x - h * 0.11, y - h * 0.2), (x - h * 0.1, y - h * 0.6)]), col, "v", "cloth", outline)


def window(c, x, y, w, h, lit=True):
    if lit:
        c.glow(x + w / 2, y + h / 2, w * 2.4, h * 1.8, "#ffb860", 0.4)
        c.fill(rect(x, y, w, h), "#ffcf7a")
        c.fill(rect(x, y + h * 0.55, w, h * 0.45), "#e8933c", 0.6)
    else:
        c.fill(rect(x, y, w, h), "#1a1820")
    c.stroke("M %s %s L %s %s" % (f(x + w / 2), f(y), f(x + w / 2), f(y + h)), "#2a1d14", 0.9, 0.7)


def house(c, rng, x, y, w, wall_h, roof_h, wall, roof, lit=(), side_roof=False, chimney=True, door=True):
    """A house with its base centred at (x, y). lit: indexes of lit windows."""
    x0 = x - w / 2
    body = rect(x0, y - wall_h, w, wall_h)
    c.obj(body, wall, "v")
    brush(c, rng, body, (x0, y - wall_h, x0 + w, y), [mixhex(wall, "#ffd9a0", 0.3), mixhex(wall, "#121830", 0.3)], int(w / 6) + 4,
          (2, 5), (8, 26), 0.25, math.pi / 2)
    if side_roof:   # roof seen from the long side: a sloped band
        rp = poly([(x0 - 6, y - wall_h), (x0 + w * 0.12, y - wall_h - roof_h), (x0 + w * 0.88, y - wall_h - roof_h), (x0 + w + 6, y - wall_h)])
        c.obj(rp, roof, "h")
    else:           # gable end: a triangle
        rp = poly([(x0 - 6, y - wall_h), (x, y - wall_h - roof_h), (x0 + w + 6, y - wall_h)])
        c.obj(rp, roof, "v")
    rows = []
    for i in range(1, 5):
        yy = y - wall_h - roof_h * i / 5
        inset = (w * 0.12 * i / 5 if side_roof else (w / 2 + 6) * i / 5)
        rows.append("M %s %s L %s %s" % (f(x0 - 6 + inset), f(yy), f(x0 + w + 6 - inset), f(yy)))
    c.stroke(" ".join(rows), mixhex(roof, "#121830", 0.45), 1.1, 0.5)
    c.stroke("M %s %s L %s %s" % (f(x0 - 6), f(y - wall_h), f(x0 + w + 6), f(y - wall_h)), "#120e10", 2.2, 0.35)   # eave shadow
    if chimney:
        cx = x0 + w * 0.72
        c.obj(rect(cx, y - wall_h - roof_h * 0.9, w * 0.09, roof_h * 0.5), mixhex(wall, "#5a4a40", 0.4), "v")
    n = max(1, int(w / 30))
    for i in range(n):
        wx = x0 + w * (i + 0.5) / n - 5
        if door and i == n // 2 and wall_h > 30:
            c.obj(rect(wx - 1, y - min(26, wall_h * 0.6), 12, min(26, wall_h * 0.6)), "#4a3020", "v")
        else:
            window(c, wx, y - wall_h * 0.68, 10, 13, i in lit)


def lantern(c, x, y, size=1.0, glow=True):
    if glow:
        c.glow(x, y, 170 * size, 140 * size, "#ffb257", 0.32)
        c.glow(x, y, 44 * size, 44 * size, "#ffd48a", 0.6)
    c.obj(poly([(x - 7 * size, y - 9 * size), (x + 7 * size, y - 9 * size), (x + 6 * size, y + 9 * size), (x - 6 * size, y + 9 * size)]),
          "#3a2c22", "v")
    c.fill(rect(x - 4.5 * size, y - 6 * size, 9 * size, 13 * size), "#ffd27a")
    c.obj(poly([(x - 9 * size, y - 9 * size), (x, y - 16 * size), (x + 9 * size, y - 9 * size)]), "#3a2c22", "v")


def gulls(c, rng, n, x0, x1, y0, y1, col="#1e1a24"):
    d = []
    for _ in range(n):
        x, y, s = rng.uniform(x0, x1), rng.uniform(y0, y1), rng.uniform(4, 8)
        d.append("M %s %s Q %s %s %s %s Q %s %s %s %s" % (f(x - s), f(y), f(x - s / 2), f(y - s * 0.6), f(x), f(y), f(x + s / 2), f(y - s * 0.6), f(x + s), f(y)))
    c.stroke(" ".join(d), col, 1.6, 0.8)


def sky_brush(c, rng, y1, cols, n=110):
    brush(c, rng, None, (-40, -10, W + 40, y1), cols, n, (8, 22), (160, 420), 0.035, 0.0, 0.06)


# --------------------------------------------------------------------------- scenes


def meadow(c, rng):
    """Thornvale: rolling meadow at golden hour, the priory far off on a hill."""
    sky(c, [(0, "#1f2a48"), (0.42, "#4c5a84"), (0.78, "#c4918a"), (1, "#f1bf8a")], 560)
    sky_brush(c, rng, 540, ["#f4c896", "#6a6a96", "#2a3456"])
    c.glow(250, 470, 640, 380, "#ffc98a", 0.6)
    c.glow(250, 470, 70, 70, "#fff0c8", 1.0, 0.3)
    for cx, cy, w, h in [(640, 330, 300, 34), (1010, 270, 340, 44), (300, 250, 200, 26), (1210, 330, 200, 22), (460, 200, 240, 28)]:
        cloud(c, rng, cx, cy, w, h, "#ffd9b0", "#b48a96", "#5e5a82", 0.8, "#ffc590")
    c.lin(ridge(rng, 500, 70, 110), [(0, "#7f7fa0", 1), (1, "#a691a0", 1)])
    px, py = 1050, 458   # the priory on a far hill
    c.fill(rect(px - 60, py - 26, 80, 26) + " " + poly([(px - 64, py - 26), (px - 20, py - 46), (px + 24, py - 26)])
           + " " + rect(px + 26, py - 70, 20, 70) + " " + poly([(px + 24, py - 70), (px + 36, py - 92), (px + 48, py - 70)]), "#6f6f90")
    c.glow(px - 30, py - 12, 12, 9, "#ffd08a", 0.9)
    haze(c, 440, 560, "#efbd96", 0.35)
    hills = ridge(rng, 548, 46, 140)
    c.lin(hills, [(0, "#7a8450", 1), (1, "#4d5a34", 1)])
    brush(c, rng, hills, (-20, 480, W + 20, 620), ["#9aa060", "#3e4a2a"], 60, (6, 14), (60, 180), 0.14)
    for x in (30, 120, 200, 990, 1080, 1170, 1250):
        y = 552 + rng.uniform(-6, 4)
        s = rng.uniform(16, 22)
        c.stroke("M %s %s L %s %s" % (f(x), f(y), f(x), f(y - s * 0.8)), "#3a2e24", 3)
        crown(c, rng, x, y - s * 1.3, s * 1.1, s * 0.8, "#3e4c2c", "#55663a", "#8a8a52", None, 6)
    haze(c, 520, 600, "#f3c79e", 0.2)
    fg = ground(rng, 580)
    c.lin(fg, [(0, "#71803f", 1), (0.22, "#56662f", 1), (1, "#1c2412", 1)])
    brush(c, rng, fg, (-20, 570, W + 20, 910), ["#8a9a4a", "#2e3a1a", "#6a7a36"], 160, (4, 10), (60, 200), 0.1)
    tufts(c, rng, 585, 610, 160, "#8a9a50", 0.55, 5, 10)
    road(c, rng, "#8a6c4a", "#3a2a1c")
    # A big oak framing the left edge, its crown kept clear of the fighters.
    c.obj("M 30 650 L 56 560 L 66 430 L 104 430 L 118 560 L 160 652 Z", "#3a2a1e", "v")
    brush(c, rng, "M 30 650 L 56 560 L 66 430 L 104 430 L 118 560 L 160 652 Z", (30, 420, 160, 660), ["#5a4430", "#1a120c"], 30,
          (2, 4), (20, 60), 0.4, math.pi / 2)
    c.stroke("M 90 470 Q 150 430 230 405 M 80 455 Q 40 420 0 410", "#3a2a1e", 12)
    crown(c, rng, 60, 330, 190, 130, "#26341c", "#3e5228", "#7a8a44", None, 22)
    posts = " ".join(rect(x, 560 + i * 3, 7, 46) for i, x in enumerate(range(1000, 1300, 58)))
    c.obj(posts, "#5a4632", "v")
    c.stroke("M 1000 572 L 1290 584 M 1000 590 L 1290 602", "#6a5238", 4, 1)
    rock(c, rng, 1180, 676, 26, "#7a7468")
    rock(c, rng, 300, 690, 16, "#7a7468")
    dots(c, rng, 600, 720, 140, ["#f2e6c0", "#d8a0c8", "#f0c860", "#b0c8f0"], (1.5, 2.8), alpha=0.85)
    tufts(c, rng, 660, 900, 260, "#2c3a1c", 0.8, 14, 34, width=2.0)
    vignette(c, 0.55)


def harbour(c, rng):
    """Millbrook harbour at dusk: the quay, the bay, and the town climbing the cliff terraces."""
    sky(c, [(0, "#18213c"), (0.4, "#39446c"), (0.8, "#a46d86"), (1, "#f4ae78")], 520)
    sky_brush(c, rng, 500, ["#f4b48a", "#5a5a8a", "#22284a"])
    c.glow(230, 492, 660, 320, "#ffb27a", 0.6)
    c.glow(230, 500, 60, 50, "#fff0cc", 1.0, 0.25)
    for cx, cy, w, h in [(520, 370, 360, 22), (860, 300, 380, 30), (320, 270, 260, 20), (700, 210, 320, 22)]:
        cloud(c, rng, cx, cy, w, h, "#ffc8a6", "#8a6a8e", "#3e3a66", 0.75, "#ffb48a")
    gulls(c, rng, 7, 420, 880, 250, 360)
    # A far headland with the lighthouse, across the bay.
    head = smooth([(-40, 500), (-40, 452), (60, 440), (130, 446), (220, 462), (300, 484), (360, 500)])
    c.lin(head, [(0, "#4e4a6a", 1), (1, "#6e5e78", 1)])
    lx, ly = 120, 446
    c.fill(poly([(lx - 8, ly), (lx - 5, ly - 54), (lx + 5, ly - 54), (lx + 8, ly)]) + " " + rect(lx - 7, ly - 62, 14, 8), "#3c3854")
    c.glow(lx, ly - 58, 110, 44, "#ffe6a0", 0.5)
    c.fill(ellipse(lx, ly - 58, 4, 3), "#fff2c0")
    # The sea: the sky's glow on the water, darker and cooler towards the quay.
    sea = rect(-10, 492, W + 20, 100)
    c.lin(sea, [(0, "#e3a684", 1), (0.12, "#9a7a8e", 1), (0.5, "#4b5c7e", 1), (1, "#26324c", 1)])
    brush(c, rng, sea, (-20, 492, W + 20, 592), ["#8a9ac0", "#1e2840", "#c89a90"], 90, (2, 5), (40, 160), 0.22)
    glints = []
    for _ in range(80):
        y = rng.uniform(496, 588)
        x = 230 + rng.uniform(-1, 1) * (40 + (y - 492) * 1.6)
        ln = rng.uniform(8, 26) * (1 - (y - 492) / 140)
        glints.append("M %s %s L %s %s" % (f(x - ln), f(y), f(x + ln), f(y)))
    c.stroke(" ".join(glints), "#ffd8a0", 1.6, 0.6)
    # A trading cog at anchor mid-bay, and a far sail.
    sx, sy = 640, 524
    c.fill("M %s %s L %s %s Q %s %s %s %s Z" % (sx - 50, sy - 12, sx + 54, sy - 14, sx + 10, sy + 10, sx - 50, sy - 12), "#2e2a3a")
    c.stroke("M %s %s L %s %s M %s %s L %s %s M %s %s L %s %s" % (sx, sy - 12, sx, sy - 96, sx - 26, sy - 12, sx - 24, sy - 64,
                                                                  sx, sy - 96, sx + 52, sy - 14), "#2e2a3a", 2.2)
    c.fill(poly([(sx - 2, sy - 90), (sx + 28, sy - 82), (sx + 26, sy - 40), (sx - 2, sy - 34)]), "#c8b4a8", 0.8)
    c.fill(poly([(sx - 24, sy - 60), (sx - 6, sy - 56), (sx - 6, sy - 26), (sx - 24, sy - 24)]), "#b8a49c", 0.7)
    c.fill(poly([(470, 496), (478, 470), (486, 496)]), "#a08898", 0.7)
    # The cliff: a rock face rising in two terraces, the town on each.
    face = poly([(820, 600), (846, 560), (872, 520), (896, 476), (918, 430), (930, 392), (944, 372), (960, 346), (982, 316),
                 (1004, 284), (1024, 252), (1040, 226), (1300, 222), (1300, 600)])
    c.obj(face, "#6e5c54", "v")
    brush(c, rng, face, (800, 200, 1300, 600), ["#9a8070", "#3a2e2e", "#7a6a62", "#a89080"], 170, (3, 9), (14, 50), 0.32, math.pi / 2, 0.3)
    for x, y, r in [(900, 520, 18), (930, 460, 14), (980, 330, 16), (1010, 290, 12), (870, 560, 14)]:
        crown(c, rng, x, y, r * 1.4, r, "#2a3420", "#3e4c2c", "#6a7442", None, 4)
    # Retaining walls and terraces.
    for y0, x0 in [(372, 944), (226, 1040)]:
        wall = rect(x0, y0 - 2, 1300 - x0, 16)
        c.obj(wall, "#8a7e70", "h")
        c.stroke(" ".join("M %d %d L %d %d" % (x, y0 - 2, x, y0 + 14) for x in range(x0 + 20, 1300, 26)), "#3e3630", 1, 0.5)
    terra, slate = "#a8553a", "#4e5a74"
    plaster, stone = "#d3c09c", "#a49684"
    # Top terrace: the chapel and a manor.
    c.obj(rect(1150, 150, 30, 76), stone, "v")
    c.obj(poly([(1146, 150), (1165, 88), (1184, 150)]), slate, "v")
    window(c, 1159, 170, 12, 18, True)
    house(c, rng, 1095, 226, 96, 42, 26, plaster, slate, lit=(0,), side_roof=True)
    house(c, rng, 1240, 226, 84, 48, 30, stone, terra, lit=(1,))
    # Middle terrace.
    for x, w, wh, wall, roof, lit, side in [(990, 60, 34, plaster, terra, (0,), False), (1058, 72, 42, stone, slate, (), True),
                                            (1138, 80, 38, plaster, terra, (1,), True), (1222, 70, 46, plaster, slate, (0,), False)]:
        house(c, rng, x, 374, w, wh, 24, wall, roof, lit=lit, side_roof=side)
    # Stairs from the quay up the cliff face.
    stairs = "M 860 588 L 920 528 L 880 484 L 934 420 L 952 374"
    c.stroke(stairs, "#c8b89a", 7, 0.85)
    c.stroke(stairs, "#3a2e2a", 1.2, 0.6)
    # The harbour front: warehouses and the customs house.
    for x, w, wh, wall, roof, lit in [(930, 80, 56, stone, slate, (0,)), (1030, 98, 72, plaster, terra, (0, 2)),
                                      (1140, 92, 62, stone, terra, (1,)), (1240, 82, 78, plaster, slate, (0,))]:
        house(c, rng, x, 590, w, wh, 30, wall, roof, lit=lit, side_roof=True)
    # The sea wall and the quay the fighters stand on.
    c.obj(rect(-10, 586, W + 20, 18), "#857a6c", "h")
    c.stroke(" ".join("M %s 586 L %s 604" % (f(x + rng.uniform(-4, 4)), f(x + rng.uniform(-4, 4))) for x in range(-10, W + 10, 46)),
             "#3e3630", 1.2, 0.6)
    quay = rect(-10, 604, W + 20, 310)
    c.lin(quay, [(0, "#6a6052", 1), (0.12, "#544a3e", 1), (1, "#1c1916", 1)])
    lit_cob, dark_cob = [], []
    for row in range(13):
        y = 612 + row * (8 + row * 2.4)
        ry = (5 + row * 1.5) * 0.5
        size = 20 + row * 4.5
        off = rng.uniform(0, size)
        for i in range(int(W / size) + 2):
            if rng.random() < 0.12:
                continue
            x = -20 + off + i * size + rng.uniform(-0.15, 0.15) * size
            k = rng.uniform(0.75, 1.15)
            (lit_cob if rng.random() < 0.5 else dark_cob).append(ellipse(x, y + rng.uniform(-1, 1) * ry * 0.3, size * 0.4 * k, ry * k))
    c.fill(" ".join(dark_cob), "#4a4238", 0.85)
    c.fill(" ".join(lit_cob), "#7a6e5e", 0.75)
    c.lin(quay, [(0, "#000000", 0), (0.25, "#000000", 0.15), (1, "#000000", 0.75)])
    c.glow(222, 600, 260, 70, "#ffb257", 0.32)
    c.glow(1030, 600, 220, 50, "#ffb257", 0.18)
    # Bollards, rope, crates, barrels and a lantern post at the edges.
    for bx in (60, 260, 1010):
        c.obj("M %s 604 L %s 580 Q %s 566 %s 580 L %s 604 Z" % (bx - 10, bx - 9, bx, bx + 9, bx + 10), "#3a3634", "v", "metal")
    c.stroke("M 69 584 Q 160 616 251 586", "#9a8458", 2.4, 0.9)
    for x, y, s in [(1120, 646, 46), (1170, 646, 50), (1146, 600, 42), (1236, 652, 54)]:
        c.obj(rect(x - s / 2, y - s, s, s), "#7a5a3a", "v")
        c.stroke("M %s %s L %s %s M %s %s L %s %s" % (x - s / 2, y - s, x + s / 2, y, x + s / 2, y - s, x - s / 2, y), "#3a2818", 2, 0.6)
    for x in (110, 150):
        c.obj("M %s 652 Q %s 624 %s 598 L %s 598 Q %s 624 %s 652 Z" % (x - 17, x - 26, x - 16, x + 16, x + 26, x + 17), "#6a4a30", "v")
        c.stroke("M %s 608 L %s 608 M %s 642 L %s 642" % (x - 20, x + 20, x - 20, x + 20), "#2a2a2a", 2.2, 0.8)
    c.obj(rect(196, 420, 7, 184), "#2a2622", "v", "metal")
    c.stroke("M 199 430 L 222 430", "#2a2622", 3)
    lantern(c, 222, 446, 1.1)
    vignette(c, 0.55, 0.55)


def forest(c, rng):
    """Lantern Wood at dusk: a road under old trees, lanterns hung by the wardens."""
    sky(c, [(0, "#0f1626"), (0.6, "#2a3352"), (1, "#8a6658")], 540)
    sky_brush(c, rng, 520, ["#3a4466", "#8a6a66", "#101828"], 80)
    c.glow(900, 330, 520, 380, "#ffb070", 0.42)
    c.glow(900, 330, 60, 60, "#ffe8c0", 1.0, 0.55)
    for cx, cy, w, h in [(760, 280, 280, 18), (1060, 360, 240, 14)]:
        cloud(c, rng, cx, cy, w, h, "#d8a890", "#5a5070", "#2a2a44", 0.7)
    for yb, amp, step, col in [(480, 70, 46, "#4a4a62"), (510, 110, 60, "#33354c"), (545, 150, 80, "#222538")]:
        pts = ["M -20 %g L -20 %g" % (H + 10, yb)]
        x = -20
        while x < W + 20:
            if rng.random() < 0.65:
                h = amp * rng.uniform(0.7, 1.3)
                pts.append("L %s %s L %s %s L %s %s" % (f(x + step * 0.2), f(yb - h * 0.4), f(x + step * 0.5), f(yb - h), f(x + step * 0.8), f(yb - h * 0.4)))
            else:
                h = amp * rng.uniform(0.5, 0.9)
                pts.append("Q %s %s %s %s Q %s %s %s %s" % (f(x + step * 0.1), f(yb - h), f(x + step * 0.5), f(yb - h * 1.05), f(x + step * 0.9), f(yb - h),
                                                           f(x + step), f(yb - h * 0.3)))
            x += step * rng.uniform(0.8, 1.2)
            pts.append("L %s %s" % (f(x), f(yb - amp * 0.2)))
        pts.append("L %g %g Z" % (W + 20, H + 10))
        layer = " ".join(pts)
        c.fill(layer, col)
        brush(c, rng, layer, (-20, yb - amp * 1.3, W + 20, yb + 40), [mixhex(col, "#ffb070", 0.15), mixhex(col, "#000000", 0.3)], 50,
              (3, 7), (14, 40), 0.3, math.pi / 2)
    haze(c, 470, 610, "#c0a08a", 0.3)
    fg = ground(rng, 575)
    c.lin(fg, [(0, "#343a28", 1), (0.2, "#262c1c", 1), (1, "#101208", 1)])
    brush(c, rng, fg, (-20, 565, W + 20, 910), ["#4a5232", "#14180c", "#5a4a36"], 140, (4, 10), (50, 160), 0.1)
    road(c, rng, "#5c4a36", "#1a120c")
    for x, y, r in [(180, 672, 10), (720, 606, 6), (1010, 660, 11), (1150, 616, 8)]:
        rock(c, rng, x, y, r * 1.4, "#5f5a52")
    for x0, x1 in ((760, 840), (900, 950)):   # moonlight through the canopy, falling from the moon's side
        c.lin("M %d 330 L %d 330 L %d 650 L %d 650 Z" % (x0, x1, x1 - 260, x0 - 300), [(0, "#ffb070", 0.14), (1, "#ffb070", 0)])
    # Framing trunks with the wardens' lanterns.
    for d in ("M 20 170 L 120 170 L 112 300 L 106 480 L 116 620 L 140 650 L 170 680 L -10 690 L -10 170 Z",
              "M 1180 170 L 1290 170 L 1290 700 L 1120 690 L 1150 660 L 1170 620 L 1176 560 L 1182 400 L 1176 300 Z"):
        c.obj(d, "#33251b", "v")
        brush(c, rng, d, (-20, 160, 1300, 700), ["#5a4636", "#120c08", "#4a3a2c"], 70, (2, 5), (30, 90), 0.45, math.pi / 2, 0.05)
    c.stroke("M 110 300 Q 180 284 250 296 M 1182 334 Q 1110 320 1050 334", "#33251b", 11)
    c.stroke("M 236 294 L 236 330 M 1064 332 L 1064 372", "#1a120c", 1.6)
    lantern(c, 236, 346, 1.0)
    lantern(c, 1064, 388, 1.0)
    crown(c, rng, 70, 210, 230, 90, "#0c120c", "#162016", "#2a3626", "#6a7aa0", 18)
    crown(c, rng, 1230, 220, 230, 96, "#0c120c", "#162016", "#2a3626", "#6a7aa0", 18)
    ferns = []
    for _ in range(70):
        x, hh = rng.uniform(-20, 1300), rng.uniform(20, 60)
        ferns.append("M %s 910 Q %s %s %s %s Q %s %s %s 910 Z" % (f(x - 8), f(x - 4), f(910 - hh), f(x + rng.uniform(-10, 10)), f(910 - hh * 1.1),
                                                                 f(x + 4), f(910 - hh * 0.4), f(x + 8)))
    c.fill(" ".join(ferns), "#121811")
    dots(c, rng, 300, 560, 26, ["#ffe7a0"], (1.2, 2.2), 300, 1000, 0.7)   # fireflies
    vignette(c, 0.65)


def cave(c, rng):
    """The Burrowkin tunnels: timbered galleries, lanterns, a cold glow from the deep."""
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#120f0d", 1), (0.45, "#2c251e", 1), (0.7, "#241e18", 1), (1, "#0e0c0a", 1)])
    for _ in range(40):   # the rock of the back wall
        x, y = rng.uniform(-40, W + 40), rng.uniform(260, 590)
        c.fill(blob(rng, x, y, rng.uniform(40, 110), rng.uniform(26, 70), 8, 0.25), rng.choice(["#3a3026", "#1e1915", "#342a21"]), 0.55)
    brush(c, rng, None, (-20, 260, W + 20, 600), ["#4a3e30", "#14100c", "#3a3026"], 160, (4, 10), (20, 70), 0.2, 0.9, 0.3)
    # The gallery runs on into the dark, with a cold light far down it.
    c.fill("M 470 600 L 480 430 Q 490 340 640 330 Q 790 340 800 430 L 810 600 Z", "#0b0a0a")
    c.glow(640, 560, 210, 130, "#6fb8d8", 0.38)
    c.fill("M 540 600 L 548 470 Q 556 414 640 412 Q 724 414 732 470 L 740 600 Z", "#060606", 0.55)
    # Timber frames.
    for x in (150, 1130):
        for dx in (-70, 70):
            post = rect(x + dx - 12, 300, 24, 330)
            c.obj(post, "#5a3e26", "v")
            brush(c, rng, post, (x + dx - 12, 300, x + dx + 12, 630), ["#7a5a3a", "#2a1a0e"], 14, (1.5, 3), (30, 90), 0.5, math.pi / 2, 0.02)
        c.obj(rect(x - 96, 284, 192, 26), "#4e3420", "h")
        c.stroke("M %s 312 L %s 360 M %s 312 L %s 360" % (x - 58, x - 30, x + 58, x + 30), "#4e3420", 9)
        lantern(c, x, 340, 1.15)
    # Ceiling and stalactites, longer at the sides.
    top = [(x, 250 + rng.uniform(-30, 30)) for x in range(-30, W + 70, 40)]
    ceil = "M -30 -10 L 1310 -10 L 1310 %s %s Z" % (f(top[-1][1]), " ".join("L %s %s" % (f(x), f(y)) for x, y in reversed(top)))
    c.obj(ceil, "#2a221b", "h")
    brush(c, rng, ceil, (-30, 140, W + 30, 290), ["#4a3e30", "#120e0a"], 80, (4, 10), (30, 90), 0.25, 0.2, 0.3)
    tips = []
    for _ in range(18):
        cx = rng.uniform(-10, W + 10)
        side = cx < 330 or cx > 950
        for _ in range(rng.randint(1, 3)):
            x = cx + rng.uniform(-30, 30)
            ln = rng.uniform(40, 130) * (1.0 if side else 0.45)
            w = rng.uniform(8, 20)
            bend = rng.uniform(-8, 8)
            tips.append(poly([(x - w, 238), (x + w, 238), (x + w * 0.35 + bend * 0.5, 238 + ln * 0.6), (x + bend, 238 + ln),
                              (x - w * 0.3 + bend * 0.5, 238 + ln * 0.6)]))
    c.obj(" ".join(tips), "#30271e", "v")
    # The floor: packed earth and rock, lit where the lanterns hang.
    fl = ground(rng, 590)
    c.lin(fl, [(0, "#4a3c2e", 1), (0.3, "#3a2f24", 1), (1, "#120e0b", 1)])
    brush(c, rng, fl, (-20, 580, W + 20, 910), ["#5a4a38", "#1a140e", "#6a5440"], 140, (4, 10), (40, 140), 0.1)
    c.glow(150, 620, 280, 80, "#ffb257", 0.28)
    c.glow(1130, 620, 280, 80, "#ffb257", 0.28)
    road(c, rng, "#5a4a38", "#1a120c", stones=True)
    # Rails along the gallery, just in front of the fighters' feet.
    sleepers = " ".join(rect(x, 684, 34, 30) for x in range(-20, W + 20, 70))
    c.fill(sleepers, "#2a1e14", 0.9)
    c.stroke("M -10 690 Q 640 684 1290 682 M -10 712 Q 640 706 1290 704", "#7a726a", 3.5, 0.9)
    # Crystals in the corners, and stalagmites.
    for x, y, h, a in [(40, 640, 70, -0.2), (70, 646, 100, 0.05), (104, 640, 56, 0.35), (1230, 650, 64, -0.25), (1255, 652, 90, 0.1)]:
        tip = (x + math.sin(a) * h, y - math.cos(a) * h)
        c.glow(tip[0], tip[1] + h * 0.4, 70, 70, "#7fd0f0", 0.28)
        c.obj(poly([(x - 10, y), tip, (x + 10, y)]), "#5aa8c8", "v", "metal")
    for x, h in [(260, 70), (1010, 90), (330, 44)]:
        c.obj(poly([(x - 30, 620), (x - 6, 620 - h), (x + 4, 620 - h - 6), (x + 32, 620)]), "#3e3328", "v")
    dots(c, rng, 300, 600, 40, ["#ffd9a0"], (0.8, 1.6), 0, W, 0.4)   # dust in the lantern light
    vignette(c, 0.7)


def fields(c, rng):
    """Greyfield Steading and the Dustreach: wheat, a windmill, a dusty road in the afternoon."""
    sky(c, [(0, "#34466a"), (0.45, "#7d8aa2"), (0.8, "#e0b88a"), (1, "#f2d29e")], 560)
    sky_brush(c, rng, 540, ["#fff0d0", "#6a7896", "#e0b080"])
    c.glow(300, 320, 660, 380, "#ffe0a8", 0.5)
    c.glow(300, 320, 60, 60, "#fff6d8", 1.0, 0.3)
    for cx, cy, w, h in [(720, 300, 380, 36), (1090, 250, 320, 40), (220, 200, 260, 24), (540, 400, 280, 18)]:
        cloud(c, rng, cx, cy, w, h, "#fff4dc", "#c8bcc0", "#7a7c96", 0.8)
    c.lin(ridge(rng, 512, 50, 160), [(0, "#9a8f9e", 1), (1, "#c4a894", 1)])
    for x in range(820, 1300, 40):
        cypress(c, rng, x + rng.uniform(-8, 8), 514, rng.uniform(40, 60), "#6a6a58", False)
    haze(c, 470, 560, "#f4d2a0", 0.4)
    for y, col in [(530, "#b89a58"), (546, "#9a8a4a"), (560, "#c9a24e"), (578, "#a88040")]:   # patchwork fields
        band = wavy_band(rng, y, y + 30, 3, 160)
        c.lin(band, [(0, mixhex(col, "#fff0c8", 0.2), 1), (1, col, 1)])
        brush(c, rng, band, (-20, y - 5, W + 20, y + 36), [mixhex(col, "#fff0c8", 0.35), mixhex(col, "#3a2a14", 0.3)], 30, (3, 6), (40, 120), 0.25)
    # The windmill (right) and a farmhouse (left), in the middle distance.
    mx, my = 1060, 560
    tower = poly([(mx - 30, my), (mx - 20, my - 120), (mx + 20, my - 120), (mx + 30, my)])
    c.obj(tower, "#d8c8a8", "v")
    brush(c, rng, tower, (mx - 30, my - 120, mx + 30, my), ["#fff0d0", "#8a7a68"], 20, (2, 4), (10, 30), 0.3, math.pi / 2)
    c.obj(poly([(mx - 26, my - 118), (mx, my - 150), (mx + 26, my - 118)]), "#8a4a32", "v")
    hub = (mx + 4, my - 122)
    for a in (0.5, 2.07, 3.64, 5.21):
        dx, dy = math.cos(a), math.sin(a)
        sx, sy = -dy, dx
        far = (hub[0] + dx * 96, hub[1] + dy * 96)
        c.stroke("M %s %s L %s %s" % (f(hub[0]), f(hub[1]), f(far[0]), f(far[1])), "#4a3626", 3)
        c.fill(poly([(hub[0] + dx * 22, hub[1] + dy * 22), far, (far[0] + sx * 18, far[1] + sy * 18),
                     (hub[0] + dx * 22 + sx * 18, hub[1] + dy * 22 + sy * 18)]), "#efe2c4", 0.85)
        c.stroke(" ".join("M %s %s L %s %s" % (f(hub[0] + dx * t), f(hub[1] + dy * t), f(hub[0] + dx * t + sx * 18), f(hub[1] + dy * t + sy * 18))
                          for t in (40, 58, 76)), "#6a5a48", 1, 0.6)
    c.fill(ellipse(hub[0], hub[1], 5, 5), "#3a2a1e")
    window(c, mx - 5, my - 80, 10, 12, False)
    house(c, rng, 190, 572, 120, 44, 30, "#d6c4a0", "#a8553a", lit=(), side_roof=True)
    house(c, rng, 280, 574, 54, 34, 24, "#c8b088", "#6a4a32", lit=())
    for x, s in [(380, 22), (420, 16), (900, 20)]:
        stack = "M %s 592 Q %s %s %s 592 Z" % (x - s, x, 592 - s * 2.2, x + s)
        c.obj(stack, "#d4b060", "v", "fur")
    # Wheat stubble along the back of the road, then the road and the foreground wheat.
    tufts(c, rng, 590, 608, 300, "#e0c070", 0.6, 6, 14)
    fg = ground(rng, 600)
    c.lin(fg, [(0, "#b09a62", 1), (0.2, "#8a7444", 1), (1, "#2e2414", 1)])
    brush(c, rng, fg, (-20, 590, W + 20, 910), ["#c8b070", "#5a4426", "#a08a50"], 140, (4, 10), (50, 160), 0.1)
    road(c, rng, "#b8996e", "#5a4026")
    posts = " ".join(rect(x, 590 + i * 2, 6, 40) for i, x in enumerate(range(-10, 290, 52)))
    c.obj(posts, "#6a523a", "v")
    c.stroke("M -10 602 L 290 612 M -10 616 L 290 626", "#7a5e42", 3.5)
    wheat = "M -20 910 L -20 690 " + " ".join("L %s %s L %s %s" % (f(x), f(686 + rng.uniform(-10, 10)), f(x + 9), f(700 + rng.uniform(-4, 4)))
                                              for x in range(-20, W + 30, 18)) + " L 1310 910 Z"
    c.lin(wheat, [(0, "#d8b45a", 1), (0.3, "#a88038", 1), (1, "#3a2810", 1)])
    tufts(c, rng, 672, 900, 340, "#e8c868", 0.8, 26, 60, width=2.2)
    tufts(c, rng, 700, 900, 160, "#5a4220", 0.7, 20, 50, width=2.0)
    gulls(c, rng, 4, 500, 900, 300, 380, "#4a3a3a")
    vignette(c, 0.45)


def ruins(c, rng):
    """The old chapel ruins: broken arches against a cold, overcast twilight."""
    sky(c, [(0, "#1e2330"), (0.5, "#40485a"), (1, "#7c7e86")], 560)
    sky_brush(c, rng, 540, ["#7a8090", "#2a3040", "#a0a4b0"], 130)
    c.glow(1000, 300, 240, 170, "#dfe6f0", 0.35)
    c.fill(ellipse(1000, 300, 30, 30), "#e8ecf0", 0.8)
    for cx, cy, w, h in [(980, 330, 400, 34), (400, 260, 480, 44), (720, 390, 460, 26), (180, 360, 300, 24), (1180, 230, 260, 30)]:
        cloud(c, rng, cx, cy, w, h, "#a8b0c0", "#5a6070", "#2a2e3c", 0.85)
    c.lin(ridge(rng, 520, 60, 150), [(0, "#4a5062", 1), (1, "#5e6270", 1)])
    c.fill(poly([(1150, 520), (1150, 410), (1162, 404), (1168, 418), (1176, 400), (1186, 412), (1186, 520)]), "#41465a")
    haze(c, 480, 600, "#9aa0b0", 0.35)
    # The chapel wall with three tall arched windows, its top edge broken.
    wall_top = [(140, 330), (220, 300), (260, 320), (330, 260), (420, 270), (470, 320), (560, 300), (640, 250), (720, 268),
                (800, 330), (900, 290), (980, 250), (1060, 300), (1110, 340), (1180, 360)]
    outline = "M 140 600 L " + " L ".join("%s %s" % (f(x), f(y)) for x, y in wall_top) + " L 1180 600 Z"
    arches = " ".join("M %s 560 L %s 410 Q %s 336 %s 330 Q %s 336 %s 410 L %s 560 Z" % (ax - 46, ax - 46, ax - 46, ax, ax + 46, ax + 46, ax + 46)
                      for ax in (260, 640, 1020))
    c.raw('<path d="%s %s" fill-rule="evenodd" fill="url(#%s)"/>' % (outline, arches,
          c.grad([(0, "#8a8a92", 1), (0.35, "#6a6a74", 1), (1, "#3a3a46", 1)], "v")))
    clip = c.clip(outline)
    blocks = []
    for row, y in enumerate(range(250, 600, 24)):
        for x in range(140 + (row % 2) * 30, 1180, 60):
            if rng.random() < 0.4:
                blocks.append((rect(x, y, 58, 22), rng.choice(["#9a9aa4", "#4a4a56", "#7a7a86"])))
    for col in ("#9a9aa4", "#4a4a56", "#7a7a86"):
        ds = " ".join(d for d, cc in blocks if cc == col)
        if ds:
            c.raw('<g clip-path="url(#%s)"><path d="%s" fill="%s" fill-opacity="0.22"/></g>' % (clip, ds, col))
    courses = " ".join("M 140 %d L 1180 %d" % (y, y) for y in range(250, 600, 24))
    c.raw('<g clip-path="url(#%s)"><path d="%s" stroke="#22222c" stroke-width="1.2" stroke-opacity="0.45" fill="none"/></g>' % (clip, courses))
    brush(c, rng, outline, (140, 240, 1180, 600), ["#a0a0aa", "#2a2a34", "#5a6a4a"], 140, (3, 7), (10, 34), 0.14, 0.35, 0.3)
    c.raw('<path d="%s %s" fill-rule="evenodd" fill="none" stroke="#1c1c24" stroke-width="1.8"/>' % (outline, arches))
    for x, y, r in [(150, 380, 54), (190, 455, 40), (980, 300, 48), (1150, 420, 62), (560, 330, 30), (820, 360, 34), (420, 290, 26)]:
        crown(c, rng, x, y, r, r * 0.8, "#1e2a1a", "#2e3e26", "#56663e", "#8a9ab8", 7)
    # Columns, one standing, one fallen.
    col_d = rect(60, 380, 50, 250)
    c.obj(col_d, "#7a7a84", "v")
    c.stroke(" ".join("M %d 380 L %d 630" % (x, x) for x in (72, 85, 98)), "#3a3a44", 1.2, 0.5)
    c.obj(rect(50, 370, 70, 18), "#8a8a92", "h")
    c.obj(poly([(70, 380), (60, 340), (80, 350), (96, 330), (110, 380)]), "#7a7a84", "v")
    haze(c, 560, 640, "#b0b4c0", 0.35)
    fg = ground(rng, 590)
    c.lin(fg, [(0, "#5a5a58", 1), (0.25, "#44443e", 1), (1, "#171814", 1)])
    slabs = []
    for row in range(6):
        y = 600 + row * (14 + row * 6)
        for i in range(14):
            x = -40 + i * (100 + row * 12) + (row % 2) * 40
            slabs.append(poly([(x, y), (x + 90 + row * 10, y), (x + 92 + row * 10, y + 12 + row * 6), (x + 2, y + 12 + row * 6)]))
    c.stroke(" ".join(slabs), "#22221e", 1.1, 0.45)
    brush(c, rng, fg, (-20, 580, W + 20, 910), ["#6a6a64", "#20201c", "#4e5a3a"], 140, (4, 10), (40, 140), 0.1)
    road(c, rng, "#5e5c54", "#1e1e1a", stones=False)
    tufts(c, rng, 596, 700, 140, "#4e5a3a", 0.7, 6, 16)
    c.obj("M 1060 690 L 1290 650 L 1290 700 L 1070 730 Z", "#6e6e78", "v")
    c.obj(ellipse(1064, 710, 14, 21), "#8a8a92", "v")
    rock(c, rng, 330, 680, 22, "#6a6a70")
    rock(c, rng, 1190, 614, 18, "#6a6a70")
    gulls(c, rng, 5, 300, 900, 230, 320, "#14141a")
    vignette(c, 0.6)


def crypt(c, rng):
    """The Choir Crypt: vaulted bays, candles in the niches, a cold light from a grate above."""
    back = rect(-10, -10, W + 20, H + 20)
    c.lin(back, [(0, "#0e0e14", 1), (0.5, "#23232c", 1), (1, "#0c0c10", 1)])
    courses = " ".join("M -10 %d L 1290 %d" % (y, y) for y in range(200, 620, 28))
    c.stroke(courses, "#08080c", 1.2, 0.5)
    brush(c, rng, None, (-20, 160, W + 20, 620), ["#3a3a46", "#0a0a10"], 160, (4, 10), (20, 70), 0.18, math.pi / 2, 0.2)
    # The back wall: three bays of arches with candle niches.
    for ax in (320, 640, 960):
        d = "M %s 600 L %s 400 Q %s 300 %s 300 Q %s 300 %s 400 L %s 600 Z" % (ax - 110, ax - 110, ax - 110, ax, ax + 110, ax + 110, ax + 110)
        c.lin(d, [(0, "#16161e", 1), (1, "#0a0a0e", 1)])
        c.stroke(d, "#3a3a46", 3, 0.7)
        for nx in (ax - 50, ax + 50):
            c.fill("M %s 470 L %s 440 Q %s 424 %s 440 L %s 470 Z" % (nx - 14, nx - 14, nx, nx + 14, nx + 14), "#050507")
            c.glow(nx, 452, 46, 38, "#ffb257", 0.5)
            c.fill(rect(nx - 2, 452, 4, 14), "#efe6cc")
            c.fill(ellipse(nx, 448, 2.4, 4.5), "#ffd27a")
    c.obj(rect(560, 562, 160, 36), "#5a5a66", "v")
    c.obj(poly([(552, 562), (728, 562), (716, 548), (564, 548)]), "#6e6e7a", "h")
    c.lin("M 600 180 L 680 180 L 760 640 L 520 640 Z", [(0, "#a8c8ff", 0.24), (1, "#a8c8ff", 0)])
    # Pillars between the bays, with ribbed vaults above.
    for x in (160, 480, 800, 1120):
        p = rect(x - 26, 240, 52, 380)
        c.obj(p, "#4e4e5a", "v")
        c.stroke(" ".join("M %d %d L %d %d" % (x - 26, y, x + 26, y) for y in range(270, 600, 34)), "#2a2a34", 1.2, 0.6)
        brush(c, rng, p, (x - 26, 240, x + 26, 620), ["#7a7a88", "#1a1a22"], 16, (2, 4), (30, 80), 0.35, math.pi / 2, 0.05)
        c.obj(rect(x - 34, 600, 68, 24), "#585864", "h")
        c.obj(rect(x - 34, 236, 68, 16), "#585864", "h")
    ribs = " ".join("M %s 240 Q %s 120 %s 240" % (x0, (x0 + x1) / 2, x1) for x0, x1 in [(-160, 160), (160, 480), (480, 800), (800, 1120), (1120, 1440)])
    c.stroke(ribs, "#3e3e4a", 16, 1)
    c.stroke(ribs, "#5a5a66", 3, 0.6)
    # The floor: flagstones lit by the shaft and the candles.
    fl = rect(-10, 620, W + 20, 290)
    c.lin(fl, [(0, "#3e3e46", 1), (0.3, "#2a2a30", 1), (1, "#0a0a0c", 1)])
    brush(c, rng, fl, (-20, 620, W + 20, 910), ["#55555e", "#101014"], 100, (4, 10), (40, 140), 0.1)
    c.glow(640, 650, 280, 64, "#a8c8ff", 0.22)
    flags = ["M -10 %d L 1290 %d" % (y, y) for y in (640, 668, 704, 750, 810)]
    flags += ["M %s 620 L %s 910" % (640 + (x - 640) * 0.55, x) for x in range(-600, 1900, 120)]
    c.stroke(" ".join(flags), "#14141a", 1.4, 0.55)
    for cx in (60, 250, 1030, 1220):
        c.glow(cx, 618, 110, 56, "#ffb257", 0.38)
        for dx, h in [(-10, 18), (0, 26), (10, 14)]:
            c.fill(rect(cx + dx - 2.5, 628 - h, 5, h), "#ece2c6")
            c.fill(ellipse(cx + dx, 624 - h, 2.6, 5), "#ffd27a")
    webs = []
    for cx, sgn in ((-10, 1), (W + 10, -1)):
        for k in range(5):
            a = 0.15 + k * 0.32
            webs.append("M %s 170 L %s %s" % (cx, f(cx + sgn * math.cos(a) * 170), f(170 + math.sin(a) * 170)))
        for r in (60, 100, 140):
            webs.append("M %s %s Q %s %s %s %s" % (f(cx + sgn * r), f(170 + r * 0.12), f(cx + sgn * r * 0.62), f(170 + r * 0.55), f(cx + sgn * r * 0.2), f(170 + r * 0.95)))
    c.stroke(" ".join(webs), "#8a8a96", 1, 0.35)
    dots(c, rng, 220, 620, 50, ["#c8d8ff"], (0.7, 1.4), 520, 760, 0.5)   # dust in the shaft
    vignette(c, 0.7)


SCENE_FUNCS = {"meadow": meadow, "town": harbour, "forest": forest, "cave": cave, "fields": fields, "ruins": ruins, "crypt": crypt}


# --------------------------------------------------------------------------- output


def generate():
    for name in SCENES:
        c = Canvas(seed=11)
        SCENE_FUNCS[name](c, random.Random(name))
        c.write(name)


def bundle():
    out = {"size": [W, H], "stand": STAND, "scenes": {}}
    for name in SCENES:
        with open(os.path.join(SRC, name + ".svg")) as fh:
            out["scenes"][name] = fh.read()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
    print("wrote %s: %d scenes, %d KB" % (os.path.relpath(OUT), len(out["scenes"]), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    if "--bundle" not in sys.argv:
        generate()
    bundle()
