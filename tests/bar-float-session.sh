#!/usr/bin/env bash
# bar-float-session.sh: tests/test_bar_surface.sh's nested half. The repo's Hyprland config and the shell, with
# koompi-shelld for its window list, run nested in a headless KWin (tests/with-nested-hyprland.sh), over a bright
# wallpaper with smart transparency on. A floating window moved against the bar, five times: Hyprland keeps it where it
# was put (its top under the bar's zone, not pushed below it), and the bar's runtime file goes solid within 1.5 s; moved
# away, glass again within 1.5 s. Hyprland sends no event when a floating window moves, so the daemon's list never hears
# of it: the bar has to ask (BarUnder). Then a scratchpad's floating window (Telegram's, in special:telegram): shown
# clear of the bar, glass; moved against it, solid within 1.5 s; the scratchpad hidden, glass again within 1.5 s.
# The nested session runs under prlimit --core=1, so a shell that crashes here never reaches the live desktop.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

if [[ ${1:-} != --inner ]]; then
    for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq magick kitty; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, a floating window against the bar not run"; exit 0; }
    done
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
    BAR_SHELLD="${KOOMPI_SHELLD_BIN:-}"
    for candidate in "$HOME/.local/bin/koompi-shelld" "$REPO_ROOT/shell-services/target/release/koompi-shelld"; do
        [[ -n $BAR_SHELLD && -x $BAR_SHELLD ]] && break
        BAR_SHELLD="$candidate"
    done
    [[ -x $BAR_SHELLD ]] || { echo "skip: no koompi-shelld, the bar's window list cannot be had"; exit 0; }
    export BAR_SHELLD
    core=()
    command -v prlimit > /dev/null 2>&1 && core=(prlimit --core=1 --)
    "${core[@]}" "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "${BASH_SOURCE[0]}" --inner
    rc=$?
    (( rc == 77 )) && { echo "skip: Hyprland or KWin not installed"; exit 0; }
    exit "$rc"
fi

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }

mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$HOME/.local/state/quickshell/user" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$HOME/.local/state/quickshell/user/first_run.txt"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
# the daemon for the window list alone, with no system bus to reach
printf '#!/usr/bin/env bash\nexport DBUS_SYSTEM_BUS_ADDRESS=unix:path=%q\njq -c --unbuffered %q | %q\n' "$HOME/no-system-bus" \
    'if .cmd == "subscribe" then .services |= map(select(. == "hyprland")) else . end' "$BAR_SHELLD" > "$HOME/stubs/koompi-shelld"
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"
size="$(hyprctl -j monitors | jq -r '.[0] | "\(.width)x\(.height)"')"
magick -size "$size" xc:'#ececec' "$HOME/bright.png"
jq -n --arg w "$HOME/bright.png" '{"windows": {"workspaceHelp": false}, "policies": {"ai": 0}, "background": {"wallpaperPath": $w}, "bar": {"smartTransparency": true}}' \
    > "$HOME/.config/koompi/config.json"

QS=""
cleanup() {
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
}
trap cleanup EXIT
qs -c koompi >> "$HOME/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 3

file="$XDG_RUNTIME_DIR/koompi-bar-surface.json"
solid() { jq -r '.solid' "$file" 2> /dev/null || echo none; }
# waits up to 1.5 s for the bar to read $1; prints the ms it took, or nothing
turns() {
    local start=$EPOCHREALTIME i
    for i in $(seq 1 30); do
        if [[ "$(solid)" == "$1" ]]; then
            echo $(( (${EPOCHREALTIME/./} - ${start/./}) / 1000 ))
            return 0
        fi
        (( i < 30 )) && sleep 0.05
        [[ $(( (${EPOCHREALTIME/./} - ${start/./}) / 1000 )) -ge 1500 ]] && break
    done
    return 1
}
kitty_at() { hyprctl -j clients | jq -r '[.[] | select(.class == "kitty")] | first // empty | "\(.at[0]) \(.at[1]) \(.floating)"'; }
reserved="$(hyprctl -j monitors | jq -r '.[0].reserved[1]')"

[[ "$(solid)" == false ]] || fail "at rest over the bright wallpaper the bar is glass: the file says $(solid)"
hyprctl dispatch 'hl.dsp.exec_cmd("kitty -o cursor_blink_interval=0 sh -c \"sleep 600\"", { float = true })' > /dev/null
for _ in $(seq 1 100); do [[ -n "$(kitty_at)" ]] && break; sleep 0.1; done
sleep 2
read -r _ y floating <<< "$(kitty_at)"
[[ $floating == true ]] || fail "the window did not open floating: $(kitty_at)"
[[ "$(solid)" == false ]] || fail "a floating window clear of the bar leaves it glass: the file says $(solid)"

