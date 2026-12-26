#!/usr/bin/env python3
"""The Locked Knights crest (0.72) and the app icons made from it.

    python3 tools/make_crest.py            # crest.png from the game's own painted helms and swords, then the icons
    python3 tools/make_crest.py --icons    # only the icons, from whatever crest.png is there (after a Gemini crest)

Writes assets/art/ui/brand/crest.png (640), and assets/icon/: icon.png (512), icon.ico (Windows), icon.icns (Mac).
At 64 pixels and below the icon is a simpler drawing, a white chess knight on red and blue: two helms and two swords
would turn to mud there.
"""
import io
import math
import os
import sys

import cairosvg
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LIB = os.path.join(ROOT, "assets", "art", "painted", "lib")
CREST = os.path.join(ROOT, "assets", "art", "ui", "brand", "crest.png")
ICON = os.path.join(ROOT, "assets", "icon")
RAG, SOOT, VERM, COB, BRASS = "#efe3c8", "#1b1815", "#c83e2b", "#2c4b7e", "#b88e44"
N = 1280


def draw(body, size=N, box=640):
    s = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d">%s</svg>' % (box, box, body)
    return Image.open(io.BytesIO(cairosvg.svg2png(bytestring=s.encode(), output_width=size, output_height=size))).convert("RGBA")


def rope(r0, r1, n=56):
    """A twisted rope ring between two radii."""
    b = '<circle cx="320" cy="320" r="%g" fill="%s"/><circle cx="320" cy="320" r="%g" fill="none" stroke="%s" stroke-width="%g"/>' % (r1 + 3, SOOT, (r0 + r1) / 2, BRASS, r1 - r0)
    for i in range(n):
        a, d = i * math.tau / n, math.tau / n * 1.5
        p = (320 + r0 * math.cos(a), 320 + r0 * math.sin(a), 320 + r1 * math.cos(a + d), 320 + r1 * math.sin(a + d))
        m = (320 + (r0 + r1) / 2 * math.cos(a + d * 0.2), 320 + (r0 + r1) / 2 * math.sin(a + d * 0.2))
        b += '<path d="M%.1f %.1f Q%.1f %.1f %.1f %.1f" fill="none" stroke="%s" stroke-width="3.6"/>' % (p[0], p[1], *m, p[2], p[3], SOOT)
        q = a + math.tau / n * 0.55
        b += '<path d="M%.1f %.1f L%.1f %.1f" stroke="#e7cf93" stroke-width="3" stroke-linecap="round"/>' % (
            320 + (r0 + 7) * math.cos(q), 320 + (r0 + 7) * math.sin(q), 320 + (r1 - 8) * math.cos(q + d * 0.45), 320 + (r1 - 8) * math.sin(q + d * 0.45))
    return b + '<circle cx="320" cy="320" r="%g" fill="none" stroke="%s" stroke-width="5"/>' % (r0, SOOT)


def field():
    """Red and blue halves with the engraver's hatching, inside the rope and a brass compass ring."""
    b = rope(284, 314)
    b += '<circle cx="320" cy="320" r="282" fill="#d9bd80"/><circle cx="320" cy="320" r="256" fill="%s" stroke="%s" stroke-width="4"/>' % (RAG, SOOT)
    for i in range(96):
        a = i * math.tau / 96
        k = 262 if i % 8 == 0 else 270
        b += '<path d="M%.1f %.1f L%.1f %.1f" stroke="%s" stroke-width="%g"/>' % (320 + k * math.cos(a), 320 + k * math.sin(a), 320 + 281 * math.cos(a), 320 + 281 * math.sin(a), SOOT, 3.4 if i % 8 == 0 else 1.8)
    b += '<clipPath id="c"><circle cx="320" cy="320" r="244"/></clipPath><g clip-path="url(#c)"><rect x="60" y="60" width="260" height="520" fill="%s"/><rect x="320" y="60" width="260" height="520" fill="%s"/>' % (VERM, COB)
    for i in range(34):
        y = 80 + i * 15
        b += '<path d="M66 %d H%d" stroke="%s" stroke-width="2.2" opacity=".28"/><path d="M574 %d H%d" stroke="%s" stroke-width="2.2" opacity=".34"/>' % (y, 210 - abs(i - 16) * 4, SOOT, y, 430 + abs(i - 16) * 4, SOOT)
    return b + '</g><circle cx="320" cy="320" r="244" fill="none" stroke="%s" stroke-width="4"/>' % SOOT


def outlined(im, px, colour=RAG):
    """The picture with a paper-coloured cut-out rim, so dark steel stands off the field."""
    from scipy import ndimage
    pad = px * 2
    big = Image.new("RGBA", (im.width + 2 * pad, im.height + 2 * pad))
    big.paste(im, (pad, pad))
    a = np.asarray(big)[..., 3] > 90
    d = ndimage.distance_transform_edt(~a)
    rim = np.zeros((*a.shape, 4))
    rim[..., :3] = [int(colour[i:i + 2], 16) for i in (1, 3, 5)]
    rim[..., 3] = np.clip(px + 0.5 - d, 0, 1) * 255
    out = Image.fromarray(rim.astype(np.uint8), "RGBA")
    out.alpha_composite(big)
    return out


def tinted(im, colour, where):
    a = np.asarray(im).astype(float)
    lum = a[..., :3].mean(-1, keepdims=True) / 255
    c = np.array([int(colour[i:i + 2], 16) for i in (1, 3, 5)], float)
    m = where(a)[..., None]
    a[..., :3] = a[..., :3] * (1 - m) + np.clip(c * (0.35 + 0.95 * lum), 0, 255) * m
    return Image.fromarray(a.clip(0, 255).astype(np.uint8), "RGBA")


