#!/usr/bin/env bash
# The island takes the keys however it is opened (the founder, 2026-12-07: "Control+1 ... Control+5 not working with
# island"). The repo's Hyprland config (us,kh) and the whole shell run nested in a headless KWin through
# tests/with-nested-hyprland.sh (the session: tests/island-keys-session.sh), hover-open on, twice: with the island as
# it ships, no tab under the bar, and with the tab on. A terminal has the keyboard and something is playing. Keys are real, typed into the KWin (tests/kwin_fake_keys.py), so Hyprland reads
# them from its own keyboard and fires its own binds; the pointer is real to Hyprland too (wl_virtual_pointer). For
# each way in, Ctrl+2, Ctrl+Tab, Ctrl+1, Right and Escape must reach the island:
#   Super+M and Super+O; a click on the media chip in the bar; a click on the tab, when it is on; a peek, then Super+M;
#   the pointer resting on the media chip, then a click inside the card
# The island's window is mapped at rest, tab or not, so an open does not map a window the compositor would focus: the keyboard comes only through the shell's grab, and the grab takes in the bar as
# soon as the island reports a focused item, which Qt does before the compositor has given the window the keyboard.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2> /dev/null || { echo "skip: python3 gi not installed, the player fixture cannot run"; exit 0; }

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=$((failed + 1)); }
OUT="$(mktemp -d)"
trap '(( failed )) && echo "kept $OUT" >&2 || rm -rf "$OUT"' EXIT

declare -A first=([super_m]=media [super_o]=ask [chip]=media [tab]=media [peek]=media [hover]=media [hoveronly]=media)
declare -A name=([super_m]="Super+M" [super_o]="Super+O" [chip]="a click on the media chip" [tab]="a click on the tab"
    [peek]="a peek, then Super+M" [hover]="the pointer on the media chip, then a click in the card"
    [hoveronly]="the pointer resting on the media chip, no click")

# one nested session: $1 the island's tab, true or false; $2 how the checks name it
run() {
    local tab=$1 said=$2 dir="$OUT/tab-$1" rc way ways=(super_m super_o chip peek hover hoveronly)
    [[ $tab == true ]] && ways=(super_m super_o chip tab peek hover hoveronly)
    local was=$failed
    mkdir -p "$dir"
    IK_OUT="$dir" IK_TAB="$tab" IK_REPO="$REPO_ROOT" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$REPO_ROOT/tests/island-keys-session.sh"
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit 0; }
    (( rc == 0 )) || fail "$said: the nested session ended with $rc"

    reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$dir/readings" 2> /dev/null | tail -n 1; }
    expect() { # $1: reading, $2: wanted, $3: what it proves
        if [[ "$(reading "$1")" == "$2" ]]; then echo "ok   $said: $3"; else fail "$said: $3: $1 read '$(reading "$1")', wanted '$2'"; fi
    }
    [[ -s "$dir/readings" ]] || fail "$said: setup: the session recorded nothing"
    expect layout "us,kh" "setup: the keyboard has the repo's two layouts, us and kh"
    [[ "$(reading chip)" =~ ^[0-9]+\ [0-9]+$ ]] || fail "$said: setup: the media chip was not found on the bar: '$(reading chip)'"
    [[ $tab == false || "$(reading tab)" =~ ^[0-9]+\ [0-9]+$ ]] || fail "$said: setup: no tab under the bar: '$(reading tab)'"
    expect peek.peeking "peek" "setup: the island peeks"
    expect hover.hovered "open media" "setup: the pointer resting on the media chip opens Now Playing"

    for way in "${ways[@]}"; do
        expect "$way.before" "rest alpha" "${name[$way]}: at rest, the terminal has the keyboard"
        expect "$way.open" "open ${first[$way]}" "${name[$way]} opens the island on ${first[$way]}"
        expect "$way.ctrl+2" "open day" "${name[$way]}, then Ctrl+2: the Day page"
        expect "$way.ctrl+tab" "open timer" "${name[$way]}, then Ctrl+Tab from the to-do field: the Timer"
        expect "$way.ctrl+1" "open media" "${name[$way]}, then Ctrl+1: Now Playing"
        expect "$way.right" "open day" "${name[$way]}, then Right: the next page"
        expect "$way.escape" "rest" "${name[$way]}, then Escape closes the island"
    done

    expect hoverleave.open "open media" "hover alone opens the island on Now Playing"
    expect hoverleave.left "rest" "opened by hover and left alone, it closes when the pointer goes"
    expect hoverleave.typed "xyz" "after a hover-open closes, the terminal has the keys again"
    expect hoverheld.away "open day" "opened by hover, Ctrl+2 holds it: it stays on Day when the pointer goes"
    expect hoverheld.escape "rest" "held that way, Escape closes it"
    expect hoverheld.typed "abc" "after it closes, the terminal has the keys again"

    local plain errors
    plain="$(sed 's/\x1b\[[0-9;]*m//g' "$dir/qs.log" 2> /dev/null)"
    errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not defined' <<< "$plain" | grep -E 'koompi/island/' | head -5)"
    [[ -z $errors ]] || fail "$said: the island logged errors: $errors"
    [[ -s "$dir/net.log" ]] && fail "$said: something asked the network: $(tr '\n' ' ' < "$dir/net.log")"
    if (( failed > was )); then
        echo "--- readings, $said ---" >&2
        cat -- "$dir/readings" >&2
    fi
}

run false "as it ships, no tab"
run true "the tab on"
(( failed )) && exit 1
echo "ok   the island takes Ctrl+digit, Ctrl+Tab, Right and Escape however it is opened, as it ships with no tab and with its tab under the bar"
