#!/usr/bin/env bash
# The island's peek is the on-screen display (docs/design/island-2026-11.md 4.3, 4.8): the osd and osdVolume IPC
# targets draw in it, GlobalStates.osdVolumeOpen is true exactly while one of the display's kinds shows, the volume
# warning outranks the level, a layout switch peeks its name, an open island is never covered, and peeks still show
# with island.enable off. A probe runs the real Island scope as the koompi config in a headless KWin on a private bus
# and its own runtime dir, so koompi-osd itself is run against it, and fires the services' own signals; the old
# onScreenDisplay module is gone.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
PEEK="$SHELL_ROOT/modules/koompi/island/peek/PeekHost.qml"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -e "$SHELL_ROOT/modules/koompi/onScreenDisplay" ]] && fail "modules/koompi/onScreenDisplay is still there"
grep -n 'onScreenDisplay\|OnScreenDisplay' "$SHELL_ROOT/shell.qml" && fail "shell.qml still names the old display"
grep -rn 'onScreenDisplay\|OnScreenDisplay' "$SHELL_ROOT" --include='*.qml' && fail "a shell file still names the old display"
for line in 'target: "osd"' 'target: "osdVolume"' 'name: "osdVolumeTrigger"' 'name: "osdVolumeHide"'; do
    grep -qF "$line" "$PEEK" || fail "PeekHost.qml has no $line"
done
echo "ok   static: the old display is gone, its targets and keys are in the peek"

