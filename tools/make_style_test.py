#!/usr/bin/env python3
"""Writes the art style test: the same hero, wolf, backdrop, icons and nameplate as SVG parts,
in three dark painterly treatments, so they can be compared side by side before one is rolled out.

    python3 tools/make_style_test.py      # writes art/style_test/<variant>/...
    (then render: tests/style_board.gd)

Every part is its own SVG with the joint (pivot) at (0, 0); manifest.json says where each part
hangs on its parent, its rotation and draw order. Open any part in Inkscape, Illustrator or
Affinity and edit it; the rig keeps working as long as the joint stays at (0, 0).
Paths use only absolute M/L/C/Q/Z commands, so this script can compute their bounds.
"""
import json
import math
import os
import random
import re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "style_test")

# --------------------------------------------------------------------------- colour helpers


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


def hexc(c):
    return "#%02x%02x%02x" % tuple(max(0, min(255, round(v * 255))) for v in c)


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return hexc(tuple(a[i] + (b[i] - a[i]) * t for i in range(3)))


def desat(c, t):
    r, g, b = rgb(c)
    y = 0.3 * r + 0.59 * g + 0.11 * b
    return hexc((r + (y - r) * t, g + (y - g) * t, b + (y - b) * t))


# --------------------------------------------------------------------------- variants

VARIANTS = {
    "a_gilded_ink": {
        "title": "A · Gilded Ink",
        "blurb": "Bold dark outlines, banded light, gold trim. Closest to the EpicDuel look, in deeper colours.",
        "outline": 3.2, "outline_col": "#140c08", "hi": "#fff2d0", "sh": "#160c14", "back_tint": [0.62, 0.62, 0.72],
        "pal": {
            "steel": "#8f9aa8", "steel_dark": "#5d6672", "gold": "#e0a82e", "cloth": "#a01c1f", "cape": "#5e1322",
            "leather": "#5e3b22", "skin": "#dba27a", "hair": "#5a3520", "heraldry": "#1f3d78", "wood": "#6b4426",
            "fur": "#77716c", "fur_light": "#b3aaa0", "fur_dark": "#45403d", "eye": "#ffd23a", "nose": "#141010",
            "mouth": "#3a0c0c", "bone": "#f1e6cc", "ear_in": "#b07a72", "plate": "#1c1512", "plate_in": "#0f0b09",
            "hp": "#c8302a", "res": "#c4501c", "medal": "#7a1c1c",
        },
        "sky": ["#0b1526", "#1d3150", "#4d5878"], "moon": "#f4ecd0", "moon_glow": "#8fb0e0",
        "far": ["#2e3e5c", "#22304a", "#172238"], "ground": ["#2c3420", "#1b2014"], "path": "#5a4a34",
        "fog": "#7d8fb0", "trunk": "#3b2a1e", "foliage": "#101a12",
    },
    "b_oil": {
        "title": "B · Oil Painting",
        "blurb": "Soft coloured edges, smooth light, cool rim light from the moon, warm key light. The most WoW-like.",
        "outline": 1.5, "outline_col": None, "hi": "#ffd9a0", "sh": "#121830", "rim": "#a9c8ff",
        "back_tint": [0.6, 0.64, 0.8],
        "pal": {
            "steel": "#7f8a98", "steel_dark": "#535b68", "gold": "#c9973a", "cloth": "#7e2420", "cape": "#421519",
            "leather": "#4d3221", "skin": "#cc946e", "hair": "#4a2d1b", "heraldry": "#203860", "wood": "#5a3b24",
            "fur": "#65605c", "fur_light": "#9d9488", "fur_dark": "#3b3735", "eye": "#ffcc4d", "nose": "#141010",
            "mouth": "#3a0c0c", "bone": "#e8dcc0", "ear_in": "#a06a62", "plate": "#221a15", "plate_in": "#120d0a",
            "hp": "#b5362c", "res": "#3a6fb0", "medal": "#5a1a1a",
        },
        "sky": ["#0f1626", "#2a3352", "#8a6658"], "moon": "#ffe8c0", "moon_glow": "#ffb070",
        "far": ["#4a4a62", "#33354c", "#222538"], "ground": ["#2e3324", "#191c14"], "path": "#5c4a36",
        "fog": "#c0a08a", "trunk": "#33251b", "foliage": "#121811",
    },
    "c_engraving": {
        "title": "C · Grim Engraving",
        "blurb": "Heavy black ink and hatched shadows, ash-grey palette with ember accents. The darkest of the three.",
        "outline": 3.6, "outline_col": "#000000", "hi": "#f0e8dc", "sh": "#000000", "back_tint": [0.58, 0.56, 0.56],
        "pal": {
            "steel": "#7a7d80", "steel_dark": "#4c4e50", "gold": "#a88a42", "cloth": "#701e1e", "cape": "#2e1515",
            "leather": "#3f2d21", "skin": "#bc977a", "hair": "#3a2a20", "heraldry": "#2a2f3a", "wood": "#4a3626",
            "fur": "#5c5955", "fur_light": "#8f8a82", "fur_dark": "#34312e", "eye": "#ff5a24", "nose": "#0a0a0a",
            "mouth": "#2a0808", "bone": "#e0d6c0", "ear_in": "#8a5e56", "plate": "#141414", "plate_in": "#080808",
            "hp": "#9a2a22", "res": "#8a4a1c", "medal": "#4a1414",
        },
        "sky": ["#101010", "#262422", "#4a3e36"], "moon": "#d8483a", "moon_glow": "#a02a1a",
        "far": ["#383432", "#2a2725", "#1c1a19"], "ground": ["#2a2824", "#141311"], "path": "#4a423a",
        "fog": "#6a605a", "trunk": "#221c18", "foliage": "#0c0c0b",
    },
}

