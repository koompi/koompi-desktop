#!/usr/bin/env bash
# The right panel hangs flush from the bar and the screen's right edge, the apps card's mirror, as tall as what it
# holds. The checks that read files run here; the sessions are tests/right-panel-flush-session.sh, which nests everything
# it starts (a headless KWin on a private bus, a HOME and runtime dir of its own; Hyprland inside it through
# tests/with-nested-hyprland.sh): the card's height and its one move at 1920x1200 and 1366x768, its layer's top on the
# bar's lower edge every frame (so it keeps to the bar's zone, adding no margin of its own), Super+N and the ways to
# close, the pin, two outputs, and the join with the bar.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"
SR="$SHELL_ROOT/modules/koompi/sidebarRight"
WIN="$SR/SidebarRightWindow.qml"

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }

hits="$(grep -rl --include='*.qml' 'quickshell:sidebarRight' "$SHELL_ROOT" | sed "s|$SHELL_ROOT/||")"
[[ $hits == modules/koompi/sidebarRight/SidebarRightWindow.qml ]] || fail "the panel's layer is named in other than its one window: $(tr '\n' ' ' <<< "$hits")"
if [[ -f $WIN ]]; then
    # the crash rule: nothing that decides whether the window shows reads the window's own screen
    grep -nE '(win|panelWindow)\.screen\b' "$WIN" && fail "the panel's window reads its own screen; its screen comes from SidebarRight"
    grep -qE '^\s*screen: win\.target' "$WIN" || fail "the panel's window is not put on the screen SidebarRight chose"
    grep -qE '^\s*visible: win\.wanted \|\| win\.reveal > 0' "$WIN" || fail "the panel's window does not stay for its slide back"
    grep -q 'BarHungShape {' "$WIN" && grep -qE '^\s*mirrored: true' "$WIN" || fail "the panel is not drawn by the shared bar-hung shape, mirrored"
    grep -qE 'barFill: win\.bar\?\.barSurface' "$WIN" || fail "attached, the panel's fill is not the bar's own surface"
    grep -qE '^\s*flush: true' "$WIN" && fail "the panel takes its attached fill from a flush BarCutFill, which would hold the bar's floor whenever the window lives"
    # out and flush on a screen, said in one place, under the names a BarHang takes
    block="$(awk '/readonly property BarHang hang: BarHang \{/, /^    \}/' "$WIN")"
    (( $(grep -c 'BarHang {' "$WIN") == 1 )) || fail "the panel's window holds $(grep -c 'BarHang {' "$WIN") BarHangs; one surface, one hang"
    for name in bar out top bottom; do
        grep -qE "^ +$name: " <<< "$block" || fail "the panel's hang, a BarHang, does not say '$name'"
    done
    grep -qE 'anchors\.(leftMargin|margins)|elevationMargin \* 2' "$WIN" && fail "the panel's content still sits a margin inside its window"
    grep -q 'clip: true' "$WIN" || fail "the panel's window does not clip, so its card would show outside its edge on its way in"
else
    fail "modules/koompi/sidebarRight/SidebarRightWindow.qml, the panel's window, is missing"
fi
grep -nE '^\s*border\.(width|color)' "$SR/SidebarRightContent.qml" && fail "the panel's content still draws a card edge of its own; the surface is the bar's"
grep -qE 'readonly property real natural:' "$SR/SidebarRightContent.qml" || fail "the panel's content does not say how tall it wants to be"
grep -q 'function onIslandOpenChanged' "$SR/SidebarRight.qml" || fail "the island does not close an unpinned panel"
grep -q 'namespace = "quickshell:sidebarRight" }, ignore_alpha = 0.2' "$HYPR/rules.lua" \
    || fail "rules.lua does not cut the panel from the bar's glass at the bar's cutoff (ignore_alpha 0.2)"
grep -q 'namespace = "quickshell:sidebarRight" }, no_anim = true' "$HYPR/rules.lua" || fail "rules.lua lets Hyprland animate the panel's layer; the shell slides it"
# a panel that hangs from the bar comes out from beneath it (docs/navigation.md, Motion); slide top starts at the screen's edge
grep -nE 'animation *= *"slide top"' "$HYPR/rules.lua" && fail "a layer slides down from the screen's top edge, across the bar"
(( failed )) || echo "PASS static: one panel window on the screen SidebarRight chose, never reading its own, clipped; the shared shape mirrored in the bar's own surface; no card edge or margin of its own; one place that says out and flush; no layer slides across the bar"

for part in "room 1920x1200" "room 1366x768" doors pinned screens join; do
    # shellcheck disable=SC2086
    bash "$REPO_ROOT/tests/right-panel-flush-session.sh" $part
    rc=$?
    (( rc == 0 )) || failed=$(( failed + 1 ))
done

(( failed )) && exit 1
echo "ok   right panel flush: under the bar at the screen's right edge, as tall as what it holds, one move of its lower edge, Super+N and every way to close, the pin, two outputs, and no line where it meets the bar"
