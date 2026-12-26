#!/usr/bin/env python3
"""Draws the signs of the micro menu (white with a dark rim) as 32-bit TGA. All drawings are our own.

One family: full shapes on a grid of 24 units, filling about 2 to 22, with slightly round corners.
Only a few gaps are cut out, none narrower than 2 units (1.5 px where a sign is 18 px large).
Drawn eight times as large and scaled down, so the edges are smooth. Run after changing a shape.
A preview of these and all other signs: tools/gen-ui-icons.py --sheet PATH
"""
import math
import pathlib
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE, SS, GRID = 64, 8, 24
LINE = 2.3  # thin parts: handles, rings
ROUND = 0.42  # how soft the corners are, in units
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


class Pen:
    """Full shapes and lines with round ends, in units of the grid. `ink=0` cuts out."""

    def __init__(self):
        self.k = SIZE * SS / GRID
        self.im = Image.new("L", (SIZE * SS, SIZE * SS), 0)
        self.d = ImageDraw.Draw(self.im)

    def dot(self, x, y, r, ink=255, ry=None):
        k, ry = self.k, ry or r
        self.d.ellipse([(x - r) * k, (y - ry) * k, (x + r) * k, (y + ry) * k], fill=ink)

    def shape(self, *points, ink=255):
        self.d.polygon([(x * self.k, y * self.k) for x, y in points], fill=ink)

    def line(self, *points, width=LINE, ink=255):
        w = width / 2
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            n = math.hypot(x1 - x0, y1 - y0) or 1
            dx, dy = (y1 - y0) / n * w, (x0 - x1) / n * w
            self.shape((x0 + dx, y0 + dy), (x1 + dx, y1 + dy), (x1 - dx, y1 - dy), (x0 - dx, y0 - dy), ink=ink)
        for x, y in points:
            self.dot(x, y, w, ink)

    def ring(self, x, y, r, width=LINE):
        self.line(*arc(x, y, r, 0, 360), width=width)

    def soften(self):
        """Rounds every corner a little: blur, then cut at the half."""
        self.im = self.im.filter(ImageFilter.GaussianBlur(ROUND * self.k)).point(lambda v: 255 if v >= 128 else 0)


def arc(x, y, r, a, b, ry=None):
    """Points on a circle (or ellipse) from angle a to b; 0 is right, 90 is down."""
    n = max(8, int(abs(b - a) / 3))
    return [(x + r * math.cos(math.radians(a + (b - a) * i / n)),
             y + (ry or r) * math.sin(math.radians(a + (b - a) * i / n))) for i in range(n + 1)]


def curve(p0, p1, p2, p3, n=32):
    """Points on a Bezier curve."""
    pts = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        pts.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d
                         for a, b, c, d in zip(p0, p1, p2, p3)))
    return pts


def turned(points, x, y, deg):
    """Points around (0, 0), turned and moved to (x, y)."""
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    return [(x + px * c - py * s, y + px * s + py * c) for px, py in points]


def box(x0, y0, x1, y1, r):
    """A rectangle with round corners."""
    return (arc(x1 - r, y0 + r, r, -90, 0) + arc(x1 - r, y1 - r, r, 0, 90)
            + arc(x0 + r, y1 - r, r, 90, 180) + arc(x0 + r, y0 + r, r, 180, 270))


def mirror(points):
    """The same points on the other side, in reverse order: left half + mirror(left half) is a closed shape."""
    return [(24 - x, y) for x, y in reversed(points)]


CUT = 1.2  # fine cut-out lines; thinner ones vanish at 18 px


def character(p):  # a bust: head, shoulders and a collar
    p.dot(12, 7.2, 4.8)
    half = [(2.8, 21.8)] + curve((2.8, 18.6), (4.4, 14.2), (8.4, 13.8), (12, 13.8))
    p.shape(*half, *mirror(half))
    collar = curve((7.4, 14.8), (9.2, 18), (11, 18.2), (12, 17.6))
    p.line(*collar, width=CUT, ink=0)
    p.line(*mirror(collar), width=CUT, ink=0)
    p.line((12, 17.6), (12, 21.8), width=CUT, ink=0)


def spellbook(p):  # an open book: two pages with lines of writing
    page = curve((1.2, 4.4), (5, 2.6), (8.6, 3.4), (10.7, 6)) + curve((10.7, 22), (8.6, 19.4), (5, 18.6), (1.2, 20.4))
    p.shape(*page)
    p.shape(*mirror(page))
    for y in (8.8, 12.2, 15.6):
        row = curve((3.6, y - 0.8), (5.6, y - 1.4), (7.2, y - 1), (8.4, y - 0.1))
        p.line(*row, width=CUT, ink=0)
        p.line(*mirror(row), width=CUT, ink=0)


