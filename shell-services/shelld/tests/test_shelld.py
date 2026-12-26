#!/usr/bin/env python3
"""Conformance suite for the koompi-shelld NDJSON protocol.

PROTOCOL.md, not the Rust, is the contract. SHELLD points this at the binary under test.

It runs against the live system bus, because a fake that answers the daemon's own
assumptions proves nothing about NetworkManager or UPower. It is read-only against the
seat by construction:

  - it never enables or disables the radio, never scans, never connects and never
    disconnects,
  - the one write it makes is the charge threshold set to the value the daemon has just
    reported for it, so the write path is exercised and the pack is left as it was,
  - `connect` is only ever sent to an object path that cannot exist, to prove the
    refusal, and is refused before NetworkManager is asked anything. The same holds for
    the bluetooth device commands,
  - it never moves a panel and never powers a radio: `set_brightness` is only sent to a
    panel id no backend answers to.

`mpris` is the exception, because it reads the session bus and a player started on the
live one would turn up in the desktop's own media controls. Its cases rerun this file
under `dbus-run-session` with tests/private-bus.conf beside the fixture player in
mpris_player.py, and never see the live session bus. `lyrics` follows `mpris`, so its
cases run there too.

Nothing here reaches the network. Every daemon runs with KOOMPI_LYRICS_FETCH set to
`false`, or to a stub that records its arguments and prints a canned answer, and with
XDG_CACHE_HOME in a directory of its own that goes when it closes.

Run: SHELLD=./target/debug/koompi-shelld python3 shelld/tests/test_shelld.py
"""

import json
import os
import select
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
import urllib.parse

HERE = os.path.dirname(os.path.abspath(__file__))
SHELLD = os.environ.get(
    "SHELLD", os.path.join(HERE, "..", "..", "target", "debug", "koompi-shelld")
)
PRIVATE_BUS_CONF = os.path.join(HERE, "..", "..", "..", "tests", "private-bus.conf")
PLAYER_FIXTURE = os.path.join(HERE, "mpris_player.py")
FIXTURE_BUS = "org.mpris.MediaPlayer2.fixture"

failures = []


def check(condition, message):
    if condition:
        print("  ok   %s" % message)
    else:
        print("  FAIL %s" % message)
        failures.append(message)


class Daemon:
    """One koompi-shelld, with every line it has written so far."""

    def __init__(self, under=(), **env):
        self.lines = []
        self.lock = threading.Lock()
        self.cache = tempfile.mkdtemp(prefix="shelld-cache-")
        self.proc = subprocess.Popen(
            [*under, SHELLD],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
            env={**os.environ, "KOOMPI_LYRICS_FETCH": "false", "XDG_CACHE_HOME": self.cache, **env},
        )
        self.reader = threading.Thread(target=self._read, daemon=True)
        self.reader.start()

    def _read(self):
        for line in self.proc.stdout:
            line = line.strip()
            if not line:
                continue
            with self.lock:
                self.lines.append(json.loads(line))

    def send(self, **message):
        self.proc.stdin.write(json.dumps(message) + "\n")
        self.proc.stdin.flush()

    def seen(self):
        with self.lock:
            return list(self.lines)

    def wait_for(self, predicate, timeout=15.0):
        """The first message matching, or None. Returns the whole log's index too."""
        deadline = time.time() + timeout
        while time.time() < deadline:
            for index, message in enumerate(self.seen()):
                if predicate(message):
                    return index, message
            time.sleep(0.05)
        return None, None

    def reply_to(self, request_id, timeout=15.0):
        return self.wait_for(
            lambda m: m.get("type") == "reply" and m.get("id") == request_id, timeout
        )[1]

    def close(self):
        try:
            self.proc.stdin.close()
        except (BrokenPipeError, ValueError):
            pass
        try:
            return self.proc.wait(timeout=10)
        except subprocess.TimeoutExpired:
            self.proc.kill()
            self.proc.wait()
            return None
        finally:
            shutil.rmtree(self.cache, ignore_errors=True)


def is_state(service):
    return lambda m: m.get("type") == "state" and m.get("service") == service


def is_start(service):
    """A state or an unavailable: both are a legitimate answer to a subscribe."""
    return lambda m: m.get("service") == service and m.get("type") in (
        "state",
        "unavailable",
    )


def test_hello_is_first_and_nothing_follows_it_unasked():
    daemon = Daemon()
    _, hello = daemon.wait_for(lambda m: m.get("type") == "hello", timeout=10)
    check(hello is not None, "hello is emitted")
    if hello:
        check(daemon.seen()[0] is hello, "hello is the first line")
        check(hello.get("protocol") == 1, "protocol is 1")
        check(hello.get("daemon") == "koompi-shelld", "daemon names itself")
        check(
            set(hello.get("services", [])) >= {"hyprland", "network", "power", "brightness", "bluetooth"},
            "hello advertises hyprland, network and power",
        )

    time.sleep(2.0)
    check(
        len(daemon.seen()) == 1,
        "nothing is emitted before a subscribe (saw %d lines)" % len(daemon.seen()),
    )

    daemon.send(cmd="ping", id=1)
    check(daemon.reply_to(1, timeout=5) is not None, "ping is answered")
    check(
        len([m for m in daemon.seen() if m.get("type") == "state"]) == 0,
        "a ping still starts no service",
    )
    daemon.close()


def test_subscribe_emits_state_before_its_reply():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=10, services=["network", "power"])

    reply = daemon.reply_to(10, timeout=25)
    check(reply is not None and reply.get("ok") is True, "subscribe is accepted")

    log = daemon.seen()
    reply_at = next(
        i for i, m in enumerate(log) if m.get("type") == "reply" and m.get("id") == 10
    )
    for service in ("network", "power"):
        starts = [
            i for i, m in enumerate(log[:reply_at]) if is_start(service)(log[i])
        ]
        check(
            len(starts) >= 1,
            "%s answered the subscribe before the reply landed" % service,
        )

    for service in ("network", "power"):
        _, first = daemon.wait_for(is_state(service), timeout=1)
        if first is not None:
            check(first.get("serial") == 1, "%s serial starts at 1" % service)
    daemon.close()


def test_subscribing_twice_re_emits_rather_than_going_quiet():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=15, services=["power"])
    check(daemon.reply_to(15, timeout=25) is not None, "power subscribed")

    before = len(daemon.seen())
    daemon.send(cmd="subscribe", id=16, services=["power"])
    reply = daemon.reply_to(16, timeout=15)
    check(reply is not None and reply.get("ok") is True, "the second subscribe is accepted")

    tail = daemon.seen()[before:]
    states = [i for i, m in enumerate(tail) if is_start("power")(m)]
    replies = [i for i, m in enumerate(tail) if m.get("id") == 16]
    check(len(states) >= 1, "subscribing again re-emits the state")
    if states and replies:
        check(states[0] < replies[0], "the re-emitted state still precedes the reply")
    daemon.close()


