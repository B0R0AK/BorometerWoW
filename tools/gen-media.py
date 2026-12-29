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

# Circle in the small signs of the settings (Options/Signs.lua): thick enough to show at 12 px.
d = rounded_sdf(32, 16)
write_shape("sign-ring.tga", np.clip(0.5 - d, 0, 1) * np.clip(d + 3.2, 0, 1))

# Round ends of the edit bar and its pills (Theme.radius.bar and pill).
for radius in (14, 26):
    d = rounded_sdf(64, radius)
    write_shape(f"round{radius}.tga", 0.5 - d)
    write_shape(f"ring{radius}.tga", np.clip(0.5 - d, 0, 1) * np.clip(d + 1.5, 0, 1))

# The same shapes four times as large for the look's test switch "sharp" (Media/Plate.lua draws
# them scaled down by four): radius, ring width and slice margin all times four.
for radius in (5, 6, 9, 11):
    d = rounded_sdf(128, radius * 4)
    write_shape(f"round{radius}x.tga", 0.5 - d)
    write_shape(f"ring{radius}x.tga", np.clip(0.5 - d, 0, 1) * np.clip(d + 4.5, 0, 1))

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

# Pill ends for the round unit-frame bars (Modules/OwnFrames/Styles.lua): a half disc on one side,
# solid on the other. Used as masks, each scaled to the bar's height, so the ends are true half
# circles at any size. The arcs are the matching outline, 1/16 of the height thick.
# Three sizes (128, 64, 32): a picture drawn far smaller than it is looks jagged, so the addon picks
# the copy nearest to the bar's height on the monitor.
for CAP, tag in ((128, ""), (64, "-64"), (32, "-32")):
    yy, xx = np.mgrid[0:CAP, 0:CAP] + 0.5
    dist = np.hypot(xx - CAP / 2, yy - CAP / 2)
    disc = np.clip(CAP / 2 - dist + 0.5, 0, 1)
    line = CAP / 16
    arc = disc * np.clip(dist - (CAP / 2 - line) + 0.5, 0, 1)
    left = xx < CAP / 2
    write_shape("uf-cap-left%s.tga" % tag, np.where(left, disc, 1.0))
    write_shape("uf-cap-right%s.tga" % tag, np.where(left, 1.0, disc))
    write_shape("uf-arc-left%s.tga" % tag, np.where(left, arc, 0.0))
    write_shape("uf-arc-right%s.tga" % tag, np.where(left, 0.0, arc))

# Body ends for the round design: health and power bar share one rounded block. Like the caps, but
# with corners that take a third of the height. The corner is a superellipse (exponent 2.5): it
# leaves the straight edge gently instead of with a kink. Drawn 8 times larger, then averaged down.
# Used as masks only.
CORNER, POWER = 0.34, 2.5
for CAP, tag in ((128, ""), (64, "-64"), (32, "-32")):
    n = CAP * 8
    yy, xx = (np.mgrid[0:n, 0:n] + 0.5) / n
    dx = np.maximum(xx - (1 - CORNER), 0) / CORNER
    dy = np.maximum(np.abs(yy - 0.5) - (0.5 - CORNER), 0) / CORNER
    solid = (dx ** POWER + dy ** POWER <= 1).reshape(CAP, 8, CAP, 8).mean(axis=(1, 3))
    write_shape("uf-body-right%s.tga" % tag, solid)
    write_shape("uf-body-left%s.tga" % tag, solid[:, ::-1])

# Slanted bar ends for the design "Plakat" (Modules/OwnFrames/Slant.lua): a square picture, solid but
# for one corner, whose cut takes LEAN of the height. Used as masks, each scaled to the bar's height.
# tl and br lean a bar forward (/), bl and tr back. LEAN also stands in Slant.lua.
LEAN = 0.36
for CAP, tag in ((128, ""), (64, "-64"), (32, "-32")):
    n = CAP * 8
    yy, xx = (np.mgrid[0:n, 0:n] + 0.5) / n
    solid = (xx >= LEAN * (1 - yy)).reshape(CAP, 8, CAP, 8).mean(axis=(1, 3))
    # The outer column stays empty: the game repeats it beside the bar, and a heal past the end would show as a line.
    solid[:, 0] = 0
    for corner, pic in (("tl", solid), ("bl", solid[::-1]), ("tr", solid[:, ::-1]), ("br", solid[::-1, ::-1])):
        write_shape("uf-cut-%s%s.tga" % (corner, tag), pic)
print("wrote uf-cut-*.tga")
# Nothing to see: for a status bar of Blizzard's whose fill BoroUI draws itself.
write_shape("clear.tga", np.zeros((8, 8)))

# Slanted action buttons (Skins/ActionButton.lua): the whole parallelogram, its outline, and the
# cooldown swipe, which takes one picture and no masks. The swipe carries its strength (0.64) itself,
# as the game's colour does; "slot-swipe-flat" is the square one that undoes it.
# SLOT_LEAN (in widths of the button) also stands in ActionButton.lua. The picture is one lean wider than
# the button, so the shape is as wide as the button at every height.
SLOT_LEAN, SLOT_EDGE, SWIPE = 0.15, 0.055, 0.64
for size, tag in ((128, ""), (64, "-64"), (32, "-32")):
    n = size * 8
    yy, xx = (np.mgrid[0:n, 0:n] + 0.5) / n
    left = xx * (1 + SLOT_LEAN) - SLOT_LEAN * (1 - yy)  # distance from the left and right side
    right = 1 - left
    side = np.minimum(left, right) / np.hypot(1, SLOT_LEAN)
    inside = side >= 0
    ring = inside & (np.minimum(side, np.minimum(yy, 1 - yy)) <= SLOT_EDGE)
    for name, pic, strength in (("slot-slant", inside, 1), ("slot-slant-ring", ring, 1), ("slot-swipe", inside, SWIPE)):
        write_shape(name + tag + ".tga", pic.reshape(size, 8, size, 8).mean(axis=(1, 3)) * strength)
