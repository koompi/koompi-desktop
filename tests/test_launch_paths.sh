#!/usr/bin/env bash
# Now Playing's Open raises the player's own window or starts the player through koompi-launch, and a window that
# reports no class is nobody's: an empty class looked up answers with an arbitrary app, so it is never raised as one.
# (The waffle start menu, taskbar and search this test also drove are gone with the waffle family.)
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in qs kwin_wayland dbus-run-session python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nothing probed"; exit 0; }
done

WORK="$(mktemp -d)" || exit 1
# unix socket paths cap at 108 bytes
RUNTIME="$(mktemp -d /tmp/lp.XXXXXX)" || exit 1
chmod 700 "$RUNTIME"
fake_pid=""
cleanup() {
    [[ -z $fake_pid ]] || kill "$fake_pid" 2> /dev/null
    rm -rf "$WORK" "$RUNTIME"
}
trap cleanup EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/home" "$WORK/apps/applications" "$WORK/xdg/config/koompi" \
    "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/xdg/data"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
echo '{"language": {"ui": "en_US"}, "windows": {"workspaceHelp": false}}' > "$WORK/xdg/config/koompi/config.json"

desktop_entry() { # id, name, exec, extra lines
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n%s\n' "$2" "$3" "${4:-}" > "$WORK/apps/applications/$1.desktop"
}
desktop_entry fx.start 'Fx Start' 'fx-start %U'
desktop_entry fx.folder 'Fx Folder' 'fx-folder' 'Categories=FxFolder;'
desktop_entry fx.task 'Fx Task' 'fx-task' 'Actions=new-window;

[Desktop Action new-window]
Name=Fx New Window
Exec=fx-task --new-window'
desktop_entry org.kde.dolphin 'Dolphin' 'fx-dolphin %u' 'StartupWMClass=dolphin'

printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s/launch.log"\n' "$WORK" > "$WORK/bin/koompi-launch"
printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" "$(basename -- "$0")" "$*" >> "%s/direct.log"\n' "$WORK" > "$WORK/bin/fx-app"
chmod +x "$WORK/bin"/*
for app in fx-start fx-folder fx-task fx-dolphin; do
    ln -s fx-app "$WORK/bin/$app"
done

cat > "$WORK/fake_hypr.py" <<'PY'
import os
import socket
import sys
import threading

runtime, signature, log = sys.argv[1:4]
folder = os.path.join(runtime, "hypr", signature)
os.makedirs(folder, mode=0o700)


def listen(name):
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.bind(os.path.join(folder, name))
    server.listen(8)
    return server


requests = listen(".socket.sock")
events = listen(".socket2.sock")
held = []


def hold_events():
    while True:
        held.append(events.accept()[0])


def answer(conn):
    with conn:
        data = conn.recv(65536).decode("utf-8", "replace")
        with open(log, "a") as out:
            out.write(data + "\n")
        conn.sendall(b"[]" if data.startswith("j/") else b"ok")


threading.Thread(target=hold_events, daemon=True).start()
print("ready", flush=True)
while True:
    conn, _ = requests.accept()
    threading.Thread(target=answer, args=(conn,), daemon=True).start()
PY

cat > "$WORK/shell/launch_probe.qml" <<'QML'
//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import qs.services
import qs.modules.common
import Quickshell
import QtQuick

ShellRoot {
    id: probe
    property int failures: 0
    property int ticks: 0
    property string stage: "load"
    property int stageTicks: 0

    function check(label, got, want) {
        const ok = JSON.stringify(got) === JSON.stringify(want);
        console.log((ok ? "PASS " : "FAIL ") + label + (ok ? "" : "  got=" + JSON.stringify(got) + " want=" + JSON.stringify(want)));
        if (!ok)
            probe.failures++;
    }

    function run(name, step) {
        try {
            step();
        } catch (e) {
            probe.check(`${name}: ran to the end`, String(e), "no error");
        }
    }

    function openPlayerWith(entry, address, windowClass) {
        NowPlaying.lastPlayer = { name: entry.name, entry: entry.id };
        ShellServices.hyprland = { windows: [{ address: address, "class": windowClass, workspace: { id: 1 } }] };
        NowPlaying.openLastPlayer();
    }

    function classlessWindow() {
        const arbitrary = DesktopEntries.heuristicLookup("");
        console.log("INFO heuristicLookup of an empty class answers with " + (arbitrary ? arbitrary.id : "nothing"));
        probe.openPlayerWith(DesktopEntries.byId("org.kde.dolphin"), "0xbeef", "dolphin");
        if (arbitrary)
            probe.openPlayerWith(arbitrary, "0xdead", "");
        console.log("MEDIA_ENTRY " + (arbitrary ? arbitrary.id : ""));
    }

    function go(stage) {
        probe.stage = stage;
        probe.stageTicks = 0;
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            probe.ticks++;
            probe.stageTicks++;
            if (probe.stage === "load") {
                if (Config.ready && DesktopEntries.applications.values.length > 0) {
                    probe.run("now playing", probe.classlessWindow);
                    probe.go("settle");
                } else if (probe.ticks > 150) {
                    probe.check("config and desktop entries loaded", [Config.ready, DesktopEntries.applications.values.length], "in time");
                    probe.go("done");
                }
            } else if (probe.stage === "settle") {
                // dispatches and launches leave on a socket and a process
                if (probe.stageTicks >= 10)
                    probe.go("done");
            } else if (probe.stage === "done") {
                console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
                running = false;
                Qt.quit();
            }
        }
    }
}
QML

python3 -I "$WORK/fake_hypr.py" "$RUNTIME" fakehypr "$WORK/hypr.log" > "$WORK/fake.out" 2>&1 &
fake_pid=$!
for _ in $(seq 1 50); do grep -q ready "$WORK/fake.out" 2> /dev/null && break; sleep 0.1; done
grep -q ready "$WORK/fake.out" 2> /dev/null || { cat "$WORK/fake.out" >&2; fail "the stand-in for Hyprland's socket did not start"; exit 1; }

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
export HYPRLAND_INSTANCE_SIGNATURE=fakehypr
cd "$WORK/shell" || exit 1
exec timeout 90 qs -p "$WORK/shell/launch_probe.qml" > "$WORK/probe.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

# wayland, not offscreen: Idle.qml in qs.services holds a PanelWindow, which has no offscreen backend
env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY HOME="$WORK/home" XDG_RUNTIME_DIR="$RUNTIME" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    XDG_DATA_HOME="$WORK/xdg/data" XDG_DATA_DIRS="$WORK/apps" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
    QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 150 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

for _ in $(seq 1 30); do
    grep -qF 'address:0xbeef' "$WORK/hypr.log" 2> /dev/null && break
    sleep 0.1
done

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/probe.log" 2> /dev/null)"
if ! grep -q '^ DEBUG qml: PROBE OK' <<< "$plain"; then
    grep -E '^ DEBUG qml: (FAIL|INFO)' <<< "$plain" | sed 's/^ DEBUG qml: /     /' >&2
    grep -q '^ DEBUG qml: PROBE FAILED' <<< "$plain" || { grep -vE 'qmlscanner|^\s*$' <<< "$plain" | tail -30 >&2; fail "the probe never finished"; }
    fail "the Now Playing or class-less window checks above failed"
fi

declare -A exec_of=([fx.start]=fx-start [fx.folder]=fx-folder [fx.task]=fx-task [org.kde.dolphin]=fx-dolphin)
media_entry="$(sed -n 's/^ DEBUG qml: MEDIA_ENTRY //p' <<< "$plain")"
want_launches=""
[[ -z $media_entry ]] || want_launches="--registered --id $media_entry -- ${exec_of[$media_entry]:-?}"
want_count="$(grep -c . <<< "$want_launches")"
for _ in $(seq 1 30); do
    seen="$(grep -c '' "$WORK/launch.log" 2> /dev/null)"
    (( ${seen:-0} >= want_count )) && break
    sleep 0.1
done
launched="$(LC_ALL=C sort "$WORK/launch.log" 2> /dev/null)"
[[ "$launched" == "$want_launches" ]] || fail "the apps were not all started through koompi-launch (- wanted, + saw):
$(diff <(LC_ALL=C sort <<< "$want_launches") <(printf '%s\n' "$launched"))"
[[ ! -s "$WORK/direct.log" ]] || fail "an app was started without koompi-launch, so it is outside app.slice and on the wrong platform:
$(cat "$WORK/direct.log")"

grep -qF 'address:0xbeef' "$WORK/hypr.log" 2> /dev/null || fail "Open <player> on Now Playing did not raise the player's window, so the next check proves nothing"
! grep -qF 'address:0xdead' "$WORK/hypr.log" 2> /dev/null || fail "Open <player> on Now Playing raised a window that reports no class as the player's"

(( failed == 0 )) || exit 1
echo "ok   launch paths: Now Playing's Open raises the player's window or starts it through koompi-launch, and a window with no class is nobody's"
