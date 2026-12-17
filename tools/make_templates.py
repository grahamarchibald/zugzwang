#!/usr/bin/env python3
"""Template sheets for painting figure parts with an image model (see docs/ART.md, "Painted parts"):

    python3 tools/make_templates.py

For each sheet in SHEETS it writes art/painted/templates/<sheet>.png and <sheet>.json.

- **The PNG** is a flat pure-green page. Each part is a grey silhouette at its real size, taken from the drawn SVG
  part, so every piece on every sheet shares one scale.
- **Labels and guides are dark green.** The guides are the outline of the head under hair, beards and helms. Both
  key out with the background, so it does no harm if the painter copies them.
- **The JSON** gives each part's silhouette box, its joint (pivot) and a seed point inside it, all in template
  pixels, plus the scale (pixels per art unit). tools/cut_parts.py uses it to cut the painted sheet: it finds each
  painted piece from its seed, fits it to the silhouette's box, and keeps the rig's own joint positions.

Needs Pillow, numpy and cairosvg.
"""
import io
import json
import os

import cairosvg
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
FIGURES = os.path.join(ROOT, "assets", "art", "figures.json")
OUT = os.path.join(ROOT, "art", "painted", "templates")
FONT = os.path.join(ROOT, "assets", "fonts", "Alegreya.ttf")

W, H = 1200, 1800
MARGIN, GAP, LABEL = 60, 56, 34
BG = (0, 255, 0)
GUIDE = (0, 122, 0)     # keys out with the background (green minus max(red, blue) > 120)
FILL, EDGE = (168, 168, 168), (88, 88, 88)

# sheet -> (title, parts, guide part drawn as an outline behind each piece or None)
SHEETS = {
    "homespun": ("Homespun clothes (starting outfit)", [
        "torso_homespun", "tabard_homespun", "thigh_homespun", "shin_homespun", "boot_homespun",
        "upper_homespun", "fore_homespun", "hand_homespun"], None),
    "cloak": ("Traveller's cloak (worn over the homespun clothes)", ["cape_cloak", "pauldron_cloak"], None),
    "robe_body": ("Trimmed robe: body and legs", [
        "torso_cloth_t1", "tabard_cloth_t1", "thigh_cloth", "shin_cloth"], None),
    "robe_arms": ("Trimmed robe: arms and shoe", [
        "upper_cloth_t1", "fore_cloth_t1", "hand_cloth_t1", "pauldron_cloth_t1", "boot_cloth"], None),
    "leather_body": ("Studded leather: body and legs", [
        "torso_leather_t1", "tabard_leather_t1", "thigh_leather", "shin_leather_t1"], None),
    "leather_arms": ("Studded leather: arms and boot", [
        "upper_leather_t1", "fore_leather_t1", "hand_leather_t1", "pauldron_leather_t1", "boot_leather"], None),
    "plate_body": ("Surcoat over mail and plate: body and legs", [
        "torso_plate_t1", "tabard_plate_t1", "thigh_plate_t1", "shin_plate_t1"], None),
    "plate_arms": ("Surcoat over mail and plate: arms and foot", [
        "upper_plate_t1", "fore_plate_t1", "hand_plate_t1", "pauldron_plate_t1", "boot_plate_t1"], None),
    "heads": ("Heads and beards", [
        "head", "head_f", "beard_stubble", "beard_short", "beard_full", "beard_moustache"], "head"),
    "hair_a": ("Hair (1 of 2)", [
        "hair_short", "hair_cropped", "hair_curly", "hair_bun", "hair_long", "hair_back_long"], "head"),
    "hair_b": ("Hair (2 of 2)", [
        "hair_ponytail", "hair_back_ponytail", "hair_braid", "hair_back_braid", "hair_braids", "hair_back_braids"],
        "head"),
    "headgear": ("Helmets and hoods", ["gear_helm_t1", "gear_crown_helm", "gear_hood", "gear_hat"], "head"),
}

# A painted piece that also stands in for other drawn parts (the cloak outfit wears the homespun clothes under it).
ALSO = {"%s_homespun" % r: ["%s_cloak" % r] for r in ("torso", "tabard", "thigh", "shin", "boot", "upper", "fore", "hand")}

LABELS = {
    "torso": "chest and back", "tabard": "skirt / coat tail", "thigh": "thigh", "shin": "lower leg", "boot": "boot",
    "upper": "upper arm", "fore": "forearm", "hand": "hand / glove", "pauldron": "shoulder", "cape": "cloak, hanging behind",
    "head": "head (masculine)", "head_f": "head (feminine)", "beard": "beard", "hair": "hair", "hair_back": "hair, back",
    "gear": "headgear",
}


def label_for(name):
    base = name.split("_t")[0] if "_t1" in name or "_t2" in name else name
    if base in LABELS:
        return LABELS[base]
    bits = base.split("_")
    if bits[0] == "hair" and bits[1] == "back":
        return "hair, back: " + bits[2]
    if bits[0] in ("hair", "beard", "gear"):
        return {"hair": "hair: ", "beard": "beard: ", "gear": "headgear: "}[bits[0]] + " ".join(bits[1:]).replace("helm", "helm")
    return LABELS.get(bits[0], base)


