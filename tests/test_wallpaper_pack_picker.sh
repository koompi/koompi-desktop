#!/usr/bin/env bash
# The wallpaper picker opens on Pictures/Wallpapers, and on the shipped set in /usr/share/backgrounds/koompi when that
# folder is missing or empty, so a packaged install shows the pack the first time. The Wallpapers singleton is loaded
# by a stand-in shell.qml beside the real tree, in headless KWin on a private bus, with a throwaway HOME.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$ROOT/dots/.config/quickshell/koompi"
SYSTEM=/usr/share/backgrounds/koompi
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for tool in qs kwin_wayland dbus-run-session; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the picker is not loaded"; exit 0; }
done

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/shell"
for entry in "$SHELL_ROOT"/*; do
    [[ "${entry##*/}" == shell.qml ]] || ln -s "$entry" "$T/shell/${entry##*/}"
done
cat > "$T/shell/shell.qml" <<'QML'
import QtQuick
import Quickshell
import qs.services

ShellRoot {
    // as shell.qml does at start
    Component.onCompleted: Wallpapers.load()

    Timer {
        interval: 2500
        running: true
        onTriggered: {
            console.log("PICKER_DIR=" + Wallpapers.effectiveDirectory);
            Qt.quit();
        }
    }
}
QML

# one headless KWin for all three homes: Idle.qml in qs.services holds a PanelWindow, which has no offscreen backend
mkdir -p "$T/rt" "$T/rec" "$T/kwin-home"
chmod 700 "$T/rt"
printf '#!/usr/bin/env bash\nexit 0\n' > "$T/rec/easyeffects"
chmod +x "$T/rec/easyeffects"
prepare() { # prepare <case>: a throwaway home for one run
    local home="$T/$1"
    mkdir -p "$home/config/koompi" "$home/state/quickshell/user"
    echo greeted > "$home/state/quickshell/user/first_run.txt"
    echo '{"language": {"ui": "en_US"}}' > "$home/config/koompi/config.json"
}
cat > "$T/inner.sh" <<SH
#!/usr/bin/env bash
for c in missing empty own; do
    h="$T/\$c"
    HOME="\$h" XDG_CONFIG_HOME="\$h/config" XDG_STATE_HOME="\$h/state" XDG_CACHE_HOME="\$h/cache" XDG_DATA_HOME="\$h/data" \
        timeout 30 qs -p "$T/shell/shell.qml" > "$T/\$c.log" 2>&1 < /dev/null
done
SH
chmod +x "$T/inner.sh"
run_cases() {
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
        HOME="$T/kwin-home" XDG_RUNTIME_DIR="$T/rt" PATH="$T/rec:$PATH" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$T/no-system-bus" \
        timeout 180 dbus-run-session --config-file="$ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$T/inner.sh" > "$T/kwin.log" 2>&1
}
opened() { sed -n 's/.*PICKER_DIR=//p' "$T/$1.log" | tail -n1; }
check_log() {
    ! grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not installed|is not defined' "$T/$1.log" \
        | grep -E 'services/Wallpapers\.qml|shell\.qml' || fail "the picker case '$1' logged errors from Wallpapers.qml"
}

prepare missing
prepare empty
mkdir -p "$T/empty/Pictures/Wallpapers"
touch "$T/empty/Pictures/Wallpapers/.directory"
prepare own
mkdir -p "$T/own/Pictures/Wallpapers"
cp -- "$ROOT/wallpapers/koompi-antlers.jpg" "$T/own/Pictures/Wallpapers/mine.jpg"
run_cases

for c in missing empty; do
    expected="$T/$c/Pictures/Wallpapers"
    [[ -d "$SYSTEM" ]] && expected="$SYSTEM"
    got="$(opened "$c")"
    check_log "$c"
    [[ "$got" == "$expected" ]] || fail "with Pictures/Wallpapers $c the picker opened on '$got', not $expected: $(tail -5 "$T/$c.log") $(tail -3 "$T/kwin.log")"
    echo "ok   picker: Pictures/Wallpapers $c opens on $got"
done

got="$(opened own)"
check_log own
[[ "$got" == "$T/own/Pictures/Wallpapers" ]] || fail "with a wallpaper of the user's the picker opened on '$got', not Pictures/Wallpapers"
echo "ok   picker: a Pictures/Wallpapers with the user's own opens there"

[[ -d "$SYSTEM" ]] || echo "note: $SYSTEM is not on this machine, so the fallback was checked as staying put"
echo "wallpaper picker test passed"
