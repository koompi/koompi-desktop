#!/usr/bin/env bash
# The island on the bar's surface (design bar-surfaces-2026-12, section 4; M2, M4, M5, M6).
# Static: no theme colour in modules/koompi/island but the detached card's colLayer0 and colLayer0Border, and every
# StyledText and MaterialSymbol there sets its own colour; the scan is run on a fixture first, so a scan that finds
# nothing has been seen to find something.
# Runtime: the real Island in a headless KWin, on a private bus and runtime dir, under a stand-in bar registered in
# BarSurface whose glass is flipped. At rest the island is its tab: the tab's size, its input region, the half-star
# in the bar's text colour, a tooltip that is the repo bind's chord in words ("Super+M", no private-use glyph) and
# none with no bind, hover that does not open it, and a click that does, then closes it. Every frame of the open,
# the close and a peek, the shape grows from the tab and back to it. Every frame of the bar going glass to solid and back, the island's fill, its text and every coloured item in it move on the
# bar's one progress, land inside 200 ms (100 with Reduce Motion) and keep 0.2 alpha. Every frame of a detach and a
# reattach the morph runs on the reveal's role (none with Reduce Motion), the colours ride it and the fill keeps 0.2
# alpha. Ask's route label fades its old words out and its new ones in, in 200 ms (100 with Reduce Motion). A bottom
# bar shows the star's upper half; detached, or with island.tab off, there is no tab.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
ISLAND="$SHELL_ROOT/modules/koompi/island"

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

left="$(tokens "$ISLAND" | grep -vE '^[^:]*/IslandShape\.qml:[0-9]+:Appearance\.colors\.colLayer0(Border)?$')"
[[ -z "$left" ]] || fail "theme colours left in the island: $(tr '\n' ' ' <<< "$left")"
kept="$(tokens "$ISLAND" | sed 's/.*://' | sort -u | tr '\n' ' ')"
[[ "$kept" == "Appearance.colors.colLayer0 Appearance.colors.colLayer0Border " ]] || fail "the detached card keeps colLayer0 and colLayer0Border: '$kept'"
bare="$(uncoloured $(find "$ISLAND" -name '*.qml' | sort) | sed "s#^$SHELL_ROOT/##")"
[[ -z "$bare" ]] || fail "text or symbols in the island with no colour of their own: $(tr '\n' ' ' <<< "$bare")"
# Ask's two route labels say what the fade shows, at its opacity; the runtime half times the fade itself
for want in 'opacity: root.route.opacity' 'text: root.route.shown?.[0]' 'text: root.route.shown?.[1]' \
            'text: root.footerRoute.shown' 'opacity: root.footerRoute.opacity'; do
    grep -qF -- "$want" "$ISLAND/pages/ask/AskView.qml" || fail "Ask's route label does not fade: no '$want' in AskView.qml"
done
(( failed )) || echo "ok   static: the island's only theme colours are the card's two, every text and symbol in it has a colour (the scans find what they should on a fixture first), Ask's route labels fade"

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
import QtTest
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar
import qs.modules.koompi.island

