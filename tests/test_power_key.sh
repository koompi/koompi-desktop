#!/usr/bin/env bash
# A tap of the power key opens the session menu, the one Ctrl+Alt+Delete opens, and a second tap closes it; logind is
# told to ignore the key (tests/test_power_key_logind.sh), so the bind is all a tap does. While the screen is locked a
# tap opens nothing over the lock and leaves nothing to open once it is unlocked.
#
# Live: the repo's own Hyprland config nested in a headless KWin on a private bus (tests/with-nested-hyprland.sh), the
# real SessionScreen in a probe shell, and the key typed into the KWin (tests/kwin_fake_keys.py, KEY_POWER), so
# Hyprland reads it from its own keyboard and fires its own bind. The lock is a session lock the probe takes, as the
# shell's lock screen does. systemctl, loginctl and the rest are PATH stand-ins that record their argv, so nothing
# here can power off a machine.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] \
    || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/bin" "$WORK/shell"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/busctl"
STANDINS=(systemctl loginctl reboot poweroff shutdown halt koompi-logout)
for name in "${STANDINS[@]}"; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "%s $*" >> "%s"\nexit 0\n' "$name" "$WORK/calls" > "$WORK/bin/$name"
done
touch "$WORK/calls"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/power_key_probe.qml" <<'QML'
import qs
import qs.modules.koompi.sessionScreen
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    SessionScreen {}

    WlSessionLock {
        id: lock
        locked: GlobalStates.screenLocked
        surface: Component {
            WlSessionLockSurface {
                color: "black"
            }
        }
    }

    IpcHandler {
        target: "probe"

        function lock(): void {
            GlobalStates.screenLocked = true;
        }

        function unlock(): void {
            GlobalStates.screenLocked = false;
        }

        function locked(): string {
            return `${GlobalStates.screenLocked} ${lock.secure}`;
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
set -uo pipefail
export PATH="$WORK_PK/bin:$PATH" KOOMPI_SHELLD="$WORK_PK/bin/koompi-shelld"
note() { printf '%s %s\n' "$1" "$2" >> "$WORK_PK/readings"; }
state() { qs -p power_key_probe.qml ipc call session state 2> /dev/null < /dev/null; }
probe() { qs -p power_key_probe.qml ipc call probe "$@" 2> /dev/null < /dev/null; }
# KEY_POWER, through the KWin's fake input: the helper's own table has no power key
power() {
    python3 -I -c 'import sys; sys.path.insert(0, sys.argv[1]); import kwin_fake_keys as k; k.NAMES["power"] = 116; sys.argv = [sys.argv[0], "power"]; k.main()' \
        "$REPO_ROOT_PK/tests" 2>> "$WORK_PK/keys.err"
}
# waits up to 4 s for the menu to read open (`pending=...`) or closed
settle() {
    local want=$1 now _
    for _ in $(seq 1 40); do
        now="$(state)"
        [[ $want == open && $now == pending=* ]] && break
        [[ $want == closed && $now == closed ]] && break
        sleep 0.1
    done
    state
}

note bind "$(hyprctl binds -j | jq -c '[.[] | select(.key == "XF86PowerOff") | {locked, modmask}]')"
cd "$WORK_PK/shell"
qs -p power_key_probe.qml > "$WORK_PK/qs.log" 2>&1 &
qs_pid=$!
for _ in $(seq 1 80); do qs -p power_key_probe.qml ipc show > /dev/null 2>&1 && break; sleep 0.5; done
for _ in $(seq 1 50); do hyprctl globalshortcuts 2> /dev/null | grep -q 'quickshell:sessionToggle' && break; sleep 0.2; done
sleep 1

note rest "$(state)"
power
note tap "$(settle open)"
power
note again "$(settle closed)"

probe lock
for _ in $(seq 1 50); do [[ "$(probe locked)" == "true true" ]] && break; sleep 0.1; done
note locked "$(probe locked)"
power
sleep 1.5
note locked-tap "$(state)"
probe unlock
for _ in $(seq 1 50); do [[ "$(probe locked)" == "false false" ]] && break; sleep 0.1; done
sleep 1
note unlocked "$(probe locked) $(state)"
power
note unlocked-tap "$(settle open)"
power
note unlocked-again "$(settle closed)"
note calls "$(tr '\n' '|' < "$WORK_PK/calls")"

kill "$qs_pid" 2> /dev/null
wait "$qs_pid" 2> /dev/null
exit 0
SH

WORK_PK="$WORK" REPO_ROOT_PK="$REPO_ROOT" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$WORK/inner.sh"
rc=$?
[[ $rc == 77 ]] && { echo "skip: nested Hyprland unavailable"; exit 0; }

reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null | sed 's/remaining=[0-9]*/remaining=N/'; }
dump() {
    echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null
    echo "--- keys.err ---" >&2; cat -- "$WORK/keys.err" >&2 2> /dev/null
    echo "--- qs.log ---" >&2; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25 >&2
}
check() { # name, expected reading, what it proves
    [[ "$(reading "$1")" == "$2" ]] || { dump; fail "$3: $1 read '$(reading "$1")', expected '$2'"; }
    echo "ok   $3"
}

[[ $rc == 0 ]] || { dump; fail "the nested session failed ($rc)"; }
[[ -s "$WORK/readings" ]] || { dump; fail "setup: the session recorded nothing"; }
check bind '[{"locked":false,"modmask":0}]' \
    "Hyprland holds one bind on the power key alone, not marked to work on the lock screen"
check rest "closed" "setup: the session menu is closed at rest"
check tap "pending= remaining=N focus=lock labelled=true" "a tap of the power key opens the session menu, on Lock, every tile labelled"
check again "closed" "a second tap closes it"
check locked "true true" "setup: the probe holds a session lock the compositor confirmed"
check locked-tap "closed" "locked, a tap opens nothing over the lock"
check unlocked "false false closed" "unlocked again, nothing the locked tap did is waiting to open"
check unlocked-tap "pending= remaining=N focus=lock labelled=true" "after the lock, a tap opens the menu again"
check unlocked-again "closed" "and a second tap closes it"
check calls "" "nothing was asked to power off, restart, suspend or log out"
grep -nE 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not installed|is not defined' "$WORK/qs.log" >&2 \
    && fail "the probe shell logged a QML error"
echo "ok   the probe shell logged no QML error"
