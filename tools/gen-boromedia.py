#!/usr/bin/env python3
"""Renders every texture of the BoroMedia addon (BoroMedia/Textures).

All drawings are computed here; nothing is traced from other addons. The textures are white and
grey with alpha, the colour comes from the addon that uses them (SetStatusBarColor and friends).

Bars are drawn on a 400 x 50 design grid and written once per tier in TIERS, each computed at its
own size (never scaled from another tier); line widths snap to whole texels of the tier. Size and
format of the bars are the two lines below. Frames, spark and glows are written once, as TGA with
power-of-two sizes. Shaped edges are supersampled (SS x SS samples per texel), smooth ramps get half
a level of noise before rounding (no banding when the client stretches them). Every pattern that
runs the whole length has a whole number of periods, so it tiles without a seam.

A background ("_hg") is its bar with the same alpha and a compressed, darker luminance: fill and
background always cover each other exactly.

    python3 tools/gen-boromedia.py [--out DIR]
"""
import argparse
import pathlib
import struct
import zlib

import numpy as np
from PIL import Image

# Bar tiers (folder DPI<key> -> width, height) and bar format.
# For one power-of-two TGA set instead: TIERS = {144: (512, 64)} and BAR_EXT = "tga".
TIERS = {96: (267, 33), 144: (400, 50)}
BAR_EXT = "png"
# Frames, spark and glows per tier, same format as the bars: name -> {tier: (width, height)}.
EXTRA_SIZES = {"rahmen": {96: (128, 16), 144: (192, 24)}, "rahmen_rund": {96: (256, 32), 144: (384, 48)}, "funke": {96: (16, 32), 144: (24, 48)}, "ziel_glow": {96: (256, 64), 144: (384, 96)}, "bedrohung_glow": {96: (256, 64), 144: (384, 96)}, "schatten_glow": {96: (256, 64), 144: (384, 96)}}

DW, DH = 400.0, 50.0   # design grid of the bars; all bar geometry below is in these units
SS = 8                 # supersampling per axis
ROOT = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "BoroMedia" / "Textures"

# Texels per design unit of the tier being rendered; set_tier() changes them.
SX, SY = 1.0, 1.0
FOOT = 3.0   # dark line along the bottom
HAIR = 2.0   # light line along the top


def X(v):
    """Snaps a length along the bar to whole texels of the current tier (at least one)."""
    return max(round(v * SX), 1) / SX


def Y(v):
    return max(round(v * SY), 1) / SY


def set_tier(w, h):
    global SX, SY, FOOT, HAIR
    SX, SY = w / DW, h / DH
    FOOT, HAIR = Y(3.0), Y(2.0)


# ---------------------------------------------------------------- helpers

def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def seed(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


def blur_wrap(a, sigma, axis):
    """Gaussian blur along one axis with wrap-around."""
    n = a.shape[axis]
    k = np.exp(-2 * (np.pi * np.fft.fftfreq(n) * sigma) ** 2)
    shape = [1, 1]
    shape[axis] = n
    return np.real(np.fft.ifft(np.fft.fft(a, axis=axis) * k.reshape(shape), axis=axis))


def unit(a):
    a = a - a.mean()
    return a / max(a.std(), 1e-9)


def render(fn, w, h, gw, gh):
    """Evaluates fn(x, y) -> (lum, alpha) on SS x SS samples per texel of a w x h image whose
    coordinates span gw x gh, and box-filters down. lum is defined everywhere (also where alpha
    is 0), so a filtered edge never pulls in black."""
    xs = (np.arange(w * SS) + 0.5) * (gw / (w * SS))
    ys = (np.arange(h * SS) + 0.5) * (gh / (h * SS))
    x, y = np.meshgrid(xs, ys)
    out = fn(x, y)
    lum, alpha = out if isinstance(out, tuple) else (out, 1.0)

    def box(a):
        a = np.broadcast_to(np.asarray(a, float), x.shape)
        return a.reshape(h, SS, w, SS).mean(axis=(1, 3))

    return box(lum), box(alpha)


def quantize(name, lum, alpha):
    """8 bit with half a level of noise; exact 0 and 1 stay exact."""
    rng = seed(name)
    out = np.zeros(lum.shape + (4,), np.uint8)
    l8 = np.clip(lum * 255 + rng.uniform(-0.5, 0.5, lum.shape), 0, 255).round()
    a8 = np.clip(alpha * 255 + rng.uniform(-0.5, 0.5, lum.shape), 0, 255).round()
    out[..., :3] = l8[..., None]
    out[..., 3] = a8
    return out


def write(out_dir, name, ext, lum, alpha):
    rgba = quantize(name, np.clip(lum, 0, 1), np.clip(alpha, 0, 1))
    path = out_dir / ("%s.%s" % (name, ext))
    if ext == "png":
        Image.fromarray(rgba, "RGBA").save(path, optimize=True)
    else:
        h, w = rgba.shape[:2]
        header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)
        path.write_bytes(header + rgba[..., [2, 1, 0, 3]].tobytes())