def star(x, y, r, inner):
    return [(x + (inner if i % 2 else r) * math.sin(math.radians(i * 36)),
             y - (inner if i % 2 else r) * math.cos(math.radians(i * 36))) for i in range(10)]


def talents(p):  # a star with a small star cut out
    p.shape(*star(12, 13, 11.8, 5.5))
    p.shape(*star(12, 13, 4.6, 2.1), ink=0)


def hammer(p, x, y, size=1, ink=255):
    """A hammer, its handle down to the left; (x, y) is the middle of the head."""
    p.shape(*turned([(a * size, b * size) for a, b in box(-7.6, -4, 7.6, 4, 1)], x, y, 45), ink=ink)
    p.shape(*turned([(a * size, b * size) for a, b in box(-2, 0, 2, 17, 1.6)], x, y, 45), ink=ink)


def professions(p):  # a hammer
    hammer(p, 14.6, 9.4)


def professions_micro(p):  # the hammer with a band cut into its head
    hammer(p, 14.6, 9.4)
    p.line(*turned([(-3.6, -4.6), (-3.6, 4.6)], 14.6, 9.4, 45), width=CUT, ink=0)


def achievements(p):  # a cup
    for side in (0, 1):
        handle = curve((8, 5), (1.2, 4.2), (1.2, 12), (9, 12.2))
        p.line(*(mirror(handle) if side else handle), width=2.2)
    half = curve((12, 15.8), (8.6, 15.8), (6, 12), (6, 2.2))
    p.shape(*half, *mirror(half))
    p.shape((10.4, 14), (13.6, 14), (13.6, 19), (10.4, 19))
    p.shape(*box(6.4, 18.2, 17.6, 21.8, 1))
    p.shape(*star(12, 8.2, 3.6, 1.6), ink=0)


def legacy(p):  # a crown, a gap over its band
    p.shape((3.6, 15.4), (1.6, 5.4), (7.6, 9.6), (12, 2), (16.4, 9.6), (22.4, 5.4), (20.4, 15.4))
    p.shape(*box(3.6, 17.5, 20.4, 21.4, 0.8))


def legacy_micro(p):  # the crown with three stones cut into its band
    legacy(p)
    for x in (7.6, 12, 16.4):
        p.dot(x, 19.45, 0.95, 0)


def quest(p):  # a page with a folded corner and an exclamation mark
    p.shape(*([(14.4, 1.8), (20.2, 7.6)] + arc(18.2, 20.2, 2, 0, 90) + arc(5.8, 20.2, 2, 90, 180) + arc(5.8, 3.8, 2, 180, 270)))
    p.line((14.4, 2.4), (14.4, 7.6), (19.6, 7.6), width=CUT, ink=0)
    p.shape((10.4, 7), (13.6, 7), (13.2, 14), (10.8, 14), ink=0)
    p.dot(12, 17.6, 1.7, 0)


def housing(p):  # a house
    p.shape((16.4, 2.4), (19.8, 2.4), (19.8, 10), (16.4, 10))
    p.shape((12, 1.8), (23, 12.4), (20, 12.4), (20, 21.6), (4, 21.6), (4, 12.4), (1, 12.4))
    p.shape((9.7, 23), (9.7, 15.4), (14.3, 15.4), (14.3, 23), ink=0)
    p.dot(12, 10.6, 1.7, 0)  # a round window


def guild(p):  # a banner on its pole
    p.shape(*box(2, 1.8, 22, 5, 1.4))
    p.shape((4.4, 4), (19.6, 4), (19.6, 22.2), (12, 17.6), (4.4, 22.2))
    p.shape(*star(12, 11.2, 4, 1.8), ink=0)


def groupfinder(p):  # an eye
    half = curve((0.6, 12), (4.4, 6), (7.8, 4), (12, 4))
    p.shape(*half, *mirror(half), *[(x, 24 - y) for x, y in half + mirror(half)][::-1])
    p.dot(12, 12, 5.3, 0)
    p.dot(12, 12, 3.3)
    p.dot(13.3, 10.7, 1.1, 0)  # a light in the pupil


def collections(p):  # a paw: mounts and pets
    half = curve((12, 11.2), (8.6, 11.2), (7.4, 14.6), (5.4, 16.6)) + curve((5.4, 16.6), (3.4, 19), (5.6, 22.6), (9, 21.4)) + [(12, 20.8)]
    p.shape(*half, *mirror(half))
    for x in (8.5, 15.5):
        p.dot(x, 5.6, 2.5, ry=3.6)
    for x in (3.6, 20.4):
        p.dot(x, 11, 2.3, ry=3.1)


