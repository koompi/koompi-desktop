#!/usr/bin/env python3
"""A notification server and a logind on one private bus, for tests/test_todo_reminders.sh.

argv: <log file> <lock flag file>. Each Notify call is appended to the log as one JSON line. The session's LockedHint
reads true while the flag file exists. Prints "ready" once both names are owned.
"""

import json
import os
import sys

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

LOG, LOCK = sys.argv[1], sys.argv[2]

NOTIFY_XML = """<node><interface name="org.freedesktop.Notifications">
<method name="Notify"><arg type="s" direction="in"/><arg type="u" direction="in"/><arg type="s" direction="in"/>
<arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="as" direction="in"/>
<arg type="a{sv}" direction="in"/><arg type="i" direction="in"/><arg type="u" direction="out"/></method>
</interface></node>"""
USER_XML = """<node><interface name="org.freedesktop.login1.User"><property name="Display" type="(so)" access="read"/>
</interface></node>"""
SESSION_XML = """<node><interface name="org.freedesktop.login1.Session"><property name="LockedHint" type="b" access="read"/>
</interface></node>"""
SESSION_PATH = "/org/freedesktop/login1/session/standin"
sent = [0]


def notify(conn, sender, path, iface, method, params, invocation):
    app, _, icon, summary, body, _, hints, timeout = params.unpack()
    sent[0] += 1
    with open(LOG, "a", encoding="utf-8") as f:
        f.write(json.dumps({"app": app, "summary": summary, "body": body, "hints": hints, "timeout": timeout}) + "\n")
    invocation.return_value(GLib.Variant("(u)", (sent[0],)))


def prop(value):
    def get(conn, sender, path, iface, name):
        return value()

    return get


def register(conn, xml, path, method=None, get=None):
    info = Gio.DBusNodeInfo.new_for_xml(xml).interfaces[0]
    conn.register_object(path, info, method, get, None)


def main():
    conn = Gio.bus_get_sync(Gio.BusType.SESSION, None)
    register(conn, NOTIFY_XML, "/org/freedesktop/Notifications", method=notify)
    register(conn, USER_XML, "/org/freedesktop/login1/user/self", get=prop(lambda: GLib.Variant("(so)", ("standin", SESSION_PATH))))
    register(conn, SESSION_XML, SESSION_PATH, get=prop(lambda: GLib.Variant("b", os.path.exists(LOCK))))
    for name in ("org.freedesktop.Notifications", "org.freedesktop.login1"):
        reply = conn.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus", "org.freedesktop.DBus", "RequestName",
                               GLib.Variant("(su)", (name, 4)), None, Gio.DBusCallFlags.NONE, -1, None)
        if reply.unpack()[0] != 1:
            sys.exit(f"could not own {name}")
    print("ready", flush=True)
    GLib.MainLoop().run()


main()
