#!/usr/bin/env bash
# The bar, the apps column's search and the overview by keyboard (job Z1; the founder, 2026-12-05: "everything on this
# desktop must have keyboard shortcuts to all things"). Each part runs the repo's Hyprland config and the whole shell
# nested in a headless KWin: tests/keyboard-bar-session.sh through tests/with-nested-hyprland.sh, with real keys typed
# into the KWin (tests/kwin_fake_keys.py), so Super+Alt+B fires as Hyprland's own bind. It reads back:
#   bar: Super+Alt+B is bound with a description and puts the keys on the bar, on the app's first menu title, with one
#     ring in the bar's text colour; Left and Right walk the items in the order drawn; Enter on the app's name opens
#     its App menu on its first entry, Down walks it, Escape comes back to the name; Down opens a menu title, Right and
#     Left go to the next title and past the first to the App menu; Enter takes an entry, the app hears it and the keys go
#     back to the app; a pinned tray icon's menu by Down, walked, closed and taken by key; the tray's list by Enter,
#     an app's menu beside it by Right, Escape one level at a time, Enter on a row activates the app; Super+Alt+B again and
#     Escape give the keys back; a click on the empty bar closes a tray icon's menu, opened by a right click or by key; the
#     tray's list opened by a click, the pointer still on the bar, hears the keys;
#     Enter on the clock opens the right panel; in light the ring is the light bar's text
#   items: a bar with every item at once (the two microphone lights aside: they need PipeWire); Right stops on each
#     with one ring in the bar's text colour, dark and light, and Enter on each does what its click does; a Kiri
#     dictation is the island's peek and lights nothing on the bar
#   mics: the two microphone lights, lit by stand-ins for Privacy and Audio (no PipeWire, no sound device): Right stops
#     on each with one ring, dark and light; Enter on the muted light unmutes, Enter on the in-use light opens the
#     right panel
#   search: a tap of Super (the real key) opens the apps column and a second closes it, a chord does not; Super+V and
#     Super+. open its clipboard and emoji scopes, switch between them and close on the same chord, the old shortcut
#     and IPC names too; a copied line shows in the clipboard scope and never in a plain query; in the list Right from
#     the field reaches the current row's first action, Tab the next, Left back and past the first to the field; the
#     focused action wears the ring in the row's text colour; Enter runs it; the pointer over another row shows its
#     actions on a lighter plate and is not the keys: Enter still opens the current row; Escape clears, then closes
#   overview: it opens on the focused window, one ring in the theme's text colour; arrows move to the window in that
#     direction, Tab and Shift+Tab in reading order; Delete closes the selected window and the overview stays; Alt+Right
#     and Alt+5 move it to another desk with the keys still on it; Enter focuses it
# KB_SHOTS=<dir> keeps crops of the nested output, dark and light. KB_PARTS="bar search" runs only those parts.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2> /dev/null || { echo "skip: python3 gi not installed, the tray fixtures cannot run"; exit 0; }

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=$((failed + 1)); }
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$OUT/readings" 2> /dev/null | tail -n 1; }
# $1 reading (JSON), $2 a jq test on it, $3 what it means
want() {
    local got
    got="$(reading "$1")"
    jq -e "$2" <<< "${got:-null}" > /dev/null 2>&1 || fail "$3: $1 read '$got'"
}
# $1 reading, $2 an extended regex it must match, $3 what it means
expect() { [[ "$(reading "$1")" =~ $2 ]] || fail "$3: $1 read '$(reading "$1")'"; }
dump() {
    echo "--- readings ($1) ---" >&2
    cat -- "$OUT/readings" >&2 2> /dev/null
    echo "--- qs.log ---" >&2
    sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null | grep -vE 'qmlscanner|^\s*$' | tail -25 >&2
}
# the part's nested session; its readings in $OUT
run_part() {
    OUT="$(mktemp -d)"
    KB_OUT="$OUT" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$REPO_ROOT/tests/keyboard-bar-session.sh" "$1"
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit 0; }
    (( rc == 0 )) || fail "$1: the nested session ended with $rc"
    [[ -s "$OUT/readings" ]] || fail "$1: the session recorded nothing"
}
# a script error in what this job changed, and no fetch
clean_run() {
    local errors
    errors="$(sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null | grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type' | grep -E 'koompi/(bar|overview|launchpad)/' | head -5)"
    [[ -z $errors ]] || fail "$1: the bar, the apps column or the overview logged a script error: $errors"
    if [[ -s "$OUT/net.log" ]] && grep -vqE '(^|[^0-9.])127\.0\.0\.1' "$OUT/net.log"; then
        fail "$1: something asked the network: $(tr '\n' ' ' < "$OUT/net.log")"
    fi
}
finish() {
    clean_run "$1"
    if (( failed > before )); then dump "$1"; echo "kept $OUT" >&2; elif [[ -n ${KB_KEEP:-} ]]; then echo "kept $OUT"; else rm -rf "$OUT"; fi
}
parts="${KB_PARTS:-bar items mics search overview}"

