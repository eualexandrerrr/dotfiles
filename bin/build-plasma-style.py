#!/usr/bin/env python3
import json
import sys
from pathlib import Path

target = Path(sys.argv[1])

PANEL = "#0f0f0f"
CARD = "#181818"
FIELD = "#242424"
RAISED = "#303030"
TOP = "#3d3d3d"
ACCENT = "#b0aeff"
ON_ACCENT = "#17153d"
SELECTED = "#34324f"
MUTED = "#8c8c8c"
GLASS = ("#0c0c0e", 0.78)
BAR = ("#0c0a10", 0.72)
CLEAR = ("#000000", 0.0)


class Sheet:
    def __init__(self):
        self.parts, self.y = [], 0

    def take(self, height):
        top = self.y
        self.y += height + 4
        return top

    def rect(self, ident, x, y, w, h, fill="#000000", opacity=0.0, extra=""):
        self.parts.append(f'<rect id="{ident}" x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" fill-opacity="{opacity}"{extra}/>')

    def hint(self, ident, w, h):
        self.rect(ident, 0, self.take(h), w, h)

    def frame(self, prefix, radius, fill, margins=None, insets=None, border=None):
        color, opacity = fill if isinstance(fill, tuple) else (fill, 1.0)
        p, r, c = prefix, radius, 8
        y = self.take(2 * r + c)
        style = f'fill="{color}" fill-opacity="{opacity}"'
        e = r + c
        corners = {
            "topleft": f"M0 {y + r}A{r} {r} 0 0 1 {r} {y}V{y + r}Z",
            "topright": f"M{e} {y}A{r} {r} 0 0 1 {e + r} {y + r}H{e}Z",
            "bottomleft": f"M0 {y + e}A{r} {r} 0 0 0 {r} {y + e + r}V{y + e}Z",
            "bottomright": f"M{e} {y + e + r}A{r} {r} 0 0 0 {e + r} {y + e}H{e}Z",
        }
        sides = {"top": (r, y, c, r), "bottom": (r, y + e, c, r), "left": (0, y + r, r, c), "right": (e, y + r, r, c),
                 "center": (r, y + r, c, c)}
        lines = {}
        if border:
            ink, alpha, w = border
            i = r - w
            lines = {
                "topleft": f"M0 {y + r}A{r} {r} 0 0 1 {r} {y}v{w}A{i} {i} 0 0 0 {w} {y + r}Z",
                "topright": f"M{e} {y}A{r} {r} 0 0 1 {e + r} {y + r}h-{w}A{i} {i} 0 0 0 {e} {y + w}Z",
                "bottomleft": f"M0 {y + e}A{r} {r} 0 0 0 {r} {y + e + r}v-{w}A{i} {i} 0 0 1 {w} {y + e}Z",
                "bottomright": f"M{e} {y + e + r}A{r} {r} 0 0 0 {e + r} {y + e}h-{w}A{i} {i} 0 0 1 {e} {y + e + r - w}Z",
                "top": f"M{r} {y}h{c}v{w}h-{c}Z", "bottom": f"M{r} {y + e + r - w}h{c}v{w}h-{c}Z",
                "left": f"M0 {y + r}h{w}v{c}h-{w}Z", "right": f"M{e + r - w} {y + r}h{w}v{c}h-{w}Z",
            }
            lines = {k: f'<path d="{d}" fill="{ink}" fill-opacity="{alpha}"/>' for k, d in lines.items()}
        for name, d in corners.items():
            self.parts.append(f'<g id="{p}{name}"><path d="{d}" {style}/>{lines.get(name, "")}</g>')
        for name, (x, top, w, h) in sides.items():
            self.parts.append(f'<g id="{p}{name}"><rect x="{x}" y="{top}" width="{w}" height="{h}" {style}/>{lines.get(name, "")}</g>')
        self.margins(p, margins, "margin")
        self.margins(p, insets, "inset")

    def inner(self, prefix, radius, fill, gap, margins=None):
        color, opacity = fill if isinstance(fill, tuple) else (fill, 1.0)
        gx, gy, r, c = *gap, radius, 8
        w, h = gx + r, gy + r
        y = self.take(2 * h + c)
        right, low = w + c, y + h + c
        shapes = {
            "topleft": (0, y, w, h, f"M{gx} {y + h}A{r} {r} 0 0 1 {w} {y + gy}V{y + h}Z"),
            "topright": (right, y, w, h, f"M{right} {y + gy}A{r} {r} 0 0 1 {right + r} {y + h}H{right}Z"),
            "bottomleft": (0, low, w, h, f"M{gx} {low}A{r} {r} 0 0 0 {w} {low + r}V{low}Z"),
            "bottomright": (right, low, w, h, f"M{right} {low + r}A{r} {r} 0 0 0 {right + r} {low}H{right}Z"),
            "top": (w, y, c, h, f"M{w} {y + gy}h{c}v{r}h-{c}Z"),
            "bottom": (w, low, c, h, f"M{w} {low}h{c}v{r}h-{c}Z"),
            "left": (0, y + h, w, c, f"M{gx} {y + h}h{r}v{c}h-{r}Z"),
            "right": (right, y + h, w, c, f"M{right} {y + h}h{r}v{c}h-{r}Z"),
            "center": (w, y + h, c, c, f"M{w} {y + h}h{c}v{c}h-{c}Z"),
        }
        for name, (x, top, width, height, d) in shapes.items():
            self.parts.append(f'<g id="{prefix}{name}"><rect x="{x}" y="{top}" width="{width}" height="{height}" fill="#000000" fill-opacity="0"/>'
                              f'<path d="{d}" fill="{color}" fill-opacity="{opacity}"/></g>')
        self.margins(prefix, margins, "margin")

    def margins(self, prefix, values, kind):
        if values is None:
            return
        left, top, right, bottom = values
        for side, value in (("left", left), ("right", right)):
            self.hint(f"{prefix}hint-{side}-{kind}", max(value, 0.001), 4)
        for side, value in (("top", top), ("bottom", bottom)):
            self.hint(f"{prefix}hint-{side}-{kind}", 4, max(value, 0.001))

    def shadow(self, size, radius, strength):
        total = size + radius
        y = self.take(2 * total + 8)
        start = radius / total
        curve = [(0, 1.0), (0.15, 0.62), (0.3, 0.36), (0.5, 0.15), (0.75, 0.03), (1, 0)]
        ring = f'<stop offset="{start:.4f}" stop-opacity="0"/>' + "".join(
            f'<stop offset="{start + (1 - start) * t:.4f}" stop-opacity="{strength * a:.4f}"/>' for t, a in curve)
        fade = "".join(f'<stop offset="{t}" stop-opacity="{strength * a:.4f}"/>' for t, a in curve)
        e = total + 8
        spots = {"topleft": (0, y, total, y + total), "topright": (e, y, e, y + total),
                 "bottomleft": (0, y + e, total, y + e), "bottomright": (e, y + e, e, y + e)}
        for name, (x, top, cx, cy) in spots.items():
            self.parts.append(f'<radialGradient id="g{name}" gradientUnits="userSpaceOnUse" cx="{cx}" cy="{cy}" r="{total}">{ring}</radialGradient>'
                              f'<rect id="shadow-{name}" x="{x}" y="{top}" width="{total}" height="{total}" fill="url(#g{name})"/>')
        edges = {"top": (total, y, 8, size, 0, y + size, 0, y), "bottom": (total, y + e + radius, 8, size, 0, y + e + radius, 0, y + e + total),
                 "left": (0, y + total, size, 8, size, 0, 0, 0), "right": (e + radius, y + total, size, 8, e + radius, 0, e + total, 0)}
        for name, (x, top, w, h, x1, y1, x2, y2) in edges.items():
            self.parts.append(f'<linearGradient id="g{name}" gradientUnits="userSpaceOnUse" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">{fade}</linearGradient>'
                              f'<rect id="shadow-{name}" x="{x}" y="{top}" width="{w}" height="{h}" fill="url(#g{name})"/>')
        self.rect("shadow-center", total, y + total, 8, 8)
        self.margins("shadow-", (size, size, size, size), "margin")

    def save(self, name):
        path = target / f"{name}.svg"
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="220" height="{self.y}" viewBox="0 0 220 {self.y}">'
                        + "".join(self.parts) + "</svg>\n")


