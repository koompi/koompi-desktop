#!/usr/bin/env python3
"""A fixture MPRIS player for test_shelld.py, the shape tests/test_media_empty_state.sh uses.

It owns org.mpris.MediaPlayer2.fixture on whatever session bus it is started on, prints
`ready` once the name is held, and takes one word per stdin line: `pause`, `play`,
`quit`. Position advances with the clock while playing and freezes while paused; `Seek`
moves it and emits `Seeked`, which is all a player is required to say about position.
"""

import sys
import time

import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib  # noqa: E402

NAME = "org.mpris.MediaPlayer2.fixture"
PATH = "/org/mpris/MediaPlayer2"
PLAYER = "org.mpris.MediaPlayer2.Player"
XML = """<node>
  <interface name="org.mpris.MediaPlayer2">
    <method name="Raise"/><method name="Quit"/>
    <property name="CanQuit" type="b" access="read"/>
    <property name="CanRaise" type="b" access="read"/>
    <property name="HasTrackList" type="b" access="read"/>
    <property name="Identity" type="s" access="read"/>
    <property name="DesktopEntry" type="s" access="read"/>
  </interface>
  <interface name="org.mpris.MediaPlayer2.Player">
    <method name="PlayPause"/><method name="Next"/><method name="Previous"/>
    <method name="Seek"><arg name="Offset" type="x" direction="in"/></method>
    <property name="PlaybackStatus" type="s" access="read"/>
    <property name="Rate" type="d" access="read"/>
    <property name="Metadata" type="a{sv}" access="read"/>
    <property name="Position" type="x" access="read"/>
    <property name="CanControl" type="b" access="read"/>
    <property name="CanPlay" type="b" access="read"/>
    <property name="CanPause" type="b" access="read"/>
    <property name="CanGoNext" type="b" access="read"/>
    <property name="CanGoPrevious" type="b" access="read"/>
    <property name="CanSeek" type="b" access="read"/>
  </interface>
</node>"""


class Fixture:
    def __init__(self):
        self.conn = None
        self.playing = True
        self.anchor_us = 42_000_000
        self.anchor_at = time.monotonic()

    def position(self):
        if not self.playing:
            return self.anchor_us
        return self.anchor_us + int((time.monotonic() - self.anchor_at) * 1_000_000)

    def props(self):
        return {
            "CanQuit": GLib.Variant("b", True),
            "CanRaise": GLib.Variant("b", False),
            "HasTrackList": GLib.Variant("b", False),
            "Identity": GLib.Variant("s", "Fixture Player"),
            "DesktopEntry": GLib.Variant("s", "fixture"),
            "PlaybackStatus": GLib.Variant("s", "Playing" if self.playing else "Paused"),
            "Rate": GLib.Variant("d", 1.0),
            "Metadata": GLib.Variant(
                "a{sv}",
                {
                    "mpris:trackid": GLib.Variant("o", "/org/koompi/fixture/track/1"),
                    "mpris:length": GLib.Variant("x", 180_000_000),
                    "xesam:title": GLib.Variant("s", "Fixture track"),
                    "xesam:artist": GLib.Variant("as", ["Fixture artist"]),
                },
            ),
            "Position": GLib.Variant("x", self.position()),
            "CanControl": GLib.Variant("b", True),
            "CanPlay": GLib.Variant("b", True),
            "CanPause": GLib.Variant("b", True),
            "CanGoNext": GLib.Variant("b", False),
            "CanGoPrevious": GLib.Variant("b", False),
            "CanSeek": GLib.Variant("b", True),
        }

    def set_playing(self, playing):
        if playing == self.playing:
            return
        self.anchor_us, self.anchor_at = self.position(), time.monotonic()
        self.playing = playing
        changed = {"PlaybackStatus": self.props()["PlaybackStatus"]}
        self.conn.emit_signal(
            None,
            PATH,
            "org.freedesktop.DBus.Properties",
            "PropertiesChanged",
            GLib.Variant("(sa{sv}as)", (PLAYER, changed, [])),
        )

    def seek(self, offset_us):
        self.anchor_us, self.anchor_at = max(0, self.position() + offset_us), time.monotonic()
        self.conn.emit_signal(None, PATH, PLAYER, "Seeked", GLib.Variant("(x)", (self.anchor_us,)))

    def call(self, _conn, _sender, _path, _iface, method, params, invocation):
        if method == "PlayPause":
            self.set_playing(not self.playing)
        elif method == "Seek":
            self.seek(params.unpack()[0])
        invocation.return_value(None)

    def acquired(self, conn, _name):
        self.conn = conn
        print("ready", flush=True)

    def bus(self, conn, _name):
        for iface in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
            conn.register_object(PATH, iface, self.call, lambda c, s, p, i, n: self.props()[n], None)


def main():
    fixture = Fixture()
    loop = GLib.MainLoop()

    def command(channel, _condition):
        word = channel.readline().strip()
        if word in ("", "quit"):
            loop.quit()
            return False
        if word in ("play", "pause"):
            fixture.set_playing(word == "play")
        return True

    Gio.bus_own_name(
        Gio.BusType.SESSION, NAME, Gio.BusNameOwnerFlags.NONE, fixture.bus, fixture.acquired, None
    )
    GLib.io_add_watch(GLib.IOChannel.unix_new(sys.stdin.fileno()), GLib.IO_IN | GLib.IO_HUP, command)
    GLib.timeout_add_seconds(120, loop.quit)
    loop.run()


if __name__ == "__main__":
    main()
