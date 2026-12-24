#!/usr/bin/env python3
"""Draws BoroUI's signs for buttons, arrows, friends and the own unit frames as TGA. All drawings are our own.

Same family as the micro menu (full shapes, few gaps): grid and pen come from tools/gen-micro-icons.py.
Signs on unit frames lie on coloured bars, so they carry a dark edge in the picture; the tint leaves it dark.
The roles of the group finder are the same shapes without that edge, at 64 px.
Files are 32 px for small places and 64 px for buttons: the game only mixes four pixels when it shrinks a picture.
With --sheet PATH it also writes a preview: every sign, also the micro menu's, at 14, 20 and 40 px, light,
gold and dimmed, shrunk the way the game does it.
"""
import importlib.util
import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter

spec = importlib.util.spec_from_file_location("micro", pathlib.Path(__file__).with_name("gen-micro-icons.py"))
micro = importlib.util.module_from_spec(spec)
spec.loader.exec_module(micro)
arc, curve, box, mirror, turned = micro.arc, micro.curve, micro.box, micro.mirror, micro.turned
BOLD = 4.2  # signs that are only a line


# --- On the unit frames ---------------------------------------------------------------------------
def tank(p):  # a shield
    half = curve((12, 22), (6, 19), (2.8, 13.6), (3, 4.8)) + curve((3, 4.8), (6.6, 4.8), (9.6, 3.8), (12, 2))
    p.shape(*half, *mirror(half))


def healer(p):  # a cross
    p.shape(*box(8.2, 2.4, 15.8, 21.6, 1.2))
    p.shape(*box(2.4, 8.2, 21.6, 15.8, 1.2))


def sword(p, blade, guard, hilt, thick):  # from the lower left to the upper right; `hilt`: where the guard begins
    b, t = blade / 2, thick / 2
    for points in ([(-b, hilt + 1), (-b, -9.6), (0, -14), (b, -9.6), (b, hilt + 1)],
                   box(-guard, hilt, guard, hilt + thick, 1), box(-t, hilt + 1, t, 13.6, 1)):
        p.shape(*turned(points, 12, 12, 45))


def damager(p):  # one broad sword
    sword(p, 5.8, 6.8, 2.8, 3.2)


def combat(p):  # two crossed swords
    sword(p, 3.5, 4, 5.8, 2.6)
    p.im.paste(255, mask=p.im.transpose(Image.FLIP_LEFT_RIGHT))


def newcomer(p):  # a sprout: two leaves on a stem
    leaf = curve((12, 13.4), (6.4, 13.8), (2.6, 10), (2.4, 4)) + curve((2.4, 4), (8.4, 3.6), (12, 7.4), (12, 13.4))
    p.shape(*leaf)
    p.shape(*mirror(leaf))
    p.shape(*box(10.5, 9, 13.5, 22, 1.4))


def assist(p):  # two chevrons, a badge of rank
    for y in (0, 9.6):
        p.shape((12, 2.6 + y), (21.6, 9 + y), (21.6, 13 + y), (12, 7 + y), (2.4, 13 + y), (2.4, 9 + y))


def crescent(p, r, x, y, cut):
    q = micro.Pen()
    q.dot(12, 12, r)
    q.dot(x, y, cut, ink=0)
    p.im.paste(q.im)


def resting(p):  # a moon
    crescent(p, 9.8, 17, 8, 8.2)


def ready(p):  # a tick
    p.line((3.8, 13), (9.4, 18.6), (20.2, 5.8), width=BOLD)


def notready(p):  # a cross
    p.line((4.8, 4.8), (19.2, 19.2), width=BOLD)
    p.line((19.2, 4.8), (4.8, 19.2), width=BOLD)


def waiting(p):  # a question mark
    p.line(*(arc(12, 7.6, 4.5, 185, 400) + curve((15.4, 10.5), (13.8, 12), (12, 12.4), (12, 14.6))), width=3.9)
    p.dot(12, 20.2, 2.2)


