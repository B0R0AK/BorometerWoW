#!/usr/bin/env python3
"""Renders BoroUI's own status bar textures and the plate grain as 32-bit TGA.

Bars: 256 x 32, white and grey only (the colour comes from SetStatusBarColor), opaque. Every
row pattern wraps at the right edge, so a bar may tile or stretch without a seam. Smooth ramps
get half a level of noise before rounding (no banding when the client stretches them).
Grain: 128 x 128, tiles both ways; light and dark specks in the alpha channel, weighted so a
dark plate keeps its mean brightness."""
import pathlib
import struct

import numpy as np

W, H = 256, 32
GRAIN = 128
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"
rng = np.random.default_rng(1201)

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


def verlauf():
    """Soft vertical ramp, lighter at the top."""
    return 1.0 - 0.27 * smooth(0.0, 1.0, V) ** 0.9


def glut():
    """Ramp with a fine light edge at the top and a darker foot."""
    body = 0.90 - 0.17 * smooth(0.10, 0.95, V)
    edge = 1 - smooth(0.055, 0.125, V)               # the light edge: two texel rows, then a short fall
    foot = smooth(0.78, 1.0, V) ** 1.5
    return body + (1.0 - body) * edge - 0.20 * foot


def glas():
    """Gloss in the upper half, a soft step at the middle."""
    upper = 1.0 - 0.07 * smooth(0.0, 0.45, V)
    lower = 0.82 + 0.05 * smooth(0.45, 1.0, V)
    step = smooth(0.36, 0.56, V)
    return upper * (1 - step) + lower * step


def stahl():
    """Finely brushed: a soft light band in the upper third, lines along the length."""
    base = 0.84 + 0.15 * np.exp(-((V - 0.27) / 0.24) ** 2) - 0.13 * smooth(0.45, 1.0, V)
    rows = unit(rng.normal(size=(H, 1))) * np.ones((1, W))   # lines that run the whole length
    long = unit(blur_wrap(rng.normal(size=(H, W)), 60, 1))
    return base * (1 + 0.028 * rows + 0.018 * long)


def streifen():
    """Quiet diagonal stripes over the ramp; 16 texels per period, so they wrap."""
    base = 0.98 - 0.22 * smooth(0.0, 1.0, V)
    phase = ((X + Y) % 16) / 16
    stripe = smooth(0.0, 0.12, phase) - smooth(0.5, 0.62, phase)  # soft-edged band
    return base * (1 - 0.06 * stripe)


def grain():
    """Plate grain: brushed streaks and fine specks; white lifts, black lowers."""
    n = GRAIN
    streak = unit(blur_wrap(rng.normal(size=(n, n)), 5, 1))
    speck = unit(rng.normal(size=(n, n)))
    f = np.clip(0.6 * streak + 0.8 * speck, -2.5, 2.5) / 2.5
    lum = (f > 0).astype(float)
    # A dark plate gains little from black: its share is larger so the mean stays put.
    alpha = np.where(f > 0, 0.026 * f, 0.17 * -f)
    return lum, alpha


BARS = {"verlauf": verlauf, "glut": glut, "glas": glas, "stahl": stahl, "streifen": streifen}


def main():
    for name, fn in BARS.items():
        tga("bar-%s.tga" % name, np.clip(fn(), 0, 1))
    lum, alpha = grain()
    bgra = np.zeros((GRAIN, GRAIN, 4), np.uint8)
    bgra[..., :3] = (lum * 255).astype(np.uint8)[..., None]
    bgra[..., 3] = np.clip(alpha * 255, 0, 255).round().astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, GRAIN, GRAIN, 32, 8 | 0x20)
    (root / "plate-grain.tga").write_bytes(header + bgra.tobytes())


if __name__ == "__main__":
    main()
