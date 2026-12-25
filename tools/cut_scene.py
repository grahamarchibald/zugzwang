#!/usr/bin/env python3
"""Cuts Gemini scene paintings into the game (0.54; prompts in docs/art/GEMINI_OVERHAUL.md).

    python3 tools/cut_scene.py                 # every painting in art/gemini/scenes/
    python3 tools/cut_scene.py tf_orchard ruins
    python3 tools/cut_scene.py --selftest

A painting `art/gemini/scenes/<id>.png` (or .jpg) — an exploration screen id from data/maps.json, or a battle scene
(meadow, town, forest, cave, fields, ruins, crypt) — is scaled to cover the game's 1280 x 900 canvas and placed so
the ground where figures stand meets the canvas's stand line (screens 700, battles 635). It lands in
`assets/art/painted_scenes/<id>.jpg`, which Scenery and the world then draw instead of the vector painting.

Where the stand line is in the painting is guessed (the asked-for 78% of the height for screens, 70% for battles);
`art/gemini/scenes.json` can say better, per painting:
    {"tf_orchard": {"stand": 0.8, "x": 0.5, "warmth": 0.0}}
stand: fraction of the painting's height where feet go; x: which part of a too-wide painting to keep (0 left .. 1
right); warmth: -1..1 shifts the colour toward blue or gold to sit with the neighbouring screens; crop: [left, top, right,
bottom] pixels, for a frame the trimmer misses; pad: true scales a too-wide painting to the canvas width and runs its
top and bottom edges on, so nothing at its sides is lost. Then run Godot's
--import so the new pictures load.
"""
import json
import os
import sys

from PIL import Image, ImageEnhance

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "art", "gemini", "scenes")
OUT = os.path.join(ROOT, "assets", "art", "painted_scenes")
W, H = 1280, 900
BATTLES = ("meadow", "town", "forest", "cave", "fields", "ruins", "crypt", "menu",
           "bridge", "cellar", "kilns", "ashslope", "mirrorhall")   # Chapter 2 (docs/art/GEMINI_CHAPTER2.md)


def stand_line(scene):
    """Where the game puts the feet on the canvas, for a battle scene or an exploration screen."""
    key = "backdrops.json" if scene in BATTLES else "scenes.json"
    with open(os.path.join(ROOT, "assets", "art", key)) as f:
        return float(json.load(f)["stand"])


def fit(img, stand_src, stand_dst, x=0.5):
    """Scales `img` to cover W x H with the painting's stand line (fraction of its height) on canvas y `stand_dst`."""
    k = max(W / img.width, H / img.height)
    # Scale up further if lining up the stand line would leave the top or bottom uncovered.
    need_above = stand_dst / max(stand_src, 1e-3)
    need_below = (H - stand_dst) / max(1.0 - stand_src, 1e-3)
    k = max(k, need_above / img.height, need_below / img.height)
    big = img.resize((max(W, round(img.width * k)), max(H, round(img.height * k))), Image.LANCZOS)
    oy = round(stand_src * big.height - stand_dst)
    oy = min(max(oy, 0), big.height - H)
    ox = round((big.width - W) * min(max(x, 0.0), 1.0))
    return big.crop((ox, oy, ox + W, oy + H))


