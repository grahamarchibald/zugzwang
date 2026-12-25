#!/usr/bin/env python3
"""Composes painted library parts for the 0.42 hairstyles from the 12 existing painted hair PNGs.

    python3 tools/make_hair.py

Reads the 12 original painted hair pieces in assets/art/painted/lib/ (described in lib.json) and composes new
RGBA tone layers by cropping, strand-edge masking, warping, moving, scaling, rotating, mirroring and layering.
Adds/updates only its own entries (sheet = "composed") in assets/art/painted/lib.json; never modifies existing
entries or existing PNGs. Repeatable.
"""
import json
import math
import os
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
LIB_DIR = os.path.join(HERE, "..", "assets", "art", "painted", "lib")
LIB_JSON = os.path.join(HERE, "..", "assets", "art", "painted", "lib.json")

# Working canvas in head-local art units (covers every crown, bun, topknot and long flowing back).
CANVAS_X0, CANVAS_Y0 = -44.0, -78.0
CANVAS_W, CANVAS_H = 80.0, 128.0
PPU = 6.0  # pixels per art unit (matches/exceeds the native ~4-6 px/unit of the cut painted parts)
CW = int(round(CANVAS_W * PPU))
CH = int(round(CANVAS_H * PPU))
GAIN = 1.6667


def u2px(x, y):
    return (x - CANVAS_X0) * PPU, (y - CANVAS_Y0) * PPU


def load_orig(lib, name):
    """Loads an original painted hair piece and places it onto an art-unit canvas (float32 RGBA 0..255)."""
    entry = lib["parts"][name]
    rel = entry["layers"]["hair"].replace("res://", "")
    path = os.path.join(HERE, "..", rel)
    im = Image.open(path).convert("RGBA")
    rx, ry, rw, rh = entry["rect"]
    arr = np.zeros((CH, CW, 4), dtype=np.float32)
    tw = max(1, int(round(rw * PPU)))
    th = max(1, int(round(rh * PPU)))
    resized = im.resize((tw, th), Image.Resampling.LANCZOS)
    px0 = int(round((rx - CANVAS_X0) * PPU))
    py0 = int(round((ry - CANVAS_Y0) * PPU))
    paste_rgba(arr, np.array(resized, dtype=np.float32), px0, py0)
    return arr


def paste_rgba(dst, src, x0, y0):
    """Alpha-composites src (H, W, 4) onto dst at pixel offset (x0, y0)."""
    sh, sw = src.shape[:2]
    dh, dw = dst.shape[:2]
    sx0 = max(0, -x0)
    sy0 = max(0, -y0)
    dx0 = max(0, x0)
    dy0 = max(0, y0)
    w = min(sw - sx0, dw - dx0)
    h = min(sh - sy0, dh - dy0)
    if w <= 0 or h <= 0:
        return
    s = src[sy0:sy0 + h, sx0:sx0 + w]
    d = dst[dy0:dy0 + h, dx0:dx0 + w]
    sa = s[..., 3:4] / 255.0
    da = d[..., 3:4] / 255.0
    oa = sa + da * (1.0 - sa)
    safe = np.where(oa > 1e-6, oa, 1.0)
    out_rgb = (s[..., :3] * sa + d[..., :3] * da * (1.0 - sa)) / safe
    dst[dy0:dy0 + h, dx0:dx0 + w, :3] = np.where(oa > 1e-6, out_rgb, 0.0)
    dst[dy0:dy0 + h, dx0:dx0 + w, 3:4] = oa * 255.0


def over(bottom, top):
    """Returns top alpha-composited over bottom (both CH x CW x 4 float32)."""
    out = bottom.copy()
    paste_rgba(out, top, 0, 0)
    return out


def grid_units():
    """Returns (X, Y) art-unit coordinate grids of shape (CH, CW)."""
    xs = CANVAS_X0 + (np.arange(CW, dtype=np.float32) + 0.5) / PPU
    ys = CANVAS_Y0 + (np.arange(CH, dtype=np.float32) + 0.5) / PPU
    return np.meshgrid(xs, ys)


X_GRID, Y_GRID = grid_units()