def test_get_state_re_emits_before_replying_and_serial_advances():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=20, services=["power"])
    check(daemon.reply_to(20, timeout=25) is not None, "power subscribed")

    before = len(daemon.seen())
    daemon.send(cmd="get_state", id=21, service="power")
    reply = daemon.reply_to(21, timeout=10)
    check(reply is not None and reply.get("ok") is True, "get_state is accepted")

    after = daemon.seen()
    tail = after[before:]
    states = [m for m in tail if is_state("power")(m)]
    replies = [i for i, m in enumerate(tail) if m.get("id") == 21]
    check(len(states) >= 1, "get_state produced a state")
    if states and replies:
        state_at = next(i for i, m in enumerate(tail) if is_state("power")(m))
        check(state_at < replies[0], "the state comes before the reply")
        check(states[0]["serial"] > 1, "serial advanced past the subscribe's snapshot")
    daemon.close()


def test_the_error_codes_are_the_ones_the_document_names():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=30, services=["power"])
    daemon.reply_to(30, timeout=25)

    cases = [
        (31, dict(cmd="get_state", service="teapot"), "unknown_service"),
        (32, dict(cmd="request_scan", service="network"), "not_subscribed"),
        (33, dict(cmd="nonsense", service="power"), "unknown_command"),
        (34, dict(cmd="set_profile", service="power"), "bad_request"),
        (
            35,
            dict(cmd="set_charge_threshold_enabled", service="power", enabled="yes"),
            "bad_request",
        ),
    ]
    for request_id, message, want in cases:
        daemon.send(id=request_id, **message)
        reply = daemon.reply_to(request_id, timeout=10)
        got = reply.get("error") if reply else None
        check(got == want, "%s answers %s (got %s)" % (message["cmd"], want, got))

    daemon.proc.stdin.write("this is not json\n")
    daemon.proc.stdin.write("\n")
    daemon.proc.stdin.flush()
    _, malformed = daemon.wait_for(
        lambda m: m.get("type") == "reply" and m.get("error") == "malformed", timeout=10
    )
    check(malformed is not None, "an unreadable line answers malformed")
    check(
        len(
            [
                m
                for m in daemon.seen()
                if m.get("type") == "reply" and m.get("error") == "malformed"
            ]
        )
        == 1,
        "a blank line draws no reply",
    )
    daemon.close()


def test_an_access_point_that_is_not_in_the_snapshot_is_refused():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=40, services=["network"])
    daemon.reply_to(40, timeout=25)

    _, state = daemon.wait_for(is_state("network"), timeout=5)
    if state is None:
        print("  skip no network state; NetworkManager did not answer")
        daemon.close()
        return

    daemon.send(
        cmd="connect",
        id=41,
        service="network",
        path="/org/freedesktop/NetworkManager/AccessPoint/nonexistent",
    )
    reply = daemon.reply_to(41, timeout=10)
    check(
        reply is not None and reply.get("error") == "unknown_access_point",
        "a stale access point path is refused, not connected to",
    )
    daemon.close()


def test_the_network_state_carries_what_the_qml_binds_to():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=50, services=["network"])
    daemon.reply_to(50, timeout=25)
    _, message = daemon.wait_for(is_state("network"), timeout=5)
    if message is None:
        print("  skip no network state; NetworkManager did not answer")
        daemon.close()
        return

    state = message["state"]
    for field in (
        "ethernet",
        "connected",
        "network_name",
        "network_strength",
        "captive_portal",
    ):
        check(field in state, "network state carries %s" % field)

    wifi = state["wifi"]
    check(
        state["connected"]
        == (state["ethernet"] or (wifi["enabled"] and wifi["status"] == "connected")),
        "connected is the ethernet link or a connected wifi",
    )

    for ap in wifi["networks_by_ssid"]:
        try:
            name = bytes.fromhex(ap["ssid_hex"]).decode("utf-8")
        except UnicodeDecodeError:
            continue
        check(name == ap["ssid"], "ssid_hex decodes to ssid for %r" % ap["ssid"])
        break
    else:
        if wifi["networks_by_ssid"]:
            print("  skip every ssid in range is non-utf8")

    hexes = [ap["ssid_hex"] for ap in wifi["networks_by_ssid"]]
    check(len(hexes) == len(set(hexes)), "networks_by_ssid holds one row per ssid")
    daemon.close()


def test_the_charge_threshold_write_path_answers_without_moving_the_pack():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=60, services=["power"])
    daemon.reply_to(60, timeout=25)
    _, message = daemon.wait_for(is_state("power"), timeout=5)
    if message is None:
        print("  skip no power state; UPower did not answer")
        daemon.close()
        return

    primary = message["state"].get("primary")
    if not primary:
        print("  skip this seat has no battery")
        daemon.close()
        return

    threshold = primary["threshold"]
    for field in ("supported", "enabled", "start", "end"):
        check(field in threshold, "the threshold carries %s" % field)

    if not threshold["supported"]:
        print("  skip this pack has no charge threshold to write")
        daemon.close()
        return

    # the value it already holds: the write is proven, the pack is not touched
    daemon.send(
        cmd="set_charge_threshold_enabled",
        id=61,
        service="power",
        enabled=threshold["enabled"],
    )
    reply = daemon.reply_to(61, timeout=15)
    check(
        reply is not None and reply.get("ok") is True,
        "writing the threshold back to its current value is accepted",
    )
    daemon.close()


def test_the_hyprland_state_is_the_compositors_own_json():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=90, services=["hyprland"])
    daemon.reply_to(90, timeout=25)
    _, message = daemon.wait_for(is_state("hyprland"), timeout=10)
    if message is None:
        print("  skip no hyprland state; no compositor on this seat")
        daemon.close()
        return

    state = message["state"]
    for field in (
        "windows",
        "workspaces_numbered",
        "active_workspace",
        "active_window",
        "monitors",
        "layers",
    ):
        check(field in state, "hyprland state carries %s" % field)

    numbered = [ws["id"] for ws in state["workspaces_numbered"]]
    check(
        all(1 <= i <= 100 for i in numbered),
        "workspaces_numbered holds only ids the bar draws (got %s)" % numbered,
    )

    # the port is meant to be invisible to a consumer that was reading hyprctl -j
    if state["windows"]:
        window = state["windows"][0]
        for field in ("address", "workspace", "size", "at", "class", "initialClass", "pid"):
            check(field in window, "a client carries hyprctl's %s" % field)
        check(
            isinstance(window["workspace"], dict) and "id" in window["workspace"],
            "a client's workspace is the {id, name} object hyprctl prints",
        )
    else:
        print("  skip no windows open to check the client shape against")

    if state["monitors"]:
        monitor = state["monitors"][0]
        for field in ("name", "activeWorkspace", "refreshRate", "reserved", "transform"):
            check(field in monitor, "a monitor carries hyprctl's %s" % field)

    daemon.send(cmd="dispatch", id=91, service="hyprland", args="killactive")
    reply = daemon.reply_to(91, timeout=10)
    check(
        reply is not None and reply.get("error") == "unknown_command",
        "hyprland is read-only: a dispatch is refused rather than run",
    )
    daemon.close()


