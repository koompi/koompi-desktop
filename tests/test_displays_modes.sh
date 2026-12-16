#!/usr/bin/env bash
# koompi-displays mode, rotate, mirror and extend: each switches at once, waits for Keep like a scale, goes back on Revert or silence,
# and a kept one is saved under the display's own desc: rule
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
for cmd in bash jq mktemp mv rm sleep cat mkdir setsid; do
    path="$(command -v "$cmd")" || { echo "FAIL: test host has no $cmd" >&2; exit 1; }
    ln -s "$path" "$stub/$cmd"
done
cp "$REPO_ROOT/tests/displays-hyprctl" "$stub/hyprctl"
chmod +x "$stub/hyprctl"

lua="$tmp/config/hypr/monitors.lua"
pending="$tmp/run/koompi-displays/pending"
fresh() {
    cp "$REPO_ROOT/tests/displays-monitors.json" "$tmp/state.json"
    : > "$tmp/eval.log"
    rm -rf "$lua" "$tmp/run/koompi-displays" "$tmp/state.json.ignore"
}
monitors() { jq "$1" "$tmp/state.json" > "$tmp/state.new" && mv "$tmp/state.new" "$tmp/state.json"; }
run_displays() {
    env -i PATH="$stub" HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_RUNTIME_DIR="$tmp/run" \
        HYPRCTL_STATE="$tmp/state.json" HYPRCTL_EVAL_LOG="$tmp/eval.log" \
        ${CONFIRM:+KOOMPI_DISPLAYS_CONFIRM_SECONDS=$CONFIRM} bash "$SCRIPT" "$@" > "$tmp/out" 2>&1
}
eval_lines() { wc -l < "$tmp/eval.log"; }
eval_n() { sed -n "${1}p" "$tmp/eval.log"; }
lua_text() { cat "$lua" 2> /dev/null; }
hdmi() { jq -r ".[1] | $1" "$tmp/state.json"; }
layout() { jq -r 'map("\(.name) \(.x),\(.y) \(.width)x\(.height)@\(.refreshRate) \(.scale) t\(.transform) m\(.mirrorOf)") | join(" | ")' "$tmp/state.json"; }
two_evals() { (( $(eval_lines) >= 2 )); }
wait_until() {
    local tries=$1
    shift
    for ((i = 0; i < tries * 5; i++)); do "$@" && return 0; sleep 0.2; done
    return 1
}
call() { printf 'hl.monitor({output = "%s", mode = "%s", position = "%s", scale = %s, transform = %s%s})' "$1" "$2" "$3" "$4" "$5" "${6+, mirror = \"$6\"}"; }
rule() {
    printf 'hl.monitor({\n    output = "%s",\n    mode = "%s",\n    position = "%s",\n    scale = %s,\n    transform = %s%s\n})' "$1" "$2" "$3" "$4" "$5" "${6:+,$'\n'    mirror = \"$6\"}"
}
edp='desc:BOE 0x0CE0'
wam='desc:WAM HDMI 18250023'
edp_rule="$(rule "$edp" 1920x1200@60 0x0 1 0)"

fresh
printf -- '-- kept\n' > "$lua"
CONFIRM=6 run_displays mode HDMI-A-1 1280x720
status=$?
(( status == 0 )) || fail "mode HDMI-A-1 1280x720 exited $status: $(cat "$tmp/out")"
jq -e '.kind == "mode" and .monitor == "HDMI-A-1" and .mode == "1280x720" and .previous == "1920x1080" and .seconds >= 5 and .seconds <= 6' "$tmp/out" > /dev/null \
    || fail "mode did not print the display, the new resolution, the one it goes back to and the seconds left: $(cat "$tmp/out")"
[[ "$(eval_n 1)" == "$(call "$wam" 1280x720@60 1920x0 1.25 0)" ]] || fail "mode did not switch the display by its own rule at the rate it had: $(eval_n 1)"
[[ "$(layout)" == *"HDMI-A-1 1920,0 1280x720@60.00 1.25 t0 mnone"* ]] || fail "after the switch: $(layout)"
[[ "$(lua_text)" == '-- kept' ]] || fail "mode saved before it was kept: $(lua_text)"
wait_until 16 two_evals || fail "no answer for 6 s and the resolution was not put back: $(cat "$tmp/eval.log")"
[[ "$(eval_n 2)" == "$(call "$wam" 1920x1080@60 1920x0 1.25 0)" ]] || fail "the timeout sent '$(eval_n 2)'"
[[ "$(hdmi '"\(.width)x\(.height)"')" == 1920x1080 && "$(lua_text)" == '-- kept' && ! -e "$pending" ]] \
    || fail "after the timeout the display is $(layout), monitors.lua is $(lua_text)"
end_case "mode switches the resolution at once, and with no answer it goes back by itself and saves nothing"

fresh
monitors '.[1].refreshRate = 74.97'
run_displays mode HDMI-A-1 1280x1024
[[ "$(eval_n 1)" == "$(call "$wam" 1280x1024@75.03 1920x0 1.3333333333333333 0)" ]] \
    || fail "74.97 Hz is not listed at 1280x1024, so the highest, 75.03, should follow, with 4/3 since 1024 does not divide by 1.25: $(eval_n 1)"
