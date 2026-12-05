#!/usr/bin/env python3
"""Renders BoroUI's basic shapes (white, alpha only) as 32-bit TGA: the ring and its halo, the
nine-slice plates and rings of every corner radius, the drop shadow, the checked ring of an action
button and the band masks of the minimap. Run after changing a geometry:

    python3 tools/gen-media.py [output directory, default BoroUI/Media]

Hard edges are anti-aliased from the distance to the outline (coverage = clamp(0.5 - d, 0, 1), d in
texels). Soft falloffs end at exactly 0 on the texture's edge; a quad never shows where it stops.
"""
import pathlib
import struct
import sys

import numpy as np

SIZE = 256
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"
if len(sys.argv) > 1:
    out = pathlib.Path(sys.argv[1])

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



def dithered(alpha):
    """8-bit levels with a fine ordered noise (interleaved gradient noise) instead of plain rounding:
    a wide, faint falloff shows no bands when drawn large or added onto a dark ground. Exact 0 and
    exact 1 stay as they are."""
    h, w = alpha.shape
    yy, xx = np.mgrid[0:h, 0:w]
    noise = np.modf(52.9829189 * np.modf(0.06711056 * xx + 0.00583715 * yy)[0])[0]
    v = np.clip(alpha, 0.0, 1.0) * 255
    return (np.where((v <= 0) | (v >= 255), v, np.floor(v + noise)) / 255)


# Halo: the same ring, blurred wide, brighter toward the ring itself. Inward it fades as before;
# outward the falloff is narrower and shifted so that it reaches exactly 0 one texel before the
# texture's edge (the old one was still at a quarter there and was cut off over four texels).
mid = (inner + outer) / 2
END = 1 - 1 / (SIZE / 2)        # the last texel ring stays clear
WIDTH_IN, WIDTH_OUT = 0.13, 0.10


def bell(d, width):
    return np.exp(-((d / width) ** 2))


floor_out = bell(END - mid, WIDTH_OUT)
halo = np.where(r <= mid, bell(mid - r, WIDTH_IN),
                np.clip((bell(r - mid, WIDTH_OUT) - floor_out) / (1 - floor_out), 0, 1) * (r < END))
write_tga("glow.tga", dithered(halo) + 0.5 / 255)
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


def write_shape(name, alpha, light=None):
    """`light`: brightness per texel (0..1) instead of plain white; the tint in the game multiplies it."""
    h, w = alpha.shape
    a = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    rgba = np.zeros((h, w, 4), np.uint8)
    rgba[..., :3] = 255 if light is None else (np.clip(light, 0, 1) * 255).astype(np.uint8)[..., None]
    rgba[..., 3] = a
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)
    (out / name).write_bytes(header + rgba[..., [2, 1, 0, 3]].tobytes())


for radius in (5, 6, 9, 11):
    d = rounded_sdf(32, radius)
    write_shape(f"round{radius}.tga", 0.5 - d)                        # filled, 1px AA edge
    write_shape(f"ring{radius}.tga", np.clip(0.5 - d, 0, 1) * np.clip(d + 1.5, 0, 1))  # 1px ring

# BoroUI's own shape, "forged" (look corners = "cut"): the top right corner is cut off at 45 degrees,
# as long as the radius of the round shape; the other corners stay nearly square (radius 2). The
# outline is slightly nibbled: small shallow bites along every edge. 128x128, so the edge strips
# (tiled in the game, not stretched) repeat only about every 100 px. Bites stay clear of the corners.
def forged_sdf(size, cut, seed):
    yy, xx = np.mgrid[0:size, 0:size] + 0.5
    d = rounded_sdf(size, 2)
    d = np.maximum(d, (cut - ((size - xx) + yy)) / np.sqrt(2))
    rng = np.random.default_rng(seed)
    margin = cut + 2
    lo, hi = margin + 5, size - margin - 5
    for edge in range(4):
        at = lo + (hi - lo) * (np.array([0.16, 0.52, 0.83]) + rng.uniform(-0.09, 0.09, 3))
        for pos in at:
            radius = rng.uniform(2.2, 3.6)          # half width of a bite, about
            depth = rng.uniform(0.7, 1.5)           # how far it reaches into the plate
            out_by = radius - depth                 # the circle's centre lies outside the edge
            cx, cy = ((pos, -out_by), (size + out_by, pos), (pos, size + out_by), (-out_by, pos))[edge]
            d = np.maximum(d, radius - np.hypot(xx - cx, yy - cy))
    return d