class StubCompositor:
    """A Hyprland instance directory of its own, both sockets, answering from the crate's
    captured fixtures until `broken` makes `j/clients` answer with what is not JSON."""

    FIXTURES = os.path.join(HERE, "..", "..", "hyprland", "tests", "fixtures")
    REPLIES = {
        "j/clients": "clients.json",
        "j/workspaces": "workspaces.json",
        "j/activeworkspace": "activeworkspace.json",
        "j/activewindow": "activewindow.json",
        "j/monitors": "monitors.json",
        "j/layers": "layers.json",
        "j/devices": "devices.json",
        "binds": "binds.txt",
    }

    def __init__(self):
        # under /tmp: a socket path has to fit in 108 bytes
        self.runtime = tempfile.mkdtemp(prefix="shelld-hypr-", dir="/tmp")
        instance = os.path.join(self.runtime, "hypr", "stub")
        os.makedirs(instance)
        self.broken = False
        self.events = None
        self.subscribers = 0
        self.servers = [
            self._listen(os.path.join(instance, ".socket.sock"), self._answer),
            self._listen(os.path.join(instance, ".socket2.sock"), self._hold),
        ]

    def env(self):
        return {"HYPRLAND_INSTANCE_SIGNATURE": "stub", "XDG_RUNTIME_DIR": self.runtime}

    def _listen(self, path, handle):
        server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        server.bind(path)
        server.listen(16)

        def loop():
            while True:
                try:
                    conn, _ = server.accept()
                except OSError:
                    return
                handle(conn)

        threading.Thread(target=loop, daemon=True).start()
        return server

    def _answer(self, conn):
        with conn:
            request = b""
            while True:
                chunk = conn.recv(4096)
                if not chunk:
                    break
                request += chunk
            command = request.decode().strip()
            reply = ""
            if command == "j/clients" and self.broken:
                reply = "not json"
            elif command in self.REPLIES:
                with open(os.path.join(self.FIXTURES, self.REPLIES[command])) as f:
                    reply = f.read()
            conn.sendall(reply.encode())

    def _hold(self, conn):
        self.subscribers += 1
        self.events = conn

    def post(self, line):
        self.events.sendall((line + "\n").encode())

    def close(self):
        for server in self.servers:
            server.close()
        if self.events is not None:
            self.events.close()
        shutil.rmtree(self.runtime, ignore_errors=True)


def test_a_compositor_that_stops_making_sense_is_an_outage_that_says_why():
    """The crate dropped the error that ended its session, so the outage only said that
    hyprland stopped answering. Against a stub compositor, never the live one."""
    compositor = StubCompositor()
    daemon = Daemon(**compositor.env())
    try:
        daemon.send(cmd="subscribe", id=92, services=["hyprland"])
        _, state = daemon.wait_for(is_state("hyprland"), timeout=10)
        check(state is not None, "the stub compositor's state arrives")
        if state is None:
            return
        compositor.broken = True
        compositor.post("openwindow>>55946b5f3910,1,kitty,kitty")
        _, outage = daemon.wait_for(
            lambda m: m.get("type") == "unavailable" and m.get("service") == "hyprland",
            timeout=10,
        )
        message = (outage or {}).get("message", "")
        check(
            "j/clients" in message,
            "the outage names the query that failed and why (got %r)" % message,
        )
    finally:
        daemon.close()
        compositor.close()


def test_the_brightness_state_is_a_fraction_of_the_panels_own_units():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=100, services=["brightness"])
    daemon.reply_to(100, timeout=25)
    _, message = daemon.wait_for(is_state("brightness"), timeout=5)
    if message is None:
        print("  skip no brightness state")
        daemon.close()
        return

    panels = message["state"]["panels"]
    check("panels" in message["state"], "brightness state carries panels")
    for panel in panels:
        for field in ("id", "connector", "backend", "brightness", "raw_max"):
            check(field in panel, "panel %s carries %s" % (panel.get("id"), field))
        check(
            panel["backend"] in ("logind", "ddc"),
            "panel %s names a backend the document lists" % panel["id"],
        )
        check(
            panel["raw_max"] > 0,
            "panel %s reports a max no fraction can be taken against" % panel["id"],
        )
        check(
            0 <= panel["brightness"] <= 1,
            "panel %s: brightness is a fraction" % panel["id"],
        )

    # Refused on the id, so nothing reaches a backlight. A panel that does exist would
    # be moved by this, which is the one thing this suite will not do.
    daemon.send(
        cmd="set_brightness",
        service="brightness",
        id=101,
        panel="no-such-panel",
        value=0.5,
    )
    reply = daemon.reply_to(101, timeout=10)
    check(
        reply is not None and reply.get("ok") is False,
        "a set_brightness for an unknown panel is refused rather than applied elsewhere",
    )

    daemon.send(cmd="set_brightness", service="brightness", id=102, panel="eDP-1")
    reply = daemon.reply_to(102, timeout=10)
    check(
        reply is not None and reply.get("error") == "bad_request",
        "a set_brightness with no value is bad_request",
    )
    daemon.close()


def test_a_pc_without_a_panel_is_a_quiet_state():
    """A desktop PC, or one with no screen: once a feed that closed at once, found again
    hundreds of times a second for as long as the PC was on."""
    hide = ("unshare", "--map-current-user", "--keep-caps", "--mount", "sh", "-c")
    hide += ('mount -t tmpfs none /sys/class/backlight && exec "$@"', "sh")
    if subprocess.run([*hide, "true"], capture_output=True).returncode != 0:
        print("  skip cannot hide this PC's own panel here")
        return
    # no monitor over DDC either
    tools = tempfile.mkdtemp(prefix="shelld-tools-")
    with open(os.path.join(tools, "ddcutil"), "w") as tool:
        tool.write("#!/bin/sh\nexit 1\n")
    os.chmod(tool.name, 0o755)

    daemon = Daemon(under=hide, PATH="%s:%s" % (tools, os.environ["PATH"]))
    daemon.send(cmd="subscribe", id=110, services=["brightness"])
    daemon.reply_to(110, timeout=25)
    time.sleep(1.5)
    said = [m for m in daemon.seen() if m.get("service") == "brightness"]
    check(
        len(said) == 1 and said[0].get("type") == "state" and said[0]["state"] == {"panels": []},
        "no panel is one state with no panels (saw %d lines)" % len(said),
    )
    daemon.close()
    shutil.rmtree(tools, ignore_errors=True)


