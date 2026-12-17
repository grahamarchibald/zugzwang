#!/usr/bin/env python3
"""Writes the skill icons in the game's art style (B · Oil Painting, see docs/ART.md):

    python3 tools/make_icons.py            # regenerate art/icons/*.svg and bundle them
    python3 tools/make_icons.py --bundle   # only re-bundle (after editing an SVG by hand)

- art/icons/<glyph>.svg   one 64 x 64 icon per glyph (the editable source)
- assets/art/icons.json   the same SVGs, which the game reads (scripts/ui/skill_icon.gd)

Skills map to glyphs in SkillIcon.GLYPHS (several skills can share one). Each icon is a steel frame, a dark ground
lit from the upper left in the glyph's colour family, and the glyph painted with the same shading as the figures.
"""
import json
import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from make_art import Svg, fixed, ellipse, mixhex  # noqa: E402  (shared SVG writer and B shading)

SRC = os.path.join(HERE, "..", "art", "icons")
OUT = os.path.join(HERE, "..", "assets", "art", "icons.json")

FRAME = "M 6 2 L 58 2 C 60 2 62 4 62 6 L 62 58 C 62 60 60 62 58 62 L 6 62 C 4 62 2 60 2 58 L 2 6 C 2 4 4 2 6 2 Z"
INNER = "M 7 7 L 57 7 L 57 57 L 7 57 Z"

STEEL = fixed("#b4bec8")
STEEL_D = fixed("#7d8894")
GOLD = fixed("#d4a23f")
LEATHER = fixed("#5a3a24")
WOOD = fixed("#7a5230")
BONE = fixed("#e6dcc2")
DARK = fixed("#1e1410")
RED = fixed("#b0201c")
EMBER = fixed("#e2581c")
FLAME = fixed("#ffd04a")
ICE = fixed("#a8d8f0")
ICE_D = fixed("#5f9cc0")
ARCANE = fixed("#b07cf0")
HOLY = fixed("#f5cf62")
GREEN = fixed("#62c25a")
STONE = fixed("#968a78")
BLUE = fixed("#2f5a8a")

# Ground colours by family.
BG = {"steel": "#33414f", "fire": "#4a1408", "frost": "#123a52", "holy": "#3a2c0c", "arcane": "#2a1640",
      "life": "#123418", "blood": "#2a0a0a", "earth": "#33281c", "guard": "#16243a"}


def poly(pts):
    return "M " + " L ".join("%.1f %.1f" % p for p in pts) + " Z"


PAIR = re.compile(r"(-?\d+(?:\.\d+)?)[ ,]+(-?\d+(?:\.\d+)?)")


def rot(d, deg, cx=32.0, cy=32.0):
    """Rotates every point of a path made of M/L/C/Q/Z commands (no arcs) about (cx, cy)."""
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)

    def turn(m):
        x, y = float(m.group(1)) - cx, float(m.group(2)) - cy
        return "%.2f %.2f" % (cx + x * ca - y * sa, cy + x * sa + y * ca)
    return PAIR.sub(turn, d)


def shift(d, dx, dy):
    return PAIR.sub(lambda m: "%.2f %.2f" % (float(m.group(1)) + dx, float(m.group(2)) + dy), d)


def star(cx, cy, n, r1, r2, a0=-90.0):
    pts = []
    for i in range(n * 2):
        a = math.radians(a0 + i * 180.0 / n)
        r = r1 if i % 2 == 0 else r2
        pts.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return poly(pts)


def circle(cx, cy, r):
    return ellipse(cx, cy, r, r)


# Glyph shapes: ("s", path, mat, axis, kind) filled and shaded; ("e", cx, cy, rx, ry, mat, kind);
# ("f", path, colour, alpha) flat; ("l", path, mat, width, alpha) stroke; ("glow", cx, cy, r, colour) soft halo.
SWORD = [("s", "M 47 10 L 54 10 L 54 17 L 28 43 L 21 36 Z", STEEL, "v", "metal"),
         ("l", "M 50 14 L 25 39", STEEL_D, 1.2, 0.8),
         ("s", "M 15 35 L 19 31 L 33 45 L 29 49 Z", GOLD, "h", "metal"),
         ("s", "M 21 43 L 25 47 L 17 55 L 13 51 Z", LEATHER, "v"),
         ("e", 14, 54, 3.8, 3.8, GOLD, "metal")]

