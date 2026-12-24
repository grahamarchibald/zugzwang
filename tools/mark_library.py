#!/usr/bin/env python3
"""Writes the "at" marks in art/painted/library.json for painted rigid-part sheets (gear and creatures), so
`tools/cut_parts.py --library` can cut them without hand-measured pixels:

    python3 tools/mark_library.py [sheet ...]        all sheets in SHEETS when none are named
    python3 tools/mark_library.py --show DIR          also draw each sheet with its matches to DIR/<sheet>.png

Each template part (art/painted/templates/<sheet>.json: its box on the 1200x1800 template) is matched to the painted
piece on art/painted/src/<sheet>.png that covers most of its box, scaled to the painted sheet. Gemini moves pieces
a little, and now and then paints one somewhere else (the jackal's head): a part whose box covers no piece takes the
nearest unclaimed piece of a similar size. Hand-set keys already in library.json (fit, crop, dx, dy, s, slots) are
kept; only "at" is rewritten. Parts listed in SKIP are left out (and dropped from the file). Needs Pillow, numpy and
scipy (a flood-fill fallback is used without it).
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
SRC = os.path.join(ROOT, "art", "painted", "src")
TPL = os.path.join(ROOT, "art", "painted", "templates")
LIB = os.path.join(ROOT, "art", "painted", "library.json")

GEAR = ["blades", "hafts", "offhands", "capes", "pauldrons", "headgear_b"]
CREATURES = ["wolf", "jackal", "bear", "bat", "golem", "warden", "burrowkin", "scarecrow"]
SHEETS = GEAR + CREATURES
# Left drawn: the glowing off-hand things read better as the drawn parts (their glow is part of the drawing, and the
# painted ones, chain and all, shrink to a speck at the drawn part's height).
SKIP = {"offhands": ("off_brazier", "off_censer", "off_root", "off_snowglass")}
# Hand fixes where Gemini joined two pieces: sheet pixel "at" and a "crop" box that splits them, or a "mask" box that
# keeps part of a piece at the whole piece's size and place.
OVERRIDE = {
    "wolf": {"wolf_body": {"at": [414, 653], "mask": [[0, 0], [600, 0], [600, 525], [645, 560], [675, 640], [700, 1264], [0, 1264]]}},   # painted with its neck and head on
    "capes": {"cape_cloth_t2": {"at": [453, 445], "mask": [[0, 0], [848, 0], [848, 671], [530, 671], [300, 665], [0, 665]], "drop_grey": True},   # stood on a rocker
              "cape_cloak_t2": {"at": [171, 456], "drop_grey": True}, "cape_plate_t2": {"at": [714, 422], "drop_grey": True}},   # template necks
    "golem": {"golem_fist": {"at": [700, 860], "crop": [598, 760, 830, 960]}},   # painted as a forearm block + fist
}


def default_fit(sheet, part):
    if sheet in CREATURES:
        return {"fit": "box"}
    if sheet == "headgear_b":
        return {"fit": "w"}
    if part.startswith("pauldron_"):
        return {"fit": "box"}
    if sheet == "offhands":   # the shield face and the book's leather take the off-hand colour, as drawn
        return {"fit": "w" if part == "off_tome" else "h", "slots": {"main": "off"}}
    return {"fit": "h"}


def components(mask):
    try:
        from scipy import ndimage
        lab, n = ndimage.label(mask)
        return lab, n
    except ImportError:
        lab = np.zeros(mask.shape, np.int32)
        n = 0
        img = Image.fromarray((mask * 255).astype(np.uint8), "L")
        ys, xs = np.nonzero(mask)
        for y, x in zip(ys, xs):
            if lab[y, x]:
                continue
            n += 1
            m = img.copy()
            ImageDraw.floodfill(m, (int(x), int(y)), 128)
            lab[np.asarray(m) == 128] = n
        return lab, n


def sheet_alpha(path):
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    return (g - np.maximum(r, b)) < 50.0


def match(sheet):
    t = json.load(open(os.path.join(TPL, sheet + ".json")))
    path = os.path.join(SRC, sheet + ".png")
    solid = sheet_alpha(path)
    H, W = solid.shape
    kx, ky = W / float(t["size"][0]), H / float(t["size"][1])
    lab, n = components(solid)
    areas = np.bincount(lab.ravel(), minlength=n + 1)
    big = [i for i in range(1, n + 1) if areas[i] >= 0.0015 * W * H]
    out, claimed = {}, set()
    parts = sorted(t["parts"].items(), key=lambda kv: -(kv[1]["tbox"][2] - kv[1]["tbox"][0]) * (kv[1]["tbox"][3] - kv[1]["tbox"][1]))
    pending = []
    for name, tp in parts:
        x0, y0, x1, y1 = tp["tbox"]
        bx = (int(x0 * kx), int(y0 * ky), int(x1 * kx) + 1, int(y1 * ky) + 1)
        sub = lab[bx[1]:bx[3], bx[0]:bx[2]]
        best, cover, tcov = None, 0.0, 0.0
        for i in big:
            if i in claimed:
                continue
            hit = float((sub == i).sum())
            c = hit / areas[i]
            if c > cover:
                best, cover, tcov = i, c, hit / max(sub.size, 1)
        # a piece mostly inside the box, or one that fills most of a thin box (a foot painted taller than its slot)
        if best is not None and (cover >= 0.35 or tcov >= 0.4):
            claimed.add(best)
            out[name] = (best, cover, bx)
        else:
            pending.append((name, bx))
    for name, bx in pending:
        cx, cy = (bx[0] + bx[2]) / 2.0, (bx[1] + bx[3]) / 2.0
        want = (bx[2] - bx[0]) * (bx[3] - bx[1]) * 0.45
        best, bd = None, 1e18
        for i in big:
            if i in claimed:
                continue
            ys, xs = np.nonzero(lab == i)
            ratio = areas[i] / max(want, 1.0)
            if ratio < 0.2 or ratio > 5.0:
                continue
            d = (xs.mean() - cx) ** 2 + (ys.mean() - cy) ** 2
            if d < bd:
                best, bd = i, d
        if best is not None:
            claimed.add(best)
            out[name] = (best, 1.0, None)
    marks = {}
    for name, (i, cover, bx) in out.items():
        m = lab == i
        crop = None
        if 0.35 <= cover < 0.6 and bx is not None:
            # only partly in its box (joined to smoke, a chain, a neighbour): keep the box, a little widened
            mx, my = int((bx[2] - bx[0]) * 0.15), int((bx[3] - bx[1]) * 0.15)
            crop = [max(0, bx[0] - mx), max(0, bx[1] - my), min(W, bx[2] + mx), min(H, bx[3] + my)]
            inside = np.zeros_like(m)
            inside[crop[1]:crop[3], crop[0]:crop[2]] = True
            m = m & inside
        ys, xs = np.nonzero(m)
        cx, cy = xs.mean(), ys.mean()
        k = int(np.argmin((xs - cx) ** 2 + (ys - cy) ** 2))
        marks[name] = {"at": [int(xs[k]), int(ys[k])], "cover": round(float(cover), 2), "crop": crop,
                       "box": [int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1]}
    for name, o in OVERRIDE.get(sheet, {}).items():
        marks[name] = {"at": o["at"], "cover": 1.0, "crop": o.get("crop"), "mask": o.get("mask"),
                       "box": o.get("crop", o["at"] * 2)}
    missing = [p for p in t["parts"] if p not in marks]
    return marks, missing, (kx, ky), t


def show(sheet, marks, k, t, out_dir):
    im = Image.open(os.path.join(SRC, sheet + ".png")).convert("RGB")
    d = ImageDraw.Draw(im)
    for name, tp in t["parts"].items():
        x0, y0, x1, y1 = tp["tbox"]
        d.rectangle([x0 * k[0], y0 * k[1], x1 * k[0], y1 * k[1]], outline=(255, 0, 0), width=2)
    for name, m in marks.items():
        d.rectangle(m["box"], outline=(255, 255, 0), width=3)
        x, y = m["at"]
        d.ellipse([x - 8, y - 8, x + 8, y + 8], fill=(255, 0, 255))
        d.text((m["box"][0] + 4, m["box"][1] + 4), name.split("_", 1)[1] if sheet in CREATURES else name, fill=(0, 0, 0))
    im.save(os.path.join(out_dir, sheet + ".png"))


def main():
    args = sys.argv[1:]
    out_dir = None
    if "--show" in args:
        i = args.index("--show")
        out_dir = args[i + 1]
        del args[i:i + 2]
        os.makedirs(out_dir, exist_ok=True)
    names = args or SHEETS
    lib = json.load(open(LIB))
    for sheet in names:
        if not os.path.exists(os.path.join(SRC, sheet + ".png")):
            print("%-11s no painted sheet" % sheet)
            continue
        marks, missing, k, t = match(sheet)
        old = lib.get(sheet, {})
        new = {}
        for name in t["parts"]:
            if name not in marks or name in SKIP.get(sheet, ()):
                continue
            entry = dict(default_fit(sheet, name))
            entry.update({kk: v for kk, v in old.get(name, {}).items() if kk not in ("at", "crop", "mask")})
            entry["at"] = marks[name]["at"]
            if marks[name]["crop"]:
                entry["crop"] = marks[name]["crop"]
            if marks[name].get("mask"):
                entry["mask"] = marks[name]["mask"]
            new[name] = entry
        lib[sheet] = new
        weak = [n for n, m in marks.items() if m["cover"] < 0.6]
        print("%-11s %d parts%s%s" % (sheet, len(new), "  missing: " + ", ".join(missing) if missing else "",
                                       "  placed by distance or weak: " + ", ".join(weak) if weak else ""))
        if out_dir:
            show(sheet, marks, k, t, out_dir)
    with open(LIB, "w") as f:
        f.write(dump(lib))


def dump(lib):
    """library.json's own layout: a line per sheet key and per part, so a diff shows which marks moved."""
    out = []
    for key, val in lib.items():
        if not isinstance(val, dict) or key.startswith("_"):
            out.append(" %s: %s" % (json.dumps(key), json.dumps(val, ensure_ascii=False)))
            continue
        rows = ["  %s: %s" % (json.dumps(p), json.dumps(v, ensure_ascii=False)) for p, v in val.items()]
        out.append(" %s: {\n%s\n }" % (json.dumps(key), ",\n".join(rows)))
    return "{\n" + ",\n".join(out) + "\n}\n"


if __name__ == "__main__":
    main()
