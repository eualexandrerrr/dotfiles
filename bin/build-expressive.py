#!/usr/bin/env python3
import json
import sys
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

symbols, codepoints, sans, mapping, icons, fonts = map(Path, sys.argv[1:7])

LABELS = {400: "Regular", 500: "Medium", 600: "SemiBold", 700: "Bold"}

codes = dict(line.split() for line in codepoints.read_text().splitlines() if line.strip())
wanted = {}
for line in mapping.read_text().splitlines():
    symbol, _, names = line.partition(":")
    for name in names.split():
        if symbol in codes:
            wanted.setdefault(name, symbol)
for name in [n for n in wanted if not n.endswith("-symbolic")]:
    wanted.setdefault(f"{name}-symbolic", wanted[name])

font = instantiateVariableFont(TTFont(symbols), {"FILL": 0, "GRAD": 0, "opsz": 24, "wght": 400})
glyphs, cmap, unit = font.getGlyphSet(), font.getBestCmap(), font["head"].unitsPerEm
paths, scale = {}, 24 / unit
for symbol in sorted(set(wanted.values())):
    pen = SVGPathPen(glyphs, ntos=lambda v: f"{v:.2f}".rstrip("0").rstrip("."))
    glyphs[cmap[int(codes[symbol], 16)]].draw(TransformPen(pen, (scale, 0, 0, -scale, 0, 24)))
    paths[symbol] = pen.getCommands()
icons.write_text(json.dumps({"names": dict(sorted(wanted.items())), "paths": paths}, indent=0) + "\n")

fonts.mkdir(parents=True, exist_ok=True)
for weight, label in LABELS.items():
    face = instantiateVariableFont(TTFont(sans), {"wght": weight, "wdth": 100, "opsz": 18, "slnt": 0, "ROND": 0})
    legacy = label in ("Regular", "Bold")
    for record in list(face["name"].names):
        if record.nameID in (1, 2, 3, 4, 6, 16, 17, 21, 22, 25):
            face["name"].removeNames(nameID=record.nameID)
    family = "Google Sans Flex"
    face["name"].setName(family if legacy else f"{family} {label}", 1, 3, 1, 0x409)
    face["name"].setName(label if legacy else "Regular", 2, 3, 1, 0x409)
    face["name"].setName(f"{family} {label}", 3, 3, 1, 0x409)
    face["name"].setName(f"{family} {label}", 4, 3, 1, 0x409)
    face["name"].setName(f"GoogleSansFlex-{label}", 6, 3, 1, 0x409)
    face["name"].setName(family, 16, 3, 1, 0x409)
    face["name"].setName(label, 17, 3, 1, 0x409)
    face["OS/2"].usWeightClass = weight
    face["OS/2"].fsSelection = (face["OS/2"].fsSelection & ~0x61) | (0x20 if weight == 700 else 0x40 if weight == 400 else 0)
    face["head"].macStyle = 1 if weight == 700 else 0
    if "STAT" in face:
        del face["STAT"]
    face.save(fonts / f"GoogleSansFlex-{label}.ttf")
print(len(wanted), "icones,", len(LABELS), "pesos de letra")
