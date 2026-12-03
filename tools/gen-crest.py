#!/usr/bin/env python3
"""Renders the halo around the portrait ring of the unit frames as 32-bit TGA, 256 x 256
(white, alpha only): the rest glow of the player and the glow of a boss. The ring's outer edge
lies at a fifth of the texture."""
import pathlib
import struct

import numpy as np

SIZE = 256
RING = 0.2
root = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"


def main():
    yy, xx = np.mgrid[0:SIZE, 0:SIZE]
    rad = np.hypot((xx + 0.5) / SIZE - 0.5, (yy + 0.5) / SIZE - 0.5)
    d = rad - RING
    a = np.where(d < 0, np.exp(-(d / 0.010) ** 2), 0.55 * np.exp(-d / 0.05) + 0.45 * np.exp(-(d / 0.012) ** 2))
    a = np.clip(a * np.clip((0.5 - rad) / 0.08, 0, 1), 0, 1)
    bgra = np.full((SIZE, SIZE, 4), 255, np.uint8)
    bgra[..., 3] = (a * 255).astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 8 | 0x20)
    (root / "uf-rest.tga").write_bytes(header + bgra.tobytes())


if __name__ == "__main__":
    main()
