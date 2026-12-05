#!/usr/bin/env bash
# The keyboard on the shared widgets (job Y; the founder, 2026-12-05: "everything on this desktop must have keyboard
# shortcuts to all things"). The repo's Hyprland config runs nested in a headless KWin (tests/with-nested-hyprland.sh: a
# private bus, a HOME and runtime dir of its own) with tests/qml/keyboard_foundation_probe.qml: a theme surface with a
# RippleButton, a text value and a dialog's DialogButtons under a parent that acts on Enter, Space and Delete; the real
# Settings content on its Interface page; the real right panel with a notification group from notify-send. Keys are
# real, from wtype; a click is real, from tests/wl_virtual_click.py. It reads back:
#   - Tab to a button shows the shared ring, in the surface's text colour, 3:1 or more on the plate and the surface;
#     a click into a field focuses it with no ring
#   - Return, keypad Enter and Space press a focused button once each, and the parent never sees the key; with the
#     focus on the parent itself, Return is still the parent's
#   - Tab and Shift+Tab leave a MaterialTextArea, the theme's and Settings' Main font value, and type no tab into it or
#     into the config
#   - in a notification group, Enter on the group expands it; Enter on a notice's action runs that action once and the
#     group stays open; Space on a notice's button leaves the group open; Delete on a notice's button clears that
#     notice and not the group
#   - Super+Space, the layout switch, is bound with locked = true, so it works on the lock screen
#   - in the theme's light palette the rings on the panel, a theme card, a dialog and Settings keep the same rule
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

