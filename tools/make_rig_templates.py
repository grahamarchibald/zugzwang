#!/usr/bin/env python3
"""Outfit template sheets for the skinned bodies (0.54; docs/art/CHARACTER_RIG.md, docs/art/GEMINI_OVERHAUL.md):
    python3 tools/make_rig_templates.py
Writes art/rig/templates/outfit_m.png, outfit_f.png and outfit.json, and (0.56) outfit_profile_m.png and
outfit_profile_f.png: the same pieces at the same landmarks, but the BODY drawn as a true side view (a slim torso,
chest forward, back behind, the neck at the back of the shoulders) for the "profile" repaint. 0.72.4: a plain grey head stands
on that body, so the painter sees a whole person, and nothing marks the arm's socket: the ring of 0.56 came back painted
as an armhole on nearly every sheet, and the bare neck stump as a second neck.

- **The PNG** is a flat pure-green page with three grey silhouettes at one scale, sized from the figure's own rig
  (assets/art/figures.json): the BODY from the neck to the skirt hem (no head: heads, hair and helmets are separate
  parts), one ARM hanging straight down with a closed fist, one LEG hanging straight down with the foot pointing right.
  The game uses the one arm and leg for both sides and darkens the back ones.
- **Dark-green guides** (they key out with the background): the landmark lines (neck, hip, hem; shoulder, elbow, wrist,
  fist; hip, knee, ankle) and a dashed line where a long robe's hem goes.
- **The JSON** gives the scale and each landmark as a fraction of its piece's height from the top. tools/cut_rig.py
  finds the painted landmarks at the same fractions (art/rig/sheets.json can move them per sheet).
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
W, H = 1200, 1800
K = 6.0                     # template pixels per rig unit

# Rig units (assets/art/figures.json, humanoid): segment lengths and the widths of the painted parts.
BUILDS = {
    "m": {"title": "masculine", "upper": 50, "fore": 46, "hand": 20, "arm_w": (19, 15, 13),
          "thigh": 64, "shin": 60, "ankle_h": 17, "foot": 38, "leg_w": (25, 18, 16),
          "torso": 92, "neck": 12, "skirt": 58, "robe": 118, "chest": 54, "waist": 44, "hips": 50},
    "f": {"title": "feminine", "upper": 48, "fore": 44, "hand": 18, "arm_w": (15, 12, 11),
          "thigh": 62, "shin": 58, "ankle_h": 16, "foot": 34, "leg_w": (23, 15, 14),
          "torso": 89, "neck": 11, "skirt": 56, "robe": 114, "chest": 46, "waist": 34, "hips": 52},
}


def font(size):
    try:
        return ImageFont.truetype(FONT, size)
    except OSError:
        return ImageFont.load_default()


def capsule(d, a, b, w):
    d.line([a, b], fill=EDGE, width=int(w + 4))
    for p in (a, b):
        d.ellipse([p[0] - w / 2 - 2, p[1] - w / 2 - 2, p[0] + w / 2 + 2, p[1] + w / 2 + 2], fill=EDGE)
    d.line([a, b], fill=FILL, width=int(w))
    for p in (a, b):
        d.ellipse([p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2], fill=FILL)


def mark(d, x0, x1, y, label, dashed=False):
    if dashed:
        for x in range(int(x0), int(x1), 18):
            d.line([(x, y), (min(x + 10, x1), y)], fill=GUIDE, width=2)
    else:
        d.line([(x0, y), (x1, y)], fill=GUIDE, width=2)
    d.text((x1 + 8, y - 13), label, fill=GUIDE, font=font(22))


def _profile_body(d, B, cx, neck_y, sh_y, hip_y, hem_y):
    """A man (or woman) seen exactly side-on: the torso is as deep as a real chest (front to back), not as wide as a
    front view's shoulders. The neck rises from the back half of the shoulders and leans a little forward, and carries a
    plain grey head at the game's size (tools/cut_rig.py drops template grey, so it may stay unpainted)."""
    depth = B["chest"] * K * (0.86 if B["title"] == "masculine" else 0.8)
    front, back = cx + depth * 0.52, cx - depth * 0.48
    nk = 13 * K
    d.polygon([(cx - nk * 0.75, neck_y), (cx + nk * 0.45, neck_y + 2 * K), (cx + nk * 0.75, sh_y),
               (cx - nk * 0.95, sh_y)], fill=FILL, outline=EDGE)
    waist = B["waist"] * K * 0.72
    hips = B["hips"] * K * 0.72
    chest_y = sh_y + 16 * K
    poly = [(back + 2 * K, sh_y - 6 * K), (cx - nk * 0.2, sh_y - 8 * K), (front - 6 * K, sh_y - 3 * K),
            (front, chest_y), (cx + waist * 0.52, hip_y - 22 * K), (cx + hips * 0.55, hip_y),
            (cx + hips * 0.62, hem_y), (cx - hips * 0.58, hem_y), (cx - hips * 0.5, hip_y),
            (cx - waist * 0.48, hip_y - 26 * K), (back, chest_y - 6 * K)]
    d.polygon(poly, fill=FILL, outline=EDGE)
    d.polygon([(cx - nk * 0.7, neck_y + 2), (cx + nk * 0.43, neck_y + 2 * K + 2), (cx + nk * 0.7, sh_y),
               (cx - nk * 0.9, sh_y)], fill=FILL)
    hh = 29 * K                 # chin to crown
    hx, chin = cx + 2 * K, neck_y - 1 * K
    pts = [(hx + hh * math.cos(t) * 0.42 - hh * 0.05, chin - hh * 0.6 - hh * math.sin(t) * 0.4)
           for t in [math.radians(k) for k in range(0, 225, 8)]]          # brow, over the crown, to the nape
    pts += [(cx - nk * 0.72, chin - hh * 0.1), (cx - nk * 0.75, neck_y + 3 * K), (cx + nk * 0.45, neck_y + 3 * K),
            (cx + nk * 0.42, chin - hh * 0.06), (hx + hh * 0.3, chin), (hx + hh * 0.36, chin - hh * 0.2),
            (hx + hh * 0.46, chin - hh * 0.32), (hx + hh * 0.36, chin - hh * 0.5)]
    d.polygon(pts, fill=FILL, outline=EDGE)
    d.rectangle([cx - nk * 0.75 + 2, neck_y - 2 * K, cx + nk * 0.42 - 2, neck_y + 4 * K], fill=FILL)
    d.text((front + 10, chest_y - 40), "chest:\nfacing\nright", fill=GUIDE, font=font(22))
    d.text((back - 12 * K, chest_y - 14), "back", fill=GUIDE, font=font(22))


