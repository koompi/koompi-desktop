"""Menubars that were never registered.

Qt 6.10 and later call RegisterWindow only on X11. On Wayland a QMenuBar exports
itself at /MenuBar/<n> on the application's connection and hides the menubar in
its window, so the daemon has to find it there, by the focused window's process.
A GtkApplication exports its own under the bus name that is also its window's app id.
"""

import subprocess
import time

from harness import (
    ADOPTED, Daemon, check, click, fresh_log, gdbus, get_menus, labels,
    menu_windows, start_mock, stop_mock, wait_until,
)


def test_wayland_qt_menubar(log):
    print("a Qt application on Wayland, which never registers")
    daemon = Daemon()
    app = start_mock(
        "mock_dbusmenu_app.py", log, 0, "org.koompi.test.QtWayland",
        "--path", "/MenuBar/2", "--no-register",
        "--decoy", "/MenuBar/1=Older Window", "--decoy", "/MenuBar=Tray Menu",
    )
    try:
        check(menu_windows() == [], "nothing registered: %s" % get_menus())
        payload = daemon.focus(app.pid)
        check(
            labels(payload) == ["File", "Tools"],
            "the newest menubar is found, not the tray's or an older window's: %s" % labels(payload),
        )
        check(
            menu_windows() == [str(ADOPTED | app.pid)] and "'/MenuBar/2'" in get_menus(),
            "it is adopted as the process's registration: %s" % get_menus(),
        )
        check(click(daemon, payload, "New", log, "event 2 clicked"), "a click reaches the application")

        payload = daemon.focus(app.pid, "another-window-of-it")
        check(
            labels(payload) == ["File", "Tools"],
            "another window of the application shows the application's menu: %s" % labels(payload),
        )
    finally:
        stop_mock(app)
    check(
        wait_until(lambda: menu_windows() == []),
        "the adopted menu goes when the application does: %s" % get_menus(),
    )
    daemon.stop()


def test_wayland_gtk_menubar(log):
    print("a GTK application on Wayland, whose window's app id is its bus name")
    app_id = "org.koompi.test.GtkApp"
    daemon = Daemon()
    app = start_mock("mock_gtk_app.py", log)
    other = subprocess.Popen(["sleep", "30"])
    try:
        payload = daemon.focus(app.pid, app_id=app_id)
        check(labels(payload) == ["File", "View"], "its menubar is found by that name: %s" % labels(payload))
        check(click(daemon, payload, "New Window", log, "new-window"), "a click reaches the application")
        check(
            daemon.focus(other.pid, app_id=app_id)["items"] == [],
            "another process that calls its window the same gets no menu",
        )
    finally:
        other.kill()
        other.wait(timeout=5)
        stop_mock(app)
        daemon.stop()


def test_no_menubar_no_menu(log):
    print("windows whose process exports no menubar")
    daemon = Daemon()
    other = start_mock(
        "mock_dbusmenu_app.py", log, 0, "org.koompi.test.QtElsewhere", "--path", "/MenuBar/1", "--no-register",
    )
    gtk = start_mock("mock_gtk_app.py", log)
    sleeper = subprocess.Popen(["sleep", "30"])
    try:
        check(
            daemon.focus(gtk.pid)["items"] == [],
            "a process with a bus connection but no menubar gets no menu, not another application's",
        )
        check(daemon.focus(sleeper.pid)["items"] == [], "a process with no bus connection gets no menu")
        check(menu_windows() == [], "nothing was adopted for either: %s" % get_menus())
    finally:
        sleeper.kill()
        sleeper.wait(timeout=5)
        stop_mock(gtk)
        stop_mock(other)
        daemon.stop()


def test_a_reused_window_address(log):
    """Hyprland hands a closed window's address to the next window it opens. A
    window with no menubar must not leave its address marked as probed for the
    application that opens next (2026-12-09: Dolphin opened after any closed
    window without a menu showed only its name, for as long as it ran)."""
    print("a window opened at a closed window's address")
    daemon = Daemon()
    nomenu = start_mock("mock_gtk_app.py", log)
    qt = start_mock(
        "mock_dbusmenu_app.py", log, 0, "org.koompi.test.QtReused", "--path", "/MenuBar/1", "--no-register",
    )
    try:
        check(daemon.focus(nomenu.pid, "0x55c3a5d25b90")["items"] == [], "the window without a menubar has no menu")
        payload = daemon.focus(qt.pid, "0x55c3a5d25b90")
        check(
            labels(payload) == ["File", "Tools"],
            "another application's window at the same address still gets its menu: %s" % labels(payload),
        )
    finally:
        stop_mock(qt)
        stop_mock(nomenu)
        daemon.stop()


def test_a_closed_window_is_probed_again(log):
    """The same process can open a window at its own closed window's address (a
    first-run dialog, then the main window), so a close forgets the address."""
    print("a closed window's address, opened again by the same application")
    daemon = Daemon()
    app = start_mock(
        "mock_dbusmenu_app.py", log, 0, "org.koompi.test.QtLate", "--path", "/MenuBar/1", "--no-register",
        "--export-after", 1.0,
    )
    try:
        check(daemon.focus(app.pid, "0x55aa")["items"] == [], "no menubar yet, no menu")
        check("EXPORTED" in app.stdout.readline(), "the application exports its menubar")
        check(
            daemon.focus(app.pid, "0x55aa")["items"] == [],
            "the same window is not probed twice",
        )
        daemon.send("closewindow 0x55aa")
        payload = daemon.focus(app.pid, "0x55aa")
        check(
            labels(payload) == ["File", "Tools"],
            "after the window closed, its address is probed again: %s" % labels(payload),
        )
    finally:
        stop_mock(app)
        daemon.stop()


def test_register_window_while_the_daemon_waits(log):
    """The probe and the menu fetch block the daemon's main thread on an
    application. RegisterWindow is answered elsewhere, and Qt's QMenuBar
    constructor waits for it, so it must not wait behind them."""
    print("RegisterWindow while the daemon waits on a slow application")
    daemon = Daemon()
    slow = start_mock(
        "mock_dbusmenu_app.py", log, 0, "org.koompi.test.QtSlow", 2.0, "--path", "/MenuBar/1", "--no-register",
    )
    try:
        daemon.send("focus %d" % slow.pid)
        time.sleep(0.5)  # inside the application's AboutToShow by now
        started = time.monotonic()
        gdbus("com.canonical.AppMenu.Registrar", "RegisterWindow", 4302, "/MenuBar/9")
        elapsed = time.monotonic() - started
        check(elapsed < 1.0, "RegisterWindow returned in %.3fs while the daemon was busy" % elapsed)
        check(labels(daemon.read()) == ["File", "Tools"], "and the slow application's menu still arrives")
    finally:
        stop_mock(slow)
        daemon.stop()


def run(tmp):
    test_wayland_qt_menubar(fresh_log(tmp, "wayland"))
    test_wayland_gtk_menubar(fresh_log(tmp, "gtk"))
    test_no_menubar_no_menu(fresh_log(tmp, "nomenu"))
    test_a_reused_window_address(fresh_log(tmp, "reused"))
    test_a_closed_window_is_probed_again(fresh_log(tmp, "closed"))
    test_register_window_while_the_daemon_waits(fresh_log(tmp, "slow"))

