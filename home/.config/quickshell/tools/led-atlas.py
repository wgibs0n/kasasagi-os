#!/usr/bin/env python3
"""led-atlas.py: bakes monoMMM_5 at 9 px, its own pixel grid, into textures/led-atlas.png for LedText.qml: printable
ASCII (32..126) side by side, one cell per character, white on transparent, no antialiasing. Prints the cell size.
Run from the quickshell folder: python3 tools/led-atlas.py (needs Pillow)."""
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path

here = Path(__file__).resolve().parent.parent
font = ImageFont.truetype(str(here / "fonts/monoMMM_5.ttf"), 9)
chars = [chr(c) for c in range(32, 127)]
ascent, descent = font.getmetrics()
cw = round(font.getlength("M"))
ch = ascent + descent
atlas = Image.new("RGBA", (cw * len(chars), ch), (255, 255, 255, 0))
d = ImageDraw.Draw(atlas)
d.fontmode = "1"
for i, c in enumerate(chars):
    d.text((i * cw, 0), c, font=font, fill=(255, 255, 255, 255))
atlas.save(here / "textures/led-atlas.png")
print(f"cell {cw}x{ch} (ascent {ascent}, descent {descent}), {len(chars)} characters")