def background(lum):
    """Luminance of a bar's background: darker, contrast compressed."""
    return 0.4 * np.clip(lum, 0, 1) ** 0.45


# ---------------------------------------------------------------- shared bar parts

def ramp(y, drop=0.26, power=1.3):
    """Vertical ramp, lighter at the top; ends above the foot."""
    return 1.0 - drop * np.clip(y / (DH - FOOT), 0, 1) ** power


def foot(y, lum, k=0.69):
    return np.where(y >= DH - FOOT, lum * k, lum)


def per(x, period):
    return np.mod(x, period)


def band(d, half):
    """1 inside |d| < half; hard edge, the supersampling smooths it."""
    return (np.abs(d) < half).astype(float)


# ---------------------------------------------------------------- shapes (alpha)

SLANT = 16.0        # segments lean this far over the full height
BLADE = 18.0        # the blade leans a little more
CHEV = 7.0 / 16.0   # chevron and arrow: run per unit of height


def segments(n, gap):
    """n slanted segments with n - 1 gaps; the row spans DW - SLANT."""
    def mask(x, y):
        g = X(gap)
        width = (DW - SLANT - (n - 1) * g) / n
        u = x - SLANT * (1 - y / DH)
        k = np.floor(u / (width + g))
        return ((u >= 0) & (k < n) & (u - k * (width + g) < width)).astype(float)
    return mask


def blade(gaps=()):
    """Parallelogram over the whole length; gaps are (from, to) measured from its left edge."""
    def mask(x, y):
        u = x - BLADE * (1 - y / DH)
        m = (u >= 0) & (u < DW - BLADE)
        for a, b in gaps:
            m &= ~((u >= X(a)) & (u < X(a) + X(b - a)))
        return m.astype(float)
    return mask


def chevrons(x, y):
    """12 arrow heads pointing right, 7 wide gaps."""
    off = 22.4 + CHEV * (DH / 2 - np.abs(y - DH / 2))
    return (per(x - off, DW / 12) >= X(7.0)).astype(float)


def arrow(x, y):
    """One long arrow: notched tail on the left, point on the right."""
    depth = CHEV * DH / 2
    t = np.abs(y - DH / 2) / (DH / 2)
    return ((x >= depth * (1 - t)) & (x < DW - depth * t)).astype(float)


def leds(x, y):
    """40 x 2 cells, 2 wide gaps on whole design pixels."""
    return ((per(x, 10.0) >= X(2.0)) & (per(y, DH / 2) >= Y(2.0))).astype(float)


def two_lines(x, y):
    return (((y >= Y(11)) & (y < Y(20))) | ((y >= Y(30)) & (y < Y(39)))).astype(float)


# ---------------------------------------------------------------- luminance

def lum_glatt(x, y):
    return foot(y, ramp(y))


def lum_kante(x, y):
    lum = np.where(y < HAIR, 1.0, 0.878)
    return np.where(y >= DH - FOOT, 0.482, lum)


