#!/usr/bin/env bash
# keyboard-bar-session.sh bar|items|search|overview: the nested half of tests/test_keyboard_bar_search_overview.sh, which
# runs it through tests/with-nested-hyprland.sh (a headless KWin on a private bus, a HOME and runtime dir of its own)
# and reads what it writes to $KB_OUT/readings. The repo's Hyprland config and the whole shell run there. Keys are
# real: typed into the KWin through tests/kwin_fake_keys.py, so Hyprland reads them from its own keyboard and fires
# its binds, which wtype's virtual keyboard never does. Each part reads the shell's own report of where the keys are
# (`qs ipc call bar keys`, `launchpad keys`, `overview state`), the fixtures' logs and hyprctl. With KB_SHOTS=<dir> it
# also leaves crops of the nested output, dark and light.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
part=${1:-bar}
R="$KB_OUT/readings"
note() { printf '%s %s\n' "$1" "$2" >> "$R"; }

mkdir -p "$HOME/.config/quickshell" "$HOME/.config/koompi" "$XDG_STATE_HOME/quickshell/user/generated" "$HOME/stubs" \
    "$XDG_DATA_HOME/applications"
ln -s "$SHELL_ROOT" "$HOME/.config/quickshell/koompi"
ln -s "$REPO_ROOT/dots/.config/fontconfig" "$HOME/.config/fontconfig"
echo greeted > "$XDG_STATE_HOME/quickshell/user/first_run.txt"
touch "$HOME/.zshrc"
printf '{"windows": {"workspaceHelp": false}}\n' > "$HOME/.config/koompi/config.json"
# the theme's own palettes, as matugen's colors.json template writes them (every key but source_color)
palette() { jq -c ".$1 | del(.source_color)" "$SHELL_ROOT/scripts/colors/palette.json" > "$XDG_STATE_HOME/quickshell/user/generated/colors.json"; }
palette dark
printf '#!/usr/bin/env bash\nexit 0\n' > "$HOME/stubs/easyeffects"
# The mode lights' processes are this session's own, never the host's (which share /proc): a recording is a stand-in
# whose pid is in $HOME/recording, the only recorder pidof names; record.sh stops it with SIGINT, which it writes down
# as it removes the file. Kiri's dictation is tests/kiri-standin.py on this session's dictation socket, its pid in
# Kiri's pid file; keep awake's inhibitor asks logind for nothing.
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; *" wf-recorder "*) [[ -s %q ]] && cat %q && exit 0; exit 1 ;; esac\nexec %q "$@"\n' \
    "$HOME/recording" "$HOME/recording" "$(command -v pidof)" > "$HOME/stubs/pidof"
for recorder in gpu-screen-recorder wf-recorder; do
    printf '#!/usr/bin/env bash\nprintf "%s %%s\\n" "$*" >> %q\n' "$recorder" "$KB_OUT/modes.log" > "$HOME/stubs/$recorder"
done
printf '#!/usr/bin/env bash\nprintf "kiri %%s\\n" "$*" >> %q\nread -r pid < "$XDG_RUNTIME_DIR/kiri-voice.pid" && kill "$pid"\nrm -f "$XDG_RUNTIME_DIR/kiri-voice.pid"\n' \
    "$KB_OUT/modes.log" > "$HOME/stubs/kiri"
printf '#!/usr/bin/env bash\nprintf "systemd-inhibit %%s\\n" "$*" >> %q\nexec sleep 600\n' "$KB_OUT/modes.log" > "$HOME/stubs/systemd-inhibit"
# a launch is only written down
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\n' "$KB_OUT/launched" > "$HOME/stubs/koompi-launch"
# nothing may leave the machine: a fetch is written down and refused
for net in curl wget; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexit 7\n' "$KB_OUT/net.log" > "$HOME/stubs/$net"
done
# the daemon's wire format is shell-services/shelld/PROTOCOL.md; the state is hyprctl's own JSON (test_overview_tiling)
# With KB_POWER set it also reports a laptop battery, at 64% and discharging (Battery.qml reads display and primary).
cat > "$HOME/stubs/koompi-shelld" << 'SH'
#!/usr/bin/env bash
printf '{"type":"hello","protocol":1}\n'
[[ -n ${KB_POWER:-} ]] && printf '%s\n' '{"type":"state","service":"power","state":{"display":{"state":"discharging","percentage":64,"energy_rate":7.5,"time_to_empty":12000,"time_to_full":0},"primary":{"health":92,"cycle_count":120},"plugged_in":false}}'
while sleep 0.3; do
    printf '{"type":"state","service":"hyprland","state":{"connected":true,"windows":%s,"workspaces":%s,"workspaces_numbered":%s,"active_workspace":%s,"active_window":%s,"monitors":%s,"layers":{}}}\n' \
        "$(hyprctl clients -j | jq -c .)" "$(hyprctl workspaces -j | jq -c .)" \
        "$(hyprctl workspaces -j | jq -c '[.[] | select(.id >= 1 and .id <= 100)]')" \
        "$(hyprctl activeworkspace -j | jq -c .)" "$(hyprctl activewindow -j | jq -c 'if .address then . else null end')" \
        "$(hyprctl monitors -j | jq -c .)" || exit 0
