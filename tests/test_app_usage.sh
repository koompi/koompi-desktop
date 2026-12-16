#!/usr/bin/env bash
# App focus time (PROTOCOL.md `usage`) reaches the shell: AppUsage subscribes, merges the classes of one app through the
# bar's desktop-entry mapping, tells shelld the session's presence after its first state and again when the screen
# locks, and the Day page's Screen time tile draws today's total and top three, or one quiet line with nothing today.
# A probe runs in a headless KWin on a private bus beside a stand-in koompi-shelld that logs every command it is sent;
# nothing here is the real daemon, and it never reads or writes the user's usage.json.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

[[ -f "$SHELL_ROOT/services/AppUsage.qml" ]] || { fail "there is no AppUsage service (services/AppUsage.qml)"; exit 1; }
grep -q 'property var usage' "$SHELL_ROOT/services/ShellServices.qml" || fail "ShellServices keeps no usage state"
grep -q 'AppUsage.load()' "$SHELL_ROOT/shell.qml" || fail "shell.qml does not start AppUsage, so nothing is counted until the tile is opened"
grep -q '^## `usage` state' "$REPO_ROOT/shell-services/shelld/PROTOCOL.md" || fail "PROTOCOL.md does not document the usage state"
(( failed == 0 )) || exit 1
echo "ok   static: AppUsage, ShellServices keeps usage, shell.qml starts it, PROTOCOL.md names it"

for tool in qs kwin_wayland dbus-run-session python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done

WORK="$(mktemp -d)" || exit 1
# unix socket paths cap at 108 bytes
RUNTIME="$(mktemp -d /tmp/aus.XXXXXX)" || exit 1
chmod 700 "$RUNTIME"
trap 'rm -rf "$WORK" "$RUNTIME"' EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/home" "$WORK/apps/applications" "$WORK/xdg/config/koompi" \
    "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/xdg/data"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
echo '{"windows": {"workspaceHelp": false}}' > "$WORK/xdg/config/koompi/config.json"

desktop_entry() { printf '[Desktop Entry]\nType=Application\nName=%s\nExec=true\nIcon=%s\n%s' "$2" "$3" "${4:+$4$'\n'}" > "$WORK/apps/applications/$1.desktop"; }
desktop_entry org.kde.dolphin Dolphin system-file-manager 'StartupWMClass=dolphin'
desktop_entry kitty kitty utilities-terminal

# dolphin and org.kde.dolphin are one app; ghost-app has no entry. Locking answers with a new day that has nothing yet.
cat > "$WORK/shelld.py" <<'PY'
import json, os, sys
log = open(os.path.join(os.environ["WORK"], "shelld.log"), "a", buffering=1)


