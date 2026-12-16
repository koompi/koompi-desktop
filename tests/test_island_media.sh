#!/usr/bin/env bash
# The island's Now Playing page (docs/design/island-2026-11.md 4.7, 4.8; docs/navigation.md Roles), and the media popup
# gone. A probe runs the real Island, the right panel and two bar media chips in Hyprland nested in a headless KWin, on
# a private bus and its own runtime dir, beside fixture MPRIS players (python3 gi: a real Player interface with
# PlayPause, Next, Seek and Seeked). koompi-shelld is a stand-in that replays each fixture's own anchor as shelld's `mpris`
# state, logs what it is asked, and answers `unavailable` on cue. Keys are real, through wtype. It reads back: nothing
# subscribed at rest; with no player ever, the empty page and no button; toggle opening on Now Playing with the
# fixture's names and cover, the cover eight ems with the app's badge, play on its row and the seek bar spanning the page; the shown position against the player's after five seconds and held while paused; Space,
# N, P and a seek on the bus; one peek per new track at rest, none for the same title, none while open or while the
# player's window is focused; the fallback position with shelld's mpris unavailable; the switcher with two players and
# a data: cover; `controlCenter module nowPlaying` landing on the page; and, the player gone, "Nothing playing" with
# "Open Alpha" launching through koompi-launch (J03). curl is shimmed: a file:// link goes through, anything else is
# logged and refused, and the log must stay empty.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
PAGES="$SHELL_ROOT/modules/koompi/island/pages"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

# [C] keeps these patterns from matching this file in the campaign's search for leftovers
[[ -z "$(compgen -G "$SHELL_ROOT/modules/koompi/media[C]ontrols")" ]] || fail "the media popup's directory is still there"
hits="$(grep -rlE 'media[C]ontrols' "$SHELL_ROOT")"
[[ -z "$hits" ]] || fail "the shell still names the media popup: $hits"
grep -qE 'quickshell:media[C]ontrols' "$REPO_ROOT/dots/.config/hypr/hyprland/rules.lua" && fail "rules.lua still has the media popup's layer rule"
[[ -f "$PAGES/MediaPage.qml" && -d "$PAGES/media" ]] || fail "there is no Now Playing page (island/pages/MediaPage.qml and pages/media/)"
grep -rqE 'Shadow|colLayer[0-9]' "$PAGES/MediaPage.qml" "$PAGES/media" && fail "the page draws its own card or shadow on the island's surface"
for chip in bar/Media.qml verticalBar/VerticalMedia.qml; do
    grep -q 'NowPlaying\.' "$SHELL_ROOT/modules/koompi/$chip" || fail "$chip does not read NowPlaying, so the track peek has nothing to live in"
done
echo "ok   static: no media popup, its state, IPC, shortcuts or layer rule; a Now Playing page with no card of its own; the chips read NowPlaying"

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype gdbus python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2> /dev/null || { echo "skip: python3 gi not installed, static checks only"; exit 0; }

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/hr.XXXXXX)"
trap 'rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
STATE="$HOME_DIR/.local/state/quickshell"
mkdir -p "$HOME_DIR/.config/hypr" "$HOME_DIR/.config/koompi" "$STATE/user" "$HOME_DIR/.local/share/applications" \
    "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell" "$WORK/mpris"
echo greeted > "$STATE/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
echo '{"windows": {"workspaceHelp": false}, "bar": {"weather": {"enable": false}}}' > "$HOME_DIR/.config/koompi/config.json"
printf '[Desktop Entry]\nType=Application\nName=Alpha\nExec=alpha\n' > "$HOME_DIR/.local/share/applications/alpha.desktop"
printf '[Desktop Entry]\nType=Application\nName=Beta\nExec=beta\n' > "$HOME_DIR/.local/share/applications/beta.desktop"

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

