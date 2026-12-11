#!/usr/bin/env bash
# Settings' shared controls by keyboard (job T2): Settings runs as tests/test_keyboard_settings.sh runs it, nested in a
# headless KWin on a private bus with a HOME and runtime dir of its own; keys are real, from wtype. It checks:
#   - a row of choices (ConfigSelectionArray) is one Tab stop, the selected choice, on every page that has one; Left and
#     Right move along the row and select as they go, the ring on the choice; once a row wraps, Up and Down go between
#     its lines
#   - a text value (MaterialTextField, MaterialTextArea) wears one mark: with the keys the shared ring alone, in the
#     text colour, no accent outline or underline; clicked into, no ring, the outline keeps its resting colour, and the
#     caret is never the accent
#   - the language list lights the row the keys are on
#   - the night light sliders move by a whole step: 100 K, 1 point of gamma
#   - Page Down and Page Up scroll a page of words (Shortcuts)
#   - the address bar's two buttons answer Enter and Space as a click
# KC_SHOTS=<dir> keeps crops of the nested output, dark and light.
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
RUN="$(mktemp -d /tmp/kc.XXXXXX)"
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"; rm -rf "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
mkdir -p "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" "$HOME_DIR/.local/state/quickshell/user" \
    "$HOME_DIR/.local/share" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell"
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
# Settings' probe, its last brace off, with the Material attached type imported (a field's accent is read through it),
# then the fragment and the brace
{ head -n -1 "$REPO_ROOT/tests/qml/keyboard_settings_probe.qml" | sed 's/^import QtQuick$/import QtQuick\nimport QtQuick.Controls.Material/'
  cat "$REPO_ROOT/tests/qml/keyboard_settings_choices_probe.qml"; } > "$WORK/shell/kc_probe.qml"
for entry in lib variables.lua keybinds.lua; do ln -s "$HYPR/hyprland/$entry" "$HOME_DIR/.config/hypr/hyprland/$entry"; done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
require("hyprland.keybinds")
LUA

jq -n '{
    windows: { workspaceHelp: false, showTitlebar: true },
    policies: { ai: 1 },
    light: { night: { colorTemperature: 5000 } },
    ai: { tool: "none", restoreSession: false, memory: { enable: false } } }' > "$HOME_DIR/.config/koompi/config.json"
# nothing reaches the network, the keyring or a service: each of these fails
for tool in koompi-shelld curl secret-tool systemctl nmcli bluetoothctl powerprofilesctl; do
    printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/$tool"
done
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
# Displays' tool: a rotation waits for Keep as the real one does (the nested output stays Standard), and Revert
# answers; the tool itself is tested in tests/test_displays_modes*.sh
mkdir -p "$HOME_DIR/.local/bin"
cat > "$HOME_DIR/.local/bin/koompi-displays" <<SH
#!/usr/bin/env bash
case "\$1" in
    rotate) touch "$WORK/displays-waiting"
        printf '{"kind":"rotate","monitor":"%s","rotation":%s,"previous":0,"deadline":%s,"seconds":15}\\n' "\$2" "\$3" "\$(( \$(date +%s) + 15 ))" ;;
    keep|revert) ;;
    *) exit 1 ;;
