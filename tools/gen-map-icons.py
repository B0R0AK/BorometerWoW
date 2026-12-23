#!/usr/bin/env python3
"""Renders the symbols of the known places on the world map (white, alpha only) as 32-bit TGA,
32 x 32: the game shrinks addon textures without mip levels, so a file may be at most about twice
the size it is shown at (12 to 18 px). Own drawings (gate, keep, arrow, wing, ship, portal, ankh), one family: full shapes,
soft corners, the same optical size. They are shown at 8 to 16 px, so no part is thinner than an
eighth of the box. Run after changing a shape.
With --sheet PATH it also writes a preview of all symbols on dark plates."""
import math
import pathlib
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE, SS = 32, 16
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


def save64(name, im):
    """Writes a large drawing as a white 64 x 64 picture."""
    size = 64
    a = np.asarray(im.resize((size, size), Image.LANCZOS))
    bgra = np.zeros((size, size, 4), np.uint8)
    bgra[..., :3] = 255
    bgra[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())


def round_tile(ring):
    """A circle that fills its box: the round tile (Theme:Plate with round = true). `ring`: only the edge."""
    n = 64 * SS
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    d.ellipse([0, 0, n - 1, n - 1], fill=255)
    if ring:
        w = 2.5 * SS
        d.ellipse([w, w, n - 1 - w, n - 1 - w], fill=0)
    return im


def search_arc():
    """The running arc of the group finder eye: a third of a circle from the top, with round ends.
    One empty pixel all around keeps the edge smooth while the game turns the picture."""
    n = 64 * SS
    im = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(im)
    edge, w = SS, 4.8 * SS  # 3 px wide at the size it is shown at (40)
    d.arc([edge, edge, n - 1 - edge, n - 1 - edge], -90, 30, fill=255, width=round(w))
    r = n / 2 - edge - w / 2
    for deg in (-90, 30):
        x, y = n / 2 + r * math.cos(math.radians(deg)), n / 2 + r * math.sin(math.radians(deg))
        d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=255)
    return im


def arch(d, cx, base, w, h, fill):
    """A doorway: a rectangle with a round top."""
    r = w / 2
    d.rectangle([p(cx - r), p(base - h + r), p(cx + r), p(base)], fill=fill)
    d.ellipse([p(cx - r), p(base - h), p(cx + r), p(base - h + w)], fill=fill)


def dungeon():
    """A cave gate: one heavy arch with a dark doorway, standing on a sill."""
    im, d = canvas()
    arch(d, 0.5, 0.82, 0.80, 0.74, 255)
    arch(d, 0.5, 0.82, 0.36, 0.50, 0)
    box(d, 0.04, 0.80, 0.96, 0.93)
    return soften(im)


def raid():
    """A keep: one wall with three merlons and a gate. No towers: they closed up at 12 px."""
    im, d = canvas()
    box(d, 0.10, 0.36, 0.90, 0.92)
    for mx in (0.10, 0.39, 0.68):
        box(d, mx, 0.10, mx + 0.22, 0.38)
    arch(d, 0.5, 0.92, 0.30, 0.38, 0)
    return soften(im)


def both():
    """Dungeons and raids at one place: the keep over a sill of two steps."""
    im, d = canvas()
    box(d, 0.16, 0.30, 0.84, 0.66)
    for mx in (0.16, 0.41, 0.66):
        box(d, mx, 0.08, mx + 0.18, 0.32)
    arch(d, 0.5, 0.66, 0.24, 0.26, 0)
    box(d, 0.04, 0.72, 0.96, 0.82)
    box(d, 0.20, 0.86, 0.80, 0.95)
    return soften(im)


def arrow():
    """A way on: one heavy arrow pointing up. The map turns it, so it is centred on the box."""
    im, d = canvas()
    d.polygon(pts((0.5, 0.06), (0.92, 0.52), (0.66, 0.52), (0.66, 0.94), (0.34, 0.94), (0.34, 0.52), (0.08, 0.52)),
              fill=255)
    return soften(im, 0.03)


