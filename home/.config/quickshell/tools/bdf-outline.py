#!/usr/bin/env python3
"""bdf-outline.py: turns a bitmap BDF font into an outline OTF/TTF whose every pixel is a square, so Qt draws it
crisp at the font's own pixel size and whole multiples of it. Spleen ships its 5x8 size only as BDF; this makes
fonts/spleen-5x8.otf from it (the other sizes come from Spleen as OTF).
Run: python3 tools/bdf-outline.py <spleen-5x8.bdf> fonts/spleen-5x8.otf "Spleen 5x8"   (needs fontTools)"""
import sys
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen

src, out, family = sys.argv[1], sys.argv[2], sys.argv[3]

glyphs, props = [], {}
cur = None
with open(src, encoding="latin-1") as f:
    lines = iter(f.read().splitlines())
    for line in lines:
        key, _, rest = line.partition(" ")
        if cur is None:
            if key in ("FONT_ASCENT", "FONT_DESCENT", "PIXEL_SIZE"):
                props[key] = int(rest)
            elif key == "FONTBOUNDINGBOX":
                props["bbox"] = [int(v) for v in rest.split()]
            elif key == "STARTCHAR":
                cur = {"name": rest}
        else:
            if key == "ENCODING":
                cur["code"] = int(rest.split()[0])
            elif key == "DWIDTH":
                cur["adv"] = int(rest.split()[0])
            elif key == "BBX":
                cur["bbx"] = [int(v) for v in rest.split()]
            elif key == "BITMAP":
                w, h, ox, oy = cur["bbx"]
                rows = [next(lines) for _ in range(h)]
                cur["rows"] = rows
            elif key == "ENDCHAR":
                if cur.get("code", -1) >= 0:
                    glyphs.append(cur)
                cur = None

asc, desc = props["FONT_ASCENT"], props["FONT_DESCENT"]
px = 128                      # font units per pixel
upm = (asc + desc) * px       # one em is the cell height, so pixelSize N draws the cell N px tall
names, cmap, adv, outlines = [".notdef"], {}, {".notdef": (props["bbox"][0] * px, 0)}, {}
pen = TTGlyphPen(None)
outlines[".notdef"] = pen.glyph()
for g in glyphs:
    name = f"u{g['code']:04X}"
    w, h, ox, oy = g["bbx"]
    pen = TTGlyphPen(None)
    for r, hexrow in enumerate(g["rows"]):
        bits = bin(int(hexrow, 16))[2:].zfill(len(hexrow) * 4)
        y = oy + h - 1 - r    # pixel row above the baseline
        x = 0
        while x < w:
            if bits[x] == "1":
                x0 = x
                while x < w and bits[x] == "1":
                    x += 1
                # one run of lit pixels as a rectangle, drawn clockwise (TrueType outer contour)
                l, rgt, b, t = (ox + x0) * px, (ox + x) * px, y * px, (y + 1) * px
                pen.moveTo((l, b)); pen.lineTo((l, t)); pen.lineTo((rgt, t)); pen.lineTo((rgt, b)); pen.closePath()
            else:
                x += 1
    names.append(name)
    cmap[g["code"]] = name
    adv[name] = (g.get("adv", w) * px, 0)
    outlines[name] = pen.glyph()

fb = FontBuilder(upm, isTTF=True)
fb.setupGlyphOrder(names)
fb.setupCharacterMap(cmap)
fb.setupGlyf(outlines)
fb.setupHorizontalMetrics(adv)
fb.setupHorizontalHeader(ascent=asc * px, descent=-desc * px)
fb.setupNameTable({"familyName": family, "styleName": "Medium"})
fb.setupOS2(sTypoAscender=asc * px, sTypoDescender=-desc * px, sTypoLineGap=0,
            usWinAscent=asc * px, usWinDescent=desc * px)
fb.setupPost(isFixedPitch=1)
fb.save(out)
print(f"{out}: {len(glyphs)} glyphs, cell {props['bbox'][0]}x{asc + desc}")