def sample_bilinear(arr, ux, uy):
    """Bilinearly samples an art-unit canvas at art-unit coordinate arrays (ux, uy)."""
    px = (ux - CANVAS_X0) * PPU - 0.5
    py = (uy - CANVAS_Y0) * PPU - 0.5
    x0 = np.floor(px).astype(np.int32)
    y0 = np.floor(py).astype(np.int32)
    fx = (px - x0)[..., None]
    fy = (py - y0)[..., None]
    x1 = x0 + 1
    y1 = y0 + 1

    def fetch(ix, iy):
        valid = (ix >= 0) & (ix < CW) & (iy >= 0) & (iy < CH)
        cx = np.clip(ix, 0, CW - 1)
        cy = np.clip(iy, 0, CH - 1)
        val = arr[cy, cx]
        return np.where(valid[..., None], val, 0.0)

    # Premultiply alpha before interpolation to avoid dark fringes at transparent edges.
    def premul(v):
        a = v[..., 3:4] / 255.0
        return np.concatenate([v[..., :3] * a, v[..., 3:4]], axis=-1)

    c00 = premul(fetch(x0, y0))
    c10 = premul(fetch(x1, y0))
    c01 = premul(fetch(x0, y1))
    c11 = premul(fetch(x1, y1))
    top = c00 * (1.0 - fx) + c10 * fx
    bot = c01 * (1.0 - fx) + c11 * fx
    pm = top * (1.0 - fy) + bot * fy
    a = pm[..., 3:4]
    rgb = np.where(a > 1e-4, pm[..., :3] / np.maximum(a / 255.0, 1e-4), 0.0)
    return np.concatenate([np.clip(rgb, 0.0, 255.0), np.clip(a, 0.0, 255.0)], axis=-1)


def xform(arr, dx=0.0, dy=0.0, sx=1.0, sy=1.0, deg=0.0, pivot=(0.0, 0.0), flip_x=False):
    """Transforms an art-unit canvas around pivot: flip -> scale -> rotate -> translate."""
    px, py = pivot
    rad = math.radians(-deg)
    ca, sa = math.cos(rad), math.sin(rad)
    rx = X_GRID - dx - px
    ry = Y_GRID - dy - py
    ux = rx * ca - ry * sa
    uy = rx * sa + ry * ca
    ux = ux / sx
    uy = uy / sy
    if flip_x:
        ux = -ux
    return sample_bilinear(arr, ux + px, uy + py)


def apply_mask_with_ink(arr, keep_dist, feather=0.35, ink_width=0.55, ink_val=46.0):
    """Masks arr by signed distance `keep_dist` (>0 inside kept region, <0 cut away).

    Where the mask cuts through previously opaque hair, draws a crisp dark woodcut contour along the new edge
    so the trimmed boundary matches the original artist's inked outline.
    """
    out = arr.copy()
    orig_a = out[..., 3]
    alpha_mul = np.clip((keep_dist + feather * 0.5) / max(feather, 1e-4), 0.0, 1.0)
    # Ink band just inside the new cut edge, only where the source hair was actually opaque (not already transparent).
    cut_edge = (keep_dist > -feather * 0.3) & (keep_dist < ink_width) & (orig_a > 60.0)
    if ink_width > 0.0:
        # Smoothly ramp ink strongest right at the cut edge and fade inward over ink_width.
        t = np.clip(1.0 - np.abs(keep_dist - ink_width * 0.35) / (ink_width * 0.75), 0.0, 1.0)
        strength = np.where(cut_edge, t * 0.85, 0.0)[..., None]
        out[..., :3] = out[..., :3] * (1.0 - strength) + ink_val * strength
    out[..., 3] = orig_a * alpha_mul
    return out


def soft_mask(arr, keep_dist, feather=2.0):
    """Feathered alpha mask with no added ink edge (for internal blending where pieces overlap)."""
    out = arr.copy()
    alpha_mul = np.clip((keep_dist + feather * 0.5) / max(feather, 1e-4), 0.0, 1.0)
    out[..., 3] = out[..., 3] * alpha_mul
    return out


def wave_warp(arr, y_start=-40.0, amp=2.0, freq=0.14, phase=0.0, widen_bottom=0.0):
    """Applies a gentle S-wave horizontal warp and optional subtle flare below y_start."""
    t = np.clip((Y_GRID - y_start) / 55.0, 0.0, 1.0)
    smooth = t * t * (3.0 - 2.0 * t)
    shift = smooth * amp * np.sin((Y_GRID - y_start) * freq + phase)
    cx = -14.0
    scale = 1.0 + smooth * widen_bottom
    ux = cx + (X_GRID - shift - cx) / scale
    return sample_bilinear(arr, ux, Y_GRID)


