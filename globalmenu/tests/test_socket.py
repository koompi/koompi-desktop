"""The daemon as koompi-global-menu.service runs it: --serve on a Unix socket.

It outlives the shell, so a shell that connects late is sent the menu on screen,
a shell that goes leaves it running, and a second daemon never takes the
registrar name from it. Under the socket unit systemd passes the listening
socket and is told when the registrar name is owned, which is what orders the
login apps after it.
"""

import json
import os
import socket
import subprocess
import time

from harness import (
    DAEMON, check, click, connect, labels, registrar_owner, serve, start_mock,
    stop_mock, unique_name_of, wait_until,
)


def first_line(reader):
    return json.loads(reader.readline())


def test_a_late_client_gets_the_menu_on_screen(tmp, log):
    print("a shell that connects later is sent the current menu")
    path = os.path.join(tmp, "late.sock")
    daemon = serve(path)
    app = start_mock("mock_dbusmenu_app.py", log, 4401, "org.koompi.test.SocketApp")
    try:
        sock, reader, writer = connect(path)
        check(first_line(reader) == {"items": [], "gen": 1}, "the first client starts from the empty menu")
        writer.write("dbusmenu org.koompi.test.SocketApp /MenuBar\n")
        writer.flush()
        shown = first_line(reader)
        check(labels(shown) == ["File", "Tools"], "the first client is sent the app's menu: %s" % labels(shown))
        sock.close()

        time.sleep(0.3)
        check(daemon.poll() is None, "the daemon keeps running when its only client goes")

        sock, reader, writer = connect(path)
        late = first_line(reader)
        check(
            labels(late) == ["File", "Tools"] and late.get("gen") == shown.get("gen"),
            "the next client is sent that same menu, in its id space: %s" % labels(late),
        )

        class Late:
            generation = late["gen"]

            def send_item(self, verb, item_id):
                writer.write("%s %d %d\n" % (verb, item_id, self.generation))
                writer.flush()

        check(
            click(Late(), late, "New", log, "event 2 clicked"),
            "a click from the later client reaches the app",
        )
        sock.close()
    finally:
        stop_mock(app)
        daemon.terminate()
        daemon.wait(timeout=5)


def test_every_client_is_sent_every_menu(tmp, log):
    print("two clients both follow the menu")
    path = os.path.join(tmp, "two.sock")
    daemon = serve(path)
    app = start_mock("mock_dbusmenu_app.py", log, 4402, "org.koompi.test.SocketTwo")
    try:
        a, a_in, a_out = connect(path)
        b, b_in, _ = connect(path)
        first_line(a_in)
        first_line(b_in)
        a_out.write("dbusmenu org.koompi.test.SocketTwo /MenuBar\n")
        a_out.flush()
        to_a, to_b = first_line(a_in), first_line(b_in)
        check(to_a == to_b and labels(to_b) == ["File", "Tools"], "both clients are sent the new menu")
        a.close()
        b.close()
    finally:
        stop_mock(app)
        daemon.terminate()
        daemon.wait(timeout=5)


def test_one_daemon_per_socket(tmp):
    print("a second daemon on the same socket stops before it takes the registrar name")
    path = os.path.join(tmp, "one.sock")
    first = serve(path)
    try:
        connect(path)[0].close()
        owner = registrar_owner()
        check(owner and unique_name_of(first.pid) in owner, "the first daemon owns the registrar: %s" % owner)
        second = serve(path)
        status = second.wait(timeout=10)
        err = second.stderr.read()
        check(status != 0 and "another daemon is serving" in err, "the second daemon exits: %d %r" % (status, err))
        check(registrar_owner() == owner, "the registrar owner never changed")
        check(first.poll() is None, "the first daemon is still serving")
    finally:
        first.terminate()
        first.wait(timeout=5)


def test_a_stale_socket_is_replaced(tmp):
    print("a socket left by a daemon that was killed is taken over")
    path = os.path.join(tmp, "stale.sock")
    dead = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    dead.bind(path)
    dead.close()
    daemon = serve(path)
    try:
        sock, reader, _ = connect(path)
        check(first_line(reader).get("gen") == 1, "the new daemon serves the stale path")
        sock.close()
    finally:
        daemon.terminate()
        daemon.wait(timeout=5)


def test_socket_activation(tmp):
    print("systemd's socket and readiness (koompi-global-menu.socket, Type=notify)")
    tool = "/usr/lib/systemd/systemd-socket-activate"
    tool = tool if os.path.exists(tool) else "systemd-socket-activate"
    path = os.path.join(tmp, "activated.sock")
    notify_path = os.path.join(tmp, "notify")
    notify = socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM)
    notify.bind(notify_path)
    notify.settimeout(10)
    # the activator hands its child only TERM, PATH, USER and HOME; without the bus and the
    # runtime dir named here the daemon would find the live session's bus at /run/user/<uid>/bus
    passed = []
    for name, value in (
        ("DBUS_SESSION_BUS_ADDRESS", os.environ["DBUS_SESSION_BUS_ADDRESS"]),
        ("XDG_RUNTIME_DIR", os.environ["XDG_RUNTIME_DIR"]),
        ("NOTIFY_SOCKET", notify_path),
    ):
        passed += ["-E", "%s=%s" % (name, value)]
    # --socket names another path: the daemon must use the socket it was passed, not bind its own
    unused = os.path.join(tmp, "unused.sock")
    try:
        activator = subprocess.Popen(
            [tool, "-l", path] + passed + [DAEMON, "--test", "--serve", "--socket", unused],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.PIPE,
        )
    except FileNotFoundError:
        print("  skip systemd-socket-activate is not installed")
        notify.close()
        return
    try:
        wait_until(lambda: os.path.exists(path))
        sock, reader, _ = connect(path)
        check(first_line(reader) == {"items": [], "gen": 1}, "the passed socket serves the menu")
        # systemd-socket-activate says READY of its own first; the daemon's is the bare one
        said = []
        try:
            while b"READY=1" not in said:
                said.append(notify.recv(256))
        except socket.timeout:
            pass
        check(b"READY=1" in said, "systemd is told the daemon is ready: %r" % said)
        check(bool(registrar_owner()), "the registrar name is owned once it says so")
        check(not os.path.exists(unused), "no socket of its own was bound")
        sock.close()
    finally:
        activator.terminate()
        activator.wait(timeout=5)
        notify.close()


def run(tmp):
    log = os.path.join(tmp, "socket.log")
    open(log, "w").close()
    test_a_late_client_gets_the_menu_on_screen(tmp, log)
    test_every_client_is_sent_every_menu(tmp, log)
    test_one_daemon_per_socket(tmp)
    test_a_stale_socket_is_replaced(tmp)
    test_socket_activation(tmp)
