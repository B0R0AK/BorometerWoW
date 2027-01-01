#!/usr/bin/env python3
"""Draws the sketches of docs/HANDBUCH.md into docs/handbuch/bilder/.

Usage: python3 tools/gen-handbuch.py
The sketches show the shapes of the addon, not exact pixels. Names are made up.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "BoroUI/Media/Fonts"
OUT = ROOT / "docs/handbuch/bilder"
S = 2  # drawn twice as large, then scaled down for smooth edges


def rgb(h):
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# Colours of BoroUI/Media/Theme.lua.
PITCH, COMB, COMB2, RAISE, RIDGE = map(rgb, ("0c0804", "17100a", "20170c", "2c1f0f", "3d2c16"))
TEXT, SOFT, DIM = map(rgb, ("f4ece1", "d9cdbb", "b3a189"))
GOLD, LITE, AMBER, DEEP = map(rgb, ("e0a64a", "efc078", "c8791e", "8a5314"))
HAIR = (58, 56, 54)
# Class and state colours as the game would give them.
GREEN, BLUE, RED, VIOLET = (86, 160, 76), (69, 128, 235), (178, 58, 48), (148, 100, 190)
TEAL, BROWN, PINK = (44, 150, 150), (170, 130, 86), (200, 120, 160)
WORLD = (38, 46, 40)  # the game world behind the interface

FILES = {"anton": "Anton.ttf", "caps": "BoroCaps.ttf", "body": "BoroSans-Regular.ttf",
         "bold": "BoroSans-SemiBold.ttf"}
cache = {}


def font(name, size):
    key = (name, size)
    if key not in cache:
        cache[key] = ImageFont.truetype(str(FONTS / FILES[name]), int(round(size * S)))
    return cache[key]


class Sheet:
    def __init__(self, w, h, bg=PITCH):
        self.w, self.h = w, h
        self.img = Image.new("RGB", (w * S, h * S), bg)
        self.d = ImageDraw.Draw(self.img)

    def rect(self, x, y, w, h, fill=None, outline=None, r=0, width=1):
        box = [x * S, y * S, (x + w) * S, (y + h) * S]
        self.d.rounded_rectangle(box, r * S, fill=fill, outline=outline, width=int(width * S))

    def poly(self, pts, fill=None, outline=None, width=1):
        p = [(x * S, y * S) for x, y in pts]
        if fill:
            self.d.polygon(p, fill=fill)
        if outline:
            self.d.line(p + p[:1], fill=outline, width=int(width * S))

    def line(self, pts, fill, width=1):
        self.d.line([(x * S, y * S) for x, y in pts], fill=fill, width=max(1, int(width * S)))

    def circle(self, cx, cy, r, fill=None, outline=None, width=1):
        self.d.ellipse([(cx - r) * S, (cy - r) * S, (cx + r) * S, (cy + r) * S], fill=fill,
                       outline=outline, width=int(width * S))

    def text(self, x, y, s, f="body", size=14, fill=TEXT, anchor="lm", edge=0):
        self.d.text((x * S, y * S), s, font=font(f, size), fill=fill, anchor=anchor,
                    stroke_width=int(edge * S), stroke_fill=PITCH)

    def slant(self, x, y, w, h, fill, part=1.0, mirror=False, lean=0.36, track=None, edge=True):
        """A bar with slanted ends; `part` is how full it is. mirror: leans back and fills from the right."""
        d = h * lean

        def shape(a, b):
            if mirror:
                return [(a, y), (b - d, y), (b, y + h), (a + d, y + h)]
            return [(a + d, y), (b, y), (b - d, y + h), (a, y + h)]

        if edge:
            self.poly([(px, py) for px, py in shape(x - 3, x + w + 3)], fill=PITCH)
        self.poly(shape(x, x + w), fill=track or COMB2)
        if part > 0:
            fw = max(d + 1, w * part)
            self.poly(shape(x + w - fw, x + w) if mirror else shape(x, x + fw), fill=fill)

    def card(self, x, y, w, h, r=9):
        self.rect(x, y, w, h, fill=COMB, outline=HAIR, r=r)

    def note(self):
        self.text(self.w - 12, self.h - 11, "Skizze, kein Bild aus dem Spiel", "body", 12, DIM, "rm")

    def head(self, title):
        self.text(20, 26, title, "anton", 21, TEXT)
        self.rect(20, 42, 34, 2, fill=AMBER)

    def save(self, name):
        self.note()
        OUT.mkdir(parents=True, exist_ok=True)
        img = self.img.resize((self.w, self.h), Image.LANCZOS)
        img.quantize(colors=192, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).save(
            OUT / name, optimize=True)


# Parts used in several sketches ---------------------------------------------------------------------

def flat_frame(s, x, y, w, name, pct, color, h=30, power=BLUE):
    s.rect(x - 2, y - 2, w + 4, h + 12, fill=PITCH)
    s.rect(x, y, w, h, fill=COMB2)
    s.rect(x, y, w * pct / 100, h, fill=color)
    s.rect(x, y + h + 2, w * 0.7, 6, fill=power)
    s.text(x + 6, y + h / 2, name, "bold", min(14, h * 0.55), TEXT, edge=1)
    s.text(x + w - 6, y + h / 2, f"{pct} %", "anton", min(15, h * 0.55), TEXT, "rm", edge=1)


def poster1(s, x, y, w, name, pct, color, mirror=False, h=30, num=44, sub="KRIEGER · 24"):
    """Number beside a strong slanted bar. x, y: left top of the bar."""
    if sub:
        s.text(x + w - 4 if mirror else x + h * 0.36 + 2, y - 11, sub, "caps", max(11, h * 0.45), TEXT,
               "rm" if mirror else "lm", edge=1)
    s.slant(x, y, w, h, color, pct / 100, mirror)
    s.text(x + w / 2, y + h / 2, name.upper(), "caps", h * 0.6, TEXT, "mm", edge=1)
    ph = max(4, h * 0.2)
    s.slant(x - ph if not mirror else x + ph, y + h + 3, w - 6, ph, BLUE, 0.7, mirror)
    nx = x + w + 8 if mirror else x - 8
    s.text(nx, y + h / 2 + 2, str(pct), "anton", num, TEXT, "lm" if mirror else "rm", edge=1.5)


def poster2(s, x, y, w, name, pct, color, mirror=False, num=58, sub="KRIEGER · 24", line=10):
    """Large number, name below, then a thin slanted line. x, y: left top. Returns the line's y."""
    ax = x + w if mirror else x
    a = "rs" if mirror else "ls"
    s.text(ax, y + num * 0.9, str(pct), "anton", num, TEXT, a, edge=1.5)
    yy = y + num * 0.9 + num * 0.38
    s.text(ax, yy, name.upper(), "caps", num * 0.36, TEXT, a, edge=1)
    if sub:
        yy += num * 0.24
        s.text(ax, yy, sub, "caps", max(10, num * 0.21), SOFT, a, edge=1)
    yy += 8
    s.slant(x, yy, w, line, color, pct / 100, mirror, lean=0.6)
    s.slant(x - 4 if not mirror else x + 4, yy + line + 3, w - 8, 4, BLUE, 0.7, mirror, lean=0.8, edge=False)
    return yy


