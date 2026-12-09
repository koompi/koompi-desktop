#!/usr/bin/env bash
# A video's idle inhibit holds off hypridle: the shipped dots/.config/hypr/hypridle.conf, its timeouts cut
# to seconds and its commands to markers, runs in a nested Hyprland (tests/with-nested-hyprland.sh).
#
#   control   nothing held: every listener fires, so a quiet hold below means something
#   dbus      org.freedesktop.ScreenSaver.Inhibit, as a browser playing a video calls it: no listener
#             fires past its timeout while held, and every one fires once UnInhibit releases it
#   wayland   a window's zwp_idle_inhibitor_v1, as mpv holds it: the same, released with the window
#             still open
#
# Prints skip: without Hyprland, KWin, hypridle, qs or python-gobject.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
IDLE_CONF="$REPO_ROOT/dots/.config/hypr/hypridle.conf"
NESTED="$REPO_ROOT/tests/with-nested-hyprland.sh"

fail() { echo "FAIL: $1" >&2; exit 1; }
for tool in Hyprland hyprctl kwin_wayland dbus-run-session hypridle qs gdbus; do
    command -v "$tool" > /dev/null || { echo "skip: $tool not installed"; exit 0; }
done
python3 -I -c 'from gi.repository import Gio, GLib' 2> /dev/null || { echo "skip: python-gobject not installed"; exit 0; }
[[ -f $IDLE_CONF ]] || fail "missing $IDLE_CONF"

tmp="$(mktemp -d)"
trap 'rm -rf "${tmp:?}"' EXIT

# each listener's timeout to its seconds/100 + 2 and its commands to a line in the log; general's commands too.
# Every other setting stays, so a conf that stops honouring an inhibit fails here.
awk -v out="$tmp/fired" '
    /^[[:space:]]*listener[[:space:]]*\{/ { in_listener = 1; shipped = "" }
    in_listener && /^[[:space:]]*timeout[[:space:]]*=/ {
        split($0, kv, "="); shipped = kv[2] + 0
        printf "    timeout = %d\n", int(shipped / 100) + 2; next
    }
    in_listener && /^[[:space:]]*on-(timeout|resume)[[:space:]]*=/ {
        split($0, kv, "="); key = kv[1]; gsub(/[[:space:]]|on-/, "", key)
        printf "    on-%s = date \"+%s %s %%s.%%N\" >> %s\n", key, key, shipped, out; next
    }
    /^[[:space:]]*(lock|unlock|before_sleep|after_sleep|on_lock|on_unlock)_cmd[[:space:]]*=/ {
        split($0, kv, "="); key = kv[1]; gsub(/[[:space:]]/, "", key)
        printf "    %s = date \"+general %s %%s.%%N\" >> %s\n", key, key, out; next
    }
    /^[[:space:]]*\}/ { in_listener = 0 }
    { print }
' "$IDLE_CONF" > "$tmp/hypridle.conf"

listeners=$(grep -cE '^[[:space:]]*listener[[:space:]]*\{' "$tmp/hypridle.conf")
fires=$(grep -cE '^[[:space:]]*on-timeout = date "\+timeout [0-9]+ ' "$tmp/hypridle.conf")
(( listeners > 0 && fires == listeners )) || fail "the test copy of hypridle.conf has $listeners listeners and $fires markers: $(cat "$tmp/hypridle.conf")"
longest=$(awk '/^[[:space:]]*timeout = / { if ($3 > m) m = $3 } END { print m + 0 }' "$tmp/hypridle.conf")

cat > "$tmp/hold.py" <<'PY'
import signal, sys
from gi.repository import Gio, GLib

ready, released = sys.argv[1], sys.argv[2]
bus = Gio.bus_get_sync(Gio.BusType.SESSION)
iface = ("org.freedesktop.ScreenSaver", "/org/freedesktop/ScreenSaver", "org.freedesktop.ScreenSaver")
reply = bus.call_sync(*iface, "Inhibit", GLib.Variant("(ss)", ("idle-inhibit-test", "a video is playing")),
                      GLib.VariantType("(u)"), Gio.DBusCallFlags.NONE, 5000, None)
cookie = reply.unpack()[0]
with open(ready, "w") as f:
    f.write(f"{cookie}\n")

def release():
    bus.call_sync(*iface, "UnInhibit", GLib.Variant("(u)", (cookie,)), None, Gio.DBusCallFlags.NONE, 5000, None)
    with open(released, "w") as f:
        f.write("released\n")
    return GLib.SOURCE_REMOVE

loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, release)
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, lambda: loop.quit() or GLib.SOURCE_REMOVE)
loop.run()
PY

mkdir -p "$tmp/video"
cat > "$tmp/video/shell.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    FloatingWindow {
        id: player
        title: "idle inhibit test"
        implicitWidth: 320
        implicitHeight: 200
        color: "black"
    }
    IdleInhibitor {
        id: inhibitor
        window: player
        enabled: true
    }
    IpcHandler {
        target: "video"
        function pause(): string {
            inhibitor.enabled = false;
            return "paused";
        }
    }
}
QML

# hypridle asks logind for its session before it offers org.freedesktop.ScreenSaver; the nested session has no
# system bus, so it gets a private one with a logind that answers only what hypridle asks
cat > "$tmp/logind.py" <<'PY'
import os
from gi.repository import Gio, GLib

XML = """<node>
 <interface name="org.freedesktop.login1.Manager">
  <method name="GetSession"><arg type="s" direction="in"/><arg type="o" direction="out"/></method>
  <method name="GetSessionByPID"><arg type="u" direction="in"/><arg type="o" direction="out"/></method>
  <method name="ListInhibitors"><arg type="a(ssssuu)" direction="out"/></method>
  <method name="Inhibit"><arg type="s" direction="in"/><arg type="s" direction="in"/><arg type="s" direction="in"/>
   <arg type="s" direction="in"/><arg type="h" direction="out"/></method>
  <property name="BlockInhibited" type="s" access="read"/>
  <signal name="PrepareForSleep"><arg type="b"/></signal>
 </interface>
 <interface name="org.freedesktop.login1.Session">
  <property name="LockedHint" type="b" access="read"/>
  <signal name="Lock"/><signal name="Unlock"/>
 </interface>
</node>"""
SESSION = "/org/freedesktop/login1/session/_31"
info = Gio.DBusNodeInfo.new_for_xml(XML)

def call(conn, sender, path, iface, method, params, inv):
    if method in ("GetSession", "GetSessionByPID"):
        inv.return_value(GLib.Variant("(o)", (SESSION,)))
    elif method == "ListInhibitors":
        inv.return_value(GLib.Variant("(a(ssssuu))", ([],)))
    else:
        fds = Gio.UnixFDList.new_from_array([os.open(os.devnull, os.O_RDONLY)])
        inv.return_value_with_unix_fd_list(GLib.Variant("(h)", (0,)), fds)

def prop(conn, sender, path, iface, name):
    return GLib.Variant("s", "") if name == "BlockInhibited" else GLib.Variant("b", False)

def acquired(conn, name):
    conn.register_object("/org/freedesktop/login1", info.interfaces[0], call, prop, None)
    conn.register_object(SESSION, info.interfaces[1], call, prop, None)

Gio.bus_own_name(Gio.BusType.SYSTEM, "org.freedesktop.login1", Gio.BusNameOwnerFlags.NONE, acquired, None, None)
GLib.MainLoop().run()
PY

cat > "$tmp/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
tmp="$1" longest="$2" REPO_ROOT="$3"
if [[ -z ${IDLE_SESSION_BUS:-} ]]; then
    exec env IDLE_SESSION_BUS="$DBUS_SESSION_BUS_ADDRESS" \
        dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- bash "$0" "$@"
