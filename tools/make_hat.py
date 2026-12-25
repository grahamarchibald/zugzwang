#!/usr/bin/env python3
"""Paints the captain's bicorne (0.61) for the painted part library.

No Gemini sheet has a ship's captain's hat, so this draws one in the library's engraved style: black felt with a soft
light from the front, fine hatching, an ink outline, gold edging and a cockade. It matches the drawn part
`humanoid/gear_captain` in tools/make_art.py (same outline, in head units).

Writes assets/art/painted/lib/gear_captain.png and adds or updates only its own entry (sheet = "drawn_hat") in
assets/art/painted/lib.json.

    python3 tools/make_hat.py
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
LIB = os.path.join(HERE, "..", "assets", "art", "painted")
PX = 4.0          # library pixels per head unit (the painted hats are about 4 px a unit)
SS = 4            # supersampling
X0, Y0, X1, Y1 = -39.0, -84.0, 45.0, -42.0   # the part's box in head units, with room for the outline
SEAT = 3.0        # head units the painted hat sits lower than the drawn outline, down onto the hair

FELT = (34, 39, 54)
FELT_LIGHT = (78, 86, 108)
GOLD = (201, 158, 70)
GOLD_DARK = (128, 92, 34)
INK = (26, 18, 14)
CREAM = (233, 226, 210)
RED = (156, 42, 34)


def bez(p0, p1, p2, p3, n=40):
    return [((1 - t) ** 3 * p0[0] + 3 * (1 - t) ** 2 * t * p1[0] + 3 * (1 - t) * t * t * p2[0] + t ** 3 * p3[0],
             (1 - t) ** 3 * p0[1] + 3 * (1 - t) ** 2 * t * p1[1] + 3 * (1 - t) * t * t * p2[1] + t ** 3 * p3[1])
            for t in (i / n for i in range(n + 1))]


def to_px(pts):
    k = PX * SS
    return [((x - X0) * k, (y - Y0) * k) for x, y in pts]


def main():
    w, h = int((X1 - X0) * PX * SS), int((Y1 - Y0) * PX * SS)
    k = PX * SS
    # The crescent: the same outline as the drawn part.
    top = bez((-36, -47), (-30, -62), (-16, -80), (4, -81)) + bez((4, -81), (24, -80), (36, -62), (42, -47))[1:]
    base = bez((42, -47), (26, -52), (-20, -52), (-36, -47))[1:]
    shape = to_px(top + base)

    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).polygon(shape, fill=255)

    # Felt: lit from the upper front, darker towards the back and the brim.
    felt = Image.new("RGB", (w, h), FELT)
    px = felt.load()
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            u = x / w
            v = y / h
            light = max(0.0, 1.0 - math.hypot(u - 0.62, v - 0.25) * 1.9) * 0.55
            c = tuple(int(FELT[i] + (FELT_LIGHT[i] - FELT[i]) * light) for i in range(3))
            for dx in (0, 1):
                for dy in (0, 1):
                    if x + dx < w and y + dy < h:
                        px[x + dx, y + dy] = c
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    img.paste(felt, (0, 0), mask)
    d = ImageDraw.Draw(img)

    # Engraved hatching on the shaded back half, clipped to the felt.
    hatch = Image.new("L", (w, h), 0)
    hd = ImageDraw.Draw(hatch)
    for i in range(-h, w, int(2.2 * k)):
        hd.line([(i, h), (i + h * 0.6, 0)], fill=110, width=max(1, int(0.35 * k)))
    fade = Image.linear_gradient("L").rotate(90).resize((w, h))   # strong at the back (left), gone at the front
    hatch = Image.composite(hatch, Image.new("L", (w, h), 0), Image.eval(fade, lambda a: 255 if a > 120 else int(a * 2)))
    hatch = Image.composite(hatch, Image.new("L", (w, h), 0), mask)
    img.paste((14, 12, 18, 255), (0, 0), hatch)

    # Gold edging just inside the top arc, the gold band at the base, the cockade.
    edge = bez((-32, -50), (-26, -63), (-13, -77), (4, -78)) + bez((4, -78), (22, -77), (33, -63), (38, -50))[1:]
    d.line(to_px(edge), fill=GOLD_DARK, width=int(2.4 * k), joint="curve")
    d.line(to_px(edge), fill=GOLD, width=int(1.5 * k), joint="curve")
    band = bez((-30, -48), (-14, -52), (24, -52), (36, -48)) + [(36, -45)] + bez((36, -45), (24, -49), (-14, -49), (-30, -45))[1:]
    d.polygon(to_px(band), fill=GOLD, outline=GOLD_DARK)
    cx, cy = (12 - X0) * k, (-61 - Y0) * k
    for r, col in ((4.9, INK), (4.5, CREAM), (2.6, GOLD_DARK), (2.2, RED)):
        d.ellipse((cx - r * k, cy - r * k, cx + r * k, cy + r * k), fill=col)
    for a in range(0, 360, 30):   # the cockade's pleats
        t = math.radians(a)
        d.line([(cx + math.cos(t) * 2.6 * k, cy + math.sin(t) * 2.6 * k), (cx + math.cos(t) * 4.4 * k, cy + math.sin(t) * 4.4 * k)],
               fill=(190, 180, 160), width=max(1, int(0.3 * k)))

    # Ink outline around the whole hat.
    d.line(shape + [shape[0]], fill=INK, width=int(1.1 * k), joint="curve")

    img = img.resize((w // SS, h // SS), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1, 60, 2))
    bbox = img.getbbox()
    img = img.crop(bbox)
    out = os.path.join(LIB, "lib", "gear_captain.png")
    img.save(out)

    rect = [round(X0 + bbox[0] / PX, 2), round(Y0 + bbox[1] / PX + SEAT, 2), round((bbox[2] - bbox[0]) / PX, 2),
            round((bbox[3] - bbox[1]) / PX, 2)]
    lib_json = os.path.join(LIB, "lib.json")
    lib = json.load(open(lib_json, encoding="utf-8"))
    lib["parts"]["gear_captain"] = {"gain": 1.6667, "layers": {}, "png": "res://assets/art/painted/lib/gear_captain.png",
                                    "rect": rect, "sheet": "drawn_hat"}
    lib["parts"] = dict(sorted(lib["parts"].items()))
    with open(lib_json, "w", encoding="utf-8") as f:
        f.write(json.dumps(lib, indent=1, ensure_ascii=False) + "\n")
    print("wrote", out, img.size, "rect", rect)


if __name__ == "__main__":
    main()
