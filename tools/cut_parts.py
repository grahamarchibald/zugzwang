#!/usr/bin/env python3
"""Cuts painted figure parts out of generated sheets and writes them for the game (see art/painted/sets.json):

    python3 tools/cut_parts.py [set ...]               hand-measured sets in art/painted/sets.json
    python3 tools/cut_parts.py --templates [sheet ...] sheets painted over a template -> the part library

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


def blob(alpha, seed, reach=40):
    """The opaque piece at `seed` (or the nearest one within `reach` px): a bool mask, or None."""
    solid = alpha > 0.5
    sx, sy = seed
    if not solid[sy, sx]:
        ys, xs = np.nonzero(solid[max(0, sy - reach):sy + reach, max(0, sx - reach):sx + reach])
        if len(xs) == 0:
            return None
        i = int(np.argmin((xs + max(0, sx - reach) - sx) ** 2 + (ys + max(0, sy - reach) - sy) ** 2))
        sx, sy = int(xs[i]) + max(0, sx - reach), int(ys[i]) + max(0, sy - reach)
    mask = Image.fromarray((solid * 255).astype(np.uint8), "L").copy()
    ImageDraw.floodfill(mask, (sx, sy), 128)
    return np.asarray(mask) == 128


def build_library(sheets, src=SRC):
    """Cut every painted sheet that follows a template (art/painted/templates/) into the part library:
    assets/art/painted/lib/<part>.png and lib.json, keyed by the drawn part each piece replaces. Each piece is
    found from its seed and stretched onto its silhouette's box, so the rig's joints fit it without any tuning."""
    tdir = os.path.join(ROOT, "art", "painted", "templates")
    lib_json = os.path.join(OUT, "lib.json")
    lib = json.load(open(lib_json)) if os.path.exists(lib_json) else {"parts": {}}
    os.makedirs(os.path.join(OUT, "lib"), exist_ok=True)
    for sheet in sheets:
        t = json.load(open(os.path.join(tdir, sheet + ".json")))
        path = next((os.path.join(src, sheet + e) for e in (".png", ".jpg", ".jpeg", ".webp")
                     if os.path.exists(os.path.join(src, sheet + e))), None)
        if path is None:
            print("%-13s no painted sheet yet" % sheet)
            continue
        # the painter may return another size: lay it over the template
        im = Image.open(path).convert("RGB").resize(tuple(t["size"]), Image.LANCZOS)
        a = np.asarray(im).astype(np.float32)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        green = g - np.maximum(r, b)
        alpha = np.clip((120.0 - green) / 70.0, 0.0, 1.0)
        g2 = np.minimum(g, np.maximum(r, b) + np.clip(green, 0, 12))
        k = float(t["scale"])
        for part, p in t["parts"].items():
            m = blob(alpha, p["seed"])
            if m is None:
                print("  %s: nothing painted near its seed, skipped" % part)
                continue
            keep = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
            ys, xs = np.nonzero(m)
            bx0, by0, bx1, by1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
            tx0, ty0, tx1, ty1 = p["tbox"]
            sw, sh = (bx1 - bx0) / (tx1 - tx0), (by1 - by0) / (ty1 - ty0)
            if not (0.7 < sw < 1.4 and 0.7 < sh < 1.4):
                print("  %s: painted %.0f%% x %.0f%% of its outline, check it" % (part, sw * 100, sh * 100))
            crop = np.dstack([r, g2, b, alpha * keep * 255.0])[by0:by1, bx0:bx1].clip(0, 255).astype(np.uint8)
            # stretch onto the silhouette's box at 4 px per unit
            w_u, h_u = (tx1 - tx0) / k, (ty1 - ty0) / k
            img = Image.fromarray(crop, "RGBA").resize((max(1, round(w_u * PX_PER_UNIT)), max(1, round(h_u * PX_PER_UNIT))),
                                                       Image.LANCZOS)
            img.save(os.path.join(OUT, "lib", part + ".png"), optimize=True)
            px, py = p["pivot"]
            lib["parts"][part] = {
                "png": "res://assets/art/painted/lib/%s.png" % part,
                "rect": [round((tx0 - px) / k, 2), round((ty0 - py) / k, 2), round(w_u, 2), round(h_u, 2)],
                "sheet": sheet,
            }
            for alias in p.get("also", []):
                lib["parts"][alias] = dict(lib["parts"][part])
        print("%-13s cut" % sheet)
    with open(lib_json, "w") as f:
        json.dump(lib, f, indent=1, sort_keys=True)
    print("library: %d parts" % len(lib["parts"]))


def main():
    args = sys.argv[1:]
    if "--templates" in args:
        tdir = os.path.join(ROOT, "art", "painted", "templates")
        names = [a for a in args if not a.startswith("-")] or sorted(
            f[:-5] for f in os.listdir(tdir) if f.endswith(".json"))
        build_library(names)
        return
    sets = json.load(open(SETS))
    names = [a for a in args if not a.startswith("-")] or [k for k in sets if not k.startswith("_")]
    for n in names:
        build(n, sets[n])


if __name__ == "__main__":
    main()
