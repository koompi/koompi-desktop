#!/usr/bin/env bash
# The dock (modules/koompi/dock), driven in the repo's Hyprland nested in a headless KWin (tests/with-nested-hyprland.sh;
# the session: tests/dock-session.sh), with koompi-shelld for the window list and a real pointer and real keys.
# On an empty desk its tab shows whole; a click on it opens the row, seeded on that first open from the launch ranking
# (Probe C, A, B); Escape puts it back. The pointer on the tab lifts it, and gone it lets it down, though the dock has
# been open. A window over the tab leaves it whole, as on an empty desk. Open, a running app carries its mark, the
# focused one's. Opening the island closes it. From another desk, Super+B, Left twice and Enter go to the kept app's window, on its own desk.
# A kept app dragged to the front takes its place, and that order is still there after the shell starts again.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the dock not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
DK_SHELLD="${KOOMPI_SHELLD_BIN:-}"
for candidate in "$HOME/.local/bin/koompi-shelld" "$REPO_ROOT/shell-services/target/release/koompi-shelld"; do
    [[ -n $DK_SHELLD && -x $DK_SHELLD ]] && break
    DK_SHELLD="$candidate"
done
[[ -x $DK_SHELLD ]] || { echo "skip: no koompi-shelld, the dock's window list cannot be had"; exit 0; }

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=$((failed + 1)); }
OUT="$(mktemp -d)"
trap '(( failed )) && echo "kept $OUT" >&2 || rm -rf "$OUT"' EXIT

core=()
command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
DK_OUT="$OUT" DK_REPO="$REPO_ROOT" DK_SHELLD="$DK_SHELLD" "${core[@]}" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$REPO_ROOT/tests/dock-session.sh"
rc=$?
(( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit 0; }
(( rc == 0 )) || fail "the nested session ended with $rc"

reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$OUT/readings" 2> /dev/null | tail -n 1; }
expect() { # $1: reading, $2: wanted, $3: what it proves
    if [[ "$(reading "$1")" == "$2" ]]; then echo "ok   $3"; else fail "$3: $1 read '$(reading "$1")', wanted '$2'"; fi
}
[[ -s "$OUT/readings" ]] || fail "setup: the session recorded nothing"
[[ "$(reading layer)" =~ ^[0-9]+\ [0-9]+\ [0-9]+\ [0-9]+$ ]] || fail "setup: no dock layer at the bottom edge: '$(reading layer)'"

expect rest.empty "tab" "on an empty desk the tab shows whole"
expect click.open "open" "a click on the tab opens the dock"
expect click.ids '["probe-c","probe-a","probe-b"]' "the first open seeds the kept apps from the ranking, most used first"
expect seed.kept '["probe-c","probe-a","probe-b"]' "the seed is written to island.dock.kept"
expect seed.seeded "true" "and the dock is marked seeded, so it never seeds again"
expect click.escape "tab" "Escape puts it back"
expect hover.on "true" "the pointer on the tab lifts it"
expect hover.off "false" "the pointer gone, the tab is down again, though the dock has been open"
expect window.rest "tab" "a window over the tab leaves it whole"
expect running.a "true true" "open, the running app carries its mark, the focused one's"
expect running.c "false false" "a kept app that is not running carries none"
expect island.closes "tab" "opening the island closes the dock"
expect keys.before "alpha 2" "setup: another window has the focus, on desk 2"
expect keys.open "open 3" "Super+B opens the dock with the keys on the focused app"
expect keys.ring "1 probe-a" "Left twice moves the ring to the kept Probe A"
expect keys.after "tab probe-a 1" "Enter goes to Probe A's window on its own desk and puts the dock back"
expect drag.kept '["probe-b","probe-c","probe-a"]' "a kept app dragged to the front takes its place"
expect reload.kept '["probe-b","probe-c","probe-a"]' "the kept order is still there after the shell starts again"
expect reload.ids '["probe-b","probe-c","probe-a","alpha"]' "and the row shows it, the running app that is not kept after it"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not defined|module .* is not installed' <<< "$plain" | grep -E 'koompi/dock/|GlobalStates' | head -5)"
[[ -z $errors ]] || fail "the dock logged errors: $errors"
[[ -s "$OUT/net.log" ]] && fail "something asked the network: $(tr '\n' ' ' < "$OUT/net.log")"
if (( failed )); then
    echo "--- readings ---" >&2
    cat -- "$OUT/readings" >&2
    exit 1
fi
echo "ok   the dock rises from its tab, whole over windows too, lifts under the pointer, opens by click and key, goes to the app, keeps its order"
