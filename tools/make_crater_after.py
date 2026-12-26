#!/usr/bin/env python3
"""The crater rim on the morning after (0.73): the painting of ab_crater at first light, with the Ash Bell split.
Takes the stars and the moon out of the sky, warms the horizon, and inks the crack down the bell.

    python3 tools/make_crater_after.py     (needs numpy, pillow and opencv-python)
"""
import os
import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIR = os.path.join(ROOT, "assets", "art", "painted_scenes")


def lerp(a, b, t):
    return a + (b - a) * t


img = cv2.imread(os.path.join(DIR, "ab_crater.jpg"))
h, w = img.shape[:2]
k = w / 1280.0
# stars: small bright marks in the open sky; the moon with its glow. Left of the smoke and the bell frame only.
sky = np.zeros((h, w), np.uint8)
sky[:int(440 * k), :] = 255
grey = cv2.cvtColor(img, cv2.COLOR_BGR2GRAY)
soft = cv2.medianBlur(grey, 31 if k < 1.5 else 61)
stars = ((grey.astype(int) - soft) > 9).astype(np.uint8) * 255
wood = np.zeros((h, w), np.uint8)
cv2.fillPoly(wood, [np.int32(np.array([[640, 460], [650, 440], [700, 260], [800, 20], [860, 0], [1010, 0], [1010, 60], [1280, 78],
                                       [1280, 460]]) * k)], 255)
stars = cv2.dilate(cv2.bitwise_and(cv2.bitwise_and(stars, sky), cv2.bitwise_not(wood)), np.ones((5, 5), np.uint8))
cv2.circle(stars, (int(267 * k), int(142 * k)), int(33 * k), 255, -1)
# the sky is a plain vertical wash: fill the marks from their own rows
rowcol = np.array([np.median(img[y][:int(620 * k)], axis=0) for y in range(h)], np.float32)
rowcol = cv2.GaussianBlur(rowcol, (1, 31), 0)
fill = np.repeat(rowcol[:, None, :], w, axis=1) + np.random.default_rng(3).normal(0, 2.2, (h, w, 1))
m = cv2.GaussianBlur(stars, (7, 7), 0)[..., None] / 255.0
out = lerp(img.astype(np.float32), fill, m)
# the moon's glow
yy, xx = np.mgrid[0:h, 0:w].astype(np.float32) / k
glow = np.clip(1 - np.hypot(xx - 267, yy - 142) / 130, 0, 1)[..., None] * (yy < 440)[..., None]
out = lerp(out, fill, np.clip(glow * 1.6, 0, 1))
# first light: a peach band on the hills, and warmer, brighter ground
f = out / 255.0
f = np.power(np.clip(f, 0, 1), 0.74)
band = np.exp(-((yy - 480) / 165.0) ** 2) * np.clip(1.15 - xx / 1500.0, 0, 1)
peach = np.array([0.52, 0.70, 0.98], np.float32)
lum = f.mean(axis=2, keepdims=True)
f = lerp(f, lum * 0.45 + peach * lum * 1.05, (band * 0.85)[..., None])
f *= np.array([0.94, 1.0, 1.13], np.float32)
out = np.clip(f * 255, 0, 255).astype(np.uint8)
# the crack, from the lip up to the crown, with daylight through it
crack = np.array([[1058, 410], [1046, 384], [1062, 356], [1050, 326], [1066, 300], [1056, 270], [1067, 244], [1061, 226]]) * k
side = np.array([[1062, 356], [1080, 340], [1084, 326]]) * k
side2 = np.array([[1050, 326], [1034, 312], [1030, 296]]) * k


def ink(pts, width, colour):
    n = len(pts)
    for i in range(n - 1):
        t = width * (1 - 0.72 * i / max(1, n - 1))
        cv2.line(out, tuple(np.int32(pts[i])), tuple(np.int32(pts[i + 1])), colour, max(1, int(round(t * k))), cv2.LINE_AA)


for pts, wd in ((crack, 13), (side, 5), (side2, 5)):
    ink(pts, wd, (18, 20, 24))
ink(crack[:5], 3, (120, 150, 205))
cv2.imwrite(os.path.join(DIR, "ab_crater_after.jpg"), out, [cv2.IMWRITE_JPEG_QUALITY, 88])
print("wrote ab_crater_after.jpg", out.shape)