done
SH
# the app menu daemon (GlobalMenuService): one menubar, File and Edit; what the shell sends back is written down
cat > "$HOME/stubs/global-menu" << SH
#!/usr/bin/env bash
printf '%s\n' '{"gen":1,"items":[{"id":10,"label":"File","enabled":true,"items":[{"id":11,"label":"New","enabled":true},{"id":12,"label":"Open","enabled":true}]},{"id":20,"label":"Edit","enabled":true,"items":[{"id":21,"label":"Copy","enabled":true},{"id":22,"label":"Paste","enabled":true}]}]}'
while IFS= read -r line; do printf '%s\n' "\$line" >> "$KB_OUT/menu.log"; done
SH
chmod +x "$HOME/stubs"/*
export PATH="$HOME/stubs:$PATH" KOOMPI_SHELLD="$HOME/stubs/koompi-shelld" KOOMPI_GLOBAL_MENU_DAEMON="$HOME/stubs/global-menu"

QS=""
cleanup() {
    jobs -p | xargs -r kill 2> /dev/null
    hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
    [[ -n $QS ]] && { kill "$QS" 2> /dev/null; wait "$QS" 2> /dev/null; }
}
trap cleanup EXIT

hl() { hyprctl dispatch "$1" > /dev/null 2>&1; }
await() { local i; for ((i = 0; i < 40; i++)); do "$@" && return 0; sleep 0.25; done; return 1; }
clients_are() { [[ $(hyprctl clients -j | jq 'length') == "$1" ]]; }
active_class() { hyprctl activewindow -j | jq -r '.class // ""'; }
address_of() { hyprctl clients -j | jq -r --arg c "$1" '.[] | select(.class == $c) | .address'; }
ws_of() { hyprctl clients -j | jq -r --arg c "$1" '.[] | select(.class == $c) | .workspace.id'; }
# a terminal that closes when asked, with no shell setup to answer
kitty_as() { hl "hl.dsp.exec_cmd(\"kitty -o confirm_os_window_close=0 --class $1\")"; }
# real keys, through the KWin the nested Hyprland runs in: each chord, then a wait for what it does
kk() { local chord; for chord in "$@"; do python3 -I "$REPO_ROOT/tests/kwin_fake_keys.py" "$chord" 2>> "$KB_OUT/keys.err"; sleep 0.6; done; }
# typing: every letter in one go
kt() { python3 -I "$REPO_ROOT/tests/kwin_fake_keys.py" "$@" 2>> "$KB_OUT/keys.err"; sleep 0.6; }
call() { qs -c koompi ipc call "$@" 2> /dev/null; }
start_shell() {
    qs -c koompi >> "$KB_OUT/qs.log" 2>&1 &
    QS=$!
    for _ in $(seq 1 120); do qs -c koompi ipc show > /dev/null 2>&1 && break; sleep 0.5; done
    sleep 3
}
read -r MW MH < <(hyprctl monitors -j | jq -r '.[0] | "\(.width) \(.height)"')
# a crop of the nested output: a name, then "x,y wxh"
shot() {
    [[ -n ${KB_SHOTS:-} ]] && command -v grim > /dev/null 2>&1 || return 0
    mkdir -p "$KB_SHOTS"
    grim -g "$2" "$KB_SHOTS/$1.png" 2>> "$KB_OUT/grim.err"
}
# the pointer to x y of the output, then a click of $3 (left or right) or none (wl_virtual_pointer.py's wire)
pointer() {
    python3 -I - "$REPO_ROOT/tests" "$MW" "$MH" "$1" "$2" "$3" >> "$KB_OUT/pointer.log" 2>&1 << 'PY'
import os, struct, sys, time
sys.path.insert(0, sys.argv[1])
from wl_virtual_pointer import Wire, create_pointer
width, height, x, y = (int(v) for v in sys.argv[2:6])
button = {"left": 0x110, "right": 0x111}.get(sys.argv[6])
if os.path.realpath(os.environ["XDG_RUNTIME_DIR"]) == os.path.realpath(os.path.join("/run", "user", str(os.getuid()))):
    sys.exit("refusing to give the logged-in session a second pointer")
now = lambda: int(time.monotonic() * 1000) & 0xFFFFFFFF
wire = Wire(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
pointer = create_pointer(wire)
for dx in (0, 1):
    wire.request(pointer, 1, struct.pack("<IIIII", now(), x + dx, y, width, height)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.4)
for state in ((1, 0) if button else ()):
    wire.request(pointer, 2, struct.pack("<III", now(), button, state)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.05)
PY
}
point() { pointer "$1" "$2" none; }
click() { pointer "$1" "$2" "${3:-left}"; }

# the bar's keys, as the shell reports them
bk() { call bar keys; }
stop_is() { [[ $(bk | jq -r .stop) == "$1" ]]; }
stops_have() { bk | jq -e --arg s "$1" '.stops | index($s)' > /dev/null; }
# Right until the keys are on $1, at most 24 presses
to_stop() { local _; for _ in $(seq 1 24); do stop_is "$1" && return 0; kk right; done; stop_is "$1"; }

# ---------------------------------------------------------------------------------------------------------- the bar
if [[ $part == bar || $part == items ]]; then
    # two tray apps with a two-entry menu each (test_tray_one_button's StatusNotifierItem, cut down): Fcitx, pinned by
    # default, and steam in the list
    cat > "$HOME/sni.py" << 'PY'
import os, signal, sys
import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

item_id, title, log_path = sys.argv[1:4]
SNI = """<node><interface name="org.kde.StatusNotifierItem">
<property name="Category" type="s" access="read"/><property name="Id" type="s" access="read"/>
<property name="Title" type="s" access="read"/><property name="Status" type="s" access="read"/>
<property name="WindowId" type="i" access="read"/><property name="IconName" type="s" access="read"/>
<property name="IconThemePath" type="s" access="read"/><property name="IconPixmap" type="a(iiay)" access="read"/>
<property name="OverlayIconName" type="s" access="read"/><property name="OverlayIconPixmap" type="a(iiay)" access="read"/>
<property name="AttentionIconName" type="s" access="read"/><property name="AttentionIconPixmap" type="a(iiay)" access="read"/>
<property name="AttentionMovieName" type="s" access="read"/><property name="ToolTip" type="(sa(iiay)ss)" access="read"/>
<property name="ItemIsMenu" type="b" access="read"/><property name="Menu" type="o" access="read"/>
<method name="ContextMenu"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
<method name="Activate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
<method name="SecondaryActivate"><arg type="i" direction="in"/><arg type="i" direction="in"/></method>
<method name="Scroll"><arg type="i" direction="in"/><arg type="s" direction="in"/></method>
<signal name="NewTitle"/><signal name="NewIcon"/><signal name="NewAttentionIcon"/>
<signal name="NewOverlayIcon"/><signal name="NewToolTip"/><signal name="NewStatus"><arg type="s"/></signal>
</interface></node>"""
MENU = """<node><interface name="com.canonical.dbusmenu">
<property name="Version" type="u" access="read"/><property name="TextDirection" type="s" access="read"/>
<property name="Status" type="s" access="read"/><property name="IconThemePath" type="as" access="read"/>
<method name="GetLayout"><arg type="i" direction="in"/><arg type="i" direction="in"/><arg type="as" direction="in"/>
<arg type="u" direction="out"/><arg type="(ia{sv}av)" direction="out"/></method>
<method name="GetGroupProperties"><arg type="ai" direction="in"/><arg type="as" direction="in"/><arg type="a(ia{sv})" direction="out"/></method>
<method name="GetProperty"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="out"/></method>
<method name="Event"><arg type="i" direction="in"/><arg type="s" direction="in"/><arg type="v" direction="in"/><arg type="u" direction="in"/></method>
<method name="EventGroup"><arg type="a(isvu)" direction="in"/><arg type="ai" direction="out"/></method>
<method name="AboutToShow"><arg type="i" direction="in"/><arg type="b" direction="out"/></method>
<method name="AboutToShowGroup"><arg type="ai" direction="in"/><arg type="ai" direction="out"/><arg type="ai" direction="out"/></method>
<signal name="ItemsPropertiesUpdated"><arg type="a(ia{sv})"/><arg type="a(ias)"/></signal>
<signal name="LayoutUpdated"><arg type="u"/><arg type="i"/></signal>
<signal name="ItemActivationRequested"><arg type="i"/><arg type="u"/></signal>
</interface></node>"""
LABELS = {1: "Show " + title, 2: "Quit " + title}
argb = bytes([255, 37, 99, 235]) * (32 * 32)
PROPS = {
    "Category": ("s", "ApplicationStatus"), "Id": ("s", item_id), "Title": ("s", title), "Status": ("s", "Active"),
    "WindowId": ("i", 0), "IconName": ("s", ""), "IconThemePath": ("s", ""), "IconPixmap": ("a(iiay)", [(32, 32, argb)]),
    "OverlayIconName": ("s", ""), "OverlayIconPixmap": ("a(iiay)", []), "AttentionIconName": ("s", ""),
    "AttentionIconPixmap": ("a(iiay)", []), "AttentionMovieName": ("s", ""), "ToolTip": ("(sa(iiay)ss)", ("", [], title, "")),
    "ItemIsMenu": ("b", False), "Menu": ("o", "/MenuBar"),
}
MENU_PROPS = {"Version": ("u", 3), "TextDirection": ("s", "ltr"), "Status": ("s", "normal"), "IconThemePath": ("as", [])}

def log(line):
    with open(log_path, "a") as f:
        f.write(line + "\n")

def entry(i):
    return (i, {"label": GLib.Variant("s", LABELS[i])}, [])

def on_item(conn, sender, path, iface, method, params, invocation):
    log(f"{item_id} {method}")
    invocation.return_value(None)

def on_menu(conn, sender, path, iface, method, params, invocation):
    if method == "GetLayout":
        root = params[0]
        layout = entry(root) if root in LABELS else (0, {"children-display": GLib.Variant("s", "submenu")},
                                                     [GLib.Variant("(ia{sv}av)", entry(i)) for i in LABELS])
        invocation.return_value(GLib.Variant("(u(ia{sv}av))", (1, layout)))
    elif method == "GetGroupProperties":
        rows = [(i, {"label": GLib.Variant("s", LABELS[i])}) for i in params[0] if i in LABELS]
        invocation.return_value(GLib.Variant("(a(ia{sv}))", (rows,)))
    elif method == "GetProperty":
        invocation.return_value(GLib.Variant("(v)", (GLib.Variant("s", LABELS.get(params[0], "")),)))
    elif method == "Event":
        log(f"{item_id} menu {params[1]} {params[0]}")
        invocation.return_value(None)
    elif method == "EventGroup":
        for event in params[0]:
            log(f"{item_id} menu {event[1]} {event[0]}")
        invocation.return_value(GLib.Variant("(ai)", ([],)))
    elif method == "AboutToShow":
        invocation.return_value(GLib.Variant("(b)", (False,)))
    else:
        invocation.return_value(GLib.Variant("(aiai)", ([], [])))

def register(conn, name):
    try:
        conn.call_sync("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
                       "RegisterStatusNotifierItem", GLib.Variant("(s)", (name,)), None, Gio.DBusCallFlags.NONE, 2000, None)
        return GLib.SOURCE_REMOVE
    except GLib.Error:
        return GLib.SOURCE_CONTINUE  # the shell's watcher is not up yet

def on_bus(conn, name):
    conn.register_object("/StatusNotifierItem", Gio.DBusNodeInfo.new_for_xml(SNI).interfaces[0], on_item,
                         lambda c, s, p, i, n: GLib.Variant(*PROPS[n]), None)
    conn.register_object("/MenuBar", Gio.DBusNodeInfo.new_for_xml(MENU).interfaces[0], on_menu,
                         lambda c, s, p, i, n: GLib.Variant(*MENU_PROPS[n]), None)

def on_name(conn, name):
    if register(conn, name) == GLib.SOURCE_CONTINUE:
        GLib.timeout_add(300, register, conn, name)

loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
Gio.bus_own_name(Gio.BusType.SESSION, f"org.kde.StatusNotifierItem-{os.getpid()}-1", Gio.BusNameOwnerFlags.NONE,
                 on_bus, on_name, None)
loop.run()
PY
fi
if [[ $part == bar ]]; then
    kitty_as alpha
    await clients_are 1
    start_shell
    python3 -I "$HOME/sni.py" Fcitx Fcitx "$KB_OUT/tray.log" 2>> "$KB_OUT/sni.err" &
    python3 -I "$HOME/sni.py" steam Steam "$KB_OUT/tray.log" 2>> "$KB_OUT/sni.err" &
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    # the app's menu titles and the pinned tray icon there before the first key
    await stops_have menu:File
    await stops_have tray:Fcitx
    sleep 1

    note b_binds "$(hyprctl binds -j | jq -c '[.[] | select(.modmask == 72 and (.key | ascii_downcase) == "b")]')"
    note b_binds_o "$(hyprctl binds -j | jq -c '[.[] | select(.modmask == 64 and (.key | ascii_downcase) == "o") | {description, arg}]')"
    note b_rest "$(bk)"
    note b_active_rest "$(active_class)"
    kk super+alt+b
    note b_enter "$(bk)"
    shot bar-keys-dark "0,0 ${MW}x48"
    kk right
    note b_right "$(bk)"
    kk left left
    note b_left "$(bk)"
    kk left
    note b_wrap "$(bk)"
    kk right
    # the App menu: Enter on the app's name opens it on its first entry, Down walks it, Escape comes back to the name
    kk enter
    note b_actions "$(bk)"
    kk down
    note b_actions_down "$(bk)"
    shot bar-actions-menu-dark "0,0 900x420"
    kk escape
    note b_actions_escape "$(bk)"
    # the app's menu titles: Down opens one, Right goes on to the next, Left back and past the first to the App menu
    kk right down
    note b_file "$(bk)"
    kk down
    note b_file_down "$(bk)"
    shot bar-app-menu-dark "0,0 900x420"
    kk right
    note b_file_right "$(bk)"
    kk left
    note b_edit_left "$(bk)"
    kk left
    note b_file_left "$(bk)"
    kk escape
    note b_left_escape "$(bk)"
    # an entry taken: the app hears it, and the keys go back to the app
    kk right enter down enter
    sleep 0.5
    note b_taken "$(bk)"
    note b_menu_log "$(grep -c '^activate 12 1$' "$KB_OUT/menu.log" 2> /dev/null)"
    note b_active_taken "$(active_class)"

    # a pinned tray icon's menu, by Down
    await stops_have tray:Fcitx
    kk super+alt+b
    to_stop tray:Fcitx
    note b_tray_stop "$(bk)"
    kk down
    note b_tray_menu "$(bk)"
    kk down
    note b_tray_menu_down "$(bk)"
    shot bar-tray-menu-dark "$((MW - 900)),0 900x420"
    kk escape
    note b_tray_escape "$(bk)"
    kk down down enter
    sleep 0.5
    note b_tray_taken "$(bk)"
    note b_tray_log "$(tr '\n' '|' < "$KB_OUT/tray.log" 2> /dev/null)"

    # the tray's list: Enter opens it, Right the app's menu beside it, Escape one level at a time, Enter on a row
    kk super+alt+b
    to_stop tray
    kk enter
    note b_list "$(bk)"
    kk right
    note b_list_menu "$(bk)"
    shot bar-tray-list-dark "$((MW - 900)),0 900x420"
    kk escape
    note b_list_menu_escape "$(bk)"
    kk escape
    note b_list_escape "$(bk)"
    kk enter enter
    sleep 0.5
    note b_list_taken "$(bk)"
    note b_list_log "$(tr '\n' '|' < "$KB_OUT/tray.log" 2> /dev/null)"

    # Super+Alt+B again, and Escape, give the keys back
    kk super+alt+b
    note b_again_on "$(bk)"
    kk super+alt+b
    note b_again_off "$(bk)"
    kk super+alt+b escape
    note b_escape_off "$(bk)"
    note b_active_back "$(active_class)"

    # a click on the empty bar closes a tray icon's menu, opened by a right click or by Down: the spot is the bar's
    # slack, left of the tray
    kk super+alt+b
    to_stop tray:Fcitx
    read -r fx fy < <(bk | jq -r '.at | "\(.[0]) \(.[1])"')
    kk escape
    read -r bx by < <(hyprctl layers -j | jq -r '[.[].levels[][] | select(.namespace == "quickshell:bar")] | first | "\(.x) \(.y)"')
    : > "$KB_OUT/tray.log"
    click "$((bx + fx))" "$((by + fy))" right
    sleep 0.6
    note b_click_menu "$(bk)"
    click "$((bx + fx - 150))" "$((by + fy))"
    sleep 0.6
    note b_click_away "$(bk)"
    kk super+alt+b
    to_stop tray:Fcitx
    kk down
    note b_key_menu "$(bk)"
    click "$((bx + fx - 150))" "$((by + fy))"
    sleep 0.6
    note b_key_away "$(bk)"
    note b_click_log "$(tr '\n' '|' < "$KB_OUT/tray.log" 2> /dev/null)"

    # the tray's list opened by a click: the pointer stays on the bar, and Hyprland gives the bar the keyboard at its next
    # move. That move comes first here, as it does from a hand: a made-up key makes one too, half a millisecond before the
    # key, and Qt loses a key that comes to a window before it knows that this one has the keyboard (9 of 19 times).
    kk super+alt+b
    to_stop tray
    read -r tx ty < <(bk | jq -r '.at | "\(.[0]) \(.[1])"')
    kk escape
    click "$((bx + tx))" "$((by + ty))"
    sleep 0.6
    point "$((bx + tx + 2))" "$((by + ty))"
    note b_click_list_held "$(bk)"
    kk down right
    note b_click_list "$(bk)"
    kk escape
    note b_click_list_back "$(bk)"
    kk escape
    note b_click_list_gone "$(bk)"
    point 5 "$((MH - 5))"
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    sleep 0.3

    # the clock: Enter opens the right panel, which takes the keys
    kk super+alt+b end enter
    sleep 0.8
    note b_clock "$(hyprctl layers -j | jq -c '[.[].levels[][] | select(.namespace == "quickshell:sidebarRight")] | length') $(bk | jq -c '{on, stop}')"
    kk escape
    sleep 0.5

    # light: the ring in the light bar's text colour
    palette light
    sleep 2
    kk super+alt+b
    note b_light "$(bk)"
    shot bar-keys-light "0,0 ${MW}x48"
    kk down down
    shot bar-app-menu-light "0,0 900x420"
    kk escape escape
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    sleep 0.3
fi

# -------------------------------------------------------------------------------------------------- every item
# Every item the bar can hold, all at once: the app's menus, a playing track, the workspace hint, a running timer, a
# pinned tray icon and the tray's list, the mode lights that can be lit here (recording, keep awake, Do Not Disturb;
# the two microphone lights need PipeWire, which this session does not run, and a dictation is the island's peek, not
# a light), the updates badge, the layout, the network, a battery and the clock. The keys stop on each with one ring;
# Enter on each does its click.
if [[ $part == items ]]; then
    # record.sh reads the save path with jq -r, which turns a missing key into a directory named "null"
    printf '{"windows": {"workspaceHelp": true}, "screenRecord": {"savePath": "%s"}}\n' "$HOME/Videos" > "$HOME/.config/koompi/config.json"
    printf '{"timer": {"pomodoro": {"running": true, "start": %s}}}\n' "$(date +%s)" > "$XDG_STATE_HOME/quickshell/states.json"
    python3 -I -c '
import os, signal, sys, time
log, pidfile = sys.argv[1:3]
open(pidfile, "w").write(str(os.getpid()))
def stop(signum, _):
    open(log, "a").write("%s wf-recorder\n" % signal.Signals(signum).name)
    os.unlink(pidfile)
    sys.exit(0)
signal.signal(signal.SIGINT, stop)
signal.signal(signal.SIGTERM, stop)
time.sleep(600)
' "$KB_OUT/modes.log" "$HOME/recording" &
    await test -s "$HOME/recording"
    # a player playing a track (MprisController takes any bus but a browser's duplicate)
    cat > "$HOME/mpris.py" << 'PY'
import signal, sys
import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

log_path = sys.argv[1]
XML = """<node><interface name="org.mpris.MediaPlayer2">
<method name="Raise"/><method name="Quit"/>
<property name="CanQuit" type="b" access="read"/><property name="CanRaise" type="b" access="read"/>
<property name="HasTrackList" type="b" access="read"/><property name="Identity" type="s" access="read"/>
<property name="DesktopEntry" type="s" access="read"/><property name="SupportedUriSchemes" type="as" access="read"/>
<property name="SupportedMimeTypes" type="as" access="read"/>
</interface><interface name="org.mpris.MediaPlayer2.Player">
<method name="Next"/><method name="Previous"/><method name="Pause"/><method name="PlayPause"/><method name="Stop"/>
<method name="Play"/><method name="Seek"><arg type="x" direction="in"/></method>
<method name="SetPosition"><arg type="o" direction="in"/><arg type="x" direction="in"/></method>
<method name="OpenUri"><arg type="s" direction="in"/></method><signal name="Seeked"><arg type="x"/></signal>
<property name="PlaybackStatus" type="s" access="read"/><property name="LoopStatus" type="s" access="read"/>
<property name="Rate" type="d" access="read"/><property name="Shuffle" type="b" access="read"/>
<property name="Metadata" type="a{sv}" access="read"/><property name="Volume" type="d" access="read"/>
<property name="Position" type="x" access="read"/><property name="MinimumRate" type="d" access="read"/>
<property name="MaximumRate" type="d" access="read"/><property name="CanGoNext" type="b" access="read"/>
<property name="CanGoPrevious" type="b" access="read"/><property name="CanPlay" type="b" access="read"/>
<property name="CanPause" type="b" access="read"/><property name="CanSeek" type="b" access="read"/>
<property name="CanControl" type="b" access="read"/>
</interface></node>"""
META = {"mpris:trackid": GLib.Variant("o", "/org/koompi/probe/1"), "xesam:title": GLib.Variant("s", "Probe Song"),
        "xesam:artist": GLib.Variant("as", ["Probe Band"]), "mpris:length": GLib.Variant("x", 180000000)}
PROPS = {
    "CanQuit": ("b", False), "CanRaise": ("b", False), "HasTrackList": ("b", False), "Identity": ("s", "Probe Player"),
    "DesktopEntry": ("s", "probe-player"), "SupportedUriSchemes": ("as", []), "SupportedMimeTypes": ("as", []),
    "PlaybackStatus": ("s", "Playing"), "LoopStatus": ("s", "None"), "Rate": ("d", 1.0), "Shuffle": ("b", False),
    "Metadata": ("a{sv}", META), "Volume": ("d", 1.0), "Position": ("x", 0), "MinimumRate": ("d", 1.0),
    "MaximumRate": ("d", 1.0), "CanGoNext": ("b", True), "CanGoPrevious": ("b", True), "CanPlay": ("b", True),
    "CanPause": ("b", True), "CanSeek": ("b", False), "CanControl": ("b", True),
}

def on_call(conn, sender, path, iface, method, params, invocation):
    with open(log_path, "a") as f:
        f.write(method + "\n")
    invocation.return_value(None)

def on_bus(conn, name):
    for iface in Gio.DBusNodeInfo.new_for_xml(XML).interfaces:
        conn.register_object("/org/mpris/MediaPlayer2", iface, on_call, lambda c, s, p, i, n: GLib.Variant(*PROPS[n]), None)

loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
Gio.bus_own_name(Gio.BusType.SESSION, "org.mpris.MediaPlayer2.koompiprobe", Gio.BusNameOwnerFlags.NONE, on_bus, None, None)
loop.run()
PY
    export KB_POWER=1 KOOMPI_UPDATES_FORCE=12
    kitty_as alpha
    await clients_are 1
    start_shell
    python3 -I "$HOME/sni.py" Fcitx Fcitx "$KB_OUT/tray.log" 2>> "$KB_OUT/sni.err" &
    python3 -I "$HOME/sni.py" steam Steam "$KB_OUT/tray.log" 2>> "$KB_OUT/sni.err" &
    python3 -I "$HOME/mpris.py" "$KB_OUT/mpris.log" 2>> "$KB_OUT/mpris.err" &
    call idle inhibit on > /dev/null
    call notifications silent on > /dev/null
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    for name in menu:File media help timer tray:Fcitx tray mode:modeRecording mode:modeKeepAwake mode:modeDoNotDisturb \
        updates layout network battery clock; do
        await stops_have "$name"
    done
    sleep 1
    stop_gone() { ! stops_have "$1"; }
    prop() { qs -c koompi ipc prop get "$1" "$2" 2> /dev/null; }
    panel() { hyprctl layers -j | jq '[.[].levels[][] | select(.namespace == "quickshell:sidebarRight")] | length'; }
    # $2 (Enter unless given) on the stop named $1: Super+Alt+B if the bar has not the keys (twice if it says it has them
    # but has not the keyboard, so one stop's failure does not take the rest with it), then Home and Right to it,
    # typed in one go
    press() {
        local at
        if ! bk | jq -e '.on and .focus' > /dev/null; then
            bk | jq -e .on > /dev/null && kk super+alt+b
            kk super+alt+b
        fi
        at="$(bk | jq -r --arg s "$1" '.stops | index($s) // -1')"
        (( at >= 0 )) || return 1
        kk home
        (( at > 0 )) && kt $(printf 'right %.0s' $(seq 1 "$at"))
        stop_is "$1" || return 1
        kk "${2:-enter}"
        sleep 0.4
    }

    # every stop, one Right at a time, from the logo: its name and the rings that show
    kk super+alt+b home
    note i_enter "$(bk)"
    shot bar-items-dark "0,0 ${MW}x48"
    walk="[]"
    for _ in $(seq 1 "$(bk | jq '.stops | length')"); do
        r="$(bk | jq -c '{stop, rings, fg}')"
        walk="$(jq -c --argjson r "$r" '. + [$r]' <<< "$walk")"
        [[ $(jq -r .stop <<< "$r") == help ]] && shot bar-items-help-dark "$((MW / 2 - 450)),0 900x300"
        kk right
    done
    note i_walk "$walk"
    note i_wrapped "$(bk | jq -r .stop)"
    palette light
    sleep 2
    kk home
    note i_light "$(bk | jq -c '{stop, rings, fg}')"
    shot bar-items-light "0,0 ${MW}x48"
    palette dark
    sleep 2
    kk escape

    # Enter on each, as a click
    press logo
    note i_logo "$(prop launchpad opened)"
    kk escape
    sleep 0.4
    note i_logo_closed "$(prop launchpad opened)"
    press app
    note i_window "$(bk | jq -c '{on, app}')"
    kk escape escape
    press menu:File
    note i_menu "$(bk | jq -c '{on, title, chosen}')"
    kk escape escape
    press media
    sleep 0.4
    note i_media "$(prop island current)"
    call island close > /dev/null
    sleep 0.6
    desk="$(bk | jq -r '[.stops[] | select(startswith("desk:") and . != "desk:1")] | first // ""')"
    press "$desk"
    sleep 0.4
    note i_desk "$desk $(hyprctl activeworkspace -j | jq -r .id) $(bk | jq -c "{on}")"
    hl 'hl.dsp.focus({ workspace = 1 })'
    sleep 0.5
    press desk:1 down
    sleep 0.6
    note i_desk_down "$(call overview state | jq -c 'has("desks")')"
    kk escape
    sleep 0.6
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    sleep 0.4
    press help
    sleep 0.4
    note i_help "$(stops_have help && echo up || echo gone) $([[ -s $XDG_STATE_HOME/quickshell/user/workspace_help_seen.txt ]] && echo marked || echo unmarked)"
    press timer
    sleep 0.4
    note i_timer "$(prop island current)"
    call island close > /dev/null
    sleep 0.6
    : > "$KB_OUT/tray.log"
    press tray:Fcitx
    sleep 0.4
    note i_tray_icon "$(tr '\n' '|' < "$KB_OUT/tray.log" 2> /dev/null)"
    press tray
    note i_tray_list "$(bk | jq -c '{on, list, row}')"
    kk escape escape
    press mode:modeRecording
    await stop_gone mode:modeRecording
    note i_recording "$(grep -c '^SIGINT wf-recorder$' "$KB_OUT/modes.log") $(grep -cE '^(gpu-screen-recorder|wf-recorder) ' "$KB_OUT/modes.log") $(stops_have mode:modeRecording && echo lit || echo out)"
    press mode:modeKeepAwake
    await stop_gone mode:modeKeepAwake
    note i_keep_awake "$(call idle inhibit status) $(stops_have mode:modeKeepAwake && echo lit || echo out) $(grep -c '^systemd-inhibit' "$KB_OUT/modes.log")"
    press mode:modeDoNotDisturb
    await stop_gone mode:modeDoNotDisturb
    note i_dnd "$(call notifications silent status) $(stops_have mode:modeDoNotDisturb && echo lit || echo out)"
    # a dictation is the island's peek, and so not a light on the bar: one surface at a time
    island_is() { [[ $(prop island state) == "$1" ]]; }
    python3 -I "$REPO_ROOT/tests/kiri-standin.py" --state listening --hold < /dev/null > "$KB_OUT/kiri.log" 2>&1 &
    kiri=$!
    await island_is peek
    sleep 0.6
    note i_dictation "$(prop island state) $(stops_have mode:modeDictation && echo lit || echo out)"
    kill "$kiri"
    await island_is rest
    note i_dictation_gone "$(prop island state) $(stops_have mode:modeDictation && echo lit || echo out)"
    press updates
    sleep 0.4
    note i_updates "$(bk | jq -c '{updates}')"
    shot bar-items-updates-dark "$((MW - 900)),0 900x420"
    kk escape
    sleep 0.4
    note i_updates_closed "$(bk | jq -c '{updates}')"
    keymap() { hyprctl devices -j | jq -c '[.keyboards[].active_keymap] | unique'; }
    was="$(keymap)"
    press layout
    sleep 0.6
    note i_layout "{\"before\":$was,\"after\":$(keymap)}"
    hyprctl switchxkblayout all 0 > /dev/null 2>&1
    sleep 0.3
    for name in network battery clock; do
        press "$name"
        sleep 0.6
        note "i_$name" "$(panel) $(bk | jq -c '{on}')"
        kk escape
        call sidebarRight close > /dev/null
        sleep 0.6
    done
    note i_modes_log "$(tr '\n' '|' < "$KB_OUT/modes.log" 2> /dev/null)"
fi

# ---------------------------------------------------------------------------------------------- the microphone lights
# The two microphone lights, lit by stand-ins for the services they read. The shell is the repo's with Privacy.qml and
# Audio.qml swapped: Privacy says an app uses the microphone while the test says so, and Audio's default source is an
# object the test mutes; the rest of Audio is the repo's. PipeWire is looked for in this session's runtime dir, where
# none runs, so no sound device is opened. The keys stop on each light with one ring; Enter on each does its click.
if [[ $part == mics ]]; then
    overlay="$HOME/shell"
    mkdir -p "$overlay/services"
    for entry in "$SHELL_ROOT"/*; do [[ ${entry##*/} == services ]] || ln -s "$entry" "$overlay/${entry##*/}"; done
    for entry in "$SHELL_ROOT"/services/*; do
        case ${entry##*/} in Privacy.qml | Audio.qml) ;; *) ln -s "$entry" "$overlay/services/${entry##*/}" ;; esac
    done
    cat > "$overlay/services/Privacy.qml" << 'QML'
pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// the test's stand-in: an app uses the microphone while the test says so
Singleton {
    id: root
    property bool screenSharing: false
    property bool micActive: false

    IpcHandler {
        target: "micstub"
        function inUse(on: bool): void { root.micActive = on; }
        function mute(on: bool): void { Audio.source.audio.muted = on; }
        function state(): string { return `${root.micActive} ${Audio.source.audio.muted}`; }
    }
}
QML
    sed -e 's|^    property PwNode source: Pipewire.defaultAudioSource$|    property QtObject source: QtObject { property string description: "Probe microphone"; property QtObject audio: QtObject { property bool muted: false; property real volume: 0.5 } }|' \
        -e 's|objects: \[sink, source\]|objects: [sink]|' "$SHELL_ROOT/services/Audio.qml" > "$overlay/services/Audio.qml"
    note m_stub "$(grep -c 'Probe microphone' "$overlay/services/Audio.qml")"
    rm "$HOME/.config/quickshell/koompi"
    ln -s "$overlay" "$HOME/.config/quickshell/koompi"
    export PIPEWIRE_RUNTIME_DIR="$XDG_RUNTIME_DIR"
    unset PIPEWIRE_REMOTE PULSE_SERVER
    kitty_as alpha
    await clients_are 1
    start_shell
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    call micstub inUse true > /dev/null
    call micstub mute true > /dev/null
    await stops_have mode:modeMicInUse
    await stops_have mode:modeMicMuted
    sleep 1
    note m_lit "$(call micstub state) $(bk | jq -c .stops)"
    kk super+alt+b home
    for name in mode:modeMicInUse mode:modeMicMuted; do
        to_stop "$name"
        note "m_stop_${name#mode:}" "$(bk | jq -c '{stop, rings, fg}')"
    done
    shot bar-mics-dark "$((MW - 700)),0 700x48"
    palette light
    sleep 2
    to_stop mode:modeMicInUse
    note m_light "$(bk | jq -c '{stop, rings, fg}')"
    shot bar-mics-light "$((MW - 700)),0 700x48"
    palette dark
    sleep 2
    kk escape
    stop_gone() { ! stops_have "$1"; }
    panel() { hyprctl layers -j | jq '[.[].levels[][] | select(.namespace == "quickshell:sidebarRight")] | length'; }
    # Enter on the stop named $1, the bar given the keys first
    press() {
        bk | jq -e '.on and .focus' > /dev/null || kk super+alt+b
        kk home
        to_stop "$1" || return 1
        kk enter
        sleep 0.4
    }
    press mode:modeMicMuted
    await stop_gone mode:modeMicMuted
    note m_muted "$(call micstub state) $(stops_have mode:modeMicMuted && echo lit || echo out)"
    press mode:modeMicInUse
    sleep 0.6
    note m_in_use "$(panel) $(bk | jq -c '{on}') $(stops_have mode:modeMicInUse && echo lit || echo out)"
    kk escape
    call sidebarRight close > /dev/null