def save_composed(arr, name):
    """Trims transparent margin, saves <name>_hair.png, and returns its lib.json entry."""
    a = arr[..., 3]
    ys, xs = np.where(a > 6.0)
    if len(xs) == 0:
        raise RuntimeError("empty composed part: " + name)
    pad = 2
    x0 = max(0, int(xs.min()) - pad)
    y0 = max(0, int(ys.min()) - pad)
    x1 = min(CW, int(xs.max()) + 1 + pad)
    y1 = min(CH, int(ys.max()) + 1 + pad)
    crop = np.clip(np.round(arr[y0:y1, x0:x1]), 0, 255).astype(np.uint8)
    fname = "%s_hair.png" % name
    Image.fromarray(crop, mode="RGBA").save(os.path.join(LIB_DIR, fname))
    rx = round(CANVAS_X0 + x0 / PPU, 2)
    ry = round(CANVAS_Y0 + y0 / PPU, 2)
    rw = round((x1 - x0) / PPU, 2)
    rh = round((y1 - y0) / PPU, 2)
    return {
        "gain": GAIN,
        "layers": {"hair": "res://assets/art/painted/lib/" + fname},
        "rect": [rx, ry, rw, rh],
        "sheet": "composed",
    }


def load_head_alpha(lib, name):
    """Loads head or head_f alpha channel onto the art-unit canvas (float32 0..255)."""
    entry = lib["parts"][name]
    rel = entry["png"].replace("res://", "")
    path = os.path.join(HERE, "..", rel)
    im = Image.open(path).convert("RGBA")
    rx, ry, rw, rh = entry["rect"]
    arr = np.zeros((CH, CW, 4), dtype=np.float32)
    tw = max(1, int(round(rw * PPU)))
    th = max(1, int(round(rh * PPU)))
    resized = im.resize((tw, th), Image.Resampling.LANCZOS)
    px0 = int(round((rx - CANVAS_X0) * PPU))
    py0 = int(round((ry - CANVAS_Y0) * PPU))
    paste_rgba(arr, np.array(resized, dtype=np.float32), px0, py0)
    return arr[..., 3]


def _round_back_top(arr, x_crown=-11.0, y_top=-45.5, curve=0.085):
    """Rounds the upper-left edge of a hair_back piece smoothly into the skull so it flows from the crown
    with no flat horizontal top, no square corner, and nothing poking out behind helmets."""
    dx = np.maximum(0.0, x_crown - X_GRID)
    y_bound = y_top + curve * (dx ** 2)
    return apply_mask_with_ink(arr, Y_GRID - y_bound, feather=0.4, ink_width=0.48, ink_val=44.0)


def _bun_crown_only(p_bun):
    """The sleek swept-back crown from hair_bun with the upper-back braided knot removed via one smooth ellipse."""
    # Passes cleanly above the crown (x >= -5) and curves smoothly down the back of the skull (-16.5, -41)
    # with zero step or notch anywhere on the crown.
    ell = 1.0 - (((X_GRID - 3.5) / 20.6) ** 2 + ((Y_GRID + 36.0) / 25.0) ** 2)
    # Only evaluate the upper-left curve; below y = -34 keep the original nape untouched.
    dist = np.where(Y_GRID < -34.0, ell * 20.0, 10.0)
    return apply_mask_with_ink(p_bun, dist, feather=0.35, ink_width=0.58, ink_val=44.0)


def _bun_knot_only(p_bun):
    """Isolates just the braided knot from the upper-left of hair_bun."""
    d = 1.0 - (((X_GRID + 15.2) / 6.8) ** 2 + ((Y_GRID + 52.8) / 9.2) ** 2)
    inner = (X_GRID + 9.2) * 0.85 + (Y_GRID + 45.0) * 0.55
    mask = np.minimum(d * 10.0, -inner)
    return soft_mask(p_bun, mask, feather=1.8)


