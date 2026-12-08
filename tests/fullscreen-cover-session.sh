#!/usr/bin/env bash
# A fullscreen window over the bar, and what hangs from the bar: tests/test_fullscreen_cover.sh's session. The repo's
# Hyprland config and shell run nested in a headless KWin (tests/with-nested-hyprland.sh), with a second, headless
# output. Every window here is a kitty painted magenta, and the fullscreen kinds are the binds' own dispatches
# (keybinds.lua: Super+F fullscreen, Super+D maximized, Super+Alt+F client-only).
# Static: the island, the apps column, the right panel, the screen corners and the wallpaper each ask FullscreenCover,
# and nothing in the shell keeps a copy of the check.
# Covered (a fullscreen window over the bar on that output): no island layer there, so no tab and no input region of
# its own; the tab's box is the window's magenta in a shot; a click where the tab would be is not the island's; a peek
# comes out at the output's top edge, detached; the apps column and the right panel open at that edge, floating; no
# screen corner and no wallpaper layer there (they ask the same check).
# Not covered: the four corners and the wallpaper drawn; the tab hangs from the bar's lower edge; a peek grows from it
# there; the apps column and the right panel open at that edge, attached. The cases:
#   covered: fullscreen in the output's workspace (Wayland; XWayland when the session has it); fullscreen in the special
#     workspace shown over it, as Super+T shows Telegram (Wayland; XWayland), and again after it is hidden and shown
#   not covered: at start; maximized; client-only fullscreen; a fullscreen window on the other output; the special
#     workspace hidden again with its window still fullscreen; the fullscreen window closed, in the workspace and in the
#     special workspace
# The nested session runs under prlimit --core=1, so a shell that crashes here never reaches systemd-coredump or the live
# desktop's crash toast. FULLSCREEN_SHOTS=<dir> keeps a crop of the tab's place in each covered case.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

if [[ ${1:-} != --inner ]]; then
    static=0
    for reader in island/Island.qml launchpad/LaunchpadWindow.qml sidebarRight/SidebarRightWindow.qml screenCorners/ScreenCorners.qml background/Background.qml; do
        grep -q 'FullscreenCover\.covers(' "$SHELL_ROOT/modules/koompi/$reader" || { echo "FAIL: static: $reader does not ask FullscreenCover"; static=1; }
    done
    copies="$(grep -rln --include='*.qml' 'wayland?\.fullscreen' "$SHELL_ROOT" | grep -v '/services/FullscreenCover\.qml$')"
    [[ -z $copies ]] || { echo "FAIL: static: a copy of the fullscreen check outside FullscreenCover: $(tr '\n' ' ' <<< "$copies")"; static=1; }
    (( static )) || echo "PASS static: the island, the apps column, the right panel, the corners and the wallpaper ask FullscreenCover, and nothing keeps a copy"
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty grim magick python3; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit "$static"; }
    done
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit "$static"; }
    [[ -n ${FULLSCREEN_SHOTS:-} ]] && FULLSCREEN_SHOTS="$(realpath -- "$FULLSCREEN_SHOTS")" && export FULLSCREEN_SHOTS
    core=()
    command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
    "${core[@]}" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit "$static"; }
    (( rc == 0 && static == 0 ))
    exit $?
fi

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }
t0=$SECONDS

# the shell as a session starts it, with nothing of the host: no first-run greeting, no conflict dialog, no daemon
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
# the tab is off by default; this test checks it against a fullscreen window, so it is on
echo '{"windows": {"workspaceHelp": false}, "island": {"tab": true}}' > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"
# no system bus: the nested shell would otherwise offer the host's polkit an authentication agent
export DBUS_SYSTEM_BUS_ADDRESS="unix:path=$HOME/no-system-bus"
crashes="$XDG_CACHE_HOME/quickshell/crashes"

QS=""
cleanup() {
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    hyprctl output remove HEADLESS-2 > /dev/null 2>&1
}
trap cleanup EXIT

