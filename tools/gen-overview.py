#!/usr/bin/env python3
"""Renders docs/media-uebersicht.png: every Borometer_Media texture, raw and tinted with its background."""
import pathlib
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFont

root = pathlib.Path(__file__).resolve().parent.parent
tex = root / "Borometer_Media" / "Textures"
BW, BH, LABEL, PAD = 512, 64, 260, 18
INK, GOLD, LITE, DIM, PITCH = (224, 166, 74), (224, 166, 74), (239, 192, 120), (179, 161, 137), (6, 4, 2)
BG_TINT = np.array((60, 45, 25)) * 2.2

GROUPS = [
    ("Leisten", [("Glatt", "glatt", (140, 193, 105)), ("Glanz", "glanz", (140, 193, 105)),
                 ("Kante", "kante", (200, 121, 30)), ("Glut", "glut", (200, 121, 30)),
                 ("Rillen", "rillen", (224, 100, 79)), ("Welle (Mana)", "welle", (0, 112, 222))]),
    ("Segmente", [("Segmente 20", "segmente20", (244, 236, 225)), ("Segmente 10", "segmente10", (140, 193, 105)),
                  ("Segmente 5", "segmente5", (224, 166, 74))]),
    ("Klinge", [("Klinge", "klinge", (224, 100, 79)), ("Klinge Segmente", "klinge_segmente", (111, 168, 216)),
                ("Klinge Raster", "klinge_raster", (140, 193, 105))]),
]


def load(name):
    b = (tex / f"{name}.tga").read_bytes()
    w, h = struct.unpack("<HH", b[12:16])
    img = Image.frombytes("RGBA", (w, h), b[18:], "raw", "BGRA").resize((BW, BH), Image.LANCZOS)
    return np.asarray(img).astype(float) / 255


def font(size, bold=False):
    name = "DejaVuSans-Bold.ttf" if bold else "DejaVuSans.ttf"
    try:
        return ImageFont.truetype(f"/usr/share/fonts/truetype/dejavu/{name}", size)
    except OSError:
        return ImageFont.load_default()


def compose(fg, bg=None, color=None, fill=0.7):
    """Raw texture (color None) or tinted fill with the background behind the empty part."""
    rgb, a = fg[..., :3] * 255, fg[..., 3:]
    if color is not None:
        cut = int(BW * fill)
        rgb = fg[..., :3] * np.array(color)
        rgb[:, cut:] = bg[:, cut:, :3] * BG_TINT
        a = a.copy()
        a[:, cut:] = bg[:, cut:, 3:]
    return Image.fromarray((np.array(PITCH) * (1 - a) + rgb * a).clip(0, 255).astype(np.uint8))


F, FB = font(20), font(24, True)
rows = sum(len(items) for _, items in GROUPS) + 1
img = Image.new("RGB", (LABEL + 3 * BW + 4 * PAD, 60 + (len(GROUPS) + 1) * 50 + rows * (BH + PAD)), PITCH)
d = ImageDraw.Draw(img)
for i, head in enumerate(("Textur", "Hintergrund", "eingefärbt, 70 % gefüllt")):
    d.text((LABEL + i * (BW + PAD), 10), head, font=F, fill=DIM)
y = 45
for group, items in GROUPS:
    d.text((16, y), group, font=FB, fill=LITE)
    y += 40
    for label, name, color in items:
        fg, bg = load(name), load(name + "_hg")
        d.text((30, y + 20), label, font=F, fill=GOLD)
        img.paste(compose(fg), (LABEL, y))
        img.paste(compose(bg), (LABEL + BW + PAD, y))
        img.paste(compose(fg, bg, color), (LABEL + 2 * (BW + PAD), y))
        y += BH + PAD
    y += 10
d.text((16, y), "Allgemein", font=FB, fill=LITE)
y += 40
d.text((30, y + 20), "Hintergrund", font=F, fill=GOLD)
img.paste(compose(load("hintergrund")), (LABEL + BW + PAD, y))
img = img.crop((0, 0, img.width, y + BH + PAD))
img.save(root / "docs" / "media-uebersicht.png")
print("wrote docs/media-uebersicht.png", img.size)
