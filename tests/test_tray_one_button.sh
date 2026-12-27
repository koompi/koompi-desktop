#!/usr/bin/env bash
# The tray on the bar is its pinned apps and one button; the button's list names every other
# app in its own colours. The real SysTray runs in a fixture bar window under a Hyprland nested
# in headless KWin (private bus, own HOME and runtime dir), with an empty config, and six
# StatusNotifierItems (python3 gi) stand in for the founder's tray: an input method and five
# apps, one named in Khmer, one with nothing but its id, two with menus (one menu-only).
#   Defaults: invertPinnedItems is off and Fcitx alone is pinned, so the bar shows Fcitx and
#   the button, and the list the five, in the tray's order, by name, in their own colours
#   (a one-colour glyph takes the list's ink, as it does on the bar).
#   Rows: a click activates its app (the fixture logs Activate), a menu-only app opens its
#   menu instead, right-click and the row's menu button open the app's menu; Down to Steam's
#   row and Return activate it; Escape closes the app's menu, then the list.
#   Pin moves an app to the bar on the bar's move role, one value carrying its room and its
#   icon, and writes tray.pinnedItems; Unpin moves it back; Reduce Motion: no move.
#   The list opens as the bar's menus do: glass at once (alpha never under 0.2), rows fading
#   and the piece settling on one value within the snap step; Reduce Motion: no scale.
#   Attention: an app asking for it puts a dot on the button, on the plate and off the line of
#   the chevron's arm, so the two never read as a check. Every app pinned: no button.
#   The chevron is drawn as wide as the bell beside it, measured on the four bars' screenshots.
#   Contrast: every name 4.5:1 on the list's glass, dark and light, flipped and not. Over band and
#   split (the strip under the bar one gray, the band under it brighter, a little and far), dark and
#   light, under the theme's own glass at the tint its strip asks: the list is the bar's surface and
#   its names, the bar's fg and its subtext keep 4.5:1 on the band's worst, the bar's tint held up by
#   its floor while the list hangs (BarFloor), and back to its own once the list is closed.
#   An app's menu beside the list is the list's glass, dense enough for its faintest text over
#   any window (a popup is blurred through the window under it), in the bar's colours, the bar
#   menus' corner, no shadow; the row's tips open beside the row, outside the list.
#   The bar turns tone with the list and the menu open: the list's glass is the bar's strip as
#   drawn on every frame, and the strip, the glass, its names and the menu's glass move on the
#   bar's fade and land together; Reduce Motion: within its step. The fixture's bar builds its
#   surface as BarContent does: the scheme's one fade carries the strip and its colours.
#   Quit: an app that quits leaves the bar or the open list, and nothing reads it once gone.
# TRAY_SHOTS=<dir> keeps the screenshots, the grabbed icons and the shell's log.
set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
BAR="$SHELL_ROOT/modules/koompi/bar"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- source ------------------------------------------------------------------
for file in SysTray.qml SysTrayButton.qml SysTrayList.qml SysTrayListRow.qml; do
    [[ -f "$BAR/$file" ]] || { fail "$file is missing: the tray has no button and list"; continue; }
    grep -qE 'Behavior on [a-zA-Z.]*[cC]olor' "$BAR/$file" && fail "$file animates a colour; the bar's scheme fades itself"
done
(( failed )) && exit 1
echo "ok   source: the button and its list are there, no Behavior on the scheme's colours"