a="$(hyprctl -j monitors | jq -r '.[0].name')"
hyprctl output create headless HEADLESS-2 > /dev/null
for _ in $(seq 1 30); do (( $(hyprctl -j monitors | jq length) >= 2 )) && break; sleep 0.2; done
b=HEADLESS-2
hyprctl -j monitors | jq -e --arg b "$b" 'any(.[]; .name == $b)' > /dev/null || { fail "the nested Hyprland gave no second output: $(hyprctl -j monitors | jq -c 'map(.name)')"; exit 1; }
dispatch() { hyprctl dispatch "$1" > /dev/null; }
focus() { dispatch "hl.dsp.focus({ monitor = \"$1\" })"; }
focus "$a"

qs -c koompi >> "$HOME/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 2

alive() {
    local state=""
    [[ -r /proc/$QS/stat ]] && state="$(sed 's/^.*) //' "/proc/$QS/stat" | cut -d' ' -f1)"
    [[ -n $state && $state != Z ]] && ! compgen -G "$crashes/*" > /dev/null
}
dead=0
shell_lives() {
    (( dead )) && return 1
    alive && return 0
    fail "$1: the shell died (pid $QS gone or a crash report in $crashes)"
    dead=1
    return 1
}
prop() { qs -c koompi ipc prop get "$1" "$2" 2> /dev/null; }
call() { qs -c koompi ipc call "$@" > /dev/null 2>&1; }
mon() { hyprctl -j monitors | jq -r --arg m "$1" ".[] | select(.name == \$m) | $2"; }
bar_edge() { mon "$1" '.y + .reserved[1]'; }
# "x,y wxh" of layer quickshell:$2 on output $1, nothing when it has none
layer_on() {
    hyprctl -j layers | jq -r --arg m "$1" --arg ns "quickshell:$2" \
        '.[$m].levels // {} | [.[][] | select(.namespace == $ns)] | first // empty | "\(.x),\(.y) \(.w)x\(.h)"'
}
y_of() { local at="${1%% *}"; echo "${at#*,}"; }
layers_on() {
    hyprctl -j layers | jq -r --arg m "$1" --arg ns "quickshell:$2" '.[$m].levels // {} | [.[][] | select(.namespace == $ns)] | length'
}
# waits up to 3 s for output $1 to have its screen corners and wallpaper "drawn" ($2): the four rounded corners (fake
# rounding "when not fullscreen", the default) and the wallpaper's layer; or "hidden": no corner and no wallpaper layer,
# not even a hot corner's. desk_seen is what it was
desk_seen=""
desk_is() {
    local corners wall want_corners=4 want_wall=1
    [[ $2 == hidden ]] && want_corners=0 want_wall=0
    for _ in $(seq 1 15); do
        corners="$(layers_on "$1" screenCorners)" wall="$(layers_on "$1" background)"
        [[ $corners == "$want_corners" && $wall == "$want_wall" ]] && return 0
        sleep 0.2
    done
    desk_seen="$corners corner layers, $wall wallpaper layers"
    return 1
}
# waits up to 4 s for the island on output $1 to be $2: "tab", its layer from the bar's lower edge across the output,
# or "none", no island layer; island_seen is what it was
island_seen=""
island_is() {
    local got="" edge x w
    edge="$(bar_edge "$1")" x="$(mon "$1" .x)" w="$(mon "$1" .width)"
    for _ in $(seq 1 20); do
        got="$(layer_on "$1" island)"
        if [[ $2 == none ]]; then
            [[ -z $got ]] && return 0
        elif [[ -n $got ]]; then
            [[ $(y_of "$got") == "$edge" && ${got%%,*} == "$x" && $(cut -d' ' -f2 <<< "$got" | cut -dx -f1) == "$w" ]] && return 0
        fi
        sleep 0.2
    done
    island_seen="${got:-no island layer}"
    return 1
}
# a click at x y of output $1, through a virtual pointer over the whole layout (launcher-card-session.sh's)
click() {
    local w h ox oy
    w="$(hyprctl -j monitors | jq '[.[] | .x + .width] | max')"
    h="$(hyprctl -j monitors | jq '[.[] | .y + .height] | max')"
    ox="$(mon "$1" .x)"; oy="$(mon "$1" .y)"
    python3 - "$REPO_ROOT/tests" "$w" "$h" $(( ox + $2 )) $(( oy + $3 )) >> "$HOME/click.log" 2>&1 <<'PY'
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
    time.sleep(0.3)
for state in (1, 0):
    wire.request(pointer, 2, struct.pack("<III", now(), 0x110, state)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.03)
PY
}
# the share that is the windows' magenta, dimmed or not, of two boxes on output $1: the tab's (40x12 under the bar's
# centre, inside the drawn tab) and the bar's (200x20 left of its centre); "tab bar". Case $2 names the crop kept in
# FULLSCREEN_SHOTS
magenta_share() {
    local shot="$HOME/shot.png" half edge share=()
    grim -o "$1" "$shot" 2> /dev/null || { echo "-1 -1"; return; }
    half=$(( $(mon "$1" .width) / 2 )) edge="$(mon "$1" '.reserved[1]')"
    [[ -n ${FULLSCREEN_SHOTS:-} ]] && magick "$shot" -crop "140x$(( edge + 33 ))+$(( half - 70 ))+0" +repage "$FULLSCREEN_SHOTS/$(tr -c 'a-zA-Z0-9\n' - <<< "$2" | tr -s -).png"
    for box in "40x12+$(( half - 20 ))+$(( edge + 2 ))" "200x20+$(( half - 300 ))+$(( edge / 2 - 10 ))"; do
        share+=("$(magick "$shot" -crop "$box" +repage -fx 'r > 0.55 && g < 0.25 && b > 0.55 ? 1 : 0' -format '%[fx:mean]' info:)")
    done
    echo "${share[*]}"
}