if [[ ${1:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq wtype notify-send python3; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
    done
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    failed=0
    fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
    OUT="$(mktemp -d)"
    trap '(( failed )) && echo "kept $OUT" >&2 || rm -rf "$OUT"' EXIT
    KF_OUT="$OUT" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$REPO_ROOT/tests/keyboard-foundation-session.sh" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit 0; }
    (( rc == 0 )) || fail "the nested session ended with $rc"

    reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$OUT/readings" 2> /dev/null; }
    dump() {
        echo "--- readings ---" >&2
        cat -- "$OUT/readings" >&2 2> /dev/null
        echo "--- qs.log ---" >&2
        sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null | grep -vE 'qmlscanner|^\s*$' | tail -25 >&2
    }
    # $1 reading, $2 an extended regex it must match, $3 what it means
    expect() { [[ "$(reading "$1")" =~ $2 ]] || fail "$3: $1 read '$(reading "$1")'"; }
    # every 'plate=' and 'surface=' contrast in a ring reading is 3:1 or more
    contrast() {
        local r p s
        r="$(reading "$1")"
        [[ $r =~ plate=([0-9.]+)\ surface=([0-9.]+) ]] || { fail "$2: $1 read '$r'"; return; }
        p="${BASH_REMATCH[1]}" s="${BASH_REMATCH[2]}"
        awk -v p="$p" -v s="$s" 'BEGIN { exit !(p >= 3 && s >= 3) }' || fail "$2 keeps 3:1 on its plate and its surface: $1 read '$r'"
    }

    ratios() { reading "$1" | grep -oE 'plate=[0-9.]+ surface=[0-9.]+' || echo "?"; }

    # one ring on the focused item, shown, in the colour it should be
    expect_ring() {
        local r
        r="$(reading "$1")"
        [[ $r =~ rings=1\ shown=true\ colour=(#[0-9a-f]{6})\ want=(#[0-9a-f]{6}) ]] && [[ ${BASH_REMATCH[1]} == "${BASH_REMATCH[2]}" ]] \
            || fail "$2: $1 read '$r'"
    }

    [[ -s "$OUT/readings" ]] || { dump; fail "setup: the probe recorded nothing"; exit 1; }

    expect a_focus '^kf-ripple$' "Tab reaches a RippleButton on a theme surface"
    expect_ring a_ring "a RippleButton with the keyboard focus wears the ring in the surface's text colour"
    contrast a_ring "the RippleButton's ring"
    expect a_return '^ripple=1 after=0 ok=0 cancel=0 parent=0$' "Return presses the focused RippleButton once and stops there"
    expect a_kpenter '^ripple=2 after=0 ok=0 cancel=0 parent=0$' "keypad Enter presses it once and stops there"
    expect a_space '^ripple=3 after=0 ok=0 cancel=0 parent=0$' "Space presses it once, as before"
    expect a_text_focus '^kf-text ' "Tab goes on to the text value"
    expect_ring a_text_focus "a text value reached by Tab wears the ring"
    contrast a_text_focus "the text value's ring"
    expect a_tab_leaves '^focus=kf-after text="Sans"$' "Tab leaves a MaterialTextArea and types no tab into it"
    expect a_backtab '^focus=kf-text text="Sans"$' "Shift+Tab leaves the next button back into the field, and nothing is typed"
    expect a_ok_focus '^kf-ok ' "Tab reaches a dialog's DialogButton"
    expect_ring a_ok_focus "a DialogButton with no scheme wears the ring"
    contrast a_ok_focus "the DialogButton's ring"
    expect a_ok_return '^ripple=3 after=0 ok=1 cancel=0 parent=0$' "Return presses the focused DialogButton once and the parent does not act"
    expect a_parent '^ripple=3 after=0 ok=1 cancel=0 parent=1$' "with the focus on the parent itself, Return is still the parent's"
    expect a_click '^focus=kf-text rings=1 shown=false ' "a click into a field focuses it and shows no ring"
    (( failed )) || echo "ok   theme surface: Tab shows the ring on a RippleButton, a text value and a DialogButton ($(reading a_ring | grep -oE 'plate=[0-9.]+ surface=[0-9.]+')); Return, keypad Enter and Space press once and stop at the button; Tab and Shift+Tab leave the field with nothing typed; a click shows no ring"

    expect b_focus '^field:Font family name \(e.g., Google Sans' "the probe focused Settings' Main font value"
    expect b_tab '^focus=field:Font family name rings=1 shown=true ' "Tab leaves Settings' Main font value for the next font field, ring on"
    contrast b_tab "the Settings value's ring"
    expect b_tab_fonts '^\{"mainField":"[^"\\]*","main":"[^"\\]*","numbers":"[^"\\]*"\}$' "no tab typed into Main font or into the config"
    expect b_backtab '^focus=field:Font family name \(e.g., Google Sans' "Shift+Tab goes back to Main font"
    expect b_backtab_fonts '^\{"mainField":"[^"\\]*","main":"[^"\\]*","numbers":"[^"\\]*"\}$' "no tab typed into Numbers font or into the config"
    expect b_file '^clean$' "config.json holds no tab in a font value"
    (( failed )) || echo "ok   Settings: Tab and Shift+Tab move between the Interface page's font values, ring on, no tab in a field or in config.json"

    expect c_group_focus '^nc-group-kfapp$' "Tab reaches the notification group"
    expect c_enter_group '^expanded=true count=3 ' "Enter on the group expands it"
    expect c_clear '^nc-clear-kfapp ' "Tab goes on to the group's clear button"
    expect_ring c_clear "the clear button wears the ring in the panel's text colour"
    contrast c_clear "the clear button's ring"
    expect c_act_focus '^kf one/Act ' "Tab reaches a notice's action"
    expect_ring c_act_focus "the action wears the ring"
    contrast c_act_focus "the action's ring"
    expect c_act '^expanded=true count=2 kf (two|three)\|kf (two|three) action=act$' "Enter runs that action once, and the group stays open"
    expect c_copy_focus '^kf two/content_copy$' "Tab reaches another notice's copy button"
    expect c_space '^expanded=true count=2 ' "Space on a notice's button leaves the group open"
    expect c_delete '^expanded=true count=1 kf three$' "Delete on a notice's button clears that notice, not the group"
    (( failed )) || echo "ok   notification group: Enter on the group expands it; Enter on an action runs it once and the group stays open; Space on a notice's button leaves it open; Delete clears that notice only"

    expect d_binds '^\[\{"locked":true' "Super+Space is bound locked, so the layout switches on the lock screen"
    (( failed )) || echo "ok   Super+Space switches the layout on the lock screen: $(reading d_binds)"

    expect e_clear '^nc-clear-kfapp ' "light: Tab reaches the group's clear button"
    expect e_ripple '^kf-ripple ' "light: Tab reaches the RippleButton"
    expect e_ok '^kf-ok ' "light: Tab reaches the DialogButton"
    expect e_field '^field:Font family name ' "light: Tab leaves Main font for the next font field"
    for k in e_clear e_ripple e_ok e_field; do
        expect_ring "$k" "light: the ring is in the surface's text colour"
        contrast "$k" "light: the ring"
    done
    (( failed )) || echo "ok   light palette: the ring keeps its colour rule and 3:1 on the panel, a theme card, a dialog and Settings"
    echo "     ring contrast with its plate and its surface, dark: $(ratios a_ring) (RippleButton on a card), $(ratios a_text_focus) (text value), $(ratios a_ok_focus) (DialogButton), $(ratios b_tab) (Settings value), $(ratios c_clear) (panel clear button), $(ratios c_act_focus) (notice action)"
    echo "     light: $(ratios e_ripple) (RippleButton on a card), $(ratios e_ok) (DialogButton), $(ratios e_field) (Settings value), $(ratios e_clear) (panel clear button)"

    errors="$(sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null | grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type' | grep -E 'widgets/|probe' | head -5)"
    [[ -z $errors ]] || fail "the shared widgets logged a script error: $errors"
    if [[ -s "$OUT/net.log" ]] && grep -vqE '(^|[^0-9.])127\.0\.0\.1' "$OUT/net.log"; then
        fail "something asked the network: $(tr '\n' ' ' < "$OUT/net.log")"
    fi
    (( failed )) && dump
    exit $failed
fi

# --inner: inside the nested Hyprland; HOME, XDG_*, WAYLAND_DISPLAY and HYPRLAND_INSTANCE_SIGNATURE are the session's
R="$KF_OUT/readings"
note() { printf '%s %s\n' "$1" "$2" >> "$R"; }
mkdir -p "$KF_OUT/shell" "$KF_OUT/bin" "$XDG_CONFIG_HOME/koompi" "$XDG_STATE_HOME/quickshell/user"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}}\n' > "$XDG_CONFIG_HOME/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$KF_OUT/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$KF_OUT/bin/easyeffects"
# nothing may leave the machine: a fetch is written down and refused
for net in curl wget; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexit 7\n' "$KF_OUT/net.log" > "$KF_OUT/bin/$net"
done
chmod +x "$KF_OUT/bin"/*
export PATH="$KF_OUT/bin:$PATH" KOOMPI_SHELLD="$KF_OUT/bin/koompi-shelld"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$KF_OUT/shell/$(basename -- "$entry")"
done
cp "$REPO_ROOT/tests/qml/keyboard_foundation_probe.qml" "$KF_OUT/shell/kf_probe.qml"

cd "$KF_OUT/shell" || exit 1
qs -p kf_probe.qml > "$KF_OUT/qs.log" 2>&1 &
qs_pid=$!
for _ in $(seq 1 80); do qs -p kf_probe.qml ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 4
call() { qs -p kf_probe.qml ipc call "$@" 2> /dev/null; }
keys() { wtype -k Shift_R "$@"; sleep 0.6; }
# Tab until the focus is on $1 (an exact name), at most $2 presses
tab_to() {
    local _
    for _ in $(seq 1 "${2:-12}"); do
        [[ $(call probe focused) == "$1" ]] && return 0
        keys -k Tab
    done
    [[ $(call probe focused) == "$1" ]]
}

# the theme surface: a RippleButton, a text value, a dialog's DialogButtons, under a parent that takes the keys
tab_to kf-ripple 6
note a_focus "$(call probe focused)"
note a_ring "$(call probe ring)"
keys -k Return
note a_return "$(call probe counts)"
keys -k KP_Enter
note a_kpenter "$(call probe counts)"
keys -k space
note a_space "$(call probe counts)"
keys -k Tab
note a_text_focus "$(call probe focused) $(call probe ring)"
keys -k Tab
note a_tab_leaves "focus=$(call probe focused) text=$(call probe text kf-text)"
keys -M shift -k Tab -m shift
note a_backtab "focus=$(call probe focused) text=$(call probe text kf-text)"
tab_to kf-ok 6
note a_ok_focus "$(call probe focused) $(call probe ring)"
keys -k Return
note a_ok_return "$(call probe counts)"
call probe focusHost
keys -k Return
note a_parent "$(call probe counts)"
read -r ox oy < <(hyprctl clients -j | jq -r '.[] | select(.title == "kf-theme") | "\(.at[0]) \(.at[1])"')
read -r mw mh < <(hyprctl monitors -j | jq -r '.[0] | "\(.width) \(.height)"')
read -r tx ty < <(call probe centre kf-text)
python3 "$REPO_ROOT/tests/wl_virtual_click.py" "$mw" "$mh" "$((ox + tx))" "$((oy + ty))" >> "$KF_OUT/click.log" 2>&1
sleep 1
note a_click "focus=$(call probe focused) $(call probe ring)"

# Settings: the Interface page's font values
call probe openSettings
sleep 4
note b_focus "$(call probe focusMainFont)"
keys -k Tab
note b_tab "focus=$(call probe focused) $(call probe ring)"
note b_tab_fonts "$(call probe fonts)"
keys -M shift -k Tab -m shift
note b_backtab "focus=$(call probe focused) $(call probe ring)"
note b_backtab_fonts "$(call probe fonts)"
sleep 1.5
jq -e '[.appearance.fonts // {} | .[] | strings | select(test("\t"))] | length == 0' "$XDG_CONFIG_HOME/koompi/config.json" > /dev/null 2>&1 \
    && note b_file clean || note b_file "$(jq -c '.appearance.fonts' "$XDG_CONFIG_HOME/koompi/config.json" 2>&1)"
call probe closeSettings
sleep 1

# the right panel: a group of three notices from one app, the oldest with an action
timeout 90 notify-send -a kfapp -A act=Act "kf one" "has an action" > "$KF_OUT/action.log" 2>&1 &
sleep 0.5
notify-send -a kfapp "kf two" "plain"
sleep 0.3
notify-send -a kfapp "kf three" "plain"
sleep 1.5
call sidebarRight open
sleep 2.5
tab_to nc-group-kfapp 40
note c_group_focus "$(call probe focused)"
keys -k Return
note c_enter_group "$(call probe group kfapp)"
keys -k Tab
note c_clear "$(call probe focused) $(call probe ring)"
tab_to "kf one/Act" 12
note c_act_focus "$(call probe focused) $(call probe ring)"
keys -k Return
sleep 1
note c_act "$(call probe group kfapp) action=$(tr -d '\n' < "$KF_OUT/action.log")"
tab_to "kf two/content_copy" 50
note c_copy_focus "$(call probe focused)"
keys -k space
note c_space "$(call probe group kfapp)"
keys -k Delete
sleep 1.2
note c_delete "$(call probe group kfapp)"

# the layout switch on the lock screen
note d_binds "$(hyprctl binds -j | jq -c '[.[] | select(.modmask == 64 and (.key | ascii_downcase) == "space") | {locked, description}]')"

# the same rings in the theme's light palette: the panel's clear button, then the theme surface (a click on its margin
# gives it the keys back) and Settings
# as matugen's colors.json template writes it: every key but source_color, which the shell has no colour for (an
# unknown key stops applyColors before it sets darkmode)
call probe light "$(jq -c '.light | del(.source_color)' "$SHELL_ROOT/scripts/colors/palette.json")"
sleep 1.5
tab_to nc-clear-kfapp 40
note e_clear "$(call probe focused) $(call probe ring)"
call sidebarRight close
sleep 1.5
python3 "$REPO_ROOT/tests/wl_virtual_click.py" "$mw" "$mh" "$((ox + 8))" "$((oy + 300))" >> "$KF_OUT/click.log" 2>&1
sleep 0.5
call probe focusHost
tab_to kf-ripple 6
note e_ripple "$(call probe focused) $(call probe ring)"
tab_to kf-ok 6
note e_ok "$(call probe focused) $(call probe ring)"
call probe openSettings
sleep 3
call probe focusMainFont > /dev/null
keys -k Tab
note e_field "$(call probe focused) $(call probe ring)"

kill "$qs_pid" 2> /dev/null
wait "$qs_pid" 2> /dev/null
exit 0
