#!/usr/bin/env python3
import json
import sys
from pathlib import Path

source, icons = Path(sys.argv[1]), Path(sys.argv[2])
STYLE = '<style id="current-color-scheme" type="text/css">.ColorScheme-Text{color:#f3f3f3}</style>'
COLORED = {
    "folder", "user-home", "user-desktop", "folder-documents", "folder-download", "folder-downloads",
    "folder-music", "folder-pictures", "folder-videos", "folder-open", "folder-tag", "folder-location",
    "folder-cloud", "text-plain", "text-x-script", "image-x-generic", "audio-x-generic", "video-x-generic",
    "x-office-document", "package-x-generic", "folder-zip", "utilities-terminal", "systemsettings",
    "utilities-system-monitor", "plasmadiscover", "internet-web-browser", "kinfocenter", "computer",
    "krunner", "user", "hwinfo", "krdc", "krfb",
}

data = json.loads(source.read_text())
folder = icons / "scalable" / "actions"
folder.mkdir(parents=True, exist_ok=True)
for name, symbol in data["names"].items():
    if name not in COLORED:
        (folder / f"{name}.svg").write_text(
            f'<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24">{STYLE}'
            f'<path class="ColorScheme-Text" fill="currentColor" d="{data["paths"][symbol]}"/></svg>\n')

(icons / "index.theme").write_text(
    "[Icon Theme]\nName=Expressive\nComment=Material Symbols Rounded over the Windows 11 icons\n"
    "Inherits=Win11-dark,breeze-dark,hicolor\nExample=folder\nFollowsColorScheme=true\nKDE-Extensions=.svg\n"
    "DesktopDefault=48\nToolbarDefault=22\nMainToolbarDefault=22\nSmallDefault=16\nPanelDefault=48\nDialogDefault=32\n"
    "Directories=scalable/actions\n\n"
    "[scalable/actions]\nSize=24\nMinSize=8\nMaxSize=512\nContext=Actions\nType=Scalable\n")
