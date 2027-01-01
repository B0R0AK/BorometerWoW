#!/usr/bin/env python3
"""Renders the arrows beside a nameplate (Modules/Nameplates/Highlight.lua) as 32-bit TGA, 32 x 32:
white with the shape in the alpha channel, pointing right (the left arrow of a plate; the right one
is the same picture mirrored by its texture coordinates). A fifth of the width stays clear on both
sides, so the picture can lean in the slanted designs without being cut. Needs numpy."""
import pathlib
import struct

import numpy as np

SIZE, SS = 32, 8                 # pixels, and samples per pixel and axis
LEFT, RIGHT = 0.22, 0.78         # the shape's room, as shares of the width
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"

n = SIZE * SS
yy, xx = (np.mgrid[0:n, 0:n] + 0.5) / n
up = np.abs(yy - 0.5) * 2        # 0 on the middle row, 1 at top and bottom


def triangle(x0, x1):
    """A filled triangle: its flat side at x0, its tip at x1."""
    return (xx >= x0) & (xx <= x0 + (x1 - x0) * (1 - up / 0.78))


def chevron(x0, x1, thick):
    """An angle: the triangle without a smaller one behind it."""
    return triangle(x0, x1) & ~triangle(x0 - thick, x1 - thick)


SHAPES = {
    "triangle": triangle(LEFT, RIGHT),
    "chevron": chevron(LEFT + 0.14, RIGHT, 0.18),
    "double": chevron(LEFT, RIGHT - 0.2, 0.14) | chevron(LEFT + 0.2, RIGHT, 0.14),
}

for name, shape in SHAPES.items():
    alpha = shape.reshape(SIZE, SS, SIZE, SS).mean(axis=(1, 3))
    bgra = np.full((SIZE, SIZE, 4), 255, dtype=np.uint8)
    bgra[..., 3] = np.round(alpha * 255)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (root / f"plate-arrow-{name}.tga").write_bytes(header + bgra.tobytes())

# The light behind a marked plate and the shadow under every plate: a long soft bar, 256 x 32. Its core
# is solid, the 12 pixels around it fade out; the outermost pixel is clear, so a leaning copy has clean ends.
W, H, FADE = 256, 32, 12
gy, gx = np.mgrid[0:H, 0:W] + 0.5
edge = np.minimum(np.minimum(gx, W - gx), np.minimum(gy, H - gy)) - 1
corner = np.hypot(np.clip(FADE + 1 - np.minimum(gx, W - gx), 0, None), np.clip(FADE + 1 - np.minimum(gy, H - gy), 0, None))
t = np.clip(np.minimum(edge, FADE - corner) / FADE, 0, 1)
glow = (t * t * (3 - 2 * t)) ** 1.6
bgra = np.full((H, W, 4), 255, dtype=np.uint8)
bgra[..., 3] = np.round(glow * 255)
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, W, H, 32, 8 | 0x20)
(root / "plate-glow.tga").write_bytes(header + bgra.tobytes())
print("wrote plate-glow.tga")
print("wrote plate-arrow-triangle.tga, plate-arrow-chevron.tga, plate-arrow-double.tga")
