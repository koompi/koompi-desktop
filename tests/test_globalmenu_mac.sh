#!/usr/bin/env bash
# Every app gets a Mac menubar in the bar (job G1; the founder, 2026-12-12: "it should be like MacOS ... use our style").
# The repo's Hyprland config, the whole shell and the real global menu daemon (built here, from globalmenu/) run nested
# in a headless KWin through tests/with-nested-hyprland.sh, with real kitty and Dolphin windows and real keys typed into
# the KWin (tests/kwin_fake_keys.py). It reads the bar's own report (`qs ipc call bar keys`) and hyprctl:
#   kitty, which exports no menu, reads [Kitty, File, Edit, View, Window, Help] (job G5): the bold name is the App menu,
#     and every menu is ours. A terminal's Edit is Copy and Paste alone, Ctrl+Shift ones; Paste sends its chord (a line
#     copied lands in what kitty runs), View's Zoom In sends kitty's own (its rows change), Help opens the cheatsheet
#   a GTK window with a desktop entry and no menu gets Undo, Cut and Select All too, and Select All sends it Ctrl+A;
#     File's Close Window closes it; maximized, its Window menu does not check Fullscreen
#   a window of class herdr-app with no desktop entry reads [Herdr App, File, ...], no New Window, and Ctrl+= zoom
#   a click on the name opens the App menu: About Kitty, Hide Kitty, Quit Kitty, Quit last after a separator
#   the Window menu: Fullscreen, Float, Pin above others, Move to workspace, Close, then the app's windows by title with
#     the focused one checked; taking another focuses it; Move to workspace and a desk moves the window there
#   About opens the app's card, Escape closes it and the keys come back to the name
#   Quit from the App menu closes every window of the app
#   Dolphin reads its own titles, File first, and one Window title, just before its Help
#   a second output's bar shows the focused app's titles too, dimmer than the focused output's (read off the pixels of
#     the titles' strip on each, dark: no IPC reaches the other bar)
# GM_SHOTS=<dir> keeps shots of the bar and each menu, dark and light, and of both outputs.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

