#!/usr/bin/env bash
# A notice over a fullscreen window (services/notice-rules.js, docs/navigation.md): on the focused screen showing a
# fullscreen window an app's notice does not peek, critical or not, and goes to the right panel's list unread; nothing
# peeks late when the window leaves fullscreen; an app's critical notice on screen when the window goes fullscreen
# leaves for the list and does not come back. The desktop's own alarm (sent critical by the shell, the battery) and the
# end of a pomodoro phase still peek over it.
# A probe runs the real Island and the real Notifications on a private bus, in Hyprland nested in a headless KWin; the
# fullscreen window is a kitty given Super+F's own dispatch, and notify-send sends the notices. Every peek the island
# shows is recorded, so a peek too short for a poll still counts. NOTICE_SHOTS=<dir> keeps a shot of each step.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty notify-send busctl grim; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }

WORK="$(mktemp -d)"
# under /tmp: a unix socket path in a longer TMPDIR passes sun_path's 108 bytes
RUN="$(mktemp -d /tmp/hr.XXXXXX)"
trap 'rm -rf -- "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
H="$WORK/home"
mkdir -p "$H/.config/hypr" "$H/.config/koompi" "$H/.local/state/quickshell/user" "$H/.local/share" "$H/.cache" "$WORK/bin" "$WORK/shell"
echo greeted > "$H/.local/state/quickshell/user/first_run.txt"
# a two-second focus lap, so the test sees a phase end
echo '{"windows": {"workspaceHelp": false}, "light": {"night": {"automatic": false}}, "notifications": {"timeout": 2000},
 "time": {"pomodoro": {"focus": 2, "breakTime": 60, "longBreak": 60}}}' > "$H/.config/koompi/config.json"
cat > "$H/.config/hypr/hyprland.lua" << 'LUA'
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done

cat > "$WORK/shell/notice_probe.qml" << 'QML'
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: probe
    property var seen: []

    Island { id: island }
    Component.onCompleted: void Notifications.list

    Connections {
        target: island
        function onPeekSpecChanged() {
            const s = island.peekSpec;
            if (s)
                probe.seen.push(s.id + ":" + (s.notice?.text ?? s.text ?? ""));
        }
    }

    IpcHandler {
        target: "probe"
        function ready(): string { return String(Config.ready && Persistent.ready); }
        // the island's own reading of the one fullscreen check, for the screen it is on
        function covered(): string { return String(island.fullscreen); }
        function state(): string { return island.state; }
        function mark(): void { probe.seen = []; }
        function seen(): string { return probe.seen.join(","); }
        // the right panel's list: its app groups, each with its summaries
        function panel(): string {
            return Notifications.panelAppNameList.map(app => app + "=" + Notifications.panelGroupsByAppName[app].notifications.map(n => n.summary).join("+")).join(" ");
        }
        function unread(): int { return Notifications.unread; }
        function popups(): int { return Notifications.popupList.length; }
        function pomodoro(): void { TimerService.togglePomodoro(); }
        function stopPomodoro(): void { TimerService.resetPomodoro(); }
    }
}
QML