def surface(name, radius, fills, margins, size=24, strength=0.5, insets=None):
    for folder in ("", "translucent/", "solid/", "opaque/"):
        sheet = Sheet()
        sheet.frame("", radius, fills[1] if folder in ("translucent/", "") else fills[0], margins, insets,
                    ("#ffffff", 0.09, 1) if radius else None)
        if size:
            sheet.shadow(size, radius, strength)
        sheet.save(folder + name)


def states(name, table):
    sheet = Sheet()
    for prefix, radius, fill, margins, border in table:
        sheet.frame(f"{prefix}-", radius, fill, margins, None, border)
    sheet.save(name)


ring = (ACCENT, 1, 2)
hover, press = ("#ffffff", 0.08), ("#ffffff", 0.15)

surface("dialogs/background", 28, (PANEL, GLASS), (12, 12, 12, 12))
surface("widgets/tooltip", 22, (PANEL, ("#0c0c0e", 0.86)), (6, 6, 6, 6), 16, 0.45)
surface("widgets/background", 28, (PANEL, GLASS), (16, 16, 16, 16), 0)

for folder in ("", "translucent/", "solid/", "opaque/"):
    sheet = Sheet()
    y = sheet.take(24)
    color, alpha = BAR if folder in ("", "translucent/") else (PANEL, 1.0)
    for row, v in enumerate(("top", "", "bottom")):
        for column, h in enumerate(("left", "", "right")):
            sheet.rect((v + h) or "center", column * 8, y + row * 8, 8, 8, color, alpha)
    sheet.margins("", (2, 2, 2, 2), "margin")
    sheet.margins("thick-", (4, 4, 4, 4), "margin")
    sheet.rect("thick-center", 40, y, 8, 8)
    sheet.save(folder + "widgets/panel-background")

