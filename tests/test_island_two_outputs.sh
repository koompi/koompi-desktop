#!/usr/bin/env bash
# The island's tab and the island with two outputs. The repo's Hyprland config and shell run nested in a headless KWin
# with a second, headless output; the shell starts with focus on the first. The tab, the lower half of the KOOMPI star,
# sits in the bar at the top of the screen, in a layer of its own (quickshell:islandTab) that follows focus at rest;
# the island hangs under the bar's lower edge in its own layer (quickshell:island). Each case reads `hyprctl layers`
# against the output's edge and its reserved top (the bar's lower edge):
#   start, and moves between the outputs with no fullscreen window: the tab's layer at the output's top edge, centred,
#     the same geometry every time on the same output, and no island layer at rest
#   a fullscreen window on the second output, focus onto it and back, three times: the shell lives through it
#     (quickshell 0.3.2 crashed rebuilding the tab's window when its visibility read the window's own screen), the bar
#     is under the fullscreen window and so is no tab, and the tab comes back at the first output's top edge
#   open and close on the first output: the tab's layer is the same in every sample from the call to a second after it,
#     at rest, through the island's reveal and open; the island's layer at the bar's lower edge
#   the island opened over the fullscreen window takes the screen's edge, with no tab there
#   no line where the open island meets the bar: the shell again with koompi-shelld (glass needs its window list), over
#     a flat wallpaper and two split ones, glass and solid; down columns through the join, the step from the bar's last
#     row to the island's first is no larger than the largest step between neighbouring rows in the 9 rows either side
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
echo '{"windows": {"workspaceHelp": false}}' > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"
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
# "x,y wxh" of layer $2 (tab or island) on output $1, nothing when it has none
layer_on() {
    hyprctl -j layers | jq -r --arg m "$1" --arg ns "quickshell:$2" \
        '.[$m].levels // {} | [.[][] | select(.namespace == $ns)] | first // empty | "\(.x),\(.y) \(.w)x\(.h)"'
}
# the tab's layer as it should be on output $1: at its top edge, centred; "x,y" and "y" of the bar's lower edge
top_edge() { hyprctl -j monitors | jq -r --arg m "$1" '.[] | select(.name == $m) | .y'; }
bar_edge() { hyprctl -j monitors | jq -r --arg m "$1" '.[] | select(.name == $m) | .y + .reserved[1]'; }
centred() {
    local x="${2%%,*}" w="${2#* }" off
    w="${w%x*}"
    off=$(( 2 * (x - $(hyprctl -j monitors | jq --arg m "$1" '.[] | select(.name == $m) | .x')) + w - $(hyprctl -j monitors | jq --arg m "$1" '.[] | select(.name == $m) | .width') ))
    (( off >= -1 && off <= 1 ))
}
# waits up to 6 s for the tab's layer on output $1 at its top edge; prints its geometry, or where it is
tab_at_top() {
    local got="" y
    y="$(top_edge "$1")"
    for _ in $(seq 1 30); do
        got="$(layer_on "$1" islandTab)"
        [[ -n $got ]] && { local at="${got%% *}"; [[ ${at#*,} == "$y" ]] && { echo "$got"; return 0; }; }
        sleep 0.2
    done
    echo "${got:-no tab layer}"
    return 1
}
# the tab at rest on output $1 in case $2: at the top edge, centred, the geometry $3 when given, no island layer
tab_rests() {
    local got
    shell_lives "$2" || return 1
    got="$(tab_at_top "$1")" || { fail "$2: the tab on $1 is not at its top edge y $(top_edge "$1"): $got (the bar's lower edge is y $(bar_edge "$1"))"; return 1; }
    centred "$1" "$got" || fail "$2: the tab on $1 is not centred: $got"
    [[ -z ${3:-} || $got == "$3" ]] || fail "$2: the tab on $1 moved: $got, at start $3"
    [[ -z "$(layer_on "$1" island)" ]] || fail "$2: an island layer on $1 at rest: $(layer_on "$1" island)"
    rest_geometry="$got"
}

shell_lives "start" || { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }
for _ in $(seq 1 40); do [[ -n "$(layer_on "$a" islandTab)$(layer_on "$a" island)" ]] && break; sleep 0.5; done
rest_geometry=""
tab_rests "$a" "start with focus on $a"
on_a="$rest_geometry"

before=$failed
on_b=""
for i in 1 2; do
    (( dead )) && break
    focus "$b"
    tab_rests "$b" "no fullscreen window, focus onto $b ($i)" "$on_b"
    on_b="$rest_geometry"
    [[ -z "$(layer_on "$a" islandTab)" ]] || fail "no fullscreen window, focus onto $b ($i): a tab stayed on $a"
    focus "$a"
    tab_rests "$a" "no fullscreen window, back on $a ($i)" "$on_a"
done
(( failed == before )) && echo "PASS the tab in the bar at the top edge, centred, at start and on every move with no fullscreen window: $a $on_a, $b $on_b"

focus "$b"
sleep 0.5
if command -v kitty > /dev/null 2>&1; then app=(kitty); class=kitty; else app=(kdialog --msgbox island-two-outputs); class=org.kde.kdialog; fi
"${app[@]}" > /dev/null 2>&1 &
client=$!
for _ in $(seq 1 50); do hyprctl -j clients | jq -e --arg c "$class" 'any(.[]; .class == $c)' > /dev/null && break; sleep 0.2; done
hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })' > /dev/null
for _ in $(seq 1 25); do hyprctl -j clients | jq -e --arg c "$class" 'any(.[]; .class == $c and .fullscreen > 0)' > /dev/null && break; sleep 0.2; done
hyprctl -j clients | jq -e --arg c "$class" --argjson id "$(hyprctl -j monitors | jq --arg b "$b" '.[] | select(.name == $b) | .id')" \
    'any(.[]; .class == $c and .fullscreen > 0 and .monitor == $id)' > /dev/null || fail "no fullscreen window on $b: $(hyprctl -j clients | jq -c 'map({class, monitor, fullscreen})')"

before=$failed
for i in 1 2 3; do
    focus "$a"
    sleep 0.3
    focus "$b"
    sleep 1
    shell_lives "fullscreen window on $b, focus onto it ($i)" || break
    [[ -z "$(layer_on "$b" islandTab)" ]] || fail "fullscreen window on $b, focus onto it ($i): a tab over the fullscreen window: $(layer_on "$b" islandTab)"
    [[ -z "$(layer_on "$a" islandTab)" ]] || fail "fullscreen window on $b, focus onto it ($i): the tab stayed on $a"
    focus "$a"
    tab_rests "$a" "fullscreen window on $b, back on $a ($i)" "$on_a"
    (( dead )) && break
done
(( failed == before )) && echo "PASS a fullscreen window on $b: the shell lives through focus onto it and back, no tab over it, and the tab back in $a's bar at $on_a"

# every ~30 ms from the call to a second after it: the tab's layer, and the island's with the time it first showed
sample() {
    local t0 now call
    t0=$(date +%s%N)
    "$@" > /dev/null 2>&1 &
    call=$!
    while :; do
        now=$(( ($(date +%s%N) - t0) / 1000000 ))
        (( now > 1000 )) && break
        printf '%s|%s|%s\n' "$now" "$(layer_on "$a" islandTab)" "$(layer_on "$a" island)"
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
        moved="$(awk -F'|' -v want="$on_a" '$2 != want { print $1 "ms " ($2 == "" ? "none" : $2) }' <<< "$frames" | head -3 | tr '\n' ';')"
        [[ -z $moved ]] || fail "$step on $a: the tab's layer is not $on_a in every sample: $moved"
        first="$(awk -F'|' '$3 != "" { print $1; exit }' <<< "$frames")"
        if [[ $step == open ]]; then
            [[ -n $first ]] || { fail "open on $a: no island layer within a second"; continue; }
            during="$(awk -F'|' -v f="$first" '$1 >= f && $1 <= f + 400' <<< "$frames" | wc -l)"
            (( during >= 5 )) || fail "open on $a: only $during samples in the island's first 400 ms, too few to see its reveal"
            edge="$(bar_edge "$a")"
            off="$(awk -F'|' -v y="$edge" '$3 != "" { split($3, g, /[, ]/); if (g[2] != y) print $1 "ms " $3 }' <<< "$frames" | head -3 | tr '\n' ';')"
            [[ -z $off ]] || fail "open on $a: the island's layer is not at the bar's lower edge y $edge: $off"
            echo "INFO open on $a: $(wc -l <<< "$frames") samples, the island's layer from ${first} ms, $during of them in its first 400 ms; the tab $on_a in each"
        else
            last="$(tail -1 <<< "$frames")"
            [[ -z ${last##*|} ]] || fail "close on $a: the island's layer is still there a second later: ${last##*|}"
        fi
    done
    shell_lives "after the open and close on $a" && tab_rests "$a" "after the open and close on $a" "$on_a"
    (( failed == before )) && echo "PASS open and close on $a: the tab's layer at $on_a in every sample, at rest, through the reveal and open; the island at the bar's lower edge"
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
    [[ -z "$(layer_on "$b" islandTab)" ]] || fail "the island open over the fullscreen window on $b: a tab there: $(layer_on "$b" islandTab)"
    qs -c koompi ipc call island close > /dev/null 2>&1
    sleep 1
    focus "$a"
    tab_rests "$a" "after the island opened and closed over the fullscreen window, back on $a" "$on_a"
    (( failed == before )) && echo "PASS the island opened over the fullscreen window on $b takes the screen's edge, no tab there, and the tab back in $a's bar"
fi

# the worst step across the join at row $2 in shot $1, down columns $3...: the change from the bar's last row to the
# island's first, less the largest change between neighbouring rows in the 9 rows above and the 9 below; "worst x:step/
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
    size="$(hyprctl -j monitors | jq -r --arg m "$a" '.[] | select(.name == $m) | "\(.width)x\(.height)"')"
    wide="${size%x*}"
    magick -size "$size" xc:'#6a7080' "$HOME/flat.png"
    # the bar's strip and a hundred rows under it one way, the rest the other: the band under the island is not the bar's
    magick -size "$size" xc:'#d0d4dc' -fill '#1a1d24' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/dark-top.png"
    magick -size "$size" xc:'#20232a' -fill '#e4e6ea' -draw "rectangle 0,0 $(( wide - 1 )),139" "$HOME/light-top.png"
    focus "$a"
    KOOMPI_SHELLD="$HOME/stubs/koompi-shelld-real" qs -c koompi >> "$HOME/qs.log" 2>&1 &
    QS=$!
    for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
    sleep 2
    for spec in "glass dark-top" "glass light-top" "glass flat" "solid dark-top"; do
        bar="${spec%% *}" wall="$HOME/${spec#* }.png" name="${spec#* } $bar"
        shell_lives "the join, $name" || break
        jq --arg w "$wall" --argjson g "$([[ $bar == glass ]] && echo true || echo false)" \
            '.background.wallpaperPath = $w | .bar.smartTransparency = $g' "$HOME/.config/koompi/config.json" > "$HOME/config.tmp" \
            && mv "$HOME/config.tmp" "$HOME/.config/koompi/config.json"
        sleep 4
        qs -c koompi ipc call island page day > /dev/null 2>&1
        sleep 1.5
        got="$(layer_on "$a" island)"
        [[ -n $got ]] || { fail "the join, $name: no island layer on $a"; continue; }
        x="${got%%,*}" y="${got%% *}" w="${got#* }"
        y="${y#*,}" w="${w%x*}"
        [[ $y == "$(bar_edge "$a")" ]] || fail "the join, $name: the island's layer at y $y, not the bar's lower edge $(bar_edge "$a")"
        grim -o "$a" "$HOME/join-${spec// /-}.png"
        qs -c koompi ipc call island close > /dev/null 2>&1
        # through the body, inside the fillets, either side of the bar's centre and away from it
        m=24
        seam="$(join_excess "$HOME/join-${spec// /-}.png" "$y" $(( x + m + 8 )) $(( x + m + (w - 2 * m) / 8 )) $(( x + w - m - (w - 2 * m) / 8 )) $(( x + w - m - 8 )))"
        (( ${seam%% *} <= 2 )) || fail "the join, $name: a line between the bar and the island, a step ${seam%% *} levels past the rows either side (column:step/above/below${seam#* })"
        echo "INFO the join, $name: worst ${seam%% *} past the rows either side (column:step/above/below${seam#* })"
        sleep 1
    done
    # glass is the wallpaper through the bar: over the same split wallpaper the bar is not the solid one
    glass="$(magick "$HOME/join-glass-dark-top.png" -crop "1x1+$(( wide / 4 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    solid="$(magick "$HOME/join-solid-dark-top.png" -crop "1x1+$(( wide / 4 ))+30" -depth 8 txt:- 2> /dev/null | tail -1 | grep -o '#[0-9A-F]\{6\}')"
    [[ -n $glass && $glass != "$solid" ]] || fail "the join: the glass bar is the solid one ($glass and $solid), the glass cases measured nothing"
    (( failed == before )) && echo "PASS no line between the bar and the open island, glass over a wallpaper split under the bar either way and flat, and solid"
fi

shell_lives "the end" || true
(( failed )) && { echo "shell log tail:"; tail -15 "$HOME/qs.log"; exit 1; }
echo "ok   island two outputs: the tab in the bar at the top edge on both outputs, still through every open and close, gone over a fullscreen window and back after it, the shell alive; the island under the bar's edge, at the screen's over a fullscreen window, and no line where it meets the bar"
