#!/usr/bin/env python3
"""Draws the signs of the micro menu (white, alpha only) as 32-bit TGA. All drawings are our own.

One family: a grid of 24 units, one line width (small details a little finer), round ends and corners, the drawing fills 2 to 22.
Drawn eight times as large and scaled down, so the edges are smooth. Run after changing a shape.
With --sheet PATH it also writes a preview: every sign at 20 and 40 px, at rest, gold and locked.
The preview shrinks the files the way the game does (no smaller copies of a texture).
"""
import math
import pathlib
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw

SIZE, SS, GRID = 64, 8, 24
LINE = 2.3  # about 2 px where the sign is 20 px large
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


class Pen:
    """Lines with round ends and corners, in units of the grid."""

    def __init__(self):
        self.k = SIZE * SS / GRID
        self.im = Image.new("L", (SIZE * SS, SIZE * SS), 0)
        self.d = ImageDraw.Draw(self.im)

    def dot(self, x, y, r, fill=255):
        k = self.k
        self.d.ellipse([(x - r) * k, (y - r) * k, (x + r) * k, (y + r) * k], fill=fill)

    def line(self, *points, close=False, width=LINE):
        if close:
            points = points + points[:1]
        w = width * self.k / 2
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            x0, y0, x1, y1 = (v * self.k for v in (x0, y0, x1, y1))
            n = math.hypot(x1 - x0, y1 - y0) or 1
            dx, dy = (y1 - y0) / n * w, (x0 - x1) / n * w
            self.d.polygon([(x0 + dx, y0 + dy), (x1 + dx, y1 + dy), (x1 - dx, y1 - dy), (x0 - dx, y0 - dy)], fill=255)
        for x, y in points:
            self.dot(x, y, width / 2)

    def ring(self, x, y, r):
        self.line(*arc(x, y, r, 0, 360))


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


def character(p):  # a bust: head and shoulders
    p.ring(12, 7.2, 4.1)
    p.line(*(curve((3.6, 20.8), (3.6, 16.6), (7, 14.6), (12, 14.6)) + curve((12, 14.6), (17, 14.6), (20.4, 16.6), (20.4, 20.8))),
           close=True)


def spellbook(p):  # an open book, two lines on each page
    left = curve((12, 6.2), (9.6, 4.2), (6, 3.5), (2.8, 3.8)) + curve((2.8, 18), (6, 17.7), (9.6, 18.4), (12, 20.4))
    p.line(*left)
    p.line(*[(24 - x, y) for x, y in left])
    p.line((12, 6.2), (12, 20.4))
    for y in (8.6, 12.6):
        p.line((6.2, y), (8.6, y + 0.7), width=1.7)
        p.line((17.8, y), (15.4, y + 0.7), width=1.7)


def talents(p):  # a star
    pts = []
    for i in range(10):
        r, a = 5 if i % 2 else 10, math.radians(i * 36 - 90)
        pts.append((12 + r * math.cos(a), 12.9 + r * math.sin(a)))
    p.line(*pts, close=True)


def professions(p):  # a hammer
    p.line((3.6, 20.4), (12, 12))
    p.line(*turned(box(-7, -3.4, 7, 3.4, 1), 14.6, 9.4, 45), close=True)


def achievements(p):  # a cup
    p.line(*([(6.8, 3.4), (17.2, 3.4)] + curve((17.2, 8), (17.2, 12.4), (14.6, 14.6), (12, 14.6))
             + curve((12, 14.6), (9.4, 14.6), (6.8, 12.4), (6.8, 8))), close=True)
    p.line(*curve((6.8, 5.6), (1.6, 5.2), (1.8, 11.4), (7.8, 11.6)))
    p.line(*curve((17.2, 5.6), (22.4, 5.2), (22.2, 11.4), (16.2, 11.6)))
    p.line((12, 14.6), (12, 20.6))
    p.line((7.6, 20.6), (16.4, 20.6))


def legacy(p):  # a crown
    p.line((4.6, 20), (2.9, 7.4), (8, 11.8), (12, 4), (16, 11.8), (21.1, 7.4), (19.4, 20), close=True)
    p.line((4.2, 15.6), (19.8, 15.6), width=1.9)


def quest(p):  # a page with an exclamation mark
    p.line(*([(14.6, 3.2), (19.2, 7.8)] + arc(17.4, 19, 1.8, 0, 90) + arc(6.6, 19, 1.8, 90, 180)
             + arc(6.6, 5, 1.8, 180, 270)), close=True)
    p.line((12, 8.4), (12, 12.8))
    p.dot(12, 16.6, 1.4)


def housing(p):  # a house
    p.line((2.8, 11.6), (12, 3.4), (21.2, 11.6))
    p.line((5.4, 10), (5.4, 20.6), (18.6, 20.6), (18.6, 10))
    p.line((9.6, 20.6), (9.6, 14.8), (14.4, 14.8), (14.4, 20.6))


def guild(p):  # a banner on its pole
    p.line((3.4, 3.4), (20.6, 3.4))
    p.line((6, 3.4), (6, 20.8), (12, 16.4), (18, 20.8), (18, 3.4))
    p.dot(12, 9.8, 1.9)


