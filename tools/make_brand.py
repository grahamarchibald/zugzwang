#!/usr/bin/env python3
"""The brand kit (0.72): woodcut panels, buttons, ribbon, wax seals and the four stat emblems, drawn as SVG and
printed with a little ink wobble. Written to assets/art/ui/brand/. Needs cairosvg, pillow, numpy, scipy.

    python3 tools/make_brand.py            # everything
    python3 tools/make_brand.py seal rose  # only names containing these words

Palette (scripts/ui/brand.gd holds the same): rag paper, vellum, soot, vermilion, cobalt, pine, brass.
Every 9-slice piece is drawn at 2x; brand.gd holds the margins.
"""
import io
import math
import os
import sys

import cairosvg
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "art", "ui", "brand")
RAG, VELLUM, SOOT, VERMILION, COBALT, PINE, BRASS, SLATE = (
    "#efe3c8", "#e5d7b8", "#1b1815", "#c83e2b", "#2c4b7e", "#2e4a36", "#b88e44", "#59616b")
PLAQUE = "#3a2a1d"


def mix(a, b, t):
    a, b = [int(a[i:i + 2], 16) for i in (1, 3, 5)], [int(b[i:i + 2], 16) for i in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(a, b))


def svg(w, h, body, scale=2):
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %g %g">%s</svg>' % (w, h, body)
    png = cairosvg.svg2png(bytestring=s.encode(), output_width=round(w * scale), output_height=round(h * scale))
    return Image.open(io.BytesIO(png)).convert("RGBA")


def noise(shape, sigma, seed):
    n = ndimage.gaussian_filter(np.random.default_rng(seed).standard_normal(shape), sigma, mode="wrap")
    return n / (np.abs(n).max() + 1e-9)


def printed(img, wobble=1.2, sigma=9, seed=1):
    """Hand-printed look: the drawing's lines wander by up to `wobble` pixels. The noise wraps, so tiled edges meet."""
    a = np.asarray(img).astype(float)
    a[..., :3] *= a[..., 3:] / 255.0
    h, w = a.shape[:2]
    y, x = np.mgrid[0:h, 0:w].astype(float)
    x += noise((h, w), sigma, seed) * wobble
    y += noise((h, w), sigma, seed + 1) * wobble
    out = np.stack([ndimage.map_coordinates(a[..., c], [y, x], order=1, mode="nearest") for c in range(4)], -1)
    al = np.maximum(out[..., 3:], 1e-6)
    out[..., :3] = np.where(out[..., 3:] > 0.5, out[..., :3] * 255.0 / al, 0)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def notched(x, y, w, h, n):
    """A plaque with its corners scooped out."""
    return ("M%g %g H%g A%g %g 0 0 0 %g %g V%g A%g %g 0 0 0 %g %g H%g A%g %g 0 0 0 %g %g V%g A%g %g 0 0 0 %g %g Z" % (
        x + n, y, x + w - n, n, n, x + w, y + n, y + h - n, n, n, x + w - n, y + h, x + n, n, n, x, y + h - n,
        y + n, n, n, x + n, y))


def fleuron(cx, cy, s, col, line=SOOT):
    """A four-petalled block flower, the printer's corner ornament."""
    p = ""
    for k in range(4):
        p += ('<g transform="translate(%g %g) rotate(%g) scale(%g)"><path d="M0 0 C-7 -6 -6 -13 0 -17 C6 -13 7 -6 0 0Z" '
              'fill="%s" stroke="%s" stroke-width="1.3"/><path d="M0 -3 V-12" stroke="%s" stroke-width="1"/></g>'
              % (cx, cy, 45 + 90 * k, s, col, line, line))
    return p + '<circle cx="%g" cy="%g" r="%g" fill="%s" stroke="%s" stroke-width="1.1"/>' % (cx, cy, 2.8 * s, VERMILION, line)


# ---------------------------------------------------------------- panels (9-slice)

