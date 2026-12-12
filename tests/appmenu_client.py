#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
"""appmenu_client.py: a Wayland client that uses org_kde_kwin_appmenu the way Chrome does.

Prints "pid PID" and "global yes|no", then reads one command per line and answers each:
  window NAME SERVICE PATH   map a toplevel (app_id NAME) and set its appmenu address -> "mapped NAME"
  address NAME SERVICE PATH  set the address again                                   -> "done"
  release NAME               release the window's appmenu object                     -> "done"
  close NAME                 destroy the window and its surface, not its appmenu     -> "done"
Ends on EOF. Run it only against a nested compositor.
"""
import os
import socket
import struct
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from wl_virtual_pointer import Wire, pad, string_arg  # noqa: E402

SIZE = 64


class Client:
    def __init__(self, wire):
        self.wire = wire
        self.globals = {}
        self.registry = wire.new_id()
        self.configured = {}
        self.windows = {}
        wire.request(1, 1, struct.pack("<I", self.registry))
        self.roundtrip()

    def handle(self, obj, opcode, body):
        if obj == self.registry and opcode == 0:
            name, length = struct.unpack_from("<II", body)
            interface = body[8:8 + length - 1].decode()
            (version,) = struct.unpack_from("<I", body, 8 + pad(length))
            self.globals[interface] = (name, version)
        elif obj == getattr(self, "wm", None) and opcode == 0:
            self.wire.request(self.wm, 3, body[:4])
        elif obj in self.configured and opcode == 0:
            self.configured[obj] = struct.unpack_from("<I", body)[0]

    def roundtrip(self):
        for event in self.wire.roundtrip():
            self.handle(*event)

    def bind(self, interface, version):
        name, advertised = self.globals[interface]
        obj = self.wire.new_id()
        version = min(version, advertised)
        self.wire.request(self.registry, 0, struct.pack("<I", name) + string_arg(interface) + struct.pack("<II", version, obj))
        return obj

    def setup(self):
        self.compositor = self.bind("wl_compositor", 4)
        self.shm = self.bind("wl_shm", 1)
        self.wm = self.bind("xdg_wm_base", 1)
        self.manager = self.bind("org_kde_kwin_appmenu_manager", 2)
        self.roundtrip()

    def buffer(self):
        fd = os.memfd_create("appmenu-client")
        os.ftruncate(fd, SIZE * SIZE * 4)
        os.write(fd, b"\x40\x40\x40\xff" * SIZE * SIZE)
        pool = self.wire.new_id()
        header = struct.pack("<II", self.shm, ((8 + 8) << 16) | 0)
        self.wire.sock.sendmsg([header + struct.pack("<II", pool, SIZE * SIZE * 4)], [(socket.SOL_SOCKET, socket.SCM_RIGHTS, struct.pack("<i", fd))])
        os.close(fd)
        buf = self.wire.new_id()
        self.wire.request(pool, 0, struct.pack("<IiiiiI", buf, 0, SIZE, SIZE, SIZE * 4, 1))
        self.wire.request(pool, 1)
        return buf

    def window(self, name, service, path):
        new = self.wire.new_id
        surface, xdg, top, menu = new(), new(), new(), new()
        self.wire.request(self.compositor, 0, struct.pack("<I", surface))
        self.wire.request(self.wm, 2, struct.pack("<II", xdg, surface))
        self.wire.request(xdg, 1, struct.pack("<I", top))
        self.wire.request(top, 2, string_arg(name))
        self.wire.request(top, 3, string_arg(name))
        self.wire.request(self.manager, 0, struct.pack("<II", menu, surface))
        self.wire.request(menu, 0, string_arg(service) + string_arg(path))
        self.configured[xdg] = None
        self.wire.request(surface, 6)
        while self.configured[xdg] is None:
            self.handle(*self.wire.event())
        self.wire.request(xdg, 4, struct.pack("<I", self.configured[xdg]))
        self.wire.request(surface, 1, struct.pack("<Iii", self.buffer(), 0, 0))
        self.wire.request(surface, 2, struct.pack("<iiii", 0, 0, SIZE, SIZE))
        self.wire.request(surface, 6)
        self.roundtrip()
        self.windows[name] = (surface, xdg, top, menu)

    def command(self, words):
        if words[0] == "window":
            self.window(*words[1:4])
            return "mapped " + words[1]
        surface, xdg, top, menu = self.windows[words[1]]
        if words[0] == "address":
            self.wire.request(menu, 0, string_arg(words[2]) + string_arg(words[3]))
        elif words[0] == "release":
            self.wire.request(menu, 1)
        elif words[0] == "close":
            self.wire.request(top, 0)
            self.wire.request(xdg, 0)
            self.wire.request(surface, 0)
        self.roundtrip()
        return "done"


def main():
    runtime = os.environ["XDG_RUNTIME_DIR"]
    if os.path.realpath(runtime) == os.path.realpath(f"/run/user/{os.getuid()}"):
        sys.exit("refusing to open windows in the logged-in session")
    client = Client(Wire(os.path.join(runtime, os.environ["WAYLAND_DISPLAY"])))
    print(f"pid {os.getpid()}", flush=True)
    has = "org_kde_kwin_appmenu_manager" in client.globals
    print("global " + ("yes" if has else "no"), flush=True)
    if not has:
        return
    client.setup()
    for line in sys.stdin:
        words = line.split()
        if words:
            print(client.command(words), flush=True)


if __name__ == "__main__":
    main()
