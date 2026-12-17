#!/usr/bin/env python3
"""Cuts painted figure parts out of generated sheets and writes them for the game (see art/painted/sets.json):

    python3 tools/cut_parts.py [set ...]

- reads art/painted/src/<sheet>.jpg|png: pieces drawn on a flat, pure green background
- writes assets/art/painted/<set>/<part>.png (transparent, 4 px per art unit) and assets/art/painted/<set>.json
  (each part's rectangle around its joint, in art units, and where the child joints hang) for ArtFigure.

Each part in sets.json gives the box to cut, its pivot (the joint it turns about), its scale (sheet pixels per art
unit) and the sheet pixels where its children hang. Only the piece touching the pivot is kept, so a neighbour that
pokes into the box is dropped. Needs Pillow and numpy.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
SETS = os.path.join(ROOT, "art", "painted", "sets.json")
SRC = os.path.join(ROOT, "art", "painted", "src")
OUT = os.path.join(ROOT, "assets", "art", "painted")
PX_PER_UNIT = 4.0


def load_sheet(name):
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        p = os.path.join(SRC, name + ext)
        if os.path.exists(p):
            return np.asarray(Image.open(p).convert("RGB")).astype(np.float32)
    raise SystemExit("no sheet " + name)


def cut(sheet, box, pivot):
    """The piece under `pivot` inside `box`, keyed off the green: RGBA uint8 array and the box's offset."""
    x0, y0, x1, y1 = box
    a = sheet[y0:y1, x0:x1]
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    green = g - np.maximum(r, b)
    alpha = np.clip((120.0 - green) / 70.0, 0.0, 1.0)
    # keep only the piece connected to the pivot
    mask = Image.fromarray(((alpha > 0.5) * 255).astype(np.uint8), "L").copy()
    seed = (int(pivot[0] - x0), int(pivot[1] - y0))
    if mask.getpixel(seed) != 255:
        raise SystemExit("pivot %s is not on the piece in box %s" % (pivot, box))
    ImageDraw.floodfill(mask, seed, 128)
    keep = np.asarray(mask) == 128
    keep = np.asarray(Image.fromarray((keep * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    alpha = alpha * keep
    # despill: no green fringe on the soft edge
    g = np.minimum(g, np.maximum(r, b) + np.clip(green, 0, 12))
    rgba = np.dstack([r, g, b, alpha * 255.0]).clip(0, 255).astype(np.uint8)
    return rgba


def build(set_name, spec):
    os.makedirs(os.path.join(OUT, set_name), exist_ok=True)
    sheets = {}
    out = {"hide": spec.get("hide", []), "parts": {}}
    for role, p in spec["parts"].items():
        if p["sheet"] not in sheets:
            sheets[p["sheet"]] = load_sheet(p["sheet"])
        rgba = cut(sheets[p["sheet"]], p["box"], p["pivot"])
        k = PX_PER_UNIT / float(p["scale"])
        h, w = rgba.shape[:2]
        img = Image.fromarray(rgba, "RGBA").resize((max(1, round(w * k)), max(1, round(h * k))), Image.LANCZOS)
        png = os.path.join(OUT, set_name, role + ".png")
        img.save(png, optimize=True)
        s = float(p["scale"])
        px, py = p["pivot"]
        entry = {
            "png": "res://assets/art/painted/%s/%s.png" % (set_name, role),
            "rect": [round((p["box"][0] - px) / s, 2), round((p["box"][1] - py) / s, 2), round(w / s, 2), round(h / s, 2)],
            "joints": {j: [round((x - px) / s, 2), round((y - py) / s, 2)] for j, (x, y) in p.get("joints", {}).items()},
        }
        if "sole" in p:
            entry["sole"] = round((p["sole"] - py) / s, 2)
        out["parts"][role] = entry
    # How high the hips stand: thigh + shin + ankle to sole, as the parts hang at rest.
    pa = out["parts"]
    if all(k in pa for k in ("thigh", "shin", "boot")):
        out["pelvis_height"] = round(pa["thigh"]["joints"]["shin"][1] + pa["shin"]["joints"]["boot"][1]
                                     + pa["boot"].get("sole", 18) - 4, 2)
    with open(os.path.join(OUT, set_name + ".json"), "w") as f:
        json.dump(out, f, indent=1)
    print("wrote %s: %d parts" % (set_name, len(out["parts"])))


def main():
    sets = json.load(open(SETS))
    names = [a for a in sys.argv[1:] if not a.startswith("-")] or [k for k in sets if not k.startswith("_")]
    for n in names:
        build(n, sets[n])


if __name__ == "__main__":
    main()