def panel(paper=RAG):
    """Rag paper inside a heavy and a fine rule, a block flower in each corner. 128 x 128, margin 40."""
    b = '<path d="%s" fill="%s"/>' % (notched(3, 3, 122, 122, 5), paper)
    b += '<path d="%s" fill="none" stroke="%s" stroke-width="3"/>' % (notched(3, 3, 122, 122, 5), SOOT)
    b += '<rect x="10" y="10" width="108" height="108" fill="none" stroke="%s" stroke-width="1.1"/>' % SOOT
    for x, y in ((20, 20), (108, 20), (20, 108), (108, 108)):
        b += '<rect x="%g" y="%g" width="20" height="20" fill="%s" stroke="%s" stroke-width="1.1"/>' % (
            x - 10, y - 10, mix(BRASS, paper, 0.45), SOOT)
        b += fleuron(x, y, 0.5, paper)
    return printed(svg(128, 128, b), 1.0)


def page():
    """The leaf inside a panel: a double rule and no corner flowers. 64 x 64, margin 16."""
    b = '<rect x="2" y="2" width="60" height="60" fill="%s" stroke="%s" stroke-width="2.2"/>' % (RAG, SOOT)
    b += '<rect x="6" y="6" width="52" height="52" fill="none" stroke="%s" stroke-width=".8" opacity=".6"/>' % SOOT
    return printed(svg(64, 64, b), 0.7)


def vine(length, h, col):
    """A repeating strip of scrolling leaves, `length` long (one full wave), `h` high."""
    pts = [(x, h / 2 + math.sin(x / length * math.tau) * h * 0.2) for x in np.linspace(-8, length + 8, 60)]
    d = "M" + " L".join("%.2f %.2f" % p for p in pts)
    b = ""
    for ox in (-length, 0, length):
        for sx, up in ((0.25, -1), (0.75, 1)):
            x, y = ox + length * sx, h / 2 - up * h * 0.2
            b += ('<g transform="translate(%.2f %.2f) scale(1 %d)">'
                  '<path d="M-9 1 C-7 -9 4 -11 7 -4 C9 1 3 4 1 0" fill="none" stroke="%s" stroke-width="1.5"/>'
                  '<path d="M-13 0 C-16 -5 -13 -9 -9 -10 C-9 -6 -10 -3 -13 0Z" fill="%s" stroke="%s" stroke-width=".9"/>'
                  '<path d="M8 -6 C12 -9 16 -7 17 -3 C13 -2 10 -3 8 -6Z" fill="%s" stroke="%s" stroke-width=".9"/></g>'
                  % (x, y, up, SOOT, col, SOOT, col, SOOT))
    return '<path d="%s" fill="none" stroke="%s" stroke-width="1.7"/>%s' % (d, SOOT, b)


def frame():
    """The grand frame: a brass band of scrolling leaves between inked rules. 192 x 192, margin 48."""
    band, leaf = mix(BRASS, VELLUM, 0.5), VELLUM
    b = '<rect x="2" y="2" width="188" height="188" fill="%s" stroke="%s" stroke-width="3.4"/>' % (band, SOOT)
    strip = "".join('<g transform="translate(%g 0)"><svg width="48" height="24" viewBox="0 0 48 24" overflow="hidden">%s</svg></g>'
                    % (48 * i, vine(48, 24, leaf)) for i in range(4))   # 48 long: the stretched middle holds whole waves
    for tr in ("translate(0 5)", "translate(0 163)", "translate(29 0) rotate(90)", "translate(187 0) rotate(90)"):
        b += '<g transform="%s">%s</g>' % (tr, strip)
    for x, y in ((17, 17), (175, 17), (17, 175), (175, 175)):
        b += '<rect x="%g" y="%g" width="30" height="30" fill="%s" stroke="%s" stroke-width="1.6"/>' % (x - 15, y - 15, leaf, SOOT)
        b += fleuron(x, y, 0.78, band)
    b += '<rect x="32" y="32" width="128" height="128" fill="%s" stroke="%s" stroke-width="2.2"/>' % (RAG, SOOT)
    b += '<rect x="36" y="36" width="120" height="120" fill="none" stroke="%s" stroke-width=".9"/>' % SOOT
    return printed(svg(192, 192, b), 0.8)


def card(paper=mix(RAG, "#ffffff", 0.35), line=SOOT):
    """A printed slip: one fine rule, scooped corners. 64 x 64, margin 16."""
    b = '<path d="%s" fill="%s" stroke="%s" stroke-width="1.6"/>' % (notched(2, 2, 60, 60, 7), paper, line)
    b += '<path d="%s" fill="none" stroke="%s" stroke-width=".7" opacity=".7"/>' % (notched(5, 5, 54, 54, 7), line)
    return printed(svg(64, 64, b), 0.7)