def _scalp_underlay(p_cropped, sleek_crown, p_long, head_a):
    """Rear-scalp hair underlay strictly inside `head_a`'s silhouette, filling the bare scalp strip between
    front hair and back hair without touching the face, ear, outer skull outline, or headgear."""
    # Layer hair_long underneath so the rear nape behind the ear is solid painted hair, topped by hair_cropped
    # and sleek_crown; outside_ear carves the clean ear cutout so the ear itself stays untouched.
    tex = over(over(xform(p_long, dx=0.0, dy=0.5, sx=1.02, sy=1.0, pivot=(0.0, -40.0)),
                    xform(sleek_crown, dx=-0.8, dy=0.5, sx=1.04, sy=1.02, pivot=(4.0, -40.0))),
               over(xform(p_cropped, dx=-1.8, dy=0.5, sx=1.06, sy=1.02, pivot=(4.0, -40.0)),
                    xform(p_cropped, dx=-0.2, dy=0.5, sx=1.02, sy=1.02, pivot=(4.0, -40.0))))
    # A lowered copy at the very bottom keeps the nape covered where the cropped hairline ends early.
    tex = over(xform(p_cropped, dx=-2.4, dy=3.5, sx=1.06, sy=1.02, pivot=(4.0, -40.0)), tex)
    # Full cover right up to the soft edge pixels of the skull outline, never outside it.
    skull = np.clip(head_a / 50.0, 0.0, 1.0)
    rear_fade = np.clip((1.0 - X_GRID) / 4.0, 0.0, 1.0)
    top_fade = np.clip((Y_GRID + 56.4) / 0.8, 0.0, 1.0)
    # Keep clear of the ear (centered near (-4.4, -31.2)) and lower neck below y = -19.5.
    ear_ell = (((X_GRID + 4.4) / 3.8) ** 2 + ((Y_GRID + 31.2) / 6.2) ** 2)
    outside_ear = np.clip((ear_ell - 1.0) * 3.5, 0.0, 1.0)
    above_neck = np.clip((-19.5 - Y_GRID) / 1.5, 0.0, 1.0)
    # Below the earlobe the hairline runs behind the ear: no hair on the neck skin under the lobe.
    under_lobe = np.clip((Y_GRID + 28.0) / 2.0, 0.0, 1.0) * np.clip((X_GRID + 10.0) / 1.5, 0.0, 1.0)
    out = tex.copy()
    out[..., 3] = out[..., 3] * skull * rear_fade * top_fade * outside_ear * above_neck * (1.0 - under_lobe)
    return out


