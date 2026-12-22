#!/usr/bin/env python3
"""Cuts a painted rig sheet into skinned layers for RigFigure (scripts/ui/rig_figure.gd); see docs/art/CHARACTER_RIG.md.
    python3 tools/cut_rig.py <set_name> <sheet.png> [--build m|f]
    python3 tools/cut_rig.py --placeholders          # placeholder sets from the templates themselves
The sheet must be painted on art/rig/templates/base_<build>.png (same size, layers in the same places).
- Keys out the pure-green background (and the dark-green guides).
- Cuts each layer's column (the five template columns), crops it to its paint, saves
  assets/art/rig/<set>/<layer>.png.
- Covers each layer with a grid mesh (12 px cells, only cells that touch paint), and weights every vertex to the
  layer's bones by distance to each bone segment (smooth near joints, so a bend stretches instead of splitting).
- Writes assets/art/rig/<set>.json: the skeleton (bones with parent, start and end in sheet pixels) and, per layer,
  the png, its offset in the sheet, vertices, triangles and weights.
Needs Pillow and numpy.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
TEMPLATES = os.path.join(ROOT, "art", "rig", "templates")
OUT = os.path.join(ROOT, "assets", "art", "rig")
CELL = 12
LAYERS = ["back_arm", "back_leg", "body", "front_leg", "front_arm"]
# Layer bones -> skeleton bone names (b_ = back, f_ = front) and parents.
SIDE = {"back_arm": "b", "back_leg": "b", "front_leg": "f", "front_arm": "f"}
PARENTS = {"pelvis": "", "spine": "pelvis", "neck": "spine", "head": "neck",
           "b_upper_arm": "spine", "b_fore_arm": "b_upper_arm", "b_hand": "b_fore_arm",
           "f_upper_arm": "spine", "f_fore_arm": "f_upper_arm", "f_hand": "f_fore_arm",
           "b_thigh": "pelvis", "b_shin": "b_thigh", "b_foot": "b_shin",
           "f_thigh": "pelvis", "f_shin": "f_thigh", "f_foot": "f_shin"}
# Where each limb layer sits against the body, in heads (back limbs a little behind, front a little ahead).
SHIFT = {"back_arm": -0.10, "back_leg": -0.08, "front_leg": 0.05, "front_arm": 0.06}


def key_alpha(rgb):
    r, g, b = rgb[..., 0].astype(int), rgb[..., 1].astype(int), rgb[..., 2].astype(int)
    green = (g - np.maximum(r, b)) > 90
    return np.where(green, 0, 255).astype(np.uint8)


def seg_dist(p, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-6), 0.0, 1.0)
    return np.linalg.norm(p - (a + np.outer(t, ab)), axis=1)


def cut(set_name, sheet_path, build, placeholder=False):
    meta = json.load(open(os.path.join(TEMPLATES, "base_%s.json" % build)))
    head = meta["px_per_head"]
    img = Image.open(sheet_path).convert("RGB")
    tpl = Image.open(os.path.join(TEMPLATES, "base_%s.png" % build)).convert("RGB")
    if img.size != tpl.size:
        img = img.resize(tpl.size, Image.LANCZOS)
    rgb = np.asarray(img)
    alpha = key_alpha(rgb)
    if placeholder:   # grey silhouettes -> flat skin with an ink edge; guide lines inside them are painted over
        t = rgb.astype(int)
        grey = (abs(t[..., 0] - t[..., 1]) < 8) & (abs(t[..., 1] - t[..., 2]) < 8)
        solid = Image.fromarray((grey * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.MinFilter(9))
        solid = np.asarray(solid) > 0
        edge = grey & (t[..., 0] < 120)
        out = rgb.copy()
        out[solid] = (214, 170, 132)
        out[edge] = (52, 36, 26)
        rgb = out
        alpha = np.where(solid, 255, 0).astype(np.uint8)
    rgba = np.dstack([rgb, alpha])
    xs = [meta["layers"][n]["center_x"] for n in LAYERS]
    bounds = [0] + [(xs[i] + xs[i + 1]) // 2 for i in range(len(xs) - 1)] + [rgb.shape[1]]
    body_cx = meta["layers"]["body"]["center_x"]
    os.makedirs(os.path.join(OUT, set_name), exist_ok=True)
    bones = {}
    layers = {}
    for li, name in enumerate(LAYERS):
        x0, x1 = bounds[li], bounds[li + 1]
        a = alpha[:, x0:x1]
        ys, xs_ = np.nonzero(a)
        if len(ys) == 0:
            continue
        top, bot = int(max(ys.min() - 4, 0)), int(min(ys.max() + 5, a.shape[0]))
        left, right = int(max(xs_.min() - 4, 0) + x0), int(min(xs_.max() + 5, a.shape[1]) + x0)
        crop = Image.fromarray(rgba[top:bot, left:right], "RGBA")
        crop.save(os.path.join(OUT, set_name, name + ".png"))
        # Placement: limb layers move so their root joint meets the body socket.
        dx = 0.0 if name == "body" else (body_cx - meta["layers"][name]["center_x"]) + SHIFT[name] * head
        # Bones of this layer, in assembled sheet coordinates.
        lb = []
        for bd in meta["layers"][name]["bones"]:
            bn = bd["bone"]
            if name != "body":
                bn = "%s_%s" % (SIDE[name], bn.replace("thigh", "thigh").replace("upper_arm", "upper_arm"))
            fr = [float(bd["from"][0] + dx), float(bd["from"][1])]
            to = [float(bd["to"][0] + dx), float(bd["to"][1])]
            bones[bn] = {"parent": PARENTS.get(bn, "spine"), "from": fr, "to": to}
            lb.append(bn)
        # Grid mesh over the paint.
        sub = alpha[top:bot, left:right] > 0
        dil = np.asarray(Image.fromarray((sub * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
        h, w = sub.shape
        nx, ny = w // CELL + 2, h // CELL + 2
        vid = {}
        verts, tris = [], []

        def v(ix, iy):
            k = (ix, iy)
            if k not in vid:
                vid[k] = len(verts)
                verts.append([min(ix * CELL, w), min(iy * CELL, h)])
            return vid[k]

        for iy in range(ny - 1):
            for ix in range(nx - 1):
                cx0, cy0 = ix * CELL, iy * CELL
                if cx0 >= w or cy0 >= h:
                    continue
                if not dil[cy0:min(cy0 + CELL, h), cx0:min(cx0 + CELL, w)].any():
                    continue
                a0, b0, c0, d0 = v(ix, iy), v(ix + 1, iy), v(ix + 1, iy + 1), v(ix, iy + 1)
                tris += [[a0, b0, c0], [a0, c0, d0]]
        P = np.array(verts, float) + np.array([left + dx, top])   # vertex positions in assembled sheet coords
        D = np.stack([seg_dist(P, bones[b]["from"], bones[b]["to"]) for b in lb], axis=1)
        W = 1.0 / np.power(D + 6.0, 4)
        W = W / W.sum(axis=1, keepdims=True)
        W[W < 0.02] = 0.0
        W = W / W.sum(axis=1, keepdims=True)
        layers[name] = {"png": "res://assets/art/rig/%s/%s.png" % (set_name, name),
                        "offset": [round(float(left + dx), 2), top], "size": [right - left, bot - top],
                        "vertices": [[round(x, 2), round(y, 2)] for x, y in P.tolist()],
                        "uv": verts, "triangles": tris,
                        "weights": {b: [round(float(x), 4) for x in W[:, i]] for i, b in enumerate(lb)}}
    # The pelvis: a root bone at the hip socket, pointing up a little.
    hip = meta["sockets"]["hip_y"]
    bones["pelvis"] = {"parent": "", "from": [float(body_cx), float(hip)], "to": [float(body_cx), float(hip - 0.3 * head)]}
    for k in ("spine",):
        if k in bones:
            bones[k]["parent"] = "pelvis"
    out = {"build": build, "px_per_head": head, "origin": [float(body_cx), float(meta["sockets"]["sole_y"])],
           "order": LAYERS, "bones": bones, "layers": layers,
           "sockets": {"grip_f": "f_hand", "grip_b": "b_hand", "helm": "head", "cape": "spine"}}
    with open(os.path.join(OUT, set_name + ".json"), "w") as f:
        json.dump(out, f, separators=(",", ":"))
    print("wrote %s: %d bones, %s" % (set_name, len(bones), ", ".join("%s %d tris" % (n, len(l["triangles"])) for n, l in layers.items())))


if __name__ == "__main__":
    if "--placeholders" in sys.argv:
        for b in ("m", "f"):
            cut("placeholder_%s" % b, os.path.join(TEMPLATES, "base_%s.png" % b), b, placeholder=True)
    else:
        args = [a for a in sys.argv[1:] if not a.startswith("--")]
        build = sys.argv[sys.argv.index("--build") + 1] if "--build" in sys.argv else "m"
        args = [a for a in args if a not in ("m", "f")]
        cut(args[0], args[1], build)