# Materials that read as metal get a specular band; fur gets strokes or hatching.
METAL = {"steel", "steel_dark", "gold"}
FUR = {"fur", "fur_light", "fur_dark"}


# --------------------------------------------------------------------------- SVG writer

def nums(d):
    v = [float(x) for x in re.findall(r"-?\d+(?:\.\d+)?", d)]
    return list(zip(v[0::2], v[1::2]))


def bounds(d):
    pts = nums(d)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    return min(xs), min(ys), max(xs), max(ys)


def scale_d(d, k):
    return re.sub(r"-?\d+(?:\.\d+)?", lambda m: "%g" % round(float(m.group()) * k, 2), d)


def scaled(shapes, k):
    out = []
    for sh in shapes:
        if sh[0] == "e":
            out.append(("e", sh[1] * k, sh[2] * k, sh[3] * k, sh[4] * k, sh[5]))
        elif sh[0] == "l":
            out.append(("l", scale_d(sh[1], k), sh[2], sh[3]))
        else:
            out.append(("s", scale_d(sh[1], k), sh[2], sh[3]))
    return out


def ellipse(cx, cy, rx, ry):
    k = 0.5523
    return ("M %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g C %g %g %g %g %g %g Z" % (
        cx + rx, cy,
        cx + rx, cy + ry * k, cx + rx * k, cy + ry, cx, cy + ry,
        cx - rx * k, cy + ry, cx - rx, cy + ry * k, cx - rx, cy,
        cx - rx, cy - ry * k, cx - rx * k, cy - ry, cx, cy - ry,
        cx + rx * k, cy - ry, cx + rx, cy - ry * k, cx + rx, cy))


