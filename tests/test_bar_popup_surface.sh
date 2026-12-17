#!/usr/bin/env bash
# A bar popup is cut from the bar (design bar-surfaces-2026-12; audit-bar-hung findings 1, 4 and 5; job L).
# Static: StyledPopup is a quickshell:barMenu layer (blurred from 0.2 alpha) with no shadow, filled from BarCutFill,
# edged with the scheme's separator, and puts the scheme on its window as the bar does; the popups, their rows,
# WorkspaceHelp and VerticalMedia's popup name no theme colour, set a colour on every text and glyph, ease no colour
# of their own and hand every DialogButton the scheme's target colours; WorkspaceHelp is a StyledPopup. The scans
# run on a fixture first, so a scan that finds nothing has been seen to find something.
# Runtime: the real Bar in a headless KWin, on a private bus and runtime dir, Hyprland's state faked, over a bright
# and a dark flat wallpaper it measures itself. The updates popup (pinned, with KOOMPI_UPDATES_FORCE) opens; the
# clock and the battery have no popups now. In dark and in light mode, over the bar's own glass, its flipped glass and solid: the
# card is the bar's fill, every coloured thing in it is the fill or a token of the bar's scheme, and every text and
# glyph holds 4.5:1 on the card over the wallpaper (solid: over white and over black). Every frame of the bar going
# glass to solid, back, and both tone flips, with it open: the card, its edge, text and buttons start and land
# on the bar background's frames, on its one progress, at rest in 200 ms (100 with Reduce Motion), the cards at 0.2
# alpha or more. Opening a card: its glass is there from its first frame and the rows are in 200 ms after their fade
# starts, not before the call and with a stall of the shell counted as one frame (100 and no scale with Reduce Motion).
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
BAR="$SHELL_ROOT/modules/koompi/bar"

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
}
QML
got="$(uncoloured "$FIX/Bad.qml" | sed "s#^$FIX/##" | tr '\n' ' ')"
[[ "$got" == "Bad.qml:3 Bad.qml:7 " ]] || fail "the colour scan on its fixture: want Bad.qml:3 Bad.qml:7, got '$got'"
got="$(tokens "$FIX" | sed "s#^$FIX/##" | tr '\n' ' ')"
[[ "$got" == "Bad.qml:10:Appearance.colors.colOnLayer0 " ]] || fail "the token scan on its fixture: want one colOnLayer0, got '$got'"
rm -rf "$FIX"

# VerticalMedia's own glyphs are drawn on the vertical bar; its popup is the part read here
SCRATCH="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap 'rm -rf "$SCRATCH"' EXIT
awk '/Bar\.StyledPopup \{/ { on = 1 } on' "$SHELL_ROOT/modules/koompi/verticalBar/VerticalMedia.qml" > "$SCRATCH/VerticalMediaPopup.qml"
[[ -s "$SCRATCH/VerticalMediaPopup.qml" ]] || fail "VerticalMedia.qml has no Bar.StyledPopup block to read"
files=("$BAR"/{StyledPopup,StyledPopupHeaderRow,StyledPopupValueRow,UpdatesPopup,ResourcesPopup,WorkspaceHelp}.qml "$SCRATCH/VerticalMediaPopup.qml")
left="$(tokens "${files[@]}" | sed "s#^$SHELL_ROOT/##; s#^$SCRATCH/##")"
[[ -z "$left" ]] || fail "theme colours on a bar popup: $(tr '\n' ' ' <<< "$left")"
bare="$(uncoloured "${files[@]}" | sed "s#^$SHELL_ROOT/##; s#^$SCRATCH/##")"
[[ -z "$bare" ]] || fail "text or glyphs on a bar popup with no colour of their own: $(tr '\n' ' ' <<< "$bare")"
eased="$(grep -n 'Behavior on color' "${files[@]}")"
[[ -z "$eased" ]] || fail "a bar popup eases a colour of its own: $eased"
buttons="$(grep -c 'DialogButton {' "${files[@]}" | awk -F: '{ n += $NF } END { print n }')"
for prop in colEnabled colBackground colBackgroundHover colRipple; do
    n="$(grep -cE "^[[:space:]]*$prop: root\.(scheme\.target\.[a-zA-Z]+|actionHover)$" "${files[@]}" | awk -F: '{ n += $NF } END { print n }')"
    (( n == buttons )) || fail "$prop is the scheme's target colour on $n of the popups' $buttons DialogButtons"
