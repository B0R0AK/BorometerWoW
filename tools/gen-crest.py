#!/usr/bin/env python3
"""Renders the portrait ring art of the unit frames as 32-bit TGA, anti-aliased: the ring (milled
metal: dark hairline, a bevel lit from above, a fine groove, a second bevel that faces inward, a dark
inner band that covers the portrait's edge), the second ring of an elite unit, the level disc, the
star of a rare unit and the halo (rest, boss). Grey is baked in: the light metal takes the vertex
colour, the dark parts stay dark. The outer edge of every shape lies at EDGE of the half texture,
except the halo, whose ring lies at a fifth of the texture."""
import math
import pathlib
import struct

import numpy as np
from PIL import Image, ImageDraw

SIZE = 256
EDGE = 0.92
DARK = 0.05
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"

FINE = 4  # drawn that much larger, then averaged down
# Where the light comes from: above, a little from the left (mirrored frames look the same).
LIGHT = (-0.30, -0.95)

N = SIZE * FINE
yy, xx = np.mgrid[0:N, 0:N]
DX, DY = xx + 0.5 - N / 2, yy + 0.5 - N / 2
R = np.hypot(DX, DY) / (N / 2 * EDGE)  # 1 = outer edge
FACE = (DX * LIGHT[0] + DY * LIGHT[1]) / np.maximum(np.hypot(DX, DY), 1e-6)  # 1 = faces the light


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def write(name, lum, alpha):
    n = len(lum)
    bgra = np.zeros((n, n, 4), np.uint8)
    bgra[..., :3] = (np.clip(lum, 0, 1) * 255).round().astype(np.uint8)[..., None]
    bgra[..., 3] = (np.clip(alpha, 0, 1) * 255).round().astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, n, n, 32, 8 | 0x20)
    (root / name).write_bytes(header + bgra.tobytes())


def save(name, lum, alpha, sizes=(256, 128, 64)):
    """One file per size: the first as `name`, the others with "-128", "-64". A texture drawn far
    below its size turns jagged, the game keeps no smaller steps of a TGA. Colour is averaged
    weighted by alpha."""
    for size in sizes:
        k = N // size
        a = alpha.reshape(size, k, size, k).mean(axis=(1, 3))
        l = (lum * alpha).reshape(size, k, size, k).mean(axis=(1, 3)) / np.maximum(a, 1e-6)
        write(name if size == sizes[0] else name.replace(".tga", "-%d.tga" % size), l, a)


def metal(outer, inner, groove=None):
    """Brightness of a metal band between two radii: the outer half faces outward, the inner half
    inward, so one is lit where the other lies in shade. `groove`: radius of a fine dark line."""
    mid = groove or (outer + inner) / 2
    turn = 2 * smooth(mid - 0.012, mid + 0.012, R) - 1            # +1 outer half, -1 inner half
    lum = 0.66 + 0.30 * FACE * np.where(turn > 0, turn, 0.75 * turn)
    lum += 0.10 * np.abs(FACE) ** 8                               # the sheen of turned metal
    lum += 0.10 * smooth(outer - 0.022, outer, R) * np.clip(FACE, 0, 1)  # the rim catches the light
    if groove:
        lum *= 1 - 0.62 * np.exp(-((R - groove) / 0.007) ** 2)
    return np.clip(lum, 0, 1)


def ring():
    """The portrait ring, with a shadow that falls from it into the picture, and a hint of one
    around it: that lifts it off the bars it lies on."""
    hair, steel, inner = 0.982, 0.888, 0.845
    lum = np.where((R <= hair) & (R > steel), metal(hair, steel, 0.932), DARK)
    y = (yy + 0.5) / N  # 0 top, 1 bottom
    depth = np.clip((R - (inner - 0.34)) / 0.34, 0, 1) ** 2 * (0.75 - 0.45 * y)
    contact = 0.42 * np.clip((1.08 - R) / 0.08, 0, 1) ** 2
    alpha = np.where(R > 1, contact, np.where(R > inner, 1.0, depth))
    return np.where((R > 1) | (R <= inner), 0.0, lum), alpha


def outer_ring():
    """The second ring of an elite unit: a slimmer band, dark up to the first ring."""
    hair, steel, inner = 0.985, 0.935, 0.86
    lum = np.where((R <= hair) & (R > steel), metal(hair, steel), DARK)
    return lum, ((R <= 1) & (R > inner)).astype(float)


def disc():
    """The level's disc: the ring's metal around a dark, slightly hollow plate."""
    hair, steel = 0.965, 0.845
    plate = DARK + 0.035 * smooth(-0.8, 0.8, DY / (N / 2 * EDGE))
    return np.where((R <= hair) & (R > steel), metal(hair, steel), np.where(R > hair, DARK, plate)), (R <= 1).astype(float)


def star():
    """A four-pointed star on a dark disc: every ray has a lit and a shaded flank."""
    n = N
    im = Image.new("L", (n, n), 0)
    draw = ImageDraw.Draw(im)
    pts = []
    for i in range(8):
        rr = (0.80 if i % 2 == 0 else 0.30) * EDGE * n / 2
        a = math.radians(90 + i * 45)
        pts.append((n / 2 + rr * math.cos(a), n / 2 - rr * math.sin(a)))
    for i in range(8):
        # Half a ray: the flanks before and after a point turn to different sides.
        draw.polygon([(n / 2, n / 2), pts[i], pts[(i + 1) % 8]], fill=255 if i % 2 == 0 else 170)
    s = np.asarray(im, np.float32) / 255
    return np.maximum(DARK, s), (R <= 1).astype(float)


def halo():
    rad = R * EDGE / 2  # share of the texture
    d = rad - 0.2
    a = np.where(d < 0, np.exp(-(d / 0.010) ** 2), 0.55 * np.exp(-d / 0.05) + 0.45 * np.exp(-(d / 0.012) ** 2))
    return np.ones_like(a), a * np.clip((0.5 - rad) / 0.08, 0, 1)


def main():
    save("uf-ring.tga", *ring())
    save("uf-ring-outer.tga", *outer_ring())
    # Disc and star are always small on the screen (15 to 60 pixels): one small picture each.
    save("uf-disc.tga", *disc(), sizes=(64,))
    save("uf-star.tga", *star(), sizes=(64,))
    save("uf-rest.tga", *halo(), sizes=(256,))


if __name__ == "__main__":
    main()
