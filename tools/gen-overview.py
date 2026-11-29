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
    ("Muster", [("Chevron", "chevron", (224, 166, 74)), ("Waben", "waben", (111, 168, 216)),
                ("LED", "led", (140, 193, 105)), ("Gebürstet", "gebuerstet", (179, 161, 137)),
                ("Glutadern", "glutadern", (224, 100, 40)), ("Doppelstrich", "doppelstrich", (244, 236, 225))]),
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
rows = sum(len(items) for _, items in GROUPS) + 1 + 7
img = Image.new("RGB", (LABEL + 3 * BW + 4 * PAD, 60 + (len(GROUPS) + 2) * 50 + rows * (BH + PAD)), PITCH)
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
y += BH + PAD + 10

# Extras: shown in use on a health bar.
d.text((16, y), "Extras", font=FB, fill=LITE)
y += 40
HEALTH = (140, 193, 105)


def blank():
    return np.zeros((BH, BW, 4))


def over(base, layer, color, x0=0, x1=BW, add=False):
    """Draws a tinted RGBA layer over base (both in 0..1 floats) between x0 and x1."""
    out_ = base.copy()
    rgb = layer[..., :3] * np.array(color) / 255
    a = layer[..., 3:]
    seg = slice(x0, x1)
    if add:
        out_[:, seg, :3] = np.clip(out_[:, seg, :3] + rgb[:, seg] * a[:, seg], 0, 1)
    else:
        out_[:, seg, :3] = out_[:, seg, :3] * (1 - a[:, seg]) + rgb[:, seg] * a[:, seg]
    out_[:, seg, 3:] = np.maximum(out_[:, seg, 3:], a[:, seg])
    return out_


def health(fill=0.6):
    fg, bg = load("glatt"), load("glatt_hg")
    base = np.zeros((BH, BW, 4))
    base = over(base, bg, BG_TINT.tolist())
    return over(base, fg, HEALTH, 0, int(BW * fill)), int(BW * fill)


def show(arr):
    rgb, a = arr[..., :3] * 255, arr[..., 3:]
    return Image.fromarray((np.array(PITCH) * (1 - a) + rgb * a).clip(0, 255).astype(np.uint8))


def load_any(name, size):
    b = (tex / f"{name}.tga").read_bytes()
    w, h = struct.unpack("<HH", b[12:16])
    img_ = Image.frombytes("RGBA", (w, h), b[18:], "raw", "BGRA").resize(size, Image.LANCZOS)
    return np.asarray(img_).astype(float) / 255


extras = []
# Absorb: stripes over the part covered by a shield.
bar, cut = health(0.55)
extras.append(("Absorb", "absorb", show(over(bar, load("absorb"), (255, 255, 255), cut, cut + 110))))
# Heilung: incoming heal after the fill.
bar, cut = health(0.55)
extras.append(("Heilung", "heilung", show(over(bar, load("heilung"), HEALTH, cut, cut + 90))))
# Funke: at the fill edge of a cast bar, additive.
bar, cut = health(0.62)
spark = np.zeros((BH, BW, 4))
sp = load_any("funke", (24, BH))
spark[:, cut - 12:cut + 12] = sp
extras.append(("Funke", "funke", show(over(bar, spark, (239, 192, 120), add=True))))
# Rahmen: 8-tile edge file assembled around the bar (edge size 4 px).
E = 5
tiles = load_any("rahmen", (8 * E, E))
t = [tiles[:, i * E:(i + 1) * E] for i in range(8)]
bar, cut = health(0.6)
frame = np.zeros((BH, BW, 4))
frame[E:-E, :E], frame[E:-E, -E:] = t[0][:1].repeat(BH - 2 * E, 0), t[1][:1].repeat(BH - 2 * E, 0)
frame[:E, E:-E], frame[-E:, E:-E] = t[2][:, :1].repeat(BW - 2 * E, 1), t[3][:, :1].repeat(BW - 2 * E, 1)
frame[:E, :E], frame[:E, -E:], frame[-E:, :E], frame[-E:, -E:] = t[4], t[5], t[6], t[7]
extras.append(("Rahmen", "rahmen", show(over(bar, frame, (224, 166, 74)))))
# Glühen: around a smaller bar, so the glow has room.
for label, name, color in (("Ziel-Glühen", "ziel_glow", (239, 192, 120)), ("Bedrohung", "bedrohung_glow", (224, 100, 79))):
    glow = load_any(name, (BW, BH))
    inner = np.zeros((BH, BW, 4))
    small, _ = health(0.7)
    sm = Image.fromarray((small * 255).astype(np.uint8)).resize((BW - 80, BH - 34), Image.LANCZOS)
    inner[17:BH - 17, 40:BW - 40] = np.asarray(sm).astype(float) / 255
    extras.append((label, name, show(over(over(np.zeros((BH, BW, 4)), glow, color, add=True), inner, (255, 255, 255)))))

for label, name, im in extras:
    d.text((30, y + 20), label, font=F, fill=GOLD)
    raw = load_any(name, (BW, BH) if name != "funke" else (BH // 2, BH))
    img.paste(compose(raw), (LABEL, y))
    img.paste(im, (LABEL + 2 * (BW + PAD), y))
    y += BH + PAD
img = img.crop((0, 0, img.width, y))
img.save(root / "docs" / "media-uebersicht.png")
print("wrote docs/media-uebersicht.png", img.size)
