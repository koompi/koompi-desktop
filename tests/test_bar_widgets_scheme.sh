#!/usr/bin/env bash
# What the bar draws on itself takes the bar's scheme, never the wallpaper theme's colours.
#   Static: no theme colour (Appearance.colors, m3colors, a hex) in the bar's buttons, graphics,
#   tray and global menus; the clock no longer turns colSecondaryContainer when its panel opens;
#   every tip on them says which edge it opens from; the tray menu has no card and no shadow.
#   Toggled: a button whose panel is open is the bar's veil (elementActive) under the bar's text;
#   the plate fades in alone, its ink fixed, on the effects role (100 ms with Reduce Motion), and
#   the text never moves.
#   Graphics: media in the accent under a title that keeps 4.5:1; a resource past its warning, low
#   battery (its own glyph, battery_android_alert), recording and dictation (speech_to_text) in the
#   error colour; pomodoro running in the accent, its ring, glyph and time on one progress.
#   Each graphic 3:1 and each text 4.5:1 on the faintest ground the bar may sit on: the solid bar
#   over the worst pixel, or glass at the least tint BarScheme.tintOver allows, where the inactive
#   text is just 4.5:1. Dark and light, own tone and flipped.
#   The recording light pulses, down to the trough its bar's scheme gives it (measured once, then read
#   per case), and at that trough it still keeps 3:1 on the faintest ground in every case: solid, glass
#   and flipped, dark and light; Reduce Motion, turned on mid-pulse, stops it lit in full.
#   The scroll hint's tip opens away from the bar on all four edges.
# The real widgets run in a fixture bar window in headless KWin (private bus, own HOME and runtime
# dir). WIDGETS_SHOTS=<dir> keeps a grab of the fixture bar in each case.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
BAR="$SHELL_ROOT/modules/koompi/bar"
VBAR="$SHELL_ROOT/modules/koompi/verticalBar"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- static --------------------------------------------------------------------
owned=("$BAR"/{SysTrayMenu,SysTrayMenuEntry,SysTrayList,SysTrayListRow,SysTrayItem,GlobalMenuPopup,GlobalMenuEntry,BarPanelButton,UpdateBadge,LaunchpadButton,Media,Pomodoro,BatteryIndicator,ModeIndicators,ScrollHint}.qml
       "$VBAR"/{Resource,BatteryIndicator}.qml)
for file in "${owned[@]}"; do
    [[ -f $file ]] || { fail "${file#"$SHELL_ROOT"/} is missing"; continue; }
    hits="$(grep -nE 'Appearance\??\.(colors|m3colors)\.|"#[0-9a-fA-F]{6,8}"' "$file")"
    [[ -z $hits ]] || fail "${file#"$SHELL_ROOT"/} draws in a theme colour, not the bar's: $(tr '\n' '|' <<< "$hits")"
    # each tip names its edge: the default, above, lies on the bar or on the row above
    tips="$(grep -c 'PopupToolTip {' "$file")"
    named="$(awk '/PopupToolTip \{/ { open = 1; depth = 0 } open { depth += gsub(/\{/, "{") - gsub(/\}/, "}"); if (/anchorEdges:/) { n++; open = 0 } else if (depth <= 0) open = 0 } END { print n + 0 }' "$file")"
    (( tips == named )) || fail "${file#"$SHELL_ROOT"/}: $((tips - named)) of its $tips tips open from the default edge, over what they name"
done
for file in "$BAR/BarContent.qml" "$VBAR/VerticalBarContent.qml"; do
    grep -q 'SecondaryContainer' "$file" && fail "${file#"$SHELL_ROOT"/} turns the clock the theme's colSecondaryContainer while its panel is open"
done
grep -qE 'Shadow|colLayer0' "$BAR/SysTrayMenu.qml" && fail "the tray menu is still a card: a shadow or colLayer0"
grep -qE '^\s*scheme: root\.barScheme' "$BAR/SysTrayItem.qml" && grep -qE '^\s*fill: root\.QsWindow\.window\?\.barSurface' "$BAR/SysTrayItem.qml" \
    || fail "a tray icon's menu does not take the bar's scheme and surface"
grep -qE '^\s*scheme: list\.scheme' "$BAR/SysTrayList.qml" && grep -qE '^\s*fill: list\.surface' "$BAR/SysTrayList.qml" \
    || fail "an app's menu beside the tray list does not take the list's scheme and surface"
