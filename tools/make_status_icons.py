"""Status icons for the battle chips (0.48.1): small flat glyphs with a dark outline, 48 px, shown at 16-18 px.
Run: python3 tools/make_status_icons.py  ->  assets/art/ui/status/<icon>.png"""
import math
from pathlib import Path
from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parent.parent / "assets/art/ui/status"
S = 48
INK = (28, 18, 10, 255)


def canvas():
    im = Image.new("RGBA", (S * 4, S * 4), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def save(im, name):
    OUT.mkdir(parents=True, exist_ok=True)
    im.resize((S, S), Image.LANCZOS).save(OUT / f"{name}.png")


def sc(pts):
    return [(x * 4, y * 4) for x, y in pts]


def poly(d, pts, fill, w=3):
    d.polygon(sc(pts), fill=fill, outline=INK, width=w * 4)


def drop(name, col):
    im, d = canvas()
    pts = [(24, 4)]
    for i in range(0, 181, 10):
        a = math.radians(i)
        pts.append((24 + 13 * math.cos(a), 30 + 13 * math.sin(a)))
    pts = [(24, 4), (37, 30)] + pts[1:] + [(11, 30)]
    poly(d, pts, col)
    d.ellipse(sc([(17, 24), (22, 31)]), fill=(255, 255, 255, 150))
    save(im, name)


def flame(name, col, core):
    im, d = canvas()
    poly(d, [(24, 3), (32, 15), (38, 22), (39, 32), (33, 42), (24, 45), (15, 42), (9, 32), (11, 22), (17, 26), (16, 15)], col)
    poly(d, [(24, 20), (29, 29), (30, 36), (24, 41), (18, 36), (19, 29)], core, 2)
    save(im, name)


def snow(name, col):
    im, d = canvas()
    for k in range(3):
        a = math.radians(90 + 60 * k)
        x, y = 20 * math.cos(a), 20 * math.sin(a)
        d.line(sc([(24 - x, 24 - y), (24 + x, 24 + y)]), fill=INK, width=9 * 4)
        d.line(sc([(24 - x, 24 - y), (24 + x, 24 + y)]), fill=col, width=4 * 4)
    d.ellipse(sc([(19, 19), (29, 29)]), fill=col, outline=INK, width=8)
    save(im, name)


def shield(name, col, crack=False):
    im, d = canvas()
    poly(d, [(8, 7), (24, 3), (40, 7), (38, 28), (24, 45), (10, 28)], col)
    poly(d, [(14, 11), (24, 8), (34, 11), (33, 26), (24, 38), (15, 26)], tuple(min(255, c + 40) for c in col[:3]) + (255,), 2)
    if crack:
        d.line(sc([(25, 4), (21, 16), (28, 24), (22, 34), (25, 44)]), fill=INK, width=4 * 4)
    save(im, name)


def arrow(name, col, up=True):
    im, d = canvas()
    p = [(24, 4), (42, 24), (31, 24), (31, 44), (17, 44), (17, 24), (6, 24)]
    if not up:
        p = [(x, 48 - y) for x, y in p]
    poly(d, p, col)
    save(im, name)


def star(name, col, n=4, r1=21, r2=7):
    im, d = canvas()
    pts = []
    for i in range(n * 2):
        a = math.radians(-90 + 180 / n * i)
        r = r1 if i % 2 == 0 else r2
        pts.append((24 + r * math.cos(a), 24 + r * math.sin(a)))
    poly(d, pts, col)
    save(im, name)


def spiral(name, col):
    im, d = canvas()
    d.ellipse(sc([(4, 4), (44, 44)]), fill=col, outline=INK, width=12)
    pts = []
    for i in range(0, 700, 12):
        a = math.radians(i)
        r = 2 + i / 700 * 15
        pts.append((24 + r * math.cos(a), 24 + r * math.sin(a)))
    d.line(sc(pts), fill=INK, width=3 * 4, joint="curve")
    save(im, name)


def target(name, col):
    im, d = canvas()
    for r, c in [(20, col), (13, (245, 232, 200, 255)), (6, col)]:
        d.ellipse(sc([(24 - r, 24 - r), (24 + r, 24 + r)]), fill=c, outline=INK, width=10)
    save(im, name)


def lock(name, col):
    im, d = canvas()
    d.arc(sc([(13, 4), (35, 28)]), 180, 360, fill=INK, width=9 * 4)
    d.arc(sc([(13, 4), (35, 28)]), 180, 360, fill=col, width=4 * 4)
    d.line(sc([(13.5, 16), (13.5, 22)]), fill=INK, width=9 * 4)
    d.line(sc([(34.5, 16), (34.5, 22)]), fill=INK, width=9 * 4)
    poly(d, [(8, 21), (40, 21), (40, 44), (8, 44)], col)
    d.ellipse(sc([(21, 28), (27, 34)]), fill=INK)
    save(im, name)


def bubble(name, col):
    im, d = canvas()
    d.ellipse(sc([(4, 4), (44, 44)]), fill=col[:3] + (140,), outline=INK, width=12)
    d.ellipse(sc([(9, 9), (39, 39)]), outline=(255, 250, 220, 255), width=10)
    d.ellipse(sc([(13, 11), (21, 18)]), fill=(255, 255, 255, 200))
    save(im, name)


def riposte(name, col):
    im, d = canvas()
    d.arc(sc([(6, 6), (42, 42)]), 200, 500, fill=INK, width=10 * 4)
    d.arc(sc([(6, 6), (42, 42)]), 200, 500, fill=col, width=5 * 4)
    poly(d, [(3, 20), (17, 18), (9, 32)], col, 2)
    save(im, name)


def swords(name, col):
    im, d = canvas()
    for flip in (1, -1):
        x0, x1 = (8, 40) if flip == 1 else (40, 8)
        d.line(sc([(x0, 40), (x1, 8)]), fill=INK, width=10 * 4)
        d.line(sc([(x0, 40), (x1, 8)]), fill=col, width=5 * 4)
        hx = 14 if flip == 1 else 34
        d.line(sc([(hx - 6, 30), (hx + 6, 36)]) if flip == 1 else sc([(hx + 6, 30), (hx - 6, 36)]), fill=INK, width=6 * 4)
    save(im, name)


if __name__ == "__main__":
    RED, GREEN, GOLD, ICE, BLUE, STEEL = (200, 40, 32, 255), (96, 168, 60, 255), (232, 184, 64, 255), (150, 210, 240, 255), (80, 130, 210, 255), (176, 176, 168, 255)
    drop("bleed", RED)
    drop("poison", GREEN)
    flame("burn", (232, 96, 32, 255), (255, 214, 90, 255))
    flame("holy_fire", GOLD, (255, 246, 200, 255))
    snow("chill", ICE)
    snow("frozen", (210, 240, 255, 255))
    shield("ward", BLUE)
    shield("defend", STEEL)
    shield("hard", (150, 120, 80, 255))
    shield("sunder", (170, 110, 90, 255), crack=True)
    arrow("up", (110, 190, 80, 255))
    arrow("down", (200, 70, 50, 255), up=False)
    star("proc", GOLD)
    star("surge", (170, 120, 230, 255), 6, 21, 10)
    spiral("stun", (230, 200, 90, 255))
    target("judged", (210, 70, 50, 255))
    lock("silence", (150, 130, 200, 255))
    bubble("immune", (250, 220, 120, 255))
    riposte("riposte", (230, 200, 120, 255))
    swords("rage", (220, 80, 50, 255))
    print("status icons ->", OUT)
