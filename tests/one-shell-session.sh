#!/usr/bin/env bash
# The inner half of test_one_shell.sh. It runs only inside tests/with-nested-hyprland.sh (a headless
# KWin on a private bus with a HOME and runtime dir of its own); never start it on a real session.
set -uo pipefail
hyprctl binds -j > "$OUT/binds.json"
mkdir -p "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
cp "$OUT/config.json" "$HOME/.config/koompi/config.json"
qs -p "$SHELL_ROOT" > "$OUT/qs.log" 2>&1 & qs_pid=$!
for _ in $(seq 1 100); do qs -p "$SHELL_ROOT" ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 6
qs -p "$SHELL_ROOT" ipc show > "$OUT/ipc.txt" 2>&1
for _ in $(seq 1 5); do hyprctl -j layers | jq -c '[.[] | .levels[] | .[] | {namespace, x, y, w, h}]'; sleep 0.2; done > "$OUT/layers"
hyprctl -j monitors | jq -c '.[0] | {width, height}' > "$OUT/monitor.json"
kill "$qs_pid"; wait "$qs_pid" 2> /dev/null
echo DONE > "$OUT/done"