for file in BarPanelButton UpdateBadge; do
    grep -qE 'colBackgroundToggled: root\.barScheme\.target\.elementActive' "$BAR/$file.qml" \
        || fail "$file.qml is not drawn on the bar's veil while its panel is open"
done
# the logo is the plain mark in every state (Rithy, 2026-12-08): no plate at rest, hovered, open or pressed, on either bar
for prop in colBackground colBackgroundHover colBackgroundToggled colBackgroundToggledHover; do
    grep -qE "^\s*$prop: root\.clear$" "$BAR/LaunchpadButton.qml" || fail "the logo draws a plate behind the mark: its $prop is not clear"
done
grep -qE '^\s*readonly property color clear: ColorUtils\.transparentize\(root\.barScheme\.target\.fg, 1\)$' "$BAR/LaunchpadButton.qml" \
    || fail "the logo's clear colour is not the bar's ink at no opacity"
grep -qE '^\s*rippleEnabled: false$' "$BAR/LaunchpadButton.qml" || fail "a press on the logo still spreads a ripple behind the mark"
grep -A8 -E 'LaunchpadButton \{' "$BAR/BarContent.qml" "$VBAR/VerticalBarContent.qml" | grep -qE 'colBackground|colRipple' \
    && fail "a bar gives the logo a background of its own again"
grep -qE 'BarCutFill \{' "$BAR/SysTrayList.qml" && grep -qE 'BarCutFill \{' "$BAR/GlobalMenuPopup.qml" \
    || fail "the tray list and the global menu keep their own copy of the bar's fill, not BarCutFill"
# the widgets are drawn whatever the source says: a run on old code shows what they draw too
(( failed )) || echo "ok   static: no theme colour on the bar's buttons, graphics and menus; every tip names its edge; no menu card"