def button(s, x, y, size, color, key="", slanted=False, cd=""):
    if slanted:
        d = size * 0.15
        pts = [(x + d / 2, y), (x + size + d / 2, y), (x + size - d / 2, y + size), (x - d / 2, y + size)]
        s.poly(pts, fill=color, outline=PITCH, width=2)
    else:
        s.rect(x, y, size, size, fill=color, outline=PITCH, width=2)
    if cd:
        s.text(x + size / 2, y + size / 2, cd, "anton", size * 0.5, TEXT, "mm", edge=1)
    if key:
        s.text(x + size - 2, y + 2, key, "bold", max(8, size * 0.26), TEXT, "ra", edge=1)


ICONS = [(120, 60, 40), (60, 90, 130), (90, 120, 60), (130, 100, 40), (100, 60, 120), (50, 110, 110),
         (140, 70, 60), (80, 80, 100), (110, 110, 50), (60, 100, 70), (130, 60, 90), (90, 70, 50)]


def row_of_buttons(s, x, y, n, size, gap, keys=True, slanted=False, shift=0):
    for i in range(n):
        key = "1234567890ß´"[i] if keys else ""
        button(s, x + i * (size + gap), y, size, ICONS[(i + shift) % len(ICONS)], key, slanted)


def square_map(s, x, y, size, zone="Nebeltal", head=True):
    top = y
    if head:
        s.rect(x, y, size, 24, fill=COMB, outline=HAIR)
        s.circle(x + 13, y + 12, 5, outline=SOFT, width=1.5)
        s.text(x + size / 2 - 10, y + 12, zone, "anton", 13, TEXT, "mm")
        s.text(x + size - 6, y + 12, "20:15", "body", 11, SOFT, "rm")
        top += 24
    s.rect(x, top, size, size, fill=(52, 70, 50), outline=HAIR, width=2)
    s.line([(x, top + size * 0.7), (x + size * 0.4, top + size * 0.5), (x + size, top + size * 0.62)],
           (96, 84, 60), 7)
    s.circle(x + size * 0.72, top + size * 0.3, size * 0.09, fill=(56, 86, 110))
    cx, cy = x + size / 2, top + size / 2
    s.poly([(cx, cy - 8), (cx + 6, cy + 7), (cx, cy + 3), (cx - 6, cy + 7)], fill=TEXT)


def quest_list(s, x, y, w, poster=False, size=13):
    anchor, ax = ("rm", x + w) if poster else ("lm", x)
    s.text(ax, y, "QUESTS" if poster else "Quests", "anton", size + 3, TEXT, anchor, edge=1)
    y += size + 12
    for title, goals in (("Der alte Turm", ["Wächter besiegt 2/5"]), ("Kräuter für Mira", ["Silberblatt 3/8"])):
        s.text(ax, y, title, "bold", size, TEXT, anchor, edge=1)
        y += size + 4
        for g in goals:
            s.text(ax - 8 if poster else ax + 8, y, g, "body", size - 1, SOFT, anchor, edge=1)
            y += size + 8


def meter(s, x, y, w, poster=False, row=22, gold=False, line=False):
    names = [("Borok", 100, "12.4k", BROWN), ("Mira", 78, "9.7k", VIOLET), ("Du", 61, "7.5k", GREEN),
             ("Finn", 40, "4.9k", TEAL)]
    s.text(x + 2, y + 8, "SCHADEN" if poster else "Schaden", "anton", 14, TEXT)
    y += 22
    for name, part, value, color in names:
        own = name == "Du"
        if line:
            bar = max(4, row * 0.17)
            s.slant(x, y + row - bar - 3, w, bar, GOLD if own and gold else color, part / 100, lean=0.36, edge=False)
            mid = y + (row - bar - 3) / 2
            s.text(x + 4, mid, name.upper(), "caps", row * 0.5, TEXT, "lm", edge=1)
            s.text(x + w - 4, mid, value, "anton", row * 0.58, GOLD, "rm", edge=1)
            if row > 30:
                s.text(x + w - 70, mid + 3, f"{part * 2.7:.0f}", "body", row * 0.3, DIM, "rm", edge=1)
        elif poster:
            bw = w - 54
            s.slant(x, y, bw, row - 2, GOLD if own and gold else color, part / 100, lean=0.36, edge=False)
            s.text(x + 12, y + row / 2 - 1, name.upper(), "caps", row * 0.6, PITCH if own and gold else TEXT,
                   "lm", edge=0 if own and gold else 1)
            s.text(x + w, y + row / 2 - 1, value, "anton", row * 0.68, GOLD, "rm", edge=1)
        else:
            mix = tuple(int(c * 0.62 + b * 0.38) for c, b in zip(color, COMB))
            s.rect(x, y, w, row - 2, fill=PITCH)
            s.rect(x, y, w * part / 100, row - 2, fill=mix)
            s.rect(x, y, 3, row - 2, fill=color)
            if own:
                s.rect(x, y, w, row - 2, outline=GOLD)
            s.text(x + 10, y + row / 2 - 1, name, "bold", 12.5, TEXT, edge=1)
            s.text(x + w - 6, y + row / 2 - 1, value, "anton", 13.5, GOLD, "rm", edge=1)
        y += row


def marker(s, x, y, n):
    s.circle(x, y, 13, fill=COMB, outline=GOLD, width=2)
    s.text(x, y - 0.5, str(n), "anton", 14, LITE, "mm")


# The sketches --------------------------------------------------------------------------------------