def button(fill, state):
    """A carved plaque: ink outline, brass rule, cut hatching along the foot. 96 x 48, margin 16."""
    f = {"normal": fill, "hover": mix(fill, "#ffffff", 0.16), "pressed": mix(fill, SOOT, 0.35),
         "disabled": mix(fill, "#a89a80", 0.72)}[state]
    rule = {"normal": BRASS, "hover": "#e7c56f", "pressed": "#e7c56f", "disabled": mix(BRASS, "#a89a80", 0.6)}[state]
    edge = SOOT if state != "disabled" else mix(SOOT, "#a89a80", 0.5)
    dy = 1 if state == "pressed" else 0
    b = ""
    if state in ("normal", "hover"):
        b += '<path d="%s" fill="%s" opacity=".55"/>' % (notched(3, 4.5, 91, 41, 7), SOOT)
    b += '<path d="%s" fill="%s" stroke="%s" stroke-width="2.4"/>' % (notched(2.5, 2.5 + dy, 91, 41, 7), f, edge)
    y0 = 36.5 + dy
    for i in range(4):   # hatching runs the full width, so stretching cannot smear it
        b += '<path d="M%g %g H%g" stroke="%s" stroke-width=".9" opacity="%g"/>' % (
            12, y0 + i * 1.7, 84, edge, 0.14 + 0.1 * i)
    b += '<path d="%s" fill="none" stroke="%s" stroke-width="1.1"/>' % (notched(6, 6 + dy, 84, 34, 6), rule)
    return printed(svg(96, 48, b), 0.6)


def tab(on):
    f = RAG if on else mix(VELLUM, BRASS, 0.35)
    b = ('<path d="M3 42 V13 A9 9 0 0 0 12 4 H52 A9 9 0 0 0 61 13 V42" fill="%s" stroke="%s" stroke-width="2.4"/>' % (f, SOOT))
    b += '<path d="M7 42 V16 A9 9 0 0 0 15 8 H49 A9 9 0 0 0 57 16 V42" fill="none" stroke="%s" stroke-width=".9" opacity=".8"/>' % (VERMILION if on else SOOT)
    return printed(svg(64, 40, b), 0.5)


def ribbon():
    """The title ribbon: a scroll of rag paper with folded, forked tails. 320 x 72; margins 72 left and right."""
    p, sh = RAG, mix(VELLUM, BRASS, 0.35)
    b = ""
    for sx in ("", "translate(320 0) scale(-1 1)"):
        b += '<g transform="%s">' % sx
        b += '<path d="M4 18 L62 14 V58 L4 66 L20 42Z" fill="%s" stroke="%s" stroke-width="2.2"/>' % (sh, SOOT)
        for i in range(7):
            b += '<path d="M%g %g L%g %g" stroke="%s" stroke-width=".9" opacity=".75"/>' % (
                60 - i * 0.6, 20 + i * 5.2, 40 + (i % 3) * 5, 21.4 + i * 5.4, SOOT)
        b += '<path d="M44 52 L62 62 V52Z" fill="%s" stroke="%s" stroke-width="1.8"/>' % (mix(SOOT, BRASS, 0.3), SOOT)
        b += '</g>'
    b += '<path d="M44 6 H276 V52 H44Z" fill="%s" stroke="%s" stroke-width="2.6"/>' % (p, SOOT)
    b += '<path d="M44 10.5 H276 M44 47.5 H276" stroke="%s" stroke-width=".9"/>' % SOOT
    for x, s in ((44, 1), (276, -1)):
        for i in range(8):
            b += '<path d="M%g %g h%g" stroke="%s" stroke-width=".8" opacity=".7"/>' % (x, 13.5 + i * 4.4, s * (15 - (i * 5) % 9), SOOT)
    return printed(svg(320, 72, b), 0.9)


# ---------------------------------------------------------------- wax seals