class Svg:
    def __init__(self, variant):
        self.v = variant
        self.defs = []
        self.body = []
        self.n = 0
        self.box = None
        self.rng = random.Random(7)

    def uid(self, p):
        self.n += 1
        return "%s%d" % (p, self.n)

    def grow(self, b, pad):
        b = (b[0] - pad, b[1] - pad, b[2] + pad, b[3] + pad)
        if self.box is None:
            self.box = b
        else:
            self.box = (min(self.box[0], b[0]), min(self.box[1], b[1]), max(self.box[2], b[2]), max(self.box[3], b[3]))

    def col(self, mat):
        return self.v["pal"].get(mat, mat)

    def grad(self, stops, axis):
        gid = self.uid("g")
        x2, y2 = (1, 0) if axis == "v" else (0, 1)
        s = "".join('<stop offset="%g" stop-color="%s" stop-opacity="%g"/>' % (o, c, a) for o, c, a in stops)
        self.defs.append('<linearGradient id="%s" x1="0" y1="0" x2="%g" y2="%g">%s</linearGradient>' % (gid, x2, y2, s))
        return gid

    def clip(self, d):
        cid = self.uid("c")
        self.defs.append('<clipPath id="%s"><path d="%s"/></clipPath>' % (cid, d))
        return cid

    def shape(self, d, mat, axis="v", outline=True, name=None, light=1.0):
        """A filled shape lit from the upper left, in this variant's treatment. `light` < 1 dims the lit side."""
        v = self.v
        base = self.col(mat)
        style = v["key"]
        b = bounds(d)
        self.grow(b, v["outline"] + 1)
        idattr = ' id="%s"' % name if name else ""
        out = ['<g%s>' % idattr]
        hi = mix(base, v["hi"], 0.38 * light)
        sh = mix(base, v["sh"], 0.5)
        if style == "a_gilded_ink":
            stops = [(0, hi, 1), (0.2, hi, 1), (0.2, base, 1), (0.64, base, 1), (0.64, sh, 1), (1, sh, 1)]
            if mat in METAL:
                stops = [(0, mix(base, v["hi"], 0.2), 1), (0.16, mix(base, v["hi"], 0.2), 1), (0.16, mix(base, "#ffffff", 0.6), 1),
                         (0.24, mix(base, "#ffffff", 0.6), 1), (0.24, base, 1), (0.62, base, 1), (0.62, sh, 1), (1, sh, 1)]
            out.append('<path d="%s" fill="url(#%s)"/>' % (d, self.grad(stops, axis)))
        elif style == "b_oil":
            deep = mix(base, v["sh"], 0.62)
            rim = mix(base, v["rim"], 0.55)
            if mat in METAL:
                stops = [(0, mix(base, v["sh"], 0.3), 1), (0.12, base, 1), (0.3, mix(base, v["hi"], 0.55), 1),
                         (0.42, base, 1), (0.78, deep, 1), (0.9, deep, 1), (0.96, rim, 1), (1, deep, 1)]
            elif mat in FUR:
                stops = [(0, mix(base, v["hi"], 0.25), 1), (0.45, base, 1), (0.85, deep, 1), (1, mix(deep, v["rim"], 0.25), 1)]
            else:
                stops = [(0, mix(base, v["hi"], 0.3), 1), (0.35, base, 1), (0.82, deep, 1), (0.95, mix(base, v["rim"], 0.3), 1), (1, deep, 1)]
            out.append('<path d="%s" fill="url(#%s)"/>' % (d, self.grad(stops, axis)))
            # Light falls from above: a warm wash at the top, cool shade pooling at the bottom.
            over = self.grad([(0, v["hi"], 0.14), (0.5, v["hi"], 0.0), (1, v["sh"], 0.38)], "h")
            out.append('<path d="%s" fill="url(#%s)"/>' % (d, over))
            if mat in FUR:
                out.append(self._fur_strokes(d, b, mix(base, v["hi"], 0.35), 0.45))
        else:  # c_engraving
            out.append('<path d="%s" fill="%s"/>' % (d, desat(base, 0.15)))
            out.append(self._hatch(d, b, axis))
            if mat in METAL:
                x0, y0, x1, y1 = b
                cid = self.clip(d)
                if axis == "v":
                    hl = "M %g %g L %g %g" % (x0 + (x1 - x0) * 0.24, y0 + 2, x0 + (x1 - x0) * 0.24, y1 - 2)
                else:
                    hl = "M %g %g L %g %g" % (x0 + 2, y0 + (y1 - y0) * 0.26, x1 - 2, y0 + (y1 - y0) * 0.26)
                out.append('<g clip-path="url(#%s)"><path d="%s" stroke="%s" stroke-width="1.8" stroke-opacity="0.7" fill="none"/></g>'
                           % (cid, hl, v["hi"]))
        if outline:
            oc = v["outline_col"] or mix(base, "#0a0810", 0.68)
            out.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-linejoin="round"/>' % (d, oc, v["outline"]))
        out.append("</g>")
        self.body.append("".join(out))

    def _fur_strokes(self, d, b, col, alpha):
        cid = self.clip(d)
        x0, y0, x1, y1 = b
        strokes = []
        for _ in range(int((x1 - x0) * (y1 - y0) / 70) + 6):
            x = self.rng.uniform(x0, x1)
            y = self.rng.uniform(y0, y1)
            ln = self.rng.uniform(4, 9)
            strokes.append("M %.1f %.1f Q %.1f %.1f %.1f %.1f" % (x, y, x - ln * 0.5, y + ln * 0.2, x - ln, y + ln * 0.6))
        return ('<g clip-path="url(#%s)"><path d="%s" stroke="%s" stroke-width="1.1" stroke-opacity="%g" fill="none" stroke-linecap="round"/></g>'
                % (cid, " ".join(strokes), col, alpha))

    def _hatch(self, d, b, axis):
        """Diagonal hatching on the shadow side (right, or bottom), cross-hatched at the darkest edge."""
        cid = self.clip(d)
        x0, y0, x1, y1 = b
        w, h = x1 - x0, y1 - y0
        lines, cross = [], []
        step = 3.6
        t = -h
        while t < w + h:
            lines.append("M %.1f %.1f L %.1f %.1f" % (x0 + t, y1, x0 + t + h, y0))
            cross.append("M %.1f %.1f L %.1f %.1f" % (x0 + t, y0, x0 + t + h, y1))
            t += step
        if axis == "v":
            r1 = "M %g %g L %g %g L %g %g L %g %g Z" % (x0 + w * 0.55, y0 - 1, x1 + 1, y0 - 1, x1 + 1, y1 + 1, x0 + w * 0.55, y1 + 1)
            r2 = "M %g %g L %g %g L %g %g L %g %g Z" % (x0 + w * 0.8, y0 - 1, x1 + 1, y0 - 1, x1 + 1, y1 + 1, x0 + w * 0.8, y1 + 1)
        else:
            r1 = "M %g %g L %g %g L %g %g L %g %g Z" % (x0 - 1, y0 + h * 0.55, x1 + 1, y0 + h * 0.55, x1 + 1, y1 + 1, x0 - 1, y1 + 1)
            r2 = "M %g %g L %g %g L %g %g L %g %g Z" % (x0 - 1, y0 + h * 0.8, x1 + 1, y0 + h * 0.8, x1 + 1, y1 + 1, x0 - 1, y1 + 1)
        c1 = self.clip(r1)
        c2 = self.clip(r2)
        return ('<g clip-path="url(#%s)"><g clip-path="url(#%s)"><path d="%s" stroke="#000" stroke-width="1.1" stroke-opacity="0.6" fill="none"/></g>'
                '<g clip-path="url(#%s)"><path d="%s" stroke="#000" stroke-width="1.1" stroke-opacity="0.6" fill="none"/></g></g>'
                % (cid, c1, " ".join(lines), c2, " ".join(cross)))

    def line(self, d, mat, width, alpha=1.0):
        self.grow(bounds(d), width)
        col = self.col(mat)
        if width < 3:
            # Thin lines are engraved detail (seams, ridges), drawn darker than the material.
            col = mix(col, "#000000", 0.45) if self.v["key"] != "c_engraving" else "#000000"
        self.body.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g" stroke-linecap="round" stroke-linejoin="round"/>'
                         % (d, col, width, alpha))

    def flat(self, d, color, alpha=1.0):
        self.grow(bounds(d), 1)
        self.body.append('<path d="%s" fill="%s" fill-opacity="%g"/>' % (d, color, alpha))

    def raw(self, s):
        self.body.append(s)

    def write(self, path, fixed_box=None):
        x0, y0, x1, y1 = fixed_box if fixed_box else self.box
        x0, y0 = math.floor(x0), math.floor(y0)
        x1, y1 = math.ceil(x1), math.ceil(y1)
        w, h = x1 - x0, y1 - y0
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="%d %d %d %d">\n' % (w, h, x0, y0, w, h))
            f.write("<defs>%s</defs>\n" % "".join(self.defs))
            f.write("\n".join(self.body))
            f.write("\n</svg>\n")
        return [x0, y0]


# --------------------------------------------------------------------------- the hero (plate warrior, facing right)
# Each part: name -> (parent, joint position on the parent, rotation in degrees, draw order, back-side?, shapes).
# Shapes: ("s", path, material, axis) filled shape; ("l", path, material, width) line; ("e", cx, cy, rx, ry, material).

