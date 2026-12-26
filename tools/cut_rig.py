#!/usr/bin/env python3
"""Body sets for the skinned figures (0.54; scripts/ui/art_figure.gd, "skinned bodies"; docs/art/CHARACTER_RIG.md).

    python3 tools/cut_rig.py --library            compose sets from the painted part library (interim art)
    python3 tools/cut_rig.py [sheet ...]          cut painted outfit sheets listed in art/rig/sheets.json

A body set dresses a humanoid's torso and skirt, both arms and both legs. It is five layers (back arm, back leg, body,
front leg, front arm), each one continuous painting with a grid mesh whose vertices are weighted to the figure's own
joints, so a bending elbow stretches the paint instead of opening a gap. Head, hair, headgear, cloaks, pauldrons and
weapons stay separate parts of the painted library.

Output: assets/art/rig/<set>.json and assets/art/rig/<set>/<layer>.png (+ _main, _accent, _skin tone layers: grey
luminance with the key's weight as alpha, tinted in game by the look's colours, as in the part library).
Each layer lists its joints (`bones`), the painted bone of each joint in sheet pixels (`seg`), and how the game lays
that bone onto the rig: along the joint to its `child` joint (limb segments), or along a direction `dir` in the joint's
frame (fists, feet, skirts). Mesh: `verts` (sheet pixels), per-vertex two joints `wb` with weights `ww`, and per joint
the triangles drawn at that joint's depth (`chunks`).

--library  reads art/rig/src/library_rest.json (written by `godot --headless --path . -s res://tests/dump_rig_rest.gd`)
           and lays the painted library parts of each armour and build at rest into one picture per layer: sets
           <armor>_<build>. The game prefers a painted outfit set (<armor>_t<tier>_<build>) where there is one.
sheets     an outfit sheet (docs/art/GEMINI_OVERHAUL.md) shows three pieces on flat green: the body (neck to skirt
           hem, no head), one arm hanging straight with its fist, one leg hanging straight with its foot pointing
           right. Save it as art/rig/src/<armor>_t<tier>_<m|f>.png; the cutter finds the pieces (the biggest is the
           body, then the leg, then the arm) and the sheet's scale itself. art/rig/sheets.json can help a stubborn
           sheet: a pixel on each piece ("at"), moved landmarks (fractions of the piece's height from the top), or
           px_per_unit. The arm and leg serve both sides; the game darkens the back ones.
0.72.6, under "profile": `pieces` {"body": {"mirror": true}} turns a body painted facing left; {"leg": {"foot_only": y}}
           turns only the boot below that row. Feminine outfits are drawn in to the widths in SLIM ("slim": false: not).
0.72.4, under "profile" in sheets.json: `socket` [cx, cy, rx, ry] is the shoulder on the body (the arm hangs there, and a
           painted armhole is filled in unless "heal": false); `neck` a polygon round a painted neck, where colour alone
           cannot find it; `hem_y` the row the skirt ends at; `wipe` polygons of stray paint; `leg_from` a leg to copy
           out from under the skirt. The set's "fit" (shoulder, chest, collar) tells the game where arms and head go.
Needs Pillow, numpy and scipy; filling a new armhole also opencv-contrib-python-headless (results are kept in
art/rig/healed/).
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
sys.path.insert(0, HERE)
from cut_parts import GAIN, key_masks, tone_layer, woodcut  # noqa: E402

OUT = os.path.join(ROOT, "assets", "art", "rig")
SRC = os.path.join(ROOT, "art", "rig", "src")
SRC_PROFILE = os.path.join(ROOT, "art", "rig", "src_profile")
PAINTED = os.path.join(ROOT, "assets", "art", "painted")
UNIT_PX = 4.0              # sheet pixels per rig unit in the sets we write
CELL = 20                  # mesh cell, sheet pixels (5 rig units)
FALLOFF = 12.0             # weight falloff (pixels): smaller = stiffer limbs, sharper bends
LAYERS = {
    "back_arm": ["back_upper", "back_fore", "back_hand"],
    "back_leg": ["back_thigh", "back_shin", "back_boot"],
    "body": ["torso", "tabard"],
    "front_leg": ["front_thigh", "front_shin", "front_boot"],
    "front_arm": ["front_upper", "front_fore", "front_hand"],
}
CHILD = {"back_upper": "back_fore", "back_fore": "back_hand", "front_upper": "front_fore", "front_fore": "front_hand",
         "back_thigh": "back_shin", "back_shin": "back_boot", "front_thigh": "front_shin", "front_shin": "front_boot",
         "torso": "head"}


# --------------------------------------------------------------------------- sampling and compositing

def load_rgba(res_path):
    p = os.path.join(ROOT, res_path.replace("res://", ""))
    return np.asarray(Image.open(p).convert("RGBA")).astype(np.float32) / 255.0


def sample(img, u, v):
    """Bilinear sample of img (h, w, c) at pixel coords u, v (arrays); outside = 0."""
    h, w = img.shape[:2]
    x0 = np.floor(u - 0.5).astype(int)
    y0 = np.floor(v - 0.5).astype(int)
    fx = (u - 0.5) - x0
    fy = (v - 0.5) - y0
    out = 0
    for dy, wy in ((0, 1 - fy), (1, fy)):
        for dx, wx in ((0, 1 - fx), (1, fx)):
            xx, yy = x0 + dx, y0 + dy
            ok = (xx >= 0) & (yy >= 0) & (xx < w) & (yy < h)
            val = img[np.clip(yy, 0, h - 1), np.clip(xx, 0, w - 1)] * ok[..., None]
            out = out + val * (wx * wy)[..., None]
    return out


def warp_scale(pts, y):
    """ArtFigure._sample_warp: width scale at local y (piecewise linear, clamped)."""
    ys = [p[0] for p in pts]
    ss = [p[1] for p in pts]
    return np.interp(y, ys, ss)


def place(item, gx, gy):
    """Sample an item's channels at rig coords (gx, gy): {channel: rgba} plus its coverage alpha."""
    a, b, c, d, ox, oy = item["xf"]
    det = a * d - b * c
    # inverse of [[a, c], [b, d]] (columns x = (a, b), y = (c, d))
    px, py = gx - ox, gy - oy
    lx = (d * px - c * py) / det
    ly = (-b * px + a * py) / det
    warp = item.get("warp") or {}
    if warp:
        s = warp_scale(warp["pts"], ly)
        cx = float(warp.get("cx", 0.0))
        lx = cx + (lx - cx) / s
    sx, sy = item["scale"]
    lx, ly = lx / sx, ly / sy
    rx, ry, rw, rh = item["rect"]
    out = {}
    cover = None
    chans = {}
    if item.get("png"):
        chans["base"] = item["png"]
    for k, path in (item.get("layers") or {}).items():
        chans[k] = path
    for k, path in chans.items():
        img = load_rgba(path)
        h, w = img.shape[:2]
        u = (lx - rx) / rw * w
        v = (ly - ry) / rh * h
        val = sample(img, u, v)
        out[k] = val
        cover = val[..., 3] if cover is None else np.maximum(cover, val[..., 3])
    if "base" in out:
        cover = out["base"][..., 3]
    return out, cover


def compose_layer(dump, joints):
    """Lays the library parts of `joints` (in draw order) into one picture: per channel premultiplied RGBA, the owner
    joint of every pixel, and the canvas origin in rig units."""
    items = [it for it in dump["items"] if it["name"] in joints and it["rect"]]
    pts = []
    for it in items:
        a, b, c, d, ox, oy = it["xf"]
        rx, ry, rw, rh = it["rect"]
        sx, sy = it["scale"]
        wmax = max((p[1] for p in (it.get("warp") or {}).get("pts", [[0, 1.0]])), default=1.0)
        for x, y in ((rx, ry), (rx + rw, ry), (rx, ry + rh), (rx + rw, ry + rh)):
            x, y = x * sx * wmax, y * sy
            pts.append((a * x + c * y + ox, b * x + d * y + oy))
    pts = np.array(pts)
    x0, y0 = pts.min(axis=0) - 6
    x1, y1 = pts.max(axis=0) + 6
    w, h = int(np.ceil((x1 - x0) * UNIT_PX)), int(np.ceil((y1 - y0) * UNIT_PX))
    yy, xx = np.mgrid[0:h, 0:w]
    gx = x0 + (xx + 0.5) / UNIT_PX
    gy = y0 + (yy + 0.5) / UNIT_PX
    chans = {}
    owner = np.full((h, w), -1, int)
    for idx, it in enumerate(items):
        vals, cover = place(it, gx, gy)
        if cover is None:
            continue
        for k in set(chans) | set(vals):
            cur = chans.get(k, np.zeros((h, w, 4), np.float32))
            cur = cur * (1.0 - cover[..., None])
            if k in vals:
                v = vals[k]
                cur = cur + np.dstack([v[..., :3] * v[..., 3:4], v[..., 3]])
            chans[k] = cur
        owner[cover > 0.5] = idx
    names = [it["name"] for it in items]
    return chans, owner, names, (x0, y0), (w, h)


