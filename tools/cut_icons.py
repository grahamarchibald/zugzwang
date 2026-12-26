#!/usr/bin/env python3
"""Cuts the painted item icons and brand pictures (0.72) into the game.

    python3 tools/cut_icons.py                                  # everything painted so far
    python3 tools/cut_icons.py --sheet icons_03 --take 2        # one sheet, from its second take
    python3 tools/cut_icons.py --sheet icons_03 --take 2 --only iron_shield

Reads art/gemini/icons/<sheet>.png (or .jpg; <sheet>.takeN.png with --take N) and docs/art/GEMINI_ICONS.md for which
item sits in which cell. Each object is keyed off the green, freed of green fringes, trimmed and centred on a
192 px square: assets/art/items/<item>.png. An object may lean over its cell's edge: it goes to the cell that holds most of
it. Prints what looks wrong (an empty cell, two objects grown together) and saves art/gemini/icons/cut.jpg to look over.
art/gemini/brand/crest.png and atlas.png become assets/art/ui/brand/crest.png and atlas.jpg; run
tools/make_crest.py --icons after a new crest. Afterwards: godot --headless --path . --import
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gemini_paint import EXTS, ROOT, icon_sheets  # noqa: E402

SRC = os.path.join(ROOT, "art", "gemini", "icons")
OUT = os.path.join(ROOT, "assets", "art", "items")
BRAND_SRC = os.path.join(ROOT, "art", "gemini", "brand")
BRAND_OUT = os.path.join(ROOT, "assets", "art", "ui", "brand")
SIDE = 192


def find(folder, name, take=0):
    base = os.path.join(folder, name + (".take%d" % take if take else ""))
    return next((base + e for e in EXTS if os.path.exists(base + e)), None)


def key(img):
    """RGBA with the green ground gone: alpha from how much greener a pixel is than its red and blue, so a dull moss
    or pine stays; what is left of the green on soft edges is pulled down to the other channels."""
    a = np.asarray(img.convert("RGB")).astype(float)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    spill = g - np.maximum(r, b)                      # pure ground about 200 and up, moss below 50
    alpha = 1.0 - np.clip((spill - 60) / 80, 0, 1)
    g2 = np.where(spill > 45, np.maximum(r, b) + 45 * (alpha > 0.99), g)
    edge = ndimage.binary_dilation(alpha < 0.5, iterations=2)
    g2 = np.where(edge, np.minimum(g2, np.maximum(r, b)), g2)
    return np.dstack([r, g2, b, alpha * 255])


def square(px, side=SIDE, pad=6):
    ys, xs = np.nonzero(px[..., 3] > 40)
    cut = Image.fromarray(px[ys.min():ys.max() + 1, xs.min():xs.max() + 1].clip(0, 255).astype(np.uint8), "RGBA")
    k = (side - 2 * pad) / max(cut.size)
    # resize with the colour weighted by alpha, or the keyed-out ground bleeds back into the rim
    p = np.asarray(cut).astype(float)
    p[..., :3] *= p[..., 3:] / 255
    size = (max(1, round(cut.width * k)), max(1, round(cut.height * k)))
    ch = [np.asarray(Image.fromarray(p[..., i].astype(np.float32), "F").resize(size, Image.LANCZOS)) for i in range(4)]
    al = np.clip(ch[3], 0, 255)
    q = np.dstack([np.where(al > 1, c * 255 / np.maximum(al, 1), 0) for c in ch[:3]] + [al])
    cut = Image.fromarray(q.clip(0, 255).astype(np.uint8), "RGBA")
    out = Image.new("RGBA", (side, side))
    out.paste(cut, ((side - cut.width) // 2, (side - cut.height) // 2))
    return out


def cut_sheet(path, n, items):
    """{item id: 192 px icon}, [notes]."""
    px = key(Image.open(path))
    h, w = px.shape[:2]
    solid = px[..., 3] > 110
    near = ndimage.binary_dilation(solid, iterations=max(2, w // 200))   # loose bits (sparks, smoke) join their object
    lab, count = ndimage.label(near)
    lab = lab * solid
    owner, notes = {}, []
    for k in range(1, count + 1):
        ys, xs = np.nonzero(lab == k)
        if len(ys) < (w / n) ** 2 * 0.0008:
            continue                                   # specks
        cell = np.bincount(np.minimum(ys * n // h, n - 1) * n + np.minimum(xs * n // w, n - 1), minlength=n * n)
        best = int(cell.argmax())
        owner.setdefault(best, []).append(k)
        busy = [int(c) for c in np.nonzero(cell > cell.sum() * 0.3)[0]]
        if len(busy) > 1:
            notes.append("objects grown together in cells %s" % ", ".join(items[c][0] for c in busy if c < len(items)))
    out = {}
    for i, (iid, _d) in enumerate(items):
        if i not in owner:
            notes.append("nothing in the cell of %s" % iid)
            continue
        mine = ndimage.binary_dilation(np.isin(lab, owner[i]), iterations=2)
        p = px.copy()
        p[..., 3] *= mine
        out[iid] = square(p)
    return out, notes


def brand():
    os.makedirs(BRAND_OUT, exist_ok=True)
    p = find(BRAND_SRC, "crest")
    if p:
        square(key(Image.open(p)), 640, 4).save(os.path.join(BRAND_OUT, "crest.png"), optimize=True)
        print("crest cut: now python3 tools/make_crest.py --icons")
    p = find(BRAND_SRC, "atlas")
    if p:
        im = Image.open(p).convert("RGB")
        w, h = im.size
        want = round(w * 9 / 16)
        if want < h:
            im = im.crop((0, (h - want) // 2, w, (h - want) // 2 + want))
        im.resize((2560, 1440), Image.LANCZOS).save(os.path.join(BRAND_OUT, "atlas.jpg"), quality=86)
        print("atlas cut")


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--sheet")
    ap.add_argument("--take", type=int, default=0)
    ap.add_argument("--only", nargs="+")
    a = ap.parse_args()
    os.makedirs(OUT, exist_ok=True)
    seen = []
    for sid, _title, n, items in icon_sheets():
        if a.sheet and sid != a.sheet:
            continue
        path = find(SRC, sid, a.take)
        if not path:
            print("%s  not painted yet" % sid)
            continue
        icons, notes = cut_sheet(path, n, items)
        for iid, im in icons.items():
            if not a.only or iid in a.only:
                im.save(os.path.join(OUT, iid + ".png"), optimize=True)
                seen.append((iid, im))
        print("%s  %d of %d cut" % (sid, len(icons), len(items)) + "".join("\n    look: " + x for x in notes))
    if seen:
        c, per = 120, 12
        W = Image.new("RGB", (per * c, -(-len(seen) // per) * (c + 14)), "#f0e4c8")
        d = ImageDraw.Draw(W)
        for i, (iid, im) in enumerate(seen):
            s = im.resize((112, 112), Image.LANCZOS)
            W.paste(s, (i % per * c + 4, i // per * (c + 14) + 2), s)
            d.text((i % per * c + 4, i // per * (c + 14) + c - 4), iid[:18], fill="#333")
        W.save(os.path.join(SRC, "cut.jpg"), quality=88)
        print("look over", os.path.relpath(os.path.join(SRC, "cut.jpg"), ROOT))
    if not a.sheet:
        brand()


if __name__ == "__main__":
    main()