def sheet(build, profile=False):
    B = BUILDS[build]
    img = Image.new("RGB", (W, H), BG)
    d = ImageDraw.Draw(img)
    d.text((40, 24), "Zugzwang outfit sheet (%s build): body, arm, leg, side view facing right" % B["title"],
           fill=GUIDE, font=font(34))
    top = 285 if profile else 210       # room for the grey head
    marks = {}
    # BODY: neck stump, torso to the hip, skirt to mid-thigh.
    cx = 330
    neck_y, hip_y = top, top + (B["neck"] + B["torso"]) * K
    hem_y = hip_y + B["skirt"] * K
    sh_y = neck_y + (B["neck"] + 10) * K
    bx = 40 if profile else cx - 150
    d.text((bx, top - 120), "BODY", fill=GUIDE, font=font(40))
    d.text((bx, top - 72), "leave the\nhead grey" if profile else "neck to hem, no head", fill=GUIDE, font=font(24))
    if profile:
        _profile_body(d, B, cx, neck_y, sh_y, hip_y, hem_y)
    else:
        capsule(d, (cx + 6, neck_y + 8), (cx + 4, sh_y), 24 * K * 0.55)
    poly = [(cx - B["chest"] * K * 0.42, sh_y - 4 * K), (cx + B["chest"] * K * 0.46, sh_y - 2 * K),
            (cx + B["chest"] * K * 0.52, sh_y + 30 * K), (cx + B["waist"] * K * 0.5, hip_y - 20 * K),
            (cx + B["hips"] * K * 0.5, hip_y), (cx + B["hips"] * K * 0.58, hem_y),
            (cx - B["hips"] * K * 0.56, hem_y), (cx - B["hips"] * K * 0.5, hip_y),
            (cx - B["waist"] * K * 0.5, hip_y - 20 * K), (cx - B["chest"] * K * 0.5, sh_y + 26 * K)]
    if not profile:
        d.polygon(poly, fill=FILL, outline=EDGE)
    x0, x1 = cx - B["hips"] * K * 0.62, cx + B["hips"] * K * 0.62
    mark(d, x0, x1, neck_y, "neck")
    mark(d, x0, x1, hip_y, "hip")
    mark(d, x0, x1, hem_y, "hem")
    mark(d, x0, x1, hip_y + B["robe"] * K, "long robe hem", dashed=True)
    span = hem_y - neck_y
    marks["body"] = {"neck": 0.0, "hip": round((hip_y - neck_y) / span, 3), "hem": 1.0}
    # ARM: hanging straight, fist closed at the bottom.
    ax = 680
    r0 = B["arm_w"][0] * K / 2
    sh = top + 60
    el = sh + B["upper"] * K
    wr = el + B["fore"] * K
    fi = wr + B["hand"] * K * 0.55
    end = wr + B["hand"] * K
    d.text((ax - 60, top - 120), "ARM", fill=GUIDE, font=font(40))
    d.text((ax - 60, top - 72), "straight, fist closed", fill=GUIDE, font=font(24))
    capsule(d, (ax, sh), (ax, el), B["arm_w"][0] * K)
    capsule(d, (ax, el), (ax + 2, wr), B["arm_w"][1] * K)
    capsule(d, (ax + 2, wr), (ax + 4, end - B["arm_w"][2] * K / 2), B["arm_w"][2] * K)
    for y, lab in ((sh, "shoulder"), (el, "elbow"), (wr, "wrist"), (fi, "fist")):
        mark(d, ax - r0 - 20, ax + r0 + 20, y, lab)
    a_top, a_bot = sh - r0, end
    marks["arm"] = {k: round((y - a_top) / (a_bot - a_top), 3)
                    for k, y in (("shoulder", sh), ("elbow", el), ("wrist", wr), ("fist", fi))}
    # LEG: hanging straight, foot to the right.
    lx = 1000
    r0 = B["leg_w"][0] * K / 2
    hp = top + 40
    kn = hp + B["thigh"] * K
    an = kn + B["shin"] * K
    sole = an + B["ankle_h"] * K
    d.text((lx - 80, top - 120), "LEG", fill=GUIDE, font=font(40))
    d.text((lx - 80, top - 72), "straight, foot right", fill=GUIDE, font=font(24))
    capsule(d, (lx, hp), (lx, kn), B["leg_w"][0] * K)
    capsule(d, (lx, kn), (lx, an), B["leg_w"][1] * K)
    fw = B["leg_w"][2] * K
    d.rounded_rectangle([lx - fw / 2 - 4, an - fw * 0.2, lx + B["foot"] * K * 0.75, sole], radius=int(fw * 0.45),
                        fill=FILL, outline=EDGE, width=3)
    for y, lab in ((hp, "hip"), (kn, "knee"), (an, "ankle")):
        mark(d, lx - r0 - 20, lx + r0 + 20, y, lab)
    l_top, l_bot = hp - r0, sole
    marks["leg"] = {k: round((y - l_top) / (l_bot - l_top), 3) for k, y in (("hip", hp), ("knee", kn), ("ankle", an))}
    marks["heights"] = {"body": round((hem_y - neck_y + 4 * K) / K, 1), "arm": round((a_bot - a_top) / K, 1),
                        "leg": round((l_bot - l_top) / K, 1)}
    d.text((40, H - 70), "Paint over the grey. Keep the page flat green (#00FF00). Leave out the dark-green lines.",
           fill=GUIDE, font=font(26))
    return img, marks


def main():
    os.makedirs(OUT, exist_ok=True)
    meta = {"px_per_unit": K, "marks": {}}
    for build in BUILDS:
        img, marks = sheet(build)
        img.save(os.path.join(OUT, "outfit_%s.png" % build), optimize=True)
        sheet(build, profile=True)[0].save(os.path.join(OUT, "outfit_profile_%s.png" % build), optimize=True)
        meta["marks"][build] = marks
    with open(os.path.join(OUT, "outfit.json"), "w") as f:
        json.dump(meta, f, indent=1)
    print("wrote", OUT)


if __name__ == "__main__":
    main()