run_displays revert
[[ "$(hdmi '"\(.width)x\(.height)@\(.refreshRate)"')" == 1920x1080@74.97 ]] || fail "revert did not put the resolution and its rate back: $(layout)"
run_displays mode HDMI-A-1 1366x768
grep -qF 'mode = "1366x768@60", position = "1920x0", scale = 1, transform = 0' "$tmp/eval.log" \
    || fail "1366x768 divides by no scale near 1.25 but 1, so 1 should come with it: $(tail -1 "$tmp/eval.log")"
run_displays revert
end_case "the rate follows a resolution: the one it had when offered, else the highest; a scale that leaves part pixels moves to one that does not"

fresh
run_displays mode HDMI-A-1 1280x720
run_displays keep
status=$?
(( status == 0 )) || fail "keep exited $status: $(cat "$tmp/out")"
[[ "$(lua_text | tail -n +3)" == "$edp_rule"$'\n'"$(rule "$wam" 1280x720@60 1920x0 1.25 0)" ]] || fail "keep did not save the resolution under the display's desc: rule: $(lua_text)"
end_case "keep saves a resolution under the desc: rule"

fresh
monitors '.[1].x = 0 | .[1].y = 0 | .[1].scale = 1 | .[0].y = 1080'
run_displays rotate HDMI-A-1 90
status=$?
(( status == 0 )) || fail "rotate exited $status: $(cat "$tmp/out")"
jq -e '.kind == "rotate" and .rotation == 90 and .previous == 0' "$tmp/out" > /dev/null || fail "rotate did not print the new and old rotation: $(cat "$tmp/out")"
[[ "$(cat "$tmp/eval.log")" == "$(call "$edp" 1920x1200@60 0x1920 1 0); $(call "$wam" 1920x1080@60 420x0 1 1)" ]] \
    || fail "the laptop below the turned display did not move down to its new, taller bottom edge, the display centred over it, in the same eval: $(cat "$tmp/eval.log")"
run_displays keep
[[ "$(lua_text | tail -n +3)" == "$(rule "$edp" 1920x1200@60 0x1920 1 0)"$'\n'"$(rule "$wam" 1920x1080@60 420x0 1 1)" ]] \
    || fail "keep did not save the turn under the desc: rule: $(lua_text)"
run_displays rotate HDMI-A-1 0
run_displays revert
[[ "$(hdmi .transform)" == 1 && "$(jq -r '.[0].y' "$tmp/state.json")" == 1920 ]] || fail "revert did not put the turn and the laptop back: $(layout)"
end_case "rotate turns a display, moves the one below it, keep saves transform, revert turns it back"

fresh
run_displays mirror all eDP-1
status=$?
(( status == 0 )) || fail "mirror all eDP-1 exited $status: $(cat "$tmp/out")"
jq -e '.kind == "mirror" and .monitor == "eDP-1" and .monitors == ["HDMI-A-1"]' "$tmp/out" > /dev/null || fail "mirror did not print the source and the mirrors: $(cat "$tmp/out")"
[[ "$(eval_n 1)" == "$(call "$wam" 1920x1080@60 1920x0 1.25 0 "$edp")" ]] || fail "mirror did not name the source by its desc: rule: $(eval_n 1)"
[[ "$(hdmi .mirrorOf)" == 0 ]] || fail "the HDMI display is not a mirror of the laptop: $(layout)"
run_displays revert
[[ "$(hdmi .mirrorOf)" == none && "$(eval_n 2)" == "$(call "$wam" 1920x1080@60 1920x0 1.25 0 '')" ]] || fail "revert did not end the mirror with mirror = \"\": $(eval_n 2)"
run_displays mirror HDMI-A-1 eDP-1
run_displays keep
[[ "$(lua_text | tail -n +3)" == "$edp_rule"$'\n'"$(rule "$wam" 1920x1080@60 1920x0 1.25 0 "$edp")" ]] || fail "keep did not save the mirror with its source: $(lua_text)"
end_case "mirror shows the source on the others, revert stops it, keep saves mirror under the desc: rule"

fresh
monitors '.[1].mirrorOf = "0" | .[1].x = 0'
printf -- '-- kept\n\n%s\n%s\n' "$edp_rule" "$(rule "$wam" 1920x1080@60 0x0 1.25 0 "$edp")" > "$lua"
run_displays extend
status=$?
(( status == 0 )) || fail "extend exited $status: $(cat "$tmp/out")"
[[ "$(eval_n 1)" == "$(call "$wam" 1920x1080@60 1920x0 1.25 0 '')" ]] || fail "extend did not put the mirror right of the laptop and end it with mirror = \"\": $(eval_n 1)"
[[ "$(hdmi .mirrorOf)" == none ]] || fail "after extend the HDMI display still mirrors: $(layout)"
run_displays keep
[[ "$(lua_text | tail -n +3)" == "$edp_rule"$'\n'"$(rule "$wam" 1920x1080@60 1920x0 1.25 0)" ]] || fail "keep did not save the display without its mirror line: $(lua_text)"
run_displays extend
grep -q 'no display is mirroring another' "$tmp/out" || fail "extend with no mirror was not refused: $(cat "$tmp/out")"
monitors '.[1].mirrorOf = "0"'
: > "$tmp/eval.log"
run_displays scale eDP-1 1.25
[[ "$(cat "$tmp/eval.log")" == "$(call "$edp" 1920x1200@60 0x0 1.25 0)" && "$(hdmi .mirrorOf)" == 0 ]] \
    || fail "scaling the source touched its mirror: $(cat "$tmp/eval.log"), $(layout)"
