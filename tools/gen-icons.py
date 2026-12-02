#!/usr/bin/env python3
"""Renders the symbols of the settings rail (white, alpha only) as 32-bit TGA, 64 x 64.
Own drawings (gear, bars, compass, window); run after changing a shape."""
import math
import pathlib
import struct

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


def save(name, im):
    a = np.asarray(im.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)
    bgra = np.zeros((SIZE, SIZE, 4), np.uint8)
    bgra[..., :3] = 255
    bgra[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())


def gear():
    im, d = canvas()
    c = N / 2
    for i in range(8):
        a = i * math.pi / 4
        dx, dy = math.cos(a), math.sin(a)
        nx, ny = -dy, dx
        r0, r1, w = p(0.22), p(0.40), p(0.075)
        d.polygon([(c + dx * r0 + nx * w, c + dy * r0 + ny * w), (c + dx * r1 + nx * w * 0.8, c + dy * r1 + ny * w * 0.8),
                   (c + dx * r1 - nx * w * 0.8, c + dy * r1 - ny * w * 0.8), (c + dx * r0 - nx * w, c + dy * r0 - ny * w)], fill=255)
    d.ellipse([c - p(0.30), c - p(0.30), c + p(0.30), c + p(0.30)], fill=255)
    d.ellipse([c - p(0.13), c - p(0.13), c + p(0.13), c + p(0.13)], fill=0)
    return im


def bars():
    im, d = canvas()
    h = p(0.13)
    for i, w in enumerate((0.76, 0.54, 0.34)):
        y = p(0.20 + i * 0.235)
        d.rounded_rectangle([p(0.12), y, p(0.12 + w), y + h], radius=h / 2.6, fill=255)
    return im


def compass():
    im, d = canvas()
    c = N / 2
    d.ellipse([p(0.10), p(0.10), p(0.90), p(0.90)], outline=255, width=int(p(0.075)))
    a = -math.pi / 4
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    L, w = p(0.25), p(0.085)
    d.polygon([(c + dx * L, c + dy * L), (c + nx * w, c + ny * w), (c - dx * L, c - dy * L), (c - nx * w, c - ny * w)], fill=255)
    d.ellipse([c - p(0.035), c - p(0.035), c + p(0.035), c + p(0.035)], fill=0)
    return im


def window():
    im, d = canvas()
    box = [p(0.10), p(0.16), p(0.90), p(0.84)]
    d.rounded_rectangle(box, radius=p(0.09), outline=255, width=int(p(0.075)))
    d.rounded_rectangle([p(0.10), p(0.16), p(0.90), p(0.36)], radius=p(0.09), fill=255)
    d.rectangle([p(0.10), p(0.28), p(0.90), p(0.36)], fill=255)
    return im


for name, fn in (("gear", gear), ("bars", bars), ("compass", compass), ("window", window)):
    save("nav-%s.tga" % name, fn())
print("wrote nav-*.tga")
