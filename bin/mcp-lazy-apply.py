#!/usr/bin/env python3
"""Routes every stdio MCP server of both Claude Code accounts through mcp-lazy.py.

    mcp-lazy-apply.py [--undo]
"""
import json
import os
import shutil
import sys

HOME = os.path.expanduser("~")
PROXY = f"{HOME}/.dotfiles/bin/mcp-lazy.py"
PYTHON = "/usr/bin/python3"
CONFIGS = (f"{HOME}/.claude.json", f"{HOME}/.claude1/.claude.json")
IDLE = {"maestro": "3600", "whatsapp": "3600", "termax-chrome": "7200"}
PER_DIR = {"firebase"}
EXTRA_ARGS = {
    "playwright": [f"--config={HOME}/.dotfiles/bin/playwright-mcp.json"],
    "chrome-devtools": ["--chromeArg=--class=chrome-sessions"],
}


def idle_for(name):
    return IDLE.get(name, "600")


def wrap(name, server):
    command = shutil.which(server["command"]) or server["command"]
    flags = ["--idle", idle_for(name)]
    if name in PER_DIR:
        flags.append("--per-dir")
    return {**server, "command": PYTHON,
            "args": ["-ISE", PROXY, *flags, name, "--", command, *server.get("args", [])]}


def unwrap(server):
    command, *args = server["args"][server["args"].index("--") + 1:]
    return {**server, "command": command, "args": args}


def main():
    undo = "--undo" in sys.argv
    for path in CONFIGS:
        try:
            with open(path) as f:
                config = json.load(f)
        except (OSError, ValueError):
            continue
        changed = []
        for name, server in config.get("mcpServers", {}).items():
            if server.get("type", "stdio") != "stdio" or "command" not in server:
                continue
            if (PROXY in server.get("args", [])) == undo:
                config["mcpServers"][name] = unwrap(server) if undo else wrap(name, server)
                changed.append(name)
            if undo:
                continue
            args = config["mcpServers"][name]["args"]
            missing = [arg for arg in EXTRA_ARGS.get(name, []) if arg not in args]
            idle = args.index("--idle") + 1
            if missing or args[idle] != idle_for(name):
                args[idle] = idle_for(name)
                args.extend(missing)
                changed.append(name)
        if not changed:
            continue
        temp = f"{path}.{os.getpid()}"
        with open(os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600), "w") as f:
            json.dump(config, f, indent=2, ensure_ascii=False)
        os.replace(temp, os.path.realpath(path))
        print(f"{path}: {', '.join(changed)}", file=sys.stderr)


if __name__ == "__main__":
    main()
