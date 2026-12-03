#!/usr/bin/env bash
# The battery's own "Low battery" and "Critically low battery" notices leave once they stop
# being true: the charger goes in, or the charge rises above the mark. They are found by a tag
# hint, never by their translated words, so another app's notice with the same words stays.
# Going low again sends a fresh notice, and the sound and the hook fire once per going-low.
# Headless: KWin's virtual backend hosts a probe with the real Battery and Notifications
# services on a private bus; a koompi-shelld stand-in reads its charge from a mode file, the
# real notify-send delivers, and ffplay, koompi-hook, systemctl and loginctl are logging shims.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
BATTERY="$SHELL_ROOT/services/Battery.qml"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- source ------------------------------------------------------------------
grep -q 'koompi-tag' "$BATTERY" || fail "Battery.qml sends its notices without a tag to withdraw them by"
grep -qE '\.summary *(===|==)|summary\.(includes|indexOf|startsWith)' "$BATTERY" \
    && fail "Battery.qml picks a notice by its words; another app's notice can carry the same ones"
(( failed )) || echo "ok   source: the battery's notices carry a tag and are not matched by their words"

# --- headless ----------------------------------------------------------------
for tool in kwin_wayland qs dbus-run-session notify-send; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit $failed; }
done

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config/koompi" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
# sounds on so the chime is counted; no suspend, and the critical charge stays above the suspend mark anyway
cat > "$WORK/xdg/config/koompi/config.json" <<'JSON'
{"battery": {"low": 20, "critical": 5, "suspend": 3, "automaticSuspend": false},
 "sounds": {"battery": true}, "notifications": {"timeout": 600000}}
JSON

cat > "$WORK/bin/koompi-shelld" <<'SH'
#!/usr/bin/env bash
printf '{"type":"hello","protocol":1}\n'
# the nap goes with the stand-in, so the shell's exit leaves nothing running
nap=""
trap 'kill $nap 2> /dev/null; exit 0' TERM INT HUP
power() {
    printf '{"type":"state","service":"power","state":{"on_battery":%s,"plugged_in":%s,"display":{"present":true,"state":"%s","charging":%s,"percentage":%s}}}\n' "$@"
}
while true; do
    case "$(cat "$SHIM_BATTERY")" in
        above) power true false discharging false 80 ;;
        low) power true false discharging false 10 ;;
        plugged-low) power false true charging true 10 ;;
        critical) power true false discharging false 4 ;;
        plugged-critical) power false true charging true 4 ;;
    esac || exit 0
    sleep 0.3 &
    nap=$!
    wait "$nap"
done
SH
for shim in ffplay koompi-hook systemctl loginctl; do
    printf '#!/usr/bin/env bash\nprintf "%%s %%s\\n" "%s" "$*" >> "$SHIM_LOG"\nexit 0\n' "$shim" > "$WORK/bin/$shim"
done
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*
: > "$WORK/shim.log"
echo above > "$WORK/battery.mode"

