#!/usr/bin/env python3
import re
import sys
from pathlib import Path

path = Path(sys.argv[1])
before = path.read_text()
text = re.sub(r"(?m)^plugin=org\.kde\.plasma\.kickoff$", "plugin=org.kde.expressive.menu", before)
if text != before:
    path.write_text(text)
    print("upgrade-panel: menu trocado")
if "org.kde.expressive.quicksettings" in text:
    sys.exit(0)


def applet(plugin):
    found = re.search(r"\[Containments\]\[(\d+)\]\[Applets\]\[(\d+)\]\n(?:[^\[\n]+\n)*?plugin=" + re.escape(plugin) + "\n", text)
    return found and found.groups()


tray = applet("org.kde.plasma.systemtray.compact") or applet("org.kde.plasma.systemtray")
clock = applet("org.kde.plasma.digitalclock")
corner = applet("org.kde.plasma.minimizeall")
if not (tray and clock and corner) or len({tray[0], clock[0], corner[0]}) != 1:
    sys.exit("upgrade-panel: a barra nao tem bandeja, relogio e botao da area de trabalho")
panel = tray[0]


def drop(number):
    return re.sub(rf"(?m)^\[Containments\]\[{panel}\]\[Applets\]\[{number}\].*\n(?:[^\[\n].*\n|\n(?!\[))*\n?", "", text)


first = max(map(int, re.findall(r"\]\[(\d+)\]", text))) + 1
text = drop(clock[1])
text = drop(corner[1])
new = {name: str(first + place) for place, name in enumerate(("quicksettings", "clock", "corner"))}
order = re.search(rf"(\[Containments\]\[{panel}\]\[General\]\n(?:[^\[\n]+\n)*?AppletOrder=)([\d;]+)", text)
rest = [number for number in order[2].split(";") if number not in (tray[1], clock[1], corner[1])]
text = text[:order.start(2)] + ";".join([*rest, new["quicksettings"], new["clock"], tray[1], new["corner"]]) + text[order.end(2):]
for name, number in new.items():
    text = text.rstrip("\n") + f"\n\n[Containments][{panel}][Applets][{number}]\nimmutability=1\nplugin=org.kde.expressive.{name}\n"
path.write_text(text)
print("upgrade-panel: barra trocada")
