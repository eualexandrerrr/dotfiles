#!/usr/bin/env python3
import json
import os
import re
import socket
import sys

LAUNCHER = "/usr/lib/drkonqi-coredump-launcher"


def read_parts():
    channel = socket.socket(fileno=os.dup(3))
    channel.settimeout(20)
    parts = []
    try:
        while part := channel.recv(8 << 20):
            parts.append(part)
    except TimeoutError:
        pass
    channel.close()
    return parts


def from_session(crash):
    program = str(crash.get("COREDUMP_EXE", ""))
    unit = str(crash.get("COREDUMP_USER_UNIT", ""))
    return (
        os.path.basename(program) == "node"
        or "/.tmp/" in program
        or "/.worktrees/" in program
        or program.startswith("/tmp/")
        or re.fullmatch(r"run-.*\.scope", unit) is not None
    )


parts = read_parts()
try:
    crash = json.loads(b"".join(parts))
    hidden = from_session(crash)
    print(f"{crash.get('COREDUMP_EXE', '?')} {'silenciado' if hidden else 'avisado'}", file=sys.stderr, flush=True)
except ValueError as error:
    print(f"nao li a falha ({error}); sigo com o aviso normal", file=sys.stderr, flush=True)
    hidden = False

if hidden:
    sys.exit(0)

reader, writer = socket.socketpair(socket.AF_UNIX, socket.SOCK_SEQPACKET)
if os.fork() == 0:
    reader.close()
    os.close(3)
    try:
        for part in parts:
            writer.send(part)
    except OSError:
        pass
    os._exit(0)
writer.close()
os.dup2(reader.fileno(), 3)
os.execv(LAUNCHER, [LAUNCHER])
