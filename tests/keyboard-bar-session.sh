#!/usr/bin/env bash
# keyboard-bar-session.sh bar|search|overview: the nested half of tests/test_keyboard_bar_search_overview.sh, which
# runs it through tests/with-nested-hyprland.sh (a headless KWin on a private bus, a HOME and runtime dir of its own)
# and reads what it writes to $KB_OUT/readings. The repo's Hyprland config and the whole shell run there. Keys are
# real: typed into the KWin through tests/kwin_fake_keys.py, so Hyprland reads them from its own keyboard and fires
# its binds, which wtype's virtual keyboard never does. Each part reads the shell's own report of where the keys are
# (`qs ipc call bar keys`, `search keys`, `overview state`), the fixtures' logs and hyprctl. With KB_SHOTS=<dir> it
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
printf '#!/usr/bin/env bash\ncase " $* " in *" kded6 "* | *" mako "* | *" dunst "*) exit 1 ;; esac\nexec %q "$@"\n' "$(command -v pidof)" > "$HOME/stubs/pidof"
# a launch is only written down
printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\n' "$KB_OUT/launched" > "$HOME/stubs/koompi-launch"
# nothing may leave the machine: a fetch is written down and refused
for net in curl wget; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexit 7\n' "$KB_OUT/net.log" > "$HOME/stubs/$net"
done
# the daemon's wire format is shell-services/shelld/PROTOCOL.md; the state is hyprctl's own JSON (test_overview_tiling)
cat > "$HOME/stubs/koompi-shelld" << 'SH'
#!/usr/bin/env bash
printf '{"type":"hello","protocol":1}\n'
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
# the pointer to x y of the output, with no click (wl_virtual_pointer.py's wire)
point() {
    python3 -I - "$REPO_ROOT/tests" "$MW" "$MH" "$1" "$2" >> "$KB_OUT/pointer.log" 2>&1 << 'PY'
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
PY
}

# ---------------------------------------------------------------------------------------------------------- the bar
if [[ $part == bar ]]; then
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
    kitty_as alpha
    await clients_are 1
    start_shell
    python3 -I "$HOME/sni.py" Fcitx Fcitx "$KB_OUT/tray.log" 2>> "$KB_OUT/sni.err" &
    python3 -I "$HOME/sni.py" steam Steam "$KB_OUT/tray.log" 2>> "$KB_OUT/sni.err" &
    bk() { call bar keys; }
    stop_is() { [[ $(bk | jq -r .stop) == "$1" ]]; }
    stops_have() { bk | jq -e --arg s "$1" '.stops | index($s)' > /dev/null; }
    # Right until the keys are on $1, at most 24 presses
    to_stop() { local _; for _ in $(seq 1 24); do stop_is "$1" && return 0; kk right; done; stop_is "$1"; }
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    # the app's menu titles and the pinned tray icon there before the first key
    await stops_have menu:File
    await stops_have tray:Fcitx
    sleep 1

    note b_binds "$(hyprctl binds -j | jq -c '[.[] | select(.modmask == 64 and (.key | ascii_downcase) == "b")]')"
    note b_binds_o "$(hyprctl binds -j | jq -c '[.[] | select(.modmask == 64 and (.key | ascii_downcase) == "o") | {description, arg}]')"
    note b_rest "$(bk)"
    note b_active_rest "$(active_class)"
    kk super+b
    note b_enter "$(bk)"
    shot bar-keys-dark "0,0 ${MW}x48"
    kk right
    note b_right "$(bk)"
    kk left left
    note b_left "$(bk)"
    kk left
    note b_wrap "$(bk)"
    kk right
    # the window's own menu: Enter opens it on its first entry, Down walks it, Escape comes back to the name
    kk enter
    note b_actions "$(bk)"
    kk down
    note b_actions_down "$(bk)"
    shot bar-actions-menu-dark "0,0 900x420"
    kk escape
    note b_actions_escape "$(bk)"
    # the app's menu titles: Down opens one, Right goes on to the next, Left back and past the first to the window's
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
    kk super+b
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
    kk super+b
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

    # Super+B again, and Escape, give the keys back
    kk super+b
    note b_again_on "$(bk)"
    kk super+b
    note b_again_off "$(bk)"
    kk super+b escape
    note b_escape_off "$(bk)"
    note b_active_back "$(active_class)"
    # the clock: Enter opens the right panel, which takes the keys
    kk super+b end enter
    sleep 0.8
    note b_clock "$(hyprctl layers -j | jq -c '[.[].levels[][] | select(.namespace == "quickshell:sidebarRight")] | length') $(bk | jq -c '{on, stop}')"
    kk escape
    sleep 0.5

    # light: the ring in the light bar's text colour
    palette light
    sleep 2
    kk super+b
    note b_light "$(bk)"
    shot bar-keys-light "0,0 ${MW}x48"
    kk down down
    shot bar-app-menu-light "0,0 900x420"
    kk escape escape
    hl 'hl.dsp.focus({ window = "class:alpha" })'
    sleep 0.3