# the binds' own dispatches (keybinds.lua)
FULL='hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })'
MAXIMIZED='hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })'
CLIENT='hl.dsp.window.fullscreen_state({ internal = 0, client = 3, action = "toggle" })'
# a magenta kitty of class $1, titled $2 when given, on XWayland when $3 is x11 (through Hyprland, which has DISPLAY);
# prints its address once it is mapped
spawn() {
    # normal, and remembering nothing: a kitty after one that was fullscreen asked to start maximized
    local args=(kitty --class "$1" --start-as=normal -o remember_window_size=no -o background=#ff00ff -o window_padding_width=0
        -o confirm_os_window_close=0) addr=""
    [[ -n ${2:-} ]] && args+=(--title "$2")
    if [[ ${3:-} == x11 ]]; then
        dispatch "hl.dsp.exec_cmd(\"${args[*]} -o linux_display_server=x11 sleep 600\")"
    else
        "${args[@]}" sleep 600 > /dev/null 2>&1 &
    fi
    for _ in $(seq 1 50); do
        addr="$(hyprctl -j clients | jq -r --arg c "$1" '[.[] | select(.class == $c)] | last | .address // empty')"
        [[ -n $addr ]] && break
        sleep 0.2
    done
    # the window's first frames and placement settle before anything is asked of it
    sleep 0.8
    echo "$addr"
}
client() { hyprctl -j clients | jq -r --arg a "$1" ".[] | select(.address == \$a) | $2"; }
fs_state() { client "$1" '"\(.fullscreen)/\(.fullscreenClient)"'; }
# focuses window $1, which must be in no fullscreen state, and runs dispatch $2 on it, once more if nothing changed;
# waits for its "fullscreen/fullscreenClient" to read $3 (maximized 1/1, fullscreen 2/2, client-only 0/2 as Hyprland
# 0.57 reports them), then for the compositor's move to it to end
mode() {
    local from now seen=""
    from="$(fs_state "$1")"
    [[ $from == 0/0 ]] || { fail "window $1 starts as $from, not 0/0: $2 would toggle the wrong way"; return 1; }
    for _ in 1 2; do
        dispatch "hl.dsp.focus({ window = \"address:$1\" })"
        dispatch "$2"
        for _ in $(seq 1 15); do
            now="$(fs_state "$1")"
            [[ " $seen " == *" $now "* ]] || seen+=" $now"
            [[ $now == "$3" ]] && { sleep 0.8; return 0; }
            sleep 0.2
        done
        [[ $now == "$from" ]] || break
        echo "INFO window $1 still $from after $2 (active: $(hyprctl -j activewindow | jq -r '.address // "none"')), sent again"
    done
    fail "window $1 is $now after $2, not $3 (fullscreen/client seen:$seen; from $from)"
    return 1
}
close() {
    dispatch "hl.dsp.window.close({ window = \"address:$1\" })"
    for _ in $(seq 1 25); do [[ -z "$(client "$1" .address)" ]] && return 0; sleep 0.2; done
    kill "$(client "$1" .pid)" 2> /dev/null
}

