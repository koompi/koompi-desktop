#!/usr/bin/env bash
# Super+Shift+Up and Down carry a window between the laptop's screen and a display above it, in a real Hyprland nested in a
# headless KWin: a tiled window and a floating one go up onto the display above and come back down, and the focus goes with them
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ ${1:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland kitty dbus-run-session jq; do
        command -v "$tool" > /dev/null || { echo "skip: $tool not installed"; exit 0; }
    done
    "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

failed=0
case_failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=1; case_failed=1; }
end_case() { (( case_failed )) || printf 'PASS %s\n' "$1"; case_failed=0; }
trap 'pkill -f "kitty --title mover-" 2> /dev/null; hyprctl output remove HDMI-A-9 > /dev/null 2>&1; hyprctl output remove eDP-9 > /dev/null 2>&1' EXIT

count() { hyprctl monitors -j | jq length; }
all() { hyprctl monitors all -j | jq -c 'map({name, x, y, scale, disabled})'; }
screen_of() { hyprctl clients -j | jq -r --arg t "$1" '.[] | select(.title == $t) | .monitor' | head -1; }
monitor_id() { hyprctl monitors -j | jq -r --arg n "$1" '.[] | select(.name == $n) | .id'; }
focused() { hyprctl activewindow -j | jq -r '.title // empty'; }
on() { for _ in $(seq 1 25); do [[ "$(screen_of "$1")" == "$(monitor_id "$2")" ]] && return 0; sleep 0.2; done; return 1; }
open() {
    hyprctl dispatch "hl.dsp.exec_cmd(\"kitty --title $1\")" > /dev/null 2>&1
    for _ in $(seq 1 50); do [[ -n "$(screen_of "$1")" ]] && sleep 0.5 && return 0; sleep 0.2; done
    return 1
}
# what Super+Shift+arrow runs (keybinds.lua, window_move in lib/init.lua)
move() { hyprctl dispatch "window_move(\"$1\")" > /dev/null 2>&1; sleep 0.4; }

# the laptop's screen alone, then a 1080p display with no size: the default puts it above (display_scale.lua)
host="$(hyprctl monitors -j | jq -r '.[0].name')"
hyprctl eval 'hl.monitor({output = "", mode = "preferred", position = "auto", scale = "auto"})' > /dev/null
hyprctl output create headless eDP-9 > /dev/null
for _ in $(seq 1 30); do (( $(count) >= 2 )) && break; sleep 0.2; done
hyprctl eval "hl.monitor({output = \"$host\", disabled = true})" > /dev/null
for _ in $(seq 1 30); do [[ "$(hyprctl monitors -j | jq -r 'map(.name) | join(" ")')" == eDP-9 ]] && break; sleep 0.2; done
hyprctl output create headless HDMI-A-9 > /dev/null
for _ in $(seq 1 30); do [[ "$(hyprctl monitors -j | jq -r '.[] | select(.name == "HDMI-A-9") | "\(.x),\(.y)"')" == 0,0 ]] && break; sleep 0.2; done
layout="$(hyprctl monitors -j | jq -r 'sort_by(.name) | map("\(.name) \(.x),\(.y)") | join(" | ")')"
[[ $layout == "HDMI-A-9 0,0 | eDP-9 0,1080" ]] || { fail "the display is not above the laptop's screen: $(all)"; exit 1; }

hyprctl dispatch "hl.dsp.focus({ monitor = \"eDP-9\" })" > /dev/null 2>&1
open mover-a || { fail "kitty did not open"; exit 1; }
on mover-a eDP-9 || fail "the window did not open on the laptop's screen: $(hyprctl clients -j | jq -c 'map({title, monitor})')"
move u
on mover-a HDMI-A-9 || fail "Super+Shift+Up left the window on the laptop's screen: $(hyprctl clients -j | jq -c 'map({title, monitor})')"
[[ "$(focused)" == mover-a ]] || fail "the focus did not go up with the window: $(focused)"
move d
on mover-a eDP-9 || fail "Super+Shift+Down did not bring the window back to the laptop's screen: $(hyprctl clients -j | jq -c 'map({title, monitor})')"
end_case "a tiled window goes up to the display above and back down"

# two windows side by side on the laptop: Up from either one leaves the screen, there is nothing above it there
open mover-b || fail "the second kitty did not open"
on mover-b eDP-9 || fail "the second window is not on the laptop's screen"
move u
on mover-b HDMI-A-9 || fail "Super+Shift+Up from one of two side-by-side windows did not go up: $(hyprctl clients -j | jq -c 'map({title, monitor})')"
on mover-a eDP-9 || fail "the other window moved too"
end_case "one of two side-by-side windows goes up on its own"

# a floating window crosses too
hyprctl dispatch "hl.dsp.focus({ window = \"title:mover-a\" })" > /dev/null 2>&1
hyprctl dispatch 'hl.dsp.window.float({ action = "enable" })' > /dev/null 2>&1
sleep 0.4
[[ "$(hyprctl clients -j | jq -r '.[] | select(.title == "mover-a") | .floating')" == true ]] || fail "could not float the window"
move u
on mover-a HDMI-A-9 || fail "Super+Shift+Up left a floating window on the laptop's screen: $(hyprctl clients -j | jq -c 'map({title, monitor, floating, at})')"
move d
on mover-a eDP-9 || fail "Super+Shift+Down did not bring a floating window back: $(hyprctl clients -j | jq -c 'map({title, monitor, floating, at})')"
end_case "a floating window goes up and back down"

(( failed )) && exit 1
echo "ok   window move monitor nested: Super+Shift+Up and Down carry a window between the laptop and the display above it"