def test_the_bluetooth_state_derives_what_the_qml_used_to_scan_for():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=110, services=["bluetooth"])
    daemon.reply_to(110, timeout=25)
    _, message = daemon.wait_for(is_state("bluetooth"), timeout=5)
    if message is None:
        print("  skip no bluetooth state; bluez did not answer")
        daemon.close()
        return

    state = message["state"]
    for field in ("available", "powered", "discovering", "connected", "connected_count"):
        check(field in state, "bluetooth state carries %s" % field)

    check(
        state["available"] == (state["adapter"] is not None),
        "available agrees with the default adapter",
    )
    connected = [d for d in state["devices"] if d["connected"]]
    check(state["connected"] == bool(connected), "connected agrees with the device list")
    check(
        state["connected_count"] == len(connected),
        "connected_count agrees with the device list",
    )
    if state["adapter"] is not None:
        check(
            state["powered"] == state["adapter"]["powered"],
            "powered is the default adapter's",
        )
        check(
            state["adapter"]["power_state"]
            in ("on", "off", "off-enabling", "on-disabling", "off-blocked", "unknown"),
            "power_state is one the document names",
        )

    for device in state["devices"]:
        check(device["alias"] != "", "device %s always has an alias" % device["path"])
        check(
            device["battery"] is None or 0 <= device["battery"] <= 100,
            "device %s reports a percentage, not a fraction" % device["path"],
        )

    rfkill = state["rfkill"]
    bluetooth = [e for e in rfkill["entries"] if e["kind"] == "bluetooth"]
    check(
        rfkill["soft_blocked"] == any(e["soft_blocked"] for e in bluetooth),
        "rfkill.soft_blocked is the bluetooth switches only",
    )
    check(
        rfkill["hard_blocked"] == any(e["hard_blocked"] for e in bluetooth),
        "rfkill.hard_blocked is the bluetooth switches only",
    )
    daemon.close()


def test_a_bluetooth_command_naming_no_device_is_refused_before_bluez_is_asked():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=120, services=["bluetooth"])
    daemon.reply_to(120, timeout=25)

    for request_id, request, expected in (
        (121, dict(cmd="connect", service="bluetooth"), "bad_request"),
        (122, dict(cmd="set_powered", service="bluetooth"), "bad_request"),
        (123, dict(cmd="unpair", service="bluetooth"), "unknown_command"),
    ):
        daemon.send(id=request_id, **request)
        reply = daemon.reply_to(request_id, timeout=10)
        check(
            reply is not None and reply.get("error") == expected,
            "%s answers %s" % (request["cmd"], expected),
        )

    # A path shaped like BlueZ's but belonging to no object: refused, and nothing on the
    # seat is connected or disconnected on the way to finding that out.
    daemon.send(
        cmd="disconnect",
        service="bluetooth",
        id=124,
        device="/org/bluez/hci0/dev_00_00_00_00_00_00",
    )
    reply = daemon.reply_to(124, timeout=15)
    check(
        reply is not None and reply.get("ok") is False,
        "a command for a device that does not exist is refused",
    )
    daemon.close()


def test_unsubscribe_stops_the_service():
    daemon = Daemon()
    daemon.send(cmd="subscribe", id=70, services=["power"])
    daemon.reply_to(70, timeout=25)

    daemon.send(cmd="unsubscribe", id=73, services=["power"])
    check(daemon.reply_to(73, timeout=10) is not None, "unsubscribe is accepted")

    daemon.send(cmd="get_state", id=74, service="power")
    reply = daemon.reply_to(74, timeout=10)
    check(
        reply is not None and reply.get("error") == "not_subscribed",
        "a command to an unsubscribed service is refused",
    )
    daemon.close()


def test_quit_replies_before_it_exits():
    daemon = Daemon()
    daemon.wait_for(lambda m: m.get("type") == "hello", timeout=10)
    daemon.send(cmd="quit", id=80)
    code = daemon.close()
    check(code == 0, "quit exits 0 (got %s)" % code)
    check(
        any(m.get("type") == "reply" and m.get("id") == 80 for m in daemon.seen()),
        "the reply to quit reached the consumer before the process went away",
    )



def test_usage_counts_the_focused_class_and_keeps_only_classes():
    """Against the stub compositor, whose focused window is wezterm titled "herdr", and a
    state directory of its own, never the user's."""
    compositor = StubCompositor()
    home = tempfile.mkdtemp(prefix="shelld-state-")
    kept = os.path.join(home, "koompi", "usage.json")
    daemon = Daemon(XDG_STATE_HOME=home, **compositor.env())
    try:
        hello = daemon.wait_for(lambda m: m.get("type") == "hello", timeout=10)[1]
        check(hello is not None and "usage" in hello.get("services", []), "hello.services lists usage")
        daemon.send(cmd="subscribe", id=400, services=["usage", "hyprland"])
        check(ok(daemon.reply_to(400, timeout=15)), "subscribe usage is accepted")
        _, first = daemon.wait_for(is_state("usage"), timeout=1)
        state = (first or {}).get("state", {})
        check(
            set(state) >= {"day", "today", "days", "week", "ranking"} and len(state.get("days", [])) == 7,
            "the usage state carries the fields the document names (got %s)" % state,
        )
        check(state.get("days", [{}])[-1].get("day") == state.get("day"), "days end with today")
        check(compositor.subscribers == 1, "usage and hyprland share one event socket (got %d)" % compositor.subscribers)

        time.sleep(2.5)
        daemon.send(cmd="presence", id=401, service="usage", idle=True, locked=False)
        check(ok(daemon.reply_to(401, timeout=5)), "presence is accepted")
        _, counted = daemon.wait_for(lambda m: is_state("usage")(m) and m["state"]["today"], timeout=5)
        today = (counted or {}).get("state", {}).get("today", [])
        check(
            len(today) == 1 and today[0]["class"] == "org.wezfurlong.wezterm" and today[0]["seconds"] >= 2,
            "presence publishes the focused class's seconds at once (got %s)" % today,
        )
        check("herdr" not in json.dumps(counted), "no window title on the wire")

        daemon.send(cmd="presence", id=402, service="usage", idle=True)
        reply = daemon.reply_to(402, timeout=5)
        check(reply is not None and reply.get("error") == "bad_request", "presence wants both booleans")

        daemon.send(cmd="quit", id=403)
        daemon.close()
        text = open(kept).read() if os.path.exists(kept) else ""
        saved = json.loads(text) if text else {}
        classes = next(iter(saved.get("days", {}).values()), {})
        check(
            saved.get("version") == 1 and list(classes) == ["org.wezfurlong.wezterm"],
            "quit writes the count to usage.json (got %r)" % text,
        )
        check("herdr" not in text, "no window title in the file")
    finally:
        daemon.close()
        compositor.close()
        shutil.rmtree(home, ignore_errors=True)

def mpris_states(daemon, since):
    return [m for m in daemon.seen()[since:] if is_state("mpris")(m)]


def wait_for_states(daemon, since, count=1, timeout=10.0, settle=1.0):
    """Every mpris state after `since`, once `count` have landed and `settle` has passed
    with no more, so a second line the first one dragged along is counted too."""
    deadline = time.time() + timeout
    while time.time() < deadline and len(mpris_states(daemon, since)) < count:
        time.sleep(0.05)
    time.sleep(settle)
    return mpris_states(daemon, since)