fi

# ------------------------------------------------------------------------------------------------------- search
if [[ $part == search ]]; then
    printf '[Desktop Entry]\nType=Application\nName=Zebrafinch Probe\nExec=true\nIcon=application-x-executable\nActions=window;private;\n\n[Desktop Action window]\nName=New Window\nExec=true window\n\n[Desktop Action private]\nName=Private Mode\nExec=true private\n' \
        > "$XDG_DATA_HOME/applications/zebrafinch-probe.desktop"
    printf '[Desktop Entry]\nType=Application\nName=Zebrafinch Notes\nExec=true notes\nIcon=application-x-executable\nActions=compose;\n\n[Desktop Action compose]\nName=Compose\nExec=true compose\n' \
        > "$XDG_DATA_HOME/applications/zebrafinch-notes.desktop"
    kitty_as alpha
    await clients_are 1
    start_shell
    sk() { call search keys; }
    probe_row() { sk | jq -r '[.rows[].name] | index("Zebrafinch Probe") // -1'; }
    search_with() {
        call search open > /dev/null
        sleep 1
        kt z e b r a f i n c h
        sleep 1
        local at i
        at="$(probe_row)"
        for ((i = 0; i < at; i++)); do kk down; done
    }
    search_with
    note s_typed "$(sk)"
    kk right
    note s_right "$(sk)"
    shot search-action-dark "$((MW / 2 - 450)),0 900x520"
    kk tab
    note s_tab "$(sk)"
    kk left
    note s_left "$(sk)"
    kk left
    note s_row "$(sk)"
    kk right tab enter
    sleep 1
    note s_launched "$(tr '\n' '|' < "$KB_OUT/launched" 2> /dev/null)"
    note s_closed "$(sk)"
    rm -f "$KB_OUT/launched"

    # the pointer over the other row: its actions show, its plate is lighter, and it is not the keys
    search_with
    other="$(sk | jq -r '[.rows[].name] | map(select(. != "Zebrafinch Probe")) | first // ""')"
    read -r lx ly < <(hyprctl layers -j | jq -r '[.[].levels[][] | select(.namespace == "quickshell:overview")] | first | "\(.x) \(.y)"')
    read -r rx ry < <(sk | jq -r --arg n "$other" '.rows[] | select(.name == $n) | "\(.x) \(.y)"')
    if [[ -n ${rx:-} && -n ${lx:-} ]]; then
        point "$((lx + rx))" "$((ly + ry))"
        sleep 0.6
    fi
    note s_hover_row "$other"
    note s_hover "$(sk)"
    shot search-hover-dark "$((MW / 2 - 450)),0 900x520"
    kk enter
    sleep 1
    note s_hover_enter "$(tr '\n' '|' < "$KB_OUT/launched" 2> /dev/null)"
    rm -f "$KB_OUT/launched"

    palette light
    sleep 2
    point 5 "$((MH - 5))"
    search_with
    kk right
    note s_light "$(sk)"
    shot search-action-light "$((MW / 2 - 450)),0 900x520"
    kk escape escape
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
