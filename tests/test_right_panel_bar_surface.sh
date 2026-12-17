#!/usr/bin/env bash
# The right panel on the bar's surface (design bar-surfaces-2026-12, section 5).
# Static: no theme colour in modules/koompi/sidebarRight or modules/koompi/controlCenter, every StyledText and
# MaterialSymbol there sets its own colour, no Behavior eases a colour there, and Hyprland lets the panel's glass blur
# from 0.2 alpha; the two scans are run on a fixture first, so a scan that finds nothing has been seen to find something.
# Runtime: the real panel in a headless KWin, on a private bus and runtime dir, under a stand-in bar registered in
# BarSurface whose glass is flipped over a bright wallpaper. Hanging from it, the panel's fill is the bar's own surface
# (its glass at its tint) with no edge of its own, and its text is the bar's. Every frame of the bar going glass to solid and back, the fill, the text and every
# coloured item in the panel move on the bar's one progress, land inside 200 ms (100 with Reduce Motion) and keep 0.2
# alpha. A tile's plate and icon go on and off together on elementMoveFast (100 ms or less with Reduce Motion). With
# no bar, the panel floats and takes the theme's colours under the same names.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
PANEL="$SHELL_ROOT/modules/koompi/sidebarRight"
CC="$SHELL_ROOT/modules/koompi/controlCenter"
RULES="$REPO_ROOT/dots/.config/hypr/hyprland/rules.lua"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# each StyledText or MaterialSymbol block with no `color:` of its own (one in a child block does not count)
uncoloured() {
    awk '
        FNR == 1 { depth = 0; sp = 0 }
        {
            code = $0
            gsub(/"([^"\\]|\\.)*"/, "\"\"", code)
            gsub(/\047([^\047\\]|\\.)*\047/, "\047\047", code)
            gsub(/`[^`]*`/, "``", code)
            sub(/\/\/.*$/, "", code)
            if (sp > 0 && depth == want[sp] && code ~ /^[ \t]*color[ \t]*:/)
                coloured[sp] = 1
            n = length(code)
            for (i = 1; i <= n; i++) {
                c = substr(code, i, 1)
                if (c == "{") {
                    depth++
                    if (substr(code, 1, i - 1) ~ /(^|[^A-Za-z0-9_.])(StyledText|MaterialSymbol)[ \t]*$/) {
                        sp++
                        want[sp] = depth
                        at[sp] = FILENAME ":" FNR
                        coloured[sp] = substr(code, i + 1) ~ /^[ \t]*color[ \t]*:|;[ \t]*color[ \t]*:/
                    }
                } else if (c == "}") {
                    if (sp > 0 && depth == want[sp]) {
                        if (!coloured[sp])
                            print at[sp]
                        sp--
                    }
                    depth--
                }
            }
        }' "$@"
}

tokens() { grep -rnoE 'Appearance\??\.(colors|m3colors)\??\.[A-Za-z0-9_]+' "$@"; }

FIX="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
cat > "$FIX/Bad.qml" <<'QML'
Item {
    id: root
    StyledText {
        text: "a colour only in a child"
        Rectangle { color: "red" }
    }
    MaterialSymbol { text: "none" }
    StyledText { text: "inline"; color: root.ink }
    StyledText {
        color: Appearance.colors.colOnLayer0
    }
    delegate: MaterialSymbol {
        // color: a comment is not a colour
        text: "{ not a block }"
    }
}
QML
cat > "$FIX/Good.qml" <<'QML'
Item {
    id: root
    StyledText {
        text: "fg"
        color: root.scheme.fg
    }
    contentItem: MaterialSymbol { text: "x"; color: root.scheme.subtext }
}
QML
got="$(uncoloured "$FIX/Bad.qml" "$FIX/Good.qml" | sed "s#^$FIX/##" | tr '\n' ' ')"
[[ "$got" == "Bad.qml:3 Bad.qml:7 Bad.qml:12 " ]] || fail "the colour scan on its fixture: want Bad.qml:3 Bad.qml:7 Bad.qml:12, got '$got'"
got="$(tokens "$FIX" | sed "s#^$FIX/##" | tr '\n' ' ')"
[[ "$got" == "Bad.qml:10:Appearance.colors.colOnLayer0 " ]] || fail "the token scan on its fixture: want one colOnLayer0 in Bad.qml, got '$got'"
rm -rf "$FIX"

left="$(tokens "$PANEL" "$CC" | sed "s#^$SHELL_ROOT/##")"
[[ -z "$left" ]] || fail "theme colours left in the right panel: $(tr '\n' ' ' <<< "$left")"
bare="$(uncoloured $(find "$PANEL" "$CC" -name '*.qml' | sort) | sed "s#^$SHELL_ROOT/##")"
[[ -z "$bare" ]] || fail "text or symbols in the right panel with no colour of their own: $(tr '\n' ' ' <<< "$bare")"
eased="$(grep -rn 'Behavior on color' "$PANEL" "$CC" | sed "s#^$SHELL_ROOT/##")"
[[ -z "$eased" ]] || fail "a Behavior eases a colour in the right panel, off the scheme's one progress: $(tr '\n' ' ' <<< "$eased")"
catchall="$(grep -n 'namespace = "quickshell:\.\*" }, ignore_alpha' "$RULES" | cut -d: -f1)"
own="$(grep -n 'namespace = "quickshell:sidebarRight" }, blur = false})' "$RULES" | cut -d: -f1)"
[[ -n "$catchall" && -n "$own" ]] && (( own > catchall )) \
    || fail "rules.lua: the panel's blur off (its glass is drawn, BarGlass) after the quickshell:.* catch-all (catch-all line '${catchall}', the panel's '${own}')"
(( failed )) || echo "ok   static: no theme colour in the right panel, every text and symbol in it has a colour, no Behavior on a colour (the scans find what they should on a fixture first), its glass drawn by the shell, not blurred by Hyprland"

for tool in qs kwin_wayland dbus-run-session magick; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit $failed; }
done

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config/koompi" "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}}\n' > "$WORK/xdg/config/koompi/config.json"
# a daemon that stays up and says nothing
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"
magick -size 640x400 xc:'#ececec' "$WORK/bright.png"
cat > "$WORK/shell/probe.qml" <<'QML'
import Quickshell
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar
import qs.modules.koompi.sidebarRight

ShellRoot {
    id: probe
    property string work: Quickshell.env("PROBE_WORK")
    property int failures: 0
    property var win: null
    property var items: []
    property var still: []
    property var frames: []
    property real t0: 0
    property var trigger: null
    property var finish: null
    property var reader: null
    property int window: 500

    SidebarRight {
        id: sr
    }

    // a bar as BarSurface describes one: its glass flipped over a bright wallpaper, solid with its own colours
    QtObject {
        id: standIn
        property bool glass: true
        readonly property BarScheme barScheme: BarScheme {
            animated: true
            flipped: standIn.glass
            surfaceTarget: standIn.barSurfaceTarget
        }
        readonly property var barGlass: standIn.glass ? ({ "flipped": true, "tint": 0.6 }) : null
        readonly property color barSurface: standIn.barScheme.surface
        readonly property color barSurfaceTarget: standIn.glass ? ColorUtils.applyAlpha(standIn.barScheme.glass, 0.6) : Appearance.colors.colBarBackground
        readonly property string barWallpaper: probe.work + "/bright.png"
    }

    function verdict(ok, text) {
        console.log((ok ? "PASS " : "FAIL ") + text);
        if (!ok)
            probe.failures++;
    }
    function done() {
        BarSurface.unregister(Quickshell.screens[0].name, standIn);
        console.log("PROBE DONE " + probe.failures);
        Qt.quit();
    }
    function later(ms, fn) {
        const t = Qt.createQmlObject("import QtQuick; Timer { repeat: false }", probe);
        t.interval = ms;
        t.triggered.connect(() => { t.destroy(); fn(); });
        t.start();
    }
    function find(item, test) {
        if (!item)
            return null;
        if (test(item))
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const found = probe.find(item.children[i], test);
            if (found)
                return found;
        }
        return null;
    }
    function named(name, from) { return probe.find(from ?? probe.win.contentItem, i => i.objectName === name); }
    function walk(item, out) {
        if (!item || !item.visible || item.opacity === 0)
            return;
        const c = item.color;
        if (c !== undefined && c !== null && c.r !== undefined && item.width > 0 && item.height > 0)
            out.push(item);
        for (let i = 0; i < item.children.length; i++)
            probe.walk(item.children[i], out);
    }
    function name(item) {
        return item.toString().replace(/\(0x[0-9a-f]+.*$/, "").replace(/_QMLTYPE_[0-9]+/, "") + (item.objectName ? "#" + item.objectName : "");
    }
    function vec(c) { return c === undefined || c === null ? null : [c.r, c.g, c.b, c.a]; }
    function dist(a, b) { return Math.max(...a.map((x, i) => Math.abs(x - b[i]))); }
    function along(v, s, e) {
        const d = e.map((x, i) => x - s[i]);
        const len = d.reduce((acc, x) => acc + x * x, 0);
        return len === 0 ? 1 : v.map((x, i) => x - s[i]).reduce((acc, x, i) => acc + x * d[i], 0) / len;
    }
    function frameMs() {
        const gaps = probe.frames.slice(1).map((f, i) => f.t - probe.frames[i].t).sort((a, b) => a - b);
        return gaps[Math.floor(gaps.length / 2)];
    }

    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            probe.frames.push({ "t": Date.now(), "v": probe.reader() });
            if (probe.trigger) {
                const go = probe.trigger;
                probe.trigger = null;
                probe.t0 = Date.now();
                go();
            } else if (Date.now() - probe.t0 > probe.window) {
                sampler.running = false;
                const then = probe.finish;
                probe.finish = null;
                then();
            }
        }
    }
    // read() every frame from the one before go() to `window` ms after it, then then()
    function capture(read, go, then) {
        probe.frames = [];
        probe.reader = read;
        probe.trigger = go;
        probe.finish = then;
        sampler.running = true;
    }

    // the bar's surface and text, the panel's fill and text, and every coloured item in the panel's window
    function colours() {
        const v = { "bar surface": probe.vec(standIn.barSurface), "bar fg": probe.vec(standIn.barScheme.fg),
                    "panel fill": probe.vec(probe.win.fill), "panel fg": probe.vec(probe.win.scheme.fg),
                    "panel subtext": probe.vec(probe.win.scheme.subtext) };
        for (let i = 0; i < probe.items.length; i++)
            v[i + " " + probe.name(probe.items[i])] = probe.vec(probe.items[i].color);
        return v;
    }
    function analyseColours(label, budget) {
        const frames = probe.frames;
        const at = (f, k) => f.v[k];
        const start = k => at(frames[0], k), end = k => at(frames[frames.length - 1], k);
        // a colour clear at both ends draws nothing, whatever its other channels do (an unlit button's plate)
        const clear = Object.keys(frames[0].v).filter(k => start(k)[3] < 0.002 && end(k)[3] < 0.002);
        const keys = Object.keys(frames[0].v).filter(k => !probe.still.includes(k) && !clear.includes(k));
        console.log("INFO " + label + ": clear at both ends, left out: " + (clear.join(", ") || "none"));
        // half an 8-bit step is the least a screen shows; 0.03 is a move anyone sees
        const moving = keys.filter(k => probe.dist(start(k), end(k)) >= 0.002);
        const big = moving.filter(k => probe.dist(start(k), end(k)) >= 0.03);
        const prog = (f, k) => probe.along(at(f, k), start(k), end(k));
        const first = k => frames.findIndex(f => prog(f, k) > 0.02);
        const landed = k => frames.findIndex((f, i) => frames.slice(i).every(g => prog(g, k) >= 0.98));
        const rest = k => frames.findIndex((f, i) => frames.slice(i).every(g => probe.dist(at(g, k), end(k)) <= 1e-4));
        const ref = "bar surface";
        const follow = ["bar fg", "panel fill", "panel fg", "panel subtext"];
        probe.verdict(big.includes(ref) && follow.every(k => big.includes(k)), label + ": the bar and the panel's fill and text moved ("
            + moving.length + " of " + keys.length + " values, " + big.length + " by 0.03 or more; missing "
            + (follow.filter(k => !big.includes(k)).join(", ") || "none") + ")");
        if (!big.includes(ref))
            return;
        const f0 = first(ref), l0 = landed(ref);
        const late = big.filter(k => first(k) !== f0).map(k => k + " starts at frame " + first(k));
        probe.verdict(late.length === 0, label + ": everything starts moving on frame " + f0 + (late.length ? "; " + late.join("; ") : ""));
        // a Text keeps its colour in 8 bits: one frame late by under one 8-bit step is not a late landing
        const near = k => landed(k) === l0 + 1 && probe.dist(at(frames[l0], k), end(k)) <= 1 / 255;
        const off = big.filter(k => landed(k) !== l0 && !near(k)).map(k => k + " lands at frame " + landed(k));
        const small = moving.filter(k => !big.includes(k) && (first(k) < f0 - 1 || landed(k) > l0 + 1)).map(k => k + " " + first(k) + ".." + landed(k));
        probe.verdict(off.length === 0 && small.length === 0, label + ": everything lands on frame " + l0
            + (off.length ? "; " + off.join("; ") : "") + (small.length ? "; small moves outside it: " + small.join("; ") : ""));
        let worst = 0, worstKey = "";
        for (let i = 0; i < frames.length; i++) {
            const p = prog(frames[i], ref);
            for (const k of big) {
                const q = prog(frames[i], k);
                if (Math.abs(q - p) > worst) {
                    worst = Math.abs(q - p);
                    worstKey = k + " at frame " + i + " " + q.toFixed(3) + " against " + p.toFixed(3);
                }
            }
        }
        probe.verdict(worst <= 0.03, label + ": one progress with the bar's, the widest gap " + worst.toFixed(3) + (worstKey ? " (" + worstKey + ")" : ""));
        const frame = probe.frameMs();
        // timed from the bar's last still frame
        const still = Math.max(1, f0 - 1);
        const took = frames[Math.max(...big.map(k => rest(k)))].t - frames[still].t;
        probe.verdict(took <= budget + frame, label + ": at rest " + took + " ms after the bar's last still frame, budget " + budget + " ms and one frame (" + frame + " ms)");
        if (took > budget + frame || Quickshell.env("PROBE_TRACE") === "1")
            console.log("TRACE " + label + " | " + frames.map((f, i) => i + ":" + (f.t - probe.t0) + "ms " + prog(f, ref).toFixed(3)).join("  "));
        const floor = Math.min(...frames.map(f => Math.min(f.v["panel fill"][3], f.v[ref][3])));
        probe.verdict(floor >= 0.2, label + ": the panel's fill and the bar's surface keep " + floor.toFixed(3) + " alpha, 0.2 or more");
        const e = frames[frames.length - 1].v;
        probe.verdict(probe.dist(e["panel fg"], e["bar fg"]) <= 1e-4, label + ": the panel's text ends the bar's");
    }

    // a tile's plate and its icon, through Do Not Disturb going on or off
    function tileRead() {
        const t = probe.named("cc-dnd");
        return { "plate": probe.vec(probe.named("plate", t).color), "icon": probe.vec(probe.named("icon", t).color) };
    }
    function analyseTile(label, budget) {
        const frames = probe.frames;
        const keys = ["plate", "icon"];
        const s = k => frames[0].v[k], e = k => frames[frames.length - 1].v[k];
        probe.verdict(keys.every(k => probe.dist(s(k), e(k)) >= 0.03), label + ": the plate and the icon both change ("
            + keys.map(k => k + " " + probe.dist(s(k), e(k)).toFixed(3)).join(", ") + ")");
        const prog = (f, k) => probe.along(f.v[k], s(k), e(k));
        const first = k => frames.findIndex(f => prog(f, k) > 0.02);
        const rest = k => frames.findIndex((f, i) => frames.slice(i).every(g => probe.dist(g.v[k], e(k)) <= 1e-4));
        probe.verdict(first("plate") === first("icon"), label + ": they start on one frame (plate " + first("plate") + ", icon " + first("icon") + ")");
        const frame = probe.frameMs();
        const from = Math.max(1, Math.min(first("plate"), first("icon")) - 1);
        const took = frames[Math.max(rest("plate"), rest("icon"))].t - frames[from].t;
        probe.verdict(took <= budget + frame, label + ": at rest " + took + " ms after the last still frame, budget " + budget + " ms and one frame (" + frame + " ms)");
    }

    // on, a tile is calm: its plate is not the accent, its icon sits in a square of the panel's fill, its state in fg
    function litCheck(label) {
        const s = probe.win.scheme, tiles = [];
        const each = i => {
            if (!i || !i.visible)
                return;
            if (/^cc-/.test(i.objectName ?? "") && i.tile === true)
                tiles.push(i);
            for (let k = 0; k < i.children.length; k++)
                each(i.children[k]);
        };
        each(probe.win.contentItem);
        const accent = tiles.filter(t => probe.dist(probe.vec(probe.named("plate", t).color), probe.vec(s.accent)) < 0.1).map(t => t.objectName);
        const dnd = probe.named("cc-dnd"), icon = probe.named("icon", dnd), detail = probe.named("detail", dnd);
        const square = probe.dist(probe.vec(icon.parent.color), probe.vec(probe.win.fill)) <= 1e-4;
        const word = probe.dist(probe.vec(detail.color), probe.vec(s.fg)) <= 1e-4 && detail.text === Translation.tr("On");
        // a short screen folds rows behind More, so how many tiles show is no clause; the lit one being shown is
        const shown = tiles.includes(dnd);
        probe.verdict(shown && accent.length === 0 && square && word, label + ": no tile plate is the accent (" + tiles.length
            + " tiles shown, Do Not Disturb among them: " + shown + "; in the accent: " + (accent.join(", ") || "none")
            + "); the lit icon sits in the panel's fill (" + square + "); its second line says On in the text colour (" + word + ")");
    }

    function run() {
        const s = probe.win.scheme;
        probe.verdict(s === standIn.barScheme, "the panel reads the bar's scheme (" + s + ")");
        const fill = probe.win.fill, glass = standIn.barScheme.glass;
        probe.verdict(probe.dist(probe.vec(Qt.rgba(fill.r, fill.g, fill.b, 1)), probe.vec(glass)) <= 1e-4 && fill.a >= 0.6 - 1e-6,
            "the panel's fill is the bar's glass, at " + fill.a.toFixed(2) + " tint, the bar's 0.60 or more");
        // hanging from the bar the surface is the bar's own, every frame, and the card draws no edge on it
        const card = probe.named("panel-card");
        probe.verdict(probe.win.attached && probe.dist(probe.vec(fill), probe.vec(standIn.barSurface)) <= 1e-6 && card && card.border === undefined,
            "hanging from the bar, the fill is the bar's own surface and the card has no edge of its own (attached " + probe.win.attached + ")");
        const title = probe.named("title", probe.named("cc-dnd"));
        probe.verdict(title && probe.dist(probe.vec(title.color), probe.vec(standIn.barScheme.fg)) <= 1e-4, "a tile's name is in the bar's text colour");
        const found = [];
        probe.walk(probe.win.contentItem, found);
        probe.items = found;
        probe.verdict(found.length > 10, "the open panel: " + found.length + " visible coloured items");
        probe.window = 500;
        probe.capture(probe.colours, () => {}, () => {
            const keys = Object.keys(probe.frames[0].v);
            probe.still = keys.filter(k => probe.frames.some(f => {
                const a = f.v[k], b = probe.frames[0].v[k];
                return a && b && probe.dist(a, b) > 1e-4;
            }));
            console.log("INFO moving with nothing switched, left out: " + (probe.still.join(", ") || "none"));
            const step = (label, budget, go, next) => probe.later(900, () => probe.capture(probe.colours, go, () => {
                probe.analyseColours(label, budget);
                next();
            }));
            const tile = (label, budget, on, next) => probe.later(900, () => probe.capture(probe.tileRead, () => Notifications.silent = on, () => {
                probe.analyseTile(label, budget);
                if (on)
                    probe.litCheck(label);
                next();
            }));
            const fast = Appearance.animation.elementMoveFast.duration;
            step("glass to solid", 200, () => standIn.glass = false, () =>
            step("solid to glass", 200, () => standIn.glass = true, () =>
            tile("a tile going on", fast, true, () =>
            tile("a tile going off", fast, false, () => {
                Config.options.appearance.reduceMotion = true;
                step("Reduce Motion: glass to solid", 100, () => standIn.glass = false, () =>
                step("Reduce Motion: solid to glass", 100, () => standIn.glass = true, () =>
                tile("Reduce Motion: a tile going on", 100, true, () =>
                tile("Reduce Motion: a tile going off", 100, false, () => {
                    Config.options.appearance.reduceMotion = false;
                    probe.later(300, probe.noBar);
                }))));
            }))));
        });
    }

    // with no bar the panel takes the theme's colours under the bar's names, and the bar's solid surface
    function noBar() {
        BarSurface.unregister(Quickshell.screens[0].name, standIn);
        probe.later(900, () => {
            const s = probe.win.scheme;
            const pairs = [["fg", s.fg, Appearance.colors.colOnLayer0], ["subtext", s.subtext, Appearance.colors.colBarSubtext],
                           ["element", s.element, Appearance.colors.colBarElementBackground], ["accent", s.accent, Appearance.colors.colPrimary],
                           ["fill", probe.win.fill, Appearance.colors.colBarBackground]];
            const off = pairs.filter(p => probe.dist(probe.vec(p[1]), probe.vec(p[2])) > 1e-4).map(p => p[0]);
            probe.verdict(s !== standIn.barScheme && !s.flipped && off.length === 0 && !probe.win.attached,
                "no bar: floating, in the theme's colours under the same names (off: " + (off.join(", ") || "none") + "; attached " + probe.win.attached + ")");
            probe.done();
        });
    }

    property int ticks: 0
    property bool registered: false
    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 400) {
                console.log("FAIL probe timed out");
                Qt.quit();
                return;
            }
            if (probe.win || !Config.ready)
                return;
            if (!probe.registered) {
                if (probe.ticks < 4)
                    return;
                BarTone.measure(probe.work + "/bright.png");
                BarSurface.register(Quickshell.screens[0].name, standIn);
                GlobalStates.sidebarRightOpen = true;
                probe.registered = true;
                return;
            }
            if (BarTone.tones[probe.work + "/bright.png"] === undefined || !sr.panel || !sr.content)
                return;
            probe.win = sr.panel;
            probe.later(1200, probe.run);
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 110 qs -p "$WORK/shell/probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_WORK="$WORK" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 140 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|INFO|TRACE|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE 0" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | grep -vE '^ DEBUG qml: (PASS|INFO)' | tail -30 >&2
    fail "the right panel is not on the bar's surface"
fi
if errors="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type' <<< "$out" | grep -E 'sidebarRight/|controlCenter/|bar/Bar|BarSurface|probe\.qml|widgets/')"; then
    echo "$errors" >&2
    fail "the right panel logged a binding loop or a script error"
fi
(( failed )) || echo "ok   right panel on the bar: the bar's own surface and text, no edge of its own; the bar's one fade inside 200 ms (100 with Reduce Motion) at 0.2 alpha or more; a tile's plate and icon on one elementMoveFast (100 ms with Reduce Motion); the theme's colours with no bar"
exit $failed