ShellRoot {
    id: probe
    property string work: Quickshell.env("PROBE_WORK")
    property int failures: 0
    property var win: null
    property var shape: null
    property var tab: null
    property var items: []
    property var still: []
    property var frames: []
    property real t0: 0
    property var trigger: null
    property var finish: null
    property var reader: null
    property int window: 500

    Island {
        id: island
    }
    TestEvent {
        id: events
    }
    // the probe is Hyprland's bind list: with no compositor, `hyprctl binds` prints its error, which the service parses
    // into a bind of its own whenever that process ends; the fixture goes back over it
    property string fixture: ""
    property int fixtureMask: 64
    property string repoBind: Quickshell.env("PROBE_ISLAND_BIND") ?? ""
    Connections {
        target: HyprlandKeybinds
        function onRawBindsChanged() {
            if (probe.fixture.length > 0 && !HyprlandKeybinds.rawBinds.some(b => b.arg === "quickshell:islandToggle")) {
                console.log("INFO the service replaced the bind list; the fixture goes back");
                Qt.callLater(() => probe.rawBinds(probe.fixture, probe.fixtureMask));
            }
        }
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
    function named(name) { return probe.find(probe.win.contentItem, i => i.objectName === name); }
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
    // a fade starts on the frame after the switch, so it is timed from there; a slow switch frame is said, not hidden
    function since(i, label) {
        const first = probe.frames[1].t - probe.t0;
        if (first > 2 * probe.frameMs())
            console.log("INFO " + label + ": the switch's own frame took " + first + " ms");
        return probe.frames[i].t - probe.frames[1].t;
    }
    function hit() { return probe.named("islandTabHit"); }
    function star() { return probe.named("islandTabStar"); }
    function click() {
        const h = probe.hit();
        return events.mouseClick(h, h.width / 2, h.height / 2, Qt.LeftButton, Qt.NoModifier, -1);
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

    // the bar's surface and text, the island's fill and text, and every coloured item in the island's window
    function colours() {
        const v = { "bar surface": probe.vec(standIn.barSurface), "bar fg": probe.vec(standIn.barScheme.fg),
                    "island fill": probe.vec(probe.shape.drawn), "island fg": probe.vec(probe.win.scheme.fg),
                    "island subtext": probe.vec(probe.win.scheme.subtext) };
        for (let i = 0; i < probe.items.length; i++)
            v[i + " " + probe.name(probe.items[i])] = probe.vec(probe.items[i].color);
        return v;
    }
    function analyseColours(label, budget) {
        const frames = probe.frames;
        const keys = Object.keys(frames[0].v).filter(k => !probe.still.includes(k));
        const at = (f, k) => f.v[k];
        const start = k => at(frames[0], k), end = k => at(frames[frames.length - 1], k);
        // half an 8-bit step is the least a screen shows; 0.03 is a move anyone sees
        const moving = keys.filter(k => probe.dist(start(k), end(k)) >= 0.002);
        const big = moving.filter(k => probe.dist(start(k), end(k)) >= 0.03);
        const prog = (f, k) => probe.along(at(f, k), start(k), end(k));
        const first = k => frames.findIndex(f => prog(f, k) > 0.02);
        const landed = k => frames.findIndex((f, i) => frames.slice(i).every(g => prog(g, k) >= 0.98 || probe.dist(at(g, k), end(k)) <= 1 / 255));
        const rest = k => frames.findIndex((f, i) => frames.slice(i).every(g => probe.dist(at(g, k), end(k)) <= 1e-4));
        const ref = "bar surface";
        const follow = ["bar fg", "island fill", "island fg", "island subtext"];
        probe.verdict(big.includes(ref) && follow.every(k => big.includes(k)), label + ": the bar and the island's fill and text moved ("
            + moving.length + " of " + keys.length + " values, " + big.length + " by 0.03 or more; missing "
            + (follow.filter(k => !big.includes(k)).join(", ") || "none") + ")");
        if (!big.includes(ref))
            return;
        const f0 = first(ref), l0 = landed(ref);
        const late = big.filter(k => first(k) !== f0).map(k => k + " starts at frame " + first(k));
        probe.verdict(late.length === 0, label + ": everything starts moving on frame " + f0 + (late.length ? "; " + late.join("; ") : ""));
        const off = big.filter(k => landed(k) !== l0).map(k => k + " lands at frame " + landed(k));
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
        // timed from the bar's last still frame, as the outline is; when the bar began is said
        const still = Math.max(1, f0 - 1);
        console.log("INFO " + label + ": the bar's fade began " + (frames[still].t - probe.t0) + " ms after the switch");
        const took = frames[Math.max(...big.map(k => rest(k)))].t - frames[still].t;
        probe.verdict(took <= budget + frame, label + ": at rest " + took + " ms after the bar's last still frame, budget " + budget + " ms and one frame (" + frame + " ms)");
        if (took > budget + frame || Quickshell.env("PROBE_TRACE") === "1")
            console.log("TRACE " + label + " | " + frames.map((f, i) => i + ":" + (f.t - probe.t0) + "ms " + prog(f, ref).toFixed(3)).join("  "));
        const floor = Math.min(...frames.map(f => Math.min(f.v["island fill"][3], f.v[ref][3])));
        probe.verdict(floor >= 0.2, label + ": the island's fill and the bar's surface keep " + floor.toFixed(3) + " alpha, 0.2 or more");
        const e = frames[frames.length - 1].v;
        probe.verdict(probe.dist(e["island fg"], e["bar fg"]) <= 1e-4, label + ": the island's text ends the bar's");
    }

    // Ask's route label, through the fade AskView gives it: the old words only fall, the new only rise, one swap at
    // the dip, and the whole of it one elementMoveFast
    function labelFade(label, budget, next) {
        const fade = Qt.createQmlObject("import qs.modules.koompi.island; IslandFade { value: \"Model A · cloud\" }", probe);
        const to = "Model B · On this computer";
        probe.window = 450;
        probe.capture(() => ({ "o": fade.opacity, "s": fade.shown }), () => fade.value = to, () => {
            const f = probe.frames, frame = probe.frameMs();
            const still = Math.max(0, f.findIndex(x => x.v.o < 1 - 1e-6) - 1);
            const back = f.findIndex((x, i) => i > still && f.slice(i).every(g => g.v.o >= 1 - 1e-6));
            const swaps = f.filter((x, i) => i > 0 && x.v.s !== f[i - 1].v.s).length;
            const oldRises = f.some((x, i) => i > 0 && x.v.s !== to && x.v.o > f[i - 1].v.o + 1e-6);
            const newFalls = f.some((x, i) => i > 0 && x.v.s === to && f[i - 1].v.s === to && x.v.o < f[i - 1].v.o - 1e-6);
            const low = Math.min(...f.map(x => x.v.o));
            probe.verdict(swaps === 1 && f[f.length - 1].v.s === to && !oldRises && !newFalls && low < 0.5,
                label + ": the old words fade out, the new fade in (one swap " + swaps + ", lowest " + low.toFixed(2) + ")");
            const took = back < 0 ? -1 : f[back].t - f[still].t;
            probe.verdict(took >= 0 && took <= budget + frame, label + ": back at full " + took + " ms after its last still frame, budget "
                + budget + " ms and one frame (" + frame + " ms)");
            fade.destroy();
            next();
        });
    }

    // the drawn shape: its size, the reveal, the half-star and the page, and the window around them
    function outline() {
        const s = probe.star(), c = probe.named("islandContent");
        return { "w": probe.win.drawnWidth, "h": probe.win.drawnHeight, "reveal": probe.win.reveal, "star": s.visible ? s.opacity : 0,
                 "page": c.opacity, "winW": probe.win.width, "winH": probe.win.height, "shown": probe.shape.visible && probe.win.visible,
                 "f": probe.shape.f, "bodyW": probe.win.bodyWidth, "bodyH": probe.win.bodyHeight };
    }
    function analyseOutline(label, from, to, budget) {
        const frames = probe.frames.map(f => f.v);
        const grows = to.w >= from.w;
        const tol = 0.5;
        const startOk = Math.abs(frames[0].w - from.w) <= tol && Math.abs(frames[0].h - from.h) <= tol;
        const last = frames[frames.length - 1];
        probe.verdict(startOk && Math.abs(last.w - to.w) <= tol && Math.abs(last.h - to.h) <= tol, label + ": " + frames[0].w.toFixed(1) + "x"
            + frames[0].h.toFixed(1) + " to " + last.w.toFixed(1) + "x" + last.h.toFixed(1) + ", from " + from.w + "x" + from.h + " to " + to.w.toFixed(1) + "x" + to.h.toFixed(1));
        const back = frames.findIndex((f, i) => i > 0 && (grows ? f.w < frames[i - 1].w - tol || f.h < frames[i - 1].h - tol
                                                                  : f.w > frames[i - 1].w + tol || f.h > frames[i - 1].h + tol));
        probe.verdict(back < 0, label + ": the size moves one way" + (back < 0 ? "" : ", not at frame " + back));
        const small = Math.min(from.w, to.w), low = Math.min(from.h, to.h);
        const gap = frames.findIndex(f => !f.shown || f.w < small - tol || f.h < low - tol || f.winW < f.w || f.winH < f.h);
        probe.verdict(gap < 0, label + ": one shape every frame, never smaller than the tab, never cut by its window" + (gap < 0 ? ""
            : ", not at frame " + gap + " (" + frames[gap].w.toFixed(1) + "x" + frames[gap].h.toFixed(1) + " in a window " + frames[gap].winW + "x" + frames[gap].winH + ")"));
        const fade = frames.findIndex(f => Math.abs(f.star - (1 - f.reveal)) > 0.01 || Math.abs(f.page - f.reveal) > 0.01);
        probe.verdict(fade < 0, label + ": the half-star fades as the page comes in" + (fade < 0 ? "" : ", not at frame " + fade));
        const frame = probe.frameMs();
        // timed from the last still frame: growing, the reveal waits for the window's room first, and that wait is said
        const still = Math.max(1, frames.findIndex(f => Math.abs(f.reveal - frames[0].reveal) > 1e-6) - 1);
        const t0 = probe.frames[still].t;
        if (still > 1)
            console.log("INFO " + label + ": the reveal waited " + (t0 - probe.frames[1].t) + " ms for the window's room");
        // opening eases out and closing eases in, so a third of the way through the island is still mostly out
        const third = probe.frames.findIndex((f, i) => i > still && f.t - t0 >= budget / 3);
        const early = third > 0 ? frames[third].reveal : -1;
        probe.verdict(budget === 0 || early >= 0.6, label + ": on its own curve, the reveal at " + early.toFixed(3) + " a third of the way, 0.6 or more");
        const settle = frames.findIndex((f, i) => frames.slice(i).every(g => Math.abs(g.w - last.w) <= tol && Math.abs(g.h - last.h) <= tol));
        probe.since(settle, label);
        const took = probe.frames[settle].t - t0;
        // the reveal starts somewhere in the frame after the last still one, so that frame is allowed, at least one
        const startFrame = still + 1 < probe.frames.length ? probe.frames[still + 1].t - t0 : frame;
        if (startFrame > 2 * frame)
            console.log("INFO " + label + ": the frame the reveal started in took " + startFrame + " ms");
        const allowed = budget + Math.max(frame, startFrame);
        probe.verdict(took <= allowed, label + ": settled " + took + " ms after its last still frame, budget " + budget
            + " ms and the frame it started in (" + Math.max(frame, startFrame) + " ms)");
        if (took > allowed || gap >= 0 || Quickshell.env("PROBE_TRACE") === "1")
            console.log("TRACE " + label + " | " + probe.frames.map((f, i) => i + ":" + (f.t - probe.t0) + "ms " + f.v.w.toFixed(1) + "x" + f.v.h.toFixed(1)
                + " r" + f.v.reveal.toFixed(3) + " win " + f.v.winW + "x" + f.v.winH).join("  "));
    }

    function morphRead() {
        return { "morph": probe.win.morph, "f": probe.shape.f, "fill": probe.vec(probe.shape.drawn), "fg": probe.vec(probe.win.scheme.fg) };
    }
    function analyseMorph(label, to, budget) {
        const frames = probe.frames.map(f => f.v);
        const from = 1 - to;
        probe.verdict(Math.abs(frames[0].morph - from) < 1e-6 && Math.abs(frames[frames.length - 1].morph - to) < 1e-6,
            label + ": the morph from " + frames[0].morph.toFixed(3) + " to " + frames[frames.length - 1].morph.toFixed(3));
        const back = frames.findIndex((f, i) => i > 0 && (to > from ? f.morph < frames[i - 1].morph : f.morph > frames[i - 1].morph));
        probe.verdict(back < 0, label + ": the morph moves one way" + (back < 0 ? "" : ", not at frame " + back));
        const s = frames[0].fg, e = frames[frames.length - 1].fg;
        const off = frames.map(f => Math.abs(probe.along(f.fg, s, e) - Math.abs(f.morph - from))).reduce((a, b) => Math.max(a, b), 0);
        probe.verdict(probe.dist(s, e) >= 0.03 && off <= 0.03, label + ": the text rides the morph, the widest gap " + off.toFixed(3));
        const floor = Math.min(...frames.map(f => f.fill[3]));
        probe.verdict(floor >= 0.2, label + ": the fill keeps " + floor.toFixed(3) + " alpha, 0.2 or more");
        const fillet = frames[to > from ? frames.length - 1 : 0].f;
        probe.verdict(fillet === 0, label + ": detached, no fillet (" + fillet + ")");
        const frame = probe.frameMs();
        const settle = frames.findIndex((f, i) => frames.slice(i).every(g => Math.abs(g.morph - to) < 1e-6));
        const took = probe.since(settle, label);
        probe.verdict(took <= budget + frame, label + ": settled " + took + " ms after its first frame, budget " + budget + " ms and one frame (" + frame + " ms)");
    }

    function atRest() {
        const tabW = IslandMetrics.tabWidth, tabH = IslandMetrics.tabHeight;
        probe.verdict(island.state === "rest" && probe.win.visible && probe.win.tabbed && probe.tab.visible, "at rest, attached: the tab shows ("
            + island.state + ", visible " + probe.win.visible + ", tabbed " + probe.win.tabbed + ")");
        probe.verdict(probe.win.width === tabW + 2 * probe.win.margin && probe.win.height === tabH + probe.win.gap + Appearance.sizes.elevationMargin,
            "at rest the window is the tab and its margins: " + probe.win.width + "x" + probe.win.height + ", the tab " + tabW + "x" + tabH);
        const region = probe.win.mask?.item ?? null;
        probe.verdict(region === probe.shape.body && region.width === tabW && region.height === tabH,
            "at rest the input region is the tab's drawn shape: " + (region ? region.width + "x" + region.height : "none"));
        const s = probe.star();
        probe.verdict(s.visible && s.opacity === 1 && probe.dist(probe.vec(s.color), probe.vec(standIn.barScheme.fg)) <= 1e-4 && s.y < 0 && s.y + s.height > 0,
            "the half-star in the bar's text colour, cut by the bar's edge (y " + s.y + ", " + s.height + " high)");
        const fill = probe.shape.drawn, glass = standIn.barScheme.glass;
        probe.verdict(probe.dist(probe.vec(Qt.rgba(fill.r, fill.g, fill.b, 1)), probe.vec(glass)) <= 1e-4 && fill.a >= 0.6 - 1e-6,
            "the tab is the bar's glass, at " + fill.a.toFixed(2) + " tint, the bar's 0.60 or more");
    }

    // a Lua bind as the recorder leaves it
    function binds(key) {
        HyprlandKeybinds.keybinds = [{ "modmask": 64, "key": "SUPER + " + key, "expr": "hl.dsp.global(\"quickshell:islandToggle\")",
                                       "dispatcher": "", "arg": "", "description": "Shell: Toggle island" }];
    }
    // a classic bind under the service's own list, which the recorder's late merge keeps
    function rawBinds(key, mask) {
        probe.fixture = key;
        probe.fixtureMask = mask ?? 64;
        HyprlandKeybinds.rawBinds = [{ "modmask": probe.fixtureMask, "key": key, "keycode": 0, "dispatcher": "global", "arg": "quickshell:islandToggle",
                                       "submap": "", "description": "Shell: Toggle island", "bindType": "bind", "catchall": false }];
        HyprlandKeybinds.merge();
    }
    // the repo's own bind as keybinds.lua writes it ("SUPER + M"), reported as hyprctl reports a Lua bind
    function repoBinds() {
        const bits = { "SUPER": 64, "CTRL": 4, "CONTROL": 4, "SHIFT": 1, "ALT": 8 };
        const mods = probe.repoBind.split(" + ").slice(0, -1);
        probe.rawBinds(probe.repoBind, mods.reduce((mask, mod) => mask | (bits[mod.toUpperCase()] ?? 0), 0));
    }
    // code points no ordinary font draws: the private-use areas, where the cheatsheet's super glyph sits (U+100000)
    function privateUse(text) {
        const found = [];
        for (let i = 0; i < text.length; i++) {
            const cp = text.codePointAt(i);
            if ((cp >= 0xE000 && cp <= 0xF8FF) || cp >= 0xF0000)
                found.push("U+" + cp.toString(16).toUpperCase());
            if (cp > 0xFFFF)
                i++;
        }
        return found;
    }

    function run() {
        probe.shape = probe.find(probe.win.contentItem, i => i.toString().startsWith("IslandShape_QMLTYPE"));
        probe.tab = probe.named("islandTab");
        probe.verdict(probe.shape !== null && probe.tab !== null && probe.star() !== null && probe.hit() !== null, "the island's shape and its tab");
        if (!probe.shape || !probe.tab || !probe.star() || !probe.hit())
            return probe.done();
        probe.atRest();
        probe.binds("M");
        const tip = probe.named("islandTabTip");
        probe.verdict(/\+M$/.test(probe.tab.chord()), "the tab's chord is the bind's: " + probe.tab.chord());
        probe.binds("I");
        probe.verdict(/\+I$/.test(probe.tab.chord()), "a new bind, a new chord: " + probe.tab.chord());
        probe.rawBinds("K");
        probe.verdict(/\+K$/.test(probe.tab.chord()), "a classic bind's chord: " + probe.tab.chord());
        probe.repoBinds();
        probe.verdict(/^Super\+M$/.test(probe.tab.chord()), "the repo's bind (" + probe.repoBind + ") in words: " + probe.tab.chord());
        const h = probe.hit();
        events.mouseMove(h, h.width / 2, h.height / 2, -1, Qt.NoButton, Qt.NoModifier);
        const seen = [];
        for (let ms = 50; ms < 900; ms += 50)
            probe.later(ms, () => seen.push(ms + ":" + tip.text.length + "/" + probe.tab.hovered));
        probe.later(900, () => {
            console.log("INFO hover trace " + seen.join(" "));
            const odd = probe.privateUse(tip.text);
            probe.verdict(/^Super\+M$/.test(tip.text) && odd.length === 0 && tip.internalVisibleCondition,
                "hover: the tooltip is the repo bind's chord alone, in words, no private-use glyph: " + JSON.stringify(tip.text)
                + (odd.length > 0 ? " holds " + odd.join(" ") : "") + ", shown " + tip.internalVisibleCondition);
            probe.verdict(island.state === "rest", "hover does not open it: " + island.state);
            console.log("INFO hover reached the window: " + island.windowHovered);
            probe.fixture = "";
            HyprlandKeybinds.rawBinds = [];
            HyprlandKeybinds.merge();
            probe.verdict(tip.text === "" && !tip.internalVisibleCondition,
                "no bind, no tip, under the pointer: " + JSON.stringify(tip.text) + ", shown " + tip.internalVisibleCondition);
            events.mouseMove(probe.win.contentItem, 1, 1, -1, Qt.NoButton, Qt.NoModifier);
            probe.later(300, probe.opening);
        });
    }

    function opening() {
        const from = { "w": IslandMetrics.tabWidth, "h": IslandMetrics.tabHeight };
        probe.window = 600;
        probe.capture(probe.outline, () => probe.verdict(probe.click(), "a click on the tab"), () => {
            probe.verdict(island.state === "open" && island.page === island.defaultPage(), "the click opens it on its default page: " + island.state + " " + island.page);
            probe.analyseOutline("open from the tab", from, { "w": probe.win.bodyWidth, "h": probe.win.bodyHeight }, Appearance.animation.elementMoveEnter.duration);
            probe.later(900, probe.fades);
        });
    }

    function fades() {
        const found = [];
        probe.walk(probe.win.contentItem, found);
        probe.items = found;
        probe.verdict(found.length > 5, "the open island: " + found.length + " visible coloured items");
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
            const morph = (label, to, budget, next) => probe.later(900, () => probe.capture(probe.morphRead, () => GlobalStates.barOpen = to === 0, () => {
                probe.analyseMorph(label, to, budget);
                next();
            }));
            const label = (name, budget, next) => probe.later(300, () => probe.labelFade(name, budget, next));
            step("glass to solid", 200, () => standIn.glass = false, () =>
            step("solid to glass", 200, () => standIn.glass = true, () =>
            morph("detach", 1, Appearance.animation.elementMoveEnter.duration, () =>
            morph("attach", 0, Appearance.animation.elementMoveEnter.duration, () =>
            label("Ask's route label", 200, () => {
                Config.options.appearance.reduceMotion = true;
                step("Reduce Motion: glass to solid", 100, () => standIn.glass = false, () =>
                step("Reduce Motion: solid to glass", 100, () => standIn.glass = true, () =>
                morph("Reduce Motion: detach", 1, 0, () =>
                morph("Reduce Motion: attach", 0, 0, () =>
                label("Reduce Motion: Ask's route label", 100, () => {
                    Config.options.appearance.reduceMotion = false;
                    probe.later(900, probe.closing);
                })))));
            })))));
        });
    }

    function closing() {
        const from = { "w": probe.win.bodyWidth, "h": probe.win.bodyHeight };
        probe.window = 500;
        probe.capture(probe.outline, () => probe.verdict(probe.click(), "a second click on the tab"), () => {
            probe.verdict(island.state === "rest", "the second click closes it: " + island.state);
            probe.analyseOutline("close to the tab", from, { "w": IslandMetrics.tabWidth, "h": IslandMetrics.tabHeight }, Appearance.animation.elementMoveExit.duration);
            probe.later(600, () => {
                probe.atRest();
                probe.peeking();
            });
        });
    }

    function peeking() {
        const from = { "w": IslandMetrics.tabWidth, "h": IslandMetrics.tabHeight };
        probe.window = 600;
        probe.capture(probe.outline, () => island.peek({ "id": "probe", "icon": "volume_up", "text": "Volume 40%", "progress": 0.4, "duration": 1500 }), () => {
            probe.verdict(island.state === "peek" && (probe.win.mask?.item ?? null) === null, "a peek from the tab takes no input: " + island.state);
            probe.analyseOutline("peek from the tab", from, { "w": probe.win.bodyWidth, "h": probe.win.bodyHeight }, Appearance.animation.elementMoveEnter.duration);
            probe.window = 2200;
            probe.capture(probe.outline, () => {}, () => {
                const settled = probe.frames.map(f => f.v).filter(v => v.reveal <= 0);
                probe.verdict(island.state === "rest" && settled.length > 0 && settled.every(v => v.w === IslandMetrics.tabWidth && v.h === IslandMetrics.tabHeight),
                    "the peek returns to the tab: " + island.state);
                probe.later(300, probe.bottom);
            });
        });
    }

    function bottom() {
        Config.options.bar.bottom = true;
        probe.later(900, () => {
            const s = probe.star();
            probe.verdict(probe.tab.flipped && s.y > 0 && s.y < probe.tab.height && s.y + s.height > probe.tab.height,
                "a bottom bar shows the star's upper half (y " + s.y + " in a tab " + probe.tab.height + " high)");
            Config.options.bar.bottom = false;
            GlobalStates.barOpen = false;
            probe.later(900, () => {
                probe.verdict(!probe.win.tabbed && !probe.win.visible, "detached at rest: no tab, nothing shown (visible " + probe.win.visible + ")");
                GlobalStates.barOpen = true;
                probe.later(600, () => {
                    probe.verdict(probe.win.visible && probe.win.tabbed, "attached again: the tab is back");
                    Config.options.island.tab = false;
                    probe.later(900, () => {
                        const w = island.window;
                        probe.verdict(!island.tabWanted && (!w || !w.visible), "island.tab off: no tab, nothing shown at rest");
                        Config.options.island.tab = true;
                        probe.done();
                    });
                });
            });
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
                probe.verdict(!island.built, "no bar: nothing built at rest, as before the tab");
                BarTone.measure(probe.work + "/bright.png");
                BarSurface.register(Quickshell.screens[0].name, standIn);
                probe.registered = true;
                return;
            }
            if (BarTone.tones[probe.work + "/bright.png"] === undefined)
                return;
            if (!island.window) {
                if (probe.ticks > 40) {
                    probe.verdict(false, "a bar: the island builds its window at rest for the tab");
                    probe.done();
                }
                return;
            }
            probe.win = island.window;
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

# the island's bind as the repo ships it, for the tab's tooltip
island_bind="$(grep -oP 'hl\.bind\("\K[^"]+(?=", hl\.dsp\.global\("quickshell:islandToggle"\))' "$REPO_ROOT/dots/.config/hypr/hyprland/keybinds.lua" | head -1)"
[[ -n "$island_bind" ]] || fail "no quickshell:islandToggle bind in hyprland/keybinds.lua"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_WORK="$WORK" PROBE_ISLAND_BIND="$island_bind" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 140 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|INFO|TRACE|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE 0" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | grep -vE '^ DEBUG qml: (PASS|INFO)' | tail -30 >&2
    fail "the island is not on the bar's surface"
fi
if errors="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type' <<< "$out" | grep -E 'island/|bar/Bar|BarSurface|probe\.qml|aiChat/ThinkingIndicator|widgets/')"; then
    echo "$errors" >&2
    fail "the island logged a binding loop or a script error"
fi
(( failed )) || echo "ok   island on the bar: a tab at rest (its size, its input region, the bar's text, a tooltip that is the bind's chord in words and none with no bind, a click opens and closes), one shape from the tab and back, the bar's one fade inside 200 ms (100 with Reduce Motion) at 0.2 alpha or more, the morph on the reveal's role (none with Reduce Motion), Ask's label fade inside 200 ms (100), the upper half under a bottom bar, no tab detached or with island.tab off"
exit $failed