# a peek on output $1: its layer at y $2
peek_at() {
    local got=""
    call island peek volume_up Volume 40 900
    for _ in $(seq 1 20); do
        [[ "$(prop island state)" == peek ]] && got="$(layer_on "$1" island)" && [[ -n $got ]] && break
        sleep 0.1
    done
    [[ -n $got && $(y_of "$got") == "$2" ]] || fail "$3: a peek on $1 is at '${got:-no island layer}', not y $2"
    for _ in $(seq 1 30); do [[ "$(prop island state)" == rest ]] && break; sleep 0.1; done
}
# the apps column or the right panel ($1: launchpad, sidebarRight) opened on output $2: its layer at y $3, attached $4
opened_at() {
    local got="" attached
    call "$1" open
    for _ in $(seq 1 30); do
        got="$(layer_on "$2" "$1")"
        [[ -n $got && "$(prop "$1" opened)" == true ]] && break
        sleep 0.1
    done
    attached="$(prop "$1" attached)"
    [[ -n $got && $(y_of "$got") == "$3" && $attached == "$4" ]] \
        || fail "$5: $1 opened on $2 is at '${got:-no layer}', attached $attached; not y $3, attached $4"
    call "$1" close
    for _ in $(seq 1 30); do [[ "$(prop "$1" opened)" == false && -z "$(layer_on "$2" "$1")" ]] && break; sleep 0.1; done
}

