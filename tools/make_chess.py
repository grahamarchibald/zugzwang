#!/usr/bin/env python3
"""Draws the chessmen for the Prior's board (0.73): assets/art/ui/chess/<w|b><K|Q|R|B|N|P>.svg, inked like a woodcut.
Our own drawing: one outline per piece, cream or soot, with hatching down the shaded side. Shown by ChessBoard.

    python3 tools/make_chess.py
"""
import os

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "art", "ui", "chess")

BASE = "M22 91 Q22 82 31 80 L69 80 Q78 82 78 91 Z"
FOOT = "M30 80 Q31 73 38 71 L62 71 Q69 73 70 80 Z"
# every piece: [outline paths], [detail strokes]
PIECES = {
    "P": (["M38 71 Q46 60 44 46 L56 46 Q54 60 62 71 Z", "M36 46 Q36 41 42 41 L58 41 Q64 41 64 46 Z",
           "M50 14 A14 14 0 1 1 49.9 14 Z"], []),
    "R": (["M36 71 Q40 58 39 40 L61 40 Q60 58 64 71 Z", "M33 40 L33 34 L67 34 L67 40 Z",
           "M30 34 L30 15 L39 15 L39 22 L45.5 22 L45.5 15 L54.5 15 L54.5 22 L61 22 L61 15 L70 15 L70 34 Z"],
          ["M33 28 L67 28"]),
    "N": (["M34 71 Q34 56 46 47 Q40 48 35 53 Q31 58 26 55 Q21 51 24 45 L35 27 Q36 20 41 17 L41 9 L48 15 Q66 17 70 37 "
           "Q73 54 67 71 Z"],
          ["M52 17 Q62 24 62 40 Q62 56 58 68", "M58 20 Q68 32 66 52", "M39 28 L44 27", "M27 48 L31 47"]),
    "B": (["M38 71 Q45 60 43 50 L57 50 Q55 60 62 71 Z", "M35 50 Q35 45 41 45 L59 45 Q65 45 65 50 Z",
           "M40 45 Q30 34 38 25 Q44 18 50 13 Q56 18 62 25 Q70 34 60 45 Z", "M50 5 A4.6 4.6 0 1 1 49.9 5 Z"],
          ["M50 20 L50 36", "M44 27 L56 27"]),
    "Q": (["M37 71 Q43 60 41 49 L59 49 Q57 60 63 71 Z", "M34 49 Q34 44 40 44 L60 44 Q66 44 66 49 Z",
           "M37 44 L26 21 L38 31 L41 15 L50 29 L59 15 L62 31 L74 21 L63 44 Z",
           "M26 14 A4 4 0 1 1 25.9 14 Z", "M41 8 A4 4 0 1 1 40.9 8 Z", "M59 8 A4 4 0 1 1 58.9 8 Z", "M74 14 A4 4 0 1 1 73.9 14 Z"],
          ["M39 39 L61 39"]),
    "K": (["M37 71 Q43 60 41 49 L59 49 Q57 60 63 71 Z", "M34 49 Q34 44 40 44 L60 44 Q66 44 66 49 Z",
           "M39 44 Q27 34 34 25 Q42 20 50 29 Q58 20 66 25 Q73 34 61 44 Z",
           "M46.5 24 L46.5 16 L39 16 L39 9.5 L46.5 9.5 L46.5 3 L53.5 3 L53.5 9.5 L61 9.5 L61 16 L53.5 16 L53.5 24 L50 28 Z"],
          ["M41 39 Q50 34 59 39"]),
}
HATCH = ["M66 90 L73 83", "M60 90 L69 81", "M61 79 L67 73", "M55 79 L62 72"]


def svg(kind, white):
    fill, ink, line = ("#f6ead0", "#1b1815", "#1b1815") if white else ("#2b2622", "#1b1815", "#d9c49a")
    shapes, detail = PIECES[kind]
    out = ['<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 100 100">']
    paths = [BASE, FOOT] + shapes
    if not white:   # a thin paper edge, so the black men stand off the dark squares
        out += ['<path d="%s" fill="#e9d9b4" stroke="#e9d9b4" stroke-width="6.4" stroke-linejoin="round"/>' % p for p in paths]
    out += ['<path d="%s" fill="%s" stroke="%s" stroke-width="3.2" stroke-linejoin="round"/>' % (p, fill, ink) for p in paths]
    out += ['<path d="%s" fill="none" stroke="%s" stroke-width="%s" stroke-linecap="round"/>' % (p, line, 2.2) for p in detail]
    out += ['<path d="%s" fill="none" stroke="%s" stroke-width="1.3" stroke-linecap="round"/>' % (p, line) for p in HATCH]
    if not white:
        out += ['<path d="M27 88 L60 88" fill="none" stroke="%s" stroke-width="1.6"/>' % line]
    return "\n".join(out + ["</svg>", ""])


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for k in PIECES:
        for side, white in (("w", True), ("b", False)):
            open(os.path.join(OUT, side + k + ".svg"), "w").write(svg(k, white))
    print("wrote %d chessmen to %s" % (2 * len(PIECES), OUT))
