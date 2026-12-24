#!/usr/bin/env python3
"""Draws BoroUI's signs for buttons, arrows, friends and the own unit frames as TGA. All drawings are our own.

Same family as the micro menu: grid, line width and pen come from tools/gen-micro-icons.py.
Signs on unit frames lie on coloured bars, so they carry a dark edge in the picture; the tint leaves it dark.
Files are 32 px for small places and 64 px for buttons: the game only mixes four pixels when it shrinks a picture.
With --sheet PATH it also writes a preview: every sign at 14, 18 and 32 px, light, gold and dimmed.
"""
import importlib.util
import math
import pathlib
import sys

import numpy as np
from PIL import Image, ImageFilter

spec = importlib.util.spec_from_file_location("micro", pathlib.Path(__file__).with_name("gen-micro-icons.py"))
micro = importlib.util.module_from_spec(spec)
spec.loader.exec_module(micro)
arc, curve, box = micro.arc, micro.curve, micro.box
FINE = 1.9


def fill(p, *points):
    p.d.polygon([(x * p.k, y * p.k) for x, y in points], fill=255)


# --- On the unit frames ---------------------------------------------------------------------------
def tank(p):  # a shield
    p.line(*([(12, 2.8), (20, 5.6)] + curve((20, 5.6), (20.4, 13.4), (17.4, 18.4), (12, 21.2))
             + curve((12, 21.2), (6.6, 18.4), (3.6, 13.4), (4, 5.6))), close=True)


def healer(p):  # a full cross
    p.line((12, 5.6), (12, 18.4), width=6.4)
    p.line((5.6, 12), (18.4, 12), width=6.4)


def mirrored(points, flip):
    return [(24 - x if flip else x, y) for x, y in points]


def damager(p):  # one broad sword
    fill(p, (21.4, 2.6), (20, 8.6), (11, 17.6), (6.4, 13), (15.4, 4))
    p.line((3.9, 12.7), (11.3, 20.1))
    p.line((7.2, 16.8), (3.3, 20.7))


def combat(p):  # two crossed swords
    for flip in (False, True):
        p.line(*mirrored([(20.9, 3.1), (3.3, 20.7)], flip))
        p.line(*mirrored([(3.2, 14.6), (9.4, 20.8)], flip))


def assist(p):  # a chevron badge: two bars under each other
    p.line((4, 11.4), (12, 4), (20, 11.4))
    p.line((4, 19.6), (12, 12.2), (20, 19.6))


def crescent(p, r, x, y, cut):
    q = micro.Pen()
    q.dot(12, 12, r)
    q.dot(x, y, cut, fill=0)
    p.im.paste(q.im)


def resting(p):  # a moon
    crescent(p, 9.8, 17, 8, 8.2)


def ready(p):  # a tick
    p.line((3.2, 12.8), (9.4, 19), (20.8, 5.4))


def notready(p):  # a cross
    p.line((4.6, 4.6), (19.4, 19.4))
    p.line((19.4, 4.6), (4.6, 19.4))


def waiting(p):  # a question mark
    p.line(*(arc(12, 7.8, 4.8, 180, 400) + curve((15.7, 10.9), (14.2, 12.6), (12, 12.8), (12, 15.4))))
    p.dot(12, 20.2, 1.6)


# --- Arrows (right and up are the same pictures, mirrored in the game) ------------------------------
def left(p):
    p.line((15.4, 4.6), (8, 12), (15.4, 19.4))


def down(p):
    p.line((4.6, 8.4), (12, 15.8), (19.4, 8.4))


# --- Buttons --------------------------------------------------------------------------------------
def sort(p):  # bars in steps
    p.line((3.6, 5.4), (20.4, 5.4))
    p.line((3.6, 12), (15, 12))
    p.line((3.6, 18.6), (9.6, 18.6))


def anvil(p, x=0, y=0):
    pts = [(2.8, 10.6), (20.8, 10.6)] + curve((20.8, 10.6), (20.4, 13.6), (17.4, 14.6), (14.8, 14.8)) + [
        (14.8, 17.2), (17.8, 20.8), (6.8, 20.8), (9.8, 17.2), (9.8, 15)] + curve((9.8, 15), (6.4, 15), (3.6, 13.6), (2.8, 10.6))
    p.line(*[(a + x, b + y) for a, b in pts], close=True)


def repair(p):  # one item: the hammer
    micro.professions(p)


