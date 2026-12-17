#!/usr/bin/env bash
# The bar switches as one (design bar-surfaces-2026-12, M1, M5, M6). The real Bar in a headless
# KWin, on a private bus and runtime dir, over a bright and a dark wallpaper it measures itself.
# Hyprland's state is faked: a window against the bar makes it solid, none makes it glass, and a
# bright wallpaper in dark mode turns the glass the other tone. Every frame of each switch it
# reads the colour of every visible item in the bar's window (the background, the hug corners,
# text, icons, groups, controls) and the scheme's fg, subtext, element and accent, and asserts:
# all start moving on the same frame and land on the same frame, at one shared progress; the
# landing is inside the effects role's budget (200 ms, 100 with Reduce Motion), give or take one
# frame; the drawn surface stays at 0.2 alpha or more throughout. Before the switches, the same
# reading with nothing switched is taken, and anything that moves by itself is left out (and named).
# The floor (BarFloor): over a wallpaper dark under the bar and bright below it, with nothing hanging the bar keeps its
# own tint; a surface hung flush from it (BarHang) raises the tint to what fg and subtext need over that band, 4.5:1, and
# its going lowers it back to the bar's own; each in one move of the surface alone, the hug corners with it, inside the
# effects role (200 ms, 100 with Reduce Motion) and a frame.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

for tool in qs kwin_wayland dbus-run-session magick; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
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
# dark under the bar, bright below it: what test_bar_menu_glass.sh calls split
magick -size 640x400 xc:'#e8e8e8' -fill '#585858' -draw 'rectangle 0,0 639,59' "$WORK/split.png"