# --- headless --------------------------------------------------------------------
for tool in qs kwin_wayland dbus-run-session jq; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the widgets not drawn"; exit "$failed"; }
done

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
keep_shots() {
    [[ -n ${WIDGETS_SHOTS:-} ]] || return 0
    mkdir -p "$WIDGETS_SHOTS" && cp -- "$WORK"/*.png "$WORK/qs.log" "$WIDGETS_SHOTS/" 2> /dev/null || true
}
trap 'keep_shots; if (( failed )); then echo "kept $WORK" >&2; else rm -rf "$WORK"; fi' EXIT
mkdir -p "$WORK/shell" "$WORK/home/.config/koompi" "$WORK/home/.local/state/quickshell/user" "$WORK/home/.cache" "$WORK/home/.local/share" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo greeted > "$WORK/home/.local/state/quickshell/user/first_run.txt"
echo '{"language": {"ui": "en_US"}, "battery": {"low": 101}}' > "$WORK/home/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/koompi-shelld"
chmod +x "$WORK/koompi-shelld"

cat > "$WORK/shell/widgets_probe.qml" <<'QML'
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.koompi.bar
import qs.modules.koompi.verticalBar as V

ShellRoot {
    id: probe
    property int failures: 0
    property int waited: 0
    property bool flipped: false
    property bool open: true // drawn open in the grabs; plate() closes it first
    property bool solid: true
    readonly property string work: Quickshell.env("WORK")
    readonly property BarScheme s: host.barScheme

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
    function same(a, b) {
        return !!a && !!b && Math.abs(a.r - b.r) < 0.004 && Math.abs(a.g - b.g) < 0.004 && Math.abs(a.b - b.b) < 0.004 && Math.abs(a.a - b.a) < 0.004;
    }
    function find(obj, name) {
        return probe.seek(obj, o => o.objectName === name);
    }
    function seek(obj, test) {
        if (!obj)
            return null;
        if (test(obj))
            return obj;
        for (const kid of obj.children ?? []) {
            const hit = probe.seek(kid, test);
            if (hit)
                return hit;
        }
        return null;
    }
    function over(c, under) {
        return Qt.rgba(c.a * c.r + (1 - c.a) * under.r, c.a * c.g + (1 - c.a) * under.g, c.a * c.b + (1 - c.a) * under.b, 1);
    }
    // the faintest ground under the bar: the solid bar over the worst pixel, or glass where the scheme's
    // inactive text is just 4.5:1, the least tint BarScheme.tintOver ever leaves it at
    function ground() {
        if (probe.solid)
            return Appearance.colors.colBarWorstCase;
        const li = probe.s.luminance(probe.s.inactive);
        const y = Math.max(0, probe.s.lightText ? (li + 0.05) / 4.5 - 0.05 : (li + 0.05) * 4.5 - 0.05);
        const v = y <= 0.0031308 ? y * 12.92 : 1.055 * Math.pow(y, 1 / 2.4) - 0.055;
        return Qt.rgba(v, v, v, 1);
    }
    function measure(tag, what, fg, bg, need) {
        const r = probe.s.contrast(fg, bg);
        probe.verdict(r >= need, tag + ": " + what + " " + r.toFixed(2) + ":1 (" + need + ":1)");
    }
    function graphic(tag, what, c, bg) {
        probe.measure(tag, what, c, bg, 3);
    }

    // per frame, from the frame go() runs in to span ms after it
    property var frames: []
    property var sample: null
    property var go: null
    property var landed: null
    property real t0: 0
    property int span: 0
    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            if (probe.go) {
                const go = probe.go;
                probe.go = null;
                probe.t0 = Date.now();
                go();
            }
            probe.frames.push(Object.assign({ "t": Date.now() - probe.t0 }, probe.sample()));
            if (Date.now() - probe.t0 > probe.span) {
                sampler.running = false;
                const done = probe.landed;
                probe.landed = null;
                done(probe.frames);
            }
        }
    }
    function capture(sample, go, span, then) {
        probe.frames = [];
        probe.sample = sample;
        probe.go = go;
        probe.span = span;
        probe.landed = then;
        sampler.running = true;
    }
    // frames from the one before the first move to the first that stays at the end, at the median frame
    function motion(frames, key) {
        const start = frames[0][key], end = frames[frames.length - 1][key];
        const from = Math.max(0, frames.findIndex(f => f[key] !== start) - 1);
        const land = frames.findIndex((f, i) => frames.slice(i).every(g => g[key] === end));
        const gaps = frames.slice(1).map((f, i) => f.t - frames[i].t).sort((a, b) => a - b);
        const frame = gaps[Math.floor(gaps.length / 2)];
        const count = land < 0 ? Infinity : land - from;
        return { "count": count, "frame": frame, "ms": count * frame, "land": land };
    }

    // a check that cannot even read what it checks fails, and the rest still run
    function attempt(tag, what, fn) {
        try {
            fn();
        } catch (e) {
            probe.verdict(false, tag + ": " + what + ": " + e);
        }
    }

    // 1: the colours, in the scheme in force
    function colours(tag) {
        const s = probe.s, bg = probe.ground();
        probe.attempt(tag, "an open panel's button", () => {
            const text = probe.find(panel, "probePanelText");
            probe.verdict(probe.same(panel.colBackgroundToggled, s.target.elementActive) && probe.same(panel.colText, s.fg) && probe.same(text.color, s.fg),
                tag + ": an open panel's button is the bar's veil under the bar's text: " + panel.colBackgroundToggled + " " + text.color);
            probe.measure(tag, "the text on an open panel's button", s.fg, probe.over(s.elementActive, bg), 4.5);
        });

        probe.attempt(tag, "media", () => {
            const wave = probe.find(media, "mediaWave"), ring = probe.find(media, "mediaRing");
            probe.verdict(probe.same(wave.color, s.accent) && wave.fillAlpha === media.waveAlpha && probe.same(ring.colPrimary, s.fg),
                tag + ": media's wave is the accent at " + media.waveAlpha + ", its ring the bar's text");
            probe.measure(tag, "the track title on the wave", s.fg, ColorUtils.mix(wave.color, bg, wave.fillAlpha), 4.5);
        });

        probe.attempt(tag, "resources", () => {
            for (const [name, item] of [["a resource past its warning, vertical bar", vHot]]) {
                const r = probe.find(item, "resourceRing");
                probe.verdict(probe.same(r.colPrimary, s.error), tag + ": " + name + " rings in the error colour: " + r.colPrimary);
                probe.graphic(tag, name, r.colPrimary, bg);
            }
            probe.verdict(probe.same(probe.find(calm, "resourceRing").colPrimary, s.fg), tag + ": a resource under its warning rings in the bar's text colour");
        });

        probe.attempt(tag, "battery", () => {
            for (const [name, item] of [["low battery", battery], ["low battery, vertical bar", vBattery]]) {
                const glyph = probe.find(item, "batteryGlyph"), percent = probe.find(item, "batteryPercent");
                probe.verdict(item.warns && glyph.text === "battery_android_alert" && probe.same(glyph.color, s.error) && probe.same(percent.color, s.fg),
                    tag + ": " + name + " is its own glyph (" + glyph.text + ") in the error colour, the percent the bar's text");
                probe.graphic(tag, name, glyph.color, bg);
            }
        });

        probe.attempt(tag, "the mode lights", () => {
            const recording = probe.find(modes, "modeRecording"), dictation = probe.find(modes, "modeDictation");
            probe.verdict(probe.same(recording.iconColor, s.error) && probe.same(dictation.iconColor, s.error) && dictation.icon === "speech_to_text",
                tag + ": recording and dictation are lit in the error colour, dictation by its own glyph (" + dictation.icon + ")");
            probe.graphic(tag, "recording and dictation", recording.iconColor, bg);
            // the pulse's trough for this scheme, the one the light pulses to (pulse() saw it do so); where the light gives
            // none, the one sampled in pulse()
            const trough = modes.trough ?? probe.trough;
            const dim = ColorUtils.mix(recording.iconColor, bg, trough);
            probe.graphic(tag, "the recording light at its pulse's trough, " + trough.toFixed(2), dim, bg);
        });

        probe.attempt(tag, "pomodoro", () => {
            const pRing = probe.find(pomodoro, "pomodoroRing");
            probe.verdict(pomodoro.running && probe.same(pRing.colPrimary, s.accent) && probe.same(probe.find(pomodoro, "pomodoroGlyph").color, s.accent)
                && probe.same(pRing.colSecondary, s.elementActive), tag + ": a running pomodoro rings in the accent on the bar's veil");
            probe.graphic(tag, "a running pomodoro", pRing.colPrimary, bg);
        });
    }

    // 1a: the recording light's pulse over a whole cycle; then Reduce Motion, turned on while it is dim
    property real trough: 1
    function pulse() {
        // its glyph by what it draws, so old code is measured too
        const glyph = probe.seek(probe.find(modes, "modeRecording"), o => o.text === "screen_record" && o.iconSize !== undefined);
        if (!glyph) {
            probe.verdict(false, "pulse: the recording light has no screen_record glyph");
            return probe.walk("dark", 0);
        }
        probe.capture(() => ({ "a": glyph.opacity }), () => {}, 1500, frames => {
            probe.trough = Math.min(...frames.map(f => f.a));
            probe.verdict(probe.trough < 0.95, "pulse: the recording light pulses, from 1 down to " + probe.trough.toFixed(2) + " over 1.5 s");
            probe.verdict(modes.trough !== undefined && Math.abs(probe.trough - modes.trough) <= 0.01,
                "pulse: its trough is the one its bar's scheme gives it, " + (modes.trough ?? NaN).toFixed(2));
            probe.dimmed(glyph, 0);
        });
    }
    function dimmed(glyph, tries) {
        if (glyph.opacity > 0.9 && tries < 100)
            return probe.later(20, () => probe.dimmed(glyph, tries + 1));
        const before = glyph.opacity;
        Config.options.appearance.reduceMotion = true;
        probe.later(100, () => {
            probe.verdict(before <= 0.9 && glyph.opacity === 1, "pulse: Reduce Motion turned on at " + before.toFixed(2) + " stops it lit in full: " + glyph.opacity.toFixed(2));
            Config.options.appearance.reduceMotion = false;
            probe.walk("dark", 0);
        });
    }

    // 2: the four cases and the solid bar, dark then light
    readonly property var cases: [[true, false], [false, false], [false, true]]
    function walk(mode, index) {
        if (index >= probe.cases.length) {
            if (mode === "dark") {
                probe.light();
                return probe.later(400, () => probe.walk("light", 0));
            }
            return probe.hints();
        }
        probe.solid = probe.cases[index][0];
        probe.flipped = probe.cases[index][1];
        probe.later(400, () => {
            const tag = mode + (probe.solid ? " solid" : probe.flipped ? " flipped" : " glass");
            probe.colours(tag);
            fixtureBar.grabToImage(result => {
                result.saveToFile(probe.work + "/bar-" + tag.replace(" ", "-") + ".png");
                probe.walk(mode, index + 1);
            });
        });
    }

    // 3: the scroll hint's tip opens away from the bar on every edge
    function hints() {
        const tip = probe.find(hint, "scrollHintTip") ?? {};
        const want = [[false, false, Edges.Bottom], [true, false, Edges.Top], [false, true, Edges.Right], [true, true, Edges.Left]];
        const got = want.map(([bottom, vertical, edge]) => {
            Config.options.bar.bottom = bottom;
            Config.options.bar.vertical = vertical;
            return tip.anchorEdges === edge;
        });
        Config.options.bar.bottom = false;
        Config.options.bar.vertical = false;
        probe.verdict(got.every(ok => ok), "the scroll hint's tip opens away from the bar, top, bottom, left and right: " + JSON.stringify(got));
        probe.plate(false);
    }

    // 4: a panel opens: its button's plate fades in, its ink and its text fixed
    function plate(reduce) {
        Config.options.appearance.reduceMotion = reduce;
        probe.open = false;
        probe.later(400, () => probe.capture(() => {
            const c = panel.background.color, t = probe.find(panel, "probePanelText").color;
            return { "plate": c.toString(), "ink": Qt.rgba(c.r, c.g, c.b, 1).toString(), "a": c.a, "text": t.toString() };
        }, () => probe.open = true, 400, frames => {
            const tag = reduce ? "open, Reduce Motion: " : "open: ";
            const limit = reduce ? 100 : Appearance.animation.elementMoveFast.duration;
            const m = probe.motion(frames, "plate");
            probe.verdict(m.count >= 2 && m.ms <= limit + m.frame, tag + "the plate fades in on the effects role, " + m.count + " frames of " + m.frame + " ms: "
                + frames.map(f => f.a.toFixed(3)).join(" "));
            probe.verdict(frames.slice(1).every(f => f.ink === frames[frames.length - 1].ink), tag + "only its alpha moves, its ink is the veil's throughout: "
                + Array.from(new Set(frames.map(f => f.ink))).join(" "));
            probe.verdict(frames.every(f => f.text === frames[0].text), tag + "the text does not move: " + Array.from(new Set(frames.map(f => f.text))).join(" "));
            if (!reduce)
                return probe.plate(true);
            Config.options.appearance.reduceMotion = false;
            probe.open = false;
            probe.tomato(false);
        }));
    }

    // 5: pomodoro starts: ring, glyph and time on one progress
    function tomato(reduce) {
        Config.options.appearance.reduceMotion = reduce;
        if (pomodoro.running)
            TimerService.togglePomodoro();
        probe.later(400, () => probe.capture(() => {
            const none = Qt.rgba(0, 0, 0, 0);
            const ring = probe.find(pomodoro, "pomodoroRing") ?? { "colPrimary": none }, glyph = probe.find(pomodoro, "pomodoroGlyph") ?? { "color": none };
            const time = probe.find(pomodoro, "pomodoroTime") ?? { "color": none };
            // plain numbers: a colour read off an item can be a reference that reads it again later
            const plain = c => ({ "r": c.r, "g": c.g, "b": c.b, "a": c.a });
            return { "lit": pomodoro.lit, "ring": plain(ring.colPrimary), "glyph": plain(glyph.color), "time": plain(time.color), "key": ring.colPrimary.toString() };
        }, () => TimerService.togglePomodoro(), 400, frames => {
            const tag = reduce ? "pomodoro, Reduce Motion: " : "pomodoro: ";
            const s = probe.s, limit = reduce ? 100 : Appearance.animation.elementMoveFast.duration;
            const m = probe.motion(frames, "key");
            probe.verdict(m.count >= 2 && m.ms <= limit + m.frame, tag + "it lights on the effects role, " + m.count + " frames of " + m.frame + " ms");
            const off = frames.filter(f => typeof f.lit !== "number" || !probe.same(f.ring, ColorUtils.mix(s.accent, s.inactive, f.lit))
                || !probe.same(f.glyph, f.ring) || !probe.same(f.time, ColorUtils.mix(s.fg, s.inactive, f.lit)));
            probe.verdict(off.length === 0, tag + "ring, glyph and time at one progress on every frame: " + frames.map(f => (typeof f.lit === "number" ? f.lit.toFixed(2) : "none")).join(" "));
            if (!reduce)
                return probe.tomato(true);
            Config.options.appearance.reduceMotion = false;
            probe.finish();
        }));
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
    function finish() {
        if (pomodoro.running)
            TimerService.togglePomodoro();
        console.log("PROBE DONE " + probe.failures);
        Qt.quit();
    }

    // stands in for Bar.qml's window: the scheme its widgets read off it, drawn on its faintest ground
    PanelWindow {
        id: host
        WlrLayershell.namespace: "quickshell:bar"
        anchors { left: true; right: true; top: true }
        exclusiveZone: 40
        implicitHeight: 40
        color: "transparent"
        readonly property BarScheme barScheme: BarScheme {
            flipped: probe.flipped
            animated: true
        }
        readonly property var barGlass: probe.solid ? null : ({ "flipped": probe.flipped, "tint": 0.3 })
        readonly property color barSurface: probe.ground()
        readonly property color barSurfaceTarget: host.barSurface
        readonly property string barWallpaper: ""

        Rectangle {
            id: fixtureBar
            anchors.fill: parent
            color: probe.ground()
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                spacing: Appearance.spacing.normal
                BarPanelButton {
                    id: panel
                    toggled: probe.open
                    contentItem: StyledText {
                        objectName: "probePanelText"
                        horizontalAlignment: Text.AlignHCenter
                        text: "Thu 4 Dec"
                        color: panel.colText
                    }
                }
                Media { id: media }
                Pomodoro { id: pomodoro }
                BatteryIndicator { id: battery }
                ModeIndicators { id: modes }
                V.Resource { id: vHot; iconName: "memory"; percentage: 0.95; warningThreshold: 90 }
                V.Resource { id: calm; iconName: "planner_review"; percentage: 0.2; warningThreshold: 90 }
                V.BatteryIndicator { id: vBattery }
                Item { Layout.fillWidth: true }
            }
            ScrollHint {
                id: hint
                reveal: true
                icon: "volume_up"
                tooltipText: "Scroll to change volume"
                side: "right"
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        onTriggered: {
            probe.waited++;
            if (probe.waited > 300) {
                console.log("FAIL setup: the config never loaded, or the recording and dictation lights never came on");
                return probe.finish();
            }
            // the lights are on: inner.sh runs a recorder and a dictation for them to find
            if (!Config.ready || !ScreenRecording.active || !modes.dictating)
                return;
            running = false;
            if (!pomodoro.running)
                TimerService.togglePomodoro();
            probe.later(800, () => probe.pulse());
        }
    }
}
QML

# what the lights look for: a recorder (pidof answers for one here, so no process is named after one that
# the founder's own bar would see) and a Kiri session on this session's dictation socket (tests/kiri-standin.py)
mkdir -p "$WORK/bin"
printf '#!/usr/bin/env bash\n[[ " $* " == *" wf-recorder "* ]] && echo 4242\n' > "$WORK/bin/pidof"
chmod +x "$WORK/bin/pidof"
cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
python3 -I "$REPO_ROOT/tests/kiri-standin.py" --state listening --hold < /dev/null > "$WORK/kiri.log" 2>&1 &
kiri=\$!
timeout 80 qs -p "$WORK/shell/widgets_probe.qml" > "$WORK/qs.log" 2>&1
kill "\$kiri" 2>/dev/null
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    WORK="$WORK" PROBE_PALETTE="$(jq -c . "$SHELL_ROOT/scripts/colors/palette.json")" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/koompi-shelld" QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" \
    XDG_CONFIG_HOME="$WORK/home/.config" XDG_STATE_HOME="$WORK/home/.local/state" XDG_CACHE_HOME="$WORK/home/.cache" XDG_DATA_HOME="$WORK/home/.local/share" \
    timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1600 --height 400 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
grep -E '^ DEBUG qml: (PASS|FAIL|NOTE|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q '^ DEBUG qml: PROBE DONE' <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -30 >&2
    fail "the bar's widgets are not in the bar's scheme, or the probe did not finish"
fi
if grep -qE 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type|module .* is not installed' <<< "$out"; then
    grep -E 'Binding loop|TypeError|ReferenceError|Cannot assign|is not a type|module .* is not installed' <<< "$out" | sort -u | head -20 >&2
    fail "a QML error while the widgets ran"
fi
(( failed )) || echo "ok   bar widgets: the bar's veil and text on open buttons, the accent and error pair on its graphics, 3:1 and 4.5:1 on its faintest ground, one progress for every switch"
exit $failed