against="" away=""
for round in 1 2 3 4 5; do
    hyprctl dispatch 'hl.dsp.window.move({ x = 340, y = 12 })' > /dev/null
    if ms="$(turns true)"; then against+=" $ms"; else against+=" -"; fail "round $round: moved against the bar, it stayed $(solid) past 1.5 s"; fi
    read -r _ y _ <<< "$(kitty_at)"
    (( y < reserved )) || fail "round $round: Hyprland put the window at y $y, below the bar's zone of $reserved: clamped, not under the bar"
    sleep 0.5
    hyprctl dispatch 'hl.dsp.window.move({ x = 340, y = 300 })' > /dev/null
    if ms="$(turns false)"; then away+=" $ms"; else away+=" -"; fail "round $round: moved away from the bar, it stayed $(solid) past 1.5 s"; fi
    sleep 0.5
done
echo "INFO a floating window at y 12 under a zone of $reserved px; the bar solid after (ms):$against; glass again after (ms):$away"

# a scratchpad's window: Telegram's class and title, which the repo's rules send to special:telegram, hidden and
# floating, and place below the bar's zone each time it is shown (rules_telegram.lua). Hyprland 0.57 gives a special
# workspace no id, so the bar finds its windows by the name of the one shown (BarUnder.special)
scratch_ok=0
kitty --class org.telegram.desktop --title Telegram --start-as=normal -o remember_window_size=no -o cursor_blink_interval=0 \
    -o confirm_os_window_close=0 sh -c "sleep 600" > /dev/null 2>&1 &
tg=""
for _ in $(seq 1 50); do
    tg="$(hyprctl -j clients | jq -r '[.[] | select(.class == "org.telegram.desktop")] | first | .address // empty')"
    [[ -n $tg ]] && break
    sleep 0.2
done
tg_at() { hyprctl -j clients | jq -r --arg a "$tg" '.[] | select(.address == $a) | "\(.at[1]) \(.floating) \(.workspace.name)"'; }
special_shown() { hyprctl -j monitors | jq -r '.[0].specialWorkspace.name'; }
toggle() {
    hyprctl dispatch 'hl.dsp.workspace.toggle_special("telegram")' > /dev/null
    for _ in $(seq 1 25); do [[ "$(special_shown)" == "$1" ]] && return 0; sleep 0.2; done
    return 1
}
if [[ -z $tg ]]; then
    fail "the scratchpad window did not come up"
else
    sleep 1
    read -r _ floating ws <<< "$(tg_at)"
    [[ $ws == special:telegram && $floating == true ]] || fail "the scratchpad window is on $ws, floating $floating; not on special:telegram, floating"
    if ! toggle special:telegram; then
        fail "special:telegram is not shown after the toggle: '$(special_shown)'"
    else
        sleep 1
        read -r y _ _ <<< "$(tg_at)"
        (( y >= reserved )) || fail "shown, the rules put the scratchpad window at y $y, inside the bar's zone of $reserved"
        turns false > /dev/null || fail "the scratchpad shown with its window clear of the bar (y $y) left the bar $(solid)"
        hyprctl dispatch "hl.dsp.focus({ window = \"address:$tg\" })" > /dev/null
        sleep 0.3
        hyprctl dispatch 'hl.dsp.window.move({ x = 340, y = 12 })' > /dev/null
        if ms_on="$(turns true)"; then scratch_ok=$(( scratch_ok + 1 )); else fail "the scratchpad window moved against the bar left it $(solid) past 1.5 s"; fi
        read -r y _ _ <<< "$(tg_at)"
        (( y < reserved )) || fail "Hyprland put the scratchpad window at y $y, below the bar's zone of $reserved: clamped, not under the bar"
        sleep 0.5
        if ! toggle ""; then
            fail "special:telegram still shown after the toggle to hide it"
        elif ms_off="$(turns false)"; then
            scratch_ok=$(( scratch_ok + 1 ))
        else
            fail "the scratchpad hidden with its window against the bar left the bar $(solid) past 1.5 s"
        fi
        [[ -z "$(special_shown)" ]] || fail "the scratchpad was shown again during the glass check: '$(special_shown)'"
    fi
fi
(( scratch_ok == 2 )) && echo "INFO the scratchpad's window at y 12: the bar solid after ${ms_on} ms; the scratchpad hidden, glass again after ${ms_off} ms"
if ! kill -0 "$QS" 2> /dev/null; then
    fail "the shell died"
    tail -20 "$HOME/qs.log"
fi
(( failed )) && exit 1
echo "PASS a floating window against the bar turns it solid and away turns it glass, five times over, within 1.5 s each; a scratchpad's window shown against it turns it solid, and the scratchpad hidden turns it glass, within 1.5 s each"