THIGH = "M -13 -4 C -14 20 -11 46 -9 64 L 9 64 C 11 44 13 20 13 -4 C 6 -9 -6 -9 -13 -4 Z"
SHIN = "M -10 0 C -10 22 -8 44 -7 60 L 7 60 C 8 44 11 22 10 0 Z"
KNEE = "M -12 -6 C -12 -14 12 -14 13 -6 C 14 4 10 10 0 11 C -10 10 -13 4 -12 -6 Z"
BOOT = "M -9 -4 L 8 -4 C 14 0 26 4 32 10 C 34 14 33 18 30 18 L -10 18 C -12 12 -11 2 -9 -4 Z"
SOLE = "M -10 14 L 32 14 L 30 18 L -10 18 Z"
UPPER_ARM = "M -10 -2 C -11 18 -9 36 -8 50 L 8 50 C 9 36 11 18 10 -2 C 4 -6 -4 -6 -10 -2 Z"
FOREARM = "M -8 0 C -8 16 -8 28 -9 36 L -12 46 L 12 46 L 9 36 C 8 28 8 16 8 0 Z"
CUFF = "M -11 38 L 11 38 L 12 46 L -12 46 Z"
FIST = "M -9 0 C -11 8 -10 17 -3 19 C 6 21 12 16 11 8 C 10 2 6 -1 0 -1 C -4 -1 -7 -1 -9 0 Z"


def leg(prefix, side_back):
    return {
        prefix + "_thigh": ("pelvis", [-8, -2] if side_back else [5, -2], 14 if side_back else -12, 4 if side_back else 12, side_back,
                            [("s", THIGH, "steel", "v")]),
        prefix + "_shin": (prefix + "_thigh", [0, 64], 6 if side_back else 14, 5 if side_back else 13, side_back,
                           [("s", SHIN, "steel", "v"), ("s", KNEE, "steel", "v"), ("l", "M -9 -2 C -4 2 4 2 10 -2", "steel", 1.4)]),
        prefix + "_boot": (prefix + "_shin", [0, 60], -20 if side_back else -2, 6 if side_back else 14, side_back,
                           [("s", BOOT, "steel", "h"), ("s", SOLE, "leather", "h")]),
    }


def arm(prefix, side_back):
    return {
        prefix + "_upper": ("torso", [-12, -90] if side_back else [10, -88], -18 if side_back else -38, 1 if side_back else 27, side_back,
                            [("s", UPPER_ARM, "steel", "v"), ("e", 0, 50, 10, 8, "steel")]),
        prefix + "_fore": (prefix + "_upper", [0, 50], -70 if side_back else -62, 2 if side_back else 29, side_back,
                           [("s", FOREARM, "steel", "v"), ("s", CUFF, "gold", "h")]),
        prefix + "_hand": (prefix + "_fore", [0, 46], 0, 3 if side_back else 31, side_back,
                           [("s", FIST, "leather", "v"), ("l", "M -5 7 L 9 7", "leather", 1.2), ("l", "M -5 12 L 9 12", "leather", 1.2)]),
    }


HERO = {"pelvis": ("", [0, -139], 0, 0, False, [])}
HERO["torso"] = ("pelvis", [0, 0], 3, 10, False, [
    ("s", "M -22 -98 C -30 -84 -31 -56 -25 -34 C -22 -20 -20 -8 -18 0 L 19 0 C 22 -8 27 -20 31 -36 C 37 -60 34 -86 25 -98 C 10 -105 -8 -105 -22 -98 Z", "steel", "v"),
    ("l", "M 15 -96 C 24 -76 25 -50 16 -24", "steel", 1.6),
    ("l", "M -24 -30 C -8 -26 12 -26 28 -33", "steel", 1.4),
    ("l", "M -21 -16 C -6 -12 12 -12 24 -18", "steel", 1.4),
    ("s", "M -20 -8 C -4 -5 10 -5 21 -9 L 21 2 C 10 6 -4 6 -20 3 Z", "leather", "h"),
    ("s", "M 6 -8 L 14 -8 L 14 4 L 6 4 Z", "gold", "h"),
    ("s", "M -15 -104 C -6 -110 8 -110 17 -104 L 19 -95 C 7 -99 -7 -99 -17 -95 Z", "gold", "h"),
])
HERO["cape"] = ("torso", [-14, -100], 0, 0, False, [
    ("s", "M 4 0 C -4 30 -22 84 -42 150 C -34 158 -14 162 6 158 C 12 120 16 60 18 4 C 14 0 8 -2 4 0 Z", "cape", "v"),
    ("l", "M 2 22 C -6 60 -16 110 -26 150", "cape", 1.6),
])
HERO["tabard"] = ("torso", [0, 2], 0, 16, False, [
    ("s", "M -15 0 L 19 0 C 21 18 22 36 19 54 C 12 50 6 50 2 56 C -2 50 -8 50 -14 54 C -17 36 -17 18 -15 0 Z", "cloth", "v"),
    ("s", "M -15 46 C -8 44 -2 46 2 50 C 6 46 12 44 20 46 L 19 54 C 12 50 6 50 2 56 C -2 50 -8 50 -14 54 Z", "gold", "h"),
    ("s", "M 2 12 L 8 20 L 2 28 L -4 20 Z", "gold", "v"),
])
HERO["head"] = ("torso", [2, -104], -3, 20, False, [
    ("s", "M -8 6 L 8 6 L 9 -14 L -7 -14 Z", "skin", "v"),
    ("s", "M -16 -36 C -18 -54 -6 -64 6 -62 C 18 -60 24 -50 23 -42 L 28 -36 C 29 -34 27 -32 24 -32 L 23 -27 C 22 -20 18 -15 10 -13 C 0 -11 -12 -15 -16 -24 C -18 -28 -17 -32 -16 -36 Z", "skin", "v"),
    ("s", "M -4 -40 C -9 -42 -11 -35 -8 -31 C -6 -28 -3 -29 -2 -33 Z", "skin", "v"),
    ("s", "M 3 -23 C 10 -25 17 -26 23 -28 C 23 -18 17 -8 7 -6 C -3 -5 -11 -10 -14 -21 C -8 -19 -3 -21 3 -23 Z", "hair", "v"),
    ("s", "M 11 -29 C 16 -31 22 -31 26 -29 C 22 -26 16 -26 11 -27 Z", "hair", "h"),
    ("e", 15, -41, 2.4, 1.8, "#1a1210"),
    ("l", "M 10 -46 C 14 -48 18 -48 22 -46", "hair", 2.4),
    ("s", "M -21 -40 C -24 -60 -10 -74 5 -74 C 19 -74 29 -62 27 -43 C 18 -48 -8 -48 -21 -40 Z", "steel", "v"),
    ("s", "M -23 -41 C -10 -48 16 -48 29 -44 L 29 -38 C 16 -42 -10 -42 -23 -35 Z", "gold", "h"),
    ("s", "M 19 -44 L 24 -44 L 23 -28 L 20 -28 Z", "steel", "v"),
    ("l", "M -8 -71 C 6 -76 18 -70 24 -56", "steel", 1.5),
])
HERO.update(leg("back_leg", True))
HERO.update(leg("front_leg", False))
HERO.update(arm("back_arm", True))
HERO.update(arm("front_arm", False))
HERO["front_pauldron"] = ("front_arm_upper", [0, 0], 30, 32, False, [
    ("s", "M -14 10 L 12 12 C 16 14 18 18 16 24 L -12 22 C -15 18 -16 14 -14 10 Z", "steel", "h"),
    ("s", "M -18 -6 C -18 -20 -4 -26 8 -24 C 20 -22 26 -12 24 2 C 22 10 16 14 10 14 L -14 12 C -18 8 -19 2 -18 -6 Z", "steel", "v"),
    ("s", "M -15 9 C -6 12 6 13 13 13 L 12 16 C 4 16 -6 15 -15 13 Z", "gold", "h"),
])
HERO["sword"] = ("front_arm_hand", [1, 9], 109, 30, False, [
    ("s", "M -5 -12 L -5 -118 L 0 -132 L 5 -118 L 5 -12 Z", "steel", "v"),
    ("l", "M 0 -16 L 0 -112", "steel", 1.6),
    ("s", "M -3 -8 L 3 -8 L 3 12 L -3 12 Z", "leather", "v"),
    ("s", "M -18 -12 C -18 -16 -14 -16 -12 -13 L 12 -13 C 14 -16 18 -16 18 -12 L 16 -8 L -16 -8 Z", "gold", "h"),
    ("e", 0, 16, 5, 5, "gold"),
])
HERO["shield"] = ("back_arm_hand", [2, 8], 80, 26, False, scaled([
    ("s", "M -22 -46 L 22 -46 C 24 -10 18 22 0 50 C -18 22 -24 -10 -22 -46 Z", "heraldry", "v"),
    ("s", "M -14 -10 L 0 4 L 14 -10 L 14 0 L 0 14 L -14 0 Z", "gold", "v"),
    ("e", 0, -27, 6, 6, "gold"),
    ("l", "M -22 -46 L 22 -46 C 24 -10 18 22 0 50 C -18 22 -24 -10 -22 -46 Z", "gold", 4.5),
], 1.15))

