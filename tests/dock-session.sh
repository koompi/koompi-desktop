#!/usr/bin/env bash
# dock-session.sh: the nested half of tests/test_dock.sh, run inside tests/with-nested-hyprland.sh with koompi-shelld
# for the window list ($DK_SHELLD); it drives the dock with a real pointer and real keys and writes what it read to
# $DK_OUT/readings, "name value" a line
set -uo pipefail
SHELL_ROOT="$DK_REPO/dots/.config/quickshell/koompi"
note() { printf '%s %s\n' "$1" "$2" >> "$DK_OUT/readings"; }

APPS="$HOME/.local/share/applications"
mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user" "$HOME/stubs" "$APPS"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$DK_REPO/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
touch "$HOME/.zshrc"
# the dock has never been opened: dock.kept is absent and the first open seeds it
printf '{"windows": {"workspaceHelp": false}, "policies": {"ai": 0}}\n' > "$HOME/.config/koompi/config.json"
# three apps of our own, each a kitty with its own class, and launch counts that rank them c, a, b
for app in a b c; do
    printf '[Desktop Entry]\nType=Application\nName=Probe %s\nExec=kitty -o confirm_os_window_close=0 --class probe-%s\nIcon=utilities-terminal\nStartupWMClass=probe-%s\n' \
        "${app^^}" "$app" "$app" > "$APPS/probe-$app.desktop"
done
now=$(($(date +%s) * 1000))
printf '{"counts": {"probe-c": 9, "probe-a": 5, "probe-b": 2}, "lastUsed": {"probe-c": %s, "probe-a": %s, "probe-b": %s}}\n' "$now" "$now" "$now" \
    > "$XDG_STATE_HOME/quickshell/user/launchpad-usage.json"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
# the daemon for the window list alone, with no system bus to reach
printf '#!/usr/bin/env bash\nexport DBUS_SYSTEM_BUS_ADDRESS=unix:path=%q\njq -c --unbuffered %q | %q\n' "$HOME/no-system-bus" \
    'if .cmd == "subscribe" then .services |= map(select(. == "hyprland")) else . end' "$DK_SHELLD" > "$HOME/stubs/koompi-shelld"
for net in curl wget; do printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexit 7\n' "$DK_OUT/net.log" > "$HOME/stubs/$net"; done
# koompi-launch starts the app as it would, without the user manager the nested session has none of
printf '#!/usr/bin/env bash\nwhile [[ $# -gt 0 && $1 != -- ]]; do shift; done\nshift\nexec "$@"\n' > "$HOME/stubs/koompi-launch"
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"

QS=""
cleanup() {
    jobs -p | xargs -r kill 2> /dev/null
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
}
trap cleanup EXIT