# case $1 on output $2 with a fullscreen window over the bar; $3 "click" tries a click where the tab would hang
covered() {
    local before=$failed share bar top state clicked
    shell_lives "$1" || return 1
    top="$(mon "$2" .y)"
    island_is "$2" none || fail "$1: the island's tab is over the fullscreen window on $2: $island_seen"
    desk_is "$2" hidden || fail "$1: the screen corners or the wallpaper are still up under the fullscreen window on $2: $desk_seen"
    read -r share bar <<< "$(magenta_share "$2" "$1")"
    awk -v s="$bar" 'BEGIN { exit !(s >= 0.98) }' || fail "$1: the window does not cover the bar's band ($bar of it is the window's colour)"
    awk -v s="$share" 'BEGIN { exit !(s >= 0.98) }' \
        || fail "$1: something is drawn over the fullscreen window where the tab would hang (the window's colour is $share of the tab's box)"
    clicked=""
    if [[ ${3:-} == click ]]; then
        clicked=", a click there not the island's"
        click "$2" $(( $(mon "$2" .width) / 2 )) $(( $(mon "$2" '.reserved[1]') + 8 ))
        sleep 0.6
        state="$(prop island state)"
        [[ $state == rest ]] || { fail "$1: a click where the tab would hang was the island's: it is $state"; call island close; sleep 0.5; }
    fi
    peek_at "$2" "$top" "$1"
    opened_at launchpad "$2" "$top" false "$1"
    opened_at sidebarRight "$2" "$top" false "$1"
    island_is "$2" none || fail "$1: after the peek, a tab over the fullscreen window on $2: $island_seen"
    (( failed == before )) && echo "PASS $1: the window over the bar's band ($bar), no island, corner or wallpaper layer on $2, the window's colour where the tab would hang ($share)$clicked; a peek, the apps column and the right panel at its top edge y $top, floating ($(( SECONDS - t0 )) s)"
}
# case $1 on output $2 with nothing over the bar
uncovered() {
    local before=$failed edge
    shell_lives "$1" || return 1
    edge="$(bar_edge "$2")"
    island_is "$2" tab || fail "$1: no tab from the bar's lower edge y $edge on $2: $island_seen"
    desk_is "$2" drawn || fail "$1: the four screen corners and the wallpaper are not drawn on $2: $desk_seen"
    peek_at "$2" "$edge" "$1"
    opened_at launchpad "$2" "$edge" true "$1"
    opened_at sidebarRight "$2" "$edge" true "$1"
    (( failed == before )) && echo "PASS $1: the tab hangs from the bar's lower edge y $edge on $2, the four corners and the wallpaper drawn; a peek, the apps column and the right panel there, attached ($(( SECONDS - t0 )) s)"
}

shell_lives "start" || { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }
for _ in $(seq 1 40); do [[ -n "$(layer_on "$a" island)" ]] && break; sleep 0.5; done
uncovered "at start" "$a"

# fullscreen in the output's own workspace, Wayland: the case the founder sees working
w="$(spawn fswayland)"
if [[ -n $w ]] && mode "$w" "$FULL" 2/2; then
    covered "fullscreen (Super+F) in $a's workspace, Wayland" "$a" click
    close "$w"
    uncovered "that fullscreen window closed" "$a"
else
    fail "no fullscreen Wayland window on $a"
fi

w="$(spawn fsmaximized)"
if [[ -n $w ]] && mode "$w" "$MAXIMIZED" 1/1; then
    uncovered "maximized (Super+D)" "$a"
fi
[[ -n $w ]] && close "$w"

w="$(spawn fsclient)"
if [[ -n $w ]] && mode "$w" "$CLIENT" 0/2; then
    uncovered "client-only fullscreen (Super+Alt+F)" "$a"
fi
[[ -n $w ]] && close "$w"

