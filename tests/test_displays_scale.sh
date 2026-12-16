#!/usr/bin/env bash
# koompi-displays scale: one display's scale changes, the displays beside it move to keep touching, and like a rate it is saved only when kept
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
    rm -rf "$lua" "$tmp/run/koompi-displays" "$tmp/state.json.ignore" "$tmp/state.json.broken"
}
monitors() { jq "$1" "$tmp/state.json" > "$tmp/state.new" && mv "$tmp/state.new" "$tmp/state.json"; }
# the founder's desk: the HDMI display above the laptop, both at scale 1
stacked() { monitors '.[1].x = 0 | .[1].y = 0 | .[1].scale = 1 | .[0].y = 1080'; }
run_displays() {
    env -i PATH="$stub" HOME="$tmp" XDG_CONFIG_HOME="$tmp/config" XDG_RUNTIME_DIR="$tmp/run" \
        HYPRCTL_STATE="$tmp/state.json" HYPRCTL_EVAL_LOG="$tmp/eval.log" \
        ${CONFIRM:+KOOMPI_DISPLAYS_CONFIRM_SECONDS=$CONFIRM} bash "$SCRIPT" "$@" > "$tmp/out" 2>&1
}
eval_lines() { wc -l < "$tmp/eval.log"; }
eval_n() { sed -n "${1}p" "$tmp/eval.log"; }
lua_text() { cat "$lua" 2> /dev/null; }
layout() { jq -r 'map("\(.name) \(.x),\(.y) \(.scale)") | join(" | ")' "$tmp/state.json"; }
wait_until() {
    local tries=$1
    shift
    for ((i = 0; i < tries * 5; i++)); do "$@" && return 0; sleep 0.2; done
    return 1
}
two_evals() { (( $(eval_lines) >= 2 )); }
rule() {
    printf 'hl.monitor({\n    output = "%s",\n    mode = "%s",\n    position = "%s",\n    scale = %s,\n    transform = 0\n})' "$1" "$2" "$3" "$4"
}
call() { printf 'hl.monitor({output = "%s", mode = "%s", position = "%s", scale = %s, transform = %s})' "$1" "$2" "$3" "$4" "${5:-0}"; }

edp_125="$(call 'desc:BOE 0x0CE0' 1920x1200@60 0x0 1.25)"
hdmi_left="$(call 'desc:WAM HDMI 18250023' 1920x1080@60 1536x0 1.25)"
edp_back="$(call 'desc:BOE 0x0CE0' 1920x1200@60 0x0 1)"
hdmi_back="$(call 'desc:WAM HDMI 18250023' 1920x1080@60 1920x0 1.25)"

fresh
run_displays scale eDP-1 1.25
status=$?
(( status == 0 )) || fail "scale eDP-1 1.25 exited $status: $(cat "$tmp/out")"
jq -e '.kind == "scale" and .monitor == "eDP-1" and .scale == 1.25 and .previous == 1 and .seconds >= 14 and .seconds <= 15' "$tmp/out" > /dev/null \
    || fail "scale did not print the monitor, the new scale, the scale it goes back to and 15 seconds to answer: $(cat "$tmp/out")"
[[ "$(cat "$tmp/eval.log")" == "$edp_125; $hdmi_left" ]] \
    || fail "scale did not send one eval that scales eDP-1 by its own rule and moves the HDMI display to its new edge: $(cat "$tmp/eval.log")"
[[ "$(layout)" == "eDP-1 0,0 1.25 | HDMI-A-1 1536,0 1.25" ]] || fail "after the switch the layout is $(layout)"
[[ ! -e "$lua" ]] || fail "scale saved a layout before it was kept: $(lua_text)"
run_displays keep
status=$?
(( status == 0 )) || fail "keep exited $status: $(cat "$tmp/out")"
want="$(rule 'desc:BOE 0x0CE0' 1920x1200@60 0x0 1.25)
$(rule 'desc:WAM HDMI 18250023' 1920x1080@60 1536x0 1.25)"
[[ "$(lua_text | tail -n +3)" == "$want" ]] || fail "keep did not save the new scale under the laptop's own rule and the HDMI display at its new edge: $(lua_text)"
[[ ! -e "$pending" ]] || fail "keep left the record behind"
(( $(eval_lines) == 1 )) || fail "keep sent another change: $(cat "$tmp/eval.log")"
end_case "scale changes one display, the one to its right moves to the new edge, keep saves both"

