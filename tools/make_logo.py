#!/usr/bin/env python3
"""The game's name in Textura letters (0.72.3): art/brand/zugzwang_logo.svg, redrawn from the owner's type sample, becomes
assets/art/ui/brand/logo.png with a rim of paper round it, so the map behind does not run into the letters.

    python3 tools/make_logo.py
"""
import io
import os

import cairosvg
import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, PAD, RIM = 1240, 40, 17

svg = open(os.path.join(ROOT, "art", "brand", "zugzwang_logo.svg"), "rb").read()
word = Image.open(io.BytesIO(cairosvg.svg2png(bytestring=svg, output_width=W))).convert("RGBA")
word = word.crop(word.getbbox())
img = Image.new("RGBA", (word.width + 2 * PAD, word.height + 2 * PAD))
img.paste(word, (PAD, PAD))
d = ndimage.distance_transform_edt(np.asarray(img)[..., 3] < 128)
rim = np.zeros((img.height, img.width, 4))
rim[..., :3] = (239, 227, 200)
rim[..., 3] = np.clip(1 - (d - RIM) / 12, 0, 1) * 245
out = Image.fromarray(rim.astype(np.uint8), "RGBA")
out.alpha_composite(img)
out.save(os.path.join(ROOT, "assets", "art", "ui", "brand", "logo.png"), optimize=True)
print("logo", out.size)