# the special workspace shown over the output's own, as Super+T shows Telegram: the repo's rules send a window of
# Telegram's class and title there, hidden, floating, in the left panel's place. A window tiled on the desk under it
# takes the focus when it is hidden, as one does on a desktop in use: with none there, the focus a closing surface hands
# back goes to the fullscreen window, and Hyprland shows its special workspace again for it
special_case() {
    local kind=$1 w desk
    desk="$(spawn fsdesk)"
    w="$(spawn org.telegram.desktop Telegram "${2:-}")"
    [[ -n $w ]] || { fail "special workspace, $kind: no window came up"; [[ -n $desk ]] && close "$desk"; return; }
    [[ "$(client "$w" .workspace.name)" == special:telegram ]] || fail "special workspace, $kind: the window is on $(client "$w" .workspace.name), not special:telegram"
    [[ $kind != XWayland || "$(client "$w" .xwayland)" == true ]] || fail "special workspace, $kind: the window is not an X11 one"
    dispatch 'hl.dsp.workspace.toggle_special("telegram")'
    for _ in $(seq 1 25); do [[ "$(mon "$a" .specialWorkspace.name)" == special:telegram ]] && break; sleep 0.2; done
    [[ "$(mon "$a" .specialWorkspace.name)" == special:telegram ]] || { fail "special workspace, $kind: special:telegram not shown on $a"; close "$w"; close "$desk"; return; }
    mode "$w" "$FULL" 2/2 || { close "$w"; close "$desk"; return; }
    covered "fullscreen (Super+F) in the special workspace shown on $a, $kind" "$a" click
    dispatch 'hl.dsp.workspace.toggle_special("telegram")'
    for _ in $(seq 1 25); do [[ -z "$(mon "$a" .specialWorkspace.name)" ]] && break; sleep 0.2; done
    [[ -n $desk ]] && dispatch "hl.dsp.focus({ window = \"address:$desk\" })"
    sleep 0.4
    [[ "$(client "$w" .fullscreen)" == 2 ]] || echo "INFO special workspace, $kind: hidden, the window is fullscreen $(client "$w" .fullscreen)"
    uncovered "the special workspace hidden again, its window still fullscreen, $kind" "$a"
    [[ -z "$(mon "$a" .specialWorkspace.name)" ]] || fail "the special workspace hidden again, $kind: it was shown again during the checks, which measured something else"
    dispatch 'hl.dsp.workspace.toggle_special("telegram")'
    for _ in $(seq 1 25); do [[ "$(mon "$a" .specialWorkspace.name)" == special:telegram ]] && break; sleep 0.2; done
    if [[ "$(mon "$a" .specialWorkspace.name)" != special:telegram ]]; then
        fail "the special workspace shown again over $a, $kind: special:telegram is not shown"
    elif island_is "$a" none; then
        echo "PASS the special workspace shown again over $a, $kind: no island layer"
    else
        fail "the special workspace shown again over $a, $kind: the tab is over the fullscreen window: $island_seen"
    fi
    close "$w"
    uncovered "the fullscreen window in the special workspace closed, $kind" "$a"
    [[ -n $desk ]] && close "$desk"
}
special_case Wayland

# a fullscreen window on the other output: this one keeps its bar, that one has none
focus "$b"
sleep 0.4
w="$(spawn fsother)"
if [[ -n $w ]] && mode "$w" "$FULL" 2/2; then
    [[ "$(client "$w" .monitor)" == "$(mon "$b" .id)" ]] || fail "the other output's fullscreen window is on monitor $(client "$w" .monitor), not $b"
    focus "$a"
    sleep 0.4
    uncovered "a fullscreen window on $b, focus on $a" "$a"
    focus "$b"
    sleep 0.4
    if island_is "$b" none && island_is "$a" none; then
        echo "PASS focus on $b under its fullscreen window: no island layer on either output"
    else
        fail "focus on $b under its fullscreen window: an island layer: $b '$(layer_on "$b" island)', $a '$(layer_on "$a" island)'"
    fi
fi
[[ -n $w ]] && close "$w"
focus "$a"
sleep 0.4

# XWayland, when the nested session has it
w="$(spawn fsx11 "" x11)"
if [[ -z $w ]]; then
    echo "INFO XWayland: no X11 window came up in the nested session, its cases not run (DISPLAY of the session: $(hyprctl -j clients | jq -r 'map(.xwayland) | tostring'))"
else
    [[ "$(client "$w" .xwayland)" == true ]] || fail "XWayland: the window of class fsx11 is not an X11 one"
    if mode "$w" "$FULL" 2/2; then
        covered "fullscreen (Super+F) in $a's workspace, XWayland" "$a"
    fi
    close "$w"
    uncovered "that XWayland window closed" "$a"
    special_case XWayland x11
fi

shell_lives "the end" || true
echo "INFO the session took $(( SECONDS - t0 )) s"
(( failed )) && { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }
echo "ok   fullscreen cover: no tab, no input, no corners or wallpaper, and floating surfaces over a fullscreen window in the workspace or the special workspace shown, Wayland and XWayland; the tab, corners, wallpaper and attached surfaces with a maximized, client-only or other output's fullscreen window, a hidden special workspace and the window closed"