def lum_glanz(x, y):
    upper = 1.0 - 0.172 * (y / (DH / 2))
    lower = 0.737 - 0.122 * ((y - DH / 2) / (DH / 2 - FOOT))
    return foot(y, np.where(y < Y(23.5), upper, lower))


def lum_segment(x, y):
    return foot(y, ramp(y, 0.205, 1.15))


def lum_linear(x, y):
    return foot(y, ramp(y, 0.208, 1.0))


def lum_blade(x, y):
    lum = np.where(y < Y(5), 1.0, np.where(y < Y(8), 0.80, 0.898))
    return np.where(y >= DH - Y(5), 0.678, lum)


def lum_blade_grid(x, y):
    """Blade with a fine upright line every 1/16 of the length."""
    line = (per(x, DW / 16) < X(2.0)) & (y >= Y(8)) & (y < DH - Y(5))
    return lum_blade(x, y) * np.where(line, 0.80, 1.0)


def lum_lines(x, y):
    return 1.0 - 0.153 * y / DH


def lum_glut(x, y):
    """Ember: a dark crust under a fine hot edge, the glow rises towards the bottom."""
    v = y / DH
    body = 0.73 + 0.27 * smooth(0.10, 0.84, v) ** 1.15
    lum = np.where(y < HAIR, 1.0, body)
    return foot(y, lum, 0.62)


def veins():
    """Straight-edged veins: a main line in the lower third, a finer one above, short branches.
    Returns segments (x0, y0, x1, y1, strength); the pattern repeats over the length."""
    rng = seed("glutadern")
    segs = []

    def line(y_mid, swing, nodes, strength, branch_dir):
        xs = (np.arange(nodes) + rng.uniform(-0.28, 0.28, nodes)) * DW / nodes
        ys = y_mid + swing * rng.uniform(0.35, 1.0, nodes) * np.where(np.arange(nodes) % 2, 1, -1)
        for i in range(nodes):
            j = (i + 1) % nodes
            x1 = xs[j] + (DW if j == 0 else 0)
            segs.append((xs[i], ys[i], x1, ys[j], strength))
            if i % 2 == branch_dir and rng.random() < 0.8:
                # A branch leaves a corner and runs out towards the edge of the bar.
                dy = (ys[i] - y_mid)
                length = rng.uniform(7, 13) * np.sign(dy)
                segs.append((xs[i], ys[i], xs[i] + rng.uniform(-9, 9), ys[i] + length, strength * 0.6))

    line(35.0, 4.5, 9, 1.0, 1)
    line(13.0, 3.5, 7, 0.7, 0)
    return segs


def lum_glutadern(x, y):
    """Dark plate, a few fine glowing veins."""
    base = foot(y, 0.47 - 0.07 * y / DH, 0.72)
    core = np.zeros_like(x)
    halo = np.zeros_like(x)
    for x0, y0, x1, y1, s in veins():
        for shift in (-DW, 0.0, DW):
            ax, ay, bx, by = x0 + shift, y0, x1 + shift, y1
            if max(ax, bx) < -12 or min(ax, bx) > DW + 12:
                continue
            dx, dy = bx - ax, by - ay
            t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy), 0, 1)
            d = np.hypot(x - ax - t * dx, y - ay - t * dy)
            core = np.maximum(core, s * (d < 0.85))
            halo = np.maximum(halo, s * np.exp(-(d / 3.2) ** 2))
    glow = np.clip(core + 0.20 * halo, 0, 1)
    return base + (1.0 - base) * glow


def lum_welle(x, y):
    """One clean wave: a crest line with a soft slope above and a long one below."""
    crest = 13.0 + 3.0 * np.sin(2 * np.pi * 3 * x / DW)
    d = y - crest
    above = 0.80 + 0.14 * np.exp(-(d / 9.0) ** 2)
    below = 0.74 + 0.20 * np.exp(-(d / 22.0) ** 2) - 0.04 * np.clip(d / DH, 0, 1)
    lum = np.where(d < 0, above, below)
    lum = lum + (1.0 - lum) * 0.85 * band(d, 0.9)
    return foot(y, lum)


