#!/usr/bin/env bash
# The power-saving factor has one owner, the shell: PowerSaving doubles the shell's timers on
# battery when power.saveOnBattery is on, and koompi-shelld keeps no rate of its own to drift
# from it. Headless: KWin's virtual backend hosts a probe with the real PowerSaving on a private
# bus, and a koompi-shelld stand-in reads on_battery from a mode file.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
SERVICES="$REPO_ROOT/shell-services"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- source ------------------------------------------------------------------
# the session crate keeps PollRate for its own timers; nothing shelld drives does
if hits="$(grep -rn -E 'PollRate|poll_rate' "$SERVICES"/{shelld,hyprland,network,power,mpris,lyrics,brightness,bluetooth}/src)"; then
    echo "$hits" >&2
    fail "a service shelld drives keeps a poll rate of its own beside the shell's factor"
fi
grep -q 'set_poll_rate' "$SERVICES/shelld/PROTOCOL.md" && fail "PROTOCOL.md still offers set_poll_rate"
grep -q 'function interval(ms)' "$SHELL_ROOT/services/PowerSaving.qml" \
    || fail "PowerSaving.interval is gone; the shell's timers have no factor to scale by"
(( failed )) || echo "ok   source: the factor lives in PowerSaving.qml and nowhere in the daemon"

# --- headless ----------------------------------------------------------------
for tool in kwin_wayland qs dbus-run-session; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit $failed; }
done

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config/koompi" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo '{"power": {"saveOnBattery": true, "autoProfileOnBattery": false}}' > "$WORK/xdg/config/koompi/config.json"

cat > "$WORK/bin/koompi-shelld" <<'SH'
#!/usr/bin/env bash
printf '{"type":"hello","protocol":1}\n'
nap=""
trap 'kill $nap 2> /dev/null; exit 0' TERM INT HUP
while true; do
    case "$(cat "$SHIM_POWER")" in
        ac) printf '{"type":"state","service":"power","state":{"on_battery":false,"plugged_in":true}}\n' ;;
        battery) printf '{"type":"state","service":"power","state":{"on_battery":true,"plugged_in":false}}\n' ;;
    esac || exit 0
    sleep 0.3 &
    nap=$!
    wait "$nap"
done
SH
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*
echo ac > "$WORK/power.mode"

cat > "$WORK/shell/power_probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common

ShellRoot {
    id: probe
    property string work: Quickshell.env("PROBE_WORK")
    property int failures: 0
    property int ticks: 0
    property int stage: 0
    property int mark: 0

    function check(label, ok, detail) {
        console.log((ok ? "PASS " : "FAIL ") + label + (detail ? "  " + detail : ""));
        if (!ok) probe.failures++;
    }
    function seen() { return "on_battery=" + PowerSaving.onBattery + " factor=" + PowerSaving.factor + " interval(1000)=" + PowerSaving.interval(1000); }
    Process { id: writer }
    function power(mode) {
        writer.exec(["bash", "-c", "printf '%s\\n' \"$1\" > \"$2\"", "_", mode, probe.work + "/power.mode"]);
        probe.stage++;
        probe.mark = probe.ticks;
    }

    Timer {
        interval: 250; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 160) {
                console.log("FAIL probe timed out in stage " + probe.stage);
                Qt.quit();
                return;
            }
            if (probe.stage > 0 && probe.ticks - probe.mark < 6) return;
            switch (probe.stage) {
            case 0:
                if (!Config.ready || !ShellServices.power) return;
                probe.check("on AC the shell's timers run at their own interval", PowerSaving.interval(1000) === 1000, probe.seen());
                probe.power("battery");
                break;
            case 1:
                probe.check("on battery the shell's factor doubles them", PowerSaving.onBattery && PowerSaving.interval(1000) === 2000, probe.seen());
                probe.power("ac");
                break;
            case 2:
                probe.check("back on AC the factor is one again", !PowerSaving.onBattery && PowerSaving.interval(1000) === 1000, probe.seen());
                console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
                Qt.quit();
            }
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
cd "$PROBE_WORK/shell" || exit 1
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 90 qs -p "$PROBE_WORK/shell/power_probe.qml" > "$PROBE_WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" PATH="$WORK/bin:$PATH" SHIM_POWER="$WORK/power.mode" \
    PROBE_WORK="$WORK" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" XDG_DATA_HOME="$WORK/xdg/data" \
    timeout 150 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
sed -n 's/^ DEBUG qml: //p' <<< "$out" | grep -E '^(PASS|FAIL|PROBE)' || true
if ! grep -q "PROBE OK" <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    fail "the shell's power-saving factor did not follow on_battery"
fi
if problems="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type' <<< "$out")"; then
    echo "$problems" >&2
    fail "the probe logged a binding loop or a script error"
fi

(( failed )) || echo "ok   headless: PowerSaving doubles the shell's timers on battery and nothing else scales them"
exit $failed
