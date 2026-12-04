#!/usr/bin/env bash
# koompi-displays scale against a real Hyprland with two outputs, nested in a headless KWin: one display's scale changes and the
# other's does not, the two still touch, revert and the timeout put both back, keep writes; every scale the tool takes the compositor
# keeps as it is, and for every one it refuses the compositor picks the scale the tool named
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
export KOOMPI_DISPLAYS_CONFIRM_SECONDS=6
lua="$XDG_CONFIG_HOME/hypr/monitors.lua"
pending="$XDG_RUNTIME_DIR/koompi-displays/pending"
out="$(mktemp)"
trap 'rm -f "$out"; hyprctl output remove "${b:-none}" > /dev/null 2>&1' EXIT

tool() { bash "$SCRIPT" "$@" > "$out" 2>&1; }
mon() { hyprctl monitors -j | jq -r --arg n "$1" ".[] | select(.name == \$n) | $2"; }
n120() { mon "$1" '.scale * 120 | round'; }
right_edge() { mon "$1" '.x + (.width * 120 / (.scale * 120 | round) | round)'; }
overlap() {
    hyprctl monitors -j | jq -e 'map({x, y, w: (.width * 120 / (.scale * 120 | round) | round), h: (.height * 120 / (.scale * 120 | round) | round)})
        | .[0] as $a | .[1] as $b | $a.x < $b.x + $b.w and $b.x < $a.x + $a.w and $a.y < $b.y + $b.h and $b.y < $a.y + $a.h' > /dev/null
}
settle() { for _ in $(seq 1 20); do [[ -e "$pending" ]] || return 0; sleep 0.5; done; return 1; }

a="$(hyprctl monitors -j | jq -r '.[0].name')"
hyprctl output create headless > /dev/null
for _ in $(seq 1 30); do (( $(hyprctl monitors -j | jq length) >= 2 )) && break; sleep 0.2; done
b="$(hyprctl monitors -j | jq -r --arg a "$a" '.[] | select(.name != $a) | .name' | head -1)"
[[ -n $a && -n $b ]] || { fail "the nested Hyprland did not give two outputs: $(hyprctl monitors -j | jq -c 'map(.name)')"; exit 1; }
echo "note: $a $(mon "$a" '"\(.width)x\(.height) \"\(.description)\""'), $b $(mon "$b" '"\(.width)x\(.height) \"\(.description)\""'), Hyprland $(hyprctl version -j | jq -r .tag)"

tool place "$b" right "$a" || fail "place $b right of $a failed: $(cat "$out")"
sleep 1
[[ "$(mon "$a" .x),$(mon "$a" .y)" == 0,0 && "$(mon "$b" .x)" == "$(right_edge "$a")" ]] || fail "the start layout is not $b right of $a: $(hyprctl monitors -j | jq -c 'map({name, x, y, scale})')"

wide="$(mon "$a" .width)"
tool scale "$a" 1.25
(( $? == 0 )) || fail "scale $a 1.25 exited non-zero: $(cat "$out")"
(( $(n120 "$a") == 150 )) || fail "$a runs at $(mon "$a" .scale), not 1.25"
(( $(n120 "$b") == 120 )) || fail "$b's scale changed to $(mon "$b" .scale)"
(( $(mon "$b" .x) == wide * 4 / 5 )) && (( $(mon "$b" .y) == 0 )) || fail "$b is not at $a's new right edge $((wide * 4 / 5)),0: $(mon "$b" '"\(.x),\(.y)"')"
overlap && fail "the two displays overlap after the change"
tool revert || fail "revert failed: $(cat "$out")"
(( $(n120 "$a") == 120 && $(mon "$b" .x) == wide )) || fail "revert left $a at $(mon "$a" .scale) and $b at x $(mon "$b" .x)"
end_case "a real Hyprland scales one display, moves the other to its new edge without overlap, and revert puts both back"

tool scale "$a" 1.25 || fail "scale $a 1.25 exited non-zero: $(cat "$out")"
sleep 1
(( $(n120 "$a") == 150 )) || fail "the change did not hold while it waited"
settle || fail "the record is still waiting $((KOOMPI_DISPLAYS_CONFIRM_SECONDS + 10)) s after the change"
# the timer takes the record before it applies the old layout, so the layout lands a moment after the record goes
back=0
for _ in $(seq 1 20); do (( $(n120 "$a") == 120 && $(mon "$b" .x) == wide )) && { back=1; break; }; sleep 0.3; done
(( back )) || fail "no answer, and $a is at $(mon "$a" .scale), $b at x $(mon "$b" .x)"
end_case "with no answer the old scale and place come back by themselves"

before="$(cat "$lua" 2> /dev/null)"
tool scale "$a" 1.25 || fail "scale $a 1.25 exited non-zero: $(cat "$out")"
tool keep || fail "keep failed: $(cat "$out")"
[[ "$(cat "$lua")" != "$before" ]] || fail "keep did not rewrite monitors.lua"
grep -qF 'scale = 1.25,' "$lua" || fail "the kept scale is not in monitors.lua: $(cat "$lua")"
grep -qF "position = \"$((wide * 4 / 5))x0\"," "$lua" || fail "$b's new place is not in monitors.lua: $(cat "$lua")"
{ echo 'hl.config({ ecosystem = { no_update_news = true, no_donation_nag = true } })'; cat "$lua"; } > "$out.verify"
timeout 30 Hyprland --verify-config -c "$out.verify" > "$out.parse" 2>&1 || fail "Hyprland's parser rejects the kept file: $(cat "$out.parse")"
rm -f "$out.verify" "$out.parse"
end_case "keep writes the scale and the moved display into monitors.lua, and Hyprland parses it"

tool scale "$a" 1 && tool keep
for scale in 1.25 1.5 1.6 1.6667 1.75 2 1.17; do
    (( $(n120 "$a") == 120 )) || { fail "$a did not start at 1 before $scale"; break; }
    if tool scale "$a" "$scale"; then
        want="$(jq -n --arg s "$scale" '$s | tonumber * 120 | round')"
        (( $(n120 "$a") == want )) || fail "the tool took $scale for $(mon "$a" '"\(.width)x\(.height)"') but Hyprland runs $(mon "$a" .scale)"
        tool revert
    else
        named="$(sed -n 's/.*Hyprland would use \([0-9.]*\) instead.*/\1/p' "$out")"
        [[ -n $named ]] || { fail "the refusal of $scale names no scale: $(cat "$out")"; continue; }
        hyprctl eval "hl.monitor({output = \"$a\", mode = \"$(mon "$a" '"\(.width)x\(.height)"')\", position = \"0x0\", scale = $scale})" > /dev/null
        sleep 1
        got="$(mon "$a" '.scale * 100 | round / 100')"
        [[ "$got" == "$named" ]] || fail "the tool refused $scale saying Hyprland would use $named, and Hyprland uses $got"
        echo "note: $scale on $(mon "$a" '"\(.width)x\(.height)"'): refused, Hyprland runs it at $(mon "$a" .scale)"
        hyprctl eval "hl.monitor({output = \"$a\", mode = \"$(mon "$a" '"\(.width)x\(.height)"')\", position = \"0x0\", scale = 1})" > /dev/null
        sleep 1
    fi
done
log="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log"
grep -m1 'Invalid scale passed to monitor' "$log" 2> /dev/null | sed 's/^/note: the compositor log says: /'
end_case "every scale the tool takes runs as asked, and every one it refuses Hyprland moves to the scale the tool named"

(( failed )) && exit 1
echo "ok   displays scale nested: one display scaled in a real Hyprland, the other untouched and touching, revert, timeout and keep"