run_displays revert
end_case "extend clears a mirror and places it right of the rest; keep drops the mirror line; a change to the source leaves the mirror be"

fresh
run_displays mode HDMI-A-1 1280x720
run_displays rotate HDMI-A-1 90
grep -q 'a resolution change is waiting for an answer' "$tmp/out" || fail "a rotation while a resolution waits was not refused: $(cat "$tmp/out")"
run_displays mirror all eDP-1
(( $? != 0 )) || fail "mirror exited 0 while a resolution waited"
run_displays revert
run_displays mirror all eDP-1
run_displays extend
grep -q 'a mirror change is waiting for an answer' "$tmp/out" || fail "extend while a mirror waits was not refused: $(cat "$tmp/out")"
run_displays scale eDP-1 1.25
(( $? != 0 )) || fail "scale exited 0 while a mirror waited"
run_displays revert
run_displays rotate HDMI-A-1 180
run_displays mode HDMI-A-1 1280x720
grep -q 'a rotation change is waiting for an answer' "$tmp/out" || fail "a resolution while a rotation waits was not refused: $(cat "$tmp/out")"
run_displays revert
(( $(eval_lines) == 6 )) || fail "a refused change still reached hyprctl: $(cat "$tmp/eval.log")"
end_case "one change waits at a time, across resolution, rotation, mirror and the rest"

fresh
printf -- '-- kept\n' > "$lua"
run_displays mode HDMI-A-1 1234x567
grep -q 'does not list 1234x567' "$tmp/out" || fail "a resolution the display does not list was not refused: $(cat "$tmp/out")"
run_displays mode HDMI-A-1 1920x1080
grep -q 'already uses 1920x1080' "$tmp/out" || fail "the resolution it has was not refused: $(cat "$tmp/out")"
run_displays mode HDMI-A-1 big
grep -q 'is not a resolution' "$tmp/out" || fail "a word was taken as a resolution: $(cat "$tmp/out")"
run_displays rotate HDMI-A-1 45
grep -q 'is not a rotation' "$tmp/out" || fail "45 was taken as a rotation: $(cat "$tmp/out")"
run_displays mirror eDP-1 eDP-1
grep -q 'no other display' "$tmp/out" || fail "a display mirroring itself was not refused: $(cat "$tmp/out")"
run_displays mirror all DP-9
grep -q 'unknown monitor DP-9' "$tmp/out" || fail "an unknown source was not named: $(cat "$tmp/out")"
monitors '.[1].mirrorOf = "0"'
run_displays rotate HDMI-A-1 90
grep -q 'mirrors another display' "$tmp/out" || fail "a mirror's rotation was not refused: $(cat "$tmp/out")"
run_displays mirror all eDP-1
grep -q 'already mirror eDP-1' "$tmp/out" || fail "a mirror asked to mirror its own source again was not refused: $(cat "$tmp/out")"
(( $(eval_lines) == 0 )) || fail "a refused change still reached hyprctl: $(cat "$tmp/eval.log")"
[[ ! -e "$pending" && "$(lua_text)" == '-- kept' ]] || fail "a refused change left a record or rewrote monitors.lua"
end_case "an unlisted resolution, the same one, a word, 45 degrees, a self-mirror, an unknown source and a mirror's rotation are refused"

fresh
touch "$tmp/state.json.ignore"
run_displays mirror all eDP-1
(( $? != 0 )) || fail "mirror exited 0 although the compositor never mirrored"
grep -q 'HDMI-A-1 did not start mirroring eDP-1' "$tmp/out" || fail "the failure does not say the mirror did not start: $(cat "$tmp/out")"
[[ ! -e "$pending" && ! -e "$lua" ]] || fail "a mirror that did not take left a record or a layout"
rm -f "$tmp/state.json.ignore"
run_displays mode HDMI-A-1 1280x720
monitors '.[1].width = 1920 | .[1].height = 1080'
run_displays keep
grep -q 'no longer at the new resolution, nothing was saved' "$tmp/out" || fail "keep after the resolution was dropped did not say so: $(cat "$tmp/out")"
[[ ! -e "$lua" ]] || fail "keep saved a resolution the display was not running"
end_case "a mirror the compositor did not make fails loudly; keep after the resolution was dropped saves nothing"

(( failed )) && exit 1
echo "ok   displays modes: resolution, rotation, mirror and extend switch, wait for keep, revert, expire, save under desc: and refuse as above"
