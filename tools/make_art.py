#!/usr/bin/env python3
"""Writes the game's battle figures in the chosen art style (B · Oil Painting, see docs/ART.md):

    python3 tools/make_art.py

- art/figures/**/*.svg      one SVG per part, joint at (0, 0): the editable source (Inkscape, Illustrator, Affinity)
- assets/art/figures.json   every part plus the rigs and the recolour palette, which the game reads (scripts/ui/art_figure.gd)

Recolouring: parts are drawn in default colours. A colour that belongs to a slot (skin, hair, body, trim, main, off)
is listed in the palette with the recipe that made it (the slot's colour mixed towards light, shadow or rim by an
amount), so the game repaints each character by redoing the recipe from that character's colours. If you redraw a
part by hand, use the default slot colours (palette.json lists them) for anything that should follow the character's
colours; any other colour stays as drawn.

The game prefers art/figures/*.svg when the file exists (editor runs), so a part edited in Inkscape shows up on the
next run; run this script (or `python3 tools/make_art.py --bundle`) to pack edits into assets/art/figures.json for
exported builds. Paths use only absolute M/L/C/Q/Z commands, so this script can compute their bounds.
"""
import json
import os
import random
import re
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "..", "art", "figures")
OUT = os.path.join(HERE, "..", "assets", "art", "figures.json")

# B · Oil Painting: warm key light from the upper left, cool shade, a cool rim light from behind.
HI, SH, RIM, OL = "#ffd9a0", "#121830", "#a9c8ff", "#0a0810"
OUTLINE_W = 1.6

# --------------------------------------------------------------------------- colours with recipes


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def hexc(c):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v * 255))) for v in c)


def mixhex(a, b, t):
    a, b = rgb(a), rgb(b)
    return hexc(tuple(a[i] + (b[i] - a[i]) * t for i in range(3)))


PALETTE = {}   # default hex -> [slot, [[target, t], ...]]


class Mat:
    """A colour, optionally tied to a recolour slot by a recipe (a chain of mixes from the slot's colour)."""

    def __init__(self, hexv, slot=None, chain=()):
        self.hex, self.slot, self.chain = hexv, slot, tuple(chain)
        if slot:
            recipe = [slot, [[c, t] for c, t in self.chain]]
            if hexv in PALETTE and PALETTE[hexv] != recipe:
                print("warning: colour %s has two recipes: %s / %s" % (hexv, PALETTE[hexv], recipe), file=sys.stderr)
            PALETTE.setdefault(hexv, recipe)

    def mix(self, target, t):
        return Mat(mixhex(self.hex, target, t), self.slot, self.chain + ((target, t),))


def slot(name, default):
    return Mat(default, name)


def fixed(h):
    return Mat(h)


# Humanoid slots (defaults); several defaults may feed one slot (body is metal, leather or cloth).
SKIN = slot("skin", "#cc946e")
HAIR = slot("hair", "#4a2d1b")
PLATE = slot("body", "#7f8a98")
LEATHER_BODY = slot("body", "#6a4a30")
ROBE = slot("body", "#3e4a7a")
TRIM = slot("trim", "#7e2420")
CAPE = TRIM.mix("#000000", 0.4)
MAIN = slot("main", "#aab4c0")
OFF = slot("off", "#203860")
# Creature slots.
FUR = slot("body", "#65605c")
FUR_L = FUR.mix("#f0e6d8", 0.35)
FUR_D = FUR.mix("#000000", 0.35)
STONE = slot("body", "#7a756a")
STONE_D = STONE.mix("#000000", 0.3)
MOLE = slot("body", "#7a6a50")
MOLE_L = MOLE.mix("#f0e6d8", 0.3)
COAT = slot("body", "#6a5a3a")
COAT_D = COAT.mix("#000000", 0.3)
# Fixed materials.
GOLD = fixed("#c9973a")
LEATHER = fixed("#4d3221")
WOOD = fixed("#5a3b24")
PARCH = fixed("#e8dcc0")
INK = fixed("#1a1210")
TROUSERS = fixed("#3b342c")
BONE = fixed("#ece2c6")
NOSE = fixed("#141010")
MOUTH = fixed("#3a0c0c")
EAR_IN = fixed("#a06a62")
PINK = fixed("#d88a88")
BRASS = fixed("#a8803a")
WAX = fixed("#efe6cc")
FLAME = fixed("#ffc24a")
MOSS = fixed("#4f6a34")
BURLAP = fixed("#9c8458")
STRAW = fixed("#d6b65a")
HAT = fixed("#2f2a26")
RUST = fixed("#8a5a3a")
STEEL = fixed("#8c96a2")
EYE_WOLF = fixed("#ffcc4d")
EYE_GOLEM = fixed("#ffa63a")
EYE_WARDEN = fixed("#8fd8ff")
EYE_BLIGHT = fixed("#b8ff5a")

# --------------------------------------------------------------------------- SVG writer


def pairs(d):
    v = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", d)]
    return list(zip(v[0::2], v[1::2]))


def bounds(d):
    pts = pairs(d)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    return min(xs), min(ys), max(xs), max(ys)


def xform(d, kx=1.0, ky=1.0, dx=0.0, dy=0.0):
    """Scales then moves every point of an absolute-command path."""
    it = iter(re.split(r"(-?\d+(?:\.\d+)?)", d))
    out = []
    is_x = True
    for tok in it:
        if re.fullmatch(r"-?\d+(?:\.\d+)?", tok or ""):
            v = float(tok) * kx + dx if is_x else float(tok) * ky + dy
            out.append("%g" % round(v, 2))
            is_x = not is_x
        else:
            out.append(tok)
    return "".join(out)


def ellipse(cx, cy, rx, ry):
    k = 0.5523
    return ("M %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g Z" % (
        cx + rx, cy,
        cx + rx, cy + ry * k, cx + rx * k, cy + ry, cx, cy + ry,
        cx - rx * k, cy + ry, cx - rx, cy + ry * k, cx - rx, cy,
        cx - rx, cy - ry * k, cx - rx * k, cy - ry, cx, cy - ry,
        cx + rx * k, cy - ry, cx + rx, cy - ry * k, cx + rx, cy))