done
popup="$BAR/StyledPopup.qml"
for want in 'WlrLayershell.namespace: "quickshell:barMenu"' 'color: cut.color' 'border.color: root.scheme.separator' 'BarGlassCard {' \
            'readonly property BarScheme barScheme: root.scheme' 'BarCutFill {'; do
    grep -qF -- "$want" "$popup" || fail "StyledPopup is not cut from the bar: no '$want'"
done
grep -q 'Shadow' "$popup" "$BAR/WorkspaceHelp.qml" && fail "a bar popup draws a shadow; the bar's menus have none and glass shows it through"
grep -qE '^StyledPopup \{' "$BAR/WorkspaceHelp.qml" || fail "WorkspaceHelp is its own copy of the card, not a StyledPopup"
grep -qF 'match = { namespace = "quickshell:barMenu" }, blur = false' "$REPO_ROOT/dots/.config/hypr/hyprland/rules.lua" \
    || fail "rules.lua lets Hyprland blur quickshell:barMenu, whose glass the popups draw (BarGlassCard)"
(( failed )) || echo "ok   static: the popups are barMenu layers with no shadow, BarCutFill's fill and the scheme's edge; no theme colour, every text and glyph coloured, no eased colour, every button on the scheme (the scans find what they should on a fixture first)"

for tool in qs kwin_wayland dbus-run-session magick jq; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit $failed; }
done

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap 'rm -rf "$SCRATCH"; (( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config/koompi" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo '{"windows": {"workspaceHelp": false}}' > "$WORK/xdg/config/koompi/config.json"
# a daemon that stays up and says nothing: one that exits has ShellServices clear the faked state
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"
magick -size 640x400 xc:'#ececec' "$WORK/bright.png"
magick -size 640x400 xc:'#1c1c1c' "$WORK/dark.png"

