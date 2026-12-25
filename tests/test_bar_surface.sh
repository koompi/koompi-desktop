#!/usr/bin/env bash
# The bar's surface, shared (design bar-surfaces-2026-12, 3.3 to 3.5).
#   Registry: with two screens BarSurface.bars has both bars under their screens' names, each
#   carrying what a reader takes (barScheme with the accent and error pairs, barGlass,
#   barSurface, barSurfaceTarget, barWallpaper); a binding on the map follows a screen taken
#   out of bar.screenList and put back, and the bar closing.
#   Runtime file: $XDG_RUNTIME_DIR/koompi-bar-surface.json, in a private runtime dir. It appears
#   and parses, with exactly the version 1 keys and types and the shell's pid; it changes from
#   flipped glass to glass to solid and with Reduce Motion; each change is a new file renamed
#   into place (a new inode, no temporary left beside it), written once per switch and not on
#   the fade's frames; it goes when the bar has no background or no bar is open, and after the
#   shell quits; nothing is written outside the runtime dir.
#   Layer rules: quickshell:island not blurred by Hyprland (its glass is drawn, BarGlass), kiri-voice blurred at 0.2.
# Headless: KWin's virtual backend with two outputs, on a private bus; Hyprland's state faked.
#   A floating window moved against the bar, nested in Hyprland with the real daemon
#   (tests/bar-float-session.sh): solid within 1.5 s, and glass again within 1.5 s when it is moved away,
#   five times; Hyprland keeps the window where it was put, under the bar's zone. It sends no event for
#   a floating move, so the bar asks for the windows itself while one floats (BarUnder).
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
RULES="$REPO_ROOT/dots/.config/hypr/hyprland/rules.lua"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- layer rules ---------------------------------------------------------------
grep -qxF 'hl.layer_rule({ match = { namespace = "quickshell:island" }, blur = false})' "$RULES" \
    || fail "rules.lua: Hyprland blurs quickshell:island, whose glass the shell draws"
grep -qxF 'hl.layer_rule({ match = { namespace = "kiri-voice" }, blur = true})' "$RULES" \
    || fail "rules.lua: kiri-voice is not blurred"
grep -qxF 'hl.layer_rule({ match = { namespace = "kiri-voice" }, ignore_alpha = 0.2})' "$RULES" \
    || fail "rules.lua: kiri-voice has no ignore_alpha = 0.2"
(( failed )) || echo "ok   layer rules: quickshell:island drawn glass, not blurred by Hyprland; kiri-voice blurred at 0.2"

# --- headless --------------------------------------------------------------------
for tool in qs kwin_wayland dbus-run-session magick; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit $failed; }
done

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
# a daemon that stays up and says nothing: one that exits has ShellServices clear the faked state
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"
magick -size 640x400 xc:'#ececec' "$WORK/bright.png"
magick -size 640x400 xc:'#1c1c1c' "$WORK/dark.png"

