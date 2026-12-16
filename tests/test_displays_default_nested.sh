#!/usr/bin/env bash
# The defaults for a second display, in a real Hyprland nested in a headless KWin: a display that reports no size comes up at 1
# where "auto" alone gives it 2, above the laptop's screen with that screen right under it; a quick step of scale keeps the pair
# stacked and centred and is saved at once; and a saved pair with a gap is closed up when the config loads
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SCRIPT="$REPO_ROOT/dots/.local/bin/koompi-displays"

if [[ ${1:-} != --inner ]]; then
    "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

failed=0
case_failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=1; case_failed=1; }
end_case() { (( case_failed )) || printf 'PASS %s\n' "$1"; case_failed=0; }
lua="$XDG_CONFIG_HOME/hypr/monitors.lua"
out="$(mktemp)"
bin="$(mktemp -d)"
trap 'rm -rf "$out" "$bin"; hyprctl output remove HDMI-A-9 > /dev/null 2>&1; hyprctl output remove eDP-9 > /dev/null 2>&1' EXIT
printf '#!/usr/bin/env bash\nexit 0\n' > "$bin/koompi-osd"
chmod +x "$bin/koompi-osd"
export PATH="$bin:$PATH"

tool() { bash "$SCRIPT" "$@" > "$out" 2>&1; }
count() { hyprctl monitors -j | jq length; }
spot() { hyprctl monitors -j | jq -r --arg n "$1" '.[] | select(.name == $n) | "\(.x),\(.y) \(.scale * 100 | round / 100)"'; }
both() { printf '%s | %s' "$(spot HDMI-A-9)" "$(spot eDP-9)"; }
settled() { for _ in $(seq 1 30); do [[ "$(both)" == "$1" ]] && return 0; sleep 0.2; done; return 1; }
all() { hyprctl monitors all -j | jq -c 'map({name, x, y, scale, disabled})'; }

host="$(hyprctl monitors -j | jq -r '.[0].name')"
echo "note: Hyprland $(hyprctl version -j | jq -r .tag), the session's own output $host"
# the harness's catch-all pins scale 1; the repo's own is "auto", the one a desktop runs
hyprctl eval 'hl.monitor({output = "", mode = "preferred", position = "auto", scale = "auto"})' > /dev/null
hyprctl output create headless eDP-9 > /dev/null
for _ in $(seq 1 30); do (( $(count) >= 2 )) && break; sleep 0.2; done
hyprctl eval "hl.monitor({output = \"$host\", disabled = true})" > /dev/null
for _ in $(seq 1 30); do [[ "$(hyprctl monitors -j | jq -r 'map(.name) | join(" ")')" == eDP-9 ]] && break; sleep 0.2; done
[[ "$(hyprctl monitors -j | jq -r 'map(.name) | join(" ")')" == eDP-9 ]] || { fail "could not leave eDP-9 as the only display: $(all)"; exit 1; }

hyprctl output create headless HDMI-A-9 > /dev/null
for _ in $(seq 1 30); do (( $(count) >= 2 )) && break; sleep 0.2; done
size="$(hyprctl monitors -j | jq -r '.[] | select(.name == "HDMI-A-9") | "\(.width)x\(.height) \(.physicalWidth)x\(.physicalHeight)mm"')"
[[ $size == "1920x1080 0x0mm" ]] || fail "the headless display is not a 1080p one that reports no size: $size"
settled "0,0 1 | 0,1080 1" || fail "a display plugged in beside the laptop's is not at 1, above it, the laptop's right under: $(all)"
end_case "a 1080p display with no size comes up at 1, above the laptop's screen"

tool scale up HDMI-A-9 || fail "scale up exited non-zero: $(cat "$out")"
settled "192,0 1.25 | 0,864 1" || fail "one step up did not leave the display centred above and the laptop right under it: $(all)"
[[ ! -e "$XDG_RUNTIME_DIR/koompi-displays/pending" ]] || fail "the step is still waiting for an answer"
grep -qF 'scale = 1.25,' "$lua" 2> /dev/null && grep -qF 'position = "192x0",' "$lua" && grep -qF 'position = "0x864",' "$lua" \
    || fail "the step and both places are not in monitors.lua: $(cat "$lua" 2>&1)"
tool scale up eDP-9 || fail "scale up on the laptop exited non-zero: $(cat "$out")"
settled "0,0 1.25 | 0,864 1.25" || fail "a step on the laptop did not keep it centred under the display: $(all)"
tool scale reset eDP-9 && tool scale reset HDMI-A-9 || fail "reset exited non-zero: $(cat "$out")"
settled "0,0 1 | 0,1080 1" || fail "reset did not bring both back to 1, stacked: $(all)"
end_case "a quick step keeps the pair stacked and centred, saves it, and reset comes back"

# the laptop's place as it was saved beside a taller display; the session's own output stays off across the reload
sed -i 's/position = "0x1080"/position = "0x1500"/' "$lua"
grep -qF 'position = "0x1500"' "$lua" || fail "the saved file has no laptop rule at 0x1080 to move: $(cat "$lua")"
printf 'hl.monitor({ output = "%s", disabled = true })\n' "$host" >> "$lua"
hyprctl reload > /dev/null
settled "0,0 1 | 0,1080 1" || fail "a saved pair with a gap was not closed up when the config loaded: $(all)"
errors="$(hyprctl configerrors 2> /dev/null | tr -d '[:space:]')"
[[ -z $errors ]] || fail "the config loaded with errors: $(hyprctl configerrors)"
end_case "a saved pair that does not touch is put above and below when the config loads"

(( failed )) && exit 1
echo "ok   displays default nested: no size means 1, the second display goes on top, a quick step keeps it there, a gap is closed"