def lum_rillen(x, y):
    """25 machined grooves at 45 degrees: a narrow dark cut with a light lip."""
    p = per(x + y, DW / 25) / (DW / 25)
    cut = smooth(0.0, 0.10, p) - smooth(0.26, 0.36, p)
    lip = smooth(0.36, 0.42, p) - smooth(0.50, 0.62, p)
    lum = ramp(y, 0.24, 1.2) * (1 - 0.085 * cut + 0.030 * lip)
    return foot(y, np.where(y < HAIR, 0.97, lum))


def hex_edge(x, y, size):
    """Distance to the nearest edge of a flat-topped hexagon grid (corner radius = size)."""
    px, py = 3.0 * size, np.sqrt(3.0) * size
    ax, ay = per(x, px) - px / 2, per(y, py) - py / 2
    bx, by = per(x - px / 2, px) - px / 2, per(y - py / 2, py) - py / 2
    first = ax * ax + ay * ay < bx * bx + by * by
    gx, gy = np.abs(np.where(first, ax, bx)), np.abs(np.where(first, ay, by))
    return np.sqrt(3.0) / 2 * size - np.maximum(gy, 0.8660254 * gx + 0.5 * gy)


def lum_waben(x, y):
    """Honeycomb, 12 cells over the length: a fine dark joint with a faint light edge below."""
    size = DW / 36
    yy = y - DH / 2 + np.sqrt(3.0) * size / 2   # one row of cells centred on the bar
    joint = band(hex_edge(x, yy, size), 0.75)
    light = band(hex_edge(x, yy - 1.3, size), 0.6) * (1 - joint)
    lum = ramp(y, 0.22, 1.2) * (1 - 0.115 * joint + 0.035 * light)
    return foot(y, lum)


def lum_stahl(x, y):
    """Cool steel: a light band high up, a darker belly, reflected light near the bottom."""
    v = y / DH
    lum = 0.80 + 0.20 * np.exp(-((v - 0.20) / 0.17) ** 2) - 0.13 * smooth(0.30, 0.68, v) + 0.09 * smooth(0.62, 0.94, v)
    lum = np.where(y < HAIR, 1.0, lum)
    return foot(y, lum, 0.60)


def lum_schmiede(x, y):
    """Hammered: two rows of flat triangular facets, 16 per row and direction, a few tones apart."""
    tones = seed("schmiede").uniform(-1, 1, (2, 32))
    side = DW / 16
    row = np.clip(np.floor(y / (DH / 2)), 0, 1).astype(int)
    v = y / (DH / 2) - row
    u = x / side + 0.5 * row
    col = np.floor(u)
    fu = u - col
    v = np.where(row == 1, 1 - v, v)                      # the lower row mirrors the upper one
    up = np.abs(fu - 0.5) < v / 2
    index = np.where(up, 2 * col + 1, np.where(fu < 0.5, 2 * col, 2 * col + 2)).astype(int) % 32
    lum = ramp(y, 0.24, 1.2) * (1 + 0.055 * tones[row, index])
    return foot(y, np.where(y < HAIR, 1.0, lum))


RIVETS = 10


def lum_niete(x, y):
    """Smooth bar with small rivets along the top and bottom edge, one per tenth; the middle stays clear."""
    cx = (np.floor(x / (DW / RIVETS)) + 0.5) * (DW / RIVETS)
    cy = np.where(y < DH / 2, 9.0, DH - 10.0)
    dx, dy = x - cx, y - cy
    d = np.hypot(dx, dy)
    r = 3.0
    base = ramp(y, 0.22, 1.2)
    lit = -(0.6 * dx + 0.8 * dy) / np.maximum(d, 1e-6)          # 1 towards the light (upper left)
    dome = 1.0 + 0.13 * lit * (d / r) ** 1.5 + 0.05 * (1 - (d / r) ** 2) - 0.07 * smooth(r - 1.0, r, d)
    shade = 0.17 * (1 - smooth(r, r + 2.6, d)) * np.clip(0.35 - 0.65 * lit, 0, 1)
    lum = np.where(d < r, base * dome, base * (1 - shade))
    lum = np.where(y < HAIR, 1.0, lum)
    return foot(y, lum)


