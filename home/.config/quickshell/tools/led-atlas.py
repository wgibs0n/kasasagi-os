#!/usr/bin/env python3
"""led-atlas.py: bakes Spleen 5x8 (the BDF, its own pixel grid) into textures/led-atlas.png for LedText.qml:
printable ASCII (32..126) side by side, one 5x8 cell per character, white on transparent (RGBA: the shader reads
alpha). Prints the rows capitals and figures use. Run from the quickshell folder:
python3 tools/led-atlas.py <spleen-5x8.bdf>   (needs Pillow; nixpkgs#spleen has the BDF)"""
import sys
from pathlib import Path
from PIL import Image

here = Path(__file__).resolve().parent.parent
glyphs, cur, props = {}, None, {}
lines = iter(Path(sys.argv[1]).read_text(encoding="latin-1").splitlines())
for line in lines:
    key, _, rest = line.partition(" ")
    if key in ("FONT_ASCENT", "FONT_DESCENT"):
        props[key] = int(rest)
    elif key == "FONTBOUNDINGBOX":
        props["bbox"] = [int(v) for v in rest.split()]
    elif key == "STARTCHAR":
        cur = {}
    elif key == "ENCODING" and cur is not None:
        cur["code"] = int(rest.split()[0])
    elif key == "BBX" and cur is not None:
        cur["bbx"] = [int(v) for v in rest.split()]
    elif key == "BITMAP" and cur is not None:
        cur["rows"] = [next(lines) for _ in range(cur["bbx"][1])]
    elif key == "ENDCHAR" and cur is not None:
        glyphs[cur.get("code", -1)] = cur
        cur = None

cw, ch = props["bbox"][0], props["FONT_ASCENT"] + props["FONT_DESCENT"]
asc = props["FONT_ASCENT"]
atlas = Image.new("RGBA", (cw * 95, ch), (255, 255, 255, 0))
used = set()
for i, code in enumerate(range(32, 127)):
    g = glyphs.get(code)
    if not g:
        continue
    w, h, ox, oy = g["bbx"]
    for r, hexrow in enumerate(g["rows"]):
        bits = bin(int(hexrow, 16))[2:].zfill(len(hexrow) * 4)
        y = asc - oy - h + r
        for x in range(w):
            if bits[x] == "1":
                atlas.putpixel((i * cw + ox + x, y), (255, 255, 255, 255))
                if chr(code).isupper() or chr(code).isdigit():
                    used.add(y)
atlas.save(here / "textures/led-atlas.png")
print(f"cell {cw}x{ch}; capitals and figures use rows {min(used)}..{max(used)}")
