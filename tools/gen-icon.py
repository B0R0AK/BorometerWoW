"""BoroUI icon (TOC IconTexture, compartment, minimap button, Details' total row): a B made of two
window frames on one edge, the lower one selected (gold), on a warm dark plate. 64x64 TGA. Needs Pillow."""
import struct, pathlib
from PIL import Image, ImageDraw, ImageFilter, ImageChops
S = 768
out = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media"
PITCH, RIDGE = (12, 8, 4), (61, 44, 22)
AMBER, LITE = (200, 121, 30), (239, 192, 120)

def vgrad(top, bot):
    im = Image.new("RGBA", (1, S))
    for y in range(S):
        t = y / (S - 1)
        im.putpixel((0, y), tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)) + (255,))
    return im.resize((S, S))

# plate
img = Image.new("RGBA", (S, S), (0, 0, 0, 0))
m = Image.new("L", (S, S), 0)
ImageDraw.Draw(m).rounded_rectangle([18, 18, S - 19, S - 19], radius=150, fill=255)
img.paste(vgrad((34, 24, 13), PITCH), (0, 0), m)
ImageDraw.Draw(img).rounded_rectangle([18, 18, S - 19, S - 19], radius=150, outline=RIDGE + (255,), width=10)

# two frames: square on the left (the shared edge), round on the right, each with a window cut out
x0, x1, spine = 210, 560, 92
def frame(y0, y1, right, hole_right):
    f = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(f)
    d.rounded_rectangle([x0, y0, right, y1], radius=70, fill=255)
    d.rectangle([x0, y0, x0 + 90, y1], fill=255)
    h = Image.new("L", (S, S), 0)
    ImageDraw.Draw(h).rounded_rectangle([x0 + spine, y0 + 62, hole_right, y1 - 62], radius=30, fill=255)
    return ImageChops.subtract(f, h)
top = frame(150, 372, x1 - 40, x1 - 110)
bot = frame(396, 618, x1, x1 - 78)

# glow under the selected frame
g = bot.filter(ImageFilter.GaussianBlur(30)).point(lambda v: int(v * 0.6))
layer = Image.new("RGBA", (S, S), AMBER + (0,))
layer.putalpha(g)
img.alpha_composite(layer)
img.paste(vgrad((236, 226, 208), (176, 158, 132)), (0, 0), top)
img.paste(vgrad(LITE, AMBER), (0, 0), bot)

small = img.resize((64, 64), Image.LANCZOS)
r, g, b, a = small.split()
header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, 64, 64, 32, 8 | 0x20)
(out / "icon.tga").write_bytes(header + Image.merge("RGBA", (b, g, r, a)).tobytes())
print("ok")
