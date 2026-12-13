#!/usr/bin/env python3
"""Renders the symbols of the settings rail (white, alpha only) as 32-bit TGA, 64 x 64.
Own drawings (gear, bars, compass, window, screen, magnifying glass, calendar sheet), one family: the same stroke, round ends, the same
optical size. Shown at 22 px, so nothing here is finer than the stroke. Run after changing a shape."""
import math
import pathlib
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE, SS = 64, 8
N = SIZE * SS
STROKE = 0.09   # of the box: 2 px at 22 px
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


def canvas():
    im = Image.new("L", (N, N), 0)
    return im, ImageDraw.Draw(im)


def p(v):
    return v * N


def disc(d, x, y, r, fill=255):
    d.ellipse([p(x - r), p(y - r), p(x + r), p(y + r)], fill=fill)


def ring(d, x, y, r, w=STROKE):
    """A circle line: r is the middle of the stroke."""
    disc(d, x, y, r + w / 2)
    disc(d, x, y, r - w / 2, 0)


def line(d, x0, y0, x1, y1, w=STROKE):
    """A line with round ends."""
    d.line([(p(x0), p(y0)), (p(x1), p(y1))], fill=255, width=round(p(w)))
    disc(d, x0, y0, w / 2)
    disc(d, x1, y1, w / 2)


def soften(im, r):
    """Rounds every corner by about r (of the box)."""
    return im.filter(ImageFilter.GaussianBlur(p(r))).point(lambda v: 255 if v >= 128 else 0)


def save(name, im):
    a = np.asarray(im.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)
    bgra = np.zeros((SIZE, SIZE, 4), np.uint8)
    bgra[..., :3] = 255
    bgra[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())


def gear():
    """Eight teeth on a ring."""
    im, d = canvas()
    c = 0.5
    r0, r1, w0, w1 = 0.26, 0.445, 0.085, 0.06
    for i in range(8):
        a = i * math.pi / 4
        dx, dy = math.cos(a), math.sin(a)
        nx, ny = -dy, dx
        d.polygon([(p(c + dx * r0 + nx * w0), p(c + dy * r0 + ny * w0)), (p(c + dx * r1 + nx * w1), p(c + dy * r1 + ny * w1)),
                   (p(c + dx * r1 - nx * w1), p(c + dy * r1 - ny * w1)), (p(c + dx * r0 - nx * w0), p(c + dy * r0 - ny * w0))],
                  fill=255)
    disc(d, c, c, 0.335)
    im = soften(im, 0.012)
    disc(ImageDraw.Draw(im), c, c, 0.335 - STROKE * 1.9, 0)
    return im


def bars():
    """Three bars of a meter, falling in length."""
    im, d = canvas()
    w = STROKE * 1.25
    for y, x1 in ((0.26, 0.86), (0.50, 0.64), (0.74, 0.42)):
        line(d, 0.14, y, x1, y, w)
    return im


def compass():
    """A ring with a needle to the north-east."""
    im, d = canvas()
    c = 0.5
    ring(d, c, c, 0.40)
    a = -math.pi / 4
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    length, w = 0.255, 0.10
    needle, nd = canvas()
    nd.polygon([(p(c + dx * length), p(c + dy * length)), (p(c + nx * w), p(c + ny * w)),
                (p(c - dx * length), p(c - dy * length)), (p(c - nx * w), p(c - ny * w))], fill=255)
    im.paste(255, (0, 0), soften(needle, 0.01))
    return im


def window():
    """A window: a frame with a full title bar."""
    im, d = canvas()
    x0, y0, x1, y1, r = 0.085, 0.16, 0.915, 0.84, 0.11
    d.rounded_rectangle([p(x0), p(y0), p(x1), p(y1)], radius=p(r), fill=255)
    s = STROKE
    d.rounded_rectangle([p(x0 + s), p(y0 + 0.21), p(x1 - s), p(y1 - s)], radius=p(r - s), fill=0)
    d.rectangle([p(x0 + s), p(y0 + 0.21), p(x1 - s), p(y0 + 0.28)], fill=0)
    return im


def screen():
    """A screen with two parts on it: the overview."""
    im, d = canvas()
    x0, y0, x1, y1, r = 0.085, 0.16, 0.915, 0.84, 0.11
    d.rounded_rectangle([p(x0), p(y0), p(x1), p(y1)], radius=p(r), fill=255)
    s = STROKE
    d.rounded_rectangle([p(x0 + s), p(y0 + s), p(x1 - s), p(y1 - s)], radius=p(r - s), fill=0)
    d.rounded_rectangle([p(0.60), p(0.32), p(0.75), p(0.47)], radius=p(0.03), fill=255)
    d.rounded_rectangle([p(0.32), p(0.60), p(0.68), p(0.69)], radius=p(0.03), fill=255)
    return im


def search():
    """A magnifying glass: the minimap's tracking menu."""
    im, d = canvas()
    ring(d, 0.41, 0.41, 0.27, STROKE * 1.15)
    line(d, 0.63, 0.63, 0.86, 0.86, STROKE * 1.5)
    return im


def calendar():
    """A calendar sheet: a frame with a full top bar and two rings; the day number goes inside."""
    im, d = canvas()
    x0, y0, x1, y1, r = 0.10, 0.17, 0.90, 0.90, 0.11
    d.rounded_rectangle([p(x0), p(y0), p(x1), p(y1)], radius=p(r), fill=255)
    s = STROKE
    d.rounded_rectangle([p(x0 + s), p(y0 + 0.20), p(x1 - s), p(y1 - s)], radius=p(r - s), fill=0)
    d.rectangle([p(x0 + s), p(y0 + 0.20), p(x1 - s), p(y0 + 0.27)], fill=0)
    for x in (0.32, 0.68):
        line(d, x, 0.08, x, 0.22, s * 1.1)
    return im


def look():
    """A circle, one half full: light and dark, the look."""
    im, d = canvas()
    ring(d, 0.5, 0.5, 0.36)
    d.pieslice([p(0.14), p(0.14), p(0.86), p(0.86)], 90, 270, fill=255)
    return im


def profile():
    """A head over shoulders: a profile."""
    im, d = canvas()
    disc(d, 0.5, 0.32, 0.17)
    d.pieslice([p(0.16), p(0.56), p(0.84), p(1.24)], 180, 360, fill=255)
    return im


if __name__ == "__main__":
    for name, fn in (("gear", gear), ("bars", bars), ("compass", compass), ("window", window), ("screen", screen),
                     ("search", search), ("calendar", calendar), ("look", look), ("profile", profile)):
        save("nav-%s.tga" % name, fn())
    print("wrote nav-*.tga")
