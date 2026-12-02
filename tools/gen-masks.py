#!/usr/bin/env python3
"""Renders the minimap masks of the round and the rounded square shape (white, alpha only, 32-bit TGA).

Each shape gets two textures of 256x256:
  mask<name>.tga  the filled shape with a 1px anti-aliased edge: Minimap:SetMaskTexture, and tinted
                  as the pitch under the map and the card's disc (Modules/Minimap/Look.lua)
  ring<name>.tga  a hairline (about 1.25 texels) on the outer edge of the same shape: the dark
                  line around the map and the ring of the card's disc
The 4:3 to 21:9 masks come from gen-media.py and older scripts; they are not touched here.
Run after changing the geometry: python3 tools/gen-masks.py
"""
import pathlib
import struct

import numpy as np

SIZE = 256
RING = 1.25              # texels
ROUNDED_RADIUS = 0.125   # corner radius of the rounded square, share of the side (32 of 256)
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


def write(name, alpha):
    a = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    rgba = np.zeros((SIZE, SIZE, 4), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)  # top-left origin
    (out / name).write_bytes(header + rgba[..., [2, 1, 0, 3]].tobytes())


yy, xx = np.mgrid[0:SIZE, 0:SIZE] + 0.5
half = SIZE / 2


def circle_sdf():
    return np.hypot(xx - half, yy - half) - half  # < 0 inside, in texels


def rounded_sdf(radius):
    qx = np.abs(xx - half) - (half - radius)
    qy = np.abs(yy - half) - (half - radius)
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    inside = np.minimum(np.maximum(qx, qy), 0)
    return outside + inside - radius


for name, d in (("round", circle_sdf()), ("rounded", rounded_sdf(SIZE * ROUNDED_RADIUS))):
    write(f"mask{name}.tga", 0.5 - d)
    write(f"ring{name}.tga", np.clip(0.5 - d, 0, 1) * np.clip(d + RING + 0.5, 0, 1))
print("wrote maskround/ringround.tga, maskrounded/ringrounded.tga")