hl() { hyprctl dispatch "$1" > /dev/null 2>&1; }
kk() { local chord; for chord in "$@"; do python3 -I "$DK_REPO/tests/kwin_fake_keys.py" "$chord" 2>> "$DK_OUT/keys.err"; sleep 0.6; done; }
call() { qs -c koompi ipc call "$@" 2> /dev/null; }
prop() { qs -c koompi ipc prop get dock "$1" 2> /dev/null; }
active() { hyprctl activewindow -j | jq -r '.class // ""'; }
read -r MW MH < <(hyprctl monitors -j | jq -r '.[0] | "\(.width) \(.height)"')
# the pointer: "move x y", "click x y", or "drag x0 y x1": pressed at x0, carried to x1 in steps, let go
pointer() {
    python3 -I - "$DK_REPO/tests" "$MW" "$MH" "$@" >> "$DK_OUT/pointer.log" 2>&1 << 'PY'
import os, struct, sys, time
sys.path.insert(0, sys.argv[1])
from wl_virtual_pointer import Wire, create_pointer
width, height = int(sys.argv[2]), int(sys.argv[3])
what, args = sys.argv[4], [int(v) for v in sys.argv[5:]]
if os.path.realpath(os.environ["XDG_RUNTIME_DIR"]) == os.path.realpath(os.path.join("/run", "user", str(os.getuid()))):
    sys.exit("refusing to give the logged-in session a second pointer")
now = lambda: int(time.monotonic() * 1000) & 0xFFFFFFFF
wire = Wire(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
pointer = create_pointer(wire)
def move(x, y, wait=0.05):
    # the middle of the pixel: its edge can round down to the pixel before (965 of 1920 is 964.99), and Hyprland drops a
    # move that stays on its pixel. A new pointer's first move only enters the dock, at -1,-1, so the second must count
    wire.request(pointer, 1, struct.pack("<IIIII", now(), 2 * x + 1, 2 * y + 1, 2 * width, 2 * height)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(wait)
def button(state):
    wire.request(pointer, 2, struct.pack("<III", now(), 0x110, state)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.08)
if what == "drag":
    x0, y, x1 = args
    move(x0, y, 0.4); move(x0 + 1, y, 0.4); button(1)
    for i in range(1, 21):
        move(x0 + (x1 - x0) * i // 20, y)
    time.sleep(0.4); button(0)
else:
    x, y = args
    move(x, y, 0.4); move(x + 1, y, 0.4)
    if what == "click":
        button(1); button(0)
PY
}
# the dock's layer, "x y w h"
layer() { hyprctl layers -j | jq -r '[.[].levels[][] | select(.namespace == "quickshell:dock")] | first // empty | "\(.x) \(.y) \(.w) \(.h)"'; }
items() { call dock items; }
ids() { items | jq -c '[.[] | .id]'; }
item() { items | jq -r --arg id "$1" "first(.[] | select(.id == \$id)) | $2"; }
window() { # $1 class: start probe-$1's kitty, or alpha's, and wait for its window
    hl "hl.dsp.exec_cmd(\"kitty -o confirm_os_window_close=0 --class $1\")"
    for _ in $(seq 1 40); do hyprctl clients -j | jq -e --arg c "$1" 'any(.[]; .class == $c)' > /dev/null && return; sleep 0.25; done
}

qs -c koompi >> "$DK_OUT/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
for _ in $(seq 1 40); do [[ -n $(layer) ]] && break; sleep 0.25; done
sleep 2

read -r LX LY LW LH < <(layer)
note layer "${LX:-none} ${LY:-none} ${LW:-none} ${LH:-none}"
TX=$((LX + LW / 2))
TY=$((LY + LH - 7))
note rest.empty "$(prop state)"

# a click on the tab: the dock opens, seeded from the ranking
pointer click "$TX" "$TY"
sleep 1
note click.open "$(prop state)"
note click.ids "$(ids)"
note seed.kept "$(prop kept)"
note seed.seeded "$(prop seeded)"
kk escape
note click.escape "$(prop state)"

# the pointer on the tab lifts it; gone, the tab is back down, though the dock has been open
pointer move $((TX + 4)) "$TY"
sleep 0.5
note hover.on "$(prop lifted)"
pointer move "$TX" $((MH / 3))
sleep 0.8
note hover.off "$(prop lifted)"

# a window over the tab leaves it whole
pointer move "$TX" $((MH / 3))
window probe-a
sleep 1.5
note window.rest "$(prop state)"

# its running mark, the focused one's
call dock open
sleep 1
note running.a "$(item probe-a '"\(.running) \(.focused)"')"
note running.c "$(item probe-c '"\(.running) \(.focused)"')"
call island open
sleep 0.6
note island.closes "$(prop state)"
call island close
sleep 0.6

# by keyboard: on desk 2 with another window focused, Super+B, Left twice to the kept Probe A, Enter: its window,
# back on desk 1
hl 'hl.dsp.focus({ workspace = 2 })'
sleep 0.5
window alpha
sleep 1
note keys.before "$(active) $(hyprctl activeworkspace -j | jq -r .id)"
kk super+b
note keys.open "$(prop state) $(call dock keys)"
kk left left
note keys.ring "$(call dock keys) $(ids | jq -r --argjson i "$(call dock keys)" '.[$i]')"
kk return
sleep 0.8
note keys.after "$(prop state) $(active) $(hyprctl activeworkspace -j | jq -r .id)"

# a kept app dragged to the front takes its place, and the order survives the shell starting again
call dock open
sleep 1
read -r BX BY < <(items | jq -r 'first(.[] | select(.id == "probe-b")) | "\(.x) \(.y)"')
read -r CX _ < <(items | jq -r 'first(.[] | select(.id == "probe-c")) | "\(.x) \(.y)"')
pointer drag "$BX" "$BY" "$((CX - 20))"
sleep 1
note drag.kept "$(prop kept)"
call dock close
sleep 0.6
kill "$QS" 2> /dev/null
wait "$QS" 2> /dev/null
qs -c koompi >> "$DK_OUT/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 3
call dock open
sleep 1
note reload.kept "$(prop kept)"
note reload.ids "$(ids)"
exit 0
