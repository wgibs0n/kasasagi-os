#!/usr/bin/env python3
"""Fail on raw design values outside Theme.qml. Usage: lint-theme.py [--count] [rule ...]"""
import re, sys
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SCENERY = {"Theme.qml", "Backdrop.qml", "Survey.qml"}
SPACE = {0, 2, 4, 6, 8, 10, 12, 16, 24}
RULES = {
    "color": r'"#[0-9a-fA-F]{3,8}"|Qt\.rgba\(\s*[\d.]',
    "type": r"pixelSize:.*?(\b\d+\b|fontSize)",
    "font": r'font\.family:.*"',
    "motion": r"\bduration:.*?\b[1-9]\d*\b",
    "easing": r"Easing\.(?!OutCubic\b)\w+",
    "opacity": r"Qt\.alpha\([^,]+,\s*0?\.\d+|\bopacity:\s*0?\.\d+",
    "border": r"border\.width:.*?\b(?![012]\b)\d+",
    "radius": r"\bradius:\s*[1-9]",
    "icon": r"^\s*(?:property \w+ )?size:\s*\d",
}
SPACING = re.compile(r"(?:\bspacing|[mM]argins?):\s*(\d+)\b")

args = sys.argv[1:]
only = {a for a in args if not a.startswith("-")}
hits, count = [], Counter()
for path in sorted(ROOT.glob("*.qml")):
    if path.name in SCENERY:
        continue
    for n, line in enumerate(path.read_text().splitlines(), 1):
        code, _, note = line.partition("//")
        if re.match(r"\s*raw: \S", note):  # "// raw: reason" is a deliberate exception
            continue
        found = [r for r, rx in RULES.items() if re.search(rx, code)]
        if any(int(v) not in SPACE for v in SPACING.findall(code)):
            found.append("spacing")
        for rule in found:
            if not only or rule in only:
                count[rule] += 1
                hits.append(f"{path.name}:{n}: {rule}: {code.strip()[:90]}")
if "--count" not in args:
    print("\n".join(hits))
print("  ".join(f"{k} {v}" for k, v in count.most_common()) or "clean")
sys.exit(bool(hits))
