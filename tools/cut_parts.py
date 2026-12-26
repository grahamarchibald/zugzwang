#!/usr/bin/env python3
"""Cuts painted figure parts out of generated sheets and writes them for the game (see art/painted/sets.json):

    python3 tools/cut_parts.py [set ...]               hand-measured sets in art/painted/sets.json
    python3 tools/cut_parts.py --library [sheet ...]   sheets listed in art/painted/library.json -> the part library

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


GAIN = 1.0 / 0.6          # tone layers store luminance / key mean * 0.6; drawn with colour * GAIN
SKIN_PARTS = {"head", "head_f", "hand_homespun", "hand_cloth_t1", "fore_homespun"}
WEAPON_GRIP = (1.0, 9.0)   # where the hand's child joint `weapon` hangs, in the hand's frame (rigs.json)


def _hsv(rgb):
    r, g, b = rgb[..., 0] / 255.0, rgb[..., 1] / 255.0, rgb[..., 2] / 255.0
    mx, mn = np.maximum(np.maximum(r, g), b), np.minimum(np.minimum(r, g), b)
    d = mx - mn + 1e-6
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    return h, (mx - mn) / (mx + 1e-6), mx


def _ramp(x, a, b):
    return np.clip((x - a) / (b - a), 0.0, 1.0)


def _band(h, lo, hi, soft=12.0):
    return np.minimum(_ramp(h, lo - soft, lo), 1.0 - _ramp(h, hi, hi + soft))


def key_masks(rgb, part):
    """Soft weights of the recolour keys: MAIN cobalt, ACCENT magenta, and skin or (for hair) everything."""
    h, s, v = _hsv(rgb)
    out = {
        "main": _band(h, 205, 245) * _ramp(s, 0.25, 0.4) * _ramp(v, 0.12, 0.25),
        "accent": _band(h, 285, 335) * _ramp(s, 0.22, 0.35) * _ramp(v, 0.18, 0.3),
    }
    if part.startswith("hair") or part.startswith("beard"):
        out = {"hair": np.ones_like(h)}
    elif part in SKIN_PARTS:
        out["skin"] = _band(h, 8, 42, 6) * _ramp(s, 0.12, 0.2) * (1.0 - _ramp(s, 0.6, 0.7)) * _ramp(v, 0.4, 0.55)
    return out


def woodcut(rgb, alpha, skin_w, seed=0):
    """Push a painted piece toward a hand-coloured woodcut: muted, darker colours (cobalt and magenta keys spared),
    skin flattened to a pale wash with hatched shadow, ink lines deepened, and a little print grit."""
    rng = np.random.default_rng(seed)
    h, s_, v = _hsv(rgb)
    lum = rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114
    key = np.maximum(_band(h, 205, 245) * _ramp(s_, 0.25, 0.4), _band(h, 285, 335) * _ramp(s_, 0.22, 0.35))
    grey = lum[..., None]
    muted = (grey + (rgb - grey) * 0.68) * 0.92 + np.array([6.0, 2.0, -6.0])   # less saturated, darker, aged
    out = rgb * key[..., None] + muted * (1.0 - key[..., None])
    if skin_w is not None:
        # skin: two flat tones (pale wash / shadow) with diagonal hatching in the shadow, like an inked face
        sel = skin_w > 0.5
        if sel.sum() > 30:
            ref = np.median(out[sel], axis=0)
            dark = lum < np.percentile(lum[sel], 30)
            yy, xx = np.mgrid[0:lum.shape[0], 0:lum.shape[1]]
            flat = np.where(dark[..., None], ref * 0.86, np.minimum(ref * 1.06, 255))
            flat = np.where((dark & ((xx + yy) % 5 < 1))[..., None], flat * 0.62, flat)
            out = out * (1 - skin_w[..., None]) + flat * skin_w[..., None]
    ink = _ramp(-lum, -70, -35)                       # dark strokes get darker and browner
    out = out * (1 - ink[..., None] * 0.55) + np.array([36.0, 22.0, 14.0]) * ink[..., None] * 0.55
    grit = (rng.random(lum.shape) < 0.012) & (alpha > 0.9)
    out[grit] *= 0.55
    return out.clip(0, 255)


def tone_layer(rgb, alpha, w):
    """Luminance of the keyed pixels, normalised so the key's mean sits at 0.6; alpha = key weight."""
    lum = rgb[..., 0] * 0.299 + rgb[..., 1] * 0.587 + rgb[..., 2] * 0.114
    sel = (w * alpha) > 0.5
    if sel.sum() < 30:
        return None
    v = np.clip(lum / max(1.0, float(lum[sel].mean())) * 0.6 * 255.0, 0, 255)
    return np.dstack([v, v, v, w * alpha * 255.0]).clip(0, 255).astype(np.uint8)