if [[ " $parts " == *" bar "* ]]; then
    before=$failed
    run_part bar
    want b_binds 'map(select(.description | test("Bar"))) | length == 1' "Super+Alt+B is bound once, with a description the cheatsheet lists"
    want b_rest '.on == false' "at rest the bar does not have the keys"
    want b_enter '.on and .focus and .stop == "menu:File" and (.rings | length) == 1 and .rings[0] == .fg' \
        "Super+Alt+B puts the keys on the app's first menu title, one ring in the bar's text colour"
    want b_right '.stop == "menu:Edit" and (.rings | length) == 1' "Right goes to the next item"
    want b_left '.stop == "app"' "Left twice comes back past File to the app's name"
    want b_wrap '.stop == "logo"' "Left from the app's name reaches the logo"
    want b_actions '.on and .app and .chosen == ["About Alpha"]' "Enter on the app's name opens its App menu on its first entry"
    want b_actions_down '.chosen == ["Hide Alpha"]' "Down walks the App menu"
    want b_actions_escape '.on and (.app | not) and .stop == "app" and (.rings | length) == 1' "Escape closes the App menu and the keys come back to the name"
    want b_file '.title == "File" and .chosen == ["New"]' "Down on a menu title opens it on its first entry"
    want b_file_down '.chosen == ["Open"]' "Down walks the app's menu"
    want b_file_right '.title == "Edit" and .chosen == ["Copy"]' "Right goes on to the next title, opened on its first entry"
    want b_edit_left '.title == "File" and .chosen == ["New"]' "Left goes back to the title before"
    want b_file_left '.app and .title == "Alpha"' "Left past the first title opens the App menu"
    want b_left_escape '.on and (.app | not) and .stop == "app"' "Escape from there comes back to the app's name"
    want b_taken '.on == false and .title == ""' "Enter on an entry takes it, closes the menu and gives the keys back"
    expect b_menu_log '^1$' "the app heard Open (activate 12) once"
    expect b_active_taken '^alpha$' "the app's window has the keyboard again"
    want b_tray_stop '.on and .stop == "tray:Fcitx" and (.rings | length) == 1' "Right walks to the pinned tray icon, ring on"
    want b_tray_menu '.appMenu == "trayMenuPin"' "Down opens the icon's menu on its first entry, Pin"
    want b_tray_menu_down '.appMenu == "Show Fcitx"' "Down walks the icon's menu"
    want b_tray_escape '.on and .appMenu == null and .stop == "tray:Fcitx"' "Escape closes the icon's menu and the keys come back to it"
    want b_tray_taken '.on == false and .appMenu == null' "Enter takes the icon's entry and gives the keys back"
    expect b_tray_log 'Fcitx menu clicked 1' "the tray app heard its entry"
    want b_list '.on and .list and .row == "steam" and .part == 0' "Enter on the tray button opens the list on its first row"
    want b_list_menu '.list and .appMenu == "trayMenuPin"' "Right on a row opens the app's menu beside the list, on its first entry"
    want b_list_menu_escape '.list and .appMenu == null' "Escape closes the app's menu and keeps the list"
    want b_list_escape '.on and (.list | not) and .stop == "tray"' "Escape closes the list and the keys come back to the tray button"
    want b_list_taken '.on == false and (.list | not)' "Enter on a row activates the app, closes the list and gives the keys back"
    expect b_list_log 'steam Activate' "the app in the list was activated"
    want b_again_on '.on' "Super+Alt+B again gives the bar the keys"
    want b_again_off '.on == false' "Super+Alt+B once more gives them back"
    want b_escape_off '.on == false' "Escape gives them back"
    expect b_active_back '^alpha$' "the window that had the keyboard has it again"
    want b_click_menu '.on == false and .appMenu != null' "a right click on the pinned tray icon opens its menu"
    want b_click_away '.appMenu == null' "a click on the empty bar closes the icon's menu opened by a click"
    want b_key_menu '.on and .appMenu == "trayMenuPin"' "Down opens the icon's menu by key"
    want b_key_away '.on == false and .appMenu == null' "a click on the empty bar closes the icon's menu opened by key, and the keys go back"
    [[ "$(reading b_click_log)" != *Activate* && "$(reading b_click_log)" != *clicked* ]] || fail "a click on the empty bar reached the tray app: $(reading b_click_log)"
    want b_click_list_held '.list and .focus' "a click opens the tray's list, and the pointer's next move on the bar gives the bar the keyboard"
    want b_click_list '.list and .row == "steam" and .appMenu == "trayMenuPin"' "in the tray's list opened by a click, the pointer still on the bar, Down and Right reach a row and its app's menu"
    want b_click_list_back '.list and .appMenu == null' "Escape closes the app's menu there and keeps the list"
    want b_click_list_gone '.list | not' "Escape once more closes the list"
    expect b_clock '^1 \{"on":false' "End and Enter on the clock open the right panel, which takes the keys"
    want b_light '.on and (.rings | length) == 1 and .rings[0] == .fg' "light: one ring in the bar's text colour"
    [[ "$(reading b_light | jq -r .fg)" != "$(reading b_enter | jq -r .fg)" ]] || fail "light: the bar's text colour did not change with the palette"
    (( failed == before )) && echo "ok   bar: Super+Alt+B gives it the keys on the app's first menu title, ring in the bar's text colour ($(reading b_enter | jq -r .fg) dark, $(reading b_light | jq -r .fg) light); Left and Right walk $(reading b_enter | jq -r '.stops | join(" ")'); the App menu, the app's titles, a pinned icon's menu and the tray's list open, walk and close by key; an entry taken gives the keys back; Super+Alt+B and Escape give them back"
    finish bar
