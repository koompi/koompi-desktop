#!/usr/bin/env bash
# The island takes the keys however it is opened (the founder, 2026-12-07: "Control+1 ... Control+5 not working with
# island"). The repo's Hyprland config (us,kh) and the whole shell run nested in a headless KWin through
# tests/with-nested-hyprland.sh, with the island as it ships: the tab under the bar, hover-open on. A terminal has the
# keyboard and something is playing. Keys are real, typed into the KWin (tests/kwin_fake_keys.py), so Hyprland reads
# them from its own keyboard and fires its own binds; the pointer is real to Hyprland too (wl_virtual_pointer). For
# each way in, Ctrl+2, Ctrl+Tab, Ctrl+1, Right and Escape must reach the island:
#   Super+M and Super+O; a click on the media chip in the bar; a click on the tab; a peek, then Super+M; the pointer
#   resting on the media chip, then a click inside the card
# The tab keeps the island's window mapped at rest, so an open does not map a window the compositor would focus: the
# keyboard comes only through the shell's grab, and the grab takes in the bar as soon as the island reports a
# focused item, which Qt does before the compositor has given the window the keyboard.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in Hyprland hyprctl kwin_wayland dbus-run-session qs jq kitty python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, nested Hyprland not run"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2> /dev/null || { echo "skip: python3 gi not installed, the player fixture cannot run"; exit 0; }

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
OUT="$(mktemp -d)"
trap '(( failed )) && echo "kept $OUT" >&2 || rm -rf "$OUT"' EXIT

cat > "$OUT/session.sh" << 'SESSION'
#!/usr/bin/env bash
set -uo pipefail
SHELL_ROOT="$IK_REPO/dots/.config/quickshell/koompi"
note() { printf '%s %s\n' "$1" "$2" >> "$IK_OUT/readings"; }

mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$IK_REPO/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
touch "$HOME/.zshrc"
printf '{"windows": {"workspaceHelp": false}, "island": {"enable": true, "hoverOpen": true, "tab": true}}\n' > "$HOME/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
printf '#!/usr/bin/env bash\nexit 1\n' > "$HOME/stubs/koompi-shelld"
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
for net in curl wget; do printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexit 7\n' "$IK_OUT/net.log" > "$HOME/stubs/$net"; done
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld"

# a player playing a track, so the bar shows the media chip and the island opens on Now Playing
cat > "$HOME/mpris.py" << 'PY'
import signal
import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib
XML = """<node><interface name="org.mpris.MediaPlayer2">
<property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
<property name="HasTrackList" type="b" access="read"/><property name="Identity" type="s" access="read"/>
<property name="DesktopEntry" type="s" access="read"/>
</interface><interface name="org.mpris.MediaPlayer2.Player">
<method name="PlayPause"/><method name="Play"/><method name="Pause"/><method name="Next"/><method name="Previous"/>
<property name="PlaybackStatus" type="s" access="read"/><property name="Metadata" type="a{sv}" access="read"/>
<property name="Position" type="x" access="read"/><property name="Volume" type="d" access="read"/>
<property name="CanGoNext" type="b" access="read"/><property name="CanGoPrevious" type="b" access="read"/>
<property name="CanPlay" type="b" access="read"/><property name="CanPause" type="b" access="read"/>
<property name="CanSeek" type="b" access="read"/><property name="CanControl" type="b" access="read"/>
</interface></node>"""
META = {"mpris:trackid": GLib.Variant("o", "/org/koompi/probe/1"), "xesam:title": GLib.Variant("s", "Probe Song"),
        "xesam:artist": GLib.Variant("as", ["Probe Band"]), "mpris:length": GLib.Variant("x", 180000000)}
PROPS = {"CanQuit": ("b", False), "CanRaise": ("b", False), "HasTrackList": ("b", False), "Identity": ("s", "Probe Player"),
         "DesktopEntry": ("s", "probe-player"), "PlaybackStatus": ("s", "Playing"), "Metadata": ("a{sv}", META),
         "Position": ("x", 0), "Volume": ("d", 1.0), "CanGoNext": ("b", True), "CanGoPrevious": ("b", True),
         "CanPlay": ("b", True), "CanPause": ("b", True), "CanSeek": ("b", False), "CanControl": ("b", True)}
def on_bus(conn, name):
    for iface in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
        conn.register_object("/org/mpris/MediaPlayer2", iface, lambda c, s, p, i, m, a, inv: inv.return_value(None),
                             lambda c, s, p, i, n: GLib.Variant(*PROPS[n]), None)
loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
Gio.bus_own_name(Gio.BusType.SESSION, "org.mpris.MediaPlayer2.koompiprobe", Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
loop.run()
PY

QS=""
cleanup() {
    jobs -p | xargs -r kill 2> /dev/null
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
}
trap cleanup EXIT

hl() { hyprctl dispatch "$1" > /dev/null 2>&1; }
kk() { local chord; for chord in "$@"; do python3 -I "$IK_REPO/tests/kwin_fake_keys.py" "$chord" 2>> "$IK_OUT/keys.err"; sleep 0.6; done; }
call() { qs -c koompi ipc call "$@" 2> /dev/null; }
prop() { qs -c koompi ipc prop get island "$1" 2> /dev/null; }
read -r MW MH < <(hyprctl monitors -j | jq -r '.[0] | "\(.width) \(.height)"')
# the pointer to x y of the output, then a left click or none (wl_virtual_pointer.py's wire)
pointer() {
    python3 -I - "$IK_REPO/tests" "$MW" "$MH" "$1" "$2" "$3" >> "$IK_OUT/pointer.log" 2>&1 << 'PY'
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
for state in ((1, 0) if sys.argv[6] == "click" else ()):
    wire.request(pointer, 2, struct.pack("<III", now(), 0x110, state)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.05)
PY
}
point() { pointer "$1" "$2" none; }
click() { pointer "$1" "$2" click; }

hl 'hl.dsp.exec_cmd("kitty -o confirm_os_window_close=0 --class alpha")'
for _ in $(seq 1 40); do [[ $(hyprctl clients -j | jq 'length') == 1 ]] && break; sleep 0.25; done
python3 -I "$HOME/mpris.py" 2>> "$IK_OUT/mpris.err" &
qs -c koompi >> "$IK_OUT/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
for _ in $(seq 1 40); do [[ $(prop built) == true ]] && break; sleep 0.25; done
sleep 2
note layout "$(hyprctl devices -j | jq -r '.keyboards[0].layout // ""')"

# where the tab is: the island's window at rest is the tab's pointer target, under the bar's centre
read -r TX TY TOP < <(hyprctl layers -j | jq -r '[.[].levels[][] | select(.namespace == "quickshell:island")] | first
    | "\(.x + (.w / 2 | floor)) \(.y + (.h / 2 | floor)) \(.y)"')
note tab "$TX $TY"
# where the media chip is: the bar's keys put on it (Super+B, Right), read back, and given back with Escape
kk super+b home
for _ in $(seq 1 24); do [[ $(call bar keys | jq -r .stop) == media ]] && break; kk right; done
read -r CX CY < <(call bar keys | jq -r 'if .stop == "media" then "\(.at[0]) \(.at[1])" else "none none" end')
kk escape
note chip "$CX $CY"

for way in super_m super_o chip tab peek hover; do
    call island close
    sleep 0.6
    click "$((MW / 2))" "$((MH - 200))"
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    sleep 0.6
    note "$way.before" "$(prop state) $(hyprctl activewindow -j | jq -r '.class // ""')"
    case $way in
        super_m) kk super+m ;;
        super_o) kk super+o ;;
        chip) click "$CX" "$CY" ;;
        tab) click "$TX" "$TY" ;;
        peek)
            call island peek volume_up "Volume 40" 40 4000
            sleep 0.8
            note peek.peeking "$(prop state)"
            kk super+m ;;
        hover)
            point "$CX" "$CY"
            sleep 1
            note hover.hovered "$(prop state) $(prop current)"
            # the card's top edge beside the tab: the card's, and no control's
            click "$((MW / 2 - 120))" "$((TOP + 4))" ;;
    esac
    sleep 1
    note "$way.open" "$(prop state) $(prop current)"
    for key in ctrl+2 ctrl+tab ctrl+1 right escape; do
        kk "$key"
        note "$way.$key" "$(prop state) $(prop current)"
    done
done
exit 0
SESSION

IK_OUT="$OUT" IK_REPO="$REPO_ROOT" bash "$REPO_ROOT/tests/with-nested-hyprland.sh" bash "$OUT/session.sh"
rc=$?
(( rc == 77 )) && { echo "skip: Hyprland or KWin missing"; exit 0; }
(( rc == 0 )) || fail "the nested session ended with $rc"

reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$OUT/readings" 2> /dev/null | tail -n 1; }
expect() { # $1: reading, $2: wanted, $3: what it proves
    if [[ "$(reading "$1")" == "$2" ]]; then echo "ok   $3"; else fail "$3: $1 read '$(reading "$1")', wanted '$2'"; fi
}
[[ -s "$OUT/readings" ]] || fail "setup: the session recorded nothing"
expect layout "us,kh" "setup: the keyboard has the repo's two layouts, us and kh"
[[ "$(reading chip)" =~ ^[0-9]+\ [0-9]+$ ]] || fail "setup: the media chip was not found on the bar: '$(reading chip)'"
expect peek.peeking "peek" "setup: the island peeks"
expect hover.hovered "open media" "setup: the pointer resting on the media chip opens Now Playing"

declare -A first=([super_m]=media [super_o]=ask [chip]=media [tab]=media [peek]=media [hover]=media)
declare -A name=([super_m]="Super+M" [super_o]="Super+O" [chip]="a click on the media chip" [tab]="a click on the tab"
    [peek]="a peek, then Super+M" [hover]="the pointer on the media chip, then a click in the card")
for way in super_m super_o chip tab peek hover; do
    expect "$way.before" "rest alpha" "${name[$way]}: at rest, the terminal has the keyboard"
    expect "$way.open" "open ${first[$way]}" "${name[$way]} opens the island on ${first[$way]}"
    expect "$way.ctrl+2" "open day" "${name[$way]}, then Ctrl+2: the Day page"
    expect "$way.ctrl+tab" "open timer" "${name[$way]}, then Ctrl+Tab from the to-do field: the Timer"
    expect "$way.ctrl+1" "open media" "${name[$way]}, then Ctrl+1: Now Playing"
    expect "$way.right" "open day" "${name[$way]}, then Right: the next page"
    expect "$way.escape" "rest" "${name[$way]}, then Escape closes the island"
done

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$OUT/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not defined' <<< "$plain" | grep -E 'koompi/island/' | head -5)"
[[ -z $errors ]] || fail "the island logged errors: $errors"
[[ -s "$OUT/net.log" ]] && fail "something asked the network: $(tr '\n' ' ' < "$OUT/net.log")"
if (( failed )); then
    echo "--- readings ---" >&2
    cat -- "$OUT/readings" >&2
    exit 1
fi
echo "ok   the island takes Ctrl+digit, Ctrl+Tab, Right and Escape however it is opened, its tab under the bar"