def seal(colour, n=256, seed=3, out=128):
    """A blob of sealing wax, lit from the upper left, with a pressed ring; its middle is left flat for an emblem."""
    y, x = (np.mgrid[0:n, 0:n] - n / 2 + 0.5) / (n / 2)
    r, a = np.hypot(x, y), np.arctan2(y, x)
    rng = np.random.default_rng(seed)
    edge = 0.86 + sum(rng.uniform(0.008, 0.026) * np.sin(k * a + rng.uniform(0, 6.3)) for k in (3, 4, 5, 7, 9))
    d = edge - r
    ht = np.clip(d / 0.16, 0, 1) ** 0.55 * 0.55
    ht -= np.exp(-((r - 0.62) / 0.03) ** 2) * 0.10
    ht -= 0.16 / (1 + np.exp((r - 0.60) / 0.012))
    k = n / 256                                              # the same wax at any size
    ht += noise((n, n), 14 * k, seed) * 0.02
    gy, gx = np.gradient(ndimage.gaussian_filter(ht, 1.6 * k)) * np.array(k)
    light = np.clip(1.0 + (-gx - gy) * -16, 0.42, 1.55)
    light = np.floor(light * 7) / 7 * 0.65 + light * 0.35      # flat steps, like colour blocks in a print
    base = np.array([int(colour[i:i + 2], 16) for i in (1, 3, 5)], float)
    rgb = base * np.minimum(light, 1)[..., None] + (255 - base) * np.clip(light - 1, 0, 1)[..., None] * 0.75
    ink = np.array([27, 24, 21], float)
    hatch = (np.sin((x + y) * 74) > 0.35) & (light < 0.86) & (d > 0.02)
    rgb = np.where(hatch[..., None], rgb * 0.45 + ink * 0.55, rgb)
    rim = np.clip(1 - np.abs(d - 0.012) / 0.02, 0, 1)
    ring = np.clip(1 - np.abs(r - 0.60) / 0.012, 0, 1) * 0.65
    k = np.maximum(rim, ring)[..., None]
    rgb = rgb * (1 - k) + ink * k
    alpha = np.clip((d + 0.012) * n / 2 / 1.2, 0, 1)
    return Image.fromarray(np.dstack([rgb, alpha * 255]).clip(0, 255).astype(np.uint8), "RGBA").resize((out, out), Image.LANCZOS)


# ---------------------------------------------------------------- the four stats' emblems (white, tinted in the game)

EMBLEMS = {
    # hammer over an anvil
    "iron": '<path d="M12 40 H46 C50 40 54 38 57 35 V42 C52 47 46 49 41 50 V53 L46 58 H18 L23 53 V50 C17 49 13 46 12 40Z"/>'
            '<g transform="rotate(-32 34 22)"><rect x="31.5" y="14" width="5" height="25" rx="1.5"/><rect x="21" y="7" width="26" height="11" rx="2"/></g>',
    # a cluster of salt crystals
    "salt": '<path d="M32 5 L42 17 V47 L32 57 L22 47 V17Z"/><path d="M17 27 L20 30 V51 L13 57 L7 51 V34Z"/>'
            '<path d="M47 27 L44 30 V51 L51 57 L57 51 V34Z"/>',
    "flame": '<path d="M34 4 C38 16 52 24 51 40 C50 52 42 60 32 60 C21 60 13 52 13 41 C13 32 18 27 21 20 C24 24 25 27 25 31 '
             'C31 25 35 15 34 4Z"/>',
    "tide": '<path d="M4 40 C10 18 26 8 40 12 C52 15 56 27 48 33 C44 36 38 34 38 29 C38 26 40 25 42 25 C38 20 29 22 27 31 '
            'C26 38 32 42 39 42 C48 42 54 38 60 34 V46 C52 52 44 53 36 51 C26 48 14 50 4 54Z"/>',
}
CUTS = {   # the light lines cut into each emblem
    "iron": '<path d="M18 44 H44"/>', "salt": '<path d="M32 9 V53 M26 19 V45 M12 36 V52 M52 36 V52"/>',
    "flame": '<path d="M33 54 C27 52 24 46 27 40 C31 42 34 36 34 31 C39 37 41 46 33 54Z"/>',
    "tide": '<path d="M12 42 C16 28 26 18 36 18 M24 46 C32 50 44 50 54 45"/>'}


def emblem(stat):
    big = svg(64, 64, '<g fill="#ffffff">%s</g>' % EMBLEMS[stat], 4)
    cut = svg(64, 64, '<g fill="none" stroke="#ffffff" stroke-width="2.2" stroke-linecap="round">%s</g>' % CUTS[stat], 4)
    a = np.asarray(big).astype(float)
    a[..., 3] *= 1 - np.asarray(cut)[..., 3] / 255.0 * 0.85
    a[..., :3] = 255
    return printed(Image.fromarray(a.astype(np.uint8), "RGBA"), 1.6, 8).resize((128, 128), Image.LANCZOS)