fi

if [[ " $parts " == *" items "* ]]; then
    before=$failed
    run_part items
    # every item in the order drawn, the desks aside (as many as the bar draws)
    full='["logo","app","menu:File","menu:Edit","menu:Window","help","media","timer","tray:Fcitx","tray","mode:modeRecording","mode:modeKeepAwake","mode:modeDoNotDisturb","updates","layout","network","battery","clock"]'
    stops="$(reading i_enter | jq -c '.stops // []')"
    want i_enter ".on and .stop == \"logo\" and ([.stops[] | select(startswith(\"desk:\") | not)] == $full) and ([.stops[] | select(startswith(\"desk:\"))] | length) >= 1" \
        "every item is on the bar at once, in the order drawn"
    want i_walk "map(.stop) == $stops and all(.[]; (.rings | length) == 1 and .rings[0] == .fg)" \
        "Right stops on every item in turn, each with one ring in the bar's text colour"
    expect i_wrapped '^logo$' "Right from the clock comes round to the logo"
    want i_light '.stop == "logo" and (.rings | length) == 1 and .rings[0] == .fg' "light: the ring in the light bar's text colour"
    [[ "$(reading i_light | jq -r .fg)" != "$(reading i_enter | jq -r .fg)" ]] || fail "light: the bar's text colour did not change with the palette"
    expect i_logo '^true$' "Enter on the logo opens the launchpad"
    expect i_logo_closed '^false$' "Escape closes the launchpad"
    want i_window '.app' "Enter on the app's name opens its App menu"
    want i_menu '.title == "File"' "Enter on a menu title opens that menu"
    expect i_media '^media$' "Enter on the track opens the island's media page"
    expect i_desk '^desk:([0-9]+) \1 \{"on":false\}$' "Enter on a desk goes to it, and the keys go with Hyprland's focus"
    expect i_desk_down '^true$' "Down on a desk opens the overview"
    expect i_help '^gone marked$' "Enter on the workspace hint's button dismisses it for good"
    expect i_timer '^timer$' "Enter on the timer opens the island's timer page"
    expect i_tray_icon 'Fcitx Activate' "Enter on a pinned tray icon activates its app"
    want i_tray_list '.list' "Enter on the tray button opens the list"
    expect i_recording '^1 0 out$' "Enter on the recording light stops the recording (record.sh's pkill) and the light goes out"
    expect i_keep_awake '^off out [1-9]' "Enter on keep awake turns it off (its inhibitor was the session's stub)"
    expect i_dnd '^off out$' "Enter on Do Not Disturb turns it off"
    expect i_dictation '^peek out$' "a Kiri dictation is the island's peek, and the bar's dictation light stays out"
    expect i_dictation_gone '^rest out$' "Kiri gone, its peek goes and no light is left"
    want i_updates '.updates' "Enter on the updates badge opens its card"
    want i_updates_closed '.updates | not' "Escape closes the updates card"
    want i_layout '.before != .after' "Enter on the layout switches to the next one"
    for name in network battery clock; do
        expect "i_$name" '^1 \{"on":false\}$' "Enter on the $name opens the right panel, which takes the keys"
    done
    (( failed == before )) && echo "ok   items: a full bar's $(jq length <<< "$stops") stops ($(jq -r 'join(" ")' <<< "$stops")) each take one ring in the bar's text colour, dark and light; Enter on each does its click: the launchpad, the window's and the app's menus, the media page, the desk (Down: the overview), the hint dismissed, the timer page, the tray app and list, recording, keep awake and Do Not Disturb off, a dictation in the island and not on the bar, the updates card, the next layout, the right panel from the network, the battery and the clock"
    finish items