DAGGER = [("s", "M 30 34 L 30 12 L 32 7 L 34 12 L 34 34 Z", STEEL, "v", "metal"),
          ("s", "M 25 34 L 39 34 L 39 37 L 25 37 Z", GOLD, "h", "metal"),
          ("s", "M 30.5 37 L 33.5 37 L 33.5 48 L 30.5 48 Z", LEATHER, "v"),
          ("e", 32, 49.5, 2.6, 2.6, GOLD, "metal")]


def turned(shapes, deg, dx=0.0, dy=0.0):
    out = []
    for sh in shapes:
        if sh[0] == "e":
            cx, cy = sh[1] - 32, sh[2] - 32
            a = math.radians(deg)
            out.append(("e", 32 + cx * math.cos(a) - cy * math.sin(a) + dx, 32 + cx * math.sin(a) + cy * math.cos(a) + dy) + sh[3:])
        else:
            out.append((sh[0], shift(rot(sh[1], deg), dx, dy)) + sh[2:])
    return out


def sun_rays(r0=13, r1=23):
    out = []
    for i in range(8):
        a = i * math.pi / 4
        p1 = (32 + math.cos(a - 0.18) * r0, 32 + math.sin(a - 0.18) * r0)
        p2 = (32 + math.cos(a) * r1, 32 + math.sin(a) * r1)
        p3 = (32 + math.cos(a + 0.18) * r0, 32 + math.sin(a + 0.18) * r0)
        out.append(poly([p1, p2, p3]))
    return " ".join(out)


def snowflake():
    out = []
    arm = "M 32 9 L 34.2 20 L 32 31 L 29.8 20 Z"
    for i in range(6):
        out.append(("s", rot(arm, i * 60), ICE, "v", "metal"))
        out.append(("l", rot("M 27 16 L 32 20 L 37 16", i * 60), ICE, 2.2, 1.0))
    out.append(("e", 32, 32, 4.5, 4.5, ICE, "metal"))
    return out


def whirl():
    blade = "M 32 9 C 44 9 53 17 55 28 C 49 22 41 20 33 21 Z"
    out = [("l", "M 14 44 A 20 20 0 0 1 20 16", GOLD, 1.5, 0.5)]
    for i in range(3):
        out.append(("s", rot(blade, i * 120), STEEL, "v", "metal"))
    out.append(("e", 32, 32, 6, 6, GOLD, "metal"))
    return out


def hexagon(r, cx=32, cy=32):
    return poly([(cx + math.cos(math.radians(30 + 60 * i)) * r, cy + math.sin(math.radians(30 + 60 * i)) * r) for i in range(6)])