cat > "$WORK/shell/popup_probe.qml" <<'QML'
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
    property var updates: null
    property string wall: "bright"
    property var still: []
    property var tracked: []
    property var frames: []
    property real t0: 0
    property var trigger: null
    property var finish: null
    property var reader: null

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
    function setWall(name) {
        probe.wall = name;
        Config.options.background.wallpaperPath = probe.work + "/" + name + ".png";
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
    function walk(item, out) {
        // the glass a card draws under itself (BarGlass) is its fill, not a thing coloured in it
        if (!item || !item.visible || item.opacity === 0 || item.objectName === "barGlass")
            return;
        const c = item.color;
        if (c !== undefined && c !== null && c.r !== undefined && item.width > 0 && item.height > 0)
            out.push(item);
        for (let i = 0; i < item.children.length; i++)
            probe.walk(item.children[i], out);
    }
    function find(item, test) {
        if (!item)
            return null;
        if (test(item))
            return item;
        const list = item.data ?? item.children ?? [];
        for (let i = 0; i < list.length; i++) {
            const found = probe.find(list[i], test);
            if (found)
                return found;
        }
        return null;
    }
    function name(item) {
        return item.toString().replace(/\(0x[0-9a-f]+.*$/, "").replace(/_QMLTYPE_[0-9]+/, "") + (item.text ? " '" + item.text + "'" : "");
    }
    function card(popupWindow) {
        const children = popupWindow?.contentItem?.children ?? [];
        return children.length ? children[children.length - 1] : null;
    }
    function opened() {
        return [["updates", probe.updates?.item]].filter(p => p[1]);
    }
    function vec(c) { return c === undefined || c === null ? null : [c.r, c.g, c.b, c.a]; }
    function dist(a, b) { return Math.max(...a.map((x, i) => Math.abs(x - b[i]))); }
    function along(v, s, e) {
        const d = e.map((x, i) => x - s[i]);
        const len = d.reduce((acc, x) => acc + x * x, 0);
        return v.map((x, i) => x - s[i]).reduce((acc, x, i) => acc + x * d[i], 0) / len;
    }
    function over(top, under) {
        const a = top.a;
        return Qt.rgba(a * top.r + (1 - a) * under.r, a * top.g + (1 - a) * under.g, a * top.b + (1 - a) * under.b, 1);
    }

    // what moves in a switch: the bar's background (the reference), each card, its edge and every coloured item in it
    function track() {
        const list = [{ key: "bar background", get: () => probe.background.tint }];
        for (const [label, w] of probe.opened()) {
            const c = probe.card(w);
            list.push({ key: label + " card", get: () => c.color });
            list.push({ key: label + " edge", get: () => c.border.color });
            const items = [];
            probe.walk(c, items);
            items.filter(it => it !== c).forEach((it, i) => list.push({ key: label + " " + i + " " + probe.name(it), get: () => it.color }));
        }
        probe.tracked = list;
    }
    function readTracked() {
        const v = {};
        for (const t of probe.tracked)
            v[t.key] = probe.vec(t.get());
        return v;
    }

    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            probe.frames.push({ t: Date.now(), v: probe.reader() });
            if (probe.trigger) {
                const go = probe.trigger;
                probe.trigger = null;
                probe.t0 = Date.now();
                go();
            } else if (Date.now() - probe.t0 > 500) {
                sampler.running = false;
                const done = probe.finish;
                probe.finish = null;
                done();
            }
        }
    }
    function capture(read, go, then) {
        probe.frames = [];
        probe.reader = read;
        probe.trigger = go;
        probe.finish = then;
        sampler.running = true;
    }
    function frameGap() {
        const gaps = probe.frames.slice(1).map((f, i) => f.t - probe.frames[i].t).sort((a, b) => a - b);
        return gaps[Math.floor(gaps.length / 2)];
    }
    // how long a fade on elementMoveFast has run when it is at p: the role's bezier, solved for its time
    function fadeTime(p) {
        const c = Appearance.animation.elementMoveFast.bezierCurve;
        const bez = (s, a, b) => 3 * a * s * (1 - s) * (1 - s) + 3 * b * s * s * (1 - s) + s * s * s;
        let lo = 0, hi = 1;
        for (let i = 0; i < 30; i++) {
            const mid = (lo + hi) / 2;
            if (bez(mid, c[1], c[3]) < p) lo = mid;
            else hi = mid;
        }
        return bez(lo, c[0], c[2]) * Appearance.animation.elementMoveFast.duration;
    }

    function analyse(label, budget) {
        const frames = probe.frames;
        const keys = Object.keys(frames[0].v).filter(k => !probe.still.includes(k) && frames[0].v[k] !== null);
        const start = k => frames[0].v[k], end = k => frames[frames.length - 1].v[k];
        const big = keys.filter(k => probe.dist(start(k), end(k)) >= 0.03);
        const prog = (f, k) => probe.along(f.v[k], start(k), end(k));
        const first = k => frames.findIndex(f => prog(f, k) > 0.02);
        const landed = k => frames.findIndex((f, i) => frames.slice(i).every(g => prog(g, k) >= 0.98));
        const rest = k => frames.findIndex((f, i) => frames.slice(i).every(g => probe.dist(g.v[k], end(k)) <= 1e-4));
        const ref = "bar background";
        const cards = big.filter(k => / card$/.test(k)), texts = big.filter(k => /Text|Symbol/.test(k));
        probe.verdict(big.includes(ref) && cards.length === probe.opened().length && texts.length > 0, label + ": the bar, "
            + cards.length + " cards and " + texts.length + " texts switched (" + big.length + " of " + keys.length + " values moved by 0.03 or more)");
        if (!big.includes(ref))
            return;
        const f0 = first(ref), l0 = landed(ref);
        const late = big.filter(k => Math.abs(first(k) - f0) > 0).map(k => k + " starts at frame " + first(k));
        probe.verdict(late.length === 0, label + ": everything starts moving on the bar's frame " + f0 + (late.length ? "; " + late.join("; ") : ""));
        const off = big.filter(k => landed(k) !== l0).map(k => k + " lands at frame " + landed(k));
        probe.verdict(off.length === 0, label + ": everything lands on the bar's frame " + l0 + (off.length ? "; " + off.join("; ") : ""));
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
        probe.verdict(worst <= 0.03, label + ": one progress, the widest gap from the bar's " + worst.toFixed(3) + (worstKey ? " (" + worstKey + ")" : ""));
        const took = frames[Math.max(...big.map(rest))].t - probe.t0, frame = probe.frameGap();
        probe.verdict(took <= budget + frame, label + ": at rest " + took + " ms after the switch, budget " + budget + " ms and one frame (" + frame + " ms)");
        const alpha = Math.min(...frames.map(f => Math.min(...keys.filter(k => / card$/.test(k)).map(k => f.v[k][3]))));
        probe.verdict(alpha >= 0.2, label + ": the cards' alpha stays at " + alpha.toFixed(3) + " or more, the blur's floor is 0.2");
    }

    // at rest: each card is the bar's fill, every coloured thing in it is the fill or a scheme token, every text 4.5:1
    function atRest(label) {
        const s = probe.win.barScheme, glass = probe.content.glassChoice;
        const unders = glass ? [probe.wall === "bright" ? Qt.rgba(0xec / 255, 0xec / 255, 0xec / 255, 1) : Qt.rgba(0x1c / 255, 0x1c / 255, 0x1c / 255, 1)]
            : [Qt.rgba(1, 1, 1, 1), Qt.rgba(0, 0, 0, 1)];
        const tokens = [s.fg, s.subtext, s.element, s.elementActive].map(probe.vec);
        const where = glass ? "glass" + (glass.flipped ? ", flipped," : "") + " at " + glass.tint.toFixed(2) : "solid";
        for (const [name, w] of probe.opened()) {
            const c = probe.card(w), fill = probe.vec(c.color);
            const want = glass ? [s.glass.r, s.glass.g, s.glass.b] : probe.vec(probe.win.barSurfaceTarget);
            probe.verdict(probe.dist(fill.slice(0, want.length), want) < 0.004 && (!glass || fill[3] >= glass.tint - 0.004),
                label + ", " + name + ": the card is the bar's " + where + ": " + fill.map(x => x.toFixed(3)).join(" "));
            probe.verdict(probe.dist(probe.vec(c.border.color), probe.vec(s.separator)) < 0.004, label + ", " + name + ": the edge is the scheme's separator");
            const items = [];
            probe.walk(c, items);
            const odd = [], weak = [];
            let least = 99;
            for (const it of items.filter(it => it !== c)) {
                const col = probe.vec(it.color), text = it.text !== undefined;
                if (!text && col[3] === 0)
                    continue;
                if (!tokens.some(t => probe.dist(t, col) < 0.004) || (text && col[3] < 0.999))
                    odd.push(probe.name(it) + " " + col.map(x => x.toFixed(3)).join(" "));
                if (!text)
                    continue;
                const plate = it.parent?.background?.color ?? null;
                for (const u of unders) {
                    const ground = plate ? probe.over(plate, probe.over(c.color, u)) : probe.over(c.color, u);
                    const r = s.contrast(it.color, ground);
                    least = Math.min(least, r);
                    if (r < 4.5)
                        weak.push(probe.name(it) + " " + r.toFixed(2));
                }
            }
            probe.verdict(odd.length === 0 && items.length > 3, label + ", " + name + ": " + (items.length - 1) + " coloured things, all the fill or the bar's scheme"
                + (odd.length ? "; not: " + odd.join("; ") : ""));
            probe.verdict(weak.length === 0, label + ", " + name + ": every text and glyph holds 4.5:1 on the card, the least " + least.toFixed(2)
                + (weak.length ? "; under: " + weak.join("; ") : ""));
        }
    }

    function step(label, budget, go, then) {
        probe.later(900, () => {
            probe.track();
            probe.capture(probe.readTracked, go, () => {
                probe.analyse(label, budget);
                probe.atRest(label + ", at rest");
                then();
            });
        });
    }

    // opening the updates card: the glass from its first frame, the rows in on the effects role
    function entrance(label, budget, then) {
        probe.updates.pinned = false;
        probe.later(700, () => probe.capture(() => {
            const w = probe.updates.item, c = probe.card(w);
            const rows = c ? probe.find(c, it => it.objectName === "popupRows") : null;
            return c && rows ? { alpha: c.color.a, opacity: rows.opacity, scale: c.scale, mapped: w.backingWindowVisible } : null;
        }, () => { probe.updates.pinned = true; }, () => {
            const seen = probe.frames.filter(f => f.v);
            probe.verdict(seen.length > 3, label + ": the card appeared, " + seen.length + " frames sampled");
            if (seen.length <= 3)
                return then();
            probe.verdict(Math.min(...seen.map(f => f.v.alpha)) >= 0.2, label + ": the card's glass is at 0.2 alpha or more from its first frame ("
                + seen[0].v.alpha.toFixed(3) + ")");
            // from the fade's start, back along the curve; two frames, as its first update can carry time from before it and the last sample be one late.
            // The call makes the fade, so it starts no earlier: a tick 1 ms after the call can carry a whole frame (0.41), which put the start 13 ms
            // before it. The card's first frames block the shell for 25 to 120 ms, and the fade's first tick lands before or after that by chance;
            // before it the stall is the shell blocked (see below), so inside it a gap past 1.5 frames also counts one frame. Those two made the
            // 130 ms runs beside the 95 ms ones, and in the 130 ms runs the rows were in sooner after the call.
            const moving = seen.find(f => f.v.opacity > 0), done = seen.find(f => f.v.opacity >= 1 && f.v.scale >= 1);
            const frame = probe.frameGap(), start = moving ? Math.max(probe.t0, moving.t - probe.fadeTime(moving.v.opacity)) : -1;
            let stalled = 0;
            for (let i = seen.indexOf(moving) + 1; moving && done && i <= seen.indexOf(done); i++)
                stalled += seen[i].t - seen[i - 1].t > 1.5 * frame ? seen[i].t - seen[i - 1].t - frame : 0;
            const took = done && moving ? Math.round(done.t - start - stalled) : -1;
            const fade = moving && done ? seen.slice(seen.indexOf(moving), seen.indexOf(done) + 1).map(f => (f.t - probe.t0) + " " + f.v.opacity.toFixed(2)) : [];
            probe.verdict(took >= 0 && took <= budget + 2 * frame, label + ": the rows are in " + took + " ms after the fade starts ("
                + Math.round(start - probe.t0) + " ms after the call, the window handed over at " + (seen[0].t - probe.t0) + ", " + stalled
                + " ms the shell blocked taken out), budget " + budget + " ms and two frames (" + frame + " ms each; ms after the call, opacity: "
                + fade.join(", ") + ")");
            // once the window is shown, frames that run at opacity 0 are the fade held back; a gap past 1.5 frames is the shell blocked
            const shownAt = seen.findIndex(f => f.v.mapped), upTo = moving ? seen.indexOf(moving) : -1;
            let held = 0;
            for (let i = shownAt + 1; shownAt >= 0 && i <= upTo; i++)
                held += seen[i].t - seen[i - 1].t <= 1.5 * frame ? seen[i].t - seen[i - 1].t : 0;
            const samples = seen.slice(0, upTo + 1).map(f => (f.t - probe.t0) + (f.v.mapped ? "" : " hidden") + " " + f.v.opacity.toFixed(2));
            probe.verdict(shownAt >= 0 && upTo >= shownAt && held <= 1.5 * frame, label + ": the rows start fading on the frame after the window is shown, "
                + held + " ms on (ms after the call, opacity: " + samples.join(", ") + ")");
            if (Appearance.reduceMotion)
                probe.verdict(seen.every(f => f.v.scale === 1), label + ": no scale with Reduce Motion");
            else
                probe.verdict(seen[0].v.scale < 1 && seen[0].v.opacity < 1, label + ": the card settles and the rows fade in, from scale "
                    + seen[0].v.scale.toFixed(3) + " and opacity " + seen[0].v.opacity.toFixed(3));
            then();
        }));
    }

    property int looks: 0
    function run() {
        probe.content = probe.find(probe.win.contentItem, it => it.toString().startsWith("BarContent_QMLTYPE"));
        // the bar's surface is the glass its window draws (BarGlass)
        probe.background = probe.find(probe.win.contentItem, it => it.objectName === "barGlass");
        probe.updates = probe.find(probe.win.contentItem, it => it.objectName === "updatesPopup");
        // the badge, and the popup in it, come with the forced update count
        if ((!probe.background || !probe.updates) && ++probe.looks < 20)
            return probe.later(500, probe.run);
        probe.verdict(probe.background && probe.updates, "the bar and its updates popup are there");
        if (!probe.background || !probe.updates)
            return probe.done();
        probe.verdict(probe.content.glassChoice?.flipped === true, "a bright wallpaper in dark mode: flipped glass at " + (probe.content.glassChoice?.tint ?? -1));
        probe.entrance("open the updates card", 200, () => {
            probe.later(900, () => {
                probe.atRest("dark, flipped glass");
                probe.track();
                probe.capture(probe.readTracked, () => {}, () => {
                    const keys = Object.keys(probe.frames[0].v);
                    probe.still = keys.filter(k => probe.frames.some(f => f.v[k] && probe.dist(f.v[k], probe.frames[0].v[k]) > 1e-4));
                    console.log("INFO moving with nothing switched, left out: " + (probe.still.join(", ") || "none"));
                    probe.switches();
                });
            });
        });
    }
    function switches() {
        // a tone flip is the wallpaper option, and Config's write of it is a frame inside the fade: moved past the window
        Config.readWriteDelay = 1000;
        probe.step("dark, flipped glass to solid", 200, () => probe.show(true), () =>
        probe.step("dark, solid to flipped glass", 200, () => probe.show(false), () =>
        probe.step("dark, tone flip to own glass", 200, () => probe.setWall("dark"), () =>
        probe.step("dark, tone flip to flipped glass", 200, () => probe.setWall("bright"), () => {
            Config.readWriteDelay = 50;
            Config.options.appearance.reduceMotion = true;
            probe.step("Reduce Motion, flipped glass to solid", 100, () => probe.show(true), () =>
            probe.step("Reduce Motion, solid to flipped glass", 100, () => probe.show(false), () =>
            probe.entrance("Reduce Motion, open the updates card", 100, () => {
                Config.options.appearance.reduceMotion = false;
                probe.lightCases();
            })));
        }))));
    }
    function lightCases() {
        probe.light();
        probe.later(900, () => {
            probe.atRest("light, own glass");
            probe.setWall("dark");
            probe.later(1200, () => {
                probe.atRest("light, flipped glass");
                probe.show(true);
                probe.later(900, () => {
                    probe.atRest("light, solid");
                    probe.done();
                });
            });
        });
    }
    function done() {
        console.log("PROBE DONE " + probe.failures);
        Qt.quit();
    }

    property int ticks: 0
    Timer {
        interval: 250; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 360) {
                console.log("FAIL probe timed out");
                Qt.quit();
                return;
            }
            if (probe.win || !Config.ready)
                return;
            if (probe.ticks === 2) {
                BarTone.measure(probe.work + "/bright.png");
                BarTone.measure(probe.work + "/dark.png");
                probe.setWall("bright");
                probe.show(false);
            }
            const win = bar.focusedBarWindow();
            if (!win || BarTone.tones[probe.work + "/bright.png"] === undefined || BarTone.tones[probe.work + "/dark.png"] === undefined)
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
timeout 110 qs -p "$WORK/shell/popup_probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" KOOMPI_UPDATES_FORCE=12 PROBE_WORK="$WORK" \
    PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 140 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1600 --height 500 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|INFO|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE 0" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | grep -vE '^ DEBUG qml: (PASS|INFO)' | tail -30 >&2
    fail "a bar popup is not cut from the bar, or does not switch with it"
fi
if errors="$(grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type' <<< "$out")"; then
    echo "$errors" >&2
    fail "the bar or a popup logged a binding loop or a script error"
fi
(( failed )) || echo "ok   runtime: the updates card is the bar's fill in its colours, 4.5:1, in dark and light over own glass, flipped glass and solid; it switches with the bar on one progress inside 200 ms (100 with Reduce Motion) above 0.2 alpha, and opens glass-first"
exit $failed
