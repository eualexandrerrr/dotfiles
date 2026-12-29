#!/usr/bin/env python3
# A nested KWin that quits on the session bus deactivates every KWin shortcut, Alt+Tab included.
# This listens for that call and registers the same keys again; nothing is remapped.
import os
import select
import subprocess
import sys

import dbus

SET_PRESENT = 2
WATCH = "type='method_call',interface='org.kde.KGlobalAccel',member='%s'"


def restore():
    bus = dbus.SessionBus()
    accel = dbus.Interface(bus.get_object("org.kde.kglobalaccel", "/kglobalaccel"), "org.kde.KGlobalAccel")
    actions = accel.allActionsForComponent(["kwin", "", "", ""])
    for action in actions:
        keys = accel.shortcutKeys(action)
        accel.doRegister(action)
        accel.setShortcutKeys(action, keys, dbus.UInt32(SET_PRESENT))
    print(f"{len(actions)} KWin shortcuts active", flush=True)


def watch():
    rules = [WATCH % member for member in ("setInactive", "unRegister", "unregister")]
    monitor = subprocess.Popen(["dbus-monitor", "--session", *rules], stdout=subprocess.PIPE)
    os.set_blocking(monitor.stdout.fileno(), False)
    while monitor.poll() is None:
        select.select([monitor.stdout], [], [])
        heard = monitor.stdout.read() or b""
        if b'string "kwin"' not in heard:
            continue
        # The quitting KWin sends one call per shortcut: let them all pass.
        while select.select([monitor.stdout], [], [], 1.5)[0] and monitor.stdout.read():
            pass
        try:
            restore()
        except dbus.DBusException as error:
            print(f"not restored: {error}", file=sys.stderr, flush=True)
    sys.exit(1)


if __name__ == "__main__":
    restore() if "--now" in sys.argv else watch()
