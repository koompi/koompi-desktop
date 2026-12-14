#!/usr/bin/env bash
# The island's page switch is one move (design bar-surfaces-2026-12, section 8; the founder, 2026-12-04: "After
# Super + O, then switch to timer example, the animation is glitchy"). The real Island in a headless KWin, on a
# private bus and runtime dir, under a stand-in bar registered in BarSurface, opened on Ask as Super+O does. Every
# ordered pair of its five pages is switched by the page row, and some by the keys, Ctrl+5 among them, with every frame
# sampled. Per switch: the card goes one way from the old page's size to the new one's and its window holds it on
# every frame; each page stays where it is on the screen; a page is cut by the card only as far as it has faded; the
# page row rides the card's lower edge; the size, both pages' fades and the row's marks start on one frame, keep one
# progress and land on one frame inside 200 ms; the fill keeps 0.2 alpha. With Reduce Motion each side of the card
# snaps in one frame and the fades land inside 100 ms. A tip that names no scheme still shows at once on the theme's
# plate. What the island draws (audit finding 9, improvements 1 to 3): no control on an accent plate and no words in
# the accent; the page row is the pages' own glyphs; the timer's two faces are one shape, the stopwatch's time in the
# pomodoro's ring with its laps in tabular figures beside it, the tabs over the middle and the pomodoro centred. Then
# every tooltip the island shows is put up by hovering its control: the hover reaches the control under the card's own
# hover watcher, the tip waits before it shows, and its rectangle lies outside the card and meets no control.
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
mkdir -p "$WORK/shell" "$WORK/xdg/config/koompi" "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}}\n' > "$WORK/xdg/config/koompi/config.json"
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
# nothing may leave the machine: a fetch is written down and refused
for net in curl wget; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> %q\nexit 7\n' "$WORK/net.log" > "$WORK/bin/$net"
done
chmod +x "$WORK/bin/"*
magick -size 640x400 xc:'#ececec' "$WORK/bright.png"
cat > "$WORK/shell/probe.qml" <<'QML'
import Quickshell
import QtQuick
import QtQuick.Controls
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
    property bool trace: Quickshell.env("PROBE_TRACE") === "1"
    property int failures: 0
    property var win: null
    property var shape: null
    property var stack: null
    property var dots: null
    property var body: null
    property var frames: []
    property real t0: 0
    property var trigger: null
    property var finish: null
    property int window: 600

    Island {
        id: island
    }
    TestEvent {
        id: events
    }
    QtObject {
        id: standIn
        readonly property BarScheme barScheme: BarScheme {
            animated: true
            flipped: true
            surfaceTarget: standIn.barSurfaceTarget
        }
        readonly property var barGlass: ({ "flipped": true, "tint": 0.6 })
        readonly property color barSurface: standIn.barScheme.surface
        readonly property color barSurfaceTarget: ColorUtils.applyAlpha(standIn.barScheme.glass, 0.6)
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
    function find(item, test, out) {
        if (!item)
            return;
        if (test(item))
            out.push(item);
        for (let i = 0; i < item.children.length; i++)
            probe.find(item.children[i], test, out);
    }
    function all(test) {
        const out = [];
        probe.find(probe.win.contentItem, test, out);
        return out;
    }
    function one(test) { return probe.all(test)[0] ?? null; }
    function type(item, name) { return item.toString().startsWith(name + "_QMLTYPE") || item.toString().startsWith(name + "("); }
    function seen(item) {
        for (let i = item; i; i = i.parent)
            if (!i.visible || i.opacity <= 0)
                return false;
        return true;
    }
    function slots() { return probe.stack.children.filter(c => c.modelData !== undefined && c.page !== undefined && c.page !== null); }
    function marks() { return probe.dots.children.filter(c => c.modelData !== undefined); }
    // how far a page's mark says "here": the mark's own weight, or the dot's width between a dot and a bar
    function weight(mark) {
        if (mark.weight !== undefined)
            return mark.weight;
        const bars = [];
        probe.find(mark, i => i.radius !== undefined && i.color !== undefined && i.width > 0, bars);
        const w = bars.length ? bars[0].width : 0, lo = IslandMetrics.dot ?? 6, hi = IslandMetrics.dotBar ?? 16;
        return (w - lo) / (hi - lo);
    }
    function mark(id) { return probe.marks().find(m => m.modelData.id === id) ?? null; }

    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            probe.frames.push({ "t": Date.now(), "v": probe.read() });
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
    function capture(go, then) {
        probe.frames = [];
        probe.trigger = go;
        probe.finish = then;
        sampler.running = true;
    }

    // what is drawn: the card, its window, each page where it is and how opaque, the page row, the fill's alpha
    function read() {
        const w = probe.win, card = probe.shape.parent;
        const v = { "bw": w.bodyWidth, "bh": w.bodyHeight, "ww": w.width, "wh": w.height, "cw": probe.shape.implicitWidth, "ch": card.height,
                    "cx": card.x, "cy": card.y, "fill": probe.shape.drawn.a, "pages": {}, "marks": {} };
        for (const s of probe.slots()) {
            const pg = s.page, r = pg.mapToItem(probe.body, 0, 0), a = pg.mapToItem(w.contentItem, 0, 0);
            v.pages[s.modelData.id] = { "o": probe.seen(s) ? s.opacity : 0, "x": r.x, "y": r.y, "w": pg.width, "h": pg.height,
                                        "sx": a.x - w.width / 2, "sy": a.y };
        }
        const d = probe.dots, dr = d.mapToItem(probe.body, 0, 0);
        v.dots = { "y": dr.y, "h": d.height, "shown": probe.seen(d) };
        for (const m of probe.marks())
            v.marks[m.modelData.id] = probe.weight(m);
        return v;
    }

    function frameMs() {
        const gaps = probe.frames.slice(1).map((f, i) => f.t - probe.frames[i].t).sort((a, b) => a - b);
        return gaps[Math.floor(gaps.length / 2)];
    }
    function series(from, to) {
        const f = probe.frames.map(x => x.v), first = f[0], last = f[f.length - 1];
        const out = {};
        const size = v => Math.hypot(v.bw - first.bw, v.bh - first.bh) / Math.max(1e-9, Math.hypot(last.bw - first.bw, last.bh - first.bh));
        if (Math.hypot(last.bw - first.bw, last.bh - first.bh) >= 1)
            out["size"] = f.map(size);
        const norm = (get, a, b) => Math.abs(b - a) < 0.02 ? null : f.map(v => (get(v) - a) / (b - a));
        const add = (name, get) => {
            const s = norm(get, get(first), get(last));
            if (s)
                out[name] = s;
        };
        add("fade out " + from, v => v.pages[from]?.o ?? 0);
        add("fade in " + to, v => v.pages[to]?.o ?? 0);
        add("mark " + from, v => v.marks[from] ?? 0);
        add("mark " + to, v => v.marks[to] ?? 0);
        return out;
    }
    function firstMove(s) { return s.findIndex(p => p > 0.02); }
    function landed(s) { return s.findIndex((p, i) => s.slice(i).every(q => Math.abs(q - 1) <= 0.002)); }

    function analyse(label, from, to, reduce) {
        const f = probe.frames.map(x => x.v), first = f[0], last = f[f.length - 1], frame = probe.frameMs();
        const pad = IslandMetrics.padding;
        probe.verdict(island.page === to && (last.pages[to]?.o ?? 0) >= 0.999 && (last.pages[from]?.o ?? 1) <= 0.001,
            label + ": ends on " + island.page + " (" + to + " at " + (last.pages[to]?.o ?? -1).toFixed(3) + ", " + from + " at " + (last.pages[from]?.o ?? -1).toFixed(3) + ")");
        const dw = last.bw - first.bw, dh = last.bh - first.bh;
        const back = f.findIndex((v, i) => i > 0 && ((v.bw - f[i - 1].bw) * dw < -0.25 || (v.bh - f[i - 1].bh) * dh < -0.25));
        probe.verdict(back < 0, label + ": the card goes one way, " + first.bw.toFixed(0) + "x" + first.bh.toFixed(0) + " to " + last.bw.toFixed(0) + "x"
            + last.bh.toFixed(0) + (back < 0 ? "" : ", not at frame " + back));
        const cut = f.findIndex(v => v.cw > v.ww + 0.5 || v.cy + v.ch > v.wh + 0.5 || v.cx < -0.5);
        probe.verdict(cut < 0, label + ": its window holds the card on every frame" + (cut < 0 ? "" : ", not at frame " + cut + " (card "
            + f[cut].cw.toFixed(0) + "x" + f[cut].ch.toFixed(0) + " at " + f[cut].cx + "," + f[cut].cy + " in " + f[cut].ww + "x" + f[cut].wh + ")"));
        // each page where it is drawn at rest: the old one where it was, the new one where it lands
        const still = [];
        for (const [id, at] of [[from, first], [to, last]]) {
            const home = at.pages[id];
            f.forEach((v, i) => {
                const p = v.pages[id];
                if (home && p && p.o > 0.01 && (Math.abs(p.sx - home.sx) > 1 || Math.abs(p.sy - home.sy) > 1))
                    still.push(id + " at frame " + i + " moved " + (p.sx - home.sx).toFixed(1) + "," + (p.sy - home.sy).toFixed(1));
            });
        }
        probe.verdict(still.length === 0, label + ": each page stays where it is on the screen" + (still.length ? "; " + still.slice(0, 4).join("; ") : ""));
        // the card uncovers the new page and covers the old one: what it cuts off is no more than the page has faded
        const cuts = [];
        f.forEach((v, i) => {
            const floor = v.dots.shown ? Math.min(v.bh, v.dots.y) : v.bh;
            for (const id of [from, to]) {
                const p = v.pages[id];
                if (!p || p.o <= 0.01)
                    continue;
                const across = Math.max(0, -p.x) + Math.max(0, p.x + p.w - v.bw), down = Math.max(0, -p.y) + Math.max(0, p.y + p.h - floor);
                if (across > (1 - p.o) * Math.abs(dw) + 1 || down > (1 - p.o) * Math.abs(dh) + 1)
                    cuts.push(id + " at frame " + i + " cut " + across.toFixed(0) + " across, " + down.toFixed(0) + " down at " + p.o.toFixed(2));
            }
        });
        probe.verdict(cuts.length === 0, label + ": the card cuts a page only as far as it has faded" + (cuts.length ? "; " + cuts.slice(0, 4).join("; ") : ""));
        const rides = f.findIndex(v => v.dots.shown && Math.abs(v.dots.y + v.dots.h - (v.bh - pad)) > 1);
        probe.verdict(rides < 0, label + ": the page row rides the card's lower edge" + (rides < 0 ? "" : ", not at frame " + rides + " (row ends "
            + (f[rides].dots.y + f[rides].dots.h).toFixed(0) + ", card " + f[rides].bh.toFixed(0) + ")"));
        const floor = Math.min(...f.map(v => v.fill));
        probe.verdict(floor >= 0.2, label + ": the fill keeps " + floor.toFixed(3) + " alpha, 0.2 or more");

        const s = probe.series(from, to), names = Object.keys(s);
        const fades = names.filter(n => n !== "size");
        const together = reduce ? fades : names;
        const starts = together.map(n => probe.firstMove(s[n])), lands = together.map(n => probe.landed(s[n]));
        probe.verdict(together.length >= 3 && starts.every(x => x === starts[0]) && lands.every(x => x === lands[0]),
            label + ": " + together.join(", ") + " start on one frame and land on one ("
            + together.map((n, i) => n + " " + starts[i] + ".." + lands[i]).join("; ") + ")");
        let worst = 0, at = "";
        for (let i = 0; i < f.length; i++)
            for (const a of together)
                for (const b of together)
                    if (Math.abs(s[a][i] - s[b][i]) > worst) {
                        worst = Math.abs(s[a][i] - s[b][i]);
                        at = a + " " + s[a][i].toFixed(3) + " against " + b + " " + s[b][i].toFixed(3) + " at frame " + i;
                    }
        probe.verdict(worst <= 0.05, label + ": one progress, the widest gap " + worst.toFixed(3) + (at ? " (" + at + ")" : ""));
        // with reduce motion a side snaps: a growing one before the fades, a shrinking one after, so neither cuts a page
        if (reduce)
            for (const [side, d, get] of [["width", dw, v => v.bw], ["height", dh, v => v.bh]]) {
                if (Math.abs(d) < 1)
                    continue;
                const t = f.map(v => (get(v) - get(first)) / d), a = probe.firstMove(t), b = probe.landed(t);
                probe.verdict(a === b, label + ": the " + side + " takes no frame (" + a + ".." + b + ")");
            }
        const lastStill = Math.max(0, Math.min(...together.map(n => probe.firstMove(s[n]))) - 1);
        const settle = Math.max(...names.map(n => probe.landed(s[n])));
        const budget = reduce ? Appearance.animation.elementMoveFast.duration : 200;
        const waited = probe.frames[lastStill].t - probe.t0, took = settle < 0 ? -1 : probe.frames[settle].t - probe.frames[lastStill].t;
        if (waited > 2 * frame)
            console.log("INFO " + label + ": the switch began " + waited + " ms after it was asked");
        probe.verdict(took >= 0 && took <= budget + frame, label + ": landed " + took + " ms after its last still frame, budget " + budget + " ms and one frame (" + frame + " ms)");
        if (probe.trace || probe.failures > probe.reported) {
            probe.reported = probe.failures;
            console.log("TRACE " + label + " | " + probe.frames.map((x, i) => {
                const v = x.v, p = v.pages[from], q = v.pages[to];
                return i + ":" + (x.t - probe.t0) + "ms " + v.bw.toFixed(1) + "x" + v.bh.toFixed(1) + " win " + v.ww + "x" + v.wh
                    + " " + from + "@" + (p ? p.o.toFixed(2) + "(" + p.sx.toFixed(0) + "," + p.x.toFixed(0) + ")" : "-")
                    + " " + to + "@" + (q ? q.o.toFixed(2) + "(" + q.sx.toFixed(0) + "," + q.x.toFixed(0) + ")" : "-")
                    + " row " + (v.dots.y + v.dots.h).toFixed(0) + " m " + (v.marks[from] ?? 0).toFixed(2) + "/" + (v.marks[to] ?? 0).toFixed(2);
            }).join("  "));
        }
    }
    property int reported: 0
    property int tipsTried: 0

    function byRow(id) {
        const m = probe.mark(id);
        probe.verdict(m !== null, "the page row has " + id);
        if (m)
            events.mouseClick(m, m.width / 2, m.height / 2, Qt.LeftButton, Qt.NoModifier, -1);
    }
    function byKey(back) {
        probe.win.handleKey({ "key": back ? Qt.Key_Backtab : Qt.Key_Tab, "modifiers": Qt.ControlModifier | (back ? Qt.ShiftModifier : 0), "accepted": false });
    }
    // to `from` unwatched, then to `to` watched
    function step(label, from, to, go, reduce, next) {
        // set before the unwatched switch: the config write is a slow frame of its own
        Config.options.appearance.reduceMotion = reduce;
        if (island.page !== from)
            island.switchTo(from);
        probe.later(700, () => {
            probe.window = 600;
            probe.capture(go, () => {
                probe.analyse(label, from, to, reduce);
                probe.later(200, next);
            });
        });
    }
    function chain(list, i, then) {
        if (i >= list.length)
            return then();
        const c = list[i];
        probe.step(c[0], c[1], c[2], c[3], c[4], () => probe.chain(list, i + 1, then));
    }

    // Ctrl and a digit: the page row's mark at that place
    function byNumber(n) {
        probe.win.handleKey({ "key": Qt.Key_0 + n, "modifiers": Qt.ControlModifier, "accepted": false });
    }

    function switches() {
        const ids = island.window.availablePages();
        probe.verdict(ids.join(" ") === "media day timer ask translate", "five pages to switch between: " + ids.join(" "));
        const list = [["Ask to Timer by Ctrl+Shift+Tab", "ask", "timer", () => probe.byKey(true), false],
                      ["Timer to Ask by Ctrl+Tab", "timer", "ask", () => probe.byKey(false), false],
                      ["Ask to Now Playing by Ctrl+1", "ask", "media", () => probe.byNumber(1), false],
                      ["Now Playing to Timer by Ctrl+3", "media", "timer", () => probe.byNumber(3), false],
                      ["Timer to Ask by Ctrl+4", "timer", "ask", () => probe.byNumber(4), false],
                      ["Ask to Translate by Ctrl+5", "ask", "translate", () => probe.byNumber(5), false],
                      ["Translate to Now Playing by Ctrl+Tab, round the end", "translate", "media", () => probe.byKey(false), false]];
        for (const reduce of [false, true])
            for (const a of ids)
                for (const b of ids)
                    if (a !== b)
                        list.push([(reduce ? "Reduce Motion: " : "") + a + " to " + b + " by the page row", a, b, () => probe.byRow(b), reduce]);
        probe.chain(list, 0, () => {
            Config.options.appearance.reduceMotion = false;
            probe.later(600, () => probe.defaults(() => probe.looks(probe.tips)));
        });
    }

    function named(name) { return probe.all(i => i.objectName === name)[0] ?? null; }
    function nameOf(i) { return i.objectName || i.label || i.modelData?.title || i.toString().replace(/\(0x.*$/, ""); }
    // no plate on the accent; the page row is the pages' own glyphs
    function looks(next) {
        const target = probe.win.scheme.target;
        const plates = probe.all(i => i.colBackground !== undefined && i.colRipple !== undefined);
        const loud = plates.filter(i => [i.colBackground, i.colBackgroundHover].some(c => Qt.colorEqual(c, target.accent) || Qt.colorEqual(c, target.accentHover)));
        probe.verdict(plates.length > 0 && loud.length === 0, "no control in the island sits on an accent plate (" + plates.length + " looked at"
            + (loud.length ? "; on the accent: " + loud.map(probe.nameOf).join(", ") : "") + ")");
        const marks = probe.marks(), glyphs = marks.map(m => m.contentItem?.text ?? "");
        probe.verdict(marks.length === 5 && marks.every((m, i) => m.modelData.icon && glyphs[i] === m.modelData.icon),
            "the page row is the pages' own glyphs: " + glyphs.join(" "));
        island.switchTo("timer");
        probe.later(700, () => probe.timerLooks(next));
    }
    // the timer's two faces are one shape: a ring of one size in one place, the page one size; laps in tabular
    // figures beside the time; the tabs over the face's middle and the pomodoro as wide on the right as the left
    function timerLooks(next) {
        const page = probe.slots().find(s => s.modelData.id === "timer")?.page ?? null;
        if (!page)
            return next();
        const at = i => i.mapToItem(page, 0, 0);
        const ring = probe.named("timer-ring"), toggle = probe.named("timer-pomodoro-toggle"), tabs = probe.named("timer-tab-0")?.parent ?? null;
        const column = toggle?.parent?.parent ?? null;
        const pomodoro = { "w": page.implicitWidth, "h": page.implicitHeight, "ring": ring ? Qt.rect(at(ring).x, at(ring).y, ring.width, ring.height) : null };
        const left = ring ? at(ring).x : -1, right = column ? page.width - at(column).x - column.width : -1;
        probe.verdict(ring !== null && column !== null && Math.abs(left - right) <= 2,
            "the pomodoro sits in the middle of its page: " + left.toFixed(0) + " px left of the ring, " + right.toFixed(0) + " right of its text");
        const mid = tabs ? at(tabs).x + tabs.width / 2 : -1;
        probe.verdict(tabs !== null && Math.abs(mid - page.width / 2) <= 1, "the timer's tabs are over its middle: " + mid.toFixed(0) + " of " + page.width.toFixed(0));
        TimerService.stopwatchReset();
        TimerService.toggleStopwatch();
        probe.later(300, () => TimerService.stopwatchRecordLap());
        probe.later(600, () => TimerService.stopwatchRecordLap());
        probe.later(800, () => {
            TimerService.toggleStopwatch();
            page.stopwatch = true;
        });
        probe.later(1300, () => {
            const sring = probe.named("timer-stopwatch-ring"), stoggle = probe.named("timer-stopwatch-toggle");
            const r = sring ? Qt.rect(at(sring).x, at(sring).y, sring.width, sring.height) : null, p = pomodoro.ring;
            probe.verdict(r !== null && p !== null && Math.abs(r.x - p.x) <= 1 && Math.abs(r.y - p.y) <= 1 && Math.abs(r.width - p.width) <= 1 && Math.abs(r.height - p.height) <= 1,
                "the stopwatch's time is in the pomodoro's ring, in its place" + (r && p ? " (" + [r.x, r.y, r.width, r.height].map(v => v.toFixed(0)).join(",") + " against "
                + [p.x, p.y, p.width, p.height].map(v => v.toFixed(0)).join(",") + ")" : ""));
            probe.verdict(Math.abs(page.implicitWidth - pomodoro.w) <= 0.5 && Math.abs(page.implicitHeight - pomodoro.h) <= 0.5,
                "switching the timer's face does not resize the page: " + pomodoro.w.toFixed(0) + "x" + pomodoro.h.toFixed(0) + " and " + page.implicitWidth.toFixed(0) + "x" + page.implicitHeight.toFixed(0));
            const times = probe.all(i => probe.seen(i) && typeof i.text === "string" && /^\+?\d\d:\d\d\.\d\d$/.test(i.text) && i.font !== undefined);
            const plain = times.filter(t => t.font.features?.tnum !== 1);
            probe.verdict(times.length >= 5 && plain.length === 0, "the stopwatch's " + times.length + " times are in tabular figures" + (plain.length ? "; not: " + plain.map(t => t.text).join(", ") : ""));
            const laps = times.filter(t => t.objectName !== "timer-stopwatch-time"), outside = r === null ? laps : laps.filter(t => at(t).y < r.y - 1 || at(t).x < r.x + r.width);
            const low = stoggle && r ? at(stoggle).y + stoggle.height - (r.y + r.height) : 1e9;
            probe.verdict(r !== null && laps.length >= 4 && outside.length === 0 && low <= 1,
                "the laps and the buttons sit beside the ring, inside its height (" + outside.length + " laps outside, buttons end " + low.toFixed(0) + " px past the ring)");
            TimerService.stopwatchReset();
            page.stopwatch = false;
            probe.later(300, next);
        });
    }

    // a tip that names no scheme, as every one outside the island does, is as it was: up at once, the theme's plate
    function defaults(next) {
        const host = Qt.createQmlObject("import QtQuick; import QtQuick.Controls; AbstractButton { x: 1; y: 1; width: 40; height: 20; hoverEnabled: true }", probe.win.contentItem);
        const tip = Qt.createQmlObject("import qs.modules.common.widgets; PopupToolTip { text: \"plain\" }", host);
        events.mouseMove(host, 20, 10, -1, Qt.NoButton, Qt.NoModifier);
        probe.later(100, () => {
            const plate = tip.contentItem?.children[0] ?? null, ink = plate?.children[0] ?? null;
            probe.verdict(probe.shownTip(tip) && plate !== null && ink !== null && Qt.colorEqual(plate.color, Appearance.colors.colTooltip)
                && Qt.colorEqual(ink.color, Appearance.colors.colOnTooltip),
                "a tip with no scheme is as before: up within 100 ms, " + plate?.color + " under " + ink?.color);
            events.mouseMove(probe.win.contentItem, 300, 300, -1, Qt.NoButton, Qt.NoModifier);
            tip.destroy();
            host.destroy();
            probe.later(300, next);
        });
    }

    // every tooltip the island shows, put up by hovering its control
    function tips() {
        const pages = ["timer", "day", "media", "ask", "translate"];
        const visit = i => {
            if (i >= pages.length) {
                probe.verdict(probe.tipsTried > 0, "tips put up and measured: " + probe.tipsTried);
                return probe.done();
            }
            island.switchTo(pages[i]);
            probe.later(700, () => probe.tipsOn(pages[i], () => visit(i + 1)));
        };
        visit(0);
    }
    function controls() {
        return probe.all(i => probe.seen(i) && i.width > 0 && i.height > 0 && ((i.pressed !== undefined && i.hovered !== undefined) || i.cursorPosition !== undefined));
    }
    function rectOf(item, x, y, w, h) {
        const p = item.mapToItem(probe.win.contentItem, x, y);
        return { "x": p.x, "y": p.y, "w": w, "h": h };
    }
    function meets(a, b) { return a.x < b.x + b.w - 0.5 && b.x < a.x + a.w - 0.5 && a.y < b.y + b.h - 0.5 && b.y < a.y + a.h - 0.5; }
    // where a tip is: an in-window tooltip's own box; a popup's from its anchor, as the positioner places it
    function inWindow(tip) { return tip.delay !== undefined && tip.timeout !== undefined; }
    function tipRect(tip) {
        if (probe.inWindow(tip)) {
            const c = tip.contentItem;
            return c ? probe.rectOf(c, 0, 0, c.width, c.height) : null;
        }
        const pop = tip.children.find(c => c.item !== undefined)?.item ?? null;
        if (!pop)
            return null;
        const a = pop.anchor, item = a.item, r = a.rect;
        const box = probe.rectOf(item, r.x, r.y, r.width > 0 ? r.width : item.width, r.height > 0 ? r.height : item.height);
        const w = pop.implicitWidth, h = pop.implicitHeight, e = a.edges, g = a.gravity;
        const ax = (e & Edges.Left) ? box.x : (e & Edges.Right) ? box.x + box.w : box.x + box.w / 2;
        const ay = (e & Edges.Top) ? box.y : (e & Edges.Bottom) ? box.y + box.h : box.y + box.h / 2;
        const x = (g & Edges.Left) ? ax - w : (g & Edges.Right) ? ax : ax - w / 2;
        const y = (g & Edges.Top) ? ay - h : (g & Edges.Bottom) ? ay : ay - h / 2;
        return { "x": x, "y": y, "w": w, "h": h };
    }
    function shownTip(tip) {
        if (probe.inWindow(tip))
            return tip.visible && tip.opened && (tip.contentItem?.height ?? 0) > 0;
        return tip.children.some(c => c.item !== undefined && c.item !== null);
    }
    function tipsOn(page, next) {
        // words are fg or subtext: the accent is for a graphic that is on, and a glyph counts as one
        const words = probe.all(i => probe.seen(i) && typeof i.text === "string" && i.text.trim().length > 0 && i.color !== undefined && i.font !== undefined && i.iconSize === undefined);
        const loud = words.filter(t => Qt.colorEqual(t.color, probe.win.scheme.accent));
        probe.verdict(words.length > 0 && loud.length === 0, page + ": no words in the accent (" + words.length + " looked at" + (loud.length ? "; " + loud.map(t => t.text).join(", ") : "") + ")");
        // an in-window tooltip is a Popup, so it is among its item's resources, not its children
        // a PopupToolTip or a type made from one (IslandTip): an anchored popup with a visible condition
        const tips = probe.all(i => i.alternativeVisibleCondition !== undefined && i.anchorEdges !== undefined);
        probe.all(i => true).forEach(i => (i.resources ?? []).forEach(r => {
            if (r && probe.inWindow(r))
                tips.push(r);
        }));
        // a tip with no words never shows: its control's glyph or label says it, and it has a name instead
        const hosts = tips.filter(t => (t.text ?? "").length > 0).map(t => t.parent).filter(h => probe.seen(h) && h.width > 0);
        const visit = i => {
            if (i >= hosts.length)
                return next();
            const host = hosts[i], tip = tips.find(t => t.parent === host);
            const label = page + ": the tip of " + (host.tip || host.modelData?.title || host.objectName || host.toString().replace(/\(0x.*$/, ""));
            events.mouseMove(host, host.width / 2, host.height / 2, -1, Qt.NoButton, Qt.NoModifier);
            probe.later(100, () => {
                // the pointer must reach a control inside the card; where it does not, the tip is still asked for as
                // the hover would, so where it lands and how long it waits are measured all the same
                probe.verdict(host.hovered === true, label + ": the pointer over its control hovers it");
                if (host.hovered !== true) {
                    const lit = probe.all(c => c.hovered === true).map(c => c.objectName || c.toString().replace(/\(0x.*$/, ""));
                    // whether the card's hover watcher (the z 100 layer over the card) is what stops it
                    const veil = probe.shape.parent.children.find(c => c.z === 100) ?? null;
                    let under = "-";
                    if (veil) {
                        veil.visible = false;
                        events.mouseMove(host, host.width / 2 + 1, host.height / 2, -1, Qt.NoButton, Qt.NoModifier);
                        under = String(host.hovered);
                        veil.visible = true;
                    }
                    console.log("INFO " + label + ": the move did not hover it (hovered: " + (lit.join(", ") || "nothing") + "; window " + island.windowHovered
                        + "; with the card's hover layer hidden: " + under + "); asked for by its condition");
                    tip.alternativeVisibleCondition = true;
                }
                const early = probe.shownTip(tip);
                probe.later(800, () => {
                    const up = probe.shownTip(tip), r = up ? probe.tipRect(tip) : null;
                    if (up && r) {
                        probe.tipsTried++;
                        const card = probe.rectOf(probe.shape, 0, 0, probe.shape.width, probe.shape.height);
                        const hit = probe.controls().filter(c => probe.meets(r, probe.rectOf(c, 0, 0, c.width, c.height)));
                        probe.verdict(!early, label + " waits before it shows");
                        probe.verdict(!probe.meets(r, card) && hit.length === 0, label + " lies outside the card and meets no control (tip at "
                            + r.x.toFixed(0) + "," + r.y.toFixed(0) + " " + r.w.toFixed(0) + "x" + r.h.toFixed(0) + ", card " + card.x.toFixed(0) + "," + card.y.toFixed(0) + " "
                            + card.w.toFixed(0) + "x" + card.h.toFixed(0) + (hit.length ? "; meets " + hit.map(c => c.tip || c.label || c.text || c.modelData?.title || c.toString().replace(/\(0x.*$/, "")).join(", ") : "") + ")");
                    } else {
                        console.log("INFO " + label + ": no tip up (" + (tip.text ?? "") + "; hovered " + host.hovered + " of " + host.hoverEnabled + ", shown " + tip.internalVisibleCondition + ")");
                    }
                    tip.alternativeVisibleCondition = false;
                    events.mouseMove(probe.win.contentItem, 1, 1, -1, Qt.NoButton, Qt.NoModifier);
                    probe.later(300, () => visit(i + 1));
                });
            });
        };
        visit(0);
    }

    function run() {
        probe.shape = probe.one(i => probe.type(i, "BarDropShape"));
        probe.stack = probe.one(i => probe.type(i, "IslandPageStack"));
        probe.dots = probe.one(i => probe.type(i, "IslandPageDots"));
        const content = probe.one(i => i.objectName === "islandContent");
        probe.body = content?.parent ?? null;
        probe.verdict(probe.shape && probe.stack && probe.dots && probe.body, "the island's shape, its pages and its page row");
        if (!probe.shape || !probe.stack || !probe.dots || !probe.body)
            return probe.done();
        probe.switches();
    }

    property int ticks: 0
    property bool registered: false
    property bool opened: false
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
            if (probe.opened || !Config.ready)
                return;
            if (!probe.registered) {
                if (probe.ticks < 4)
                    return;
                BarTone.measure(probe.work + "/bright.png");
                BarSurface.register(Quickshell.screens[0].name, standIn);
                probe.registered = true;
                return;
            }
            if (BarTone.tones[probe.work + "/bright.png"] === undefined || !island.window)
                return;
            probe.opened = true;
            probe.win = island.window;
            // Super+O
            island.togglePage("ask", "", null);
            probe.later(2000, probe.run);
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
timeout 190 qs -p "$WORK/shell/probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_WORK="$WORK" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 220 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|INFO|TRACE|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE 0" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | grep -vE '^ DEBUG qml: (PASS|INFO|TRACE)' | tail -30 >&2
    fail "the island's page switch is not one move, a tip covers a control, or the island draws what finding 9 rules out"
fi
if errors="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|Unable to assign|is not a type' <<< "$out" | grep -E 'island/|probe\.qml|widgets/')"; then
    echo "$errors" >&2
    fail "the island logged a binding loop or a script error"
fi
if [[ -s "$WORK/net.log" ]] && grep -vqE '(^|[^0-9.])127\.0\.0\.1' "$WORK/net.log"; then
    fail "something asked the network: $(tr '\n' ' ' < "$WORK/net.log")"
fi
(( failed )) || echo "ok   island page switch: every pair both ways, by the page row and the keys, one move on one progress inside 200 ms (each side a snap and the fades inside 100 with Reduce Motion), nothing cut or moved, the row on the card's edge, 0.2 alpha; a tip with no scheme as before; no accent plate or words, the row the pages' glyphs, the timer one shape with tabular laps; the pointer reaches the card's controls, and every island tip waits and lies outside the card, on no control"
exit $failed