# --------------------------------------------------------------------------- mesh and weights

def seg_dist(p, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-6), 0.0, 1.0)
    return np.linalg.norm(p - (a + np.outer(t, ab)), axis=1)


def build_mesh(alpha, bones, segs, owner_joint=None):
    """Grid mesh over the paint, two weights per vertex, triangles grouped by the joint they are drawn at."""
    h, w = alpha.shape
    solid = np.asarray(Image.fromarray(((alpha > 0.02) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5))) > 0
    nx, ny = w // CELL + 2, h // CELL + 2
    vid, verts, cells = {}, [], []

    def v(ix, iy):
        k = (ix, iy)
        if k not in vid:
            vid[k] = len(verts)
            verts.append([min(ix * CELL, w), min(iy * CELL, h)])
        return vid[k]

    for iy in range(ny - 1):
        for ix in range(nx - 1):
            cx0, cy0 = ix * CELL, iy * CELL
            if cx0 >= w or cy0 >= h or not solid[cy0:min(cy0 + CELL, h), cx0:min(cx0 + CELL, w)].any():
                continue
            cells.append((ix, iy, [v(ix, iy), v(ix + 1, iy), v(ix + 1, iy + 1), v(ix, iy + 1)]))
    P = np.array(verts, float)
    D = np.stack([seg_dist(P, segs[b][:2], segs[b][2:]) for b in bones], axis=1)
    W = 1.0 / np.power(D + FALLOFF, 4)
    order = np.argsort(-W, axis=1)[:, :2]
    w2 = np.take_along_axis(W, order, axis=1)
    w2 = w2 / w2.sum(axis=1, keepdims=True)
    w2[w2[:, 1] < 0.03, 1] = 0.0
    w2 = w2 / w2.sum(axis=1, keepdims=True)
    if len(bones) == 1:
        order[:, 1] = 0
    chunks = {b: [] for b in bones}
    for ix, iy, (a, b_, c, d) in cells:
        cx0, cy0 = ix * CELL, iy * CELL
        joint = None
        if owner_joint is not None:
            sub = owner_joint[cy0:min(cy0 + CELL, h), cx0:min(cx0 + CELL, w)]
            sub = sub[sub >= 0]
            if sub.size:
                joint = bones[int(np.bincount(sub, minlength=len(bones)).argmax())]
        if joint is None:
            q = np.array([[cx0 + CELL / 2, cy0 + CELL / 2]])
            joint = bones[int(np.argmin([seg_dist(q, segs[bn][:2], segs[bn][2:])[0] for bn in bones]))]
        chunks[joint] += [int(a), int(b_), int(c), int(a), int(c), int(d)]
    return P, order, w2, {k: v_ for k, v_ in chunks.items() if v_}


def save_layer(set_name, ln, chans, bones, segs, dirs, owner_joint=None):
    """Writes a layer's pictures and returns its entry for the set's JSON."""
    base = chans["base"]
    alpha = base[..., 3]
    ys, xs = np.nonzero(alpha > 0.02)
    top, bot = max(ys.min() - 3, 0), min(ys.max() + 4, alpha.shape[0])
    left, right = max(xs.min() - 3, 0), min(xs.max() + 4, alpha.shape[1])
    crop = (slice(top, bot), slice(left, right))
    segs = {b: [s[0] - left, s[1] - top, s[2] - left, s[3] - top] for b, s in segs.items()}
    own = owner_joint[crop] if owner_joint is not None else None
    P, order, w2, chunks = build_mesh(alpha[crop], bones, segs, own)
    os.makedirs(os.path.join(OUT, set_name), exist_ok=True)
    entry = {"size": [int(right - left), int(bot - top)], "bones": bones,
             "seg": {b: [round(x, 2) for x in s] for b, s in segs.items()},
             "child": {b: CHILD[b] for b in bones if CHILD.get(b) and b not in dirs},
             "dir": {b: [round(x, 4) for x in d] for b, d in dirs.items()},
             "verts": [round(x, 1) for x in P.flatten().tolist()],
             "wb": [int(x) for x in order.flatten().tolist()],
             "ww": [round(float(x), 4) for x in w2.flatten().tolist()],
             "chunks": chunks, "tones": {}}

    def save(arr, suffix):
        name = ln + suffix
        Image.fromarray(np.clip(arr[crop] * 255.0, 0, 255).astype(np.uint8), "RGBA").save(
            os.path.join(OUT, set_name, name + ".png"), optimize=True)
        return "res://assets/art/rig/%s/%s.png" % (set_name, name)

    entry["png"] = save(base, "")
    for k in ("main", "accent", "skin"):
        if k in chans and (chans[k][..., 3] > 0.05).sum() > 30:
            entry["tones"][k] = save(chans[k], "_" + k)
    return entry


def unpremultiply(c):
    a = c[..., 3:4]
    rgb = np.where(a > 1e-4, c[..., :3] / np.maximum(a, 1e-4), 0.0)
    return np.dstack([rgb, c[..., 3]])