def alpha_of(part, k):
    """The part's coverage (float 0..1) rendered at k px per unit, and its origin in units."""
    w, h = part["size"]
    png = cairosvg.svg2png(bytestring=part["svg"].encode(), output_width=round(w * k), output_height=round(h * k))
    a = np.asarray(Image.open(io.BytesIO(png)).convert("RGBA"))[..., 3].astype(np.float32) / 255.0
    return a, part["origin"]


def extent(n, guide):
    """The part's box in units around its joint, grown to hold the guide outline: [x0, y0, x1, y1]."""
    (ox, oy), (w, h) = PARTS[n]["origin"], PARTS[n]["size"]
    box = [ox, oy, ox + w, oy + h]
    if guide:
        (gx, gy), (gw, gh) = PARTS["humanoid/" + guide]["origin"], PARTS["humanoid/" + guide]["size"]
        box = [min(box[0], gx), min(box[1], gy), max(box[2], gx + gw), max(box[3], gy + gh)]
    return box


def layout(parts, k, guide=None):
    """Shelf-pack the parts at scale k. Returns [(name, x, y)] for each silhouette's top-left, or None if they don't fit."""
    items = sorted(parts, key=lambda n: -(extent(n, guide)[3] - extent(n, guide)[1]))
    x, y, shelf, out = MARGIN, MARGIN + 50, 0, []
    for n in items:
        e = extent(n, guide)
        w, h = (e[2] - e[0]) * k, (e[3] - e[1]) * k + LABEL
        w = max(w, 150)
        if x + w > W - MARGIN:
            x, y, shelf = MARGIN, y + shelf + GAP, 0
        if x + w > W - MARGIN or y + h > H - MARGIN:
            return None
        o = PARTS[n]["origin"]
        out.append((n, x + (o[0] - e[0]) * k, y + LABEL + (o[1] - e[1]) * k))
        x += w + GAP
        shelf = max(shelf, h)
    return out


def best_scale(parts, guide):
    lo, hi = 2.0, 16.0
    for _ in range(30):
        mid = (lo + hi) / 2
        if layout(parts, mid, guide):
            lo = mid
        else:
            hi = mid
    return round(lo * 0.97, 2)


def make(sheet, title, parts, guide):
    k = best_scale(parts, guide)
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    big, small = ImageFont.truetype(FONT, 34), ImageFont.truetype(FONT, 22)
    d.text((MARGIN, 24), title, fill=GUIDE, font=big)
    spec = {"size": [W, H], "scale": k, "parts": {}}
    for n, x, y in layout(parts, k, guide):
        p = PARTS[n]
        a, (ox, oy) = alpha_of(p, k)
        pivot = (x - ox * k, y - oy * k)    # the joint, at the SVG's (0, 0)
        if guide:
            g, (gx, gy) = alpha_of(PARTS["humanoid/" + guide], k)
            ring = (np.asarray(Image.fromarray((g > 0.5).astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(3))) > 0) \
                & ~(np.asarray(Image.fromarray((g > 0.5).astype(np.uint8) * 255).filter(ImageFilter.MinFilter(3))) > 0)
            ring_img = Image.fromarray((ring * 255).astype(np.uint8))
            img.paste(GUIDE, (round(pivot[0] + gx * k), round(pivot[1] + gy * k)), ring_img)
        solid = a > 0.5
        mask = Image.fromarray((solid * 255).astype(np.uint8))
        inner = np.asarray(mask.filter(ImageFilter.MinFilter(5))) > 0
        img.paste(EDGE, (round(x), round(y)), mask)
        img.paste(FILL, (round(x), round(y)), Image.fromarray((inner * 255).astype(np.uint8)))
        e = extent(n, guide)
        d.text((x + (e[0] - p["origin"][0]) * k, y + (e[1] - p["origin"][1]) * k - LABEL + 2), label_for(n.split("/")[1]), fill=GUIDE, font=small)
        ys, xs = np.nonzero(inner)
        cy, cx = ys.mean(), xs.mean()
        i = int(np.argmin((ys - cy) ** 2 + (xs - cx) ** 2))
        x0, y0 = round(x) + int(np.nonzero(solid.any(0))[0][0]), round(y) + int(np.nonzero(solid.any(1))[0][0])
        x1, y1 = round(x) + int(np.nonzero(solid.any(0))[0][-1]) + 1, round(y) + int(np.nonzero(solid.any(1))[0][-1]) + 1
        spec["parts"][n.split("/")[1]] = {
            "tbox": [x0, y0, x1, y1],
            "pivot": [round(pivot[0], 1), round(pivot[1], 1)],
            "seed": [round(x) + int(xs[i]), round(y) + int(ys[i])],
        }
        if n.split("/")[1] in ALSO:
            spec["parts"][n.split("/")[1]]["also"] = ALSO[n.split("/")[1]]
    os.makedirs(OUT, exist_ok=True)
    img.save(os.path.join(OUT, sheet + ".png"), optimize=True)
    with open(os.path.join(OUT, sheet + ".json"), "w") as f:
        json.dump(spec, f, indent=1)
    print("%-13s %d parts at %.2f px/unit" % (sheet, len(parts), k))


PARTS = json.load(open(FIGURES))["parts"]

if __name__ == "__main__":
    for name, (title, parts, guide) in SHEETS.items():
        full = ["humanoid/" + p for p in parts]
        missing = [p for p in full if p not in PARTS]
        if missing:
            raise SystemExit("%s: no drawn part %s" % (name, missing))
        make(name, title, full, guide)
