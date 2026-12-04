#!/usr/bin/env bash
# Settings > Displays offers each monitor the scales its mode takes, with the size they look like, and asks Keep or Revert after a change
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

for tool in kwin_wayland qs dbus-run-session jq setsid; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit 0; }
done

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

WORK="$(mktemp -d)" || { echo "FAIL: mktemp -d failed" >&2; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/run" "$WORK/home/.local/bin" "$WORK/xdg/config/koompi" "$WORK/xdg/config/hypr" \
    "$WORK/xdg/state/quickshell/user" "$WORK/xdg/cache" "$WORK/xdg/data"
chmod 700 "$WORK/run"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
echo greeted > "$WORK/xdg/state/quickshell/user/first_run.txt"
echo '{"language": {"ui": "en_US"}, "windows": {"workspaceHelp": false}}' > "$WORK/xdg/config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"

# the laptop panel is 300x190 mm (about 160 ppi), the HDMI display 530x300 mm (about 92 ppi)
jq 'map(.name |= (if . == "eDP-1" then "Virtual-0" else "Virtual-1" end))
    | .[0].physicalWidth = 300 | .[0].physicalHeight = 190 | .[1].physicalWidth = 530 | .[1].physicalHeight = 300' \
    "$REPO_ROOT/tests/displays-monitors.json" > "$WORK/state.json"
cp "$REPO_ROOT/tests/displays-hyprctl" "$WORK/bin/hyprctl"
chmod +x "$WORK/bin"/*
cat > "$WORK/home/.local/bin/koompi-displays" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$WORK/tool.log"
exec "$REPO_ROOT/dots/.local/bin/koompi-displays" "\$@"
SH
chmod +x "$WORK/home/.local/bin/koompi-displays"

cat > "$WORK/shell/scale_probe.qml" <<'QML'
//@ pragma UseQApplication
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import Quickshell
import QtQuick
import qs.services
import qs.modules.common
import qs.modules.settings

ShellRoot {
    id: probe
    property int ticks: 0
    property int step: 0
    property int stepStarted: 0
    readonly property string flags: Quickshell.env("PROBE_DIR")
    readonly property string ignored: flags + "/state.json.ignore"
    property var saved: null

    FloatingWindow {
        visible: true
        implicitWidth: 900
        implicitHeight: 1000
        DisplaysConfig {
            id: page
            anchors.fill: parent
        }
    }

    function walk(item, visit) {
        visit(item);
        for (let i = 0; i < item.children.length; i++) probe.walk(item.children[i], visit);
    }

    function find(root, type, test) {
        let hit = null;
        probe.walk(root, x => { if (!hit && String(x).startsWith(type) && (!test || test(x))) hit = x; });
        return hit;
    }

    function verdict(ok, text) { console.log((ok ? "PASS " : "FAIL ") + text); }

    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b); }

    function block(name) {
        let found = null;
        probe.walk(page, item => { if (item.screenInfo !== undefined && item.screenInfo.name === name) found = item; });
        return found;
    }

    function scaleRow(name) { return probe.find(probe.block(name), "DisplaysScaleRow"); }

    function rateRow(name) { return probe.find(probe.block(name), "ContentSubsection", x => x.title === Translation.tr("Refresh rate")); }

    function shown(row, type) {
        const found = [];
        probe.walk(row, x => { if (String(x).startsWith(type) && x.visible && x.width > 0) found.push(x); });
        return found;
    }

    function pills(row) { return probe.shown(row, "SelectionGroupButton"); }

    function lines(row) { return probe.shown(row, "StyledRadioButton"); }

    function choice(row, percent) {
        return row.segmented ? probe.pills(row).find(x => x.buttonText.startsWith(percent))
            : probe.lines(row).find(x => x.description.startsWith(percent));
    }

    function picked(row) {
        return row.segmented ? probe.pills(row).filter(x => x.toggled).map(x => x.buttonText).join(",")
            : probe.lines(row).filter(x => x.checked).map(x => x.description).join(",");
    }

    function strip(row) { return probe.find(row, "NoticeBox"); }

    function waits(row) { return probe.strip(row) !== null && probe.strip(row).visible; }

    function details(name) {
        let text = "";
        probe.walk(probe.block(name), x => { if (typeof x.text === "string" && /^\d+x\d+@[\d.]+Hz/.test(x.text)) text = x.text; });
        return text;
    }

    function shows(message) {
        let seen = false;
        probe.walk(page, x => { if (x.text === message && x.visible) seen = true; });
        return seen;
    }

    function settled(row, n) { return page.pending === null && page.busy === 0 && row.currentN === n; }

    function touch(...paths) { Quickshell.execDetached(["touch", ...paths]); }

    function remove(...paths) { Quickshell.execDetached(["rm", "-f", ...paths]); }

    function loaded() {
        return page.hyprMonitors["Virtual-1"] !== undefined && Config.ready && probe.ticks > 24 && probe.scaleRow("Virtual-1") !== null;
    }

    function checkChoices() {
        const hdmi = probe.scaleRow("Virtual-1");
        const edp = probe.scaleRow("Virtual-0");
        probe.verdict(hdmi.visible && edp.visible, "both monitors show a Scale row");
        const rate = probe.rateRow("Virtual-1");
        probe.verdict(rate.visible && hdmi.mapToItem(page, 0, 0).y < rate.mapToItem(page, 0, 0).y, "the Scale row sits above Refresh rate");
        probe.verdict(probe.same(hdmi.choices.map(c => c.n), [120, 150, 180, 200]),
            "1920x1080 offers 100, 125, 150 and 1.75 snapped to 167 (200/120), and not 200, which leaves 960x540: " + JSON.stringify(hdmi.choices.map(c => c.n)));
        probe.verdict(probe.same(hdmi.choices.map(c => hdmi.sizeText(c)), ["Looks like 1920x1080", "Looks like 1536x864", "Looks like 1280x720", "Looks like 1152x648"]),
            "each choice says the size it looks like");
        probe.verdict(probe.same(hdmi.choices.map(c => hdmi.percentText(c)), ["100% · Recommended", "125%", "150%", "167%"]),
            "the 24-inch display recommends 100%, as Hyprland's auto would: " + JSON.stringify(hdmi.choices.map(c => hdmi.percentText(c))));
        probe.verdict(probe.same(edp.choices.filter(c => c.recommended).map(c => c.n), [180]), "the 160 ppi laptop recommends 150%");
        probe.verdict(probe.picked(hdmi).startsWith("125%"), "125% is picked, the scale it runs at, got " + JSON.stringify(probe.picked(hdmi)));
        probe.verdict(probe.details("Virtual-1").includes("Scale 125%"), "the line above the rows says Scale 125%, got " + JSON.stringify(probe.details("Virtual-1")));
        probe.verdict(hdmi.segmented ? probe.pills(hdmi).length === 4 && probe.lines(hdmi).length === 0
            : probe.lines(hdmi).length === 4 && probe.pills(hdmi).length === 0,
            "four choices show as " + (hdmi.segmented ? "four pills" : "four lines, since four pills do not fit " + hdmi.width + " px"));
        probe.verdict(probe.lines(hdmi).every(x => x.width + 1 >= x.implicitWidth) && probe.pills(hdmi).every(x => x.x + x.width <= hdmi.width + 1),
            "no choice is cut at the page's edge");
        const pills = probe.pills(hdmi).sort((p, q) => p.x - q.x);
        probe.verdict(pills.every((p, i) => i === 0 || pills[i - 1].x + pills[i - 1].width <= p.x + 0.5) && pills.every(p => probe.holds(p)),
            "each pill holds both its lines and no pill covers another: " + JSON.stringify(pills.map(p => [Math.round(p.x), Math.round(p.width), Math.round(p.height)])));
    }

    function showMode(mode) {
        probe.saved = probe.saved ?? page.hyprMonitors;
        page.hyprMonitors = Object.assign({}, probe.saved, { "Virtual-0": Object.assign({}, probe.saved["Virtual-0"], mode) });
    }

    function checkAligned() {
        const row = probe.scaleRow("Virtual-0");
        const starts = [];
        probe.walk(row, x => { if (x.visible && typeof x.text === "string" && x.text.startsWith("Looks like")) starts.push(Math.round(x.mapToItem(row, 0, 0).x)); });
        probe.verdict(starts.length === 7 && starts.every(x => x === starts[0]), "in the list every size starts at one edge: " + JSON.stringify(starts));
        page.hyprMonitors = probe.saved;
    }

    function checkThree() {
        const row = probe.scaleRow("Virtual-0");
        const pills = probe.pills(row).sort((p, q) => p.x - q.x);
        probe.verdict(row.segmented && pills.length === 3 && probe.lines(row).length === 0,
            "1680x1050's three choices show as three pills, " + row.choices.length + " choices, " + pills.length + " pills in " + Math.round(row.width) + " px");
        probe.verdict(pills.length === 3 && pills.every((p, i) => i === 0 || pills[i - 1].x + pills[i - 1].width <= p.x + 0.5) && pills.every(p => probe.holds(p))
            && pills.every(p => Math.abs(p.height - pills[0].height) < 0.5),
            "each of them holds both its lines, none covers another, all one height: " + JSON.stringify(pills.map(p => [Math.round(p.x), Math.round(p.width), Math.round(p.height)])));
    }

    // a text inside box, by the larger of its laid-out and its natural size, since a layout can squeeze the box but not the glyphs
    function holds(box) {
        let ok = true;
        probe.walk(box, x => {
            if (x === box || typeof x.text !== "string" || x.text === "" || !x.visible) return;
            const p = x.mapToItem(box, 0, 0);
            ok = ok && p.x >= -0.5 && p.y >= -0.5 && p.x + Math.max(x.width, x.implicitWidth) <= box.width + 0.5
                && p.y + Math.max(x.height, x.implicitHeight) <= box.height + 0.5;
        });
        return ok;
    }

    function checkOtherModes() {
        const before = page.hyprMonitors;
        const big = Object.assign({}, before["Virtual-0"], { width: 3840, height: 2160, scale: 1.5, physicalWidth: 600, physicalHeight: 340 });
        page.hyprMonitors = Object.assign({}, before, { "Virtual-0": big });
        const edp = probe.scaleRow("Virtual-0");
        probe.verdict(probe.same(edp.choices.map(c => c.n), [120, 150, 180, 200, 240, 300, 360]), "a 4K panel offers up to 300%, 1280x720: " + JSON.stringify(edp.choices.map(c => c.n)));
        probe.verdict(!edp.segmented && probe.lines(edp).length === 7, "seven choices show as a list of seven lines");
        const qhd = Object.assign({}, big, { width: 2560, height: 1440, scale: 1 });
        page.hyprMonitors = Object.assign({}, before, { "Virtual-0": qhd });
        probe.verdict(probe.same(probe.scaleRow("Virtual-0").choices.map(c => c.n), [120, 150, 192, 200, 240]),
            "2560x1440 offers 160% where 150% would leave part pixels: " + JSON.stringify(probe.scaleRow("Virtual-0").choices.map(c => c.n)));
        const small = Object.assign({}, big, { width: 1366, height: 768, scale: 1 });
        page.hyprMonitors = Object.assign({}, before, { "Virtual-0": small });
        probe.verdict(!probe.scaleRow("Virtual-0").visible, "1366x768 has nothing above 100% that leaves 1024x640, so no Scale row");
        page.hyprMonitors = before;
        probe.choice(probe.scaleRow("Virtual-1"), "150%").clicked();
    }

    function checkStrip() {
        const row = probe.scaleRow("Virtual-1");
        const notice = probe.strip(row);
        probe.verdict(notice.text.includes(Translation.tr("Keep this scale?")), "the strip asks Keep this scale?, got " + JSON.stringify(notice.text));
        probe.verdict(notice.text.includes("150% now") && notice.text.includes("back to 125%"), "it names the scale now and the one it goes back to");
        probe.verdict(page.secondsLeft > 0 && page.secondsLeft <= 8, "it counts down from the tool's seconds, got " + page.secondsLeft);
        probe.verdict(probe.find(probe.rateRow("Virtual-1"), "NoticeBox")?.visible !== true, "the refresh rate row asks nothing");
        probe.verdict(probe.picked(row).startsWith("150%"), "150% is picked while it waits");
        probe.choice(row, "100%").clicked();
        probe.find(probe.rateRow("Virtual-1"), "SelectionGroupButton", x => x.buttonText === "75 Hz").clicked();
        probe.verdict(page.busy === 0, "another scale or a rate while it waits starts no tool call");
        probe.find(notice, "RippleButtonWithIcon", x => x.mainText === Translation.tr("Keep")).clicked();
    }

    function checkKept() {
        const row = probe.scaleRow("Virtual-1");
        probe.verdict(!probe.waits(row), "Keep closes the strip");
        probe.verdict(probe.details("Virtual-1").includes("Scale 150%"), "the line above says Scale 150%, got " + JSON.stringify(probe.details("Virtual-1")));
        probe.choice(row, "125%").clicked();
    }

    function checkTimedOut() {
        probe.verdict(!probe.waits(probe.scaleRow("Virtual-1")), "with no answer the strip goes away by itself");
        probe.verdict(probe.picked(probe.scaleRow("Virtual-1")).startsWith("150%"), "and 150% is picked again");
        probe.touch(probe.ignored);
    }

    function checkError() {
        const message = page.failure.message;
        probe.verdict(message === "Virtual-1 did not switch to scale 1.25", "a switch the compositor ignored says so under the row, got " + JSON.stringify(message));
        probe.verdict(probe.shows(message), "and the message is on screen");
        probe.remove(probe.ignored);
    }

    function delayed(ticks) { return () => probe.ticks - probe.stepStarted >= ticks; }

    readonly property var steps: [
        { until: () => probe.loaded(), run: () => { probe.checkChoices(); probe.showMode({ width: 1680, height: 1050, scale: 1, physicalWidth: 470, physicalHeight: 300 }); } },
        { until: probe.delayed(4), run: () => { probe.checkThree(); probe.showMode({ width: 3840, height: 2160, scale: 1.5, physicalWidth: 600, physicalHeight: 340 }); } },
        { until: probe.delayed(4), run: () => { probe.checkAligned(); probe.checkOtherModes(); } },
        { until: () => probe.waits(probe.scaleRow("Virtual-1")), run: () => probe.checkStrip() },
        { until: () => probe.settled(probe.scaleRow("Virtual-1"), 180), run: () => probe.checkKept() },
        { until: () => probe.waits(probe.scaleRow("Virtual-1")), run: () => {} },
        { until: () => probe.settled(probe.scaleRow("Virtual-1"), 180), run: () => probe.checkTimedOut(), max: 120 },
        { until: probe.delayed(6), run: () => probe.choice(probe.scaleRow("Virtual-1"), "125%").clicked() },
        { until: () => page.failure !== null && page.failure.row === "Virtual-1/scale", run: () => probe.checkError() },
        { until: probe.delayed(6), run: () => { console.log("PROBE DONE"); Qt.quit(); } }
    ]

    Timer {
        interval: 250
        running: true
        repeat: true
        onTriggered: {
            probe.ticks++;
            const current = probe.steps[probe.step];
            if (!current) return;
            if (current.until()) {
                probe.step++;
                probe.stepStarted = probe.ticks;
                current.run();
            } else if (probe.ticks - probe.stepStarted > (current.max ?? 80)) {
                console.log("FAIL step " + probe.step + " never happened, pending " + JSON.stringify(page.pending) + ", failure " + JSON.stringify(page.failure));
                Qt.quit();
            }
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/shell"
qs -p "$WORK/shell/scale_probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" HOME="$WORK/home" QT_NO_XDG_DESKTOP_PORTAL=1 KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland \
    XDG_RUNTIME_DIR="$WORK/run" XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" \
    XDG_CACHE_HOME="$WORK/xdg/cache" XDG_DATA_HOME="$WORK/xdg/data" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    HYPRCTL_STATE="$WORK/state.json" HYPRCTL_EVAL_LOG="$WORK/eval.log" PROBE_DIR="$WORK" KOOMPI_DISPLAYS_CONFIRM_SECONDS=8 \
    timeout 180 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --output-count 2 \
        --width 1920 --height 1200 --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
grep -q 'PROBE DONE' <<< "$out" || fail "the probe never finished"
grep -q '^ DEBUG qml: FAIL' <<< "$out" && fail "the Scale row does not match the contract above"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type' <<< "$out" | head -5)"
[[ -z "$errors" ]] || fail "the page logged QML errors: $errors"

saved=$'hl.monitor({\n    output = "desc:BOE 0x0CE0",\n    mode = "1920x1200@60",\n    position = "0x0",\n    scale = 1,\n    transform = 0\n})\nhl.monitor({\n    output = "desc:WAM HDMI 18250023",\n    mode = "1920x1080@60",\n    position = "1920x0",\n    scale = 1.5,\n    transform = 0\n})'
[[ "$(tail -n +3 "$WORK/xdg/config/hypr/monitors.lua" 2> /dev/null)" == "$saved" ]] \
    || fail "monitors.lua is not the layout of the one scale that was kept: $(cat "$WORK/xdg/config/hypr/monitors.lua" 2> /dev/null)"
first="$(sed -n 1p "$WORK/eval.log")"
[[ "$first" == 'hl.monitor({output = "desc:WAM HDMI 18250023", mode = "1920x1080@60", position = "1920x0", scale = 1.5, transform = 0})' ]] \
    || fail "the page's first request was not the tool's switch of that display alone to 1.5: '$first'"
calls=$'scale Virtual-1 1.5\nkeep\nscale Virtual-1 1.25\nrevert\nscale Virtual-1 1.25'
[[ "$(cat "$WORK/tool.log" 2> /dev/null)" == "$calls" ]] || fail "the page ran other tool calls than these, in this order: $(tr '\n' '|' < "$WORK/tool.log" 2> /dev/null)"

if (( failed )); then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    exit 1
fi
echo "ok   displays page: a Scale row per monitor with the scales its mode takes, the size each looks like, Keep or Revert after a change"