def emit(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


def state(today):
    days = [{"day": "2026-12-%02d" % d, "seconds": 600} for d in range(11, 17)]
    days.append({"day": "2026-12-17", "seconds": sum(s["seconds"] for s in today)})
    return {"day": "2026-12-17", "today": today, "days": days, "week": today, "ranking": ["kitty", "dolphin"]}


TODAY = [{"class": "dolphin", "seconds": 1800}, {"class": "org.kde.dolphin", "seconds": 1200},
         {"class": "kitty", "seconds": 900}, {"class": "ghost-app", "seconds": 200}]
serial = 0
emit({"type": "hello", "protocol": 1, "daemon": "koompi-shelld", "version": "stand-in", "services": ["usage"]})
for line in sys.stdin:
    if not line.strip():
        continue
    msg = json.loads(line)
    log.write(json.dumps({k: msg[k] for k in sorted(msg) if k != "id"}) + "\n")
    if msg.get("cmd") == "subscribe" and "usage" in msg.get("services", []):
        serial += 1
        emit({"type": "state", "service": "usage", "serial": serial, "state": state(TODAY)})
    elif msg.get("cmd") == "presence" and msg.get("locked"):
        serial += 1
        emit({"type": "state", "service": "usage", "serial": serial, "state": state([])})
    emit({"type": "reply", "id": msg.get("id"), "ok": True})
PY
printf '#!/usr/bin/env bash\nexec python3 -I "%s/shelld.py"\n' "$WORK" > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"

cat > "$WORK/shell/usage_probe.qml" <<'QML'
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island.pages.day
import Quickshell
import QtQuick

ShellRoot {
    id: probe
    property int failures: 0
    property int ticks: 0
    property int stage: 0

    function check(label, got, want) {
        const ok = JSON.stringify(got) === JSON.stringify(want);
        console.log((ok ? "PASS " : "FAIL ") + label + (ok ? "" : "  got=" + JSON.stringify(got) + " want=" + JSON.stringify(want)));
        if (!ok)
            probe.failures++;
    }

    function find(item, name) {
        if (!item)
            return null;
        if (item.objectName === name)
            return item;
        for (const child of item.children) {
            const hit = probe.find(child, name);
            if (hit)
                return hit;
        }
        return null;
    }

    function counted() {
        probe.check("one app per desktop entry, most first", AppUsage.today.map(a => [a.name, a.seconds]), [["Dolphin", 3000], ["kitty", 900], ["ghost-app", 200]]);
        probe.check("an app's icon is its entry's", AppUsage.today.map(a => a.icon).slice(0, 2), ["system-file-manager", "utilities-terminal"]);
        probe.check("today's total", AppUsage.todaySeconds, 4100);
        probe.check("seven days", AppUsage.days.length, 7);
        probe.check("ranking passes the classes through", AppUsage.ranking, ["kitty", "dolphin"]);
        const total = probe.find(tile, "screentime-total");
        probe.check("the tile shows today's total", [total?.visible, total?.text], [true, "1 h 8 min"]);
        probe.check("the tile's quiet line is hidden", probe.find(tile, "screentime-empty")?.visible, false);
    }

    function nothing() {
        probe.check("a new day has no apps", [AppUsage.ready, AppUsage.today.length, AppUsage.todaySeconds], [true, 0, 0]);
        probe.check("the tile says nothing is recorded", [probe.find(tile, "screentime-empty")?.visible, probe.find(tile, "screentime-total")?.visible], [true, false]);
    }

    Component.onCompleted: AppUsage.load()

    FloatingWindow {
        implicitWidth: 260
        implicitHeight: 200
        visible: true
        ScreenTimeTile {
            id: tile
            anchors.fill: parent
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            probe.ticks++;
            if (probe.stage === 0) {
                if (AppUsage.ready && TaskbarApps.entriesLoaded && AppUsage.today[0]?.name === "Dolphin") {
                    probe.counted();
                    GlobalStates.screenLocked = true;
                    probe.stage = 1;
                } else if (probe.ticks > 150) {
                    probe.check("a usage state and desktop entries arrived", [AppUsage.ready, TaskbarApps.entriesLoaded], [true, true]);
                    probe.stage = 9;
                }
            } else if (probe.stage === 1) {
                if (AppUsage.today.length === 0) {
                    probe.nothing();
                    probe.stage = 9;
                } else if (probe.ticks > 250) {
                    probe.check("locking told shelld, which answered", AppUsage.today.length, 0);
                    probe.stage = 9;
                }
            } else if (probe.stage === 9) {
                console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
                running = false;
                Qt.quit();
            }
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell" || exit 1
exec timeout 60 qs -p "$WORK/shell/usage_probe.qml" > "$WORK/probe.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY HOME="$WORK/home" XDG_RUNTIME_DIR="$RUNTIME" WORK="$WORK" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUNTIME/no-system-bus" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    XDG_DATA_HOME="$WORK/xdg/data" XDG_DATA_DIRS="$WORK/apps" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
    QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/probe.log" 2> /dev/null)"
grep -E '^ DEBUG qml: FAIL' <<< "$plain" | sed 's/^ DEBUG qml: /     /' >&2
if ! grep -q '^ DEBUG qml: PROBE OK' <<< "$plain"; then
    grep -q '^ DEBUG qml: PROBE FAILED' <<< "$plain" || { grep -vE 'qmlscanner|^\s*$' <<< "$plain" | tail -20 >&2; fail "the probe never finished"; }
    fail "AppUsage or the Screen time tile drew the wrong apps or totals"
fi
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not installed|is not defined' <<< "$plain" | grep -E 'AppUsage|ScreenTime|usage_probe')"
[[ -z $errors ]] || fail "QML errors from the usage parts: $errors"

sent="$(grep -E '"usage"' "$WORK/shelld.log" 2> /dev/null)"
want='{"cmd": "subscribe", "services": ["usage"]}
{"cmd": "presence", "idle": false, "locked": false, "service": "usage"}
{"cmd": "presence", "idle": false, "locked": true, "service": "usage"}'
[[ "$sent" == "$want" ]] || fail "AppUsage did not subscribe once, tell presence after the first state and again on lock (- wanted, + saw):
$(diff <(printf '%s\n' "$want") <(printf '%s\n' "$sent"))"

(( failed == 0 )) || exit 1
echo "ok   usage: AppUsage subscribes, merges an app's classes, tells shelld it is present and then locked, and the tile draws the total, the top three and the empty day"