for tool in qs kwin_wayland dbus-run-session; do command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }; done
REAL_PIDOF="$(command -v pidof)" || { echo "skip: pidof not installed"; exit 0; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SHELL_DIR="$WORK/config/quickshell/koompi"
mkdir -p "$SHELL_DIR" "$WORK/bin" "$WORK/home" "$WORK/config/koompi" "$WORK/state/quickshell/user" "$WORK/cache" "$WORK/data" "$WORK/rt" && chmod 700 "$WORK/rt"
# the probe is this config's shell.qml, so `qs -c koompi` and koompi-osd reach it
for entry in "$SHELL_ROOT"/*; do [[ "$(basename -- "$entry")" == shell.qml ]] || ln -s "$entry" "$SHELL_DIR/$(basename -- "$entry")"; done
echo greeted > "$WORK/state/quickshell/user/first_run.txt"
# night light off: Hyprsunset would otherwise start hyprsunset in here between 19:00 and 06:30
echo '{"windows": {"workspaceHelp": false}, "light": {"night": {"automatic": false}}}' > "$WORK/config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/hyprsunset"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
# hyprsunset and easyeffects count as running whatever the host runs; anything else is asked of the real pidof
cat > "$WORK/bin/pidof" << SH
#!/usr/bin/env bash
case " \$* " in
    *" hyprsunset "* | *" easyeffects "*) echo 1; exit 0 ;;
esac
exec "$REAL_PIDOF" "\$@"
SH
# HyprlandXkb's one question, answered with two layouts; there is no Hyprland here to ask anything else. A remote control is
# typing, and Hyprland calls that keyboard the main one.
cat > "$WORK/bin/hyprctl" << 'SH'
#!/usr/bin/env bash
[[ "$*" == "-j devices" ]] || exit 1
echo '{"mice": [], "keyboards": [{"name": "hl-virtual-keyboard-remote", "main": true, "layout": "", "variant": "", "active_keymap": "error"}, {"name": "probe", "main": false, "layout": "us,kh", "variant": "", "active_keymap": "English (US)", "capsLock": false}]}'
SH
chmod +x "$WORK/bin/"*
ln -s "$REPO_ROOT/dots/.local/bin/koompi-osd" "$WORK/bin/koompi-osd"

cat > "$SHELL_DIR/shell.qml" << 'QML'
import Quickshell
import Quickshell.Io
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island
import qs.modules.koompi.island.peek

ShellRoot {
    Island { id: island }

    IpcHandler {
        target: "probe"
        function ready(): string { return String(Config.ready); }
        // state|id|progress|tone|takes input|osdVolumeOpen|text, in one call so a short peek is still up
        function snap(): string {
            const s = island.peekSpec;
            const w = island.window;
            return [island.state, s?.id ?? "-", s?.progress ?? "-", s?.tone || "-", w ? w.takesInput : "-", GlobalStates.osdVolumeOpen, s?.text ?? ""].join("|");
        }
        function hasBar(): string { return String((island.peekSpec?.progress ?? -1) >= 0); }
        // what the bar's scroll strip and the screen corners do when the pointer moves away
        function strip(): void { GlobalStates.osdVolumeOpen = false; }
        function enable(on: bool): void { Config.options.island.enable = on; }
        function protection(reason: string): void { Audio.sinkProtectionTriggered(reason); }
        function brightness(): void { Brightness.brightnessChanged(); }
        function gamma(): void { Hyprsunset.gammaChangeAttempt(); }
        function layout(name: string): void { HyprlandXkb.currentLayoutName = name; }
        function switched(what: string): void { HyprlandXkb.hear("activelayout", what); }
        function layouts(): string { return HyprlandXkb.layoutCodes.join(" ") + "|" + HyprlandXkb.currentLayoutName; }
        function volumeRow(level: real, muted: bool): string {
            const s = PeekSpecs.volume(level, muted);
            return `${s.icon} ${s.text} ${s.progress}`;
        }
    }
}
QML

cat > "$WORK/inner.sh" << 'SH'
#!/usr/bin/env bash
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/config/quickshell/koompi" || exit 1
qs -c koompi >> "$WORK/qs.log" 2>&1 & QS=$!
trap 'kill $QS 2> /dev/null; wait $QS 2> /dev/null' EXIT
# -- before the target: after it qs takes the function name show for its own `ipc show`
call() { qs -c koompi ipc call -- "$@" 2> /dev/null < /dev/null; }
prop() { qs -c koompi ipc prop get island "$1" 2> /dev/null < /dev/null; }
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
sleep 1.5

check "at start: rest, and the session's first layout is not a switch" "$(call probe snap)" "rest|-|-|-|-|false|"

check "koompi-osd -i check -m Saved -d 400: exit 0, silent" "$(koompi-osd -i check -m Saved -d 400 2>&1 < /dev/null; echo "rc=$?")" rc=0
check "a line: a message peek, no bar, no input, osdVolumeOpen" "$(call probe snap)" "peek|message|-1|-|false|true|Saved"
sleep 0.8
check "  gone after its 400 ms, and osdVolumeOpen with it" "$(call probe snap | cut -d'|' -f1,2,6)" "rest|-|false"

check "osd show answers ok" "$(call osd show download Getting 40 0)" ok
sleep 0.4
check "a line with a bar at 40: progress 0.4" "$(call probe snap)" "peek|message|0.4|-|false|true|Getting"
sleep 1.2
check "  gone after osd.timeout" "$(prop state)" rest

call osd show check Saved -1 5000 > /dev/null; sleep 0.2
check "osd hide answers ok" "$(call osd hide)" ok
check "  rest at once" "$(call probe snap | cut -d'|' -f1,6)" "rest|false"

call osdVolume trigger; sleep 0.2
check "osdVolume trigger: a volume peek with a bar, osdVolumeOpen" "$(call probe snap | cut -d'|' -f1,2,6) $(call probe hasBar)" "peek|volume|true true"
sleep 1.3
check "  false after it" "$(call probe snap | cut -d'|' -f1,6)" "rest|false"

call osdVolume trigger; sleep 0.2
call probe strip; sleep 0.1
check "the bar's strip clearing osdVolumeOpen closes the peek" "$(prop state)" rest
call osdVolume toggle; sleep 0.1
check "osdVolume toggle shows the volume" "$(call probe snap | cut -d'|' -f1,2)" "peek|volume"
call osdVolume toggle; sleep 0.1
check "  and toggle again hides it" "$(call probe snap | cut -d'|' -f1,6)" "rest|false"

call probe protection "Exceeded max allowed"; sleep 0.2
check "the volume warning: an error row, no bar, the display's own" "$(call probe snap)" "peek|protection|-1|error|false|true|Exceeded max allowed"
call osdVolume trigger; sleep 0.1
check "  the level it put back does not cover it" "$(call probe snap | cut -d'|' -f2)" protection
call osd hide > /dev/null

call probe brightness; sleep 0.2
check "brightness: a peek with a bar" "$(call probe snap | cut -d'|' -f1,2,6) $(call probe hasBar)" "peek|brightness|true true"
call probe gamma; sleep 0.2
check "gamma: a peek at 100 percent" "$(call probe snap | cut -d'|' -f1-3)" "peek|gamma|1"
call osd hide > /dev/null

call probe layout "English (US)"; sleep 0.2
check "the same layout again is not a switch" "$(prop state)" rest
call probe layout "Khmer"; sleep 0.2
check "a layout switch peeks its name, and is not the display" "$(call probe snap)" "peek|layout|-1|-|false|false|Khmer"
call osd hide > /dev/null

check "while a phone types, the layouts are those of the person's keyboard" "$(call probe layouts)" "us kh|Khmer"
call probe switched "hl-virtual-keyboard-remote,error"; call probe switched "hl-virtual-keyboard-wtype,English (US)"; sleep 0.2
check "  and what a program types on is not a switch" "$(prop state) $(call probe layouts)" "rest us kh|Khmer"
call probe switched "at-translated-set-2-keyboard,English (UK, Dvorak)"; sleep 0.2
check "  a switch on a real keyboard is, whichever is the main one" "$(call probe snap | cut -d'|' -f1,2,7)" "peek|layout|English (UK, Dvorak)"
call osd hide > /dev/null

check "the volume row" "$(call probe volumeRow 0.6 false)" "volume_up Volume 0.6"
check "the muted row: another glyph, another word, no bar" "$(call probe volumeRow 0.6 true)" "volume_off Muted -1"

call island page media; sleep 0.3
call osd show check Saved -1 400 > /dev/null; sleep 0.2
check "open on a page: an osd line leaves it open" "$(prop state) $(prop current) $(call probe snap | cut -d'|' -f6)" "open media false"
call island close; sleep 0.3

call probe enable false; sleep 0.3
koompi-osd -i check -m Saved -d 3000 > /dev/null 2>&1 < /dev/null; sleep 0.4
check "island.enable off: koompi-osd still peeks, in a window" "$(prop state) $(prop built)" "peek true"
call island open; sleep 0.3
check "  and island open still does nothing" "$(prop state)" peek
sleep 3
check "  then rest" "$(prop state)" rest
call probe enable true; sleep 0.3
echo DONE
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" \
    XDG_CONFIG_HOME="$WORK/config" XDG_STATE_HOME="$WORK/state" XDG_CACHE_HOME="$WORK/cache" XDG_DATA_HOME="$WORK/data" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep -E '^(PASS|FAIL) ' "$WORK/kwin.log"
grep -qx DONE "$WORK/kwin.log" || { cat "$WORK/qs.log" >&2; fail "the probe did not finish"; }
plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -q '^FAIL ' "$WORK/kwin.log" && { grep -E 'WARN|ERROR' <<< "$plain" | grep -v 'Signal detected' | head -40 >&2; fail "the peek did not behave as the design says"; }
errors="$(grep -E 'TypeError|ReferenceError|SyntaxError|Binding loop|Cannot assign' <<< "$plain")"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" >&2; fail "the peek logged errors"; }
echo "ok   peek: osd and osdVolume draw in it, osdVolumeOpen follows it, the warning holds, layouts peek, open and off as designed"
