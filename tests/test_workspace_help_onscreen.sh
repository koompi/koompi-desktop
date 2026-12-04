#!/usr/bin/env bash
# The first-run workspace hint centres itself under the workspaces widget, which
# sits at the near end of its bar - so the centred offset goes negative and the
# hint hangs off the viewport. Layer-shell clips rather than nudging, so nothing
# downstream rescues it.
#
# Measured on 2026-08-04 before the fix: `hyprctl layers` reported the
# quickshell:workspaceHelp surface at `xywh: -180 36 380 200`, losing 180 of 380
# columns and with them the left half of every line of text.
#
# The hint is now a bar popup (StyledPopup), placed and clamped by the code every
# bar popup uses, which tests/test_popup_clamp.sh measures on a real screen for a
# top, bottom, left and right bar. This test holds the hint to that code and the
# code to the clamp on both axes.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
BAR="$ROOT/dots/.config/quickshell/koompi/modules/koompi/bar"
SRC="$BAR/WorkspaceHelp.qml"
POPUP="$BAR/StyledPopup.qml"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -f "$SRC" ]] || fail "missing $SRC"
[[ -f "$POPUP" ]] || fail "missing $POPUP"

# The hint is a StyledPopup and places nothing itself: a window or margins of its
# own would be a second copy of the placement, free to drift from the clamp.
grep -qE '^StyledPopup \{' "$SRC" || fail "WorkspaceHelp is not a StyledPopup; its placement is its own again"
grep -qE 'PanelWindow|margins|clampToScreen' "$SRC" \
    && fail "WorkspaceHelp places itself (a PanelWindow, margins or a clamp of its own) instead of the popup's"
grep -q 'hoverTarget: root.target' "$SRC" || fail "WorkspaceHelp does not hang from its target, the workspaces widget"

grep -q 'function clampToScreen' "$POPUP" \
    || fail "StyledPopup's clampToScreen() is gone; the hint can hang off the viewport again"

# Both axes: `left` is the horizontal bar's failure and `top` is the vertical
# bar's, and they are the same mistake written twice.
margins="$(awk '/^        margins \{/,/^        \}/' "$POPUP")"
[[ -n "$margins" ]] || fail "could not find the margins block in $POPUP"

left_block="$(awk '/^            left: \{/,/^            \}/' <<< "$margins")"
grep -q 'clampToScreen' <<< "$left_block" \
    || fail "the horizontal offset is unclamped; this is the -180 case that shipped"

top_block="$(awk '/^            top: \{/,/^            \}/' <<< "$margins")"
grep -q 'clampToScreen' <<< "$top_block" \
    || fail "the vertical-bar offset is unclamped; same defect, other axis"

# The clamp is worthless if it is handed a constant instead of the real extents.
grep -q 'screen?\.width' <<< "$left_block" \
    || fail "the horizontal clamp does not read the screen width"
grep -q 'screen?\.height' <<< "$top_block" \
    || fail "the vertical clamp does not read the screen height"

# Guard the arithmetic itself, as StyledPopup writes it: floor at 0, ceiling at
# screen minus window, and a window wider than the screen must not produce a
# negative ceiling.
grep -q 'return Math.max(0, Math.min(wanted, screenExtent - extent));' "$POPUP" \
    || fail "StyledPopup's clamp is not max(0, min(wanted, screen - window)) any more; re-check the cases below"
python3 - <<'PY' || exit 1
def clamp(wanted, window, screen):
    return max(0, min(wanted, screen - window))

cases = [
    (-180, 380, 1920,    0, "the shipped defect: negative offset pinned to the edge"),
    ( 780, 380, 1920,  780, "a fitting offset is left alone"),
    (1800, 380, 1920, 1540, "an overhanging offset is pulled back to the far edge"),
    ( 100, 2000, 1920,   0, "a window wider than the screen still starts at 0"),
]
for wanted, window, screen, want, why in cases:
    got = clamp(wanted, window, screen)
    if got != want:
        raise SystemExit(f"clamp({wanted},{window},{screen}) = {got}, want {want} - {why}")
PY

echo "ok"
