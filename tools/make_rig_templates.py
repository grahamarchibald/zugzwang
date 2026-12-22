#!/usr/bin/env python3
"""Template sheets for the 0.47 skinned character rig (see docs/art/CHARACTER_RIG.md):
    python3 tools/make_rig_templates.py
Writes art/rig/templates/<sheet>.png and <sheet>.json for the masculine and feminine master bodies (base_m, base_f)
and the weapon sheet (weapons).
- **The PNG** is a flat pure-green page. Each body layer (back arm, back leg, body, front leg, front arm) is a grey
  silhouette at the canon proportions (6.5 heads tall), laid out side by side so a painter keeps them apart.
- **Dark-green guides** (they key out with the background): a head-height ruler, the bone line of every layer, a
  circle at each joint, and a dashed line past each joint showing how far the paint must run on ("overlap").
- **The JSON** gives every layer's box and every bone's start and end in template pixels, plus pixels per head, so
  the 0.47 cutter can build the Skeleton2D and the mesh weights without guessing.
Needs Pillow.
"""
import json
import math
import os

from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
OUT = os.path.join(ROOT, "art", "rig", "templates")
FONT = os.path.join(ROOT, "assets", "fonts", "Alegreya.ttf")
BG = (0, 255, 0)
GUIDE = (0, 122, 0)
FILL, EDGE = (168, 168, 168), (88, 88, 88)
HEAD = 150                 # pixels per head; the figure is 6.5 heads tall
OVERLAP = 0.18             # paint runs on past each joint by this many heads

# Canon proportions in heads, side view facing right. Builds differ in widths (and the feminine build is 0.25 head
# shorter in the legs). Lengths: bone start -> end.
BUILDS = {
    "m": {"title": "Masculine master body", "shoulder_w": 0.62, "chest_w": 1.05, "waist_w": 0.85, "hip_w": 0.95,
          "upper_arm": (1.40, 0.36), "fore_arm": (1.20, 0.30), "hand": (0.62, 0.30),
          "thigh": (1.65, 0.50), "shin": (1.55, 0.36), "foot": (0.95, 0.30), "neck": 0.32, "torso": 2.05},
    "f": {"title": "Feminine master body", "shoulder_w": 0.52, "chest_w": 0.92, "waist_w": 0.68, "hip_w": 1.0,
          "upper_arm": (1.32, 0.30), "fore_arm": (1.12, 0.25), "hand": (0.56, 0.26),
          "thigh": (1.55, 0.48), "shin": (1.48, 0.32), "foot": (0.88, 0.27), "neck": 0.30, "torso": 1.98},
}


def font(size):
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default()


def capsule(d, a, b, w, fill=FILL, edge=EDGE):
    """A limb segment: a stroke of width w with round ends from a to b."""
    d.line([a, b], fill=edge, width=int(w + 4))
    for p in (a, b):
        d.ellipse([p[0] - w / 2 - 2, p[1] - w / 2 - 2, p[0] + w / 2 + 2, p[1] + w / 2 + 2], fill=edge)
    d.line([a, b], fill=fill, width=int(w))
    for p in (a, b):
        d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=fill)


def chain(origin, segs, angles):
    """Bone points from origin along segments [(length_heads, width_heads)] at absolute angles (degrees, 0 = down)."""
    pts = [origin]
    for (length, _), ang in zip(segs, angles):
        x, y = pts[-1]
        r = math.radians(ang)
        pts.append((x - math.sin(r) * length * HEAD, y + math.cos(r) * length * HEAD))
    return pts