ICONS = {
    "sword": ("steel", SWORD),
    "daggers": ("steel", turned(DAGGER, -32, -6, 2) + turned(DAGGER, 32, 6, 2)),
    "axe": ("steel", [("s", "M 17 55 L 13 51 L 41 19 L 45 23 Z", WOOD, "v"),
                      ("s", "M 37 13 L 45 9 C 53 11 57 18 55 28 L 49 31 L 44 26 L 40 22 Z", STEEL, "v", "metal"),
                      ("l", "M 46 12 C 52 15 54 21 53 27", fixed("#eef4fa"), 1.6, 0.7),
                      ("s", "M 36 20 L 29 20 L 34 15 Z", STEEL_D, "v", "metal")]),
    "hammer": ("holy", turned([("s", "M 30 26 L 34 26 L 34 55 L 30 55 Z", WOOD, "v"),
                               ("s", "M 16 12 L 48 12 C 50 12 51 13 51 15 L 51 25 C 51 27 50 28 48 28 L 16 28 C 14 28 13 27 13 25 "
                                     "L 13 15 C 13 13 14 12 16 12 Z", GOLD, "h", "metal"),
                               ("l", "M 17 16 L 47 16", fixed("#fff2c0"), 1.4, 0.6),
                               ("e", 32, 55, 3.6, 2.6, GOLD, "metal")], -28)),
    "pick": ("earth", turned([("s", "M 30 22 L 34 22 L 34 56 L 30 56 Z", WOOD, "v"),
                              ("s", "M 8 26 C 16 16 26 13 32 13 C 38 13 48 16 56 26 C 46 21 38 20 32 20 C 26 20 18 21 8 26 Z",
                               STEEL, "h", "metal")], -30)),
    "charge": ("fire", [("l", "M 8 22 L 20 22 M 6 32 L 20 32 M 8 42 L 20 42", fixed("#f0b070"), 2.4, 0.6),
                        ("s", "M 18 24 L 36 24 L 36 13 L 57 32 L 36 51 L 36 40 L 18 40 Z", fixed("#e0903c"), "h", "metal")]),
    "bleed": ("blood", [("s", "M 32 8 C 38 20 48 30 48 42 C 48 52 40 58 32 58 C 24 58 16 52 16 42 C 16 30 26 20 32 8 Z", RED, "v"),
                        ("f", "M 24 40 C 24 34 27 30 29 28 C 28 33 28 38 30 42 Z", "#ff9a8a", 0.8),
                        ("l", "M 11 18 L 21 12 M 43 12 L 53 18", fixed("#e06050"), 2.0, 0.7)]),
    "claw": ("blood", [("s", "M %d 10 C %d 22 %d 36 %d 54 C %d 40 %d 26 %d 14 Z" % (14 + 12 * i, 22 + 12 * i, 26 + 12 * i, 26 + 12 * i,
                                                                                23 + 12 * i, 17 + 12 * i, 10 + 12 * i), BONE, "v")
                       for i in range(3)] + [("l", "M 16 18 L 22 30 M 28 18 L 34 30 M 40 18 L 46 30", RED, 1.4, 0.7)]),
    "horn": ("steel", [("s", "M 8 44 C 21 45 32 37 39 13 L 57 24 C 45 45 27 54 9 51 Z", BONE, "h"),
                       ("s", rot(ellipse(48, 18.5, 10.5, 4.5), 31, 48, 18.5), DARK, "v"),
                       ("s", "M 8 44 L 9 51 L 4 50 L 4 45 Z", GOLD, "v", "metal"),
                       ("l", "M 21 43 L 23 51 M 31 38 L 35 47", GOLD, 3.2, 1.0),
                       ("l", "M 55 8 Q 60 12 60 19 M 50 4 Q 58 5 62 12", fixed("#f0d080"), 2.0, 0.7)]),
    "skull": ("blood", [("e", 32, 27, 15.5, 14.5, BONE),
                        ("s", "M 23 34 L 41 34 L 39.5 47 C 36 50 28 50 24.5 47 Z", BONE, "v"),
                        ("e", 26, 28, 4.6, 5.2, DARK), ("e", 38, 28, 4.6, 5.2, DARK),
                        ("f", "M 32 34 L 29.5 39.5 L 34.5 39.5 Z", "#1e1410", 1.0),
                        ("l", "M 28 43 L 28 48 M 32 43 L 32 49 M 36 43 L 36 48", DARK, 1.2, 0.8)]),
    "whirl": ("steel", whirl()),
    "heal": ("life", [("glow", 32, 32, 24, "#bfffa0"),
                      ("s", "M 27 11 L 37 11 L 37 27 L 53 27 L 53 37 L 37 37 L 37 53 L 27 53 L 27 37 L 11 37 L 11 27 L 27 27 Z", GREEN, "v"),
                      ("l", "M 29 14 L 29 26", fixed("#e8ffd8"), 1.6, 0.6)]),
    "scales": ("holy", [("s", "M 30 14 L 34 14 L 34 50 L 30 50 Z", GOLD, "v", "metal"),
                        ("s", "M 11 18 L 53 18 L 53 22 L 11 22 Z", GOLD, "h", "metal"),
                        ("l", "M 14 22 L 10 35 M 14 22 L 24 35 M 50 22 L 40 35 M 50 22 L 54 35", GOLD, 1.0, 0.9),
                        ("s", "M 8 35 C 9 43 25 43 26 35 Z", GOLD, "h", "metal"),
                        ("s", "M 38 35 C 39 43 55 43 56 35 Z", GOLD, "h", "metal"),
                        ("s", "M 22 50 L 42 50 L 45 56 L 19 56 Z", GOLD, "h", "metal"),
                        ("e", 32, 12.5, 3.2, 3.2, GOLD, "metal")]),
    "sun": ("holy", [("glow", 32, 32, 22, "#ffe9a0"), ("s", sun_rays(), GOLD, "v", "metal"), ("e", 32, 32, 10, 10, HOLY, "metal")]),
    "halo": ("holy", [("glow", 32, 34, 22, "#fff0b0"),
                      ("f", circle(32, 35, 19), "#ffe9a8", 0.28),
                      ("l", circle(32, 35, 19), HOLY, 3.0, 0.9),
                      ("l", "M 20 28 A 13 13 0 0 1 30 20", fixed("#fffbe8"), 2.2, 0.8),
                      ("l", ellipse(32, 14, 12, 4.2), GOLD, 3.4, 1.0)]),
    "aegis": ("holy", [("glow", 32, 32, 24, "#fff0b0"),
                       ("s", "M 14 12 L 50 12 C 52 30 46 46 32 56 C 18 46 12 30 14 12 Z", GOLD, "v", "metal"),
                       ("s", "M 29.5 17 L 34.5 17 L 34.5 26 L 43 26 L 43 31 L 34.5 31 L 34.5 48 L 29.5 48 L 29.5 31 L 21 31 L 21 26 "
                             "L 29.5 26 Z", fixed("#fff4d0"), "v")]),
    "holy_bolt": ("holy", [("glow", 32, 32, 22, "#ffe9a0"),
                           ("s", "M 39 6 L 18 35 L 30 35 L 23 58 L 47 25 L 34 25 L 43 6 Z", HOLY, "v", "metal")]),
    "flame": ("fire", [("glow", 32, 38, 22, "#ffb060"),
                       ("s", "M 32 6 C 40 18 50 26 48 40 C 46 52 38 58 32 58 C 22 58 14 50 16 38 C 17 30 22 26 24 18 C 28 24 28 30 32 32 "
                             "C 34 24 34 14 32 6 Z", EMBER, "v"),
                       ("s", "M 32 30 C 38 38 42 44 40 50 C 38 55 34 57 31 57 C 26 57 22 52 24 46 C 25 42 28 40 29 36 C 31 40 32 42 33 42 "
                             "C 34 38 34 34 32 30 Z", FLAME, "v")]),
    "burst": ("fire", [("glow", 32, 32, 24, "#ffb060"), ("s", star(32, 32, 12, 25, 11, -90), EMBER, "v"),
                       ("s", star(32, 32, 8, 14, 6, -70), FLAME, "v"), ("e", 32, 32, 4, 4, fixed("#fff6d0"))]),
    "snow": ("frost", snowflake()),
    "barrier": ("frost", [("f", hexagon(23), "#a8d8f0", 0.28), ("l", hexagon(23), ICE, 3.0, 1.0),
                          ("l", hexagon(14), ICE, 1.6, 0.6),
                          ("l", "M 32 9 L 32 18 M 52 20.5 L 44 25 M 52 43.5 L 44 39 M 32 55 L 32 46 M 12 43.5 L 20 39 M 12 20.5 L 20 25",
                           ICE, 1.4, 0.6),
                          ("l", "M 18 22 L 26 14", fixed("#f0fbff"), 2.0, 0.8)]),
    "ice": ("frost", [("s", "M 32 9 L 53 19 L 32 29 L 11 19 Z", fixed("#d8f0fb"), "v", "metal"),
                      ("s", "M 11 19 L 32 29 L 32 55 L 11 45 Z", ICE, "h", "metal"),
                      ("s", "M 32 29 L 53 19 L 53 45 L 32 55 Z", ICE_D, "h", "metal"),
                      ("l", "M 16 27 L 20 40 M 38 34 L 44 30", fixed("#f0fbff"), 1.6, 0.7)]),
    "mana": ("arcane", [("glow", 32, 32, 22, "#a0c0ff"),
                        ("s", "M 32 7 L 47 26 L 32 57 L 17 26 Z", fixed("#5f8fe8"), "v", "metal"),
                        ("l", "M 17 26 L 47 26 M 32 7 L 26 26 L 32 57 M 32 7 L 38 26 L 32 57", fixed("#d8e6ff"), 1.0, 0.6)]),
    "missiles": ("arcane", [("f", "M %d %d L %d %d L %d %d Z" % (x - 15, y + 13, x - 2, y - 3, x + 2, y + 3), "#c59cf0", 0.45)
                            for x, y in [(20, 44), (32, 31), (45, 18)]] +
                           [("glow", x, y, 9, "#d8b0ff") for x, y in [(20, 44), (32, 31), (45, 18)]] +
                           [("e", x, y, 4.6, 4.6, ARCANE, "metal") for x, y in [(20, 44), (32, 31), (45, 18)]]),
    "star": ("arcane", [("glow", 32, 32, 22, "#d8b0ff"), ("s", star(32, 32, 4, 24, 7), ARCANE, "v", "metal"),
                        ("s", star(48, 15, 4, 7, 2.2), fixed("#e8d4ff"), "v"), ("s", star(15, 48, 4, 5, 1.6), fixed("#e8d4ff"), "v")]),
    "magic": ("arcane", [("glow", 32, 32, 20, "#d8b0ff"), ("s", star(32, 32, 8, 22, 8), ARCANE, "v", "metal"),
                         ("e", 32, 32, 4, 4, fixed("#f6ecff"))]),
    "counter": ("arcane", [("glow", 32, 32, 18, "#d8b0ff"), ("s", star(32, 32, 4, 13, 4), fixed("#e9d8ff"), "v"),
                           ("l", circle(32, 32, 20), fixed("#d24a3a"), 4.5, 1.0),
                           ("l", "M 18 18 L 46 46", fixed("#d24a3a"), 4.5, 1.0)]),
    "shield": ("guard", [("s", "M 14 11 L 50 11 C 52 30 46 46 32 56 C 18 46 12 30 14 11 Z", fixed("#b08a5a"), "v"),
                         ("s", "M 28.5 13 L 35.5 13 L 35.5 52 L 32 54.5 L 28.5 52 Z", fixed("#9a2a1c"), "v"),
                         ("l", "M 14 11 L 50 11 C 52 30 46 46 32 56 C 18 46 12 30 14 11 Z", STEEL_D, 2.4, 1.0),
                         ("e", 32, 28, 4.5, 4.5, STEEL, "metal")]),
    "tower": ("guard", [("s", "M 13 9 L 51 9 L 51 40 C 51 48 42 53 32 57 C 22 53 13 48 13 40 Z", BLUE, "v"),
                        ("s", "M 29 15 L 35 15 L 35 27 L 44 27 L 44 33 L 35 33 L 35 49 L 29 49 L 29 33 L 20 33 L 20 27 L 29 27 Z", GOLD, "v", "metal"),
                        ("l", "M 13 9 L 51 9 L 51 40 C 51 48 42 53 32 57 C 22 53 13 48 13 40 Z", STEEL_D, 2.4, 1.0)]),
    "flask": ("blood", [("f", "M 28 8 L 36 8 L 36 21 C 46 25 50 32 50 40 C 50 50 42 56 32 56 C 22 56 14 50 14 40 C 14 32 18 25 28 21 Z",
                         "#dfe8e8", 0.35),
                        ("s", "M 15 38 C 21 35 43 41 49 37 C 50 48 42 55 32 55 C 22 55 15 49 15 38 Z", fixed("#d03a30"), "v"),
                        ("l", "M 28 8 L 36 8 L 36 21 C 46 25 50 32 50 40 C 50 50 42 56 32 56 C 22 56 14 50 14 40 C 14 32 18 25 28 21 Z",
                         fixed("#e8f0f0"), 1.8, 0.9),
                        ("s", "M 26.5 4 L 37.5 4 L 37.5 11 L 26.5 11 Z", WOOD, "v"),
                        ("l", "M 20 34 C 19 39 20 44 23 47", fixed("#ffffff"), 1.8, 0.6)]),
    "fist": ("steel", [("s", "M 20 44 L 44 44 L 46 57 L 18 57 Z", LEATHER, "v"),
                       ("s", "M 16 20 C 16 16 20 13 24 13 L 44 13 C 48 13 51 16 51 20 L 51 36 C 51 41 47 44 42 44 L 22 44 C 18 44 16 41 16 37 Z",
                        STEEL, "v", "metal"),
                       ("l", "M 25 14 L 25 27 M 33.5 14 L 33.5 27 M 42 14 L 42 27", STEEL_D, 1.4, 0.9),
                       ("s", "M 16 29 L 35 29 C 38 29 38 36 35 36 L 18 36 Z", STEEL_D, "h", "metal"),
                       ("l", "M 50 6 L 54 2 M 56 12 L 61 11 M 44 4 L 44 0", fixed("#f6ead0"), 2.0, 0.8)]),
    "rocks": ("earth", [("s", "M 8 56 L 11 44 L 22 40 L 29 47 L 27 56 Z", STONE, "v"),
                        ("s", "M 27 56 L 31 45 L 43 41 L 53 47 L 56 56 Z", STONE.mix("#000000", 0.15), "v"),
                        ("s", "M 24 12 L 33 8 L 40 14 L 36 23 L 27 23 Z", STONE.mix("#ffffff", 0.12), "v"),
                        ("l", "M 26 26 L 24 34 M 36 26 L 37 34", STONE, 2.0, 0.6),
                        ("e", 46, 26, 3.5, 3, STONE), ("e", 17, 30, 2.6, 2.2, STONE)]),
    # 0.30 specs: the Root-witch's moon and hex, the Hunter's boar spear.
    "moon": ("arcane", [("glow", 30, 30, 24, "#e0e8ff"),
                        ("s", "M 38 9 C 22 11 12 22 12 34 C 12 47 23 56 36 56 C 43 56 49 53 53 48 C 34 50 24 40 24 30 "
                              "C 24 20 30 12 38 9 Z", fixed("#dfe6f2"), "v", "metal"),
                        ("e", 44, 18, 1.6, 1.6, fixed("#ffffff")), ("e", 50, 30, 1.2, 1.2, fixed("#ffffff")),
                        ("e", 40, 40, 1.0, 1.0, fixed("#ffffff"))]),
    "hex": ("arcane", [("glow", 32, 32, 22, "#c8ff9a"),
                       ("s", "M 12 12 L 30 26 L 24 30 L 44 44 L 40 47 L 54 54 L 36 50 L 39 47 L 18 34 L 24 31 Z",
                        fixed("#9fe070"), "v"),
                       ("l", "M 14 14 L 29 26 L 23 30 L 42 44", fixed("#e8ffc0"), 1.4, 0.6),
                       ("e", 18, 46, 3.2, 3.2, fixed("#b07cf0")), ("e", 46, 18, 2.4, 2.4, fixed("#b07cf0"))]),
    "spear": ("steel", turned([("s", "M 30 20 L 34 20 L 34 60 L 30 60 Z", WOOD, "v"),
                               ("s", "M 32 2 L 39 18 L 34 24 L 30 24 L 25 18 Z", STEEL, "v", "metal"),
                               ("l", "M 32 5 L 32 21", fixed("#eef4fa"), 1.2, 0.7),
                               ("s", "M 20 25 L 44 25 L 44 29 L 20 29 Z", fixed("#a8803a"), "h", "metal"),
                               ("s", "M 30 34 L 34 34 L 34 44 L 30 44 Z", LEATHER, "v")], 35)),
}