def fixture_of(message):
    players = message["state"].get("players", [])
    return next((p for p in players if p.get("bus_name") == FIXTURE_BUS), None)


def show(label, message):
    print("  %-8s %s" % (label, json.dumps(message, sort_keys=True)))


def start_fixture(track=None):
    """The fixture player, on `track` (see mpris_player.py) if one is given."""
    player = subprocess.Popen(
        [sys.executable, "-I", PLAYER_FIXTURE] + ([json.dumps(track)] if track else []),
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        text=True,
        bufsize=1,
    )
    readable, _, _ = select.select([player.stdout], [], [], 10)
    if readable and player.stdout.readline().strip() == "ready":
        return player
    player.kill()
    player.wait()
    return None


def tell(player, word):
    player.stdin.write(word + "\n")
    player.stdin.flush()


def test_mpris_with_no_player_is_a_state_not_an_outage():
    daemon = Daemon()
    _, hello = daemon.wait_for(lambda m: m.get("type") == "hello", timeout=10)
    check(hello is not None and "mpris" in hello.get("services", []), "hello.services lists mpris")

    daemon.send(cmd="subscribe", id=200, services=["mpris"])
    reply = daemon.reply_to(200, timeout=15)
    check(reply is not None and reply.get("ok") is True, "subscribe mpris is accepted")
    _, message = daemon.wait_for(is_start("mpris"), timeout=1)
    check(
        message is not None
        and message["type"] == "state"
        and message["state"].get("players") == []
        and message["state"].get("active") is None,
        "a bus with no player is a state with an empty list (got %s)" % message,
    )
    daemon.close()


def test_mpris_without_a_session_bus_is_unavailable_no_bus():
    runtime = tempfile.mkdtemp(prefix="shelld-nobus-")
    try:
        daemon = Daemon(
            DBUS_SESSION_BUS_ADDRESS="unix:path=" + os.path.join(runtime, "no-bus"),
            XDG_RUNTIME_DIR=runtime,
        )
        daemon.send(cmd="subscribe", id=205, services=["mpris"])
        daemon.reply_to(205, timeout=15)
        _, message = daemon.wait_for(is_start("mpris"), timeout=1)
        check(
            message is not None
            and message["type"] == "unavailable"
            and message.get("reason") == "no_bus",
            "no session bus is unavailable with no_bus (got %s)" % message,
        )
        daemon.close()
    finally:
        shutil.rmtree(runtime, ignore_errors=True)


def test_mpris_follows_the_player_and_never_ticks():
    player = start_fixture()
    check(player is not None, "the fixture player took its name on the private bus")
    if player is None:
        return
    daemon = Daemon()
    try:
        mpris_follows_the_player(daemon, player)
    finally:
        daemon.close()
        if player.poll() is None:
            player.kill()
            player.wait()


def mpris_follows_the_player(daemon, player):
    daemon.send(cmd="subscribe", id=210, services=["mpris"])
    reply = daemon.reply_to(210, timeout=15)
    check(reply is not None and reply.get("ok") is True, "subscribe mpris is accepted")
    states = mpris_states(daemon, 0)
    check(len(states) == 1, "one state answers the subscribe (got %d)" % len(states))
    if not states or fixture_of(states[0]) is None:
        check(False, "the state names the fixture player")
        return
    show("playing", states[0])
    playing = fixture_of(states[0])
    check(playing["title"] == "Fixture track", "the state carries the player's title")
    check(playing["artists"] == ["Fixture artist"], "the state carries the artists as a list")
    check(states[0]["state"]["active"] == FIXTURE_BUS, "the only player is the active one")
    check(
        playing["status"] == "playing" and playing["position"]["advancing"] is True,
        "a playing player's anchor advances",
    )
    check(
        abs(playing["position"]["at_ms"] - time.time() * 1000) < 5000,
        "at_ms is wall-clock Unix milliseconds",
    )

    since = len(daemon.seen())
    time.sleep(10)
    quiet = mpris_states(daemon, since)
    check(not quiet, "ten seconds of playing with no bus traffic emit no state (got %d)" % len(quiet))

    since = len(daemon.seen())
    for request_id in (211, 212):
        daemon.send(cmd="get_state", id=request_id, service="mpris")
        daemon.reply_to(request_id, timeout=10)
    anchors = [fixture_of(m)["position"] for m in mpris_states(daemon, since)]
    check(
        len(anchors) == 2 and anchors[0] == anchors[1] == playing["position"],
        "encoding an unchanged anchor again does not move it (got %s)" % anchors,
    )

    since = len(daemon.seen())
    tell(player, "pause")
    states = wait_for_states(daemon, since)
    check(len(states) == 1, "a PropertiesChanged to Paused yields one state (got %d)" % len(states))
    if not states:
        return
    show("paused", states[0])
    paused = fixture_of(states[0])
    check(
        paused["status"] == "paused" and paused["position"]["advancing"] is False,
        "a paused player's anchor does not advance",
    )
    mpris_seeked(daemon, player, paused)

    since = len(daemon.seen())
    tell(player, "quit")
    player.wait(timeout=10)
    states = wait_for_states(daemon, since, settle=0.5)
    gone = states[-1]["state"] if states else {}
    check(
        gone.get("players") == [] and gone.get("active") is None,
        "the player quitting leaves an empty list and no active player (got %s)" % gone,
    )


def mpris_seeked(daemon, player, paused):
    """The shell drives players through Quickshell's own Mpris, so the service takes no
    commands; a player that moves itself still reaches the wire through `Seeked`."""
    since = len(daemon.seen())
    tell(player, "at %d" % (paused["position"]["position_us"] + 5_000_000))
    states = wait_for_states(daemon, since, settle=0.5)
    sought = fixture_of(states[-1])["position"] if states else None
    check(
        sought is not None
        and sought["position_us"] == paused["position"]["position_us"] + 5_000_000,
        "the player's Seeked arrives as the new anchor (got %s)" % sought,
    )

    for request_id, cmd in ((230, "seek"), (231, "read_position"), (232, "play_pause"), (233, "set_profile")):
        daemon.send(id=request_id, service="mpris", cmd=cmd, player=FIXTURE_BUS)
        reply = daemon.reply_to(request_id, timeout=10)
        got = reply.get("error") if reply else None
        check(got == "unknown_command", "%s is not an mpris command (got %s)" % (cmd, got))


LYRICS_ANSWER = {
    "id": 1,
    "trackName": "Song A",
    "artistName": "Artist A",
    "instrumental": False,
    "plainLyrics": "ខ្ញុំស្រលាញ់អ្នក\nsecond line",
    "syncedLyrics": "[00:00.00]ខ្ញុំស្រលាញ់អ្នក\n[00:05.00]second line",
}
NO_LYRICS = {
    "track": None,
    "status": "none",
    "synced": False,
    "lines": [],
    "index": -1,
    "source": None,
}