def fill_ellipses(rgb, alpha, ellipses):
    """Paint over holes the painter left (a three-quarter torso's open armhole): inside each ellipse [cx, cy, rx, ry]
    (sheet pixels) the dark hollow is filled from the surrounding cloth by diffusion, then given faint hatching."""
    h, w = rgb.shape[:2]
    out = rgb.copy()
    for cx, cy, rx, ry in ellipses:
        x0, x1, y0, y1 = int(cx - rx - 12), int(cx + rx + 12), int(cy - ry - 12), int(cy + ry + 12)
        yy, xx = np.mgrid[y0:y1, x0:x1]
        sub = out[y0:y1, x0:x1].copy()
        inside = alpha[y0:y1, x0:x1] > 0.5
        lum = sub[..., 0] * 0.299 + sub[..., 1] * 0.587 + sub[..., 2] * 0.114
        ell = (((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2) <= 1.0
        cloth = inside & ~ell & (lum > np.percentile(lum[inside & ~ell], 35))
        m = ell & inside
        sub[m] = np.median(sub[cloth], axis=0)
        wgt = (cloth | m).astype(np.float32)[..., None]
        for _ in range(300):
            num = sum(np.roll(sub * wgt, sh, ax) for sh, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)))
            den = sum(np.roll(wgt, sh, ax) for sh, ax in ((1, 0), (-1, 0), (1, 1), (-1, 1)))
            blur = num / np.maximum(den, 1e-3)
            sub[m] = blur[m]
        sub[((xx + yy) % 9 < 2) & m] *= 0.84
        out[y0:y1, x0:x1] = sub
    return out


def piece(alpha, seed, crop):
    """The opaque piece under `seed`, inside `crop`: bool mask."""
    solid = alpha > 0.5
    x0, y0, x1, y1 = crop
    box = np.zeros_like(solid)
    box[max(0, y0):y1, max(0, x0):x1] = True
    solid &= box
    sx, sy = seed
    if not solid[sy, sx]:
        ys, xs = np.nonzero(solid[max(0, sy - 60):sy + 60, max(0, sx - 60):sx + 60])
        if len(xs) == 0:
            raise SystemExit("nothing painted at %s" % (seed,))
        i = int(np.argmin((xs - 60) ** 2 + (ys - 60) ** 2))
        sx, sy = int(xs[i]) + max(0, sx - 60), int(ys[i]) + max(0, sy - 60)
    mask = Image.fromarray((solid * 255).astype(np.uint8), "L").copy()
    ImageDraw.floodfill(mask, (sx, sy), 128)
    return np.asarray(mask) == 128


def hole_centre(m):
    """Centre of the background enclosed by the piece (a fist's grip), or None."""
    pad = np.pad(~m, 1, constant_values=True)
    img = Image.fromarray((pad * 255).astype(np.uint8), "L").copy()
    ImageDraw.floodfill(img, (0, 0), 128)
    holes = (np.asarray(img) == 255)[1:-1, 1:-1]
    if holes.sum() < 40:
        return None
    ys, xs = np.nonzero(holes)
    return float(xs.mean()), float(ys.mean())


