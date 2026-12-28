#!/usr/bin/env bash
# launcher-card-session.sh doors|screens|search|join: tests/test_launcher_card.sh's nested halves. The repo's Hyprland config and shell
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
#   search: the column is the one search. Typing puts the ranked list where the grid was with the column, its layer and
#     the field where they were in every sample of the fade, and clearing brings the grid back; apps, a file with its
#     folder on the second line, a command with its keycaps and the web row last answer one query; a long German name
#     takes two lines and a Khmer one is whole; a copied line shows only in the clipboard scope; the clipboard and
#     emoji shortcuts open their scopes, switch in place and close on the same shortcut; every row's text and second
#     line are 4.5:1 or more on what is behind them, dark and light; and from the keystroke to the first rows no frame
#     is late (KOOMPI_LAUNCHPAD_FRAMES=1); a frame's 50 ms is not judged in the power-saver profile, which is slow for
#     every program: there the slowest frame is reported in a skip line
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
    for tool in kitty wtype cliphist fd; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the $part part not run"; exit 0; }
    done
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
    # read here: the session has no system bus. A machine without profiles is judged
    LAUNCHER_PROFILE="$(powerprofilesctl get 2> /dev/null)"
    export LAUNCHER_PROFILE="${LAUNCHER_PROFILE:-none}"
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

# ---- the list (parts search and join)
keys() { qs -c koompi ipc call launchpad keys 2> /dev/null; }
rows() { keys | jq -c '[.rows[] | select(. != null)]'; }
mode_is() { local i; for i in $(seq 1 30); do [[ "$(prop mode)" == "$1" ]] && return 0; sleep 0.1; done; return 1; }
# apps, a file and a copied line that all answer "zebrafinch", in this session's own HOME and cache
list_fixtures() {
    mkdir -p "$HOME/Documents/reports"
    echo notes > "$HOME/Documents/reports/zebrafinch-field-notes-for-the-quarterly-review-of-the-northern-provinces-2026.md"
    printf '[Desktop Entry]\nType=Application\nName=Zebrafinch Donaudampfschifffahrtsgesellschaft Einstellungen\nComment=Lange Namen brauchen zwei Zeilen\nExec=true de\nIcon=application-x-executable\n' > "$XDG_DATA_HOME/applications/zebrafinch-de.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Zebrafinch កម្មវិធីកំណត់ត្រា\nComment=កម្មវិធីសម្រាប់សរសេរកំណត់ត្រា\nExec=true km\nIcon=application-x-executable\n' > "$XDG_DATA_HOME/applications/zebrafinch-km.desktop"
    printf 'zebrafinch-secret-pass' | cliphist store 2>> "$HOME/cliphist.err"
    if command -v magick > /dev/null 2>&1; then magick -size 320x180 gradient:'#d08b5b-#4a6b8a' png:- | cliphist store 2>> "$HOME/cliphist.err"; fi
}
# WCAG contrast of text $1 (#rrggbb or #aarrggbb) over the opaque pixel $2 (#rrggbb)
contrast() {
    awk -v f="${1#\#}" -v b="${2#\#}" 'function hex(s, i) { return strtonum("0x" substr(s, i, 2)) / 255 }
        function lin(c) { return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4 }
        BEGIN { a = 1; o = 1; if (length(f) == 8) { a = hex(f, 1); o = 3 }
            for (i = 0; i < 3; i++) { t = hex(f, o + 2 * i) * a + hex(b, 1 + 2 * i) * (1 - a); L += lin(t) * (i == 0 ? 0.2126 : i == 1 ? 0.7152 : 0.0722); M += lin(hex(b, 1 + 2 * i)) * (i == 0 ? 0.2126 : i == 1 ? 0.7152 : 0.0722) }
            if (L < M) { t = L; L = M; M = t } printf "%.2f", (L + 0.05) / (M + 0.05) }'
}
# every row on screen: its text and its second line against the pixel behind the row's right end (the plate on the
# current row, the column elsewhere); "worst name" or a failure. $1 names the case.
list_contrast() {
    local state lx ly fg sub worst=99 at="" name x y w px c shot="$HOME/contrast.png"
    state="$(keys)"
    read -r lx ly < <(hyprctl layers -j | jq -r --arg m "$a" '[.[$m].levels[][] | select(.namespace == "quickshell:launchpad")] | first | "\(.x) \(.y)"')
    lx=$(( lx - $(mon "$a" .x) )); ly=$(( ly - $(mon "$a" .y) ))
    fg="$(jq -r .fg <<< "$state")"; sub="$(jq -r .subtext <<< "$state")"
    grim -o "$a" "$shot"
    while IFS=$'\t' read -r name x y w quiet; do
        px="$(magick "$shot" -crop "1x1+$(( lx + x + w / 2 - 4 ))+$(( ly + y ))" -depth 8 txt:- | tail -1 | grep -o '#[0-9A-Fa-f]\{6\}' | head -1)"
        # the second line's colour is the row's own: the current row's is its text's
        for c in "$fg" "${quiet:-$sub}"; do
            got="$(contrast "$c" "$px")"
            awk -v g="$got" 'BEGIN { exit !(g < 4.5) }' && fail "$1: '$name' reads $got:1 ($c on $px), under 4.5:1"
            awk -v g="$got" -v w="$worst" 'BEGIN { exit !(g < w) }' && { worst=$got; at="$name ($c on $px)"; }
        done
    done < <(jq -r '.rows[] | select(. != null) | [.name, .x, .y, .w, .quiet] | @tsv' <<< "$state")
    [[ -n $at ]] || fail "$1: no row to measure"
    echo "INFO $1: text and second line on every row, worst $worst:1 at $at"
}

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