def guides(d, name, pts, widths, bones):
    for i in range(len(pts) - 1):
        d.line([pts[i], pts[i + 1]], fill=GUIDE, width=3)
    for i, p in enumerate(pts):
        r = 0.5 * widths[min(i, len(widths) - 1)] * HEAD
        d.ellipse([p[0] - r, p[1] - r, p[0] + r, p[1] + r], outline=GUIDE, width=3)
    for i in range(1, len(pts) - 1):   # overlap: the child's paint runs back past the joint
        a, b = pts[i], pts[i - 1]
        L = math.dist(a, b) or 1.0
        q = (a[0] + (b[0] - a[0]) / L * OVERLAP * HEAD, a[1] + (b[1] - a[1]) / L * OVERLAP * HEAD)
        d.line([q[0] - 30, q[1], q[0] + 30, q[1]], fill=GUIDE, width=2)
    return [{"bone": bones[i], "from": [round(pts[i][0]), round(pts[i][1])], "to": [round(pts[i + 1][0]), round(pts[i + 1][1])]}
            for i in range(len(pts) - 1)]


def body_sheet(build):
    B = BUILDS[build]
    W, H = 2400, 1500
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((40, 20), "%s - %s (6.5 heads tall, facing right)" % ("Zugzwang", B["title"]), fill=GUIDE, font=font(44))
    sole = H - 120
    top = sole - 6.5 * HEAD
    for i in range(8):   # head ruler
        y = top + i * HEAD
        d.line([(20, y), (60, y)], fill=GUIDE, width=3)
        d.text((66, y - 18), "%d" % i if i <= 6 else "", fill=GUIDE, font=font(30))
    meta = {"build": build, "px_per_head": HEAD, "overlap_heads": OVERLAP, "layers": {}}
    leg_short = 0.0 if build == "m" else 0.12
    hip_y = sole - (B["thigh"][0] + B["shin"][0] + 0.25 - leg_short) * HEAD
    shoulder_y = hip_y - B["torso"] * HEAD * 0.86
    layers = [("back_arm", 260), ("back_leg", 620), ("body", 1060), ("front_leg", 1560), ("front_arm", 2000)]
    for name, cx in layers:
        x0 = cx - 200
        d.text((x0, 90), name.replace("_", " "), fill=GUIDE, font=font(36))
        if name.endswith("arm"):
            segs = [B["upper_arm"], B["fore_arm"], B["hand"]]
            pts = chain((cx, shoulder_y), segs, [4, -6, -4])
            for i, (length, w) in enumerate(segs):
                capsule(d, pts[i], pts[i + 1], w * HEAD)
            bones = guides(d, name, pts, [s[1] for s in segs], ["upper_arm", "fore_arm", "hand"])
            d.text((pts[-1][0] + 34, pts[-1][1] - 40), "grip", fill=GUIDE, font=font(28))
        elif name.endswith("leg"):
            segs = [B["thigh"], (B["shin"][0] - leg_short, B["shin"][1])]
            pts = chain((cx, hip_y), segs, [-4, 3])
            for i, (length, w) in enumerate(segs):
                capsule(d, pts[i], pts[i + 1], w * HEAD)
            ankle = pts[-1]
            toe = (ankle[0] + B["foot"][0] * HEAD * 0.8, sole - B["foot"][1] * HEAD * 0.4)
            capsule(d, ankle, toe, B["foot"][1] * HEAD)
            bones = guides(d, name, pts + [toe], [s[1] for s in segs] + [B["foot"][1]], ["thigh", "shin", "foot"])
        else:
            neck_y = shoulder_y - 0.12 * HEAD
            head_c = (cx + 0.08 * HEAD, neck_y - B["neck"] * HEAD - 0.5 * HEAD)
            # torso: a tapered shape from shoulders to hips
            poly = [(cx - B["shoulder_w"] * HEAD * 0.75, shoulder_y), (cx + B["chest_w"] * HEAD * 0.5, shoulder_y + 0.1 * HEAD),
                    (cx + B["chest_w"] * HEAD * 0.52, shoulder_y + 0.9 * HEAD), (cx + B["waist_w"] * HEAD * 0.45, hip_y - 0.55 * HEAD),
                    (cx + B["hip_w"] * HEAD * 0.5, hip_y + 0.2 * HEAD), (cx - B["hip_w"] * HEAD * 0.5, hip_y + 0.25 * HEAD),
                    (cx - B["waist_w"] * HEAD * 0.48, hip_y - 0.55 * HEAD), (cx - B["chest_w"] * HEAD * 0.5, shoulder_y + 0.8 * HEAD)]
            d.polygon(poly, fill=FILL, outline=EDGE)
            capsule(d, (cx + 0.05 * HEAD, neck_y + 0.15 * HEAD), (cx + 0.08 * HEAD, neck_y - B["neck"] * HEAD), 0.34 * HEAD)
            d.ellipse([head_c[0] - 0.42 * HEAD, head_c[1] - 0.52 * HEAD, head_c[0] + 0.42 * HEAD, head_c[1] + 0.5 * HEAD], fill=FILL, outline=EDGE, width=3)
            d.text((head_c[0] - 40, head_c[1] - 0.95 * HEAD), "bald head", fill=GUIDE, font=font(26))
            for (label, y) in [("shoulder", shoulder_y), ("hip", hip_y)]:
                d.ellipse([cx - 12, y - 12, cx + 12, y + 12], outline=GUIDE, width=3)
                d.text((cx + 20, y - 16), label + " socket", fill=GUIDE, font=font(24))
            bones = [{"bone": "spine", "from": [cx, round(hip_y)], "to": [cx, round(shoulder_y)]},
                     {"bone": "neck", "from": [cx, round(neck_y)], "to": [round(head_c[0]), round(head_c[1] + 0.5 * HEAD)]},
                     {"bone": "head", "from": [round(head_c[0]), round(head_c[1] + 0.5 * HEAD)], "to": [round(head_c[0]), round(head_c[1] - 0.5 * HEAD)]}]
        meta["layers"][name] = {"center_x": cx, "bones": bones}
    meta["sockets"] = {"shoulder_y": round(shoulder_y), "hip_y": round(hip_y), "sole_y": round(sole)}
    return img, meta


