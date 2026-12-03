#!/usr/bin/env python3
"""Renders the symbols of the known places on the world map (white, alpha only) as 32-bit TGA,
64 x 64. Own drawings (gate, keep, arrow, wing, ship, portal, ankh); run after changing a shape.
With --sheet PATH it also writes a preview of all symbols on dark plates."""
import math
import pathlib
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw

SIZE, SS = 64, 8
N = SIZE * SS
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


def canvas():
    im = Image.new("L", (N, N), 0)
    return im, ImageDraw.Draw(im)


def p(v):
    return v * N


def pts(*xy):
    return [(p(x), p(y)) for x, y in xy]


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
    """A cave gate: a heavy arch of stone with a dark doorway and a keystone."""
    im, d = canvas()
    arch(d, 0.5, 0.84, 0.66, 0.70, 255)
    arch(d, 0.5, 0.84, 0.34, 0.46, 0)
    # joints of the stones
    for a in (-60, -20, 20, 60):
        r = math.radians(a - 90)
        x0, y0 = 0.5 + math.cos(r) * 0.19, 0.47 + math.sin(r) * 0.19
        x1, y1 = 0.5 + math.cos(r) * 0.36, 0.47 + math.sin(r) * 0.36
        d.line(pts((x0, y0), (x1, y1)), fill=0, width=int(p(0.028)))
    d.rectangle([p(0.10), p(0.84), p(0.90), p(0.90)], fill=255)
    return im


def raid():
    """A keep: a wall with battlements, two towers and a gate."""
    im, d = canvas()
    d.rectangle([p(0.24), p(0.40), p(0.76), p(0.86)], fill=255)
    for x in (0.10, 0.70):
        d.rectangle([p(x), p(0.26), p(x + 0.20), p(0.86)], fill=255)
        for i in range(2):
            d.rectangle([p(x + i * 0.13), p(0.14), p(x + i * 0.13 + 0.07), p(0.27)], fill=255)
    for i in range(3):
        d.rectangle([p(0.345 + i * 0.12), p(0.29), p(0.345 + i * 0.12 + 0.07), p(0.41)], fill=255)
    arch(d, 0.5, 0.86, 0.22, 0.30, 0)
    d.rectangle([p(0.06), p(0.86), p(0.94), p(0.91)], fill=255)
    return im


def both():
    """Dungeons and raids at one place: the keep with a second gate line under it."""
    im, d = canvas()
    d.rectangle([p(0.20), p(0.34), p(0.80), p(0.70)], fill=255)
    for i in range(4):
        d.rectangle([p(0.20 + i * 0.1767), p(0.20), p(0.20 + i * 0.1767 + 0.07), p(0.35)], fill=255)
    arch(d, 0.5, 0.70, 0.20, 0.24, 0)
    d.rectangle([p(0.10), p(0.76), p(0.90), p(0.81)], fill=255)
    d.rectangle([p(0.22), p(0.87), p(0.78), p(0.92)], fill=255)
    return im


def arrow():
    """A way out: a broad arrow head pointing up with a short shaft."""
    im, d = canvas()
    d.polygon(pts((0.50, 0.10), (0.86, 0.52), (0.66, 0.52), (0.50, 0.33), (0.34, 0.52), (0.14, 0.52)), fill=255)
    d.polygon(pts((0.50, 0.46), (0.74, 0.74), (0.58, 0.74), (0.50, 0.65), (0.42, 0.74), (0.26, 0.74)), fill=255)
    d.rounded_rectangle([p(0.43), p(0.80), p(0.57), p(0.90)], radius=p(0.03), fill=255)
    return im


def flight():
    """A wing: three feathers swept back from a shoulder."""
    im, d = canvas()
    for i, (length, y) in enumerate(((0.74, 0.30), (0.58, 0.47), (0.40, 0.64))):
        x0 = 0.14
        d.polygon(pts((x0, y - 0.01), (x0 + length * 0.55, y - 0.11), (x0 + length, y - 0.06),
                      (x0 + length * 0.62, y + 0.06), (x0 + 0.04, y + 0.12)), fill=255)
    d.ellipse([p(0.08), p(0.20), p(0.30), p(0.80)], fill=255)
    return im


def boat():
    """A ship: hull, mast and two sails."""
    im, d = canvas()
    d.polygon(pts((0.08, 0.64), (0.92, 0.64), (0.76, 0.86), (0.22, 0.86)), fill=255)
    d.rectangle([p(0.475), p(0.10), p(0.525), p(0.64)], fill=255)
    d.polygon(pts((0.56, 0.12), (0.56, 0.57), (0.88, 0.57)), fill=255)
    d.polygon(pts((0.44, 0.22), (0.44, 0.57), (0.18, 0.57)), fill=255)
    return im


def portal():
    """A portal: a standing ring with a swirl inside."""
    im, d = canvas()
    c = N / 2
    d.ellipse([c - p(0.30), c - p(0.40), c + p(0.30), c + p(0.40)], fill=255)
    d.ellipse([c - p(0.21), c - p(0.31), c + p(0.21), c + p(0.31)], fill=0)
    w = int(p(0.06))
    d.arc([c - p(0.12), c - p(0.19), c + p(0.12), c + p(0.19)], 200, 20, fill=255, width=w)
    d.arc([c - p(0.12), c - p(0.19), c + p(0.12), c + p(0.19)], 40, 160, fill=255, width=w)
    d.ellipse([c - p(0.035), c - p(0.035), c + p(0.035), c + p(0.035)], fill=255)
    return im


def spirit():
    """A spirit healer: an ankh."""
    im, d = canvas()
    d.ellipse([p(0.32), p(0.08), p(0.68), p(0.48)], fill=255)
    d.ellipse([p(0.41), p(0.17), p(0.59), p(0.39)], fill=0)
    d.rounded_rectangle([p(0.44), p(0.44), p(0.56), p(0.92)], radius=p(0.02), fill=255)
    d.rounded_rectangle([p(0.22), p(0.50), p(0.78), p(0.61)], radius=p(0.02), fill=255)
    return im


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
