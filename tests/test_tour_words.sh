#!/usr/bin/env bash
# E17: the tour says what is on screen now. Each check reads the code a step describes, so a step that drifts
# from the desktop again fails here: the strip's layout, the click on the program's name, its menus, the touchpad
# and the colours.
set -uo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$ROOT/dots/.config/quickshell/koompi"
STEPS="$SHELL_ROOT/modules/koompi/tour/steps.js"
BAR="$SHELL_ROOT/modules/koompi/bar"
GENERAL="$ROOT/dots/.config/hypr/hyprland/general.lua"
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

# the strip: the logo and the program's name in the left section, the desks in the middle one
sed -n '/RowLayout {/,/Row { \/\/ Middle section/p' "$BAR/BarContent.qml" | grep -q 'ActiveWindow {' \
    || fail "BarContent.qml no longer puts the program's name on the left; the strip step needs rewording"
sed -n '/Row { \/\/ Middle section/,/^    }/p' "$BAR/BarContent.qml" | grep -q 'Workspaces {' \
    || fail "BarContent.qml no longer puts the desks in the middle; the strip step needs rewording"
grep -q 'On the left is the KOOMPI logo and the name of the program you are using. In the middle are your desks.' "$STEPS" \
    || fail "the strip step does not say the program's name is on the left and the desks in the middle"
grep -qE 'VolumeIndicator|AudioIndicator' "$BAR/BarContent.qml" || ! grep -qi 'icons for sound' "$STEPS" \
    || fail "the strip step names a sound icon the strip does not have"
grep -qi 'top left, or use these keys' "$STEPS" && fail "the desks step still sends the user to the top left for the desks"
echo "ok   strip: the logo and the program on the left, the desks in the middle, no sound icon"

# a click on the program's name: ActiveWindow's TapHandler takes the default, left button
sed -n '/TapHandler {/,/}/p' "$BAR/ActiveWindow.qml" | grep -q 'acceptedButtons' \
    && fail "ActiveWindow's TapHandler sets its buttons now; check the window step's click"
grep -qi 'right-click the name' "$STEPS" && fail "the window step says right-click; the name answers a plain click"
grep -qi 'click that same name and the program' "$STEPS" \
    && fail "the menus step says clicking the name opens the menus; they are their own titles after it (GlobalMenu)"
echo "ok   window: a click on the name opens its actions; the program's menus are their own titles"

# the touchpad: the finger count general.lua gives the desk swipe
fingers="$(sed -n '/hl.gesture({/,/})/p' "$GENERAL" | grep -B2 'action = "workspace"' | grep -oP 'fingers = \K[0-9]+')"
case "$fingers" in
    3) word=Three ;;
    4) word=Four ;;
    *) fail "could not read the desk swipe's finger count from general.lua: '$fingers'" ;;
esac
grep -q "$word fingers left or right moves between desks" "$STEPS" \
    || fail "the touchpad step does not say $word fingers move between desks, as general.lua sets"
echo "ok   touchpad: $word fingers move between desks, as general.lua sets"

# the colours: one fixed palette, whatever the wallpaper
[[ -f "$SHELL_ROOT/scripts/colors/palette.json" ]] || fail "scripts/colors/palette.json is gone; check what the wallpaper step says about colour"
grep -qi 'recolour' "$STEPS" && fail "the wallpaper step says the desktop recolours itself; the palette is fixed"
echo "ok   wallpaper: no step promises colours from the wallpaper"
