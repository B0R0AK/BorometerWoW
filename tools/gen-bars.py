#!/usr/bin/env python3
"""Renders BoroUI's own status bar textures, the groove of an empty bar and the plate grain as
32-bit TGA.

Bars: 256 x 32, white and grey only (the colour comes from SetStatusBarColor), opaque. Every
row pattern wraps at the right edge, so a bar may tile or stretch without a seam. Smooth ramps
get half a level of noise before rounding (no banding when the client stretches them).
Each bar has a quiet copy 8 rows high ("-low") for thin bars: the game keeps no smaller steps of
a TGA, 32 rows squeezed into 6 pixels would show stray lines.
Groove: the shade inside an empty bar, black with alpha.
Grain: 128 x 128, tiles both ways; light and dark specks in the alpha channel, weighted so a
dark plate keeps its mean brightness."""
import pathlib
import struct

import numpy as np

W, H, LOW = 256, 32, 8
GRAIN = 128
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"
rng = np.random.default_rng(1201)        # a fixed seed: the same files on every run

V = ((np.arange(H) + 0.5) / H)[:, None] * np.ones((1, W))  # 0 top .. 1 bottom
X = np.arange(W)[None, :] * np.ones((H, 1))
Y = np.arange(H)[:, None] * np.ones((1, W))


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def blur_wrap(a, sigma, axis):
    """Gaussian blur along one axis with wrap-around."""
    n = a.shape[axis]
    f = np.fft.fftfreq(n)
    k = np.exp(-2 * (np.pi * f * sigma) ** 2)
    shape = [1, 1]
    shape[axis] = n
    return np.real(np.fft.ifft(np.fft.fft(a, axis=axis) * k.reshape(shape), axis=axis))


def unit(a):
    """Zero mean, unit deviation."""
    a = a - a.mean()
    return a / max(a.std(), 1e-9)


def tga(name, lum, alpha=None):
    h, w = lum.shape
    # Half a level of noise: a ramp stretched by the client shows no steps.
    lum8 = np.clip(lum * 255 + rng.uniform(-0.5, 0.5, lum.shape), 0, 255).round().astype(np.uint8)
    bgra = np.zeros((h, w, 4), np.uint8)
    bgra[..., :3] = lum8[..., None]
    bgra[..., 3] = 255 if alpha is None else np.clip(alpha * 255, 0, 255).round().astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, w, h, 32, 8 | 0x20)
    (root / name).write_bytes(header + bgra.tobytes())


def edges(lum, top=0.12, foot=0.24):
    """The lit upper edge (one row, half of it in the next) and the dark lower edge."""
    row = np.arange(H)[:, None]
    up = np.where(row == 0, 1.0, np.where(row == 1, 0.45, 0.0))
    down = np.where(row == H - 1, 1.0, np.where(row == H - 2, 0.5, np.where(row == H - 3, 0.15, 0.0)))
    return lum + top * up - foot * down


def shine(at, width):
    """A soft light band along the bar."""
    return np.exp(-((V - at) / width) ** 2)


def verlauf():
    """Soft vertical ramp, lighter at the top."""
    return edges(0.95 - 0.25 * smooth(0.0, 1.0, V), 0.05, 0.12)


def glut():
    """Ember: fine grain, a warm belly, a darker foot."""
    speck = unit(blur_wrap(blur_wrap(rng.normal(size=(H, W)), 0.9, 1), 0.45, 0))
    coarse = unit(blur_wrap(blur_wrap(rng.normal(size=(H, W)), 9, 1), 2.5, 0))
    body = 0.80 + 0.10 * shine(0.30, 0.26) - 0.18 * smooth(0.40, 1.0, V)
    return edges(body * (1 + 0.026 * speck + 0.008 * coarse), 0.12, 0.14)


def glas():
    """Glass: a clear gloss that ends at an edge above the middle, light gathering at the foot."""
    gloss = 0.99 - 0.13 * smooth(0.02, 0.44, V)
    body = 0.70 + 0.14 * smooth(0.55, 0.95, V)
    step = smooth(0.42, 0.485, V)
    return edges(gloss * (1 - step) + body * step, 0.05, 0.10)