fi

# ------------------------------------------------------------------------------------------------------- search
if [[ $part == search ]]; then
    printf '[Desktop Entry]\nType=Application\nName=Zebrafinch Probe\nExec=true\nIcon=application-x-executable\nActions=window;private;\n\n[Desktop Action window]\nName=New Window\nExec=true window\n\n[Desktop Action private]\nName=Private Mode\nExec=true private\n' \
        > "$XDG_DATA_HOME/applications/zebrafinch-probe.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Zebrafinch Notes\nExec=true notes\nIcon=application-x-executable\nActions=compose;\n\n[Desktop Action compose]\nName=Compose\nExec=true compose\n' \
        > "$XDG_DATA_HOME/applications/zebrafinch-notes.desktop"
    # a fixture clipboard history under this session's own cache: one line that must never show unscoped
    printf 'zebrafinch-secret-pass' | cliphist store 2>> "$KB_OUT/keys.err"
    kitty_as alpha
    await clients_are 1
    start_shell
    sk() { call launchpad keys; }
    pad() { qs -c koompi ipc prop get launchpad "$1" 2> /dev/null; }
    door() { printf '%s %s [%s]' "$(pad opened)" "$(pad mode)" "$(pad query)"; }
    layers() { hyprctl layers -j | jq -c '[.[].levels[][] | .namespace | select(test("launchpad|search|overview"))] | unique'; }

    # a tap of Super is the logo's click: the same column, and the same tap closes it; a chord is not a tap
    kk super
    note t_tap "$(door) $(layers)"
    note t_tap_keys "$(sk | jq -c '{mode, field}')"
    kk super
    sleep 0.6
    note t_tap_again "$(door) $(layers)"
    kk super+tab
    note t_chord "$(door)"
    kk super+tab
    sleep 0.6
    kk super+v
    sleep 0.6
    note t_clip "$(door)"
    note t_clip_rows "$(sk | jq -c '[.rows[] | select(. != null) | .name]')"
    kk super+period
    sleep 0.6
    note t_clip_emoji "$(door)"
    kk super+period
    sleep 0.6
    note t_emoji_again "$(door)"
    kk super+period
    sleep 0.4
    kk super+v
    sleep 0.4
    kk super+v
    sleep 0.6
    note t_clip_again "$(door)"
    # the old names, for binds written before
    for name in searchToggle overviewClipboardToggle overviewEmojiToggle; do
        hl "hl.dsp.global(\"quickshell:$name\")"; sleep 0.6
        note "t_alias_$name" "$(door)"
        hl "hl.dsp.global(\"quickshell:$name\")"; sleep 0.6
        note "t_alias_${name}_again" "$(door)"
    done
    call search toggle > /dev/null; sleep 0.6
    note t_ipc_search "$(door)"
    call search close > /dev/null; sleep 0.6
    note t_ipc_search_close "$(door)"

    probe_row() { sk | jq -r '[.rows[] | select(. != null) | .name] | index("Zebrafinch Probe") // -1'; }
    search_with() {
        kk super
        sleep 0.6
        kt z e b r a f i n c h
        sleep 1
        local at i
        at="$(probe_row)"
        for ((i = 0; i < at; i++)); do kk down; done
    }
    search_with
    note s_typed "$(sk)"
    note s_secret "$(sk | jq -c '[.rows[] | select(. != null) | .name | select(test("secret"))]')"
    kk right
    note s_right "$(sk)"
    shot search-action-dark "0,0 560x760"
    kk tab
    note s_tab "$(sk)"
    kk left
    note s_left "$(sk)"
    kk left
    note s_row "$(sk)"
    kk right tab enter
    sleep 1
    note s_launched "$(tr '\n' '|' < "$KB_OUT/launched" 2> /dev/null)"
    note s_closed "$(door)"
    rm -f "$KB_OUT/launched"

    # the pointer over the other row: its actions show, its plate is lighter, and it is not the keys
    search_with
    other="$(sk | jq -r '[.rows[] | select(. != null) | .name] | map(select(. != "Zebrafinch Probe" and test("Zebrafinch"))) | first // ""')"
    read -r lx ly < <(hyprctl layers -j | jq -r '[.[].levels[][] | select(.namespace == "quickshell:launchpad")] | first | "\(.x) \(.y)"')
    read -r rx ry < <(sk | jq -r --arg n "$other" '.rows[] | select(. != null and .name == $n) | "\(.x) \(.y)"')
    if [[ -n ${rx:-} && -n ${lx:-} ]]; then
        point "$((lx + rx))" "$((ly + ry))"
        sleep 0.6
    fi
    note s_hover_row "$other"
    note s_hover "$(sk)"
    shot search-hover-dark "0,0 560x760"
    kk enter
    sleep 1
    note s_hover_enter "$(tr '\n' '|' < "$KB_OUT/launched" 2> /dev/null)"
    rm -f "$KB_OUT/launched"

    # Escape twice from a query: the first clears it and the grid is back, the second closes
    point "$((MW - 5))" "$((MH - 5))"
    search_with
    kk escape
    note s_escape_1 "$(door)"
    kk escape
    sleep 0.6
    note s_escape_2 "$(door)"

    palette light
    sleep 2
    search_with
    kk right
    note s_light "$(sk)"
    shot search-action-light "0,0 560x760"
    kk escape escape escape