def adventures(p):  # a compass
    p.dot(12, 12, 10.2)
    p.shape((18.6, 5.4), (15, 15), (5.4, 18.6), (9, 9), ink=0)
    p.shape((18.6, 5.4), (14.2, 14.2), (9.8, 9.8))  # the needle's north half stays full
    p.dot(12, 12, 1.5, 0)
    for a in (0, 90, 180, 270):  # four marks on the rim
        p.line(*turned([(0, -9.6), (0, -8.2)], 12, 12, a), width=CUT, ink=0)


def helping(p):  # a question mark in a full circle
    p.dot(12, 12, 10.2)
    p.line(*(arc(12, 9.2, 3, 185, 385) + [(12, 12.6), (12, 13.4)]), width=2.5, ink=0)
    p.dot(12, 17.4, 1.6, 0)


def shop(p):  # a shopping bag, its handle in front
    p.line((7.8, 8), *arc(12, 6.2, 4.2, 180, 360), (16.2, 8), width=2.4)
    p.shape(*([(4, 7.8), (20, 7.8)] + arc(19.6, 19.6, 2.4, 0, 90) + arc(4.4, 19.6, 2.4, 90, 180)))
    p.line((7.8, 11.4), *arc(12, 12, 4.2, 0, 180)[::-1], (16.2, 11.4), width=1.8, ink=0)


def gamemenu(p):  # a cogwheel
    p.dot(12, 12, 7.8)
    for i in range(8):
        p.shape(*turned([(-2.4, -7), (-1.7, -10.8), (1.7, -10.8), (2.4, -7)], 12, 12, i * 45))
    p.dot(12, 12, 4.4, 0)
    p.dot(12, 12, 2.2)  # the hub


def unknown(p):  # four tiles: a button this addon does not know yet
    for x in (2.6, 13.1):
        for y in (2.6, 13.1):
            p.shape(*box(x, y, x + 8.3, y + 8.3, 1.8))


SHAPES = {"character": character, "professions": professions_micro, "spellbook": spellbook, "talents": talents,
          "achievements": achievements, "legacy": legacy_micro, "quest": quest, "housing": housing, "guild": guild,
          "groupfinder": groupfinder, "collections": collections, "adventures": adventures, "help": helping,
          "shop": shop, "gamemenu": gamemenu, "unknown": unknown}


def small(im, size):
    """Scaled down for the file. Large files are a little softer: the game shrinks them roughly."""
    return im.resize((size, size), Image.BOX).filter(ImageFilter.GaussianBlur(0.7 if size > 32 else 0))


def draw(fn):
    p = Pen()
    fn(p)
    p.soften()
    return small(p.im, SIZE)


def soft(size, inner):
    """A round spot; full up to `inner` (share of the radius), then fading out."""
    y, x = np.mgrid[0:size, 0:size] + 0.5 - size / 2
    d = np.clip((np.hypot(x, y) / (size / 2 - 1) - inner) / (1 - inner), 0, 1)
    return Image.fromarray(np.round(255 * (1 - d) ** 2 * (1 + 2 * d)).astype(np.uint8))


EDGE, EDGE_ALPHA = 1.1, 0.8  # width (units) and strength of the dark rim around a sign


def rim(fn):
    """The sign's coverage, and the same grown by EDGE: the place of its dark rim."""
    p = Pen()
    fn(p)
    p.soften()
    grown = p.im.filter(ImageFilter.GaussianBlur(EDGE * p.k * 0.6)).point(lambda v: 255 if v >= 28 else 0)
    return small(p.im, SIZE), small(grown, SIZE)


def save(name, im, grown=None):
    """White with the sign as alpha. With `grown`: a dark rim around it, so it reads without a plate.
    The game tints by multiplying, so the white part takes the ink and the rim stays dark."""
    a = np.asarray(im)
    bgra = np.full(a.shape + (4,), 255, np.uint8)
    bgra[..., 3] = a
    if grown is not None:
        alpha = np.maximum(a, np.round(np.asarray(grown) * EDGE_ALPHA)).astype(np.uint8)
        white = np.where(alpha > 0, np.round(255.0 * a / np.maximum(alpha, 1)), 0).astype(np.uint8)
        bgra[..., 0], bgra[..., 1], bgra[..., 2], bgra[..., 3] = white, white, white, alpha
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, a.shape[1], a.shape[0], 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())


if __name__ == "__main__":
    for name, fn in SHAPES.items():
        save("micro-" + name + ".tga", *rim(fn))
    save("micro-glow.tga", soft(64, 0))    # the calm light behind a sign
    save("micro-dot.tga", soft(16, 0.75))  # something new
