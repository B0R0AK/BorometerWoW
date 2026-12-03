#!/usr/bin/env python3
"""Renders BoroUI's own portrait crests for the unit frames as 32-bit TGA, 256 x 256: forged
blade wings for elite, rare, rare elite and boss, the heat at the boss wing's root and the rest
halo. Drawn for a portrait whose outer side is the left; the ring's outer edge lies at a fifth
of the texture. Grey shading is baked in, the colour comes from the vertex colour.
With --sheet PATH it also writes a preview on a dark plate."""
import math
import pathlib
import struct
import sys

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

SIZE, SS = 256, 4
N = SIZE * SS
RING = 0.2  # the ring's outer edge as a share of the texture
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


def at(r, deg):
    a = math.radians(deg)
    return (0.5 + r * math.cos(a), 0.5 - r * math.sin(a))


def px(points):
    return [(x * N, y * N) for x, y in points]


def feather(root_deg, dir_deg, length, width, bend):
    """A forged feather: spine from the ring outwards, bent upwards, a sharp tip.
    Returns the upper edge, the spine and the lower edge."""
    x0, y0 = at(RING - 0.02, root_deg)
    d = math.radians(dir_deg)
    ax, ay = math.cos(d), -math.sin(d)
    nx, ny = ay, -ax  # normal, towards the top on the left side
    if ny > 0:
        nx, ny = -nx, -ny
    up, spine, low = [], [], []
    for i in range(41):
        t = i / 40
        off = bend * math.sin(math.pi * t * 0.5) ** 2 * length
        cx, cy = x0 + ax * length * t + nx * off, y0 + ay * length * t + ny * off
        w = width * (1 - t ** 2.4) ** 0.85 * min(1.0, 0.62 + t * 2.4)
        spine.append((cx, cy))
        up.append((cx + nx * w * 0.9, cy + ny * w * 0.9))
        low.append((cx - nx * w * 1.1, cy - ny * w * 1.1))
    return up, spine, low


def mask(points):
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon(px(points), fill=255)
    return m


def flat(v):
    return Image.new("L", (N, N), v)


YY, XX = np.mgrid[0:N, 0:N]
RAD = np.hypot(XX / N - 0.5, YY / N - 0.5)


def lay(lum, alpha, up, spine, low, tone=1.0):
    """Paints one feather over what is there: a dark seam, a lit upper half, a shaded lower
    half, a bright spine and a bright upper rim."""
    whole = mask(up + low[::-1])
    seam = whole.filter(ImageFilter.MaxFilter(3 * SS + 1))
    alpha = ImageChops.lighter(alpha, seam)
    lum = Image.composite(flat(18), lum, seam)
    # lighter towards the tip, dimmer where the feather leaves the ring
    grow = np.clip((RAD - RING) / 0.22, 0, 1)
    upper = Image.fromarray(np.clip((168 + grow * 62) * tone, 0, 255).astype(np.uint8))
    lower = Image.fromarray(np.clip((92 + grow * 46) * tone, 0, 255).astype(np.uint8))
    lum = Image.composite(lower, lum, whole)
    lum = Image.composite(upper, lum, mask(up + spine[::-1]))
    for line, width, value in ((spine, 1.3, 250), (up, 1.6, 255)):
        e = Image.new("L", (N, N), 0)
        ImageDraw.Draw(e).line(px(line[2:-1]), fill=255, width=int(width * SS))
        lum = Image.composite(flat(int(min(255, value * tone))), lum, ImageChops.multiply(e, whole))
    return lum, alpha


def wing(n, top=112, bottom=238, long=0.29, short=0.13, coverts=0, horn=False):
    """A wing of n flight feathers from the bottom to the top of the ring's outer side."""
    lum, alpha = flat(0), flat(0)
    for i in range(n):
        t = i / (n - 1)
        e = t ** 1.25
        root_deg = bottom + (top - bottom) * t
        dir_deg = 206 + (112 - 206) * e
        lum, alpha = lay(lum, alpha, *feather(root_deg, dir_deg, short + (long - short) * e, 0.050 + 0.022 * t, 0.16 + 0.10 * t))
    for i in range(coverts):  # a second, shorter row on top
        t = (i + 0.5) / coverts
        root_deg = bottom - 6 + (top - bottom + 4) * t
        dir_deg = 208 + (124 - 208) * t ** 1.2
        lum, alpha = lay(lum, alpha, *feather(root_deg, dir_deg, 0.085 + 0.075 * t, 0.040, 0.16), tone=0.84)
    if horn:
        lum, alpha = lay(lum, alpha, *feather(98, 86, 0.21, 0.040, -0.10))
    return collar(lum, alpha, top - (14 if horn else 6), bottom + 6)


