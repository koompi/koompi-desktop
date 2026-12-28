#!/usr/bin/env bash
# The apps card: the logo at the bar's left end opens one card at the screen's top left, the bar's surface grown down,
# and every other door (the gesture's shortcuts, the toggle, IPC) drives that same card. The checks that read files run
# here; the sessions are tests/launcher-card-session.sh, which nests everything it starts in tests/with-nested-hyprland.sh
# (a headless KWin on a private bus, a HOME and runtime dir of its own), once for the doors and the closing, once for two
# outputs, once for the list that stands in the grid's place (the one search), and once for the join with the bar.
# The card's floor and its apps' tips run here, the real Launchpad under a stand-in bar in a headless KWin of their own
# (card_probe).
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr/hyprland"
PAD="$SHELL_ROOT/modules/koompi/launchpad"
BAR="$SHELL_ROOT/modules/koompi/bar"

failed=0
fail() { printf 'FAIL: %s\n' "$1"; failed=$(( failed + 1 )); }

# one launcher: one layer namespace, no full-screen sheet or dim, and the logo is its button whatever the AI policy
hits="$(grep -rl --include='*.qml' 'quickshell:launchpad' "$SHELL_ROOT" | sed "s|$SHELL_ROOT/||")"
[[ $hits == modules/koompi/launchpad/LaunchpadWindow.qml ]] || fail "the launcher's layer is named in more than its one window: $(tr '\n' ' ' <<< "$hits")"
grep -qE '^\s*bottom: true' "$PAD"/*.qml && fail "a launcher window is still anchored to all four edges, the full-screen sheet"
grep -qE 'm3background|0\.62\)' "$PAD"/*.qml && fail "the launcher still draws its dim over the desktop"
[[ -e "$BAR/AssistantButton.qml" ]] && fail "bar/AssistantButton.qml is still there; the logo is LaunchpadButton.qml"
[[ -f "$BAR/LaunchpadButton.qml" ]] || fail "bar/LaunchpadButton.qml, the logo, is missing"
grep -q 'LaunchpadState.toggle(root.barScreen)' "$BAR/LaunchpadButton.qml" || fail "the logo does not toggle the apps card on its own screen"
grep -qE 'intelligenceOpen|policies\.ai|visible:' "$BAR/LaunchpadButton.qml" && fail "the logo still opens the assistant or hides with the AI policy"
for file in "$BAR/BarContent.qml" "$SHELL_ROOT/modules/koompi/verticalBar/VerticalBarContent.qml"; do
    grep -qE 'LaunchpadButton \{' "$file" || fail "${file#"$SHELL_ROOT"/} does not put the logo in the bar"
done
writers="$(grep -rnE 'launchpadOpen = (true|!)' --include='*.qml' "$SHELL_ROOT" | grep -v "^$PAD/LaunchpadState.qml:")"
[[ -z $writers ]] || fail "something opens the launcher around LaunchpadState, a second door that skips its screen: $writers"
grep -q 'quickshell:launchpadOpen' "$HYPR/general.lua" && grep -q 'quickshell:launchpadClose' "$HYPR/general.lua" \
    || fail "the four-finger spread and close no longer dispatch quickshell:launchpadOpen and quickshell:launchpadClose"
grep -q 'namespace = "quickshell:launchpad" }, blur = false' "$HYPR/rules.lua" \
    || fail "rules.lua lets Hyprland blur the card, whose glass the shell draws as the bar's (BarGlass)"
grep -q 'Translation.tr("Search")' "$PAD/LaunchpadField.qml" || fail "the field's placeholder is not \"Search\""
# one search: the floating panel, its flag and its layer are gone, and the column is the engine's only front
gone="$(ls "$SHELL_ROOT"/modules/koompi/overview/Search*.qml 2> /dev/null | tr '\n' ' ')"
[[ -z $gone ]] || fail "the Search panel's files are still there: $gone"
hits="$(grep -rnE 'searchOpen|SearchPanel|SearchWidget|namespace: "quickshell:search' --include='*.qml' --include='*.js' --include='*.lua' "$SHELL_ROOT" "$HYPR" | cut -c1-160)"
[[ -z $hits ]] || fail "something still names the Search panel, its flag or a layer of its own: $hits"
fronts="$(grep -rlE 'LauncherSearch\.results' --include='*.qml' "$SHELL_ROOT/modules" | sed "s|$SHELL_ROOT/||" | grep -v '^modules/koompi/launchpad/' | tr '\n' ' ')"
[[ -z $fronts ]] || fail "the search engine's results are drawn outside the apps column: $fronts"
for bind in 'SUPER + SUPER_L", hl.dsp.global("quickshell:launchpadToggleRelease")' 'SUPER + SUPER_R", hl.dsp.global("quickshell:launchpadToggleRelease")' \
    'SUPER + V", hl.dsp.global("quickshell:launchpadClipboard")' 'SUPER + Period", hl.dsp.global("quickshell:launchpadEmoji")'; do
    grep -qF "hl.bind(\"$bind" "$HYPR/keybinds.lua" || fail "keybinds.lua does not bind $bind"
done
(( $(grep -cE '^hl\.bind\("SUPER \+ SUPER_[LR]", hl\.dsp\.exec_cmd\(qsIsAlive \.\. " \|\| pkill fuzzel \|\| fuzzel"\)\)' "$HYPR/keybinds.lua") == 2 )) \
    || fail "keybinds.lua lost the fuzzel fallback for a tap of Super with the shell dead"
for name in launchpadToggleRelease launchpadClipboard launchpadEmoji searchToggleRelease searchToggle overviewClipboardToggle overviewEmojiToggle searchToggleReleaseInterrupt; do
    grep -q "name: \"$name\"" "$PAD/Launchpad.qml" || fail "Launchpad.qml has no $name shortcut"
done
grep -q 'LaunchpadState.tap()' "$PAD/Launchpad.qml" && grep -q 'root.toggle(root.focusedScreen())' "$PAD/LaunchpadState.qml" \
    || fail "a tap of Super does not toggle the column on the focused screen through LaunchpadState"
(( failed )) || echo "PASS static: one launcher window, no sheet or dim, the logo toggles the card on its own screen whatever the AI policy, every opener goes through LaunchpadState, and it is the one search: no Search panel, flag or layer, a tap of Super, Super+V and Super+. bound to it, the old names kept"

# The card on the bar's floor, and an app's tip: the real Launchpad in a headless KWin, on a private bus and runtime
# dir, under a stand-in bar window that carries what Bar.qml's does (its scheme, the theme's own glass at the tint its
# strip asks, and its floor). Over band and split (the strip under the bar one gray, the band under it brighter, a
# little and far), dark and light: open, the card is the bar's surface on every frame and its fg and subtext keep 4.5:1
# on the worst of the wallpaper under it; over split the bar's tint rises from the frame the card starts out and lands
# with it, and falls from the frame it starts back, each inside the effects role and a frame (100 ms with Reduce Motion,
# landing with the card's fade). The app chosen, by key or by the pointer, whose name its two lines cut shows the whole
# name in a tip in the card's colours, out of the card's far edge level with its cell, over no other app's icon or name;
# an app whose name fits shows none.
card_probe() {
    local tool work
    for tool in qs kwin_wayland dbus-run-session magick jq; do
        command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the card's floor and tip not run"; return 0; }
    done
    [[ -f "$SHELL_ROOT/modules/common/widgets/shapes/material-shapes.js" ]] || { echo "skip: the shapes submodule is not checked out"; return 0; }
    work="$(mktemp -d)" || { fail "mktemp -d failed"; return 0; }
    mkdir -p "$work/shell" "$work/xdg/config/koompi" "$work/xdg/state/quickshell/user" "$work/xdg/cache" "$work/xdg/data/applications" \
        "$work/bin" "$work/home" "$work/rt"
    chmod 700 "$work/rt"
    for entry in "$SHELL_ROOT"/*; do
        ln -s "$entry" "$work/shell/$(basename -- "$entry")"
    done
    echo greeted > "$work/xdg/state/quickshell/user/first_run.txt"
    echo '{"windows": {"workspaceHelp": false}}' > "$work/xdg/config/koompi/config.json"
    printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$work/bin/koompi-shelld"
    chmod +x "$work/bin/koompi-shelld"
    # the probe's shell must not start the real easyeffects or reach the host's system bus (test_shell_off_host_services)
    printf '#!/usr/bin/env bash\nexit 0\n' > "$work/bin/easyeffects"
    chmod +x "$work/bin/easyeffects"
    magick -size 640x400 xc:'#a8a8a8' -fill '#888888' -draw 'rectangle 0,0 639,59' "$work/band.png"
    magick -size 640x400 xc:'#e8e8e8' -fill '#585858' -draw 'rectangle 0,0 639,59' "$work/split.png"
    local name
    for name in "Zebrafinch Notes" "Zebrafinch Maps" "Zebrafinch Spectral Analysis Workbench Professional Edition" "Zebrafinch Clock"; do
        printf '[Desktop Entry]\nType=Application\nName=%s\nExec=true\nIcon=application-x-executable\n' "$name" \
            > "$work/xdg/data/applications/zebrafinch-${name// /-}.desktop"
    done
    cat > "$work/shell/card_probe.qml" <<'QML'
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtTest
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar
import qs.modules.koompi.launchpad

ShellRoot {
    id: probe
    readonly property string work: Quickshell.env("PROBE_WORK")
    readonly property string longName: "Zebrafinch Spectral Analysis Workbench Professional Edition"
    property int failures: 0
    property string wall: probe.work + "/split.png"
    property var frames: []
    property var reader: null
    property var trigger: null
    property var finish: null
    property real t0: 0
    property int window: 1200

    Launchpad {
        id: pad
    }
    TestEvent {
        id: events
    }

    // stands in for Bar.qml's window: a strip along the top with its zone, carrying what the card reads off the bar
    PanelWindow {
        id: host
        WlrLayershell.namespace: "quickshell:bar"
        anchors { left: true; right: true; top: true }
        exclusiveZone: 40
        implicitHeight: 40
        color: "transparent"
        readonly property BarScheme barScheme: BarScheme {
            animated: true
            surfaceTarget: host.barSurfaceTarget
        }
        readonly property real tint: BarTone.tones[probe.wall] ? host.barScheme.tintOver(BarTone.tones[probe.wall], 0.3) : 0.6
        readonly property var barGlass: ({ "flipped": false, "tint": host.tint })
        readonly property BarFloor barFloor: BarFloor {
            scheme: host.barScheme
            wallpaper: probe.wall
            screenHeight: host.screen?.height ?? 0
            own: host.tint
        }
        readonly property color barSurface: host.barScheme.surface
        readonly property color barSurfaceTarget: ColorUtils.applyAlpha(host.barScheme.glass, host.barFloor.tint)
        readonly property string barWallpaper: probe.wall
    }

    function verdict(ok, text) {
        console.log((ok ? "PASS " : "FAIL ") + text);
        if (!ok)
            probe.failures++;
    }
    function done() {
        LaunchpadState.close();
        console.log("PROBE DONE " + probe.failures);
        Qt.quit();
    }
    function later(ms, fn) {
        const t = Qt.createQmlObject("import QtQuick; Timer { repeat: false }", probe);
        t.interval = ms;
        t.triggered.connect(() => { t.destroy(); fn(); });
        t.start();
    }
    function same(a, b) {
        return Math.abs(a.r - b.r) < 0.002 && Math.abs(a.g - b.g) < 0.002 && Math.abs(a.b - b.b) < 0.002 && Math.abs(a.a - b.a) < 0.002;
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
    function all(item, test, out) {
        if (!item)
            return out;
        if (test(item))
            out.push(item);
        for (let i = 0; i < item.children.length; i++)
            probe.all(item.children[i], test, out);
        return out;
    }
    function worst(tiles) {
        return host.barScheme.lightText ? Math.max(...tiles.map(t => Math.min(1, t.mean + t.sd))) : Math.min(...tiles.map(t => Math.max(0, t.mean - t.sd)));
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
    function capture(read, go, then) {
        probe.frames = [];
        probe.reader = read;
        probe.trigger = go;
        probe.finish = then;
        sampler.running = true;
    }
    function frameMs() {
        const gaps = probe.frames.slice(1).map((f, i) => f.t - probe.frames[i].t).sort((a, b) => a - b);
        return gaps[Math.floor(gaps.length / 2)];
    }
    // a value's move: the frame before it first changes, the frame it lands and stays, and the time between; that is
    // the move's duration and up to a frame either side, so a budget is checked with two frames' grace
    function span(key) {
        const f = probe.frames, end = f[f.length - 1].v[key];
        const from = Math.max(0, f.findIndex(x => Math.abs(x.v[key] - f[0].v[key]) > 1e-4) - 1);
        const land = f.findIndex((x, i) => f.slice(i).every(g => Math.abs(g.v[key] - end) <= 1e-4));
        return { "from": from, "land": land, "ms": land < 0 ? -1 : f[land].t - f[from].t };
    }
    function read() {
        const w = pad.window;
        return { "bar": host.barSurface.a, "reveal": w?.reveal ?? 0, "fade": w?.fade ?? 0, "same": !w || probe.same(w.barFill, host.barSurface) };
    }

    // the floor, case by case
    function cases(i) {
        const list = [["split", false, false], ["split", false, true], ["band", false, false], ["band", true, false], ["split", true, false]];
        if (i >= list.length) {
            Config.options.appearance.reduceMotion = false;
            return probe.tips();
        }
        const [wall, light, reduce] = list[i];
        if (light && Appearance.m3colors.darkmode)
            probe.light();
        Config.options.appearance.reduceMotion = reduce;
        probe.wall = probe.work + "/" + wall + ".png";
        probe.later(900, () => probe.floorOpen(wall + (light ? ", light" : ", dark") + (reduce ? ", Reduce Motion" : ""), wall === "split" && !light, reduce,
            () => probe.cases(i + 1)));
    }
    function floorOpen(tag, timed, reduce, then) {
        const own = host.tint, budget = reduce ? 100 : Appearance.animation.elementMoveFast.duration, fade = reduce ? "fade" : "reveal";
        probe.capture(probe.read, () => LaunchpadState.open(host.screen), () => {
            const w = pad.window, s = w.scheme, h = w.screen.height;
            probe.verdict(w.attached && w.reveal === 1, "the card, " + tag + ": out and hanging from the bar (attached " + w.attached + ", reveal " + w.reveal + ")");
            const tiles = BarTone.under(probe.wall, 40 / h, (40 + w.cardHeight) / h);
            const wall = probe.worst(tiles), c = host.barSurface;
            const under = Qt.rgba(c.a * c.r + (1 - c.a) * wall, c.a * c.g + (1 - c.a) * wall, c.a * c.b + (1 - c.a) * wall, 1);
            console.log("INFO the card, " + tag + ": the bar's own tint " + own.toFixed(2) + ", drawn at " + c.a.toFixed(2) + " while the card is out");
            for (const token of ["fg", "subtext"])
                probe.verdict(host.barScheme.contrast(s[token], under) >= 4.5, "the card, " + tag + ": its " + token + " "
                    + host.barScheme.contrast(s[token], under).toFixed(2) + ":1 on the wallpaper's worst under it");
            probe.verdict(probe.frames.every(f => f.v.same), "the card, " + tag + ": the card is the bar's surface on every frame of the open");
            const frame = probe.frameMs();
            if (timed) {
                const bar = probe.span("bar"), card = probe.span(fade);
                probe.verdict(c.a > own + 0.01 && bar.ms >= 0 && bar.ms <= budget + 2 * frame && Math.abs(bar.from - card.from) <= 1 && Math.abs(bar.land - card.land) <= 1,
                    "the card, " + tag + ": the bar rises " + own.toFixed(2) + " to " + c.a.toFixed(2) + " in " + bar.ms + " ms (budget " + budget
                    + " and two frames of " + frame + "), frames " + bar.from + ".." + bar.land + ", with the card's " + fade + " on frames " + card.from + ".." + card.land);
            }
            probe.later(300, () => probe.capture(probe.read, () => LaunchpadState.close(), () => {
                if (timed) {
                    const bar = probe.span("bar"), card = probe.span(fade);
                    probe.verdict(Math.abs(host.barSurface.a - own) <= 1e-3 && bar.ms >= 0 && bar.ms <= budget + 2 * probe.frameMs() && Math.abs(bar.from - card.from) <= 1,
                        "the card, " + tag + ": the bar falls back to " + host.barSurface.a.toFixed(2) + " in " + bar.ms + " ms, frames " + bar.from + ".." + bar.land
                        + ", from the frame the card's " + fade + " starts (" + card.from + ".." + card.land + ")");
                }
                probe.later(300, then);
            }));
        });
    }

    // the cells on the card, and the drawn rects of their icons and names in the card's window
    function cells() {
        return Array.from(probe.all(pad.window.contentItem, i => i.toString().startsWith("LaunchpadItem_QMLTYPE") && i.visible, []));
    }
    function rect(item) {
        const at = item.mapToItem(null, 0, 0);
        return { "x": at.x, "y": at.y, "w": item.width, "h": item.height };
    }
    function meets(a, b) {
        return a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h;
    }
    function popupOf(tip) {
        const loader = tip ? Array.from(tip.children).find(k => k.toString().startsWith("QQuickLoader")) : null;
        return loader?.item ?? null;
    }
    // the tip as the compositor places it: out of its anchor's right edge, centred on it
    function tipRect(popup) {
        const spot = popup.anchor.item, at = spot.mapToItem(null, 0, 0);
        return { "x": at.x + spot.width, "y": at.y + spot.height / 2 - popup.implicitHeight / 2, "w": popup.implicitWidth, "h": popup.implicitHeight };
    }
    // once the page the app lies on has stopped turning; after 2 s in any case, for the verdicts to say what is wrong
    function atRest(name, tries, then) {
        const cell = probe.cells().find(x => x.entry?.name === name);
        if ((cell?.selected && cell.still) || tries <= 0)
            return then();
        probe.later(20, () => probe.atRest(name, tries - 1, then));
    }
    function tips() {
        LaunchpadState.open(host.screen);
        probe.later(1200, () => {
            const content = probe.find(pad.window.contentItem, i => i.toString().startsWith("LaunchpadContent_QMLTYPE"));
            // the grid as it stands, every app on it: a query is the list now (the one search), which has no cells and
            // no tips, so the long name is chosen where it lies and the grid turns to its page
            content.select(content.apps.findIndex(a => a.name === probe.longName));
            // the tip's half second starts when the page is at rest, up to 400 ms after the choice: from there it has
            // the 900 ms the pointer's cases give it
            probe.atRest(probe.longName, 100, () => probe.later(900, () => {
                const card = probe.rect(pad.window.tipSurface);
                const cells = probe.cells().filter(x => { const r = probe.rect(x); return r.x >= card.x - 1 && r.x + r.w <= card.x + card.w + 1; });
                const label = x => probe.find(x, i => i.objectName === "launchpadName");
                const long = cells.find(x => x.entry?.name === probe.longName), short = cells.find(x => x !== long && !label(x).truncated);
                probe.verdict(content.mode === "grid" && content.query === "" && cells.length >= 2 && !!long && !!short,
                    "tips: the long name's page of the whole grid on the card, nothing typed: " + cells.length + " apps, " + cells.map(x => x.entry?.name).join(", "));
                if (!long || !short)
                    return probe.done();
                probe.verdict(label(long).truncated && !label(short).truncated, "tips: the long name is cut on its two lines, " + short.entry?.name + " is not");
                probe.later(100, () => {
                    const tip = probe.find(long, i => i.objectName === "launchpadTip"), popup = probe.popupOf(tip);
                    probe.verdict(!!popup && popup.visible && tip.text === probe.longName, "tips: chosen by key, the cut name's tip shows the whole name: "
                        + (popup ? JSON.stringify(tip.text) : "no tip"));
                    if (popup) {
                        const s = pad.window.scheme, r = probe.tipRect(popup), cell = probe.rect(long);
                        // every other cell's icon and name (the engine has no flatMap)
                        const others = [].concat(...cells.filter(x => x !== long).map(x => [Array.from(x.children).find(k => k.width === x.iconSize && k.height === x.iconSize), label(x)]));
                        const hits = others.filter(k => !!k && probe.meets(probe.rect(k), r)).map(k => k.toString());
                        probe.verdict(others.length === 2 * (cells.length - 1) && others.every(k => !!k) && hits.length === 0 && Math.abs(r.x - (card.x + card.w)) <= 1 && r.y < cell.y + cell.h && r.y + r.h > cell.y,
                            "tips: it comes out of the card's far edge, at it, level with its cell, and lies over no other app's icon or name: tip " + [r.x, r.y, r.w, r.h].map(Math.round).join(",")
                            + ", card " + [card.x, card.y, card.w, card.h].map(Math.round).join(",") + ", cell y " + Math.round(cell.y) + ", " + others.filter(k => !!k).length + " icons and names checked"
                            + (hits.length ? ", over " + hits.join(" ") : ""));
                        probe.verdict(probe.same(tip.contentItem.fillColor, s.worstCase) && probe.same(tip.contentItem.textColor, s.fg),
                            "tips: in the card's colours, " + tip.contentItem.fillColor + " under " + tip.contentItem.textColor);
                    }
                    const at = probe.rect(short);
                    events.mouseMove(short, short.width / 2, short.height / 2, -1, Qt.NoButton, Qt.NoModifier);
                    probe.later(900, () => {
                        const shortTip = probe.popupOf(probe.find(short, i => i.objectName === "launchpadTip"));
                        probe.verdict(short.selected && !shortTip && !probe.popupOf(tip), "tips: the pointer on an app whose name fits chooses it and shows no tip, and the cut one's is gone");
                        events.mouseMove(long, long.width / 2, long.height / 2, -1, Qt.NoButton, Qt.NoModifier);
                        probe.later(900, () => {
                            probe.verdict(long.selected && !!probe.popupOf(tip), "tips: the pointer on the cut name chooses it and shows its tip");
                            probe.done();
                        });
                    });
                });
            }));
        });
    }

    property int ticks: 0
    property bool started: false
    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 480) {
                console.log("FAIL probe timed out");
                Qt.quit();
                return;
            }
            if (probe.started || !Config.ready)
                return;
            if (probe.ticks === 2) {
                BarTone.measure(probe.work + "/band.png");
                BarTone.measure(probe.work + "/split.png");
            }
            if (BarTone.tones[probe.work + "/band.png"] === undefined || BarTone.tones[probe.work + "/split.png"] === undefined || !host.screen)
                return;
            probe.started = true;
            BarSurface.register(host.screen.name, host);
            // the first open builds the card's grid and icons, which holds the GUI thread for seconds here: open and
            // close it once before any open is timed
            probe.later(1200, () => {
                LaunchpadState.open(host.screen);
                probe.later(3000, () => {
                    LaunchpadState.close();
                    probe.later(1500, () => probe.cases(0));
                });
            });
        }
    }
}
QML
    printf '#!/usr/bin/env bash\ncd %q\nunset HYPRLAND_INSTANCE_SIGNATURE\ntimeout 130 qs -p %q > %q 2>&1\n' \
        "$work/shell" "$work/shell/card_probe.qml" "$work/qs.log" > "$work/inner.sh"
    chmod +x "$work/inner.sh"
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
        PATH="$work/bin:$PATH" KOOMPI_SHELLD="$work/bin/koompi-shelld" PROBE_WORK="$work" PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" \
        QT_QPA_PLATFORM=wayland HOME="$work/home" XDG_RUNTIME_DIR="$work/rt" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$work/no-system-bus" XDG_DATA_HOME="$work/xdg/data" \
        XDG_CONFIG_HOME="$work/xdg/config" XDG_STATE_HOME="$work/xdg/state" XDG_CACHE_HOME="$work/xdg/cache" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
        timeout 160 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 --no-lockscreen --no-global-shortcuts \
            --exit-with-session "$work/inner.sh" > "$work/kwin.log" 2>&1
    local out before=$failed
    out="$(sed 's/\x1b\[[0-9;]*m//g' "$work/qs.log")"
    grep -E '^ DEBUG qml: (PASS|FAIL|INFO|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
    if ! grep -q "PROBE DONE 0" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
        grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | grep -vE '^ DEBUG qml: (PASS|INFO)' | tail -30
        fail "the card's floor or an app's tip"
    fi
    if grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type' <<< "$out" | grep -E 'launchpad/|bar/Bar|BarSurface|card_probe\.qml'; then
        fail "the card logged a binding loop or a script error"
    fi
    if (( failed > before )); then
        echo "kept $work"
    else
        rm -rf "$work"
        echo "PASS the card on the bar's floor over band and split, dark and light, and a cut name's tip beside the card"
    fi
}
card_probe

for part in doors screens search join; do
    bash "$REPO_ROOT/tests/launcher-card-session.sh" "$part"
    rc=$?
    (( rc == 0 )) || failed=$(( failed + 1 ))
done

(( failed )) && exit 1
echo "ok   launcher card: one card under the logo at the screen's top left, every door, every way to close, two outputs, and no line where it meets the bar; on the bar's floor its text keeps 4.5:1 over band and split, dark and light; a cut name's tip beside the card"
