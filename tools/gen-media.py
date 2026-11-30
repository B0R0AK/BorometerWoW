#!/usr/bin/env python3
"""Renders the ring textures (white, alpha only) as 32-bit TGA. Run after changing the ring geometry."""
import pathlib
import struct

import numpy as np

SIZE = 256
out = pathlib.Path(__file__).resolve().parent.parent / "Borometer" / "Media"

y, x = np.mgrid[0:SIZE, 0:SIZE]
r = np.hypot(x - (SIZE - 1) / 2, y - (SIZE - 1) / 2) / (SIZE / 2)  # 1.0 = texture edge


def smooth(v):
    return np.clip(v, 0.0, 1.0)


def write_tga(name, alpha):
    a = (smooth(alpha) * 255).astype(np.uint8)
    rgba = np.zeros((SIZE, SIZE, 4), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = a
    bgra = rgba[..., [2, 1, 0, 3]]
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)  # top-left origin
    (out / name).write_bytes(header + bgra.tobytes())


aa = 1.5 / (SIZE / 2)
inner, outer = 0.70, 0.90
ring = smooth((r - inner) / aa + 0.5) * smooth((outer - r) / aa + 0.5)
write_tga("ring.tga", ring)

# Halo: the same ring, blurred wide, brighter toward the ring itself.
mid = (inner + outer) / 2
d = np.abs(r - mid)
halo = np.exp(-((d / 0.13) ** 2)) * smooth((0.99 - r) / 0.03)
write_tga("glow.tga", halo)
print("wrote ring.tga, glow.tga")


# ---- Rounded shapes for nine-slice rendering (Texture:SetTextureSliceMargins) ----
# DESIGN.md (Borometer, Formen): Bedienung 5, Geschachtelt 6, Schwebend 9, Karte 11 px.
# For each radius: a filled shape and a 1px ring of the same outline, 32x32, white/alpha, tinted
# in Lua (SetVertexColor / SetGradient). Slice margin = radius + 2 (see Theme.lua).
def rounded_sdf(size, radius):
    yy, xx = np.mgrid[0:size, 0:size] + 0.5
    half = size / 2
    qx = np.abs(xx - half) - (half - radius)
    qy = np.abs(yy - half) - (half - radius)
    outside = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0))
    inside = np.minimum(np.maximum(qx, qy), 0)
    return outside + inside - radius  # < 0 inside, in pixels


def write_shape(name, alpha):
    h, w = alpha.shape
    a = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)
    (out / name).write_bytes(header + rgba[..., [2, 1, 0, 3]].tobytes())


for radius in (5, 6, 9, 11):
    d = rounded_sdf(32, radius)
    write_shape(f"round{radius}.tga", 0.5 - d)                        # filled, 1px AA edge
    write_shape(f"ring{radius}.tga", np.clip(0.5 - d, 0, 1) * np.clip(d + 1.5, 0, 1))  # 1px ring

# Soft drop shadow (DESIGN.md --cast: 0 8px 24px -12px): a blurred rounded block, 64x64, margin 24.
d = rounded_sdf(64, 14) + 8
write_shape("shadow.tga", np.exp(-np.maximum(d, 0) ** 2 / (2 * 7.0 ** 2)) * 0.9)
print("wrote round*/ring*.tga, shadow.tga")

# Addon icon (TOC IconTexture, addon list and compartment): the glow ring on warm black, 64x64,
# in color: Borometer's mark is gold on pitch.
def write_rgba(name, rgba):
    h, w, _ = rgba.shape
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)
    (out / name).write_bytes(header + rgba[..., [2, 1, 0, 3]].tobytes())


N = 64
yy, xx = np.mgrid[0:N, 0:N] + 0.5
rr = np.hypot(xx - N / 2, yy - N / 2) / (N / 2)
icon = np.zeros((N, N, 4), np.float64)
icon[..., :3] = np.array([0x06, 0x04, 0x02]) / 255
bg = np.clip((0.98 - rr) / 0.03, 0, 1)
ring_a = np.clip((rr - 0.52) / 0.04, 0, 1) * np.clip((0.80 - rr) / 0.04, 0, 1)
gold = np.array([0xe0, 0xa6, 0x4a]) / 255
lite = np.array([0xef, 0xc0, 0x78]) / 255
shade = np.clip((yy / N), 0, 1)[..., None]
col = lite * (1 - shade) + gold * shade
icon[..., :3] = icon[..., :3] * (1 - ring_a[..., None]) + col * ring_a[..., None]
icon[..., 3] = bg
write_rgba("icon.tga", (np.clip(icon, 0, 1) * 255).astype(np.uint8))
print("wrote icon.tga")