cat > "$WORK/inner.sh" << 'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1
cd "$WORK/shell" || exit 1
qs -p notice_probe.qml > "$WORK/qs.log" 2>&1 & qs_pid=$!
kitty_pid=""
# an app still open when the nested compositor exits can crash, and a crash under this uid toasts the live desktop
cleanup() {
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    [[ -n $kitty_pid ]] && wait "$kitty_pid" 2> /dev/null
    kill "$qs_pid" 2> /dev/null; wait "$qs_pid" 2> /dev/null
    nested_hyprland_stop "$hypr_pid" "$HYPRLAND_INSTANCE_SIGNATURE"
}
trap cleanup EXIT
call() { qs -p notice_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
has() { if [[ "$2" == *"$3"* ]]; then echo "PASS $1"; else echo "FAIL $1: '$3' not in '$2'"; fi; }
hasnt() { if [[ "$2" != *"$3"* ]]; then echo "PASS $1"; else echo "FAIL $1: '$3' in '$2'"; fi; }
shot() { [[ -n ${NOTICE_SHOTS:-} ]] && grim "$NOTICE_SHOTS/$1.png" 2> /dev/null; }
# waits up to 3 s for the island to read the screen as covered ($1 true) or not
covered() { for _ in $(seq 1 30); do [[ "$(call probe covered)" == "$1" ]] && return 0; sleep 0.1; done; return 1; }
FULL='hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })'
toggle_full() {
    hyprctl dispatch "hl.dsp.focus({ window = \"address:$win\" })" > /dev/null
    hyprctl dispatch "$FULL" > /dev/null
}

for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
for _ in $(seq 1 50); do busctl --user status org.freedesktop.Notifications > /dev/null 2>&1 && break; sleep 0.2; done
kitty --class noticefs --start-as=normal -o remember_window_size=no -o background=#ff00ff -o confirm_os_window_close=0 sleep 600 > /dev/null 2>&1 &
kitty_pid=$!
win=""
for _ in $(seq 1 50); do win="$(hyprctl -j clients | jq -r '[.[] | select(.class == "noticefs")] | last | .address // empty')"; [[ -n $win ]] && break; sleep 0.2; done
[[ -n $win ]] || { echo "FAIL no window came up"; echo DONE; exit 0; }
sleep 1

toggle_full
covered true || echo "FAIL the window did not go fullscreen: $(hyprctl -j clients | jq -c '.[] | {class, fullscreen}')"
call probe mark
notify-send -a Mail "Over the film" "from Dara"; sleep 1.5
shot 1-app-notice-over-fullscreen
check "fullscreen: an app's notice does not peek" "$(call probe seen)|$(call probe state)" "|rest"
has "  it is in the right panel's list" "$(call probe panel)" "Mail=Over the film"
check "  and unread" "$(call probe unread)" 1
notify-send -a Mail -u critical "Call from Dara" ""; sleep 1.5
check "  an app's critical one does not peek either" "$(call probe seen)|$(call probe state)" "|rest"
has "  it is in the list too" "$(call probe panel)" "Call from Dara"
notify-send -a Shell -u critical "Critically low battery" "Please charge"; sleep 1
shot 2-battery-over-fullscreen
check "  the desktop's own critical one peeks" "$(call probe state) $(call probe seen)" "peek notice:Critically low battery"
call notifications dismissOne > /dev/null; sleep 0.8
call probe mark; call probe pomodoro
timer=""
for _ in $(seq 1 40); do [[ "$(call probe seen)" == *timer:* ]] && { timer=yes; break; }; sleep 0.1; done
check "  and a pomodoro phase's end peeks" "$timer" yes
call probe stopPomodoro; sleep 1.5

call probe mark
toggle_full
covered false || echo "FAIL the window did not leave fullscreen"
sleep 1.5
check "out of fullscreen: nothing held peeks late" "$(call probe seen)|$(call probe state)|$(call probe popups)" "|rest|0"

notify-send -a Mail -u critical "Stays" "until dismissed"; sleep 1
check "an app's critical one peeks on a plain screen" "$(call probe state) $(call probe seen)" "peek notice:Stays"
call probe mark
toggle_full
covered true || echo "FAIL the window did not go fullscreen again"
sleep 1
shot 3-critical-taken-down
check "  the screen going fullscreen takes it down" "$(call probe state)|$(call probe popups)" "rest|0"
has "  into the list" "$(call probe panel)" "Stays"
toggle_full
covered false || echo "FAIL the window did not leave fullscreen again"
sleep 1.5
hasnt "  and it does not come back" "$(call probe seen)|$(call probe state)" "Stays"
echo DONE
SH
chmod +x "$WORK/inner.sh"

[[ -n ${NOTICE_SHOTS:-} ]] && NOTICE_SHOTS="$(realpath -m -- "$NOTICE_SHOTS")" && mkdir -p "$NOTICE_SHOTS" && export NOTICE_SHOTS
# a shell that crashes here never reaches systemd-coredump or the live desktop's crash toast
core=()
command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
"${core[@]}" env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$H" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$H/.config" XDG_STATE_HOME="$H/.local/state" XDG_CACHE_HOME="$H/.cache" \
    XDG_DATA_HOME="$H/.local/share" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

failed=0
grep -E '^(PASS|FAIL|INFO) ' "$WORK/kwin.log"
grep -qx DONE "$WORK/kwin.log" || { tail -20 "$WORK/kwin.log" >&2; tail -20 "$WORK/qs.log" >&2; failed=1; echo "FAIL: the probe did not finish" >&2; }
grep -q '^FAIL ' "$WORK/kwin.log" && failed=1
plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|SyntaxError|Binding loop|Cannot assign|is not a type|is not defined|is not installed' <<< "$plain")"
[[ -z $errors ]] || { printf '%s\n' "$errors" >&2; failed=1; echo "FAIL: the shell logged errors" >&2; }
(( failed )) || echo "ok   notices over a fullscreen window: an app's, critical too, waits in the list unread and never peeks late; one on screen leaves when the window goes fullscreen; the battery and a pomodoro phase still peek"
exit "$failed"