# 0.72.4: the heads were painted as busts, with the neck flaring out to a point over the shoulders. Per head, in pixels of
# its cut picture: the row the flare starts at and the nape's x there (None: a straight neck already), and the last clean
# row of the neck, from which it carries on straight down into the collar.
NECKS = {"head": ((158, 24.5), 212), "head_f": ((150, 28.5), 202), "head_ch2": (None, 208), "head_f_ch2": (None, 182)}
NECK_DOWN = 15.0   # how far below the head joint the neck reaches, in rig units


# 0.72.4: bits of mannequin painted onto a piece, as a polygon in pixels of its cut picture (a bare shoulder in a guard).
WIPES = {"pauldron_leather_t1": [(-2, -2), (63, -2), (60, 5), (38, 18), (17, 34), (8, 47), (-2, 52)]}


def wipe(entry, part):
    for res in [entry["png"]] + list(entry["layers"].values()):
        path = os.path.join(ROOT, res.replace("res://", ""))
        im = Image.open(path).convert("RGBA")
        gone = Image.new("L", im.size, 0)
        ImageDraw.Draw(gone).polygon(WIPES[part], fill=255)
        a = np.asarray(im).copy()
        a[..., 3] = np.where(np.asarray(gone) > 0, 0, a[..., 3])
        Image.fromarray(a, "RGBA").save(path, optimize=True)


def neck_column(entry, part):
    """Trims the flare off a head's neck and lengthens it (see NECKS): the neck is drawn behind the collar and must
    reach down inside it."""
    trim, last = NECKS[part]
    x0, y0, w_u, h_u = entry["rect"]
    H = int(round((NECK_DOWN - y0) * PX_PER_UNIT))
    paths = [entry["png"]] + list(entry["layers"].values())
    for n, res in enumerate(paths):
        path = os.path.join(ROOT, res.replace("res://", ""))
        a = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32)
        out = np.zeros((H, a.shape[1], 4), np.float32)
        out[:last] = a[:last]
        for y in range(last, H):                       # the last rows, there and back again, so the hatching goes on
            t = (y - last) % 28
            out[y] = a[last - 1 - (t if t < 14 else 27 - t)]
        if trim:
            ty, tx = trim
            xs = np.arange(a.shape[1])
            for y in range(ty, H):
                edge = tx - 0.05 * (y - ty)
                keep = np.clip(xs - edge + 0.5, 0, 1)
                ink = np.clip(3.4 - (xs - edge), 0, 1) * keep
                if n == 0:
                    out[y, :, :3] = out[y, :, :3] * (1 - ink[:, None]) + np.array([44.0, 30.0, 20.0]) * ink[:, None]
                    out[y, :, 3] = np.maximum(out[y, :, 3], ink * 255.0) * keep
                else:
                    out[y, :, 3] *= keep * (1 - ink)
        Image.fromarray(out.clip(0, 255).astype(np.uint8), "RGBA").save(path, optimize=True)
    entry["rect"] = [x0, y0, w_u, round(H / PX_PER_UNIT, 2)]


