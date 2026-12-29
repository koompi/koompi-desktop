#!/usr/bin/env python3
"""kwin_fake_keys.py CHORD|<n>ms ...: real key presses for a nested Hyprland, typed into the headless KWin it runs in.

A chord is key names joined by "+", pressed in order and released in reverse: super+b, alt+right, shift+tab, down, 2.
300ms waits 300 ms. Keys go through KWin's org_kde_kwin_fake_input, so the nested Hyprland reads them
from its own wl_keyboard: a real keyboard to it, which fires its binds. wtype's virtual keyboard never does
(Hyprland skips binds for virtual keyboards), so a test of a bind, or of keys under a layer that holds a grab, types
here. The KWin socket is the one in XDG_RUNTIME_DIR that is not WAYLAND_DISPLAY (the nested Hyprland's) and offers
fake input; the KWin needs KWIN_WAYLAND_NO_PERMISSION_CHECKS=1, as tests/with-nested-hyprland.sh starts it.
"""
import os
import socket
import struct
import sys
import time

# evdev codes
NAMES = {
    "super": 125, "alt": 56, "shift": 42, "ctrl": 29, "tab": 15, "enter": 28, "return": 28, "esc": 1, "escape": 1,
    "space": 57, "left": 105, "right": 106, "up": 103, "down": 108, "delete": 111, "backspace": 14, "home": 102,
    "end": 107, "period": 52, "capslock": 58,
}
NAMES.update({str(n): n + 1 for n in range(1, 10)})
NAMES["0"] = 11
NAMES.update(zip("qwertyuiop", range(16, 26)))
NAMES.update(zip("asdfghjkl", range(30, 39)))
NAMES.update(zip("zxcvbnm", range(44, 51)))


def pad(n):
    return (n + 3) & ~3


def string_arg(text):
    raw = text.encode() + b"\0"
    return struct.pack("<I", len(raw)) + raw + b"\0" * (pad(len(raw)) - len(raw))


class Wire:
    def __init__(self, path):
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.connect(path)
        self.buf = b""
        self.ids = 1

    def new_id(self):
        self.ids += 1
        return self.ids

    def request(self, obj, opcode, payload=b""):
        self.sock.sendall(struct.pack("<II", obj, ((8 + len(payload)) << 16) | opcode) + payload)

    def event(self):
        while True:
            if len(self.buf) >= 8:
                obj, head = struct.unpack_from("<II", self.buf)
                size, opcode = head >> 16, head & 0xFFFF
                if len(self.buf) >= size:
                    body = self.buf[8:size]
                    self.buf = self.buf[size:]
                    if obj == 1 and opcode == 0:
                        target, code = struct.unpack_from("<II", body)
                        raise RuntimeError(f"wl_display.error on object {target}, code {code}")
                    return obj, opcode, body
            data = self.sock.recv(65536)
            if not data:
                raise ConnectionError("the compositor closed the connection")
            self.buf += data

    def roundtrip(self):
        callback = self.new_id()
        self.request(1, 0, struct.pack("<I", callback))
        events = []
        while True:
            obj, opcode, body = self.event()
            if obj == callback and opcode == 0:
                return events
            events.append((obj, opcode, body))

    def globals(self):
        registry = self.new_id()
        self.request(1, 1, struct.pack("<I", registry))
        found = {}
        for obj, opcode, body in self.roundtrip():
            if obj == registry and opcode == 0:
                name, length = struct.unpack_from("<II", body)
                interface = body[8:8 + length - 1].decode()
                (version,) = struct.unpack_from("<I", body, 8 + pad(length))
                found[interface] = (name, version)
        return registry, found


def fake_input(runtime):
    """the first compositor in the runtime dir, other than the nested one, that offers fake input"""
    nested = os.environ.get("WAYLAND_DISPLAY", "")
    for entry in sorted(os.listdir(runtime)):
        if not entry.startswith("wayland-") or entry.endswith(".lock") or entry == nested:
            continue
        try:
            wire = Wire(os.path.join(runtime, entry))
            registry, found = wire.globals()
        except OSError:
            continue
        if "org_kde_kwin_fake_input" in found:
            name, version = found["org_kde_kwin_fake_input"]
            fake = wire.new_id()
            wire.request(registry, 0, struct.pack("<I", name) + string_arg("org_kde_kwin_fake_input")
                         + struct.pack("<II", min(version, 4), fake))
            wire.request(fake, 0, string_arg("koompi tests") + string_arg("nested keyboard tests"))
            wire.roundtrip()
            return wire, fake
    sys.exit(f"no compositor offering org_kde_kwin_fake_input in {runtime}")


def main():
    runtime = os.environ["XDG_RUNTIME_DIR"]
    if os.path.realpath(runtime) == os.path.realpath(os.path.join("/run", "user", str(os.getuid()))):
        sys.exit("refusing to type into the logged-in session")
    plan = []
    for arg in sys.argv[1:]:
        if arg.endswith("ms") and arg[:-2].isdigit():
            plan.append(int(arg[:-2]))
            continue
        try:
            plan.append([NAMES[k] for k in arg.lower().split("+")])
        except KeyError as missing:
            sys.exit(f"no key named {missing}")
    wire, fake = fake_input(runtime)

    def key(code, down):
        wire.request(fake, 10, struct.pack("<II", code, 1 if down else 0))
        wire.roundtrip()
        time.sleep(0.03)

    for step in plan:
        if isinstance(step, int):
            time.sleep(step / 1000)
            continue
        for code in step:
            key(code, True)
        for code in reversed(step):
            key(code, False)
    wire.roundtrip()


if __name__ == "__main__":
    main()
