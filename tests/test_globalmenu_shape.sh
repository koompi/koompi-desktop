#!/usr/bin/env bash
# The global menu drops from the bar in the island's shape (job G7; Rithy, 2026-12-14: "the drop down should be the same
# design as the island invert curve and clean look"). The real GlobalMenu, GlobalMenuPopup and Island run under a
# Hyprland nested in headless KWin (private bus, own HOME and runtime dir), below a fixture bar window that carries what
# Bar.qml's window does, over a flat bright wallpaper. The probe reads each open level's shape (shapeReport):
#   the top level is the island's shape attached: its window is the body and a fillet each side, the island's fillet,
#     placed a fillet left of its title, the body under the title; at the screen's right edge it is kept on the screen,
#     so both fillets stay on the bar; at the left edge its body moves right of the fillet
#   a submenu is the same shape detached: a card, no fillet, its window its body
#   on a solid bar the pixels say so: inside each fillet, just under the bar, the bar's own colour; the fillet square's
#     outer corner the wallpaper; along a bar at the bottom too, the shape stood on the bar's upper edge
#   a click on a fillet strip's clear corner goes through: the menu's grab reads it as a click away and closes
#   opened from closed the body grows down from the bar: the new popup starts below reveal 1 and lands on 1, through
#     values between, never back; Right on to the next title makes a popup that is at reveal 1 at once, nothing replays
#   the open title has no plate (the menu under it is the bar grown down); a title under the pointer with no menu open
#     keeps its hover plate
# GM_SHOTS=<dir> keeps the shots, dark and light, solid and glass, top and bottom bar, a one-row menu, a submenu, the
# island beside an open menu, and the left joint of the dropdown and of the island, cropped the same, side by side.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq magick grim python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the menu's shape not drawn"; exit 0; }
done
[[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out, the shell cannot load"; exit 0; }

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
    kill -KILL "${pids[@]}" 2> /dev/null
}
keep_shots() {
    [[ -n ${GM_SHOTS:-} ]] || return 0
    mkdir -p "$GM_SHOTS" && cp -- "$WORK"/*.png "$WORK/qs.log" "$GM_SHOTS/" 2> /dev/null || true
}
trap 'reap_session; keep_shots; if (( failed )); then echo "kept $WORK" >&2; else rm -rf "$WORK" "$RUN"; fi' EXIT

mkdir -p "$WORK/shell" "$WORK/bin" "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" \
    "$HOME_DIR/.local/state/quickshell/user" "$HOME_DIR/.local/bin" "$HOME_DIR/.cache"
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
echo '{"windows": {"workspaceHelp": false}, "language": {"ui": "en_US"}}' > "$HOME_DIR/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$HOME_DIR/.local/bin/koompi-global-menu-daemon"
chmod +x "$WORK/bin/koompi-shelld" "$HOME_DIR/.local/bin/koompi-global-menu-daemon"
magick -size 640x400 xc:'#c8c8c8' "$WORK/flat.png"

# the pointer to x y of the output, and a left click with "click" (tests/wl_virtual_pointer.py's wire)
cat > "$WORK/pointer.py" <<'PY'
import os, struct, sys, time
sys.path.insert(0, sys.argv[1])
from wl_virtual_pointer import Wire, create_pointer
width, height, x, y = (int(float(v)) for v in sys.argv[2:6])
if os.path.realpath(os.environ["XDG_RUNTIME_DIR"]) == os.path.realpath(os.path.join("/run", "user", str(os.getuid()))):
    sys.exit("refusing to give the logged-in session a second pointer")
now = lambda: int(time.monotonic() * 1000) & 0xFFFFFFFF
wire = Wire(os.path.join(os.environ["XDG_RUNTIME_DIR"], os.environ["WAYLAND_DISPLAY"]))
pointer = create_pointer(wire)
for dx in (1, 0):
    wire.request(pointer, 1, struct.pack("<IIIII", now(), x + dx, y, width, height)); wire.request(pointer, 4); wire.roundtrip()
    time.sleep(0.15)
if sys.argv[6:] == ["click"]:
    for state in (1, 0):
        wire.request(pointer, 2, struct.pack("<III", now(), 0x110, state)); wire.request(pointer, 4); wire.roundtrip()
        time.sleep(0.05)
PY

cat > "$WORK/shell/shape_probe.qml" <<'QML'
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar
import qs.modules.koompi.island

ShellRoot {
    id: probe
    property int failures: 0
    property int waited: 0
    readonly property string work: Quickshell.env("WORK")
    readonly property string wall: probe.work + "/flat.png"
    property var glass: null
    property real menuX: 200
    readonly property var chain: globalMenu.popupWindows
    readonly property real fillet: Appearance.rounding.small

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
    function find(obj, test) {
        if (!obj)
            return null;
        if (test(obj))
            return obj;
        for (const kid of obj.children ?? []) {
            const hit = probe.find(kid, test);
            if (hit)
                return hit;
        }
        return null;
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
    function pointer(x, y, click, then) {
        const s = host.screen;
        probe.run(["python3", "-I", probe.work + "/pointer.py", Quickshell.env("REPO_ROOT") + "/tests", String(s.width), String(s.height),
            String(Math.round(x)), String(Math.round(y))].concat(click ? ["click"] : []), () => probe.later(400, then));
    }
    function shot(name, then) {
        probe.run(["grim", probe.work + "/" + name + ".png"], then);
    }
    function open(index, then) {
        globalMenu.closeMenu();
        probe.later(250, () => {
            globalMenu.switchTopLevel(index);
            probe.later(700, then);
        });
    }
    // a title button, out of the menu's row of them
    function title(index) {
        for (const child of globalMenu.children[0].children) {
            if (child.label === GlobalMenuService.menuItems[index].label)
                return child;
        }
        return null;
    }
    function top() {
        return probe.chain[0]?.shapeReport()[0] ?? null;
    }
    function pill(index) {
        return probe.find(probe.title(index), i => i.objectName === "globalMenuTitlePill")?.opacity ?? -1;
    }
    // each new top level's reveal the moment it registers, and its reveal on every frame after
    property var seen: null
    property real firstReveal: -1
    property var reveals: []
    Connections {
        target: globalMenu
        function onPopupWindowsChanged() {
            const p = globalMenu.popupWindows[0] ?? null;
            if (p && p !== probe.seen) {
                probe.seen = p;
                probe.firstReveal = p.reveal;
                probe.reveals = [];
            }
        }
    }
    FrameAnimation {
        running: !!probe.seen && probe.reveals.length < 120
        onTriggered: probe.reveals.push(probe.seen?.reveal ?? -1)
    }

    // the top level's shape: the body and a fillet each side, a fillet left of its title
    function attached(tag, r) {
        const at = probe.title(0).mapToItem(null, 0, 0).x;
        probe.verdict(!!r && r.detach === 0 && r.fillet === probe.fillet && r.bodyX === probe.fillet,
            tag + ": the top level is the shape attached, the island's fillet each side: " + JSON.stringify(r));
        probe.verdict(!!r && r.width === r.bodyWidth + 2 * r.fillet && r.height === r.bodyHeight,
            tag + ": its window is its body and the two fillets, " + r?.width + " for " + r?.bodyWidth + " + 2 x " + r?.fillet);
        probe.verdict(!!r && r.anchorX === at && r.x === Math.round(at - r.fillet),
            tag + ": placed a fillet left of its title, at " + r?.x + " for the title at " + at);
    }
    // pixels for the shell to read in a shot on a solid bar: each fillet just off the bar's edge, and each fillet
    // square's outer corner, with the wallpaper beside it to compare
    function pixels(shot, r, bottom) {
        const f = r.fillet, edge = bottom ? r.y + r.height : r.y;
        const inY = bottom ? edge - 2 : edge + 1, outY = bottom ? edge - f + 1 : edge + f - 2;
        console.log("PX " + shot + " fill left " + (r.x + f - 2) + " " + inY);
        console.log("PX " + shot + " fill right " + (r.x + r.width - f + 1) + " " + inY);
        console.log("PX " + shot + " clear left " + (r.x + 1) + " " + outY);
        console.log("PX " + shot + " clear right " + (r.x + r.width - 2) + " " + outY);
        console.log("REF " + shot + " " + (r.x - 8) + " " + outY + " " + (r.screenWidth - 60) + " " + (bottom ? edge + 20 : 20));
    }
    // the left joint, where the body leaves the bar, for a crop the same size as the island's
    function joint(shot, x, y, bottom) {
        console.log("JOINT " + shot + " " + Math.round(x) + " " + Math.round(y) + " " + (bottom ? 1 : 0));
    }

    // A: a solid bar, dark: the shape, the pixels, the joint, a submenu, a click through a fillet strip
    function solidTop() {
        probe.glass = null;
        probe.open(0, () => {
            const r = probe.top(), seen = probe.reveals.filter(v => v >= 0);
            probe.attached("solid", r);
            probe.verdict(probe.firstReveal >= 0 && probe.firstReveal < 1 && r.reveal === 1 && seen.some(v => v > 0 && v < 1)
                && seen.every((v, i) => i === 0 || v >= seen[i - 1]),
                "from closed: the body grows down, reveal " + probe.firstReveal + " at first, then " + seen.map(v => v.toFixed(2)).join(" "));
            probe.verdict(probe.pill(0) === 0, "the open title has no plate: " + probe.pill(0));
            probe.shot("solid-top-dark", () => {
                probe.pixels("solid-top-dark", r, false);
                probe.joint("solid-top-dark", r.x + r.fillet, r.y, false);
                probe.right();
            });
        });
    }
    // Right along the titles: the next menu is there at once, no replay of the grow
    function right() {
        globalMenu.handleKey(Qt.Key_Right);
        probe.later(500, () => {
            probe.verdict(globalMenu.openIdx === 1 && probe.firstReveal === 1 && probe.top()?.reveal === 1,
                "Right on to the next title: its popup is at reveal 1 at once (" + probe.firstReveal + "), nothing replays");
            probe.verdict(probe.pill(1) === 0 && probe.pill(0) === 0, "the newly open title has no plate either: " + probe.pill(1));
            probe.open(0, probe.submenu);
        });
    }
    function submenu() {
        const popup = probe.chain[0];
        popup.highlight = 2;
        popup.openHighlightedChild();
        probe.later(600, () => {
            const levels = popup.shapeReport(), sub = levels[1] ?? null;
            probe.verdict(levels.length === 2 && sub.detach === 1 && sub.fillet === 0 && sub.width === sub.bodyWidth && sub.bodyX === 0,
                "submenu: the same shape detached, a card with no fillet, its window its body: " + JSON.stringify(sub));
            probe.shot("submenu-solid-dark", () => {
                popup.closeDeepestChild();
                probe.later(300, probe.clickThrough);
            });
        });
    }
    function clickThrough() {
        const r = probe.top();
        probe.verdict(globalMenu.menuOpen, "click: the menu is open before the click");
        probe.pointer(r.x + 1, r.y + r.fillet - 2, true, () => {
            probe.verdict(!globalMenu.menuOpen, "click: a click on the left fillet strip's clear corner goes through, a click away, and the menu closes");
            probe.edges();
        });
    }

    // B: at the screen's right edge both fillets stay on the bar; at the left edge the body moves right of its fillet
    function edges() {
        probe.menuX = host.width - 120;
        probe.open(0, () => {
            const r = probe.top();
            probe.verdict(!!r && r.x + r.width === r.screenWidth && r.fillet === probe.fillet && r.x + r.bodyX + r.bodyWidth + r.fillet <= r.screenWidth,
                "right edge: kept on the screen, both fillets on the bar: " + JSON.stringify(r));
            probe.shot("right-edge-solid-dark", () => {
                probe.menuX = 0;
                probe.open(0, () => {
                    const l = probe.top();
                    probe.verdict(!!l && l.x === 0 && l.bodyX === probe.fillet && l.width === l.bodyWidth + 2 * l.fillet,
                        "left edge: the window at the screen's edge, the body right of its fillet: " + JSON.stringify(l));
                    probe.menuX = 200;
                    probe.bottomSolid();
                });
            });
        });
    }

    // C: a bar along the bottom: the shape stands on the bar's upper edge
    function bottomSolid() {
        Config.options.bar.bottom = true;
        probe.later(400, () => probe.open(0, () => {
            const r = probe.top();
            probe.verdict(!!r && r.y + r.height === host.screen.height - 40 && r.fillet === probe.fillet && r.width === r.bodyWidth + 2 * r.fillet,
                "bottom bar: the shape stands on the bar's upper edge, its fillets on the bar: " + JSON.stringify(r));
            probe.shot("solid-bottom-dark", () => {
                probe.pixels("solid-bottom-dark", r, true);
                probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
                probe.later(400, () => probe.open(0, () => probe.shot("glass-bottom-dark", () => {
                    Config.options.bar.bottom = false;
                    probe.later(400, probe.glassTop);
                })));
            });
        }));
    }

    // D: glass, dark: the shape and its joint; a one-row menu
    function glassTop() {
        probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
        probe.open(0, () => {
            const r = probe.top();
            probe.attached("glass", r);
            probe.shot("glass-top-dark", () => {
                probe.joint("glass-top-dark", r.x + r.fillet, r.y, false);
                probe.open(1, () => {
                    const one = probe.top();
                    probe.verdict(!!one && one.bodyHeight < 2 * one.radius + 20 && one.width === one.bodyWidth + 2 * one.fillet,
                        "one row: a one-row menu is the same shape, " + JSON.stringify(one));
                    probe.shot("one-row-glass-dark", probe.hover);
                });
            });
        });
    }

    // E: the pointer across the titles with a menu open, each title's menu in turn
    function hover() {
        globalMenu.closeMenu();
        const a = probe.title(0).mapToItem(null, probe.title(0).width / 2, 20), b = probe.title(1).mapToItem(null, probe.title(1).width / 2, 20);
        probe.pointer(b.x, b.y, false, () => probe.later(300, () => {
            probe.verdict(!globalMenu.menuOpen && probe.pill(1) === 1, "hover: with no menu open the title under the pointer keeps its plate: " + probe.pill(1));
            probe.shot("hover-title-glass-dark", () => probe.pointer(a.x, a.y, true, () => {
                probe.verdict(globalMenu.menuOpen && globalMenu.openIdx === 0, "hover: a click on the first title opens its menu");
                probe.pointer(b.x, b.y, false, () => probe.later(300, () => {
                    probe.verdict(globalMenu.openIdx === 1, "hover: the pointer onto the next title opens its menu instead, " + globalMenu.openIdx);
                    probe.shot("hover-across-glass-dark", () => probe.pointer(host.width - 40, 400, false, probe.islandJoint));
                }));
            }));
        }));
    }

    // F: the island open on the same bar, solid and glass: its left joint, cropped as the dropdown's; then the island
    // asked for (Super+M) beside an open menu
    function islandShape() {
        const win = island.window;
        return win ? probe.find(win.contentItem, i => i.toString().startsWith("BarDropShape")) : null;
    }
    function islandJoint() {
        globalMenu.closeMenu();
        probe.glass = null;
        probe.later(300, () => {
            island.open();
            probe.later(1200, () => {
                const shape = probe.islandShape();
                probe.verdict(!!shape && shape.f === probe.fillet && shape.detach === 0,
                    "island: open and attached, its fillet the dropdown's: " + (shape ? shape.f + ", detach " + shape.detach : "no shape"));
                const at = shape ? shape.mapToItem(null, shape.f, 0) : null;
                probe.shot("island-solid-dark", () => {
                    if (at)
                        probe.joint("island-solid-dark", at.x, island.edge, false);
                    probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
                    probe.later(600, () => probe.shot("island-glass-dark", () => {
                        if (at)
                            probe.joint("island-glass-dark", at.x, island.edge, false);
                        island.close();
                        probe.later(800, probe.islandBeside);
                    }));
                });
            });
        });
    }
    function islandBeside() {
        probe.open(0, () => {
            island.toggle();
            probe.later(1200, () => {
                console.log("INFO Super+M beside an open menu: the menu " + (globalMenu.menuOpen ? "stays open" : "closes") + ", the island " + island.state);
                probe.shot("island-beside-menu-glass-dark", () => {
                    island.close();
                    globalMenu.closeMenu();
                    probe.later(800, probe.lightMode);
                });
            });
        });
    }

    // G: light, solid and glass, top and bottom
    function lightMode() {
        probe.light();
        probe.glass = null;
        probe.later(600, () => probe.open(0, () => probe.shot("solid-top-light", () => {
            probe.glass = { "flipped": false, "tint": host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) };
            probe.later(400, () => probe.open(0, () => probe.shot("glass-top-light", () => {
                Config.options.bar.bottom = true;
                probe.later(400, () => probe.open(0, () => probe.shot("glass-bottom-light", () => {
                    probe.glass = null;
                    probe.later(400, () => probe.open(0, () => probe.shot("solid-bottom-light", () => {
                        Config.options.bar.bottom = false;
                        probe.finish();
                    })));
                })));
            })));
        })));
    }

    function finish() {
        globalMenu.closeMenu();
        console.log("PROBE DONE " + probe.failures);
        Qt.quit();
    }

    Island {
        id: island
    }

    // the wallpaper, under everything: what the glass the shell draws reads, as it reads Background.qml's
    PanelWindow {
        id: wallpaper
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "probe-wallpaper"
        exclusionMode: ExclusionMode.Ignore
        anchors { left: true; right: true; top: true; bottom: true }
        color: "black"
        Item {
            id: pan
            anchors.fill: parent
            Item {
                anchors.fill: parent
                Image {
                    id: picture
                    anchors.fill: parent
                    source: "file://" + probe.wall
                    fillMode: Image.Stretch
                }
            }
        }
        Component.onCompleted: GlassWallpaper.register(wallpaper.screen.name, { "glassPan": pan, "glassCells": [picture] })
    }

    PanelWindow {
        id: host
        WlrLayershell.namespace: "quickshell:bar"
        WlrLayershell.keyboardFocus: globalMenu.menuOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        anchors { left: true; right: true; top: !Config.options.bar.bottom; bottom: Config.options.bar.bottom }
        exclusiveZone: 40
        implicitHeight: 40
        color: "transparent"
        readonly property BarScheme barScheme: BarScheme {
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
            screenHeight: 800
            own: probe.glass?.tint ?? 0
        }

        // the bar's glass, drawn as Bar.qml draws it
        Rectangle {
            id: barCut
            anchors.fill: parent
            visible: false
        }
        BarGlass {
            anchors.fill: parent
            mask: barCut
            tint: host.barSurface
            at: Qt.point(0, Config.options.bar.bottom ? (host.screen?.height ?? 0) - host.height : 0)
        }
        GlobalMenu {
            id: globalMenu
            x: probe.menuX
            height: 40
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            probe.waited++;
            if (probe.waited > 300) {
                console.log("FAIL setup: the wallpaper was never measured");
                probe.finish();
            }
            if (probe.waited === 1) {
                BarTone.measure(probe.wall);
                GlobalMenuService.menuItems = [
                    { "id": 1, "label": "File", "enabled": true, "items": [
                        { "id": 11, "label": "New", "enabled": true },
                        { "id": 12, "label": "Open", "enabled": true },
                        { "id": 13, "label": "Recent", "enabled": true, "items": [
                            { "id": 131, "label": "notes.txt", "enabled": true },
                            { "id": 132, "label": "plan.md", "enabled": true }] },
                        { "id": 14, "sep": true },
                        { "id": 15, "label": "Quit", "enabled": true, "shortcut": "Ctrl+Q" }] },
                    { "id": 2, "label": "Edit", "enabled": true, "items": [{ "id": 21, "label": "Copy", "enabled": true }] },
                    { "id": 3, "label": "View", "enabled": true, "items": [{ "id": 31, "label": "Zoom In", "enabled": true }] }];
            }
            if (!Config.ready || BarTone.tones[probe.wall] === undefined)
                return;
            running = false;
            BarSurface.register((host.screen ?? Quickshell.screens[0]).name, host);
            probe.later(500, probe.solidTop);
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"

cleanup() { nested_hyprland_stop "$hypr_pid" "$HYPRLAND_INSTANCE_SIGNATURE"; }
if nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log"; then
    trap cleanup EXIT
    size="$(nested_hyprland_is_size 1280x800)" || { echo "$size" > "$WORK/monitor"; exit 1; }
    echo ready > "$WORK/monitor"
    cd "$WORK/shell" || exit 1
    QT_QPA_PLATFORM=wayland timeout 150 qs -p shape_probe.qml > "$WORK/qs.log" 2>&1
else
    echo missing > "$WORK/monitor"
fi
SH
chmod +x "$WORK/inner.sh"

palette="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")"
run_session() {
    RUN="$(mktemp -d /tmp/hr.XXXXXX)"
    chmod 700 "$RUN"
    rm -f "$WORK/monitor" "$WORK/qs.log"
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY -u QT_QPA_PLATFORM WORK="$WORK" REPO_ROOT="$REPO_ROOT" PROBE_PALETTE="$palette" \
        DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" \
        HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
        XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" \
        PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
        timeout 250 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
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

out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|INFO|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q '^ DEBUG qml: PROBE DONE' <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    fail "the menu shape probe did not pass"
fi
errors="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type|is not defined' <<< "$out" | grep -E 'koompi/bar/|shape_probe' | head -5)"
[[ -z $errors ]] || fail "a QML error in the bar's menus: $errors"

# the pixels: inside each fillet the bar's colour, in each fillet square's outer corner the wallpaper
pixel() { magick "$1" -crop "1x1+$2+$3" +repage -depth 8 -format '%[fx:round(r*255)] %[fx:round(g*255)] %[fx:round(b*255)]' info:; }
near() { local a b; read -r -a a <<< "$1"; read -r -a b <<< "$2"; (( ${a[0]} - ${b[0]} <= 3 && ${b[0]} - ${a[0]} <= 3 && ${a[1]} - ${b[1]} <= 3 && ${b[1]} - ${a[1]} <= 3 && ${a[2]} - ${b[2]} <= 3 && ${b[2]} - ${a[2]} <= 3 )); }
pixels=0
while read -r _ shot wx wy bx by; do
    png="$WORK/$shot.png"
    [[ -f $png ]] || { fail "pixels: no $shot shot"; continue; }
    wall="$(pixel "$png" "$wx" "$wy")" bar="$(pixel "$png" "$bx" "$by")"
    near "$wall" "$bar" && { fail "pixels ($shot): the bar ($bar) is the wallpaper's colour ($wall), so the fillets cannot be told"; continue; }
    while read -r _ _ kind side x y; do
        got="$(pixel "$png" "$x" "$y")"
        want="$bar"
        [[ $kind == clear ]] && want="$wall"
        if near "$got" "$want"; then
            echo "ok   pixels ($shot): the $side fillet's $([[ $kind == fill ]] && echo "inside is the bar's colour" || echo "outer corner is clear"), $got at $x,$y"
        else
            fail "pixels ($shot): the $side fillet's $kind pixel at $x,$y is $got, not $want (bar $bar, wallpaper $wall)"
        fi
        pixels=$(( pixels + 1 ))
    done < <(grep -oE "PX $shot [a-z]+ [a-z]+ [0-9]+ [0-9]+" <<< "$out")
done < <(grep -oE 'REF [a-z-]+ [0-9]+ [0-9]+ [0-9]+ [0-9]+' <<< "$out")
(( pixels == 8 )) || fail "pixels: $pixels read, not the eight (four on a solid top bar, four on a solid bottom one)"

# the joints, cropped the same: the dropdown's beside the island's, solid and glass, 8 times up
crop() { magick "$WORK/$1.png" -crop "72x56+$(( $2 - 36 ))+$(( $3 - 20 ))" +repage -filter point -resize 800% "$WORK/$4.png"; }
for kind in solid glass; do
    read -r _ _ mx my _ <<< "$(grep -oE "JOINT $kind-top-dark [0-9]+ [0-9]+ [01]" <<< "$out")"
    read -r _ _ ix iy _ <<< "$(grep -oE "JOINT island-$kind-dark [0-9]+ [0-9]+ [01]" <<< "$out")"
    if [[ -n ${mx:-} && -n ${ix:-} ]]; then
        crop "$kind-top-dark" "$mx" "$my" "joint-menu-$kind" && crop "island-$kind-dark" "$ix" "$iy" "joint-island-$kind" \
            && magick "$WORK/joint-menu-$kind.png" "$WORK/joint-island-$kind.png" -background '#ff00ff' -splice 16x0 +append "$WORK/joint-side-by-side-$kind.png" \
            && echo "ok   the joint ($kind): the dropdown's and the island's, cropped the same, side by side in joint-side-by-side-$kind.png"
    else
        fail "the joint ($kind): no position for the dropdown's ($mx) or the island's (${ix:-})"
    fi
    mx="" ix=""
done

(( failed )) && exit 1
echo "ok   the global menu drops in the island's shape: its window the body and a fillet each side, a fillet left of its title, kept on the screen with both fillets on the bar; a submenu the shape detached, no fillet; the bar's colour inside the fillets and the wallpaper at their outer corners, top and bottom; a click on a fillet strip goes through; from closed it grows down, along the titles it is there at once; the open title has no plate"