def crest():
    img = draw(field())
    helm = Image.open(os.path.join(LIB, "gear_helm_t2.png")).convert("RGBA")
    k = N * 0.375 / helm.height
    helm = helm.resize((round(helm.width * k), round(helm.height * k)), Image.LANCZOS)
    w = helm.width

    def plume(a):   # the pale horsehair behind the skull
        x = np.arange(a.shape[1]) / a.shape[1]
        pale = a[..., :3].min(-1) > 60
        warm = np.abs(a[..., 0] - a[..., 2]) < 90
        blue = (a[..., 2] > a[..., 0] * 1.25) & (a[..., :3].max(-1) > 40)   # the painted plume is part blue already
        return (((pale & warm) | blue) & (x[None, :] < 0.37)).astype(float)
    sword = Image.open(os.path.join(LIB, "weapon_sword_t2.png")).convert("RGBA")
    ks = N * 0.72 / sword.height
    sword = sword.resize((round(sword.width * ks), round(sword.height * ks)), Image.LANCZOS)
    for ang, _side in ((-34, 0), (34, 1)):
        s = outlined(sword.rotate(ang, expand=True, resample=Image.BICUBIC), 7)
        img.alpha_composite(s, ((N - s.width) // 2, int(N * 0.5 - s.height / 2)))
    for flip, col in ((False, VERM), (True, "#3f66a8")):
        h = tinted(helm, col, plume)
        h = outlined(h.transpose(Image.FLIP_LEFT_RIGHT) if flip else h, 8)
        x = int(N * 0.5 + N * 0.022) if flip else int(N * 0.5 - N * 0.022 - h.width)
        img.alpha_composite(h, (x, int(N * 0.38)))
    img = img.resize((640, 640), Image.LANCZOS)
    img.save(CREST, optimize=True)
    print("crest", os.path.getsize(CREST) // 1024, "KB")


KNIGHT = ("M196 500 H452 V462 L424 444 C430 360 470 330 462 236 C456 166 402 122 322 112 L318 76 L286 112 "
          "C262 122 246 138 236 162 L160 262 C148 282 156 312 176 322 C190 330 206 326 214 316 L238 296 "
          "C262 304 292 300 312 280 C312 330 232 356 222 444 L196 462 Z")


def small():
    """The chess knight on red and blue, for the sizes where the crest is unreadable."""
    b = '<circle cx="320" cy="320" r="312" fill="%s"/><path d="M320 42 A278 278 0 0 0 320 598 Z" fill="%s"/><path d="M320 42 A278 278 0 0 1 320 598 Z" fill="%s"/>' % (SOOT, VERM, COB)
    b += '<circle cx="320" cy="320" r="288" fill="none" stroke="%s" stroke-width="26"/>' % "#d9b264"
    b += '<g transform="translate(6 20)"><path d="%s" fill="%s" stroke="%s" stroke-width="26" stroke-linejoin="round"/>' % (KNIGHT, "#f6ecd2", SOOT)
    return b + '<circle cx="270" cy="206" r="15" fill="%s"/><path d="M362 160 C412 196 420 260 398 340" fill="none" stroke="%s" stroke-width="15" stroke-linecap="round"/></g>' % (SOOT, SOOT)


def painted():
    """The Gemini crest (cut by tools/cut_icons.py) with the silver chess knight, painted in the same hand for the
    Springergabel, on the empty paper above the blades."""
    img = Image.open(CREST).convert("RGBA")
    k = Image.open(os.path.join(ROOT, "assets", "art", "items", "springergabel.png")).convert("RGBA")
    a = np.asarray(k).copy()
    a[150:, :63, 3] = 0                                              # without the ring it hangs from
    a[150:, 141:, 3] = 0                                             # and without its shadow
    k = Image.fromarray(a, "RGBA")
    k = k.crop(k.getbbox())
    h = 132
    k = k.resize((round(k.width * h / k.height), h), Image.LANCZOS)
    img.alpha_composite(k, (322 - k.width // 2, 72))
    img.save(CREST, optimize=True)
    print("crest: the painted one, with the chess knight")


def tile(im, size):
    """Mac's icon grid: the art fills about 88% of the square."""
    out = Image.new("RGBA", (size, size))
    k = round(size * 0.9)
    out.alpha_composite(im.resize((k, k), Image.LANCZOS), ((size - k) // 2, (size - k) // 2))
    return out


def icons():
    os.makedirs(ICON, exist_ok=True)
    big = Image.open(CREST).convert("RGBA")
    big1024 = big.resize((1024, 1024), Image.LANCZOS)
    sm = draw(small(), 1024)

    def at(s):
        return (big1024 if s > 64 else sm).resize((s, s), Image.LANCZOS)
    at(512).save(os.path.join(ICON, "icon.png"), optimize=True)
    sizes = [16, 24, 32, 48, 64, 128, 256]
    at(256).save(os.path.join(ICON, "icon.ico"), sizes=[(s, s) for s in sizes], append_images=[at(s) for s in sizes[:-1]])
    macs = {s: tile(big1024 if s > 64 else sm, s) for s in (16, 32, 64, 128, 256, 512, 1024)}
    macs[1024].save(os.path.join(ICON, "icon.icns"), append_images=[macs[s] for s in (16, 32, 64, 128, 256, 512)])
    print("icons", [f + " %d KB" % (os.path.getsize(os.path.join(ICON, f)) // 1024) for f in ("icon.png", "icon.ico", "icon.icns")])


if __name__ == "__main__":
    if "--icons" not in sys.argv:
        crest()
    icons()