# a session of its own
if [[ $part == search ]]; then
    list_fixtures
    mkdir -p "$XDG_STATE_HOME/quickshell/user/generated"
    palette() { jq -c ".$1 | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$XDG_STATE_HOME/quickshell/user/generated/colors.json"; }
    palette dark
    # a solid bar: without koompi-shelld's window list the glass has nothing to read (the join part measures glass)
    echo '{"windows": {"workspaceHelp": false}, "policies": {"ai": 0}, "bar": {"smartTransparency": false}}' > "$HOME/.config/koompi/config.json"
    export KOOMPI_LAUNCHPAD_FRAMES=1
    focus "$a"
    start_shell
    shell_lives_or_quit "start"

    # grid to list and back, with nothing moving
    before=$failed
    call launchpad open
    opened_is true && sleep 0.9
    [[ "$(prop mode)" == grid ]] || fail "nothing typed: the column shows '$(prop mode)', not the grid"
    grid_card="$(prop card)"; grid_layer="$(layer_on "$a")"
    t0=$(date +%s%N)
    # one key first, as a hand types: the frame log below times that key alone
    wtype z &
    typer=$!
    moved=""; fades=0; n=0
    while (( ($(date +%s%N) - t0) / 1000000 < 900 )); do
        got="$(prop card)|$(layer_on "$a")"; l="$(prop listed)"
        n=$(( n + 1 ))
        [[ $got == "$grid_card|$grid_layer" ]] || moved+=" $got"
        awk -v l="$l" 'BEGIN { exit !(l > 0 && l < 1) }' && fades=$(( fades + 1 ))
    done
    wait "$typer"
    frames="$(prop frames)"
    wtype ebrafinch
    [[ -z $moved ]] || fail "typing moved the column or its layer from $grid_card|$grid_layer:$(cut -c1-200 <<< "$moved")"
    (( fades >= 1 )) || fail "no sample caught the grid and the list part way through one fade ($n samples)"
    mode_is list || fail "typing left the column on '$(prop mode)', not the list"
    [[ "$(prop query)" == zebrafinch && "$(prop searching)" == true ]] || fail "the field does not hold what was typed with the keyboard in it (query '$(prop query)', searching $(prop searching))"
    echo "INFO grid to list: $n samples of the column and its layer, all at $grid_card|$grid_layer, $fades of them mid-fade"
    sleep 1.2
    got="$(rows)"
    jq -e '.[0].heading != "" and (map(.name) | index("Zebrafinch Probe")) != null' <<< "$got" > /dev/null || fail "the list does not lead with a heading and hold the app: $(jq -c 'map(.name)' <<< "$got")"
    jq -e 'map(select(.name | test("field-notes"))) | length == 1 and (.[0].detail | test("Documents/reports")) and (.[0].lines == 1)' <<< "$got" > /dev/null \
        || fail "the file row is not one line of name over its folder: $(jq -c 'map(select(.name | test("field-notes")))' <<< "$got")"
    jq -e 'map(select(.name | test("Donaudampf"))) | length == 1 and .[0].lines == 2 and (.[0].cut | not)' <<< "$got" > /dev/null \
        || fail "the long German name does not take two lines whole: $(jq -c 'map(select(.name | test("Donaudampf")) | {name, lines, cut})' <<< "$got")"
    jq -e 'map(select(.name | test("កម្មវិធី"))) | length == 1 and (.[0].cut | not) and (.[0].detailCut | not)' <<< "$got" > /dev/null \
        || fail "the Khmer name or its second line is cut: $(jq -c 'map(select(.name | test("កម្មវិធី")) | {name, lines, cut, detailCut})' <<< "$got")"
    jq -e 'map(select(.name | test("secret"))) | length == 0' <<< "$got" > /dev/null || fail "a copied line shows in a query without the clipboard's sigil: $(jq -c 'map(.name)' <<< "$got")"
    jq -e '[.[] | select(.heading != "") | .heading] | length >= 2 and (unique | length) == length' <<< "$got" > /dev/null || fail "the sections' headings are not one each: $(jq -c 'map(.heading)' <<< "$got")"
    [[ "$(prop card)|$(layer_on "$a")" == "$grid_card|$grid_layer" ]] || fail "the late rows moved the column: $(prop card)|$(layer_on "$a")"
    echo "INFO zebrafinch: $(jq -c 'map((if .heading != "" then "[" + .heading + "] " else "" end) + .name[0:28])' <<< "$got")"
    list_contrast "dark"
    [[ -n ${LAUNCHER_SHOTS:-} ]] && { mkdir -p "$LAUNCHER_SHOTS"; grim -o "$a" "$LAUNCHER_SHOTS/list-dark.png"; }
    wtype -k Down -k Down; sleep 0.4
    jq -e '.current == 2 and ([.rows[] | select(. != null and .ring)] | length) == 1 and .rows[2].ring and .field' <<< "$(keys)" > /dev/null || fail "Down twice does not put the one ring on the third row with the keys still in the field: $(keys | jq -c '{current, field, rings: [.rows[] | select(. != null and .ring) | .name]}')"
    wtype -k Escape; sleep 0.5
    [[ "$(prop mode)" == grid && -z "$(prop query)" && "$(prop opened)" == true ]] || fail "Escape with a query did not bring the grid back (mode $(prop mode), query '$(prop query)', opened $(prop opened))"
    [[ "$(prop card)" == "$grid_card" ]] || fail "back on the grid the column is $(prop card), not $grid_card"
    (( failed == before )) && echo "PASS typing puts the ranked list where the grid was and Escape brings the grid back, the column and its layer at $grid_card in every sample; an app, a file over its folder, a German name on two lines and a Khmer one whole answer one query, and the copied line does not"

    # a command with its chord, and the web row last
    before=$failed
    wtype night; sleep 1.5
    got="$(rows)"
    jq -e 'map(select(.name | test("[Nn]ight"))) | length >= 1' <<< "$got" > /dev/null || fail "'night' finds no command: $(jq -c 'map(.name)' <<< "$got")"
    jq -e '.[-1].heading != "" or (.[-1].detail | length) > 0' <<< "$got" > /dev/null || fail "the last row says nothing of what it is: $(jq -c '.[-1]' <<< "$got")"
    echo "INFO night: $(jq -c 'map((if .heading != "" then "[" + .heading + "] " else "" end) + .name[0:28] + " / " + .detail[0:20])' <<< "$got")"
    wtype -k Escape; sleep 0.4
    wtype 2+2; sleep 1.5
    jq -e 'map(select(.name == "4")) | length == 1' <<< "$(rows)" > /dev/null || fail "'2+2' does not answer 4: $(rows | jq -c 'map(.name)')"
    wtype -k Escape; sleep 0.4
    (( failed == before )) && echo "PASS a command and a sum answer in the column"

    # first keystroke: what the window drew from the key to the first rows
    before=$failed
    key="$(grep -o 'key@[0-9]*' <<< "$frames" | head -1 | cut -d@ -f2)"; first="$(grep -o 'rows@[0-9]*' <<< "$frames" | head -1 | cut -d@ -f2)"
    if [[ -z $key || -z $first ]]; then
        fail "the frame log has no key or rows mark: $(cut -c1-300 <<< "$frames")"
    else
        open_first="$(tr ' ' '\n' <<< "$frames" | awk -F: 'NF == 2 { print $1; exit }')"
        # each frame from the key to 250 ms past the first rows, as ms since the frame before it, or since the key for the
        # first (the window draws nothing while nothing changes, so its own gap is the wait for the key)
        gaps="$(tr ' ' '\n' <<< "$frames" | awk -F: -v k="$key" -v r="$first" 'NF == 2 && $1 >= k && $1 <= r + 250 { print $1 - (n++ ? p : k) } NF == 2 { p = $1 }' | tr '\n' ' ')"
        worst="$(tr ' ' '\n' <<< "$gaps" | sort -n | tail -1)"
        echo "INFO frames, power profile $LAUNCHER_PROFILE: the first frame ${open_first} ms after open; the key at ${key} ms, the first rows at ${first} ms ($(( first - key )) ms later); from the key to 250 ms past the rows, ms from each frame to the next: $gaps"
        (( first - key <= 100 )) || fail "the first rows came $(( first - key )) ms after the key, over 100 ms"
        [[ -n $worst ]] || fail "no frame was drawn between the key and the list standing"
        if [[ $LAUNCHER_PROFILE == power-saver ]]; then
            slowest=""
            echo "skip: the power profile is power-saver, so the 50 ms a frame may take is not judged: the slowest took ${worst:-?} ms between the first key and the list standing"
        else
            slowest=", no frame over ${worst} ms while the list comes in"
            (( ${worst:-0} <= 50 )) || fail "a frame took $worst ms between the first key and the list standing, over 50 ms (three frames at 60 Hz), in the $LAUNCHER_PROFILE power profile"
        fi
    fi
    (( failed == before )) && echo "PASS the first keystroke after open: rows $(( first - key )) ms after the key$slowest"
    call launchpad close; opened_is false; sleep 0.5

    # the scopes, by their shortcuts
    before=$failed
    scope() { printf '%s %s [%s]' "$(prop opened)" "$(prop mode)" "$(prop query)"; }
    shortcut launchpadClipboard; opened_is true && sleep 1.2
    [[ "$(scope)" == "true list [;]" ]] || fail "launchpadClipboard (Super+V) left '$(scope)', not the column on the clipboard scope"
    card_at "$a" "the clipboard scope"
    [[ $card_seen == "$grid_card" ]] || fail "the clipboard scope's column is $card_seen, not the grid's $grid_card"
    got="$(rows)"
    jq -e 'map(.name) | index("zebrafinch-secret-pass") != null' <<< "$got" > /dev/null || fail "the clipboard scope does not list the copied line: $(jq -c 'map(.name)' <<< "$got")"
    command -v magick > /dev/null 2>&1 && { jq -e 'map(select(.h > 100)) | length >= 1' <<< "$got" > /dev/null || fail "the copied picture is not drawn as a preview: $(jq -c 'map({name, h})' <<< "$got")"; }
    list_contrast "dark, clipboard"
    [[ -n ${LAUNCHER_SHOTS:-} ]] && grim -o "$a" "$LAUNCHER_SHOTS/clipboard-dark.png"
    shortcut launchpadEmoji; sleep 1.2
    [[ "$(scope)" == "true emoji [:]" ]] || fail "launchpadEmoji from the clipboard scope left '$(scope)', not the emoji scope in place"
    [[ "$(prop card)" == "$grid_card" ]] || fail "the emoji scope's column is $(prop card), not $grid_card"
    wtype -k Right -k Down; sleep 0.4
    jq -e '.mode == "emoji" and .current == 9 and .field' <<< "$(keys)" > /dev/null || fail "Right and Down in the emoji grid, 8 wide, do not land on the tenth: $(keys | jq -c '{mode, current, field}')"
    [[ -n ${LAUNCHER_SHOTS:-} ]] && grim -o "$a" "$LAUNCHER_SHOTS/emoji-dark.png"
    shortcut launchpadEmoji; opened_is false || fail "launchpadEmoji on the emoji scope did not close the column"
    sleep 0.5
    shortcut launchpadClipboard; opened_is true; sleep 0.5
    shortcut launchpadClipboard; opened_is false || fail "launchpadClipboard on the clipboard scope did not close the column"
    sleep 0.5
    call launchpad open; opened_is true && sleep 0.6
    [[ "$(scope)" == "true grid []" ]] || fail "opened after a scope, the column is '$(scope)', not the grid with nothing typed"
    call launchpad close; opened_is false; sleep 0.5
    (( failed == before )) && echo "PASS the clipboard and emoji shortcuts open their scopes in the one column, switch in place and close on the same shortcut; the next open is the grid"

    # light
    before=$failed
    palette light; sleep 3
    call launchpad open; opened_is true && sleep 0.8
    wtype zebrafinch; mode_is list; sleep 1.5
    list_contrast "light"
    [[ -n ${LAUNCHER_SHOTS:-} ]] && grim -o "$a" "$LAUNCHER_SHOTS/list-light.png"
    wtype -k Escape -k Escape; opened_is false
    shortcut launchpadClipboard; opened_is true && sleep 1.2
    list_contrast "light, clipboard"
    shortcut launchpadClipboard; opened_is false
    (( failed == before )) && echo "PASS every row's text and second line read 4.5:1 or more, dark and light, on the column and on the current row's plate"
    shell_lives_or_quit "after the list"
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
            wtype zebrafinch; sleep 1.2
            [[ "$(prop mode)" == list && "$(prop card)" == "$small" && "$(prop screen)" == "$b" ]] \
                || fail "at 1366x768 typing left mode $(prop mode), the column $(prop card) on $(prop screen), not the list in $small on $b"
            [[ -z "$(layer_on "$a")" ]] || fail "typing on $b put a launcher layer on $a"
            wtype -k Escape; sleep 0.4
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
    (( failed == before )) && echo "PASS on $b at 1366x768 the card is 4 by 4 and fits ($small), the list stands in it there and nowhere else, and the logo on $a brings it over"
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
    list_fixtures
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
        # the list where the grid was, at two heights: the join is the same join
        for typed in zebrafinch " probe"; do
            wtype "$typed"; sleep 1.5
            grim -o "$a" "$HOME/join-list-${spec// /-}.png"
            [[ "$(prop mode)" == list && "$(prop card)" == "$card" ]] || fail "the join, $name: typing left mode $(prop mode) and the column $(prop card), not the list in $card"
            seam="$(join_excess "$HOME/join-list-${spec// /-}.png" "$edge" 40 $(( w / 4 )) $(( w / 2 )) $(( w * 3 / 4 )) $(( w - 30 )))"
            (( ${seam%% *} <= 2 )) || fail "the join, $name: with $(rows | jq length) rows listed, a line between the bar and the column, a step ${seam%% *} (column:step/above/below${seam#* })"
            echo "INFO the join, $name: with $(rows | jq length) rows listed, worst ${seam%% *} (column:step/above/below${seam#* })"
        done
        # solid, the column's own fill is what the text is on; glass is the wallpaper through it, held to 4.5:1 by the bar's
        # floor under the column and by the current row's second line taking the text's colour on its plate
        list_contrast "the join, $name"
        cp "$HOME/contrast.png" "$HOME/join-list-${spec// /-}.png"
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
