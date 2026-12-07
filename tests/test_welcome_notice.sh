#!/usr/bin/env bash
# E18: the welcome window's colour notice sends the user to things that exist. It named a "Reload Hyprland &
# Quickshell" button that is gone; every button it names must be a label the shell still shows, and the restart
# chord it gives must be bound.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$ROOT/dots/.config/quickshell/koompi"
WELCOME="$SHELL_ROOT/welcome.qml"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

mapfile -t named < <(grep -oP 'Click \\"\K[^"\\]+' "$WELCOME")
for label in "${named[@]}"; do
    grep -rqF --include='*.qml' --include='*.js' --exclude=welcome.qml "\"$label\"" "$SHELL_ROOT" \
        || fail "welcome.qml tells the user to click \"$label\", which nothing else in the shell shows"
done
echo "ok   welcome: every button the notice names exists (${#named[@]} named)"

grep -q 'press Ctrl+Super+R to restart it' "$WELCOME" || fail "the notice does not give the restart chord"
grep -q 'hl.bind("CTRL + SUPER + R"' "$ROOT/dots/.config/hypr/hyprland/keybinds.lua" \
    || fail "Ctrl+Super+R is not bound, yet the welcome notice names it"
echo "ok   welcome: the notice's restart chord, Ctrl+Super+R, is bound"