# --- headless ----------------------------------------------------------------
for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq magick grim wtype python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the tray not drawn"; exit 0; }
done
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2> /dev/null || { echo "skip: python3 gi not installed, the tray not drawn"; exit 0; }

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
RUN="$WORK/no-session-yet"
HOME_DIR="$WORK/home"
session_pids() {
    grep -lzxF "XDG_RUNTIME_DIR=$RUN" /proc/[0-9]*/environ 2> /dev/null | sed -e 's|^/proc/||' -e 's|/environ$||'
}
reap_session() {
    local pids pid
    for _ in 1 2 3 4 5 6 7 8 9 10; do
        mapfile -t pids < <(session_pids)
        (( ${#pids[@]} )) || return 0
        sleep 0.5
    done
    for pid in "${pids[@]}"; do
        fail "LEAK: pid $pid ($(cat "/proc/$pid/comm" 2> /dev/null)) outlived the nested session"
    done
    kill -KILL "${pids[@]}" 2> /dev/null || true
}
keep_shots() {
    [[ -n ${TRAY_SHOTS:-} ]] || return 0
    mkdir -p "$TRAY_SHOTS" && cp -- "$WORK"/*.png "$WORK/qs.log" "$WORK/sni.log" "$TRAY_SHOTS/" 2> /dev/null || true
}
trap 'reap_session; keep_shots; if (( failed )); then echo "kept $WORK" >&2; else rm -rf "$WORK" "$RUN"; fi' EXIT

mkdir -p "$WORK/shell" "$WORK/bin" "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" \
    "$HOME_DIR/.local/state/quickshell/user" "$HOME_DIR/.cache"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
hypr_src="$REPO_ROOT/dots/.config/hypr"
for entry in "$hypr_src"/*; do
    name=$(basename -- "$entry")
    [[ $name == hyprland || $name == hyprland.lua || $name == custom ]] && continue
    ln -s "$entry" "$HOME_DIR/.config/hypr/$name"
done
cp -r -- "$hypr_src/hyprland/." "$HOME_DIR/.config/hypr/hyprland/"
echo '-- nothing at login' > "$HOME_DIR/.config/hypr/hyprland/execs.lua"
grep -v 'custom\.' "$hypr_src/hyprland.lua" > "$HOME_DIR/.config/hypr/hyprland.lua"
cat >> "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "WAYLAND-1", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
# no tray section: the shipped defaults
echo '{"language": {"ui": "en_US"}}' > "$HOME_DIR/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"

magick -size 640x400 xc:'#808080' "$WORK/flat.png"
magick -size 640x400 xc:'#a8a8a8' -fill '#888888' -draw 'rectangle 0,0 639,59' "$WORK/band.png"
magick -size 640x400 xc:'#e8e8e8' -fill '#585858' -draw 'rectangle 0,0 639,59' "$WORK/split.png"
# 64 px pictures, as an app sends them: glyphs, and plates with a coloured mark
magick -size 64x64 xc:none -fill none -stroke white -strokewidth 6 -draw "circle 32,32 32,10" "$WORK/fcitx.png"
magick -size 64x64 xc:none -fill '#1f2a44' -draw "roundrectangle 0,0 63,63 14,14" \
    -fill white -draw "circle 24,32 24,18" -fill '#f59e0b' -draw "rectangle 40,16 52,48" "$WORK/easyeffects.png"
magick -size 64x64 xc:none -fill '#eef0f3' -draw "roundrectangle 0,0 63,63 14,14" \
    -fill '#2563eb' -draw "circle 32,32 32,14" "$WORK/steam.png"
magick -size 64x64 xc:none -fill none -stroke white -strokewidth 8 -draw "line 12,12 52,52" -draw "line 52,12 12,52" "$WORK/kdeconnect.png"
magick -size 64x64 xc:none -fill '#15803d' -draw "roundrectangle 0,0 63,63 14,14" \
    -fill '#fde047' -draw "rectangle 16,16 48,48" "$WORK/khmer.png"
magick -size 64x64 xc:none -fill '#7c3aed' -draw "roundrectangle 0,0 63,63 14,14" "$WORK/lab.png"
for name in fcitx easyeffects steam kdeconnect khmer lab; do
    magick "$WORK/$name.png" -depth 8 "RGBA:$WORK/$name.rgba" || { fail "magick could not write $name.rgba"; exit 1; }
done

cat > "$WORK/sni.py" <<'PY'
import os
import signal
import sys

import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

item_id, title, tip, raw_path, log_path, menu_mode, pid_path = sys.argv[1:8]
with open(raw_path, "rb") as f:
    rgba = f.read()
argb = bytearray(len(rgba))  # IconPixmap is ARGB32 in network byte order
argb[0::4], argb[1::4], argb[2::4], argb[3::4] = rgba[3::4], rgba[0::4], rgba[1::4], rgba[2::4]
with open(pid_path, "w") as f:
    f.write(str(os.getpid()))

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

LABEL = "Open " + (title or item_id)
PROPS = {
    "Category": ("s", "ApplicationStatus"), "Id": ("s", item_id), "Title": ("s", title),
    "Status": ("s", "Active"), "WindowId": ("i", 0), "IconName": ("s", ""), "IconThemePath": ("s", ""),
    "IconPixmap": ("a(iiay)", [(64, 64, bytes(argb))]), "OverlayIconName": ("s", ""), "OverlayIconPixmap": ("a(iiay)", []),
    "AttentionIconName": ("s", ""), "AttentionIconPixmap": ("a(iiay)", []), "AttentionMovieName": ("s", ""),
    "ToolTip": ("(sa(iiay)ss)", ("", [], tip, "")), "ItemIsMenu": ("b", menu_mode == "only"),
    "Menu": ("o", "/NO_DBUSMENU" if menu_mode == "none" else "/MenuBar"),
}
MENU_PROPS = {"Version": ("u", 3), "TextDirection": ("s", "ltr"), "Status": ("s", "normal"), "IconThemePath": ("as", [])}
state = {"conn": None}

def log(line):
    with open(log_path, "a") as f:
        f.write(line + "\n")

def entry():
    return (1, {"label": GLib.Variant("s", LABEL)}, [])

def on_item(conn, sender, path, iface, method, params, invocation):
    log(f"{item_id} {method}")
    invocation.return_value(None)

def on_menu(conn, sender, path, iface, method, params, invocation):
    if method == "GetLayout":
        layout = entry() if params[0] == 1 else (0, {"children-display": GLib.Variant("s", "submenu")},
                                                   [GLib.Variant("(ia{sv}av)", entry())])
        invocation.return_value(GLib.Variant("(u(ia{sv}av))", (1, layout)))
    elif method == "GetGroupProperties":
        rows = [(i, {"label": GLib.Variant("s", LABEL)}) for i in params[0] if i == 1]
        invocation.return_value(GLib.Variant("(a(ia{sv}))", (rows,)))
    elif method == "GetProperty":
        invocation.return_value(GLib.Variant("(v)", (GLib.Variant("s", LABEL),)))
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
        print(f"{item_id}: registered", flush=True)
        return GLib.SOURCE_REMOVE
    except GLib.Error:
        return GLib.SOURCE_CONTINUE  # the shell's watcher is not up yet

def on_bus(conn, name):
    state["conn"] = conn
    item = Gio.DBusNodeInfo.new_for_xml(SNI).interfaces[0]
    conn.register_object("/StatusNotifierItem", item, on_item, lambda c, s, p, i, n: GLib.Variant(*PROPS[n]), None)
    if menu_mode != "none":
        menu = Gio.DBusNodeInfo.new_for_xml(MENU).interfaces[0]
        conn.register_object("/MenuBar", menu, on_menu, lambda c, s, p, i, n: GLib.Variant(*MENU_PROPS[n]), None)

def on_name(conn, name):
    if register(conn, name) == GLib.SOURCE_CONTINUE:
        GLib.timeout_add(300, register, conn, name)

def attention():
    PROPS["Status"] = ("s", "NeedsAttention")
    state["conn"].emit_signal(None, "/StatusNotifierItem", "org.kde.StatusNotifierItem", "NewStatus",
                              GLib.Variant("(s)", ("NeedsAttention",)))
    return GLib.SOURCE_CONTINUE

loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGUSR1, attention)
Gio.bus_own_name(Gio.BusType.SESSION, f"org.kde.StatusNotifierItem-{os.getpid()}-1",
                 Gio.BusNameOwnerFlags.NONE, on_bus, on_name, None)
loop.run()
PY

cat > "$WORK/shell/tray_probe.qml" <<'QML'
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property int failures: 0
    property int waited: 0
    readonly property string work: Quickshell.env("WORK")
    readonly property string configFile: Quickshell.env("HOME") + "/.config/koompi/config.json"
    property string wall: probe.work + "/flat.png"
    property var glass: null
    property bool flipped: false
    readonly property var ids: ["Fcitx", "easyeffects", "steam", "kdeconnect", "khmer-app", "tray-icon tray app lab"]
    // the five as the tray holds them: its order is the watcher's, not the order they registered in
    readonly property var apps: probe.fixtures.map(i => i.id).filter(id => id !== "Fcitx")
    readonly property var names: ({ "easyeffects": "Easy Effects", "steam": "Steam", "kdeconnect": "KDE Connect", "khmer-app": "កម្មវិធីសិក្សា", "tray-icon tray app lab": "tray-icon tray app lab" })
    readonly property var fixtures: SystemTray.items.values.filter(i => probe.ids.includes(i.id))

    function verdict(ok, text) {
        console.log((ok ? "PASS " : "FAIL ") + text);
        if (!ok)
            probe.failures++;
    }
    function later(ms, fn) {
        const t = Qt.createQmlObject("import QtQuick; Timer { repeat: false }", probe);
        t.interval = ms;
        t.triggered.connect(() => { t.destroy(); fn(); });
        t.start();
    }
    function run(argv, done) {
        const p = Qt.createQmlObject("import Quickshell.Io; Process {}", probe);
        p.command = argv;
        p.exited.connect(() => { p.destroy(); done(); });
        p.running = true;
    }
    function same(a, b) {
        return Math.abs(a.r - b.r) < 0.002 && Math.abs(a.g - b.g) < 0.002 && Math.abs(a.b - b.b) < 0.002 && Math.abs(a.a - b.a) < 0.002;
    }
    function findAll(obj, name, out) {
        out = out ?? [];
        if (!obj)
            return out;
        if (obj.objectName === name)
            out.push(obj);
        const kids = obj.children;
        for (let i = 0; kids && i < kids.length; i++)
            probe.findAll(kids[i], name, out);
        return out;
    }
    function find(obj, name) {
        return probe.findAll(obj, name)[0] ?? null;
    }
    function findTexts(obj, out) {
        out = out ?? [];
        if (!obj)
            return out;
        if (typeof obj.text === "string" && obj.text.length > 0 && obj.visible)
            out.push(obj.text);
        const kids = obj.children;
        for (let i = 0; kids && i < kids.length; i++)
            probe.findTexts(kids[i], out);
        return out;
    }
    readonly property var button: probe.find(host.contentItem, "trayButton")
    function list() {
        return tray.listWindow;
    }
    function rows() {
        return probe.findAll(tray.listWindow?.contentItem, "trayRow");
    }
    function row(id) {
        return probe.rows().find(r => r.item.id === id) ?? null;
    }
    function slot(id) {
        return probe.findAll(tray, "traySlot").find(s => s.modelData?.id === id) ?? null;
    }
    function slotIds() {
        return tray.slots.map(i => i.id);
    }
    function open(then) {
        tray.closeAll();
        probe.later(150, () => {
            tray.toggleList();
            probe.later(400, then);
        });
    }
    function keys(names, then) {
        const argv = ["wtype"];
        for (const k of names)
            argv.push("-k", k);
        probe.run(argv, () => probe.later(400, then));
    }

    // per frame, from the frame go() runs in to span ms after it
    property var frames: []
    property var sample: null
    property var go: null
    property var landed: null
    property real t0: 0
    property int span: 0
    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            if (probe.go) {
                const go = probe.go;
                probe.go = null;
                probe.t0 = Date.now();
                go();
            }
            probe.frames.push(Object.assign({ "t": Date.now() - probe.t0 }, probe.sample()));
            if (Date.now() - probe.t0 > probe.span) {
                sampler.running = false;
                const done = probe.landed;
                probe.landed = null;
                done(probe.frames);
            }
        }
    }
    function capture(sample, go, span, then) {
        probe.frames = [];
        probe.sample = sample;
        probe.go = go;
        probe.span = span;
        probe.landed = then;
        sampler.running = true;
    }
    // the first frame a value is at its end and stays there, its time counted from go()
    function landing(frames, key, end) {
        const at = frames.findIndex((f, i) => frames.slice(i).every(g => g[key] === end));
        return at < 0 ? { "index": -1, "t": Infinity } : { "index": at, "t": frames[at].t };
    }
    function firstMove(frames, key, start) {
        return frames.findIndex(f => f[key] !== start);
    }
    // Qt's animation clock steps one frame at a time, so a slow frame (a window mapping) stretches
    // the wall clock and not the motion: its length is its frames at the median frame's length
    function motion(frames, key, start, end) {
        const from = Math.max(0, probe.firstMove(frames, key, start) - 1), land = probe.landing(frames, key, end);
        const gaps = frames.slice(1).map((f, i) => f.t - frames[i].t).sort((a, b) => a - b);
        const frame = gaps[Math.floor(gaps.length / 2)];
        const count = land.index < 0 ? Infinity : land.index - from;
        return { "count": count, "frame": frame, "ms": count * frame, "wall": land.t - frames[from].t, "times": frames.map(f => f.t).join(" ") };
    }
    function took(m) {
        return m.count + " frames of " + m.frame + " ms, " + m.ms + " ms (wall clock " + m.wall + " ms; frames at " + m.times + ")";
    }

    // 1: an empty config: the input method pinned, the five in the list
    function defaults() {
        probe.verdict(Config.options.tray.invertPinnedItems === false, "defaults: invertPinnedItems is off");
        probe.verdict(JSON.stringify(Config.options.tray.pinnedItems) === '["Fcitx"]', "defaults: pinnedItems is Fcitx: " + JSON.stringify(Config.options.tray.pinnedItems));
        probe.verdict(JSON.stringify(probe.slotIds()) === '["Fcitx"]', "bar: Fcitx alone is on the bar: " + JSON.stringify(probe.slotIds()));
        probe.verdict(!!probe.button && probe.button.visible, "bar: the tray's button is there");
        probe.verdict(probe.find(host.contentItem, "trayAttentionDot")?.visible === false, "bar: no dot while no app asks for attention");
        probe.open(probe.listRows);
    }

    // 2: the rows, by name, in the tray's order, in their own colours
    function listRows() {
        const list = probe.list();
        probe.verdict(!!list && tray.listOpen, "list: the button opens it");
        if (!list)
            return probe.finish();
        const rows = probe.rows();
        const order = rows.map(r => r.item.id);
        probe.verdict(probe.apps.length === 5 && JSON.stringify(order) === JSON.stringify(probe.apps), "list: the five in the tray's order: " + JSON.stringify(order));
        const shown = rows.map(r => probe.find(r, "rowName").text);
        probe.verdict(JSON.stringify(shown) === JSON.stringify(order.map(id => probe.names[id])), "list: each by name, the id only when there is nothing else: " + JSON.stringify(shown));
        probe.verdict(rows.every(r => probe.find(r, "rowMenu").visible === ["easyeffects", "kdeconnect"].includes(r.item.id)), "list: the menu button on the apps that have a menu, and only there");
        // the lab app's plate is one flat colour: by the bar's rule (SysTrayItem) that is a glyph
        const glyphs = ["Fcitx", "kdeconnect", "tray-icon tray app lab"];
        probe.verdict(rows.every(r => probe.find(r, "rowGlyph").visible === glyphs.includes(r.item.id) && probe.find(r, "rowIcon").visible === !glyphs.includes(r.item.id)),
            "list: a picture in its own colours, a glyph in the list's ink: " + rows.map(r => r.item.id + "=" + (probe.find(r, "rowGlyph").visible ? "ink" : "own")).join(" "));
        probe.verdict(probe.same(probe.find(probe.row("kdeconnect"), "rowGlyph").color, host.barScheme.fg), "list: the glyph's ink is the names' colour");
        // edge and gravity both away from the bar: the tip's near side is the row's far end, past every row
        const tip = probe.find(probe.row("easyeffects"), "rowTip");
        probe.verdict(!!tip && tip.parent === probe.row("easyeffects") && tip.anchorEdges === Edges.Right && tip.anchorGravity === Edges.Right,
            "list: the pin and menu tips open beside their row, off its far end, not over the next row: " + (tip ? tip.anchorEdges + "/" + tip.anchorGravity : "no tip"));
        const edge = Math.round(probe.button.mapToItem(null, probe.button.width, 0).x);
        probe.verdict(Math.abs(list.placedX + list.implicitWidth - edge) <= 1 && list.placedY === 40,
            "list: under the button, flush with the bar, at " + list.placedX + "," + list.placedY);
        probe.run(["sh", "-c", "hyprctl -j layers > \"$WORK/layers.json\""], () => {
            probe.find(probe.row("easyeffects"), "rowIcon").grabToImage(result => {
                result.saveToFile(probe.work + "/row-icon.png");
                probe.rowMenus();
            });
        });
    }

    // 3: a menu-only app opens its menu; Escape closes that, then the list
    function rowMenus() {
        probe.row("kdeconnect").triggered();
        probe.later(500, () => {
            probe.verdict(tray.listOpen && tray.activeMenu !== null && tray.menuFromList, "rows: a menu-only app's row opens its menu, beside the list");
            probe.keys(["Escape"], () => {
                probe.verdict(tray.listOpen && tray.activeMenu === null, "keys: Escape closes the app's menu and keeps the list");
                probe.row("easyeffects").menuRequested();
                probe.later(600, () => {
                    const menu = tray.activeMenu;
                    const labels = menu ? probe.findTexts(menu.contentItem) : [];
                    probe.verdict(!!menu && labels.includes("Open Easy Effects") && labels.includes("Pin"), "rows: the menu button opens the app's own menu: " + JSON.stringify(labels));
                    probe.row("easyeffects").menuRequested();
                    probe.later(300, () => {
                        probe.verdict(tray.listOpen && tray.activeMenu === null, "rows: the menu button again closes it, the list stays");
                        probe.keys(["Escape"], () => {
                            probe.verdict(!tray.listOpen, "keys: a second Escape closes the list");
                            probe.open(probe.rowClick);
                        });
                    });
                });
            });
        });
    }

    // 4: a click on a row activates the app and closes the list; keys do the same
    function rowClick() {
        probe.row("khmer-app").triggered();
        probe.later(400, () => {
            probe.verdict(!tray.listOpen, "rows: a click on a row closes the list");
            const downs = Array(probe.apps.indexOf("steam") + 1).fill("Down");
            probe.open(() => probe.keys(downs.concat(["Return"]), () => {
                probe.verdict(!tray.listOpen, "keys: Return on a row acts and closes the list");
                probe.openMotion(false);
            }));
        });
    }

    // 5: the list opens as the bar's menus: the glass at once, rows and scale on one value
    function openMotion(reduce) {
        Config.options.appearance.reduceMotion = reduce;
        tray.closeAll();
        probe.later(300, () => probe.capture(() => {
            const list = tray.listWindow;
            const glass = probe.find(list?.contentItem, "trayListGlass");
            const rows = probe.find(list?.contentItem, "trayListRows");
            return { "open": !!list, "scale": glass?.scale ?? -1, "fade": rows?.opacity ?? -1, "alpha": glass ? glass.color.a * glass.opacity : -1 };
        }, () => tray.toggleList(), 300, frames => {
            const tag = reduce ? "open, Reduce Motion: " : "open: ";
            const live = frames.filter(f => f.open);
            probe.verdict(live.length > 0 && live.every(f => f.alpha >= 0.2), tag + "the glass is never under 0.2 alpha: " + live.map(f => f.alpha.toFixed(2)).join(" "));
            const fade = probe.landing(live, "fade", 1), scale = probe.landing(live, "scale", 1);
            const m = probe.motion(live, "fade", 0, 1);
            probe.verdict(m.ms <= Appearance.animationDuration.snap + m.frame, tag + "the rows are in within the snap step and a frame: " + probe.took(m));
            if (reduce)
                probe.verdict(live.every(f => f.scale === 1), tag + "no scale");
            else
                probe.verdict(probe.firstMove(live, "fade", 0) === probe.firstMove(live, "scale", 0.975) && fade.index === scale.index,
                    tag + "scale and rows start and land on the same frames: " + live.map(f => f.scale.toFixed(3) + "/" + f.fade.toFixed(2)).join(" "));
            if (!reduce)
                return probe.openMotion(true);
            Config.options.appearance.reduceMotion = false;
            probe.pinMotion();
        }));
    }

    // 6: Pin moves the app to the bar on the move role, one value for its room and its icon
    function pinMotion() {
        probe.open(() => probe.capture(() => {
            const s = probe.slot("steam");
            // the room it asks the layout for; the layout hands it over at the frame's polish
            return { "shown": s?.slotShown ?? 0, "width": s?.implicitWidth ?? 0, "fade": s ? s.children[0].opacity : 0 };
        }, () => probe.row("steam").pinRequested(), 400, frames => {
            const m = probe.motion(frames, "shown", 0, 1);
            probe.verdict(m.ms <= Appearance.animation.elementMove.duration + m.frame && frames.some(f => f.shown > 0 && f.shown < 1),
                "pin: the app comes onto the bar on the move role, within it and a frame: " + probe.took(m));
            probe.verdict(frames.every(f => Math.abs(f.width - 35 * f.shown) < 0.5 && Math.abs(f.fade - f.shown) < 0.01),
                "pin: its room and its icon are one value: " + frames.map(f => f.width.toFixed(1) + "/" + f.fade.toFixed(2)).join(" "));
            probe.verdict(JSON.stringify(Config.options.tray.pinnedItems) === '["Fcitx","steam"]', "pin: tray.pinnedItems holds it: " + JSON.stringify(Config.options.tray.pinnedItems));
            probe.verdict(JSON.stringify(probe.slotIds()) === '["Fcitx","steam"]' && !probe.row("steam") && tray.listOpen,
                "pin: it is on the bar and out of the list, which stays open");
            probe.later(600, () => probe.run(["cp", probe.configFile, probe.work + "/config-pinned.json"], probe.unpin));
        }));
    }
    function unpin() {
        Config.options.appearance.reduceMotion = true;
        tray.closeAll();
        probe.later(200, () => probe.capture(() => ({ "there": probe.slot("steam") ? 1 : 0, "shown": probe.slot("steam")?.slotShown ?? 0 }),
            () => TrayService.togglePin("steam"), 300, frames => {
                const gone = frames.findIndex(f => !f.there);
                probe.verdict(gone >= 0 && gone <= 2 && frames.every(f => f.shown === 0 || f.shown === 1),
                    "unpin, Reduce Motion: it leaves the bar with no move, gone by frame " + gone);
                Config.options.appearance.reduceMotion = false;
                probe.verdict(JSON.stringify(Config.options.tray.pinnedItems) === '["Fcitx"]', "unpin: tray.pinnedItems is Fcitx again");
                probe.later(600, () => probe.run(["cp", probe.configFile, probe.work + "/config-unpinned.json"], probe.attention));
            }));
    }

    // 7: an app asks for attention: a dot on the button
    function attention() {
        probe.run(["sh", "-c", "kill -USR1 \"$(cat \"$WORK/kdeconnect.pid\")\""], () => probe.later(800, () => {
            const dot = probe.find(host.contentItem, "trayAttentionDot"), chevron = probe.find(host.contentItem, "trayChevron");
            probe.verdict(dot?.visible === true, "attention: a dot on the button");
            // off the line the right arm draws, or arm and dot read as a check
            const c = chevron.mapToItem(host.contentItem, chevron.width / 2, chevron.height / 2);
            const d = dot.mapToItem(host.contentItem, dot.width / 2, dot.height / 2);
            const off = Math.abs(d.x - c.x - probe.button.reach + d.y - c.y + probe.button.reach / 2) / Math.SQRT2;
            const inside = probe.button.mapToItem(host.contentItem, 0, 0).y <= d.y - dot.height / 2 + 0.5;
            probe.verdict(off >= 3 && inside, "attention: the dot sits on the plate, " + off.toFixed(1) + " px off the line of the chevron's arm");
            probe.nothingToList();
        }));
    }

    // 8: every app pinned: no button, and the tray is only its icons; the switch still turns it over
    function nothingToList() {
        probe.open(() => {
            Config.options.tray.pinnedItems = probe.ids.slice();
            probe.later(700, () => {
                probe.verdict(!probe.button.visible && !tray.listOpen, "nothing to list: no button, and the open list closed");
                probe.verdict(Math.abs(tray.implicitWidth - (6 * 20 + 5 * 15)) < 0.5, "nothing to list: the tray is six icons and five gaps, " + tray.implicitWidth);
                Config.options.tray.invertPinnedItems = true;
                Config.options.tray.pinnedItems = ["Fcitx"];
                probe.later(700, () => {
                    probe.verdict(JSON.stringify(probe.slotIds()) === JSON.stringify(probe.apps) && probe.button.visible,
                        "the switch on: every app on the bar but Fcitx, which is in the list: " + JSON.stringify(probe.slotIds()));
                    Config.options.tray.invertPinnedItems = false;
                    probe.later(700, () => probe.contrast("dark", false));
                });
            });
        });
    }

    // 9: every name keeps 4.5:1 on the list's glass, dark and light, flipped and not
    function contrast(mode, flipped) {
        probe.flipped = flipped;
        probe.glass = { "flipped": flipped, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        const tag = mode + (flipped ? " flipped" : "");
        tray.closeAll();
        probe.later(500, () => {
            const chevron = probe.find(host.contentItem, "trayChevron"), bell = probe.find(host.contentItem, "probeBell");
            const c = chevron.mapToItem(host.contentItem, 0, 0), b = bell.mapToItem(host.contentItem, 0, 0);
            console.log("GEOM bar-" + tag.replace(" ", "-") + ".png " + (host.barScheme.lightText ? "light" : "dark") + " "
                + [c.x, c.y, chevron.width, chevron.height, b.x, b.y, bell.width, bell.height].map(Math.round).join(" "));
            probe.run(["grim", probe.work + "/bar-" + tag.replace(" ", "-") + ".png"], () => probe.listContrast(mode, flipped, tag));
        });
    }
    function listContrast(mode, flipped, tag) {
        probe.open(() => {
            const list = probe.list(), s = host.barScheme, h = list.screen.height;
            const tiles = BarTone.under(probe.wall, list.placedY / h, (list.placedY + list.implicitHeight) / h);
            const wall = s.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
            const a = list.surface.a;
            const under = Qt.rgba(a * s.glass.r + (1 - a) * wall, a * s.glass.g + (1 - a) * wall, a * s.glass.b + (1 - a) * wall, 1);
            const names = probe.findAll(list.contentItem, "rowName");
            const worst = Math.min(...names.map(n => s.contrast(n.color, under)));
            probe.verdict(names.length === 5 && worst >= 4.5, tag + ": every name 4.5:1 on the list, the worst " + worst.toFixed(2) + ":1");
            probe.verdict(names.every(n => probe.same(n.color, s.fg)), tag + ": the names are the bar's text colour");
            probe.verdict(probe.same(list.surface, host.barSurface), tag + ": the list is the bar's glass, " + list.surface + " and the bar " + host.barSurface);
            probe.row("khmer-app").keyHighlighted = true;
            probe.later(200, () => probe.run(["grim", probe.work + "/list-" + tag.replace(" ", "-") + ".png"], () => probe.menuGlass(tag, () => {
                if (!flipped && mode === "dark")
                    return probe.toneFade(false, () => probe.toneFade(true, () => probe.contrast(mode, true)));
                if (!flipped)
                    return probe.contrast(mode, true);
                if (mode === "dark")
                    return probe.bands("dark", 0, () => {
                        probe.light();
                        probe.later(300, () => probe.contrast("light", false));
                    });
                probe.bands("light", 0, probe.quits);
            })));
        });
    }

    // 9a: over band and split under the theme's own glass, the list's text on the bar's floor
    function bands(mode, index, then) {
        const walls = ["band", "split"];
        if (index >= walls.length) {
            probe.wall = probe.work + "/flat.png";
            return then();
        }
        probe.flipped = false;
        probe.wall = probe.work + "/" + walls[index] + ".png";
        probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        const tag = walls[index] + ", " + mode, own = probe.glass.tint;
        probe.open(() => probe.later(300, () => {
            const list = probe.list(), s = host.barScheme, h = list.screen.height;
            const tiles = BarTone.under(probe.wall, list.placedY / h, (list.placedY + list.implicitHeight) / h);
            const wall = s.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
            const under = probe.under(list.surface, wall);
            const names = probe.findAll(list.contentItem, "rowName");
            probe.verdict(probe.same(list.surface, host.barSurface), tag + ": the list is the bar's surface, " + list.surface + " and the bar " + host.barSurface);
            console.log("INFO " + tag + ": the bar's own tint " + own.toFixed(2) + ", drawn at " + host.barSurface.a.toFixed(2) + " while the list hangs");
            const worst = Math.min(...names.map(n => s.contrast(n.color, under)));
            probe.verdict(names.length > 0 && worst >= 4.5, tag + ": every name on the list " + worst.toFixed(2) + ":1 on the band's worst");
            for (const token of ["fg", "subtext"])
                probe.verdict(s.contrast(s[token], under) >= 4.5, tag + ": the bar's " + token + " " + s.contrast(s[token], under).toFixed(2) + ":1 on the band's worst under the list");
            probe.run(["grim", probe.work + "/list-" + walls[index] + "-" + mode + ".png"], () => {
                tray.closeAll();
                probe.later(500, () => {
                    probe.verdict(Math.abs(host.barSurface.a - own) <= 1e-3, tag + ": closed, the bar's own tint again, " + host.barSurface.a.toFixed(2));
                    probe.bands(mode, index + 1, then);
                });
            });
        }));
    }

    // every text and glyph drawn in an item, with its colour
    function inks(obj, out) {
        out = out ?? [];
        if (!obj || !obj.visible)
            return out;
        if (typeof obj.text === "string" && obj.text.length > 0 && obj.color !== undefined)
            out.push(obj);
        const kids = obj.children;
        for (let i = 0; kids && i < kids.length; i++)
            probe.inks(kids[i], out);
        return out;
    }
    function typeOf(obj) {
        return String(obj).split(/_QML|\(/)[0];
    }
    function under(c, wall) {
        return Qt.rgba(c.a * c.r + (1 - c.a) * wall, c.a * c.g + (1 - c.a) * wall, c.a * c.b + (1 - c.a) * wall, 1);
    }

    // 9b: an app's menu beside the list is a piece of the list's glass, in the bar's colours
    function menuGlass(tag, then) {
        probe.row("easyeffects").menuRequested();
        probe.later(700, () => {
            const menu = tray.activeMenu, list = probe.list(), s = host.barScheme;
            const glass = probe.find(menu?.contentItem, "trayMenuGlass");
            probe.verdict(!!glass, tag + ": the app's menu opens beside the list, the bar's glass");
            if (!glass)
                return then();
            const c = glass.color, l = list.surface;
            probe.verdict(probe.same(Qt.rgba(c.r, c.g, c.b, 1), Qt.rgba(l.r, l.g, l.b, 1)) && c.a >= l.a - 0.002,
                tag + ": the menu is the list's glass, as dense or denser: " + c + " beside " + l);
            // a popup is blurred through whatever window is under it: white under light text, black under dark
            const back = probe.under(c, s.lightText ? 1 : 0);
            const inks = probe.inks(menu.contentItem);
            const worst = Math.min(...inks.map(i => s.contrast(i.color, back)));
            probe.verdict(inks.length >= 3 && worst >= 4.5, tag + ": its text and glyphs 4.5:1 over a white or black window under it, the worst " + worst.toFixed(2) + ":1 at alpha " + c.a.toFixed(2));
            probe.verdict(inks.every(i => probe.same(i.color, s.fg) || probe.same(i.color, s.subtext)),
                tag + ": its text and glyphs are the bar's: " + inks.map(i => i.text + "=" + i.color).join(" "));
            const rule = probe.find(menu.contentItem, "trayMenuRule"), entry = probe.find(menu.contentItem, "trayMenuEntry");
            probe.verdict(!!rule && probe.same(rule.color, s.separator), tag + ": the rule under Pin is the bar's separator");
            probe.verdict(!!entry && probe.same(entry.colBackgroundHover, s.target.hover) && probe.same(entry.colRipple, s.pressed),
                tag + ": an entry's hover and press are the bar's");
            const shadows = [];
            const walk = o => { if (!o) return; if (/Shadow/.test(probe.typeOf(o))) shadows.push(probe.typeOf(o)); for (const k of o.children ?? []) walk(k); };
            walk(menu.contentItem);
            probe.verdict(glass.radius === Appearance.rounding.small && shadows.length === 0,
                tag + ": the bar menus' corner, " + glass.radius + ", and no shadow: " + JSON.stringify(shadows));
            probe.run(["grim", probe.work + "/menu-" + tag.replace(" ", "-") + ".png"], then);
        });
    }

    // 9c: the bar turns tone under the open list and menu: one fade for the bar's strip, the list's glass, which is
    // the strip as drawn (flush under it), and its text
    function toneFade(reduce, then) {
        Config.options.appearance.reduceMotion = reduce;
        const flip = !probe.flipped;
        probe.later(300, () => probe.capture(() => {
            const list = tray.listWindow, menu = tray.activeMenu;
            const glass = probe.find(menu?.contentItem, "trayMenuGlass"), name = probe.find(list?.contentItem, "rowName");
            const l = list?.surface ?? Qt.rgba(0, 0, 0, 0), g = glass?.color ?? Qt.rgba(0, 0, 0, 0);
            const bar = host.barSurface, fg = host.barScheme.fg;
            return { "bar": bar.toString(), "list": l.toString(), "name": name ? name.color.toString() : "", "menu": g.toString(), "lr": l.r, "mr": g.r, "ma": g.a,
                "flush": probe.same(l, bar), "ink": !!name && probe.same(name.color, fg) };
        }, () => {
            probe.flipped = flip;
            probe.glass = { "flipped": flip, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        }, 500, frames => {
            const tag = "tone " + (flip ? "flipped" : "back") + (reduce ? ", Reduce Motion: " : ": ");
            const limit = reduce ? 100 : Appearance.animation.elementMoveFast.duration;
            const last = frames[frames.length - 1];
            const bar = probe.motion(frames, "bar", frames[0].bar, last.bar);
            const list = probe.motion(frames, "list", frames[0].list, last.list);
            const name = probe.motion(frames, "name", frames[0].name, last.name);
            probe.verdict(bar.count >= 2 && bar.ms <= limit + bar.frame, tag + "the bar's strip fades on its role, " + probe.took(bar));
            probe.verdict(list.count >= 2 && list.ms <= limit + list.frame, tag + "the list's glass fades on the bar's role, " + probe.took(list));
            const lands = ["bar", "list", "name"].map(key => probe.landing(frames, key, last[key]).index);
            probe.verdict(Math.max(...lands) - Math.min(...lands) <= 1,
                tag + "the bar's strip, the list's glass and its names land together, " + bar.count + ", " + list.count + " and " + name.count + " frames");
            probe.verdict(frames.every(f => f.flush && f.ink), tag + "the list's glass is the bar's strip and its names the bar's text on every frame (ms:strip/glass/name): "
                + frames.map(f => f.t + ":" + f.bar + "/" + f.list + "/" + f.name + (f.flush && f.ink ? "" : "!")).join(" "));
            probe.verdict(frames.every(f => Math.abs(f.lr - f.mr) < 0.002), tag + "the menu's glass is the list's on every frame: " + frames.map(f => f.lr.toFixed(3) + "/" + f.mr.toFixed(3) + "@" + f.ma.toFixed(3)).join(" "));
            // each tone needs its own tint over the worst window: it moves on the turn's progress, never in one frame
            const ma0 = frames[0].ma, ma1 = frames[frames.length - 1].ma;
            const step = Math.max(...frames.slice(1).map((f, i) => Math.abs(f.ma - frames[i].ma)));
            probe.verdict(step <= Math.abs(ma1 - ma0) * 0.6 + 0.001, tag + "the menu's tint goes from " + ma0.toFixed(3) + " to " + ma1.toFixed(3)
                + " with the turn, its largest step in a frame " + step.toFixed(3));
            Config.options.appearance.reduceMotion = false;
            then();
        }));
    }

    // 10: an app quits while shown, one on the bar and one in the open list: each just leaves
    function quits() {
        Config.options.tray.pinnedItems = ["Fcitx", "steam"];
        probe.later(700, () => probe.open(() => {
            probe.run(["sh", "-c", "kill \"$(cat \"$WORK/steam.pid\")\" \"$(cat \"$WORK/khmer.pid\")\""], () => probe.later(1000, () => {
                probe.verdict(JSON.stringify(probe.slotIds()) === '["Fcitx"]', "quit: the pinned app left the bar: " + JSON.stringify(probe.slotIds()));
                const names = probe.rows().map(r => r.name).sort();
                probe.verdict(tray.listOpen && JSON.stringify(names) === '["Easy Effects","KDE Connect","tray-icon tray app lab"]',
                    "quit: the listed app left the open list: " + JSON.stringify(names));
                probe.finish();
            }));
        }));
    }
    // palette.json's light set, onto the theme as MaterialThemeLoader puts colors.json there
    function light() {
        const set = JSON.parse(Quickshell.env("PROBE_PALETTE")).light;
        const m = Appearance.m3colors;
        m.darkmode = false;
        for (const key in set) {
            const name = "m3" + key.replace(/_([a-z])/g, (_, ch) => ch.toUpperCase());
            if (m[name] !== undefined) m[name] = set[key];
        }
    }

    function finish() {
        tray.closeAll();
        console.log("PROBE DONE " + probe.failures);
        Qt.quit();
    }

    // the wallpaper, under everything: what a layer's blur sees
    PanelWindow {
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "probe-wallpaper"
        exclusionMode: ExclusionMode.Ignore
        anchors { left: true; right: true; top: true; bottom: true }
        color: "black"
        Image {
            anchors.fill: parent
            source: "file://" + probe.wall
            fillMode: Image.Stretch
        }
    }

    // stands in for Bar.qml's window: the names the bar's menus read off it, built as BarContent builds them, so
    // the surface drawn moves on the scheme's one fade with its colours and barSurfaceTarget is where it goes
    PanelWindow {
        id: host
        WlrLayershell.namespace: "quickshell:bar"
        anchors { left: true; right: true; top: true }
        exclusiveZone: 40
        implicitHeight: 63
        color: "transparent"
        readonly property BarScheme barScheme: BarScheme {
            flipped: probe.flipped
            animated: true
            surfaceTarget: host.barSurfaceTarget
        }
        readonly property var barGlass: probe.glass
        readonly property color barSurface: host.barScheme.surface
        readonly property color barSurfaceTarget: probe.glass ? ColorUtils.applyAlpha(host.barScheme.glass, host.barFloor.tint) : Appearance.colors.colBarBackground
        readonly property string barWallpaper: probe.wall
        readonly property BarFloor barFloor: BarFloor {
            scheme: host.barScheme
            wallpaper: probe.wall
            screenHeight: host.screen?.height ?? 800
            own: probe.glass?.tint ?? 0
        }

        Rectangle {
            width: parent.width
            height: 40
            color: host.barSurface
            RowLayout {
                anchors.fill: parent
                anchors.rightMargin: 120
                spacing: Appearance.spacing.normal
                Item {
                    Layout.fillWidth: true
                }
                SysTray {
                    id: tray
                    Layout.fillHeight: true
                }
                MaterialSymbol {
                    objectName: "probeBell"
                    text: "notifications"
                    iconSize: Appearance.font.pixelSize.larger
                    color: host.barScheme.fg
                }
            }
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            probe.waited++;
            if (probe.waited === 1) {
                BarTone.measure(probe.wall);
                BarTone.measure(probe.work + "/band.png");
                BarTone.measure(probe.work + "/split.png");
            }
            if (probe.waited > 600) {
                console.log("FAIL setup: the six apps never reached the tray: " + JSON.stringify(probe.fixtures.map(i => i.id)));
                return probe.finish();
            }
            if (!Config.ready || BarTone.tones[probe.wall] === undefined || BarTone.tones[probe.work + "/band.png"] === undefined
                || BarTone.tones[probe.work + "/split.png"] === undefined || probe.fixtures.length < 6)
                return;
            running = false;
            // what is cut from the bar finds it here, as it finds Bar.qml's window
            BarSurface.register((host.screen ?? Quickshell.screens[0]).name, host);
            probe.later(1500, probe.defaults);
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"

fixtures=()
cleanup() {
    if (( ${#fixtures[@]} )); then
        kill "${fixtures[@]}" 2> /dev/null || true
    fi
    nested_hyprland_stop "$hypr_pid" "$HYPRLAND_INSTANCE_SIGNATURE" || true
}
# one at a time, each on the bus before the next
fixture() {
    python3 -I "$WORK/sni.py" "$1" "$2" "$3" "$WORK/$4.rgba" "$WORK/sni.log" "$5" "$WORK/$4.pid" > "$WORK/$4.out" 2>&1 &
    fixtures+=("$!")
    for _ in $(seq 1 100); do
        grep -q registered "$WORK/$4.out" && return 0
        sleep 0.1
    done
    echo "fixture $1 never registered" >> "$WORK/sni.log"
}
if nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log"; then
    trap cleanup EXIT
    size="$(nested_hyprland_is_size 1280x800)" || { echo "$size" > "$WORK/monitor"; exit 1; }
    echo ready > "$WORK/monitor"
    cd "$WORK/shell" || exit 1
    QT_QPA_PLATFORM=wayland timeout 190 qs -p tray_probe.qml > "$WORK/qs.log" 2>&1 &
    qs_pid=$!
    fixture Fcitx "Fcitx" "Input Method" fcitx none
    fixture easyeffects "Easy Effects" "" easyeffects menu
    fixture steam "steam" "Steam" steam none
    fixture kdeconnect "" "KDE Connect" kdeconnect only
    fixture khmer-app "កម្មវិធីសិក្សា" "" khmer none
    fixture "tray-icon tray app lab" "" "" lab none
    wait "$qs_pid" || true
else
    echo missing > "$WORK/monitor"
fi
SH
chmod +x "$WORK/inner.sh"

run_session() {
    RUN="$(mktemp -d /tmp/hr.XXXXXX)"
    chmod 700 "$RUN"
    rm -f "$WORK/monitor" "$WORK/qs.log" "$WORK/sni.log"
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORM WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
        PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" \
        HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
        XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" \
        PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
        timeout 280 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1 || true
    reap_session
    rm -rf "$RUN"
}

for attempt in 1 2 3; do
    run_session
    [[ "$(cat "$WORK/monitor" 2> /dev/null)" == ready ]] && break
    grep -s ', not ' "$WORK/monitor" >&2 && { fail "setup: a session of another size than the test asks for"; exit 1; }
    echo "attempt $attempt: KWin gave the nested Hyprland no output, starting the session again" >&2
done
[[ "$(cat "$WORK/monitor" 2> /dev/null)" == ready ]] || { fail "setup: the nested Hyprland never got an output from KWin, so nothing can be drawn"; exit 1; }

out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)" || true
grep -E '^ DEBUG qml: (PASS|FAIL|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //' || true
if ! grep -q '^ DEBUG qml: PROBE DONE' <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2 || true
    fail "the tray probe did not pass"
fi
if grep -qE 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type|module .* is not installed' <<< "$out"; then
    grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type|module .* is not installed' <<< "$out" >&2
    fail "a QML error while the tray ran"
fi

# what reached the apps
sni="$(cat "$WORK/sni.log" 2> /dev/null)" || true
grep -q 'never registered' <<< "$sni" && fail "setup: $(grep 'never registered' <<< "$sni")"
grep -qx 'khmer-app Activate' <<< "$sni" || fail "rows: a click on the Khmer app's row did not activate it: $(tr '\n' '|' <<< "$sni")"
grep -qx 'steam Activate' <<< "$sni" || fail "keys: Down to Steam's row and Return did not activate it:$(tr '\n' '|' <<< "$sni")"
grep -q '^kdeconnect Activate' <<< "$sni" && fail "rows: a menu-only app was activated instead of opening its menu"
grep -qE '^(easyeffects|tray-icon tray app lab|Fcitx) Activate' <<< "$sni" && fail "rows: an app nobody clicked was activated: $(tr '\n' '|' <<< "$sni")"

# the pinned app reached the config file, and left it on Unpin
[[ "$(jq -c '.tray.pinnedItems' "$WORK/config-pinned.json" 2> /dev/null)" == '["Fcitx","steam"]' ]] \
    || fail "pin: config.json holds $(jq -c '.tray.pinnedItems' "$WORK/config-pinned.json" 2> /dev/null), not Fcitx and steam"
[[ "$(jq -c '.tray.pinnedItems' "$WORK/config-unpinned.json" 2> /dev/null)" == '["Fcitx"]' ]] \
    || fail "unpin: config.json holds $(jq -c '.tray.pinnedItems' "$WORK/config-unpinned.json" 2> /dev/null), not Fcitx alone"

# the list is a layer of the bar's menus, not a popup
jq -e '.. | objects | select(.namespace? == "quickshell:barMenu")' "$WORK/layers.json" > /dev/null 2>&1 \
    || fail "the list is not the quickshell:barMenu layer: $(jq -c '[.. | objects | .namespace? // empty]' "$WORK/layers.json" 2> /dev/null)"

# own colours in the list: the plate's orange mark survives; on the bar it would be grey
if [[ -f "$WORK/row-icon.png" ]]; then
    orange="$(magick "$WORK/row-icon.png" -fx 'r > 0.8 && g > 0.45 && g < 0.75 && b < 0.25 && a > 0.5 ? 1 : 0' -format '%[fx:mean*w*h]' info: 2> /dev/null)" || true
    [[ "${orange%%.*}" -ge 8 ]] || fail "rows: Easy Effects' icon is not in its own colours ($orange orange pixels)"
else
    fail "rows: no grab of a row's icon"
fi

# the chevron is drawn as wide as the bell beside it, in each of the four bars; its band leaves out the dot above it
geoms="$(sed -n 's/^ DEBUG qml: GEOM //p' <<< "$out")"
[[ "$(grep -c . <<< "$geoms")" -eq 4 ]] || fail "chevron: the probe placed $(grep -c . <<< "$geoms") bars, not four"
while read -r file ink cx cy cw ch bx by bw bh; do
    [[ -n "$file" ]] || continue
    polarity=()
    [[ "$ink" == dark ]] && polarity=(-negate)
    chevron="$(magick "$WORK/$file" -crop "${cw}x$(( ch - 6 ))+$cx+$(( cy + 3 ))" +repage -colorspace gray "${polarity[@]}" -threshold 55% -format '%@' info: 2> /dev/null)" || true
    bell="$(magick "$WORK/$file" -crop "${bw}x$bh+$bx+$by" +repage -colorspace gray "${polarity[@]}" -threshold 55% -format '%@' info: 2> /dev/null)" || true
    printf 'ok   %s: chevron drawn %s, bell %s\n' "$file" "${chevron%%+*}" "${bell%%+*}"
    (( ${chevron%%x*} >= ${bell%%x*} - 1 && ${chevron%%x*} <= ${bell%%x*} + 1 )) 2> /dev/null \
        || fail "chevron: drawn ${chevron%%+*} beside a bell drawn ${bell%%+*} in $file"
done <<< "$geoms"

(( failed )) && exit 1
echo "ok   tray: the bar shows Fcitx and one button; the list names the five in their own colours; rows activate, open menus, pin and unpin; keys; attention dot clear of the chevron, which is the bell's width; no button with nothing to list; motion on the bar's roles; names 4.5:1 in four cases, and with fg and subtext over band and split, dark and light, on the bar's floor; an app that quits just leaves"