def icon_svg(glyph):
    family, shapes = ICONS[glyph]
    bg = BG[family]
    s = Svg(seed=sum(map(ord, glyph)))
    s.shape(FRAME, fixed("#3c4450"), "h", "metal")
    rid = s.uid("r")
    s.defs.append('<radialGradient id="%s" cx="0.38" cy="0.32" r="0.85"><stop offset="0" stop-color="%s"/>'
                  '<stop offset="1" stop-color="%s"/></radialGradient>' % (rid, mixhex(bg, "#ffffff", 0.2), mixhex(bg, "#000000", 0.62)))
    s.body.append('<path d="%s" fill="url(#%s)"/>' % (INNER, rid))
    gid = s.uid("r")
    s.defs.append('<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="0.55"/>'
                  '<stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (gid, mixhex(bg, "#ffd9a0", 0.6), bg))
    s.body.append('<circle cx="30" cy="30" r="26" fill="url(#%s)"/>' % gid)
    cid = s.clip(INNER)
    s.body.append('<g clip-path="url(#%s)">' % cid)
    for sh in shapes:
        k = sh[0]
        if k == "s":
            s.shape(sh[1], sh[2], sh[3], sh[4] if len(sh) > 4 else "cloth")
        elif k == "e":
            s.shape(ellipse(*sh[1:5]), sh[5], "v", sh[6] if len(sh) > 6 else "cloth")
        elif k == "f":
            s.flat(sh[1], sh[2], sh[3])
        elif k == "l":
            s.body.append('<path d="%s" fill="none" stroke="%s" stroke-width="%g" stroke-opacity="%g" stroke-linecap="round" '
                          'stroke-linejoin="round"/>' % (sh[1], sh[2].hex, sh[3], sh[4]))
        elif k == "glow":
            hid = s.uid("r")
            s.defs.append('<radialGradient id="%s"><stop offset="0" stop-color="%s" stop-opacity="0.6"/>'
                          '<stop offset="1" stop-color="%s" stop-opacity="0"/></radialGradient>' % (hid, sh[4], sh[4]))
            s.body.append('<circle cx="%g" cy="%g" r="%g" fill="url(#%s)"/>' % (sh[1], sh[2], sh[3], hid))
    s.body.append("</g>")
    s.body.append('<path d="%s" fill="none" stroke="#000" stroke-opacity="0.55" stroke-width="2"/>' % INNER)
    s.body.append('<path d="M 4 5 C 4 3.5 5 3 6 3 L 58 3" fill="none" stroke="#ffffff" stroke-opacity="0.25" stroke-width="1.2"/>')
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">\n<defs>%s</defs>\n%s\n</svg>\n'
            % ("".join(s.defs), "\n".join(s.body)))


def bundle():
    icons = {}
    for fn in sorted(os.listdir(SRC)):
        if fn.endswith(".svg"):
            icons[fn[:-4]] = open(os.path.join(SRC, fn)).read()
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w") as f:
        json.dump({"size": 64, "icons": icons}, f, separators=(",", ":"))
    print("bundled %d icons -> %s (%d KB)" % (len(icons), os.path.relpath(OUT), os.path.getsize(OUT) // 1024))


if __name__ == "__main__":
    if "--bundle" not in sys.argv:
        os.makedirs(SRC, exist_ok=True)
        for g in ICONS:
            with open(os.path.join(SRC, g + ".svg"), "w") as f:
                f.write(icon_svg(g))
        print("wrote %d icons to art/icons/" % len(ICONS))
    bundle()