# a cover for each player: alpha's a file, beta's a data: url
python3 -I - "$WORK/cover.png" <<'PY'
import struct, sys, zlib
w = h = 96
rows = b"".join(b"\0" + bytes(c for x in range(w) for c in (40 + x * 2, 90 + y, 160 - x)) for y in range(h))
chunk = lambda kind, data: struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))
png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(rows)) + chunk(b"IEND", b"")
open(sys.argv[1], "wb").write(png)
PY
cat > "$WORK/alpha.json" <<JSON
[{"title": "First song", "artist": "Alpha Artist", "album": "Alpha Album", "length_us": 215000000, "art": "file://$WORK/cover.png"},
 {"title": "Second song", "artist": "Alpha Artist", "album": "Alpha Album", "length_us": 215000000, "art": "file://$WORK/cover.png"},
 {"title": "Second song", "artist": "Alpha Artist", "album": "Alpha Album", "length_us": 215000000, "art": "file://$WORK/cover.png"},
 {"title": "Third song", "artist": "Alpha Artist", "album": "Alpha Album", "length_us": 215000000, "art": "file://$WORK/cover.png"},
 {"title": "Fourth song", "artist": "Alpha Artist", "album": "Alpha Album", "length_us": 215000000, "art": "file://$WORK/cover.png"}]
JSON
printf '[{"title": "Beta song", "artist": "Beta Artist", "album": "Beta Album", "length_us": 180000000, "art": "data:image/png;base64,%s"}]\n' \
    "$(base64 -w0 "$WORK/cover.png")" > "$WORK/beta.json"

cat > "$WORK/player.py" <<'PY'
import json, os, signal, sys, time
import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

name, identity, entry, tracks_file, state_dir, log = sys.argv[1:7]
tracks = json.load(open(tracks_file))
PATH, PLAYER = "/org/mpris/MediaPlayer2", "org.mpris.MediaPlayer2.Player"
XML = """<node>
  <interface name="org.mpris.MediaPlayer2">
    <method name="Raise"/><method name="Quit"/>
    <property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
    <property name="HasTrackList" type="b" access="read"/><property name="Identity" type="s" access="read"/>
    <property name="DesktopEntry" type="s" access="read"/>
    <property name="SupportedUriSchemes" type="as" access="read"/><property name="SupportedMimeTypes" type="as" access="read"/>
  </interface>
  <interface name="org.mpris.MediaPlayer2.Player">
    <method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/><method name="Play"/>
    <method name="Seek"><arg name="Offset" type="x" direction="in"/></method>
    <method name="SetPosition"><arg name="TrackId" type="o" direction="in"/><arg name="Position" type="x" direction="in"/></method>
    <signal name="Seeked"><arg name="Position" type="x"/></signal>
    <property name="PlaybackStatus" type="s" access="read"/><property name="Rate" type="d" access="read"/>
    <property name="Metadata" type="a{sv}" access="read"/><property name="Volume" type="d" access="read"/>
    <property name="Position" type="x" access="read"/>
    <property name="MinimumRate" type="d" access="read"/><property name="MaximumRate" type="d" access="read"/>
    <property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
    <property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
    <property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/>
  </interface>
</node>"""
st = {"index": 0, "status": "Playing", "us": 0, "mono": time.monotonic(), "wall": int(time.time() * 1000)}
conn = None


def track():
    return tracks[st["index"]]


def track_id():
    return f"/org/koompi/fixture/{name}/{st['index']}"


def position():
    us = st["us"] + (int((time.monotonic() - st["mono"]) * 1e6) if st["status"] == "Playing" else 0)
    return max(0, min(us, track()["length_us"]))


def anchor(us):
    st.update(us=max(0, min(us, track()["length_us"])), mono=time.monotonic(), wall=int(time.time() * 1000))