cat > "$WORK/shell/surface_probe.qml" <<'QML'
import Quickshell
import Quickshell.Io
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property string work: Quickshell.env("PROBE_WORK")
    property string file: Quickshell.env("XDG_RUNTIME_DIR") + "/koompi-bar-surface.json"
    property int failures: 0
    property bool started: false
    // a binding on the map, to show it follows
    readonly property var names: Object.keys(BarSurface.bars).sort()
    property int descriptionChanges: 0
    property var lastInode: ""

    Bar { id: bar }

    Connections {
        target: BarSurface
        function onDescriptionChanged() { probe.descriptionChanges++; }
    }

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
    function show(under) {
        const monitors = Quickshell.screens.map(s => ({ name: s.name, x: s.x, y: s.y, width: s.width, height: s.height, scale: 1, specialWorkspace: { id: -98 } }));
        const first = Quickshell.screens[0];
        const w = { address: "0xf1", "class": "kitty", initialClass: "kitty", title: "kitty", mapped: true, hidden: false, pid: 1,
                    workspace: { id: -98 }, at: [first.x, first.y], size: [first.width, first.height] };
        ShellServices.hyprland = { windows: under ? [w] : [], active_window: null, workspaces_numbered: [], monitors: monitors, layers: ({}) };
    }
    function wall(name) {
        Config.options.background.wallpaperPath = probe.work + "/" + name + ".png";
    }

    // the file's inode and text, and what else is in the runtime dir; then(inode, text, others)
    property var onLook: null
    Process {
        id: look
        command: ["bash", "-c", 'f="$1"; if [[ -e "$f" ]]; then stat -c %i "$f"; else echo none; fi; echo "--"; ls -A "$(dirname "$f")" | grep -vxF "$(basename "$f")" | grep -i surface; echo "--"; cat "$f" 2>/dev/null', "bash", probe.file]
        stdout: StdioCollector {
            id: lookOut
            onStreamFinished: {
                const parts = lookOut.text.split("--\n");
                const then = probe.onLook;
                probe.onLook = null;
                then(parts[0].trim(), (parts[2] ?? "").trim(), (parts[1] ?? "").trim());
            }
        }
    }
    function peek(then) {
        probe.onLook = then;
        look.running = true;
    }
    // the inodes the file had, every 20 ms for 600 ms after a switch
    property var onWatch: null
    Process {
        id: watch
        command: ["bash", "-c", 'for i in $(seq 30); do stat -c %i "$1" 2>/dev/null || echo none; sleep 0.02; done', "bash", probe.file]
        stdout: StdioCollector {
            id: watchOut
            onStreamFinished: {
                const then = probe.onWatch;
                probe.onWatch = null;
                then(watchOut.text.trim().split("\n"));
            }
        }
    }
    // switch, and report the writes it caused and the file after it
    function switched(label, go, check, next) {
        const before = probe.lastInode;
        probe.descriptionChanges = 0;
        probe.onWatch = inodes => {
            const fresh = [...new Set(inodes)].filter(i => i !== before && i !== "none");
            probe.peek((inode, text, others) => {
                check(inode, text, others, fresh);
                // at most: solid while the new wallpaper is measured, its ground, and the glass it asks for
                probe.verdict(probe.descriptionChanges <= 3 && fresh.length <= 1, label + ": " + probe.descriptionChanges
                    + " description changes and " + fresh.length + " new file(s) for one switch, none on the fade's frames");
                if (inode !== "none")
                    probe.lastInode = inode;
                next();
            });
        };
        watch.running = true;
        go();
    }
    function parse(text) {
        try {
            return JSON.parse(text);
        } catch (e) {
            return null;
        }
    }
    function shape(label, text) {
        const d = probe.parse(text);
        if (!d) {
            probe.verdict(false, label + ": the file parses: '" + text + "'");
            return null;
        }
        const keys = ["version", "pid", "solid", "flipped", "surface", "alpha", "ink", "subtext", "accent", "on_accent", "error", "bar_height", "fade_ms", "ground"];
        const hex = v => typeof v === "string" && /^#[0-9a-f]{6}$/.test(v);
        probe.verdict(JSON.stringify(Object.keys(d).sort()) === JSON.stringify(keys.slice().sort()), label + ": exactly the version 1 keys: " + Object.keys(d).join(","));
        probe.verdict(d.version === 1 && d.pid === Quickshell.processId && typeof d.solid === "boolean" && typeof d.flipped === "boolean"
            && ["surface", "ink", "subtext", "accent", "on_accent", "error"].every(k => hex(d[k]))
            && typeof d.alpha === "number" && d.alpha >= 0.2 && d.alpha <= 1 && d.bar_height === Appearance.sizes.barHeight && typeof d.fade_ms === "number"
            && d.ground?.length === 2 && d.ground.every(v => typeof v === "number") && d.ground[0] <= d.ground[1],
            label + ": types, the shell's pid " + Quickshell.processId + " and the bar's height");
        console.log("FILE " + label + ": " + text);
        return d;
    }

    function registry() {
        const screens = Quickshell.screens.map(s => s.name).sort();
        probe.verdict(JSON.stringify(probe.names) === JSON.stringify(screens), "two screens, two bars: " + probe.names.join(", ") + " for screens " + screens.join(", "));
        for (const name of probe.names) {
            const w = BarSurface.bars[name];
            const s = w.barScheme;
            const tokens = ["fg", "subtext", "inactive", "element", "elementActive", "hover", "pressed", "group", "separator",
                            "accent", "onAccent", "accentHover", "accentActive", "error", "onError", "glass", "ink"];
            const missing = tokens.filter(t => s[t] === undefined || s[t] === null);
            probe.verdict(w.screen.name === name && missing.length === 0 && typeof s.flipped === "boolean" && typeof s.lightText === "boolean"
                && typeof s.tintOver === "function" && w.barGlass !== undefined && w.barSurface !== undefined && w.barSurfaceTarget !== undefined
                && typeof w.barWallpaper === "string", name + ": the bar on that screen, with its scheme, glass, surface, target and wallpaper"
                + (missing.length ? "; missing " + missing.join(", ") : ""));
            probe.verdict(s.onAccent.toString() !== s.accent.toString() && s.contrast(s.onAccent, s.accent) >= 4.5,
                name + ": onAccent " + s.onAccent + " reads on accent " + s.accent);
        }
    }

    function run() {
        probe.registry();
        probe.verdict(BarSurface.path === probe.file, "the file is in XDG_RUNTIME_DIR: " + BarSurface.path);
        probe.peek((inode, text, others) => {
            const d = probe.shape("flipped glass", text);
            probe.verdict(d && !d.solid && d.flipped && d.fade_ms === 200, "a bright wallpaper in dark mode: flipped glass, fade_ms 200");
            probe.verdict(d && d.ground[0] > 0.9, "ground: the whole wallpaper is bright: " + (d ? d.ground : "none"));
            probe.verdict(d && d.surface === BarSurface.hex(BarSurface.focusedBar.barSurfaceTarget), "the surface is where the focused bar is going");
            probe.verdict(others.length === 0, "nothing else named for the surface in the runtime dir: '" + others + "'");
            probe.lastInode = inode;
            probe.switched("to own glass", () => probe.wall("dark"), (inode2, text2, others2, fresh) => {
                const d2 = probe.shape("glass", text2);
                probe.verdict(d2 && !d2.solid && !d2.flipped, "a dark wallpaper: glass in the theme's own tone");
                probe.verdict(d2 && d2.ground[1] < 0.15, "ground: the whole wallpaper is dark: " + (d2 ? d2.ground : "none"));
                probe.verdict(fresh.length === 1 && inode2 !== inode && others2.length === 0, "renamed into place: inode " + inode + " -> " + inode2 + ", no temporary beside it");
            }, () => probe.switched("to solid", () => probe.show(true), (inode3, text3, others3, fresh) => {
                const d3 = probe.shape("solid", text3);
                const bg = Appearance.colors.colBarBackground;
                probe.verdict(d3 && d3.solid && !d3.flipped && d3.surface === BarSurface.hex(bg) && d3.alpha === Math.round(bg.a * 1000) / 1000,
                    "a window against the bar: solid, the bar's own colour " + BarSurface.hex(bg) + " at " + bg.a.toFixed(3));
                probe.verdict(fresh.length === 1, "renamed into place again: inode " + inode3);
            }, () => probe.switched("Reduce Motion", () => Config.options.appearance.reduceMotion = true, (i4, text4) => {
                const d4 = probe.parse(text4);
                probe.verdict(d4 && d4.fade_ms === 100, "Reduce Motion: fade_ms " + (d4 ? d4.fade_ms : "none"));
            }, () => probe.switched("Reduce Motion off", () => Config.options.appearance.reduceMotion = false, (i5, text5) => {
                const d5 = probe.parse(text5);
                probe.verdict(d5 && d5.fade_ms === 200, "Reduce Motion off: fade_ms " + (d5 ? d5.fade_ms : "none"));
            }, () => probe.switched("no background", () => Config.options.bar.showBackground = false, (i6) => {
                probe.verdict(i6 === "none", "bar.showBackground off: no file");
            }, () => probe.switched("background back", () => Config.options.bar.showBackground = true, (i7, text7) => {
                probe.verdict(i7 !== "none" && probe.parse(text7) !== null, "bar.showBackground on: the file is back");
            }, () => probe.screens()))))));
        });
    }

    function screens() {
        const all = probe.names.slice();
        Config.options.bar.screenList = [all[0]];
        probe.later(800, () => {
            probe.verdict(JSON.stringify(probe.names) === JSON.stringify([all[0]]) && BarSurface.bars[all[1]] === undefined,
                "a screen taken out of the bar's list leaves the map: " + probe.names.join(", "));
            Config.options.bar.screenList = [];
            probe.later(800, () => {
                probe.verdict(JSON.stringify(probe.names) === JSON.stringify(all), "and put back, it is there again: " + probe.names.join(", "));
                GlobalStates.barOpen = false;
                probe.later(800, () => {
                    probe.verdict(probe.names.length === 0, "the bar closed: the map is empty");
                    probe.peek(inode => {
                        probe.verdict(inode === "none", "no bar: no file");
                        GlobalStates.barOpen = true;
                        probe.later(800, () => probe.peek((inode2, text2) => {
                            probe.verdict(probe.names.length === 2 && inode2 !== "none" && probe.parse(text2) !== null, "the bar open again: two bars and the file");
                            console.log("PROBE DONE " + probe.failures);
                            Qt.quit();
                        }));
                    });
                });
            });
        });
    }

    property int ticks: 0
    Timer {
        interval: 250; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 200) {
                console.log("FAIL probe timed out");
                Qt.quit();
                return;
            }
            if (probe.started || !Config.ready)
                return;
            if (probe.ticks === 2) {
                BarTone.measure(probe.work + "/bright.png");
                BarTone.measure(probe.work + "/dark.png");
                probe.wall("bright");
                probe.show(false);
            }
            if (Quickshell.screens.length < 2 || probe.names.length < 2 || BarTone.tones[probe.work + "/bright.png"] === undefined
                    || BarTone.tones[probe.work + "/dark.png"] === undefined)
                return;
            probe.started = true;
            probe.later(1000, probe.run);
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 80 qs -p "$WORK/shell/surface_probe.qml" > "$WORK/qs.log" 2>&1
sleep 0.5
find "$WORK" -name 'koompi-bar-surface*' > "$WORK/after-exit"
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_WORK="$WORK" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 110 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --output-count 2 --width 1280 --height 400 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|FILE|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE 0" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | grep -vE '^ DEBUG qml: (PASS|FILE)' | tail -30 >&2
    fail "the bar's surface is not shared as it should be"
fi
if errors="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type' <<< "$out")"; then
    echo "$errors" >&2
    fail "the shell logged a binding loop or a script error"
fi
if [[ ! -f "$WORK/after-exit" ]]; then
    fail "the shell did not exit"
elif [[ -s "$WORK/after-exit" ]]; then
    fail "after the shell quit, the file is still there: $(tr '\n' ' ' < "$WORK/after-exit")"
else
    echo "PASS the shell quit: no koompi-bar-surface file left anywhere"
fi
# a floating window against the bar, nested
bash "$REPO_ROOT/tests/bar-float-session.sh" || fail "a floating window moved against the bar does not turn it solid, or away does not turn it glass"
(( failed )) || echo "ok   bar surface: two bars in the registry and out again; the runtime file's shape, pid, changes, atomic writes and removal; the layer rules; a floating window against the bar turns it solid and away turns it glass"
exit $failed
