#!/usr/bin/env python3
"""The pieces of the opening scene (0.72.5, scripts/ui/map_intro.gd), all taken from the title's own painted map:

    python3 tools/make_intro.py

Writes assets/art/ui/intro/: map.jpg (the map before it is lettered, without its ships and the lighthouse's beam),
ship_a.png and ship_b.png (cut out, to sail), and motion.png (red: water that moves, green: smoke that rises).
Run it after tools/letter_atlas.py. Needs Pillow, numpy, scipy and opencv-contrib-python-headless.
"""
import os
import sys

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy import ndimage

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import letter_atlas as A  # noqa: E402

OUT = os.path.join(A.ROOT, "assets", "art", "ui", "intro")
# Outlines in the 2560x1440 map.
SHIPS = {
    "ship_a": [(183, 763), (210, 773), (200, 790), (235, 770), (250, 803), (263, 840), (263, 870), (290, 890), (253, 933),
               (243, 965), (213, 970), (160, 960), (130, 930), (123, 893), (125, 820), (157, 803), (177, 780)],
    "ship_b": [(347, 965), (413, 983), (353, 997), (413, 1000), (423, 1040), (460, 1103), (470, 1153), (523, 1154),
               (523, 1207), (487, 1230), (457, 1237), (440, 1267), (380, 1263), (273, 1237), (257, 1167), (263, 1120),
               (270, 1060), (317, 1027), (343, 993)],
}
BEAM = [(330, 530), (565, 562), (563, 590), (330, 622), (322, 575)]


def poly(pts, grow=0, blur=0.0):
    m = Image.new("L", (A.W, A.H), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    if grow:
        m = m.filter(ImageFilter.MaxFilter(2 * grow + 1))
    return np.asarray(m.filter(ImageFilter.GaussianBlur(blur)) if blur else m)


def fill(rgb, mask, pad=170):
    """Sea grown over what was cut out, from the sea around it."""
    ys, xs = np.nonzero(mask)
    y0, y1, x0, x1 = max(70, ys.min() - pad), min(A.H - 70, ys.max() + pad), max(62, xs.min() - pad), xs.max() + pad
    lab = cv2.cvtColor(rgb[y0:y1, x0:x1], cv2.COLOR_RGB2LAB)
    known = np.where(mask[y0:y1, x0:x1] > 0, 0, 255).astype(np.uint8)
    # only open water may be copied: no coast, no letters
    warm = rgb[y0:y1, x0:x1, 0].astype(int) - rgb[y0:y1, x0:x1, 2] > 34
    known[ndimage.binary_dilation(ndimage.binary_opening(warm, iterations=2), iterations=14)] = 0
    out = np.zeros_like(lab)
    cv2.setRNGSeed(3)
    cv2.xphoto.inpaint(lab, known, out, cv2.xphoto.INPAINT_SHIFTMAP)
    got = cv2.cvtColor(out, cv2.COLOR_LAB2RGB)
    soft = ndimage.gaussian_filter((mask[y0:y1, x0:x1] > 0).astype(float), 2.0)[..., None]
    rgb[y0:y1, x0:x1] = (rgb[y0:y1, x0:x1] * (1 - soft) + got * soft).astype(np.uint8)


def main():
    os.makedirs(OUT, exist_ok=True)
    im = A.bare()
    rgb = np.asarray(im.convert("RGB")).copy()
    for name, pts in SHIPS.items():
        a = poly(pts, 2, 2.0)
        ys, xs = np.nonzero(a)
        box = (xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)
        Image.fromarray(np.dstack([rgb, a]), "RGBA").crop(box).save(os.path.join(OUT, name + ".png"), optimize=True)
        print(name, box)
    for pts, grow in [(SHIPS["ship_a"], 5), (SHIPS["ship_b"], 5), (BEAM, 5)]:
        fill(rgb, poly(pts, grow))
    Image.fromarray(rgb).save(os.path.join(OUT, "map.jpg"), quality=88)
    # water: where the paint is blue-grey; the coast's outline stays still
    b = ndimage.gaussian_filter(rgb.astype(float), (5, 5, 0))
    water = (b[..., 2] - b[..., 0] > -14) & (b.mean(axis=2) > 95) & (b[..., 1] < b[..., 0] * 1.1 + 12)
    water = ndimage.binary_opening(water, iterations=4)
    lab, n = ndimage.label(water)
    size = np.bincount(lab.ravel())
    size[0] = 0
    water = size[lab] > 9000
    water[:72], water[-72:], water[:, :64], water[:, -64:] = False, False, False, False
    water = ndimage.gaussian_filter(ndimage.binary_erosion(water, iterations=5).astype(float), 6)
    smoke = poly([(2215, 235), (2200, 90), (2225, 68), (2505, 68), (2505, 130), (2390, 200), (2290, 235)], 0, 9) / 255.0
    m = np.dstack([water, smoke, np.zeros_like(smoke)]) * 255
    Image.fromarray(m.astype(np.uint8)).resize((A.W // 4, A.H // 4), Image.BILINEAR).save(os.path.join(OUT, "motion.png"), optimize=True)
    for f in sorted(os.listdir(OUT)):
        if not f.endswith(".import"):
            print(f, os.path.getsize(os.path.join(OUT, f)) // 1024, "KB")


if __name__ == "__main__":
    main()
