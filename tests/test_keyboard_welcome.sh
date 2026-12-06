#!/usr/bin/env bash
# The first-run window by keyboard (job Z2). Enter commits a one-line MaterialTextArea, and welcome.qml's locale
# field is one: this drives the real welcome.qml, with a probe appended inside its window, Hyprland nested in a headless
# KWin on a private bus with a HOME and runtime dir of its own; keys are real, from wtype. Nothing is generated: the
# Generate button is reached, never pressed. It checks:
#   - Tab walks the window and reaches the locale field and Generate, each wearing the ring
#   - Enter in the locale field keeps one line (no newline in the value), keeps the keys there and changes no setting
#   - Tab from the field goes to Generate, Shift+Tab comes back and types no tab; nothing was generated
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr"

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/kw.XXXXXX)"
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"; rm -rf "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
mkdir -p "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" "$HOME_DIR/.local/state/quickshell/user" \
    "$HOME_DIR/.local/share" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
# the real window with the probe inside it: welcome.qml without its last brace, then the probe, which closes it
rm "$WORK/shell/welcome.qml"
head -n -1 "$SHELL_ROOT/welcome.qml" > "$WORK/shell/wk_probe.qml"
cat "$REPO_ROOT/tests/qml/keyboard_welcome_probe.qml" >> "$WORK/shell/wk_probe.qml"
for entry in lib variables.lua keybinds.lua; do ln -s "$HYPR/hyprland/$entry" "$HOME_DIR/.config/hypr/hyprland/$entry"; done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
require("hyprland.keybinds")
LUA

jq -n '{ windows: { workspaceHelp: false, showTitlebar: true }, language: { ui: "auto" } }' > "$HOME_DIR/.config/koompi/config.json"
# nothing reaches the network, the keyring or a service; a page or a notice is logged, not shown
for tool in koompi-shelld curl secret-tool systemctl nmcli bluetoothctl gemini; do
    printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/$tool"
done
for opener in xdg-open kde-open kde-open5 kde-open6 gio gnome-open notify-send; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$WORK/opened" > "$WORK/bin/$opener"
done
chmod +x "$WORK/bin"/*

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p wk_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p wk_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
# wtype's first keysym takes Escape's keycode, so a throwaway Shift goes first; one wtype is one keyboard, so a walk of
# many presses is one call and the probe's trail says where each press landed
keys() { wtype -k Shift_R "$@"; sleep 0.7; }
presses() { local n=$1 args=() _; for _ in $(seq 1 "$n"); do args+=(-k Tab); done; wtype -d 120 -k Shift_R "${args[@]}"; sleep 0.8; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
sleep 2
note opened "$(call probe shown) $(call probe focused)"

# Tab from the window's start, as a first-time user meets it
call probe resetTrail
presses 80
note walk "$(call probe trail)"
for _ in $(seq 1 60); do [[ "$(call probe focused)" == locale ]] && break; keys -k Tab; done
note locale_focus "$(call probe focused) $(call probe ring)"

# a locale typed, then Enter
keys -M ctrl -k a -m ctrl
keys km_KH
note locale_typed "$(call probe locale)"
keys -k Return
sleep 0.5
note locale_enter "$(call probe locale) $(call probe focused) $(call probe language)"

# on to Generate and back, nothing pressed
keys -k Tab
note generate_focus "$(call probe focused) $(call probe ring)"
keys -M shift -k Tab -m shift
note back "$(call probe focused) $(call probe locale)"
note generating "$(call probe generating)"

kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 300 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null | grep -vE 'qmlscanner|^\s*$' | tail -25 >&2; }
# $1 reading, $2 an extended regex it must match, $3 what it proves
expect() { [[ "$(reading "$1")" =~ $2 ]] || bad "$3: $1 read '$(reading "$1")'"; }
# one ring on the focused item, shown, in the theme's text colour
ring() {
    [[ "$(reading "$1")" =~ rings=1\ shown=true\ colour=(#[0-9a-f]+)\ want=(#[0-9a-f]+) && ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
        || bad "$2 wears the ring in the theme's text colour: $1 read '$(reading "$1")'"
}

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }
expect opened '^true ' "setup: the welcome window opens"
[[ "$(reading walk)" == *" | locale | generate | "* ]] || bad "Tab walks from the window's start through the locale field, then Generate: walk read '$(reading walk)'"
expect locale_focus '^locale ' "setup: Tab reaches the locale field"
ring locale_focus "the locale field"
expect locale_typed '^"km_KH"$' "setup: a locale typed into the field"
expect locale_enter '^"km_KH" locale auto$' "Enter in the locale field keeps one line and the keys, and changes no setting"
expect generate_focus '^generate ' "Tab from the locale field reaches Generate"
ring generate_focus "Generate"
expect back '^locale "km_KH"$' "Shift+Tab comes back to the field and types no tab"
expect generating '^false$' "nothing was generated"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed' <<< "$plain" | grep -E 'wk_probe|modules/' | head -5)"
[[ -z "$errors" ]] || bad "the welcome window logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   first-run window by keyboard: Tab reaches the locale field and Generate with the ring, Enter in the locale field keeps one line and the keys, Shift+Tab types no tab, nothing generated"
echo "     Tab from the start: $(reading walk)"
