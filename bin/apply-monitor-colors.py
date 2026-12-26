#!/usr/bin/env python3
import colorsys
import json
import os
import re
import subprocess
from pathlib import Path

STOCK = Path("/usr/share/plasma-systemmonitor")
TARGET = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "plasma-systemmonitor"
MARK = "# expressive-colors"
SERIES = ["176,174,255", "127,209,199", "224,163,200", "214,196,140", "150,190,240", "190,190,190"]

try:
    listed = subprocess.run(["kstatsviewer", "--list"], capture_output=True, text=True, timeout=15).stdout
except (OSError, subprocess.TimeoutExpired):
    listed = ""
known = [line.split()[0] for line in listed.splitlines() if line.strip()]


def palette(count):
    if count <= len(SERIES):
        return SERIES[:count]
    tones = []
    for index in range(count):
        parts = colorsys.hls_to_rgb(0.671 + 0.2 * index / count, 0.62 + 0.24 * (index % 4) / 3, 0.75)
        tones.append(",".join(str(round(part * 255)) for part in parts))
    return tones


def tones(page, sensors):
    if page == "history.page":
        return palette(len(sensors))
    return ["140,140,140" if sensor.startswith("network/") else SERIES[0] for sensor in sensors]


def expand(pattern):
    if re.fullmatch(r"[\w/]+", pattern):
        return [pattern]
    return sorted((name for name in known if re.fullmatch(pattern, name)), key=lambda name: [int(part) if part.isdigit() else part for part in re.split(r"(\d+)", name)])


for name in ("overview.page", "history.page"):
    source, target = STOCK / name, TARGET / name
    if not source.is_file() or (target.is_file() and MARK not in target.read_text()):
        continue
    text = source.read_text().rstrip("\n") + "\n"
    groups = ""
    for face, body in re.findall(r"^\[(Face-\d+)\]\[Sensors\]\n((?:[^\[\n].*\n)*)", text, re.M):
        ids = re.search(r"^highPrioritySensorIds=(.*)$", body, re.M)
        if not ids:
            continue
        patterns = json.loads(ids[1].replace("\\\\", "\\"))
        sensors = [sensor for pattern in patterns for sensor in expand(pattern)]
        if sensors:
            groups += f"\n[{face}][SensorColors]\n" + "".join(f"{sensor}={color}\n" for sensor, color in zip(sensors, tones(name, sensors)))
    TARGET.mkdir(parents=True, exist_ok=True)
    target.write_text(f"{MARK}\n{text}{groups}")
    print(f"cores do Monitor do sistema: {name}")
