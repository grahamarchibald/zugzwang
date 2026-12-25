#!/usr/bin/env python3
"""Writes the game's battle figures in the chosen art style (W · Bilderbogen, a hand-coloured woodcut; see docs/ART.md):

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
# W · Bilderbogen (hand-coloured woodcut): warm paper light, plum-brown shade, brown-black ink.
HI, SH, RIM, OL = "#fff2cc", "#24162a", "#a9c8ff", "#0a0810"
INK_LINE = "#24160e"
OUTLINE_W = 2.1

# --------------------------------------------------------------------------- colours with recipes


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def lum(h):
    r, g, b = rgb(h)
    return 0.3 * r + 0.55 * g + 0.15 * b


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


def scaled(shapes, k):
    out = []
    for sh in shapes:
        if sh[0] in ("e", "g", "dot"):
            out.append((sh[0], sh[1] * k, sh[2] * k, sh[3] * k, sh[4] * k) + tuple(sh[5:]))
        else:
            out.append((sh[0], xform(sh[1], k, k)) + tuple(sh[2:]))
    return out


def ellipse(cx, cy, rx, ry):
    k = 0.5523
    return ("M %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g Z" % (
        cx + rx, cy,
        cx + rx, cy + ry * k, cx + rx * k, cy + ry, cx, cy + ry,
        cx - rx * k, cy + ry, cx - rx, cy + ry * k, cx - rx, cy,
        cx - rx, cy - ry * k, cx - rx * k, cy - ry, cx, cy - ry,
        cx + rx * k, cy - ry, cx + rx, cy - ry * k, cx + rx, cy))


# Motifs strewn on cloth and charged on shields: unit size, centred on (0, 0).
MOTIFS = {
    "star": "M 0 -1 L 0.26 -0.26 L 1 0 L 0.26 0.26 L 0 1 L -0.26 0.26 L -1 0 L -0.26 -0.26 Z",
    "cross": "M -0.28 -1 L 0.28 -1 L 0.12 -0.12 L 1 -0.28 L 1 0.28 L 0.12 0.12 L 0.28 1 L -0.28 1 L -0.12 0.12 L -1 0.28 "
             "L -1 -0.28 L -0.12 -0.12 Z",
    "lozenge": "M 0 -1 L 0.62 0 L 0 1 L -0.62 0 Z",
    "trefoil": ellipse(0, -0.48, 0.42, 0.42) + " " + ellipse(-0.44, 0.26, 0.42, 0.42) + " " + ellipse(0.44, 0.26, 0.42, 0.42),
    "dot": ellipse(0, 0, 0.5, 0.5),
    "lily": "M 0 -1 C 0.3 -0.6 0.3 -0.2 0.08 0.12 L -0.08 0.12 C -0.3 -0.2 -0.3 -0.6 0 -1 Z "
            "M 0.1 0.08 C 0.45 -0.42 1 -0.24 0.8 0.32 C 0.62 0.1 0.4 0.14 0.16 0.3 Z "
            "M -0.1 0.08 C -0.45 -0.42 -1 -0.24 -0.8 0.32 C -0.62 0.1 -0.4 0.14 -0.16 0.3 Z "
            "M -0.42 0.24 L 0.42 0.24 L 0.42 0.42 L -0.42 0.42 Z M -0.14 0.42 L 0.14 0.42 L 0 0.95 Z",
}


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

    def shape(self, d, m, axis="v", kind="cloth", outline=True, grain=True):
        """Filled shape in the woodcut treatment (W · Bilderbogen): flat colour, a pale edge on the lit side, a darker
        strip that follows the far contour, ink hatching in it, a little print grain, and an ink outline."""
        x0, y0, x1, y1 = bounds(d)
        w, h = x1 - x0, y1 - y0
        self.grow((x0, y0, x1, y1), OUTLINE_W + 1)
        span = w if axis == "v" else h
        dx, dy = (1, 0) if axis == "v" else (0, 1)
        metal = kind == "metal"
        s_frac, l_frac = {"metal": (0.4, 0.2), "fur": (0.34, 0.1)}.get(kind, (0.32, 0.13))
        sh = max(1.2, min(span * s_frac, 18))
        lt = max(0.8, min(span * l_frac, 7))
        shade = m.mix(SH, 0.5 if metal else 0.38)
        light = m.mix(HI, 0.62 if metal else 0.3)
        cid = self.clip(d)
        inner = xform(d, 1, 1, lt * dx, lt * dy)
        cid2 = self.clip(inner)
        out = ['<g clip-path="url(#%s)">' % cid, '<path d="%s" fill="%s"/>' % (d, light.hex),
               '<g clip-path="url(#%s)">' % cid2, '<path d="%s" fill="%s"/>' % (d, shade.hex)]
        out.append(self._hatch(x0, y0, x1, y1, 2.6 if metal else 3.2, axis))
        out.append('<path d="%s" fill="%s"/>' % (xform(d, 1, 1, -sh * dx, -sh * dy), m.hex))
        if metal:
            # a bright glint just inside the lit edge
            out.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="0.8"/>'
                       % (xform(d, 1, 1, -sh * 0.35 * dx, -sh * 0.35 * dy), m.mix(HI, 0.85).hex, 1.1))
        out.append("</g>")
        if grain and not metal and w * h > 160:
            out.append(self._grain(x0, y0, x1, y1, m))
        if kind == "fur":
            out.append(self._fur(x0, y0, x1, y1))
        out.append("</g>")
        if outline:
            out.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>'
                       % (d, INK_LINE, OUTLINE_W if min(w, h) > 9 else OUTLINE_W * 0.75))
        self.body.append("".join(out))

    def _hatch(self, x0, y0, x1, y1, gap, axis):
        """Parallel ink strokes over the box (the clip keeps them to the shadow strip)."""
        strokes = []
        if axis == "v":     # strokes leaning forward, stepped along x
            x = x0 - (y1 - y0) * 0.35
            while x < x1:
                strokes.append("M %.1f %.1f L %.1f %.1f" % (x, y1, x + (y1 - y0) * 0.35, y0))
                x += gap
        else:               # near-horizontal strokes, stepped along y
            y = y0 - (x1 - x0) * 0.2
            while y < y1:
                strokes.append("M %.1f %.1f L %.1f %.1f" % (x0, y, x1, y + (x1 - x0) * 0.2))
                y += gap
        return ('<path d="%s" fill="none" stroke="%s" stroke-width="0.8" stroke-opacity="0.55"/>'
                % (" ".join(strokes), INK_LINE))

    def _grain(self, x0, y0, x1, y1, m):
        """Print grain: a scatter of tiny pale and dark flecks."""
        n = int((x1 - x0) * (y1 - y0) / 55)
        pale, dark = [], []
        for i in range(n):
            x, y = self.rng.uniform(x0, x1), self.rng.uniform(y0, y1)
            (pale if i % 2 else dark).append("M %.1f %.1f L %.1f %.1f" % (x, y, x + 0.6, y + 0.3))
        return ('<path d="%s" stroke="%s" stroke-width="1.0" stroke-opacity="0.35" stroke-linecap="round"/>'
                '<path d="%s" stroke="%s" stroke-width="0.9" stroke-opacity="0.22" stroke-linecap="round"/>'
                % (" ".join(pale), m.mix(HI, 0.55).hex, " ".join(dark), INK_LINE))

    def _fur(self, x0, y0, x1, y1):
        strokes = []
        for _ in range(int((x1 - x0) * (y1 - y0) / 90) + 6):
            x, y = self.rng.uniform(x0, x1), self.rng.uniform(y0, y1)
            ln = self.rng.uniform(4, 8)
            strokes.append("M %.1f %.1f Q %.1f %.1f %.1f %.1f" % (x, y, x - ln * 0.5, y + ln * 0.15, x - ln, y + ln * 0.55))
        return ('<path d="%s" stroke="%s" stroke-width="0.9" stroke-opacity="0.5" fill="none" stroke-linecap="round"/>'
                % (" ".join(strokes), INK_LINE))

    def line(self, d, m, width, alpha=1.0):
        """A drawn line: in ink when it marks a seam or a fold, in its own colour over an ink edge when it is
        decoration (gold lacing, rope, a bowstring)."""
        self.grow(bounds(d), width + 1.5)
        deco = m.slot is None and lum(m.hex) > 0.38
        if deco:
            self.body.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g" stroke-linecap="round" '
                             'stroke-linejoin="round"/>' % (d, INK_LINE, width + 1.4, alpha))
            col = m.hex
        else:
            col = INK_LINE
            width = min(width, 1.8)
        self.body.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g" stroke-linecap="round" '
                         'stroke-linejoin="round"/>' % (d, col, width, alpha))

    def pattern(self, d, motif, m, gap, size, rot=0.0):
        """Motifs (stars, crosses, lozenges, trefoils) strewn over a shape in a half-drop grid, as on woven cloth."""
        x0, y0, x1, y1 = bounds(d)
        cid = self.clip(d)
        paths = []
        row = 0
        y = y0 + gap * 0.5
        while y < y1 + gap:
            x = x0 + (gap * 0.5 if row % 2 else 0)
            while x < x1 + gap:
                paths.append(xform(MOTIFS[motif], size, size, x, y))
                x += gap
            y += gap * 0.85
            row += 1
        self.body.append('<g clip-path="url(#%s)"><path d="%s" fill="%s" stroke="%s" stroke-width="0.5" stroke-opacity="0.7"/></g>'
                         % (cid, " ".join(paths), m.hex, INK_LINE))

    def mail(self, d):
        """Ring mail: rows of small ink arcs over the shape."""
        x0, y0, x1, y1 = bounds(d)
        cid = self.clip(d)
        arcs, row, y = [], 0, y0
        while y < y1 + 3:
            x = x0 + (1.6 if row % 2 else 0)
            while x < x1 + 3:
                arcs.append("M %.1f %.1f Q %.1f %.1f %.1f %.1f" % (x - 1.5, y, x, y + 2.4, x + 1.5, y))
                x += 3.2
            y += 2.6
            row += 1
        self.body.append('<g clip-path="url(#%s)"><path d="%s" fill="none" stroke="%s" stroke-width="0.75" stroke-opacity="0.75"/></g>'
                         % (cid, " ".join(arcs), INK_LINE))

    def lines(self, d, gap, axis="v", alpha=0.55, width=0.9):
        """Quilting, planks, wrappings: parallel ink lines across a shape (axis "v" = upright lines, "h" = across,
        "d" = slanting)."""
        x0, y0, x1, y1 = bounds(d)
        cid = self.clip(d)
        ls = []
        if axis == "v":
            x = x0 + gap * 0.5
            while x < x1:
                ls.append("M %.1f %.1f L %.1f %.1f" % (x, y0, x, y1))
                x += gap
        elif axis == "h":
            y = y0 + gap * 0.5
            while y < y1:
                ls.append("M %.1f %.1f L %.1f %.1f" % (x0, y, x1, y))
                y += gap
        else:
            y = y0 - (x1 - x0)
            while y < y1:
                ls.append("M %.1f %.1f L %.1f %.1f" % (x0, y + (x1 - x0) * 0.6, x1, y))
                y += gap
        self.body.append('<g clip-path="url(#%s)"><path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g"/></g>'
                         % (cid, " ".join(ls), INK_LINE, width, alpha))

    def stitch(self, d, m, width=1.4):
        """Embroidery along a line: a dashed gold (or other) stitch with an ink edge."""
        self.grow(bounds(d), width + 1)
        self.body.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-dasharray="2.2 1.6" stroke-linecap="round"/>'
                         % (d, m.hex, width))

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
        elif k == "pat":       # ("pat", path, motif, mat, gap, size)
            s.pattern(*sh[1:])
        elif k == "mail":      # ("mail", path)
            s.mail(sh[1])
        elif k == "ql":        # ("ql", path, gap, axis[, alpha])
            s.lines(*sh[1:])
        elif k == "lc":        # ("lc", path, mat, width): a line in its own colour, no ink (embroidery thread, lips)
            s.grow(bounds(sh[1]), sh[3])
            s.body.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linecap="round" stroke-linejoin="round"/>'
                          % (sh[1], sh[2].hex, sh[3]))
        elif k == "st":        # ("st", path, mat, width)
            s.stitch(*sh[1:])
        elif k == "sp":        # ("sp", path, mat, axis, kind): a shape without print grain (faces, small parts)
            s.shape(sh[1], sh[2], sh[3], sh[4] if len(sh) > 4 else "cloth", grain=False)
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
TORSO_SLIM = ("M -20 -98 C -27 -84 -27 -56 -23 -34 C -21 -20 -19 -8 -18 0 L 19 0 C 21 -8 25 -20 28 -36 C 32 -60 30 -86 23 -98 "
              "C 10 -104 -8 -104 -20 -98 Z")
TORSO_ROBE = ("M -20 -98 C -26 -84 -26 -56 -23 -34 C -21 -20 -20 -8 -19 0 L 20 0 C 21 -8 23 -20 25 -36 C 29 -60 28 -86 22 -98 "
              "C 10 -104 -8 -104 -20 -98 Z")
BELT = "M -20 -8 C -4 -5 10 -5 21 -9 L 21 2 C 10 6 -4 6 -20 3 Z"
BUCKLE = "M 6 -8 L 14 -8 L 14 4 L 6 4 Z"
COLLAR = "M -15 -104 C -6 -110 8 -110 17 -104 L 19 -95 C 7 -99 -7 -99 -17 -95 Z"
HAND = "M -8 0 C -10 8 -9 16 -3 18 C 5 20 11 15 10 8 C 9 2 5 -1 0 -1 C -4 -1 -6 -1 -8 0 Z"
POUCH = "M 22 -4 L 32 -4 C 33 4 32 10 27 12 C 22 10 21 4 22 -4 Z"

PARTS = {}

# Gear tiers: <joint>_<armor> is the plain (tier 0) part; <joint>_<armor>_t1 and _t2 are the trimmed and the ornate ones
# (item level 4+ or rare; level 8+ or epic). The game uses the highest tier drawn up to the gear's own, and a missing
# tier-0 part means the joint shows nothing at that tier (no shoulder plate on a plain mail shirt).


def quad(l0, r0, l1, r1, y0, y1, bulge=0.0, top=0.0):
    """A tapering panel (a sleeve, a skirt): its top edge from l0 to r0 at y0 (bowed down by `top`), its sides down
    to l1 and r1 at y1, its bottom edge bowed down by `bulge`."""
    w0, w1 = r0 - l0, r1 - l1
    return ("M %g %g C %g %g %g %g %g %g L %g %g C %g %g %g %g %g %g Z" % (
        l0, y0, l0 + w0 / 3, y0 + top, l0 + 2 * w0 / 3, y0 + top, r0, y0,
        r1, y1, r1 - w1 / 3, y1 + bulge, l1 + w1 / 3, y1 + bulge, l1, y1))


class Panel:
    """A tapering panel and the bands across it that follow its sides and its bowed hem (hems, cuffs, borders)."""

    def __init__(self, l0, r0, l1, r1, y0, y1, bulge=0.0):
        self.l0, self.r0, self.l1, self.r1, self.y0, self.y1, self.bulge = l0, r0, l1, r1, y0, y1, bulge

    def at(self, y):
        t = (y - self.y0) / (self.y1 - self.y0)
        return self.l0 + (self.l1 - self.l0) * t, self.r0 + (self.r1 - self.r0) * t

    def bow(self, y):
        return self.bulge * (y - self.y0) / (self.y1 - self.y0)

    def path(self):
        return quad(self.l0, self.r0, self.l1, self.r1, self.y0, self.y1, self.bulge)

    def band(self, ya, yb):
        la, ra = self.at(ya)
        lb, rb = self.at(yb)
        return quad(la, ra, lb, rb, ya, yb, self.bow(yb), self.bow(ya))

    def line(self, y):
        l, r = self.at(y)
        b = self.bow(y)
        return "M %g %g C %g %g %g %g %g %g" % (l, y, l + (r - l) / 3, y + b, l + 2 * (r - l) / 3, y + b, r, y)

    def zigzag(self, ya, yb, step=4.0):
        ym, amp = (ya + yb) / 2, (yb - ya) * 0.3
        l, r = self.at(ym)
        b = self.bow(ym)
        n = max(2, int((r - l) / step))
        pts = []
        for i in range(n + 1):
            u = i / n
            pts.append("%.1f %.1f" % (l + (r - l) * u, ym + 3 * b * u * (1 - u) + (amp if i % 2 else -amp)))
        return "M " + " L ".join(pts)


def embroidered(pn, ya, yb, ground, thread):
    """An embroidered border across a panel: a band of `ground` with a zigzag of `thread` in it."""
    return [("s", pn.band(ya, yb), ground, "h", "metal" if ground is GOLD else "cloth"), ("lc", pn.zigzag(ya, yb), thread, 1.1)]


def studs(points, r=1.5):
    return [("e", x, y, r, r, BRASS, "metal") for x, y in points]


TROUSERS_Q = TROUSERS.mix("#000000", 0.0)
SURCOAT = fixed("#e9dfc4")
WRAP = fixed("#a49474")
SHIRT = slot("body", "#cdbf9e")
BRITCHES = fixed("#6e4c30")
BOOT_HIDE = fixed("#4a3122")
ROPE = fixed("#a08a5c")
LINING = fixed("#2a2230")

# ---------------------------------------------------------------- homespun: the starting linen shirt, britches, leg wraps
PARTS["humanoid/torso_homespun"] = [
    ("s", "M -21 -98 C -28 -84 -28 -56 -24 -34 C -22 -20 -21 -8 -20 0 L 21 0 C 22 -8 25 -20 28 -36 C 32 -60 30 -86 23 -98 "
          "C 10 -104 -8 -104 -21 -98 Z", SHIRT, "v"),
    ("sp", "M 8 -102 L 20 -100 L 13 -80 Z", SKIN, "v"),
    ("l", "M 10 -98 L 17 -96 M 11 -92 L 16 -90 M 12 -86 L 15 -85", ROPE, 1.1),
    ("l", "M -6 -90 C -8 -70 -6 -50 -4 -30", SHIRT, 1.2),
    ("l", "M 8 -72 C 12 -60 13 -50 11 -38", SHIRT, 1.0),
    ("s", "M -19 -64 L -7 -62 L -8 -48 L -20 -50 Z", SHIRT.mix("#5a4a30", 0.22), "v"),
    ("st", "M -19 -64 L -7 -62 L -8 -48 L -20 -50 Z", fixed("#5a4a36"), 0.9),
    ("s", "M -21 -8 C -4 -5 10 -5 22 -9 L 22 -3 C 10 1 -4 1 -21 -2 Z", ROPE, "h"),
    ("ql", "M -21 -8 C -4 -5 10 -5 22 -9 L 22 -3 C 10 1 -4 1 -21 -2 Z", 2.4, "d", 0.6),
    ("l", "M 16 -5 C 18 2 17 10 15 16 M 18 -5 C 21 2 21 8 20 14", ROPE, 1.6),
]
PARTS["humanoid/tabard_homespun"] = [
    ("s", "M -19 0 L 21 0 C 22 6 23 11 22 16 C 14 19 8 17 2 14 C -4 17 -12 18 -19 15 C -20 10 -20 5 -19 0 Z",
     SHIRT.mix("#000000", 0.1), "v"),
]
PARTS["humanoid/thigh_homespun"] = [("s", THIGH, BRITCHES, "v"), ("l", "M 6 4 C 8 24 7 44 5 60", BRITCHES, 1.1)]
WRAPS = "M -10 6 C -10 24 -8 44 -7 58 L 7 58 C 8 44 11 24 10 6 Z"
PARTS["humanoid/shin_homespun"] = [
    ("s", SHIN, BRITCHES, "v"),
    ("s", WRAPS, WRAP, "v"), ("ql", WRAPS, 4.2, "d", 0.7),
    ("l", "M -10 8 C -4 10 4 10 10 7", ROPE, 1.2),
]
PARTS["humanoid/boot_homespun"] = [("s", "M -9 -4 L 8 -4 C 14 0 23 4 28 10 C 30 14 29 18 26 18 L -10 18 C -12 12 -11 2 -9 -4 Z",
                                    BOOT_HIDE, "h"), ("s", SOLE, INK, "h"), ("l", "M -6 0 C 0 2 6 2 10 0", BOOT_HIDE, 1.0)]
PARTS["humanoid/upper_homespun"] = [("s", "M -11 -2 C -13 18 -12 36 -10 50 L 10 50 C 12 36 13 18 11 -2 C 4 -6 -4 -6 -11 -2 Z",
                                     SHIRT, "v"), ("l", "M -2 8 C 0 22 0 34 -2 44", SHIRT, 1.0)]
PARTS["humanoid/fore_homespun"] = [("sp", "M -7 0 C -7 16 -7 30 -8 46 L 8 46 C 7 30 7 16 7 0 Z", SKIN, "v"),
                                   ("s", "M -10 -2 C -10 4 -9 8 -9 12 L 9 12 C 9 8 10 4 10 -2 Z", SHIRT, "h"),
                                   ("l", "M -9 6 L 9 6", SHIRT, 0.9)]
PARTS["humanoid/hand_homespun"] = [("sp", HAND, SKIN, "v"), ("l", "M -4 7 L 8 7 M -4 11 L 7 12", SKIN, 0.9)]

# ---------------------------------------------------------------- the adventurer's cloak (homespun underneath)
# Its own recolour slot (0.36): the back slot's cloak colour ("cape_color"), not the class trim.
CLOAK = slot("cape", "#5e3b2c")
CLOAK_DARK = CLOAK.mix("#000000", 0.35)
CLOAK_LIGHT = CLOAK.mix("#ffffff", 0.18)
for _j in ["torso", "tabard", "thigh", "shin", "boot", "upper", "fore", "hand"]:
    PARTS["humanoid/%s_cloak" % _j] = PARTS["humanoid/%s_homespun" % _j]
# Drapes close to the back (0.36: it used to flare 50 units out like a sail): shoulder line at the top, a gentle
# flare to mid-shin, the front edge hidden behind the body.
CLOAK_PATH = ("M 2 -4 C -12 28 -18 100 -36 186 C -24 196 0 198 18 194 C 24 192 28 190 30 186 C 30 130 28 60 26 2 "
              "C 22 -8 10 -8 2 -4 Z")
PARTS["humanoid/cape_cloak"] = [
    ("s", CLOAK_PATH, CLOAK_DARK, "v"),
    ("l", "M 4 26 C -6 80 -14 130 -24 190", CLOAK_DARK, 1.4),
    ("l", "M 14 30 C 12 90 10 150 8 194", CLOAK_DARK, 1.2),
    ("s", "M -16 120 L -2 122 L -4 142 L -18 140 Z", CLOAK_LIGHT, "h"),
    ("st", "M -16 125 L -2 127", ROPE, 1.1),
    ("s", "M 4 -2 C 0 -10 2 -20 10 -22 C 18 -23 24 -16 23 -8 C 22 -1 14 3 4 -2 Z", CLOAK, "v"),
]
PARTS["humanoid/cape_cloak_t2"] = [
    ("s", CLOAK_PATH, CLOAK_DARK, "v"),
    ("l", "M 4 26 C -6 80 -14 130 -24 190", CLOAK_DARK, 1.4),
    ("l", "M 14 30 C 12 90 10 150 8 194", CLOAK_DARK, 1.2),
    ("l", "M -36 186 C -24 196 0 198 18 194 C 24 192 28 190 30 186", GOLD, 3.2),
    ("lc", "M -34 184 C -23 193 0 195 18 191 C 23 189 27 188 29 184", TRIM, 0.9),
    ("pat", CLOAK_PATH, "cross", GOLD, 22, 2.6),
    ("s", "M 4 -2 C 0 -10 2 -20 10 -22 C 18 -23 24 -16 23 -8 C 22 -1 14 3 4 -2 Z", CLOAK, "v"),
    ("st", "M 6 -4 C 3 -11 4 -18 10 -20 C 17 -21 21 -15 21 -8", GOLD, 1.1),
]
# The collar in front of the throat with its brooch: shows the cloak is pinned on, not hanging in the air.
PARTS["humanoid/collar_cloak"] = [
    ("s", "M -13 -4 C -8 -9 4 -9 12 -4 C 13 0 12 4 10 6 C 2 2 -6 2 -12 4 C -14 2 -14 -1 -13 -4 Z", CLOAK, "v"),
    ("l", "M -11 2 C -4 -1 4 -1 10 3", CLOAK_DARK, 1.0),
    ("e", 9, 2, 3.6, 3.6, ROPE, "metal"),
]
PARTS["humanoid/collar_cloak_t2"] = PARTS["humanoid/collar_cloak"][:2] + [("e", 9, 2, 4.2, 4.2, GOLD, "metal"),
                                                                          ("e", 9, 2, 1.7, 1.7, TRIM)]
PARTS["humanoid/pauldron_cloak"] = [
    ("s", "M -17 0 C -18 -10 -8 -16 4 -16 C 16 -16 22 -10 21 0 C 19 8 10 11 0 10 C -9 9 -16 6 -17 0 Z", CLOAK, "v"),
    ("l", "M -12 4 C -4 8 8 8 18 2", CLOAK_DARK, 1.2),
    ("e", 13, 6, 3.2, 3.2, ROPE),
]
PARTS["humanoid/pauldron_cloak_t2"] = [
    ("s", "M -17 0 C -18 -10 -8 -16 4 -16 C 16 -16 22 -10 21 0 C 19 8 10 11 0 10 C -9 9 -16 6 -17 0 Z", CLOAK, "v"),
    ("st", "M -14 3 C -6 9 8 9 18 2", GOLD, 1.1),
    ("e", 13, 6, 4, 4, GOLD, "metal"), ("e", 13, 6, 1.6, 1.6, TRIM),
]

# ---------------------------------------------------------------- leather: gambeson (t0), studded jerkin (t1), long coat (t2)
GAMB_SKIRT = Panel(-18, 20, -22, 25, 0, 40, 3)
PARTS["humanoid/torso_leather"] = [
    ("s", TORSO_SLIM, LEATHER_BODY, "v"), ("ql", TORSO_SLIM, 6.5, "v", 0.45),
    ("ql", TORSO_SLIM, 16, "h", 0.3),
    ("s", "M -14 -104 C -6 -110 8 -110 16 -104 L 18 -94 C 6 -98 -6 -98 -16 -94 Z", LEATHER_BODY.mix("#000000", 0.15), "h"),
    ("s", BELT, LEATHER, "h"), ("s", BUCKLE, BRASS, "h", "metal"),
]
PARTS["humanoid/tabard_leather"] = [("s", GAMB_SKIRT.path(), LEATHER_BODY, "v"), ("ql", GAMB_SKIRT.path(), 6.5, "v", 0.45),
                                    ("l", GAMB_SKIRT.line(30), LEATHER_BODY, 0.9)]
PARTS["humanoid/upper_leather"] = [("s", "M -10 -2 C -11 18 -10 36 -9 50 L 9 50 C 10 36 11 18 10 -2 C 4 -6 -4 -6 -10 -2 Z",
                                    LEATHER_BODY, "v"),
                                   ("ql", "M -10 -2 C -11 18 -10 36 -9 50 L 9 50 C 10 36 11 18 10 -2 C 4 -6 -4 -6 -10 -2 Z", 6, "h", 0.45)]
PARTS["humanoid/fore_leather"] = [("sp", "M -7 0 C -7 16 -7 30 -8 46 L 8 46 C 7 30 7 16 7 0 Z", SKIN, "v"),
                                  ("s", "M -9 -2 L 9 -2 L 9 34 L -9 34 Z", LEATHER_BODY, "v"),
                                  ("ql", "M -9 -2 L 9 -2 L 9 34 L -9 34 Z", 6, "h", 0.45),
                                  ("s", "M -10 30 L 10 30 L 10 37 L -10 37 Z", LEATHER, "h")]
PARTS["humanoid/hand_leather"] = [("sp", HAND, SKIN, "v"), ("l", "M -4 7 L 8 7 M -4 11 L 7 12", SKIN, 0.9)]
PARTS["humanoid/thigh_leather"] = [("s", THIGH, TROUSERS, "v"), ("l", "M 6 4 C 8 24 7 44 5 60", TROUSERS, 1.0)]
TALL_BOOT = "M -10 8 C -10 26 -8 44 -7 60 L 7 60 C 8 44 11 26 10 8 Z"
PARTS["humanoid/shin_leather"] = [("s", SHIN, TROUSERS, "v"), ("s", TALL_BOOT, LEATHER, "v"),
                                  ("s", "M -12 4 L 12 4 L 12 13 L -12 13 Z", LEATHER.mix("#ffffff", 0.12), "h")]
PARTS["humanoid/boot_leather"] = [("s", "M -9 -4 L 8 -4 C 14 0 24 4 30 10 C 32 14 31 18 28 18 L -10 18 C -12 12 -11 2 -9 -4 Z",
                                   LEATHER, "h"), ("s", SOLE, INK, "h")]
PARTS["humanoid/pauldron_leather"] = [
    ("s", "M -13 -4 C -13 -15 -2 -19 8 -17 C 17 -15 19 -6 17 4 C 10 9 -6 9 -13 4 Z", LEATHER_BODY, "v"),
    ("ql", "M -13 -4 C -13 -15 -2 -19 8 -17 C 17 -15 19 -6 17 4 C 10 9 -6 9 -13 4 Z", 5, "v", 0.45),
]

JERKIN_TABS = [quad(-18, -6, -20, -7, 0, 44, 2), quad(-5, 7, -6, 8, 0, 46, 2), quad(8, 20, 9, 24, 0, 44, 2)]
PARTS["humanoid/torso_leather_t1"] = [
    ("s", TORSO_SLIM, LEATHER_BODY, "v"),
    ("s", "M -20 -98 C -27 -84 -27 -56 -23 -34 C -21 -20 -19 -8 -18 0 L -10 0 C -12 -30 -12 -70 -8 -100 C -12 -100 -16 -100 -20 -98 Z",
     LEATHER_BODY.mix("#000000", 0.25), "v"),
    ("l", "M 24 -94 L 28 -40", LEATHER_BODY, 1.1),
    ("l", "M 22 -90 L 29 -84 M 29 -90 L 23 -82 M 23 -78 L 30 -72 M 30 -78 L 24 -70 M 24 -66 L 31 -60 M 31 -66 L 25 -58", ROPE, 1.0),
    ("s", "M -18 -94 L 26 -40 L 24 -32 L -20 -86 Z", LEATHER, "v"),
] + studs([(-12, -84), (-4, -74), (4, -64), (12, -54), (20, -44)], 1.4) + [
    ("s", BELT, LEATHER, "h"), ("s", BUCKLE, BRASS, "h", "metal"),
    ("s", "M -14 -104 C -6 -110 8 -110 16 -104 L 18 -95 C 6 -99 -6 -99 -16 -95 Z", LEATHER_BODY.mix("#000000", 0.3), "h"),
]
PARTS["humanoid/tabard_leather_t1"] = (
    [("s", t, LEATHER_BODY, "v") for t in JERKIN_TABS]
    + studs([(-12, 36), (1, 38), (15, 36)], 1.3)
    + [("s", POUCH, LEATHER, "v"), ("l", "M 22 0 L 32 0", LEATHER, 1.0)]
)
PARTS["humanoid/upper_leather_t1"] = [("s", "M -9 -2 C -10 18 -9 36 -8 50 L 8 50 C 9 36 10 18 9 -2 C 4 -6 -4 -6 -9 -2 Z",
                                       LEATHER_BODY, "v"), ("l", "M 2 4 C 3 20 3 34 2 46", LEATHER_BODY, 0.9)]
BRACER = "M -9 12 L 9 12 L 10 40 L -10 40 Z"
PARTS["humanoid/fore_leather_t1"] = [("sp", "M -7 0 C -7 16 -7 30 -8 46 L 8 46 C 7 30 7 16 7 0 Z", SKIN, "v"),
                                     ("s", BRACER, LEATHER, "v"),
                                     ("l", "M -6 16 L 6 22 M 6 16 L -6 22 M -6 26 L 6 32 M 6 26 L -6 32", ROPE, 0.9)]
PARTS["humanoid/hand_leather_t1"] = [("s", HAND, LEATHER, "v"), ("l", "M -4 7 L 8 7 M -4 11 L 7 12", LEATHER, 0.9)]
PARTS["humanoid/shin_leather_t1"] = [("s", SHIN, TROUSERS, "v"), ("s", TALL_BOOT, LEATHER, "v"),
                                     ("s", "M -13 0 C -6 -3 6 -3 13 0 L 12 14 C 6 11 -6 11 -12 14 Z", LEATHER.mix("#ffffff", 0.15), "h")]
PARTS["humanoid/pauldron_leather_t1"] = [
    ("s", "M -14 2 C -14 -10 -4 -16 8 -14 C 18 -12 20 -4 18 6 C 10 11 -6 11 -14 6 Z", LEATHER, "v"),
    ("s", "M -16 -6 C -16 -18 -4 -22 8 -20 C 18 -18 20 -10 18 -2 C 10 3 -8 3 -16 -2 Z", LEATHER_BODY, "v"),
] + studs([(-8, -8), (2, -10), (12, -8)], 1.3)

COAT_SKIRT = Panel(-19, 21, -27, 31, 0, 66, 4)
PARTS["humanoid/torso_leather_t2"] = [
    ("s", TORSO_SLIM, LEATHER_BODY, "v"),
    ("l", "M 20 -98 C 25 -80 27 -50 22 0", LEATHER_BODY, 1.2),
    ("st", "M 18 -98 C 23 -80 25 -50 20 0", GOLD, 1.1),
] + [("e", 25 - abs(y + 50) * 0.02, y, 1.8, 1.8, GOLD, "metal") for y in (-86, -72, -58, -44, -30)] + [
    ("s", "M -18 -94 L 26 -40 L 24 -32 L -20 -86 Z", LEATHER, "v"),
    ("s", BELT, LEATHER, "h"), ("s", BUCKLE, GOLD, "h", "metal"),
    ("s", "M -16 -106 C -6 -114 10 -114 18 -106 L 20 -94 C 6 -99 -6 -99 -18 -94 Z", LEATHER_BODY.mix("#000000", 0.3), "h"),
    ("st", "M -15 -97 C -6 -101 6 -101 19 -97", GOLD, 1.0),
]
PARTS["humanoid/tabard_leather_t2"] = [
    ("s", COAT_SKIRT.path(), LEATHER_BODY, "v"),
    ("l", "M 10 0 C 12 20 14 44 15 69", LEATHER_BODY, 1.3),
    ("st", COAT_SKIRT.line(62), GOLD, 1.1),
    ("st", "M 8 2 C 10 22 12 44 13 66", GOLD, 1.0),
    ("s", POUCH, LEATHER, "v"), ("e", 27, 3, 1.6, 1.6, GOLD, "metal"),
]
PARTS["humanoid/upper_leather_t2"] = PARTS["humanoid/upper_leather_t1"]
PARTS["humanoid/fore_leather_t2"] = [("sp", "M -7 0 C -7 16 -7 30 -8 46 L 8 46 C 7 30 7 16 7 0 Z", SKIN, "v"),
                                     ("s", BRACER, LEATHER_BODY, "v"),
                                     ("st", "M -9 15 L 9 15 M -10 37 L 10 37", GOLD, 1.0)] + studs([(0, 26)], 1.6)
PARTS["humanoid/pauldron_leather_t2"] = [
    ("s", "M -14 2 C -14 -10 -4 -16 8 -14 C 18 -12 20 -4 18 6 C 10 11 -6 11 -14 6 Z", LEATHER, "v"),
    ("s", "M -16 -6 C -16 -18 -4 -22 8 -20 C 18 -18 20 -10 18 -2 C 10 3 -8 3 -16 -2 Z", LEATHER_BODY, "v"),
    ("st", "M -14 -4 C -6 0 10 0 17 -4", GOLD, 1.0),
] + studs([(2, -11)], 1.8)

# ---------------------------------------------------------------- cloth: wool robe (t0), bordered (t1), star-strewn with a mantle (t2)
ROBE_SKIRT = Panel(-20, 21, -32, 35, 0, 128, 4)
SLEEVE_UP = "M -11 -2 C -13 18 -13 36 -12 50 L 12 50 C 13 36 13 18 11 -2 C 4 -6 -4 -6 -11 -2 Z"
SLEEVE_BELL = Panel(-10, 10, -18, 18, 0, 44, 4)
SLEEVE_MOUTH = "M -16 40 C -8 36 8 36 16 40 C 8 46 -8 46 -16 40 Z"


def robe(tier):
    t = {}
    t["torso"] = [("s", TORSO_ROBE, ROBE, "v"), ("l", "M -4 -90 C -6 -70 -5 -50 -3 -26", ROBE, 1.0)]
    t["tabard"] = [("s", ROBE_SKIRT.path(), ROBE, "v"),
                   ("l", "M 6 8 C 8 50 10 90 12 126", ROBE, 1.2), ("l", "M -10 10 C -12 50 -16 90 -18 126", ROBE, 1.2)]
    t["upper"] = [("s", SLEEVE_UP, ROBE, "v")]
    t["fore"] = [("sp", "M -6 0 L 6 0 L 6 44 L -6 44 Z", SKIN, "v"), ("s", SLEEVE_BELL.path(), ROBE, "v"),
                 ("f", SLEEVE_MOUTH, LINING, 0.85)]
    t["pauldron"] = [("s", "M -16 -6 C -16 -18 -4 -22 8 -20 C 18 -18 22 -10 20 2 L 14 10 L -12 8 C -16 4 -17 0 -16 -6 Z", ROBE, "v")]
    t["hand"] = PARTS["humanoid/hand_homespun"]
    if tier == 0:
        t["torso"] += [("s", "M -20 -10 C -4 -7 10 -7 21 -11 L 21 -5 C 10 -1 -4 -1 -20 -4 Z", ROPE, "h"),
                       ("ql", "M -20 -10 C -4 -7 10 -7 21 -11 L 21 -5 C 10 -1 -4 -1 -20 -4 Z", 2.4, "d", 0.6),
                       ("l", "M 17 -6 C 19 4 18 14 16 22", ROPE, 1.5),
                       ("s", COLLAR, ROBE.mix("#000000", 0.2), "h")]
        return t
    border = TRIM if tier == 1 else GOLD
    if tier == 2:
        for k in ("torso", "tabard", "upper"):
            t[k].append(("pat", {"torso": TORSO_ROBE, "tabard": ROBE_SKIRT.path(), "upper": SLEEVE_UP}[k], "star", GOLD, 13, 2.4))
        t["fore"].insert(2, ("pat", SLEEVE_BELL.path(), "star", GOLD, 13, 2.4))
    t["torso"] += [("s", "M 12 -98 L 18 -98 L 20 0 L 14 0 Z", border, "v", "metal" if tier == 2 else "cloth"),
                   ("s", "M -20 -10 C -4 -7 10 -7 21 -11 L 21 -2 C 10 2 -4 2 -20 -1 Z", LEATHER, "h"),
                   ("s", "M 4 -10 L 11 -10 L 11 0 L 4 0 Z", GOLD, "h", "metal"),
                   ("s", COLLAR, border, "h", "metal" if tier == 2 else "cloth")]
    if tier == 1:
        t["torso"].append(("st", "M 15 -96 L 17 -2", GOLD, 0.9))
        t["tabard"] += [("s", ROBE_SKIRT.band(118, 128), TRIM, "h"), ("st", ROBE_SKIRT.line(123), GOLD, 1.0),
                        ("s", "M 12 0 L 18 0 C 22 40 26 90 28 128 L 21 128 C 19 90 16 40 12 0 Z", TRIM, "v")]
        t["fore"] += [("s", SLEEVE_BELL.band(34, 42), TRIM, "h")]
    else:
        t["tabard"] += embroidered(ROBE_SKIRT, 114, 128, GOLD, TRIM)
        t["tabard"] += [("s", "M 12 0 L 18 0 C 22 40 26 90 28 128 L 21 128 C 19 90 16 40 12 0 Z", GOLD, "v", "metal"),
                        ("s", "M 24 4 C 30 4 32 14 28 20 C 24 18 22 10 24 4 Z", LEATHER, "v")]
        t["fore"] += embroidered(SLEEVE_BELL, 32, 42, GOLD, TRIM)
        t["pauldron"] = [
            ("s", "M -16 -6 C -16 -18 -4 -22 8 -20 C 18 -18 22 -10 20 2 L 14 10 L -12 8 C -16 4 -17 0 -16 -6 Z", ROBE, "v"),
            ("pat", "M -16 -6 C -16 -18 -4 -22 8 -20 C 18 -18 22 -10 20 2 L 14 10 L -12 8 C -16 4 -17 0 -16 -6 Z", "star", GOLD, 13, 2.4),
            ("l", "M -13 7 L 14 9", GOLD, 2.2),
        ]
        t["cape"] = [
            ("s", CLOAK_PATH, ROBE.mix("#000000", 0.35), "v"),
            ("l", "M 6 26 C -6 80 -20 140 -34 200", ROBE.mix("#000000", 0.35), 1.4),
            ("l", "M -50 196 C -40 206 -16 210 6 208 C 16 206 24 202 30 198", GOLD, 3.4),
        ]
    return t


for _tier in range(3):
    for _j, _shapes in robe(_tier).items():
        PARTS["humanoid/%s_cloth%s" % (_j, "_t%d" % _tier if _tier else "")] = _shapes
PARTS["humanoid/thigh_cloth"] = [("s", THIGH, TROUSERS, "v")]
PARTS["humanoid/shin_cloth"] = [("s", SHIN, TROUSERS, "v")]
PARTS["humanoid/boot_cloth"] = [("s", "M -8 -2 L 8 -2 C 14 2 22 6 26 11 C 27 15 25 18 22 18 L -9 18 C -11 12 -10 4 -8 -2 Z",
                                 LEATHER, "h")]

# ---------------------------------------------------------------- plate: mail hauberk (t0), mail, plate and surcoat (t1, t2)
MAIL_SKIRT = Panel(-18, 20, -22, 26, 0, 42, 2)
SURCOAT_TOP = ("M -18 -98 C -22 -80 -22 -50 -20 -30 C -19 -18 -18 -8 -17 0 L 18 0 C 21 -10 25 -22 28 -38 "
               "C 31 -58 30 -82 24 -98 C 14 -96 6 -92 2 -86 C -4 -94 -10 -98 -18 -98 Z")
SURCOAT_SKIRT = Panel(-18, 20, -25, 29, 0, 58, 4)
CROSS = xform(MOTIFS["cross"], 10.5, 12.5, -5, -63)
CROSS_EDGE = xform(MOTIFS["cross"], 12.5, 14.5, -5, -63)


def plate(tier):
    t = {}
    mail_torso = [("s", TORSO, PLATE, "v"), ("mail", TORSO)]
    t["upper"] = [("s", UPPER, PLATE, "v"), ("mail", UPPER)]
    if tier == 0:
        t["torso"] = mail_torso + [("s", BELT, LEATHER, "h"), ("s", BUCKLE, BRASS, "h", "metal"),
                                   ("s", COLLAR, PLATE, "h"), ("mail", COLLAR)]
        t["tabard"] = [("s", MAIL_SKIRT.path(), PLATE, "v"), ("mail", MAIL_SKIRT.path()), ("l", "M 6 10 L 7 44", PLATE, 1.2)]
        t["fore"] = [("s", "M -8 0 C -8 16 -8 28 -9 36 L 9 36 C 8 28 8 16 8 0 Z", PLATE, "v"),
                     ("mail", "M -8 0 C -8 16 -8 28 -9 36 L 9 36 C 8 28 8 16 8 0 Z"),
                     ("s", "M -11 32 L 11 32 L 12 46 L -12 46 Z", LEATHER, "v")]
        t["hand"] = [("s", HAND, LEATHER, "v"), ("l", "M -4 7 L 8 7 M -4 11 L 7 12", LEATHER, 0.9)]
        t["thigh"] = [("s", THIGH, TROUSERS, "v"), ("ql", THIGH, 6, "v", 0.35)]
        t["shin"] = [("s", SHIN, TROUSERS, "v"), ("s", TALL_BOOT, LEATHER, "v"),
                     ("s", "M -12 4 L 12 4 L 12 12 L -12 12 Z", LEATHER.mix("#ffffff", 0.12), "h")]
        t["boot"] = [("s", BOOT, LEATHER, "h"), ("s", SOLE, INK, "h")]
        t["pauldron"] = [("s", "M -13 -2 C -13 -14 -2 -18 8 -16 C 17 -14 19 -6 17 4 C 10 9 -6 9 -13 4 Z", PLATE, "v"),
                         ("mail", "M -13 -2 C -13 -14 -2 -18 8 -16 C 17 -14 19 -6 17 4 C 10 9 -6 9 -13 4 Z")]
        return t
    t["torso"] = mail_torso + [("s", SURCOAT_TOP, SURCOAT, "v")]
    if tier == 2:
        t["torso"] += [("s", CROSS_EDGE, GOLD, "v", "metal")]
    t["torso"] += [("s", CROSS, TRIM, "v"),
                   ("s", BELT, LEATHER, "h"), ("s", BUCKLE, GOLD if tier == 2 else BRASS, "h", "metal"),
                   ("s", COLLAR, PLATE, "h"), ("mail", COLLAR)]
    if tier == 2:
        t["torso"] += studs([(-14, -2), (-6, -1), (2, -1), (17, -3)], 1.3)
        t["torso"] += [("l", "M -17 -96 C -10 -96 -4 -92 2 -84 C 8 -92 16 -96 24 -97", GOLD, 2.4)]
    t["tabard"] = [("s", SURCOAT_SKIRT.path(), SURCOAT, "v"), ("l", "M 6 4 C 7 20 8 40 9 61", SURCOAT, 1.2),
                   ("l", "M -8 8 C -10 24 -12 40 -13 58", SURCOAT, 0.9)]
    if tier == 2:
        t["tabard"] += embroidered(SURCOAT_SKIRT, 48, 58, GOLD, TRIM)
    else:
        t["tabard"] += [("s", SURCOAT_SKIRT.band(52, 58), TRIM, "h")]
    t["upper"] += [("e", 0, 50, 10, 8, PLATE, "metal")]
    t["fore"] = [("s", FORE, PLATE, "v", "metal")]
    if tier == 2:
        t["fore"] += [("s", "M -11 38 L 11 38 L 12 46 L -12 46 Z", GOLD, "h", "metal")]
    t["hand"] = [("s", FIST, PLATE, "v", "metal"), ("l", "M -5 7 L 9 7", PLATE, 1.1), ("l", "M -5 12 L 9 12", PLATE, 1.1)]
    t["thigh"] = [("s", THIGH, PLATE, "v"), ("mail", THIGH),
                  ("s", "M -12 4 C -12 22 -10 40 -9 52 L 10 52 C 11 38 12 22 12 4 C 6 1 -6 1 -12 4 Z", PLATE, "v", "metal")]
    t["shin"] = [("s", SHIN, PLATE, "v", "metal"), ("s", KNEE, PLATE, "v", "metal"),
                 ("l", "M -9 -2 C -4 2 4 2 10 -2", PLATE, 1.3)]
    if tier == 2:
        t["shin"] += [("e", 1, -1, 2.4, 2.4, GOLD, "metal")]
    t["boot"] = [("s", BOOT, PLATE, "h", "metal"), ("l", "M 6 -2 L 10 16 M 14 2 L 17 16 M 21 5 L 23 16", PLATE, 1.0),
                 ("s", SOLE, LEATHER, "h")]
    t["pauldron"] = [
        ("s", "M -12 7 L 10 9 C 13 11 14 14 12 18 L -10 16 C -12 13 -13 10 -12 7 Z", PLATE, "h", "metal"),
        ("s", "M -15 -4 C -15 -16 -4 -21 7 -19 C 17 -17 21 -9 19 2 C 17 8 12 10 7 10 L -11 9 C -14 6 -15 2 -15 -4 Z",
         PLATE, "v", "metal"),
    ]
    if tier == 2:
        t["pauldron"] += [("l", "M -13 8 C -4 10 4 11 10 11", GOLD, 2.0),
                          ("l", "M -13 -6 C -12 -15 -3 -19 6 -18", GOLD, 1.8)]
        t["cape"] = [
            ("s", "M 4 0 C -4 30 -22 84 -44 150 C -34 160 -12 164 8 160 C 14 120 18 60 20 4 C 16 0 8 -2 4 0 Z", CAPE, "v"),
            ("l", "M 2 22 C -6 60 -16 110 -28 152", CAPE, 1.4),
            ("l", "M 12 30 C 10 70 8 110 4 156", CAPE, 1.1),
            ("l", "M -44 150 C -34 160 -12 164 8 160", GOLD, 3.4),
            ("s", "M -2 -6 C -2 -12 8 -12 8 -6 C 8 0 -2 0 -2 -6 Z", GOLD, "v", "metal"),
        ]
    return t


for _tier in range(3):
    for _j, _shapes in plate(_tier).items():
        PARTS["humanoid/%s_plate%s" % (_j, "_t%d" % _tier if _tier else "")] = _shapes

# ---------------------------------------------------------------- heads: profile faces in ink
HEAD_K = 0.88    # heads drawn a little smaller than before, for longer, more heroic figures
EYE_WHITE = fixed("#f3ead6")


def face(f=False):
    nose = ("L 26 -36 C 27 -34 26 -32.5 24 -32.5 L 23.5 -29" if f else
            "L 27.5 -34.5 C 28.5 -32.5 27 -31 25 -31 L 24 -28")
    jaw = ("C 23.5 -26 23.5 -23.5 22.5 -22 C 22 -19 19 -16 14 -15.5 C 7 -15 1 -17 -3 -19"
           if f else "C 24.5 -26 24 -24.5 23 -23.5 C 24 -21 23 -18.5 21 -17.5 C 20 -14.5 17 -13 12 -13 C 6 -13 1 -15 -3 -18")
    skull = ("M -12 -20 C -19 -30 -20 -48 -12 -58 C -4 -66 12 -66 19 -57 C 22 -52 23 -47 23 -43 " + nose + " " + jaw +
             " C -6 -18 -9 -18 -12 -20 Z")
    out = [
        ("sp", "M -7 6 L 8 6 L 9 -16 L -6 -16 Z", SKIN, "v"),
        ("sp", skull, SKIN, "v"),
        ("sp", "M -3 -41 C -8 -43 -10 -36 -7 -31 C -5 -28 -2 -29 -1 -33 Z", SKIN, "v"),
        ("l", "M -4 -38 C -6 -37 -6 -34 -4 -33", SKIN, 0.9),
        ("f", "M 11.5 -41.2 C 13.5 -43.6 17 -43.6 19 -41.6 C 17 -39.6 13.5 -39.4 11.5 -41.2 Z", EYE_WHITE),
        ("f", ellipse(16.6, -41.4, 1.5, 1.7), INK),
        ("l", "M 11 -41.6 C 13 -44.6 17 -44.8 19.6 -42", INK, 1.2),
        ("l", "M 11 -47 C 14 -48.6 18 -48.6 21.5 -46.8" if not f else "M 12 -47.5 C 15 -49 18 -48.8 21 -47.2", INK, 1.5 if not f else 1.0),
        ("l", "M 22.5 -32.8 C 23.6 -31.8 24.6 -32 25 -32.8" if not f else "M 22 -33.6 C 23 -33 24 -33 24.5 -33.6", INK, 0.9),
        ("l", "M 6 -22 C 10 -19 14 -17.5 17 -17" if not f else "M 8 -21 C 11 -19 14 -18 16 -18", INK, 0.7),
    ]
    if f:
        out += [("l", "M 19.5 -42 L 21 -43.4 M 18.6 -43 L 19.6 -44.8", INK, 0.8),
                ("lc", "M 19 -26.6 C 20.5 -27.6 22 -27.4 23.2 -26.8 M 19.4 -25.8 C 21 -24.6 22.4 -24.8 23 -25.6", LIPS, 1.5),
                ("l", "M 18.8 -26.2 L 23.2 -26.2", INK, 0.7)]
    else:
        out += [("l", "M 18.5 -25.5 C 20.5 -25 22.2 -25.4 23.6 -26", INK, 1.1)]
    return out


LIPS = SKIN.mix("#b0464a", 0.35)
PARTS["humanoid/head"] = face()
PARTS["humanoid/head_f"] = face(True)

# Hair: a front part (over the head) and, for longer hair, a back part (behind the body). Ink strands follow the hair.
CAP_PATH = ("M -18 -38 C -21 -56 -8 -67 6 -65 C 17 -63 24 -56 23 -48 C 16 -52 6 -53 -1 -50 C -6 -47 -8 -42 -10 -36 "
            "L -14 -30 C -17 -32 -18 -35 -18 -38 Z")
CAP = ("s", CAP_PATH, HAIR, "v")
STRANDS = ("l", "M -12 -40 C -12 -52 -4 -60 8 -61 M -8 -36 C -8 -46 -2 -54 10 -56 M 0 -52 C 8 -56 14 -56 20 -52", HAIR, 0.9)
FRINGE = ("l", "M 10 -46 C 14 -48 18 -48 22 -46", HAIR, 2.0)


def curls(spec):
    out = []
    for x, y, r in spec:
        out.append(("e", x, y, r, r, HAIR))
    for x, y, r in spec:
        out.append(("l", "M %g %g C %g %g %g %g %g %g" % (x - r * 0.5, y + r * 0.2, x - r * 0.4, y - r * 0.6, x + r * 0.5, y - r * 0.5,
                                                         x + r * 0.3, y + r * 0.1), HAIR, 1.0))
    return out


PARTS["humanoid/hair_short"] = [
    ("s", "M -18 -38 C -22 -56 -8 -68 6 -66 C 18 -64 25 -56 24 -46 C 18 -52 8 -54 0 -50 C -4 -46 -6 -40 -8 -34 L -14 -26 "
          "C -18 -30 -19 -34 -18 -38 Z", HAIR, "v"), STRANDS, FRINGE,
]
PARTS["humanoid/hair_bald"] = [("s", "M -16 -38 C -19 -32 -17 -26 -12 -24 L -9 -34 Z", HAIR, "v"), FRINGE]
# 0.56: the monks' tonsure: a ring of hair round the back and sides at ear height, the crown shaved, a thin fringe at
# the brow (its painted twin is composed by tools/make_hair.py)
PARTS["humanoid/hair_tonsure"] = [
    ("s", "M -18 -38 C -20 -44 -18 -48 -14 -50 C -8 -46 -2 -45 4 -46 C 4 -42 -2 -40 -6 -38 L -12 -26 "
          "C -16 -30 -18 -34 -18 -38 Z", HAIR, "v"), FRINGE,
]
PARTS["humanoid/hair_cropped"] = [
    ("s", "M -17 -40 C -19 -55 -8 -65 6 -63 C 16 -61 22 -55 22 -49 C 14 -52 4 -52 -2 -49 C -6 -46 -8 -42 -10 -38 "
          "L -14 -33 C -16 -35 -17 -37 -17 -40 Z", HAIR, "v"),
    ("l", "M -12 -44 C -10 -54 -2 -59 8 -59", HAIR, 0.8),
]
PARTS["humanoid/hair_long"] = [
    ("s", "M -19 -36 C -24 -58 -8 -70 8 -67 C 20 -65 27 -56 25 -45 C 18 -53 8 -55 0 -51 C -4 -46 -5 -38 -5 -30 "
          "C -6 -22 -8 -14 -12 -8 C -16 -14 -19 -24 -19 -36 Z", HAIR, "v"),
    ("l", "M -8 -48 C -10 -38 -10 -26 -12 -14 M -14 -46 C -16 -34 -16 -24 -15 -14 M -4 -58 C 4 -62 14 -60 20 -54", HAIR, 0.9),
]
PARTS["humanoid/hair_back_long"] = [
    ("s", "M -6 -64 C -22 -60 -28 -40 -27 -20 C -26 0 -24 18 -18 30 C -10 34 -2 30 2 22 C -2 6 -4 -14 -2 -40 Z", HAIR, "v"),
    ("l", "M -18 -40 C -20 -16 -18 8 -14 26 M -10 -36 C -12 -12 -8 8 -6 24", HAIR, 0.9),
]
PARTS["humanoid/hair_ponytail"] = [CAP, STRANDS, FRINGE, ("e", -18, -46, 4, 4.5, HAIR.mix("#000000", 0.3))]
PARTS["humanoid/hair_back_ponytail"] = [
    ("s", "M -18 -50 C -30 -46 -34 -30 -32 -12 C -31 0 -28 10 -24 16 C -22 6 -22 -8 -20 -22 C -18 -34 -14 -42 -14 -48 Z",
     HAIR, "v"),
    ("l", "M -24 -40 C -28 -26 -28 -8 -25 8", HAIR, 0.8),
]
PARTS["humanoid/hair_braid"] = [CAP, STRANDS, FRINGE]
PARTS["humanoid/hair_back_braid"] = (
    [("e", -23, -40 + 11 * i, 7 - 0.4 * i, 7, HAIR) for i in range(6)]
    + [("l", "M -26 %d L -18 %d" % (-37 + 11 * i, -43 + 11 * i), HAIR, 1.0) for i in range(6)]
    + [("e", -20, 26, 3, 4, TRIM)]
)
PARTS["humanoid/hair_bun"] = [CAP, STRANDS, FRINGE, ("e", -14, -62, 9, 8, HAIR),
                              ("l", "M -20 -64 C -15 -58 -9 -60 -7 -66", HAIR, 1.1)]
PARTS["humanoid/hair_curly"] = curls([(-18, -30, 6), (-16, -40, 8), (-14, -52, 9), (-4, -62, 9), (8, -64, 9), (18, -58, 8),
                                      (22, -49, 6)])
PARTS["humanoid/hair_braids"] = [CAP, STRANDS, FRINGE]
PARTS["humanoid/hair_back_braids"] = (
    [("e", -14 + dx, -36 + 10 * i, 5.5, 6, HAIR) for dx in (-10, 0) for i in range(5)]
    + [("l", "M %g %d L %g %d" % (-17 + dx, -34 + 10 * i, -11 + dx, -38 + 10 * i), HAIR, 0.9) for dx in (-10, 0) for i in range(5)]
    + [("e", -24, 12, 2.5, 3, TRIM), ("e", -14, 12, 2.5, 3, TRIM)]
)

# 0.42: ten additional hairstyles for drawn mode (painted mode uses composed parts from tools/make_hair.py).
# Uses the same woodcut shading and full temple/ear coverage as the existing eight drawn styles.
PARTS["humanoid/hair_flat_sleek"] = [CAP, STRANDS, FRINGE]
PARTS["humanoid/hair_scalp"] = [CAP]
PARTS["humanoid/hair_scalp_f"] = [CAP]

# 1. Shoulder bob: full curved pageboy covering the ear and tucking smoothly at jaw/shoulder.
PARTS["humanoid/hair_bob"] = [
    ("s", "M -20 -34 C -24 -56 -9 -68 7 -67 C 19 -66 26 -58 25 -46 C 18 -53 9 -54 2 -49 "
          "C 0 -42 0 -30 2 -14 C -4 -10 -12 -11 -18 -18 C -20 -24 -21 -29 -20 -34 Z", HAIR, "v"),
    ("l", "M -14 -48 C -15 -34 -13 -22 -9 -14 M -7 -50 C -7 -36 -6 -22 -2 -13 "
          "M -8 -58 C 2 -62 14 -60 22 -52", HAIR, 0.9),
]
PARTS["humanoid/hair_back_bob"] = [
    ("s", "M -6 -60 C -20 -58 -27 -42 -27 -22 C -27 -10 -23 0 -14 3 C -6 4 0 1 2 -6 C 0 -20 -1 -40 -2 -56 Z", HAIR, "v"),
    ("l", "M -18 -44 C -19 -26 -17 -10 -12 0 M -10 -42 C -10 -24 -8 -10 -5 -2", HAIR, 0.9),
]

# 2. Low bun: smooth combed crown with full temple/nape coverage and a tidy chignon at the nape.
PARTS["humanoid/hair_low_bun"] = [
    ("e", -20, -22, 8.5, 8.0, HAIR),
    ("l", "M -26 -24 C -21 -18 -15 -19 -13 -25", HAIR, 1.0),
    CAP, STRANDS, FRINGE,
]

# 3. Topknot: closely cropped undercut sides with a compact bound warrior knot on the upper crown.
PARTS["humanoid/hair_topknot"] = [
    ("s", "M -17 -40 C -19 -55 -8 -65 6 -63 C 16 -61 22 -55 22 -49 C 14 -52 4 -52 -2 -49 C -6 -46 -8 -42 -10 -38 "
          "L -14 -33 C -16 -35 -17 -37 -17 -40 Z", HAIR, "v"),
    ("s", "M -14 -58 C -19 -66 -26 -69 -28 -63 C -29 -57 -23 -50 -16 -50 C -20 -45 -24 -40 -25 -36 "
          "C -21 -38 -17 -43 -13 -50 Z", HAIR, "v"),
    ("s", "M -12 -58 L -17 -50 L -14 -48 L -10 -56 Z", LEATHER, "v"),
    ("l", "M -12 -44 C -10 -54 -2 -59 8 -59 M -18 -60 C -22 -64 -26 -63 -26 -59", HAIR, 0.9),
]

# 4. Half-up: high braided bun at the crown paired with a long flowing back mane.
PARTS["humanoid/hair_half_up"] = [
    CAP, STRANDS, FRINGE, ("e", -14, -62, 9, 8, HAIR),
    ("l", "M -20 -64 C -15 -58 -9 -60 -7 -66", HAIR, 1.1),
]
PARTS["humanoid/hair_back_half_up"] = PARTS["humanoid/hair_back_long"]

# 5. Crown braid: thick woven braid arcing over the full crown cap, tucked cleanly at the nape (no hanging tail).
CROWN_LINKS = [(17, -53, 4.2, 3.6), (11, -59, 4.6, 3.8), (4, -63, 4.8, 3.8), (-4, -63.5, 4.8, 3.8),
               (-11, -61, 4.6, 3.8), (-16.5, -55, 4.4, 3.8), (-19, -47.5, 4.2, 3.8), (-18.5, -39.5, 4.0, 3.6)]
PARTS["humanoid/hair_crown_braid"] = (
    [CAP, STRANDS, FRINGE]
    + [("e", x, y, rx, ry, HAIR) for x, y, rx, ry in CROWN_LINKS]
    + [("l", "M %g %g L %g %g" % (x - rx * 0.6, y + ry * 0.3, x + rx * 0.6, y - ry * 0.3), HAIR, 0.9)
       for x, y, rx, ry in CROWN_LINKS]
)

# 6. Warrior braids: braided temple bands over a full crown cap with a long loose-and-braided back mane.
WARRIOR_LINKS = [(10, -51, 3.5, 2.7), (3, -51, 3.6, 2.7), (-4, -49.5, 3.6, 2.7), (-11, -47, 3.6, 2.7),
                 (4, -44, 3.3, 2.5), (-3, -43, 3.4, 2.5), (-10, -40.5, 3.4, 2.5)]
PARTS["humanoid/hair_warrior_braids"] = (
    [CAP, STRANDS, FRINGE]
    + [("e", x, y, rx, ry, HAIR) for x, y, rx, ry in WARRIOR_LINKS]
    + [("l", "M %g %g L %g %g" % (x - rx * 0.5, y + ry * 0.3, x + rx * 0.5, y - ry * 0.3), HAIR, 0.85)
       for x, y, rx, ry in WARRIOR_LINKS]
)
PARTS["humanoid/hair_back_warrior_braids"] = (
    PARTS["humanoid/hair_back_long"]
    + [("e", -24, -38 + 10 * i, 5.2 - 0.2 * i, 5.6, HAIR) for i in range(7)]
    + [("l", "M -27 %d L -21 %d" % (-36 + 10 * i, -40 + 10 * i), HAIR, 0.9) for i in range(7)]
    + [("e", -23, 29, 2.8, 3.2, TRIM)]
)

# 7. Loose waves: long flowing front and wider, rippling S-curved waves down the back.
PARTS["humanoid/hair_waves"] = [
    ("s", "M -19 -36 C -24 -58 -8 -70 8 -67 C 20 -65 27 -56 25 -45 C 18 -53 8 -55 0 -51 C -4 -46 -3 -38 -6 -28 "
          "C -8 -20 -5 -12 -10 -4 C -16 -8 -18 -18 -17 -26 C -18 -30 -19 -33 -19 -36 Z", HAIR, "v"),
    ("l", "M -8 -48 C -9 -38 -11 -28 -9 -18 C -8 -12 -10 -8 -11 -6 M -14 -46 C -15 -34 -16 -24 -14 -12 "
          "M -4 -58 C 4 -62 14 -60 20 -54", HAIR, 0.9),
]
PARTS["humanoid/hair_back_waves"] = [
    ("s", "M -6 -58 C -22 -54 -34 -40 -29 -24 C -25 -14 -36 -2 -31 12 C -27 22 -32 32 -22 38 "
          "C -10 40 -1 35 4 24 C 1 12 5 -2 0 -18 C -3 -32 -1 -46 -6 -58 Z", HAIR, "v"),
    ("l", "M -20 -42 C -24 -24 -18 -8 -23 10 C -25 20 -20 30 -16 36 "
          "M -11 -40 C -14 -22 -8 -6 -13 12 C -14 22 -9 29 -7 35", HAIR, 0.9),
]

# 8. Long curls: full curly crown paired with cascading curly ringlet clusters down the back.
PARTS["humanoid/hair_long_curls"] = PARTS["humanoid/hair_curly"]
PARTS["humanoid/hair_back_long_curls"] = curls([
    (-19, -44, 8), (-23, -32, 8.5), (-13, -30, 8), (-24, -18, 8.5), (-14, -16, 8),
    (-22, -4, 8.5), (-12, -2, 8), (-20, 10, 8), (-10, 10, 7.5), (-16, 22, 7.5),
])

# 9. Swept back: combed firmly off the forehead over the ear to a layered collar-length back.
PARTS["humanoid/hair_swept_back"] = [
    ("s", "M -20 -34 C -24 -52 -14 -66 2 -67 C 14 -67 22 -61 22 -52 C 15 -56 5 -56 -2 -51 "
          "C -6 -47 -7 -41 -8 -35 C -10 -29 -12 -21 -16 -16 C -21 -20 -22 -27 -20 -34 Z", HAIR, "v"),
    ("l", "M 18 -56 C 8 -63 -6 -62 -15 -50 M 14 -54 C 4 -59 -7 -56 -15 -42 M -16 -34 C -18 -26 -18 -20 -16 -17", HAIR, 0.9),
]
PARTS["humanoid/hair_back_swept_back"] = [
    ("s", "M -12 -46 C -23 -42 -26 -28 -25 -15 C -23 -8 -18 -5 -12 -7 C -9 -14 -8 -28 -10 -44 Z", HAIR, "v"),
    ("l", "M -19 -38 C -21 -26 -20 -14 -16 -8", HAIR, 0.9),
]

# 10. Tousled: windswept shaggy crop with dynamic layered tufts at crown, brow and nape.
PARTS["humanoid/hair_tousled"] = [
    ("s", "M -20 -34 C -25 -44 -22 -56 -14 -63 L -16 -66 C -9 -68 -1 -69 6 -67 L 10 -70 "
          "C 17 -66 24 -59 26 -48 C 21 -51 16 -53 11 -52 L 16 -46 C 9 -49 3 -51 -2 -48 "
          "C -6 -44 -7 -38 -9 -32 L -16 -20 C -20 -24 -21 -29 -20 -34 Z", HAIR, "v"),
    ("l", "M -15 -44 C -13 -56 -3 -63 10 -63 M -10 -40 C -8 -50 2 -57 16 -55 M -15 -34 L -16 -23", HAIR, 0.9),
]

# Beards and moustaches (in hair colour), with ink strands
PARTS["humanoid/beard_stubble"] = [
    ("f", "M -2 -30 C 2 -20 8 -15 12 -14 C 18 -15 22 -20 23 -27 L 20 -26 C 18 -20 14 -18 11 -18 C 6 -19 2 -24 0 -31 Z",
     HAIR, 0.55),
]
PARTS["humanoid/beard_short"] = [
    ("s", "M -4 -32 C -2 -20 4 -12 12 -10 C 20 -10 25 -18 24 -28 L 20 -27 C 18 -24 15 -23 13 -24 C 8 -26 2 -28 -1 -34 Z",
     HAIR, "v"),
    ("s", "M 15 -31 C 18 -32 23 -32 26 -30 L 25 -27 C 22 -28 18 -28 15 -28 Z", HAIR, "h"),
    ("l", "M 4 -24 C 6 -18 9 -14 12 -12 M 10 -22 C 12 -17 15 -14 18 -13", HAIR, 0.8),
]
PARTS["humanoid/beard_full"] = [
    ("s", "M -6 -34 C -6 -18 0 -2 12 4 C 20 2 26 -8 26 -24 L 24 -29 C 20 -26 16 -25 13 -26 C 6 -28 0 -30 -3 -36 Z",
     HAIR, "v"),
    ("s", "M 14 -31 C 18 -33 24 -33 28 -30 L 27 -26 C 22 -28 18 -28 14 -27 Z", HAIR, "h"),
    ("l", "M 8 -20 C 10 -10 12 -4 12 2 M 2 -24 C 4 -14 6 -6 8 0 M 16 -20 C 18 -12 18 -6 17 0 M 21 -22 C 22 -16 22 -10 21 -6",
     HAIR, 0.9),
]
PARTS["humanoid/beard_moustache"] = [
    ("s", "M 14 -31 C 18 -33 24 -33 28 -30 C 29 -27 28 -24 26 -23 C 25 -26 22 -28 18 -28 C 16 -28 14 -27 13 -26 Z", HAIR, "h"),
]

# ---------------------------------------------------------------- headgear (tiers follow the armour)
SPANGEN = "M -20 -40 C -22 -58 -8 -76 4 -80 C 18 -74 28 -60 27 -43 C 18 -47 -8 -47 -20 -40 Z"
AVENTAIL = "M -21 -42 C -24 -30 -22 -18 -14 -10 L -4 -12 C -10 -20 -12 -30 -10 -40 Z"
PARTS["humanoid/gear_helm"] = [
    ("s", AVENTAIL, PLATE, "v"), ("mail", AVENTAIL),
    ("s", SPANGEN, PLATE, "v", "metal"),
    ("l", "M 4 -79 L 4 -46 M -10 -70 C -12 -60 -13 -50 -12 -44 M 18 -70 C 21 -62 22 -52 22 -46", PLATE, 1.2),
    ("s", "M -22 -42 C -10 -48 16 -48 29 -44 L 29 -38 C 16 -42 -10 -42 -22 -36 Z", PLATE, "h", "metal"),
    ("s", "M 21 -42 L 26 -42 L 25 -26 L 22 -26 Z", PLATE, "v", "metal"),
    ("e", -14, -40, 1.1, 1.1, BRASS), ("e", -4, -42.5, 1.1, 1.1, BRASS), ("e", 8, -43, 1.1, 1.1, BRASS),
]
SALLET = ("M -30 -30 C -26 -36 -22 -44 -22 -52 C -20 -66 -6 -76 8 -75 C 22 -73 30 -62 30 -48 L 30 -30 C 22 -32 18 -34 14 -36 "
          "L -12 -36 C -18 -34 -24 -31 -30 -30 Z")
PARTS["humanoid/gear_helm_t1"] = [
    ("s", SALLET, PLATE, "v", "metal"),
    ("f", "M 8 -45 L 31 -45 L 31 -41 L 8 -42 Z", INK, 0.95),
    ("l", "M -24 -40 C -14 -44 6 -44 30 -42", PLATE, 1.2),
    ("l", "M -2 -74 C 8 -76 22 -70 27 -56", PLATE, 1.2),
    ("e", 12, -38, 1.4, 1.4, BRASS),
]
PARTS["humanoid/gear_helm_t2"] = [
    ("s", "M -8 -70 C -20 -82 -34 -84 -46 -74 C -36 -76 -26 -72 -16 -64 C -30 -70 -40 -64 -44 -56 C -32 -64 -20 -62 -10 -58 Z",
     TRIM, "h"),
    ("l", "M -10 -66 C -22 -74 -32 -76 -42 -72", TRIM, 0.8),
    ("s", SALLET, PLATE, "v", "metal"),
    ("f", "M 8 -45 L 31 -45 L 31 -41 L 8 -42 Z", INK, 0.95),
    ("l", "M -24 -40 C -14 -44 6 -44 30 -42", GOLD, 2.4),
    ("l", "M -2 -74 C 8 -76 22 -70 27 -56", GOLD, 2.0),
    ("e", 12, -38, 1.8, 1.8, GOLD, "metal"), ("e", -8, -72, 3, 3, GOLD, "metal"),
]
PARTS["humanoid/gear_crown_helm"] = [
    ("s", AVENTAIL, PLATE, "v"), ("mail", AVENTAIL),
    ("s", "M -21 -40 C -24 -60 -10 -74 5 -74 C 19 -74 29 -62 27 -43 C 18 -48 -8 -48 -21 -40 Z", PLATE, "v", "metal"),
    ("s", "M -24 -44 L -24 -54 L -17 -49 L -10 -58 L -4 -50 L 3 -60 L 9 -50 L 16 -58 L 21 -49 L 29 -54 L 29 -44 "
          "C 16 -48 -10 -48 -24 -44 Z", GOLD, "h", "metal"),
    ("e", 3, -51, 2.6, 2.6, TRIM),
]
PARTS["humanoid/gear_crown_helm_t2"] = PARTS["humanoid/gear_crown_helm"] + [
    ("e", -10, -51, 1.8, 1.8, TRIM), ("e", 16, -51, 1.8, 1.8, TRIM),
    ("l", "M -21 -42 C -24 -30 -22 -18 -14 -10", GOLD, 1.8),
]
# The Gugel: a hood with a shoulder cape, dagged at the edge, and a long tail (Zipfel) at the back.
GUGEL = LEATHER_BODY.mix("#000000", 0.2)
PARTS["humanoid/gear_hood"] = [
    ("s", "M -14 -60 C -28 -62 -40 -50 -46 -30 C -44 -34 -40 -38 -36 -38 C -34 -48 -26 -54 -18 -54 Z", GUGEL, "h"),
    ("s", "M -24 -30 C -28 -56 -12 -74 6 -72 C 22 -70 30 -58 28 -44 L 26 -34 C 22 -44 14 -50 4 -50 C -6 -50 -12 -42 -12 -30 "
          "L -10 -12 L -22 -8 C -26 -14 -26 -22 -24 -30 Z", GUGEL, "v"),
    ("s", "M -26 -10 C -14 -4 4 -2 20 -8 L 24 8 L 18 4 L 14 10 L 8 5 L 2 11 L -4 5 L -10 10 L -16 4 L -22 8 L -28 2 Z", GUGEL, "h"),
    ("l", "M 26 -36 C 22 -46 14 -52 4 -52", GUGEL, 1.2),
]
PARTS["humanoid/gear_hood_t2"] = PARTS["humanoid/gear_hood"] + [
    ("st", "M -24 -6 C -12 0 4 2 21 -4", GOLD, 1.1), ("e", 20, -6, 2.2, 2.2, GOLD, "metal"),
]
HAT_CONE = "M -18 -48 C -12 -70 -2 -100 -18 -128 C 6 -112 20 -80 25 -48 Z"
PARTS["humanoid/gear_hat"] = [
    ("s", HAT_CONE, ROBE, "v"),
    ("s", "M -32 -46 C -14 -53 18 -53 36 -46 C 18 -39 -14 -39 -32 -46 Z", ROBE, "h"),
    ("s", "M -17 -53 C -4 -56 12 -56 24 -53 L 25 -47 C 12 -50 -4 -50 -18 -47 Z", TRIM, "h"),
]
PARTS["humanoid/gear_hat_t2"] = [
    ("s", HAT_CONE, ROBE, "v"), ("pat", HAT_CONE, "star", GOLD, 11, 2.2),
    ("s", "M -32 -46 C -14 -53 18 -53 36 -46 C 18 -39 -14 -39 -32 -46 Z", ROBE, "h"),
    ("l", "M -32 -46 C -14 -39 18 -39 36 -46", GOLD, 1.8),
    ("s", "M -17 -53 C -4 -56 12 -56 24 -53 L 25 -47 C 12 -50 -4 -50 -18 -47 Z", GOLD, "h", "metal"),
    ("e", 6, -51, 2.2, 2.2, TRIM),
]
PARTS["humanoid/gear_straw"] = [
    ("s", "M -32 -44 C -14 -51 20 -51 38 -44 C 20 -38 -14 -38 -32 -44 Z", STRAW, "h"),
    ("s", "M -16 -46 C -14 -62 16 -64 22 -46 Z", STRAW, "v"), ("ql", "M -16 -46 C -14 -62 16 -64 22 -46 Z", 3.5, "v", 0.5),
    ("s", "M -16 -50 C -2 -53 12 -53 22 -50 L 22 -46 C 12 -49 -2 -49 -16 -46 Z", TRIM, "h"),
]
# 0.61: Captain Venn's fore-and-aft bicorne, black felt with gold edging and a cockade (painted twin: tools/make_hat.py).
FELT = fixed("#1e2433")
PARTS["humanoid/gear_captain"] = [
    ("s", "M -36 -47 C -30 -62 -16 -80 4 -81 C 24 -80 36 -62 42 -47 C 26 -52 -20 -52 -36 -47 Z", FELT, "v"),
    ("l", "M -32 -50 C -26 -63 -13 -77 4 -78 C 22 -77 33 -63 38 -50", GOLD, 1.8),
    ("s", "M -30 -48 C -14 -52 24 -52 36 -48 L 36 -45 C 24 -49 -14 -49 -30 -45 Z", GOLD, "h", "metal"),
    ("e", 12, -61, 4.5, 4.5, fixed("#e9e2d2")),
    ("e", 12, -61, 2.2, 2.2, fixed("#9c2a22")),
]
PARTS["humanoid/gear_scarf"] = [
    ("s", "M -20 -38 C -24 -58 -8 -70 8 -68 C 20 -66 26 -58 25 -48 C 16 -52 2 -52 -8 -46 L -12 -30 L -24 -22 C -24 -28 -22 -34 "
          "-20 -38 Z", TRIM, "v"),
    ("pat", "M -20 -38 C -24 -58 -8 -70 8 -68 C 20 -66 26 -58 25 -48 C 16 -52 2 -52 -8 -46 L -12 -30 L -24 -22 C -24 -28 -22 -34 "
            "-20 -38 Z", "dot", fixed("#f0e0b0"), 7, 1.2),
]

for _name in list(PARTS):
    if _name.split("/")[1].split("_")[0] in ("head", "hair", "beard", "gear"):
        PARTS[_name] = scaled(PARTS[_name], HEAD_K)


# Weapons (grip at (0, 0), pointing up) and off-hands
SWORD_BLADE = "M -5 -12 L -5 -118 L 0 -132 L 5 -118 L 5 -12 Z"
GUARD = "M -18 -12 C -18 -16 -14 -16 -12 -13 L 12 -13 C 14 -16 18 -16 18 -12 L 16 -8 L -16 -8 Z"
PARTS["humanoid/weapon_sword"] = [
    ("s", SWORD_BLADE, MAIN, "v", "metal"),
    ("l", "M 0 -16 L 0 -112", MAIN, 1.4),
    ("s", "M -3 -8 L 3 -8 L 3 12 L -3 12 Z", LEATHER, "v"), ("l", "M -3 -4 L 3 -2 M -3 1 L 3 3 M -3 6 L 3 8", LEATHER, 0.8),
    ("s", GUARD, STEEL, "h", "metal"),
    ("e", 0, 16, 5, 5, STEEL, "metal"),
]
PARTS["humanoid/weapon_sword_t1"] = [
    ("s", SWORD_BLADE, MAIN, "v", "metal"),
    ("l", "M 0 -16 L 0 -112", MAIN, 1.4),
    ("s", "M -3 -8 L 3 -8 L 3 12 L -3 12 Z", LEATHER, "v"), ("l", "M -3 -4 L 3 -2 M -3 1 L 3 3 M -3 6 L 3 8", LEATHER, 0.8),
    ("s", GUARD, BRASS, "h", "metal"),
    ("e", 0, 16, 5, 5, BRASS, "metal"),
]
PARTS["humanoid/weapon_sword_t2"] = [
    ("s", SWORD_BLADE, MAIN, "v", "metal"),
    ("l", "M 0 -16 L 0 -112", MAIN, 1.4),
    ("s", "M -3 -24 L 3 -24 L 2 -40 L -2 -40 Z", GOLD, "v", "metal"),
    ("s", "M -3 -8 L 3 -8 L 3 12 L -3 12 Z", TRIM, "v"), ("lc", "M -3 -4 L 3 -2 M -3 1 L 3 3 M -3 6 L 3 8", GOLD, 0.9),
    ("s", "M -21 -10 C -22 -16 -17 -18 -14 -14 L 14 -14 C 17 -18 22 -16 21 -10 L 18 -7 L -18 -7 Z", GOLD, "h", "metal"),
    ("e", 0, -10.5, 2.4, 2.4, TRIM),
    ("e", 0, 16, 5.5, 5.5, GOLD, "metal"), ("e", 0, 16, 2, 2, TRIM),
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
PARTS["humanoid/weapon_staff_t2"] = [
    ("s", "M -3 -118 L 3 -118 L 4 70 L -4 70 Z", WOOD, "v"),
    ("s", "M -11 -112 C -16 -126 -8 -136 -3 -140 L -2 -124 Z", GOLD, "v", "metal"),
    ("s", "M 11 -112 C 16 -126 8 -136 3 -140 L 2 -124 Z", GOLD, "v", "metal"),
    ("s", "M -5 -116 L 5 -116 L 5 -108 L -5 -108 Z", GOLD, "h", "metal"),
    ("g", 0, -128, 7.5, 9.5, MAIN),
    ("s", "M -5 -4 L 5 -4 L 5 10 L -5 10 Z", LEATHER, "v"),
    ("s", "M -5 62 L 5 62 L 4 72 L -4 72 Z", GOLD, "h", "metal"),
]
PARTS["humanoid/weapon_wand"] = [
    ("s", "M -2 8 L 2 8 L 3 -40 L -3 -40 Z", WOOD, "v"),
    ("s", "M -4 -40 L 4 -40 L 3 -44 L -3 -44 Z", GOLD, "h", "metal"),
    ("g", 0, -48, 4, 5, MAIN),
]
HEATER = xform("M -22 -46 L 22 -46 C 24 -10 18 22 0 50 C -18 22 -24 -10 -22 -46 Z", 1.15, 1.15)
ROUND = ellipse(0, 0, 31, 31)
EAGLE_WING = "M 3 -6 C 8 -12 14 -16 20 -16 L 19 -11 L 22 -9 L 19 -6 L 21 -3 L 17 -1 L 18 3 L 13 2 L 12 6 L 8 3 C 6 2 4 1 3 0 Z"
EAGLE = " ".join([
    ellipse(0, 2, 4.5, 11), ellipse(0, -12, 4, 4), "M 3 -13.5 L 8 -11.5 L 3 -9.5 Z",
    EAGLE_WING, xform(EAGLE_WING, -1, 1), "M -3 10 L -7 20 L -3 18 L 0 22 L 3 18 L 7 20 L 3 10 Z",
    "M -3 7 L -9 12 L -6 14 L -1 10 Z", "M 3 7 L 9 12 L 6 14 L 1 10 Z",
])
# A plank round shield (plain), a heater with a bend (trimmed), a heater with an eagle and a gilt rim (ornate).
PARTS["humanoid/off_shield"] = [
    ("s", ROUND, OFF, "v"), ("ql", ROUND, 8.5, "v", 0.6),
    ("l", ROUND, STEEL, 3.0),
    ("e", 0, 0, 9, 9, STEEL, "metal"),
] + [("e", 25 * c, 25 * s_, 1.3, 1.3, STEEL, "metal") for c, s_ in ((0.71, 0.71), (-0.71, 0.71), (0.71, -0.71), (-0.71, -0.71))]
PARTS["humanoid/off_shield_t1"] = [
    ("s", HEATER, OFF, "v"),
    ("s", "M -26 -38 L -18 -53 L 27 22 L 18 34 Z", TRIM, "v"),
    ("l", HEATER, STEEL, 2.6),
]
PARTS["humanoid/off_shield_t2"] = [
    ("s", HEATER, OFF, "v"),
    ("s", xform(EAGLE, 1.25, 1.25, 0, -6), GOLD, "v", "metal"),
    ("f", ellipse(1.6, -21.6, 0.9, 0.9), INK),
    ("l", HEATER, GOLD, 4.6),
] + [("e", x, y, 1.4, 1.4, GOLD, "metal") for x, y in ((-24, -50), (24, -50), (-24, -20), (24, -20), (-15, 22), (15, 22))]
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
    ("collar", "torso", [4, -99], 0, 17, False),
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

# Pit bat (the Deep Kupferberg): a furry body slung under two leathery wings; it hovers, so it rides high on its root.
BAT_WING = ("M 0 0 C -20 -30 -60 -56 -104 -60 C -96 -44 -92 -34 -94 -22 C -80 -28 -70 -24 -64 -12 C -52 -20 -40 -18 -34 -6 "
            "C -24 -12 -12 -8 0 6 Z")
PARTS["bat/body"] = [
    ("s", "M -26 -4 C -30 -24 -16 -38 2 -38 C 20 -38 30 -24 28 -4 C 26 16 14 30 0 32 C -14 30 -24 18 -26 -4 Z", FUR, "v", "fur"),
    ("s", "M -12 22 L -8 36 L -4 24 Z", FUR_D, "v"), ("s", "M 4 24 L 8 36 L 12 22 Z", FUR_D, "v"),
]
PARTS["bat/wing"] = [
    ("s", BAT_WING, FUR_D, "h"),
    ("l", "M 0 0 L -100 -58", FUR_D.mix("#000000", 0.4), 2.4),
    ("l", "M -40 -34 L -64 -12", FUR_D.mix("#000000", 0.4), 1.6),
    ("l", "M -70 -48 L -94 -22", FUR_D.mix("#000000", 0.4), 1.6),
]
PARTS["bat/head"] = [
    ("s", "M -14 -10 L -20 -40 L -4 -18 Z", FUR_D, "v"), ("s", "M 6 -18 L 18 -42 L 16 -10 Z", FUR_D, "v"),
    ("s", "M -16 -6 C -18 -20 -6 -26 4 -26 C 18 -26 24 -16 26 -6 L 34 0 C 30 6 22 10 14 12 C 0 14 -14 8 -16 -6 Z", FUR, "h", "fur"),
    ("s", "M 22 4 L 24 10 L 26 4 Z", BONE, "v"), ("s", "M 15 6 L 17 11 L 19 6 Z", BONE, "v"),
    ("g", 10, -12, 3.2, 2.6, fixed("#ff5030")),
]
BAT_RIG = [
    ("root", "", [0, -105], 0, 0, False, None),
    ("body", "root", [0, 0], 0, 5, False, "bat/body"),
    ("far_wing", "body", [-6, -16], 20, 1, True, "bat/wing"),
    ("head", "body", [10, -40], 0, 8, False, "bat/head"),
    ("near_wing", "body", [4, -14], -8, 9, False, "bat/wing"),
]


# Which joint swings in an attack (wind-up and strike angles, added to the rest pose), and which sways when hit.
CREATURE_RIGS = {
    "wolf": {"joints": canine_rig("wolf"), "attack": ["head", -18, 22], "hit": "body", "idle": "body"},
    "jackal": {"joints": canine_rig("jackal"), "attack": ["head", -18, 22], "hit": "body", "idle": "body"},
    "bear": {"joints": BEAR_RIG, "attack": ["head", -20, 24], "hit": "body", "idle": "body"},
    "golem": {"joints": golem_rig("golem"), "attack": ["front_upper", -110, 20], "hit": "torso", "idle": "torso"},
    "warden": {"joints": golem_rig("warden", True), "attack": ["front_upper", -110, 20], "hit": "torso", "idle": "torso"},
    "burrowkin": {"joints": BURROWKIN_RIG, "attack": ["front_upper", -100, 40], "hit": "torso", "idle": "torso"},
    "bat": {"joints": BAT_RIG, "attack": ["head", -16, 26], "hit": "body", "idle": "near_wing"},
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
