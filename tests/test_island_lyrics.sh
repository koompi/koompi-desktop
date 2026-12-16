#!/usr/bin/env bash
# The lyrics column on the island's Now Playing page and its consent (docs/design/island-2026-11.md 4.7, 8; PROTOCOL.md
# `lyrics`). A probe runs the real Island in Hyprland nested in a headless KWin, on a private bus and its own runtime
# dir, beside fixture MPRIS players (python3 gi). koompi-shelld is a stand-in that replays the `lyrics` state the test
# writes, logs every command it is sent, answers `unavailable` on cue and exits on cue; nothing here is the real daemon
# and nothing can fetch. It reads back: no subscribe at rest; open, one subscribe and `configure` with online off; a
# local synced state goes under the seek bar at the page's own width, puts the source line one step under the lines, lights lines[index], moves with the
# index (sliding, or a swap with Reduce Motion)
# and seeks on a click; plain lyrics say "Not timed"; Y and the toggle hide the column for the session; another player
# than shelld's shows none; needs_consent is one row naming what is sent, with no lookup until the button, then one;
# searching disables it; "Always look up" writes island.lyrics.online and sends configure; not_found and offline, and
# Try again; configure again after an outage and after a daemon restart; unsubscribe on close; island.lyrics.enable off
# subscribes nothing. Statically: every 'lrclib' in the shell is a user-facing string (the translation files hold nothing else). curl is shimmed and must stay unused.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
MEDIA="$SHELL_ROOT/modules/koompi/island/pages/media"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -f "$SHELL_ROOT/services/Lyrics.qml" ]] || fail "there is no Lyrics service (services/Lyrics.qml)"
[[ -n "$(compgen -G "$MEDIA/Lyrics*.qml")" ]] || fail "the Now Playing page has no lyrics parts (island/pages/media/Lyrics*.qml)"
grep -q 'property var lyrics' "$SHELL_ROOT/services/ShellServices.qml" || fail "ShellServices keeps no lyrics state"
named="$(grep -rn --exclude-dir=translations 'lrclib' "$SHELL_ROOT" | grep -v 'Translation\.tr("[^"]*lrclib\.net[^"]*")')"
[[ -z "$named" ]] || fail "the shell names lrclib outside a user-facing string: $named"
grep -rqE 'https?://[^" ]*lrclib' "$SHELL_ROOT" && fail "the shell holds an lrclib URL"
grep -rqE 'Shadow|colLayer[0-9]' "$MEDIA"/Lyrics*.qml && fail "the lyrics draw their own card or shadow on the island's surface"
echo "ok   static: a Lyrics service and parts, ShellServices keeps lyrics, lrclib only in user-facing strings, no card"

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
mkdir -p "$HOME_DIR/.config/hypr" "$HOME_DIR/.config/koompi" "$STATE/user" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell" "$WORK/mpris"
echo greeted > "$STATE/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
echo '{"windows": {"workspaceHelp": false}, "bar": {"weather": {"enable": false}}}' > "$HOME_DIR/.config/koompi/config.json"

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

echo '[{"title": "Alpha song", "artist": "Alpha Artist", "album": "Alpha Album", "length_us": 215000000}]' > "$WORK/alpha.json"
echo '[{"title": "Beta song", "artist": "Beta Artist", "album": "Beta Album", "length_us": 180000000}]' > "$WORK/beta.json"

# the fixture player of test_island_media.sh, with a track's xesam:url when it names one
cat > "$WORK/player.py" <<'PY'
import os, signal, sys, time, json
import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

name, identity, entry, tracks_file, log = sys.argv[1:6]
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
st = {"index": 0, "status": "Playing", "us": 0, "mono": time.monotonic()}
conn = None


def track():
    return tracks[st["index"]]


def track_id():
    return f"/org/koompi/fixture/{name}/{st['index']}"


def position():
    us = st["us"] + (int((time.monotonic() - st["mono"]) * 1e6) if st["status"] == "Playing" else 0)
    return max(0, min(us, track()["length_us"]))