# --------------------------------------------------------------------------- the wolf (facing right; mirrored in battle)

WOLF_FRONT_LEG = ("M -16 -22 C -18 0 -12 24 -8 44 L -7 62 L -8 88 C -9 94 -3 98 6 98 L 16 98 C 18 94 14 91 8 89 "
                  "L 7 62 C 10 44 14 20 14 -22 C 6 -28 -8 -28 -16 -22 Z")
WOLF_BACK_LEG = ("M -24 -26 C -30 -4 -22 22 -4 38 L 2 50 L -2 88 C -4 94 2 98 9 98 L 19 98 C 21 94 17 91 11 89 "
                 "L 14 50 C 18 36 22 10 18 -26 C 6 -34 -14 -34 -24 -26 Z")

WOLF = {"root": ("", [0, -98], 0, 0, False, [])}
WOLF["body"] = ("root", [0, 0], 0, 5, False, [
    ("s", "M -84 -14 C -88 -34 -72 -48 -48 -48 C -20 -48 8 -56 30 -62 C 48 -70 66 -82 82 -66 C 92 -50 90 -20 80 4 "
          "C 74 22 64 34 52 36 C 40 36 32 30 26 22 C 14 12 -6 8 -24 12 C -44 16 -64 20 -76 10 C -82 4 -84 -4 -84 -14 Z", "fur", "h"),
    ("s", "M -64 12 C -44 16 -24 10 -8 8 C 8 8 20 16 30 26 L 24 32 L 18 24 L 10 30 L 4 20 L -6 26 L -12 16 L -22 22 "
          "L -30 16 L -40 22 L -46 16 L -56 20 Z", "fur_light", "h"),
    ("s", "M 62 -76 C 78 -80 92 -64 92 -42 C 92 -18 84 8 70 26 L 64 16 L 56 22 L 58 10 L 48 12 L 56 0 L 46 -4 L 56 -14 "
          "L 48 -22 L 58 -30 L 50 -40 L 62 -46 Z", "fur_light", "v"),
    ("s", "M -44 -47 L -38 -56 L -30 -48 L -22 -59 L -14 -50 L -4 -62 L 2 -53 L 12 -66 L 18 -58 L 28 -70 L 34 -62 L 44 -76 "
          "L 50 -70 C 36 -60 14 -52 -44 -47 Z", "fur_dark", "h"),
])
WOLF["tail"] = ("body", [-80, -30], -10, 1, False, [
    ("s", "M 4 -6 C -20 -4 -46 8 -66 34 C -60 38 -52 38 -46 34 L -48 44 C -36 40 -26 30 -20 22 C -10 10 0 6 8 6 Z", "fur", "h"),
])
WOLF["head"] = ("body", [78, -62], 12, 8, False, scaled([
    ("s", "M 0 -30 L 4 -54 L 18 -34 Z", "fur_dark", "v"),
    ("s", "M 4 -34 L 6 -46 L 13 -35 Z", "ear_in", "v"),
    ("s", "M 38 2 L 60 -2 C 58 4 50 10 38 12 C 32 12 30 6 38 2 Z", "fur", "h"),
    ("s", "M -16 -6 C -18 -26 -4 -38 12 -36 C 22 -34 30 -28 36 -22 L 60 -16 C 66 -14 68 -8 64 -4 L 44 0 "
          "C 36 6 26 10 14 10 C 0 10 -12 6 -16 -6 Z", "fur", "h"),
    ("s", "M 36 -1 L 62 -5 L 60 -1 L 38 4 Z", "mouth", "h"),
    ("s", "M 46 -3 L 48 3 L 50 -3 Z", "bone", "v"),
    ("s", "M 54 -4 L 55.5 1 L 57 -4 Z", "bone", "v"),
    ("s", "M 43 4 L 45 -1 L 47 4 Z", "bone", "v"),
    ("s", "M -16 -6 L -22 2 L -12 2 L -16 10 L -6 6 L -4 12 L 4 8 C -6 6 -14 2 -16 -6 Z", "fur_light", "v"),
    ("e", 63, -10, 4, 3, "nose"),
    ("e", 24, -22, 4, 2.6, "eye"),
    ("l", "M 15 -27 C 21 -31 28 -30 33 -25", "fur_dark", 2.2),
], 1.35))
WOLF["far_front_leg"] = ("body", [44, 2], 8, 2, True, [("s", WOLF_FRONT_LEG, "fur", "v")])
WOLF["far_back_leg"] = ("body", [-66, 0], -6, 2, True, [("s", WOLF_BACK_LEG, "fur", "v")])
WOLF["near_front_leg"] = ("body", [56, 4], -4, 6, False, [("s", WOLF_FRONT_LEG, "fur", "v")])
WOLF["near_back_leg"] = ("body", [-54, 2], 4, 6, False, [("s", WOLF_BACK_LEG, "fur", "v")])