write_shape("slot-swipe-flat.tga", np.full((8, 8), SWIPE))
print("wrote slot-*.tga")

# Minimap shape "Schräg" (Theme.minimapShape.slant): the whole parallelogram as mask and rim, and its
# hairline. MAP_LEAN (in heights) also stands in Theme.lua.
MAP_LEAN = 0.12
n = SIZE * 4
yy, xx = (np.mgrid[0:n, 0:n] + 0.5) / 4
left = (xx - MAP_LEAN * (SIZE - yy)) / np.hypot(1, MAP_LEAN)      # distance from the slanted sides, in texels
right = (SIZE - MAP_LEAN * yy - xx) / np.hypot(1, MAP_LEAN)
edge = np.minimum(np.minimum(left, right), np.minimum(yy, SIZE - yy))
for name, pic in (("map-slant", edge >= 0), ("map-slant-ring", (edge >= 0) & (edge <= 1.25))):
    write_shape(name + ".tga", pic.reshape(SIZE, 4, SIZE, 4).mean(axis=(1, 3)))
# The wide one: a band in the middle of the square map frame, MAP_WIDE as wide as high. The rim of the
# visible map takes the pictures above, stretched.
MAP_WIDE = 1.12
high = SIZE / MAP_WIDE
row = yy - (SIZE - high) / 2
cut = MAP_LEAN * SIZE
wide = (row >= 0) & (row <= high) & (xx >= cut * (1 - row / high)) & (xx <= SIZE - cut * row / high)
write_shape("map-slant-wide.tga", wide.reshape(SIZE, 4, SIZE, 4).mean(axis=(1, 3)))
print("wrote map-slant*.tga")

# Shadow under the round portrait ring: dark under the ring, falling off fast at first and then
# softly to exactly 0. The ring's outer edge lies at SHADOW_EDGE of the half texture.
SHADOW_EDGE = 0.7
yy, xx = np.mgrid[0:128, 0:128] + 0.5
r = np.hypot(xx - 64, yy - 64) / 64
fall = np.clip((1 - r) / (1 - SHADOW_EDGE), 0, 1)
write_shape("uf-shadow.tga", dithered(fall ** 1.8 * 0.85))
print("wrote uf-cap-*.tga, uf-arc-*.tga, uf-body-*.tga, uf-shadow.tga")

# Debuff colour "like Blizzard" (OwnFrames/DispelGlow.lua): a fade that is full at the top and
# gone at the bottom, and thin diagonal stripes that repeat without a seam.
gy, gx = np.mgrid[0:SIZE, 0:SIZE]
write_tga("fade.tga", dithered((1.0 - gy / (SIZE - 1.0)) ** 1.6))
stripe = ((gx + gy) % 16) / 16.0
write_tga("hatch.tga", smooth(1.5 - np.abs(stripe - 0.5) * 12.0))
print("wrote fade.tga, hatch.tga")

# Quest tracker, look "Faden" (Modules/QuestTracker/Progress.lua): the ring around a quest's node, one
# cell per step of its progress. A 4 x 4 grid, read left to right, top to bottom: cells 1 to 12 are the
# ring filled to that many twelfths, clockwise from the top; cell 13 is the full ring with a check.
# Two sizes (32 and 64 per cell): the addon picks the one nearest to the ring's size on the monitor.
STEPS, FINE = 12, 8
for CELL, tag in ((32, ""), (64, "-64")):
    n = CELL * FINE                                      # drawn FINE times larger, then averaged down
    yy, xx = (np.mgrid[0:n, 0:n] + 0.5) / (n / 2) - 1    # -1 to 1 over the cell
    rr = np.hypot(xx, yy)
    band = (rr <= 0.94) & (rr >= 0.62)
    turn = np.mod(np.arctan2(xx, -yy) / (2 * np.pi), 1)  # 0 at the top, clockwise

    def stroke(x0, y0, x1, y1, width):
        dx, dy = x1 - x0, y1 - y0
        t = np.clip(((xx - x0) * dx + (yy - y0) * dy) / (dx * dx + dy * dy), 0, 1)
        return np.hypot(xx - x0 - t * dx, yy - y0 - t * dy) <= width / 2

    check = stroke(-0.30, 0.02, -0.08, 0.25, 0.17) | stroke(-0.08, 0.25, 0.32, -0.25, 0.17)
    atlas = np.zeros((CELL * 4, CELL * 4))
    for i in range(STEPS + 1):
        cell = band & (turn < (i + 1) / STEPS) if i < STEPS else band | check
        cell = cell.reshape(CELL, FINE, CELL, FINE).mean(axis=(1, 3))
        top, left = i // 4 * CELL, i % 4 * CELL
        atlas[top:top + CELL, left:left + CELL] = cell
    write_shape("quest-ring%s.tga" % tag, atlas + 0.5 / 255)
print("wrote quest-ring*.tga")