def build_all():
    with open(LIB_JSON, "r", encoding="utf-8") as fh:
        lib = json.load(fh)

    # Load only original painted hair pieces (never depend on previously composed outputs).
    p = {}
    for name in (
        "hair_short", "hair_cropped", "hair_long", "hair_back_long",
        "hair_ponytail", "hair_back_ponytail", "hair_braid", "hair_back_braid",
        "hair_braids", "hair_back_braids", "hair_bun", "hair_curly",
    ):
        p[name] = load_orig(lib, name)
    head_m_a = load_head_alpha(lib, "head")
    head_f_a = load_head_alpha(lib, "head_f")

    sleek_crown = _bun_crown_only(p["hair_bun"])
    knot = _bun_knot_only(p["hair_bun"])

    composed = {}
    composed["hair_scalp"] = _scalp_underlay(p["hair_cropped"], sleek_crown, p["hair_long"], head_m_a)
    composed["hair_scalp_f"] = _scalp_underlay(p["hair_cropped"], sleek_crown, p["hair_long"], head_f_a)

    # 1. Shoulder bob: hair_long cut at chin/jaw with feathered strand tips + hair_back_long cut at shoulder.
    bob_cut_f = -16.2 + 1.8 * np.sin(X_GRID * 0.72) + 0.9 * np.cos(X_GRID * 1.5)
    t_bob = np.clip((Y_GRID + 36.0) / 22.0, 0.0, 1.0)
    bob_f_warped = sample_bilinear(p["hair_long"], X_GRID - 1.5 * (t_bob ** 2), Y_GRID)
    composed["hair_bob"] = apply_mask_with_ink(bob_f_warped, bob_cut_f - Y_GRID, feather=0.35, ink_width=0.55)

    bob_cut_b = (-3.0 + 1.8 * np.sin(X_GRID * 0.52 + 0.5) + 0.9 * np.sin(X_GRID * 1.3 + 0.2)
                 - 0.025 * ((X_GRID + 11.0) ** 2))
    bob_b_full = xform(p["hair_back_long"], dx=1.0, dy=1.0, sx=1.03, sy=1.0, pivot=(-10.0, -45.0))
    bob_b_cut = apply_mask_with_ink(bob_b_full, bob_cut_b - Y_GRID, feather=0.35, ink_width=0.55)
    composed["hair_back_bob"] = _round_back_top(bob_b_cut, x_crown=-11.5, y_top=-45.0, curve=0.095)

    # 2. Low bun: sleek hair_bun crown (high knot removed) + braided knot tucked snugly at the nape.
    low_knot = xform(knot, dx=-0.6, dy=24.2, sx=0.95, sy=0.90, deg=-16.0, pivot=(-15.2, -52.8))
    composed["hair_low_bun"] = over(low_knot, sleek_crown)

    # 3. Topknot: cropped sides with a clean, crisp braided knot perched proudly on the crown (no floating tail).
    top_knot = xform(knot, dx=5.2, dy=-5.8, sx=1.04, sy=1.02, deg=34.0, pivot=(-15.2, -52.8))
    composed["hair_topknot"] = over(top_knot, p["hair_cropped"])

    # 4. Half-up: painted hair_bun front (braided top-knot) + flowing painted hair_back_long rounded smoothly at top.
    composed["hair_half_up"] = p["hair_bun"].copy()
    half_back = xform(p["hair_back_long"], dx=0.5, dy=2.5, sx=0.95, sy=0.94, pivot=(-12.0, -45.0))
    composed["hair_back_half_up"] = _round_back_top(half_back, x_crown=-11.5, y_top=-45.5, curve=0.09)

    # 5. Crown braid: hair_braid front with its hanging lower braid tail cleanly removed (no back braid).
    cb_line = np.where(X_GRID < -8.0, -24.5 - 0.15 * (X_GRID + 8.0), -18.0)
    cb_front = apply_mask_with_ink(p["hair_braid"], cb_line - Y_GRID, feather=0.35, ink_width=0.6)
    nape_fill = soft_mask(sleek_crown, Y_GRID + 42.0, feather=3.0)
    nape_fill = soft_mask(nape_fill, -4.0 - X_GRID, feather=2.5)
    composed["hair_crown_braid"] = over(nape_fill, cb_front)

    # 6. Warrior braids: painted hair_braids front + fuller, longer layered warrior back rounded smoothly at top.
    composed["hair_warrior_braids"] = p["hair_braids"].copy()
    wb_mane = xform(p["hair_back_long"], dx=0.5, dy=4.5, sx=0.90, sy=1.06, pivot=(-12.0, -45.0))
    wb_mane = _round_back_top(wb_mane, x_crown=-11.0, y_top=-44.0, curve=0.105)
    wb_long_braid = xform(p["hair_back_braid"], dx=-1.2, dy=4.0, sx=1.04, sy=1.06, pivot=(-20.0, -35.0))
    wb_twin = xform(p["hair_back_braids"], dx=2.0, dy=5.0, sx=1.04, sy=1.18, pivot=(-16.0, -30.0))
    composed["hair_back_warrior_braids"] = over(over(wb_mane, wb_twin), wb_long_braid)

    # 7. Loose waves: painted hair_long front with a soft wave + fuller, longer rippling wavy back rounded at top.
    waves_f = wave_warp(p["hair_long"], y_start=-36.0, amp=1.35, freq=0.18, phase=0.4, widen_bottom=0.06)
    composed["hair_waves"] = waves_f
    wb_a = wave_warp(xform(p["hair_back_long"], dx=-1.0, dy=3.0, sx=1.10, sy=1.08, pivot=(-12.0, -45.0)),
                     y_start=-34.0, amp=2.6, freq=0.13, phase=0.2, widen_bottom=0.14)
    wb_b = wave_warp(xform(p["hair_back_long"], dx=2.0, dy=5.0, sx=1.05, sy=1.06, pivot=(-12.0, -45.0), flip_x=True),
                     y_start=-36.0, amp=2.3, freq=0.13, phase=2.4, widen_bottom=0.10)
    wb_b = soft_mask(wb_b, Y_GRID + 44.0, feather=4.0)
    composed["hair_back_waves"] = _round_back_top(over(wb_b, wb_a), x_crown=-11.5, y_top=-45.0, curve=0.095)

    # 8. Long curls: painted hair_curly front + lush cascading curly back mane built from curly ringlet clusters.
    composed["hair_long_curls"] = p["hair_curly"].copy()
    curl_cluster = soft_mask(p["hair_curly"], 10.0 - X_GRID, feather=4.0)
    c1 = xform(curl_cluster, dx=-5.5, dy=13.5, sx=0.96, sy=1.00, deg=-10.0, pivot=(-4.0, -42.0))
    c2 = xform(curl_cluster, dx=-8.0, dy=28.5, sx=0.92, sy=1.00, deg=14.0, pivot=(-4.0, -42.0), flip_x=True)
    c3 = xform(curl_cluster, dx=-6.8, dy=43.0, sx=0.84, sy=0.94, deg=-8.0, pivot=(-4.0, -42.0))
    c4 = xform(curl_cluster, dx=-4.5, dy=54.5, sx=0.68, sy=0.80, deg=12.0, pivot=(-4.0, -42.0), flip_x=True)
    curls_back = over(over(over(c4, c3), c2), c1)
    curls_back = apply_mask_with_ink(curls_back, 4.5 - X_GRID, feather=0.8, ink_width=0.45)
    composed["hair_back_long_curls"] = _round_back_top(curls_back, x_crown=-11.5, y_top=-45.5, curve=0.09)

    # 9. Swept back: smooth bun-less crown + natural tapered nape tips from hair_long (shifted up, no cut edge).
    # Keep hair_long's original pointed bottom tips behind the ear/nape and blend its upper seam smoothly under sleek_crown.
    nape_tips = soft_mask(p["hair_long"], Y_GRID + 31.0, feather=4.5)
    nape_tips = soft_mask(nape_tips, -3.5 - X_GRID, feather=3.5)
    nape_tips = xform(nape_tips, dx=-0.2, dy=-4.2, sx=0.96, sy=0.92, pivot=(-12.0, -18.0))
    composed["hair_swept_back"] = over(nape_tips, sleek_crown)
    # Use hair_back_long's own tapered tips scaled shorter so the back collar edge has natural pointed locks, not a flat cut.
    sb_back = xform(p["hair_back_long"], dx=3.0, dy=5.0, sx=0.78, sy=0.56, pivot=(-12.0, -45.0))
    composed["hair_back_swept_back"] = _round_back_top(sb_back, x_crown=-11.0, y_top=-43.0, curve=0.11)

    # 10. Tousled: painted hair_short layered with fuller windswept tufts at crown, brow and nape.
    tuft_top = soft_mask(p["hair_short"], -42.0 - Y_GRID, feather=3.5)
    tuft_nape = soft_mask(p["hair_short"], -6.0 - X_GRID, feather=3.0)
    tuft_nape = soft_mask(tuft_nape, Y_GRID + 42.0, feather=3.0)
    t_crown = xform(tuft_top, dx=-2.6, dy=-3.0, sx=1.08, sy=1.10, deg=-10.0, pivot=(2.0, -50.0))
    t_brow = xform(tuft_top, dx=1.8, dy=2.0, sx=1.06, sy=1.04, deg=12.0, pivot=(12.0, -50.0))
    t_back = xform(tuft_nape, dx=-3.2, dy=2.8, sx=1.12, sy=1.15, deg=14.0, pivot=(-13.0, -32.0))
    composed["hair_tousled"] = over(over(over(t_back, t_crown), p["hair_short"]), t_brow)

    # Flat sleek crown for under-helmet use (slightly lowered crown so nothing pokes above shallow hats or helms).
    composed["hair_flat_sleek"] = xform(sleek_crown, dx=0.0, dy=2.5, sx=0.98, sy=0.93, pivot=(2.0, -35.0))

    # Tonsure (0.56, the Abbey's monks): the short cut shaved above a level line just over the ear, leaving the ring of
    # hair round the back and sides and a thin fringe at the brow; the shaved edge gets an inked contour.
    composed["hair_tonsure"] = apply_mask_with_ink(p["hair_short"], Y_GRID + 47.0 + 0.22 * X_GRID, feather=0.6,
                                                   ink_width=0.9)

    # Remove any previous composed entries before writing fresh ones (keeps drops clean).
    for k in list(lib["parts"].keys()):
        if lib["parts"][k].get("sheet") == "composed":
            del lib["parts"][k]

    for name, arr in sorted(composed.items()):
        lib["parts"][name] = save_composed(arr, name)

    with open(LIB_JSON, "w", encoding="utf-8") as fh:
        json.dump(lib, fh, indent=1, sort_keys=True)
        fh.write("\n")
    print("wrote %d composed painted hair parts into %s" % (len(composed), os.path.relpath(LIB_JSON)))


if __name__ == "__main__":
    build_all()