def flight():
    """A flight point: a boot (shaft, foot, toe to the right) with a wing of three feathers at the heel."""
    im, d = canvas()
    # Boot: shaft on the right half, foot pointing right.
    box(d, 0.50, 0.14, 0.76, 0.74)
    d.polygon(pts((0.50, 0.58), (0.84, 0.58), (0.97, 0.72), (0.97, 0.90), (0.50, 0.90)), fill=255)
    # Wing: feathers swept up and back from the heel, the top one longest.
    for (x1, y1), w in (((0.05, 0.12), 0.15), ((0.07, 0.36), 0.14), ((0.14, 0.58), 0.13)):
        line(d, 0.46, y1 + 0.20, x1, y1, w)
    return soften(im, 0.02)


def boat():
    """A ship: a hull under one tall sail and a small one; the gap between them is the mast."""
    im, d = canvas()
    d.polygon(pts((0.03, 0.66), (0.97, 0.66), (0.78, 0.92), (0.22, 0.92)), fill=255)
    d.polygon(pts((0.56, 0.06), (0.56, 0.58), (0.94, 0.58)), fill=255)
    d.polygon(pts((0.44, 0.26), (0.44, 0.58), (0.14, 0.58)), fill=255)
    return soften(im, 0.02)


def zeppelin():
    """A zeppelin: a long hull with a tail fin, a small gondola hanging under it."""
    im, d = canvas()
    d.ellipse([p(0.08), p(0.12), p(0.99), p(0.64)], fill=255)
    d.polygon(pts((0.01, 0.10), (0.26, 0.30), (0.26, 0.46), (0.01, 0.66)), fill=255)
    box(d, 0.42, 0.80, 0.74, 0.94)
    for x in (0.46, 0.64):
        box(d, x, 0.60, x + 0.06, 0.82)
    return soften(im, 0.02)


def portal():
    """A portal: a heavy standing ring round a full core."""
    im, d = canvas()
    d.ellipse([p(0.14), p(0.05), p(0.86), p(0.95)], fill=255)
    d.ellipse([p(0.29), p(0.21), p(0.71), p(0.79)], fill=0)
    d.ellipse([p(0.41), p(0.36), p(0.59), p(0.64)], fill=255)
    return im


def spirit():
    """A spirit healer: an ankh, heavy enough for the smallest mark."""
    im, d = canvas()
    d.ellipse([p(0.26), p(0.03), p(0.74), p(0.53)], fill=255)
    d.ellipse([p(0.41), p(0.17), p(0.59), p(0.40)], fill=0)
    box(d, 0.41, 0.46, 0.59, 0.97)
    box(d, 0.14, 0.54, 0.86, 0.71)
    return soften(im)


def leave():
    """Leaving a vehicle: an open door frame on the left, an arrow going out to the right."""
    im, d = canvas()
    w = 0.1
    line(d, 0.44, 0.14, 0.16, 0.14, w)
    line(d, 0.16, 0.14, 0.16, 0.86, w)
    line(d, 0.16, 0.86, 0.44, 0.86, w)
    line(d, 0.40, 0.5, 0.88, 0.5, w)
    line(d, 0.66, 0.28, 0.88, 0.5, w)
    line(d, 0.66, 0.72, 0.88, 0.5, w)
    return im


def sign_eye():
    """Looking for a group: a round eye, two arcs and an iris ring."""
    im, d = canvas()
    w = round(p(0.07))
    d.arc([p(0.0833), p(0.2), p(0.9167), p(1.0333)], 196.26, 343.74, fill=255, width=w)
    d.arc([p(0.0833), p(-0.0333), p(0.9167), p(0.8)], 16.26, 163.74, fill=255, width=w)
    disc(d, 0.13, 0.5, 0.035)
    disc(d, 0.87, 0.5, 0.035)
    disc(d, 0.5, 0.5, 0.165)
    disc(d, 0.5, 0.5, 0.085, fill=0)
    return im