fresh
stacked
run_displays scale HDMI-A-1 1.25
[[ "$(layout)" == "eDP-1 0,864 1 | HDMI-A-1 192,0 1.25" ]] || fail "the laptop below the scaled HDMI display did not move up to its new bottom edge, the display centred over it: $(layout)"
run_displays revert
status=$?
(( status == 0 )) || fail "revert exited $status: $(cat "$tmp/out")"
[[ "$(eval_n 2)" == "$(call 'desc:BOE 0x0CE0' 1920x1200@60 0x1080 1); $(call 'desc:WAM HDMI 18250023' 1920x1080@60 0x0 1)" ]] \
    || fail "revert did not put both displays back in one eval: $(eval_n 2)"
[[ "$(layout)" == "eDP-1 0,1080 1 | HDMI-A-1 0,0 1" ]] || fail "revert left the layout at $(layout)"
[[ ! -e "$lua" && ! -e "$pending" ]] || fail "revert saved something or left the record behind"
run_displays scale eDP-1 1.5
(( $(eval_lines) == 3 )) && [[ "$(eval_n 3)" == "$(call 'desc:BOE 0x0CE0' 1920x1200@60 320x1080 1.5)" ]] \
    || fail "scaling the laptop under the HDMI display did not centre it there, or moved something else: $(eval_n 3)"
run_displays revert
end_case "a display below moves up with the one above it and the pair stays centred; revert puts the scale and both places back"

fresh
printf -- '-- kept\n' > "$lua"
CONFIRM=6 run_displays scale eDP-1 1.25
status=$?
(( status == 0 )) || fail "scale with a 6 s window exited $status: $(cat "$tmp/out")"
(( $(eval_lines) == 1 )) || fail "the revert had already happened when scale returned: $(cat "$tmp/eval.log")"
wait_until 16 two_evals || fail "no answer for 6 s and the scale was not put back: $(cat "$tmp/eval.log")"
[[ "$(eval_n 2)" == "$edp_back; $hdmi_back" ]] || fail "the timeout sent '$(eval_n 2)'"
[[ "$(layout)" == "eDP-1 0,0 1 | HDMI-A-1 1920,0 1.25" ]] || fail "after the timeout the layout is $(layout)"
[[ "$(lua_text)" == '-- kept' && ! -e "$pending" ]] || fail "the timeout changed monitors.lua or left the record: $(lua_text)"
run_displays keep
(( $? != 0 )) || fail "keep exited 0 after the time ran out"
end_case "no answer: the old scale and places come back by themselves and monitors.lua is unchanged"

fresh
printf -- '-- kept\n' > "$lua"
run_displays scale HDMI-A-1 1.75
(( $? != 0 )) || fail "scale 1.75 on 1920x1080 exited 0"
grep -q '1920x1080 does not divide by it into whole pixels (Hyprland would use 1.67 instead)' "$tmp/out" \
    || fail "the refusal does not say why or what Hyprland would do instead: $(cat "$tmp/out")"
run_displays scale HDMI-A-1 1.254
(( $? != 0 )) || fail "scale 1.254 exited 0"
grep -q 'steps of 1/120 (Hyprland would use 1.25 instead)' "$tmp/out" || fail "1.254 was not refused as off the 1/120 steps: $(cat "$tmp/out")"
run_displays scale HDMI-A-1 0.2
grep -q 'below 0.25' "$tmp/out" || fail "0.2 was not refused as below 0.25: $(cat "$tmp/out")"
run_displays scale DP-9 1
grep -q 'unknown monitor DP-9' "$tmp/out" || fail "an unknown monitor was not named: $(cat "$tmp/out")"
run_displays scale HDMI-A-1 big
(( $? != 0 )) || fail "a word was taken as a scale"
run_displays scale HDMI-A-1
(( $? != 0 )) || fail "scale without a value exited 0"
monitors '.[1].mirrorOf = "0"'
run_displays scale HDMI-A-1 1
grep -q 'mirrors another display' "$tmp/out" || fail "a mirror's scale was not refused: $(cat "$tmp/out")"
(( $(eval_lines) == 0 )) || fail "a refused scale still reached hyprctl eval: $(cat "$tmp/eval.log")"
[[ ! -e "$pending" && "$(lua_text)" == '-- kept' ]] || fail "a refused scale left a record or rewrote monitors.lua"
end_case "a scale that leaves part pixels, one off the 1/120 steps, one below 0.25, a word, a mirror and an unknown monitor are refused"

fresh
run_displays scale HDMI-A-1 1.5
run_displays rate HDMI-A-1 74.97
grep -q 'a scale change is waiting for an answer' "$tmp/out" || fail "a rate while a scale waits was not refused: $(cat "$tmp/out")"
run_displays place HDMI-A-1 left
(( $? != 0 )) || fail "place exited 0 while a scale waited"
run_displays scale eDP-1 1.25
(( $? != 0 )) || fail "a second scale exited 0 while one waited"
(( $(eval_lines) == 1 )) || fail "a refused command still reached hyprctl: $(cat "$tmp/eval.log")"
run_displays revert
run_displays rate HDMI-A-1 74.97
run_displays scale HDMI-A-1 1.5
grep -q 'a refresh-rate change is waiting for an answer' "$tmp/out" || fail "a scale while a rate waits was not refused: $(cat "$tmp/out")"
run_displays revert
end_case "one change waits at a time, across rate and scale"

