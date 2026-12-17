#!/usr/bin/env python3
"""Renders the portrait ring art of the unit frames as 32-bit TGA, 256 x 256, anti-aliased:
the ring (steel band, dark inner band that covers the portrait's edge), the second ring of an
elite unit, the level disc, the star of a rare unit and the halo (rest, boss). Grey is baked in:
white steel takes the vertex colour, the dark parts stay dark. The outer edge of every shape
lies at EDGE of the half texture, except the halo, whose ring lies at a fifth of the texture."""
import math
import pathlib
import struct

import numpy as np
from PIL import Image, ImageDraw

SIZE = 256
EDGE = 0.92
DARK = 0.05
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"

yy, xx = np.mgrid[0:SIZE, 0:SIZE]
R = np.hypot(xx + 0.5 - SIZE / 2, yy + 0.5 - SIZE / 2) / (SIZE / 2 * EDGE)  # 1 = outer edge
PX = 1 / (SIZE / 2 * EDGE)  # one texel


def inside(radius):
    """Coverage of the disc of that radius, one texel of soft edge."""
    return np.clip((radius - R) / PX + 0.5, 0, 1)


def save(name, lum, alpha):
    bgra = np.zeros((SIZE, SIZE, 4), np.uint8)
    bgra[..., :3] = (np.clip(lum, 0, 1) * 255).astype(np.uint8)[..., None]
    bgra[..., 3] = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (root / name).write_bytes(header + bgra.tobytes())


def save_small(name, lum, alpha):
    """Smaller copies (128, 64) for small portraits: a texture drawn far below its size turns
    jagged, the game keeps no smaller steps of a TGA. Colour is averaged weighted by alpha."""
    for size in (128, 64):
        k = SIZE // size
        a = alpha.reshape(size, k, size, k).mean(axis=(1, 3))
        l = (lum * alpha).reshape(size, k, size, k).mean(axis=(1, 3)) / np.maximum(a, 1e-6)
        bgra = np.zeros((size, size, 4), np.uint8)
        bgra[..., :3] = (np.clip(l, 0, 1) * 255).astype(np.uint8)[..., None]
        bgra[..., 3] = (np.clip(a, 0, 1) * 255).astype(np.uint8)
        header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8 | 0x20)
        (root / name.replace(".tga", "-%d.tga" % size)).write_bytes(header + bgra.tobytes())


def band(outer, steel, inner):
    """A steel band from outer to steel, a dark band from steel to inner."""
    alpha = inside(outer) - inside(inner)
    s = inside(outer) - inside(steel)
    return DARK + (1 - DARK) * np.where(alpha > 0, s / np.maximum(alpha, 1e-6), 0), alpha


def ring(outer, steel, inner):
    """The portrait ring: a dark hairline, a steel band lit from above, a dark inner band, and
    a shadow that falls from the ring into the picture, strongest at the top."""
    hair = outer - 0.02
    alpha = inside(outer) - inside(inner)
    s = inside(hair) - inside(steel)
    y = (yy + 0.5) / SIZE  # 0 top, 1 bottom
    light = 1.0 - 0.6 * np.clip((y - 0.15) / 0.7, 0, 1)
    lum = DARK + (light - DARK) * np.where(alpha > 0, s / np.maximum(alpha, 1e-6), 0)
    depth = np.clip((R - (inner - 0.34)) / 0.34, 0, 1) ** 2 * (0.75 - 0.5 * y) * inside(inner)
    return lum * alpha / np.maximum(alpha + depth, 1e-6), np.clip(alpha + depth, 0, 1)


def star():
    ss = 8
    n = SIZE * ss
    im = Image.new("L", (n, n), 0)
    pts = []
    for i in range(8):
        rr = (0.74 if i % 2 == 0 else 0.24) * EDGE * n / 2
        a = math.radians(90 + i * 45)
        pts.append((n / 2 + rr * math.cos(a), n / 2 - rr * math.sin(a)))
    ImageDraw.Draw(im).polygon(pts, fill=255)
    s = np.asarray(im.resize((SIZE, SIZE), Image.LANCZOS), np.float32) / 255
    return DARK + (1 - DARK) * s, inside(1.0)


def halo():
    rad = R * EDGE / 2  # share of the texture
    d = rad - 0.2
    a = np.where(d < 0, np.exp(-(d / 0.010) ** 2), 0.55 * np.exp(-d / 0.05) + 0.45 * np.exp(-(d / 0.012) ** 2))
    return np.ones_like(a), a * np.clip((0.5 - rad) / 0.08, 0, 1)


def main():
    for name, shape in (("uf-ring.tga", ring(1.0, 0.9, 0.85)), ("uf-ring-outer.tga", band(1.0, 0.955, 0.86))):
        save(name, *shape)
        save_small(name, *shape)
    disc_l, _ = band(1.0, 0.89, 0.0)
    save("uf-disc.tga", disc_l, inside(1.0))
    save("uf-star.tga", *star())
    save("uf-rest.tga", *halo())


if __name__ == "__main__":
    main()
