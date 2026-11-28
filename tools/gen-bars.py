#!/usr/bin/env python3
"""Renders the bar textures for Borometer_Media (Plater, Platynator, every LibSharedMedia user).

Bars are grayscale with full alpha: the nameplate addon tints them (class color, mana blue, ...),
so brightness only carries shape and light. 256x32, 32-bit TGA, top-left origin.
Optional: --preview <png> renders a tinted overview.
"""
import pathlib
import struct
import sys

import numpy as np

W, H = 256, 32
out = pathlib.Path(__file__).resolve().parent.parent / "Borometer_Media" / "Textures"
y, x = np.mgrid[0:H, 0:W].astype(float)
v = y / (H - 1)  # 0 = top, 1 = bottom
rng = np.random.default_rng(7)


def write_tga(name, gray, alpha=None):
    g = (np.clip(gray, 0, 1) * 255).astype(np.uint8)
    a = np.full_like(g, 255) if alpha is None else (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    bgra = np.stack([g, g, g, a], axis=-1)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, W, H, 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())
    return g


def edges(img, top=0.10, bottom=0.30):
    """Light 1px lip on top, darker 2px seam at the bottom: keeps bars readable when stacked."""
    img = img.copy()
    img[0] = np.minimum(img[0] + top, 1)
    img[-2:] *= 1 - bottom
    return img


def grain(scale):
    # Smooth value noise, stretched horizontally so it survives the bar being scaled.
    n = rng.random((H // 4 + 2, W // 16 + 2))
    yi, xi = y / 4, x / 16
    y0, x0 = yi.astype(int), xi.astype(int)
    fy, fx = yi - y0, xi - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a = n[y0, x0] * (1 - fx) + n[y0, x0 + 1] * fx
    b = n[y0 + 1, x0] * (1 - fx) + n[y0 + 1, x0 + 1] * fx
    return (a * (1 - fy) + b * fy - 0.5) * scale


bars = {}
# Glatt: soft top-to-bottom falloff. Calm default for health.
bars["glatt"] = edges(1.0 - 0.28 * v ** 1.3)
# Glanz: glass-like highlight on the upper half, hard break in the middle.
glanz = np.where(v < 0.48, 1.0 - 0.18 * (v / 0.48), 0.74 - 0.14 * ((v - 0.48) / 0.52))
bars["glanz"] = edges(glanz, top=0.0)
# Kante: flat with pronounced lip and seam, reads well at 4-8 px height.
bars["kante"] = edges(np.full((H, W), 0.88), top=0.12, bottom=0.45)
# Glut: ember grain over the falloff, for the Ember look.
bars["glut"] = edges(1.0 - 0.26 * v + grain(0.16))
# Rillen: diagonal grooves, good for energy/rage or absorbs.
phase = ((x + y) % 10) / 10
grooves = 0.5 + 0.5 * np.cos(phase * 2 * np.pi)
bars["rillen"] = edges((0.98 - 0.22 * v) * (0.80 + 0.20 * grooves))
# Welle: liquid look for mana: brighter crest that rolls along the bar.
crest = 0.30 + 0.07 * np.sin(x / W * 2 * np.pi * 3)
liquid = np.where(v < crest, 0.78 + 0.22 * (v / crest), 1.0 - 0.32 * ((v - crest) / (1 - crest)))
glint = 0.10 * np.exp(-(((v - crest) / 0.05) ** 2))
bars["welle"] = edges(liquid + glint, top=0.0)

for name, img in bars.items():
    write_tga(name + ".tga", img)

# Hintergrund: dark, also tinted by the addon's background color; inverse falloff.
bg = 0.30 + 0.12 * v + grain(0.05)
write_tga("hintergrund.tga", bg)
print("wrote", ", ".join(list(bars) + ["hintergrund"]))

if len(sys.argv) == 3 and sys.argv[1] == "--preview":
    from PIL import Image, ImageDraw
    tints = {"Gesundheit": (140, 193, 105), "Mana": (0, 112, 222), "Bernstein": (200, 121, 30)}
    rows, pad, label = list(bars), 8, 90
    img = Image.new("RGB", (label + len(tints) * (W + pad) + pad, pad + len(rows) * (H + pad) + 20), (6, 4, 2))
    d = ImageDraw.Draw(img)
    for j, t in enumerate(tints):
        d.text((label + pad + j * (W + pad), 4), t, fill=(244, 236, 225))
    for i, name in enumerate(rows):
        top = 20 + pad + i * (H + pad)
        d.text((8, top + 10), name, fill=(224, 166, 74))
        g = np.clip(bars[name], 0, 1)[..., None]
        for j, c in enumerate(tints.values()):
            fill = (g * np.array(c)).astype(np.uint8)
            bgimg = (np.clip(bg, 0, 1)[..., None] * np.array((60, 45, 25))).astype(np.uint8)
            fill[:, int(W * 0.7):] = bgimg[:, int(W * 0.7):]  # 70 % filled, shows the background too
            img.paste(Image.fromarray(fill), (label + pad + j * (W + pad), top))
    img = img.resize((img.width * 2, img.height * 2), Image.NEAREST)
    img.save(sys.argv[2])
    print("preview", sys.argv[2])