pad = (12, 6, 12, 6)
slim = (7, 6, 7, 6)
states("widgets/button", [
    ("normal", 16, FIELD, pad, None), ("hover", 16, ("#ffffff", 0.06), pad, None),
    ("pressed", 16, SELECTED, pad, None), ("focus", 16, CLEAR, pad, ring), ("shadow", 16, CLEAR, pad, None),
    ("mask-normal", 16, "#000000", None, None),
    ("toolbutton-hover", 15, hover, slim, None), ("toolbutton-pressed", 15, SELECTED, slim, None),
    ("toolbutton-focus", 15, CLEAR, slim, ring)])
states("widgets/lineedit", [
    ("base", 15, FIELD, (12, 7, 12, 7), None), ("hover", 15, ("#ffffff", 0.05), (0, 0, 0, 0), None),
    ("focus", 15, CLEAR, (0, 0, 0, 0), ring), ("focusframe", 15, CLEAR, (0, 0, 0, 0), ring)])
states("widgets/listitem", [
    ("normal", 14, CLEAR, (8, 6, 8, 6), None), ("hover", 14, hover, None, None),
    ("pressed", 14, SELECTED, (8, 6, 8, 6), None), ("section", 14, CLEAR, (8, 6, 8, 6), None)])
states("widgets/viewitem", [
    ("normal", 14, CLEAR, None, None), ("hover", 14, hover, None, None),
    ("selected", 14, SELECTED, None, None), ("selected+hover", 14, SELECTED, None, None)])
states("widgets/menubaritem", [
    ("normal", 12, CLEAR, (8, 4, 8, 4), None), ("hover", 12, hover, (8, 4, 8, 4), None),
    ("pressed", 12, SELECTED, (8, 4, 8, 4), None)])
states("widgets/frame", [
    ("plain", 18, CARD, (8, 8, 8, 8), None), ("raised", 18, CARD, (8, 8, 8, 8), None),
    ("sunken", 18, CARD, (8, 8, 8, 8), None)])
states("widgets/pager", [
    ("normal", 8, ("#ffffff", 0.08), None, None), ("hover", 8, ("#ffffff", 0.16), None, None),
    ("active", 8, SELECTED, None, None)])
states("widgets/bar_meter_horizontal", [
    ("bar-inactive", 4, TOP, None, None), ("bar-active", 4, ACCENT, None, None)])
states("widgets/bar_meter_vertical", [
    ("bar-inactive", 4, TOP, None, None), ("bar-active", 4, ACCENT, None, None)])

sheet = Sheet()
for side in ("header", "footer"):
    sheet.frame(f"{side}-", 4, CLEAR)
sheet.margins("", (0, 0, 0, 0), "margin")
sheet.save("widgets/plasmoidheading")

sheet = Sheet()
sheet.frame("", 16, CARD, (4, 4, 4, 4))
sheet.save("widgets/toolbar")

sheet = Sheet()
looks = {"normal": ("#ffffff", 0.0), "minimized": ("#ffffff", 0.0), "hover": ("#ffffff", 0.0), "focus": (SELECTED, 0.9),
         "focus-hover": (SELECTED, 0.9),
         "attention": ("#8f1420", 0.85), "progress": ("#b0aeff", 0.3)}
for side in ("", "north-", "south-", "east-", "west-"):
    for state, fill in looks.items():
        sheet.inner(f"{side}{state}-", 12, fill, (3, 5), (3, 3, 3, 3) if state == "normal" else None)
sheet.save("widgets/tasks")

sheet = Sheet()
for side in ("north", "south", "east", "west"):
    sheet.inner(f"{side}-active-tab-", 12, SELECTED, (2, 6), (10, 6, 10, 6))
sheet.save("widgets/tabbar")

sheet = Sheet()
sheet.rect("horizontal-line", 0, sheet.take(1), 16, 1, "#ffffff", 0.08)
sheet.rect("vertical-line", 0, sheet.take(16), 1, 16, "#ffffff", 0.08)
sheet.save("widgets/line")

sheet = Sheet()
for name in ("background-horizontal", "background-vertical"):
    sheet.frame(f"{name}-", 3, CLEAR)
