#!/usr/bin/env python3
# SPDX-FileCopyrightText: 2026 KOOMPI
# SPDX-License-Identifier: GPL-3.0-only
"""appmenu_registrar_mock.py: com.canonical.AppMenu.Registrar on the session bus, for tests.

Prints "owned" once it has the name, then one line per call it gets:
  RegisterSurfaceMenu PID SERVICE PATH | RegisterWindow WINDOW SENDER PATH | UnregisterWindow ID
GetMenus answers with what it was told, one entry per pid or window, newest wins.
Run it only on a private bus (dbus-run-session with tests/private-bus.conf).
"""
import sys

from gi.repository import Gio, GLib

XML = """
<node>
  <interface name="com.canonical.AppMenu.Registrar">
    <method name="RegisterWindow"><arg type="u" direction="in"/><arg type="o" direction="in"/></method>
    <method name="UnregisterWindow"><arg type="u" direction="in"/></method>
    <method name="GetMenuForWindow"><arg type="u" direction="in"/><arg type="s" direction="out"/><arg type="o" direction="out"/></method>
    <method name="GetMenus"><arg type="a(uso)" direction="out"/></method>
    <method name="RegisterSurfaceMenu"><arg type="u" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/></method>
  </interface>
</node>
"""

menus = {}


def say(*words):
    print(" ".join(str(w) for w in words), flush=True)


def on_call(conn, sender, path, iface, method, params, invocation):
    args = params.unpack()
    if method == "RegisterSurfaceMenu":
        pid, service, menu_path = args
        menus[pid] = (service, menu_path)
        say(method, pid, service, menu_path)
    elif method == "RegisterWindow":
        menus[args[0]] = (sender, args[1])
        say(method, args[0], sender, args[1])
    elif method == "UnregisterWindow":
        menus.pop(args[0], None)
        say(method, args[0])
    elif method == "GetMenuForWindow":
        service, menu_path = menus.get(args[0], ("", "/"))
        invocation.return_value(GLib.Variant("(so)", (service, menu_path)))
        return
    elif method == "GetMenus":
        entries = [(key, s, p if p.startswith("/") else "/") for key, (s, p) in menus.items()]
        invocation.return_value(GLib.Variant("(a(uso))", (entries,)))
        return
    invocation.return_value(None)


def main():
    loop = GLib.MainLoop()
    bus = Gio.bus_get_sync(Gio.BusType.SESSION)
    node = Gio.DBusNodeInfo.new_for_xml(XML)
    bus.register_object("/com/canonical/AppMenu/Registrar", node.interfaces[0], on_call, None, None)
    Gio.bus_own_name_on_connection(
        bus, "com.canonical.AppMenu.Registrar", Gio.BusNameOwnerFlags.NONE,
        lambda *_: say("owned"), lambda *_: (say("lost"), loop.quit()))
    loop.run()


if __name__ == "__main__":
    sys.exit(main())
