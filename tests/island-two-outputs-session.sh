#!/usr/bin/env bash
# The island and its tab with two outputs. The repo's Hyprland config and shell run nested in a headless KWin with a
# second, headless output; the shell starts with focus on the first. At rest the island is its tab, a strip of the bar
# let down under its centre with a chevron in it, drawn in the island's own window (quickshell:island), which
# follows focus at rest and keeps to no zone. Each case reads `hyprctl layers` against the output's edge and its reserved
# top (the bar's lower edge):
#   start, and moves between the outputs with no fullscreen window: one island layer, at the bar's lower edge and never
#     inside the bar's strip, across the output, as tall as the tab's 24 px target; the same geometry every time on the
#     same output; no layer of the old half logo (quickshell:islandTab)
#   a fullscreen window on the second output, focus onto it and back, three times, then 200 switches: the shell lives
#     through it (quickshell 0.3.2 crashed rebuilding the island's window when its visibility read the window's own
#     screen), there is no tab over the fullscreen window, and the tab comes back on the first output
#   open and close on the first output: in every sample from the call to a second after it there is one island layer,
#     the tab's own, its top on the bar's lower edge, never in the strip; it grows from the tab, and it never shrinks
#     (hyprland draws a shrunk layer's old frame squashed once, the tab torn), on the close too
#   the island opened over the fullscreen window takes the screen's edge, and leaves no tab there when it closes
#   no line where the tab and the open island meet the bar: the shell again with koompi-shelld (glass needs its window
#     list), dark and light, glass and solid, over a calm band, a busy band and a flat wallpaper; down columns through the
#     join, inside the tab beside its glyph, through its fillets and inside the open island, the step from the bar's last row to the island's
#     first is no more than 2 levels past the largest step between neighbouring rows in the 4 rows above (the bar under
#     its centre pill, which ends 5 rows over the edge) and the 9 below
# The nested session runs under prlimit --core=1, so a shell that crashes here never reaches systemd-coredump or the live
# desktop's crash toast; a crash is read from the shell's own crash folder and its pid.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

