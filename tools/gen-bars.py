#!/usr/bin/env python3
"""Renders the bar textures for Borometer_Media (Plater, Platynator, every LibSharedMedia user).

Bars are grayscale with full alpha: the nameplate addon tints them (class color, mana blue, ...),
so brightness only carries shape and light. 256x32, 32-bit TGA, top-left origin.
Every pixel measure is written for the base layout and scaled by S.
Optional: --preview <png> renders a tinted overview.
"""
import pathlib
import struct
import sys

import numpy as np

# Resolution factor over the 256x32 base layout. Keep it at 1: WoW samples addon TGAs without
# mipmaps, so a texture much larger than the bar on screen aliases (jagged slanted edges).
# 256x32 is close to a typical nameplate (about 120-260 x 8-24 px).
S = 1
W, H = 256 * S, 32 * S
out = pathlib.Path(__file__).resolve().parent.parent / "Borometer_Media" / "Textures"
y, x = np.mgrid[0:H, 0:W].astype(float)
v = y / (H - 1)  # 0 = top, 1 = bottom
rng = np.random.default_rng(7)
PW, PH = 256, 32  # preview size per bar
py_, px = np.mgrid[0:PH, 0:PW].astype(float)
pv = py_ / (PH - 1)


def down(a):
    """Downscale a float array to preview size (area average, like the GPU's mipmaps)."""
    return a.reshape(PH, H // PH, PW, W // PW).mean(axis=(1, 3))


def write_tga(name, gray, alpha=None):
    g = (np.clip(gray, 0, 1) * 255).astype(np.uint8)
    a = np.full_like(g, 255) if alpha is None else (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    bgra = np.stack([g, g, g, a], axis=-1)
    h, w = g.shape
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)
    (out / name).write_bytes(header + bgra.tobytes())
    return g


def edges(img, top=0.10, bottom=0.30):
    """Light 1px lip on top, darker 2px seam at the bottom: keeps bars readable when stacked."""
    img = img.copy()
    img[:S] = np.minimum(img[:S] + top, 1)
    img[-2 * S:] *= 1 - bottom
    return img


def grain(scale):
    # Smooth value noise, stretched horizontally so it survives the bar being scaled.
    n = rng.random((H // (4 * S) + 2, W // (16 * S) + 2))
    yi, xi = y / (4 * S), x / (16 * S)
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
phase = ((x + y) % (10 * S)) / (10 * S)
grooves = 0.5 + 0.5 * np.cos(phase * 2 * np.pi)
bars["rillen"] = edges((0.98 - 0.22 * v) * (0.80 + 0.20 * grooves))
# Welle: liquid look for mana: brighter crest that rolls along the bar.
crest = 0.30 + 0.07 * np.sin(x / W * 2 * np.pi * 3)
liquid = np.where(v < crest, 0.78 + 0.22 * (v / crest), 1.0 - 0.32 * ((v - crest) / (1 - crest)))
glint = 0.10 * np.exp(-(((v - crest) / 0.05) ** 2))
bars["welle"] = edges(liquid + glint, top=0.0)

for name, img in bars.items():
    write_tga(name + ".tga", img)
    # Matching background: same structure, dark and flattened, so the empty part keeps the look.
    write_tga(name + "_hg.tga", 0.20 + 0.20 * np.clip(img, 0, 1))

# Hintergrund: dark, also tinted by the addon's background color; inverse falloff.
bg = 0.30 + 0.12 * v + grain(0.05)
write_tga("hintergrund.tga", bg)
print("wrote", ", ".join(list(bars) + ["hintergrund"]), "(+ _hg)")

if len(sys.argv) == 3 and sys.argv[1] == "--preview":
    from PIL import Image, ImageDraw
    tints = {"Gesundheit": (140, 193, 105), "Mana": (0, 112, 222), "Bernstein": (200, 121, 30)}
    rows, pad, label = list(bars), 8, 90
    img = Image.new("RGB", (label + len(tints) * (PW + pad) + pad, pad + len(rows) * (PH + pad) + 20), (6, 4, 2))
    d = ImageDraw.Draw(img)
    for j, t in enumerate(tints):
        d.text((label + pad + j * (PW + pad), 4), t, fill=(244, 236, 225))
    for i, name in enumerate(rows):
        top = 20 + pad + i * (PH + pad)
        d.text((8, top + 10), name, fill=(224, 166, 74))
        g = np.clip(down(bars[name]), 0, 1)[..., None]
        for j, c in enumerate(tints.values()):
            fill = (g * np.array(c)).astype(np.uint8)
            bgimg = (np.clip(down(bg), 0, 1)[..., None] * np.array((60, 45, 25))).astype(np.uint8)
            fill[:, int(PW * 0.7):] = bgimg[:, int(PW * 0.7):]  # 70 % filled, shows the background too
            img.paste(Image.fromarray(fill), (label + pad + j * (PW + pad), top))
    img = img.resize((img.width * 2, img.height * 2), Image.NEAREST)
    img.save(sys.argv[2])
    print("preview", sys.argv[2])


# --- Segmentierte Leisten: schräge Blöcke mit durchsichtigen Lücken -----------------------------
# Fill and background share the same mask, so empty segments show as dark blocks in the same shape.
# Rendered 4x supersampled for clean slanted edges.
# Lean of every segment over the full bar height, in base pixels. Same angle for 20, 10 and 5.
# 4.5 px looked almost vertical on a 260x26 nameplate; 10 px (stage A) was chosen in-game.
LEAN = 10


def segment_mask(count, gap=0.22, slanted_ends=False, ss=4):
    yy, xx = np.mgrid[0:H * ss, 0:W * ss].astype(float)
    yy, xx = (yy + 0.5) / ss, (xx + 0.5) / ss
    # Shear: upper rows shift right, so segments lean forward like "/". Slant in segment widths.
    seg_w = W / count
    slant = LEAN * S / seg_w
    u = (xx + (yy / H) * slant * seg_w) / seg_w
    if not slanted_ends:
        # Gaps only between segments (u = 1 .. count-1), both ends straight at the texture edge.
        inside = ~((u >= 1) & (u < count) & ((u % 1.0) < gap))
    else:
        # Outer ends lean like the gaps: the bar is one parallelogram from u = slant to u = count,
        # split into equal segments that keep the gap/segment ratio.
        span = count - slant
        step = span / (count - gap)  # count segments + (count - 1) gaps, gap = gap * step
        w = u - slant
        inside = (w >= 0) & (w <= span) & ((w % step) <= step * (1 - gap))
    m = inside.reshape(H, ss, W, ss).mean(axis=(1, 3))
    return m


SLANTED_ENDS = (20, 10, 5)  # these lean at both outer ends too


def segmented(count):
    m = segment_mask(count, slanted_ends=count in SLANTED_ENDS)
    shade = 1.0 - 0.22 * v ** 1.2
    shade[:S] = 1.0
    shade[-2 * S:] *= 0.70
    write_tga(f"segmente{count}.tga", shade, m)
    write_tga(f"segmente{count}_hg.tga", 0.20 + 0.20 * shade, m)
    return shade, m


segs = {n: segmented(n) for n in (20, 10, 5)}
print("wrote segmente20, segmente10, segmente5 (+ _hg)")

if len(sys.argv) == 3 and sys.argv[1] == "--preview":
    from PIL import Image, ImageDraw

    def bar(n, color, fill, bgcol=(60, 45, 25)):
        shade, m = (down(a) for a in segs[n])
        bgshade = 0.30 + 0.10 * pv
        cut = int(PW * fill)
        rgb = np.where(px[..., None] < cut, shade[..., None] * np.array(color),
                       bgshade[..., None] * np.array(bgcol) * 2.2)
        alpha = m[..., None]
        canvas = np.array((6, 4, 2)) * (1 - alpha) + rgb * alpha
        return Image.fromarray(canvas.clip(0, 255).astype(np.uint8))

    rows = [("20 Segmente", 20, (244, 236, 225), 0.83), ("20, Gesundheit", 20, (140, 193, 105), 0.38),
            ("10 Segmente", 10, (244, 236, 225), 0.73), ("10, Gesundheit", 10, (140, 193, 105), 0.45),
            ("10, Mana", 10, (0, 112, 222), 0.90), ("5 Segmente", 5, (224, 166, 74), 0.60),
            ("5, Wut", 5, (224, 100, 79), 0.30)]
    pad, label = 10, 100
    img = Image.new("RGB", (label + PW + pad * 2, pad + len(rows) * (PH + pad)), (6, 4, 2))
    d = ImageDraw.Draw(img)
    for i, (txt, n, c, f) in enumerate(rows):
        top = pad + i * (PH + pad)
        d.text((8, top + 10), txt, fill=(224, 166, 74))
        img.paste(bar(n, c, f), (label, top))
    img = img.resize((img.width * 2, img.height * 2), Image.LANCZOS)
    seg_png = pathlib.Path(sys.argv[2]).with_name("media-segmente.png")
    img.save(seg_png)
    print("preview", seg_png)


# --- Klinge: flat, Destiny-like look (inspired, not copied) -----------------------------------
# Thin flat body, bright 1px lip, both ends cut diagonally ("/" like the segments),
# optional long segments with hairline gaps and fine tick marks.
def blade_mask(cut=0.045, gaps=(), gap_w=3.0 * S, ss=4):
    yy, xx = np.mgrid[0:H * ss, 0:W * ss].astype(float)
    yy, xx = (yy + 0.5) / ss, (xx + 0.5) / ss
    lean = (yy / H) * cut * W  # 0 at the top, cut*W at the bottom
    inside = (xx >= cut * W - lean) & (xx <= W - lean)  # top-left and bottom-right cut away
    for g in gaps:  # gap centers as fraction of the width, same lean as the ends
        c = g * W + cut * W / 2 - lean
        inside &= np.abs(xx - c) > gap_w / 2
    return inside.reshape(H, ss, W, ss).mean(axis=(1, 3))


def blade_shade(ticks=0):
    shade = np.full((H, W), 0.90)
    shade[:3 * S] = 1.0           # bright lip
    shade[3 * S:5 * S] = 0.80     # thin dark line under it, gives the crisp HUD edge
    shade[-3 * S:] = 0.68         # bottom seam
    if ticks:
        shade[5 * S:-3 * S][:, (np.arange(W) % (W // ticks)) < S] *= 0.78
    return shade


blades = {
    "klinge": (blade_shade(), blade_mask()),
    "klinge_segmente": (blade_shade(), blade_mask(gaps=(1 / 3, 2 / 3))),
    "klinge_raster": (blade_shade(ticks=16), blade_mask()),
}
for name, (shade, m) in blades.items():
    write_tga(name + ".tga", shade, m)
    write_tga(name + "_hg.tga", 0.20 + 0.20 * shade, m)
print("wrote", ", ".join(blades), "(+ _hg)")

if len(sys.argv) == 3 and sys.argv[1] == "--preview":
    from PIL import Image, ImageDraw

    def blade_bar(name, color, fill, height):
        shade, m = (down(a) for a in blades[name])
        bgshade = 0.28 + 0.08 * pv
        cut = int(PW * fill)
        rgb = np.where(px[..., None] < cut, shade[..., None] * np.array(color),
                       bgshade[..., None] * np.array((60, 45, 25)) * 2.2)
        a = m[..., None]
        out_ = (np.array((6, 4, 2)) * (1 - a) + rgb * a).clip(0, 255).astype(np.uint8)
        # Show it the way a nameplate would: squashed to a thin bar.
        return Image.fromarray(out_).resize((PW * 2, height), Image.LANCZOS)

    rows = [("Klinge", "klinge", (244, 236, 225), 0.68), ("Klinge, Gegner", "klinge", (224, 100, 79), 0.52),
            ("Klinge, Boss", "klinge", (224, 166, 74), 0.81),
            ("Klinge Segmente", "klinge_segmente", (111, 168, 216), 0.58),
            ("Klinge Segmente", "klinge_segmente", (244, 236, 225), 1.0),
            ("Klinge Raster", "klinge_raster", (140, 193, 105), 0.74)]
    pad, label, h = 22, 230, 22
    img = Image.new("RGB", (label + PW * 2 + pad, pad + len(rows) * (h + pad)), (6, 4, 2))
    d = ImageDraw.Draw(img)
    for i, (txt, n, c, f) in enumerate(rows):
        top = pad + i * (h + pad)
        d.text((16, top + 5), txt, fill=(224, 166, 74))
        img.paste(blade_bar(n, c, f, h), (label, top))
    p_ = pathlib.Path(sys.argv[2]).with_name("media-klinge.png")
    img.save(p_)
    print("preview", p_)


# --- Weitere Leisten -----------------------------------------------------------------------------
# All measures in base pixels (256x32 layout), b() converts to texture pixels.
def b(px_):
    return px_ * S


def supersample(fn, shape=None, ss=4):
    """Evaluates a boolean shape fn(yy, xx) on a finer grid and averages: clean diagonal edges."""
    h, w = shape or (H, W)
    yy, xx = np.mgrid[0:h * ss, 0:w * ss].astype(float)
    yy, xx = (yy + 0.5) / ss, (xx + 0.5) / ss
    return fn(yy, xx).reshape(h, ss, w, ss).mean(axis=(1, 3))


def value_noise(cell_y, cell_x, seed):
    r = np.random.default_rng(seed)
    n = r.random((int(H / cell_y) + 2, int(W / cell_x) + 2))
    yi, xi = y / cell_y, x / cell_x
    y0, x0 = yi.astype(int), xi.astype(int)
    fy, fx = yi - y0, xi - x0
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    top = n[y0, x0] * (1 - fx) + n[y0, x0 + 1] * fx
    bot = n[y0 + 1, x0] * (1 - fx) + n[y0 + 1, x0 + 1] * fx
    return top * (1 - fy) + bot * fy


base_shade = edges(1.0 - 0.22 * v)
extra = {}

# Chevron: ">" arrows with see-through gaps, points in fill direction (good for cast bars).
period, gap_c, depth = b(256 / 12), b(4.5), b(7)
extra["chevron"] = (base_shade, supersample(
    lambda yy, xx: ((xx + np.abs(yy - H / 2) / (H / 2) * depth) % period) >= gap_c))

# Waben: fine hexagon grid, darker seams on the falloff.
def hex_lines(yy, xx, size=b(7), line=b(0.9)):
    q = xx / (size * 1.5)
    col = np.floor(q)
    yo = yy / (size * np.sqrt(3)) - 0.5 * (col % 2)
    row = np.floor(yo)
    best = np.full(xx.shape, np.inf)
    second = np.full(xx.shape, np.inf)
    for dc in (-1, 0, 1):
        for dr in (-1, 0, 1):
            c = col + dc
            r = row + dr
            cx = c * size * 1.5
            cy = (r + 0.5 * (c % 2) + 0.5) * size * np.sqrt(3)
            d = np.hypot(xx - cx, yy - cy)
            second = np.where(d < best, best, np.minimum(second, d))
            best = np.minimum(best, d)
    return (second - best) < line


extra["waben"] = (base_shade * (1 - 0.30 * supersample(hex_lines)), None)

# LED: square cells in two rows with see-through gaps, like a level meter.
cell, gap_l = b(256 / 32), b(1.6)
extra["led"] = (base_shade, supersample(
    lambda yy, xx: ((xx % cell) >= gap_l) & ((yy % (H / 2)) >= gap_l) & (yy >= gap_l / 2)))

# Gebürstet: fine horizontal metal streaks.
streak = value_noise(b(0.7), b(40), 11) * 0.6 + value_noise(b(1.5), b(90), 12) * 0.4
extra["gebuerstet"] = (edges(0.80 + 0.20 * streak - 0.12 * v), None)

# Glutadern: dark crust with glowing cracks, the most Ember one.
n = value_noise(b(6), b(14), 21) * 0.65 + value_noise(b(3), b(7), 22) * 0.35
veins = np.exp(-((np.abs(n - 0.5) / 0.035) ** 2))
extra["glutadern"] = (edges(0.42 + 0.10 * value_noise(b(4), b(10), 23) + 0.55 * veins - 0.08 * v), None)

# Doppelstrich: two thin lines, nothing in between.
extra["doppelstrich"] = (np.full((H, W), 1.0) - 0.15 * v, supersample(
    lambda yy, xx: ((yy >= H * 0.22) & (yy < H * 0.40)) | ((yy >= H * 0.60) & (yy < H * 0.78))))

for name, (shade, m) in extra.items():
    write_tga(name + ".tga", shade, m)
    write_tga(name + "_hg.tga", 0.20 + 0.20 * np.clip(shade, 0, 1), m)
print("wrote", ", ".join(extra), "(+ _hg)")


# --- Überlagerungen, Funke, Rahmen, Glühen -------------------------------------------------------
# White with alpha; the nameplate addon tints them and lays them over the bar.
over = {}
# Absorb: diagonal stripes, half transparent, for shields on top of health.
ph = ((x - y) % b(8)) / b(8)
stripes = supersample(lambda yy, xx: (((xx - yy) % b(8)) / b(8)) < 0.5)
over["absorb"] = (np.ones((H, W)), 0.18 + 0.50 * stripes)
# Heilvorhersage: soft, brighter toward the top.
over["heilung"] = (np.ones((H, W)), 0.75 - 0.30 * v)
for name, (g, a) in over.items():
    write_tga(name + ".tga", g, a)

# Funke: soft vertical spark for the fill edge, 16x32, use with ADD blend.
fy_, fx_ = np.mgrid[0:32, 0:16].astype(float)
spark = np.exp(-(((fx_ - 7.5) / 1.8) ** 2)) * np.exp(-(((fy_ - 15.5) / 13) ** 4))
spark += 0.6 * np.exp(-(((fx_ - 7.5) / 0.6) ** 2)) * np.exp(-(((fy_ - 15.5) / 14.5) ** 6))
write_tga("funke.tga", np.ones_like(spark), np.clip(spark, 0, 1))

# Rahmen: backdrop edge file (8 tiles: left, right, top, bottom, TL, TR, BL, BR), 16 px per tile
# (shown at edgeSize 2-6, so small tiles avoid aliasing).
# Edge tiles are solid, so they are right whichever way the engine rotates top/bottom.
# Corners are cut diagonally (outer triangle transparent) like the Klinge ends.
T = 16
tiles = [np.ones((T, T)) for _ in range(4)]
cut_ = lambda f: supersample(f, (T, T))
tiles.append(cut_(lambda yy, xx: (xx + yy) >= T * 0.5))            # TL
tiles.append(cut_(lambda yy, xx: ((T - xx) + yy) >= T * 0.5))      # TR
tiles.append(cut_(lambda yy, xx: (xx + (T - yy)) >= T * 0.5))      # BL
tiles.append(cut_(lambda yy, xx: ((T - xx) + (T - yy)) >= T * 0.5))  # BR
edge = np.concatenate(tiles, axis=1)
write_tga("rahmen.tga", np.ones_like(edge), edge)

# Glühen: soft glow around a nameplate-shaped box, 256x64. Ziel wide and soft, Bedrohung tight.
gy, gx = np.mgrid[0:64, 0:256].astype(float)
IX, IY = 20, 17  # inset of the box from the texture edge
d_ = np.hypot(np.maximum(np.abs(gx - 127.5) - (128 - IX), 0), np.maximum(np.abs(gy - 31.5) - (32 - IY), 0))
# Inside the box the glow fades out over 1 px instead of a hard step (no aliasing at the edge).
inside_ = np.clip(np.minimum((128 - IX) - np.abs(gx - 127.5), (32 - IY) - np.abs(gy - 31.5)) + 0.5, 0, 1)
write_tga("ziel_glow.tga", np.ones_like(d_), (1 - inside_) * np.exp(-((d_ / 8) ** 1.5)))
write_tga("bedrohung_glow.tga", np.ones_like(d_), (1 - inside_) * np.exp(-((d_ / 5) ** 0.9)))
print("wrote absorb, heilung, funke, rahmen, ziel_glow, bedrohung_glow")
