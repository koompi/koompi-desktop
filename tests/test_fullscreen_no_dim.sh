#!/usr/bin/env bash
# A fullscreen window is not dimmed (hypr/hyprland/rules.lua; general.lua dims every window without the keys): a video
# made fullscreen on one screen while the keys stay on the other kept a 15% dim and looked dark (Rithy, 2026-12-12).
# In the repo's own config, nested: two kittys, the first made fullscreen by Super+F's dispatch; Hyprland's own no_dim
# property is read for each, then again once the first leaves fullscreen. no_dim holds whichever window has the keys; the
# keys cannot move to the second window here (one output, and a focus under a fullscreen window ends the fullscreen).
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
command -v kitty > /dev/null 2>&1 || { echo "skip: kitty not installed"; exit 0; }
command -v jq > /dev/null 2>&1 || { echo "skip: jq not installed"; exit 0; }

inner="$(mktemp)"
trap 'rm -f "$inner"' EXIT
cat > "$inner" <<'SH'
set -uo pipefail
FULL='hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })'
addr() { hyprctl -j clients | jq -r --arg c "$1" '.[] | select(.class == $c) | .address'; }
spawn() {
    kitty --class "$1" -o remember_window_size=no > /dev/null 2>&1 &
    for _ in $(seq 1 100); do [[ -n "$(addr "$1")" ]] && return 0; sleep 0.1; done
    echo "FAIL: setup: kitty $1 never mapped"; exit 1
}
dim() { hyprctl -j getprop "address:$1" no_dim | jq -r .no_dim; }
spawn nodim.video
spawn nodim.typing
video="$(addr nodim.video)" typing="$(addr nodim.typing)"
hyprctl dispatch "hl.dsp.focus({ window = \"address:$video\" })" > /dev/null
hyprctl dispatch "$FULL" > /dev/null
sleep 0.5
[[ "$(hyprctl -j clients | jq -r --arg a "$video" '.[] | select(.address == $a) | .fullscreen')" == 2 ]] \
    || { echo "FAIL: setup: the window did not go fullscreen"; exit 1; }
fails=0
[[ "$(dim "$video")" == true ]] || { echo "FAIL: a fullscreen window is dimmed when the keys leave it (no_dim $(dim "$video"))"; fails=1; }
[[ "$(dim "$typing")" == false ]] || { echo "FAIL: a window that is not fullscreen lost its dim (no_dim $(dim "$typing"))"; fails=1; }
hyprctl dispatch "$FULL" > /dev/null
sleep 0.5
[[ "$(dim "$video")" == false ]] || { echo "FAIL: a window that left fullscreen is still never dimmed (no_dim $(dim "$video"))"; fails=1; }
exit "$fails"
SH

out="$("$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$inner" 2>&1)"
rc=$?
(( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
(( rc == 0 )) || { printf '%s\n' "$out"; echo "FAIL: a fullscreen window is not dimmed (rc $rc)"; exit 1; }
echo "ok   a fullscreen window is never dimmed; a tiled one still is, and so is the window once it leaves fullscreen"
