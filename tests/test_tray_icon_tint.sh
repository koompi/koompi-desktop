#!/usr/bin/env bash
# The monochrome tray tints a glyph (one flat colour on clear) in the bar's ink and draws an
# app's picture (a mark on a plate) grey with its own light and dark kept, so a plate is not a
# solid square of ink. Headless: KWin's virtual backend hosts a probe with two bar tones; four
# StatusNotifierItems (python3 gi, IconPixmap only) - a white glyph, a black glyph, a dark
# plate and a light plate - go through the real SysTrayItem, and each drawn icon is
# pixel-checked; then tray.monochromeIcons goes off and the icons are their own colours again.
# TRAY_SHOTS=<dir> keeps the grabbed icons and the shell's log.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
ITEM="$SHELL_ROOT/modules/koompi/bar/SysTrayItem.qml"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- source ------------------------------------------------------------------
grep -q 'text: "extension"' "$ITEM" || fail "SysTrayItem.qml lost the fallback glyph for an icon that fails to load"
grep -q 'Behavior on' "$ITEM" && fail "SysTrayItem.qml animates a colour; the bar's scheme fades itself"
(( failed )) || echo "ok   source: the fallback glyph stays, no Behavior on the scheme's colours"

# --- headless ----------------------------------------------------------------
for tool in kwin_wayland qs dbus-run-session magick python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit $failed; }
done
python3 -I -c 'import gi; gi.require_version("Gio", "2.0")' 2> /dev/null || { echo "skip: python3 gi not installed, static checks only"; exit $failed; }

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/out" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"

# 64 px pictures, as an app sends them; the bar draws them at 20
magick -size 64x64 xc:none -fill none -stroke white -strokewidth 6 -draw "circle 32,32 32,10" \
    -stroke none -fill white -draw "circle 32,32 32,26" "$WORK/glyph-white.png"
magick -size 64x64 xc:none -fill none -stroke black -strokewidth 6 -draw "circle 32,32 32,10" \
    -stroke none -fill black -draw "circle 32,32 32,26" "$WORK/glyph-black.png"
magick -size 64x64 xc:none -fill '#1f2a44' -draw "roundrectangle 0,0 63,63 14,14" \
    -fill white -draw "circle 24,32 24,18" -fill '#f59e0b' -draw "rectangle 40,16 52,48" "$WORK/plate-dark.png"
magick -size 64x64 xc:none -fill '#eef0f3' -draw "roundrectangle 0,0 63,63 14,14" \
    -fill '#111827' -draw "circle 24,32 24,18" -fill '#2563eb' -draw "rectangle 40,16 52,48" "$WORK/plate-light.png"
for name in glyph-white glyph-black plate-dark plate-light; do
    magick "$WORK/$name.png" -depth 8 "RGBA:$WORK/$name.rgba" || { fail "magick could not write $name.rgba"; exit 1; }
done

cat > "$WORK/sni.py" <<'PY'
import os
import signal
import sys

import gi
gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

item_id, raw_path, size = sys.argv[1], sys.argv[2], int(sys.argv[3])
with open(raw_path, "rb") as f:
    rgba = f.read()
argb = bytearray(len(rgba))  # IconPixmap is ARGB32 in network byte order
argb[0::4], argb[1::4], argb[2::4], argb[3::4] = rgba[3::4], rgba[0::4], rgba[1::4], rgba[2::4]