def build_library(only=None, src=SRC):
    """Cut the painted sheets named in art/painted/library.json into the part library: assets/art/painted/lib/
    <drawn part>.png (+ _main/_accent/_hair/_skin tone layers for recolouring) and lib.json. Each piece is laid onto
    the outline of the drawn part it replaces (from art/painted/templates/), so the rig's joints fit it."""
    lib_cfg = json.load(open(os.path.join(ROOT, "art", "painted", "library.json")))
    tdir = os.path.join(ROOT, "art", "painted", "templates")
    lib_json = os.path.join(OUT, "lib.json")
    lib = json.load(open(lib_json)) if os.path.exists(lib_json) else {"parts": {}}
    os.makedirs(os.path.join(OUT, "lib"), exist_ok=True)
    for sheet, parts in lib_cfg.items():
        if sheet.startswith("_") or (only and sheet not in only):
            continue
        # 0.66: a sheet painted on another sheet's template (heads_ch2 on heads) names it in "_template"; its pieces
        # name the template part they are laid onto in "as" (weapon_sword_t2_ch2 as weapon_sword_t2).
        t = json.load(open(os.path.join(tdir, parts.get("_template", sheet) + ".json")))
        parts = {k: v for k, v in parts.items() if not k.startswith("_")}
        path = next((os.path.join(src, sheet + e) for e in (".png", ".jpg", ".jpeg", ".webp")
                     if os.path.exists(os.path.join(src, sheet + e))), None)
        if path is None:
            print("%-13s no painted sheet yet" % sheet)
            continue
        a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
        r, g, b = a[..., 0], a[..., 1], a[..., 2]
        green = g - np.maximum(r, b)
        alpha = np.clip((120.0 - green) / 70.0, 0.0, 1.0)
        # the template's thin dark-green guide lines (head outlines) are background too: nearly pure dark green
        alpha[(g > 35.0) & (g > 2.2 * np.maximum(r, b) + 10.0)] = 0.0
        rgb = np.dstack([r, np.minimum(g, np.maximum(r, b) + np.clip(green, 0, 12)), b])
        k = float(t["scale"])
        for part, c in parts.items():
            tp = t["parts"][c.get("as", part)]
            if "fill" in c:
                rgb = fill_ellipses(rgb, alpha, c["fill"])
            px, py = tp["pivot"]
            tx0, ty0, tx1, ty1 = [(tp["tbox"][0] - px) / k, (tp["tbox"][1] - py) / k,
                                  (tp["tbox"][2] - px) / k, (tp["tbox"][3] - py) / k]
            m = piece(alpha, c["at"], c.get("crop", [0, 0, 99999, 99999]))
            keep = np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(3))) > 0
            if "crop" in c:
                cx0, cy0, cx1, cy1 = c["crop"]
                box = np.zeros_like(keep)
                box[max(0, cy0):cy1, max(0, cx0):cx1] = True
                keep &= box
            if "mask" in c:
                # sized and placed from the whole painted piece, then only the mask is kept (a wolf body painted with
                # its head on: the head is cut away without stretching the body to fill the slot)
                # a box [x0, y0, x1, y1], or a polygon [[x, y], ...] in sheet pixels
                if isinstance(c["mask"][0], list):
                    poly = Image.new("L", (keep.shape[1], keep.shape[0]), 0)
                    ImageDraw.Draw(poly).polygon([tuple(pt) for pt in c["mask"]], fill=255)
                    keep &= np.asarray(poly) > 0
                else:
                    mx0, my0, mx1, my1 = c["mask"]
                    box = np.zeros_like(keep)
                    box[max(0, my0):my1, max(0, mx0):mx1] = True
                    keep &= box
            ys, xs = np.nonzero(m)
            bx0, by0, bx1, by1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
            pw, ph = bx1 - bx0, by1 - by0
            if c.get("drop_grey"):
                keep &= ~template_knob(rgb, keep, by0, by0 + int(ph * 0.35))
            fit = c.get("fit", "h")
            if fit == "box":
                sx, sy = (tx1 - tx0) / pw, (ty1 - ty0) / ph
            elif fit.startswith("w"):
                sx = sy = (tx1 - tx0) / pw
            else:
                sx = sy = (ty1 - ty0) / ph
            sx, sy = sx * c.get("s", 1.0), sy * c.get("s", 1.0)
            w_u, h_u = pw * sx, ph * sy
            x0 = (tx0 + tx1) / 2 - w_u / 2
            y0 = ty1 - h_u if fit == "w_bottom" else ty0
            if fit == "hole":
                hc = hole_centre(m[by0:by1, bx0:bx1])
                if hc is None:
                    print("  %s: no grip hole found" % part)
                else:
                    x0, y0 = WEAPON_GRIP[0] - hc[0] * sx, WEAPON_GRIP[1] - hc[1] * sy
            x0, y0 = x0 + c.get("dx", 0.0), y0 + c.get("dy", 0.0)
            sl = (slice(by0, by1), slice(bx0, bx1))
            al = (alpha * keep)[sl]
            col = rgb[sl]
            if c.get("cut_below"):
                # drop what hangs below the drawn part's outline (a painted neck down to the collarbone)
                rows = (y0 + (np.arange(ph) + 0.5) * sy)
                al = al * np.clip((ty1 + 8.0 - rows) / 4.0, 0, 1)[:, None]
            size = (max(1, round(w_u * PX_PER_UNIT)), max(1, round(h_u * PX_PER_UNIT)))

            def save(arr, name):
                Image.fromarray(arr, "RGBA").resize(size, Image.LANCZOS).save(
                    os.path.join(OUT, "lib", name + ".png"), optimize=True)
                return "res://assets/art/painted/lib/%s.png" % name

            entry = {"rect": [round(x0, 2), round(y0, 2), round(w_u, 2), round(h_u, 2)], "sheet": sheet,
                     "gain": round(GAIN, 4), "layers": {}}
            if "slots" in c:
                entry["slots"] = c["slots"]
            masks = key_masks(col, c.get("as", part))
            if lib_cfg.get("_style", {}).get("woodcut"):
                col = woodcut(col, al, masks.get("skin"), seed=len(part))
            if "hair" not in masks:
                entry["png"] = save(np.dstack([col, al * 255.0]).clip(0, 255).astype(np.uint8), part)
            for key, w in masks.items():
                layer = tone_layer(col, al, w)
                if layer is not None:
                    entry["layers"][key] = save(layer, part + "_" + key)
            if part in NECKS:
                neck_column(entry, part)
            if part in WIPES:
                wipe(entry, part)
            lib["parts"][part] = entry
            for alias in ([] if "as" in c else tp.get("also", [])):
                lib["parts"][alias] = dict(entry)
        print("%-13s cut %d parts" % (sheet, len(parts)))
    with open(lib_json, "w") as f:
        json.dump(lib, f, indent=1, sort_keys=True)
    print("library: %d parts" % len(lib["parts"]))