def sign_mail():
    """New mail: a closed envelope, the outline and the edge of the flap."""
    im, d = canvas()
    w = 0.1
    d.rounded_rectangle([p(0.06), p(0.18), p(0.94), p(0.82)], radius=p(0.08), fill=255)
    d.rectangle([p(0.06 + w), p(0.18 + w), p(0.94 - w), p(0.82 - w)], fill=0)
    line(d, 0.13, 0.25, 0.5, 0.56, w)
    line(d, 0.5, 0.56, 0.87, 0.25, w)
    return im


def sign_hammer():
    """Crafting orders: a hammer, the handle going down to the left."""
    im, d = canvas()
    line(d, 0.18, 0.84, 0.56, 0.44, 0.13)
    d.line(pts((0.36, 0.14), (0.86, 0.62)), fill=255, width=round(p(0.27)))
    return soften(im, 0.02)


def sign_left():
    """Page back: a chevron pointing left. Mirrored in the game for "forward"."""
    im, d = canvas()
    line(d, 0.60, 0.22, 0.34, 0.5, 0.11)
    line(d, 0.34, 0.5, 0.60, 0.78, 0.11)
    return im


def sign_down():
    """Opens a menu: a chevron pointing down."""
    im, d = canvas()
    line(d, 0.22, 0.38, 0.5, 0.64, 0.11)
    line(d, 0.5, 0.64, 0.78, 0.38, 0.11)
    return im


def sign_max():
    """Make the window larger: an arrow up and to the right, out of a corner."""
    im, d = canvas()
    w = 0.1
    line(d, 0.44, 0.56, 0.80, 0.20, w)
    line(d, 0.52, 0.20, 0.80, 0.20, w)
    line(d, 0.80, 0.20, 0.80, 0.48, w)
    line(d, 0.20, 0.44, 0.20, 0.80, w)
    line(d, 0.20, 0.80, 0.56, 0.80, w)
    return im


def sign_min():
    """Make the window smaller: the same arrow pointing back into the corner."""
    im, d = canvas()
    w = 0.1
    line(d, 0.80, 0.20, 0.46, 0.54, w)
    line(d, 0.46, 0.30, 0.46, 0.54, w)
    line(d, 0.46, 0.54, 0.70, 0.54, w)
    line(d, 0.20, 0.44, 0.20, 0.80, w)
    line(d, 0.20, 0.80, 0.56, 0.80, w)
    return im


SHAPES = {"dungeon": dungeon, "raid": raid, "both": both, "arrow": arrow, "flight": flight, "boat": boat,
          "zeppelin": zeppelin,
          "portal": portal, "spirit": spirit}


def sheet(path):
    """Preview: large, and at the sizes of the map (bilinear, like the game)."""
    cell, n, zoom = 96, len(SHAPES), 4
    im = Image.new("RGB", (cell * n, cell * 3), (96, 78, 48))
    d = ImageDraw.Draw(im)
    for i, (name, fn) in enumerate(SHAPES.items()):
        tex = Image.fromarray(small(fn()))
        for row, size in enumerate((64, 18, 12)):
            a = tex.resize((size, size), Image.LANCZOS if size > SIZE else Image.BILINEAR)
            if row:
                a = a.resize((size * zoom, size * zoom), Image.NEAREST)
            w = a.size[0]
            cx, cy = i * cell + cell // 2, row * cell + cell // 2
            r = int(w * 0.70)
            d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=(12, 8, 4), outline=(120, 128, 134))
            im.paste(Image.new("RGB", a.size, (244, 236, 225)), (cx - w // 2, cy - w // 2), a)
    im.save(path)


if __name__ == "__main__":
    for name, fn in SHAPES.items():
        save("map-" + name + ".tga", fn())
    for name, fn in {"left": sign_left, "down": sign_down, "max": sign_max, "min": sign_min, "eye": sign_eye,
                     "mail": sign_mail, "hammer": sign_hammer}.items():
        save("sign-" + name + ".tga", fn())  # small signs on buttons (Skin.SignButton)
    save64("disc.tga", round_tile(False))
    save64("disc-ring.tga", round_tile(True))
    save64("search-arc.tga", search_arc())  # Skins/QueueStatus.lua
    save("leave.tga", leave())  # the button for leaving a vehicle (Skins/VehicleLeave.lua)
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
