#!/usr/bin/env python3
"""The title screen's Chronik card (0.72), from the newest entry in docs/DEVNOTES.md: data/chronik.json and a woodcut
of the entry's picture, assets/art/ui/brand/chronik.jpg. Run it after writing an update's notes.

    python3 tools/make_chronik.py [x y width]     # the part of the picture to show, as fractions (default 0 0 1)
"""
import json
import os
import re
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ITEMS, CHARS = 4, 125


def clip(t):
    """The first sentence, or what fits of it up to a comma."""
    t = re.split(r"(?<=[.!?]) ", t)[0]
    if len(t) > CHARS:
        t = t[:CHARS].rsplit(",", 1)[0].rsplit(":", 1)[0].rstrip() + "."
    return t


def main():
    md = open(os.path.join(ROOT, "docs", "DEVNOTES.md")).read()
    entries = md.split("\n## ")
    last = entries[-1]
    version, title = last.split("\n", 1)[0].split(" — ", 1)
    if version.count(".") == 2:      # a small fix (0.72.1) leads, then its big update (0.72) with title and picture
        base = next(e for e in entries if e.startswith(version.rsplit(".", 1)[0] + " "))
        title = base.split("\n", 1)[0].split(" — ", 1)[1]
        last += "\n" + base
    items = []
    for b in re.findall(r"^- \*\*(.+?)\*\*(.*?)(?=^- |\Z|^$)", last, re.M | re.S):
        text = re.sub(r"\s+", " ", re.sub(r"[*`]", "", b[1])).strip()
        items.append([b[0], clip(text)])
    data = {"version": version.strip(), "title": title.strip(), "items": items[:ITEMS]}
    json.dump(data, open(os.path.join(ROOT, "data", "chronik.json"), "w"), indent=1, ensure_ascii=False)
    print(json.dumps(data, indent=1, ensure_ascii=False))
    pic = re.search(r"!\[.*?\]\((.+?)\)", last)
    path = os.path.join(ROOT, "docs", pic[1]) if pic else ""
    if os.path.exists(path):
        im = Image.open(path).convert("RGB")
        x, y, w = [float(a) for a in sys.argv[1:4]] if len(sys.argv) > 3 else (0, 0, 1)
        W, H = im.size
        cw = w * W
        im = im.crop((int(x * W), int(y * H), int(x * W + cw), int(y * H + cw * 0.45))).resize((640, 288), Image.LANCZOS)
        a = np.asarray(im).astype(float)      # printed: fewer tones, on paper, inside a rule
        a = (np.floor(a / 255 * 9) / 9 * 0.5 + a / 255 * 0.5) * np.array([246, 234, 208])
        a[:4], a[-4:], a[:, :4], a[:, -4:] = (27, 24, 21), (27, 24, 21), (27, 24, 21), (27, 24, 21)
        Image.fromarray(a.clip(0, 255).astype(np.uint8)).save(os.path.join(ROOT, "assets", "art", "ui", "brand", "chronik.jpg"), quality=88)
        print("picture from", pic[1])


if __name__ == "__main__":
    main()
