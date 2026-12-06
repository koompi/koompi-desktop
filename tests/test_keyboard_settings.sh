#!/usr/bin/env bash
# Settings by keyboard (job Z2; the founder, 2026-12-05: "everything on this desktop must have keyboard shortcuts to all
# things"). Settings runs as modules/koompi/settings/SettingsWindow.qml builds it, in tests/qml/keyboard_settings_probe.qml,
# with Hyprland nested in a headless KWin on a private bus, a HOME and runtime dir of its own and no system bus; keys
# are real, from wtype. It checks:
#   - opening puts the keys on the current page in the list, ringed; Up and Down show each page; Enter goes into the
#     page's first control
#   - Tab walks the page in reading order, each control once (a ConfigSwitch is one stop, its switch never one), and
#     comes round by the title bar's two buttons to the list; Shift+Tab is the same loop backwards
#   - a switch row answers Space and Enter; the rail toggle answers Enter and Space; Ctrl+PageDown still turns the page
#   - Enter in a one-line value commits it with no newline; the system prompt keeps Enter for its newlines
#   - Escape leaves a value being typed for the list, then closes; opened again, the keys are on the list
#   - after a remove by key the keys land on the safe answer, then on the control now in the removed row's place
#   - About's links are Tab stops that open on Enter and Space (the openers are shims that log); the Shortcuts search
#     field wears the ring
#   - the ring is in the window's text colour, dark and light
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
RUN="$(mktemp -d /tmp/ks.XXXXXX)"
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"; rm -rf "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
mkdir -p "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" "$HOME_DIR/.local/state/quickshell/user" \
    "$HOME_DIR/.local/share" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell"
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
cp "$REPO_ROOT/tests/qml/keyboard_settings_probe.qml" "$WORK/shell/ks_probe.qml"
for entry in lib variables.lua keybinds.lua; do ln -s "$HYPR/hyprland/$entry" "$HOME_DIR/.config/hypr/hyprland/$entry"; done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
require("hyprland.keybinds")
LUA

# one custom endpoint and one command said yes to for good, so the AI page has a row to remove and one to revoke
jq -n '{
    windows: { workspaceHelp: false, showTitlebar: true },
    policies: { ai: 1 },
    ai: { tool: "none", restoreSession: false, memory: { enable: false },
          extraModels: [{ model: "probe-model", name: "Probe endpoint", endpoint: "http://127.0.0.1:9/v1/chat/completions",
                          api_format: "openai", requires_key: false }],
          approvals: { shellRules: ["uptime"] } } }' > "$HOME_DIR/.config/koompi/config.json"
# nothing reaches the network, the keyring or a service: each of these fails
for tool in koompi-shelld curl secret-tool systemctl nmcli bluetoothctl; do
    printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/$tool"