fi

if [[ " $parts " == *" mics "* ]]; then
    before=$failed
    run_part mics
    expect m_stub '^1$' "setup: the stand-in Audio has its own default source"
    expect m_lit '^true true \[.*"mode:modeMicInUse","mode:modeMicMuted"' "both microphone lights show, in-use then muted, and are stops on the bar"
    for name in modeMicInUse modeMicMuted; do
        want "m_stop_$name" ".stop == \"mode:$name\" and (.rings | length) == 1 and .rings[0] == .fg" \
            "Right stops on the $name light with one ring in the bar's text colour"
    done
    want m_light '.stop == "mode:modeMicInUse" and (.rings | length) == 1 and .rings[0] == .fg' "light: the ring in the light bar's text colour"
    [[ "$(reading m_light | jq -r .fg)" != "$(reading m_stop_modeMicInUse | jq -r .fg)" ]] || fail "light: the bar's text colour did not change with the palette"
    expect m_muted '^true false out$' "Enter on the muted light unmutes the microphone and the light goes out"
    expect m_in_use '^1 \{"on":false\} lit$' "Enter on the in-use light opens the right panel, which takes the keys, and the light stays"
    (( failed == before )) && echo "ok   mics: both microphone lights are stops with one ring in the bar's text colour, dark and light; Enter unmutes, Enter opens the right panel"
    finish mics
fi

if [[ " $parts " == *" search "* ]]; then
    before=$failed
    run_part search
    only='\["quickshell:launchpad"\]'
    expect t_tap "^true grid \[\] $only\$" "a tap of Super opens the apps column on its grid, and no other search layer"
    want t_tap_keys '.mode == "grid" and .field' "the tap leaves the keys in the column's field"
    expect t_tap_again '^false [a-z]* \[\] \[\]$' "a second tap of Super closes the column, its layer gone"
    expect t_chord '^false ' "Super+Tab, a chord, does not open the column when Super is let go"
    expect t_clip '^true list \[;\]$' "Super+V opens the column on the clipboard scope"
    want t_clip_rows 'index("zebrafinch-secret-pass") != null' "the clipboard scope lists what was copied"
    expect t_clip_emoji '^true emoji \[:\]$' "Super+. from the clipboard scope switches to the emoji scope in place"
    expect t_emoji_again '^false ' "Super+. again closes the column"
    expect t_clip_again '^false ' "Super+V again closes the column"
    expect t_alias_searchToggle '^true grid \[\]$' "the old searchToggle shortcut opens the column"
    expect t_alias_searchToggle_again '^false ' "the old searchToggle shortcut closes the column"
    expect t_alias_overviewClipboardToggle '^true list \[;\]$' "the old overviewClipboardToggle shortcut opens the clipboard scope"
    expect t_alias_overviewClipboardToggle_again '^false ' "the old overviewClipboardToggle shortcut closes it"
    expect t_alias_overviewEmojiToggle '^true emoji \[:\]$' "the old overviewEmojiToggle shortcut opens the emoji scope"
    expect t_alias_overviewEmojiToggle_again '^false ' "the old overviewEmojiToggle shortcut closes it"
    expect t_ipc_search '^true grid \[\]$' "the old IPC target search toggle opens the column"
    expect t_ipc_search_close '^false ' "the old IPC target search close closes it"
    probe='.rows[] | select(. != null and .name == "Zebrafinch Probe")'
    want s_typed "([.rows[] | select(. != null)] | length) >= 2 and .mode == \"list\" and .field and .rows[.current].name == \"Zebrafinch Probe\" and .rows[.current].actions == 2 and .rows[.current].ring" \
        "typed after a tap of Super, the result with two actions is current under the ring, its two actions shown, the keys still in the field"
    want s_secret 'length == 0' "a copied line never shows in a query without the clipboard's sigil"
    want s_right "($probe | .selected and .focus.action == \"New Window\" and .focus.ring and .focus.colour == .text)" \
        "Right from the field reaches the first action, ring in the row's text colour"
    want s_tab "($probe | .focus.action == \"Private Mode\" and .focus.ring)" "Tab goes on to the next action"
    want s_left "($probe | .focus.action == \"New Window\")" "Left goes back one action"
    want s_row ".field and ($probe | .selected and .focus == null)" "Left from the first action comes back to the field, the row still current"
    expect s_launched '^--registered --id zebrafinch-probe(\.desktop)? -- true private\|$' "Enter on the focused action runs that action, once"
    expect s_closed '^false ' "running an action closes the column"
    other="$(reading s_hover_row)"
    [[ -n $other ]] || fail "no second row to point at"
    want s_hover "(.rows[] | select(. != null and .name == \"$other\") | .pointed and (.selected | not) and .actions == 1) and .rows[.current].name == \"Zebrafinch Probe\" and ($probe | .selected and (.pointed | not))" \
        "the pointer over another row shows its action and is not the keys"
    expect s_hover_enter '^--registered --id zebrafinch-probe(\.desktop)? -- true\|$' "Enter with the pointer over another row still opens the current one"
    [[ "$(reading s_hover_enter)" != *notes* ]] || fail "Enter opened the row under the pointer: $(reading s_hover_enter)"
    expect s_escape_1 '^true grid \[\]$' "Escape with a query clears it and the grid is back"
    expect s_escape_2 '^false ' "a second Escape closes the column"
    want s_light "($probe | .focus.action == \"New Window\" and .focus.ring and .focus.colour == .text)" "light: the action's ring is in the row's text colour"
    (( failed == before )) && echo "ok   search: a tap of Super opens and closes the apps column and a chord does not; Super+V and Super+. open, switch and close its scopes, the old shortcut and IPC names too; a copied line shows only in the clipboard scope; Right and Tab reach the current row's actions, ring in the row's text colour; Enter runs the focused one; Left comes back to the field; the pointer shows another row's action and is not the keys; Escape clears, then closes"
    finish search
