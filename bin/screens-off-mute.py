#!/usr/bin/env python3
import fcntl
import glob
import json
import os
import signal
import subprocess
import sys
import time

STATE = os.path.expanduser("~/.local/state/dotfiles/screens-off-mute.json")
DRM = os.environ.get("DRM_DIR", "/sys/class/drm")
I2C_SLAVE = 0x0703
DDC_ADDRESS = 0x37
EDID_ADDRESS = 0x50
POWER_QUERY = bytes([0x51, 0x82, 0x01, 0xD6, 0x6E ^ 0x51 ^ 0x82 ^ 0x01 ^ 0xD6])
SILENT_LIMIT = 3


def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


def lit_connectors():
    return [
        c
        for c in sorted(glob.glob(f"{DRM}/card*-*"))
        if read(f"{c}/status") == "connected" and read(f"{c}/enabled") == "enabled" and read(f"{c}/dpms") == "On"
    ]


def edid_of_bus(bus):
    try:
        fd = os.open(f"/dev/{bus}", os.O_RDWR)
    except OSError:
        return b""
    try:
        fcntl.ioctl(fd, I2C_SLAVE, EDID_ADDRESS)
        os.write(fd, b"\0")
        return os.read(fd, 128)
    except OSError:
        return b""
    finally:
        os.close(fd)


def bus_of(connector):
    try:
        with open(f"{connector}/edid", "rb") as f:
            edid = f.read(128)
    except OSError:
        return None
    if not edid:
        return None
    for adapter in sorted(glob.glob("/sys/bus/i2c/devices/i2c-*")):
        if "nvidia" in read(f"{adapter}/name").lower() and edid_of_bus(os.path.basename(adapter)) == edid:
            return os.path.basename(adapter)
    return None


def power_mode(bus):
    try:
        fd = os.open(f"/dev/{bus}", os.O_RDWR)
    except OSError:
        return None
    try:
        fcntl.ioctl(fd, I2C_SLAVE, DDC_ADDRESS)
        os.write(fd, POWER_QUERY)
        time.sleep(0.06)
        r = os.read(fd, 11)
    except OSError:
        return None
    finally:
        os.close(fd)
    if len(r) < 11 or r[2] != 0x02 or r[3] != 0 or r[4] != 0xD6:
        return None
    return r[9]


class Screens:
    def __init__(self):
        self.answered = set()
        self.silent = {}
        self.bus = {}

    def powered(self, connector):
        bus = self.bus.get(connector) or bus_of(connector)
        self.bus[connector] = bus
        if not bus:
            return True
        mode = power_mode(bus)
        if mode is not None:
            self.answered.add(connector)
            self.silent[connector] = 0
            return mode in (0, 1)
        if connector not in self.answered:
            return True
        self.silent[connector] = self.silent.get(connector, 0) + 1
        return self.silent[connector] < SILENT_LIMIT

    def any_on(self, lit):
        return any([self.powered(c) for c in lit])


def pactl(*args):
    return subprocess.run(["pactl", *args], capture_output=True, text=True, timeout=5)


def sinks():
    r = pactl("-f", "json", "list", "sinks")
    try:
        return {s["name"]: s["mute"] for s in json.loads(r.stdout)}
    except (ValueError, KeyError):
        return {}


class Sound:
    def __init__(self):
        try:
            with open(STATE) as f:
                self.ours = set(json.load(f))
        except (OSError, ValueError):
            self.ours = set()
        self.seen = set(self.ours)

    def save(self):
        os.makedirs(os.path.dirname(STATE), exist_ok=True)
        with open(f"{STATE}.tmp", "w") as f:
            json.dump(sorted(self.ours), f)
        os.replace(f"{STATE}.tmp", STATE)

    def mute(self):
        now = sinks()
        fresh = [n for n, muted in now.items() if n not in self.seen and not muted]
        self.seen |= set(now)
        if fresh:
            self.ours |= set(fresh)
            self.save()
            for n in fresh:
                pactl("set-sink-mute", n, "1")

    def unmute(self):
        self.seen.clear()
        if not self.ours:
            return
        back = [n for n in sinks() if n in self.ours]
        for n in back:
            pactl("set-sink-mute", n, "0")
        if back:
            self.ours -= set(back)
            self.save()


def main():
    screens, sound = Screens(), Sound()
    on, lit_before, next_ask, next_sound = None, None, 0.0, 0.0

    def leave(*_):
        sound.unmute()
        sys.exit(0)

    signal.signal(signal.SIGTERM, leave)
    signal.signal(signal.SIGINT, leave)
    while True:
        lit = lit_connectors()
        clock = time.monotonic()
        if lit != lit_before or clock >= next_ask or not lit:
            now = screens.any_on(lit)
            doubtful = any(screens.silent.get(c) for c in lit)
            next_ask = clock + (0.5 if doubtful or not now else 3 if len(lit) == 1 else 30)
            lit_before = lit
            if now != on:
                on, next_sound = now, 0.0
                print("screens on, sound back" if on else "screens off, sound muted", [os.path.basename(c) for c in lit], flush=True)
        if clock >= next_sound:
            next_sound = clock + (1 if sound.ours else 3)
            try:
                sound.unmute() if on else sound.mute()
            except (OSError, subprocess.SubprocessError) as e:
                print(e, flush=True)
        time.sleep(1 if on else 0.3)


if __name__ == "__main__":
    main()
