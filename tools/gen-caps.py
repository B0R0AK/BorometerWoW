#!/usr/bin/env python3
"""Makes BoroCaps.ttf from Anton: every small letter gets the picture of its capital. So a name shows
in capitals although Lua may not read it (names of other units can be secret in combat).

    python3 tools/gen-caps.py        (needs fontTools)
"""
import pathlib

from fontTools.ttLib import TTFont

FONTS = pathlib.Path(__file__).resolve().parent.parent / "BoroUI" / "Media" / "Fonts"
font = TTFont(FONTS / "Anton.ttf", recalcTimestamp=False)
glyphs = font.getBestCmap()
capital = {c: glyphs[ord(chr(c).upper())] for c in glyphs
           if len(chr(c).upper()) == 1 and ord(chr(c).upper()) in glyphs}
capital[0xDF] = glyphs[0x1E9E]  # sharp s
for table in font["cmap"].tables:
    if table.isUnicode():
        for c in table.cmap:
            table.cmap[c] = capital.get(c, table.cmap[c])
for record in font["name"].names:
    if record.nameID in (1, 3, 4, 6, 16):
        record.string = record.toUnicode().replace("Anton", "BoroCaps" if record.nameID == 6 else "Boro Caps")
font.save(FONTS / "BoroCaps.ttf")
print("wrote BoroCaps.ttf")