def collar(lum, alpha, a0, a1):
    """The band the feathers are riveted to, around the ring's outer side."""
    outer = [at(RING + 0.030, a0 + (a1 - a0) * i / 60) for i in range(61)]
    inner = [at(RING - 0.012, a0 + (a1 - a0) * i / 60) for i in range(61)]
    band = mask(outer + inner[::-1])
    seam = band.filter(ImageFilter.MaxFilter(3 * SS + 1))
    alpha = ImageChops.lighter(alpha, seam)
    lum = Image.composite(flat(18), lum, seam)
    shade = Image.fromarray(np.clip(215 - (RAD - RING) / 0.03 * 95, 0, 255).astype(np.uint8))
    lum = Image.composite(shade, lum, band)
    d = ImageDraw.Draw(lum)
    steps = max(3, int((a1 - a0) / 21))
    for i in range(steps + 1):
        cx, cy = at(RING + 0.012, a0 + 6 + (a1 - a0 - 12) * i / steps)
        r = 0.0065 * N
        d.ellipse([cx * N - r, cy * N - r, cx * N + r, cy * N + r], fill=40)
        d.ellipse([cx * N - r * 0.55, cy * N - r * 0.75, cx * N + r * 0.35, cy * N + r * 0.15], fill=255)
    return lum, alpha


def star(lum, alpha, r, deg, size):
    cx, cy = at(r, deg)
    pts = []
    for i in range(8):
        rr = size if i % 2 == 0 else size * 0.34
        a = math.radians(90 + i * 45)
        pts.append((cx + rr * math.cos(a), cy - rr * math.sin(a)))
    m = mask(pts)
    seam = m.filter(ImageFilter.MaxFilter(3 * SS + 1))
    alpha = ImageChops.lighter(alpha, seam)
    lum = Image.composite(flat(18), lum, seam)
    lum = Image.composite(flat(255), lum, m)
    half = mask([pts[0], pts[1], pts[2], pts[3], pts[4], (cx, cy)])  # right half in shade
    lum = Image.composite(flat(150), lum, half)
    return lum, alpha


def save(name, lum, alpha):
    l = np.asarray(lum.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)
    a = np.asarray(alpha.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)
    bgra = np.dstack([l, l, l, a])
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (root / name).write_bytes(header + bgra.tobytes())
    return Image.fromarray(np.dstack([l, l, l, a]), "RGBA")


def heat(lum_alpha):
    """The glow where the feathers leave the ring."""
    _, alpha = lum_alpha
    fall = np.clip(np.exp(-(RAD - RING) / 0.035), 0, 1) * (RAD > RING - 0.03) * 0.8
    a = Image.fromarray((np.asarray(alpha, np.float32) * fall).astype(np.uint8)).filter(ImageFilter.GaussianBlur(4 * SS))
    return flat(255), a


def halo():
    """Rest: a soft halo outside the ring with a brighter inner line."""
    d = RAD - RING
    a = np.where(d < 0, np.exp(-(d / 0.010) ** 2), 0.55 * np.exp(-d / 0.05) + 0.45 * np.exp(-(d / 0.012) ** 2))
    a = a * np.clip((0.5 - RAD) / 0.08, 0, 1)
    return flat(255), Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))


def main():
    out = {}
    elite = dict(n=6)
    boss = dict(n=8, top=116, bottom=244, long=0.295, coverts=5, horn=True)
    out["elite"] = save("uf-wing-elite.tga", *wing(**elite))
    out["rare"] = save("uf-wing-rare.tga", *star(*wing(n=4, top=128, long=0.225), 0.285, 252, 0.034))
    out["rareelite"] = save("uf-wing-rareelite.tga", *star(*wing(**elite), 0.285, 252, 0.034))
    out["boss"] = save("uf-wing-boss.tga", *wing(**boss))
    out["heat"] = save("uf-wing-heat.tga", *heat(wing(**boss)))
    out["rest"] = save("uf-rest.tga", *halo())
    if "--sheet" in sys.argv:
        path = sys.argv[sys.argv.index("--sheet") + 1]
        steel, amber = (198, 214, 226), (200, 121, 30)
        sheet = Image.new("RGBA", (SIZE * 5, SIZE), (34, 40, 36, 255))

        def tint(im, c, add=False):
            a = np.asarray(im, np.float32) / 255
            rgb = a[..., :3] * np.array(c) / 255
            return rgb, a[..., 3:]

        for i, (key, layers) in enumerate([("elite", [("elite", steel)]), ("rare", [("rare", steel)]),
                                          ("rareelite", [("rareelite", steel)]),
                                          ("boss", [("boss", steel), ("heat", amber)]), ("rest", [("rest", amber)])]):
            base = np.full((SIZE, SIZE, 3), (34 / 255, 40 / 255, 36 / 255), np.float32)
            for name, c in layers:
                rgb, a = tint(out[name], c)
                base = base + rgb * a if name in ("heat", "rest") else base * (1 - a) + rgb * a
            tile = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8)).convert("RGBA")
            d = ImageDraw.Draw(tile)
            r = SIZE * RING
            d.ellipse([SIZE / 2 - r, SIZE / 2 - r, SIZE / 2 + r, SIZE / 2 + r], fill=(23, 16, 10, 255), outline=steel + (255,), width=3)
            sheet.paste(tile, (i * SIZE, 0))
        sheet.save(path)


if __name__ == "__main__":
    main()