fi

# ----------------------------------------------------------------------------------------------------- overview
if [[ $part == overview ]]; then
    start_shell
    count=0
    for name in alpha bravo charlie; do
        kitty_as "$name"
        count=$((count + 1))
        await clients_are "$count"
        sleep 0.8
    done
    hl 'hl.dsp.focus({ workspace = 3 })'
    kitty_as delta
    await clients_are 4
    sleep 1
    hl 'hl.dsp.focus({ workspace = 1 })'
    sleep 0.5
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    sleep 0.8
    ov() { call overview state; }
    sel() { local s; s="$(ov | jq -r '.selection // ""')"; [[ $s == w:* ]] && hyprctl clients -j | jq -r --arg a "${s#w:}" '.[] | select(.address == $a) | .class' || echo "$s"; }
    open_state() { [[ $(ov | jq '(.tiles // []) | length') -gt 0 ]]; }
    closed_state() { [[ $(ov | jq 'has("desks")') == false ]]; }
    toggle() { hl 'hl.dsp.global("quickshell:overviewWorkspacesToggle")'; }
    note o_layout "$(hyprctl clients -j | jq -c '[.[] | {class, ws: .workspace.id, at, size}] | sort_by(.class)')"

    toggle
    await open_state
    sleep 1
    note o_open "$(sel) $(ov | jq -c .ring)"
    shot overview-selected-dark "0,0 ${MW}x${MH}"
    kk right
    note o_right "$(sel)"
    kk down
    note o_down "$(sel)"
    kk up
    note o_up "$(sel)"
    kk left
    note o_left "$(sel)"
    kk tab
    note o_tab "$(sel)"
    kk shift+tab
    note o_backtab "$(sel)"
    ov > "$KB_OUT/overview-open.json"
    # Delete closes the selected window, and the keys go on to the next
    kk right down
    target="$(sel)"
    kk delete
    sleep 1
    note o_delete "$target $(hyprctl clients -j | jq -c '[.[].class] | sort') $(sel) open=$(open_state && echo yes || echo no)"
    ov > "$KB_OUT/overview-deleted.json"
    # Alt with an arrow, and with a digit: the window to another desk, the keys still on it
    for _ in 1 2 3 4 5 6; do [[ $(sel) == alpha ]] && break; kk shift+tab; done
    moving="$(sel)"
    kk alt+right
    sleep 1
    note o_alt_right "$moving $(ws_of "$moving") $(sel)"
    kk alt+5
    sleep 1
    note o_alt_digit "$moving $(ws_of "$moving") $(sel)"
    # Enter focuses the selected window
    kk enter
    await closed_state
    sleep 0.5
    note o_enter "$moving $(active_class) $(hyprctl activeworkspace -j | jq -r .id)"

    palette light
    sleep 2
    hl 'hl.dsp.focus({ workspace = 1 })'
    sleep 0.5
    toggle
    await open_state
    sleep 1
    note o_light "$(sel) $(ov | jq -c .ring)"
    shot overview-selected-light "0,0 ${MW}x${MH}"
    kk escape
fi
exit 0
