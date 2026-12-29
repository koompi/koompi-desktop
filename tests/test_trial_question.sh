#!/usr/bin/env bash
# The question of a login that tries another compositor (modules/koompi/trial/Trial.qml), which koompi-session acts on:
#   - it is there only with KOOMPI_TRIAL, says that it is on the screen, and counts the seconds in $KOOMPI_TRIAL.left
#   - keys don't answer it: somebody with a black screen presses Enter first
#   - "Keep it" is a yes and leaves "Go back" in the corner; that one asks before it closes everything
#   - a click that koompi-session didn't hear is said again for as long as it counts
#   - a shell that is started anew after the yes doesn't ask again
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in qs jq grim wtype python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done
[[ -f "$REPO_ROOT/dots/.config/quickshell/koompi/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
OUT="$(mktemp -d)"
trap '(( failed )) && echo "kept $OUT" >&2 || rm -rf -- "$OUT"' EXIT
[[ -z ${SHOTS:-} ]] || trap 'cp -- "$OUT"/*.png "$OUT"/*.log "$SHOTS"/; rm -rf -- "$OUT"' EXIT

TQ_REPO="$REPO_ROOT" TQ_OUT="$OUT" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" "$REPO_ROOT/tests/trial-question-session.sh" > "$OUT/session.log" 2>&1
rc=$?
(( rc == 77 )) && { echo "skip: no Hyprland or KWin"; exit 0; }
(( rc == 0 )) || { fail "the nested session ended with $rc: $(tail -5 "$OUT/session.log")"; exit 1; }

is() { # $1 reading, $2 what it should be, $3 what is wrong otherwise
    local got
    got=$(awk -v n="$1" '$1 == n { sub(/^[^ ]+ /, ""); print }' "$OUT/readings")
    [[ $got == "$2" ]] || fail "$3: '$got', not '$2'"
}
is without "bar " "a login without a trial has something of the question, or no shell"
is asked "asked question" "the shell does not ask"
cmp -s "$OUT/asking.png" "$OUT/asking-later.png" && fail "the seconds that are left don't change"
is keys "asked question" "a key pressed blind answers the question"
is keep "keep pill" "a click on Keep it is not taken"
is keep-again "keep pill" "a yes that was lost is not said again"
is leaving "keep question" "Go back in the corner does not ask first"
is stay "keep pill" "Stay does not stay"
is back "back question" "Go back is not taken"
is back-again "back question" "a Go back that was lost is not said again, or a yes was said instead"
is anew "none pill" "a shell that is started anew asks again"
grep -iE "Trial.qml.*(error|warn|undefined|null)" "$OUT/qs.log" && fail "Trial.qml complains"
(( failed )) || echo "ok   the question: only a click answers it, a yes leaves a way back, no trial no question"
exit $failed
