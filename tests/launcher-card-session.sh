#!/usr/bin/env bash
# launcher-card-session.sh doors|screens|join: tests/test_launcher_card.sh's nested halves. The repo's Hyprland config and shell
# run nested in a headless KWin (tests/with-nested-hyprland.sh). Each case reads the shell's own report of the card
# (`qs ipc prop get launchpad ...`), `hyprctl layers` against the output's edges and its reserved top (the bar's lower
# edge), and grim.
#   doors: with the AI policy off, a click on the logo opens the card at x 0 of its output and the bar's lower edge, and
#     a second click closes it; every frame of the slide keeps the card's top on the bar and its foot on the screen's
#     edge, and a close or an open mid-slide turns it back without a jump; the toggle, open and close of IPC and of the
#     global shortcuts (the four-finger gesture's) drive the same card; Escape, a click outside, launching an app, the
#     island, the right panel and the bar's window menu each close it, and the keyboard goes back to the window that had
#     it
#   screens: on a second output at 1366x768 the card is 4 by 4 and fits, and the logo on the first brings it over;
#     200 focus switches past a fullscreen window on the other with the card opened: the shell lives, the card never
#     turns up there and opens again after; over the fullscreen window it floats in the screen's corner
#   join: the shell with koompi-shelld (glass needs its window list), over a flat wallpaper and two split under the bar
#     either way, glass and solid; down columns through the join, the step from the bar's last row to the card's first is
#     no larger than the largest step between neighbouring rows in the 9 rows either side, open and part way out; and
#     where the card's top left lies over the bar's hug corner, no hairline along the hug's arc
# The nested session runs under prlimit --core=1, so a shell that crashes here never reaches systemd-coredump or the live
# desktop's crash toast; a crash is read from the shell's own crash folder and its pid.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

if [[ ${2:-} != --inner ]]; then
    part=${1:-doors}
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq grim magick python3; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
    done
    if [[ $part == doors || $part == screens ]]; then
        for tool in kitty wtype; do
            command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the doors and closing not run"; exit 0; }
        done
    fi
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    LAUNCHER_SHELLD="${KOOMPI_SHELLD_BIN:-}"
    for candidate in "$HOME/.local/bin/koompi-shelld" "$REPO_ROOT/shell-services/target/release/koompi-shelld"; do
        [[ -n $LAUNCHER_SHELLD && -x $LAUNCHER_SHELLD ]] && break
        LAUNCHER_SHELLD="$candidate"
    done
    [[ -x $LAUNCHER_SHELLD ]] || LAUNCHER_SHELLD=""
    if [[ $part == join && -z $LAUNCHER_SHELLD ]]; then
        echo "skip: no koompi-shelld, the join between the bar and the card not measured"
        exit 0
    fi
    export LAUNCHER_SHELLD
    core=()
    command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
    "${core[@]}" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" "$part" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

part=$1
failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }

# the shell as a session starts it, with nothing of the host: no first-run greeting, no conflict dialog, no daemon; the
# AI policy off, so the logo has to be there without it
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user" "$HOME/stubs" \
    "$XDG_DATA_HOME/applications"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