esac
SH
chmod +x "$HOME_DIR/.local/bin/koompi-displays"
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
qs -p kc_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p kc_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
# wtype's first keysym takes Escape's keycode, so a throwaway Shift goes first
keys() { wtype -k Shift_R "$@"; sleep 0.7; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
sleep 1
call probe open ""
sleep 2.5

# every row of choices on a page: at rest, Tab into it, one step along and back, and a line down and back once it wraps
rows() {
    local page=$1 names count k name tag state n focus go back
    call probe open "$page"
    sleep 2
    names="$(call rows names)"
    note "rows_$page" "$names"
    count="$(jq length <<< "$names" 2> /dev/null || echo 0)"
    for (( k = 0; k < count; k++ )); do
        name="$(jq -r ".[$k]" <<< "$names")"
        tag="row_${page}_$k"
        note "${tag}_name" "$name"
        note "${tag}_rest" "$(call rows state "$name")"
        note "${tag}_before" "$(call rows focusBefore "$name")"
        keys -k Tab
        state="$(call rows state "$name")"
        note "${tag}_tab" "$state"
        note "${tag}_tabring" "$(call probe ring)"
        n="$(jq .n <<< "$state")"
        focus="$(jq .focus <<< "$state")"
        if (( focus >= 0 && focus < n - 1 )); then go=Right back=Left; else go=Left back=Right; fi
        keys -k "$go"
        note "${tag}_go" "$go $(call rows state "$name")"
        note "${tag}_goring" "$(call probe ring)"
        # a row whose change waits for Keep or Revert (Displays) holds its selection until then
        [[ -e "$WORK/displays-waiting" ]] && note "${tag}_waits" true
        rm -f "$WORK/displays-waiting"
        keys -k "$back"
        note "${tag}_back" "$back $(call rows state "$name")"
        state="$(call rows state "$name")"
        if (( $(jq .lines <<< "$state") > 1 )); then
            if (( $(jq .focusLine <<< "$state") < $(jq .lines <<< "$state") - 1 )); then go=Down back=Up; else go=Up back=Down; fi
            keys -k "$go"
            note "${tag}_line" "$go $(call rows state "$name")"
            keys -k "$back"
            note "${tag}_lineback" "$back $(call rows state "$name")"
        fi
    done
}
for page in quick general bar interface displays input power privacy; do rows "$page"; done
# the AI page with the new endpoint's form open, whose format is a row of choices too
call probe open ai
sleep 2
note add_endpoint "$(call probe focusStop 'Add endpoint')"
keys -k Return
sleep 1
rows ai

# every text value on the pages that have them, by Tab and by the pointer; the form is still open on the AI page
fields() {
    local page=$1 count k
    [[ $page == ai ]] || { call probe open "$page"; sleep 2; }
    count="$(call rows fieldCount)"
    note "fields_$page" "$count"
    for (( k = 0; k < count; k++ )); do
        call rows focusField "$k" tab > /dev/null
        sleep 0.4
        note "field_${page}_${k}_tab" "$(call rows field "$k")"
        call rows focusField "$k" pointer > /dev/null
        sleep 0.4
        note "field_${page}_${k}_pointer" "$(call rows field "$k")"
    done
}
for page in ai general interface shortcuts services; do fields "$page"; done

# the language list: opened by Space, a row down by Down, closed by Escape with nothing chosen
call probe open general
sleep 2
note combo_focus "$(call rows focusCombo) $(call probe ring)"
before="$(call rows combo)"
note combo_before "$before"
keys -k space
sleep 0.5
keys -k Down
sleep 0.5
note combo_down "$(call rows combo)"
keys -k Escape
sleep 0.5
note combo_closed "$(call rows combo) $(call probe state)"

# the night light sliders
call probe open displays
sleep 2
temperature="$(call probe stops | tr '|' '\n' | sed 's/^ //; s/ $//' | grep -m1 '^slider:Color temperature')"
gamma="$(call probe stops | tr '|' '\n' | sed 's/^ //; s/ $//' | grep -m1 '^slider:Gamma')"
note sliders "$temperature|$gamma"
note temp_focus "$(call probe focusStop "$temperature") $(call rows slider "$temperature")"
keys -k Right
note temp_right "$(call rows slider "$temperature")"
keys -k Left
note temp_left "$(call rows slider "$temperature")"
note gamma_focus "$(call probe focusStop "$gamma") $(call rows slider "$gamma")"
keys -k Left
note gamma_left "$(call rows slider "$gamma")"
keys -k Right
note gamma_right "$(call rows slider "$gamma")"

# Page Down and Page Up on a page of words, the keys in its search field
call probe open shortcuts
sleep 2
note words_focus "$(call rows scroll)"
note words_focus_at "$(call probe focused)"
keys -k Next
note words_down "$(call rows scroll)"
keys -k Next
note words_down2 "$(call rows scroll)"
keys -k Prior -k Prior
note words_up "$(call rows scroll)"
note words_up_at "$(call probe focused)"

# the address bar's buttons, in a window of their own
call probe close
call rows showAddress
sleep 2
note up_focus "$(call rows focusAddress drive_folder_upload)"
keys -k Return
note up_enter "$(call rows address)"
keys -k space
note up_space "$(call rows address)"
note edit_focus "$(call rows focusAddress edit)"
keys -k Return
note edit_enter "$(call rows address)"
keys -k space
note edit_space "$(call rows address)"
call rows hideAddress

# with KC_SHOTS=<dir>, crops of the nested output round the item with the keys, dark then light
if [[ -n ${KC_SHOTS:-} ]] && command -v grim > /dev/null 2>&1; then
    mkdir -p "$KC_SHOTS"
    # $1 a name, $2 how much more to take below the item (an open list)
    shot() {
        local wx wy x y w h
        read -r wx wy < <(hyprctl activewindow -j | jq -r '"\(.at[0]) \(.at[1])"')
        read -r x y w h < <(call probe rect)
        x=$(( wx + x - 40 )) y=$(( wy + y - 40 ))
        grim -g "$(( x < 0 ? 0 : x )),$(( y < 0 ? 0 : y )) $(( w + 80 ))x$(( h + 80 + ${2:-0} ))" "$KC_SHOTS/$1.png" 2>> "$WORK/grim.err"
    }
    for scheme in dark light; do
        if [[ $scheme == light ]]; then
            call probe light "$(jq -c '.light | del(.source_color)' "$REPO_ROOT/dots/.config/quickshell/koompi/scripts/colors/palette.json")"
            sleep 1.5
        fi
        call probe open interface
        sleep 2
        call rows focusBefore "Super key symbol" > /dev/null
        keys -k Tab -k Right
        shot "settings-choices-$scheme"
        keys -k Left
        call probe open shortcuts
        sleep 2
        call rows focusField 0 tab > /dev/null
        sleep 0.6
        shot "settings-field-keys-$scheme"
        call rows focusField 0 pointer > /dev/null
        sleep 0.6
        shot "settings-field-pointer-$scheme"
        call probe open general
        sleep 2
        call rows focusCombo > /dev/null
        keys -k space
        keys -k Down
        shot "settings-list-$scheme" 160
        keys -k Escape
    done
fi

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
    timeout 600 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null | grep -vE 'qmlscanner|^\s*$' | tail -25 >&2; }
