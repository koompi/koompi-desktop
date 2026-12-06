#!/usr/bin/env bash
# The apps card: the logo at the bar's left end opens one card at the screen's top left, the bar's surface grown down,
# and every other door (the gesture's shortcuts, the toggle, IPC) drives that same card. The checks that read files run
# here; the sessions are tests/launcher-card-session.sh, which nests everything it starts in tests/with-nested-hyprland.sh
# (a headless KWin on a private bus, a HOME and runtime dir of its own), once for the doors and the closing, once for two
# outputs, once for the list that stands in the grid's place (the one search), and once for the join with the bar.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"
PAD="$SHELL_ROOT/modules/koompi/launchpad"
BAR="$SHELL_ROOT/modules/koompi/bar"

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }

# one launcher: one layer namespace, no full-screen sheet or dim, and the logo is its button whatever the AI policy
hits="$(grep -rl --include='*.qml' 'quickshell:launchpad' "$SHELL_ROOT" | sed "s|$SHELL_ROOT/||")"
[[ $hits == modules/koompi/launchpad/LaunchpadWindow.qml ]] || fail "the launcher's layer is named in more than its one window: $(tr '\n' ' ' <<< "$hits")"
grep -qE '^\s*bottom: true' "$PAD"/*.qml && fail "a launcher window is still anchored to all four edges, the full-screen sheet"
grep -qE 'm3background|0\.62\)' "$PAD"/*.qml && fail "the launcher still draws its dim over the desktop"
[[ -e "$BAR/AssistantButton.qml" ]] && fail "bar/AssistantButton.qml is still there; the logo is LaunchpadButton.qml"
[[ -f "$BAR/LaunchpadButton.qml" ]] || fail "bar/LaunchpadButton.qml, the logo, is missing"
grep -q 'LaunchpadState.toggle(root.barScreen)' "$BAR/LaunchpadButton.qml" || fail "the logo does not toggle the apps card on its own screen"
grep -qE 'intelligenceOpen|policies\.ai|visible:' "$BAR/LaunchpadButton.qml" && fail "the logo still opens the assistant or hides with the AI policy"
for file in "$BAR/BarContent.qml" "$SHELL_ROOT/modules/koompi/verticalBar/VerticalBarContent.qml"; do
    grep -qE 'LaunchpadButton \{' "$file" || fail "${file#"$SHELL_ROOT"/} does not put the logo in the bar"
done
writers="$(grep -rnE 'launchpadOpen = (true|!)' --include='*.qml' "$SHELL_ROOT" | grep -v "^$PAD/LaunchpadState.qml:")"
[[ -z $writers ]] || fail "something opens the launcher around LaunchpadState, a second door that skips its screen: $writers"
grep -q 'quickshell:launchpadOpen' "$HYPR/general.lua" && grep -q 'quickshell:launchpadClose' "$HYPR/general.lua" \
    || fail "the four-finger spread and close no longer dispatch quickshell:launchpadOpen and quickshell:launchpadClose"
grep -q 'namespace = "quickshell:launchpad" }, ignore_alpha = 0.2' "$HYPR/rules.lua" \
    || fail "rules.lua does not cut the card from the bar's glass at the bar's cutoff (ignore_alpha 0.2)"
grep -q 'Translation.tr("Search")' "$PAD/LaunchpadField.qml" || fail "the field's placeholder is not \"Search\""
# one search: the floating panel, its flag and its layer are gone, and the column is the engine's only front
gone="$(ls "$SHELL_ROOT"/modules/koompi/overview/Search*.qml 2> /dev/null | tr '\n' ' ')"
[[ -z $gone ]] || fail "the Search panel's files are still there: $gone"
hits="$(grep -rnE 'searchOpen|SearchPanel|SearchWidget|namespace: "quickshell:search' --include='*.qml' --include='*.js' --include='*.lua' "$SHELL_ROOT" "$HYPR" | cut -c1-160)"
[[ -z $hits ]] || fail "something still names the Search panel, its flag or a layer of its own: $hits"
fronts="$(grep -rlE 'LauncherSearch\.results' --include='*.qml' "$SHELL_ROOT/modules" | sed "s|$SHELL_ROOT/||" | grep -v '^modules/koompi/launchpad/' | tr '\n' ' ')"
[[ -z $fronts ]] || fail "the search engine's results are drawn outside the apps column: $fronts"
for bind in 'SUPER + SUPER_L", hl.dsp.global("quickshell:launchpadToggleRelease")' 'SUPER + SUPER_R", hl.dsp.global("quickshell:launchpadToggleRelease")' \
    'SUPER + V", hl.dsp.global("quickshell:launchpadClipboard")' 'SUPER + Period", hl.dsp.global("quickshell:launchpadEmoji")'; do
    grep -qF "hl.bind(\"$bind" "$HYPR/keybinds.lua" || fail "keybinds.lua does not bind $bind"
done
(( $(grep -cE '^hl\.bind\("SUPER \+ SUPER_[LR]", hl\.dsp\.exec_cmd\(qsIsAlive \.\. " \|\| pkill fuzzel \|\| fuzzel"\)\)' "$HYPR/keybinds.lua") == 2 )) \
    || fail "keybinds.lua lost the fuzzel fallback for a tap of Super with the shell dead"
for name in launchpadToggleRelease launchpadClipboard launchpadEmoji searchToggleRelease searchToggle overviewClipboardToggle overviewEmojiToggle searchToggleReleaseInterrupt; do
    grep -q "name: \"$name\"" "$PAD/Launchpad.qml" || fail "Launchpad.qml has no $name shortcut"
done
grep -q 'LaunchpadState.tap()' "$PAD/Launchpad.qml" && grep -q 'root.toggle(root.focusedScreen())' "$PAD/LaunchpadState.qml" \
    || fail "a tap of Super does not toggle the column on the focused screen through LaunchpadState"
(( failed )) || echo "PASS static: one launcher window, no sheet or dim, the logo toggles the card on its own screen whatever the AI policy, every opener goes through LaunchpadState, and it is the one search: no Search panel, flag or layer, a tap of Super, Super+V and Super+. bound to it, the old names kept"

for part in doors screens search join; do
    bash "$REPO_ROOT/tests/launcher-card-session.sh" "$part"
    rc=$?
    (( rc == 0 )) || failed=$(( failed + 1 ))
done

(( failed )) && exit 1
echo "ok   launcher card: one card under the logo at the screen's top left, every door, every way to close, two outputs, and no line where it meets the bar"
