#!/usr/bin/env python3
"""Cuts the painted item icons and brand pictures (0.72) into the game.

    python3 tools/cut_icons.py                                  # everything painted so far
    python3 tools/cut_icons.py --sheet icons_03 --take 2        # one sheet, from its second take
    python3 tools/cut_icons.py --sheet icons_03 --take 2 --only iron_shield

Reads art/gemini/icons/<sheet>.png (or .jpg; <sheet>.takeN.png with --take N) and docs/art/GEMINI_ICONS.md for which
item sits in which cell. Each object is keyed off the green, freed of green fringes, trimmed and centred on a
192 px square: assets/art/items/<item>.png. An object may lean over its cell's edge: it goes to the cell that holds most of
it. Prints what looks wrong (an empty cell, two objects grown together) and saves art/gemini/icons/cut.jpg to look over.
art/gemini/brand/crest.png and atlas.png become assets/art/ui/brand/crest.png and atlas.jpg (tools/letter_atlas.py), and
the app icons are made again from the crest. Afterwards: godot --headless --path . --import
"""
import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import letter_atlas  # noqa: E402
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


def grid_lines(a, n):
    """[column mask, row mask] of the cell borders Gemini drew although told not to: near an inner cell edge, lines of
    pixels that are no ground from end to end."""
    solid = (a[..., 1].astype(float) - np.maximum(a[..., 0], a[..., 2])) < 140
    out = []
    for share in (solid.mean(0), solid.mean(1)):
        m = np.zeros(len(share), bool)
        for k in range(1, n):
            c = len(share) * k // n
            r = len(share) // 80
            m[c - r:c + r] = share[c - r:c + r] > 0.68
        out.append(ndimage.binary_dilation(m, iterations=2) if m.any() else m)
    return out


def close_cut(px, cols, rows):
    """Where a border cut an object off (a coat's hem, a staff's foot), an ink edge closes it again."""
    a = px[..., 3] > 110
    ink = np.array([27, 24, 21, 255.0])
    line = np.zeros(a.shape, bool)
    for axis, m in ((1, cols), (0, rows)):
        idx = np.nonzero(m)[0]
        ends = [len(m)] if not len(idx) else [len(m)] + [int(i) for i in idx if not m[max(0, i - 1)]]
        starts = [-1] + [int(i) for i in idx if i + 1 < len(m) and not m[i + 1]]
        for e in ends:
            for t in range(1, 4):
                line[(slice(None), e - t) if axis else (e - t, slice(None))] = True
        for b in starts:
            for t in range(1, 4):
                line[(slice(None), b + t) if axis else (b + t, slice(None))] = True
    px[line & a] = ink
    return px


# Things without any green of their own that caught some from the ground: chains, a glow, a rim.
NO_GREEN = {"ember_brazier", "sunna_censer", "linden_shield", "roadwarden_rod", "frayed_rope"}
# Holes in these objects show the paper behind them (a sheet painted on paper, not on green).
PAPER_HOLES = {"stub_of_candle", "keyring", "coins"}


def paper_key(img, n, items):
    """For a sheet painted on paper in spite of the prompt (its cell borders are green): in each cell the paper is what
    can be reached from the edge without crossing an ink line."""
    a = np.asarray(img.convert("RGB")).astype(float)
    h, w = a.shape[:2]
    alpha = np.zeros((h, w))
    for i in range(min(n * n, len(items))):
        y0, x0 = h * (i // n) // n + 8, w * (i % n) // n + 8
        y1, x1 = h * (i // n + 1) // n - 8, w * (i % n + 1) // n - 8
        c = a[y0:y1, x0:x1]
        ground = np.median(np.concatenate([c[:, :10], c[:, -10:]], 1), axis=1)      # it darkens down the sheet
        ground = ndimage.gaussian_filter1d(ground, 12, axis=0, mode="nearest")
        d = np.abs(c - ground[:, None]).max(-1)
        like = ndimage.gaussian_filter(d, 0.6) < 20
        lab, count = ndimage.label(like)
        rim = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
        out = np.isin(lab, rim[rim > 0])
        if items[i][0] in PAPER_HOLES:
            for k in range(1, count + 1):
                m = lab == k
                if m.sum() > 60 and np.median(d[m]) < 7:
                    out |= m
        al = np.clip(ndimage.gaussian_filter((~out).astype(float), 0.7) * 1.6 - 0.6, 0, 1)
        # the thin shadow strokes beside an object are ink on paper: only what is joined to the object stays
        solid = ndimage.binary_opening(~out, iterations=3)
        solid = ndimage.binary_dilation(solid, iterations=5)
        lab2, _ = ndimage.label(solid)
        keep = np.isin(lab2, [k for k in range(1, lab2.max() + 1) if (lab2 == k).sum() > 900])
        alpha[y0:y1, x0:x1] = al * keep * 255
    return np.dstack([a, alpha])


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
    img = Image.open(path)
    raw = np.asarray(img.convert("RGB")).astype(float)
    if (raw[..., 1] - np.maximum(raw[..., 0], raw[..., 2]) > 140).mean() < 0.2:
        px = paper_key(img, n, items)
    else:
        px = key(img)
        cols, rows = grid_lines(raw, n)
        px[:, cols, 3] = 0
        px[rows, :, 3] = 0
        px = close_cut(px, cols, rows)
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
        if iid in NO_GREEN:
            p[..., 1] = np.minimum(p[..., 1], np.maximum(p[..., 0], p[..., 2]) * (0.86 if iid == "roadwarden_rod" else 0.97))
        out[iid] = square(p)
    return out, notes


def brand():
    os.makedirs(BRAND_OUT, exist_ok=True)
    p = find(BRAND_SRC, "crest")
    if p:
        square(key(Image.open(p)), 640, 4).save(os.path.join(BRAND_OUT, "crest.png"), optimize=True)
        import make_crest
        make_crest.painted()
        make_crest.icons()
    if find(BRAND_SRC, "atlas"):
        letter_atlas.main()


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