def template_knob(rgb, keep, y0, y1):
    """The template's grey mannequin neck that Gemini left standing on a cloak (a knob above the collar), with its ink
    outline: neutral grey in the top rows of the piece, grown a little to take the outline. Cloth is never neutral."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    sat = np.maximum(np.maximum(r, g), b) - np.minimum(np.minimum(r, g), b)
    lum = (r + g + b) / 3.0
    band = np.zeros_like(keep)
    band[y0:y1] = True
    grey = keep & band & (sat < 20) & (lum > 100) & (lum < 220)
    grey = np.asarray(Image.fromarray((grey * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(5))) > 0
    # only the grey that reaches the top of the piece: a silver brooch lower down stays
    im = Image.fromarray((grey * 255).astype(np.uint8), "L").copy()
    for yy, xx in zip(*np.nonzero(grey[y0:y0 + 24])):
        if im.getpixel((int(xx), int(yy) + y0)) == 255:
            ImageDraw.floodfill(im, (int(xx), int(yy) + y0), 128)
    grey = np.asarray(im) == 128
    near = np.asarray(Image.fromarray((grey * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(9))) > 0
    return near & (sat < 28)


def main():
    args = sys.argv[1:]
    if "--library" in args:
        build_library([a for a in args if not a.startswith("-")] or None)
        return
    sets = json.load(open(SETS))
    names = [a for a in args if not a.startswith("-")] or [k for k in sets if not k.startswith("_")]
    for n in names:
        build(n, sets[n])


if __name__ == "__main__":
    main()
