#!/usr/bin/env bash
# Super+Alt+C, D and T used to open the right sidebar on its calendar, to-do and
# timer drawers. Those pages are the island's Day and Timer pages now
# (docs/design/island-2026-11.md), so the chords name the island's shortcuts, the
# sidebar declares none of its own, and its drawer dispatches only what it still has.
#
# A chord three files wide fails quietly: a mistyped shortcut name never fires, and
# a drawer page nobody dispatches opens an empty drawer. Both look like a dead key.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SIDEBAR="$ROOT/dots/.config/quickshell/koompi/modules/koompi/sidebarRight/SidebarRight.qml"
CONTENT="$ROOT/dots/.config/quickshell/koompi/modules/koompi/sidebarRight/SidebarRightContent.qml"
ISLAND="$ROOT/dots/.config/quickshell/koompi/modules/koompi/island/Island.qml"
BINDS="$ROOT/dots/.config/hypr/hyprland/keybinds.lua"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for f in "$SIDEBAR" "$CONTENT" "$ISLAND" "$BINDS"; do
    [[ -f "$f" ]] || fail "missing $f"
done

# The sidebar no longer opens itself onto the pages that moved.
grep -nE 'sidebarRight(Calendar|Todo|Timer)' "$SIDEBAR" "$CONTENT" "$BINDS" \
    && fail "a calendar, to-do or timer shortcut of the right sidebar is still named"
grep -nE 'showDrawer\("(calendar|todo|timer)"\)|case "(calendar|todo|timer)"' "$SIDEBAR" "$CONTENT" \
    && fail "the right sidebar still opens or dispatches a calendar, to-do or timer drawer"

# The drawer IPC answers for the moved pages instead of opening an empty drawer.
for page in calendar todo timer; do
    grep -qE "\"$page\": \"island page" "$SIDEBAR" \
        || fail "sidebarRight drawer $page does not say where the page went"
done

# Every drawer page showModule lets through, and is not a list, is dispatched by name.
lists="$(grep -oE 'readonly property var lists: \[[^]]*\]' "$CONTENT" | grep -oE '"[A-Za-z]+"' | tr -d '"')"
[[ -n "$lists" ]] || fail "SidebarRightContent no longer names its expandable lists"
modules="$(grep -A1 'function showModule' "$SIDEBAR" | grep -oE '\[[^]]*\]\.indexOf\(name\)' | grep -oE '"[A-Za-z]+"' | tr -d '"')"
[[ -n "$modules" ]] || fail "SidebarRight.showModule no longer lists the pages it accepts"
pages=0
while read -r page; do
    grep -qx "$page" <<< "$lists" && continue
    grep -qE "case \"$page\":" "$CONTENT" \
        || fail "showModule accepts '$page' but SidebarRightContent never dispatches it, so it opens an empty drawer"
    pages=$((pages + 1))
done <<< "$modules"
[[ "$pages" -ge 1 ]] || fail "no drawer pages left to check"

# Each chord names the island's shortcut, with the description the cheatsheet shows.
while IFS='|' read -r chord name description; do
    line="$(grep -F "\"$chord\"" "$BINDS")"
    [[ "$(grep -c . <<< "$line")" -eq 1 ]] || fail "$chord is bound $(grep -c . <<< "$line") times"
    grep -qF "hl.dsp.global(\"quickshell:$name\")" <<< "$line" || fail "$chord does not dispatch quickshell:$name: $line"
    grep -qF "description = \"$description\"" <<< "$line" || fail "$chord is not described as \"$description\": $line"
    grep -qF "name: \"$name\"" "$ISLAND" || fail "keybinds.lua dispatches quickshell:$name but Island.qml declares no such GlobalShortcut"
done <<'EOF'
SUPER + ALT + C|islandCalendar|Shell: Island - calendar
SUPER + ALT + D|islandTodo|Shell: Island - to-do list
SUPER + ALT + T|islandTimer|Shell: Island - timer
EOF

# One panel on the right: Super+Alt+N is gone and controlCenterToggle is only an alias.
grep -qF 'SUPER + ALT + N' "$BINDS" && fail "SUPER + ALT + N is still bound"
grep -q 'controlCenterToggle' "$BINDS" && fail "keybinds.lua still dispatches controlCenterToggle"
grep -q 'sidebarRightControls' "$BINDS" "$SIDEBAR" "$CONTENT" && fail "sidebarRightControls is still named somewhere"

printf 'ok: Super+Alt+C/D/T open the island, the sidebar names no moved page, its %d drawer pages are dispatched, Super+Alt+N is unbound\n' "$pages"
