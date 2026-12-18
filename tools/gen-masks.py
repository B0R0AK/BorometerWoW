#!/usr/bin/env python3
"""Renders the minimap masks of the round and the rounded square shape (white, alpha only, 32-bit TGA).

Each shape gets two textures of 256x256:
  mask<name>.tga  the filled shape with a 1px anti-aliased edge: Minimap:SetMaskTexture, and tinted
                  as the pitch under the map and the card's disc (Modules/Minimap/Look.lua)
  ring<name>.tga  a hairline (about 1.25 texels) on the outer edge of the same shape: the dark
                  line around the map and the ring of the card's disc
A map that is wider or taller than a square stays a square frame (the engine draws the terrain off
centre otherwise) and is cut to its format by a mask:
  crop-w<pp>.tga / crop-h<pp>.tga   a band over the middle of the square, pp = short side in percent
                                    of the long one (40 to 98 in steps of 2); 2x512 or 512x2
  croprounded-w<r>.tga / -h<r>.tga  the same with round corners, per side ratio (ASPECTS), 256x256
The art over the visible map (fill and ring) keeps its own pair per side ratio, 256x128 or 128x256.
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

# Rounded rectangles: the texture is stretched over the map, so the shape is drawn in the map's own
# proportions (short side 128 units) and sampled into 256x128 texels. Theme.lua lists the same ratios.
ASPECTS = (1.25, 1.6, 2.0, 2.5)
SHORT, LONG = 128, 256


def write_rect(name, alpha, wide):
    a = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    if not wide:
        a = a.T
    h, w = a.shape
    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)
    (out / name).write_bytes(header + rgba[..., [2, 1, 0, 3]].tobytes())


def coverage(ratio, ring):
    """Alpha of the rounded rectangle (or its hairline), averaged over 4x4 samples per texel."""
    n = 4
    ys, xs = np.mgrid[0:SHORT * n, 0:LONG * n] + 0.5
    x, y = xs / n * (SHORT * ratio / LONG), ys / n          # units: short side = 128
    hw, hh, r = SHORT * ratio / 2, SHORT / 2, SHORT * ROUNDED_RADIUS
    qx, qy = np.abs(x - hw) - (hw - r), np.abs(y - hh) - (hh - r)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    a = np.clip(0.5 - d, 0, 1)
    if ring:
        a = a * np.clip(d + RING * SHORT / SIZE + 0.5, 0, 1)
    return a.reshape(SHORT, n, LONG, n).mean(axis=(1, 3))


for ratio in ASPECTS:
    tag = f"{round(ratio * 100)}"
    for wide in (True, False):
        side = "w" if wide else "h"
        write_rect(f"maskrounded-{side}{tag}.tga", coverage(ratio, False), wide)
        write_rect(f"ringrounded-{side}{tag}.tga", coverage(ratio, True), wide)
print("wrote maskrounded-/ringrounded- for", ASPECTS)

# Crop masks for the square map frame: only the middle band (or rounded rectangle) is visible.
CROP = 512
for pp in range(40, 100, 2):
    rows = np.arange(CROP) + 0.5
    band = np.clip(CROP * pp / 200 - np.abs(rows - CROP / 2) + 0.5, 0, 1)   # 1 inside the band
    write_rect(f"crop-w{pp}.tga", np.repeat(band[:, None], 2, axis=1), True)
    write_rect(f"crop-h{pp}.tga", np.repeat(band[:, None], 2, axis=1), False)
for ratio in ASPECTS:
    n = 4
    ys, xs = np.mgrid[0:SIZE * n, 0:SIZE * n] + 0.5
    x, y = xs / n, ys / n
    hw, hh = SIZE / 2, SIZE / ratio / 2
    r = SIZE / ratio * ROUNDED_RADIUS
    qx, qy = np.abs(x - SIZE / 2) - (hw - r), np.abs(y - SIZE / 2) - (hh - r)
    d = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
    a = np.clip(0.5 - d, 0, 1).reshape(SIZE, n, SIZE, n).mean(axis=(1, 3))
    tag = f"{round(ratio * 100)}"
    write_rect(f"croprounded-w{tag}.tga", a, True)
    write_rect(f"croprounded-h{tag}.tga", a, False)
print("wrote crop- and croprounded- masks")