class FetchStub:
    """A program in curl's place. It appends its arguments to `runs`, one tab-separated
    line per run, and prints the canned answer with the HTTP status after it, as curl's
    --write-out does."""

    def __init__(self, answer, code=200):
        self.dir = tempfile.mkdtemp(prefix="shelld-fetch-")
        self.program = os.path.join(self.dir, "fetch")
        with open(os.path.join(self.dir, "answer"), "w", encoding="utf-8") as out:
            out.write("%s\n%d" % (json.dumps(answer, ensure_ascii=False), code))
        with open(self.program, "w", encoding="utf-8") as out:
            out.write(
                '#!/bin/sh\nhere=$(dirname "$0")\n'
                "(IFS='\t'; printf '%s\\n' \"$*\") >> \"$here/runs\"\n"
                'cat "$here/answer"\n'
            )
        os.chmod(self.program, 0o755)

    def runs(self):
        try:
            with open(os.path.join(self.dir, "runs"), encoding="utf-8") as runs:
                return [line.rstrip("\n").split("\t") for line in runs]
        except FileNotFoundError:
            return []

    def close(self):
        shutil.rmtree(self.dir, ignore_errors=True)


def sent(run):
    """The name=value pairs one fetch was given to send."""
    return [run[i + 1] for i, arg in enumerate(run[:-1]) if arg == "--data-urlencode"]


def lyrics_states(daemon, since):
    return [m for m in daemon.seen()[since:] if is_state("lyrics")(m)]


def lyrics_wait(daemon, predicate, since=0, timeout=10.0):
    """(log index, message) of the first lyrics state after `since` whose state passes
    `predicate`, or (None, None)."""
    deadline = time.time() + timeout
    while time.time() < deadline:
        for index, message in enumerate(daemon.seen()[since:], since):
            if is_state("lyrics")(message) and predicate(message["state"]):
                return index, message
        time.sleep(0.05)
    return None, None


def titled(title, status):
    return lambda state: (state.get("track") or {}).get("title") == title and state.get(
        "status"
    ) == status


def ok(reply):
    return reply is not None and reply.get("ok") is True


def file_url(path):
    return "file://" + urllib.parse.quote(path)


def test_lyrics_with_no_player_is_none_and_commands_need_a_track():
    daemon = Daemon()
    _, hello = daemon.wait_for(lambda m: m.get("type") == "hello", timeout=10)
    check(hello is not None and "lyrics" in hello.get("services", []), "hello.services lists lyrics")

    daemon.send(cmd="lookup", id=289, service="lyrics")
    reply = daemon.reply_to(289, timeout=10)
    check(reply is not None and reply.get("error") == "not_subscribed", "lyrics is inert until subscribed")

    daemon.send(cmd="subscribe", id=290, services=["lyrics"])
    check(ok(daemon.reply_to(290, timeout=15)), "subscribe lyrics is accepted")
    _, message = daemon.wait_for(is_start("lyrics"), timeout=1)
    check(
        message is not None and message["type"] == "state" and message["state"] == NO_LYRICS,
        "nothing playing is a state with no track (got %s)" % message,
    )

    for request_id, request, expected in (
        (291, dict(cmd="lookup"), "bad_request"),
        (292, dict(cmd="forget"), "unknown_command"),
        (293, dict(cmd="configure"), "bad_request"),
        (294, dict(cmd="configure", online="yes"), "bad_request"),
        (295, dict(cmd="seek", offset_us=1), "unknown_command"),
        (296, dict(cmd="configure", online=False), None),
    ):
        daemon.send(id=request_id, service="lyrics", **request)
        reply = daemon.reply_to(request_id, timeout=10)
        got = (None if reply.get("ok") else reply.get("error")) if reply else "no reply"
        check(got == expected, "lyrics %s answers %s (got %s)" % (request, expected or "ok", got))
    daemon.close()


def test_lyrics_without_a_session_bus_is_unavailable_like_mpris():
    runtime = tempfile.mkdtemp(prefix="shelld-nobus-")
    try:
        daemon = Daemon(
            DBUS_SESSION_BUS_ADDRESS="unix:path=" + os.path.join(runtime, "no-bus"),
            XDG_RUNTIME_DIR=runtime,
        )
        daemon.send(cmd="subscribe", id=297, services=["mpris", "lyrics"])
        daemon.reply_to(297, timeout=15)
        _, mpris = daemon.wait_for(is_start("mpris"), timeout=1)
        _, lyrics = daemon.wait_for(is_start("lyrics"), timeout=1)
        check(
            lyrics is not None
            and lyrics["type"] == "unavailable"
            and lyrics.get("reason") == "no_bus"
            and mpris is not None
            and lyrics.get("reason") == mpris.get("reason"),
            "no session bus is lyrics unavailable with mpris's reason (got %s)" % lyrics,
        )
        daemon.close()
    finally:
        shutil.rmtree(runtime, ignore_errors=True)


def test_lyrics_wait_for_consent_and_a_lookup_runs_once():
    stub = FetchStub(LYRICS_ANSWER)
    music = tempfile.mkdtemp(prefix="shelld-music-")
    song_a = {
        "title": "Song A",
        "artists": ["Artist A", "Guest"],
        "album": "Album A",
        "length_us": 200_000_000,
        "url": file_url(os.path.join(music, "private name.flac")),
        "position_us": 0,
    }
    player = start_fixture(dict(song_a, playing=False))
    check(player is not None, "the fixture player took its name on the private bus")
    daemon = Daemon(KOOMPI_LYRICS_FETCH=stub.program) if player else None
    try:
        if daemon:
            lyrics_consent(daemon, player, stub, song_a)
    finally:
        if daemon:
            daemon.close()
        if player and player.poll() is None:
            player.kill()
            player.wait()
        stub.close()
        shutil.rmtree(music, ignore_errors=True)


