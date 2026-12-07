#!/usr/bin/env python3
"""A Kiri dictation session for the shell's tests, never the real Kiri.

Connects to $XDG_RUNTIME_DIR/koompi-dictation.sock as `kiri voice` does (Kiri's src/ui/shell.rs), retrying for up to
30 s while the shell starts, says hello, prints the shell's answer line, writes its pid to kiri-voice.pid as Kiri does,
then sends each line it reads on stdin to the shell as it is; a line `levels N` sends N seconds of a moving level at
20 Hz, as Kiri does while it listens. Stdin closed, it hangs up, as a Kiri that quits; with --hold it stays connected
until it is killed, as a Kiri that is listening.

    kiri-standin.py [--lang en] [--state listening] [--hold] [--no-pidfile]
"""
import argparse
import json
import math
import os
import socket
import sys
import time


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--lang", default="en")
    ap.add_argument("--state", default="starting")
    ap.add_argument("--hold", action="store_true")
    ap.add_argument("--no-pidfile", action="store_true")
    args = ap.parse_args()

    runtime = os.environ.get("XDG_RUNTIME_DIR", "")
    if not runtime:
        print("no XDG_RUNTIME_DIR", file=sys.stderr)
        return 2
    path = os.path.join(runtime, "koompi-dictation.sock")
    sock = socket.socket(socket.AF_UNIX)
    for _ in range(300):
        try:
            sock.connect(path)
            break
        except OSError:
            time.sleep(0.1)
    else:
        print(f"no shell at {path}", file=sys.stderr)
        return 1
    hello = {"kiri": 1, "pid": os.getpid(), "lang": args.lang, "state": args.state}
    sock.sendall((json.dumps(hello) + "\n").encode())
    sock.settimeout(2)
    answer = b""
    try:
        while not answer.endswith(b"\n"):
            chunk = sock.recv(256)
            if not chunk:
                break
            answer += chunk
    except OSError:
        pass
    print(answer.decode().strip() or "no answer", flush=True)
    pidfile = os.path.join(runtime, "kiri-voice.pid")
    if not args.no_pidfile:
        with open(pidfile, "w") as f:
            f.write(str(os.getpid()))
    while True:
        line = sys.stdin.readline()
        if not line:
            break
        words = line.split()
        if len(words) == 2 and words[0] == "levels":
            for i in range(int(float(words[1]) * 20)):
                level = 0.5 + 0.45 * math.sin(i / 3)
                sock.sendall((json.dumps({"level": round(level, 3)}) + "\n").encode())
                time.sleep(0.05)
        elif line.strip():
            sock.sendall(line.encode())
    while args.hold:
        time.sleep(60)
    sock.close()
    if not args.no_pidfile:
        try:
            os.remove(pidfile)
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
