#!/usr/bin/env python3
"""Renders the combo point segments at the target's portrait ring (design "Rund") as 32-bit TGA,
white with alpha only: a dark backing arc, all five pieces at once (the unlit state) and each piece
alone (lit). Three sizes (256, 128, 64): a picture drawn far smaller than it is looks jagged.
Two sets: the arc on the upper left (portrait on the left of its bars) and, as "-r", mirrored to the
upper right (portrait on the right, the usual target frame).

    python3 tools/gen-combo.py [output directory, default BoroUI/Media]

Angles in degrees, clockwise from east as on screen. The arc runs from a little below west up to a
little past north, so the level disc at the lower corner stays free and the star of a rare enemy
(at 45 degrees on the ring itself) is only touched. Radii as parts of the half
texture; BoroUI/Modules/OwnFrames/ClassPower.lua places the arc by RADIUS.
"""
import pathlib
import struct
import sys

import numpy as np

out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"
if len(sys.argv) > 1:
    out = pathlib.Path(sys.argv[1])

START, STEP, GAP, PIECES = 165.0, 24.0, 4.0, 5
RADIUS, THICK, BACK = 0.80, 0.07, 0.13


def write_tga(name, alpha, size):
    write_one(name, alpha, size)
    write_one(name.replace("uf-combo-", "uf-combo-r-"), np.fliplr(alpha), size)


def write_one(name, alpha, size):
    rgba = np.zeros((size, size, 4), np.uint8)
    rgba[..., :3] = 255
    rgba[..., 3] = (np.clip(alpha, 0, 1) * 255).astype(np.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8 | 0x20)  # top-left origin
    (out / name).write_bytes(header + rgba[..., [2, 1, 0, 3]].tobytes())


def piece(size, a0, a1, thick):
    """Coverage of the arc band between two angles, anti-aliased from the distance in texels."""
    half = size / 2
    y, x = np.mgrid[0:size, 0:size] + 0.5
    dx, dy = x - half, y - half
    r = np.hypot(dx, dy)
    ang = np.degrees(np.arctan2(dy, dx)) % 360
    radial = np.abs(r - RADIUS * half) - thick * half / 2
    mid, span = (a0 + a1) / 2, (a1 - a0) / 2
    off = np.abs((ang - mid + 180) % 360 - 180) - span
    along = np.radians(off) * r
    return np.clip(0.5 - np.maximum(radial, along), 0, 1)


for size, tag in ((256, ""), (128, "-128"), (64, "-64")):
    write_tga("uf-combo-back%s.tga" % tag, piece(size, START - 3, START + STEP * PIECES + 3, BACK), size)
    every = np.zeros((size, size))
    for i in range(PIECES):
        one = piece(size, START + STEP * i + GAP / 2, START + STEP * (i + 1) - GAP / 2, THICK)
        every = np.maximum(every, one)
        write_tga("uf-combo-%d%s.tga" % (i + 1, tag), one, size)
    write_tga("uf-combo-all%s.tga" % tag, every, size)