fi

if [[ " $parts " == *" overview "* ]]; then
    before=$failed
    run_part overview
    expect o_open '^alpha \{"count":1,"colour":"(#[0-9a-f]+)","fg":"\1"\}$' "the overview opens on the focused window, one ring in the theme's text colour"
    # desk 1 as Hyprland tiled it: alpha on the left, the other two stacked on the right
    top="$(reading o_layout | jq -r '[.[] | select(.ws == 1 and .class != "alpha")] | min_by(.at[1]) | .class')"
    low="$(reading o_layout | jq -r '[.[] | select(.ws == 1 and .class != "alpha")] | max_by(.at[1]) | .class')"
    [[ -n $top && -n $low && $top != "$low" ]] || fail "setup: desk 1 is not alpha beside two stacked windows: $(reading o_layout)"
    expect o_right "^$top$" "Right goes to the window to the right, the upper of two"
    expect o_down "^$low$" "Down goes to the window below"
    expect o_up "^$top$" "Up goes back up"
    expect o_left '^alpha$' "Left goes to the window to the left"
    expect o_tab "^$top$" "Tab goes on in reading order"
    expect o_backtab '^alpha$' "Shift+Tab goes back"
    others="$(jq -cn --arg low "$low" '["alpha", "bravo", "charlie", "delta"] | map(select(. != $low))' | sed 's/[][]/\\&/g')"
    expect o_delete "^$low $others [^ ]+ open=yes$" "Delete closes the selected window, the keys go on and the overview stays"
    expect o_alt_right '^alpha 2 alpha$' "Alt+Right moves the selected window to the desk after its own, the keys still on it"
    expect o_alt_digit '^alpha 5 alpha$' "Alt+5 moves it to desk 5, the keys still on it"
    expect o_enter '^alpha alpha 5$' "Enter focuses the selected window on its desk"
    expect o_light '^[^ ]+ \{"count":1,"colour":"(#[0-9a-f]+)","fg":"\1"\}$' "light: one ring in the theme's text colour"
    (( failed == before )) && echo "ok   overview: opens on the focused window with the ring; arrows move by direction, Tab in reading order; Delete closes; Alt+Right and Alt+5 move the window to another desk; Enter focuses it"
    finish overview
fi
(( failed == 0 ))