if [[ ${1:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
    done
    command -v kitty > /dev/null 2>&1 || command -v kdialog > /dev/null 2>&1 || { echo "skip: no kitty or kdialog for the fullscreen window"; exit 0; }
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    # the real daemon for the join's glass; without it that case is skipped
    ISLAND_SHELLD="${KOOMPI_SHELLD_BIN:-}"
    for candidate in "$HOME/.local/bin/koompi-shelld" "$REPO_ROOT/shell-services/target/release/koompi-shelld"; do
        [[ -n $ISLAND_SHELLD && -x $ISLAND_SHELLD ]] && break
        ISLAND_SHELLD="$candidate"
    done
    [[ -x $ISLAND_SHELLD ]] || ISLAND_SHELLD=""
    export ISLAND_SHELLD
    core=()
    command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
    "${core[@]}" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }

# the shell as a session starts it, with nothing of the host: no first-run greeting, no conflict dialog, no daemon
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
# the tab is off by default; this test is the tab's on two outputs, so it is on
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
client=""
cleanup() {
    [[ -n $client ]] && kill "$client" 2> /dev/null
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
focus() { hyprctl dispatch "hl.dsp.focus({ monitor = \"$1\" })" > /dev/null; }
focus "$a"

qs -c koompi >> "$HOME/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done

# the shell this test started is still the one running, and it never wrote a crash report
alive() {
    local state=""
    [[ -r /proc/$QS/stat ]] && state="$(sed 's/^.*) //' "/proc/$QS/stat" | cut -d' ' -f1)"
    [[ -n $state && $state != Z ]] && ! compgen -G "$crashes/*" > /dev/null
}
dead=0
# says once that the shell died; every case after it reads a shell that is not this one, so they stop
shell_lives() {
    (( dead )) && return 1
    alive && return 0
    fail "$1: the shell died (pid $QS gone or a crash report in $crashes)"
    dead=1
    return 1
}
# "x,y wxh" of layer quickshell:$2 on output $1, nothing when it has none
layer_on() {
    hyprctl -j layers | jq -r --arg m "$1" --arg ns "quickshell:$2" \
        '.[$m].levels // {} | [.[][] | select(.namespace == $ns)] | first // empty | "\(.x),\(.y) \(.w)x\(.h)"'
}
# how many of the island's layers, its own or any other quickshell:island*, output $1 has
island_layers() {
    hyprctl -j layers | jq -r --arg m "$1" '.[$m].levels // {} | [.[][] | select(.namespace | startswith("quickshell:island"))] | length'
}
mon() { hyprctl -j monitors | jq -r --arg m "$1" ".[] | select(.name == \$m) | $2"; }
top_edge() { mon "$1" .y; }
bar_edge() { mon "$1" '.y + .reserved[1]'; }
# "x,y wxh" $2 on output $1 hangs from the bar's lower edge across the output, never in the bar's strip, and is as
# tall as $3 at most (the tab) or at least $4 (the open island); prints what is wrong
hangs() {
    local at="${2%% *}" size="${2#* }" x y w h edge
    x="${at%,*}" y="${at#*,}" w="${size%x*}" h="${size#*x}" edge="$(bar_edge "$1")"
    (( y >= edge )) || { echo "inside the bar's strip: y $y above the bar's lower edge $edge"; return 1; }
    (( y == edge )) || { echo "its top at y $y, not on the bar's lower edge $edge"; return 1; }
    (( x == $(mon "$1" .x) && w == $(mon "$1" .width) )) || { echo "not across the output: $2"; return 1; }
    [[ -z ${3:-} ]] || (( h <= $3 )) || { echo "taller than the tab: $h"; return 1; }
    [[ -z ${4:-} ]] || (( h >= $4 )) || { echo "shorter than an open island: $h"; return 1; }
}
# waits up to 6 s for the tab on output $1: one island layer hanging from the bar's lower edge, $2 px tall at most when
# given; prints it
tab_hangs() {
    local got="" why=""
    for _ in $(seq 1 30); do
        got="$(layer_on "$1" island)"
        [[ -n $got ]] && (( $(island_layers "$1") == 1 )) && why="$(hangs "$1" "$got" "${2:-}")" && { echo "$got"; return 0; }
        sleep 0.2
    done
    echo "${got:-no island layer} ${why}"
    return 1
}
# the tab at rest on output $1 in case $2: hanging from the bar's edge, the geometry $3 when given, no half logo's layer
tab_rests() {
    local got
    shell_lives "$2" || return 1
    got="$(tab_hangs "$1" 24)" || { fail "$2: the tab on $1 does not hang from the bar's lower edge y $(bar_edge "$1"): $got"; return 1; }
    [[ -z ${3:-} || $got == "$3" ]] || fail "$2: the tab on $1 moved: $got, at start $3"
    [[ -z "$(layer_on "$1" islandTab)" ]] || fail "$2: the half logo's layer is still on $1: $(layer_on "$1" islandTab)"
    rest_geometry="$got"
}

shell_lives "start" || { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }
for _ in $(seq 1 40); do [[ -n "$(layer_on "$a" island)" ]] && break; sleep 0.5; done
rest_geometry=""
tab_rests "$a" "start with focus on $a"
on_a="$rest_geometry"
# the tab as IslandMetrics makes it at the shipped text step (tests/test_island_bar_surface.sh holds the formulas): its
# body 45x17 with a 16 px glyph, a 6 px fillet each side at the bar, and a window at rest as tall as its 24 px target
tab_h=17 tab_w=45 glyph=16 fillet=6 target=24
[[ ${on_a##*x} == "$target" ]] || fail "start: the island's window at rest is ${on_a##*x} px tall, not the tab's $target px target"

before=$failed
on_b=""
for i in 1 2; do
    (( dead )) && break
    focus "$b"
    tab_rests "$b" "no fullscreen window, focus onto $b ($i)" "$on_b"
    on_b="$rest_geometry"
    [[ -z "$(layer_on "$a" island)" ]] || fail "no fullscreen window, focus onto $b ($i): the tab stayed on $a"
    focus "$a"
    tab_rests "$a" "no fullscreen window, back on $a ($i)" "$on_a"
done
(( failed == before )) && echo "PASS the tab hangs from the bar's lower edge, $tab_h px tall, at start and on every move with no fullscreen window: $a $on_a, $b $on_b"

focus "$b"
sleep 0.5
if command -v kitty > /dev/null 2>&1; then app=(kitty); class=kitty; else app=(kdialog --msgbox island-two-outputs); class=org.kde.kdialog; fi
"${app[@]}" > /dev/null 2>&1 &
client=$!
for _ in $(seq 1 50); do hyprctl -j clients | jq -e --arg c "$class" 'any(.[]; .class == $c)' > /dev/null && break; sleep 0.2; done
hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })' > /dev/null
for _ in $(seq 1 25); do hyprctl -j clients | jq -e --arg c "$class" 'any(.[]; .class == $c and .fullscreen > 0)' > /dev/null && break; sleep 0.2; done
hyprctl -j clients | jq -e --arg c "$class" --argjson id "$(mon "$b" .id)" \
    'any(.[]; .class == $c and .fullscreen > 0 and .monitor == $id)' > /dev/null || fail "no fullscreen window on $b: $(hyprctl -j clients | jq -c 'map({class, monitor, fullscreen})')"

before=$failed
for i in 1 2 3; do
    focus "$a"
    sleep 0.3
    focus "$b"
    sleep 1
    shell_lives "fullscreen window on $b, focus onto it ($i)" || break
    [[ -z "$(layer_on "$b" island)" ]] || fail "fullscreen window on $b, focus onto it ($i): a tab over the fullscreen window: $(layer_on "$b" island)"
    [[ -z "$(layer_on "$a" island)" ]] || fail "fullscreen window on $b, focus onto it ($i): the tab stayed on $a"
    focus "$a"
    tab_rests "$a" "fullscreen window on $b, back on $a ($i)" "$on_a"
    (( dead )) && break
done
for i in $(seq 1 100); do
    (( dead )) && break
    focus "$b"
    sleep 0.1
    focus "$a"
    sleep 0.1
    (( i % 25 == 0 )) && { shell_lives "fullscreen window on $b, $(( 2 * i )) focus switches" || break; }
done
tab_rests "$a" "fullscreen window on $b, back on $a after 200 focus switches" "$on_a"
(( failed == before )) && echo "PASS a fullscreen window on $b: the shell lives through focus onto it and back, then 200 switches, no tab over it, and the tab back under $a's bar at $on_a"

# every ~30 ms from the call to a second after it: how many island layers, and the island's
sample() {
    local t0 now call
    t0=$(date +%s%N)
    "$@" > /dev/null 2>&1 &
    call=$!
    while :; do
        now=$(( ($(date +%s%N) - t0) / 1000000 ))
        (( now > 1000 )) && break
        printf '%s|%s|%s\n' "$now" "$(island_layers "$a")" "$(layer_on "$a" island)"
        sleep 0.03
    done
    wait "$call"
}
before=$failed
if shell_lives "open on $a"; then
    focus "$a"
    sleep 0.5
    for step in open close; do
        frames="$(sample qs -c koompi ipc call island "$step")"
        many="$(awk -F'|' '$2 != 1 { print $1 "ms " $2 " layers" }' <<< "$frames" | head -3 | tr '\n' ';')"
        [[ -z $many ]] || fail "$step on $a: not one island layer in every sample: $many"
        loose=""
        while IFS='|' read -r ms _ got; do
            why=""
            [[ -n $got ]] && why="$(hangs "$a" "$got")" || loose+="${ms}ms ${got:-none} ${why};"
        done <<< "$frames"
        [[ -z $loose ]] || fail "$step on $a: the island does not hang from the bar's lower edge in every sample: $(cut -d';' -f1-3 <<< "$loose")"
        shrink="$(awk -F'|' '{ split($3, g, "x"); h = g[2] + 0 } h > 0 && h < m { print $1 "ms " m " to " h; exit } h > m { m = h }' <<< "$frames")"
        [[ -z $shrink ]] || fail "$step on $a: the island's layer shrank, and hyprland draws its old frame squashed once: $shrink"
        tall="$(awk -F'|' '{ split($3, g, "x"); if (g[2] > m) m = g[2] } END { print m + 0 }' <<< "$frames")"
        if [[ $step == open ]]; then
            [[ "$(head -1 <<< "$frames" | cut -d'|' -f3)" == "$on_a" ]] || fail "open on $a: the first sample is not the tab: $(head -1 <<< "$frames")"
            (( tall > 3 * tab_h )) || fail "open on $a: the island's layer never grew past the tab: $tall px at most"
            echo "INFO open on $a: $(wc -l <<< "$frames") samples, one island layer in each at the bar's edge, from the tab ($on_a) to $tall px tall"
        fi
    done
    (( failed == before )) && echo "PASS open and close on $a: one island layer in every sample, hanging from the bar's lower edge, the tab growing into the island, and the layer never shrinking"
fi

before=$failed
if shell_lives "open over the fullscreen window on $b"; then
    focus "$b"
    sleep 0.5
    qs -c koompi ipc call island open > /dev/null 2>&1
    got=""
    for _ in $(seq 1 30); do got="$(layer_on "$b" island)"; [[ -n $got ]] && break; sleep 0.2; done
    y="${got%% *}"; y="${y#*,}"
    [[ -n $got && $y == "$(top_edge "$b")" ]] || fail "the island opened over the fullscreen window on $b is at '${got:-no island layer}', not at the screen's edge y $(top_edge "$b")"
    qs -c koompi ipc call island close > /dev/null 2>&1
    sleep 1
    [[ -z "$(layer_on "$b" island)" ]] || fail "the island closed over the fullscreen window on $b: a tab there: $(layer_on "$b" island)"
    focus "$a"
    tab_rests "$a" "after the island opened and closed over the fullscreen window, back on $a" "$on_a"
    (( failed == before )) && echo "PASS the island opened over the fullscreen window on $b takes the screen's edge, leaves no tab there, and the tab is back under $a's bar"
fi

# the worst step across the join at row $2 in shot $1, down columns $3...: the change from the bar's last row to the
# island's first, less the largest change between neighbouring rows in the 4 rows above and the 9 below; "worst x:step/
# above/below ..."
join_excess() {
    local img=$1 join=$2 worst=-255 details="" x got
    shift 2
    for x in "$@"; do
        got="$(magick "$img" -crop "1x20+$x+$(( join - 10 ))" +repage -depth 8 txt:- | awk -F'[()]' 'NR > 1 { split($2, c, ","); r[NR-2] = c[1]; g[NR-2] = c[2]; b[NR-2] = c[3] }
            function d(i,  m, v) { m = r[i] - r[i+1]; if (m < 0) m = -m; v = g[i] - g[i+1]; if (v < 0) v = -v; if (v > m) m = v; v = b[i] - b[i+1]; if (v < 0) v = -v; if (v > m) m = v; return m }
            END { a = 0; for (i = 6; i < 9; i++) if (d(i) > a) a = d(i); u = 0; for (i = 10; i < 19; i++) if (d(i) > u) u = d(i); print d(9) - (a > u ? a : u), d(9) "/" a "/" u }')"
        (( ${got%% *} > worst )) && worst=${got%% *}
        details+=" $x:${got#* }"
    done
    echo "$worst$details"
}
# the same down columns through the tab's fillets, which end a row or two under the join: the step at the join less the
# largest in the rows above alone
fillet_excess() {
    local img=$1 join=$2 worst=-255 details="" x got
    shift 2
    for x in "$@"; do
        got="$(magick "$img" -crop "1x20+$x+$(( join - 10 ))" +repage -depth 8 txt:- | awk -F'[()]' 'NR > 1 { split($2, c, ","); r[NR-2] = c[1]; g[NR-2] = c[2]; b[NR-2] = c[3] }
            function d(i,  m, v) { m = r[i] - r[i+1]; if (m < 0) m = -m; v = g[i] - g[i+1]; if (v < 0) v = -v; if (v > m) m = v; v = b[i] - b[i+1]; if (v < 0) v = -v; if (v > m) m = v; return m }
            END { a = 0; for (i = 6; i < 9; i++) if (d(i) > a) a = d(i); print d(9) - a, d(9) "/" a }')"
        (( ${got%% *} > worst )) && worst=${got%% *}
        details+=" $x:${got#* }"
    done
    echo "$worst$details"
}
before=$failed
if [[ -z ${ISLAND_SHELLD:-} ]] || ! command -v grim > /dev/null 2>&1 || ! command -v magick > /dev/null 2>&1; then
    echo "skip: no koompi-shelld, grim or magick, the join between the bar and the island not measured"
elif shell_lives "the join"; then
    kill "$QS" 2> /dev/null
    wait "$QS" 2> /dev/null
    # the daemon asked for its hyprland service alone, on no system bus, so it reads the nested session and nothing else
    printf '#!/usr/bin/env bash\nexport DBUS_SYSTEM_BUS_ADDRESS=unix:path=%q\njq -c --unbuffered %q | %q\n' "$HOME/no-system-bus" \
        'if .cmd == "subscribe" then .services |= map(select(. == "hyprland")) else . end' "$ISLAND_SHELLD" > "$HOME/stubs/koompi-shelld-real"
    chmod +x "$HOME/stubs/koompi-shelld-real"
    size="$(mon "$a" '"\(.width)x\(.height)"')"
    wide="${size%x*}"
    magick -size "$size" xc:'#6a7080' "$HOME/flat.png"
    # the bar's strip and a hundred rows under it one way, the rest the other: the band under the island is not the bar's;
    # busy, it is stripes across the band, calm it is one colour
    magick -size "$size" xc:'#d0d4dc' -fill '#1a1d24' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/dark-top.png"
    magick -size "$size" xc:'#20232a' -fill '#e4e6ea' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/light-top.png"
    magick -size "$size" xc:'#d0d4dc' \( -size "${wide}x140" xc:'#1a1d24' xc:'#e4c070' -fx 'i%29<13 ? u : v' \) -geometry +0+0 -composite "$HOME/busy-top.png"
    gen="$HOME/.local/state/quickshell/user/generated"
    mkdir -p "$gen"
    focus "$a"
    KOOMPI_SHELLD="$HOME/stubs/koompi-shelld-real" qs -c koompi >> "$HOME/qs.log" 2>&1 &
    QS=$!
    for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
    sleep 2
    cx=$(( $(mon "$a" .x) + wide / 2 ))
    for spec in "dark glass dark-top" "dark glass light-top" "dark glass busy-top" "dark solid busy-top" "light glass dark-top" "light glass busy-top" "light solid flat"; do
        read -r mode bar wall <<< "$spec"
        name="$mode $bar over ${wall%-top}"
        shell_lives "the join, $name" || break
        jq ".$mode | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$gen/colors.json"
        jq --arg w "$HOME/$wall.png" --argjson g "$([[ $bar == glass ]] && echo true || echo false)" \
            '.background.wallpaperPath = $w | .bar.smartTransparency = $g' "$HOME/.config/koompi/config.json" > "$HOME/config.tmp" \
            && mv "$HOME/config.tmp" "$HOME/.config/koompi/config.json"
        sleep 4
        # at rest: the tab, through its body beside the glyph, either side, and through the fillet each side of the body
        got="$(tab_hangs "$a")" || { fail "the join, $name: the tab does not hang from the bar's lower edge: $got"; continue; }
        edge="$(bar_edge "$a")"
        grim -o "$a" "$HOME/join-$mode-$bar-$wall-rest.png"
        seam="$(join_excess "$HOME/join-$mode-$bar-$wall-rest.png" "$edge" $(( cx - tab_w / 2 + 4 )) $(( cx - glyph / 2 - 4 )) $(( cx + glyph / 2 + 4 )) $(( cx + tab_w / 2 - 4 )))"
        (( ${seam%% *} <= 2 )) || fail "the join, $name: a line between the bar and the tab, a step ${seam%% *} levels past the rows either side (column:step/above/below${seam#* })"
        echo "INFO the join, $name, the tab: worst ${seam%% *} past the rows either side (column:step/above/below${seam#* })"
        seam="$(fillet_excess "$HOME/join-$mode-$bar-$wall-rest.png" "$edge" $(( cx - tab_w / 2 - 2 )) $(( cx + tab_w / 2 + 2 )))"
        (( ${seam%% *} <= 2 )) || fail "the join, $name: a line between the bar and the tab's fillets, a step ${seam%% *} levels past the rows above (column:step/above${seam#* })"
        echo "INFO the join, $name, the tab's fillets: worst ${seam%% *} past the rows above (column:step/above${seam#* })"
        # ISLAND_SHOTS=<dir> keeps the shots at rest and open, for crops
        [[ -z ${ISLAND_SHOTS:-} ]] || cp -- "$HOME/join-$mode-$bar-$wall-rest.png" "$ISLAND_SHOTS/rest-$mode-$bar-${wall%-top}.png"
        qs -c koompi ipc call island page day > /dev/null 2>&1
        sleep 1.5
        got="$(layer_on "$a" island)"
        why="$(hangs "$a" "$got" "" $(( 3 * tab_h )))" || { fail "the join, $name: the open island $why"; qs -c koompi ipc call island close > /dev/null 2>&1; continue; }
        grim -o "$a" "$HOME/join-$mode-$bar-$wall-open.png"
        [[ -z ${ISLAND_SHOTS:-} ]] || cp -- "$HOME/join-$mode-$bar-$wall-open.png" "$ISLAND_SHOTS/open-$mode-$bar-${wall%-top}.png"
        qs -c koompi ipc call island close > /dev/null 2>&1
        # through the open island's body, inside the fillets, either side of the bar's centre and away from it; its span
        # is where the open shot differs from the one at rest, a row under the bar's edge, the run of columns either
        # side of the tab, which is in both shots, with no gap wider than 8 px (the bar's hug corners differ too when the
        # open island raises the bar's tint, BarFloor, and they are not the island); 1%, since the shell draws its glass with
        # no grain: over a calm dark band the open island is within a few levels of the wallpaper it blurs
        span="$(magick "$HOME/join-$mode-$bar-$wall-open.png" "$HOME/join-$mode-$bar-$wall-rest.png" -compose difference -composite \
            -crop "${wide}x1+$(mon "$a" .x)+$(( edge + 2 ))" +repage -colorspace gray -threshold 1% txt:- \
            | awk -F'[,:]' -v c="$(( wide / 2 ))" -v g=8 'NR > 1 && /#FFFFFF/ { on[$1] = 1 } END {
                for (l = c; l > c - 60 && !on[l]; l--); for (r = c; r < c + 60 && !on[r]; r++);
                if (!on[l] || !on[r]) { print 0, 0; exit }
                for (i = l - 1; i >= l - g && i >= 0; i--) if (on[i]) l = i
                for (i = r + 1; i <= r + g; i++) if (on[i]) r = i
                print l, r }')"
        x=$(( $(mon "$a" .x) + ${span% *} )) w=$(( ${span#* } - ${span% *} + 1 ))
        (( w >= 3 * tab_w )) || { fail "the join, $name: the open island not found in the shot (columns $span)"; continue; }
        m=24
        seam="$(join_excess "$HOME/join-$mode-$bar-$wall-open.png" "$edge" $(( x + m + 8 )) $(( x + m + (w - 2 * m) / 8 )) $(( x + w - m - (w - 2 * m) / 8 )) $(( x + w - m - 8 )))"
        (( ${seam%% *} <= 2 )) || fail "the join, $name: a line between the bar and the open island, a step ${seam%% *} levels past the rows either side (column:step/above/below${seam#* })"
        echo "INFO the join, $name, open ${w} px wide: worst ${seam%% *} past the rows either side (column:step/above/below${seam#* })"
        sleep 1
    done
    # glass is the wallpaper through the bar: over the same busy band the bar is not the solid one
    glass="$(magick "$HOME/join-dark-glass-busy-top-rest.png" -crop "1x1+$(( wide / 4 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    solid="$(magick "$HOME/join-dark-solid-busy-top-rest.png" -crop "1x1+$(( wide / 4 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    [[ -n $glass && $glass != "$solid" ]] || fail "the join: the glass bar is the solid one ($glass and $solid), the glass cases measured nothing"
    (( failed == before )) && echo "PASS no line where the tab and the open island meet the bar: dark and light, glass and solid, over a calm band, a busy one and a flat wallpaper"
fi

shell_lives "the end" || true
(( failed )) && { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }
echo "ok   island two outputs: the tab hangs from the bar's lower edge on both outputs, follows focus, is gone over a fullscreen window and back after it through 200 switches, the shell alive; one island layer growing from the tab and back, never in the bar's strip, at the screen's edge over a fullscreen window, and no line where the tab or the island meets the bar"