def overview():
    s = Sheet(1400, 940, PITCH)
    s.rect(0, 0, 1400, 700, fill=WORLD)
    # group, meter, chat on the left
    for i, (n, p, c) in enumerate((("Du", 92, GREEN), ("Mira", 61, VIOLET), ("Borok", 100, BROWN),
                                   ("Finn", 34, TEAL))):
        flat_frame(s, 30, 150 + i * 46, 170, n, p, c, 30)
    meter(s, 30, 360, 230)
    s.card(30, 530, 330, 150)
    for i, t in enumerate(("[Gruppe] Mira: bin gleich da", "[Gilde] Finn: jemand im Turm?",
                           "Du erhältst Beute: Eisenring")):
        s.text(44, 556 + i * 24, t, "body", 13, SOFT)
    # unit frames
    flat_frame(s, 410, 430, 220, "Du", 92, GREEN)
    flat_frame(s, 770, 430, 220, "Höhlenoger", 57, RED)
    flat_frame(s, 1010, 430, 110, "Borok", 80, BROWN, 22)
    for i in range(5):
        s.rect(770 + i * 28, 480, 24, 24, fill=ICONS[i], outline=VIOLET if i < 2 else PITCH, width=2)
    # cast bar, action bars
    s.rect(560, 540, 280, 20, fill=COMB2, outline=PITCH, width=2)
    s.rect(562, 542, 170, 16, fill=AMBER)
    s.text(570, 550, "Heilzauber", "bold", 12, TEXT, edge=1)
    s.text(832, 550, "1.4", "anton", 13, TEXT, "rm", edge=1)
    row_of_buttons(s, 508, 580, 12, 30, 2, keys=False, shift=3)
    row_of_buttons(s, 508, 614, 12, 30, 2)
    # xp
    s.rect(508, 658, 382, 16, fill=COMB2, outline=PITCH, r=6, width=2)
    s.rect(510, 660, 230, 12, fill=AMBER, r=5)
    s.text(699, 666, "Stufe 24  ·  62 %", "bold", 11, TEXT, "mm", edge=1)
    # buffs, minimap, tracker, tooltip, micro menu, bags, info bar
    for i in range(7):
        s.rect(970 + i * 32, 22, 28, 28, fill=ICONS[i + 2], outline=PITCH, width=2)
    square_map(s, 1205, 70, 165)
    quest_list(s, 1205, 290, 180)
    s.card(1020, 510, 160, 70)
    s.text(1032, 528, "Höhlenoger", "bold", 14, RED)
    s.text(1032, 548, "Stufe 25 · Riese", "body", 12, DIM)
    s.rect(1032, 562, 136, 6, fill=GREEN)
    for i in range(9):
        s.rect(1090 + i * 31, 655, 27, 30, fill=COMB, outline=HAIR, r=5)
        s.circle(1103.5 + i * 31, 670, 6, outline=SOFT, width=1.5)
    for i in range(4):
        s.rect(1244 + i * 34, 615, 30, 30, fill=(70, 52, 34), outline=HAIR)
    for i, (v, u) in enumerate((("128", "G"), ("14", "frei"), ("87", "%"))):
        s.card(520 + i * 92, 18, 84, 28, 5)
        s.text(530 + i * 92, 32, v, "anton", 15, GOLD)
        s.text(595 + i * 92, 32, u, "body", 11, TEXT, "rm")
    spots = [(410, 405), (770, 405), (215, 150), (545, 535), (804, 525), (490, 600), (280, 372),
             (1190, 80), (1190, 290), (1010, 512), (490, 665), (1075, 668), (375, 540), (498, 32),
             (945, 36), (1228, 628)]
    for i, (x, y) in enumerate(spots):
        marker(s, x, y, i + 1)
    legend = ["Spielerfenster", "Zielfenster", "Gruppe", "Zauberleiste", "Debuffs am Ziel",
              "Aktionsleisten", "Damage Meter", "Minimap", "Quest-Tracker", "Tooltip",
              "Erfahrungsbalken", "Mikromenü", "Chat", "Infoleiste (erst aus)", "Buffs", "Taschenleiste"]
    for i, name in enumerate(legend):
        x, y = 60 + (i % 4) * 340, 735 + (i // 4) * 42
        marker(s, x, y, i + 1)
        s.text(x + 24, y, name, "body", 17, TEXT)
    s.save("ueberblick.png")


def unit_designs():
    s = Sheet(1200, 800, WORLD)
    s.rect(0, 0, 1200, 56, fill=PITCH)
    s.head("Die fünf Designs: links du, rechts dein Ziel")

    def label(y, name, text):
        s.text(20, y, name, "anton", 19, LITE, edge=1)
        s.text(20, y + 24, text, "body", 13, TEXT, edge=1)

    label(92, "Flach", "Schlichte Balken, Texte im Balken")
    flat_frame(s, 330, 90, 260, "Du", 92, GREEN)
    flat_frame(s, 720, 90, 260, "Höhlenoger", 57, RED)

    label(188, "Mit Porträt", "Bild der Einheit neben den Balken")
    for x, px, name, pct, col in ((370, 328, "Du", 92, GREEN), (720, 982, "Höhlenoger", 57, RED)):
        s.rect(px, 182, 40, 42, fill=(96, 74, 56), outline=PITCH, width=2)
        s.circle(px + 20, 196, 8, fill=(170, 140, 110))
        s.rect(px + 8, 206, 24, 16, fill=(170, 140, 110), r=8)
        flat_frame(s, x, 184, 260 if x > 600 else 260 - 2, name, pct, col)

    label(288, "Rund", "Rundes Porträt im Metallring")
    for mirror, name, pct, col in ((False, "Du", 92, GREEN), (True, "Höhlenoger", 57, RED)):
        cx = 1000 if mirror else 340
        bx = 720 if mirror else 340
        s.rect(bx, 286, 280 - (0 if mirror else 0), 28, fill=COMB2, outline=PITCH, r=14, width=2)
        fw = 280 * pct / 100
        s.rect(bx + 280 - fw if mirror else bx, 286, fw, 28, fill=col, r=14)
        s.rect(bx + (40 if mirror else 30), 318, 200, 8, fill=BLUE, r=4)
        s.text(bx + 140, 300, f"{name}   {pct} %", "bold", 13.5, TEXT, "mm", edge=1)
        s.circle(cx, 304, 38, fill=(96, 74, 56), outline=(150, 132, 112), width=5)
        s.circle(cx, 294, 10, fill=(170, 140, 110))
        s.rect(cx - 16, 308, 32, 20, fill=(170, 140, 110), r=10)
        s.circle(cx + (-28 if mirror else 28), 332, 13, fill=COMB, outline=(150, 132, 112), width=2)
        s.text(cx + (-28 if mirror else 28), 332, "24", "anton", 12, GOLD, "mm")

    label(412, "Plakat 1", "Kräftiger schräger Balken, große Zahl daneben")
    poster1(s, 390, 420, 240, "Du", 92, GREEN, h=34, num=50)
    poster1(s, 690, 420, 240, "Höhlenoger", 57, RED, mirror=True, h=34, num=50, sub="ELITE · 25")

    label(540, "Plakat 2", "Sehr große Zahl, darunter Name und ein feiner Strich")
    poster2(s, 330, 535, 260, "Du", 92, GREEN, num=80, line=12)
    poster2(s, 720, 535, 260, "Höhlenoger", 57, RED, mirror=True, num=80, sub="ELITE · 25", line=12)
    s.text(20, 760, "Alle Namen sind erfunden. Ziel und Fokus sind bei den Plakat-Designs gespiegelt.",
           "body", 13, SOFT, edge=1)
    s.save("einheiten-designs.png")


def group():
    s = Sheet(1200, 500, WORLD)
    s.rect(0, 0, 1200, 56, fill=PITCH)
    s.head("Gruppe und Raid")
    people = (("Du", 92, GREEN), ("Mira", 61, VIOLET), ("Borok", 100, BROWN), ("Finn", 34, TEAL),
              ("Lea", 78, PINK))
    s.text(30, 82, "Liste", "anton", 17, LITE, edge=1)
    for i, (n, p, c) in enumerate(people):
        flat_frame(s, 30, 104 + i * 52, 210, n, p, c, 34)
    s.text(280, 82, "Liste in Plakat 1", "anton", 17, LITE, edge=1)
    for i, (n, p, c) in enumerate(people):
        poster1(s, 350, 108 + i * 68, 180, n, p, RED if p <= 35 else c, h=30, num=34, sub="")
    s.text(590, 82, "Kacheln", "anton", 17, LITE, edge=1)
    for i, (n, p, c) in enumerate(people):
        x = 590 + i * 76
        s.rect(x, 104, 72, 54, fill=COMB2, outline=PITCH, width=2)
        s.rect(x, 104 + 54 * (100 - p) / 100, 72, 54 * p / 100, fill=c)
        s.text(x + 36, 122, n, "bold", 12.5, TEXT, "mm", edge=1)
        s.text(x + 36, 142, f"{p} %", "anton", 13, TEXT, "mm", edge=1)
    s.text(590, 200, "Raid als Kacheln (Design „Standard“ oder „Flach“)", "anton", 17, LITE, edge=1)
    names = ["Du", "Mira", "Borok", "Finn", "Lea"]
    for i in range(20):
        x, y = 590 + (i % 5) * 76, 220 + (i // 5) * 36
        c = people[(i * 3) % 5][2]
        pct = (97 - i * 11) % 70 + 30
        s.rect(x, y, 72, 32, fill=COMB2, outline=PITCH, width=2)
        s.rect(x, y, 72 * pct / 100, 32, fill=c)
        s.text(x + 36, y + 16, names[i % 5] + str(i // 5 + 1), "bold", 11.5, TEXT, "mm", edge=1)
    s.text(590, 392, "Raid im Design „Plakat“", "anton", 17, LITE, edge=1)
    for i, (n, p, c) in enumerate(people):
        x = 590 + i * 112
        s.slant(x, 412, 100, 36, c, p / 100, lean=0.15)
        s.text(x + 50, 430, n.upper(), "caps", 15, TEXT, "mm", edge=1)
    s.save("gruppe-raid.png")


def cast_auras():
    s = Sheet(1000, 370, WORLD)
    s.rect(0, 0, 1000, 56, fill=PITCH)
    s.head("Zauberleisten, Buffs und Debuffs")
    s.text(30, 82, "Zauberleiste", "anton", 17, LITE, edge=1)
    for y, fill, part, name, sec in ((100, AMBER, 0.6, "Heilzauber", "1.4"),
                                     (140, (110, 108, 106), 0.4, "Nicht unterbrechbar", "2.0"),
                                     (180, RED, 1.0, "Unterbrochen", "")):
        s.rect(30, y, 28, 26, fill=ICONS[y % 7], outline=PITCH, width=2)
        s.rect(60, y, 340, 26, fill=COMB2, outline=PITCH, width=2)
        s.rect(62, y + 2, 336 * part, 22, fill=fill)
        s.text(70, y + 13, name, "bold", 13, TEXT, edge=1)
        s.text(392, y + 13, sec, "anton", 14, TEXT, "rm", edge=1)
    s.text(30, 240, "Zauberleiste in Plakat", "anton", 17, LITE, edge=1)
    s.text(44, 272, "HEILZAUBER", "caps", 24, TEXT, edge=1)
    s.slant(30, 292, 320, 14, AMBER, 0.6)
    s.text(362, 299, "1.4", "anton", 30, GOLD, edge=1)
    s.text(520, 82, "Buffs, gerade Form", "anton", 17, LITE, edge=1)
    for i in range(8):
        x = 520 + i * 52
        s.rect(x, 100, 44, 44, fill=ICONS[i], outline=PITCH, width=2)
        s.text(x + 22, 158, f"{(i * 7) % 29 + 2}m", "body", 12, TEXT, "mm", edge=1)
    s.text(520, 196, "Buffs, schräge Form", "anton", 17, LITE, edge=1)
    for i in range(8):
        button(s, 524 + i * 52, 214, 44, ICONS[i], slanted=True)
        s.text(546 + i * 52, 272, f"{(i * 7) % 29 + 2}m", "anton", 13, TEXT, "mm", edge=1)
    s.text(520, 310, "Debuffs: Rand in der Farbe der Art", "body", 14, TEXT, edge=1)
    for i, (n, c) in enumerate((("Magie", (51, 153, 255)), ("Fluch", (153, 0, 255)), ("Gift", (0, 153, 0)),
                                ("Krankheit", (153, 102, 0)))):
        x = 520 + i * 90
        s.rect(x, 326, 26, 26, fill=ICONS[i + 4], outline=c, width=3)
        s.text(x + 32, 339, n, "body", 12, TEXT, edge=1)
    s.save("zauberleiste-auren.png")


def nameplates():
    s = Sheet(1000, 372, WORLD)
    s.rect(0, 0, 1000, 56, fill=PITCH)
    s.head("Namensplaketten: vier Designs")
    hostile, cast, yellow, silver = (200, 70, 58), AMBER, (242, 210, 60), (195, 204, 214)
    cols = ((36, "Block", "alles in Balkenbreite"), (282, "Leiste", "Stufe links, Zahl rechts"),
            (528, "Klinge", "Zahl und schräge Klinge"), (774, "Plakat", "Zahl und feiner Strich"))
    for x, title, sub in cols:
        s.text(x, 84, title, "anton", 17, LITE, edge=1)
        s.text(x, 104, sub, "body", 12, SOFT, edge=1)
    for y, label in ((158, "Gegner"), (236, "Dein Ziel"), (314, "Elite, zaubert")):
        s.text(988, y - 34, label, "body", 11, DIM, "rm", edge=1)

    def band(x, y, w, h, pct, target=False):
        s.rect(x - 1, y - 1, w + 2, h + 2, fill=GOLD if target else PITCH)
        s.rect(x, y, w, h, fill=COMB2)
        s.rect(x, y, w * pct / 100, h, fill=hostile)
        s.rect(x, y, w * pct / 100, h * 0.4, fill=tuple(min(255, c + 26) for c in hostile))

    # The target's arrows point at the bar from both sides; lean shifts their top (slanted designs).
    def arrows(left, right, y, lean=0):
        for ax, d in ((left - 6, 1), (right + 6, -1)):
            s.poly([(ax - 6 * d + lean, y - 5), (ax, y), (ax - 6 * d - lean, y + 5)], fill=GOLD)

    # Block: level, kind and name over the bar, percent inside, the cast bar docked.
    def block(x, y, level, name, pct, target=False, kind="", casting=False):
        w = 190
        band(x, y, w, 13, pct, target)
        s.text(x, y - 10, str(level), "bold", 12, yellow, edge=1)
        nx = x + 20
        if kind:
            s.text(nx, y - 9.5, kind, "caps", 9, yellow, edge=1)
            nx += 34
        s.text(nx, y - 10, name, "bold", 12, TEXT, edge=1)
        s.text(x + w - 4, y + 6, str(pct), "anton", 11, TEXT, "rm", edge=1)
        if target:
            arrows(x, x + w, y + 6.5)
        if casting:
            s.rect(x - 1, y + 14, w + 2, 13, fill=PITCH)
            s.rect(x, y + 15, 11, 11, fill=ICONS[2])
            s.rect(x + 12, y + 15, w - 12, 11, fill=COMB2)
            s.rect(x + 12, y + 15, (w - 12) * 0.6, 11, fill=cast)
            s.text(x + 16, y + 20.5, "Flash Heal", "body", 10, TEXT, edge=1)
            s.text(x + w - 4, y + 20.5, "1.2", "anton", 10, TEXT, "rm", edge=1)

    # Leiste: the level in a box, the name in the middle, percent in gold beside the bar.
    def bar(x, y, level, name, pct, target=False, rim=PITCH, casting=False):
        w, bx = 150, x + 22
        if target:
            s.rect(bx - 4, y - 4, w + 8, 18, fill=tuple((g + q) // 2 for g, q in zip(DEEP, WORLD)), r=3)
        band(bx, y, w, 10, pct, target)
        if target:
            arrows(x - 2, bx + w + 28, y + 5)
        s.rect(x, y - 2, 19, 14, fill=COMB, outline=rim)
        s.text(x + 9.5, y + 5, str(level), "bold", 10, yellow, "mm")
        s.text(bx + w / 2, y - 10, name, "bold", 12, TEXT, "mm", edge=1)
        s.text(bx + w + 5, y + 5, str(pct), "anton", 14, GOLD, "lm", edge=1)
        if casting:
            s.rect(x + 4, y + 14, 11, 11, fill=ICONS[2], outline=PITCH)
            s.rect(bx - 1, y + 15, w + 2, 9, fill=PITCH)
            s.rect(bx, y + 16, w, 7, fill=COMB2)
            s.rect(bx, y + 16, w * 0.6, 7, fill=cast)
            s.text(bx + w + 5, y + 19.5, "1.2", "anton", 10, TEXT, "lm", edge=1)
            s.text(bx + w / 2, y + 32, "Flash Heal", "body", 10, TEXT, "mm", edge=1)

    # Klinge: a large number left of a strong slanted bar, level and kind at its right end.
    def blade(x, y, level, name, pct, target=False, kind="", casting=False):
        w, bx = 150, x + 46
        s.text(bx - 6, y + 8, str(pct), "anton", 30 if target else 24, GOLD if target else TEXT, "rs", edge=1.5)
        s.text(bx + 3, y - 9, name.upper(), "caps", 12, TEXT, edge=1)
        s.text(bx + w, y - 9, f"{level} {kind}".strip(), "caps", 9, yellow, "rm", edge=1)
        s.slant(bx, y, w, 8, hostile, pct / 100)
        if target:
            s.slant(bx - 3, y + 11, w, 2, GOLD, 1, edge=False)
            arrows(bx - 4, bx + w + 2, y + 4, 1.5)
        if casting:
            s.poly([(bx - 14, y + 16), (bx - 3, y + 16), (bx - 7, y + 27), (bx - 18, y + 27)], fill=ICONS[2], outline=PITCH)
            s.slant(bx - 2, y + 16, w, 3, cast, 0.6)
            s.text(bx, y + 28, "FLASH HEAL", "caps", 9, TEXT, edge=1)
            s.text(bx + w - 4, y + 28, "1.2", "anton", 10, GOLD, "rm", edge=1)

    # Plakat: number, a block of level line and name, one fine slanted line under all.
    def poster(x, y, level, name, pct, target=False, kind="", casting=False):
        w = 196
        s.text(x, y + 2, str(pct), "anton", 30 if target else 24, GOLD if target else TEXT, "ls", edge=1.5)
        nx = x + 46
        s.text(nx, y - 17, f"STUFE {level}" + (f" · {kind}" if kind else ""), "caps", 9, yellow, "ls", edge=1)
        s.text(nx, y + 1, name.upper(), "caps", 13, TEXT, "ls", edge=1)
        s.slant(x, y + 6, w, 6 if target else 4, hostile, pct / 100)
        if target:
            s.slant(x - 3, y + 15, w, 2, GOLD, 1, edge=False)
            arrows(x - 4, x + w + 2, y + 9, 1.5)
        if casting:
            s.slant(x - 3, y + 16, w, 3, cast, 0.6)
            s.text(x, y + 28, "FLASH HEAL", "caps", 9, TEXT, edge=1)
            s.text(x + w - 6, y + 28, "1.2", "anton", 10, TEXT, "rm", edge=1)

    block(36, 158, 60, "Scarlet Guard", 80)
    block(36, 236, 60, "Scarlet Guard", 55, target=True)
    block(36, 314, 62, "Scarlet Commander", 100, kind="ELITE", casting=True)
    bar(282, 158, 60, "Scarlet Guard", 80)
    bar(282, 236, 60, "Scarlet Guard", 55, target=True)
    bar(282, 314, 62, "Scarlet Commander", 100, rim=GOLD, casting=True)
    blade(528, 158, 60, "Scarlet Guard", 80)
    blade(528, 236, 60, "Scarlet Guard", 55, target=True)
    blade(528, 314, 62, "Scarlet Commander", 100, kind="ELITE", casting=True)
    poster(774, 158, 60, "Scarlet Guard", 80)
    poster(774, 236, 60, "Scarlet Guard", 55, target=True)
    poster(774, 314, 62, "Scarlet Commander", 100, kind="ELITE", casting=True)
    s.save("namensplaketten.png")


def meter_rows():
    s = Sheet(900, 560, WORLD)
    s.rect(0, 0, 900, 56, fill=PITCH)
    s.head("Damage Meter: Zeilen und Aufschlüsselung")
    s.text(40, 82, "Eigenes (eigene Zeile mit Goldkante)", "body", 14, TEXT, edge=1)
    meter(s, 40, 100, 360, row=24)
    s.text(500, 82, "Klinge (eigene Zeile in Gold)", "body", 14, TEXT, edge=1)
    meter(s, 500, 100, 360, poster=True, row=26, gold=True)
    s.text(40, 276, "Feine Linie (eigene Zeile in Gold)", "body", 14, TEXT, edge=1)
    meter(s, 40, 294, 360, poster=True, line=True, row=46, gold=True)
    s.text(500, 276, "Aufschlüsselung (Klinge und Feine Linie)", "body", 14, TEXT, edge=1)
    s.text(500, 312, "BOROK", "caps", 25, TEXT, edge=1)
    s.text(578, 315, "SCHADEN · 2:14", "caps", 13, DIM, edge=1)
    s.text(860, 311, "13.6K", "anton", 27, GOLD, "rm", edge=1)
    s.line([(500, 330), (860, 330)], HAIR)
    for i, (n, v, share, part) in enumerate((("Feuerstoß", "4.9K", "36 %", 1), ("Glutregen", "3.5K", "26 %", 0.71),
                                             ("Funken", "3.0K", "22 %", 0.61), ("Brand", "2.2K", "16 %", 0.45))):
        y = 340 + i * 46
        s.slant(500, y, 40, 40, ICONS[i], lean=0.15, edge=False)
        s.slant(552, y + 33, 308, 7, DEEP, part, lean=0.36, edge=False)
        s.text(556, y + 15, n.upper(), "caps", 22, TEXT, edge=1)
        s.text(856, y + 15, v, "anton", 26, GOLD, "rm", edge=1)
        s.text(800, y + 18, share, "body", 13, DIM, "rm", edge=1)
    s.save("meter-zeilen.png")


def fight_report():
    s = Sheet(900, 470, WORLD)
    s.rect(0, 0, 900, 56, fill=PITCH)
    s.head("Kampfbericht: Karte und Verlauf")
    x, y, w = 30, 76, 400
    s.card(x, y, w, 356)
    s.text(x + 14, y + 18, "HÖHLENDRACHE", "caps", 17, TEXT)
    s.text(x + w - 30, y + 18, "2:14 · 5 Spieler", "body", 13, DIM, "rm")
    s.text(x + w - 14, y + 18, "×", "body", 17, DIM, "rm")
    s.line([(x + 14, y + 36), (x + w - 14, y + 36)], HAIR)
    s.text(x + 14, y + 76, "4.1K", "anton", 54, GOLD)
    s.text(x + 130, y + 58, "SCHADEN PRO SEKUNDE", "caps", 12.5, SOFT)
    s.text(x + 130, y + 76, "Platz 2 von 5 · 26 % der Gruppe", "body", 13.5, TEXT)
    s.text(x + 130, y + 93, "+8 % zum letzten Kampf hier · Bestwert 4.4K", "body", 12, DIM)
    for i, (n, word) in enumerate((("551K", "SCHADEN"), ("12K", "HEILUNG"), ("88K", "ERLITTEN"),
                                   ("3", "UNTERBROCHEN"), ("1", "TODE"))):
        s.text(x + 14 + i * 76, y + 128, n, "anton", 21, GOLD)
        s.text(x + 14 + i * 76, y + 146, word, "caps", 11, DIM)
    s.line([(x + 14, y + 162), (x + w - 14, y + 162)], HAIR)
    s.text(x + 14, y + 174, "DEINE ZAUBER", "caps", 11, DIM)
    s.text(x + w - 14, y + 174, "zum Schnitt der letzten 5", "body", 12, DIM, "rm")
    bronze = (88, 54, 17)
    for i, (n, v, c, part) in enumerate((("Feuerstoß", "212K", "+6 %", 1), ("Glutregen", "148K", "−3 %", 0.7),
                                         ("Funken", "96K", "0 %", 0.45), ("Brand", "61K", "+11 %", 0.29))):
        by = y + 188 + i * 23
        s.rect(x + 14, by, w - 28, 19, fill=PITCH)
        s.rect(x + 14, by, (w - 28) * part, 19, fill=bronze)
        s.text(x + 21, by + 9.5, n, "bold", 13, TEXT)
        s.text(x + w - 76, by + 9.5, v, "anton", 15, GOLD, "rm")
        s.text(x + w - 21, by + 9.5, c, "body", 12, DIM, "rm")
    s.line([(x + 14, y + 322), (x + w - 14, y + 322)], HAIR)
    s.text(x + 14, y + 339, "Vermeidbarer Schaden: 14K durch „Lava“", "body", 13, SOFT)
    s.text(x + w - 14, y + 339, "Verlauf ›", "bold", 13, TEXT, "rm")

    x, w = 450, 420
    s.card(x, y, w, 356)
    s.text(x + 16, y + 24, "KAMPFVERLAUF", "anton", 17, TEXT)
    s.rect(x + 210, y + 12, 170, 24, fill=COMB2, outline=HAIR, r=5)
    s.text(x + 220, y + 24, "Höhlendrache", "body", 13, TEXT)
    s.text(x + w - 14, y + 24, "×", "body", 17, DIM, "rm")
    s.text(x + 14, y + 60, "SCHADEN PRO SEKUNDE · LETZTE 8 KÄMPFE", "caps", 11.5, DIM)
    values = (3.1, 3.4, 3.2, 3.9, 4.4, 3.6, 3.8, 4.1)
    for i, v in enumerate(values):
        cx, bar = x + 14 + (i + 0.5) * 49, 78 * v / 4.4
        s.rect(cx - 15, y + 172 - bar, 30, bar, fill=GOLD if i == 7 else bronze)
        s.text(cx, y + 164 - bar, f"{v}K", "anton", 13.5, GOLD, "mm")
        if v == 4.4:
            s.text(cx, y + 181, "BEST", "caps", 11, DIM, "mm")
    s.line([(x + 14, y + 192), (x + w - 14, y + 192)], HAIR)
    cols = ((14, "lm"), (150, "rm"), (218, "rm"), (276, "rm"), (w - 14, "rm"))
    for (cx, a), word in zip(cols, ("WANN", "DAUER", "DPS", "PLATZ", "ZUM VORIGEN")):
        s.text(x + cx, y + 206, word, "caps", 11, DIM, a)
    rows = (("heute 20:15", "2:14", "4.1K", "2 / 5", "+8 %"), ("heute 20:02", "2:31", "3.8K", "3 / 5", "+6 %"),
            ("gestern 21:40", "1:58", "3.6K", "3 / 5", "−18 %"), ("gestern 21:27", "2:09", "4.4K", "1 / 5", "+13 %"))
    for r, row in enumerate(rows):
        ry = y + 228 + r * 24
        if r == 0:
            s.rect(x + 8, ry - 12, w - 16, 24, fill=RAISE)
        for (cx, a), word, f in zip(cols, row, ("body", "body", "anton", "body", "body")):
            s.text(x + cx, ry, word, f, 15 if f == "anton" else 13, GOLD if f == "anton" else SOFT, a)
    s.text(x + 14, y + 339, "Klick auf eine Zeile zeigt deren Karte", "body", 12, DIM)
    s.save("kampfbericht.png")


def buttons():
    s = Sheet(900, 250, WORLD)
    s.rect(0, 0, 900, 56, fill=PITCH)
    s.head("Aktionsknöpfe: gerade oder schräg")
    for x, slanted, title in ((30, False, "Gerade"), (478, True, "Schräg (passt zu Plakat)")):
        s.text(x, 80, title, "anton", 17, LITE, edge=1)
        for r in range(2):
            for i in range(8):
                button(s, x + i * 49 + (7 if slanted and r == 0 else 0), 98 + r * 51, 45,
                       ICONS[(i + r * 3) % len(ICONS)], "1234567890"[i] if r == 0 else "", slanted,
                       cd="8" if (r, i) == (1, 2) else "")
    s.save("aktionsknoepfe.png")


def slant_map(s, x, y, w, h):
    d = w * 0.12
    pts = [(x + d, y), (x + w, y), (x + w - d, y + h), (x, y + h)]
    s.poly(pts, fill=(52, 70, 50), outline=PITCH, width=4)
    s.line([(x + 14, y + h * 0.7), (x + w * 0.45, y + h * 0.5), (x + w - 14, y + h * 0.6)], (96, 84, 60), 7)
    cx, cy = x + w / 2, y + h / 2
    s.poly([(cx, cy - 8), (cx + 6, cy + 7), (cx, cy + 3), (cx - 6, cy + 7)], fill=TEXT)


def minimaps():
    s = Sheet(1100, 440, WORLD)
    s.rect(0, 0, 1100, 56, fill=PITCH)
    s.head("Minimap: drei von mehreren Looks")
    s.text(40, 82, "Eckig mit Kopfleiste", "anton", 17, LITE, edge=1)
    square_map(s, 40, 100, 240)
    s.text(420, 82, "Rund: Schlicht", "anton", 17, LITE, edge=1)
    s.circle(540, 222, 118, fill=(52, 70, 50), outline=PITCH, width=4)
    s.line([(435, 262), (520, 220), (652, 244)], (96, 84, 60), 7)
    s.poly([(540, 214), (546, 229), (540, 225), (534, 229)], fill=TEXT)
    s.text(540, 356, "Nebeltal", "anton", 16, TEXT, "mm", edge=1)
    s.text(540, 376, "20:15", "body", 12, SOFT, "mm", edge=1)
    s.text(780, 82, "Schräg: Plakat", "anton", 17, LITE, edge=1)
    slant_map(s, 780, 100, 280, 232)
    s.text(1027, 358, "NEBELTAL", "caps", 26, TEXT, "rm", edge=1)
    s.text(1027, 382, "20:15", "anton", 20, GOLD, "rm", edge=1)
    s.save("minimap.png")


def tooltips():
    s = Sheet(900, 310, WORLD)
    s.rect(0, 0, 900, 56, fill=PITCH)
    s.head("Tooltip: wie bisher oder Plakat")
    s.text(40, 82, "Wie bisher (Kopfzeile mit Linie)", "body", 14, TEXT, edge=1)
    s.card(40, 100, 330, 150)
    s.text(56, 124, "Höhlenoger", "anton", 18, RED)
    s.text(354, 124, "25", "anton", 18, GOLD, "rm")
    s.rect(52, 142, 306, 4, fill=COMB2)
    s.rect(52, 142, 190, 4, fill=RED)
    for i, t in enumerate(("Riese · Elite", "Ziel: Borok", "Quest: Der alte Turm 2/5")):
        s.text(56, 170 + i * 24, t, "body", 14, SOFT)
    s.text(500, 82, "Plakat (schräge Kante, große Zahl)", "body", 14, TEXT, edge=1)
    s.rect(500, 100, 330, 130, fill=PITCH)
    s.poly([(500, 100), (508, 100), (503, 230), (500, 230)], fill=RED)
    s.text(516, 121, "HÖHLENOGER", "caps", 19, TEXT)
    s.text(816, 120, "25", "anton", 27, GOLD, "rm")
    s.slant(516, 136, 300, 4, RED, 0.62, lean=1.4, edge=False)
    s.text(516, 156, "ELITE · RIESE", "caps", 12, DIM)
    s.text(516, 180, "Ziel", "body", 14, DIM)
    s.text(816, 180, "BOROK", "caps", 13, TEXT, "rm")
    s.text(516, 204, "Quest: Der alte Turm 2/5", "body", 14, SOFT)
    s.save("tooltip.png")


def window_style():
    s = Sheet(900, 372, WORLD)
    s.rect(0, 0, 900, 56, fill=PITCH)
    s.head("Stil der Fenster: wie bisher oder Plakat")
    stats = (("Stärke", "412"), ("Ausdauer", "538"), ("Rüstung", "6 120"))
    x = 30
    s.rect(x, 76, 400, 222, fill=COMB, outline=HAIR, r=9)
    s.rect(x + 1, 77, 398, 28, fill=PITCH, r=8)
    s.line([(x, 105), (x + 400, 105)], HAIR)
    s.text(x + 14, 91, "Borok", "anton", 17, TEXT)
    s.text(x + 384, 91, "×", "bold", 18, DIM, "mm")
    s.text(x + 14, 124, "Gegenstandsstufe", "body", 13, DIM)
    s.text(x + 130, 124, "242", "anton", 16, GOLD)
    for i, (k, v) in enumerate(stats):
        s.text(x + 14, 154 + i * 24, k, "body", 14, SOFT)
        s.text(x + 200, 154 + i * 24, v, "anton", 15, TEXT, "rm")
    s.rect(x + 280, 262, 106, 26, fill=RAISE, outline=RIDGE, r=5)
    s.text(x + 333, 275, "Ausrüsten", "body", 13, TEXT, "mm")
    for i, t in enumerate(("Charakter", "Ruf", "Währung")):
        s.rect(x + 8 + i * 98, 302, 92, 26, fill=COMB, outline=GOLD if i == 0 else HAIR, r=9)
        s.text(x + 54 + i * 98, 315, t, "bold" if i == 0 else "body", 13, GOLD if i == 0 else DIM, "mm")
    x = 470
    s.rect(x, 76, 400, 222, fill=PITCH, r=9)
    s.text(x + 14, 94, "BOROK", "caps", 25, TEXT)
    s.text(x + 356, 94, "242.6", "caps", 27, GOLD, "rm")
    s.text(x + 288, 95, "GEGENSTANDSSTUFE", "caps", 11, DIM, "rm")
    s.text(x + 384, 91, "×", "bold", 18, DIM, "mm")
    s.poly([(x + 14, 112), (x + 392, 112), (x + 386, 115), (x + 8, 115)], fill=(79, 58, 28))
    for i, (k, v) in enumerate(stats):
        s.text(x + 14, 142 + i * 26, k, "body", 14, SOFT)
        s.text(x + 200, 142 + i * 26, v, "anton", 17, TEXT, "rm")
    s.text(x + 333, 275, "AUSRÜSTEN", "caps", 15, TEXT, "mm")
    s.line([(x + 280, 288), (x + 386, 288)], RIDGE)
    at = x + 8
    for i, (t, w) in enumerate((("CHARAKTER", 104), ("RUF", 60), ("WÄHRUNG", 92))):
        s.rect(at, 298, w, 28, fill=PITCH)
        s.text(at + w / 2, 310, t, "caps", 15, TEXT if i == 0 else DIM, "mm")
        if i == 0:
            s.poly([(at + 14, 320), (at + w - 6, 320), (at + w - 12, 323), (at + 8, 323)], fill=GOLD)
        at += w + 2
    s.text(30, 350, "Derselbe Inhalt am selben Platz, nur das Aussehen ist anders.", "body", 14, TEXT, edge=1)
    s.save("fensterstil.png")


# The nine base profiles, drawn from the same boxes as their tiles in the game (ProfileTiles.lua): the
# smoke test's pretend client loads both addons and lists them for a screen of 2560 x 1440 units.
LIST = """
return function(w, h)
    local W, out = BoroUI_NS.Welcome, {}
    for _, line in ipairs(W.LINES) do
        for _, id in ipairs(line) do
            for _, b in ipairs(BoroUI_NS.ProfileTiles.Boxes(id, 280, 157.5, w, h)) do
                local cut = b[8] and b[8]:match("uf%-cut%-(%a+)") or "-"
                out[#out + 1] = table.concat({ id, b[1], b[2], b[3], b[4], b[5][1], b[5][2], b[5][3], b[6] or 1, cut }, " ")
            end
        end
    end
    return table.concat(out, "\\n")
end
"""


def profile_boxes(w, h):
    from lupa import lua51
    client = (ROOT / "tools/smoke_test.lua").read_text().split('\ntest("config creates', 1)[0]
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    boxes = {}
    for row in lua.eval("loadstring")(client + LIST)(str(ROOT))(w, h).split("\n"):
        name, *numbers, cut = row.split(" ")
        boxes.setdefault(name, []).append((list(map(float, numbers)), cut))
    return list(boxes.values())


def base_profiles():
    s = Sheet(930, 690)
    rows = (("Standard", "Schlichte, schlanke Fenster"),
            ("BoroLite", "Große Zahlen neben kräftigen schrägen Balken"),
            ("BoroStyle", "Sehr große Zahlen über feinen Strichen"))
    all_boxes = profile_boxes(2560, 1440)
    for r, (title, text) in enumerate(rows):
        top = 14 + r * 212
        s.text(24, top + 10, title, "anton", 18, TEXT)
        s.text(120, top + 11, text, "body", 14, DIM)
        for n, role in enumerate(("Tank", "Schaden", "Heiler")):
            ox, oy = 24 + n * 301, top + 26
            for (x, y, w, h, *ink, alpha), cut in all_boxes[r * 3 + n]:
                fill = tuple(int(255 * c * alpha) for c in ink)
                x, y = x + ox, y + oy
                if cut == "tl":
                    s.poly([(x + w, y), (x + w, y + h), (x, y + h)], fill=fill)
                elif cut == "br":
                    s.poly([(x, y), (x + w, y), (x, y + h)], fill=fill)
                else:
                    s.rect(x, y, w, h, fill=fill)
            s.text(ox + 140, oy + 16, role, "bold", 14, TEXT, "mm", edge=1)
    s.text(24, 664, "Grün: du und die Gruppe. Rot: Ziel, Fokus, Bosse, Debuffs. Weiß: große Zahlen. Blau: Buffs und "
           "Erfahrung. Orange: deine Zauberleiste.", "body", 14, SOFT)
    s.save("basisprofile.png")


def menu():
    s = Sheet(900, 790, PITCH)
    s.rect(20, 20, 860, 735, fill=COMB, outline=HAIR, r=11)
    s.text(40, 46, "BOROUI", "anton", 17, TEXT)
    s.rect(32, 68, 226, 30, fill=PITCH, outline=HAIR, r=5)
    s.text(44, 83, "Einstellung suchen", "body", 13, DIM)
    groups = (("Start", ["Übersicht", "Profile", "Aussehen für alles"]),
              ("Auf dem Bildschirm", ["Spieler, Ziel, Fokus", "Gruppe und Raid", "Zauberleisten", "Aktionsleisten",
                                      "Mikromenü und Taschen", "Buffs und Debuffs", "Abklingzeiten",
                                      "Swingtimer (nur Forever)", "Damage Meter", "Minimap", "Quest-Tracker",
                                      "Infoleiste", "Erfahrungsbalken", "Tooltips", "Chat"]),
              ("Fenster und Karte", ["Blizzards Fenster", "Charakter und Talente", "Weltkarte"]),
              ("System", ["Komfort", "Allgemein"]))
    y = 116
    for head, pages in groups:
        s.text(36, y, head.upper(), "anton", 12, GOLD)
        y += 22
        for p in pages:
            if p == "Übersicht":
                s.rect(30, y - 12, 230, 24, fill=RAISE, r=5)
                s.rect(30, y - 8, 3, 16, fill=GOLD)
            s.text(48, y, p, "body", 14, TEXT)
            y += 23
        y += 8
    s.line([(272, 66), (272, 735)], HAIR, 1)
    s.text(296, 82, "ÜBERSICHT", "anton", 24, TEXT)
    s.text(296, 112, "Alle Teile von BoroUI mit Stand und Schalter", "body", 13, DIM)
    tiles = ("Einheitenfenster", "Gruppe und Raid", "Zauberleisten", "Aktionsleisten", "Damage Meter", "Minimap",
             "Quest-Tracker", "Tooltips", "Chat")
    for i, t in enumerate(tiles):
        x, y = 296 + (i % 3) * 190, 134 + (i // 3) * 140
        s.rect(x, y, 178, 126, fill=COMB2, outline=HAIR, r=9)
        s.rect(x + 12, y + 14, 154, 58, fill=PITCH, r=5)
        s.slant(x + 24, y + 32, 100, 14, (GREEN, VIOLET, AMBER)[i % 3], 0.4 + (i % 4) * 0.15, edge=False)
        s.rect(x + 24, y + 52, 70, 6, fill=RIDGE)
        s.text(x + 12, y + 90, t, "bold", 13.5, TEXT)
        s.rect(x + 132, y + 100, 32, 16, fill=DEEP, r=8)
        s.circle(x + 156, y + 108, 6, fill=LITE)
    s.text(296, 580, "Du öffnest das Fenster mit /boro oder über den", "body", 15, SOFT)
    s.text(296, 602, "Minimap-Knopf. Links wählst du die Seite, oben im", "body", 15, SOFT)
    s.text(296, 624, "Suchfeld findest du jede Einstellung nach ihrem Namen.", "body", 15, SOFT)
    s.save("menue.png")


if __name__ == "__main__":
    for draw in (overview, unit_designs, group, cast_auras, nameplates, meter_rows, fight_report, buttons, minimaps, tooltips, window_style,
                 base_profiles, menu):
        draw()
    print("ok:", ", ".join(sorted(p.name for p in OUT.glob("*.png"))))
