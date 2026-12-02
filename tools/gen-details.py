#!/usr/bin/env python3
"""Renders the two textures of BoroUI's skin for Details! (Skins/Details.lua), 32-bit TGA.

details-skin.tga  The skin file Details lays over a window's frame pieces (`file` of a skin). Details
                  cuts each piece out by texture coordinates of a 1024 px atlas; only the positions are
                  taken from its public source, nothing of its art. Everything is clear, so the window
                  shows no frame art at all; four small marks in BoroUI's ash stay where Details looks
                  for its handles: the two resize grips, the ungroup button and the stretch grab. Drawn
                  at half size (512 px, the same coordinates as shares of the side).
details-head.tga  The title bar: a flat grey body with a light top edge. Tinted in Lua with
                  Theme.color.pitch / HEAD_LEVEL, so the body is pitch and the edge a warm light.
"""
import pathlib
import struct

import numpy as np

out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"
ASH = (0xA0, 0x8D, 0x74)  # Theme.color.dimmer
HEAD_LEVEL = 40           # grey of the head body, the same number as HEAD_LEVEL in Skins/Details.lua


def write_tga(name, rgba):
    h, w = rgba.shape[:2]
    bgra = rgba[..., [2, 1, 0, 3]]
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)  # top-left origin
    (out / name).write_bytes(header + np.ascontiguousarray(bgra).tobytes())


# ---- skin file ----------------------------------------------------------------------------------
SIZE = 512
S = SIZE / 1024  # Details' coordinates are pixels of a 1024 atlas
alpha = np.zeros((SIZE, SIZE), np.float64)
yy, xx = np.mgrid[0:SIZE, 0:SIZE] + 0.5


def dot(cx, cy, r):
    d = np.hypot(xx - cx, yy - cy)
    np.maximum(alpha, np.clip(r + 0.5 - d, 0, 1), out=alpha)


def box(x0, y0, x1, y1, a=1.0):
    """Filled rectangle in atlas pixels (1024 scale)."""
    m = (xx >= x0 * S) & (xx < x1 * S) & (yy >= y0 * S) & (yy < y1 * S)
    alpha[m] = np.maximum(alpha[m], a)


# Resize grips (right: 1..16 x 251..266, left: 20..33 x 251..266): three dots along the corner.
for i, (dx, dy) in enumerate(((12, 12), (8, 12), (12, 8))):
    dot((1 + dx) * S, (251 + dy) * S, 0.9)
    dot((33 - dx) * S, (251 + dy) * S, 0.9)
# Ungroup button (1..16 x 278..293): a small ring.
ring_d = np.hypot(xx - 8.5 * S, yy - 285.5 * S)
np.maximum(alpha, np.clip(1 - np.abs(ring_d - 2.6) / 0.8, 0, 1), out=alpha)
# Stretch grab (1..32 x 219..234): two short lines in the middle.
box(9, 224, 25, 226)
box(9, 228, 25, 230)

skin = np.zeros((SIZE, SIZE, 4), np.uint8)
skin[..., 0], skin[..., 1], skin[..., 2] = ASH
skin[..., 3] = (np.clip(alpha, 0, 1) * 230).astype(np.uint8)
write_tga("details-skin.tga", skin)

# ---- title bar ------------------------------------------------------------------------------------
head = np.zeros((32, 8, 4), np.uint8)
head[..., :3] = HEAD_LEVEL
head[0, :, :3] = 255   # the light edge
head[1, :, :3] = 120
head[..., 3] = 255
write_tga("details-head.tga", head)
print("wrote details-skin.tga, details-head.tga")