def build_rig(variant, rig, folder):
    parts = []
    for name, (parent, at, rot, z, back, shapes) in rig.items():
        entry = {"name": name, "parent": parent, "at": at, "rot": rot, "z": z, "back": back, "file": "", "origin": [0, 0]}
        if shapes:
            svg = Svg(variant)
            for sh in shapes:
                if sh[0] == "s":
                    svg.shape(sh[1], sh[2], sh[3], name=None)
                elif sh[0] == "l":
                    svg.line(sh[1], sh[2], sh[3])
                elif sh[0] == "e":
                    _, cx, cy, rx, ry, mat = sh
                    d = ellipse(cx, cy, rx, ry)
                    if mat.startswith("#"):
                        svg.flat(d, mat)
                        svg.flat(ellipse(cx + rx * 0.35, cy - ry * 0.35, rx * 0.3, ry * 0.3), "#ffffff", 0.8)
                    elif mat == "eye":
                        # A glowing eye: soft halo, then the bright iris.
                        svg.flat(ellipse(cx, cy, rx * 2.6, ry * 2.6), svg.col("eye"), 0.18)
                        svg.flat(d, svg.col("eye"))
                        svg.flat(ellipse(cx + rx * 0.3, cy, rx * 0.35, ry * 0.7), "#1a0a00")
                    else:
                        svg.shape(d, mat, "v")
            entry["file"] = "%s/%s.svg" % (folder, name)
            entry["origin"] = svg.write(os.path.join(ROOT, variant["key"], folder, name + ".svg"))
        parts.append(entry)
    return parts


# --------------------------------------------------------------------------- backdrop: a forest road at dusk

def tree_line(rng, y_base, amp, step, w, kind_mix):
    pts = ["M -20 %g" % (y_base + 200)]
    x = -20
    pts.append("L -20 %g" % y_base)
    while x < w + 20:
        if rng.random() < kind_mix:
            # a pine: a narrow spike
            h = amp * rng.uniform(0.7, 1.3)
            pts.append("L %.1f %.1f L %.1f %.1f L %.1f %.1f" % (x + step * 0.2, y_base - h * 0.4, x + step * 0.5, y_base - h, x + step * 0.8, y_base - h * 0.4))
        else:
            # a broadleaf: a rounded crown
            h = amp * rng.uniform(0.5, 0.9)
            pts.append("Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f %.1f" % (x + step * 0.1, y_base - h, x + step * 0.5, y_base - h * 1.05,
                                                                     x + step * 0.9, y_base - h, x + step, y_base - h * 0.3))
        x += step * rng.uniform(0.8, 1.2)
        pts.append("L %.1f %g" % (x, y_base - amp * 0.2))
    pts.append("L %g %g Z" % (w + 20, y_base + 200))
    return " ".join(pts)