def lyrics_consent(daemon, player, stub, song_a):
    daemon.send(cmd="subscribe", id=300, services=["lyrics"])
    check(ok(daemon.reply_to(300, timeout=15)), "subscribe lyrics is accepted")
    _, first = lyrics_wait(daemon, lambda state: True, timeout=1)
    if first is None:
        check(False, "a lyrics state answers the subscribe")
        return
    show("consent", first)
    state = first["state"]
    check(
        state["status"] == "needs_consent"
        and (state["lines"], state["index"], state["source"], state["synced"]) == ([], -1, None, False),
        "a track with nothing on this computer waits for consent",
    )
    check(
        state["track"]
        == {"bus_name": FIXTURE_BUS, "title": "Song A", "artist": "Artist A", "length_us": 200_000_000},
        "the track carries the first artist only (got %s)" % state["track"],
    )
    time.sleep(1.0)
    check(stub.runs() == [], "no fetch ran before consent")

    since = len(daemon.seen())
    daemon.send(cmd="lookup", id=301, service="lyrics")
    check(ok(daemon.reply_to(301, timeout=10)), "lookup is accepted")
    _, found = lyrics_wait(daemon, titled("Song A", "online"), since)
    check(found is not None, "lookup finds the lyrics online")
    if found is None:
        return
    show("lookup", found)
    state = found["state"]
    check(
        state["source"] == "lrclib"
        and state["synced"] is True
        and state["lines"]
        == [{"t_ms": 0, "text": "ខ្ញុំស្រលាញ់អ្នក"}, {"t_ms": 5000, "text": "second line"}]
        and state["index"] == 0,
        "the synced lyrics arrive as lines, Khmer intact, at line 0",
    )
    runs = stub.runs()
    check(len(runs) == 1, "the lookup ran the fetch once (ran %d)" % len(runs))
    if runs:
        check(
            sent(runs[0])
            == ["track_name=Song A", "artist_name=Artist A", "album_name=Album A", "duration=200"],
            "it sent the title, first artist, album and length and nothing else (got %s)"
            % sent(runs[0]),
        )
        check(
            runs[0][-1].startswith("https://")
            and not any("file:" in arg or "private" in arg for arg in runs[0]),
            "to the one endpoint, with nothing of the file's path",
        )

    tell(player, "track " + json.dumps({"title": "Song B", "artists": ["Artist B"], "length_us": 100_000_000}))
    check(
        lyrics_wait(daemon, titled("Song B", "needs_consent"), since)[1] is not None,
        "the next unknown track waits for consent again",
    )
    since = len(daemon.seen())
    tell(player, "track " + json.dumps(song_a))
    _, replay = lyrics_wait(daemon, lambda state: (state.get("track") or {}).get("title") == "Song A", since)
    check(
        replay is not None
        and replay["state"]["status"] == "cached"
        and replay["state"]["source"] == "cache"
        and replay["state"]["lines"] == found["state"]["lines"],
        "replaying the track reads the cache (got %s)" % (replay or {}).get("state"),
    )
    check(len(stub.runs()) == 1, "and does not run the fetch again")

    lyrics_online(daemon, player, stub)


def lyrics_online(daemon, player, stub):
    daemon.send(cmd="configure", id=302, service="lyrics", online=True)
    check(ok(daemon.reply_to(302, timeout=10)), "configure online true is accepted")
    since = len(daemon.seen())
    tell(player, "track " + json.dumps({"title": "Song C", "artists": ["Artist C"], "length_us": 150_000_000}))
    _, online = lyrics_wait(daemon, titled("Song C", "online"), since)
    check(online is not None, "with online on, a new unknown track is looked up by itself")
    check(len(stub.runs()) == 2, "once (ran %d in all)" % len(stub.runs()))

    daemon.send(cmd="configure", id=304, service="lyrics", online=False)
    check(ok(daemon.reply_to(304, timeout=10)), "configure online false is accepted")
    since = len(daemon.seen())
    tell(player, "track " + json.dumps({"title": "Song D", "artists": ["Artist D"]}))
    check(
        lyrics_wait(daemon, titled("Song D", "needs_consent"), since)[1] is not None,
        "with online off again, the next track waits for consent",
    )
    time.sleep(0.5)
    check(len(stub.runs()) == 2, "and nothing more ran (ran %d in all)" % len(stub.runs()))


def test_lyrics_from_a_sidecar_follow_the_position():
    music = tempfile.mkdtemp(prefix="shelld-music-")
    folder = os.path.join(music, "ចម្រៀង my music")
    os.makedirs(folder)
    with open(os.path.join(folder, "song one.lrc"), "w", encoding="utf-8") as lrc:
        lrc.write("[ti:Song S]\n[00:00.00]ខ្ញុំ\n[00:01.50]two\n[00:03.00]three\n")
    stub = FetchStub(LYRICS_ANSWER)
    player = start_fixture(
        {
            "title": "Song S",
            "artists": ["Artist S"],
            "url": file_url(os.path.join(folder, "song one.flac")),
            "length_us": 200_000_000,
            "position_us": 0,
            "playing": False,
        }
    )
    check(player is not None, "the fixture player took its name on the private bus")
    daemon = Daemon(KOOMPI_LYRICS_FETCH=stub.program) if player else None
    try:
        if daemon:
            lyrics_follow(daemon, player, stub)
    finally:
        if daemon:
            daemon.close()
        if player and player.poll() is None:
            player.kill()
            player.wait()
        stub.close()
        shutil.rmtree(music, ignore_errors=True)


def line_change(daemon, since, index, label):
    """Waits for line `index` to become current, and checks it came as the one state
    since `since`. Returns its (log index, message)."""
    at, message = lyrics_wait(daemon, lambda state: state.get("index") == index, since, timeout=6)
    check(message is not None, "%s: line %d becomes current" % (label, index))
    if message is None:
        return None, None
    states = [m for m in lyrics_states(daemon, since) if m["serial"] <= message["serial"]]
    check(len(states) == 1, "%s: as the one state since (got %d)" % (label, len(states)))
    return at, message


def lyrics_follow(daemon, player, stub):
    daemon.send(cmd="subscribe", id=320, services=["lyrics"])
    daemon.reply_to(320, timeout=15)
    _, first = lyrics_wait(daemon, lambda state: True, timeout=1)
    state = first["state"] if first else {}
    check(
        state.get("status") == "local"
        and state.get("source") == "sidecar"
        and state.get("synced") is True
        and [line["text"] for line in state.get("lines", [])] == ["ខ្ញុំ", "two", "three"]
        and [line["t_ms"] for line in state.get("lines", [])] == [0, 1500, 3000]
        and state.get("index") == 0,
        "the .lrc beside a file in a Khmer-named folder is local lyrics at line 0 (got %s)" % state,
    )
    daemon.send(cmd="configure", id=321, service="lyrics", online=True)
    daemon.reply_to(321, timeout=10)

    since = len(daemon.seen())
    tell(player, "play")
    at, _ = line_change(daemon, since, 1, "playing")
    if at is None:
        return
    tell(player, "pause")
    time.sleep(2.5)
    check(not lyrics_states(daemon, at + 1), "paused, the line stops changing")

    since = len(daemon.seen())
    tell(player, "play")
    line_change(daemon, since, 2, "playing again")

    since = len(daemon.seen())
    tell(player, "at 0")
    at, _ = line_change(daemon, since, 0, "Seeked to 0")
    if at is None:
        return
    one_at, one = line_change(daemon, at + 1, 1, "from 0")
    two = line_change(daemon, one_at + 1, 2, "from 0")[1] if one else None
    if one and two:
        show("line", one)
        show("line", two)
        check(two["serial"] == one["serial"] + 1, "two line changes are two consecutive states")
    check(stub.runs() == [], "local lyrics never run the fetch, online or not")

    since = len(daemon.seen())
    tell(player, "at 0")
    lyrics_wait(daemon, lambda state: state.get("index") == 0, since, timeout=5)
    daemon.send(cmd="unsubscribe", id=322, services=["lyrics"])
    gone_at, _ = daemon.wait_for(lambda m: m.get("type") == "reply" and m.get("id") == 322, timeout=10)
    daemon.send(cmd="lookup", id=323, service="lyrics")
    reply = daemon.reply_to(323, timeout=10)
    check(reply is not None and reply.get("error") == "not_subscribed", "unsubscribed, lyrics refuses commands")
    time.sleep(2.5)
    check(
        gone_at is not None and not lyrics_states(daemon, gone_at),
        "and its timer stopped with it: no state as the position passes line 1",
    )