def write_set(set_name, meta, layers):
    meta = dict(meta, units_per_px=1.0 / UNIT_PX, gain=round(GAIN, 4), layers=layers)
    with open(os.path.join(OUT, set_name + ".json"), "w") as f:
        json.dump(meta, f, separators=(",", ":"))
    tris = sum(len(c) // 3 for ld in layers.values() for c in ld["chunks"].values())
    print("%-18s %d layers, %d vertices, %d triangles" % (
        set_name, len(layers), sum(len(ld["verts"]) // 2 for ld in layers.values()), tris))


# --------------------------------------------------------------------------- the painted library, composed

def library():
    dumps = json.load(open(os.path.join(SRC, "library_rest.json")))
    for key, dump in dumps.items():
        layers = {}
        J = dump["joints"]
        for ln, bones in LAYERS.items():
            chans, owner, names, (x0, y0), _ = compose_layer(dump, bones)
            if "base" not in chans:
                continue
            chans = {k: unpremultiply(v) for k, v in chans.items()}
            present = [b for b in bones if b in names]
            owner_joint = np.vectorize(lambda i: present.index(names[i]) if i >= 0 else -1)(owner)

            def px(p):
                return [(p[0] - x0) * UNIT_PX, (p[1] - y0) * UNIT_PX]

            segs, dirs = {}, {}
            for b in present:
                o = J[b]["xf"][4:6]
                if b in CHILD and CHILD[b] in J:
                    t = J[CHILD[b]]["xf"][4:6]
                else:   # a fist, a foot, a skirt: towards the middle of its painted part
                    it = next(i for i in dump["items"] if i["name"] == b)
                    rx, ry, rw, rh = it["rect"]
                    lc = np.array([(rx + rw / 2) * it["scale"][0], (ry + rh / 2) * it["scale"][1]])
                    a, bb, c, d = it["xf"][:4]
                    t = [a * lc[0] + c * lc[1] + o[0], bb * lc[0] + d * lc[1] + o[1]]
                    dirs[b] = (lc / max(np.linalg.norm(lc), 1e-6)).tolist()
                segs[b] = px(o) + px(t)
            layers[ln] = save_layer("%s_%s" % (dump["armor"], dump["build"]), ln, chans, present, segs, dirs,
                                    owner_joint)
        write_set("%s_%s" % (dump["armor"], dump["build"]),
                  {"armor": dump["armor"], "build": dump["build"], "source": "library"}, layers)


# --------------------------------------------------------------------------- painted outfit sheets

def landmarks(mask, marks):
    """Landmark points (x, y) of a straight piece: rows at fractions of its height, x at the row's middle."""
    ys, xs = np.nonzero(mask)
    top, bot = ys.min(), ys.max()
    out = {}
    for name, f in marks.items():
        y = int(round(top + f * (bot - top)))
        row = np.nonzero(mask[max(y - 2, 0):y + 3].any(axis=0))[0]
        out[name] = [float(row.mean()) if row.size else float(xs.mean()), float(y)]
    return out


def piece_mask(alpha, seed, crop):
    """The painted piece under `seed` (inside `crop`), bridging thin breaks such as a copied guide line: the piece's
    pixels and its closed outline (bool masks)."""
    solid = alpha > 0.5
    x0, y0, x1, y1 = crop
    box = np.zeros_like(solid)
    box[max(0, y0):y1, max(0, x0):x1] = True
    solid &= box
    img = Image.fromarray((solid * 255).astype(np.uint8))
    closed = np.asarray(img.filter(ImageFilter.MaxFilter(7)).filter(ImageFilter.MinFilter(7))) > 0
    sx, sy = seed
    if not closed[sy, sx]:
        ys, xs = np.nonzero(closed[max(0, sy - 60):sy + 60, max(0, sx - 60):sx + 60])
        if len(xs) == 0:
            raise SystemExit("nothing painted at %s" % (seed,))
        i = int(np.argmin((xs - 60) ** 2 + (ys - 60) ** 2))
        sx, sy = int(xs[i]) + max(0, sx - 60), int(ys[i]) + max(0, sy - 60)
    from PIL import ImageDraw
    mask = Image.fromarray((closed * 255).astype(np.uint8), "L").copy()
    ImageDraw.floodfill(mask, (sx, sy), 128)
    flood = np.asarray(mask) == 128
    region = fill_holes(flood)
    # an enclosed hole (a fist painted around a handle) is filled, with its outline, from the paint around it
    ring = np.asarray(Image.fromarray(((region & ~flood) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
    return solid & region & ~ring, region


def fill_holes(region):
    """The region with its enclosed holes filled (green painted inside a piece, such as a hole through a fist)."""
    ys, xs = np.nonzero(region)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    pad = np.zeros((y1 - y0 + 2, x1 - x0 + 2), np.uint8)
    pad[1:-1, 1:-1] = region[y0:y1, x0:x1] * 255
    from PIL import ImageDraw
    im = Image.fromarray(pad, "L").copy()
    ImageDraw.floodfill(im, (0, 0), 50)
    inside = np.asarray(im)[1:-1, 1:-1] != 50
    out = region.copy()
    out[y0:y1, x0:x1] |= inside
    return out


def fill_breaks(col, al, region):
    """Paints over thin transparent breaks inside a piece with the colour around them."""
    holes = region & (al < 0.5)
    if not holes.any():
        return col, al
    w = al.copy()
    acc = col * w[..., None]
    out = col.copy()
    for _ in range(60):
        num = sum(np.roll(np.roll(acc, dy, 0), dx, 1) for dy in (-2, 0, 2) for dx in (-2, 0, 2))
        den = sum(np.roll(np.roll(w, dy, 0), dx, 1) for dy in (-2, 0, 2) for dx in (-2, 0, 2))
        fill = num / np.maximum(den, 1e-4)[..., None]
        newly = holes & (den > 0.5) & (w < 0.5)
        if not newly.any():
            break
        out[newly] = fill[newly]
        w = np.where(newly, 1.0, w)
        acc = out * w[..., None]
    return out, np.where(region, np.maximum(al, w.clip(0, 1)), al)


def patch_socket(rgb, alpha, seed, tol=55.0):
    """0.66: some profile repaints show bare skin in the body's armhole, which shows when the arm swings away. Repaints
    the patch of like colour at `seed` (sheet pixels) in the cloth around it, keeping its shading and hatching."""
    from scipy import ndimage
    x, y = int(seed[0]), int(seed[1])
    like = (np.sqrt(((rgb - rgb[y, x]) ** 2).sum(axis=2)) < tol) & (alpha > 0.5)
    lab, _ = ndimage.label(like)
    reg = lab == lab[y, x]
    reg = ndimage.binary_closing(reg, iterations=3) & (alpha > 0.5)
    ring = ndimage.binary_dilation(reg, iterations=28) & ~ndimage.binary_dilation(reg, iterations=5) & (alpha > 0.9)
    mx, mn = rgb.max(axis=2), rgb.min(axis=2)
    cloth = ring & (mx > 70) & ((mx - mn) / np.maximum(mx, 1) > 0.3)
    if cloth.sum() < 50:
        return rgb
    target = np.median(rgb[cloth], axis=0)
    lum = rgb.mean(axis=2)
    shade = np.clip(lum / max(1.0, float(np.median(lum[reg]))), 0.0, 1.3)
    out = rgb.copy()
    out[reg] = np.clip(target[None, :] * shade[reg][:, None], 0, 255)
    return out


def heal_socket(rgb, alpha, sock, name, donor_y=0):
    """0.72.4: the outfit template marked an "arm socket", so most bodies were painted with an armhole that showed round the
    arm. The ellipse `sock` (cx, cy, rx, ry in sheet pixels) is painted over with cloth from the rest of the body, folds
    and hatching included (OpenCV's shift-map inpainting: pip install opencv-contrib-python-headless). The mended patch is
    kept in art/rig/healed/<name>.png with its socket, so OpenCV is only needed for a new sheet or a moved socket."""
    cx, cy, rx, ry = [int(v) for v in sock]
    h, w = alpha.shape
    y0, y1, x0, x1 = max(0, cy - ry - 90), min(h, cy + ry + 170), max(0, cx - rx - 120), min(w, cx + rx + 150)
    kept = os.path.join(ROOT, "art", "rig", "healed", name + ".png")
    tag = "%s %s" % (json.dumps([cx, cy, rx, ry] + ([donor_y] if donor_y else [])), rgb.shape[:2])
    if os.path.exists(kept):
        im = Image.open(kept)
        if im.info.get("socket") == tag:
            a = np.asarray(im.convert("RGBA")).astype(np.float32)
            rgb, alpha = rgb.copy(), alpha.copy()
            w1 = a[..., 3:4] / 255.0
            rgb[y0:y1, x0:x1] = rgb[y0:y1, x0:x1] * (1 - w1) + a[..., :3] * w1
            alpha[y0:y1, x0:x1][a[..., 3] > 254] = 1.0
            return rgb, alpha
    import cv2
    cv2.setNumThreads(1)
    c = np.clip(rgb[y0:y1, x0:x1], 0, 255).astype(np.uint8)
    hole = np.zeros(c.shape[:2], np.uint8)
    cv2.ellipse(hole, (cx - x0, cy - y0), (rx, ry), 0, 0, 360, 255, -1)
    known = ((hole == 0) & (alpha[y0:y1, x0:x1] > 0.9)).astype(np.uint8) * 255
    if donor_y:      # nothing above this row (a trimmed collar) may be copied into the hole
        known[:max(0, donor_y - y0)] = 0
    cv2.setRNGSeed(1)
    out = np.zeros_like(c)
    cv2.xphoto.inpaint(cv2.cvtColor(c, cv2.COLOR_RGB2LAB), known, out, cv2.xphoto.INPAINT_SHIFTMAP)
    left = ((out.max(axis=2) == 0) & (hole > 0)).astype(np.uint8)      # 0.72.6: where it found nothing to copy
    out = cv2.cvtColor(out, cv2.COLOR_LAB2RGB)
    if left.any():      # the cloth round about, with a paper grain
        left = cv2.dilate(left, np.ones((5, 5), np.uint8))
        out = cv2.inpaint(np.where(hole[..., None] > 0, out, c), left, 9, cv2.INPAINT_TELEA)
        grain = np.random.default_rng(1).normal(0, 7, left.shape)[..., None] * cv2.GaussianBlur(left.astype(np.float32), (0, 0), 2)[..., None]
        out = np.clip(out + grain, 0, 255)
    out = out.astype(np.float32)
    soft = cv2.GaussianBlur(hole, (0, 0), 1.5).astype(np.float32)[..., None] / 255.0
    soft[hole > 0] = 1.0
    from PIL.PngImagePlugin import PngInfo
    info = PngInfo()
    info.add_text("socket", tag)
    os.makedirs(os.path.dirname(kept), exist_ok=True)
    Image.fromarray(np.dstack([out, soft * 255]).clip(0, 255).astype(np.uint8), "RGBA").save(kept, pnginfo=info, optimize=True)
    rgb = rgb.copy()
    alpha = alpha.copy()
    rgb[y0:y1, x0:x1] = rgb[y0:y1, x0:x1] * (1 - soft) + out * soft
    alpha[y0:y1, x0:x1][hole > 0] = 1.0
    return rgb, alpha


def drop_neck(rgb, alpha, at):
    """0.72.4: the painted neck stump (or half a chin) standing in a body's collar goes, with its outline. The game's
    head has its own neck, which reaches down inside the collar."""
    from scipy import ndimage
    _, region = piece_mask(alpha, at, [0, 0, 99999, 99999])
    ys, xs = np.nonzero(region)
    top = ys.min()
    band = np.zeros_like(region)
    band[top:top + int(0.15 * (ys.max() - top))] = True
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    skin = region & band & (r > 150) & (r - b > 38) & (r - g > 18) & (g > b) & (g / np.maximum(r, 1) > 0.6)
    skin = ndimage.binary_closing(skin, iterations=4) & band
    lab, n = ndimage.label(skin)
    gone = np.zeros_like(region)
    for i in range(1, n + 1):
        cy, cx = np.nonzero(lab == i)
        if cy.size > 350 and cy.min() < top + 14:      # it reaches the top of the piece: a neck, not a leather strap
            gone |= lab == i
    if not gone.any():
        return alpha
    alpha = alpha.copy()
    dark = rgb.max(axis=2) < 120
    near = ndimage.binary_dilation(gone, iterations=9)
    cols = np.nonzero(gone.any(axis=0))[0]
    low = np.full(alpha.shape[1], -1)
    for x in cols:
        low[x] = np.nonzero(gone[:, x])[0].max()
    for x in range(max(0, cols.min() - 9), min(alpha.shape[1], cols.max() + 10)):
        lx = low[x] if low[x] >= 0 else (low[cols.min()] if x < cols.min() else low[cols.max()]) - 4
        alpha[:lx + 1, x][(gone | (near & (dark | (alpha < 0.95))) | ~region)[:lx + 1, x]] = 0.0
    # specks left above the collar
    lab, n = ndimage.label((alpha > 0.3) & region)
    if n > 1:
        size = np.bincount(lab.ravel())
        size[0] = 0
        alpha[(lab > 0) & (lab != size.argmax()) & band] = 0.0
    return alpha


def drop_below(rgb, alpha, at, hem_y, ragged=False):
    """0.72.4: a leg painted under the skirt (the game draws the legs): everything of the body below `hem_y` goes, and the
    bare skin or hose showing between a ragged hem's tatters just above it."""
    _, region = piece_mask(alpha, at, [0, 0, 99999, 99999])
    alpha = alpha.copy()
    low = region.copy()
    low[:hem_y] = False
    alpha[low] = 0.0
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    fringe = region & (r > b + 12) & (r > g) & (r > 90) & ~((r - g > 90) & (b > 90))
    fringe[:hem_y - 30] = False
    alpha[fringe] = 0.0
    if ragged:      # below the lowest blue cloth of each column only its outline stays
        blue = region & (b > r + 30) & (b > g + 15)
        for x in np.nonzero(region.any(axis=0))[0]:
            ys = np.nonzero(blue[:, x])[0]
            if ys.size and ys.max() > hem_y - 170:
                alpha[ys.max() + 6:, x][region[ys.max() + 6:, x]] = 0.0
    return alpha


# 0.72.6: how wide the feminine figure is, in rig units, at each landmark; the painted masculine sets measure (median)
# chest 46, waist 39, hip 51, upper arm 23, forearm 17.5, fist 18, thigh 28.5, shin 21.5. Gemini paints most feminine
# sheets nearly as broad, so every feminine outfit is drawn in to these (never widened; bulky armour stays a bit bulkier).
SLIM = {"chest": 37.0, "waist": 28.5, "hip": 43.0, "upper": 16.5, "fore": 12.5, "fist": 14.5, "thigh": 22.0, "shin": 16.0}
SLIM_PULL = 0.85
SLIM_MIN = 0.70


def slim_factor(key, wide):
    """How much a painted width (rig units) is drawn in."""
    return float(np.clip((SLIM[key] / max(wide, 1.0)) ** SLIM_PULL, SLIM_MIN, 1.0))


def row_width(a, y):
    x = np.nonzero(a[int(np.clip(y, 0, a.shape[0] - 1))])[0]
    return (x.max() - x.min() + 1) / UNIT_PX if x.size else 0.0


def draw_in(ch, stops, axis):
    """Narrows a piece row by row about a line: `stops` [(row, factor)], `axis` [(row, x)]. Returns the pieces and the same
    map for a point of the sheet."""
    from scipy import ndimage
    h, w = ch["base"].shape[:2]
    rows = np.arange(h)
    f = ndimage.gaussian_filter1d(np.interp(rows, [s[0] for s in stops], [s[1] for s in stops]), 5 * UNIT_PX, mode="nearest")
    ax = np.interp(rows, [s[0] for s in axis], [s[1] for s in axis])
    for k in ch:
        src = ch[k].copy()
        src[..., :3] *= src[..., 3:4]
        # a little blur along the row first, so squeezed hatching does not shimmer
        src = ndimage.gaussian_filter1d(src, 0.35, axis=1)
        out = np.zeros_like(src)
        for y in range(h):
            u = ax[y] + (np.arange(w) - ax[y]) / f[y]
            i = np.floor(u).astype(int)
            t = (u - i)[:, None]
            ok = ((i >= 0) & (i < w - 1))[:, None]
            i = np.clip(i, 0, w - 2)
            out[y] = (src[y, i] * (1 - t) + src[y, i + 1] * t) * ok
        out[..., :3] /= np.maximum(out[..., 3:4], 1e-4)
        ch[k] = np.clip(out, 0.0, 1.0)

    def at(pt):
        y = int(np.clip(pt[1], 0, h - 1))
        return [float(ax[y] + (pt[0] - ax[y]) * f[y]), float(pt[1])]
    return ch, at


def slim_body(ch, shoulder):
    """The feminine torso and skirt: narrower at the chest, a waist, and hips; the collar keeps nearly its size (the neck
    stands in it)."""
    a = ch["base"][..., 3] > 0.5
    u = UNIT_PX
    neck, hip = shoulder[1] - NECK_ABOVE_SHOULDER * u, shoulder[1] + HIP_BELOW_SHOULDER * u
    chest = float(np.mean([row_width(a, neck + k * u) for k in (34, 38, 42)]))
    ws = [(row_width(a, neck + k * u), k) for k in range(48, 80, 2)]
    waist, at_waist = min(ws)
    fc, fw, fh = slim_factor("chest", chest), slim_factor("waist", waist), slim_factor("hip", row_width(a, neck + 104 * u))
    mids = []
    for y in (neck + 24 * u, neck + 40 * u, neck + at_waist * u, hip):
        x = np.nonzero(a[int(np.clip(y, 0, a.shape[0] - 1))])[0]
        mids.append((y, float(x.min() + 0.56 * (x.max() - x.min()))))   # a touch forward: the back comes in, the bust stays
    stops = [(0, 1 - 0.35 * (1 - fc)), (neck + 8 * u, 1 - 0.35 * (1 - fc)), (neck + 26 * u, fc), (neck + 42 * u, fc),
             (neck + at_waist * u, fw), (neck + 104 * u, fh), (a.shape[0], fh)]
    return draw_in(ch, stops, mids)


def slim_limb(ch, p, kind):
    """A feminine arm or leg: narrower about its own bones."""
    a = ch["base"][..., 3] > 0.5
    k = [("shoulder", "elbow", "upper"), ("elbow", "wrist", "fore"), ("wrist", "fist", "fist")] if kind == "arm" else \
        [("hip", "knee", "thigh"), ("knee", "ankle", "shin")]
    stops = []
    for p0, p1, key in k:
        y0, y1 = p[p0][1], p[p1][1]
        f = slim_factor(key, float(np.mean([row_width(a, y0 + (y1 - y0) * t) for t in (0.4, 0.55, 0.7)])))
        stops += [(y0 + (y1 - y0) * 0.3, f), (y0 + (y1 - y0) * 0.75, f)]
    if kind == "leg":
        stops.append((p["ankle"][1] + 6 * UNIT_PX, 0.9))
    names = ["shoulder", "elbow", "wrist", "fist"] if kind == "arm" else ["hip", "knee", "ankle"]
    ch, at = draw_in(ch, stops, [(p[n][1], p[n][0]) for n in names])
    return ch, {n: at(v) for n, v in p.items()}


def tuck_seat(ch, p):
    """0.72.6: the seat of a painted leg bulges behind the tunic when the leg is set back. The game never shows a leg's
    top without a skirt over it, so there it is drawn in to a little less than the thigh's own width, about its front."""
    a = ch["base"][..., 3] > 0.5
    y0, y1 = p["hip"][1], p["knee"][1]
    ys = [y0 + (y1 - y0) * t for t in (0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6)]
    want = row_width(a, ys[-1]) * 0.9
    stops = [(y, min(1.0, want / max(row_width(a, y), 1.0))) for y in ys[:5]] + [(ys[-1], 1.0), (a.shape[0], 1.0)]
    axis = []
    for y in ys:
        x = np.nonzero(a[int(np.clip(y, 0, a.shape[0] - 1))])[0]
        axis.append((y, float(x.min() + 0.75 * (x.max() - x.min())) if x.size else p["hip"][0]))
    ch, at = draw_in(ch, stops, axis)
    return ch, {n: at(v) for n, v in p.items()}


def faces_left(set_name):
    """True when a cut body's collar stands higher at its right end than at its left: a nape is higher than a throat, so
    the figure was painted facing left. (Read from the finished picture; `--selftest` runs it over every set.)"""
    a = np.asarray(Image.open(os.path.join(OUT, set_name, "body.png")).convert("RGBA"))[..., 3] > 127
    mid = json.load(open(os.path.join(OUT, set_name + ".json")))["fit"]["neck_x"]
    def top(x0, x1):
        t = [np.nonzero(a[:, x])[0].min() for x in range(max(0, int(x0)), min(a.shape[1], int(x1))) if a[:, x].any()]
        return float(np.median(t)) if t else 0.0
    u = UNIT_PX
    return top(mid - 7 * u, mid - 3 * u) > top(mid + 3 * u, mid + 7 * u) + u


def drop_spikes(ch, neck_y):
    """0.72.6: thin upright strokes left standing on a collar where the painted neck was taken out."""
    from scipy import ndimage
    n = int(max(neck_y, 0) + 6 * UNIT_PX)
    a = ch["base"][:n, :, 3] > 0.3
    gone = a & ~ndimage.binary_dilation(ndimage.binary_opening(a, np.ones((3, 14))), iterations=2)
    for k in ch:
        ch[k][:n][gone] = 0.0


def seat_body(ch, p, cfg, scale, ppu, marks, origin, shoulder=None):
    """0.72.4: the body's bones from its painted shoulder instead of the top of the picture (which was a neck on one
    sheet and a collar on the next). Returns the set's "fit": the shoulder, and the collar's middle and top rows, all in
    layer pixels. A robe longer than the figure's legs is shortened below the hip."""
    a = ch["base"][..., 3] > 0.5
    sx, sy = shoulder or ((cfg["socket"][0] - origin[0]) * scale, (cfg["socket"][1] - origin[1]) * scale)
    neck_y, hip_y = sy - NECK_ABOVE_SHOULDER * UNIT_PX, sy + HIP_BELOW_SHOULDER * UNIT_PX
    top = np.nonzero(a.any(axis=1))[0].min()
    rows = a[top:top + 10 * int(UNIT_PX)]
    # the collar: the narrow part at the top; its middle is where the neck goes in
    mids = [(np.nonzero(r)[0].min() + np.nonzero(r)[0].max()) / 2.0 for r in rows[2 * int(UNIT_PX):] if r.any()]
    neck_x = float(np.median(mids))
    p["neck"] = [neck_x, neck_y]
    hx = np.nonzero(a[int(min(hip_y, a.shape[0] - 1))])[0]
    p["hip"] = [float(hx.mean()) if hx.size else sx, hip_y]
    long_px, room = a.shape[0] - hip_y, MAX_SKIRT * UNIT_PX
    if long_px > room:
        cut = int(hip_y)
        for k in ch:
            up, dn = ch[k][:cut], ch[k][cut:]
            im = Image.fromarray(np.clip(dn * 255, 0, 255).astype(np.uint8), "RGBA").resize(
                (dn.shape[1], int(room)), Image.LANCZOS)
            ch[k] = np.vstack([up, np.asarray(im).astype(np.float32) / 255.0])
        print("  robe shortened from %d to %d units below the hip" % (long_px / UNIT_PX, MAX_SKIRT))
        a = ch["base"][..., 3] > 0.5
    p["hem"][1] = float(a.shape[0] - 1)
    span = np.nonzero(a[int(sy)])[0]
    chest = [float(span.min()), float(span.max())] if span.size else [sx - 60.0, sx + 60.0]
    # how high the collar stands at the nape, the middle and the throat
    rim = []
    for dx in (-8, 0, 8, 14):
        x = int(neck_x + dx * UNIT_PX)
        col = np.nonzero(a[:, x])[0] if 0 <= x < a.shape[1] else np.zeros(0)
        rim.append(round(float(col.min()), 1) if col.size else None)
    return {"shoulder": [round(sx, 1), round(sy, 1)], "rim": rim, "neck_x": round(neck_x, 1),
            "chest": [round(v, 1) for v in chest]}


NECK_ABOVE_SHOULDER = 24.0   # rig units, from the template
HIP_BELOW_SHOULDER = 80.0
MAX_SKIRT = 122.0


def cut_piece(rgb, alpha, cfg, kind, scale, marks, skin=None):
    """One painted piece: keyed out, cropped, scaled to the set's pixels per unit; channels and landmarks."""
    m, region = piece_mask(alpha, cfg["at"], cfg.get("crop", [0, 0, 99999, 99999]))
    ys, xs = np.nonzero(region)
    y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
    sl = (slice(y0, y1), slice(x0, x1))
    al = alpha[sl] * region[sl]
    al[region[sl] & ~m[sl] & (alpha[sl] > 0.5)] = 0.0    # the outline of a filled hole
    col, al = fill_breaks(rgb[sl], al, region[sl])
    if "erase" in cfg:
        # a polygon in sheet pixels where only the uncoloured paint goes: the template's grey neck standing in a collar,
        # with its shading, while the coloured collar around it stays
        poly = Image.new("L", (alpha.shape[1], alpha.shape[0]), 0)
        ImageDraw.Draw(poly).polygon([tuple(pt) for pt in cfg["erase"]], fill=255)
        c = rgb[sl]
        sat = np.max(c, axis=2) - np.min(c, axis=2)
        al[(np.asarray(poly)[sl] > 0) & (sat < 30)] = 0.0
        col[(np.asarray(poly)[sl] > 0) & (sat < 30)] = 0.0
    mreg = region[sl]
    if cfg.get("foot_only"):
        # 0.72.6: a leg facing right on a foot painted pointing left: only the boot is turned, about its own shaft
        cut = int(cfg["foot_only"]) - y0
        shaft = np.nonzero(mreg[cut])[0]
        mid = int(shaft.min() + shaft.max())
        pad = max(0, mid + 1 - mreg.shape[1], mreg.shape[1] - 1 - mid) + 4
        col = np.pad(col, ((0, 0), (pad, pad), (0, 0)))
        al, mreg = np.pad(al, ((0, 0), (pad, pad))), np.pad(mreg, ((0, 0), (pad, pad)))
        src_x = np.clip(mid + 2 * pad - np.arange(mreg.shape[1]), 0, mreg.shape[1] - 1)
        for arr in (col, al, mreg):
            arr[cut:] = arr[cut:][:, src_x].copy()
        print("  the foot points left: boot mirrored")
    elif kind == "body" and cfg.get("mirror") or kind == "leg" and foot_points_left(mreg):
        # 0.68: a leg painted facing left (the homespun repaints) is mirrored, so the toe leads the way the hero faces;
        # 0.72.6: a body too ("mirror" on its profile entry; faces_left() tells which)
        col, al, mreg = col[:, ::-1].copy(), al[:, ::-1].copy(), mreg[:, ::-1].copy()
        print("  painted facing left: %s mirrored" % kind)
    if cfg.get("extend_to", 0) > col.shape[0]:
        col, al, mreg = extend_up(col, al, mreg, int(cfg["extend_to"]))
    masks = key_masks(col, "hand_homespun")   # main, accent and skin keys
    # Skin by hue alone also takes tan leather; only colours near the sheet's bare fist count (none if it is gloved).
    if skin is None:
        masks.pop("skin", None)
    elif "skin" in masks:
        d = np.sqrt(((col - np.asarray(skin, np.float32)) ** 2).sum(axis=2))
        masks["skin"] = masks["skin"] * np.clip((60.0 - d) / 25.0, 0.0, 1.0)
    if cfg.get("woodcut", True):
        col = woodcut(col, al, masks.get("skin"), seed=len(kind))
    size = (max(1, round(col.shape[1] * scale)), max(1, round(col.shape[0] * scale)))

    def rs(arr):
        return np.asarray(Image.fromarray(np.clip(arr * 255, 0, 255).astype(np.uint8), "RGBA").resize(
            size, Image.LANCZOS)).astype(np.float32) / 255.0

    chans = {"base": rs(np.dstack([col / 255.0, al]))}
    for k, w in masks.items():
        layer = tone_layer(col, al, w)
        if layer is not None:
            chans[k] = rs(layer.astype(np.float32) / 255.0)
    marks = dict(marks, **cfg.get("marks", {}))
    pts = landmarks(mreg, marks)
    pts = {k: [p[0] * scale, p[1] * scale] for k, p in pts.items()}
    if kind == "leg":   # the toe: the far right of the bottom rows
        a = chans["base"][..., 3] > 0.5
        rows = a[int(a.shape[0] * 0.9):]
        cols = np.nonzero(rows.any(axis=0))[0]
        pts["toe"] = [float(cols.max() - 0.12 * (cols.max() - cols.min())), pts["ankle"][1] + 0.3 * (a.shape[0] - pts["ankle"][1])]
    return chans, pts


def extend_up(col, al, mreg, height):
    """A leg painted as only a shoe (a robe hides the rest) grown up to a whole leg: the top row of the hose
    repeated upward, widening a little towards the hip."""
    h, w = al.shape
    add = height - h
    r0 = max(2, int(h * 0.06))
    row_c, row_a = col[r0], al[r0]
    xs = np.nonzero(row_a > 0.5)[0]
    c, hw = (xs.min() + xs.max()) / 2.0, (xs.max() - xs.min()) / 2.0
    pad = int(hw * 0.6) + 4
    W = w + 2 * pad
    ncol = np.zeros((height, W, 3), np.float32)
    nal = np.zeros((height, W), np.float32)
    ncol[add:, pad:pad + w] = col
    nal[add:, pad:pad + w] = al
    src = np.arange(w)
    for i in range(add):
        f = 1.0 + 0.5 * (add - i) / add        # widest at the hip
        u = (np.arange(W) - pad - c) / f + c    # where each output column samples the row
        ok = (u >= 0) & (u <= w - 1)
        for ch in range(3):
            ncol[i, ok, ch] = np.interp(u[ok], src, row_c[:, ch])
        nal[i, ok] = np.interp(u[ok], src, row_a)
    nm = np.zeros((height, W), bool)
    nm[add:, pad:pad + w] = mreg
    nm[:add] = nal[:add] > 0.5
    return ncol, nal, nm


def components(mask):
    """Connected blobs of a bool mask: (label image, count). scipy when present, else flood fills."""
    try:
        from scipy import ndimage
        lab, n = ndimage.label(mask)
        return lab, n
    except ImportError:
        from PIL import ImageDraw
        img = Image.fromarray((mask * 255).astype(np.uint8), "L").copy()
        lab = np.zeros(mask.shape, np.int32)
        n = 0
        ys, xs = np.nonzero(mask)
        while len(ys) and n < 250:
            n += 1
            ImageDraw.floodfill(img, (int(xs[0]), int(ys[0])), 1)
            hit = np.asarray(img) == 1
            lab[hit] = n
            img = Image.fromarray(np.where(hit, 0, np.asarray(img)).astype(np.uint8), "L").copy()
            ys, xs = np.nonzero(np.asarray(img) == 255)
        return lab, n


def find_pieces(alpha):
    """Seeds of the painted pieces when sheets.json names none. The body is the biggest piece. The leg is the biggest
    piece whose bottom sticks out to the right (the toe); the arm is the highest piece without one. Gemini sometimes
    adds a spare boot or paints a lower leg twice; those are left out, as are copied labels (too small)."""
    solid = alpha > 0.5
    closed = np.asarray(Image.fromarray((solid * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7))
                        .filter(ImageFilter.MinFilter(7))) > 0
    lab, n = components(closed)
    areas = np.bincount(lab.ravel(), minlength=n + 1)
    areas[0] = 0
    found = []
    for k in np.argsort(areas)[::-1][:8]:
        if areas[k] <= solid.size * 0.004:
            break
        hit = lab == k
        ys, xs = np.nonzero(hit)
        i = len(ys) // 2
        found.append({"area": int(areas[k]), "at": [int(xs[i]), int(ys[i])], "y": float(ys.mean()), "toe": toe_out(hit)})
    if len(found) < 3:
        raise SystemExit("found %d pieces, not 3: name them in art/rig/sheets.json" % len(found))
    body, rest = found[0], found[1:]
    plain = [f for f in rest if f["toe"] < TOE]
    arm = min(plain, key=lambda f: f["y"]) if plain else min(rest, key=lambda f: f["toe"])
    rest = [f for f in rest if f is not arm]
    toed = [f for f in rest if f["toe"] >= TOE]
    leg = max(toed or rest, key=lambda f: f["area"])
    return {"body": {"at": body["at"]}, "arm": {"at": arm["at"]}, "leg": {"at": leg["at"]}}


def foot_points_left(mask):
    """True when the bottom of a leg sticks out further to the left of the shin above it than to the right."""
    rows = np.nonzero(mask.any(axis=1))[0]
    if rows.size < 10:
        return False
    right = np.array([np.nonzero(mask[r])[0].max() for r in rows])
    left = np.array([np.nonzero(mask[r])[0].min() for r in rows])
    n = max(1, int(len(rows) * 0.12))
    shin = slice(int(len(rows) * 0.6), int(len(rows) * 0.8))   # the lower leg above the ankle
    out_r = right[-n:].max() - np.median(right[shin])
    out_l = np.median(left[shin]) - left[-n:].min()
    return bool(out_l > out_r * 1.5 and out_l > 8)


def trim_hem(alpha, body):
    """0.68: a body piece painted with bare legs (or a foot) under its hem (the homespun repaints): the rows at the bottom
    much narrower than the skirt are wiped, since the game draws the legs itself. Opt-in per sheet ("trim_hem": true on
    the body piece in art/rig/sheets.json): a robe's own hem can narrow too."""
    _, region = piece_mask(alpha, body["at"], body.get("crop", [0, 0, 99999, 99999]))
    rows = np.nonzero(region.any(axis=1))[0]
    top, bot = rows.min(), rows.max()
    width = {r: np.ptp(np.nonzero(region[r])[0]) + 1 for r in rows}
    skirt = max(width[r] for r in rows if r >= top + 0.55 * (bot - top))
    cut = bot
    while cut > top + 0.6 * (bot - top) and width.get(cut, 0) < float(body.get("hem_frac", 0.62)) * skirt:
        cut -= 1
    if cut < bot:
        alpha[cut + 1:bot + 1][region[cut + 1:bot + 1]] = 0.0
    return int(bot - cut)


TOE = 0.35   # how far (in piece widths) a foot's toe sticks out to the right of the leg above it


def toe_out(mask):
    """How far the bottom of a piece sticks out to the right of its upper half, in typical widths: a foot points
    right; a fist or a flared cuff does not (much)."""
    rows = np.nonzero(mask.any(axis=1))[0]
    right = np.array([np.nonzero(mask[r])[0].max() for r in rows])
    left = np.array([np.nonzero(mask[r])[0].min() for r in rows])
    width = float(np.median(right - left) + 1)
    n = max(1, int(len(rows) * 0.15))
    return float((right[-n:].max() - np.median(right[:len(rows) // 2])) / width)


def template_grey(a, least=2500):
    """Big flat areas of the template's grey (about 167) that Gemini left unpainted: background, not clothing.
    Steel is grey too but shaded and hatched, so only large, perfectly even patches count."""
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    lum = (r + g + b) / 3.0
    neutral = (np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b) < 7) & (abs(lum - 167) < 14)
    im = Image.fromarray(np.clip(lum, 0, 255).astype(np.uint8))
    lo = np.asarray(im.filter(ImageFilter.MinFilter(5))).astype(np.float32)
    hi = np.asarray(im.filter(ImageFilter.MaxFilter(5))).astype(np.float32)
    flat = neutral & (hi - lo < 6)
    lab, n = components(flat)
    if n == 0:
        return flat
    areas = np.bincount(lab.ravel(), minlength=n + 1)
    areas[0] = 0
    big = areas >= least
    out = big[lab]
    # take the soft edge along with it
    return np.asarray(Image.fromarray((out * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 0


def fist_skin(rgb, alpha, arm):
    """The sheet's skin colour, from the bare fist at the bottom of the arm; None when the fist is gloved."""
    _, region = piece_mask(alpha, arm["at"], arm.get("crop", [0, 0, 99999, 99999]))
    rows = np.nonzero(region.any(axis=1))[0]
    fist = region.copy()
    fist[:rows.min() + int(0.88 * (rows.max() - rows.min()))] = False
    fist &= alpha > 0.9
    w = key_masks(rgb, "hand_homespun").get("skin")
    sel = fist & (w > 0.5) if w is not None else fist & False
    if sel.sum() < max(40, 0.25 * fist.sum()):
        return None
    ref = np.median(rgb[sel], axis=0)
    return ref.tolist() if ref[0] >= 165 else None   # darker is a leather glove, not skin


def sheet_px_per_unit(alpha, pieces, canon_h):
    """The sheet's own scale, from the painted arm and leg against the template's (Gemini resizes pages). A leg
    much shorter than the arm says it is only a shoe: then the arm alone gives the scale, and the leg is marked
    to be grown to its full height (extend_to, in sheet pixels)."""
    ratios = {}
    for k in ("arm", "leg"):
        if k in pieces:
            _, region = piece_mask(alpha, pieces[k]["at"], pieces[k].get("crop", [0, 0, 99999, 99999]))
            ys = np.nonzero(region.any(axis=1))[0]
            ratios[k] = (ys.max() - ys.min() + 1) / canon_h[k]
    if "arm" in ratios and "leg" in ratios and ratios["leg"] < 0.75 * ratios["arm"]:
        pieces["leg"] = dict(pieces["leg"], extend_to=round(canon_h["leg"] * ratios["arm"]))
        print("  the leg is only a shoe: grown to a whole leg")
        return float(ratios["arm"])
    return float(np.mean(list(ratios.values())))


def outfit_layers(rgb, alpha, cfg):
    """The five layers of an outfit sheet: body, and the one arm and leg used on both sides."""
    canon = json.load(open(os.path.join(ROOT, "art", "rig", "templates", "outfit.json")))
    marks = canon["marks"][cfg.get("build", "m")]
    # pieces found on the sheet, with any keys an entry gives for one (an "erase" alone, or a whole "at" for a stubborn
    # sheet) laid over them
    given = cfg.get("pieces", {})
    try:
        pieces = find_pieces(alpha)
    except (SystemExit, Exception):
        if not all("at" in given.get(k, {}) for k in ("body", "arm", "leg")):
            raise
        pieces = {}
    for k, v in given.items():
        pieces[k] = dict(pieces.get(k, {}), **v)
    ppu = float(cfg["px_per_unit"]) if "px_per_unit" in cfg else sheet_px_per_unit(alpha, pieces, marks["heights"])
    scale = UNIT_PX / ppu
    skin = fist_skin(rgb, alpha, pieces["arm"]) if "arm" in pieces else None
    slim = cfg.get("build") == "f" and cfg.get("slim", True)
    out = {}
    fit = None
    if "body" in pieces:
        if "hem_y" in cfg:
            alpha = drop_below(rgb, alpha, pieces["body"]["at"], int(cfg["hem_y"]), bool(cfg.get("ragged")))
        for poly in cfg.get("wipe", []):      # polygons in sheet pixels where all the paint goes
            im = Image.new("L", (alpha.shape[1], alpha.shape[0]), 0)
            ImageDraw.Draw(im).polygon([tuple(pt) for pt in poly], fill=255)
            alpha = np.where(np.asarray(im) > 0, 0.0, alpha)
        if "neck" in cfg:      # the painted neck and chin, outlined by hand where the shirt is as pale as the skin
            im = Image.new("L", (alpha.shape[1], alpha.shape[0]), 0)
            ImageDraw.Draw(im).polygon([tuple(pt) for pt in cfg["neck"]], fill=255)
            alpha = np.where(np.asarray(im) > 0, 0.0, alpha)
        else:
            alpha = drop_neck(rgb, alpha, pieces["body"]["at"])
    if "body" in pieces and pieces["body"].get("trim_hem", False):
        print("  %d rows of bare leg trimmed from under the hem" % trim_hem(alpha, pieces["body"]))
    if "body" in pieces:
        # the hip lies a fixed distance below the neck, whatever the hem: a long robe is longer, not lower-waisted
        _, region = piece_mask(alpha, pieces["body"]["at"], pieces["body"].get("crop", [0, 0, 99999, 99999]))
        rows = np.nonzero(region.any(axis=1))[0]
        body_marks = dict(marks["body"], hip=min(0.95, marks["body"]["hip"] * marks["heights"]["body"] * ppu
                                                 / max(rows.max() - rows.min(), 1)))
        ch, p = cut_piece(rgb, alpha, pieces["body"], "body", scale, body_marks, skin)
        if "socket" in cfg:
            cols = np.nonzero(region.any(axis=0))[0]
            sx, sy = (cfg["socket"][0] - cols.min()) * scale, (cfg["socket"][1] - rows.min()) * scale
            if pieces["body"].get("mirror"):
                sx = ch["base"].shape[1] - 1 - sx
            drop_spikes(ch, sy - NECK_ABOVE_SHOULDER * UNIT_PX)
            if slim:
                ch, at = slim_body(ch, (sx, sy))
                sx, sy = at((sx, sy))
            fit = seat_body(ch, p, cfg, scale, ppu, marks, (cols.min(), rows.min()), (sx, sy))
        out["body"] = (ch, ["torso", "tabard"], {"torso": p["hip"] + p["neck"], "tabard": p["hip"] + p["hem"]},
                       {"tabard": [0.0, 1.0]})
    if "arm" in pieces:
        ch, p = cut_piece(rgb, alpha, pieces["arm"], "arm", scale, marks["arm"], skin)
        if slim:
            ch, p = slim_limb(ch, p, "arm")
        for side in ("back", "front"):
            out[side + "_arm"] = (ch, [side + "_upper", side + "_fore", side + "_hand"],
                                  {side + "_upper": p["shoulder"] + p["elbow"], side + "_fore": p["elbow"] + p["wrist"],
                                   side + "_hand": p["wrist"] + p["fist"]}, {side + "_hand": [0.0, 1.0]})
    if "leg" in pieces:
        ch, p = cut_piece(rgb, alpha, pieces["leg"], "leg", scale, marks["leg"], skin)
        if slim:
            ch, p = slim_limb(ch, p, "leg")
        if "socket" in cfg and cfg.get("slim", True):
            ch, p = tuck_seat(ch, p)
        for side in ("back", "front"):
            out[side + "_leg"] = (ch, [side + "_thigh", side + "_shin", side + "_boot"],
                                  {side + "_thigh": p["hip"] + p["knee"], side + "_shin": p["knee"] + p["ankle"],
                                   side + "_boot": p["ankle"] + p["toe"]}, {side + "_boot": [1.0, 0.0]})
    return out, fit


def sheets(only=None, cfg_path=None, src=None):
    cfg_path = cfg_path or os.path.join(ROOT, "art", "rig", "sheets.json")
    cfg_all = json.load(open(cfg_path)) if os.path.exists(cfg_path) else {}
    src = src or SRC
    # A sheet saved as <armor>_t<tier>_<build>.png needs no entry: armour, tier and build come from its name.
    import re
    names = sorted(os.listdir(src)) if os.path.isdir(src) else []
    if src == SRC and os.path.isdir(SRC_PROFILE):
        names += sorted(os.listdir(SRC_PROFILE))
    for f in names:
        m = re.fullmatch(r"([a-z]+)_t([0-9])_([mf])\.(png|jpe?g|webp)", f)
        if m and m.group(0).rsplit(".", 1)[0] not in cfg_all:
            cfg_all[m.group(0).rsplit(".", 1)[0]] = {"armor": m.group(1), "tier": int(m.group(2)), "build": m.group(3)}
    if not [n for n in cfg_all if not n.startswith("_")]:
        print("no outfit sheets yet: save them as art/rig/src/<armor>_t<tier>_<m|f>.png")
    for name, cfg in cfg_all.items():
        if name.startswith("_") or (only and name not in only):
            continue
        path = next((os.path.join(src, name + e) for e in (".png", ".jpg", ".jpeg", ".webp")
                     if os.path.exists(os.path.join(src, name + e))), None)
        # 0.56: a profile repaint (art/rig/src_profile/<name>.png, tools/gemini_paint.py --batch profile) wins over
        # the first painting. Its fixes are its own: the per-sheet erase, pieces, joint_shift and patch (0.66) tuned for the old
        # picture are dropped, and a "profile" entry in sheets.json can hold new ones.
        if src == SRC:
            prof = next((os.path.join(SRC_PROFILE, name + e) for e in (".png", ".jpg", ".jpeg", ".webp")
                         if os.path.exists(os.path.join(SRC_PROFILE, name + e))), None)
            if prof:
                path = prof
                cfg = dict({k: cfg[k] for k in ("armor", "tier", "build") if k in cfg}, **cfg.get("profile", {}))
        if path is None:
            print("%-18s no painted sheet yet (art/rig/src/%s.png)" % (name, name))
            continue
        a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        green = g - np.maximum(r, b)
        alpha = np.clip((120.0 - green) / 70.0, 0.0, 1.0)
        alpha[template_grey(a, int(cfg.get("grey_min", 2500)))] = 0.0
        rgb = np.dstack([r, np.minimum(g, np.maximum(r, b) + np.clip(green, 0, 12)), b])
        for seed in cfg.get("patch", []):
            rgb = patch_socket(rgb, alpha, seed)
        if "socket" in cfg and cfg.get("heal", True):   # "heal": false keeps a painted sleeve, and only seats the body
            rgb, alpha = heal_socket(rgb, alpha, cfg["socket"], name, int(cfg.get("donor_y", 0)))
        if "leg_from" in cfg:   # the only painted leg stands under the skirt: copied out to the right as its own piece
            lx0, ly0, lx1, ly1 = cfg["leg_from"]
            pad = max(0, 800 + ly1 - ly0 + 20 - rgb.shape[0])
            rgb = np.pad(rgb, ((0, pad), (0, 0), (0, 0)))
            alpha = np.pad(alpha, ((0, pad), (0, 0)))
            to = (slice(800, 800 + ly1 - ly0), slice(480, 480 + lx1 - lx0))
            rgb[to], alpha[to] = rgb[ly0:ly1, lx0:lx1], alpha[ly0:ly1, lx0:lx1]
        layers = {}
        try:
            cut, fit = outfit_layers(rgb, alpha, cfg)
        except (SystemExit, Exception) as e:   # one stubborn sheet does not stop the others
            print("%-18s NOT CUT: %s" % (name, e))
            continue
        for ln, (chans, bones, segs, dirs) in cut.items():
            layers[ln] = save_layer(name, ln, chans, bones, segs, dirs)
            if ln == "body" and fit:   # save_layer crops the picture: the same shift for the fit points
                dx, dy = layers[ln]["seg"]["torso"][0] - segs["torso"][0], layers[ln]["seg"]["torso"][1] - segs["torso"][1]
                fit = {"shoulder": [round(fit["shoulder"][0] + dx, 1), round(fit["shoulder"][1] + dy, 1)],
                       "neck_x": round(fit["neck_x"] + dx, 1), "chest": [round(v + dx, 1) for v in fit["chest"]],
                       "rim": [None if v is None else round(v + dy, 1) for v in fit["rim"]]}
        meta = {"armor": cfg["armor"], "build": cfg.get("build", "m"), "tier": cfg.get("tier", 0), "source": "sheet"}
        if fit:
            meta["fit"] = fit
        if "joint_shift" in cfg:   # rig units, for a shoulder socket painted off the usual place
            meta["joint_shift"] = cfg["joint_shift"]
        write_set(name, meta, layers)


def selftest():
    """Cuts a made-up sheet: the outfit template's pieces striped in the key colours, moved and enlarged the way Gemini
    rearranges a page. Checks every layer comes out with its joints and the painted bones in the template's proportions."""
    import tempfile
    global OUT
    tmp = tempfile.mkdtemp()
    t = np.asarray(Image.open(os.path.join(ROOT, "art", "rig", "templates", "outfit_m.png")).convert("RGB")).astype(int)
    grey = (abs(t[..., 0] - t[..., 1]) < 8) & (abs(t[..., 1] - t[..., 2]) < 8) & (t[..., 0] > 60)
    yy, xx = np.mgrid[0:t.shape[0], 0:t.shape[1]]
    col = np.where(((yy // 24) % 2 == 0)[..., None], np.array([32, 80, 224]), np.array([20, 50, 150]))
    col = np.where(((xx // 30) % 3 == 0)[..., None], np.array([224, 32, 192]), col)
    pix = np.where(grey[..., None], col, np.array([0, 255, 0]))
    img = Image.fromarray(pix.astype(np.uint8))
    # t0: the pieces whole; t1: a robe sheet, the leg only a shoe and a hole painted through the fist
    from PIL import ImageDraw
    holed = img.copy()
    ImageDraw.Draw(holed).ellipse((672, 888, 696, 912), fill=(0, 255, 0))
    for name, src_img, leg_box in (("selftest_t0_m", img, (880, 160, 1180, 1120)),
                                   ("selftest_t1_m", holed, (880, 880, 1180, 1120))):
        page = Image.new("RGB", (1400, 2000), (0, 255, 0))
        for box, at in (((130, 150, 560, 1200), (820, 200)), ((600, 200, 780, 1000), (120, 900)),
                        (leg_box, (300, 150 + leg_box[1] - 160))):
            c = src_img.crop(box)
            c = c.resize((int(c.width * 1.25), int(c.height * 1.25)))
            m = np.asarray(c).astype(int)
            page.paste(c, at, Image.fromarray(((m[..., 1] - np.maximum(m[..., 0], m[..., 2])) < 90).astype(np.uint8) * 255))
        page.save(os.path.join(tmp, name + ".png"))
    cfg = {"selftest_t0_m": {"armor": "plate", "build": "m"}, "selftest_t1_m": {"armor": "plate", "build": "m"}}
    with open(os.path.join(tmp, "sheets.json"), "w") as f:
        json.dump(cfg, f)
    OUT = tmp
    sheets(None, os.path.join(tmp, "sheets.json"), tmp)
    canon = {"front_upper": 50, "front_fore": 46, "front_thigh": 64, "front_shin": 60, "torso": 104}
    bad = []
    for name in cfg:
        s = json.load(open(os.path.join(tmp, name + ".json")))
        assert sorted(s["layers"]) == sorted(LAYERS), s["layers"].keys()
        for ln, ld in s["layers"].items():
            for b, seg in ld["seg"].items():
                if b in canon:
                    got = np.hypot(seg[2] - seg[0], seg[3] - seg[1]) / UNIT_PX
                    if abs(got / canon[b] - 1.0) > 0.12:
                        bad.append("%s %s %.1f (want %d)" % (name, b, got, canon[b]))
        arm = np.asarray(Image.open(os.path.join(tmp, name, "front_arm.png")))[..., 3] > 128
        if (fill_holes(arm) & ~arm).sum() > 4:
            bad.append("%s: a hole through the fist" % name)
    print("selftest:", "OK" if not bad else "FAILED " + ", ".join(bad))
    return not bad


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--selftest" in args:
        sys.exit(0 if selftest() else 1)
    if "--library" in args:
        library()
    else:
        sheets([a for a in args if not a.startswith("-")] or None)
