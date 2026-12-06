#!/usr/bin/env bash
# A panel that hangs from the bar comes out from beneath it, never across it (docs/navigation.md, Motion).
# Hyprland's `slide top` starts a layer at the screen edge, so the card crosses the bar on its way down.
# A panel that hangs from the bar does the move itself, in a window that starts under the bar and clips: the right
# panel slides in from the screen's right edge with its top on the bar's edge (tests/test_right_panel_flush.sh);
# anything else under the bar appears in place (Hyprland's popin).
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
RULES="$REPO_ROOT/dots/.config/hypr/hyprland/rules.lua"
SR="$REPO_ROOT/dots/.config/quickshell/koompi/modules/koompi/sidebarRight/SidebarRightWindow.qml"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

grep -nE 'animation *= *"slide top"' "$RULES" && fail "a layer slides in from the top edge, across the bar"
echo "ok   no layer slides down from the screen edge across the bar"

grep -qE 'namespace = "quickshell:sidebarRight" \}, no_anim = true' "$RULES" || fail "Hyprland still animates the right panel's layer"
# the window respects the bar's exclusive zone, which already starts it at the bar's lower edge; a
# barHeight margin as well puts the card a whole bar lower
grep -qE 'margins\.top:.*barHeight' "$SR" && fail "the right panel adds the bar's height to the exclusive zone, doubling its top gap"
# only over a fullscreen window, where the bar's zone is gone, may it ignore the zone (as the apps card does)
grep 'ExclusionMode.Ignore' "$SR" | grep -qv 'win.fullscreen' && fail "the right panel ignores the bar's exclusive zone, so it would start above the bar's edge"
grep -q 'ExclusionMode.Normal' "$SR" || fail "the right panel does not keep to the bar's exclusive zone"
grep -q 'clip: true' "$SR" || fail "the right panel does not clip, so its card would show outside the screen's edge on its way in"
grep -q 'property real reveal' "$SR" || fail "the right panel has no reveal to slide its card on"
grep -q 'reveal > 0' "$SR" || fail "the right panel's window is hidden before its exit slide ends"
echo "ok   the right panel hangs from the bar: window at the bar's edge, clipped, its own slide in from the screen's edge"