def backdrop(variant):
    v = variant
    w, h = 1280, 720
    s = Svg(v)
    rng = random.Random(11)
    horizon = 430
    sky = s.grad([(0, v["sky"][0], 1), (0.6, v["sky"][1], 1), (1, v["sky"][2], 1)], "h")
    s.raw('<rect x="0" y="0" width="%d" height="%d" fill="url(#%s)"/>' % (w, horizon + 40, sky))
    # The moon and its halo.
    gid = s.uid("r")
    s.defs.append('<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="0.55"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>'
                  % (gid, v["moon_glow"], v["moon_glow"]))
    s.raw('<circle cx="960" cy="130" r="230" fill="url(#%s)"/>' % gid)
    s.raw('<circle cx="960" cy="130" r="44" fill="%s"/>' % v["moon"])
    if v["key"] != "c_engraving":
        s.raw('<circle cx="948" cy="120" r="40" fill="%s" fill-opacity="0.12"/>' % v["sky"][0])
    # Three ranks of forest, hazier with distance.
    for i, (yb, amp, step, col) in enumerate([(horizon - 20, 70, 46, v["far"][0]), (horizon + 5, 110, 60, v["far"][1]), (horizon + 35, 150, 80, v["far"][2])]):
        d = tree_line(rng, yb, amp, step, w, 0.65)
        s.raw('<path d="%s" fill="%s"/>' % (d, col))
        if v["key"] == "c_engraving" and i == 2:
            s.raw('<path d="%s" fill="none" stroke="#000" stroke-width="2"/>' % d)
    # Mist lying in the valley.
    fog = s.grad([(0, v["fog"], 0), (0.5, v["fog"], 0.28), (1, v["fog"], 0)], "h")
    s.raw('<rect x="0" y="%d" width="%d" height="120" fill="url(#%s)"/>' % (horizon - 50, w, fog))
    # Ground and the road the fighters stand on.
    ground = "M -10 %d C 300 %d 900 %d 1290 %d L 1290 730 L -10 730 Z" % (horizon + 40, horizon + 30, horizon + 50, horizon + 36)
    gg = s.grad([(0, v["ground"][0], 1), (1, v["ground"][1], 1)], "h")
    s.raw('<path d="%s" fill="url(#%s)"/>' % (ground, gg))
    road = "M -10 560 C 300 540 900 540 1290 556 L 1290 640 C 900 626 300 630 -10 650 Z"
    rg = s.grad([(0, mix(v["path"], v["hi"], 0.12), 1), (1, mix(v["path"], v["sh"], 0.35), 1)], "h")
    s.raw('<path d="%s" fill="url(#%s)"/>' % (road, rg))
    if v["key"] == "c_engraving":
        s.raw(s._hatch(ground, (0, horizon + 30, 1280, 730), "h"))
    # Stones along the road.
    for x, y, r in [(180, 600, 10), (560, 646, 7), (720, 560, 6), (1010, 610, 11), (1150, 570, 8), (330, 556, 5)]:
        s.shape(ellipse(x, y, r * 1.4, r), mix(v["path"], "#808080", 0.3), "h")
    # Shafts of moonlight.
    shaft = s.grad([(0, v["moon_glow"], 0.16), (1, v["moon_glow"], 0)], "h")
    for x0 in (700, 860):
        s.raw('<path d="M %d 0 L %d 0 L %d 620 L %d 620 Z" fill="url(#%s)"/>' % (x0, x0 + 70, x0 - 140, x0 - 320, shaft))
    # Framing trunks and hanging leaves.
    s.shape("M 20 -10 L 120 -10 C 112 120 104 300 116 520 C 130 560 150 580 170 600 L -10 610 L -10 -10 Z", v["trunk"], "v", light=0.25)
    s.shape("M 1180 -10 L 1290 -10 L 1290 620 L 1120 610 C 1150 580 1170 540 1176 480 C 1186 320 1176 120 1180 -10 Z", v["trunk"], "v", light=0.25)
    leaves = []
    for i in range(46):
        x = rng.uniform(-20, 1300)
        if 230 < x < 1060:
            continue
        y = rng.uniform(-30, 90)
        r = rng.uniform(30, 70)
        leaves.append(ellipse(x, y, r, r * 0.6))
    s.raw('<path d="%s" fill="%s"/>' % (" ".join(leaves), v["foliage"]))
    # Ferns along the bottom edge.
    ferns = []
    for i in range(60):
        x = rng.uniform(-20, 1300)
        hh = rng.uniform(20, 60)
        ferns.append("M %.1f 730 Q %.1f %.1f %.1f %.1f Q %.1f %.1f %.1f 730 Z" % (x - 8, x - 4, 730 - hh, x + rng.uniform(-10, 10), 730 - hh * 1.1, x + 4, 730 - hh * 0.4, x + 8))
    s.raw('<path d="%s" fill="%s"/>' % (" ".join(ferns), v["foliage"]))
    # Vignette.
    vg = s.uid("r")
    s.defs.append('<radialGradient id="%s" cx="0.5" cy="0.55" r="0.75"><stop offset="0.55" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity="0.65"/></radialGradient>' % vg)
    s.raw('<rect x="0" y="0" width="%d" height="%d" fill="url(#%s)"/>' % (w, h, vg))
    s.write(os.path.join(ROOT, v["key"], "backdrop.svg"), (0, 0, w, h))


# --------------------------------------------------------------------------- skill icons

ICON_FRAME = "M 6 2 L 58 2 C 60 2 62 4 62 6 L 62 58 C 62 60 60 62 58 62 L 6 62 C 4 62 2 60 2 58 L 2 6 C 2 4 4 2 6 2 Z"
ICON_INNER = "M 8 8 L 56 8 L 56 56 L 8 56 Z"


def sun_rays():
    out = []
    for i in range(8):
        a = i * math.pi / 4
        p1 = (32 + math.cos(a - 0.18) * 13, 32 + math.sin(a - 0.18) * 13)
        p2 = (32 + math.cos(a) * 23, 32 + math.sin(a) * 23)
        p3 = (32 + math.cos(a + 0.18) * 13, 32 + math.sin(a + 0.18) * 13)
        out.append("M %.1f %.1f L %.1f %.1f L %.1f %.1f Z" % (p1 + p2 + p3))
    return " ".join(out)


