#!/usr/bin/env python3
"""Renders BoroUI's own portrait crests for the unit frames as 32-bit TGA, 256 x 256: forged
blade wings for elite, rare, rare elite and boss, the heat at the boss wing's root and the rest
halo. Drawn for a portrait whose outer side is the left; the ring's outer edge lies at a quarter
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
R0 = 0.235  # blade roots, just under the ring's edge (0.25)
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


def polar(r, deg):
    a = math.radians(deg)
    return ((0.5 + r * math.cos(a)) * N, (0.5 - r * math.sin(a)) * N)


def curve(p0, c, p1, n=24):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * c[0] + t * t * p1[0],
             (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * c[1] + t * t * p1[1]) for t in (i / n for i in range(n + 1))]


def blade(base, half, tip_r, tip_deg):
    """One scythe blade: a curved back (upper edge), a hollow belly. Returns outline and back."""
    a, b, tip = polar(R0, base - half), polar(R0, base + half), polar(tip_r, tip_deg)
    back = curve(a, polar(R0 + (tip_r - R0) * 0.62, base - half - 9), tip)
    belly = curve(tip, polar(R0 + (tip_r - R0) * 0.42, base + half * 0.2), b)
    return back + belly, back


def wing(blades):
    """Luminance and alpha of a wing: lit backs, darker bellies, a dark seam around each blade."""
    lum = Image.new("L", (N, N), 0)
    alpha = Image.new("L", (N, N), 0)
    yy, xx = np.mgrid[0:N, 0:N]
    rad = np.hypot(xx / N - 0.5, yy / N - 0.5)
    for base, half, tip_r, tip_deg in blades:  # lower blades first, upper ones lie on top
        shape, back = blade(base, half, tip_r, tip_deg)
        m = Image.new("L", (N, N), 0)
        ImageDraw.Draw(m).polygon(shape, fill=255)
        seam = m.filter(ImageFilter.MaxFilter(4 * SS + 1))
        alpha = ImageChops.lighter(alpha, seam)
        lum = Image.composite(Image.new("L", (N, N), 26), lum, seam)
        # body: brighter towards the tip
        body = np.clip(150 + (rad - R0) / max(0.01, tip_r - R0) * 70, 0, 255).astype(np.uint8)
        lum = Image.composite(Image.fromarray(body), lum, m)
        edge = Image.new("L", (N, N), 0)
        ImageDraw.Draw(edge).line(back, fill=255, width=int(2.2 * SS))
        edge = ImageChops.multiply(edge, m)
        lum = Image.composite(Image.new("L", (N, N), 255), lum, edge)
    return lum, alpha


def star(lum, alpha, r, deg, size):
    cx, cy = polar(r, deg)
    s = size * N
    pts = []
    for i in range(8):
        rr = s if i % 2 == 0 else s * 0.36
        a = math.radians(90 + i * 45)
        pts.append((cx + rr * math.cos(a), cy - rr * math.sin(a)))
    m = Image.new("L", (N, N), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    seam = m.filter(ImageFilter.MaxFilter(4 * SS + 1))
    alpha = ImageChops.lighter(alpha, seam)
    lum = Image.composite(Image.new("L", (N, N), 26), lum, seam)
    lum = Image.composite(Image.new("L", (N, N), 255), lum, m)
    return lum, alpha


def hollow(lum, alpha):
    """Rare: only the blades' rims stay."""
    inner = alpha.filter(ImageFilter.MinFilter(14 * SS + 1))
    alpha = ImageChops.subtract(alpha, inner)
    return lum, alpha


def save(name, lum, alpha):
    l = np.asarray(lum.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)
    a = np.asarray(alpha.resize((SIZE, SIZE), Image.LANCZOS), np.uint8)
    bgra = np.dstack([l, l, l, a])
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (root / name).write_bytes(header + bgra.tobytes())
    return Image.fromarray(np.dstack([l, l, l, a]), "RGBA")


# base angle, half width, tip radius, tip angle (degrees, 180 = straight out)
ELITE = [(222, 12, 0.335, 214), (194, 13, 0.385, 180), (165, 13, 0.435, 147), (136, 13, 0.475, 116)]
BOSS = [(238, 10, 0.33, 236), (216, 11, 0.385, 208), (193, 12, 0.43, 180), (169, 12, 0.465, 152), (145, 12, 0.49, 125),
        (121, 11, 0.478, 101),
        (205, 8, 0.31, 197), (181, 8, 0.33, 170), (157, 8, 0.345, 143), (133, 8, 0.35, 117)]


def heat(blades):
    """The glow where the blades leave the ring."""
    _, alpha = wing(blades)
    yy, xx = np.mgrid[0:N, 0:N]
    rad = np.hypot(xx / N - 0.5, yy / N - 0.5)
    fall = np.clip(np.exp(-(rad - 0.25) / 0.028) * 0.75, 0, 1) * (rad > 0.2)
    a = Image.fromarray((np.asarray(alpha, np.float32) * fall).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5 * SS))
    return Image.new("L", (N, N), 255), a


def halo():
    """Rest: a soft halo outside the ring."""
    yy, xx = np.mgrid[0:N, 0:N]
    rad = np.hypot(xx / N - 0.5, yy / N - 0.5)
    d = rad - 0.25
    a = np.where(d < 0, np.exp(-(d / 0.012) ** 2), np.exp(-d / 0.055)) * (rad < 0.5) * np.clip((0.5 - rad) / 0.06, 0, 1)
    return Image.new("L", (N, N), 255), Image.fromarray((a * 255).astype(np.uint8))


def main():
    out = {}
    out["elite"] = save("uf-wing-elite.tga", *wing(ELITE))
    out["rare"] = save("uf-wing-rare.tga", *star(*hollow(*wing(ELITE)), 0.335, 247, 0.04))
    out["rareelite"] = save("uf-wing-rareelite.tga", *star(*wing(ELITE), 0.335, 247, 0.04))
    out["boss"] = save("uf-wing-boss.tga", *wing(BOSS))
    out["heat"] = save("uf-wing-heat.tga", *heat(BOSS))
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
            r = SIZE * 0.25
            d.ellipse([SIZE / 2 - r, SIZE / 2 - r, SIZE / 2 + r, SIZE / 2 + r], fill=(23, 16, 10, 255), outline=steel + (255,), width=3)
            sheet.paste(tile, (i * SIZE, 0))
        sheet.save(path)


if __name__ == "__main__":
    main()
