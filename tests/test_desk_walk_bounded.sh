#!/usr/bin/env bash
# Walking desks has ends. With windows on desks 1, 2 and 5, stepping right from 1
# visits 2, 5 and one empty desk 6, then stays; stepping left comes back to 1 and
# stays. A five-step jump stops at the same end. Carrying a window right off the
# last desk does nothing when it is that desk's only window, so a lone window
# cannot be walked out into empty desks either. The swipe uses the open-desk walk
# (workspace_swipe_use_r off), which Hyprland bounds the same way.
#
# There are ten desks. Walking or carrying right from a busy desk 10 stays on 10, and
# anything that reaches past 10 anyway (a focus, a window move) is brought back to 10.
# The lock screen's parking range near the top of the ids is left alone.
#
# Live: the repo's own Hyprland config, nested in a headless KWin on a private bus.
# `hyprctl dispatch 'desk_walk(1)'` is exactly what the bar's wheel sends.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"
BAR="$REPO_ROOT/dots/.config/quickshell/koompi/modules/koompi/bar/Workspaces.qml"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

# source: nothing that walks desks one at a time still uses an unbounded relative id
grep -nE 'local prefix = \{[^}]*"(r|e)?[+-]|workspace = "(r|e)?[+-][0-9]' "$HYPR/keybinds.lua" \
    && fail "keybinds.lua walks desks with an unbounded relative workspace id"
grep -qE 'workspace = "r[+-]1"' "$BAR" && fail "the bar's wheel walks desks with r+1/r-1 again"
grep -q 'workspace_swipe_use_r = false' "$HYPR/general.lua" || fail "the swipe walks numeric neighbours (use_r) again"
grep -q 'to: 10' "$REPO_ROOT/dots/.config/quickshell/koompi/modules/settings/BarConfig.qml" \
    || fail "Settings offers more than ten workspaces in the bar again"
grep -q 'workspaceGroupSize' "$HYPR/variables.lua" "$HYPR/lib/init.lua" && fail "groups of ten past desk 10 are back"
echo "ok   source: keys, wheel and swipe all walk bounded, ten desks"

for tool in Hyprland hyprctl kwin_wayland kitty dbus-run-session jq; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static check only"; exit 0; }
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
cat > "$WORK/inner.sh" <<'SH'
set -uo pipefail
for title in walk-one walk-two walk-five; do
    hyprctl dispatch "hl.dsp.exec_cmd(\"kitty --title $title\")" > /dev/null 2>&1
done
for _ in $(seq 1 80); do
    [[ $(hyprctl clients -j | jq '[.[] | select(.title | startswith("walk-"))] | length') == 3 ]] && break
    sleep 0.5
done
move() {
    local addr
    addr=$(hyprctl clients -j | jq -r --arg t "$1" '.[] | select(.title == $t) | .address' | head -1)
    hyprctl dispatch "hl.dsp.window.move({ workspace = $2, follow = false, window = \"address:$addr\" })" > /dev/null
}
desk() { hyprctl activeworkspace -j | jq -r .id; }
step() { hyprctl dispatch "desk_walk($1)" > /dev/null; sleep 0.2; printf '%s ' "$(desk)"; }

echo "use_r $(hyprctl getoption gestures:workspace_swipe_use_r -j | jq .bool)"
hyprctl dispatch 'hl.dsp.focus({ workspace = 1 })' > /dev/null
move walk-one 1
move walk-two 2
move walk-five 5
sleep 0.3
echo "occupied $(hyprctl workspaces -j | jq -r '[.[] | select(.windows > 0) | .id] | sort | map(tostring) | join(",")')"
echo "right $(step 1)$(step 1)$(step 1)$(step 1)$(step 1)"
echo "left $(step -1)$(step -1)$(step -1)$(step -1)$(step -1)"
echo "jump $(step 5)$(step -5)"
hyprctl dispatch 'hl.dsp.focus({ workspace = 5 })' > /dev/null
echo "carry-lone $(step '1, true')$(hyprctl clients -j | jq -r '.[] | select(.title == "walk-five") | .workspace.id')"
on() { hyprctl clients -j | jq -r --arg t "$1" '.[] | select(.title == $t) | .workspace.id'; }
move walk-two 10
move walk-five 10
hyprctl dispatch 'hl.dsp.focus({ workspace = 10 })' > /dev/null
sleep 0.3
echo "cap-walk $(step 1)$(step '1, true')$(on walk-two) $(on walk-five)"
hyprctl dispatch 'hl.dsp.focus({ workspace = 14 })' > /dev/null
sleep 0.5
echo "guard-focus $(desk)"
move walk-one 12
sleep 0.5
echo "guard-move $(on walk-one)"
echo "past-ten $(hyprctl workspaces -j | jq '[.[] | .id | select(. > 10 and . <= 2147482647)] | length')"
hyprctl dispatch 'hl.dsp.focus({ workspace = 2147483640 })' > /dev/null
sleep 0.5
echo "lock-park $(desk)"
hyprctl dispatch 'hl.dsp.focus({ workspace = 1 })' > /dev/null
# only the kitties this session opened, by the pids it reports for them
hyprctl clients -j | jq -r '.[] | select(.title | startswith("walk-")) | .pid' | xargs -r kill 2> /dev/null
SH

out=$("$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$WORK/inner.sh")
rc=$?
[[ $rc == 77 ]] && { echo "skip: nested Hyprland unavailable, static check only"; exit 0; }
[[ $rc == 0 ]] || { printf '%s\n' "$out" >&2; fail "the nested session failed ($rc)"; }

line() { printf '%s\n' "$out" | awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); sub(/ +$/, ""); print }'; }
expect() {
    [[ "$(line "$1")" == "$2" ]] || { printf '%s\n' "$out" >&2; fail "$3: wanted '$2', got '$(line "$1")'"; }
    echo "ok   $3"
}
expect use_r "false" "the swipe walks the desks that exist (use_r off)"
expect occupied "1,2,5" "windows sit on desks 1, 2 and 5"
expect right "2 5 6 6 6" "right from 1 visits 2, 5, one empty desk 6, then stays"
expect left "5 2 1 1 1" "left from 6 comes back to 1 and stays"
expect jump "6 1" "a five-step jump stops at the same ends"
expect carry-lone "5 5" "carrying a desk's only window right off the last desk does nothing"
expect cap-walk "10 10 10 10" "walking or carrying right from a busy desk 10 stays on 10"
expect guard-focus "10" "focusing desk 14 lands on desk 10"
expect guard-move "10" "a window sent to desk 12 lands on desk 10"
expect past-ten "0" "no desk past 10 is left behind"
expect lock-park "2147483640" "the lock screen's parking desks are left alone"
