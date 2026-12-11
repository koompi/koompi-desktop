#!/usr/bin/env bash
# koompi-displays rotate, mirror and extend against a real Hyprland with two outputs, nested in a headless KWin: each switches the
# compositor, revert undoes it, keep writes a file Hyprland parses; a mirror ends only by a rule that says mirror = "", and the repo's
# display_scale.lua logs no error through any of it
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
export KOOMPI_DISPLAYS_CONFIRM_SECONDS=8
lua="$XDG_CONFIG_HOME/hypr/monitors.lua"
out="$(mktemp)"
trap 'rm -f "$out" "$out.verify" "$out.parse"; hyprctl output remove "${b:-none}" > /dev/null 2>&1' EXIT

tool() { bash "$SCRIPT" "$@" > "$out" 2>&1; }
mon() { hyprctl monitors all -j | jq -r --arg n "$1" ".[] | select(.name == \$n) | $2"; }
mirrors() { [[ "$(mon "$1" '.mirrorOf // "none"')" != none ]]; }
right_edge() { mon "$1" '.x + (.width * 120 / (.scale * 120 | round) | round)'; }
parses() {
    { echo 'hl.config({ ecosystem = { no_update_news = true, no_donation_nag = true } })'; cat "$lua"; } > "$out.verify"
    timeout 30 Hyprland --verify-config -c "$out.verify" > "$out.parse" 2>&1 || fail "Hyprland's parser rejects the kept file: $(cat "$out.parse")"
}

a="$(hyprctl monitors -j | jq -r '.[0].name')"
hyprctl output create headless > /dev/null
for _ in $(seq 1 30); do (( $(hyprctl monitors -j | jq length) >= 2 )) && break; sleep 0.2; done
b="$(hyprctl monitors -j | jq -r --arg a "$a" '.[] | select(.name != $a) | .name' | head -1)"
[[ -n $a && -n $b ]] || { fail "the nested Hyprland did not give two outputs: $(hyprctl monitors -j | jq -c 'map(.name)')"; exit 1; }
echo "note: $a $(mon "$a" '"\(.width)x\(.height) \(.availableModes | length) modes"'), $b $(mon "$b" '"\(.width)x\(.height) \(.availableModes | length) modes"'), Hyprland $(hyprctl version -j | jq -r .tag)"
tool place "$b" right "$a" || fail "place $b right of $a failed: $(cat "$out")"
sleep 1
edge="$(right_edge "$a")"
[[ "$(mon "$b" .x)" == "$edge" ]] || fail "the start layout is not $b right of $a"

tool rotate "$b" 90 || fail "rotate $b 90 failed: $(cat "$out")"
[[ "$(mon "$b" .transform)" == 1 && "$(mon "$b" .x)" == "$edge" ]] || fail "$b is not turned 90 degrees in its place: $(mon "$b" '"\(.transform) \(.x),\(.y)"')"
tool revert || fail "revert failed: $(cat "$out")"
[[ "$(mon "$b" .transform)" == 0 ]] || fail "revert left $b turned: $(mon "$b" .transform)"
end_case "a real Hyprland turns a display in place, and revert turns it back"

tool mirror "$b" "$a" || fail "mirror $b $a failed: $(cat "$out")"
mirrors "$b" || fail "$b does not mirror $a: $(mon "$b" .mirrorOf)"
(( $(hyprctl monitors -j | jq length) == 1 )) || fail "the plain monitor list still shows the mirror"
tool revert || fail "revert of the mirror failed: $(cat "$out")"
mirrors "$b" && fail "revert did not stop $b mirroring"
[[ "$(mon "$b" .x)" == "$edge" ]] || fail "after the revert $b is at x $(mon "$b" .x), not $edge"
end_case "a real Hyprland mirrors one display on another, and revert, a rule with mirror = \"\", puts it back in its place"

tool mirror all "$a" || fail "mirror all $a failed: $(cat "$out")"
tool keep || fail "keep of the mirror failed: $(cat "$out")"
grep -qF 'mirror = "' "$lua" || fail "the kept mirror is not in monitors.lua: $(cat "$lua")"
parses
mirrors "$b" || fail "$b stopped mirroring after keep"
tool extend || fail "extend failed: $(cat "$out")"
mirrors "$b" && fail "extend did not stop $b mirroring"
[[ "$(mon "$b" .x)" == "$(right_edge "$a")" && "$(mon "$b" .y)" == "$(mon "$a" .y)" ]] || fail "extend did not put $b right of $a: $(mon "$b" '"\(.x),\(.y)"')"
tool keep || fail "keep of extend failed: $(cat "$out")"
grep -qF 'mirror = "' "$lua" && fail "monitors.lua still names a mirror after extend was kept: $(cat "$lua")"
parses
end_case "mirror and extend are kept in a file Hyprland parses, and extend puts the mirror right of the rest"

if (( $(mon "$b" '[.availableModes[] | sub("@.*"; "")] | unique | length') >= 2 )); then
    now="$(mon "$b" '"\(.width)x\(.height)"')"
    size="$(mon "$b" '[.availableModes[] | sub("@.*"; "")] | unique | map(select(. != "'"$now"'")) | .[0]')"
    tool mode "$b" "$size" || fail "mode $b $size failed: $(cat "$out")"
    tool revert
else
    echo "note: $b lists fewer than two resolutions, so mode is left to the stub tests"
fi

log="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log"
errors="$(grep -iE 'display_scale|lua.*error|error.*lua' "$log" 2> /dev/null | head -5)"
[[ -z $errors ]] || fail "the compositor logged errors from the config: $errors"
end_case "display_scale.lua logs nothing through rotate, mirror and extend"

(( failed )) && exit 1
echo "ok   displays modes nested: rotate, mirror and extend in a real Hyprland, reverted and kept"
