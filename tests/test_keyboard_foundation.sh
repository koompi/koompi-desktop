#!/usr/bin/env bash
# The keyboard on the shared widgets: the focus ring on the RippleButton family, Enter pressing a focused button and
# stopping there, a notification group's keys acting on the child that has them, Tab leaving a MaterialTextArea, and the
# layout switch on the lock screen. The session is tests/keyboard-foundation-session.sh, which nests everything it
# starts in tests/with-nested-hyprland.sh (a headless KWin on a private bus, a HOME and runtime dir of its own).
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

failed=0
# read where it is written, so a machine with no nested Hyprland still checks it: the session reads it from Hyprland
if grep -A1 -F 'hl.bind("SUPER + Space"' "$REPO_ROOT/dots/.config/hypr/hyprland/keybinds.lua" | grep -q 'locked = true'; then
    echo "ok   keybinds.lua binds Super+Space with locked = true"
else
    echo "FAIL: the Super+Space layout switch is not bound with locked = true, so the lock screen cannot switch layout" >&2
    failed=1
fi

bash "$REPO_ROOT/tests/keyboard-foundation-session.sh" "$@" || failed=1
exit $failed