# ---------------------------------------------------------------- the compass card under the stat rose

def rose_card(n=560):
    """The engraved dial: a graduated outer ring, thirty-two winds, three milestone rings (drawn at 0.30, 0.55 and
    0.80 of the radius, as StatRose.radius_of puts 15, 30 and 45 points)."""
    c, r = n / 2, n / 2 - 6
    b = '<circle cx="%g" cy="%g" r="%g" fill="%s"/>' % (c, c, r, mix(RAG, "#ffffff", 0.25))
    for k in range(32):
        a = math.tau * k / 32
        o = 0.5 if k % 8 == 4 else (0.32 if k % 4 == 0 else 0.18)
        b += '<path d="M%g %g L%g %g" stroke="%s" stroke-width=".9" opacity="%g"/>' % (
            c, c, c + math.sin(a) * r * 0.9, c - math.cos(a) * r * 0.9, SOOT, o)
    for frac in (0.30, 0.55, 0.80):
        b += '<circle cx="%g" cy="%g" r="%g" fill="none" stroke="%s" stroke-width="1.5" stroke-dasharray="5 3.4" opacity=".75"/>' % (c, c, r * frac, mix(SOOT, BRASS, 0.35))
    for q in range(4):   # the four half-winds: small split points between the stats
        g = '<path d="M0 0 L%g %g L0 %g Z" fill="%s" stroke="%s" stroke-width="1"/><path d="M0 0 L%g %g L0 %g Z" fill="%s" stroke="%s" stroke-width="1"/>'
        w, l = r * 0.055, r * 0.50
        b += '<g transform="translate(%g %g) rotate(%g)" opacity=".8">' % (c, c, 45 + 90 * q)
        b += g % (-w, -w, -l, mix(BRASS, RAG, 0.35), SOOT, w, -w, -l, RAG, SOOT) + "</g>"
    b += '<circle cx="%g" cy="%g" r="%g" fill="none" stroke="%s" stroke-width="3"/>' % (c, c, r, SOOT)
    b += '<circle cx="%g" cy="%g" r="%g" fill="none" stroke="%s" stroke-width="1"/>' % (c, c, r * 0.905, SOOT)
    b += '<circle cx="%g" cy="%g" r="%g" fill="none" stroke="%s" stroke-width="%g" opacity=".55"/>' % (c, c, r * 0.952, BRASS, r * 0.085)
    for k in range(180):
        a = math.tau * k / 180
        r0 = 0.905 if k % 5 == 0 else 0.955
        b += '<path d="M%g %g L%g %g" stroke="%s" stroke-width="%g"/>' % (
            c + math.sin(a) * r * r0, c - math.cos(a) * r * r0, c + math.sin(a) * r, c - math.cos(a) * r, SOOT, 1.5 if k % 5 == 0 else 0.8)
    return printed(svg(n, n, b), 1.4, 14)


def main():
    jobs = {"panel": panel, "frame": frame, "card": card, "page": page, "ribbon": ribbon, "rose_card": rose_card,
            "tab_on": lambda: tab(True), "tab_off": lambda: tab(False)}
    for name, col in (("ink", PLAQUE), ("red", VERMILION), ("pine", PINE)):
        for st in ("normal", "hover", "pressed", "disabled"):
            jobs["btn_%s_%s" % (name, st)] = lambda col=col, st=st: button(col, st)
    for name, col in (("iron", SLATE), ("salt", BRASS), ("flame", VERMILION), ("tide", COBALT)):
        jobs["seal_" + name] = lambda col=col, name=name: seal(col, seed=len(name) * 7 + ord(name[0]))
        jobs["emblem_" + name] = lambda name=name: emblem(name)
    # the title screen's big round button: blank wax for the word, and the same drop lit up and pressed
    for st, col in (("normal", VERMILION), ("hover", mix(VERMILION, "#ff7a4a", 0.45)), ("pressed", mix(VERMILION, SOOT, 0.28))):
        jobs["play_" + st] = lambda col=col: seal(col, 640, 11, 400)
    want = sys.argv[1:]
    os.makedirs(OUT, exist_ok=True)
    for name, fn in jobs.items():
        if not want or any(w in name for w in want):
            fn().save(os.path.join(OUT, name + ".png"), optimize=True)
            print("wrote", name)


if __name__ == "__main__":
    main()
