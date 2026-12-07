#!/usr/bin/env bash
# The island (docs/design/island-2026-11.md, docs/navigation.md Roles): one window under the bar's centre that is
# not built at rest, peeks without input, opens on a page by key or IPC with the keyboard, opens on a chip hover with it
# too, and is off with island.enable. A probe runs the real Island scope in a headless KWin on a private bus
# and its own runtime dir, drives it over its own IPC target, and reads state, keyboard focus and input mask from
# the window. island.hoverOpen is written through Config and read back from config.json and from a second start.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

keybinds="$HYPR/keybinds.lua"
grep -qxF 'hl.bind("SUPER + M", hl.dsp.global("quickshell:islandToggle"), { description = "Shell: Toggle island" })' "$keybinds" \
    || fail "keybinds.lua does not bind SUPER + M to quickshell:islandToggle"
allow="$(awk -F'\t' '$1 == "dots/.config/hypr/hyprland/keybinds.lua" { print $2 }' "$REPO_ROOT/tests/file-length-allow.txt")"
[[ -n "$allow" ]] && (( $(wc -l < "$keybinds") <= allow )) || fail "keybinds.lua grew past its allow-list row ($allow)"
grep -qE 'namespace = "quickshell:island" \}, no_anim = true' "$HYPR/rules.lua" || fail "rules.lua does not keep Hyprland from animating the island"
grep -E 'quickshell:island"' "$HYPR/rules.lua" | grep -q 'animation' && fail "rules.lua animates the island; it comes out from under the bar by itself"
for media in bar/Media.qml verticalBar/VerticalMedia.qml; do
    grep -qF 'GlobalStates.islandPageRequested("media"' "$SHELL_ROOT/modules/koompi/$media" || fail "$media does not open the island's media page"
done
echo "ok   static: Super+M toggles the island, no slide rule, the bar's media opens the island"

for tool in qs kwin_wayland dbus-run-session python3; do command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }; done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/home" "$WORK/config/koompi" "$WORK/state/quickshell/user" "$WORK/cache" "$WORK/data" "$WORK/rt" && chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
echo greeted > "$WORK/state/quickshell/user/first_run.txt"
echo '{"windows": {"workspaceHelp": false}}' > "$WORK/config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld" && chmod +x "$WORK/bin/koompi-shelld"

cat > "$WORK/shell/island_probe.qml" <<'QML'
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs
import qs.modules.common
import qs.modules.koompi.island

ShellRoot {
    Island { id: island }

    IpcHandler {
        target: "probe"
        function ready(): string { return String(Config.ready); }
        // state, keyboard focus, whether the window takes input, the page
        function snap(): string {
            const w = island.window;
            const focus = !w ? "nowindow" : w.keyboardFocus === WlrKeyboardFocus.OnDemand ? "OnDemand" : w.keyboardFocus === WlrKeyboardFocus.None ? "None" : "other";
            return `${island.state} ${focus} ${w ? w.takesInput : "-"} ${island.opened ? island.page : "-"}`;
        }
        function chip(page: string, hovered: bool): void { GlobalStates.islandChipHovered(page, null, hovered); }
        function click(page: string): void { GlobalStates.islandPageRequested(page, null); }
        function hold(): void { island.hold(); }
        function enable(on: bool): void { Config.options.island.enable = on; }
        function hoverOpen(on: bool): void { Config.options.island.hoverOpen = on; }
        function options(): string { return `${Config.options.island.enable} ${Config.options.island.hoverOpen}`; }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/shell" || exit 1
start() { qs -p island_probe.qml >> "$WORK/qs.log" 2>&1 & QS=$!; for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done; sleep 1; }
stop() { kill "$QS"; wait "$QS"; }
trap 'kill $QS 2> /dev/null; wait $QS 2> /dev/null' EXIT
call() { qs -p island_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
prop() { qs -p island_probe.qml ipc prop get island "$1" 2> /dev/null < /dev/null; }
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
start

check "closed: nothing is built" "$(prop built)" false
check "closed: the state is rest" "$(prop state)" rest
call island page nope; sleep 0.3
check "an unknown page stays shut" "$(prop state) $(prop built)" "rest false"

call island open; sleep 0.3
# with nothing playing, open shows the first available page after media, so this changes as pages land
check "open: the media page, with the keyboard" "$(call probe snap)" "open OnDemand true day"
check "open: IPC reads the page" "$(prop current)" day
call island close; sleep 0.3
check "closed again: rest, no keyboard" "$(call probe snap | cut -d' ' -f1-2)" "rest None"

call island peek volume_up Test 50 400
check "a peek takes neither keyboard nor pointer" "$(call probe snap)" "peek None false -"
sleep 1
check "the peek goes after its duration" "$(prop state)" rest

call island open; call island peek volume_up Test 50 400; sleep 0.2
check "a peek does not replace an open island" "$(call probe snap)" "open OnDemand true day"
sleep 0.6
check "and leaves it open" "$(prop state)" open
call island close; sleep 0.3

call probe chip media true; sleep 0.6
check "a chip hover opens the page with the keyboard, so its keys work" "$(call probe snap)" "open OnDemand true media"
call probe hold; sleep 0.2
check "a click inside holds it, with the keyboard" "$(call probe snap)" "open OnDemand true media"
call probe chip media false; sleep 0.8
check "a held island stays when the pointer leaves" "$(prop state)" open
call island close; sleep 0.3
call probe chip media true; sleep 0.6; call probe chip media false; sleep 0.8
check "a hover-open island goes when the pointer leaves" "$(prop state)" rest

call probe click media; sleep 0.3
check "a click on the media chip opens it held" "$(call probe snap)" "open OnDemand true media"
call probe click media; sleep 0.3
check "a second click closes it" "$(prop state)" rest

call probe hoverOpen false; sleep 0.5
call probe chip media true; sleep 0.6
check "with hoverOpen off a chip hover opens nothing" "$(prop state)" rest
call probe chip media false

call probe enable false; sleep 0.3
call island open; sleep 0.3
check "with enable off, open does nothing" "$(prop state) $(prop built)" "rest false"
call probe enable true; sleep 0.5
stop

python3 -I -c 'import json, sys; print(json.load(open(sys.argv[1]))["island"]["hoverOpen"])' "$WORK/config/koompi/config.json" > "$WORK/json.out" 2>&1
check "hoverOpen lands in config.json" "$(cat "$WORK/json.out")" False
start
check "and reads back on the next start" "$(call probe options)" "true false"
stop
echo DONE
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" \
    XDG_CONFIG_HOME="$WORK/config" XDG_STATE_HOME="$WORK/state" XDG_CACHE_HOME="$WORK/cache" XDG_DATA_HOME="$WORK/data" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep -E '^(PASS|FAIL) ' "$WORK/kwin.log"
grep -qx DONE "$WORK/kwin.log" || { cat "$WORK/qs.log" >&2; fail "the probe did not finish"; }
plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -q '^FAIL ' "$WORK/kwin.log" && { grep -E 'WARN|ERROR' <<< "$plain" | grep -v 'Signal detected' | head -40 >&2; fail "the island did not behave as the design says"; }
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|island: page|nope' <<< "$plain")"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" >&2; fail "the island logged errors"; }
echo "ok   island: not built at rest, peek without input, open with the keyboard, by hover too, off with enable, hoverOpen persists"
