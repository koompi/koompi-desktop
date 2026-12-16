#!/usr/bin/env bash
# koompi-displays scale up|down|reset: one step along the scales Settings lists for the display in use, sent through the same
# change as Settings' own, kept at once, and shown as a percentage; a display above another stays above it, centred
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/dots/.local/bin/koompi-displays"

failed=0
case_failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; case_failed=1; }
end_case() { (( case_failed )) || printf 'PASS %s\n' "$1"; case_failed=0; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
stub="$tmp/bin"
mkdir -p "$stub" "$tmp/config/hypr" "$tmp/run"
chmod 700 "$tmp/run"
for cmd in bash jq mktemp mv rm sleep cat mkdir setsid readlink dirname; do
    path="$(command -v "$cmd")" || { echo "FAIL: test host has no $cmd" >&2; exit 1; }
    ln -s "$path" "$stub/$cmd"
done
cp "$REPO_ROOT/tests/displays-hyprctl" "$stub/hyprctl"
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$tmp/osd.log" > "$stub/koompi-osd"
chmod +x "$stub/hyprctl" "$stub/koompi-osd"

lua="$tmp/config/hypr/monitors.lua"
pending="$tmp/run/koompi-displays/pending"
fresh() {
    cp "$REPO_ROOT/tests/displays-monitors.json" "$tmp/state.json"
    : > "$tmp/eval.log"
    : > "$tmp/osd.log"
    rm -rf "$lua" "$tmp/run/koompi-displays"
    [[ -z ${1:-} ]] || { jq "$1" "$tmp/state.json" > "$tmp/state.new" && mv "$tmp/state.new" "$tmp/state.json"; }
}
run_displays() {
    env -i PATH="$stub" HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_RUNTIME_DIR="$tmp/run" \
        HYPRCTL_STATE="$tmp/state.json" HYPRCTL_EVAL_LOG="$tmp/eval.log" bash "$SCRIPT" "$@" > "$tmp/out" 2>&1
}
layout() { jq -r 'map("\(.name) \(.x),\(.y) \(.scale)") | join(" | ")' "$tmp/state.json"; }
osd() { tail -n 1 "$tmp/osd.log"; }
saved() { grep -c "$1" "$lua" 2> /dev/null; }

fresh
run_displays scale up HDMI-A-1 || fail "scale up HDMI-A-1 exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 0,0 1 | HDMI-A-1 1920,0 1.5" ]] || fail "one step up from 1.25 is not 1.5: $(layout)"
[[ ! -e $pending ]] || fail "the step is still waiting for an answer"
(( $(saved 'scale = 1.5,') == 1 )) || fail "the step was not saved under the display's rule: $(cat "$lua" 2>&1)"
grep -qF 'output = "desc:WAM HDMI 18250023"' "$lua" 2> /dev/null || fail "the saved rule does not name the display by its description"
[[ "$(osd)" == "-i desktop_windows -m 150%" ]] || fail "the step did not show 150%: $(osd)"
end_case "up goes one step, saves it under the display's own rule at once and shows the percentage"

fresh '.[0].focused = true | .[1].focused = false'
run_displays scale up || fail "scale up exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 0,0 1.25 | HDMI-A-1 1536,0 1.25" ]] || fail "with no monitor named, the one in use did not step and its neighbour follow: $(layout)"
fresh '.[0].focused = false | .[1].focused = true'
run_displays scale down || fail "scale down exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 0,0 1 | HDMI-A-1 1920,0 1" ]] || fail "down on the display in use is not 1: $(layout)"
end_case "with no monitor named the display in use steps, and the one beside it keeps touching"

fresh
run_displays scale down eDP-1 || fail "down at the lowest step exited non-zero: $(cat "$tmp/out")"
[[ ! -s "$tmp/eval.log" && ! -e $lua ]] || fail "down at the lowest step changed something: $(cat "$tmp/eval.log")"
[[ "$(osd)" == "-i desktop_windows -m 100%" ]] || fail "down at the lowest step did not show where it stands: $(osd)"
fresh '.[0].scale = 1.666667'
run_displays scale up eDP-1 || fail "up at the highest step exited non-zero: $(cat "$tmp/out")"
[[ ! -s "$tmp/eval.log" ]] || fail "up went past the last scale that leaves 1024x640: $(cat "$tmp/eval.log")"
end_case "the ends of the list hold: nothing changes and the percentage still shows"

fresh
run_displays scale reset HDMI-A-1 || fail "reset exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 0,0 1 | HDMI-A-1 1920,0 1" ]] || fail "a display that reports no size did not reset to 1: $(layout)"
fresh '.[0] += {physicalWidth: 300, physicalHeight: 190}'
run_displays scale reset eDP-1 || fail "reset exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 0,0 1.5 | HDMI-A-1 1280,0 1.25" ]] || fail "a 14-inch 1920x1200 laptop did not reset to 1.5: $(layout)"
end_case "reset is the scale a display gets when no rule names it"

# the founder's desk: the HDMI display above the laptop, both at scale 1
fresh '.[1] += {x: 0, y: 0, scale: 1} | .[0].y = 1080'
run_displays scale up HDMI-A-1 || fail "scale up exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 0,864 1 | HDMI-A-1 192,0 1.25" ]] || fail "the display above did not stay above, centred, with the laptop right under it: $(layout)"
run_displays scale down HDMI-A-1 || fail "scale down exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 0,1080 1 | HDMI-A-1 0,0 1" ]] || fail "back down did not put both back: $(layout)"
run_displays scale up eDP-1 || fail "scale up exited non-zero: $(cat "$tmp/out")"
[[ "$(layout)" == "eDP-1 192,1080 1.25 | HDMI-A-1 0,0 1" ]] || fail "the laptop below did not stay centred under the display: $(layout)"
end_case "a display above the laptop stays above it and centred through a step on either"

fresh
run_displays scale up DP-9 && fail "a monitor that is not there was taken"
grep -q 'unknown monitor DP-9' "$tmp/out" || fail "the refusal does not name the monitor: $(cat "$tmp/out")"
run_displays scale sideways && fail "a word that is no step and no scale was taken"
end_case "an unknown monitor is refused by name"

(( failed )) && exit 1
echo "ok   displays quick scale: up, down and reset step the display in use, save at once, and keep a stacked pair stacked"