def lum_kerbe(x, y):
    """Smooth bar with a fine notch every tenth, cut in from the top and the bottom."""
    step = DW / 10
    k = np.round(x / step)
    inside = (k >= 1) & (k <= 9)
    d = x - k * step
    depth = (y < Y(10)) | (y >= DH - Y(10))
    cut = inside & depth & (d >= -X(1.0)) & (d < X(1.0))
    lip = inside & depth & (d >= X(1.0)) & (d < 2 * X(1.0))
    lum = ramp(y) * np.where(cut, 0.70, np.where(lip, 1.05, 1.0))
    return foot(y, np.minimum(lum, 1.0))


def brushed(name, lum, amount, length):
    """Fine even brushing at texel size: streaks along the length, wrapping."""
    rng = seed(name)
    h, w = lum.shape
    fine = unit(blur_wrap(rng.normal(size=(h, w)), length * w / DW, 1))
    hair = unit(blur_wrap(rng.normal(size=(h, w)), 0.25 * length * w / DW, 1))
    body = (np.arange(h)[:, None] >= round(HAIR * h / DH)) & (np.arange(h)[:, None] < h - round(FOOT * h / DH))
    return lum * (1 + amount * body * np.clip(0.75 * fine + 0.45 * hair, -2.5, 2.5))


# ---------------------------------------------------------------- overlays

def absorb(x, y):
    """32 stripes at 45 degrees, half covered; a veil, not a bar."""
    stripe = per(x - y + 0.2, DW / 32) < DW / 64
    return 1.0, np.where(stripe, 0.678, 0.176)


def heilung(x, y):
    return 1.0, 0.754 - 0.307 * y / DH


# ---------------------------------------------------------------- bar table

def shaped(lum, mask):
    return lambda x, y: (lum(x, y), mask(x, y))


BARS = {
    "glatt": lum_glatt,
    "glanz": lum_glanz,
    "kante": lum_kante,
    "glut": lum_glut,
    "rillen": lum_rillen,
    "welle": lum_welle,
    "segmente20": shaped(lum_segment, segments(20, 4.0)),
    "segmente10": shaped(lum_segment, segments(10, 9.0)),
    "segmente5": shaped(lum_segment, segments(5, 16.0)),
    "klinge": shaped(lum_blade, blade()),
    "klinge_segmente": shaped(lum_blade, blade(((124.0, 129.0), (253.0, 258.0)))),
    "klinge_raster": shaped(lum_blade_grid, blade()),
    "chevron": shaped(lum_linear, chevrons),
    "waben": lum_waben,
    "led": shaped(lum_linear, leds),
    "gebuerstet": lum_glatt,
    "glutadern": lum_glutadern,
    "doppelstrich": shaped(lum_lines, two_lines),
    "stahl": lum_stahl,
    "schmiede": lum_schmiede,
    "niete": lum_niete,
    "kerbe": lum_kerbe,
    "pfeil": shaped(lum_blade, arrow),
}
# Texel-size grain on top of the rendered bar: name -> (amount, streak length in design units).
BRUSH = {"gebuerstet": (0.040, 22.0), "stahl": (0.007, 40.0)}
OVERLAYS = {"absorb": absorb, "heilung": heilung}


def lum_hintergrund(x, y):
    """Plain inset: darker at the top."""
    return 0.29 + 0.13 * smooth(-0.1, 1.0, y / DH)


# ---------------------------------------------------------------- glow, spark, frames (TGA)

def glow(scale, power, reach):
    """256 x 64, hollow over the bar (x 20..236, y 17..47); fades to nothing at the border."""
    def fn(x, y):
        dx = np.maximum(np.maximum(20.0 - x, x - 236.0), 0)
        dy = np.maximum(np.maximum(17.0 - y, y - 47.0), 0)
        d = np.hypot(dx, dy)
        a = np.exp(-(d / scale) ** power) * (1 - smooth(reach, 17.0, d))
        return 1.0, np.where(d > 0, a, 0.0)
    return fn