class Svg:
    def __init__(self, seed=7):
        self.defs, self.body, self.n, self.box = [], [], 0, None
        self.rng = random.Random(seed)

    def uid(self, p):
        self.n += 1
        return "%s%d" % (p, self.n)

    def grow(self, b, pad):
        b = (b[0] - pad, b[1] - pad, b[2] + pad, b[3] + pad)
        self.box = b if self.box is None else (min(self.box[0], b[0]), min(self.box[1], b[1]),
                                               max(self.box[2], b[2]), max(self.box[3], b[3]))

    def grad(self, stops, axis):
        gid = self.uid("g")
        x2, y2 = (1, 0) if axis == "v" else (0, 1)
        s = "".join('<stop offset="%g" stop-color="%s" stop-opacity="%g"/>' % (o, c.hex if isinstance(c, Mat) else c, a)
                    for o, c, a in stops)
        self.defs.append('<linearGradient id="%s" x1="0" y1="0" x2="%g" y2="%g">%s</linearGradient>' % (gid, x2, y2, s))
        return gid

    def clip(self, d):
        cid = self.uid("c")
        self.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
        return cid

    def shape(self, d, m, axis="v", kind="cloth", outline=True):
        """Filled shape in the B treatment: smooth light across the form, warm top, cool shade, rim light."""
        self.grow(bounds(d), OUTLINE_W + 1)
        deep = m.mix(SH, 0.62)
        if kind == "metal":
            stops = [(0, m.mix(SH, 0.3)), (0.12, m), (0.3, m.mix(HI, 0.55)), (0.42, m), (0.78, deep), (0.9, deep),
                     (0.96, m.mix(RIM, 0.55)), (1, deep)]
        elif kind == "fur":
            stops = [(0, m.mix(HI, 0.25)), (0.45, m), (0.85, deep), (1, m.mix(RIM, 0.2))]
        else:
            stops = [(0, m.mix(HI, 0.3)), (0.35, m), (0.82, deep), (0.95, m.mix(RIM, 0.3)), (1, deep)]
        out = ['<g><path d="%s" fill="url(#%s)"/>' % (d, self.grad([(o, c, 1) for o, c in stops], axis))]
        over = self.grad([(0, HI, 0.12), (0.5, HI, 0.0), (1, SH, 0.28)], "h")
        out.append('<path d="%s" fill="url(#%s)"/>' % (d, over))
        if kind == "fur":
            out.append(self._strokes(d, m.mix(HI, 0.35)))
        if outline:
            out.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>'
                       % (d, m.mix(OL, 0.68).hex, OUTLINE_W))
        out.append("</g>")
        self.body.append("".join(out))

    def _strokes(self, d, m):
        cid = self.clip(d)
        x0, y0, x1, y1 = bounds(d)
        strokes = []
        for _ in range(int((x1 - x0) * (y1 - y0) / 70) + 6):
            x, y = self.rng.uniform(x0, x1), self.rng.uniform(y0, y1)
            ln = self.rng.uniform(4, 9)
            strokes.append("M %.1f %.1f Q %.1f %.1f %.1f %.1f" % (x, y, x - ln * 0.5, y + ln * 0.2, x - ln, y + ln * 0.6))
        return ('<g clip-path="url(#%s)"><path d="%s" stroke="%s" stroke-width="1.1" stroke-opacity="0.3" fill="none" '
                'stroke-linecap="round"/></g>' % (cid, " ".join(strokes), m.hex))

    def line(self, d, m, width, alpha=1.0):
        self.grow(bounds(d), width)
        col = m.mix("#000000", 0.45) if width < 3 else m
        self.body.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g" stroke-linecap="round" '
                         'stroke-linejoin="round"/>' % (d, col.hex, width, alpha))

    def flat(self, d, m, alpha=1.0):
        self.grow(bounds(d), 1)
        self.body.append('<path d="%s" fill="%s" fill-opacity="%g"/>' % (d, m.hex if isinstance(m, Mat) else m, alpha))

    def glow(self, cx, cy, rx, ry, m):
        """A glowing eye or ember: soft halo, bright core, hot centre."""
        self.flat(ellipse(cx, cy, rx * 2.8, ry * 2.8), m, 0.16)
        self.flat(ellipse(cx, cy, rx * 1.7, ry * 1.7), m, 0.3)
        self.flat(ellipse(cx, cy, rx, ry), m)
        self.flat(ellipse(cx + rx * 0.2, cy - ry * 0.1, rx * 0.45, ry * 0.45), "#fffbe8", 0.9)

    def text(self):
        x0, y0, x1, y1 = self.box
        x0, y0 = int(x0 // 1), int(y0 // 1)
        x1, y1 = int(-(-x1 // 1)), int(-(-y1 // 1))
        w, h = x1 - x0, y1 - y0
        return ('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">\n<defs>%s</defs>\n%s\n</svg>\n'
                % (w, h, x0, y0, w, h, "".join(self.defs), "\n".join(self.body))), [x0, y0]


def render(shapes, seed=7):
    s = Svg(seed)
    for sh in shapes:
        k = sh[0]
        if k == "s":           # ("s", path, mat, axis, kind)
            s.shape(sh[1], sh[2], sh[3], sh[4] if len(sh) > 4 else "cloth")
        elif k == "l":         # ("l", path, mat, width)
            s.line(sh[1], sh[2], sh[3])
        elif k == "e":         # ("e", cx, cy, rx, ry, mat, kind)
            s.shape(ellipse(*sh[1:5]), sh[5], "v", sh[6] if len(sh) > 6 else "cloth")
        elif k == "g":         # ("g", cx, cy, rx, ry, mat)
            s.glow(*sh[1:6])
        elif k == "f":         # ("f", path, mat, alpha)
            s.flat(sh[1], sh[2], sh[3] if len(sh) > 3 else 1.0)
        elif k == "dot":       # ("dot", cx, cy, rx, ry, mat): a plain dark eye with a glint
            s.flat(ellipse(*sh[1:5]), sh[5])
            s.flat(ellipse(sh[1] + sh[3] * 0.35, sh[2] - sh[4] * 0.35, sh[3] * 0.3, sh[4] * 0.3), "#ffffff", 0.85)
    return s.text()


# --------------------------------------------------------------------------- humanoid parts (facing right)

THIGH = "M -13 -4 C -14 20 -11 46 -9 64 L 9 64 C 11 44 13 20 13 -4 C 6 -9 -6 -9 -13 -4 Z"
SHIN = "M -10 0 C -10 22 -8 44 -7 60 L 7 60 C 8 44 11 22 10 0 Z"
KNEE = "M -12 -6 C -12 -14 12 -14 13 -6 C 14 4 10 10 0 11 C -10 10 -13 4 -12 -6 Z"
BOOT = "M -9 -4 L 8 -4 C 14 0 26 4 32 10 C 34 14 33 18 30 18 L -10 18 C -12 12 -11 2 -9 -4 Z"
SOLE = "M -10 14 L 32 14 L 30 18 L -10 18 Z"
UPPER = "M -10 -2 C -11 18 -9 36 -8 50 L 8 50 C 9 36 11 18 10 -2 C 4 -6 -4 -6 -10 -2 Z"
FORE = "M -8 0 C -8 16 -8 28 -9 36 L -12 46 L 12 46 L 9 36 C 8 28 8 16 8 0 Z"
FIST = "M -9 0 C -11 8 -10 17 -3 19 C 6 21 12 16 11 8 C 10 2 6 -1 0 -1 C -4 -1 -7 -1 -9 0 Z"
TORSO = ("M -22 -98 C -30 -84 -31 -56 -25 -34 C -22 -20 -20 -8 -18 0 L 19 0 C 22 -8 27 -20 31 -36 "
         "C 37 -60 34 -86 25 -98 C 10 -105 -8 -105 -22 -98 Z")
BELT = "M -20 -8 C -4 -5 10 -5 21 -9 L 21 2 C 10 6 -4 6 -20 3 Z"
BUCKLE = "M 6 -8 L 14 -8 L 14 4 L 6 4 Z"
COLLAR = "M -15 -104 C -6 -110 8 -110 17 -104 L 19 -95 C 7 -99 -7 -99 -17 -95 Z"
HAND = "M -8 0 C -10 8 -9 16 -3 18 C 5 20 11 15 10 8 C 9 2 5 -1 0 -1 C -4 -1 -6 -1 -8 0 Z"

PARTS = {}

# Plate
PARTS["humanoid/torso_plate"] = [
    ("s", TORSO, PLATE, "v", "metal"),
    ("l", "M 15 -96 C 24 -76 25 -50 16 -24", PLATE, 1.6),
    ("l", "M -24 -30 C -8 -26 12 -26 28 -33", PLATE, 1.4),
    ("l", "M -21 -16 C -6 -12 12 -12 24 -18", PLATE, 1.4),
    ("s", BELT, LEATHER, "h"), ("s", BUCKLE, GOLD, "h", "metal"), ("s", COLLAR, GOLD, "h", "metal"),
]
PARTS["humanoid/tabard_plate"] = [
    ("s", "M -15 0 L 19 0 C 21 18 22 36 19 54 C 12 50 6 50 2 56 C -2 50 -8 50 -14 54 C -17 36 -17 18 -15 0 Z", TRIM, "v"),
    ("s", "M -15 46 C -8 44 -2 46 2 50 C 6 46 12 44 20 46 L 19 54 C 12 50 6 50 2 56 C -2 50 -8 50 -14 54 Z", GOLD, "h", "metal"),
    ("s", "M 2 12 L 8 20 L 2 28 L -4 20 Z", GOLD, "v", "metal"),
]
PARTS["humanoid/cape_plate"] = [
    ("s", "M 4 0 C -4 30 -22 84 -42 150 C -34 158 -14 162 6 158 C 12 120 16 60 18 4 C 14 0 8 -2 4 0 Z", CAPE, "v"),
    ("l", "M 2 22 C -6 60 -16 110 -26 150", CAPE, 1.6),
]
PARTS["humanoid/thigh_plate"] = [("s", THIGH, PLATE, "v", "metal")]
PARTS["humanoid/shin_plate"] = [("s", SHIN, PLATE, "v", "metal"), ("s", KNEE, PLATE, "v", "metal"),
                                ("l", "M -9 -2 C -4 2 4 2 10 -2", PLATE, 1.4)]
PARTS["humanoid/boot_plate"] = [("s", BOOT, PLATE, "h", "metal"), ("s", SOLE, LEATHER, "h")]
PARTS["humanoid/upper_plate"] = [("s", UPPER, PLATE, "v", "metal"), ("e", 0, 50, 10, 8, PLATE, "metal")]
PARTS["humanoid/fore_plate"] = [("s", FORE, PLATE, "v", "metal"), ("s", "M -11 38 L 11 38 L 12 46 L -12 46 Z", GOLD, "h", "metal")]
PARTS["humanoid/hand_plate"] = [("s", FIST, PLATE, "v", "metal"), ("l", "M -5 7 L 9 7", PLATE, 1.2), ("l", "M -5 12 L 9 12", PLATE, 1.2)]
PARTS["humanoid/pauldron_plate"] = [
    ("s", "M -14 10 L 12 12 C 16 14 18 18 16 24 L -12 22 C -15 18 -16 14 -14 10 Z", PLATE, "h", "metal"),
    ("s", "M -18 -6 C -18 -20 -4 -26 8 -24 C 20 -22 26 -12 24 2 C 22 10 16 14 10 14 L -14 12 C -18 8 -19 2 -18 -6 Z", PLATE, "v", "metal"),
    ("s", "M -15 9 C -6 12 6 13 13 13 L 12 16 C 4 16 -6 15 -15 13 Z", GOLD, "h", "metal"),
]

# Leather
PARTS["humanoid/torso_leather"] = [
    ("s", "M -20 -98 C -27 -84 -27 -56 -23 -34 C -21 -20 -19 -8 -18 0 L 19 0 C 21 -8 25 -20 28 -36 C 32 -60 30 -86 23 -98 "
          "C 10 -104 -8 -104 -20 -98 Z", LEATHER_BODY, "v"),
    ("l", "M 14 -96 L 20 -60 L 18 -30", LEATHER_BODY, 1.6),
    ("l", "M 15 -86 L 19 -84 M 16 -74 L 21 -72 M 17 -62 L 22 -60", GOLD, 1.4),
    ("s", "M -18 -94 L 26 -40 L 24 -32 L -20 -86 Z", LEATHER, "v"),
    ("s", BELT, LEATHER, "h"), ("s", BUCKLE, GOLD, "h", "metal"),
    ("s", COLLAR, LEATHER_BODY.mix("#000000", 0.3), "h"),
]
PARTS["humanoid/tabard_leather"] = [
    ("s", "M -17 0 L 20 0 C 22 16 22 32 20 44 L -16 44 C -18 30 -18 14 -17 0 Z", LEATHER_BODY, "v"),
    ("l", "M -16 38 L 20 38", LEATHER_BODY, 1.4), ("l", "M 2 4 L 2 44", LEATHER_BODY, 1.2),
]
PARTS["humanoid/thigh_leather"] = [("s", THIGH, TROUSERS, "v")]
PARTS["humanoid/shin_leather"] = [("s", SHIN, LEATHER, "v"), ("s", "M -11 0 L 11 0 L 11 7 L -11 7 Z", LEATHER.mix("#000000", 0.3), "h")]
PARTS["humanoid/boot_leather"] = [("s", "M -9 -4 L 8 -4 C 14 0 24 4 30 10 C 32 14 31 18 28 18 L -10 18 C -12 12 -11 2 -9 -4 Z", LEATHER, "h"),
                                  ("s", SOLE, INK, "h")]
PARTS["humanoid/upper_leather"] = [("s", "M -9 -2 C -10 18 -9 36 -8 50 L 8 50 C 9 36 10 18 9 -2 C 4 -6 -4 -6 -9 -2 Z", LEATHER_BODY, "v")]
PARTS["humanoid/fore_leather"] = [("s", "M -7 0 C -7 16 -7 30 -8 46 L 8 46 C 7 30 7 16 7 0 Z", SKIN, "v"),
                                  ("s", "M -8 16 L 8 16 L 9 40 L -9 40 Z", LEATHER, "v")]
PARTS["humanoid/hand_leather"] = [("s", HAND, SKIN, "v"), ("l", "M -4 7 L 8 7", SKIN, 1.0)]
PARTS["humanoid/pauldron_leather"] = [("s", "M -12 -4 C -12 -14 -2 -18 8 -16 C 16 -14 18 -6 16 4 C 10 8 -6 8 -12 4 Z", LEATHER, "v")]

# Cloth (robe)
PARTS["humanoid/torso_cloth"] = [
    ("s", "M -20 -98 C -26 -84 -26 -56 -23 -34 C -21 -20 -20 -8 -19 0 L 20 0 C 21 -8 23 -20 25 -36 C 29 -60 28 -86 22 -98 "
          "C 10 -104 -8 -104 -20 -98 Z", ROBE, "v"),
    ("s", "M 12 -98 L 18 -98 L 20 0 L 14 0 Z", TRIM, "v"),
    ("s", "M -20 -10 C -4 -7 10 -7 21 -11 L 21 -2 C 10 2 -4 2 -20 -1 Z", TRIM, "h"),
    ("s", COLLAR, TRIM, "h"),
]
PARTS["humanoid/tabard_cloth"] = [
    ("s", "M -20 0 L 21 0 C 26 40 32 90 34 128 C 20 132 -14 132 -30 128 C -26 90 -22 40 -20 0 Z", ROBE, "v"),
    ("l", "M 6 8 C 8 50 10 90 12 126", ROBE, 1.4), ("l", "M -10 10 C -12 50 -16 90 -18 126", ROBE, 1.4),
    ("s", "M -30 120 C -14 124 20 124 34 120 L 34 128 C 20 132 -14 132 -30 128 Z", TRIM, "h"),
]
PARTS["humanoid/thigh_cloth"] = [("s", THIGH, TROUSERS, "v")]
PARTS["humanoid/shin_cloth"] = [("s", SHIN, TROUSERS, "v")]
PARTS["humanoid/boot_cloth"] = [("s", "M -8 -2 L 8 -2 C 14 2 22 6 26 11 C 27 15 25 18 22 18 L -9 18 C -11 12 -10 4 -8 -2 Z", LEATHER, "h")]
PARTS["humanoid/upper_cloth"] = [("s", "M -11 -2 C -13 18 -13 36 -12 50 L 12 50 C 13 36 13 18 11 -2 C 4 -6 -4 -6 -11 -2 Z", ROBE, "v")]
PARTS["humanoid/fore_cloth"] = [("s", "M -10 0 C -11 16 -13 30 -17 46 L 17 46 C 13 30 11 16 10 0 Z", ROBE, "v"),
                                ("s", "M -17 40 L 17 40 L 17 46 L -17 46 Z", TRIM, "h")]
PARTS["humanoid/hand_cloth"] = PARTS["humanoid/hand_leather"]
PARTS["humanoid/pauldron_cloth"] = [("s", "M -16 -6 C -16 -18 -4 -22 8 -20 C 18 -18 22 -10 20 2 L 14 10 L -12 8 C -16 4 -17 0 -16 -6 Z", TRIM, "v")]

# Homespun (the starting outfit): a loose linen shirt with rolled sleeves, a rope belt, leather britches and boots
SHIRT = slot("body", "#cdbf9e")
BRITCHES = fixed("#6e4c30")
BOOT_HIDE = fixed("#4a3122")
ROPE = fixed("#a08a5c")
PARTS["humanoid/torso_homespun"] = [
    ("s", "M -21 -98 C -28 -84 -28 -56 -24 -34 C -22 -20 -21 -8 -20 0 L 21 0 C 22 -8 25 -20 28 -36 C 32 -60 30 -86 23 -98 "
          "C 10 -104 -8 -104 -21 -98 Z", SHIRT, "v"),
    ("s", "M 8 -102 L 20 -100 L 13 -80 Z", SKIN, "v"),
    ("l", "M 10 -98 L 17 -96 M 11 -92 L 16 -90", ROPE, 1.2),
    ("l", "M -6 -90 C -8 -70 -6 -50 -4 -30", SHIRT, 1.3),
    ("s", "M -21 -8 C -4 -5 10 -5 22 -9 L 22 -3 C 10 1 -4 1 -21 -2 Z", ROPE, "h"),
    ("l", "M 16 -5 C 18 2 17 10 15 16 M 18 -5 C 21 2 21 8 20 14", ROPE, 1.6),
]
PARTS["humanoid/tabard_homespun"] = [
    ("s", "M -19 0 L 21 0 C 22 6 23 11 22 16 C 14 19 8 17 2 14 C -4 17 -12 18 -19 15 C -20 10 -20 5 -19 0 Z",
     SHIRT.mix("#000000", 0.1), "v"),
]
PARTS["humanoid/thigh_homespun"] = [("s", THIGH, BRITCHES, "v"), ("l", "M 6 4 C 8 24 7 44 5 60", BRITCHES, 1.2)]
PARTS["humanoid/shin_homespun"] = [
    ("s", SHIN, BRITCHES, "v"),
    ("s", "M -10 26 C -10 40 -8 50 -7 60 L 7 60 C 8 50 10 40 10 26 Z", BOOT_HIDE, "v"),
    ("s", "M -12 22 L 12 22 L 12 30 L -12 30 Z", BOOT_HIDE.mix("#ffffff", 0.12), "h"),
]
PARTS["humanoid/boot_homespun"] = [("s", "M -9 -4 L 8 -4 C 14 0 23 4 28 10 C 30 14 29 18 26 18 L -10 18 C -12 12 -11 2 -9 -4 Z", BOOT_HIDE, "h"),
                                   ("s", SOLE, INK, "h")]
PARTS["humanoid/upper_homespun"] = [("s", "M -11 -2 C -13 18 -12 36 -10 50 L 10 50 C 12 36 13 18 11 -2 C 4 -6 -4 -6 -11 -2 Z", SHIRT, "v")]
PARTS["humanoid/fore_homespun"] = [("s", "M -7 0 C -7 16 -7 30 -8 46 L 8 46 C 7 30 7 16 7 0 Z", SKIN, "v"),
                                   ("s", "M -10 -2 C -10 4 -9 8 -9 12 L 9 12 C 9 8 10 4 10 -2 Z", SHIRT, "h")]
PARTS["humanoid/hand_homespun"] = PARTS["humanoid/hand_leather"]

# Adventurer's cloak: homespun underneath, a long pocketed travelling cloak (trim colour) and a hood mantle on top
CLOAK = TRIM.mix("#000000", 0.25)
CLOAK_DARK = TRIM.mix("#000000", 0.5)
for _j in ["torso", "tabard", "thigh", "shin", "boot", "upper", "fore", "hand"]:
    PARTS["humanoid/%s_cloak" % _j] = PARTS["humanoid/%s_homespun" % _j]
PARTS["humanoid/cape_cloak"] = [
    ("s", "M 8 -6 C -6 40 -30 110 -50 196 C -40 206 -16 210 6 208 C 16 206 24 202 30 198 C 30 140 28 60 26 2 "
          "C 22 -8 12 -10 8 -6 Z", CLOAK_DARK, "v"),
    ("l", "M 6 26 C -6 80 -20 140 -34 200", CLOAK_DARK, 1.5),
    ("l", "M 18 30 C 16 90 14 150 12 204", CLOAK_DARK, 1.3),
    ("s", "M -30 120 L -12 122 L -14 144 L -32 142 Z", CLOAK, "h"),
    ("l", "M -30 125 L -12 127", ROPE, 1.1),
    ("s", "M -8 150 L 8 151 L 7 170 L -9 169 Z", CLOAK, "h"),
    # the hood, down on the back of the neck
    ("s", "M 2 -2 C -6 -14 -4 -30 8 -34 C 18 -36 26 -26 24 -12 C 22 -2 14 4 2 -2 Z", CLOAK, "v"),
]
PARTS["humanoid/pauldron_cloak"] = [
    ("s", "M -20 -4 C -22 -18 -8 -26 6 -24 C 20 -22 26 -12 24 2 C 20 12 8 16 -4 14 C -14 12 -20 6 -20 -4 Z", CLOAK, "v"),
    ("l", "M -14 6 C -4 10 10 10 20 2", CLOAK_DARK, 1.4),
    ("e", 14, 8, 3.5, 3.5, ROPE),
]

# Head, hair and headgear
PARTS["humanoid/head"] = [
    ("s", "M -8 6 L 8 6 L 9 -14 L -7 -14 Z", SKIN, "v"),
    ("s", "M -16 -36 C -18 -54 -6 -64 6 -62 C 18 -60 24 -50 23 -42 L 28 -36 C 29 -34 27 -32 24 -32 L 23 -27 C 22 -20 18 -15 10 -13 "
          "C 0 -11 -12 -15 -16 -24 C -18 -28 -17 -32 -16 -36 Z", SKIN, "v"),
    ("s", "M -4 -40 C -9 -42 -11 -35 -8 -31 C -6 -28 -3 -29 -2 -33 Z", SKIN, "v"),
    ("dot", 15, -41, 2.4, 1.8, INK),
    ("l", "M 15 -24 C 18 -23 20 -24 22 -25", SKIN, 1.4),
]
PARTS["humanoid/hair_short"] = [
    ("s", "M -18 -38 C -22 -56 -8 -68 6 -66 C 18 -64 25 -56 24 -46 C 18 -52 8 -54 0 -50 C -4 -46 -6 -40 -8 -34 L -14 -26 "
          "C -18 -30 -19 -34 -18 -38 Z", HAIR, "v"),
    ("l", "M 10 -46 C 14 -48 18 -48 22 -46", HAIR, 2.4),
]
PARTS["humanoid/hair_bald"] = [("s", "M -16 -38 C -19 -32 -17 -26 -12 -24 L -9 -34 Z", HAIR, "v"),
                               ("l", "M 10 -46 C 14 -48 18 -48 22 -46", HAIR, 2.4)]
# A softer face: rounder chin, smaller nose, lashes and a touch of colour on the lips
LIPS = SKIN.mix("#b0464a", 0.35)
PARTS["humanoid/head_f"] = [
    ("s", "M -7 6 L 7 6 L 8 -14 L -6 -14 Z", SKIN, "v"),
    ("s", "M -16 -36 C -18 -54 -6 -64 6 -62 C 18 -60 24 -50 23 -42 L 26 -37 C 27 -35 26 -33 24 -33 L 23 -28 "
          "C 22 -21 17 -16 10 -15 C 2 -14 -10 -16 -15 -24 C -17 -28 -17 -32 -16 -36 Z", SKIN, "v"),
    ("s", "M -4 -40 C -9 -42 -11 -35 -8 -31 C -6 -28 -3 -29 -2 -33 Z", SKIN, "v"),
    ("dot", 15, -41, 2.4, 1.8, INK),
    ("l", "M 12 -44 C 14 -45.5 17 -45.5 19 -43", INK, 1.1),
    ("l", "M 16 -24 C 18 -23 20 -24 22 -25.5", LIPS, 1.8),
]

# Hairstyles: a front part (over the head) and, for longer hair, a back part (behind the body)
CAP = ("s", "M -18 -38 C -21 -56 -8 -67 6 -65 C 17 -63 24 -56 23 -48 C 16 -52 6 -53 -1 -50 C -6 -47 -8 -42 -10 -36 "
            "L -14 -30 C -17 -32 -18 -35 -18 -38 Z", HAIR, "v")
FRINGE = ("l", "M 10 -46 C 14 -48 18 -48 22 -46", HAIR, 2.4)
PARTS["humanoid/hair_cropped"] = [
    ("s", "M -17 -40 C -19 -55 -8 -65 6 -63 C 16 -61 22 -55 22 -49 C 14 -52 4 -52 -2 -49 C -6 -46 -8 -42 -10 -38 "
          "L -14 -33 C -16 -35 -17 -37 -17 -40 Z", HAIR, "v"),
]
PARTS["humanoid/hair_long"] = [
    ("s", "M -19 -36 C -24 -58 -8 -70 8 -67 C 20 -65 27 -56 25 -45 C 18 -53 8 -55 0 -51 C -4 -46 -5 -38 -5 -30 "
          "C -6 -22 -8 -14 -12 -8 C -16 -14 -19 -24 -19 -36 Z", HAIR, "v"),
    ("l", "M -8 -48 C -10 -38 -10 -26 -12 -14", HAIR, 1.4),
]
PARTS["humanoid/hair_back_long"] = [
    ("s", "M -6 -64 C -22 -60 -28 -40 -27 -20 C -26 0 -24 18 -18 30 C -10 34 -2 30 2 22 C -2 6 -4 -14 -2 -40 Z", HAIR, "v"),
    ("l", "M -18 -40 C -20 -16 -18 8 -14 26", HAIR, 1.4),
]
PARTS["humanoid/hair_ponytail"] = [CAP, FRINGE, ("e", -18, -46, 4, 4.5, HAIR.mix("#000000", 0.3))]
PARTS["humanoid/hair_back_ponytail"] = [
    ("s", "M -18 -50 C -30 -46 -34 -30 -32 -12 C -31 0 -28 10 -24 16 C -22 6 -22 -8 -20 -22 C -18 -34 -14 -42 -14 -48 Z",
     HAIR, "v"),
]
PARTS["humanoid/hair_braid"] = [CAP, FRINGE]
PARTS["humanoid/hair_back_braid"] = (
    [("e", -23, -40 + 11 * i, 7 - 0.4 * i, 7, HAIR) for i in range(6)]
    + [("l", "M -26 %d L -18 %d" % (-37 + 11 * i, -43 + 11 * i), HAIR.mix("#000000", 0.3), 1.0) for i in range(6)]
    + [("e", -20, 26, 3, 4, TRIM)]
)
PARTS["humanoid/hair_bun"] = [CAP, FRINGE, ("e", -14, -62, 9, 8, HAIR),
                              ("l", "M -20 -64 C -15 -58 -9 -60 -7 -66", HAIR.mix("#000000", 0.3), 1.2)]
PARTS["humanoid/hair_curly"] = [
    ("e", x, y, r, r, HAIR) for x, y, r in
    [(-16, -40, 8), (-14, -52, 9), (-4, -62, 9), (8, -64, 9), (18, -58, 8), (22, -49, 6), (-18, -30, 6)]
]
PARTS["humanoid/hair_braids"] = [CAP, FRINGE]
PARTS["humanoid/hair_back_braids"] = (
    [("e", -14 + dx, -36 + 10 * i, 5.5, 6, HAIR) for dx in (-10, 0) for i in range(5)]
    + [("e", -24, 12, 2.5, 3, TRIM), ("e", -14, 12, 2.5, 3, TRIM)]
)

# Beards and moustaches (in hair colour)
PARTS["humanoid/beard_stubble"] = [
    ("s", "M -2 -30 C 2 -20 8 -15 12 -14 C 18 -15 22 -20 23 -27 L 20 -26 C 18 -20 14 -18 11 -18 C 6 -19 2 -24 0 -31 Z",
     HAIR, "v"),
]
PARTS["humanoid/beard_short"] = [
    ("s", "M -4 -32 C -2 -20 4 -12 12 -10 C 20 -10 25 -18 24 -28 L 20 -27 C 18 -24 15 -23 13 -24 C 8 -26 2 -28 -1 -34 Z",
     HAIR, "v"),
    ("s", "M 15 -31 C 18 -32 23 -32 26 -30 L 25 -27 C 22 -28 18 -28 15 -28 Z", HAIR, "h"),
]
PARTS["humanoid/beard_full"] = [
    ("s", "M -6 -34 C -6 -18 0 -2 12 4 C 20 2 26 -8 26 -24 L 24 -29 C 20 -26 16 -25 13 -26 C 6 -28 0 -30 -3 -36 Z",
     HAIR, "v"),
    ("s", "M 14 -31 C 18 -33 24 -33 28 -30 L 27 -26 C 22 -28 18 -28 14 -27 Z", HAIR, "h"),
    ("l", "M 8 -20 C 10 -10 12 -4 12 2", HAIR.mix("#000000", 0.25), 1.2),
]
PARTS["humanoid/beard_moustache"] = [
    ("s", "M 14 -31 C 18 -33 24 -33 28 -30 C 29 -27 28 -24 26 -23 C 25 -26 22 -28 18 -28 C 16 -28 14 -27 13 -26 Z", HAIR, "h"),
]

PARTS["humanoid/gear_helm"] = [
    ("s", "M -21 -40 C -24 -60 -10 -74 5 -74 C 19 -74 29 -62 27 -43 C 18 -48 -8 -48 -21 -40 Z", PLATE, "v", "metal"),
    ("s", "M -23 -41 C -10 -48 16 -48 29 -44 L 29 -38 C 16 -42 -10 -42 -23 -35 Z", GOLD, "h", "metal"),
    ("s", "M 19 -44 L 24 -44 L 23 -28 L 20 -28 Z", PLATE, "v", "metal"),
    ("l", "M -8 -71 C 6 -76 18 -70 24 -56", PLATE, 1.5),
]
PARTS["humanoid/gear_crown_helm"] = [
    ("s", "M -21 -40 C -24 -60 -10 -74 5 -74 C 19 -74 29 -62 27 -43 C 18 -48 -8 -48 -21 -40 Z", PLATE, "v", "metal"),
    ("s", "M -22 -32 L -22 -42 C -10 -47 16 -47 28 -43 L 28 -36 C 20 -38 14 -38 10 -34 L 6 -24 L -4 -22 C -10 -24 -16 -28 -22 -32 Z", PLATE, "v", "metal"),
    ("s", "M -24 -44 L -24 -54 L -17 -49 L -10 -58 L -4 -50 L 3 -60 L 9 -50 L 16 -58 L 21 -49 L 29 -54 L 29 -44 C 16 -48 -10 -48 -24 -44 Z", GOLD, "h", "metal"),
    ("e", 3, -51, 2.6, 2.6, TRIM),
]
PARTS["humanoid/gear_hood"] = [
    ("s", "M -24 -30 C -28 -56 -12 -74 6 -72 C 22 -70 30 -58 28 -44 L 26 -34 C 22 -44 14 -50 4 -50 C -6 -50 -12 -42 -12 -30 "
          "L -10 -12 L -22 -8 C -26 -14 -26 -22 -24 -30 Z", LEATHER_BODY.mix("#000000", 0.2), "v"),
    ("s", "M -22 -10 C -14 -4 4 -2 16 -8 L 18 4 C 4 10 -14 8 -24 2 Z", LEATHER_BODY.mix("#000000", 0.2), "h"),
]
PARTS["humanoid/gear_hat"] = [
    ("s", "M -18 -48 C -12 -70 -2 -100 -18 -128 C 6 -112 20 -80 25 -48 Z", ROBE, "v"),
    ("s", "M -32 -46 C -14 -53 18 -53 36 -46 C 18 -39 -14 -39 -32 -46 Z", ROBE, "h"),
    ("s", "M -17 -53 C -4 -56 12 -56 24 -53 L 25 -47 C 12 -50 -4 -50 -18 -47 Z", TRIM, "h"),
    ("e", 6, -66, 2.4, 2.4, GOLD, "metal"),
]
PARTS["humanoid/gear_straw"] = [
    ("s", "M -32 -44 C -14 -51 20 -51 38 -44 C 20 -38 -14 -38 -32 -44 Z", STRAW, "h"),
    ("s", "M -16 -46 C -14 -62 16 -64 22 -46 Z", STRAW, "v"),
    ("s", "M -16 -50 C -2 -53 12 -53 22 -50 L 22 -46 C 12 -49 -2 -49 -16 -46 Z", TRIM, "h"),
]
PARTS["humanoid/gear_scarf"] = [
    ("s", "M -20 -38 C -24 -58 -8 -70 8 -68 C 20 -66 26 -58 25 -48 C 16 -52 2 -52 -8 -46 L -12 -30 L -24 -22 C -24 -28 -22 -34 -20 -38 Z", TRIM, "v"),
]

# Weapons (grip at (0, 0), pointing up) and off-hands
PARTS["humanoid/weapon_sword"] = [
    ("s", "M -5 -12 L -5 -118 L 0 -132 L 5 -118 L 5 -12 Z", MAIN, "v", "metal"),
    ("l", "M 0 -16 L 0 -112", MAIN, 1.6),
    ("s", "M -3 -8 L 3 -8 L 3 12 L -3 12 Z", LEATHER, "v"),
    ("s", "M -18 -12 C -18 -16 -14 -16 -12 -13 L 12 -13 C 14 -16 18 -16 18 -12 L 16 -8 L -16 -8 Z", GOLD, "h", "metal"),
    ("e", 0, 16, 5, 5, GOLD, "metal"),
]
PARTS["humanoid/weapon_mace"] = [
    ("s", "M -3 -66 L 3 -66 L 3 14 L -3 14 Z", WOOD, "v"),
    ("s", "M -3 -4 L 3 -4 L 3 12 L -3 12 Z", LEATHER, "v"),
    ("s", "M -14 -80 L 0 -98 L 14 -80 L 10 -66 L -10 -66 Z", MAIN, "v", "metal"),
    ("s", "M -20 -82 L -8 -86 L -8 -72 Z", MAIN, "v", "metal"), ("s", "M 20 -82 L 8 -86 L 8 -72 Z", MAIN, "v", "metal"),
    ("e", 0, 17, 4, 4, GOLD, "metal"),
]
PALE_WOOD = fixed("#a27a4c")
CORD = fixed("#8a6a3a")
BARK = fixed("#7a5636")
LEAF = fixed("#6f8a3a")
PARTS["humanoid/weapon_club"] = [
    ("s", "M -4 14 L 4 14 L 8 -58 C 10 -74 -10 -74 -8 -58 Z", WOOD, "v"),
    ("e", 7, -44, 3.5, 3, WOOD), ("e", -7, -56, 3, 3.5, WOOD),
    ("l", "M -2 -40 L 3 -36 M 1 -56 L 5 -52", WOOD, 1.4),
    ("s", "M -4 0 L 4 0 L 4 12 L -4 12 Z", CORD, "v"),
]
PARTS["humanoid/weapon_training_sword"] = [
    ("s", "M -5 -12 L -5 -108 C -5 -118 5 -118 5 -108 L 5 -12 Z", PALE_WOOD, "v"),
    ("l", "M 1 -18 L 1 -104", PALE_WOOD, 1.2),
    ("s", "M -14 -14 L 14 -14 L 14 -8 L -14 -8 Z", PALE_WOOD.mix("#000000", 0.25), "h"),
    ("s", "M -3 -8 L 3 -8 L 3 12 L -3 12 Z", CORD, "v"),
    ("l", "M -3 -4 L 3 -2 M -3 1 L 3 3 M -3 6 L 3 8", CORD, 1.0),
    ("e", 0, 15, 4, 4, PALE_WOOD.mix("#000000", 0.25)),
]
PARTS["humanoid/weapon_branch"] = [
    ("s", "M -4 14 L 4 14 C 5 -4 3 -20 6 -34 C 8 -46 5 -58 7 -70 L 2 -70 C 0 -58 2 -46 0 -34 C -3 -20 -4 -4 -4 14 Z", BARK, "v"),
    ("s", "M 3 -38 C 10 -42 15 -48 19 -58 L 16 -59 C 12 -50 7 -45 1 -42 Z", BARK, "v"),
    ("s", "M 18 -58 C 24 -67 31 -67 31 -62 C 29 -57 23 -55 18 -58 Z", LEAF, "h"),
    ("s", "M 5 -69 C 2 -79 7 -86 11 -85 C 13 -79 11 -72 5 -69 Z", LEAF, "v"),
    ("l", "M -1 -10 L 1 -12 M 0 -22 L 2 -23", BARK, 1.0),
]
PARTS["humanoid/weapon_dagger"] = [
    ("s", "M -3 -8 L -3 -46 L 0 -56 L 3 -46 L 3 -8 Z", MAIN, "v", "metal"),
    ("s", "M -9 -10 L 9 -10 L 8 -6 L -8 -6 Z", BRASS, "h", "metal"),
    ("s", "M -2 -6 L 2 -6 L 2 9 L -2 9 Z", LEATHER, "v"),
]
PARTS["humanoid/weapon_scythe"] = [
    ("s", "M -3 -120 L 3 -120 L 3 50 L -3 50 Z", WOOD, "v"),
    ("s", "M 0 -116 C 22 -130 50 -122 66 -100 C 46 -110 22 -112 2 -104 Z", MAIN, "h", "metal"),
    ("s", "M -8 -30 L 4 -30 L 4 -24 L -8 -24 Z", LEATHER, "h"),
]
PARTS["humanoid/weapon_staff"] = [
    ("s", "M -3 -118 L 3 -118 L 4 70 L -4 70 Z", WOOD, "v"),
    ("s", "M -10 -112 C -14 -124 -8 -134 -4 -138 L -2 -124 Z", WOOD, "v"), ("s", "M 10 -112 C 14 -124 8 -134 4 -138 L 2 -124 Z", WOOD, "v"),
    ("g", 0, -128, 7, 9, MAIN),
    ("s", "M -5 -4 L 5 -4 L 5 10 L -5 10 Z", LEATHER, "v"),
]
PARTS["humanoid/weapon_wand"] = [
    ("s", "M -2 8 L 2 8 L 3 -40 L -3 -40 Z", WOOD, "v"),
    ("s", "M -4 -40 L 4 -40 L 3 -44 L -3 -44 Z", GOLD, "h", "metal"),
    ("g", 0, -48, 4, 5, MAIN),
]
PARTS["humanoid/off_shield"] = [
    ("s", xform("M -22 -46 L 22 -46 C 24 -10 18 22 0 50 C -18 22 -24 -10 -22 -46 Z", 1.15, 1.15), OFF, "v"),
    ("s", xform("M -14 -10 L 0 4 L 14 -10 L 14 0 L 0 14 L -14 0 Z", 1.15, 1.15), GOLD, "v", "metal"),
    ("e", 0, -31, 7, 7, GOLD, "metal"),
    ("l", xform("M -22 -46 L 22 -46 C 24 -10 18 22 0 50 C -18 22 -24 -10 -22 -46 Z", 1.15, 1.15), GOLD, 4.5),
]
PARTS["humanoid/off_tome"] = [
    ("s", "M 16 -20 L 20 -18 L 20 22 L 16 24 Z", PARCH, "v"),
    ("s", "M -16 -22 L 16 -22 L 16 24 L -16 24 Z", OFF, "v"),
    ("s", "M -12 -18 L 12 -18 L 12 20 L -12 20 Z", OFF.mix(SH, 0.35), "v"),
    ("s", "M -2 -8 L 4 0 L -2 8 L -8 0 Z", GOLD, "v", "metal"),
    ("s", "M -16 -22 L -10 -22 L -16 -16 Z", GOLD, "v", "metal"), ("s", "M -16 24 L -10 24 L -16 18 Z", GOLD, "v", "metal"),
]
PARTS["humanoid/off_dagger"] = PARTS["humanoid/weapon_dagger"]

# Specialisation kit (data/specs.json): two-handed weapons and off-hand foci.
PARTS["humanoid/weapon_axe"] = [
    ("s", "M -3 -112 L 3 -112 L 4 22 L -4 22 Z", WOOD, "v"),
    ("s", "M -3 4 L 3 4 L 3 18 L -3 18 Z", LEATHER, "v"),
    ("l", "M -3 7 L 3 9 M -3 12 L 3 14", CORD, 1.0),
    ("s", "M 2 -108 C 14 -110 24 -118 30 -128 C 34 -112 34 -86 28 -70 C 22 -78 12 -84 2 -84 Z", MAIN, "h", "metal"),
    ("s", "M 2 -84 C 8 -80 12 -74 13 -66 C 8 -70 5 -74 2 -76 Z", MAIN, "h", "metal"),
    ("l", "M 29 -124 C 33 -108 33 -88 28 -73", fixed("#eef2f6"), 1.4),
    ("s", "M -5 -114 L 5 -114 L 5 -104 L -5 -104 Z", BRASS, "h", "metal"),
]
PARTS["humanoid/weapon_bow"] = [
    ("s", "M -2 -96 C 14 -70 16 -24 4 -6 L 4 6 C 16 24 14 70 -2 96 L -6 94 C 8 68 10 26 -1 8 L -1 -8 C 10 -26 8 -68 -6 -94 Z", WOOD, "h"),
    ("s", "M -4 -8 L 6 -8 L 6 8 L -4 8 Z", LEATHER, "v"),
    ("l", "M -4 -95 L -4 95", fixed("#e8e0c8"), 1.0),
    ("s", "M -2 -98 L 2 -98 L 1 -92 L -3 -92 Z", BRASS, "v", "metal"),
    ("s", "M -2 98 L 2 98 L 1 92 L -3 92 Z", BRASS, "v", "metal"),
]
# The Hunter's blade path: a short, broad hunting hanger with a shell guard and a stag-horn grip.
HORN = fixed("#8a6a48")
PARTS["humanoid/weapon_hirschfanger"] = [
    ("s", "M -4 -10 L -5 -66 C -5 -76 0 -84 7 -88 C 8 -78 7 -60 6 -10 Z", MAIN, "v", "metal"),
    ("l", "M 4 -14 C 5 -40 5 -64 6 -82", fixed("#eef2f6"), 1.2),
    ("l", "M -1 -16 L -2 -60", MAIN.mix("#000000", 0.25), 1.0),
    ("s", "M -11 -12 C -11 -16 -4 -15 0 -13 L 12 -13 C 13 -9 10 -7 6 -7 L -10 -7 Z", BRASS, "h", "metal"),
    ("s", "M -4 -7 L 4 -7 L 5 13 L -3 14 Z", HORN, "v"),
    ("l", "M -3 -2 L 4 -1 M -3 4 L 4 5 M -3 9 L 4 10", fixed("#5a4430"), 1.0),
    ("e", 1, 16, 4, 3.5, BRASS, "metal"),
]
PARTS["humanoid/weapon_warhammer"] = [
    ("s", "M -3 -100 L 3 -100 L 4 24 L -4 24 Z", WOOD, "v"),
    ("s", "M -3 6 L 3 6 L 3 20 L -3 20 Z", LEATHER, "v"),
    ("s", "M -22 -124 L 22 -124 C 25 -124 26 -122 26 -119 L 26 -98 C 26 -95 25 -94 22 -94 L -22 -94 C -25 -94 -26 -95 -26 -98 "
          "L -26 -119 C -26 -122 -25 -124 -22 -124 Z", MAIN, "h", "metal"),
    ("e", 0, -109, 9, 9, GOLD, "metal"),
    ("l", "M -6 -109 L 6 -109 M 0 -115 L 0 -103 M -4 -113 L 4 -105 M 4 -113 L -4 -105", fixed("#fff2c0"), 1.2),
    ("s", "M -6 -94 L 6 -94 L 5 -86 L -5 -86 Z", GOLD, "v", "metal"),
    ("e", 0, 26, 4.5, 4.5, GOLD, "metal"),
]
PARTS["humanoid/off_censer"] = [
    ("l", "M 0 -30 L 0 -8", BRASS, 1.6),
    ("s", "M -12 -8 C -14 6 -8 16 0 17 C 8 16 14 6 12 -8 Z", OFF, "v", "metal"),
    ("s", "M -12 -8 C -6 -16 6 -16 12 -8 Z", OFF.mix("#ffffff", 0.2), "v", "metal"),
    ("e", -5, 4, 2, 2, fixed("#ffe9a0")), ("e", 5, 4, 2, 2, fixed("#ffe9a0")), ("e", 0, 9, 2, 2, fixed("#ffe9a0")),
    ("g", 0, 4, 14, 12, fixed("#ffd060")),
    ("f", "M -2 -14 C -10 -24 0 -30 -6 -40 C 4 -32 -2 -24 4 -16 Z", "#d8d0c0", 0.45),
]
PARTS["humanoid/off_root"] = [
    ("s", "M -9 -14 C -12 -24 -4 -30 2 -28 C 8 -26 10 -18 7 -12 C 10 -4 10 8 6 14 L 10 26 L 6 27 L 2 16 L -2 16 L -6 27 "
          "L -10 26 L -6 14 C -10 8 -11 -4 -9 -14 Z", fixed("#a07a52"), "v"),
    ("s", "M -11 -6 C -8 -10 8 -10 11 -6 L 10 6 C 6 8 -6 8 -10 6 Z", OFF, "v"),
    ("s", "M -3 -30 C -8 -40 -14 -42 -16 -38 C -12 -36 -8 -34 -4 -28 Z", MOSS, "v"),
    ("s", "M 2 -30 C 6 -42 12 -44 14 -40 C 10 -38 6 -34 3 -28 Z", MOSS, "v"),
    ("dot", -3, -20, 1.6, 1.8, "#1a1210"), ("dot", 3, -20, 1.6, 1.8, "#1a1210"),
    ("l", "M -3 -14 C -1 -12 1 -12 3 -14", INK, 1.0),
]
PARTS["humanoid/off_brazier"] = [
    ("l", "M -10 -24 L 0 -36 L 10 -24", STEEL, 1.4),
    ("s", "M -14 -24 L 14 -24 L 10 4 L -10 4 Z", fixed("#3a3430"), "v", "metal"),
    ("l", "M -12 -16 L 12 -16 M -11 -6 L 11 -6", RUST, 1.4),
    ("g", 0, -26, 16, 12, fixed("#ff8a3a")),
    ("s", "M -9 -24 C -10 -32 -4 -34 -2 -40 C 0 -34 4 -36 4 -42 C 10 -34 10 -28 9 -24 Z", OFF, "v"),
    ("s", "M -4 -24 C -4 -30 0 -30 1 -34 C 3 -30 5 -28 4 -24 Z", FLAME, "v"),
    ("s", "M -6 4 L -3 4 L -5 14 L -8 14 Z M 3 4 L 6 4 L 8 14 L 5 14 Z", STEEL, "v", "metal"),
]
PARTS["humanoid/off_snowglass"] = [
    ("s", "M -9 10 L 9 10 L 11 18 L -11 18 Z", fixed("#8a96a8"), "h", "metal"),
    ("g", 0, -6, 9, 9, fixed("#d0f0ff")),
    ("e", 0, -6, 15, 15, OFF, "metal"),
    ("f", "M -9 -14 C -6 -20 0 -21 4 -19 C -1 -16 -5 -13 -7 -8 Z", "#ffffff", 0.7),
    ("e", -4, 0, 1.4, 1.4, fixed("#ffffff")), ("e", 5, -9, 1.2, 1.2, fixed("#ffffff")),
    ("e", 3, 3, 1.0, 1.0, fixed("#ffffff")), ("e", -6, -10, 0.9, 0.9, fixed("#ffffff")),
]

# Rig: name, parent, joint position on the parent, rest rotation (degrees), draw order, far side?
HUMANOID_JOINTS = [
    ("pelvis", "", [0, -139], 0, 0, False),
    ("torso", "pelvis", [0, 0], 3, 10, False),
    ("cape", "torso", [-14, -100], 0, 0, False),
    ("tabard", "torso", [0, 2], 0, 16, False),
    ("head", "torso", [2, -104], -3, 20, False),
    ("hair", "head", [0, 0], 0, 21, False),
    ("hair_back", "head", [0, 0], 0, 9, False),
    ("beard", "head", [0, 0], 0, 20, False),
    ("headgear", "head", [0, 0], 0, 22, False),
    ("back_thigh", "pelvis", [-8, -2], 14, 4, True),
    ("back_shin", "back_thigh", [0, 64], 6, 5, True),
    ("back_boot", "back_shin", [0, 60], -20, 6, True),
    ("front_thigh", "pelvis", [5, -2], -12, 12, False),
    ("front_shin", "front_thigh", [0, 64], 14, 13, False),
    ("front_boot", "front_shin", [0, 60], -2, 14, False),
    ("back_upper", "torso", [-12, -90], -18, 1, True),
    ("back_fore", "back_upper", [0, 50], -70, 2, True),
    ("back_hand", "back_fore", [0, 46], 0, 3, True),
    ("offhand", "back_hand", [2, 8], 80, 26, False),
    ("front_upper", "torso", [10, -88], -38, 27, False),
    ("front_fore", "front_upper", [0, 50], -62, 29, False),
    ("front_hand", "front_fore", [0, 46], 0, 31, False),
    ("weapon", "front_hand", [1, 9], 109, 30, False),
    ("pauldron", "torso", [10, -88], 0, 32, False),
]

# --------------------------------------------------------------------------- creatures (facing right)

WOLF_FRONT_LEG = ("M -16 -22 C -18 0 -12 24 -8 44 L -7 62 L -8 88 C -9 94 -3 98 6 98 L 16 98 C 18 94 14 91 8 89 "
                  "L 7 62 C 10 44 14 20 14 -22 C 6 -28 -8 -28 -16 -22 Z")
WOLF_BACK_LEG = ("M -24 -26 C -30 -4 -22 22 -4 38 L 2 50 L -2 88 C -4 94 2 98 9 98 L 19 98 C 21 94 17 91 11 89 "
                 "L 14 50 C 18 36 22 10 18 -26 C 6 -34 -14 -34 -24 -26 Z")
WOLF_BODY = ("M -84 -14 C -88 -34 -72 -48 -48 -48 C -20 -48 8 -56 30 -62 C 48 -70 66 -82 82 -66 C 92 -50 90 -20 80 4 "
             "C 74 22 64 34 52 36 C 40 36 32 30 26 22 C 14 12 -6 8 -24 12 C -44 16 -64 20 -76 10 C -82 4 -84 -4 -84 -14 Z")
WOLF_HEAD = ("M -16 -6 C -18 -26 -4 -38 12 -36 C 22 -34 30 -28 36 -22 L 60 -16 C 66 -14 68 -8 64 -4 L 44 0 "
             "C 36 6 26 10 14 10 C 0 10 -12 6 -16 -6 Z")


def scaled(shapes, k):
    out = []
    for sh in shapes:
        if sh[0] in ("e", "g", "dot"):
            out.append((sh[0], sh[1] * k, sh[2] * k, sh[3] * k, sh[4] * k) + tuple(sh[5:]))
        else:
            out.append((sh[0], xform(sh[1], k, k)) + tuple(sh[2:]))
    return out


def canine(prefix, ear, ruff=True, k_leg=1.0, eye=EYE_WOLF):
    PARTS[prefix + "/body"] = [
        ("s", WOLF_BODY, FUR, "h", "fur"),
        ("s", "M -64 12 C -44 16 -24 10 -8 8 C 8 8 20 16 30 26 L 24 32 L 18 24 L 10 30 L 4 20 L -6 26 L -12 16 L -22 22 "
              "L -30 16 L -40 22 L -46 16 L -56 20 Z", FUR_L, "h", "fur"),
    ]
    if ruff:
        PARTS[prefix + "/body"] += [
            ("s", "M 62 -76 C 78 -80 92 -64 92 -42 C 92 -18 84 8 70 26 L 64 16 L 56 22 L 58 10 L 48 12 L 56 0 L 46 -4 L 56 -14 "
                  "L 48 -22 L 58 -30 L 50 -40 L 62 -46 Z", FUR_L, "v", "fur"),
            ("s", "M -44 -47 L -38 -56 L -30 -48 L -22 -59 L -14 -50 L -4 -62 L 2 -53 L 12 -66 L 18 -58 L 28 -70 L 34 -62 L 44 -76 "
                  "L 50 -70 C 36 -60 14 -52 -44 -47 Z", FUR_D, "h", "fur"),
        ]
    PARTS[prefix + "/tail"] = [("s", "M 4 -6 C -20 -4 -46 8 -66 34 C -60 38 -52 38 -46 34 L -48 44 C -36 40 -26 30 -20 22 "
                                     "C -10 10 0 6 8 6 Z", FUR, "h", "fur")]
    PARTS[prefix + "/head"] = scaled([
        ("s", ear, FUR_D, "v", "fur"),
        ("s", "M 38 2 L 60 -2 C 58 4 50 10 38 12 C 32 12 30 6 38 2 Z", FUR, "h", "fur"),
        ("s", WOLF_HEAD, FUR, "h", "fur"),
        ("s", "M 36 -1 L 62 -5 L 60 -1 L 38 4 Z", MOUTH, "h"),
        ("s", "M 46 -3 L 48 3 L 50 -3 Z", BONE, "v"), ("s", "M 54 -4 L 55.5 1 L 57 -4 Z", BONE, "v"),
        ("s", "M 43 4 L 45 -1 L 47 4 Z", BONE, "v"),
        ("s", "M -16 -6 L -22 2 L -12 2 L -16 10 L -6 6 L -4 12 L 4 8 C -6 6 -14 2 -16 -6 Z", FUR_L, "v", "fur"),
        ("e", 63, -10, 4, 3, NOSE),
        ("g", 24, -22, 3.6, 2.4, eye),
        ("l", "M 15 -27 C 21 -31 28 -30 33 -25", FUR_D, 2.2),
    ], 1.35)
    PARTS[prefix + "/front_leg"] = [("s", xform(WOLF_FRONT_LEG, k_leg, 1), FUR, "v", "fur")]
    PARTS[prefix + "/back_leg"] = [("s", xform(WOLF_BACK_LEG, k_leg, 1), FUR, "v", "fur")]


canine("wolf", "M 0 -30 L 4 -54 L 18 -34 Z")
canine("jackal", "M -2 -28 L 2 -66 L 18 -32 Z", ruff=False, k_leg=0.8)


def canine_rig(prefix):
    return [
        ("root", "", [0, -98], 0, 0, False, None),
        ("body", "root", [0, 0], 0, 5, False, prefix + "/body"),
        ("tail", "body", [-80, -30], -10, 1, False, prefix + "/tail"),
        ("head", "body", [78, -62], 12, 8, False, prefix + "/head"),
        ("far_front", "body", [44, 2], 8, 2, True, prefix + "/front_leg"),
        ("far_back", "body", [-66, 0], -6, 2, True, prefix + "/back_leg"),
        ("near_front", "body", [56, 4], -4, 6, False, prefix + "/front_leg"),
        ("near_back", "body", [-54, 2], 4, 6, False, prefix + "/back_leg"),
    ]


# Bear: a heavy, humped body on pillar legs.
BEAR_LEG = ("M -20 -26 C -24 0 -20 30 -16 60 L -16 80 C -18 88 -10 92 2 92 L 22 92 C 26 88 22 84 16 82 L 14 60 "
            "C 18 30 20 0 18 -26 C 8 -34 -10 -34 -20 -26 Z")
PARTS["bear/body"] = [
    ("s", "M -96 -10 C -100 -40 -80 -66 -48 -70 C -20 -74 8 -86 36 -84 C 64 -82 84 -62 88 -36 C 92 -10 84 18 66 28 "
          "C 44 38 20 30 0 32 C -24 34 -56 36 -76 26 C -90 18 -96 6 -96 -10 Z", FUR, "h", "fur"),
    ("s", "M -70 24 C -40 32 -10 26 10 26 C 30 26 50 32 64 26 L 58 36 L 48 30 L 38 38 L 28 30 L 16 36 L 6 28 L -6 36 "
          "L -18 28 L -30 36 L -42 28 L -54 36 L -64 30 Z", FUR_D, "h", "fur"),
    ("s", "M -10 -78 C 10 -90 40 -92 60 -78 C 40 -82 14 -80 -10 -74 Z", FUR_L, "h", "fur"),
]
PARTS["bear/head"] = [
    ("s", "M -8 -36 C -14 -52 4 -56 6 -40 Z", FUR_D, "v", "fur"),
    ("s", "M -20 -8 C -24 -30 -8 -44 10 -44 C 26 -44 36 -36 42 -28 L 62 -22 C 70 -20 72 -12 66 -6 L 46 2 C 38 10 24 14 10 14 "
          "C -6 14 -18 6 -20 -8 Z", FUR, "h", "fur"),
    ("s", "M 40 -26 L 62 -22 C 70 -20 72 -12 66 -6 L 46 0 C 42 -6 40 -16 40 -26 Z", FUR_L, "h", "fur"),
    ("s", "M 42 2 L 62 -4 C 60 4 52 10 42 12 Z", MOUTH, "h"),
    ("s", "M 48 0 L 50 7 L 52 -1 Z", BONE, "v"), ("s", "M 56 -2 L 57 4 L 59 -3 Z", BONE, "v"),
    ("e", 67, -16, 4.5, 3.5, NOSE),
    ("dot", 22, -28, 2.6, 2.2, INK),
    ("l", "M 14 -33 C 20 -36 26 -35 30 -31", FUR_D, 2.4),
]
PARTS["bear/leg"] = [("s", BEAR_LEG, FUR, "v", "fur"),
                     ("l", "M 14 90 L 26 92 M 16 86 L 27 86", BONE, 2.0)]
PARTS["bear/tail"] = [("s", "M 2 -6 C -10 -10 -18 -2 -16 6 C -10 10 0 8 4 4 Z", FUR, "h", "fur")]
BEAR_RIG = [
    ("root", "", [0, -104], 0, 0, False, None),
    ("body", "root", [0, 0], 0, 5, False, "bear/body"),
    ("tail", "body", [-94, -24], 0, 1, False, "bear/tail"),
    ("head", "body", [80, -48], 14, 8, False, "bear/head"),
    ("far_front", "body", [38, 8], 6, 2, True, "bear/leg"),
    ("far_back", "body", [-74, 8], -4, 2, True, "bear/leg"),
    ("near_front", "body", [52, 12], -4, 6, False, "bear/leg"),
    ("near_back", "body", [-60, 12], 4, 6, False, "bear/leg"),
]

# Golem: a stone giant with glowing runes. The Grave Warden wears a crown of iron spikes and a burial shroud.
GOLEM_LIMB = "M -20 -10 C -24 14 -20 40 -14 56 L 14 56 C 20 40 22 14 18 -10 C 8 -20 -12 -20 -20 -10 Z"


def golem(prefix, eye, warden=False):
    PARTS[prefix + "/torso"] = [
        ("s", "M -46 -150 C -60 -120 -58 -60 -40 -20 C -30 0 30 0 40 -18 C 60 -60 64 -120 48 -152 C 20 -170 -20 -170 -46 -150 Z",
         STONE, "v"),
        ("l", "M -30 -140 L -18 -120 L -26 -96 M 20 -150 L 30 -128 M -10 -60 L 4 -44 L -2 -30", STONE, 1.6),
        ("l", "M -6 -122 L 8 -110 L -2 -98 L 10 -86", eye, 3.0),
        ("f", "M -46 -150 C -30 -164 -10 -166 6 -162 C -8 -156 -30 -150 -42 -138 Z", MOSS if not warden else STONE_D, 0.9),
        ("s", "M -36 -24 C -20 -30 24 -30 36 -22 L 34 8 C 20 14 -20 14 -34 8 Z", STONE_D, "h"),
    ]
    PARTS[prefix + "/head"] = [
        ("s", "M -18 -6 L -20 -30 C -10 -40 14 -40 22 -30 L 24 -6 C 10 0 -6 0 -18 -6 Z", STONE, "v"),
        ("l", "M -14 -26 C -2 -30 10 -30 20 -26", STONE, 2.0),
        ("g", 12, -18, 4, 2.6, eye),
    ]
    if warden:
        PARTS[prefix + "/head"].append(
            ("s", "M -20 -32 L -22 -50 L -14 -38 L -8 -56 L -2 -38 L 4 -58 L 10 -38 L 16 -54 L 18 -36 C 10 -40 -10 -40 -20 -32 Z",
             STEEL, "v", "metal"))
    PARTS[prefix + "/upper"] = [("s", GOLEM_LIMB, STONE, "v"), ("l", "M -8 10 L 4 24", STONE, 1.4)]
    PARTS[prefix + "/fore"] = [("s", "M -16 0 C -18 20 -18 40 -16 54 L 16 54 C 18 40 18 20 16 0 Z", STONE, "v"),
                               ("l", "M -2 14 L 6 22", eye, 2.4)]
    PARTS[prefix + "/fist"] = [("s", "M -20 0 C -26 14 -20 34 0 36 C 20 36 26 18 20 0 C 10 -8 -10 -8 -20 0 Z", STONE, "v"),
                               ("l", "M -6 14 L 14 14 M -6 24 L 12 24", STONE, 1.4)]
    PARTS[prefix + "/thigh"] = [("s", "M -18 -6 C -20 14 -18 36 -16 50 L 16 50 C 18 36 20 14 18 -6 Z", STONE, "v")]
    PARTS[prefix + "/foot"] = [("s", "M -20 -2 L 22 -2 C 30 2 34 10 32 16 L -22 16 C -24 8 -22 2 -20 -2 Z", STONE_D, "h")]
    if warden:
        PARTS[prefix + "/shroud"] = [
            ("s", "M 6 0 C -6 40 -20 100 -36 150 L -26 142 L -18 156 L -8 144 L 2 158 L 8 144 C 14 100 18 50 22 4 Z",
             fixed("#2a2e3a"), "v"),
            ("l", "M 4 30 C -4 70 -12 110 -20 146", fixed("#2a2e3a"), 1.4),
        ]


golem("golem", EYE_GOLEM)
golem("warden", EYE_WARDEN, warden=True)


def golem_rig(prefix, warden=False):
    rig = [
        ("pelvis", "", [0, -70], 0, 0, False, None),
        ("torso", "pelvis", [0, 0], 4, 10, False, prefix + "/torso"),
        ("head", "torso", [14, -156], 0, 20, False, prefix + "/head"),
        ("back_thigh", "pelvis", [-18, 4], 8, 4, True, prefix + "/thigh"),
        ("back_foot", "back_thigh", [0, 50], -8, 5, True, prefix + "/foot"),
        ("front_thigh", "pelvis", [16, 4], -6, 12, False, prefix + "/thigh"),
        ("front_foot", "front_thigh", [0, 50], 6, 13, False, prefix + "/foot"),
        ("back_upper", "torso", [-36, -132], 10, 1, True, prefix + "/upper"),
        ("back_fore", "back_upper", [0, 56], -20, 2, True, prefix + "/fore"),
        ("back_fist", "back_fore", [0, 54], 0, 3, True, prefix + "/fist"),
        ("front_upper", "torso", [34, -130], -20, 27, False, prefix + "/upper"),
        ("front_fore", "front_upper", [0, 56], -30, 28, False, prefix + "/fore"),
        ("front_fist", "front_fore", [0, 54], 0, 29, False, prefix + "/fist"),
    ]
    if warden:
        rig.insert(1, ("shroud", "pelvis", [-30, -150], 0, 0, False, prefix + "/shroud"))
    return rig


# Burrowkin: a hunched mole-folk miner with a candle on its helmet and a pick.
PARTS["burrowkin/torso"] = [
    ("s", "M -30 -70 C -40 -50 -38 -20 -26 0 L 24 0 C 34 -16 40 -40 34 -62 C 26 -84 -16 -88 -30 -70 Z", MOLE, "v", "fur"),
    ("s", "M -24 -50 C -10 -44 16 -46 30 -54 L 26 -6 L -22 -4 Z", LEATHER, "v"),
    ("s", "M -26 -10 C -8 -6 12 -6 28 -12 L 28 -2 C 12 4 -8 4 -26 0 Z", LEATHER.mix("#000000", 0.3), "h"),
    ("s", "M 4 -11 L 12 -11 L 12 -1 L 4 -1 Z", BRASS, "h", "metal"),
]
PARTS["burrowkin/head"] = [
    ("s", "M -14 -36 C -30 -48 -34 -26 -20 -22 Z", MOLE, "v", "fur"),
    ("s", "M -18 -34 C -26 -40 -28 -30 -21 -27 Z", PINK, "v"),
    ("s", "M -22 -10 C -26 -34 -10 -50 8 -48 C 24 -46 32 -36 34 -24 L 52 -18 C 60 -16 60 -6 54 -4 L 30 0 C 22 8 8 10 -4 8 "
          "C -14 6 -20 0 -22 -10 Z", MOLE, "h", "fur"),
    ("s", "M 30 -2 L 33 6 L 37 -2 Z", BONE, "v"),
    ("e", 56, -11, 5, 4.5, PINK),
    ("dot", 18, -30, 2.6, 2.2, INK),
    ("l", "M 40 -12 L 54 -20 M 40 -8 L 56 -10", MOLE_L, 1.0),
    ("s", "M -22 -34 C -22 -56 18 -62 28 -40 C 12 -44 -6 -42 -22 -34 Z", BRASS, "v", "metal"),
    ("s", "M -24 -36 C -8 -42 14 -44 30 -40 L 30 -36 C 14 -40 -8 -38 -24 -32 Z", BRASS.mix("#000000", 0.3), "h"),
    ("s", "M 2 -56 L 8 -56 L 8 -68 L 2 -68 Z", WAX, "v"),
    ("g", 5, -73, 3, 5, FLAME),
]
PARTS["burrowkin/upper"] = [("s", "M -8 -2 C -9 12 -8 24 -7 32 L 7 32 C 8 24 9 12 8 -2 Z", MOLE, "v", "fur")]
PARTS["burrowkin/fore"] = [("s", "M -7 0 L -8 26 L 8 26 L 7 0 Z", MOLE, "v", "fur")]
PARTS["burrowkin/hand"] = [("s", "M -8 0 C -10 8 -6 14 0 14 C 8 14 10 6 8 0 Z", MOLE_L, "v"),
                           ("l", "M -2 14 L -2 19 M 2 14 L 3 19 M 6 12 L 8 17", BONE, 1.6)]
PARTS["burrowkin/thigh"] = [("s", "M -9 -2 C -10 12 -8 22 -6 30 L 8 30 C 9 22 10 12 9 -2 Z", TROUSERS, "v")]
PARTS["burrowkin/foot"] = [("s", "M -8 -2 L 8 -2 C 14 2 22 6 24 12 L -10 12 C -12 6 -10 2 -8 -2 Z", MOLE_L, "h"),
                           ("l", "M 18 12 L 22 15 M 22 10 L 27 13", BONE, 1.6)]
PARTS["burrowkin/pick"] = [
    ("s", "M -3 -72 L 3 -72 L 3 24 L -3 24 Z", WOOD, "v"),
    ("s", "M -34 -76 C -14 -88 14 -88 34 -76 L 36 -70 C 14 -78 -14 -78 -36 -70 Z", STEEL, "h", "metal"),
]
BURROWKIN_RIG = [
    ("pelvis", "", [0, -46], 0, 0, False, None),
    ("torso", "pelvis", [0, 0], 8, 10, False, "burrowkin/torso"),
    ("head", "torso", [20, -72], 10, 20, False, "burrowkin/head"),
    ("back_thigh", "pelvis", [-12, -2], 12, 4, True, "burrowkin/thigh"),
    ("back_foot", "back_thigh", [0, 30], -12, 5, True, "burrowkin/foot"),
    ("front_thigh", "pelvis", [8, -2], -10, 12, False, "burrowkin/thigh"),
    ("front_foot", "front_thigh", [0, 30], 10, 13, False, "burrowkin/foot"),
    ("back_upper", "torso", [-14, -58], 10, 1, True, "burrowkin/upper"),
    ("back_fore", "back_upper", [0, 32], -60, 2, True, "burrowkin/fore"),
    ("back_hand", "back_fore", [0, 26], 0, 3, True, "burrowkin/hand"),
    ("front_upper", "torso", [16, -56], -40, 27, False, "burrowkin/upper"),
    ("front_fore", "front_upper", [0, 32], -60, 28, False, "burrowkin/fore"),
    ("front_hand", "front_fore", [0, 26], 0, 30, False, "burrowkin/hand"),
    ("weapon", "front_hand", [0, 7], 112, 29, False, "burrowkin/pick"),
]

# Scarecrow (the Blighted Hollowman): a sack head with sickly glowing eyes, straw spilling from a ragged coat.
PARTS["scarecrow/torso"] = [
    ("s", "M -24 -100 C -30 -80 -30 -50 -26 -20 L -30 10 L -22 4 L -16 14 L -8 4 L 0 16 L 8 4 L 16 14 L 22 2 L 28 10 "
          "C 30 -30 30 -70 24 -100 C 10 -106 -10 -106 -24 -100 Z", COAT, "v"),
    ("s", "M -14 -70 L 0 -70 L 0 -56 L -14 -56 Z", BURLAP, "v"),
    ("l", "M -14 -70 L -10 -66 M -4 -70 L 0 -66 M -14 -60 L -10 -56", INK, 1.0),
    ("s", "M -26 -16 C -10 -12 10 -12 28 -18 L 28 -12 C 10 -6 -10 -6 -26 -10 Z", STRAW, "h"),
    ("s", "M -20 -102 L -14 -114 L -8 -104 L -2 -116 L 4 -104 L 10 -114 L 16 -102 Z", STRAW, "v"),
]
PARTS["scarecrow/head"] = [
    ("s", "M -20 -14 C -26 -40 -14 -58 4 -58 C 22 -58 30 -42 26 -18 C 24 -6 14 0 2 0 C -10 0 -18 -6 -20 -14 Z", BURLAP, "v"),
    ("l", "M -6 -16 L -2 -12 L 2 -16 L 6 -12 L 10 -16 L 14 -12 L 18 -16", INK, 1.4),
    ("g", 14, -34, 3.4, 3, EYE_BLIGHT), ("g", 0, -34, 2.6, 2.6, EYE_BLIGHT),
    ("s", "M -20 -50 C -18 -70 14 -76 22 -50 Z", HAT, "v"),
    ("s", "M -38 -48 C -16 -56 24 -56 42 -46 C 24 -40 -16 -40 -38 -48 Z", HAT, "h"),
    ("s", "M -4 -2 L 2 10 L 8 -2 Z", STRAW, "v"),
]
PARTS["scarecrow/upper"] = [("s", "M -9 -2 L -8 52 L 8 52 L 9 -2 Z", COAT, "v")]
PARTS["scarecrow/fore"] = [("s", "M -3 0 L -3 48 L 3 48 L 3 0 Z", WOOD, "v"),
                           ("s", "M -9 -2 L 9 -2 L 8 12 L -8 12 Z", COAT_D, "v")]
PARTS["scarecrow/hand"] = [("s", "M -8 0 L -12 18 L -4 10 L 0 20 L 4 10 L 10 18 L 8 0 Z", STRAW, "v")]
PARTS["scarecrow/thigh"] = [("s", "M -8 -4 L -7 66 L 7 66 L 8 -4 Z", COAT_D, "v")]
PARTS["scarecrow/shin"] = [("s", "M -3 0 L -3 66 L 3 66 L 3 0 Z", WOOD, "v"),
                           ("s", "M -8 -2 L -10 12 L -4 6 L 0 14 L 4 6 L 10 12 L 8 -2 Z", STRAW, "v")]
PARTS["scarecrow/foot"] = [("s", "M -7 -2 L 6 -2 L 16 8 L -9 8 Z", LEATHER, "h")]
PARTS["scarecrow/scythe"] = [
    ("s", "M -3 -120 L 3 -120 L 3 50 L -3 50 Z", WOOD, "v"),
    ("s", "M 0 -116 C 22 -130 50 -122 66 -100 C 46 -110 22 -112 2 -104 Z", RUST, "h", "metal"),
]
SCARECROW_RIG = [
    ("pelvis", "", [0, -140], 0, 0, False, None),
    ("torso", "pelvis", [0, 0], 4, 10, False, "scarecrow/torso"),
    ("head", "torso", [2, -100], 10, 20, False, "scarecrow/head"),
    ("back_thigh", "pelvis", [-8, -2], 10, 4, True, "scarecrow/thigh"),
    ("back_shin", "back_thigh", [0, 66], 4, 5, True, "scarecrow/shin"),
    ("back_foot", "back_shin", [0, 66], -14, 6, True, "scarecrow/foot"),
    ("front_thigh", "pelvis", [6, -2], -10, 12, False, "scarecrow/thigh"),
    ("front_shin", "front_thigh", [0, 66], 8, 13, False, "scarecrow/shin"),
    ("front_foot", "front_shin", [0, 66], 2, 14, False, "scarecrow/foot"),
    ("back_upper", "torso", [-14, -92], -60, 1, True, "scarecrow/upper"),
    ("back_fore", "back_upper", [0, 52], -30, 2, True, "scarecrow/fore"),
    ("back_hand", "back_fore", [0, 48], 0, 3, True, "scarecrow/hand"),
    ("front_upper", "torso", [12, -90], -50, 27, False, "scarecrow/upper"),
    ("front_fore", "front_upper", [0, 52], -40, 28, False, "scarecrow/fore"),
    ("front_hand", "front_fore", [0, 48], 0, 30, False, "scarecrow/hand"),
    ("weapon", "front_hand", [0, 8], 92, 29, False, "scarecrow/scythe"),
]

# Which joint swings in an attack (wind-up and strike angles, added to the rest pose), and which sways when hit.
CREATURE_RIGS = {
    "wolf": {"joints": canine_rig("wolf"), "attack": ["head", -18, 22], "hit": "body", "idle": "body"},
    "jackal": {"joints": canine_rig("jackal"), "attack": ["head", -18, 22], "hit": "body", "idle": "body"},
    "bear": {"joints": BEAR_RIG, "attack": ["head", -20, 24], "hit": "body", "idle": "body"},
    "golem": {"joints": golem_rig("golem"), "attack": ["front_upper", -110, 20], "hit": "torso", "idle": "torso"},
    "warden": {"joints": golem_rig("warden", True), "attack": ["front_upper", -110, 20], "hit": "torso", "idle": "torso"},
    "burrowkin": {"joints": BURROWKIN_RIG, "attack": ["front_upper", -100, 40], "hit": "torso", "idle": "torso"},
    "scarecrow": {"joints": SCARECROW_RIG, "attack": ["front_upper", -90, 40], "hit": "torso", "idle": "torso"},
}


# --------------------------------------------------------------------------- output

def joints_json(joints):
    out = []
    for j in joints:
        e = {"name": j[0], "parent": j[1], "at": j[2], "rot": j[3], "z": j[4], "back": j[5]}
        if len(j) > 6 and j[6]:
            e["part"] = j[6]
        out.append(e)
    return out


def generate():
    parts = {}
    for name, shapes in PARTS.items():
        text, origin = render(shapes, seed=zlib.crc32(name.encode()) % 1000)
        path = os.path.join(SRC, name + ".svg")
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(text)
        parts[name] = {"origin": origin}
    open(os.path.join(SRC, "..", ".gdignore"), "w").close()
    rigs = {"humanoid": {"joints": joints_json(HUMANOID_JOINTS), "attack": ["front_upper", -110, 30], "hit": "torso", "idle": "torso"}}
    for k, r in CREATURE_RIGS.items():
        rigs[k] = dict(r, joints=joints_json(r["joints"]))
    meta = {"rigs": rigs, "palette": PALETTE, "parts": parts}
    with open(os.path.join(SRC, "rigs.json"), "w") as f:
        json.dump(meta, f, indent=1)
    return meta


def bundle(meta=None):
    """Packs art/figures (as edited) into assets/art/figures.json for the game."""
    if meta is None:
        meta = json.load(open(os.path.join(SRC, "rigs.json")))
    for name in meta["parts"]:
        with open(os.path.join(SRC, name + ".svg")) as f:
            svg = f.read()
        m = re.search(r'viewBox="(-?\d+) (-?\d+) (\d+) (\d+)"', svg)
        meta["parts"][name] = {"origin": [int(m.group(1)), int(m.group(2))], "size": [int(m.group(3)), int(m.group(4))], "svg": svg}
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump(meta, f, separators=(",", ":"))
    print("wrote %s: %d parts, %d rigs, %d palette colours" % (os.path.relpath(OUT), len(meta["parts"]), len(meta["rigs"]),
                                                               len(meta["palette"])))


if __name__ == "__main__":
    if "--bundle" in sys.argv:
        bundle()
    else:
        bundle(generate())