cat > "$WORK/shell/battery_probe.qml" <<'QML'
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
    // the test may tell them apart by their words; the shell must not
    function shell(summary) { return Notifications.list.filter(n => n.appName === "Shell" && n.summary === summary); }
    function lows() { return probe.shell("Low battery"); }
    function criticals() { return probe.shell("Critically low battery"); }
    function others() { return Notifications.list.filter(n => n.appName === "Other"); }
    function life(moment) {
        const show = l => "[" + l.map(n => n.appName + ":" + n.summary + "#" + n.notificationId
            + (n.notification?.hints["koompi-tag"] ? "(" + n.notification.hints["koompi-tag"] + ")" : "")).join(", ") + "]";
        console.log("LIFE " + moment + "  charge=" + Math.round(Battery.percentage * 100) + "% charging=" + Battery.isCharging
            + "  list=" + show(Notifications.list) + "  popups=" + show(Notifications.popupList));
    }
    Process { id: writer }
    function charge(mode) {
        writer.exec(["bash", "-c", "printf '%s\\n' \"$1\" > \"$2\"", "_", mode, probe.work + "/battery.mode"]);
        probe.stage++;
        probe.mark = probe.ticks;
    }
    Process { id: other }

    // touching the list starts the notification server, as the shell does at login
    Component.onCompleted: console.log("notifications at start: " + Notifications.list.length)

    Timer {
        interval: 250; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 360) {
                console.log("FAIL probe timed out in stage " + probe.stage);
                Qt.quit();
                return;
            }
            // each step gives the stand-in, notify-send and the server three seconds
            if (probe.stage > 0 && probe.ticks - probe.mark < 12) return;
            switch (probe.stage) {
            case 0:
                // three seconds for the saved list to load before anything arrives
                if (probe.ticks < 12 || !Config.ready || !Battery.available) return;
                probe.life("start, 80% on battery");
                probe.check("no battery notice above the low mark", probe.lows().length === 0 && probe.criticals().length === 0);
                probe.charge("low");
                break;
            case 1:
                probe.life("10% on battery");
                probe.check("going low sends one notice", probe.lows().length === 1, "count=" + probe.lows().length);
                probe.check("the notice is up as a popup", Notifications.popupList.some(n => probe.lows().includes(n)));
                probe.check("the notice carries the battery-low tag",
                    probe.lows().every(n => n.notification?.hints["koompi-tag"] === "battery-low"));
                other.exec(["notify-send", "-a", "Other", "Low battery", "Consider plugging in your device"]);
                probe.stage++;
                probe.mark = probe.ticks;
                break;
            case 2:
                probe.life("another app says the same words");
                probe.check("the other app's notice arrived", probe.others().length === 1, "count=" + probe.others().length);
                probe.charge("plugged-low");
                break;
            case 3:
                probe.life("charger in at 10%");
                probe.check("the charger withdraws the notice from the list", probe.lows().length === 0, "count=" + probe.lows().length);
                probe.check("and from the popups", !Notifications.popupList.some(n => n.appName === "Shell"));
                probe.check("the other app's notice with the same words stays", probe.others().length === 1);
                probe.charge("low");
                break;
            case 4:
                probe.life("unplugged, still 10%");
                probe.check("going low again sends one fresh notice", probe.lows().length === 1, "count=" + probe.lows().length);
                probe.charge("above");
                break;
            case 5:
                probe.life("80% on battery");
                probe.check("rising above the low mark withdraws it", probe.lows().length === 0, "count=" + probe.lows().length);
                probe.charge("critical");
                break;
            case 6:
                probe.life("4% on battery");
                probe.check("critical sends one low and one critical notice", probe.lows().length === 1 && probe.criticals().length === 1,
                    "low=" + probe.lows().length + " critical=" + probe.criticals().length);
                // restored after a restart a notice has no tag left to withdraw it by, so the transient ones are not saved
                const saved = JSON.parse(Notifications.stringifyList(Notifications.list));
                probe.check("the saved list keeps the other app's notice and none of the battery's own",
                    saved.some(n => n.appName === "Other") && !saved.some(n => n.appName === "Shell"),
                    "saved=" + saved.map(n => n.appName + ":" + n.summary).join(", "));
                probe.charge("plugged-critical");
                break;
            case 7:
                probe.life("charger in at 4%");
                probe.check("the charger withdraws both", probe.lows().length === 0 && probe.criticals().length === 0,
                    "low=" + probe.lows().length + " critical=" + probe.criticals().length);
                probe.check("the other app's notice is still there", probe.others().length === 1);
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
timeout 120 qs -p "$PROBE_WORK/shell/battery_probe.qml" > "$PROBE_WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" PATH="$WORK/bin:$PATH" SHIM_LOG="$WORK/shim.log" SHIM_BATTERY="$WORK/battery.mode" \
    PROBE_WORK="$WORK" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" XDG_DATA_HOME="$WORK/xdg/data" \
    timeout 180 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
sed -n 's/^ DEBUG qml: //p' <<< "$out" | grep -E '^(LIFE|PASS|FAIL|PROBE)' || true
if ! grep -q "PROBE OK" <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    fail "the battery's notices did not leave when they stopped being true"
fi
if problems="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type' <<< "$out")"; then
    echo "$problems" >&2
    fail "the probe logged a binding loop or a script error"
fi

# going low three times (low, unplugged while low, critical from above) and critical once
count() { grep -c -- "$1" "$WORK/shim.log"; }
hooks="$(count '^koompi-hook battery-low ') $(count '^koompi-hook battery-critical ')"
sounds="$(count 'dialog-warning\.oga$') $(count 'suspend-error\.oga$')"
echo "hooks low/critical: $hooks, sounds low/critical: $sounds, chimes plug/unplug: $(count 'power-plug\.oga$')/$(count 'power-unplug\.oga$')"
[[ "$hooks" == "3 1" ]] || fail "the battery hooks fired '$hooks' times (low critical), once per going-low is '3 1'"
[[ "$sounds" == "3 1" ]] || fail "the battery sounds played '$sounds' times (low critical), once per going-low is '3 1'"
grep -qE '^(systemctl|loginctl) ' "$WORK/shim.log" && fail "the probe reached for suspend: $(grep -E '^(systemctl|loginctl) ' "$WORK/shim.log")"

(( failed )) || echo "ok   headless: the low and critical notices leave on the charger or a charge above the mark, come back fresh, and leave another app's alone"
exit $failed