echo '{"windows": {"workspaceHelp": false}, "policies": {"ai": 0}}' > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
# a launch is only written down: the card's Enter reaches koompi-launch, and nothing starts
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\n' "$HOME/launched" > "$HOME/stubs/koompi-launch"
chmod +x "$HOME/stubs"/*
printf '[Desktop Entry]\nType=Application\nName=Zebrafinch Probe\nExec=true\nIcon=application-x-executable\n' > "$XDG_DATA_HOME/applications/zebrafinch-probe.desktop"
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"
crashes="$XDG_CACHE_HOME/quickshell/crashes"

QS=""
clients=()
cleanup() {
    for c in "${clients[@]}"; do kill "$c" 2> /dev/null; done
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    hyprctl output remove HEADLESS-2 > /dev/null 2>&1
}
trap cleanup EXIT

a="$(hyprctl -j monitors | jq -r '.[0].name')"
focus() { hyprctl dispatch "hl.dsp.focus({ monitor = \"$1\" })" > /dev/null; }
start_shell() {
    qs -c koompi >> "$HOME/qs.log" 2>&1 &
    QS=$!
    for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
    sleep 2
}
prop() { qs -c koompi ipc prop get launchpad "$1" 2> /dev/null; }
call() { qs -c koompi ipc call "$@" > /dev/null 2>&1; }
shortcut() { hyprctl dispatch "hl.dsp.global(\"quickshell:$1\")" > /dev/null; }
# waits up to $2 s (default 3) for `prop opened` to read $1
opened_is() {
    local want=$1 i
    for i in $(seq 1 $(( ${2:-3} * 10 ))); do [[ "$(prop opened)" == "$want" ]] && return 0; sleep 0.1; done
    return 1
}
# the shell this session started is still the one running, and it never wrote a crash report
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
# "x,y wxh" of the launcher's layer on output $1, nothing when it has none
layer_on() {
    hyprctl -j layers | jq -r --arg m "$1" '.[$m].levels // {} | [.[][] | select(.namespace == "quickshell:launchpad")] | first // empty | "\(.x),\(.y) \(.w)x\(.h)"'
}
mon() { hyprctl -j monitors | jq -r --arg m "$1" ".[] | select(.name == \$m) | $2"; }
bar_edge() { mon "$1" '.y + .reserved[1]'; }
# a click at x y of output $1, through a virtual pointer over the whole layout. wl_virtual_click.py's, with the clock
# running: it stamps every click with the same times, so a second click on the logo read as a double click and its
# press never came (two of six lost in a row, none with the time in each event)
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
for dx in (0, 1):  # the second move lands once the surface under the pointer has its enter
    wire.request(pointer, 1, struct.pack("<IIIII", now(), x + dx, y, width, height)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.4)
for state in (1, 0):
    wire.request(pointer, 2, struct.pack("<III", now(), 0x110, state)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.03)
PY
}
# the logo's middle: the button starts screenRounding less its inset in, and is the bar's height wide
logo() { click "$1" 36 20; }
# the card where it should be on output $1, case $2: its layer at x 0 of the output and the bar's lower edge (or the
# screen's top, floating over a fullscreen window), the card at the window's top left, inside the output
card_at() {
    local got card w h ow oh want_y=${3:-$(bar_edge "$1")}
    for _ in $(seq 1 30); do got="$(layer_on "$1")"; [[ -n $got ]] && break; sleep 0.1; done
    [[ -n $got ]] || { fail "$2: no launcher layer on $1"; return 1; }
    [[ ${got%% *} == "$(mon "$1" .x),$want_y" ]] || fail "$2: the launcher's layer on $1 is at ${got%% *}, not x $(mon "$1" .x) y $want_y"
    sleep 0.6
    card="$(prop card)"
    w="${card#* }"; h="${w#*x}"; w="${w%x*}"
    ow="$(mon "$1" .width)"; oh="$(mon "$1" .height)"
    if [[ ${4:-attached} == attached ]]; then
        [[ ${card%% *} == 0,0 ]] || fail "$2: the card is at ${card%% *} of its window, not flush in its top left corner"
    fi
    (( w > 0 && h > 0 && w * 2 < ow && h + $(mon "$1" '.reserved[1]') < oh )) || fail "$2: the card ${w}x$h does not fit beside the desktop on $1 (${ow}x$oh)"
    card_seen="$card"
}

shell_lives_or_quit() { shell_lives "$1" || { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }; }
card_seen=""

if [[ $part == doors ]]; then
    focus "$a"
    start_shell
    shell_lives_or_quit "start"
    [[ -z "$(layer_on "$a")" ]] || fail "start: a launcher layer on $a at rest: $(layer_on "$a")"

    # the logo, with the AI policy off
    before=$failed
    logo "$a"
    if opened_is true; then
        card_at "$a" "the logo on $a"
        [[ "$(prop screen)" == "$a" ]] || fail "the logo on $a opened the card on '$(prop screen)'"
        [[ "$(prop attached)" == true ]] || fail "the logo on $a: the card is not joined to the bar"
        [[ "$(prop grid)" == 4x5 ]] || fail "the logo on $a: the grid is $(prop grid) at $(mon "$a" .width)x$(mon "$a" .height), not 4x5"
        [[ "$(prop searching)" == true ]] || fail "the logo on $a: the search field does not have the keyboard"
        logo "$a"
        opened_is false || fail "a second click on the logo on $a left the card open"
        sleep 0.5
        [[ -z "$(layer_on "$a")" ]] || fail "the card's layer is still on $a after the second click"
    else
        fail "a click on the logo on $a with the AI policy off opened no card (opened=$(prop opened))"
    fi
    (( failed == before )) && echo "PASS the logo, with the AI policy off, opens the card at the top left of $a under the bar ($card_seen, grid $(prop grid)) and closes it"
    shell_lives_or_quit "after the logo"
    [[ -n $card_seen ]] || { fail "the card never opened, so the slide, the doors and the closing were not tried"; exit 1; }

    # every ~15 ms from a call to 700 ms after it: the card the shell reports and its layer
    sample() {
        local t0 now caller
        t0=$(date +%s%N)
        "$@" > /dev/null 2>&1 &
        caller=$!
        while :; do
            now=$(( ($(date +%s%N) - t0) / 1000000 ))
            (( now > 700 )) && break
            printf '%s|%s|%s\n' "$now" "$(prop card)" "$(layer_on "$a")"
        done
        # its own call only: a bare wait would wait on the shell too
        wait "$caller"
    }
    before=$failed
    edge="$(bar_edge "$a")"
    frames="$(sample qs -c koompi ipc call launchpad open)"
    full="${card_seen#* }"; full="${full%x*}"
    off="$(awk -F'|' -v e="0,$edge" '$3 != "" { split($3, l, " "); split($2, c, " "); if (l[1] != e || c[1] != "0,0") print $1 "ms layer " $3 " card " $2 }' <<< "$frames" | head -3 | tr '\n' ';')"
    [[ -z $off ]] || fail "open on $a: a frame where the card's top is off the bar or its foot off the screen's edge: $off"
    widths="$(awk -F'|' '$3 != "" { split($2, c, /[ x]/); print c[2] }' <<< "$frames")"
    mids="$(awk -v f="$full" '$1 > 0 && $1 < f' <<< "$widths" | wc -l)"
    back="$(awk 'NR > 1 && $1 < p { print p "->" $1 } { p = $1 }' <<< "$widths" | head -3 | tr '\n' ' ')"
    (( mids >= 2 )) || fail "open on $a: only $mids samples with the card part way out; the slide was not seen ($(tr '\n' ' ' <<< "$widths"))"
    [[ -z $back ]] || fail "open on $a: the card went back while opening: $back"
    echo "INFO open on $a: $(wc -l <<< "$frames") samples, $mids of them part way out, widths $(tr '\n' ' ' <<< "$widths" | cut -c1-120)"
    frames="$(sample qs -c koompi ipc call launchpad close)"
    widths="$(awk -F'|' '$3 != "" { split($2, c, /[ x]/); print c[2] }' <<< "$frames")"
    grew="$(awk 'NR > 1 && $1 > p { print p "->" $1 } { p = $1 }' <<< "$widths" | head -3 | tr '\n' ' ')"
    [[ -z $grew ]] || fail "close on $a: the card came out again while closing: $grew"
    [[ -z "$(tail -1 <<< "$frames" | cut -d'|' -f3)" ]] || fail "close on $a: the layer is still there 700 ms later"
    # turned back part way: a close 80 ms into the open never shows more card after it than when it was asked
    call launchpad open
    sleep 0.08
    at="$(prop card)"; at="${at#* }"; at="${at%x*}"
    frames="$(sample qs -c koompi ipc call launchpad close)"
    widths="$(awk -F'|' '$3 != "" { split($2, c, /[ x]/); print c[2] }' <<< "$frames")"
    jump="$(awk -v a="$at" 'NR > 2 && $1 > a + 40 { print $1 }' <<< "$widths" | head -1)"
    [[ -z $jump ]] || fail "a close mid-open on $a: the card came out to $jump after the close, from $at"
    [[ -z "$(tail -1 <<< "$frames" | cut -d'|' -f3)" ]] || fail "a close mid-open on $a: the layer is still there 700 ms later"
    call launchpad open
    sleep 0.06
    call launchpad close
    sleep 0.05
    call launchpad open
    opened_is true && sleep 0.8
    card="$(prop card)"
    [[ ${card#* } == "${card_seen#* }" ]] || fail "open, close and open again mid-slide on $a: the card settled at $card, not ${card_seen#* }"
    call launchpad close
    opened_is false
    sleep 0.6
    (( failed == before )) && echo "PASS the slide on $a: every frame keeps the card's top on the bar's edge and its foot on the screen's, it only grows opening and only shrinks closing, and a turn mid-slide carries on from where it was"

    # every door drives the same card
    before=$failed
    door() { # NAME OPEN... ; then closes with $close
        shell_lives "door $1" || return
        "${@:2}"
        if opened_is true; then
            card_at "$a" "door $1"
            [[ $card_seen == "$want" ]] || fail "door $1 opened a card at $card_seen, not the logo's $want"
        else
            fail "door $1 opened nothing"
        fi
    }
    logo "$a"; opened_is true; sleep 0.6; want="$(prop card)"; logo "$a"; opened_is false; sleep 0.5
    door "ipc open" call launchpad open; call launchpad close; opened_is false || fail "ipc close left the card open"
    door "ipc toggle" call launchpad toggle; call launchpad toggle; opened_is false || fail "a second ipc toggle left the card open"
    door "shortcut launchpadOpen (the spread)" shortcut launchpadOpen
    shortcut launchpadOpen; sleep 0.3
    [[ "$(prop opened)" == true ]] || fail "a second launchpadOpen, a second spread, closed the card"
    shortcut launchpadClose; opened_is false || fail "shortcut launchpadClose (the four-finger close) left the card open"
    door "shortcut launchpadToggle" shortcut launchpadToggle; shortcut launchpadToggle; opened_is false || fail "a second launchpadToggle left the card open"
    sleep 0.5
    (( failed == before )) && echo "PASS every door, the logo, IPC open, close and toggle, and the launchpadOpen, launchpadClose (the four-finger spread and close) and launchpadToggle shortcuts, drives the one card at $want"

    # the ways to close, with a window that had the keyboard
    before=$failed
    kitty --class launcherprobe sh -c 'cat > "$HOME/typed"' > /dev/null 2>&1 &
    clients+=($!)
    for _ in $(seq 1 50); do hyprctl -j activewindow | jq -e '.class == "launcherprobe"' > /dev/null 2>&1 && break; sleep 0.2; done
    hyprctl -j activewindow | jq -e '.class == "launcherprobe"' > /dev/null 2>&1 || fail "the terminal for the keyboard check never took focus"
    sleep 0.5
    logo "$a"
    opened_is true && sleep 0.5
    wtype zz
    sleep 0.4
    [[ "$(prop query)" == zz ]] || fail "typing with the card open did not reach its search field (query '$(prop query)')"
    wtype -k Escape; sleep 0.3
    [[ "$(prop opened)" == true && -z "$(prop query)" ]] || fail "the first Escape did not just clear the query (opened $(prop opened), query '$(prop query)')"
    wtype -k Escape
    opened_is false || fail "Escape did not close the card"
    sleep 0.5
    wtype abc; wtype -k Return; sleep 0.6
    [[ "$(cat "$HOME/typed" 2> /dev/null)" == abc ]] || fail "after Escape the keyboard did not go back to the terminal: it got '$(cat "$HOME/typed" 2> /dev/null)'"
    echo "INFO the terminal got '$(cat "$HOME/typed" 2> /dev/null)' after the card closed"

    logo "$a"; opened_is true && sleep 0.5
    click "$a" 1500 900
    opened_is false || fail "a click outside the card did not close it"

    logo "$a"; opened_is true && sleep 0.5
    wtype zebrafinch; sleep 0.5; wtype -k Return
    opened_is false 3 || fail "launching an app with Enter did not close the card"
    grep -q 'zebrafinch-probe' "$HOME/launched" 2> /dev/null || fail "Enter on 'zebrafinch' launched nothing through koompi-launch: '$(cat "$HOME/launched" 2> /dev/null)'"

    logo "$a"; opened_is true && sleep 0.5
    call island open
    opened_is false || fail "opening the island did not close the card"
    sleep 0.5
    [[ "$(qs -c koompi ipc prop get island state 2> /dev/null)" == open ]] || fail "the island did not open over the card"
    logo "$a"
    opened_is true || fail "the logo with the island open opened no card"
    sleep 0.4
    [[ "$(qs -c koompi ipc prop get island state 2> /dev/null)" == rest ]] || fail "opening the card left the island open"
    call sidebarRight open
    opened_is false || fail "opening the right panel did not close the card"
    logo "$a"; opened_is true && sleep 0.4
    [[ -z "$(hyprctl -j layers | jq -r --arg m "$a" '.[$m].levels[][] | select(.namespace == "quickshell:sidebarRight") | .namespace')" ]] \
        || { sleep 0.5; [[ -z "$(hyprctl -j layers | jq -r --arg m "$a" '.[$m].levels[][] | select(.namespace == "quickshell:sidebarRight") | .namespace')" ]] || fail "opening the card left the right panel open"; }
    # the bar's window menu, from the window's name beside the logo
    click "$a" 90 20
    opened_is false || fail "opening the bar's window menu did not close the card"
    wtype -k Escape; sleep 0.5
    (( failed == before )) && echo "PASS Escape (after clearing the query), a click outside, launching an app, the island, the right panel and the bar's window menu each close the card, and the keyboard goes back to the window that had it"
    shell_lives_or_quit "after the closing cases"
fi

# a session of its own: tests/with-nested-hyprland.sh gives each 240 s
if [[ $part == screens ]]; then
    focus "$a"
    start_shell
    shell_lives_or_quit "start"
    # a second output at 1366x768: 4 by 4, inside it; and the logo there moves the card over
    hyprctl output create headless HEADLESS-2 > /dev/null
    for _ in $(seq 1 30); do (( $(hyprctl -j monitors | jq length) >= 2 )) && break; sleep 0.2; done
    b=HEADLESS-2
    hyprctl eval "hl.monitor({ output = \"$b\", mode = \"1366x768\", position = \"auto\", scale = 1 })" > /dev/null 2>&1
    for _ in $(seq 1 30); do [[ "$(mon "$b" .width)" == 1366 ]] && break; sleep 0.2; done
    sleep 2
    before=$failed
    if [[ "$(mon "$b" .width)x$(mon "$b" .height)" != 1366x768 ]]; then
        fail "the second output is $(mon "$b" .width)x$(mon "$b" .height), not 1366x768"
    else
        focus "$b"; sleep 0.5
        shortcut launchpadOpen
        if opened_is true; then
            card_at "$b" "the spread on $b at 1366x768"
            [[ "$(prop screen)" == "$b" ]] || fail "the spread with focus on $b opened the card on '$(prop screen)'"
            [[ "$(prop grid)" == 4x4 ]] || fail "at 1366x768 the grid is $(prop grid), not 4x4"
            small="$card_seen"
            logo "$a"
            for _ in $(seq 1 30); do [[ "$(prop screen)" == "$a" && "$(prop opened)" == true ]] && break; sleep 0.1; done
            [[ "$(prop screen)" == "$a" && "$(prop opened)" == true ]] || fail "the logo on $a with the card open on $b did not bring it to $a (screen '$(prop screen)', opened $(prop opened))"
            sleep 0.6
            [[ -z "$(layer_on "$b")" ]] || fail "the card's layer stayed on $b after it moved to $a"
            call launchpad close; opened_is false
        else
            fail "the spread with focus on $b opened nothing"
        fi
    fi
    (( failed == before )) && echo "PASS on $b at 1366x768 the card is 4 by 4 and fits ($small), and the logo on $a brings it over"
    shell_lives_or_quit "after the second output"

    # opened on one output, a fullscreen window on the other, 200 focus switches
    before=$failed
    focus "$b"; sleep 0.4
    kitty --class launcherfull > /dev/null 2>&1 &
    clients+=($!)
    for _ in $(seq 1 50); do hyprctl -j clients | jq -e 'any(.[]; .class == "launcherfull")' > /dev/null && break; sleep 0.2; done
    hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })' > /dev/null
    for _ in $(seq 1 25); do hyprctl -j clients | jq -e 'any(.[]; .class == "launcherfull" and .fullscreen > 0)' > /dev/null && break; sleep 0.2; done
    hyprctl -j clients | jq -e 'any(.[]; .class == "launcherfull" and .fullscreen > 0)' > /dev/null || fail "no fullscreen window on $b"
    focus "$a"; sleep 0.4
    logo "$a"
    opened_is true || fail "the logo on $a opened nothing before the switches"
    # focus going to the fullscreen window is focus leaving the card, which dismisses it as a click away does; what
    # must hold is the shell, and the card never turning up on the other output
    for i in $(seq 1 100); do
        focus "$b"; sleep 0.04
        focus "$a"; sleep 0.04
        (( i % 25 == 0 )) && {
            shell_lives "focus switch $(( i * 2 ))" || break
            [[ -z "$(layer_on "$b")" ]] || fail "focus switch $(( i * 2 )): a launcher layer on $b, where nothing asked for it"
        }
    done
    if shell_lives "after 200 focus switches"; then
        [[ "$(prop screen)" == "$a" ]] || fail "after 200 switches the card's screen is '$(prop screen)', not $a"
        echo "INFO after 200 switches the card reads opened $(prop opened) on $(prop screen)"
        call launchpad close; opened_is false
        focus "$a"; sleep 0.3
        logo "$a"
        if opened_is true; then card_at "$a" "the logo on $a after the switches"; else fail "after the switches the logo on $a opens nothing"; fi
        call launchpad close; opened_is false
        focus "$b"; sleep 0.4
        shortcut launchpadOpen
        if opened_is true; then
            card_at "$b" "over the fullscreen window on $b" "$(mon "$b" .y)" floating
            [[ "$(prop attached)" == false ]] || fail "over the fullscreen window on $b the card is joined to a bar that is not there"
        else
            fail "the spread over the fullscreen window on $b opened nothing"
        fi
        call launchpad close; opened_is false; sleep 0.4
        focus "$a"; sleep 0.3
        for i in $(seq 1 10); do focus "$b"; sleep 0.05; focus "$a"; sleep 0.05; done
        shell_lives "after the card over the fullscreen window"
    fi
    (( failed == before )) && echo "PASS 200 focus switches past a fullscreen window on $b with the card opened on $a: the shell alive, the card never on $b, the logo opens it again after; over the fullscreen window it floats in the screen's corner"
fi

# the worst step across the join at row $2 in shot $1, down columns $3...: the change from the bar's last row to the
# card's first, less the largest change between neighbouring rows in the 9 rows above and the 9 below; "worst x:step/
# above/below ..."
join_excess() {
    local img=$1 join=$2 worst=-255 details="" x got
    shift 2
    for x in "$@"; do
        got="$(magick "$img" -crop "1x20+$x+$(( join - 10 ))" +repage -depth 8 txt:- | awk -F'[()]' 'NR > 1 { split($2, c, ","); r[NR-2] = c[1]; g[NR-2] = c[2]; b[NR-2] = c[3] }
            function d(i,  m, v) { m = r[i] - r[i+1]; if (m < 0) m = -m; v = g[i] - g[i+1]; if (v < 0) v = -v; if (v > m) m = v; v = b[i] - b[i+1]; if (v < 0) v = -v; if (v > m) m = v; return m }
            END { a = 0; for (i = 0; i < 9; i++) if (d(i) > a) a = d(i); u = 0; for (i = 10; i < 19; i++) if (d(i) > u) u = d(i); print d(9) - (a > u ? a : u), d(9) "/" a "/" u }')"
        (( ${got%% *} > worst )) && worst=${got%% *}
        details+=" $x:${got#* }"
    done
    echo "$worst$details"
}

# how far out the card shows in a shot taken while it slides: along ROW, the first column past 30 where three pixels
# running differ by more than 6 levels from the open card's shot, or WIDTH if none does before it
shown_width() {
    local mid=$1 open=$2 row=$3 width=$4
    paste -d' ' <(magick "$mid" -crop "${width}x1+0+$row" +repage -depth 8 txt:- | awk -F'[(), :]+' 'NR > 1 { print $3, $4, $5 }') \
        <(magick "$open" -crop "${width}x1+0+$row" +repage -depth 8 txt:- | awk -F'[(), :]+' 'NR > 1 { print $3, $4, $5 }') \
        | awk -v w="$width" '{ d = $1 - $4; if (d < 0) d = -d; e = $2 - $5; if (e < 0) e = -e; if (e > d) d = e; e = $3 - $6; if (e < 0) e = -e; if (e > d) d = e
              x = NR - 1; if (x >= 30 && d > 6) { if (++run == 3) { print x - 2; found = 1; exit } } else run = 0 }
              END { if (!found) print w }'
}

# the bar's hug corner under the card's top left, a square HUG on a side from x 0 and the bar's edge: how far the pixels
# within a pixel and a half of the hug's arc stand off the mean of the rings 2.5 to 5 px either side, past how far those
# rings stand off it themselves (the blur's noise). Only where x < 10 or y < 10 into the card, clear of the search field.
corner_excess() {
    local img=$1 join=$2 hug=$3
    magick "$img" -crop "${hug}x${hug}+0+$join" +repage -depth 8 txt:- | awk -F'[(), :]+' -v h="$hug" '
        NR > 1 {
            x = $1; y = $2; if (x >= 10 && y >= 10) next
            r = sqrt((h - x - 0.5) ^ 2 + (h - y - 0.5) ^ 2)
            if (r > h - 1.5 && r < h + 1.5) { n++; ar[n] = $3; ag[n] = $4; ab[n] = $5 }
            else if ((r > h + 2.5 && r < h + 5) || (r > h - 5.5 && r < h - 2.5)) { m++; nr[m] = $3; ng[m] = $4; nb[m] = $5; sr += $3; sg += $4; sb += $5 }
        }
        function off(r, g, b,  d, v) { d = r - sr / m; if (d < 0) d = -d; v = g - sg / m; if (v < 0) v = -v; if (v > d) d = v; v = b - sb / m; if (v < 0) v = -v; if (v > d) d = v; return d }
        END {
            if (!m || !n) { print "0 no-pixels"; exit }
            for (i = 1; i <= n; i++) if (off(ar[i], ag[i], ab[i]) > a) a = off(ar[i], ag[i], ab[i])
            for (i = 1; i <= m; i++) if (off(nr[i], ng[i], nb[i]) > u) u = off(nr[i], ng[i], nb[i])
            printf "%d %d/%d\n", a - u, a, u
        }'
}

if [[ $part == join ]]; then
    printf '#!/usr/bin/env bash\nexport DBUS_SYSTEM_BUS_ADDRESS=unix:path=%q\njq -c --unbuffered %q | %q\n' "$HOME/no-system-bus" \
        'if .cmd == "subscribe" then .services |= map(select(. == "hyprland")) else . end' "$LAUNCHER_SHELLD" > "$HOME/stubs/koompi-shelld-real"
    chmod +x "$HOME/stubs/koompi-shelld-real"
    export KOOMPI_SHELLD="$HOME/stubs/koompi-shelld-real"
    size="$(mon "$a" '"\(.width)x\(.height)"')"
    wide="${size%x*}"
    magick -size "$size" xc:'#6a7080' "$HOME/flat.png"
    # the bar's strip and a hundred rows under it one way, the rest the other: the band under the card is not the bar's
    magick -size "$size" xc:'#d0d4dc' -fill '#1a1d24' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/dark-top.png"
    magick -size "$size" xc:'#20232a' -fill '#e4e6ea' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/light-top.png"
    focus "$a"
    start_shell
    shell_lives_or_quit "start with koompi-shelld"
    sleep 1
    before=$failed
    edge="$(bar_edge "$a")"
    for spec in "glass dark-top" "glass light-top" "glass flat" "solid dark-top"; do
        bar="${spec%% *}" wall="$HOME/${spec#* }.png" name="${spec#* } $bar"
        shell_lives "the join, $name" || break
        jq --arg w "$wall" --argjson g "$([[ $bar == glass ]] && echo true || echo false)" \
            '.background.wallpaperPath = $w | .bar.smartTransparency = $g' "$HOME/.config/koompi/config.json" > "$HOME/config.tmp" \
            && mv "$HOME/config.tmp" "$HOME/.config/koompi/config.json"
        sleep 4
        # part way out: a shot early in the slide. The screen runs behind the shell's report (a shot showed 360 px where
        # the shell had just said 474, another nothing yet at 411), so how far out it is is read from the shot itself
        call launchpad open &
        opener=$!
        sleep 0.09
        part_card="$(prop card)"
        grim -o "$a" "$HOME/join-mid-${spec// /-}.png"
        wait "$opener"
        opened_is true && sleep 1
        got="$(layer_on "$a")"
        [[ -n $got ]] || { fail "the join, $name: no launcher layer on $a"; continue; }
        [[ ${got%% *} == "$(mon "$a" .x),$edge" ]] || fail "the join, $name: the launcher's layer at ${got%% *}, not x 0 and the bar's lower edge $edge"
        card="$(prop card)"
        [[ $card =~ ^-?[0-9]+,-?[0-9]+\ [0-9]+x[0-9]+$ ]] || { fail "the join, $name: the shell reports no card ('$card')"; call launchpad close; continue; }
        w="${card#* }"; w="${w%x*}"
        grim -o "$a" "$HOME/join-${spec// /-}.png"
        call launchpad close
        # through the body, right of the bar's hug corner and left of the far fillet
        seam="$(join_excess "$HOME/join-${spec// /-}.png" "$edge" 40 $(( w / 4 )) $(( w / 2 )) $(( w * 3 / 4 )) $(( w - 30 )))"
        (( ${seam%% *} <= 2 )) || fail "the join, $name: a line between the bar and the card, a step ${seam%% *} levels past the rows either side (column:step/above/below${seam#* })"
        echo "INFO the join, $name: open, worst ${seam%% *} past the rows either side (column:step/above/below${seam#* })"
        # the hug corner: Appearance.rounding.screenRounding, which is rounding.large, 23
        arc="$(corner_excess "$HOME/join-${spec// /-}.png" "$edge" 23)"
        (( ${arc%% *} <= 4 )) || fail "the join, $name: a hairline where the card's top left meets the bar's hug corner, ${arc%% *} levels past the blur's noise (arc/rings ${arc#* })"
        echo "INFO the join, $name: the hug corner, ${arc%% *} past the noise (arc/rings ${arc#* })"
        pw="${part_card#* }"; pw="${pw%x*}"
        shown="$(shown_width "$HOME/join-mid-${spec// /-}.png" "$HOME/join-${spec// /-}.png" $(( edge + 4 )) "$w")"
        if (( shown > 120 && shown < w - 20 )); then
            seam="$(join_excess "$HOME/join-mid-${spec// /-}.png" "$edge" 40 $(( shown / 4 )) $(( shown / 2 )))"
            (( ${seam%% *} <= 2 )) || fail "the join, $name: part way out (${shown} px of $w), a line between the bar and the card, a step ${seam%% *} (column:step/above/below${seam#* })"
            echo "INFO the join, $name: part way out at ${shown} px of $w (the shell had said ${pw:-?}), worst ${seam%% *} (column:step/above/below${seam#* })"
            arc="$(corner_excess "$HOME/join-mid-${spec// /-}.png" "$edge" 23)"
            (( ${arc%% *} <= 4 )) || fail "the join, $name: part way out, a hairline along the hug corner's arc, ${arc%% *} levels past the noise (arc/rings ${arc#* })"
            echo "INFO the join, $name: part way out, the hug corner ${arc%% *} past the noise (arc/rings ${arc#* })"
        else
            echo "INFO the join, $name: the early shot showed ${shown} px of $w (the shell had said ${pw:-?}), too little or too much to read a join part way out"
        fi
        opened_is false
        sleep 1
    done
    # glass is the wallpaper through the bar: over the same split wallpaper the bar is not the solid one
    glass="$(magick "$HOME/join-glass-dark-top.png" -crop "1x1+$(( wide / 2 + 200 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    solid="$(magick "$HOME/join-solid-dark-top.png" -crop "1x1+$(( wide / 2 + 200 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    [[ -n $glass && $glass != "$solid" ]] || fail "the join: the glass bar is the solid one ($glass and $solid), the glass cases measured nothing"
    [[ -n ${LAUNCHER_SHOTS:-} ]] && { mkdir -p "$LAUNCHER_SHOTS"; cp "$HOME"/join-*.png "$LAUNCHER_SHOTS/"; }
    (( failed == before )) && echo "PASS no line between the bar and the card, open and part way out, nor along the hug corner's arc, glass over a wallpaper split under the bar either way and flat, and solid"
fi

shell_lives "the end" || true
(( failed )) && { echo "shell log tail:"; grep -v qmlscanner "$HOME/qs.log" | tail -15; exit 1; }
echo "ok   launcher card ($part)"
