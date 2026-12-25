#!/usr/bin/env python3
"""Stdio MCP proxy: answers the handshake from a cache and only runs the real server when a
tool is called. Stops it again after some idle time.

    mcp-lazy.py [--idle SECONDS] [--per-dir] NAME -- COMMAND [ARGS...]
"""
import hashlib
import json
import os
import select
import signal
import subprocess
import sys
import threading
import time

LISTS = ("tools/list", "resources/list", "resources/templates/list", "prompts/list")
MODERN = ("server/discover", "subscriptions/listen")
INTERNAL = "mcp-lazy:"


def parse_args(argv):
    idle, per_dir = 600, False
    while argv and argv[0].startswith("--"):
        flag = argv.pop(0)
        if flag == "--idle":
            idle = int(argv.pop(0))
        elif flag == "--per-dir":
            per_dir = True
    name = argv.pop(0)
    if argv and argv[0] == "--":
        argv.pop(0)
    return idle, per_dir, name, argv


class Proxy:
    def __init__(self, idle, per_dir, name, command):
        self.idle, self.command = idle, command
        stamps = [str(os.stat(p).st_mtime_ns) for p in command if os.path.isfile(p)]
        key = "\0".join(command + stamps + ([os.getcwd()] if per_dir else []))
        base = os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache")
        digest = hashlib.sha256(key.encode()).hexdigest()[:16]
        self.path = os.path.join(base, "mcp-lazy", f"{name}-{digest}.json")
        try:
            with open(self.path) as f:
                self.cache = json.load(f)
        except (OSError, ValueError):
            self.cache = {}
        self.out = threading.Lock()
        self.state = threading.RLock()
        self.child = None
        self.ready = None
        self.init = None
        self.pending = {}
        self.internal = {}
        self.last = time.monotonic()

    def send(self, message):
        data = json.dumps(message, separators=(",", ":"), ensure_ascii=False).encode() + b"\n"
        with self.out:
            sys.stdout.buffer.write(data)
            sys.stdout.buffer.flush()

    def save(self):
        os.makedirs(os.path.dirname(self.path), exist_ok=True)
        temp = f"{self.path}.{os.getpid()}"
        with open(temp, "w") as f:
            json.dump(self.cache, f)
        os.replace(temp, self.path)

    def to_child(self, child, message):
        try:
            child.stdin.write(json.dumps(message, ensure_ascii=False).encode() + b"\n")
            child.stdin.flush()
        except (OSError, ValueError):
            pass

    def spawn(self):
        import ctypes
        libc = ctypes.CDLL(None)
        parent = os.getpid()

        def die_with_parent():
            libc.prctl(1, signal.SIGTERM)
            if os.getppid() != parent:
                os._exit(1)

        child = subprocess.Popen(self.command, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                                 start_new_session=True, preexec_fn=die_with_parent)
        self.child, self.ready = child, threading.Event()
        threading.Thread(target=self.read_child, args=(child, self.ready), daemon=True).start()
        threading.Thread(target=self.reap, args=(child,), daemon=True).start()
        return child

    def reap(self, child):
        child.wait()
        try:
            os.killpg(child.pid, signal.SIGKILL)
        except ProcessLookupError:
            pass

    def ensure(self):
        with self.state:
            if self.child and self.child.poll() is None:
                return self.child
            child, ready = self.spawn(), self.ready
        self.to_child(child, {"jsonrpc": "2.0", "id": INTERNAL + "initialize",
                              "method": "initialize", "params": self.init})
        ready.wait(120)
        self.to_child(child, {"jsonrpc": "2.0", "method": "notifications/initialized"})
        for method in LISTS:
            if method in self.cache.get("lists", {}):
                self.to_child(child, {"jsonrpc": "2.0", "id": INTERNAL + method, "method": method})
        return child

    def read_child(self, child, ready):
        for line in child.stdout:
            try:
                message = json.loads(line)
            except ValueError:
                continue
            self.last = time.monotonic()
            ident = message.get("id")
            if "method" not in message and isinstance(ident, str) and ident.startswith(INTERNAL):
                self.internal_reply(ident[len(INTERNAL):], message, ready)
                continue
            if "method" not in message:
                with self.state:
                    method = self.pending.pop(json.dumps(ident), (None, None))[0]
                self.remember(method, message)
            self.send(message)
        ready.set()
        with self.state:
            if self.child is child:
                self.child = None
            lost = [ident for ident, (_, owner) in self.pending.items() if owner is child]
            for ident in lost:
                del self.pending[ident]
        for ident in lost:
            self.send({"jsonrpc": "2.0", "id": json.loads(ident),
                       "error": {"code": -32000, "message": "MCP server stopped unexpectedly"}})

    def internal_reply(self, method, message, ready):
        if method == "initialize":
            ready.set()
            return
        result = message.get("result")
        if result and result != self.cache["lists"].get(method):
            self.cache["lists"][method] = result
            self.save()
            kind = method.split("/")[0]
            if self.cache["result"].get("capabilities", {}).get(kind, {}).get("listChanged"):
                self.send({"jsonrpc": "2.0", "method": f"notifications/{kind}/list_changed"})

    def remember(self, method, message):
        result = message.get("result")
        if result is None:
            return
        if method == "initialize":
            self.cache = {"params": self.init.get("protocolVersion"), "result": result, "lists": {}}
        elif method in LISTS and "nextCursor" not in result and self.cache:
            self.cache["lists"][method] = result
        else:
            return
        self.save()

    def handle(self, message):
        self.last = time.monotonic()
        method, ident = message.get("method"), message.get("id")
        alive = self.child and self.child.poll() is None
        if method in MODERN:
            if ident is not None:
                self.send({"jsonrpc": "2.0", "id": ident,
                           "error": {"code": -32601, "message": "Method not found"}})
            return
        if method == "initialize":
            self.init = message.get("params", {})
            if self.cache.get("params") == self.init.get("protocolVersion") and self.cache.get("lists"):
                self.send({"jsonrpc": "2.0", "id": ident, "result": self.cache["result"]})
                return
            self.cache = {}
            child = self.spawn()
        elif not alive and method and method.startswith("notifications/"):
            return
        elif not alive and method in self.cache.get("lists", {}) and not message.get("params", {}).get("cursor"):
            self.send({"jsonrpc": "2.0", "id": ident, "result": self.cache["lists"][method]})
            return
        elif not alive and method == "ping":
            self.send({"jsonrpc": "2.0", "id": ident, "result": {}})
            return
        elif not alive and not method:
            return
        else:
            child = self.ensure()
        if method and ident is not None:
            with self.state:
                self.pending[json.dumps(ident)] = (method, child)
        self.to_child(child, message)

    def stop(self):
        with self.state:
            child, self.child = self.child, None
        if not child or child.poll() is not None:
            return
        try:
            child.stdin.close()
        except OSError:
            pass
        for sig, wait in ((None, 3), (signal.SIGTERM, 3), (signal.SIGKILL, 3)):
            try:
                if sig:
                    os.killpg(child.pid, sig)
                child.wait(wait)
                break
            except subprocess.TimeoutExpired:
                continue
            except ProcessLookupError:
                break
        try:
            os.killpg(child.pid, signal.SIGTERM)
        except ProcessLookupError:
            pass

    def run(self):
        buffer = b""
        while True:
            if not select.select([0], [], [], 15)[0]:
                if self.child and not self.pending and time.monotonic() - self.last > self.idle:
                    self.stop()
                continue
            chunk = os.read(0, 1 << 16)
            if not chunk:
                break
            buffer += chunk
            *lines, buffer = buffer.split(b"\n")
            for line in lines:
                if line.strip():
                    self.handle(json.loads(line))
        self.stop()


if __name__ == "__main__":
    proxy = Proxy(*parse_args(sys.argv[1:]))
    signal.signal(signal.SIGTERM, lambda *_: (proxy.stop(), os._exit(0)))
    signal.signal(signal.SIGINT, signal.SIG_IGN)
    proxy.run()