# The line of the forged shape is not one tone: it runs through darker and lighter stretches, like
# worn metal. The waves repeat exactly over one edge strip, so the tiled edges join without a step.
def worn_light(size, margin, seed):
    rng = np.random.default_rng(100 + seed)
    t = (np.arange(size) + 0.5 - margin) / (size - 2 * margin)

    def wave():
        w = np.zeros(size)
        for cycles, amount in ((1, 0.5), (2, 0.3), (3, 0.25), (5, 0.15)):
            w += amount * np.sin(2 * np.pi * (cycles * t + rng.uniform()))
        return w

    return np.clip(0.66 + 0.34 * (wave()[None, :] + wave()[:, None]), 0.28, 1.0)


for radius in (5, 6, 9, 11):
    d = forged_sdf(128, radius, radius)
    write_shape(f"cut{radius}.tga", 0.5 - d)
    write_shape(f"cutring{radius}.tga", np.clip(0.5 - d, 0, 1) * np.clip(d + 1.5, 0, 1),
                worn_light(128, radius + 2, radius))

# Soft drop shadow (DESIGN.md --cast: 0 8px 24px -12px): a blurred rounded block, 64x64, margin 24.
# The block (full strength 0.9) lies 8 texels inside the texture, corner radius 14, as before. From
# its outline the shadow falls off as a raised cosine and is exactly 0 from REACH on, so the outer
# texel ring is clear and the quad's edge cannot show (the old Gaussian still stood at half strength
# on the texture's edge: a dark rectangle around every plate with a shadow). No dither here: the
# edge strips of a nine-slice are stretched along the plate, noise would become streaks, and the
# falloff is far too steep for bands.
REACH = 7.5
d = np.clip((rounded_sdf(64, 14) + 8) / REACH, 0, 1)
write_shape("shadow.tga", np.cos(d * np.pi / 2) ** 2 * 0.9 + 0.5 / 255)
print("wrote round*/ring*.tga, shadow.tga")

# Checked action button (Skins/ActionButton.lua): a square 2px ring with a short glow falling
# inward, 32x32, slice margin 10. The client shows it as the button's checked texture, tinted gold.
# The glow ends at exactly 0 at `end` (9 texels in, inside the slice margin), without a step.
def slot_ring(size=32, edge=2.0, reach=2.5, glow=0.45, end=9.0):
    yy, xx = np.mgrid[0:size, 0:size] + 0.5
    d = np.minimum(np.minimum(xx, size - xx), np.minimum(yy, size - yy))  # px from the nearest edge
    floor = np.exp(-(end - edge) / reach)
    fall = np.clip((np.exp(-(d - edge) / reach) - floor) / (1 - floor), 0, 1)
    return np.where(d <= edge, 1.0, glow * fall)


write_shape("slotring.tga", slot_ring() + 0.5 / 255)
print("wrote slotring.tga")

# Minimap masks for wide shapes (Minimap:SetMaskTexture): opaque band in the middle, transparent
# top and bottom, so the square map is cropped without distortion. 4:3 keeps 75 % of the height,
# 16:9 keeps 56.25 %, 2:1 keeps 50 %, 21:9 keeps 110 of 256 rows (Theme.minimapShape). 256x256; the
# edges lie on texel borders, so they are sharp without a ramp.
for name, keep in (("mask43.tga", 0.75), ("mask169.tga", 0.5625), ("mask21.tga", 0.5), ("mask219.tga", 110 / 256)):
    S2 = 256
    yy2 = np.mgrid[0:S2, 0:S2][0] + 0.5
    half = keep * S2 / 2
    a = np.clip(half - np.abs(yy2 - S2 / 2) + 0.5, 0, 1)
    write_shape(name, a)
print("wrote mask43.tga, mask169.tga, mask21.tga, mask219.tga")
