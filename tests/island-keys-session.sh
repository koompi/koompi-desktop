#!/usr/bin/env bash
# island-keys-session.sh: the nested half of tests/test_island_keys.sh, run inside tests/with-nested-hyprland.sh;
# it opens the island each way, types the keys and writes what the island read to $IK_OUT/readings. IK_TAB true turns
# the island's tab on (it ships off), and a click on it is one more way in
set -uo pipefail
SHELL_ROOT="$IK_REPO/dots/.config/quickshell/koompi"
note() { printf '%s %s\n' "$1" "$2" >> "$IK_OUT/readings"; }

mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user" "$HOME/stubs"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$IK_REPO/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
touch "$HOME/.zshrc"
TAB=false
[[ ${IK_TAB:-false} == true ]] && TAB=true
printf '{"windows": {"workspaceHelp": false}, "island": {"enable": true, "hoverOpen": true, "tab": %s}}\n' "$TAB" > "$HOME/.config/koompi/config.json"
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

# the terminal writes what it is typed to $IK_OUT/typed, so a check can see the keys come back to it
printf '#!/usr/bin/env bash\nstty -icanon -echo -isig\nexec cat > %q\n' "$IK_OUT/typed" > "$HOME/typed.sh"
chmod +x "$HOME/typed.sh"
hl "hl.dsp.exec_cmd(\"kitty -o confirm_os_window_close=0 --class alpha $HOME/typed.sh\")"
for _ in $(seq 1 40); do [[ $(hyprctl clients -j | jq 'length') == 1 ]] && break; sleep 0.25; done
python3 -I "$HOME/mpris.py" 2>> "$IK_OUT/mpris.err" &
qs -c koompi >> "$IK_OUT/qs.log" 2>&1 &
QS=$!
for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
for _ in $(seq 1 40); do [[ $(prop built) == true ]] && break; sleep 0.25; done
sleep 2
note layout "$(hyprctl devices -j | jq -r '.keyboards[0].layout // ""')"

# the island's layer: at rest with the tab on, the tab's pointer target under the bar's centre; "x y top"
island_layer() {
    hyprctl layers -j | jq -r '[.[].levels[][] | select(.namespace == "quickshell:island")] | first // empty
        | "\(.x + (.w / 2 | floor)) \(.y + (.h / 2 | floor)) \(.y)"'
}
read -r TX TY _ < <(island_layer)
note tab "${TX:-none} ${TY:-none}"
# where the media chip is: the bar's keys put on it (Super+Alt+B, Right), read back, and given back with Escape
kk super+alt+b home
for _ in $(seq 1 24); do [[ $(call bar keys | jq -r .stop) == media ]] && break; kk right; done
read -r CX CY < <(call bar keys | jq -r 'if .stop == "media" then "\(.at[0]) \(.at[1])" else "none none" end')
kk escape
note chip "$CX $CY"

ways=(super_m super_o chip peek hover hoveronly)
[[ $TAB == true ]] && ways=(super_m super_o chip tab peek hover hoveronly)
for way in "${ways[@]}"; do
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
        hoveronly)
            # the pointer rests on the chip and stays there: no click, the keys alone
            point "$CX" "$CY"
            sleep 1.2 ;;
        hover)
            point "$CX" "$CY"
            sleep 1
            note hover.hovered "$(prop state) $(prop current)"
            # the card's top edge, beside where a tab would be: the card's, and no control's
            read -r _ _ TOP < <(island_layer)
            click "$((MW / 2 - 120))" "$((${TOP:-0} + 4))" ;;
    esac
    sleep 1
    note "$way.open" "$(prop state) $(prop current)"
    for key in ctrl+2 ctrl+tab ctrl+1 right escape; do
        kk "$key"
        note "$way.$key" "$(prop state) $(prop current)"
    done
done

# opened by hover and left alone, the island closes when the pointer goes and the terminal has the keys again
away() { point "$((MW / 2))" "$((MH - 200))"; }
reset() {
    call island close
    sleep 0.6
    click "$((MW / 2))" "$((MH - 200))"
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    sleep 0.6
}
reset
point "$CX" "$CY"
sleep 1.2
note hoverleave.open "$(prop state) $(prop current)"
away
sleep 1.2
note hoverleave.left "$(prop state)"
kk x y z
sleep 0.4
note hoverleave.typed "$(tail -c 3 "$IK_OUT/typed" 2> /dev/null)"

# opened by hover and given a key, it is held: it stays when the pointer goes, Escape closes it, the terminal types
reset
point "$CX" "$CY"
sleep 1.2
kk ctrl+2
away
sleep 1.2
note hoverheld.away "$(prop state) $(prop current)"
kk escape
note hoverheld.escape "$(prop state)"
kk a b c
sleep 0.4
note hoverheld.typed "$(tail -c 3 "$IK_OUT/typed" 2> /dev/null)"
exit 0