fi
export DBUS_SYSTEM_BUS_ADDRESS="$DBUS_SESSION_BUS_ADDRESS" DBUS_SESSION_BUS_ADDRESS="$IDLE_SESSION_BUS"
log="$tmp/fired" hold=$((longest + 3)) after=$((longest + 6))
idle_pid="" hold_pid="" video_pid="" logind_pid=""
cleanup() {
    for pid in "$idle_pid" "$hold_pid" "$video_pid" "$logind_pid"; do [[ -n $pid ]] && kill "$pid" 2> /dev/null; done
    wait 2> /dev/null
}
trap cleanup EXIT
result() { printf '%s\n' "$*" >> "$tmp/result"; }
await() {
    local n="$1" i
    shift
    for ((i = 0; i < n * 10; i++)); do "$@" && return 0; sleep 0.1; done
    return 1
}
fired() { local n; n=$(grep -c '^timeout ' "$log" 2> /dev/null); echo "${n:-0}"; }
all_fired() { (( $(fired) >= $(grep -c '^listener' "$tmp/hypridle.conf") )); }
owned() {
    gdbus call "--$1" --dest org.freedesktop.DBus --object-path /org/freedesktop/DBus \
        --method org.freedesktop.DBus.NameHasOwner "$2" 2> /dev/null | grep -q true
}
start_idle() {
    : > "$log"
    hypridle -v -c "$tmp/hypridle.conf" > "$tmp/hypridle-$1.log" 2>&1 &
    idle_pid=$!
    await 10 owned session org.freedesktop.ScreenSaver && return 0
    result "$1: hypridle never took org.freedesktop.ScreenSaver: $(grep -vi 'debug\|trace' "$tmp/hypridle-$1.log" | tail -5 | tr '\n' ';')"
    return 1
}
stop_idle() { kill "$idle_pid" 2> /dev/null; wait "$idle_pid" 2> /dev/null; idle_pid=""; }
# held: nothing past its timeout; released: everything, within the longest timeout and a margin
judge() {
    local phase="$1" released
    sleep "$hold"
    result "$phase held: $(fired) fired in ${hold}s: $(tr '\n' ';' < "$log")"
    "${@:2}" || { result "$phase: the release failed"; return 1; }
    released=$(fired)
    await "$after" all_fired
    result "$phase released: $(( $(fired) - released )) fired within ${after}s of the release: $(tr '\n' ';' < "$log")"
}
video_mapped() { hyprctl clients 2> /dev/null | grep -q 'title: idle inhibit test'; }
release_dbus() { kill -USR1 "$hold_pid" && await 5 test -s "$tmp/dbus-released"; }
release_video() { qs -p "$tmp/video" ipc call video pause > /dev/null 2>&1; }

python3 -I "$tmp/logind.py" > "$tmp/logind.log" 2>&1 &
logind_pid=$!
await 10 owned system org.freedesktop.login1 || result "logind: the stand-in never took its name: $(cat "$tmp/logind.log")"

start_idle control
await "$after" all_fired
result "control: $(fired) fired within ${after}s: $(tr '\n' ';' < "$log")"
stop_idle

if start_idle dbus; then
    python3 -I "$tmp/hold.py" "$tmp/dbus-ready" "$tmp/dbus-released" > "$tmp/hold.log" 2>&1 &
    hold_pid=$!
    if await 5 test -s "$tmp/dbus-ready"; then judge dbus release_dbus; else result "dbus: Inhibit got no cookie: $(cat "$tmp/hold.log")"; fi
    kill "$hold_pid" 2> /dev/null
    stop_idle
fi

qs -p "$tmp/video" > "$tmp/video.log" 2>&1 &
video_pid=$!
if ! await 20 video_mapped; then
    result "wayland: the inhibiting window never mapped: $(tail -5 "$tmp/video.log")"
else
    start_idle wayland
    judge wayland release_video
    stop_idle
fi
SH

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY bash "$NESTED" bash "$tmp/inner.sh" "$tmp" "$longest" "$REPO_ROOT"
rc=$?
[[ $rc -eq 77 ]] && { echo "skip: the nested Hyprland could not start here"; exit 0; }
[[ $rc -eq 0 ]] || fail "the nested session (exit $rc)"
[[ -s $tmp/result ]] || fail "the nested session recorded nothing"
cat "$tmp/result"

failed=0
check() { grep -qE "$1" "$tmp/result" || { echo "FAIL: $2" >&2; failed=1; }; }
check "^control: $listeners fired" "with nothing held, not every listener fired, so a quiet hold proves nothing"
check "^dbus held: 0 fired" "a ScreenSaver.Inhibit did not hold off hypridle's listeners"
check "^dbus released: $listeners fired" "the listeners did not fire once ScreenSaver.UnInhibit released the hold"
check "^wayland held: 0 fired" "a Wayland idle inhibitor did not hold off hypridle's listeners"
check "^wayland released: $listeners fired" "the listeners did not fire once the Wayland idle inhibitor was released"
grep -h . "$tmp"/hypridle-*.log 2> /dev/null | grep -iE 'error|couldn.t' | sort -u | sed 's/^/hypridle: /'
(( failed == 0 )) || exit 1
echo "ok: a held ScreenSaver.Inhibit and a held Wayland idle inhibitor each keep every hypridle listener off, and they fire once released"