def metadata():
    t = track()
    md = {"mpris:trackid": GLib.Variant("o", track_id()), "mpris:length": GLib.Variant("x", t["length_us"]),
          "xesam:title": GLib.Variant("s", t["title"]), "xesam:artist": GLib.Variant("as", [t["artist"]]),
          "xesam:album": GLib.Variant("s", t["album"])}
    if t.get("art"):
        md["mpris:artUrl"] = GLib.Variant("s", t["art"])
    return md


def prop(name_):
    fixed = {"CanQuit": ("b", True), "CanRaise": ("b", False), "HasTrackList": ("b", False), "Identity": ("s", identity),
             "DesktopEntry": ("s", entry), "SupportedUriSchemes": ("as", []), "SupportedMimeTypes": ("as", []),
             "Rate": ("d", 1.0), "Volume": ("d", 1.0), "MinimumRate": ("d", 1.0), "MaximumRate": ("d", 1.0)}
    if name_ in fixed:
        return GLib.Variant(*fixed[name_])
    if name_ == "PlaybackStatus":
        return GLib.Variant("s", st["status"])
    if name_ == "Metadata":
        return GLib.Variant("a{sv}", metadata())
    if name_ == "Position":
        return GLib.Variant("x", position())
    return GLib.Variant("b", True)


def publish(*changed):
    t = track()
    state = {"bus_name": f"org.mpris.MediaPlayer2.{name}", "identity": identity, "desktop_entry": entry,
             "status": st["status"].lower(), "title": t["title"], "artists": [t["artist"]], "album": t["album"],
             "art_url": t.get("art"), "url": None, "length_us": t["length_us"], "track_id": track_id(),
             "can_play": True, "can_pause": True, "can_go_next": True, "can_go_previous": True, "can_seek": True,
             "position": {"position_us": st["us"], "at_ms": st["wall"], "rate": 1.0, "advancing": st["status"] == "Playing"}}
    tmp = os.path.join(state_dir, f".{name}.tmp")
    with open(tmp, "w") as f:
        json.dump(state, f)
    os.replace(tmp, os.path.join(state_dir, f"{name}.json"))
    if conn and changed:
        body = {n: prop(n) for n in changed}
        conn.emit_signal(None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged",
                         GLib.Variant("(sa{sv}as)", (PLAYER, body, [])))


def status(value):
    anchor(position())
    st["status"] = value
    publish("PlaybackStatus")


def skip(step):
    st["index"] = (st["index"] + step) % len(tracks)
    anchor(0)
    publish("Metadata")


def seek(us):
    anchor(us)
    publish()
    conn.emit_signal(None, PATH, PLAYER, "Seeked", GLib.Variant("(x)", (st["us"],)))


def on_call(c, sender, path, iface, method, params, invocation):
    with open(log, "a") as f:
        f.write(f"{name} {method}\n")
    if method == "PlayPause":
        status("Paused" if st["status"] == "Playing" else "Playing")
    elif method == "Play":
        status("Playing")
    elif method in ("Pause", "Stop"):
        status("Paused" if method == "Pause" else "Stopped")
    elif method in ("Next", "Previous"):
        skip(1 if method == "Next" else -1)
    elif method == "Seek":
        seek(position() + params.unpack()[0])
    elif method == "SetPosition" and params.unpack()[0] == track_id():
        seek(params.unpack()[1])
    invocation.return_value(None)


def on_bus(c, _name):
    global conn
    conn = c
    for iface in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
        c.register_object(PATH, iface, on_call, lambda c, s, p, i, n: prop(n), None)
    publish()


def stop():
    try:
        os.remove(os.path.join(state_dir, f"{name}.json"))
    except FileNotFoundError:
        pass
    loop.quit()
    return GLib.SOURCE_REMOVE


loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, stop)
Gio.bus_own_name(Gio.BusType.SESSION, f"org.mpris.MediaPlayer2.{name}", Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
loop.run()
PY

# the stand-in koompi-shelld: hello, then each subscribed service's state whenever it changes. mpris is the fixtures'
# own anchors; hyprland carries only the focused window's class, and only once the test names one
cat > "$WORK/shelld.py" <<'PY'
import json, os, select, sys
work = os.environ["WORK"]
subs, last, buf = set(), {}, b""


def emit(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


def state(service):
    if service == "mpris":
        players = []
        for f in sorted(os.listdir(f"{work}/mpris")):
            if f.endswith(".json"):
                try:
                    players.append(json.load(open(f"{work}/mpris/{f}")))
                except (OSError, ValueError):
                    pass
        playing = [p for p in players if p["status"] == "playing"]
        active = (playing or players or [{}])[0].get("bus_name")
        return {"active": active, "reason": "playing" if playing else "most_recently_active" if players else "nothing", "players": players}
    if service == "hyprland" and os.path.exists(f"{work}/active_class"):
        cls = open(f"{work}/active_class").read().strip()
        return {"connected": True, "windows": [], "workspaces": [], "workspaces_numbered": [], "active_workspace": None,
                "active_window": {"address": "0x1", "class": cls, "title": cls} if cls else None, "monitors": [], "layers": {}}
    return None


emit({"type": "hello", "protocol": 1})
while True:
    ready, _, _ = select.select([0], [], [], 0.1)
    if ready:
        chunk = os.read(0, 65536)
        if not chunk:
            break
        buf += chunk
        while b"\n" in buf:
            line, buf = buf.split(b"\n", 1)
            try:
                msg = json.loads(line)
            except ValueError:
                continue
            services = msg.get("services", [])
            with open(f"{work}/shelld.log", "a") as log:
                log.write(f"{msg.get('cmd')} {' '.join(services)}\n")
            for service in services:
                last.pop(service, None)
                if msg.get("cmd") == "subscribe":
                    subs.add(service)
                    if service == "mpris" and os.path.exists(f"{work}/mpris_unavailable"):
                        subs.discard(service)
                        emit({"type": "unavailable", "service": "mpris", "reason": "no_bus"})
                elif msg.get("cmd") == "unsubscribe":
                    subs.discard(service)
            emit({"type": "reply", "id": msg.get("id", 0), "ok": True})
    for service in sorted(subs):
        now = state(service)
        if now is not None and now != last.get(service):
            last[service] = now
            emit({"type": "state", "service": service, "state": now})
PY
printf '#!/usr/bin/env bash\nexec python3 -I "$WORK/shelld.py"\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nprintf "%%s " "$@" >> "$WORK/launch.log"\nprintf "\\n" >> "$WORK/launch.log"\n' > "$WORK/bin/koompi-launch"
REAL_CURL="$(command -v curl || echo false)"
cat > "$WORK/bin/curl" <<'SH'
#!/usr/bin/env bash
for arg in "$@"; do
    [[ "$arg" == *://* && "$arg" != file://* ]] && { printf 'curl %s\n' "$*" >> "$WORK/net.log"; exit 1; }
done
exec "$REAL_CURL" "$@"
SH
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/media_probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island
import qs.modules.koompi.bar
import qs.modules.koompi.sidebarRight

ShellRoot {
    id: probe
    property int peeks: 0
    property string peekText: ""
    property string peekShown: ""

    Island { id: island }
    SidebarRight {}

    // two bars' chips: a new track must raise one peek, not one per bar
    PanelWindow {
        anchors.bottom: true
        implicitWidth: 400
        implicitHeight: Appearance.sizes.barHeight
        color: "transparent"
        Row {
            Media {}
            Media {}
        }
    }

    Connections {
        target: GlobalStates
        function onIslandPeekRequested(spec) {
            if (spec.id !== "track")
                return;
            probe.peeks++;
            probe.peekText = spec.text;
        }
    }
    Connections {
        target: island
        // the state turns before the peekSpec binding catches up, so read both once the change has settled
        function onStateChanged() {
            Qt.callLater(() => {
                if (island.state === "peek" && island.peekSpec?.id === "track")
                    probe.peekShown = island.peekSpec.text;
            });
        }
    }

    function walk(item, out) {
        if (!item) return;
        out.push(item);
        for (const child of item.children ?? []) walk(child, out);
    }
    function named(name) {
        const out = [];
        walk(island.window?.contentItem, out);
        return out.filter(i => i.objectName === name && i.visible);
    }
    function text(name) { return probe.named(name)[0]?.text ?? "-"; }

    IpcHandler {
        target: "probe"
        function ready(): string { return String(Config.ready && Persistent.ready); }
        function snap(): string { return `${island.state} ${island.opened ? island.page : "-"}`; }
        function focused(): string {
            const item = island.window?.contentItem?.Window.window?.activeFocusItem;
            return item ? (item.objectName || `${item}`.replace(/_QMLTYPE.*|\(.*/, "")) : "none";
        }
        function players(): string { return NowPlaying.players.map(p => p.identity).join(","); }
        function track(): string { return ["media-title", "media-artist", "media-album"].map(probe.text).join("|"); }
        function shownMs(): int { return Math.round(probe.named("media-seek")[0]?.positionMs ?? -1); }
        function source(): string { const p = NowPlaying.player; return p ? (MediaClock.anchored(p.dbusName) ? "anchor" : "player") : "none"; }
        function art(): string { return String(probe.named("media-art")[0]?.status === Image.Ready); }
        function empty(): string { return `${probe.text("media-empty")}|${probe.named("media-open")[0]?.label ?? "-"}`; }
        function remembered(): string { return `${NowPlaying.lastPlayer?.name} ${NowPlaying.lastPlayer?.entry} ${NowPlaying.lastEntry?.name}`; }
        function switches(): string { return probe.named("media-switch").map(s => s.Accessible.name).join(","); }
        function pick(identity: string): void { probe.named("media-switch").find(s => s.Accessible.name === identity)?.clicked(); }
        function focusSeek(): void { probe.named("media-seek")[0]?.forceActiveFocus(); }
        // the cover is the hero, eight ems with the app's badge; play sits beside it on its row; the bar spans the page under it
        function hero(): string {
            const art = probe.named("media-art")[0], play = probe.named("media-play")[0], seek = probe.named("media-seek")[0];
            const page = probe.named("media-page")[0];
            if (!art || !play || !seek || !page)
                return "missing";
            const a = art.mapToItem(null, 0, 0), p = play.mapToItem(null, 0, play.height / 2), s = seek.mapToItem(null, 0, 0);
            return [art.width >= Appearance.font.pixelSize.normal * 8 - 0.5 ? "big" : `small ${art.width}`,
                probe.named("media-badge").length === 1 ? "badge" : "no badge",
                p.y > a.y && p.y < a.y + art.height ? "beside" : "under",
                s.y >= a.y + art.height && Math.abs(seek.width - page.width) <= 1 ? "spans" : `seek ${seek.width} of ${page.width}`].join(" ");
        }
        function peek(): string { return `${probe.peeks} ${probe.peekText}|${probe.peekShown}`; }
        function panel(): string { return String(GlobalStates.sidebarRightOpen); }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

players=()
cd "$WORK/shell"
qs -p media_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
trap 'kill "$qs_pid" "${players[@]}" 2> /dev/null' EXIT
call() { qs -p media_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
sleep 2
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
within() { local d=$(( $2 - $3 )); (( d < 0 )) && d=$(( -d )); if (( d <= $4 )); then echo "PASS $1"; else echo "FAIL $1: $2 against $3, more than $4 apart"; fi; }
keys() { wtype -k Shift_R "$@"; sleep 0.8; }
bus() { gdbus call --session --dest "org.mpris.MediaPlayer2.$1" --object-path /org/mpris/MediaPlayer2 --method "$2" "${@:3}" 2> /dev/null; }
status() { bus "$1" org.freedesktop.DBus.Properties.Get org.mpris.MediaPlayer2.Player PlaybackStatus | sed -E "s/.*'(.*)'.*/\1/"; }
position() { echo $(( $(bus "$1" org.freedesktop.DBus.Properties.Get org.mpris.MediaPlayer2.Player Position | sed -E 's/.*int64 (-?[0-9]+).*/\1/') / 1000 )); }
title() { jq -r .title "$WORK/mpris/$1.json" 2> /dev/null; }
start_player() { python3 -I "$WORK/player.py" "$1" "$2" "$1" "$WORK/$1.json" "$WORK/mpris" "$WORK/calls.log" & players+=($!); }
wait_players() { for _ in $(seq 1 40); do [[ "$(call probe players)" == "$1" ]] && break; sleep 0.25; done; }
mpris_lines() { grep -c "^$1 .*mpris" "$WORK/shelld.log" 2> /dev/null; }

check "at rest nothing has subscribed to shelld's mpris" "$(mpris_lines subscribe)" 0
call island page media; sleep 1.5
check "no player ever: the page is its empty state, with no button" "$(call probe empty)" "Nothing playing|-"
check "while the page shows, mpris is subscribed" "$(mpris_lines subscribe)" 1
call island close; sleep 0.5
check "and unsubscribed once it closes" "$(mpris_lines unsubscribe)" 1

start_player alpha "Alpha Player"
alpha=${players[-1]}
wait_players "Alpha Player"
call island toggle; sleep 1.5
check "toggle with something playing opens Now Playing" "$(call probe snap)" "open media"
check "the title, artist and album are the player's" "$(call probe track)" "First song|Alpha Artist|Alpha Album"
check "the play button has the focus" "$(call probe focused)" media-play
check "the position is shelld's anchor" "$(call probe source)" anchor
check "the file:// cover is drawn" "$(call probe art)" true
check "the cover is the hero with the app's badge, play beside it, the bar spanning the page under them" "$(call probe hero)" "big badge beside spans"
sleep 5
shown="$(call probe shownMs)"; real="$(position alpha)"
within "five seconds in, the shown position is within a second of the player's" "$shown" "$real" 1000
check "and it has moved" "$(( shown >= 4000 ))" 1
keys -k space
check "Space pauses the player on the bus" "$(status alpha)" Paused
held="$(call probe shownMs)"; sleep 1.5
check "paused, the shown position holds" "$(call probe shownMs)" "$held"
call probe focusSeek; sleep 0.3
before="$(position alpha)"; keys -k Right
within "Right on the seek bar seeks five seconds" "$(( $(position alpha) - before ))" 5000 300
check "and stays on the page" "$(call probe snap)" "open media"
within "the shown position follows the seek" "$(call probe shownMs)" "$(position alpha)" 300
keys -k n
check "N skips to the next track" "$(title alpha)" "Second song"
keys -k p
check "P goes back" "$(title alpha)" "First song"
check "the island open, a new track raises no peek" "$(call probe peek)" "0 |"
keys -k Escape
check "Escape closes the island" "$(call probe snap)" "rest -"
check "and shelld's mpris is unsubscribed again" "$(mpris_lines unsubscribe)" 2

bus alpha org.mpris.MediaPlayer2.Player.Next > /dev/null; sleep 1
check "a new track at rest peeks its title and artist, once for two chips" "$(call probe peek)" "1 Second song · Alpha Artist|Second song · Alpha Artist"
bus alpha org.mpris.MediaPlayer2.Player.Next > /dev/null; sleep 1
check "the same title again raises none" "$(title alpha) $(call probe peek | cut -d' ' -f1)" "Second song 1"
echo alpha > "$WORK/active_class"; sleep 0.5
bus alpha org.mpris.MediaPlayer2.Player.Next > /dev/null; sleep 1
check "with the player's window focused a new track raises none" "$(title alpha) $(call probe peek | cut -d' ' -f1)" "Third song 1"
: > "$WORK/active_class"; sleep 0.5
bus alpha org.mpris.MediaPlayer2.Player.Next > /dev/null; sleep 1
check "focus elsewhere, the next one peeks" "$(call probe peek | cut -d'|' -f1)" "2 Fourth song · Alpha Artist"

touch "$WORK/mpris_unavailable"
bus alpha org.mpris.MediaPlayer2.Player.Play > /dev/null
call island page media; sleep 1.5
check "with shelld's mpris unavailable the page reads the player itself" "$(call probe source)" player
first="$(call probe shownMs)"; sleep 3
shown="$(call probe shownMs)"; real="$(position alpha)"
within "and the position still moves" "$(( shown - first ))" 3000 700
within "and is within a second of the player's" "$shown" "$real" 1000
call island close; sleep 0.5
rm -f "$WORK/mpris_unavailable"

start_player beta "Beta Player"
wait_players "Alpha Player,Beta Player"
call island page media; sleep 1.5
check "two players: the switcher lists both" "$(call probe switches)" "Alpha Player,Beta Player"
call probe pick "Beta Player"; sleep 0.8
check "a tab picks a player" "$(call probe track | cut -d'|' -f1)" "Beta song"
check "its data: cover is decoded and drawn" "$(call probe art)" true
call probe pick "Alpha Player"; sleep 0.8
check "and the other" "$(call probe track | cut -d'|' -f1)" "Fourth song"
kill "${players[-1]}"; wait_players "Alpha Player"; sleep 0.5
check "one player again: no switcher" "$(call probe switches)" ""
call island close; sleep 0.5

call controlCenter module nowPlaying; sleep 1.5
check "controlCenter module nowPlaying opens the island's page, not the panel" "$(call probe snap) $(call probe panel)" "open media false"
call island close; sleep 0.5

kill "$alpha"; wait_players ""
call island page media; sleep 1.5
check "the player gone: Nothing playing, and Open Alpha" "$(call probe empty)" "Nothing playing|Open Alpha"
check "what it was is still known" "$(call probe remembered)" "Alpha Player alpha Alpha"
check "the open button has the focus" "$(call probe focused)" media-open
keys -k space; sleep 0.5
check "Open Alpha closes the island" "$(call probe snap)" "rest -"

kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
echo DONE
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" REAL_CURL="$REAL_CURL" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 300 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep -E '^(PASS|FAIL) ' "$WORK/kwin.log"
plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
grep -qx DONE "$WORK/kwin.log" || { tail -30 "$WORK/kwin.log" >&2; grep -E 'WARN|ERROR' <<< "$plain" | tail -20 >&2; fail "the probe did not finish"; }
grep -q '^FAIL ' "$WORK/kwin.log" && { grep -E 'WARN|ERROR' <<< "$plain" | grep -v 'Signal detected' | head -40 >&2; fail "Now Playing did not behave as the design says"; }
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|island: page|media/|NowPlaying|MediaClock' <<< "$plain")"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" >&2; fail "the page logged errors"; }
grep -qxF -- '--registered --id alpha -- alpha ' "$WORK/launch.log" 2> /dev/null \
    || fail "Open Alpha did not launch the remembered app through koompi-launch: $(cat "$WORK/launch.log" 2> /dev/null)"
(( $(grep -c '' "$WORK/launch.log") == 1 )) || fail "something else launched: $(cat "$WORK/launch.log")"
[[ ! -s "$WORK/net.log" ]] || { cat "$WORK/net.log" >&2; fail "something reached for the network"; }
echo "ok   island media: Now Playing on toggle, the anchor's position and the player's without it, Space N P and a seek on the bus, one peek per new track at rest, the switcher, module nowPlaying, Open Alpha through koompi-launch, nothing fetched"