cat > "$WORK/shell/fade_probe.qml" <<'QML'
import Quickshell
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property string work: Quickshell.env("PROBE_WORK")
    property int failures: 0
    property var win: null
    property var content: null
    property var background: null
    property int corners: 0
    property var items: []
    property var still: []
    property var frames: []
    property real t0: 0
    property var trigger: null
    property var finish: null
    property int window: 500

    Bar { id: bar }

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
        const screen = Quickshell.screens[0];
        const mon = { name: screen.name, x: 0, y: 0, width: screen.width, height: screen.height, scale: 1, specialWorkspace: { id: -98 } };
        const w = { address: "0xf1", "class": "kitty", initialClass: "kitty", title: "kitty", mapped: true, hidden: false, pid: 1,
                    workspace: { id: -98 }, at: [0, 0], size: [screen.width, screen.height] };
        ShellServices.hyprland = { windows: under ? [w] : [], active_window: null, workspaces_numbered: [], monitors: [mon], layers: ({}) };
    }
    function walk(item, out) {
        if (!item || !item.visible || item.opacity === 0)
            return;
        const c = item.color;
        if (c !== undefined && c !== null && c.r !== undefined && item.width > 0 && item.height > 0)
            out.push(item);
        for (let i = 0; i < item.children.length; i++)
            probe.walk(item.children[i], out);
    }
    function find(item, prefix) {
        if (!item)
            return null;
        if (item.toString().startsWith(prefix))
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const found = probe.find(item.children[i], prefix);
            if (found)
                return found;
        }
        return null;
    }
    function named(item, name) {
        if (!item)
            return null;
        if (item.objectName === name)
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const found = probe.named(item.children[i], name);
            if (found)
                return found;
        }
        return null;
    }
    function name(item) {
        return item.toString().replace(/\(0x[0-9a-f]+.*$/, "").replace(/_QMLTYPE_[0-9]+/, "") + (item.objectName ? "#" + item.objectName : "");
    }
    // what is read each frame, copied out as numbers: the bar's background, the scheme's four,
    // the window's barSurface, and every coloured item
    function read() {
        const s = probe.win.barScheme;
        const v = { "background": probe.vec(probe.background.tint), "barSurface": probe.vec(probe.win.barSurface),
                    "scheme.fg": probe.vec(s.fg), "scheme.subtext": probe.vec(s.subtext), "scheme.element": probe.vec(s.element), "scheme.accent": probe.vec(s.accent) };
        for (let i = 0; i < probe.items.length; i++)
            v[i + " " + probe.name(probe.items[i])] = probe.vec(probe.items[i].color);
        return v;
    }
    function vec(c) { return c === undefined || c === null ? null : [c.r, c.g, c.b, c.a]; }
    function dist(a, b) { return Math.max(...a.map((x, i) => Math.abs(x - b[i]))); }
    function along(v, s, e) {
        const d = e.map((x, i) => x - s[i]);
        const len = d.reduce((acc, x) => acc + x * x, 0);
        return v.map((x, i) => x - s[i]).reduce((acc, x, i) => acc + x * d[i], 0) / len;
    }

    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            const s = probe.win.barScheme;
            probe.frames.push({ t: Date.now(), v: probe.read(), m: [s._progress, s.tone, s.flipped, probe.win.barSurfaceTarget?.a, s.surface?.a] });
            if (probe.trigger) {
                const go = probe.trigger;
                probe.trigger = null;
                probe.t0 = Date.now();
                go();
            } else if (Date.now() - probe.t0 > probe.window) {
                sampler.running = false;
                const done = probe.finish;
                probe.finish = null;
                done();
            }
        }
    }
    // sample from the frame before go() to window ms after it, then hand the frames to then()
    function capture(go, then) {
        probe.frames = [];
        probe.trigger = go;
        probe.finish = then;
        sampler.running = true;
    }

    function analyse(label, budget, expectSolid) {
        const frames = probe.frames;
        const keys = Object.keys(frames[0].v).filter(k => !probe.still.includes(k));
        const at = (f, k) => f.v[k];
        const start = k => at(frames[0], k), end = k => at(frames[frames.length - 1], k);
        probe.verdict(keys.every(k => start(k) !== null), label + ": the scheme has fg, subtext, element and accent: missing "
            + keys.filter(k => start(k) === null).join(", "));
        const live = keys.filter(k => start(k) !== null);
        // half an 8-bit step is the least a screen shows; 0.03 is a move anyone sees
        const moving = live.filter(k => probe.dist(start(k), end(k)) >= 0.002);
        const big = moving.filter(k => probe.dist(start(k), end(k)) >= 0.03);
        // a value starts on the frame it is 2% of its way, and lands on the frame it is 98% and stays
        const prog = (f, k) => probe.along(at(f, k), start(k), end(k));
        const first = k => frames.findIndex(f => prog(f, k) > 0.02);
        const landed = k => frames.findIndex((f, i) => frames.slice(i).every(g => prog(g, k) >= 0.98));
        const rest = k => frames.findIndex((f, i) => frames.slice(i).every(g => probe.dist(at(g, k), end(k)) <= 1e-4));
        const ref = "background";
        probe.verdict(big.includes(ref) && big.includes("scheme.fg"), label + ": the background and the text switched ("
            + moving.length + " of " + live.length + " values moved, " + big.length + " by 0.03 or more)");
        if (!big.includes(ref))
            return;
        const f0 = first(ref), l0 = landed(ref);
        const late = big.filter(k => first(k) !== f0).map(k => k + " starts at frame " + first(k));
        probe.verdict(late.length === 0, label + ": everything starts moving on frame " + f0 + (late.length ? "; " + late.join("; ") : ""));
        if (late.length > 0 || Quickshell.env("PROBE_TRACE") === "1") {
            const shown = [ref, "scheme.fg"].concat(big.filter(k => first(k) !== f0 && !k.startsWith("scheme.")).slice(0, 3));
            const hex = c => c.slice(0, 3).map(x => Math.round(x * 255).toString(16).padStart(2, "0")).join("") + "@" + c[3].toFixed(3);
            for (const k of shown)
                console.log("TRACE " + label + " | " + k + " | " + frames.slice(0, 26).map((f, i) => i + ":" + (f.t - probe.t0) + "ms " + hex(f.v[k])).join("  "));
            console.log("TRACE " + label + " | progress, tone, flipped, target alpha, surface alpha | " + frames.slice(0, 6).map((f, i) => i + ": " + f.m.map(x => typeof x === "number" ? x.toFixed(4) : x).join(" ")).join("  "));
        }
        const off = big.filter(k => landed(k) !== l0).map(k => k + " lands at frame " + landed(k));
        // a small move is read to a few percent of its way, so a frame either side
        const small = moving.filter(k => !big.includes(k) && (first(k) < f0 - 1 || landed(k) > l0 + 1)).map(k => k + " " + first(k) + ".." + landed(k));
        probe.verdict(off.length === 0 && small.length === 0, label + ": everything lands on frame " + l0
            + (off.length ? "; " + off.join("; ") : "") + (small.length ? "; small moves outside it: " + small.join("; ") : ""));
        let worst = 0, worstKey = "";
        for (let i = 0; i < frames.length; i++) {
            const p = probe.along(at(frames[i], ref), start(ref), end(ref));
            for (const k of big) {
                const q = probe.along(at(frames[i], k), start(k), end(k));
                if (Math.abs(q - p) > worst) {
                    worst = Math.abs(q - p);
                    worstKey = k + " at frame " + i + " " + q.toFixed(3) + " against " + p.toFixed(3);
                }
            }
        }
        probe.verdict(worst <= 0.03, label + ": one progress, the widest gap from the background's " + worst.toFixed(3) + (worstKey ? " (" + worstKey + ")" : ""));
        const gaps = frames.slice(1).map((f, i) => f.t - frames[i].t).sort((a, b) => a - b);
        const frame = gaps[Math.floor(gaps.length / 2)];
        const took = frames[rest(ref)].t - probe.t0;
        probe.verdict(took <= budget + frame, label + ": at rest " + took + " ms after the switch, budget " + budget
            + " ms and one frame (" + frame + " ms); " + (rest(ref) - f0) + " frames in motion");
        const alphas = frames.map(f => f.v[ref][3]);
        probe.verdict(Math.min(...alphas) >= 0.2 && probe.corners === 2, label + ": the background's alpha, and so the hug corners' (cut from the same glass, "
            + probe.corners + " corners), " + Math.min(...alphas).toFixed(3) + " at least, stays at 0.2 or more");
        probe.verdict((probe.content.glassChoice === null) === expectSolid, label + ": ends " + (probe.content.glassChoice === null ? "solid"
            : "glass" + (probe.content.glassChoice.flipped ? ", flipped" : "") + " at " + probe.content.glassChoice.tint.toFixed(2)));
    }

    function step(label, budget, go, expectSolid, next) {
        probe.later(900, () => probe.capture(go, () => {
            probe.analyse(label, budget, expectSolid);
            next();
        }));
    }

    // the floor: the surface alone moves, the corners with it, from where it was to `want`, inside the budget and a frame
    function floorStep(label, budget, go, want, next) {
        probe.later(900, () => probe.capture(go, () => {
            const frames = probe.frames, ref = "background";
            const a = f => f.v[ref][3], last = frames[frames.length - 1];
            const text = ["scheme.fg", "scheme.subtext"].filter(k => probe.dist(frames[0].v[k], last.v[k]) > 1e-4);
            const moved = frames.findIndex(f => Math.abs(a(f) - a(frames[0])) > 1e-4);
            const rest = frames.findIndex((f, i) => frames.slice(i).every(g => Math.abs(a(g) - a(last)) <= 1e-4));
            const gaps = frames.slice(1).map((f, i) => f.t - frames[i].t).sort((x, y) => x - y);
            const frame = gaps[Math.floor(gaps.length / 2)];
            const took = rest < 0 ? -1 : frames[rest].t - probe.t0;
            probe.verdict(Math.abs(a(last) - want) <= 1e-3 && moved > 0 && text.length === 0, label + ": the surface goes from "
                + a(frames[0]).toFixed(2) + " to " + a(last).toFixed(2) + " alpha (" + want.toFixed(2) + " wanted), the text unmoved"
                + (text.length ? ", but " + text.join(", ") + " moved" : ""));
            probe.verdict(took >= 0 && took <= budget + frame && rest - moved >= (budget >= 200 ? 2 : 1), label + ": at rest " + took
                + " ms after the hang changed, budget " + budget + " ms and one frame (" + frame + " ms); " + (rest - moved) + " frames in motion");
            const apart = frames.findIndex(f => probe.dist(f.v[ref], f.v["barSurface"]) > 1e-4);
            probe.verdict(probe.corners === 2 && apart < 0, label + ": the background and the hug corners are the bar's surface on every frame"
                + (apart < 0 ? "" : ", not at frame " + apart));
            next();
        }));
    }
    // fg and subtext over the band from the bar's edge to `bottom`, through the bar's surface as drawn
    function floorText(label, bottom) {
        const s = probe.win.barScheme, h = probe.win.screen.height, surface = probe.win.barSurface;
        const tiles = BarTone.under(probe.content.wallpaper, 40 / h, bottom / h);
        const w = s.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
        const under = Qt.rgba(surface.a * surface.r + (1 - surface.a) * w, surface.a * surface.g + (1 - surface.a) * w, surface.a * surface.b + (1 - surface.a) * w, 1);
        for (const token of ["fg", "subtext"])
            probe.verdict(s.contrast(s[token], under) >= 4.5, label + ": " + token + " " + s.contrast(s[token], under).toFixed(2) + ":1 on the band's worst under it");
    }
    // the least tint, own..1 in twentieths, at which the scheme's fg and subtext keep 4.5:1 over the band's worst: worked
    // out here, apart from the bar's own sum
    function needed(s, tiles, own) {
        const wall = s.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
        for (let step = Math.round(own * 20); step <= 20; step++) {
            const a = step / 20, g = s.glass;
            const under = Qt.rgba(a * g.r + (1 - a) * wall, a * g.g + (1 - a) * wall, a * g.b + (1 - a) * wall, 1);
            if (s.contrast(s.target.fg, under) >= 4.5 && s.contrast(s.target.subtext, under) >= 4.5)
                return a;
        }
        return 1;
    }
    function floors(then) {
        Config.options.background.wallpaperPath = probe.work + "/split.png";
        probe.later(900, () => {
            const glass = probe.content.glassChoice, own = glass?.tint ?? -1, floor = probe.content.floor;
            probe.verdict(!!glass && !glass.flipped && !!floor && floor.hangers.length === 0 && floor.tint === own
                && Math.abs(probe.win.barSurfaceTarget.a - own) <= 1e-3, "split, nothing hanging: the bar as it was, its own glass at " + own.toFixed(2)
                + " (floor " + (floor ? floor.tint.toFixed(2) : "none") + ", surface " + probe.win.barSurfaceTarget.a.toFixed(2) + ")");
            const hang = Qt.createQmlObject("import qs.modules.koompi.bar; BarHang { top: 40; bottom: 200 }", probe);
            hang.bar = probe.win;
            const need = probe.needed(probe.win.barScheme, BarTone.under(probe.content.wallpaper, 0.1, 0.5), own);
            console.log("INFO split: the bar's own tint " + own.toFixed(2) + ", what the band under a surface hung to 200 px asks " + need.toFixed(2));
            const rise = (label, budget, next) => probe.floorStep(label + "a surface hangs, the floor rises", budget, () => hang.out = true, need, () => {
                probe.floorText(label + "risen", 200);
                next();
            });
            const fall = (label, budget, next) => probe.floorStep(label + "it goes, the bar's own tint again", budget, () => hang.out = false, own, next);
            rise("", 200, () => fall("", 200, () => {
                Config.options.appearance.reduceMotion = true;
                rise("Reduce Motion: ", 100, () => fall("Reduce Motion: ", 100, () => {
                    Config.options.appearance.reduceMotion = false;
                    hang.destroy();
                    then();
                }));
            }));
        });
    }

    function run() {
        probe.content = probe.find(probe.win.contentItem, "BarContent_QMLTYPE");
        // the bar's surface is the glass its window draws (BarGlass), the hug corners cut from it (barCut)
        probe.background = probe.find(probe.win.contentItem, "BarGlass_QMLTYPE");
        const cut = probe.named(probe.win.contentItem, "barCut");
        probe.corners = cut ? Array.from(cut.children).filter(c => c.toString().startsWith("RoundCorner")).length : 0;
        const found = [];
        probe.walk(probe.win.contentItem, found);
        probe.items = found;
        probe.verdict(probe.background !== null && found.length > 10, "the bar's window: " + found.length + " visible coloured items");
        if (!probe.background) {
            console.log("PROBE DONE " + probe.failures);
            Qt.quit();
            return;
        }
        probe.verdict(probe.content && probe.content.glassChoice?.flipped === true, "a bright wallpaper in dark mode: flipped glass at "
            + (probe.content?.glassChoice?.tint ?? -1));
        probe.capture(() => {}, () => {
            const keys = Object.keys(probe.frames[0].v);
            probe.still = keys.filter(k => probe.frames.some(f => {
                const a = f.v[k], b = probe.frames[0].v[k];
                return a && b && probe.dist(a, b) > 1e-4;
            }));
            console.log("INFO moving with nothing switched, left out: " + (probe.still.join(", ") || "none"));
            // a tone flip is driven by the wallpaper option, and Config writes the whole file 50 ms after a
            // change, on this thread: a 20-60 ms frame inside the fade that is the write's, not the fade's.
            // Moved past the capture window (500 ms) and short of the next step (900 ms after it ends).
            Config.readWriteDelay = 1000;
            const wall = name => Config.options.background.wallpaperPath = probe.work + "/" + name + ".png";
            probe.step("flipped glass to solid", 200, () => probe.show(true), true, () =>
            probe.step("solid to flipped glass", 200, () => probe.show(false), false, () =>
            probe.step("tone flip, flipped glass to own glass", 200, () => wall("dark"), false, () =>
            probe.step("tone flip, own glass to flipped glass", 200, () => wall("bright"), false, () => {
                Config.readWriteDelay = 50; // the pending write lands now, 850 ms before the next capture
                Config.options.appearance.reduceMotion = true;
                probe.step("Reduce Motion: flipped glass to solid", 100, () => probe.show(true), true, () =>
                probe.step("Reduce Motion: solid to flipped glass", 100, () => probe.show(false), false, () => {
                    Config.options.appearance.reduceMotion = false;
                    probe.floors(() => {
                        console.log("PROBE DONE " + probe.failures);
                        Qt.quit();
                    });
                }));
            }))));
        });
    }

    property int ticks: 0
    Timer {
        interval: 250; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 400) {
                console.log("FAIL probe timed out");
                Qt.quit();
                return;
            }
            if (probe.win || !Config.ready)
                return;
            if (probe.ticks === 2) {
                BarTone.measure(probe.work + "/bright.png");
                BarTone.measure(probe.work + "/dark.png");
                BarTone.measure(probe.work + "/split.png");
                Config.options.background.wallpaperPath = probe.work + "/bright.png";
                probe.show(false);
            }
            const win = bar.focusedBarWindow();
            if (!win || BarTone.tones[probe.work + "/bright.png"] === undefined || BarTone.tones[probe.work + "/dark.png"] === undefined
                || BarTone.tones[probe.work + "/split.png"] === undefined)
                return;
            probe.win = win;
            probe.later(1200, probe.run);
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 110 qs -p "$WORK/shell/fade_probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_WORK="$WORK" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 140 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1600 --height 400 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|INFO|TRACE|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE 0" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | grep -vE '^ DEBUG qml: (PASS|INFO)' | tail -30 >&2
    fail "the bar does not switch as one"
fi
if errors="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type' <<< "$out")"; then
    echo "$errors" >&2
    fail "the bar logged a binding loop or a script error"
fi
(( failed )) || echo "ok   tone fade: glass to solid, back, and a tone flip move every colour of the bar on one progress, inside 200 ms (100 with Reduce Motion), the surface at 0.2 alpha or more; a surface hung from the bar raises its tint to what that surface's text needs and its going lowers it, each inside the same budget, and with nothing hanging the bar keeps its own"
exit $failed
