#!/usr/bin/env python3
"""Renders BoroUI's own symbols for the Waypoint UI skin (white, alpha only) as 32-bit TGA,
128 x 128: arrow, pin, turn, star and the quest marks. Run after changing a shape.
With --sheet PATH it also writes a preview of all symbols on dark plates."""
import math
import pathlib
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

SIZE, SS = 128, 8
N = SIZE * SS
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"
ANTON = root / "Fonts" / "Anton.ttf"


def canvas():
    im = Image.new("L", (N, N), 0)
    return im, ImageDraw.Draw(im)


def pts(*xy):
    return [(x * N, y * N) for x, y in xy]


def soften(im, r=0.008):
    """Takes the needle point off every corner: rounds by about r (of the box)."""
    return im.filter(ImageFilter.GaussianBlur(r * N)).point(lambda v: 255 if v >= 128 else 0)


def small(im):
    return np.asarray(im.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)


def save(name, im):
    a = small(im)
    bgra = np.zeros((SIZE, SIZE, 4), np.uint8)
    bgra[..., :3] = 255
    bgra[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (root / name).write_bytes(header + bgra.tobytes())


def nav():
    """A course arrow: a pointed head with a notched tail."""
    im, d = canvas()
    d.polygon(pts((0.5, 0.08), (0.86, 0.90), (0.5, 0.70), (0.14, 0.90)), fill=255)
    return soften(im)


def pin():
    """A map pin: a drop with an eye."""
    im, d = canvas()
    cx, cy, r = 0.5, 0.37, 0.29
    d.ellipse([(cx - r) * N, (cy - r) * N, (cx + r) * N, (cy + r) * N], fill=255)
    # the drop's flanks leave the circle as tangents
    a = math.radians(32)
    d.polygon(pts((cx - r * math.cos(a), cy + r * math.sin(a)), (cx + r * math.cos(a), cy + r * math.sin(a)),
                  (cx, 0.95)), fill=255)
    e = 0.115
    d.ellipse([(cx - e) * N, (cy - e) * N, (cx + e) * N, (cy + e) * N], fill=0)
    return im


def turn():
    """A turn: up the shaft, round the bend, an arrow to the right."""
    im, d = canvas()
    w = 0.16
    d.rectangle([0.20 * N, 0.52 * N, (0.20 + w) * N, 0.92 * N], fill=255)
    # the bend: a quarter ring
    d.pieslice([0.20 * N, 0.26 * N, 0.72 * N, 0.78 * N], 180, 270, fill=255)
    d.pieslice([(0.20 + w) * N, (0.26 + w) * N, (0.72 - w) * N, (0.78 - w) * N], 180, 270, fill=0)
    d.rectangle([0.45 * N, 0.26 * N, 0.60 * N, (0.26 + w) * N], fill=255)
    d.polygon(pts((0.58, 0.08), (0.90, 0.34), (0.58, 0.60)), fill=255)
    return soften(im)


def star():
    """A rare find: a five-pointed star."""
    im, d = canvas()
    out = []
    for i in range(10):
        r = 0.46 if i % 2 == 0 else 0.20
        a = math.radians(-90 + i * 36)
        out.append((0.5 + math.cos(a) * r, 0.53 + math.sin(a) * r))
    d.polygon(pts(*out), fill=255)
    return soften(im)


def mark(ch):
    """A quest mark in Anton, centred on its ink."""
    im, d = canvas()
    font = ImageFont.truetype(str(ANTON), int(N * 0.92))
    l, t, r, b = d.textbbox((0, 0), ch, font=font)
    d.text(((N - (r - l)) / 2 - l, (N - (b - t)) / 2 - t), ch, font=font, fill=255)
    return im


ICONS = {"wp-nav.tga": nav, "wp-pin.tga": pin, "wp-turn.tga": turn, "wp-star.tga": star,
         "wp-offer.tga": lambda: mark("!"), "wp-quest.tga": lambda: mark("?")}


def sheet(path):
    cell = 96
    im = Image.new("RGB", (cell * len(ICONS), cell), (22, 18, 14))
    for i, fn in enumerate(ICONS.values()):
        a = Image.fromarray(small(fn())).resize((64, 64), Image.LANCZOS)
        im.paste((236, 226, 208), (i * cell + 16, 16), a)
    im.save(path)


if __name__ == "__main__":
    for name, fn in ICONS.items():
        save(name, fn())
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