def pad_fit(img, stand_src, stand_dst, seam=48):
    """For a painting too wide to cover the canvas without losing its edges: scales it to the canvas width, puts its
    stand line on `stand_dst`, and fills what is left above and below by stretching the painting's own top and bottom
    rows, blurred (the ceiling also darkened toward the top), faded into the painting over `seam` pixels."""
    import numpy as np
    from PIL import ImageFilter
    k = W / img.width
    big = img.resize((W, round(img.height * k)), Image.LANCZOS)
    top = round(stand_dst - stand_src * big.height)
    band = max(8, big.height // 10)
    canvas = np.zeros((H, W, 3), np.float32)
    if top > 0:
        strip = big.crop((0, 0, W, band)).resize((W, top + seam), Image.BICUBIC).filter(ImageFilter.GaussianBlur(10))
        a = np.asarray(strip, np.float32)
        shade = np.linspace(0.35, 0.75, top + seam)[:, None, None]
        canvas[:top + seam] = a * shade
    below = H - (top + big.height)
    if below > 0:
        strip = big.crop((0, big.height - band, W, big.height)).resize((W, below + seam), Image.BICUBIC)
        a = np.asarray(strip.filter(ImageFilter.GaussianBlur(4)), np.float32) * 0.92
        canvas[top + big.height - seam:] = a[:H - (top + big.height - seam)]
    p = np.asarray(big, np.float32)
    alpha = np.ones((big.height, 1, 1), np.float32)
    if top > 0:
        alpha[:seam, 0, 0] = np.linspace(0, 1, seam)
    if below > 0:
        alpha[-seam:, 0, 0] = np.linspace(1, 0, seam)
    y0, y1 = max(top, 0), min(top + big.height, H)
    canvas[y0:y1] = p[y0 - top:y1 - top] * alpha[y0 - top:y1 - top] + canvas[y0:y1] * (1 - alpha[y0 - top:y1 - top])
    return Image.fromarray(np.clip(canvas, 0, 255).astype(np.uint8))


def trim_bars(img):
    """Crops the flat bands Gemini sometimes leaves above and below (or beside) a painting: a letterbox has bands of
    the same even colour at both ends, each ending in a sharp edge where the painting starts. A flat sky or plain
    ground has neither the matching colour nor the edge."""
    import numpy as np
    rgb = np.asarray(img).astype(np.float32)

    def band(lines):
        """Lines in the flat band at the start of `lines` (0 if none), and its colour."""
        grey = lines.mean(axis=2)
        sd = grey.std(axis=1)
        col = lines.mean(axis=1)
        ref = np.median(col[:8], axis=0)
        n = 0
        while n < len(lines) // 3 and sd[n] < 4.5 and np.abs(col[n] - ref).max() < 6.0:
            n += 1
        if n < 20 or n >= len(lines) // 3:   # too thin, or no edge where it ends
            return 0, ref
        return n, ref

    def pair(lines):
        a, ca = band(lines)
        b, cb = band(lines[::-1])
        return (a, b) if a and b and np.abs(ca - cb).max() < 12 else (0, 0)
    top, bot = pair(rgb)
    left, right = pair(rgb.transpose(1, 0, 2))
    if not (top or bot or left or right):
        return img
    return img.crop((left, top, img.width - right, img.height - bot))


def warm(img, amount):
    if not amount:
        return img
    r, g, b = img.split()
    r = r.point(lambda v: min(255, int(v * (1 + 0.08 * amount))))
    b = b.point(lambda v: min(255, int(v * (1 - 0.08 * amount))))
    return Image.merge("RGB", (r, g, b))


def cut(scene, cfg, src_dir=SRC, out_dir=OUT):
    for ext in (".png", ".jpg", ".jpeg", ".webp"):
        path = os.path.join(src_dir, scene + ext)
        if os.path.exists(path):
            break
    else:
        raise SystemExit("no painting for %s in %s" % (scene, src_dir))
    c = cfg.get(scene, {})
    img = Image.open(path).convert("RGB")
    if c.get("crop"):   # [left, top, right, bottom] in the painting's pixels: a frame the trimmer misses
        img = img.crop(tuple(int(v) for v in c["crop"]))
    else:
        img = trim_bars(img)
    guess = 0.70 if scene in BATTLES else 0.78
    if c.get("pad"):
        out = pad_fit(img, float(c.get("stand", guess)), stand_line(scene))
    else:
        out = fit(img, float(c.get("stand", guess)), stand_line(scene), float(c.get("x", 0.5)))
    out = warm(out, float(c.get("warmth", 0.0)))
    if c.get("contrast"):
        out = ImageEnhance.Contrast(out).enhance(float(c["contrast"]))
    os.makedirs(out_dir, exist_ok=True)
    dst = os.path.join(out_dir, scene + ".jpg")
    out.save(dst, quality=88, optimize=True)
    print("%-14s %4dx%-4d -> %s" % (scene, img.width, img.height, os.path.relpath(dst, ROOT)))
    return out


def selftest():
    """A painting with a red stand line at 80% of its height, 3:2: the red line must land on the canvas stand line."""
    import tempfile
    tmp = tempfile.mkdtemp()
    img = Image.new("RGB", (1536, 1024), (90, 120, 160))
    for y in range(int(1024 * 0.8) - 2, int(1024 * 0.8) + 3):
        for x in range(0, 1536, 3):
            img.putpixel((x, y), (255, 0, 0))
    img.save(os.path.join(tmp, "tf_orchard.png"))
    out = cut("tf_orchard", {"tf_orchard": {"stand": 0.8}}, tmp, tmp)
    import numpy as np
    a = np.asarray(out).astype(float)
    rows = [int(y) for y in np.nonzero((a[:, :, 0] - a[:, :, 2]).mean(axis=1) > 20)[0]]
    want = stand_line("tf_orchard")
    ok = out.size == (W, H) and rows and abs(sum(rows) / len(rows) - want) < 4
    print("selftest: %s (red line at %s, want %d)" % ("OK" if ok else "FAILED", rows[:1] + rows[-1:], want))
    return ok


if __name__ == "__main__":
    if "--selftest" in sys.argv:
        sys.exit(0 if selftest() else 1)
    cfg_path = os.path.join(ROOT, "art", "gemini", "scenes.json")
    cfg = json.load(open(cfg_path)) if os.path.exists(cfg_path) else {}
    names = [a for a in sys.argv[1:] if not a.startswith("-")]
    if not names and os.path.isdir(SRC):
        names = sorted({os.path.splitext(f)[0] for f in os.listdir(SRC) if f.lower().endswith((".png", ".jpg", ".jpeg", ".webp"))})
    if not names:
        print("nothing to cut: put paintings in art/gemini/scenes/<screen id>.png")
    for n in names:
        cut(n, cfg)