GLOWS = {
    "ziel_glow": glow(8.0, 1.5, 12.0),
    "bedrohung_glow": glow(4.96, 0.9, 12.0),
    "schatten_glow": glow(7.5, 2.0, 9.0),
}


def funke(x, y):
    """16 x 32 spark: an upright line that thins out at both ends."""
    env = smooth(-2.0, 7.5, y) * (1 - smooth(24.5, 34.0, y))
    return 1.0, np.clip(1.12 * np.exp(-((x - 8.0) / 1.15) ** 2), 0, 1) * env


def frame(tile, corner):
    """Backdrop edge file, 8 tiles in a row: left, right, top, bottom, then the corners top left,
    top right, bottom left, bottom right. corner(u, v) gives the alpha of a corner tile with the
    outer corner at (0, 0). The client turns the top and bottom tiles by 90 degrees: the outside
    of the top tile is its left side, the outside of the bottom tile its right side."""
    def fn(x, y):
        t = np.floor(x / tile)
        u, v = x - t * tile, y
        a = np.ones_like(x)
        for index, (fu, fv) in enumerate(((0, 0), (1, 0), (0, 1), (1, 1))):
            cu = tile - u if fu else u
            cv = tile - v if fv else v
            a = np.where(t == 4 + index, corner(cu, cv), a)
        return 1.0, a
    return fn


def corner_cut(tile):
    """Solid edge, corner cut at 45 degrees over half the tile."""
    return lambda u, v: (u + v >= tile / 2 - 0.1).astype(float)


def frame_round(tile, line):
    """Line along the outside of the tile, corners as quarter rings around the inner corner."""
    def fn(x, y):
        t = np.floor(x / tile)
        u = x - t * tile
        outer_left = (t == 0) | (t == 2)
        a = np.where(outer_left, u < line, u >= tile - line).astype(float)
        for index, (fu, fv) in enumerate(((0, 0), (1, 0), (0, 1), (1, 1))):
            r = np.hypot(u - (0 if fu else tile), y - (0 if fv else tile))
            a = np.where(t == 4 + index, (r <= tile) & (r > tile - line), a)
        return 1.0, a
    return fn


# ---------------------------------------------------------------- main

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", type=pathlib.Path, default=ROOT)
    out = ap.parse_args().out
    out.mkdir(parents=True, exist_ok=True)
    count = 0
    for old in out.rglob("*"):
        if old.suffix in (".tga", ".png"):
            old.unlink()

    for dpi, (w, h) in TIERS.items():
        tier = out / ("DPI%d" % dpi)
        tier.mkdir(exist_ok=True)
        set_tier(w, h)
        for name, fn in BARS.items():
            lum, alpha = render(fn, w, h, DW, DH)
            if name in BRUSH:
                lum = brushed(name, lum, *BRUSH[name])
            write(tier, name, BAR_EXT, lum, alpha)
            write(tier, name + "_hg", BAR_EXT, background(lum), alpha)
            count += 2
        for name, fn in OVERLAYS.items():
            write(tier, name, BAR_EXT, *render(fn, w, h, DW, DH))
        write(tier, "hintergrund", BAR_EXT, *render(lum_hintergrund, w, h, DW, DH))
        count += len(OVERLAYS) + 1

    # Design grids of the extras; each tier renders them in its own size.
    extras = dict(GLOWS)
    extras["funke"] = funke
    extras["rahmen"] = frame(16, corner_cut(16))
    extras["rahmen_rund"] = frame_round(32, 12)
    grid = {"funke": (16, 32), "rahmen": (128, 16), "rahmen_rund": (256, 32)}
    for name, fn in extras.items():
        gw, gh = grid.get(name, (256, 64))
        for dpi, (w, h) in EXTRA_SIZES[name].items():
            if dpi in TIERS:
                write(out / ("DPI%d" % dpi), name, BAR_EXT, *render(fn, w, h, gw, gh))
                count += 1
    print("%d textures in %s" % (count, out))


if __name__ == "__main__":
    main()