# --- Arrows (right and up are the same pictures, mirrored in the game) ------------------------------
def left(p):
    p.line((15.6, 4.4), (8, 12), (15.6, 19.6), width=3.8)


def down(p):
    p.line((4.4, 8.4), (12, 16), (19.6, 8.4), width=3.8)


# --- Buttons --------------------------------------------------------------------------------------
def sort(p):  # bars in steps
    for y, right in ((4.8, 20), (12, 14.6), (19.2, 9.2)):
        p.line((4, y), (right, y), width=4)





def repair(p):  # one item: the hammer
    micro.professions(p)


def repairall(p):  # everything: the whole anvil, its horn on the left
    p.shape(*([(7.6, 4.4), (22.6, 4.4), (22.6, 9)] + curve((22.6, 9), (18, 9.4), (15.8, 11), (15.8, 14.4))
              + curve((15.8, 14.4), (15.8, 16), (17, 16.8), (19.4, 17)) + [(19.4, 20.8), (5, 20.8), (5, 17)]
              + curve((5, 17), (7.4, 16.8), (8.6, 16), (8.6, 14.4)) + curve((8.6, 14.4), (8.6, 12), (2.4, 12), (1, 6)) + [(7.6, 6)]))


def repairguild(p):  # the guild pays: its banner with a hammer
    p.shape(*box(2, 1.4, 22, 4.4, 1.4))
    p.shape((3.4, 3), (20.6, 3), (20.6, 22.6), (12, 19.4), (3.4, 22.6))
    micro.hammer(p, 13.4, 9.8, 0.66, 0)


def junk(p):  # sell the junk: a tied pouch with a coin
    half = curve((12, 22.2), (4, 22.2), (1.8, 21), (1.8, 16.8)) + curve((1.8, 16.8), (1.8, 12.6), (5.4, 9.4), (8.8, 7.4)) \
        + [(5.8, 1.8), (9.6, 3), (12, 1.8)]
    p.shape(*half, *mirror(half))
    p.dot(12, 14.8, 3, 0)


def need(p):  # a die
    p.shape(*box(2.6, 2.6, 21.4, 21.4, 3.6))
    for x, y in ((7.4, 7.4), (16.6, 7.4), (12, 12), (7.4, 16.6), (16.6, 16.6)):
        p.dot(x, y, 2, 0)


def greed(p):  # two coins, one behind the other
    p.dot(15.6, 8.4, 6.6)
    p.dot(9, 14.8, 9.2, 0)
    p.dot(9, 14.8, 7.4)
    p.shape((9, 11), (12, 14.8), (9, 18.6), (6, 14.8), ink=0)


def transmog(p):  # a shirt
    half = [(12, 22), (6.2, 22), (6.2, 11.6), (3.8, 13), (1, 7.4), (7.8, 2.4)] + curve((7.8, 2.4), (8.6, 5), (10, 6.2), (12, 6.2))
    p.shape(*half, *mirror(half))


def passing(p):  # a circle with a slash
    p.ring(12, 12, 8.5, width=3.2)
    p.line((6.2, 6.2), (17.8, 17.8), width=3.2)


# --- Friends ---------------------------------------------------------------------------------------
def online(p):
    p.dot(12, 12, 7.6)


def away(p):  # a moon
    crescent(p, 8.4, 16.4, 8.6, 6.9)


def busy(p):  # a full circle with a bar cut out
    p.dot(12, 12, 7.6)
    p.d.rounded_rectangle([v * p.k for v in (7.4, 10.5, 16.6, 13.5)], radius=p.k, fill=0)


def offline(p):
    p.ring(12, 12, 6.4)


FRAME = {"tank": tank, "healer": healer, "damager": damager, "leader": micro.legacy, "assist": assist, "combat": combat,
         "resting": resting, "ready": ready, "notready": notready, "waiting": waiting}
ROLES = {"tank": tank, "healer": healer, "damager": damager, "newcomer": newcomer}  # large, for the group finder
ARROWS = {"left": left, "down": down}
STATUS = {"online": online, "away": away, "busy": busy, "offline": offline}
LARGE = {"sort": sort, "repair": repair, "repairall": repairall, "repairguild": repairguild, "junk": junk,
         "need": need, "greed": greed, "transmog": transmog, "pass": passing}