ICONS = {
    "strike": ("#33414f", [("s", "M 49 9 L 55 9 L 55 15 L 28 44 L 22 40 Z", "steel", "v"),
                           ("s", "M 15 37 L 20 33 L 33 46 L 29 50 Z", "gold", "h"),
                           ("s", "M 21 45 L 25 49 L 15 58 L 11 54 Z", "leather", "v"),
                           ("e", 11, 56, 4, 4, "gold")]),
    "fireball": ("#4a1408", [("s", "M 32 6 C 40 18 50 26 48 40 C 46 52 38 58 32 58 C 22 58 14 50 16 38 C 17 30 22 26 24 18 C 28 24 28 30 32 32 C 34 24 34 14 32 6 Z", "#e2581c", "v"),
                             ("s", "M 32 30 C 38 38 42 44 40 50 C 38 55 34 57 31 57 C 26 57 22 52 24 46 C 25 42 28 40 29 36 C 31 40 32 42 33 42 C 34 38 34 34 32 30 Z", "#ffd04a", "v")]),
    "shield_wall": ("#16243a", [("s", "M 14 12 L 50 12 C 52 30 46 46 32 56 C 18 46 12 30 14 12 Z", "heraldry", "v"),
                                ("s", "M 29 18 L 35 18 L 35 30 L 44 30 L 44 36 L 35 36 L 35 50 L 29 50 L 29 36 L 20 36 L 20 30 L 29 30 Z", "gold", "v")]),
    "consecration": ("#3a2c0c", [("s", sun_rays(), "gold", "v"), ("e", 32, 32, 10, 10, "gold")]),
    "rend": ("#2a0a0a", [("s", "M 32 8 C 38 20 48 30 48 42 C 48 52 40 58 32 58 C 24 58 16 52 16 42 C 16 30 26 20 32 8 Z", "#a3161a", "v"),
                         ("s", "M 24 40 C 24 34 27 30 29 28 C 28 33 28 38 30 42 Z", "#ff9a8a", "v")]),
}


def icons(variant):
    v = variant
    for name, (bg, shapes) in ICONS.items():
        s = Svg(v)
        s.shape(ICON_FRAME, "steel_dark" if v["key"] != "a_gilded_ink" else "gold", "h", outline=True)
        rid = s.uid("r")
        s.defs.append('<radialGradient id="%s" cx="0.4" cy="0.35" r="0.8"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>'
                      % (rid, mix(bg, "#ffffff", 0.18), mix(bg, "#000000", 0.6)))
        s.raw('<path d="%s" fill="url(#%s)"/>' % (ICON_INNER, rid))
        if v["key"] == "b_oil":
            gid = s.uid("r")
            s.defs.append('<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="0.5"/><stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>'
                          % (gid, mix(bg, "#ffd9a0", 0.6), bg))
            s.raw('<circle cx="32" cy="32" r="26" fill="url(#%s)"/>' % gid)
        for sh in shapes:
            if sh[0] == "s":
                s.shape(sh[1], sh[2], sh[3])
            else:
                s.shape(ellipse(sh[1], sh[2], sh[3], sh[4]), sh[5], "v")
        s.raw('<path d="%s" fill="none" stroke="#000" stroke-opacity="0.55" stroke-width="2"/>' % ICON_INNER)
        s.write(os.path.join(ROOT, v["key"], "icons", name + ".svg"), (0, 0, 64, 64))
    return list(ICONS.keys())


# --------------------------------------------------------------------------- nameplate

def nameplate(variant):
    v = variant
    s = Svg(v)
    s.shape("M 12 4 L 418 4 L 426 12 L 426 92 L 418 100 L 12 100 L 4 92 L 4 12 Z", "plate", "h")
    s.raw('<path d="M 96 14 L 414 14 L 414 90 L 96 90 Z" fill="%s" fill-opacity="0.85"/>' % s.col("plate_in"))
    s.shape("M 14 10 L 20 4 L 26 10 L 20 16 Z", "gold", "v")
    s.shape("M 404 10 L 410 4 L 416 10 L 410 16 Z", "gold", "v")
    s.shape("M 404 94 L 410 88 L 416 94 L 410 100 Z", "gold", "v")
    s.shape(ellipse(50, 52, 42, 42), "gold", "v")
    s.shape(ellipse(50, 52, 33, 33), "medal", "v")
    s.raw('<path d="M 104 48 L 406 48 L 406 66 L 104 66 Z" fill="#0a0706"/>')
    hp = s.grad([(0, mix(s.col("hp"), "#ffffff", 0.25), 1), (0.5, s.col("hp"), 1), (1, mix(s.col("hp"), "#000000", 0.4), 1)], "h")
    s.raw('<path d="M 104 48 L 336 48 L 336 66 L 104 66 Z" fill="url(#%s)"/>' % hp)
    s.raw('<path d="M 104 72 L 406 72 L 406 84 L 104 84 Z" fill="#0a0706"/>')
    rs = s.grad([(0, mix(s.col("res"), "#ffffff", 0.25), 1), (1, mix(s.col("res"), "#000000", 0.3), 1)], "h")
    s.raw('<path d="M 104 72 L 290 72 L 290 84 L 104 84 Z" fill="url(#%s)"/>' % rs)
    if v["key"] == "c_engraving":
        s.raw('<path d="M 104 48 L 406 48 L 406 66 L 104 66 Z M 104 72 L 406 72 L 406 84 L 104 84 Z" fill="none" stroke="#000" stroke-width="2.5"/>')
    else:
        s.raw('<path d="M 104 48 L 406 48 L 406 66 L 104 66 Z M 104 72 L 406 72 L 406 84 L 104 84 Z" fill="none" stroke="%s" stroke-width="1.5"/>' % s.col("gold"))
    s.write(os.path.join(ROOT, v["key"], "nameplate.svg"), (0, 0, 430, 104))


def main():
    for key, v in VARIANTS.items():
        v["key"] = key
        manifest = {
            "title": v["title"], "blurb": v["blurb"], "back_tint": v["back_tint"],
            "hero": build_rig(v, HERO, "hero"), "wolf": build_rig(v, WOLF, "wolf"),
            "icons": icons(v), "backdrop": "backdrop.svg", "nameplate": "nameplate.svg",
        }
        backdrop(v)
        nameplate(v)
        with open(os.path.join(ROOT, key, "manifest.json"), "w") as f:
            json.dump(manifest, f, indent=1)
        print("wrote", key)
    # Keep Godot's importer out of the source art; the style board reads the SVGs directly.
    open(os.path.join(ROOT, ".gdignore"), "w").close()


if __name__ == "__main__":
    main()
