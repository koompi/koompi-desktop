#!/usr/bin/env bash
# The island on the bar's surface (design bar-surfaces-2026-12, section 4; M2, M4, M5, M6).
# Static: no theme colour in modules/koompi/island, the detached card's colLayer0 and colLayer0Border are the only ones
# in the shape it is drawn by (bar/BarDropShape.qml), and every StyledText and MaterialSymbol in the island sets its own
# colour; the scan is run on a fixture first, so a scan that finds nothing has been seen to find something.
# Runtime: the real Island in a headless KWin, on a private bus and runtime dir, under a stand-in bar registered in
# BarSurface whose glass is flipped. At rest the island is its tab: its one window keeps to no zone, spans the screen
# from the bar's lower edge, as tall as the tab's 24 px target, and after an open keeps the height it grew to; the tab
# hangs from that edge at the centre, a concave fillet each side where it meets the bar and round below, in the bar's own fill, its input region
# the tab's width and 24 px down from the bar's edge (the drawn tab is 17), and a pointer past the drawn tab is on it,
# a chevron whole inside it in the bar's text colour and nothing else drawn; a tooltip that is the repo
# bind's chord in words ("Super+M", no private-use glyph) comes out of its lower edge, and none with no bind; hover does
# not open it, a click does, then closes it. Every frame of the open, the close and a peek the island is one shape in
# its one window, its top on the bar's edge, centred, and its window never shrinks: it grows from the tab to the face
# and back, width and height on the reveal's one progress, one way, never smaller than the tab, the glyph and the page on
# one weight, on its own curve, its first step no further than its curve's first two frames. With Reduce Motion the
# shape is the tab or the face, never between, and only the page and the glyph fade, in 100 ms. Open and attached, the
# island's fill is the bar's surface, colour and alpha. Every frame of the bar going glass to solid and back, the
# island's fill is still the bar's surface, and its text and every coloured item in it move on the bar's one progress,
# land inside 200 ms (100 with Reduce Motion) and keep 0.2 alpha. Every frame of a detach and a reattach the morph runs
# on the reveal's role (none with Reduce Motion), the colours ride it and the fill keeps 0.2 alpha. Ask's route label
# fades its old words out and its new ones in, in 200 ms (100 with Reduce Motion). Detached there is no tab and the
# island comes out whole from under the edge and goes back under it. A bottom bar stands the tab on the bar's upper
# edge; with island.tab off, the default, nothing shows at rest, and attached the island, the bar's surface on its
# fillets, comes out whole from under the bar and goes back under it.
# The floor (BarFloor): under the theme's own glass over band and split, dark and light, the open island's fg and subtext
# keep 4.5:1 on the worst of the wallpaper under it; over split the bar's tint rises from the frame the reveal starts
# and lands with it, falls from the frame the close starts, each inside the effects role (100 ms with Reduce Motion,
# landing with the page's fade) and a frame, and the island is the bar's surface on every frame.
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

left="$(tokens "$ISLAND")"
[[ -z "$left" ]] || fail "theme colours left in the island: $(tr '\n' ' ' <<< "$left")"
kept="$(tokens "$SHELL_ROOT/modules/koompi/bar/BarDropShape.qml" | sed 's/.*://' | sort -u | tr '\n' ' ')"
[[ "$kept" == "Appearance.colors.colLayer0 Appearance.colors.colLayer0Border " ]] || fail "the detached card keeps colLayer0 and colLayer0Border: '$kept'"
bare="$(uncoloured $(find "$ISLAND" -name '*.qml' | sort) | sed "s#^$SHELL_ROOT/##")"
[[ -z "$bare" ]] || fail "text or symbols in the island with no colour of their own: $(tr '\n' ' ' <<< "$bare")"
# Ask's two route labels say what the fade shows, at its opacity; the runtime half times the fade itself
for want in 'opacity: root.route.opacity' 'text: root.route.shown?.[0]' 'text: root.route.shown?.[1]' \
            'text: root.footerRoute.shown' 'opacity: root.footerRoute.opacity'; do
    grep -qF -- "$want" "$ISLAND/pages/ask/AskView.qml" || fail "Ask's route label does not fade: no '$want' in AskView.qml"
done
(( failed )) || echo "ok   static: the island's only theme colours are the card's two, every text and symbol in it has a colour (the scans find what they should on a fixture first), Ask's route labels fade"