sheet.frame("slider-", 3, ("#ffffff", 0.24))
sheet.frame("mouseover-slider-", 3, ("#ffffff", 0.45))
sheet.hint("hint-scrollbar-size", 6, 6)
sheet.save("widgets/scrollbar")

sheet = Sheet()
sheet.frame("groove-", 6, SELECTED)
sheet.frame("groove-highlight-", 6, ACCENT)
for side in ("horizontal", "vertical"):
    for state, color in (("handle", ACCENT), ("hover", "#c1bfff"), ("focus", "#dddcff")):
        y = sheet.take(20)
        sheet.parts.append(f'<g id="{side}-slider-{state}"><circle cx="10" cy="{y + 10}" r="10" fill="{PANEL}"/>'
                           f'<circle cx="10" cy="{y + 10}" r="7" fill="{color}"/></g>')
    sheet.rect(f"{side}-slider-shadow", 0, sheet.take(20), 20, 20)
sheet.hint("hint-handle-size", 20, 20)
sheet.save("widgets/slider")

sheet = Sheet()
for state, color in (("inactive", TOP), ("active", ACCENT)):
    y = sheet.take(24)
    sheet.parts.append(f'<path id="{state}-left" d="M12 {y}A12 12 0 0 0 12 {y + 24}Z" fill="{color}"/>'
                       f'<rect id="{state}-center" x="12" y="{y}" width="8" height="24" fill="{color}"/>'
                       f'<path id="{state}-right" d="M20 {y}A12 12 0 0 1 20 {y + 24}Z" fill="{color}"/>')
for name, color in (("handle", "#f3f3f3"), ("handle-hover", "#ffffff"), ("handle-focus", "#dddcff"), ("handle-pressed", "#dddcff")):
    y = sheet.take(24)
    sheet.parts.append(f'<g id="{name}"><rect y="{y}" width="24" height="24" fill-opacity="0"/><circle cx="12" cy="{y + 12}" r="8" fill="{color}"/></g>')
sheet.rect("handle-shadow", 0, sheet.take(24), 24, 24)
sheet.hint("hint-bar-size", 44, 24)
sheet.save("widgets/switch")

sheet = Sheet()
y = sheet.take(16)
sheet.parts.append(f'<g id="checkbox"><rect y="{y}" width="16" height="16" rx="4" fill="{ACCENT}"/>'
                   f'<path d="M4 {y + 8.4}l2.7 2.7L12.2 {y + 5.4}" fill="none" stroke="{ON_ACCENT}" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"/></g>'
                   f'<g id="radiobutton"><circle cx="28" cy="{y + 8}" r="8" fill="{ACCENT}"/><circle cx="28" cy="{y + 8}" r="3.4" fill="{ON_ACCENT}"/></g>')
sheet.save("widgets/checkmarks")

sheet = Sheet()
y = sheet.take(20)
for index, (name, color) in enumerate((("normal", FIELD), ("hover", RAISED), ("pressed", SELECTED), ("focus", RAISED), ("checked", ACCENT))):
    sheet.parts.append(f'<circle id="{name}" cx="{10 + index * 24}" cy="{y + 10}" r="8" fill="{color}" stroke="{MUTED if name != "checked" else ACCENT}" stroke-width="2"/>')
sheet.rect("shadow", 130, y, 20, 20)
sheet.hint("hint-size", 20, 20)
sheet.save("widgets/radiobutton")

sheet = Sheet()
for size in (0, 16, 22, 24, 32):
    prefix = f"{size}-{size}-" if size else ""
    side = size or 48
    for state, (color, alpha) in {"normal": (FIELD, 1), "hover": (RAISED, 1), "pressed": (SELECTED, 1), "focus": (RAISED, 1)}.items():
        y = sheet.take(side)
        sheet.parts.append(f'<circle id="{prefix}{state}" cx="{side / 2}" cy="{y + side / 2}" r="{side / 2}" fill="{color}" fill-opacity="{alpha}"/>')
sheet.save("widgets/actionbutton")

sheet = Sheet()
y = sheet.take(30)
sheet.parts.append(f'<g id="event"><rect y="{y}" width="30" height="30" fill-opacity="0"/><circle cx="15" cy="{y + 26}" r="2" fill="{ACCENT}"/></g>')
sheet.save("widgets/calendar")

(target / "metadata.json").write_text(json.dumps({
    "KPlugin": {"Id": target.name, "Name": "Expressive", "Description": "Material 3 Expressive on black",
                "License": "GPL-3.0-or-later", "Version": "1.0"},
    "X-Plasma-API": "5.0"}, indent=4) + "\n")
(target / "plasmarc").write_text("[AdaptiveTransparency]\nenabled=false\n\n[BlurBehindEffect]\nenabled=true\n\n[ContrastEffect]\nenabled=false\n")