def picture(fn, size, edge=False, soft=True):
    """Light and alpha of a sign (0 to 255). With `edge` a dark rim lies around the lines."""
    p = micro.Pen()
    fn(p)
    if soft:
        p.soften()
    ink = np.asarray(micro.small(p.im, size), float)
    if not edge:
        return np.full_like(ink, 255), ink
    wide = p.im.resize((96, 96), Image.BOX).filter(ImageFilter.MaxFilter(11)).filter(ImageFilter.GaussianBlur(1.6))
    rim = np.asarray(wide.resize((size, size), Image.BOX), float) * 0.82
    alpha = ink + rim * (1 - ink / 255)
    light = np.where(alpha > 0, 255 * ink / np.maximum(alpha, 1), 0)
    return light, alpha


def save(name, light, alpha):
    bgra = np.zeros(alpha.shape + (4,), np.uint8)
    bgra[..., :3] = np.round(np.clip(light, 0, 255))[..., None]
    bgra[..., 3] = np.round(np.clip(alpha, 0, 255))
    size = alpha.shape[0]
    header = micro.struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, size, size, 32, 8 | 0x20)
    (micro.out / name).write_bytes(header + bgra.tobytes())


def shown(a, size):
    """The picture as the game shows it (0 to 1): each screen pixel mixes the four nearest pixels of the file."""
    a = np.pad(a, 1)
    c = (np.arange(size) + 0.5) * (len(a) - 2) / size + 0.5
    i = c.astype(int)
    f = c - i
    rows = a[i] * (1 - f)[:, None] + a[i + 1] * f[:, None]
    return (rows[:, i] * (1 - f) + rows[:, i + 1] * f) / 255


def sheet(path):
    """Micro menu, then buttons on the dark window, then unit frame signs on a green and a yellow health bar."""
    dark, green, yellow = (26, 18, 11), (58, 124, 66), (236, 208, 92)
    buttons = [picture(fn, 64) for fn in LARGE.values()] + [picture(fn, 32) for fn in ARROWS.values()] \
        + [picture(fn, 32, soft=False) for fn in STATUS.values()]
    frames = [picture(fn, 32, True) for fn in FRAME.values()]
    blocks = [[(pic, dark) for pic in [picture(fn, 64) for fn in micro.SHAPES.values()]], [(pic, dark) for pic in buttons],
              [(pic, green) for pic in frames] + [(pic, yellow) for pic in frames]]
    inks = ((217, 205, 187), (224, 166, 74), (160, 141, 116))
    wide, rows, y = 46, [(s, n) for s in (14, 20, 40) for n in range(3)], 0
    im = np.zeros((1000, wide * 20, 3))
    im[:] = dark
    for block in blocks:
        for s, n in rows:
            high = s + 8
            for col, ((light, alpha), ground) in enumerate(block):
                im[y:y + high, col * wide:(col + 1) * wide] = ground
                a = shown(alpha, s)[..., None] * (0.7 if n == 2 else 1)
                c = shown(light, s)[..., None] * np.array(inks[n])
                top, x = y + 4, col * wide + (wide - s) // 2
                im[top:top + s, x:x + s] = im[top:top + s, x:x + s] * (1 - a) + c * a
            y += high
        y += 12
    pic = Image.fromarray(np.round(im[:y]).astype(np.uint8))
    pic.resize((pic.width * 2, pic.height * 2), Image.NEAREST).save(path)


if __name__ == "__main__":
    for name, fn in FRAME.items():
        save("unit-" + name + ".tga", *picture(fn, 32, True))
    for name, fn in ROLES.items():
        save("role-" + name + ".tga", *picture(fn, 64))
    for name, fn in {**ARROWS, **STATUS}.items():
        save("sign-" + name + ".tga", *picture(fn, 32, soft=name in ARROWS))
    for name, fn in LARGE.items():
        save("sign-" + name + ".tga", *picture(fn, 64))
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