for tool in qs kwin_wayland dbus-run-session magick jq; do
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
# the tab is off by default; this test is the tab's, and turns it off itself at the end
printf '{"windows": {"workspaceHelp": false}, "island": {"tab": true}}\n' > "$WORK/xdg/config/koompi/config.json"
# a daemon that stays up and says nothing
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"
magick -size 640x400 xc:'#ececec' "$WORK/bright.png"
# test_bar_menu_glass.sh's: the strip under the bar one gray and the band under it brighter, a little and far
magick -size 640x400 xc:'#a8a8a8' -fill '#888888' -draw 'rectangle 0,0 639,59' "$WORK/band.png"
magick -size 640x400 xc:'#e8e8e8' -fill '#585858' -draw 'rectangle 0,0 639,59' "$WORK/split.png"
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
    // the island's one window, built and shown at rest as its tab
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

    // a bar as BarSurface describes one: its glass flipped over a bright wallpaper, solid with its own colours; `own`, the
    // theme's tone at the least tint its strip asks, as BarContent picks it; and its floor, as Bar.qml's window carries it
    QtObject {
        id: standIn
        property bool glass: true
        property bool own: false
        property string wall: probe.work + "/bright.png"
        readonly property BarScheme barScheme: BarScheme {
            animated: true
            flipped: standIn.glass && !standIn.own
            surfaceTarget: standIn.barSurfaceTarget
        }
        readonly property real tint: standIn.own && BarTone.tones[standIn.wall] ? standIn.barScheme.tintOver(BarTone.tones[standIn.wall], 0.3) : 0.6
        readonly property var barGlass: standIn.glass ? ({ "flipped": !standIn.own, "tint": standIn.tint }) : null
        readonly property BarFloor barFloor: BarFloor {
            scheme: standIn.barScheme
            wallpaper: standIn.wall
            screenHeight: Quickshell.screens[0]?.height ?? 0
            own: standIn.glass ? standIn.tint : 0
        }
        readonly property color barSurface: standIn.barScheme.surface
        readonly property color barSurfaceTarget: standIn.glass ? ColorUtils.applyAlpha(standIn.barScheme.glass, standIn.barFloor.tint) : Appearance.colors.colBarBackground
        readonly property string barWallpaper: standIn.wall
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
    function named(name) {
        return probe.find(probe.win?.contentItem ?? null, i => i.objectName === name);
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
    // a cubic bezier [x1, y1, x2, y2, ...] at time t, 0 to 1
    function ease(c, t) {
        const at = (a, b, s) => 3 * (1 - s) * (1 - s) * s * a + 3 * (1 - s) * s * s * b + s * s * s;
        let lo = 0, hi = 1;
        for (let i = 0; i < 40; i++) {
            const mid = (lo + hi) / 2;
            if (at(c[0], c[2], mid) < t)
                lo = mid;
            else
                hi = mid;
        }
        return at(c[1], c[3], (lo + hi) / 2);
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
    function glyph() { return probe.named("islandTabGlyph"); }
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
        const landed = k => frames.findIndex((f, i) => frames.slice(i).every(g => prog(g, k) >= 0.98));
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
        // attached, the island is the bar's surface grown down: the same colour and alpha every frame, so no edge where they meet
        const apart = frames.findIndex(f => probe.dist(f.v["island fill"], f.v[ref]) > 1e-4);
        probe.verdict(apart < 0, label + ": the island's fill is the bar's surface every frame" + (apart < 0 ? ""
            : ", not at frame " + apart + " (" + frames[apart].v["island fill"].map(c => c.toFixed(3)) + " against " + frames[apart].v[ref].map(c => c.toFixed(3)) + ")"));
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

    // the island's one window and its shape: where the card is, its drawn body, the body it is going to, the reveal,
    // the window's edge, and the glyph's and the page's weights
    function outline() {
        const w = island.window, card = w?.tipSurface ?? null, s = probe.glyph(), t = probe.tab, content = probe.named("islandContent");
        return { "shown": !!w && w.visible && !!card, "reveal": w?.reveal ?? 0, "x": card ? card.x : 0, "y": card ? card.y : 0,
                 "w": card ? card.width : 0, "h": card ? card.height : 0, "bw": w?.drawnWidth ?? 0, "bh": w?.drawnHeight ?? 0,
                 "bodyW": w?.bodyWidth ?? 0, "bodyH": w?.bodyHeight ?? 0, "winW": w?.width ?? 0, "winH": w?.height ?? 0,
                 "off": w?.offset ?? 0, "tabbed": w?.tabbed ?? false, "edge": w ? (w.anchors.bottom ? w.margins.bottom : w.margins.top) : -1,
                 "glyph": s && t && t.visible && s.visible ? s.opacity : 0, "page": content ? content.opacity : 0, "glyphIn": probe.glyphInside() };
    }
    // the glyph whole inside the tab, and the tab inside the shape's body
    function glyphInside() {
        const s = probe.glyph(), t = probe.tab, body = t?.parent ?? null;
        if (!s || !t || !body)
            return false;
        const at = t.mapToItem(body, 0, 0);
        return s.x >= 0 && s.y >= 0 && s.x + s.width <= t.width && s.y + s.height <= t.height
            && at.x >= -0.5 && at.y >= -0.5 && at.x + t.width <= body.width + 0.5 && at.y + t.height <= body.height + 0.5;
    }
    function say(f) {
        return "x" + f.x.toFixed(1) + " y" + f.y.toFixed(1) + " " + f.bw.toFixed(1) + "x" + f.bh.toFixed(1) + " r" + f.reveal.toFixed(3);
    }
    // how long the reveal took and on what curve
    function timing(label, opening, budget) {
        const frames = probe.frames.map(f => f.v), frame = probe.frameMs(), last = frames[frames.length - 1];
        const still = Math.max(1, frames.findIndex(f => Math.abs(f.reveal - frames[0].reveal) > 1e-6) - 1);
        const t0 = probe.frames[still].t;
        if (still > 1)
            console.log("INFO " + label + ": the reveal started " + (t0 - probe.frames[1].t) + " ms after the first frame");
        // opening eases out and closing eases in, so a third of the way through the island is still mostly out
        const third = probe.frames.findIndex((f, i) => i > still && f.t - t0 >= budget / 3);
        const early = third > 0 ? frames[third].reveal : -1;
        probe.verdict(budget === 0 || early >= 0.6, label + ": on its own curve, the reveal at " + early.toFixed(3) + " a third of the way, 0.6 or more");
        // no jump: the first frame it moves in is no further than its curve goes in two frames
        if (opening && still + 1 < frames.length) {
            const curve = Appearance.animationCurves.emphasizedDecel, step = frames[still + 1].reveal;
            const most = budget > 0 ? probe.ease(curve, Math.min(1, 2 * frame / budget)) : 1;
            probe.verdict(step <= most + 0.01, label + ": its first step out is " + step.toFixed(3) + ", its curve's first two frames reach " + most.toFixed(3));
        }
        const end = opening ? 1 : 0;
        const settle = frames.findIndex((f, i) => frames.slice(i).every(g => Math.abs(g.reveal - end) < 1e-6));
        if (settle < 0) {
            probe.verdict(false, label + ": settled within the " + probe.window + " ms watched, at " + last.reveal.toFixed(3));
            console.log("TRACE " + label + " | " + probe.frames.map((f, i) => i + ":" + (f.t - probe.t0) + "ms r" + f.v.reveal.toFixed(3)).join("  "));
            return;
        }
        probe.since(settle, label);
        const took = probe.frames[settle].t - t0;
        const startFrame = still + 1 < probe.frames.length ? probe.frames[still + 1].t - t0 : frame;
        const allowed = budget + Math.max(frame, startFrame);
        probe.verdict(took <= allowed, label + ": settled " + took + " ms after its last still frame, budget " + budget
            + " ms and the frame it started in (" + Math.max(frame, startFrame) + " ms)");
        if (took > allowed || Quickshell.env("PROBE_TRACE") === "1")
            console.log("TRACE " + label + " | " + probe.frames.map((f, i) => i + ":" + (f.t - probe.t0) + "ms " + probe.say(f.v) + " win " + f.v.winW + "x" + f.v.winH).join("  "));
    }
    // one shape in the island's one window, its top on the bar's edge and centred, every frame
    function oneShape(label, frames) {
        const unshown = frames.findIndex(f => !f.shown || !f.tabbed);
        probe.verdict(unshown < 0, label + ": one window, the tab's own, shown every frame" + (unshown < 0 ? "" : ", not at frame " + unshown));
        if (unshown >= 0)
            return false;
        const loose = frames.findIndex(f => Math.abs(f.y) > 0.5 || Math.abs(f.x + f.w / 2 - f.winW / 2) > 1 || f.edge !== frames[0].edge);
        probe.verdict(loose < 0, label + ": its top on the bar's edge (the window at " + frames[0].edge + "), centred, every frame"
            + (loose < 0 ? "" : ", not at frame " + loose + " (" + probe.say(frames[loose]) + ", the window at " + frames[loose].edge + ")"));
        // a window that shrinks has its old frame drawn squashed once, the tab torn
        const shrink = frames.findIndex((f, i) => i > 0 && f.winH < frames[i - 1].winH);
        probe.verdict(shrink < 0, label + ": its window never shrinks (" + frames[0].winH + " to " + frames[frames.length - 1].winH + ")"
            + (shrink < 0 ? "" : ", not at frame " + shrink + " (" + frames[shrink - 1].winH + " to " + frames[shrink].winH + ")"));
        return true;
    }
    function isTab(f) { return Math.abs(f.bw - IslandMetrics.tabWidth) <= 0.5 && Math.abs(f.bh - IslandMetrics.tabHeight) <= 0.5; }
    function isFace(f) { return Math.abs(f.bw - f.bodyW) <= 0.5 && Math.abs(f.bh - f.bodyH) <= 0.5; }
    // tabbed, the island is one shape from the tab to the face: `opening` grows it, else it shrinks back into the tab
    function analyseGrow(label, opening, budget) {
        const frames = probe.frames.map(f => f.v), tol = 0.5, tw = IslandMetrics.tabWidth, th = IslandMetrics.tabHeight;
        if (!probe.oneShape(label, frames))
            return;
        const tab = opening ? frames[0] : frames[frames.length - 1], face = opening ? frames[frames.length - 1] : frames[0];
        probe.verdict(probe.isTab(tab) && tab.glyph === 1 && tab.page === 0, label + ": " + (opening ? "from" : "back to") + " the tab, " + tw + "x" + th
            + " with the glyph (" + probe.say(tab) + ", glyph " + tab.glyph + ", page " + tab.page + ")");
        probe.verdict(probe.isFace(face) && face.glyph === 0 && face.page === 1, label + ": " + (opening ? "to" : "from") + " the face, "
            + face.bodyW.toFixed(1) + "x" + face.bodyH.toFixed(1) + " (" + probe.say(face) + ")");
        // the width and the height ride the reveal together, one way, never smaller than the tab
        const part = (v, a, b) => b === a ? 1 : (v - a) / (b - a);
        const apart = frames.findIndex(f => Math.abs(part(f.bw, tw, f.bodyW) - f.reveal) > 0.02 || Math.abs(part(f.bh, th, f.bodyH) - f.reveal) > 0.02);
        probe.verdict(apart < 0, label + ": width and height on the reveal's one progress" + (apart < 0 ? ""
            : ", not at frame " + apart + " (" + probe.say(frames[apart]) + " of " + frames[apart].bodyW + "x" + frames[apart].bodyH + ")"));
        const back = frames.findIndex((f, i) => i > 0 && (opening ? f.bw < frames[i - 1].bw - tol || f.bh < frames[i - 1].bh - tol
                                                                  : f.bw > frames[i - 1].bw + tol || f.bh > frames[i - 1].bh + tol));
        probe.verdict(back < 0, label + ": it " + (opening ? "grows" : "shrinks") + " one way" + (back < 0 ? "" : ", not at frame " + back));
        const small = frames.findIndex(f => f.bw < tw - tol || f.bh < th - tol);
        const cut = frames.findIndex(f => f.x < 0 || f.x + f.w > f.winW + tol || f.y + f.h > f.winH + tol);
        probe.verdict(small < 0 && cut < 0, label + ": never smaller than the tab and never cut by its window" + (small < 0 ? "" : ", small at frame " + small)
            + (cut < 0 ? "" : ", cut at frame " + cut + " (" + probe.say(frames[cut]) + " in " + frames[cut].winW + "x" + frames[cut].winH + ")"));
        // the glyph and the page are one weight, and the glyph is whole inside the shape whenever it shows
        const ink = frames.findIndex(f => Math.abs(f.glyph + f.page - 1) > 0.01 || (f.glyph > 0 && !f.glyphIn));
        probe.verdict(ink < 0, label + ": the glyph and the page on one weight, the glyph whole inside the shape" + (ink < 0 ? ""
            : ", not at frame " + ink + " (glyph " + frames[ink].glyph.toFixed(3) + ", page " + frames[ink].page.toFixed(3) + ", inside " + frames[ink].glyphIn + ")"));
        probe.timing(label, opening, budget);
    }
    // Reduce Motion: the shape is the tab or the face at once, and only the page and the glyph fade, in 100 ms or less
    function analyseFadeOnly(label, opening) {
        const frames = probe.frames.map(f => f.v), frame = probe.frameMs();
        if (!probe.oneShape(label, frames))
            return;
        const between = frames.findIndex(f => !probe.isTab(f) && !probe.isFace(f));
        probe.verdict(between < 0, label + ": the shape is the tab or the face, never between" + (between < 0 ? "" : ", not at frame " + between + " (" + probe.say(frames[between]) + ")"));
        const ink = frames.findIndex(f => Math.abs(f.glyph + f.page - 1) > 0.01);
        probe.verdict(ink < 0, label + ": the glyph and the page on one weight" + (ink < 0 ? "" : ", not at frame " + ink));
        const end = opening ? 1 : 0;
        const snap = frames.findIndex(f => opening ? probe.isFace(f) && f.bw > IslandMetrics.tabWidth + 0.5 : probe.isTab(f));
        const moves = frames.findIndex(f => Math.abs(f.page - frames[0].page) > 1e-6);
        probe.verdict(snap >= 0 && moves >= snap, label + ": the shape " + (opening ? "takes the face" : "goes back to the tab") + " at frame " + snap
            + ", and the page's fade starts at frame " + moves);
        const still = Math.max(0, moves - 1);
        const land = frames.findIndex((f, i) => frames.slice(i).every(g => Math.abs(g.page - end) < 1e-6));
        const fading = frames.filter(f => f.page > 1e-6 && f.page < 1 - 1e-6).length;
        const took = land < 0 ? -1 : probe.frames[land].t - probe.frames[still].t;
        probe.verdict(fading > 0 && took >= 0 && took <= 100 + frame, label + ": the page and the glyph fade over " + fading + " frames and land "
            + took + " ms after their last still frame, budget 100 ms and one frame (" + frame + " ms)");
    }
    // `opening`: the card comes out from under the edge to hang one offset from it; else it goes back under it
    function analyseSlide(label, opening, budget) {
        const frames = probe.frames.map(f => f.v);
        const shown = frames.filter(f => f.shown && !f.tabbed && (f.reveal > 0 || f.y > -f.h));
        probe.verdict(shown.length > 0, label + ": the island shows, with no tab, in " + shown.length + " of " + frames.length + " frames");
        if (shown.length === 0)
            return;
        const tol = 0.5;
        const out = shown.filter(f => f.reveal > 0);
        const whole = shown.findIndex(f => Math.abs(f.h - f.bodyH) > tol);
        probe.verdict(whole < 0, label + ": the card is whole every frame, it moves and does not grow" + (whole < 0 ? "" : ", not at frame " + whole + " (" + shown[whole].h + " of " + shown[whole].bodyH + ")"));
        const back = out.findIndex((f, i) => i > 0 && (opening ? f.y < out[i - 1].y - tol : f.y > out[i - 1].y + tol));
        probe.verdict(back < 0, label + ": it moves one way" + (back < 0 ? "" : ", not at frame " + back));
        const cut = out.findIndex(f => f.x < 0 || f.x + f.w > f.winW + tol || f.y + f.h > f.winH + tol);
        probe.verdict(cut < 0, label + ": never cut by its window but at the edge" + (cut < 0 ? "" : ", not at frame " + cut));
        const last = frames[frames.length - 1], first = out[0] ?? shown[0];
        probe.verdict(opening ? last.shown && Math.abs(last.y - last.off) <= tol && first.y < last.off : last.reveal === 0 && last.y <= last.off - last.h + tol,
            label + ": " + (opening ? "from under the edge (y " + first.y.toFixed(1) + " of " + first.h.toFixed(1) + ") to one offset from it (y " + last.y.toFixed(1) + ", offset " + last.off.toFixed(1) + ")"
                                    : "back under the edge (y " + last.y.toFixed(1) + ")"));
        probe.timing(label, opening, budget);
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

    // `grown`: the height the window grew to while the island was out, which it keeps; none before the first open
    function atRest(grown) {
        const w = island.window, s = probe.glyph(), t = probe.tab, card = w?.tipSurface ?? null, b = probe.shape?.body ?? null;
        probe.verdict(island.state === "rest" && !!w && w.visible && t.visible && w.tabbed, "at rest, attached: the island's window shows its tab ("
            + island.state + ", window " + (w ? w.visible : "not built") + ", tab " + t.visible + ")");
        if (!w || !card || !b)
            return;
        probe.verdict(w.exclusionMode === ExclusionMode.Ignore && w.anchors.top && w.anchors.left && w.anchors.right && !w.anchors.bottom
            && w.margins.top === island.edge && island.edge === Appearance.sizes.barHeight,
            "its window keeps to no zone, spans the screen and starts at the bar's lower edge: exclusion " + w.exclusionMode + ", margin "
            + w.margins.top + " of the bar's " + Appearance.sizes.barHeight);
        const tall = grown === undefined ? Math.max(IslandMetrics.tabHeight + 1, 24) : grown;
        probe.verdict(w.height === tall && card.y === 0 && probe.isTab({ "bw": w.drawnWidth, "bh": w.drawnHeight })
            && Math.abs(card.x + card.width / 2 - w.width / 2) <= 1,
            "the tab, " + IslandMetrics.tabWidth + "x" + IslandMetrics.tabHeight + ", hangs from the window's top at the screen's centre, in a window "
            + (grown === undefined ? "as tall as the tab's target" : "that keeps the " + grown + " px it grew to") + ": "
            + w.drawnWidth + "x" + w.drawnHeight + " at " + card.x + "," + card.y + " in " + w.width + "x" + w.height);
        // the open island's shape at the tab's scale: a fillet each side at the bar, and under it a corner as round as
        // the height leaves, drawn in a rectangle tall enough to hold it (a Rectangle keeps a corner to half its side)
        const fillet = IslandMetrics.tabFillet, round = IslandMetrics.tabRadius;
        probe.verdict(fillet > 0 && probe.shape.f === fillet && round === IslandMetrics.tabHeight - fillet && round > IslandMetrics.tabHeight / 2
            && b.topLeftRadius === 0 && b.topRightRadius === 0 && b.bottomLeftRadius === round && b.bottomRightRadius === round
            && b.height >= 2 * round && b.width >= 2 * round && b.y + b.height === IslandMetrics.tabHeight
            && card.width === IslandMetrics.tabWidth + 2 * fillet,
            "let down from the bar, a fillet each side and round below: fillet " + probe.shape.f + ", corners "
            + [b.topLeftRadius, b.topRightRadius, b.bottomRightRadius, b.bottomLeftRadius].join(" ") + " in a rectangle " + b.width + "x" + b.height
            + " ending at " + (b.y + b.height) + ", " + card.width + " wide at the bar");
        const region = w.mask?.item ?? null;
        const at = region ? region.mapToItem(w.contentItem, 0, 0) : null;
        probe.verdict(region === probe.hit() && region.width === IslandMetrics.tabWidth && region.height === 24 && at.y === 0
            && Math.abs(at.x + region.width / 2 - w.width / 2) <= 1,
            "its input region is the tab's width and 24 px from the bar's edge, past the drawn " + IslandMetrics.tabHeight + ": "
            + (region ? region.width + "x" + region.height + " at " + at.x + "," + at.y : "none"));
        probe.verdict(s.visible && s.opacity === 1 && s.text === "keyboard_arrow_down" && s.font.family === Appearance.font.family.iconMaterial
            && s.width === IslandMetrics.tabGlyph && s.height === IslandMetrics.tabGlyph && probe.glyphInside()
            && Math.abs(s.x + s.width / 2 - t.width / 2) <= 0.5 && probe.dist(probe.vec(s.color), probe.vec(standIn.barScheme.fg)) <= 1e-4,
            "the glyph is a down chevron (" + s.text + "), whole in the tab at its centre, " + s.width + " px, in the bar's text colour (at "
            + s.x + "," + s.y + " in " + t.width + "x" + t.height + ")");
        probe.verdict(!probe.find(w.contentItem, i => String(i.source ?? "").includes("koompi-symbolic")), "the KOOMPI mark is not in the tab");
        probe.verdict(probe.dist(probe.vec(probe.shape.drawn), probe.vec(standIn.barSurface)) <= 1e-4, "the tab's fill is the bar's surface, colour and alpha ("
            + probe.vec(probe.shape.drawn).map(c => c.toFixed(3)) + " against " + probe.vec(standIn.barSurface).map(c => c.toFixed(3)) + ")");
        const drawn = [];
        probe.walk(w.contentItem, drawn);
        // the shape's fill is the glass it draws (BarGlass), not a thing beside it
        const glass = probe.find(w.contentItem, i => i.objectName === "barGlass");
        const other = drawn.filter(i => i !== s && !probe.find(s, x => x === i) && i !== b && i.color.a > 0 && !(glass && probe.find(glass, x => x === i)));
        probe.verdict(other.length === 0, "the tab draws its shape and the glyph alone: " + (other.map(probe.name).join(", ") || "nothing else"));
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
        probe.tab = probe.named("islandTab");
        probe.verdict(probe.tab !== null && probe.glyph() !== null && probe.hit() !== null && probe.shape !== null, "the tab, its glyph and its input");
        if (!probe.tab || !probe.glyph() || !probe.hit() || !probe.shape)
            return probe.done();
        probe.verdict(probe.find(probe.shape.parent, i => i === probe.tab) !== null,
            "the tab is in the island's card, one shape with it, not a window of its own");
        probe.atRest();
        probe.binds("M");
        const tip = probe.named("islandTabTip");
        probe.verdict(tip.outside === probe.win.tipSurface && tip.anchorEdges === Edges.Bottom,
            "the tab's tip comes out of the island's lower edge, which at rest is the tab's, below it and never over it");
        probe.verdict(/\+M$/.test(probe.tab.chord()), "the tab's chord is the bind's: " + probe.tab.chord());
        probe.binds("I");
        probe.verdict(/\+I$/.test(probe.tab.chord()), "a new bind, a new chord: " + probe.tab.chord());
        probe.rawBinds("K");
        probe.verdict(/\+K$/.test(probe.tab.chord()), "a classic bind's chord: " + probe.tab.chord());
        probe.repoBinds();
        probe.verdict(/^Super\+M$/.test(probe.tab.chord()), "the repo's bind (" + probe.repoBind + ") in words: " + probe.tab.chord());
        const h = probe.hit();
        events.mouseMove(h, h.width / 2, IslandMetrics.tabHeight + 4, -1, Qt.NoButton, Qt.NoModifier);
        probe.verdict(probe.tab.hovered, "a pointer 4 px under the drawn tab is on it: hovered " + probe.tab.hovered);
        events.mouseMove(probe.win.contentItem, 1, 1, -1, Qt.NoButton, Qt.NoModifier);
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
        probe.window = 900;
        probe.capture(probe.outline, () => probe.verdict(probe.click(), "a click on the tab"), () => {
            probe.verdict(island.state === "open" && island.page === island.defaultPage(), "the click opens it on its default page: " + island.state + " " + island.page);
            probe.analyseGrow("open from the tab", true, Appearance.animation.elementMoveEnter.duration);
            const fill = probe.shape.drawn, bar = standIn.barSurface;
            probe.verdict(probe.dist(probe.vec(fill), probe.vec(bar)) <= 1e-4,
                "open and attached, the island's fill is the bar's surface, colour and alpha (" + probe.vec(fill).map(c => c.toFixed(3)) + " against "
                + probe.vec(bar).map(c => c.toFixed(3)) + ")");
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
        probe.window = 500;
        probe.capture(probe.outline, () => probe.verdict(probe.click(), "a second click where the tab was"), () => {
            probe.verdict(island.state === "rest", "the second click closes it: " + island.state);
            probe.analyseGrow("close into the tab", false, Appearance.animation.elementMoveExit.duration);
            const grown = probe.frames[0].v.winH;
            probe.later(600, () => {
                probe.atRest(grown);
                probe.withoutMotion();
            });
        });
    }

    // Reduce Motion: the click opens and closes it with no growing, only a fade
    function withoutMotion() {
        Config.options.appearance.reduceMotion = true;
        probe.later(300, () => {
            probe.window = 600;
            probe.capture(probe.outline, () => probe.click(), () => {
                probe.verdict(island.state === "open", "Reduce Motion: the click opens it: " + island.state);
                probe.analyseFadeOnly("Reduce Motion: open from the tab", true);
                probe.later(600, () => probe.capture(probe.outline, () => probe.click(), () => {
                    probe.verdict(island.state === "rest", "Reduce Motion: a second click closes it: " + island.state);
                    probe.analyseFadeOnly("Reduce Motion: close into the tab", false);
                    Config.options.appearance.reduceMotion = false;
                    probe.later(600, probe.peeking);
                }));
            });
        });
    }

    function peeking() {
        probe.window = 600;
        probe.capture(probe.outline, () => island.peek({ "id": "probe", "icon": "volume_up", "text": "Volume 40%", "progress": 0.4, "duration": 1500 }), () => {
            probe.verdict(island.state === "peek" && (probe.win.mask?.item ?? null) === null, "a peek out of the tab takes no input: " + island.state);
            probe.analyseGrow("a peek grows out of the tab", true, Appearance.animation.elementMoveEnter.duration);
            probe.window = 2200;
            probe.capture(probe.outline, () => {}, () => {
                const frames = probe.frames.map(f => f.v), last = frames[frames.length - 1];
                const one = probe.oneShape("the peek going", frames);
                const back = frames.findIndex((f, i) => i > 0 && (f.bw > frames[i - 1].bw + 0.5 || f.bh > frames[i - 1].bh + 0.5));
                probe.verdict(one && island.state === "rest" && back < 0 && probe.isTab(last) && last.glyph === 1 && probe.win.mask?.item === probe.hit(),
                    "the peek goes back into the tab, one way, and the tab comes back with its glyph and its input: " + island.state + " " + probe.say(last) + ", glyph " + last.glyph);
                probe.later(300, probe.detached);
            });
        });
    }

    // with no bar to hang from the island has no tab, and comes out whole from under the edge and goes back under it
    function detached() {
        GlobalStates.barOpen = false;
        probe.later(900, () => {
            probe.verdict(!probe.tab.visible && (probe.win.mask?.item ?? null) === null && !probe.win.tabbed,
                "detached at rest: no tab, no input, nothing drawn (tab " + probe.tab.visible + ", input " + (probe.win.mask?.item ?? null) + ")");
            probe.window = 900;
            probe.capture(probe.outline, () => island.open(), () => {
                probe.analyseSlide("detached, open", true, Appearance.animation.elementMoveEnter.duration);
                probe.later(600, () => {
                    probe.window = 500;
                    probe.capture(probe.outline, () => island.close(), () => {
                        probe.analyseSlide("detached, close", false, Appearance.animation.elementMoveExit.duration);
                        GlobalStates.barOpen = true;
                        probe.later(900, () => {
                            probe.verdict(probe.win.visible && probe.tab.visible && probe.win.mask?.item === probe.hit(), "attached again: the tab is back, with its input");
                            probe.bottom();
                        });
                    });
                });
            });
        });
    }

    function bottom() {
        Config.options.bar.bottom = true;
        probe.later(900, () => {
            const w = probe.win, card = w.tipSurface, t = probe.tab;
            probe.verdict(t.flipped && w.anchors.bottom && !w.anchors.top && w.margins.bottom === island.edge && Math.abs(card.y + card.height - w.height) <= 0.5
                && w.height >= IslandMetrics.tabHeight + 1 && probe.glyphInside() && probe.glyph().text === "keyboard_arrow_up",
                "a bottom bar: the tab stands on the bar's upper edge, the glyph whole in it and pointing up (" + probe.glyph().text + "; the tab at " + card.y + ", " + card.height + " high, in a window "
                + w.height + " high, margin " + w.margins.bottom + ")");
            Config.options.bar.bottom = false;
            probe.later(900, () => {
                Config.options.island.tab = false;
                probe.later(900, () => {
                    probe.verdict(probe.bare(), "island.tab off: at rest the window is up, empty and taking no input (" + probe.bareSay() + ")");
                    // as it ships: no tab, so the island attached comes out whole from under the bar and goes back
                    probe.noTab(() => {
                        Config.options.island.tab = true;
                        probe.later(900, () => probe.floors(probe.done));
                    });
                });
            });
        });
    }

    // island.tab off, at rest: the window stays shown, so a peek or an open maps no layer, with no tab, no input and the
    // card above its top edge, cut by it
    function bare() {
        const w = island.window, card = w?.tipSurface ?? null;
        return !!w && w.visible && !island.tabShown && !w.tabbed && !probe.tab.visible && (w.mask?.item ?? null) === null && !!card && card.y + card.height <= 0.5;
    }
    function bareSay() {
        const w = island.window, card = w?.tipSurface ?? null;
        return "shown " + w?.visible + ", tab " + island.tabShown + "/" + probe.tab.visible + ", input " + (w?.mask?.item ?? null) + ", card " + (card ? card.y + "+" + card.height : "none");
    }
    // island.tab off, the default, under a bar on top: the open island is the bar's surface grown down, out whole from
    // under the bar's edge and back under it, as detached but with no gap and no morph
    function noTab(then) {
        probe.window = 900;
        probe.capture(probe.outline, () => island.open(), () => {
            const w = island.window;
            probe.verdict(w?.attached === true && w.morph === 0 && !w.tabbed && probe.shape.f > 0,
                "island.tab off, attached: open, the bar's surface on its fillets, no tab (attached " + w?.attached + ", morph " + w?.morph + ", tabbed " + w?.tabbed + ", fillet " + probe.shape.f + ")");
            probe.analyseSlide("island.tab off, attached, open", true, Appearance.animation.elementMoveEnter.duration);
            probe.later(600, () => {
                probe.window = 500;
                probe.capture(probe.outline, () => island.close(), () => {
                    probe.analyseSlide("island.tab off, attached, close", false, Appearance.animation.elementMoveExit.duration);
                    probe.later(300, () => {
                        probe.verdict(island.state === "rest" && probe.bare(), "island.tab off: closed, the window up, empty and taking no input (" + probe.bareSay() + ")");
                        then();
                    });
                });
            });
        });
    }

    // the floor: the theme's own glass over band and split, dark then light
    function floors(then) {
        const cases = [["split", false, false], ["split", false, true], ["band", false, false], ["band", true, false], ["split", true, false]];
        const next = i => {
            if (i >= cases.length) {
                Config.options.appearance.reduceMotion = false;
                return then();
            }
            const [wall, light, reduce] = cases[i];
            if (light && Appearance.m3colors.darkmode)
                probe.light();
            Config.options.appearance.reduceMotion = reduce;
            standIn.wall = probe.work + "/" + wall + ".png";
            standIn.own = true;
            probe.later(900, () => {
                probe.win = island.window;
                probe.shape = probe.find(probe.win.contentItem, i => i.toString().startsWith("BarDropShape_QMLTYPE"));
                probe.floorOpen(wall + (light ? ", light" : ", dark") + (reduce ? ", Reduce Motion" : ""), wall === "split" && !light, reduce, () => next(i + 1));
            });
        };
        next(0);
    }
    function floorRead() {
        const w = island.window;
        return { "bar": standIn.barSurface.a, "fill": probe.shape.drawn.a, "reveal": w?.reveal ?? 0, "bloom": w?.bloom ?? 0,
                 "same": probe.dist(probe.vec(probe.shape.drawn), probe.vec(standIn.barSurface)) <= 1e-4 };
    }
    // a value's move: the frame before it first changes, the frame it lands and stays, and the time between; that is
    // the move's duration and up to a frame either side, so a budget is checked with two frames' grace
    function span(key) {
        const f = probe.frames, end = f[f.length - 1].v[key];
        const from = Math.max(0, f.findIndex(x => Math.abs(x.v[key] - f[0].v[key]) > 1e-4) - 1);
        const land = f.findIndex((x, i) => f.slice(i).every(g => Math.abs(g.v[key] - end) <= 1e-4));
        return { "from": from, "land": land, "ms": land < 0 ? -1 : f[land].t - f[from].t };
    }
    // open: fg and subtext on the worst under the island; `timed`, the rise and the fall against the island's own fade
    function floorOpen(tag, timed, reduce, then) {
        const own = standIn.tint, budget = reduce ? 100 : Appearance.animation.elementMoveFast.duration;
        const fade = reduce ? "bloom" : "reveal";
        probe.window = 600;
        probe.capture(probe.floorRead, () => island.open(), () => {
            const w = island.window, s = w.scheme, h = w.screen.height;
            const tiles = BarTone.under(standIn.wall, island.edge / h, (island.edge + w.bodyHeight) / h);
            const lightText = standIn.barScheme.lightText;
            const worst = lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
            const fill = probe.shape.drawn;
            const under = Qt.rgba(fill.a * fill.r + (1 - fill.a) * worst, fill.a * fill.g + (1 - fill.a) * worst, fill.a * fill.b + (1 - fill.a) * worst, 1);
            console.log("INFO the floor, " + tag + ": the bar's own tint " + own.toFixed(2) + ", drawn at " + standIn.barSurface.a.toFixed(2) + " while the island is out");
            for (const token of ["fg", "subtext"])
                probe.verdict(standIn.barScheme.contrast(s[token], under) >= 4.5, "the floor, " + tag + ": the open island's " + token + " "
                    + standIn.barScheme.contrast(s[token], under).toFixed(2) + ":1 on the wallpaper's worst under it");
            probe.verdict(probe.frames.every(f => f.v.same), "the floor, " + tag + ": the island is the bar's surface on every frame of the open");
            const frame = probe.frameMs();
            if (timed) {
                const bar = probe.span("bar"), surface = probe.span(fade);
                probe.verdict(standIn.barSurface.a > own + 0.01 && bar.ms >= 0 && bar.ms <= budget + 2 * frame && Math.abs(bar.from - surface.from) <= 1
                    && Math.abs(bar.land - surface.land) <= 1, "the floor, " + tag + ": the bar rises " + own.toFixed(2) + " to " + standIn.barSurface.a.toFixed(2)
                    + " in " + bar.ms + " ms (budget " + budget + " and two frames of " + frame + "), frames " + bar.from + ".." + bar.land
                    + ", with the island's " + fade + " on frames " + surface.from + ".." + surface.land);
            }
            probe.later(600, () => probe.capture(probe.floorRead, () => island.close(), () => {
                probe.verdict(probe.frames.every(f => f.v.same || f.v.reveal <= 0), "the floor, " + tag + ": the island is the bar's surface on every frame of the close");
                if (timed) {
                    const bar = probe.span("bar"), surface = probe.span(fade);
                    probe.verdict(Math.abs(standIn.barSurface.a - own) <= 1e-3 && bar.ms >= 0 && bar.ms <= budget + 2 * probe.frameMs()
                        && Math.abs(bar.from - surface.from) <= 1, "the floor, " + tag + ": the bar falls back to " + standIn.barSurface.a.toFixed(2) + " in "
                        + bar.ms + " ms, frames " + bar.from + ".." + bar.land + ", from the frame the island's " + fade + " starts (" + surface.from + ".." + surface.land + ")");
                }
                probe.later(600, then);
            }));
        });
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

    property int ticks: 0
    property bool registered: false
    property bool started: false
    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 640) {
                console.log("FAIL probe timed out");
                Qt.quit();
                return;
            }
            if (probe.started || !Config.ready)
                return;
            if (!probe.registered) {
                if (probe.ticks < 4)
                    return;
                probe.verdict(!island.built, "no bar: nothing built at rest, as before the tab");
                BarTone.measure(probe.work + "/bright.png");
                BarTone.measure(probe.work + "/band.png");
                BarTone.measure(probe.work + "/split.png");
                BarSurface.register(Quickshell.screens[0].name, standIn);
                probe.registered = true;
                return;
            }
            if (BarTone.tones[probe.work + "/bright.png"] === undefined || BarTone.tones[probe.work + "/band.png"] === undefined
                || BarTone.tones[probe.work + "/split.png"] === undefined)
                return;
            if (!island.window?.visible) {
                if (probe.ticks > 40) {
                    probe.verdict(false, "a bar: the island's window is built and shown at rest, as its tab");
                    probe.done();
                }
                return;
            }
            probe.verdict(island.built && island.window.visible && island.state === "rest", "a bar: the island's window is built and shown at rest, as its tab ("
                + island.built + ", shown " + island.window.visible + ", " + island.state + ")");
            probe.win = island.window;
            probe.shape = probe.find(probe.win.contentItem, i => i.toString().startsWith("BarDropShape_QMLTYPE"));
            probe.started = true;
            probe.later(1200, probe.run);
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 175 qs -p "$WORK/shell/probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

# the island's bind as the repo ships it, for the tab's tooltip
island_bind="$(grep -oP 'hl\.bind\("\K[^"]+(?=", hl\.dsp\.global\("quickshell:islandToggle"\))' "$REPO_ROOT/dots/.config/hypr/hyprland/keybinds.lua" | head -1)"
[[ -n "$island_bind" ]] || fail "no quickshell:islandToggle bind in hyprland/keybinds.lua"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_WORK="$WORK" PROBE_ISLAND_BIND="$island_bind" PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 210 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --no-global-shortcuts \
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
(( failed )) || echo "ok   island on the bar: at rest the island is its tab under the bar's centre (one window keeping to no zone from the bar's lower edge, the tab let down from the bar on a fillet each side and round below in the bar's fill, the glyph whole in the bar's text, its input the tab's width and 24 px tall, a tooltip under it that is the bind's chord in words and none with no bind, a click opens and closes), one shape growing from the tab to the face and back on the reveal and for a peek, a fade alone with Reduce Motion, the bar's one fade inside 200 ms (100 with Reduce Motion) at 0.2 alpha or more, the morph on the reveal's role (none with Reduce Motion), Ask's label fade inside 200 ms (100), detached no tab and the card out whole from under the edge, a bottom bar's tab on its upper edge; with island.tab off (the default) nothing at rest and the island attached out whole from under the bar and back; on the bar's floor its fg and subtext 4.5:1 over band and split, dark and light, the floor rising and falling with the reveal"
exit $failed