fresh
touch "$tmp/state.json.ignore"
run_displays scale eDP-1 1.25
(( $? != 0 )) || fail "scale exited 0 although the compositor never switched"
grep -q 'did not switch to scale 1.25' "$tmp/out" || fail "the failure does not say the switch did not happen: $(cat "$tmp/out")"
[[ ! -e "$pending" && ! -e "$lua" ]] || fail "a switch that did not take left a record or a layout"
(( $(eval_lines) == 2 )) || fail "a switch that did not take was not undone: $(cat "$tmp/eval.log")"
end_case "a switch the compositor did not make fails loudly and leaves nothing waiting"

fresh
printf -- '-- kept\n' > "$lua"
run_displays scale eDP-1 1.25
monitors '.[0].scale = 1 | .[1].x = 1920'
run_displays keep
(( $? != 0 )) || fail "keep exited 0 although the display was no longer at the scale it was asked to keep"
grep -q 'no longer at the new scale' "$tmp/out" || fail "keep did not say the display had left the new scale: $(cat "$tmp/out")"
[[ "$(lua_text)" == '-- kept' && ! -e "$pending" ]] || fail "keep saved a scale the display was not running, or left the record"
end_case "keep after a config reload dropped the new scale saves nothing"

fresh
monitors '.[1].transform = 1 | .[1].x = 1920'
run_displays scale eDP-1 1.25
[[ "$(eval_n 1)" == "$edp_125; $(call 'desc:WAM HDMI 18250023' 1920x1080@60 1536x0 1.25 1)" ]] \
    || fail "a turned display beside the scaled one was moved without its turn: $(eval_n 1)"
run_displays revert
monitors '.[1].x = 0 | .[1].y = 0 | .[1].scale = 1 | .[0].y = 1920'
run_displays scale HDMI-A-1 1.25
[[ "$(layout)" == "eDP-1 0,1536 1 | HDMI-A-1 0,0 1.25" ]] || fail "the laptop under a turned display did not move up by the turned height: $(layout)"
run_displays revert
end_case "a turned display keeps its turn and is measured turned"

fresh
monitors '.[1].scale = 1'
run_displays scale HDMI-A-1 1.6667
status=$?
(( status == 0 )) || fail "scale 1.6667 exited $status: $(cat "$tmp/out")"
grep -qF 'scale = 1.6666666666666667, transform = 0' "$tmp/eval.log" || fail "1.6667 was not sent as the 1/120 step 200/120: $(cat "$tmp/eval.log")"
run_displays keep
grep -qF 'scale = 1.6666666666666667,' "$lua" || fail "keep did not save 200/120: $(lua_text)"
if command -v Hyprland > /dev/null 2>&1; then
    mkdir -p "$tmp/hv/run"
    chmod 700 "$tmp/hv/run"
    { echo 'hl.config({ ecosystem = { no_update_news = true, no_donation_nag = true } })'; cat "$lua"; } > "$tmp/verify.lua"
    env -i PATH="$PATH" HOME="$tmp/hv" XDG_RUNTIME_DIR="$tmp/hv/run" timeout 30 Hyprland --verify-config -c "$tmp/verify.lua" > "$tmp/verify.out" 2>&1 \
        || fail "Hyprland's parser rejects the saved scale: $(cat "$tmp/verify.out")"
fi
end_case "a scale between steps is sent and saved as its 1/120 step"

# hyprctl reports 160/120 as 1.3333334, a hair over 4/3, so a floored width comes out a pixel short
fresh
monitors '.[0].scale = 1.3333334'
run_displays place HDMI-A-1 right eDP-1
grep -qF 'position = "1440x0"' "$tmp/eval.log" || fail "placing beside a display at 4/3 did not start at its 1440 px edge: $(cat "$tmp/eval.log")"
fresh
monitors '.[0].transform = 1'
run_displays place HDMI-A-1 right eDP-1
grep -qF 'position = "1200x0"' "$tmp/eval.log" || fail "placing beside a turned display did not start at its 1200 px edge: $(cat "$tmp/eval.log")"
end_case "place measures its anchor as the scale and turn the compositor shows it"

(( failed )) && exit 1
echo "ok   displays scale: one display scaled, its neighbours kept touching, kept, reverted, expired and refused as above"