def groupfinder(p):  # an eye under its lid
    p.line(*(curve((2.4, 13), (6.4, 6.6), (17.6, 6.6), (21.6, 13)) + curve((21.6, 13), (17.6, 19.4), (6.4, 19.4), (2.4, 13))))
    p.dot(12, 13, 2.6)
    p.line(*curve((4.6, 6.6), (8.6, 3.2), (15.4, 3.2), (19.4, 6.6)))


def collections(p):  # a horseshoe, open at the bottom
    p.line(*(arc(12, 12, 9.4, 155, 385) + [(19.2, 20.8), (14.7, 20.8)] + arc(12, 12, 3.8, 405, 135)
             + [(9.3, 20.8), (4.8, 20.8)]), close=True)


def adventures(p):  # a compass
    p.ring(12, 12, 9.4)
    p.line((16, 8), (13.4, 13.4), (8, 16), (10.6, 10.6), close=True, width=1.9)


def helping(p):  # a question mark in a circle
    p.ring(12, 12, 9.4)
    p.line(*(arc(12, 9.5, 2.7, 190, 390) + [(12, 12.4), (12, 13.4)]))
    p.dot(12, 17, 1.35)


def shop(p):  # a shopping bag
    p.line(*([(5, 8), (19, 8)] + arc(18.6, 19, 1.8, 0, 90) + arc(5.4, 19, 1.8, 90, 180)), close=True)
    p.line(*([(8.2, 11.8)] + arc(12, 6.8, 3.8, 180, 360) + [(15.8, 11.8)]))


def gamemenu(p):  # a cogwheel
    pts = []
    for i in range(8):
        for deg, r in ((-14.5, 7.1), (-9, 9.6), (9, 9.6), (14.5, 7.1)):
            a = math.radians(i * 45 + deg)
            pts.append((12 + r * math.cos(a), 12 + r * math.sin(a)))
    p.line(*pts, close=True)
    p.ring(12, 12, 2.9)


def unknown(p):  # four tiles: a button this addon does not know yet
    for x in (3.8, 13.8):
        for y in (3.8, 13.8):
            p.line(*box(x, y, x + 6.4, y + 6.4, 1.4), close=True)


SHAPES = {"character": character, "professions": professions, "spellbook": spellbook, "talents": talents,
          "achievements": achievements, "legacy": legacy, "quest": quest, "housing": housing, "guild": guild,
          "groupfinder": groupfinder, "collections": collections, "adventures": adventures, "help": helping,
          "shop": shop, "gamemenu": gamemenu, "unknown": unknown}


def draw(fn):
    p = Pen()
    fn(p)
    return p.im.resize((SIZE, SIZE), Image.BOX)


def soft(size, inner):
    """A round spot; full up to `inner` (share of the radius), then fading out."""
    y, x = np.mgrid[0:size, 0:size] + 0.5 - size / 2
    d = np.clip((np.hypot(x, y) / (size / 2 - 1) - inner) / (1 - inner), 0, 1)
    return Image.fromarray(np.round(255 * (1 - d) ** 2 * (1 + 2 * d)).astype(np.uint8))


def save(name, im):
    a = np.asarray(im)
    bgra = np.full(a.shape + (4,), 255, np.uint8)
    bgra[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, a.shape[1], a.shape[0], 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())


def shown(im, size):
    """The picture as the game shows it: each screen pixel mixes the four nearest pixels of the file."""
    a = np.pad(np.asarray(im, float), 1)
    c = (np.arange(size) + 0.5) * im.size[0] / size + 0.5
    i = c.astype(int)
    f = c - i
    rows = a[i] * (1 - f)[:, None] + a[i + 1] * f[:, None]
    return Image.fromarray(np.round(rows[:, i] * (1 - f) + rows[:, i + 1] * f).astype(np.uint8))


def sheet(path):
    inks = ((217, 205, 187), (224, 166, 74), (160, 141, 116))  # inkSoft, gold, dimmer
    pics = [draw(fn) for fn in SHAPES.values()]
    cell = 52
    # On top the small sizes as they are, below the 20 px row four times as large.
    im = Image.new("RGB", (cell * len(pics), 40 * 3 + 56 * 3 + 100), (26, 18, 11))
    for col, pic in enumerate(pics):
        y = 0
        for size, high in ((20, 40), (40, 56)):
            for n, ink in enumerate(inks):
                a = shown(pic, size)
                if n == 2:
                    a = a.point(lambda v: v * 0.7)
                im.paste(Image.new("RGB", a.size, ink), (col * cell + (cell - size) // 2, y + (high - size) // 2), a)
                y += high
    im = im.crop((0, 0, im.size[0], 40 * 3 + 56 * 3))
    im = im.resize((im.size[0] * 2, im.size[1] * 2), Image.NEAREST)
    im.save(path)


if __name__ == "__main__":
    for name, fn in SHAPES.items():
        save("micro-" + name + ".tga", draw(fn))
    save("micro-glow.tga", soft(64, 0))    # the calm light behind a sign
    save("micro-dot.tga", soft(16, 0.75))  # something new
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