def session_bus_connections(pid):
    """How many connections process `pid` holds to the session bus this file runs on."""
    import gi

    gi.require_version("Gio", "2.0")
    from gi.repository import Gio, GLib

    bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)

    def ask(method, args, answer):
        return bus.call_sync(
            "org.freedesktop.DBus",
            "/org/freedesktop/DBus",
            "org.freedesktop.DBus",
            method,
            args,
            GLib.VariantType(answer),
            Gio.DBusCallFlags.NONE,
            -1,
            None,
        ).unpack()[0]

    held = 0
    for name in ask("ListNames", None, "(as)"):
        if not name.startswith(":"):
            continue
        try:
            held += ask("GetConnectionUnixProcessID", GLib.Variant("(s)", (name,)), "(u)") == pid
        except GLib.Error:
            continue
    return held


def test_mpris_and_lyrics_share_one_session_bus_connection():
    player = start_fixture()
    check(player is not None, "the fixture player took its name on the private bus")
    if player is None:
        return
    daemon = Daemon()
    try:
        pid = daemon.proc.pid
        daemon.wait_for(lambda m: m.get("type") == "hello", timeout=10)
        check(session_bus_connections(pid) == 0, "no session bus connection before a subscribe")

        daemon.send(cmd="subscribe", id=340, services=["mpris", "lyrics"])
        daemon.reply_to(340, timeout=15)
        held = session_bus_connections(pid)
        check(held == 1, "mpris and lyrics hold one connection between them (got %d)" % held)

        daemon.send(cmd="unsubscribe", id=341, services=["mpris"])
        daemon.reply_to(341, timeout=10)
        since = len(daemon.seen())
        tell(player, "track " + json.dumps({"title": "Still followed", "artists": ["Artist"]}))
        check(
            lyrics_wait(daemon, titled("Still followed", "needs_consent"), since)[1] is not None,
            "lyrics keeps following the player with mpris unsubscribed",
        )
        check(session_bus_connections(pid) == 1, "on the same one connection")

        daemon.send(cmd="unsubscribe", id=342, services=["lyrics"])
        daemon.reply_to(342, timeout=10)
        deadline = time.time() + 5
        while time.time() < deadline and session_bus_connections(pid):
            time.sleep(0.1)
        check(session_bus_connections(pid) == 0, "the last unsubscribe closes it")
    finally:
        daemon.close()
        if player.poll() is None:
            player.kill()
            player.wait()


def test_mpris_on_a_private_session_bus():
    if shutil.which("dbus-run-session") is None:
        print("  skip no dbus-run-session; the mpris cases did not run")
        return
    gi = subprocess.run(
        [sys.executable, "-I", "-c", "import gi; gi.require_version('Gio', '2.0')"],
        capture_output=True,
    )
    if gi.returncode != 0:
        print("  skip no python3 gi for the fixture player; the mpris cases did not run")
        return

    runtime = tempfile.mkdtemp(prefix="shelld-mpris-")
    os.chmod(runtime, 0o700)
    unset = ("DBUS_SESSION_BUS_ADDRESS", "HYPRLAND_INSTANCE_SIGNATURE", "WAYLAND_DISPLAY", "DISPLAY")
    env = {key: value for key, value in os.environ.items() if key not in unset}
    env.update(XDG_RUNTIME_DIR=runtime, SHELLD=os.path.abspath(SHELLD))
    sys.stdout.flush()
    try:
        code = subprocess.call(
            [
                "dbus-run-session",
                "--config-file=" + os.path.abspath(PRIVATE_BUS_CONF),
                "--",
                sys.executable,
                "-I",
                os.path.abspath(__file__),
                "--mpris",
            ],
            env=env,
            timeout=180,
        )
    except subprocess.TimeoutExpired:
        code = None
    finally:
        shutil.rmtree(runtime, ignore_errors=True)
    check(code == 0, "the mpris cases passed on a private session bus (exit %s)" % code)


SEAT_TESTS = (
    test_hello_is_first_and_nothing_follows_it_unasked,
    test_subscribe_emits_state_before_its_reply,
    test_subscribing_twice_re_emits_rather_than_going_quiet,
    test_get_state_re_emits_before_replying_and_serial_advances,
    test_the_error_codes_are_the_ones_the_document_names,
    test_an_access_point_that_is_not_in_the_snapshot_is_refused,
    test_the_network_state_carries_what_the_qml_binds_to,
    test_the_charge_threshold_write_path_answers_without_moving_the_pack,
    test_the_hyprland_state_is_the_compositors_own_json,
    test_a_compositor_that_stops_making_sense_is_an_outage_that_says_why,
    test_the_brightness_state_is_a_fraction_of_the_panels_own_units,
    test_a_pc_without_a_panel_is_a_quiet_state,
    test_the_bluetooth_state_derives_what_the_qml_used_to_scan_for,
    test_a_bluetooth_command_naming_no_device_is_refused_before_bluez_is_asked,
    test_unsubscribe_stops_the_service,
    test_quit_replies_before_it_exits,
    test_usage_counts_the_focused_class_and_keeps_only_classes,
    test_mpris_on_a_private_session_bus,
)

# run only by test_mpris_on_a_private_session_bus, inside the bus it made
MPRIS_TESTS = (
    test_mpris_with_no_player_is_a_state_not_an_outage,
    test_mpris_without_a_session_bus_is_unavailable_no_bus,
    test_mpris_follows_the_player_and_never_ticks,
    test_lyrics_with_no_player_is_none_and_commands_need_a_track,
    test_lyrics_without_a_session_bus_is_unavailable_like_mpris,
    test_lyrics_wait_for_consent_and_a_lookup_runs_once,
    test_lyrics_from_a_sidecar_follow_the_position,
    test_mpris_and_lyrics_share_one_session_bus_connection,
)


def main():
    if not os.path.isfile(SHELLD):
        print("no koompi-shelld at %s; build it first" % SHELLD)
        return 2

    tests = MPRIS_TESTS if sys.argv[1:] == ["--mpris"] else SEAT_TESTS
    for test in tests:
        print(test.__name__)
        sys.stdout.flush()
        test()

    print(
        "%d checks failed" % len(failures)
        if failures
        else "koompi-shelld conformance passed"
    )
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