expect() { [[ "$(reading "$1")" =~ $2 ]] || bad "$3: $1 read '$(reading "$1")'"; }
# one ring on the focused item, shown, in the window's text colour, 3:1 or more on what is under it, on screen
ringed() {
    local r
    r="$(reading "$1")"
    [[ $r =~ rings=1\ shown=true\ colour=(#[0-9a-f]{6})\ want=(#[0-9a-f]{6})\ surface=([0-9.]+)\ seen=true ]] && [[ ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
        && awk -v s="${BASH_REMATCH[3]}" 'BEGIN { exit !(s >= 3) }' && return 0
    bad "$2 wears the ring in the window's text colour, on screen: $1 read '$r'"
}
# the JSON after a reading's first word (the key pressed), or the whole reading
json() { local r; r="$(reading "$1")"; [[ $r == \{* ]] && printf '%s' "$r" || printf '%s' "${r#* }"; }
is() { jq -e "$2" <<< "$(json "$1")" > /dev/null 2>&1; }

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }

# rows of choices
all_rows=0 wrapped=0 row_pages=""
for page in quick general bar interface displays input power privacy ai; do
    count="$(jq length <<< "$(reading "rows_$page")" 2> /dev/null || echo 0)"
    (( count > 0 )) && row_pages+="$page($count) "
    for (( k = 0; k < count; k++ )); do
        t="row_${page}_$k"
        what="$page: the row '$(reading "${t}_name")'"
        all_rows=$(( all_rows + 1 ))
        # a row with nothing selected (a profile no service reports) stops on its first choice, and the step moves the
        # keys while the selection waits for the service
        none=false
        is "${t}_rest" '.selected == -1' && none=true
        is "${t}_rest" '.stops == [([.selected, 0] | max)]' \
            || bad "$what is one Tab stop, its selected choice: $(json "${t}_rest")"
        is "${t}_tab" '.focus == .stops[0] and .focus >= 0' \
            || bad "$what: Tab from the stop before it lands on its selected choice: $(json "${t}_tab") (from $(reading "${t}_before"))"
        ringed "${t}_tabring" "$what's choice, reached by Tab"
        start="$(jq .focus <<< "$(json "${t}_tab")")"
        go="$(reading "${t}_go" | cut -d' ' -f1)"
        [[ $go == Right ]] && moved=$(( start + 1 )) || moved=$(( start - 1 ))
        if [[ $none == true ]]; then
            is "${t}_go" ".focus == $moved and (.selected == $moved or .selected == -1)" \
                || bad "$what: $go moves the keys to the next choice: $(reading "${t}_go")"
        else
            is "${t}_go" ".focus == $moved and .selected == $moved and .stops == [$moved]" \
                || bad "$what: $go moves to the next choice and selects it, and Tab now stops there: $(reading "${t}_go")"
        fi
        ringed "${t}_goring" "$what's choice, reached by $go"
        if [[ $none == true ]]; then
            is "${t}_back" ".focus == $start" || bad "$what: $(reading "${t}_back" | cut -d' ' -f1) moves the keys back: $(reading "${t}_back")"
        elif [[ "$(reading "${t}_waits")" == true ]]; then
            is "${t}_back" ".focus == $start and .selected == $moved" \
                || bad "$what: $(reading "${t}_back" | cut -d' ' -f1) moves the keys back while the change waits for Keep or Revert, the selection held: $(reading "${t}_back")"
        else
            is "${t}_back" ".focus == $start and .selected == $start" \
                || bad "$what: $(reading "${t}_back" | cut -d' ' -f1) moves back and selects the choice again: $(reading "${t}_back")"
        fi
        if [[ -n "$(reading "${t}_line")" ]]; then
            wrapped=$(( wrapped + 1 ))
            from_line="$(jq .focusLine <<< "$(json "${t}_back")")"
            [[ "$(reading "${t}_line" | cut -d' ' -f1)" == Down ]] && to_line=$(( from_line + 1 )) || to_line=$(( from_line - 1 ))
            is "${t}_line" ".focusLine == $to_line and (.selected == .focus or .selected == -1)" \
                || bad "$what wraps: $(reading "${t}_line" | cut -d' ' -f1) goes to the next line and selects there: $(reading "${t}_line")"
            is "${t}_lineback" ".focusLine == $from_line and (.selected == .focus or .selected == -1)" \
                || bad "$what wraps: $(reading "${t}_lineback" | cut -d' ' -f1) comes back a line: $(reading "${t}_lineback")"
        fi
    done
done
(( all_rows >= 12 )) || bad "setup: Settings shows rows of choices on its pages, found $all_rows: $row_pages"
(( wrapped >= 1 )) || bad "setup: a row of choices wraps onto a second line somewhere in Settings, none did: $row_pages"
expect add_endpoint '^Add endpoint$' "setup: the keys on Add endpoint"

# text values
all_fields=0 field_pages=""
for page in ai general interface shortcuts services; do
    count="$(reading "fields_$page")"
    [[ $count =~ ^[0-9]+$ ]] || count=0
    field_pages+="$page($count) "
    (( count > 0 )) || bad "setup: the $page page shows text values, it read '$(reading "fields_$page")'"
    for (( k = 0; k < count; k++ )); do
        all_fields=$(( all_fields + 1 ))
        tab="field_${page}_${k}_tab" pointer="field_${page}_${k}_pointer"
        what="$page: $(jq -r .name <<< "$(json "$tab")" 2> /dev/null)"
        is "$tab" '.focused and .shown == 1 and .ring == .want' \
            || bad "$what, given the keys by Tab, wears one ring in the text colour: $(json "$tab")"
        is "$tab" '.caret != .accent and (.edge[0:7] != .accent) and (if .rest == null then true else .edge[7:9] == "00" end)' \
            || bad "$what, given the keys by Tab, shows no accent beside the ring (outline gone, caret and underline not the accent): $(json "$tab")"
        is "$pointer" '.focused and .shown == 0' \
            || bad "$what, clicked into, wears no ring: $(json "$pointer")"
        is "$pointer" '.caret != .accent and (.edge[0:7] != .accent) and (if .rest == null then true else .edge == .rest end)' \
            || bad "$what, clicked into, is calm: its outline keeps its resting colour, no accent caret or underline: $(json "$pointer")"
    done
done

# the language list
expect combo_focus '^combo:' "setup: the keys on the General page's list"
is combo_before '.open == false' || bad "setup: the list starts closed: $(json combo_before)"
is combo_down '.open and .highlighted >= 0 and .highlighted != .current' \
    || bad "Space opens the language list and Down moves its highlight off the current row: $(json combo_down)"
highlighted="$(jq .highlighted <<< "$(json combo_down)" 2> /dev/null)"
lit="$(jq -r .lit <<< "$(json combo_down)" 2> /dev/null)"
plate="$(jq -r --argjson h "${highlighted:--1}" '.plates[] | select(.i == $h) | .plate' <<< "$(json combo_down)" 2> /dev/null)"
[[ -n $plate && $plate == "$lit" ]] || bad "the row the keys are on in the language list is lit as a hovered row is: highlighted $highlighted wears '$plate', lit is '$lit'"
current="$(jq .current <<< "$(json combo_before)" 2> /dev/null)"
expect combo_closed "^\{\"open\":false,\"current\":$current," "Escape closes the language list and chooses nothing"

# the sliders
expect sliders '^slider:Color temperature\|slider:Gamma$' "setup: Displays shows the night light sliders"
expect temp_focus '^slider:Color temperature 5000$' "setup: the keys on the colour temperature, at 5000"
expect temp_right '^5100$' "Right moves the colour temperature by 100 K"
expect temp_left '^5000$' "Left moves the colour temperature back by 100 K"
expect gamma_focus '^slider:Gamma 100$' "setup: the keys on Gamma, at 100"
expect gamma_left '^99$' "Left moves Gamma by one point"
expect gamma_right '^100$' "Right moves Gamma back by one point"

# a page of words
expect words_focus_at '^field:Search shortcuts$' "setup: Shortcuts opens with the keys in its search field"
is words_focus '.y == 0 and .most > 0' || bad "setup: Shortcuts opens at its top and is taller than the window: $(json words_focus)"
is words_down '.y > 0' || bad "Page Down scrolls a page of words: $(json words_down)"
y1="$(jq .y <<< "$(json words_down)" 2> /dev/null)"
is words_down2 ".y > ${y1:-0} or .y == .most" || bad "Page Down again scrolls on: $(json words_down2) after $(json words_down)"
# the two presses come together, the second while the page still glides from the first
is words_up '.y == 0' || bad "Page Up twice comes back to the top: $(json words_up) from $(json words_down2)"
expect words_up_at '^field:Search shortcuts$' "the keys stay in the search field while Page Down and Page Up scroll"

# the address bar
expect up_focus '^true rings=1$' "setup: the keys on the address bar's Up, ringed"
expect up_enter '^1 /tmp/kt/one true$' "Enter on the address bar's Up goes to the parent folder"
expect up_space '^2 /tmp/kt/one true$' "Space on the address bar's Up goes to the parent folder"
expect edit_focus '^true rings=1$' "setup: the keys on the address bar's Edit, ringed"
expect edit_enter ' false$' "Enter on the address bar's Edit opens the path for typing"
expect edit_space ' true$' "Space on the address bar's Edit closes it again"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed|non-bindable' <<< "$plain" | grep -E 'modules/settings|modules/common/widgets|kc_probe' | head -5)"
[[ -z "$errors" ]] || bad "Settings logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   Settings' shared controls by keyboard: $all_rows rows of choices one Tab stop each, Left and Right select, $wrapped wrapped by Up and Down; $all_fields text values with one mark, by Tab and by the pointer; the language list's highlight; the night light sliders' steps; Page Down and Up; the address bar's buttons by Enter and Space"
echo "     rows: $row_pages"
echo "     text values: $field_pages"