def weapon_sheet():
    W, H = 2400, 1200
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((40, 20), "Zugzwang - weapons at canon scale (heads: 150 px). The grip circle is where the fist closes.",
           fill=GUIDE, font=font(40))
    weapons = [("sword", 3.4, 0.22, 0.55), ("mace", 2.6, 0.5, 0.45), ("axe", 2.8, 0.7, 0.45), ("club", 2.4, 0.36, 0.4),
               ("staff", 6.0, 0.18, 2.4), ("wand", 1.3, 0.12, 0.3), ("bow", 4.6, 0.2, 2.3), ("crossbow", 2.6, 1.6, 1.0),
               ("round shield", 2.0, 2.0, 1.0), ("kite shield", 2.9, 1.8, 1.2)]
    meta = {"px_per_head": HEAD, "weapons": {}}
    x = 120
    for name, length, width, grip in weapons:
        top = H - 120 - length * HEAD
        bx = [x, top, x + max(width * HEAD, 40), H - 120]
        d.rectangle(bx, fill=FILL, outline=EDGE, width=3)
        gy = H - 120 - grip * HEAD if "shield" not in name else top + length * HEAD * 0.5
        gx = (bx[0] + bx[2]) / 2
        d.ellipse([gx - 26, gy - 26, gx + 26, gy + 26], outline=GUIDE, width=4)
        d.text((x, top - 44), name, fill=GUIDE, font=font(30))
        meta["weapons"][name.replace(" ", "_")] = {"box": [round(v) for v in bx], "grip": [round(gx), round(gy)],
                                                   "length_heads": length}
        x = bx[2] + 90
    return img, meta


def main():
    os.makedirs(OUT, exist_ok=True)
    for build in BUILDS:
        img, meta = body_sheet(build)
        img.save(os.path.join(OUT, "base_%s.png" % build))
        with open(os.path.join(OUT, "base_%s.json" % build), "w") as f:
            json.dump(meta, f, indent=1)
    img, meta = weapon_sheet()
    img.save(os.path.join(OUT, "weapons.png"))
    with open(os.path.join(OUT, "weapons.json"), "w") as f:
        json.dump(meta, f, indent=1)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
