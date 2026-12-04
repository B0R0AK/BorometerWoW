#!/usr/bin/env python3
"""Renders the symbols of the known places on the world map (white, alpha only) as 32-bit TGA,
128 x 128. Own drawings (gate, keep, arrow, wing, ship, portal, ankh), one family: full shapes,
soft corners, the same optical size. They are shown at 8 to 16 px, so no part is thinner than an
eighth of the box. Run after changing a shape.
With --sheet PATH it also writes a preview of all symbols on dark plates."""
import math
import pathlib
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE, SS = 128, 8
N = SIZE * SS
SOFT = 0.014   # corner rounding of the family, of the box
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


def canvas():
    im = Image.new("L", (N, N), 0)
    return im, ImageDraw.Draw(im)


def p(v):
    return v * N


def pts(*xy):
    return [(p(x), p(y)) for x, y in xy]


def box(d, x0, y0, x1, y1, fill=255):
    d.rectangle([p(x0), p(y0), p(x1), p(y1)], fill=fill)


def disc(d, x, y, r, fill=255):
    d.ellipse([p(x - r), p(y - r), p(x + r), p(y + r)], fill=fill)


def line(d, x0, y0, x1, y1, w):
    """A line with round ends."""
    d.line(pts((x0, y0), (x1, y1)), fill=255, width=round(p(w)))
    disc(d, x0, y0, w / 2)
    disc(d, x1, y1, w / 2)


def soften(im, r=SOFT):
    """Rounds every corner by about r (of the box)."""
    return im.filter(ImageFilter.GaussianBlur(p(r))).point(lambda v: 255 if v >= 128 else 0)


def small(im):
    return np.asarray(im.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)


def save(name, im):
    a = small(im)
    bgra = np.zeros((SIZE, SIZE, 4), np.uint8)
    bgra[..., :3] = 255
    bgra[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())


def arch(d, cx, base, w, h, fill):
    """A doorway: a rectangle with a round top."""
    r = w / 2
    d.rectangle([p(cx - r), p(base - h + r), p(cx + r), p(base)], fill=fill)
    d.ellipse([p(cx - r), p(base - h), p(cx + r), p(base - h + w)], fill=fill)


def dungeon():
    """A cave gate: a heavy arch of even thickness on a sill, with a dark doorway."""
    im, d = canvas()
    arch(d, 0.5, 0.80, 0.74, 0.70, 255)
    arch(d, 0.5, 0.80, 0.39, 0.525, 0)
    box(d, 0.06, 0.78, 0.94, 0.90)
    return soften(im)


def raid():
    """A keep: a wall with battlements between two towers, and a gate."""
    im, d = canvas()
    box(d, 0.26, 0.43, 0.74, 0.90)
    for x in (0.07, 0.68):
        box(d, x, 0.26, x + 0.25, 0.90)
        for mx in (x, x + 0.155):
            box(d, mx, 0.11, mx + 0.095, 0.27)
    for mx in (0.375, 0.53):
        box(d, mx, 0.31, mx + 0.095, 0.44)
    arch(d, 0.5, 0.90, 0.22, 0.30, 0)
    return soften(im)


def both():
    """Dungeons and raids at one place: a gatehouse over two sills."""
    im, d = canvas()
    box(d, 0.17, 0.22, 0.83, 0.63)
    for mx in (0.17, 0.42, 0.67):
        box(d, mx, 0.08, mx + 0.16, 0.23)
    arch(d, 0.5, 0.63, 0.24, 0.27, 0)
    box(d, 0.07, 0.69, 0.93, 0.775)
    box(d, 0.21, 0.835, 0.79, 0.92)
    return soften(im)


def arrow():
    """A way on: two chevrons pointing up. The map turns it, so it is centred on the box."""
    im, d = canvas()
    w = 0.14
    for y in (0.185, 0.485):
        line(d, 0.5, y, 0.17, y + 0.33, w)
        line(d, 0.5, y, 0.83, y + 0.33, w)
    return im


def flight():
    """A wing: a round leading edge and three feather tips stepping back to the shoulder."""
    im, d = canvas()
    d.polygon(pts((0.06, 0.43), (0.12, 0.27), (0.26, 0.18), (0.50, 0.15), (0.96, 0.15),
                  (0.57, 0.37), (0.85, 0.43), (0.46, 0.61), (0.69, 0.69), (0.34, 0.85), (0.20, 0.73), (0.10, 0.57)),
              fill=255)
    return soften(im, 0.016)


def boat():
    """A ship: a hull under two sails; the gap between the sails is the mast."""
    im, d = canvas()
    d.polygon(pts((0.05, 0.67), (0.95, 0.67), (0.78, 0.89), (0.22, 0.89)), fill=255)
    d.polygon(pts((0.545, 0.09), (0.545, 0.59), (0.90, 0.59)), fill=255)
    d.polygon(pts((0.455, 0.23), (0.455, 0.59), (0.17, 0.59)), fill=255)
    return soften(im)


def oval(d, rx, ry, w, gap):
    """An oval line round the middle of the box, open over 70 degrees at the angle gap, with round ends."""
    steps = 720
    for i in range(steps + 1):
        a = math.radians(gap + 35 + i / steps * 290)
        disc(d, 0.5 + math.cos(a) * rx, 0.5 + math.sin(a) * ry, w / 2)


def portal():
    """A portal: a standing oval, open on one side, round a full core."""
    im, d = canvas()
    oval(d, 0.31, 0.385, 0.125, -45)
    d.ellipse([p(0.5 - 0.125), p(0.5 - 0.19), p(0.5 + 0.125), p(0.5 + 0.19)], fill=255)
    return im


def spirit():
    """A spirit healer: an ankh, heavy enough for the smallest mark."""
    im, d = canvas()
    d.ellipse([p(0.29), p(0.04), p(0.71), p(0.54)], fill=255)
    d.ellipse([p(0.42), p(0.17), p(0.58), p(0.41)], fill=0)
    box(d, 0.425, 0.48, 0.575, 0.96)
    box(d, 0.18, 0.55, 0.82, 0.69)
    return soften(im)


SHAPES = {"dungeon": dungeon, "raid": raid, "both": both, "arrow": arrow, "flight": flight, "boat": boat,
          "portal": portal, "spirit": spirit}


def sheet(path):
    cell, n = 96, len(SHAPES)
    im = Image.new("RGB", (cell * n, cell * 2), (96, 78, 48))
    d = ImageDraw.Draw(im)
    for i, (name, fn) in enumerate(SHAPES.items()):
        for row, size in enumerate((64, 22)):
            a = Image.fromarray(small(fn())).resize((size, size), Image.LANCZOS)
            cx, cy = i * cell + cell // 2, row * cell + cell // 2
            r = int(size * 0.72)
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(12, 8, 4), outline=(120, 128, 134))
            im.paste(Image.new("RGB", a.size, (244, 236, 225)), (cx - size // 2, cy - size // 2), a)
    im.save(path)


if __name__ == "__main__":
    for name, fn in SHAPES.items():
        save("map-" + name + ".tga", fn())
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