XML = """<node><interface name="org.kde.StatusNotifierItem">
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

pixmap = [(size, size, bytes(argb))]
PROPS = {
    "Category": ("s", "ApplicationStatus"), "Id": ("s", item_id), "Title": ("s", item_id),
    "Status": ("s", "Active"), "WindowId": ("i", 0), "IconName": ("s", ""), "IconThemePath": ("s", ""),
    "IconPixmap": ("a(iiay)", pixmap), "OverlayIconName": ("s", ""), "OverlayIconPixmap": ("a(iiay)", []),
    "AttentionIconName": ("s", ""), "AttentionIconPixmap": ("a(iiay)", []), "AttentionMovieName": ("s", ""),
    "ToolTip": ("(sa(iiay)ss)", ("", [], item_id, "")), "ItemIsMenu": ("b", False), "Menu": ("o", "/NO_DBUSMENU"),
}

def on_call(conn, sender, path, iface, method, params, invocation):
    invocation.return_value(None)

def register(conn, name):
    try:
        conn.call_sync("org.kde.StatusNotifierWatcher", "/StatusNotifierWatcher", "org.kde.StatusNotifierWatcher",
                       "RegisterStatusNotifierItem", GLib.Variant("(s)", (name,)), None, Gio.DBusCallFlags.NONE, 2000, None)
        print(f"{item_id}: registered as {name}", flush=True)
        return GLib.SOURCE_REMOVE
    except GLib.Error:
        return GLib.SOURCE_CONTINUE  # the shell's watcher is not up yet

def on_bus(conn, name):
    iface = Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0]
    conn.register_object("/StatusNotifierItem", iface, on_call, lambda c, s, p, i, n: GLib.Variant(*PROPS[n]), None)

def on_name(conn, name):
    if register(conn, name) == GLib.SOURCE_CONTINUE:
        GLib.timeout_add(300, register, conn, name)

loop = GLib.MainLoop()
GLib.unix_signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, loop.quit)
Gio.bus_own_name(Gio.BusType.SESSION, f"org.kde.StatusNotifierItem-{os.getpid()}-1",
                 Gio.BusNameOwnerFlags.NONE, on_bus, on_name, None)
loop.run()
PY

cat > "$WORK/shell/tray_probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.modules.common
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property string out: Quickshell.env("PROBE_OUT")
    readonly property var ids: ["koompi-test-glyph-white", "koompi-test-glyph-black", "koompi-test-plate-dark", "koompi-test-plate-light"]
    readonly property var fixtures: SystemTray.items.values.filter(i => probe.ids.includes(i.id))
        .sort((a, b) => probe.ids.indexOf(a.id) - probe.ids.indexOf(b.id))
    property int ticks: 0
    property int settled: 0
    property int pending: 0

    function findNamed(obj, name) {
        if (obj.objectName === name) return obj;
        const list = obj.children;
        for (let i = 0; list && i < list.length; i++) {
            const found = probe.findNamed(list[i], name);
            if (found) return found;
        }
        return null;
    }

    Variants {
        id: tones
        model: [false, true]
        FloatingWindow {
            id: tone
            required property bool modelData
            readonly property string toneName: tone.modelData ? "flipped" : "unflipped"
            property BarScheme barScheme: BarScheme { flipped: tone.modelData }
            implicitWidth: 240
            implicitHeight: 48
            color: "transparent"
            Rectangle {
                id: ground
                objectName: "ground"
                anchors.fill: parent
                color: tone.barScheme.worstCase
                Row {
                    anchors.centerIn: parent
                    spacing: 12
                    Repeater {
                        model: probe.fixtures
                        SysTrayItem {
                            required property SystemTrayItem modelData
                            objectName: modelData.id
                            item: modelData
                        }
                    }
                }
            }
        }
    }

    property bool coloured: false
    function save(item, path) {
        probe.pending++;
        item.grabToImage(result => {
            if (!result.saveToFile(path)) console.log("FAIL could not save " + path);
            if (--probe.pending > 0) return;
            if (!probe.coloured) {
                // then the setting off: every icon in its own colours, as before this change
                probe.coloured = true;
                Config.options.tray.monochromeIcons = false;
                colourTimer.start();
            } else {
                console.log("PROBE DONE");
                Qt.quit();
            }
        });
    }
    Timer {
        id: colourTimer
        interval: 1000
        onTriggered: {
            const win = tones.instances.find(w => w.toneName === "unflipped");
            for (const name of ["plate-dark", "glyph-black"])
                probe.save(probe.findNamed(win.contentItem, "koompi-test-" + name), probe.out + "/colour-" + name + ".png");
        }
    }

    Timer {
        interval: 250; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 240) {
                console.log("FAIL probe timed out: " + probe.fixtures.length + " of 4 tray items arrived");
                Qt.quit();
                return;
            }
            if (probe.fixtures.length < 4) return;
            const wins = tones.instances;
            const items = [];
            for (const win of wins)
                for (const id of probe.ids) {
                    const it = probe.findNamed(win.contentItem, id);
                    if (it) items.push(it);
                }
            // a build without the sampler has no `reading` and draws at once
            if (items.length < 8 || items.some(it => it.reading === null)) return;
            if (++probe.settled < 6) return;
            running = false;
            for (const win of wins) {
                console.log("TONE " + win.toneName + " fg=" + win.barScheme.fg + " ground=" + win.barScheme.worstCase);
                for (const id of probe.ids) {
                    const it = probe.findNamed(win.contentItem, id);
                    console.log("ICON " + win.toneName + " " + id + " glyph=" + it.isGlyph
                        + (it.reading ? " greys=" + it.reading.low.toFixed(2) + ".." + it.reading.high.toFixed(2) : "") + " size=" + it.width + "x" + it.height + " source=" + it.item.icon);
                    probe.save(it, probe.out + "/" + win.toneName + "-" + id.replace("koompi-test-", "") + ".png");
                }
                probe.save(probe.findNamed(win.contentItem, "ground"), probe.out + "/" + win.toneName + "-row.png");
            }
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
cd "$PROBE_WORK/shell" || exit 1
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 80 qs -p "$PROBE_WORK/shell/tray_probe.qml" > "$PROBE_WORK/qs.log" 2>&1 &
qs_pid=$!
pids=()
for name in glyph-white glyph-black plate-dark plate-light; do
    python3 -I "$PROBE_WORK/sni.py" "koompi-test-$name" "$PROBE_WORK/$name.rgba" 64 >> "$PROBE_WORK/sni.log" 2>&1 &
    pids+=($!)
done
wait "$qs_pid"
kill "${pids[@]}" 2> /dev/null
wait
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_OUT="$WORK/out" PROBE_WORK="$WORK" \
    QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 400 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
grep -E '^ DEBUG qml: (TONE|ICON|FAIL|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    echo "--- fixtures ---" >&2
    tail -8 "$WORK/sni.log" >&2
    fail "the headless tray probe did not finish"
    exit 1
fi
if problems="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type|WARN.*(SysTrayItem|tray_probe)\.qml' <<< "$out")"; then
    echo "$problems" >&2
    fail "the tray logged a binding loop, a script error or a warning"
fi

tones="$(grep -oE 'TONE [a-z]+ fg=#[0-9a-f]+ ground=#[0-9a-f]+' <<< "$out")"
python3 -I - "$WORK/out" "$tones" <<'PY' || failed=1
import subprocess
import sys

out, tones = sys.argv[1], sys.argv[2]
bad = 0

def hexrgb(h):
    h = h.lstrip("#")[-6:]
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))

def luma(rgb):
    return (0.2126 * rgb[0] + 0.7152 * rgb[1] + 0.0722 * rgb[2]) / 255

def pixels(path):
    size = subprocess.run(["magick", "identify", "-format", "%w %h", path], capture_output=True, text=True, check=True).stdout
    w, h = map(int, size.split())
    raw = subprocess.run(["magick", path, "-depth", "8", "RGBA:-"], capture_output=True, check=True).stdout
    return w * h, [tuple(raw[i:i + 4]) for i in range(0, len(raw), 4)]

def verdict(ok, text):
    global bad
    print(("ok   " if ok else "FAIL: ") + text, file=sys.stdout if ok else sys.stderr)
    bad += not ok

grounds = {}
for line in tones.splitlines():
    _, tone, fg, ground = line.split()
    fg, ground = hexrgb(fg.split("=")[1]), hexrgb(ground.split("=")[1])
    grounds[tone] = luma(ground)
    shade = "dark" if luma(ground) < 0.5 else "light"
    for name in ("glyph-white", "glyph-black"):
        total, px = pixels(f"{out}/{tone}-{name}.png")
        covered = sum(1 for p in px if p[3] >= 128)
        solid = [p for p in px if p[3] >= 230]
        off = [p for p in solid if max(abs(p[c] - fg[c]) for c in range(3)) > 8]
        verdict(0 < covered < 0.7 * total and len(solid) >= 10 and not off,
                f"{shade} bar: {name} is the ink #{bytes(fg).hex()} on {len(solid)} solid px, {len(off)} off it, {covered / total:.0%} covered")
    for name in ("plate-dark", "plate-light"):
        total, px = pixels(f"{out}/{tone}-{name}.png")
        solid = [p for p in px if p[3] >= 230]
        bins = [0] * 20
        for p in solid:
            bins[min(19, int(luma(p) * 20))] += 1
        levels = [(i + 0.5) / 20 for i, n in enumerate(bins) if n >= 0.05 * total]
        common = (max(range(20), key=lambda i: bins[i]) + 0.5) / 20
        spread = max(levels) - min(levels) if levels else 0
        verdict(len(solid) >= 0.7 * total and spread > 0.25,
                f"{shade} bar: {name} keeps its light and dark, levels {', '.join(f'{v:.2f}' for v in levels)} (each over 5%), {len(solid) / total:.0%} solid")
        verdict(abs(common - luma(ground)) > 0.25,
                f"{shade} bar: {name}'s plate at {common:.2f} stands off the bar at {luma(ground):.2f}")

def near(p, rgb, tol=14):
    return p[3] >= 230 and max(abs(p[c] - rgb[c]) for c in range(3)) <= tol

total, px = pixels(f"{out}/colour-plate-dark.png")
navy, orange = sum(near(p, (0x1f, 0x2a, 0x44)) for p in px), sum(near(p, (0xf5, 0x9e, 0x0b)) for p in px)
verdict(navy >= 0.3 * total and orange >= 0.05 * total,
        f"monochrome off: the plate is its own navy on {navy / total:.0%} and orange on {orange / total:.0%}")
total, px = pixels(f"{out}/colour-glyph-black.png")
solid = [p for p in px if p[3] >= 230]
verdict(len(solid) >= 10 and all(near(p, (0, 0, 0), 8) for p in solid),
        f"monochrome off: the black glyph is black on {len(solid)} solid px")
verdict(len(grounds) == 2 and abs(grounds["unflipped"] - grounds["flipped"]) > 0.5,
        "the two tones are a dark bar and a light bar: " + ", ".join(f"{t} {v:.2f}" for t, v in grounds.items()))
sys.exit(1 if bad else 0)
PY

if [[ -n "${TRAY_SHOTS:-}" ]]; then
    mkdir -p "$TRAY_SHOTS" && cp "$WORK/out"/*.png "$WORK/qs.log" "$TRAY_SHOTS/"
fi
(( failed )) || echo "ok   headless: glyphs take the ink, pictures keep two levels on a dark bar and a light one"
exit $failed