def stahl():
    """Polished steel: smooth, two soft light bands, only a trace of long lines."""
    base = 0.80 + 0.16 * shine(0.24, 0.16) + 0.05 * shine(0.70, 0.12) - 0.16 * smooth(0.40, 1.0, V)
    long = unit(blur_wrap(blur_wrap(rng.normal(size=(H, W)), 50, 1), 0.9, 0))
    return edges(base * (1 + 0.012 * long), 0.10, 0.18)


def gebuerstet():
    """Brushed metal: fine lines along the length that begin and end, a light band in the upper
    third, a lit upper and a dark lower edge."""
    base = 0.84 + 0.09 * shine(0.24, 0.13) - 0.17 * smooth(0.30, 1.0, V)
    rows = unit(rng.normal(size=(H, 1))) * np.ones((1, W))
    long = unit(blur_wrap(rng.normal(size=(H, W)), 26, 1))
    short = unit(blur_wrap(rng.normal(size=(H, W)), 7, 1))
    lines = np.clip(0.55 * rows + 0.75 * long + 0.40 * short, -2.2, 2.2)
    return edges(base * (1 + 0.036 * lines), 0.12, 0.26)


def streifen():
    """Quiet diagonal stripes over the ramp; twelve to the picture, so they wrap."""
    base = 0.93 - 0.22 * smooth(0.0, 1.0, V)
    wave = np.sin(2 * np.pi * 12 * (X + Y) / W)
    stripe = smooth(-0.35, 0.35, wave)             # both flanks soft over two or three texels
    return edges(base * (1 - 0.085 * stripe), 0.07, 0.14)


def groove():
    """Shade inside an empty bar: deep under the upper edge, calm below, a hint at the foot."""
    v = ((np.arange(H) + 0.5) / H)[:, None] * np.ones((1, 8))
    return 0.72 * np.exp(-v / 0.16) + 0.12 + 0.16 * smooth(0.86, 1.0, v)


def low(lum):
    """The copy for thin bars: rows averaged, its lines calmed, upper and lower edge kept."""
    k = H // LOW
    a = lum.reshape(LOW, k, W).mean(axis=1)
    mean = a.mean(axis=1, keepdims=True)
    a = mean + (a - mean) * 0.6
    a[0] += 0.04
    a[-1] -= 0.06
    return a


def grain(rng):
    """Plate grain: brushed streaks and fine specks; white lifts, black lowers."""
    n = GRAIN
    streak = unit(blur_wrap(rng.normal(size=(n, n)), 5, 1))
    speck = unit(rng.normal(size=(n, n)))
    f = np.clip(0.6 * streak + 0.8 * speck, -2.5, 2.5) / 2.5
    lum = (f > 0).astype(float)
    # A dark plate gains little from black: its share is larger so the mean stays put.
    alpha = np.where(f > 0, 0.026 * f, 0.17 * -f)
    return lum, alpha


BARS = {"gebuerstet": gebuerstet, "verlauf": verlauf, "glut": glut, "glas": glas, "stahl": stahl,
        "streifen": streifen}


def main():
    for name, fn in BARS.items():
        lum = np.clip(fn(), 0, 1)
        tga("bar-%s.tga" % name, lum)
        tga("bar-%s-low.tga" % name, np.clip(low(lum), 0, 1))
    shade = groove()
    tga("uf-groove.tga", np.zeros_like(shade), shade)
    lum, alpha = grain(np.random.default_rng(1201))
    bgra = np.zeros((GRAIN, GRAIN, 4), np.uint8)
    bgra[..., :3] = (lum * 255).astype(np.uint8)[..., None]
    bgra[..., 3] = np.clip(alpha * 255, 0, 255).round().astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, GRAIN, GRAIN, 32, 8 | 0x20)
    (root / "plate-grain.tga").write_bytes(header + bgra.tobytes())


if __name__ == "__main__":
    main()