done
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
# About's links open a page: every opener Qt may pick writes to a log instead
for opener in xdg-open kde-open kde-open5 kde-open6 gio gnome-open; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$WORK/opened" > "$WORK/bin/$opener"
done
chmod +x "$WORK/bin"/*

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p ks_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p ks_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
# wtype's first keysym takes Escape's keycode, so a throwaway Shift goes first; one wtype is one keyboard, so a walk of
# many presses is one call and the probe's trail says where each press landed
keys() { wtype -k Shift_R "$@"; sleep 0.7; }
presses() { local n=$1 key=$2 args=() _; for _ in $(seq 1 "$n"); do args+=(-k "$key"); done; wtype -d 120 -k Shift_R "${args[@]}"; sleep 0.8; }
backpresses() { local n=$1 args=() _; for _ in $(seq 1 "$n"); do args+=(-k Tab); done; wtype -d 120 -k Shift_R -M shift "${args[@]}" -m shift; sleep 0.8; }
first() { local s; s="$(call probe stops)"; printf '%s' "${s%% | *}"; }
last() { local s; s="$(call probe stops)"; printf '%s' "${s##* | }"; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
sleep 1

# opened: the keys on the current page in the list
call probe open ""
sleep 2.5
note open "$(call probe state) $(call probe focused) $(call probe ring)"

# Up and Down show each page; Enter goes into the page's first control
keys -k Down
note down "$(call probe state) $(call probe focused)"
keys -k Down -k Up
note up "$(call probe state) $(call probe focused) $(call probe ring)"
keys -k Down -k Down -k Down
sleep 1
note interface "$(call probe state) $(call probe focused)"
note interface_first "$(first)"
keys -k Return
sleep 1.5
note enter_page "$(call probe focused) $(call probe ring)"

# the page's whole walk, then round by the title bar to the list
note interface_stops "$(call probe stops)"
note interface_order "$(call probe order)"
note interface_inner "$(call probe innerSwitchStops)"
count="$(call probe stopCount)"
note interface_count "$count"
call probe resetTrail
presses "$(( count + 2 ))" Tab
note interface_walk "$(call probe trail)"
note round "$(call probe focused) $(call probe ring)"
call probe resetTrail
backpresses 3
note back_walk "$(call probe trail)"
note interface_last "$(last)"

# a switch row is one stop and answers Space and Enter
switch="$(call probe stops | tr '|' '\n' | sed 's/^ //; s/ $//' | grep -m1 '^switch:')"
note switch_name "$switch"
note switch_focus "$(call probe focusStop "$switch") $(sleep 0.8; call probe ring)"
before="$(call probe checked "$switch")"
keys -k space
note switch_space "$before $(call probe checked "$switch") $(call probe focused)"
keys -k Return
note switch_enter "$(call probe checked "$switch") $(call probe focused)"

# the rail toggle answers Enter and Space; Ctrl+PageDown turns the page from anywhere
call probe focusStop "$switch" > /dev/null
keys -k Escape
note escape_closes "$(call probe state)"
call probe open ""
sleep 2
note reopen "$(call probe state) $(call probe focused) $(call probe ring)"
backpresses 2
note toggle_focus "$(call probe focused) $(call probe ring)"
rail="$(call probe expanded)"
keys -k Return
note toggle_enter "$rail $(call probe expanded)"
keys -k space
note toggle_space "$(call probe expanded)"
keys -M ctrl -k Next -m ctrl
sleep 1
note ctrl_pgdn "$(call probe state)"

# Enter in a one-line value commits it, no newline; Escape leaves the value for the list, then closes
call probe open services
sleep 2
note ua_focus "$(call probe focusStop 'field:User agent (for services that require it)')"
keys -M ctrl -k End -m ctrl -k z -k Return
sleep 0.5
note ua_enter "$(call probe valueEnd 'field:User agent (for services that require it)') $(call probe focused)"
keys -k Escape
note field_escape "$(call probe state) $(call probe focused) $(call probe ring)"

# the system prompt is the one value of several lines: Enter types its newline
call probe open ai
sleep 2
note prompt_focus "$(call probe focusStop 'field:System prompt')"
keys -M ctrl -k End -m ctrl -k Return -k y
sleep 0.8
note prompt_enter "$(call probe valueEnd 'field:System prompt')"

# a remove by key: the keys go to the safe answer, Cancel; cancelled, back to Remove; confirmed, to what is now in the
# row's place; a revoked command the same
note remove_focus "$(call probe focusStop Remove) $(call probe endpoints)"
keys -k Return
note remove_ask "$(call probe focused) $(call probe ring)"
keys -k Return
sleep 0.5
note remove_cancel "$(call probe focused) $(call probe endpoints) $(call probe ring)"
keys -k Return
keys -k Tab
note remove_confirm_focus "$(call probe focused)"
keys -k Return
sleep 1
note removed "$(call probe endpoints) $(call probe focused) $(call probe ring)"
note revoke_focus "$(call probe focusStop Revoke) $(call probe rules)"
keys -k Return
sleep 1
note revoked "$(call probe rules) $(call probe focused) $(call probe ring)"

# About: each link in the page's words is a stop with the ring, and opens on Enter and on Space; Shortcuts: the
# search field, the page's first stop, wears the ring. The keys are on a page control, so a page turned to puts them on
# its first control.
call probe open about
sleep 2
note about_links "$(call probe stops | grep -o 'link:[^ |]*' | tr '\n' ' ')"
note about_first "$(call probe focused)"
for _ in $(seq 1 12); do [[ "$(call probe focused)" == link:https://github.com/koompi/koompi-desktop ]] && break; keys -k Tab; done
sleep 0.8
note link_focus "$(call probe focused) $(call probe ring)"
keys -k Return
sleep 1
keys -k space
sleep 1
note link_open "$(tr '\n' ' ' < "$WORK/opened" 2> /dev/null)"
call probe open shortcuts
sleep 2
note search_focus "$(call probe focused) $(call probe ring)"
call probe open ai
sleep 2

# the same ring in the light palette, on the list and on a page control
call probe light "$(jq -c '.light | del(.source_color)' "$REPO_ROOT/dots/.config/quickshell/koompi/scripts/colors/palette.json")"
sleep 1.5
call probe focusStop 'field:System prompt' > /dev/null
keys -k Escape
note light_list "$(call probe focused) $(call probe ring)"
keys -k Return
sleep 1.5
note light_page "$(call probe focused) $(call probe ring)"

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
    timeout 400 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null | grep -vE 'qmlscanner|^\s*$' | tail -25 >&2; }
# $1 reading, $2 an extended regex it must match, $3 what it proves
expect() { [[ "$(reading "$1")" =~ $2 ]] || bad "$3: $1 read '$(reading "$1")'"; }
# one ring on the focused item, shown, in the window's text colour, 3:1 or more on what is under it, on screen
ring() {
    local r
    r="$(reading "$1")"
    if [[ $r =~ rings=1\ shown=true\ colour=(#[0-9a-f]{6})\ want=(#[0-9a-f]{6})\ surface=([0-9.]+)\ seen=true ]] && [[ ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
        && awk -v s="${BASH_REMATCH[3]}" 'BEGIN { exit !(s >= 3) }'; then
        return 0
    fi
    bad "$2 wears the ring in the window's text colour, on screen: $1 read '$r'"
}
quote() { sed 's/[][\.*^$(){}?+|/]/\\&/g' <<< "$1"; }

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }
expect open '^true 0 Quick list:Quick ' "opening puts the keys on the current page in the list"
ring open "the current page in the list"
expect down '^true 1 General list:General$' "Down shows the next page and keeps the keys in the list"
expect up '^true 1 General list:General ' "Up shows the page before"
ring up "a page in the list"
expect interface '^true 4 Interface list:Interface$' "setup: Down walks on to Interface"
first_stop="$(reading interface_first)"
[[ -n $first_stop && $first_stop != none ]] || bad "setup: the Interface page has a first control: '$first_stop'"
expect enter_page "^$(quote "$first_stop") " "Enter on a page in the list puts the keys on the page's first control"
ring enter_page "the page's first control"
expect interface_order '^ok$' "the Interface page's stops run in reading order"
expect interface_inner '^0$' "no switch inside a ConfigSwitch takes Tab"
stops="$(reading interface_stops)"
expect interface_walk "^$(quote "${stops#* | }") \| railToggle \| close \| list:Interface$" "Tab walks every control of the page once, in order, then the rail toggle, Close and the list"
[[ "$(reading interface_walk)" == *inner-switch* ]] && bad "Tab stopped on a switch inside a ConfigSwitch: $(reading interface_walk)"
expect round '^list:Interface ' "Tab comes round to the list"
ring round "the list, come round to"
expect back_walk "^close \| railToggle \| $(quote "$(reading interface_last)")$" "Shift+Tab from the list walks Close, the rail toggle, then the page's last control"
expect switch_name '^switch:' "setup: the Interface page has a switch row"
expect switch_focus "^$(quote "$(reading switch_name)") " "setup: the keys on a switch row"
ring switch_focus "a switch row"
expect switch_space '^(true false|false true) switch:' "Space on a switch row flips it and keeps the keys on the row"
[[ "$(reading switch_enter | cut -d' ' -f1)" == "$(reading switch_space | cut -d' ' -f1)" ]] || bad "Enter on a switch row flips it back: switch_space '$(reading switch_space)', switch_enter '$(reading switch_enter)'"
expect escape_closes '^false ' "Escape on a page control closes Settings"
expect reopen '^true 4 Interface list:Interface ' "opened again, the keys are on the current page in the list"
ring reopen "the list, opened again"
expect toggle_focus '^railToggle ' "Shift+Tab from the list reaches the rail toggle"
ring toggle_focus "the rail toggle"
expect toggle_enter '^(true false|false true)$' "Enter on the rail toggle folds or unfolds the rail"
[[ "$(reading toggle_space)" == "$(reading toggle_enter | cut -d' ' -f1)" ]] || bad "Space on the rail toggle turns it back: toggle_enter '$(reading toggle_enter)', toggle_space '$(reading toggle_space)'"
expect ctrl_pgdn '^true 5 Displays$' "Ctrl+PageDown still turns to the next page"
expect ua_focus '^field:User agent ' "setup: the keys on a one-line value"
expect ua_enter '^"[^"]z" line "[^"]z" line field:User agent ' "Enter in a one-line value commits it, no newline in the field or the config, keys kept"
expect field_escape '^true 15 Services list:Services ' "Escape in a value leaves it for the list"
ring field_escape "the list, after Escape"
expect prompt_focus '^field:System prompt$' "setup: the keys on the system prompt"
expect prompt_enter '^"\\ny" lines "\\ny" lines$' "Enter in the system prompt types a newline"
expect remove_focus '^Remove 1$' "setup: the keys on a custom endpoint's Remove"
expect remove_ask '^Cancel ' "a remove by key puts the keys on Cancel, the safe answer"
ring remove_ask "Cancel"
expect remove_cancel '^Remove 1 ' "Cancel by key gives the keys back to Remove"
ring remove_cancel "Remove, after Cancel"
expect remove_confirm_focus '^Remove$' "Tab from Cancel reaches the confirming Remove"
expect removed '^0 [A-Za-z]' "a confirmed remove leaves the keys on the control now in the row's place"
ring removed "the control after a remove"
expect revoke_focus '^Revoke 1$' "setup: the keys on a command's Revoke"
expect revoked '^0 [A-Za-z]' "a revoke by key leaves the keys on the control now in the row's place"
ring revoked "the control after a revoke"
expect about_links 'link:https://github.com/koompi/koompi-desktop link:https://github.com/end-4/dots-hyprland$' "About's links in its words are Tab stops"
# the first stop is the distribution's home page from /etc/os-release, or Documentation where it names none
expect about_first '^(link:|Documentation$)' "turned to from a page control, About puts the keys on its first control"
expect link_focus '^link:https://github.com/koompi/koompi-desktop ' "Tab reaches a link on About"
ring link_focus "a link on About"
expect link_open '^https://github.com/koompi/koompi-desktop https://github.com/koompi/koompi-desktop$' "Enter, then Space, on a link opens it once each, and nothing else opened"
expect search_focus '^field:Search shortcuts ' "turned to from a page control, Shortcuts puts the keys in its search field"
ring search_focus "the Shortcuts search field"
expect light_list '^list:AI ' "light: Escape in a value leaves it for the list"
ring light_list "light: the list"
ring light_page "light: the page's first control"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed' <<< "$plain" | grep -E 'modules/settings|ks_probe' | head -5)"
[[ -z "$errors" ]] || bad "Settings logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   Settings by keyboard: opening on the list, Up and Down, Enter into the page, one Tab loop in reading order through the page, the title bar and the list, a switch row one stop with Space and Enter, the rail toggle, Ctrl+PageDown, Enter in one-line values and in the system prompt, Escape, the keys after a remove, About's links by Tab, Enter and Space, the Shortcuts search field's ring, the ring dark and light"
echo "     Tab on Interface: $(reading interface_stops) | railToggle | close | list:Interface"