if [[ ${1:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty dolphin python3 wl-copy; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the bar's menus not run"; exit 0; }
    done
    python3 -I -c 'import gi; gi.require_version("Gtk", "4.0")' 2> /dev/null || { echo "skip: python3 gi with GTK 4 not installed"; exit 0; }
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    GM_DAEMON="$REPO_ROOT/globalmenu/target/release/koompi-global-menu-daemon"
    if command -v cargo > /dev/null 2>&1; then
        ( cd "$REPO_ROOT/globalmenu" && cargo build --release --quiet -p koompi-globalmenu-daemon ) || { echo "FAIL: the daemon did not build" >&2; exit 1; }
    fi
    [[ -x $GM_DAEMON ]] || { echo "skip: no cargo and no built daemon at $GM_DAEMON"; exit 0; }
    export GM_DAEMON
    core=()
    command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
    "${core[@]}" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }
want() { if jq -e "$2" <<< "$3" > /dev/null 2>&1; then echo "ok   $1"; else fail "$1: $3"; fi; }

LOG="$HOME/qs.log"
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user/generated" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
touch "$HOME/.zshrc"
printf '{"windows": {"workspaceHelp": false}}\n' > "$HOME/.config/koompi/config.json"
palette() { jq -c ".$1 | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$XDG_STATE_HOME/quickshell/user/generated/colors.json"; }
palette dark
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
for net in curl wget; do printf '#!/usr/bin/env bash\nexit 7\n' > "$HOME/stubs/$net"; done
# the compositor's state as koompi-shelld publishes it (shell-services/shelld/PROTOCOL.md), from hyprctl
cat > "$HOME/stubs/koompi-shelld" << 'SH'
#!/usr/bin/env bash
printf '{"type":"hello","protocol":1}\n'
while sleep 0.3; do
    printf '{"type":"state","service":"hyprland","state":{"connected":true,"windows":%s,"workspaces":%s,"workspaces_numbered":%s,"active_workspace":%s,"active_window":%s,"monitors":%s,"layers":{}}}\n' \
        "$(hyprctl clients -j | jq -c .)" "$(hyprctl workspaces -j | jq -c .)" \
        "$(hyprctl workspaces -j | jq -c '[.[] | select(.id >= 1 and .id <= 100)]')" \
        "$(hyprctl activeworkspace -j | jq -c .)" "$(hyprctl activewindow -j | jq -c 'if .address then . else null end')" \
        "$(hyprctl monitors -j | jq -c .)" || exit 0
done
SH
chmod +x "$HOME/stubs"/*
# a GTK window with a desktop entry and no menubar, which writes down every key it is sent
mkdir -p "$HOME/.local/share/applications"
cat > "$HOME/plain-probe.py" << 'PY'
import sys, gi
gi.require_version("Gtk", "4.0")
from gi.repository import Gdk, Gio, Gtk
def key(_c, keyval, _code, state):
    mods = [m for m, mask in (("ctrl", Gdk.ModifierType.CONTROL_MASK), ("shift", Gdk.ModifierType.SHIFT_MASK)) if state & mask]
    with open(sys.argv[1], "a") as f:
        f.write("+".join(mods + [(Gdk.keyval_name(keyval) or "?").lower()]) + "\n")
    return True
def activate(app):
    win = Gtk.Window(title="Plain probe")
    app.add_window(win)
    keys = Gtk.EventControllerKey(propagation_phase=Gtk.PropagationPhase.CAPTURE)
    keys.connect("key-pressed", key)
    win.add_controller(keys)
    win.present()
app = Gtk.Application(application_id="org.koompi.PlainProbe", flags=Gio.ApplicationFlags.NON_UNIQUE)
app.connect("activate", activate)
app.run([])
PY
printf '[Desktop Entry]\nType=Application\nName=Plain Probe\nExec=python3 -I %s/plain-probe.py %s/probe-keys\nCategories=Utility;\n' "$HOME" "$HOME" \
    > "$HOME/.local/share/applications/org.koompi.PlainProbe.desktop"
# what kitty runs: the 18 bytes pasted to $2 (kitty pastes no newline), then the tty's size to $1 at every resize
cat > "$HOME/kitty-probe.sh" << 'SH'
stty -icanon; head -c 18 > "$2"; stty size > "$1"; trap 'stty size >> "$1"' WINCH; while :; do sleep 0.2; done
SH
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld" KOOMPI_GLOBAL_MENU_DAEMON="$GM_DAEMON"

QS="" WLCOPY=""
cleanup() {
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    sleep 1
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
    [[ -n $WLCOPY ]] && kill "$WLCOPY" 2> /dev/null
    hyprctl output remove HEADLESS-2 > /dev/null 2>&1
}
trap cleanup EXIT

hl() { hyprctl dispatch "$1" > /dev/null 2>&1; }
await() { local i; for ((i = 0; i < 60; i++)); do "$@" && return 0; sleep 0.25; done; return 1; }
active_class() { hyprctl activewindow -j | jq -r '.class // ""'; }
active_title() { hyprctl activewindow -j | jq -r '.title // ""'; }
class_count() { hyprctl clients -j | jq --arg c "$1" '[.[] | select(.class == $c)] | length'; }
is_active() { [[ $(active_class) == "$1" ]]; }
title_is() { [[ $(active_title) == "$1" ]]; }
# focus the window titled $1, as the Window menu does, by its address
focus_title() {
    hl "hl.dsp.focus({ window = \"address:$(hyprctl clients -j | jq -r --arg t "$1" '.[] | select(.title == $t) | .address')\" })"
    await title_is "$1" || fail "could not focus '$1': '$(active_title)' has the focus"
}
count_is() { [[ $(class_count "$1") == "$2" ]]; }
kk() { local chord; for chord in "$@"; do python3 -I "$REPO_ROOT/tests/kwin_fake_keys.py" "$chord" 2>> "$HOME/keys.err"; sleep 0.6; done; }
bk() { qs -c koompi ipc call bar keys 2> /dev/null; }
titles_are() { [[ $(bk | jq -c '.titles') == "$1" ]]; }
titles_have() { bk | jq -e --arg t "$1" '.titles | index($t)' > /dev/null; }
read -r MW MH < <(hyprctl monitors -j | jq -r '.[0] | "\(.width) \(.height)"')
shot() {
    [[ -n ${GM_SHOTS:-} ]] || return 0
    mkdir -p "$GM_SHOTS"
    grim -g "$2" "$GM_SHOTS/$1.png" 2>> "$HOME/grim.err"
}
# the pointer to x y of the first output, then a left click (tests/wl_virtual_pointer.py's wire)
click() {
    python3 -I - "$REPO_ROOT/tests" "$MW" "$MH" "$1" "$2" >> "$HOME/pointer.log" 2>&1 << 'PY'
import os, struct, sys, time
sys.path.insert(0, sys.argv[1])
from wl_virtual_pointer import Wire, create_pointer
width, height, x, y = (int(v) for v in sys.argv[2:6])
if os.path.realpath(os.environ["XDG_RUNTIME_DIR"]) == os.path.realpath(os.path.join("/run", "user", str(os.getuid()))):
    sys.exit("refusing to give the logged-in session a second pointer")
now = lambda: int(time.monotonic() * 1000) & 0xFFFFFFFF
wire = Wire(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
pointer = create_pointer(wire)
for dx in (0, 1):
    wire.request(pointer, 1, struct.pack("<IIIII", now(), x + dx, y, width, height)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.4)
for state in (1, 0):
    wire.request(pointer, 2, struct.pack("<III", now(), 0x110, state)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.05)
PY
    sleep 0.8
}
# Down (or Up) in the open menu until the chosen path is $1, at most 8 presses
choose() { local _; for _ in $(seq 1 8); do [[ $(bk | jq -c .chosen) == "$1" ]] && return 0; kk "${2:-down}"; done; [[ $(bk | jq -c .chosen) == "$1" ]]; }
# Super+Alt+B, Right on to the title $1, and Enter
open_title() { local _; kk super+alt+b; for _ in $(seq 1 10); do [[ $(bk | jq -r .stop) == "menu:$1" ]] && break; kk right; done; kk enter; }
plain() { printf '["%s","File","Edit","View","Window","Help"]' "$1"; }
has_line() { [[ -s $1 ]] && grep -qx -- "$2" "$1"; }
size_moved() { [[ -s $1 && $(wc -l < "$1") -ge 2 && $(head -1 "$1") != "$(tail -1 "$1")" ]]; }
layer_up() { hyprctl layers -j | jq -e --arg n "$1" '[.. | objects | select(.namespace? == $n)] | length > 0' > /dev/null; }

qs -c koompi >> "$LOG" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 3

# ------------------------------------------------------------------------------ a GTK app with no menu: the plain menus
hl "hl.dsp.exec_cmd(\"python3 -I $HOME/plain-probe.py $HOME/probe-keys\")"
await is_active org.koompi.PlainProbe
await titles_are "$(plain PlainProbe)"
want "a GTK window that exports nothing reads its name, File, Edit, View, Window, Help" ".titles == $(plain PlainProbe)" "$(bk)"
open_title Edit
r="$(bk)"
want "its Edit is a Mac's: Undo, Cut, Copy, Paste, Select All, Ctrl ones" \
    '.title == "Edit" and .entries == ["Undo","-","Cut","Copy","Paste","Select All"] and .shortcuts == ["Ctrl+Z","-","Ctrl+X","Ctrl+C","Ctrl+V","Ctrl+A"]' "$r"
shot probe-edit-menu-dark "0,0 900x300"
choose '["Select All"]'
kk enter
await has_line "$HOME/probe-keys" ctrl+a
has_line "$HOME/probe-keys" ctrl+a && echo "ok   Select All sends the window Ctrl+A" || fail "Select All: the window got '$(tr '\n' ' ' < "$HOME/probe-keys" 2> /dev/null)'"
hl 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })'
open_title Window
want "maximized (Super+D) is not Fullscreen: the Window menu leaves it unchecked" '.checked == ["Plain probe"]' "$(bk)"
kk escape escape
open_title File
want "its File: New Window, then Close Window on Super+Q" '.entries == ["New Window","Close Window"] and .shortcuts == ["","Super+Q"]' "$(bk)"
choose '["Close Window"]'
kk enter
await count_is org.koompi.PlainProbe 0
[[ $(class_count org.koompi.PlainProbe) == 0 ]] && echo "ok   Close Window closes it" || fail "Close Window left the probe open"

# ------------------------------------------------------------------------------------------- kitty: no menu of its own
hl 'hl.dsp.exec_cmd("kitty -o confirm_os_window_close=0 --title one")'
await is_active kitty
await titles_are "$(plain Kitty)"
want "kitty, which exports nothing, reads Kitty, File, Edit, View, Window, Help" ".titles == $(plain Kitty) and (.dimmed | not)" "$(bk)"
shot kitty-dark "0,0 900x60"

click 70 16
r="$(bk)"
want "a click on the name opens the App menu: About, Hide, Quit last after a separator" \
    '.app and .title == "Kitty" and .entries == ["About Kitty","-","Hide Kitty","-","Quit Kitty"]' "$r"
shot kitty-app-menu-dark "0,0 900x300"
click 70 16
want "a second click on the name closes it" '(.app | not) and .title == ""' "$(bk)"

hl 'hl.dsp.exec_cmd("kitty -o confirm_os_window_close=0 --title two")'
await count_is kitty 2
focus_title two
sleep 1
kk super+alt+b
want "Super+Alt+B puts the keys on the first menu title, which is File" '.on and .stop == "menu:File"' "$(bk)"
kk escape
open_title Window
# Super+Alt+B can hand Hyprland's focus to the window under the pointer; the menu is for whichever has it
mine="$(active_title)"
other=one
[[ $mine == one ]] && other=two
r="$(bk)"
want "the Window menu: the window's actions, a separator, then the app's windows by title, the focused one ($mine) checked" \
    '.title == "Window" and .entries == ["Fullscreen","Float","Pin above others","Move to workspace","Close","-","one","two"] and .checked == ["'"$mine"'"] and .chosen == ["Fullscreen"]' "$r"
shot kitty-window-menu-dark "0,0 900x420"
choose "[\"$other\"]" up
kk enter
await title_is "$other"
[[ $(active_title) == "$other" ]] && echo "ok   taking another window in the list focuses it" || fail "taking '$other' left '$(active_title)' focused"

open_title Window
mover="$(active_title)"
choose '["Move to workspace"]'
kk right
want "Right opens Move to workspace on the first desk it can go to" '.chosen == ["Move to workspace","Workspace 2"]' "$(bk)"
shot kitty-move-dark "0,0 900x420"
kk enter
sleep 0.5
moved="$(hyprctl clients -j | jq -r '[.[] | select(.workspace.id == 2) | .title] | join(",")')"
[[ $moved == "$mover" ]] && echo "ok   Move to workspace and Workspace 2 move the window there" || fail "workspace 2 holds '$moved', not '$mover'"

stays=one
[[ $mover == one ]] && stays=two
focus_title "$stays"
kk super+alt+b left
want "Left from the first title is the app's name" '.stop == "app"' "$(bk)"
kk enter
want "Enter on the name opens the App menu on About" '.app and .chosen == ["About Kitty"]' "$(bk)"
kk enter
sleep 1
r="$(bk)"
want "About opens the app's card: its own name and the package's version" '.about.name == "kitty" and (.about.version | test("^[0-9]")) and (.app | not)' "$r"
shot kitty-about-dark "0,0 900x420"
palette light
sleep 2.5
shot kitty-about-light "0,0 900x420"
kk escape
want "Escape closes the card and the keys come back to the name" '.about == null and .on and .stop == "app"' "$(bk)"
shot kitty-light "0,0 900x60"
kk enter
shot kitty-app-menu-light "0,0 900x300"
for menu in file edit view window help; do kk right; shot "kitty-$menu-menu-light" "0,0 900x420"; done
kk left left left left left
choose '["Quit Kitty"]' up
kk enter
await count_is kitty 0
n="$(class_count kitty)"
[[ $n == 0 ]] && echo "ok   Quit Kitty closes every window of the app, on every desk" || fail "Quit Kitty left $n kitty windows"
palette dark
hl 'hl.dsp.focus({ workspace = 1 })'

# --------------------------------------------- kitty's plain menus send its chords; a long title is not cut to the name
long_title="Toursanak: weekly plan for the KOOMPI desktop launch"
hl "hl.dsp.exec_cmd(\"kitty -o confirm_os_window_close=0 --title '$long_title' sh $HOME/kitty-probe.sh $HOME/kitty-size $HOME/kitty-pasted\")"
await is_active kitty
await titles_are "$(plain Kitty)"
r="$(bk)"
want "a long window title runs on under the menu titles, whole, not cut to the name's width" \
    '.windowTitle.text == "'"$long_title"'" and (.windowTitle.cut | not) and .windowTitle.width > 200' "$r"
shot kitty-long-title-dark "0,0 900x60"
printf koompi-paste-probe | wl-copy --foreground &
WLCOPY=$!
open_title Edit
r="$(bk)"
want "a terminal's Edit is Copy and Paste alone, on Ctrl+Shift" '.title == "Edit" and .entries == ["Copy","Paste"] and .shortcuts == ["Ctrl+Shift+C","Ctrl+Shift+V"]' "$r"
shot kitty-edit-menu-dark "0,0 900x300"
choose '["Paste"]'
kk enter
await has_line "$HOME/kitty-pasted" koompi-paste-probe
has_line "$HOME/kitty-pasted" koompi-paste-probe && echo "ok   Paste pastes the clipboard into kitty" || fail "Paste: kitty's program read '$(cat "$HOME/kitty-pasted" 2> /dev/null)'"
open_title View
r="$(bk)"
want "View: Zoom In, Zoom Out, Actual Size, on kitty's own chords" \
    '.entries == ["Zoom In","Zoom Out","Actual Size"] and .shortcuts == ["Ctrl+Shift+=","Ctrl+Shift+-","Ctrl+Shift+Backspace"]' "$r"
shot kitty-view-menu-dark "0,0 900x300"
kk enter
await size_moved "$HOME/kitty-size"
size_moved "$HOME/kitty-size" && echo "ok   Zoom In zooms kitty: its rows and columns went $(head -1 "$HOME/kitty-size") to $(tail -1 "$HOME/kitty-size")" \
    || fail "Zoom In left kitty's size at '$(tr '\n' ' ' < "$HOME/kitty-size" 2> /dev/null)'"
open_title File
want "File: New Window and Close Window" '.entries == ["New Window","Close Window"]' "$(bk)"
shot kitty-file-menu-dark "0,0 900x300"
kk escape escape
open_title Help
want "Help: Keyboard Shortcuts on Super+/" '.entries == ["Keyboard Shortcuts"] and .shortcuts == ["Super+/"]' "$(bk)"
shot kitty-help-menu-dark "0,0 900x300"
kk enter
await layer_up quickshell:cheatsheet
layer_up quickshell:cheatsheet && echo "ok   Keyboard Shortcuts opens the cheatsheet" || fail "Keyboard Shortcuts: no cheatsheet layer"
qs -c koompi ipc call cheatsheet close > /dev/null 2>&1
hl "hl.dsp.window.close({ window = \"address:$(hyprctl activewindow -j | jq -r .address)\" })"
await count_is kitty 0

# ---------------------------------------------------------------- herdr: a terminal by its class, with no desktop entry
hl 'hl.dsp.exec_cmd("kitty -o confirm_os_window_close=0 --class herdr-app --title Herdr")'
await is_active herdr-app
await titles_are "$(plain "Herdr App")"
want "a herdr-app window reads Herdr App, File, Edit, View, Window, Help" ".titles == $(plain "Herdr App")" "$(bk)"
shot herdr-dark "0,0 900x60"
open_title File
want "with no desktop entry File has no New Window" '.entries == ["Close Window"]' "$(bk)"
kk right
want "herdr's Edit is a terminal's" '.entries == ["Copy","Paste"] and .shortcuts == ["Ctrl+Shift+C","Ctrl+Shift+V"]' "$(bk)"
kk right
want "herdr zooms on Ctrl+=, Ctrl+-, Ctrl+0" '.shortcuts == ["Ctrl+=","Ctrl+-","Ctrl+0"]' "$(bk)"
shot herdr-view-menu-dark "0,0 900x300"
kk escape escape
hl "hl.dsp.window.close({ window = \"address:$(hyprctl activewindow -j | jq -r .address)\" })"
await count_is herdr-app 0

# ---------------------------------------------------------------------------------------- Dolphin: its own menus too
hl 'hl.dsp.exec_cmd("env QT_QPA_PLATFORM=wayland dolphin")'
await is_active org.kde.dolphin
for _ in 1 2 3; do await titles_have File && break; done
r="$(bk)"
want "Dolphin reads its own titles, no second File, and one Window title, just before Help" \
    '.titles[0] == "Dolphin" and .titles[1] == "File" and ([.titles[] | select(. == "Window" or . == "File")] | length) == 2 and (.titles | index("Window")) == (.titles | index("Help")) - 1 and .titles[-1] == "Help"' "$r"
echo "     dolphin: $(jq -c .titles <<< "$r")"
shot dolphin-dark "0,0 900x60"
kk super+alt+b
for _ in $(seq 1 10); do [[ $(bk | jq -r .stop) == menu:Window ]] && break; kk right; done
kk enter
want "Dolphin's Window menu is ours, its window listed by the title the bar shows, and checked" '.title == "Window" and .entries[0] == "Fullscreen" and .checked == ["Home"]' "$(bk)"
shot dolphin-window-menu-dark "0,0 900x420"
kk right
want "Right from Window goes on to Help, the app's own" '.title == "Help"' "$(bk)"
kk escape escape
click 70 16
shot dolphin-app-menu-dark "0,0 900x300"
click 70 16

# ---------------------------------------------------------------------------------------------------- two outputs
a="$(hyprctl -j monitors | jq -r '.[0].name')"
hyprctl output create headless HEADLESS-2 > /dev/null
for _ in $(seq 1 30); do (( $(hyprctl -j monitors | jq length) >= 2 )) && break; sleep 0.2; done
if hyprctl -j monitors | jq -e 'any(.[]; .name == "HEADLESS-2")' > /dev/null; then
    hl "hl.dsp.focus({ monitor = \"$a\" })"
    hl 'hl.dsp.focus({ window = "class:org.kde.dolphin" })'
    sleep 3
    want "with a second output the focused bar still reads Dolphin's row, not dimmed" '.titles[0] == "Dolphin" and (.dimmed | not)' "$(bk)"
    read -r bx by < <(hyprctl -j monitors | jq -r '.[] | select(.name == "HEADLESS-2") | "\(.x) \(.y)"')
    shot outputs-first-dark "0,0 900x60"
    shot outputs-second-dark "$bx,$by 900x60"
    # the brightest pixel of the titles' strip, right of the name: File to Help
    strip() { grim -g "$(( $1 + 125 )),$(( $2 + 4 )) 400x20" - 2> /dev/null | magick - -colorspace Gray -format '%[max]' info: 2> /dev/null; }
    if command -v grim > /dev/null && command -v magick > /dev/null; then
        first="$(strip 0 0)" second="$(strip "$bx" "$by")"
        if awk -v a="${first:-0}" -v b="${second:-0}" 'BEGIN { exit !(b > 20000 && b < a - 4000) }'; then
            echo "ok   the second output's bar shows the focused app's titles, dimmed ($second against $first)"
        else
            fail "the second output's titles strip peaks at '$second' against the focused output's '$first': not there, or not dimmed"
        fi
    fi
    palette light
    sleep 2.5
    shot outputs-first-light "0,0 900x60"
    shot outputs-second-light "$bx,$by 900x60"
    shot dolphin-light "0,0 900x60"
    kk super+alt+b
    for _ in $(seq 1 10); do [[ $(bk | jq -r .stop) == menu:Window ]] && break; kk right; done
    kk enter
    shot dolphin-window-menu-light "0,0 900x420"
    kk escape escape
else
    fail "the nested Hyprland gave no second output: $(hyprctl -j monitors | jq -c 'map(.name)')"
fi

errors="$(sed 's/\x1b\[[0-9;]*m//g' "$LOG" | grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type|is not defined|is not installed' | grep -E 'koompi/bar/' | head -5)"
[[ -z $errors ]] && echo "ok   no script error in the bar" || fail "the bar logged a script error: $errors"
[[ -n ${GM_SHOTS:-} ]] && cp "$LOG" "$GM_SHOTS/qs.log"
(( failed == 0 )) || exit 1
echo "ok"