def repairall(p):  # everything: the anvil, a plus over it
    anvil(p)
    p.line((12, 1.9), (12, 7.3), width=FINE)
    p.line((9.3, 4.6), (14.7, 4.6), width=FINE)


def repairguild(p):  # the guild pays: the anvil under the guild's banner
    anvil(p)
    fill(p, (8.4, 0.8), (15.6, 0.8), (15.6, 7.4), (12, 4.9), (8.4, 7.4))


def pouch(p):
    p.line(*(curve((8.6, 7.6), (2.6, 11.6), (1.6, 20.8), (7.6, 20.8)) + [(16.4, 20.8)]
             + curve((16.4, 20.8), (22.4, 20.8), (21.4, 11.6), (15.4, 7.6))), close=True)
    p.line((8.6, 7.6), (7, 3.2), (10.4, 4.4), (12, 3), (13.6, 4.4), (17, 3.2), (15.4, 7.6))


def junk(p):  # sell the junk: a pouch with a coin
    pouch(p)
    p.dot(12, 14.8, 2.4)


def need(p):  # a die
    p.line(*box(3.4, 3.4, 20.6, 20.6, 3), close=True)
    for x, y in ((8.2, 8.2), (15.8, 8.2), (12, 12), (8.2, 15.8), (15.8, 15.8)):
        p.dot(x, y, 1.45)


def greed(p):  # two coins, one behind the other
    p.ring(15.4, 8.4, 5.5)
    p.dot(8.9, 14.8, 8.3, fill=0)
    p.ring(8.9, 14.8, 5.8)
    p.line((8.9, 13.1), (8.9, 16.5))


def transmog(p):  # a shirt
    p.line(*([(8.4, 3.4)] + curve((8.4, 3.4), (9.4, 7), (14.6, 7), (15.6, 3.4))
             + [(21.4, 7), (19, 11.8), (16.8, 10.8), (16.8, 20.6), (7.2, 20.6), (7.2, 10.8), (5, 11.8), (2.6, 7)]), close=True)


def passing(p):  # a circle with a slash
    p.ring(12, 12, 9.2)
    p.line((5.5, 5.5), (18.5, 18.5))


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
SMALL = {"left": left, "down": down, "online": online, "away": away, "busy": busy, "offline": offline}
LARGE = {"sort": sort, "repair": repair, "repairall": repairall, "repairguild": repairguild, "junk": junk,
         "need": need, "greed": greed, "transmog": transmog, "pass": passing}


def picture(fn, size, edge=False):
    """Light and alpha of a sign (0 to 255). With `edge` a dark rim lies around the lines."""
    p = micro.Pen()
    fn(p)
    ink = np.asarray(p.im.resize((size, size), Image.BOX), float)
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


def shrunk(a, size):
    return np.asarray(micro.shown(Image.fromarray(np.round(a).astype(np.uint8)), size), float) / 255


def sheet(path):
    """Unit frame signs on a health bar's colour, the others on the dark window."""
    inks = ((217, 205, 187), (224, 166, 74), (160, 141, 116))
    signs = [(fn, 32, True) for fn in FRAME.values()] + [(fn, 32, False) for fn in SMALL.values()] \
        + [(fn, 64, False) for fn in LARGE.values()]
    cell, rows = 40, [(s, n) for s in (14, 18, 32) for n in range(3)]
    im = np.zeros((cell * len(rows), cell * len(signs), 3))
    im[:] = (26, 18, 11)
    for col, (fn, size, edge) in enumerate(signs):
        light, alpha = picture(fn, size, edge)
        if edge:
            im[:, col * cell:(col + 1) * cell] = (58, 104, 62)
        for r, (s, n) in enumerate(rows):
            a = shrunk(alpha, s)[..., None] * (0.7 if n == 2 else 1)
            c = shrunk(light, s)[..., None] * np.array(inks[n])
            y, x = r * cell + (cell - s) // 2, col * cell + (cell - s) // 2
            im[y:y + s, x:x + s] = im[y:y + s, x:x + s] * (1 - a) + c * a
    out = Image.fromarray(np.round(im).astype(np.uint8))
    out.resize((out.width * 2, out.height * 2), Image.NEAREST).save(path)


if __name__ == "__main__":
    for name, fn in FRAME.items():
        save("unit-" + name + ".tga", *picture(fn, 32, True))
    for signs, size in ((SMALL, 32), (LARGE, 64)):
        for name, fn in signs.items():
            save("sign-" + name + ".tga", *picture(fn, size))
    if "--sheet" in sys.argv:
        sheet(sys.argv[sys.argv.index("--sheet") + 1])
