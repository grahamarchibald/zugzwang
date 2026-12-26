#!/usr/bin/env python3
"""Turns the painted map (art/gemini/brand/atlas.png) into the title screen's backdrop (0.72.2).

    python3 tools/letter_atlas.py

Crops it to 16:9, enlarges it to 2560x1440 with a little paper grain, so the enlarging does not look soft, takes out a
number Gemini slipped in, and letters the places of the game in Cinzel. Writes assets/art/ui/brand/atlas.jpg.
tools/make_atlas.py draws the older map, for when there is no painting.
"""
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "gemini", "brand", "atlas.png")
OUT = os.path.join(ROOT, "assets", "art", "ui", "brand", "atlas.jpg")
FONTS = os.path.join(ROOT, "assets", "fonts")
INK, PAPER, SEA = "#1b1815", (240, 228, 200), "#27435f"
W, H = 2560, 1440
# Text, centre x, y in 1280x720 units, size, letter spacing, colour, tilt. Kept clear of what the title screen lays over
# the map: crest, name and seal (x 475-805) and the hero cards (y over 540).
NAMES = [
    ("Möwenspitz", 292, 392, 29, 1, INK, 0), ("Sankt Wendel", 428, 438, 29, 1, INK, 0),
    ("Mühlbach", 312, 520, 29, 1, INK, 0), ("Dornfeld", 508, 484, 29, 1, INK, 0), ("Goldberg", 838, 478, 29, 1, INK, 0),
    ("EISENFURT", 1002, 146, 35, 5, INK, 0), ("EICHWALD", 1150, 303, 35, 5, INK, 0),
    ("ASCHENBERG", 1118, 208, 34, 4, INK, 0),
    ("Mare Septentrionis", 150, 246, 38, 4, SEA, 0),
]


def bare():
    """The map at the game's size, before it is lettered (tools/make_intro.py starts from this too)."""
    im = Image.open(SRC).convert("RGB")
    k = im.width / 1376
    # the stray number: paper from beside it over it
    x0, y0, x1, y1 = [round(v * k) for v in (676, 601, 698, 619)]
    patch = im.crop((x0 + round(30 * k), y0, x1 + round(30 * k), y1))
    mask = Image.new("L", patch.size, 0)
    ImageDraw.Draw(mask).rectangle((3, 3, patch.width - 4, patch.height - 4), fill=255)
    im.paste(patch, (x0, y0), mask.filter(ImageFilter.GaussianBlur(1.5)))
    want = round(im.width * H / W)
    if want <= im.height:
        top = (im.height - want) // 2
        im = im.crop((0, top, im.width, top + want))
    else:
        want = round(im.height * W / H)
        im = im.crop(((im.width - want) // 2, 0, (im.width + want) // 2, im.height))
    im = im.resize((W, H), Image.LANCZOS).filter(ImageFilter.UnsharpMask(2.2, 70, 2))
    rng = np.random.default_rng(72)
    grain = np.asarray(Image.fromarray((rng.random((H, W)) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(0.8)), float)
    grain = (grain - grain.mean()) / grain.std()
    im = Image.fromarray((np.asarray(im).astype(float) + grain[..., None] * 2.6).clip(0, 255).astype(np.uint8)).convert("RGBA")
    return im


def main():
    im = bare()
    for s, x, y, size, gap, colour, tilt in NAMES:
        f = ImageFont.truetype(os.path.join(FONTS, "Alegreya-Italic.ttf" if colour == SEA else "Cinzel.ttf"), size)
        if colour != SEA:
            f.set_variation_by_axes([700])
        ws = [f.getlength(c) for c in s]
        t = Image.new("RGBA", (round(sum(ws) + gap * (len(s) - 1)) + 80, size * 3), (0, 0, 0, 0))
        glow, d = Image.new("L", t.size, 0), ImageDraw.Draw(t)
        g = ImageDraw.Draw(glow)
        for ink in (False, True):
            cx = 40.0
            for c, w in zip(s, ws):
                if ink:
                    d.text((cx, size * 1.5), c, font=f, fill=colour, anchor="lm")
                else:
                    g.text((cx, size * 1.5), c, font=f, fill=255, anchor="lm", stroke_width=9, stroke_fill=255)
                cx += w + gap
        # the engraving fades out under the word, as if the plate had been left blank there
        halo = Image.new("RGBA", t.size, PAPER + (0,))
        halo.putalpha(glow.filter(ImageFilter.GaussianBlur(5)).point(lambda v: min(238, int(v * 1.15))))
        halo.alpha_composite(t)
        halo = halo.rotate(tilt, expand=True, resample=Image.BICUBIC)
        im.alpha_composite(halo, (round(2 * x - halo.width / 2), round(2 * y - halo.height / 2)))
    im.convert("RGB").save(OUT, quality=88)
    print("atlas lettered", os.path.getsize(OUT) // 1024, "KB")


if __name__ == "__main__":
    main()