def anchor(us):
    st.update(us=max(0, min(us, track()["length_us"])), mono=time.monotonic())


def metadata():
    t = track()
    md = {"mpris:trackid": GLib.Variant("o", track_id()), "mpris:length": GLib.Variant("x", t["length_us"]),
          "xesam:title": GLib.Variant("s", t["title"]), "xesam:artist": GLib.Variant("as", [t["artist"]]),
          "xesam:album": GLib.Variant("s", t["album"])}
    for key, field in (("mpris:artUrl", "art"), ("xesam:url", "url")):
        if t.get(field):
            md[key] = GLib.Variant("s", t[field])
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


def changed(*names):
    conn.emit_signal(None, PATH, "org.freedesktop.DBus.Properties", "PropertiesChanged",
                     GLib.Variant("(sa{sv}as)", (PLAYER, {n: prop(n) for n in names}, [])))


def seek(us):
    anchor(us)
    conn.emit_signal(None, PATH, PLAYER, "Seeked", GLib.Variant("(x)", (st["us"],)))


def on_call(c, sender, path, iface, method, params, invocation):
    with open(log, "a") as f:
        f.write(f"{name} {method} {params.unpack() if params else ''}\n")
    if method in ("PlayPause", "Play", "Pause", "Stop"):
        anchor(position())
        st["status"] = {"PlayPause": "Paused" if st["status"] == "Playing" else "Playing", "Play": "Playing",
                        "Pause": "Paused", "Stop": "Stopped"}[method]
        changed("PlaybackStatus")
    elif method in ("Next", "Previous"):
        st["index"] = (st["index"] + (1 if method == "Next" else -1)) % len(tracks)
        anchor(0)
        changed("Metadata")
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


loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, lambda: loop.quit() or GLib.SOURCE_REMOVE)
Gio.bus_own_name(Gio.BusType.SESSION, f"org.mpris.MediaPlayer2.{name}", Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
loop.run()
PY

# the stand-in koompi-shelld: every command logged as JSON; lyrics replays $WORK/lyrics.json whenever it changes, goes
# unavailable while $WORK/lyrics_down exists, and a lookup on a track without lyrics turns it to searching
cat > "$WORK/shelld.py" <<'PY'
import json, os, select, sys
work = os.environ["WORK"]
subs, buf, last, down = set(), b"", None, False


def emit(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


def read():
    try:
        return open(f"{work}/lyrics.json").read()
    except OSError:
        return None


emit({"type": "hello", "protocol": 1, "daemon": "koompi-shelld", "version": "stand-in", "services": ["mpris", "lyrics"]})
while not os.path.exists(f"{work}/shelld_exit"):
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
            with open(f"{work}/shelld.log", "a") as log:
                log.write(json.dumps({k: v for k, v in msg.items() if k != "id"}, sort_keys=True) + "\n")
            for service in msg.get("services", []):
                if msg.get("cmd") == "subscribe":
                    subs.add(service)
                    last = None if service == "lyrics" else last
                elif msg.get("cmd") == "unsubscribe":
                    subs.discard(service)
            now = json.loads(read() or "null")
            if msg.get("cmd") == "lookup" and now and now["status"] in ("needs_consent", "not_found", "offline"):
                now["status"] = "searching"
                with open(f"{work}/.lyrics.tmp", "w") as f:
                    json.dump(now, f)
                os.replace(f"{work}/.lyrics.tmp", f"{work}/lyrics.json")
            emit({"type": "reply", "id": msg.get("id"), "ok": True})
    if "lyrics" not in subs:
        continue
    if os.path.exists(f"{work}/lyrics_down"):
        if not down:
            down, last = True, None
            emit({"type": "unavailable", "service": "lyrics", "reason": "disconnected", "message": "stand-in"})
        continue
    down, text = False, read()
    if text is not None and text != last:
        last = text
        emit({"type": "state", "service": "lyrics", "serial": 1, "state": json.loads(text)})
PY
printf '#!/usr/bin/env bash\nexec python3 -I "$WORK/shelld.py"\n' > "$WORK/bin/koompi-shelld"
cat > "$WORK/bin/curl" <<'SH'
#!/usr/bin/env bash
printf 'curl %s\n' "$*" >> "$WORK/net.log"
exit 1
SH
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/lyrics_probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island

ShellRoot {
    id: probe
    property string flight: "none"

    Island { id: island }

    // a line change slides the list for elementMove's 200 ms; with Reduce Motion it has landed by 50
    Timer {
        id: settle
        interval: 50
        onTriggered: {
            const list = probe.named("lyrics-lines")[0];
            probe.flight = list ? (Math.abs(list.offset - list.target) > 0.5 ? "moving" : "landed") : "none";
        }
    }
    Connections {
        target: Lyrics
        function onIndexChanged() { settle.restart(); }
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
    function one(name) { return probe.named(name)[0] ?? null; }

    IpcHandler {
        target: "probe"
        function ready(): string { return String(Config.ready && Persistent.ready); }
        function players(): string { return NowPlaying.players.map(p => p.identity).join(","); }
        function pickPlayer(identity: string): void { NowPlaying.select(NowPlaying.players.find(p => p.identity === identity)); }
        function width(): int { return Math.round(probe.one("media-page")?.implicitWidth ?? -1); }
        function face(): string {
            const page = probe.one("media-page");
            return !page || !page.lyrics ? "-" : `${page.lyrics}${page.lyrics === "lines" ? (page.beside ? " beside" : " under") : ""}`;
        }
        function lit(): string { return probe.named("lyrics-line").find(l => l.lit)?.text ?? "-"; }
        function flown(): string { return probe.flight; }
        function source(): string { return probe.one("lyrics-source")?.text ?? "-"; }
        // how far the source line sits under the timed lines' own height: one spacing step, not at the column's foot
        function under(): string {
            const lines = probe.one("lyrics-lines"), source = probe.one("lyrics-source");
            if (!lines || !source)
                return "-";
            const gap = Math.round(source.mapToItem(lines, 0, 0).y - lines.fullHeight);
            return gap <= Appearance.spacing.normal + 1 ? "under" : `${gap} px under`;
        }
        // whether the column is taller than its lines and source line need, so a stretch would show
        function slack(): string {
            const column = probe.one("lyrics-column");
            return column && column.height > column.implicitHeight + 1 ? "taller" : `fits (${column?.height} of ${column?.implicitHeight})`;
        }
        function untimed(): string { return String(!!probe.one("lyrics-untimed")); }
        function pick(n: int): void { probe.named("lyrics-line").find(l => l.index === n)?.pick(); }
        function toggle(): string { const t = probe.one("lyrics-toggle"); return t ? `true ${t.Accessible.checked}` : "false"; }
        function ask(): string {
            const button = probe.one("lyrics-lookup"), always = probe.one("lyrics-always");
            return [probe.one("lyrics-message")?.text ?? "-", button ? `${button.label} ${button.enabled}` : "-",
                always ? String(always.checked) : "-", probe.one("lyrics-sends")?.text ?? "-", String(!!probe.one("lyrics-searching"))].join("|");
        }
        // a pointer reaches only an enabled button
        function lookup(): void { const b = probe.one("lyrics-lookup"); if (b?.enabled) b.clicked(); }
        function always(): void { probe.one("lyrics-always")?.clicked(); }
        function reduce(on: bool): void { Config.options.appearance.reduceMotion = on; }
        function enable(on: bool): void { Config.options.island.lyrics.enable = on; }
        function outage(): string { return ShellServices.outageOf("lyrics") || "-"; }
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
qs -p lyrics_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
trap 'kill "$qs_pid" "${players[@]}" 2> /dev/null' EXIT
call() { qs -p lyrics_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
sleep 2
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
keys() { wtype -k Shift_R "$@"; sleep 0.8; }
start_player() { python3 -I "$WORK/player.py" "$1" "$2" "$1" "$WORK/$1.json" "$WORK/calls.log" & players+=($!); }
wait_players() { for _ in $(seq 1 40); do [[ "$(call probe players)" == "$1" ]] && break; sleep 0.25; done; }
count() { jq -c "select($1)" "$WORK/shelld.log" 2> /dev/null | grep -c ''; }
subs() { count '.cmd == "subscribe" and (.services | index("lyrics"))'; }
configured() { count ".cmd == \"configure\" and .service == \"lyrics\" and .online == $1"; }
lookups() { count '.cmd == "lookup" and .service == "lyrics"'; }
LINES='[{"t_ms": 0, "text": "Line one"}, {"t_ms": 4000, "text": "Line two"}, {"t_ms": 8000, "text": "Line three"}, {"t_ms": 12000, "text": "Line four"}, {"t_ms": 16000, "text": "Line five"}]'
# put STATUS [INDEX] [SYNCED] [SOURCE]: the lyrics state for alpha's track, written whole so the stand-in never reads half
put() {
    local lines="[]" source=null track='{"bus_name": "org.mpris.MediaPlayer2.alpha", "title": "Alpha song", "artist": "Alpha Artist", "length_us": 215000000}'
    case $1 in local | cached) lines="$LINES" source="\"${4:-sidecar}\"" ;; none) track=null ;; esac
    [[ ${3:-true} == false ]] && lines="$(jq -c 'map(.t_ms = null)' <<< "$LINES")"
    printf '{"track": %s, "status": "%s", "synced": %s, "lines": %s, "index": %s, "source": %s}\n' \
        "$track" "$1" "${3:-true}" "$lines" "${2:--1}" "$source" > "$WORK/.put" && mv "$WORK/.put" "$WORK/lyrics.json"
    sleep 0.8
}

put none
check "at rest nothing has subscribed to shelld's lyrics" "$(subs)" 0
start_player alpha "Alpha Player"; wait_players "Alpha Player"
call island page media; sleep 1.5
check "the page open, lyrics is subscribed" "$(subs)" 1
check "and told online is off" "$(configured false)" 1
narrow="$(call probe width)"
check "no lyrics for the track: no column, no toggle" "$(call probe face) $(call probe toggle)" "- false"

put local 1
check "a local synced state puts the lines under the seek bar" "$(call probe face)" "lines under"
check "and the page keeps its width" "$(call probe width)" "$narrow"
check "the lit line is lines[index]" "$(call probe lit)" "Line two"
check "the source line names the file" "$(call probe source)" "From a file beside the song"
check "and sits under the lines, not at the column's foot" "$(call probe under)" "under"
put local 2
check "index + 1 lights the next line" "$(call probe lit)" "Line three"
check "and the list slides to it" "$(call probe flown)" moving
call probe reduce true; sleep 0.3
put local 3
check "with Reduce Motion the list swaps" "$(call probe lit) $(call probe flown)" "Line four landed"
call probe reduce false
call probe pick 2; sleep 0.8
check "a click on a line seeks the player to it" "$(grep -c "^alpha SetPosition ('/org/koompi/fixture/alpha/0', 8000000)" "$WORK/calls.log")" 1

put cached -1 false cache
check "plain lyrics: nothing lit, Not timed, saved on this computer" \
    "$(call probe face)|$(call probe lit)|$(call probe untimed)|$(call probe source)" "lines under|-|true|Saved on this computer"
check "the toggle shows and is on" "$(call probe toggle)" "true true"
keys -k y
check "Y hides the column for the session" "$(call probe face) $(call probe width) $(call probe toggle)" "- $narrow true false"
keys -k y
check "Y again brings it back" "$(call probe face)" "lines under"

start_player beta "Beta Player"; wait_players "Alpha Player,Beta Player"
call probe pickPlayer "Beta Player"; sleep 0.8
check "the page on another player than shelld's: no column, no toggle" "$(call probe face) $(call probe toggle)" "- false"
call probe pickPlayer "Alpha Player"; sleep 0.8
check "back on alpha the column returns" "$(call probe face)" "lines under"
put local 1
check "with the switcher showing, the column is no taller than its lines and source line, one step under them" \
    "$(call probe slack | cut -d' ' -f1) $(call probe under)" "fits under"
kill "${players[-1]}"; wait_players "Alpha Player"

put needs_consent
check "needs_consent: one compact row under the player, the page keeps its width" "$(call probe face) $(call probe width)" "ask $narrow"
check "it says so, offers the lookup and names what is sent" "$(call probe ask)" \
    "No lyrics on this computer|Look up online true|false|Sends the title, artist, album and length to lrclib.net|false"
check "nothing was looked up, and online is still off" "$(lookups) $(configured false) $(configured true)" "0 1 0"
call probe lookup; sleep 0.8
check "Look up online sends exactly one lookup" "$(lookups)" 1
check "searching: the button is off and an indicator shows" "$(call probe ask)" \
    "No lyrics on this computer|Look up online false|false|Sends the title, artist, album and length to lrclib.net|true"

put needs_consent
call probe always; sleep 1
check "Always look up writes island.lyrics.online true" "$(jq -r '.island.lyrics.online' "$HOME/.config/koompi/config.json")" true
check "and sends configure online true" "$(configured true)" 1
check "and the box is ticked" "$(call probe ask | cut -d'|' -f3)" true

put not_found
check "not_found: No lyrics found and nothing to press" "$(call probe ask)" "No lyrics found|-|-|-|false"
put offline
check "offline: Could not reach lrclib.net and Try again" "$(call probe ask | cut -d'|' -f1-2)" "Could not reach lrclib.net|Try again true"
sleep 2
check "neither repeats the request by itself" "$(lookups)" 1
call probe lookup; sleep 0.8
check "Try again sends one lookup" "$(lookups)" 2

put local 1
touch "$WORK/lyrics_down"; sleep 1
check "an outage takes the column away" "$(call probe outage) $(call probe face)" "disconnected -"
rm -f "$WORK/lyrics_down"; sleep 1
check "the first state after it sends the user's choice again" "$(configured true)" 2
check "and the column is back" "$(call probe face)" "lines under"
touch "$WORK/shelld_exit"; sleep 1; rm -f "$WORK/shelld_exit"; sleep 5
check "after a daemon restart lyrics is subscribed again" "$(subs)" 2
check "and told the user's choice again" "$(configured true)" 3
check "and the column is back" "$(call probe face)" "lines under"

call island close; sleep 0.8
check "closing the page unsubscribes lyrics" "$(count '.cmd == "unsubscribe" and (.services | index("lyrics"))')" 1
call probe enable false; sleep 0.3
call island page media; sleep 1.5
check "island.lyrics.enable off: no subscribe on open" "$(subs)" 2
check "and no column and no toggle" "$(call probe face) $(call probe toggle)" "- false"
call island close; sleep 0.5

kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
echo DONE
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 300 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep -E '^(PASS|FAIL) ' "$WORK/kwin.log"
plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
grep -qx DONE "$WORK/kwin.log" || { tail -30 "$WORK/kwin.log" >&2; grep -E 'WARN|ERROR' <<< "$plain" | tail -20 >&2; fail "the probe did not finish"; }
grep -q '^FAIL ' "$WORK/kwin.log" && { grep -E 'WARN|ERROR' <<< "$plain" | grep -v 'Signal detected' | head -40 >&2; fail "the lyrics did not behave as the design says"; }
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|island: page|media/|Lyrics' <<< "$plain")"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" >&2; fail "the page logged errors"; }
[[ ! -s "$WORK/net.log" ]] || { cat "$WORK/net.log" >&2; fail "something reached for the network"; }
echo "ok   island lyrics: subscribed only while the page shows, configure on subscribe, after an outage and a restart, the lines under the seek bar at the page's own width with lines[index] lit, a slide or a swap, a click seeks, Not timed, Y hides it, none for another player, one lookup only on a press, Always look up, not_found, offline and Try again, enable off, nothing fetched"
