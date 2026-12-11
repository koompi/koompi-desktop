#!/usr/bin/env bash
# Settings > Displays: Extend or Mirror when two displays are on, a Resolution list with the display's own size marked, Rotation for an
# external display, and one Keep or Revert bar under the row that made the change, naming it; DISPLAYS_SHOTS=<dir> saves a PNG per state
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

jq 'map(.name |= (if . == "eDP-1" then "Virtual-0" else "Virtual-1" end))' "$REPO_ROOT/tests/displays-monitors.json" > "$WORK/state.json"
cp "$REPO_ROOT/tests/displays-hyprctl" "$WORK/bin/hyprctl"
chmod +x "$WORK/bin"/*
cat > "$WORK/home/.local/bin/koompi-displays" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$WORK/tool.log"
exec "$REPO_ROOT/dots/.local/bin/koompi-displays" "\$@"
SH
chmod +x "$WORK/home/.local/bin/koompi-displays"

cat > "$WORK/shell/modes_probe.qml" <<'QML'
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
    readonly property string shots: Quickshell.env("DISPLAYS_SHOTS") ?? ""

    FloatingWindow {
        visible: true
        implicitWidth: 900
        implicitHeight: probe.shots !== "" ? 2200 : 1000
        Rectangle {
            id: backdrop
            anchors.fill: parent
            color: Appearance.colors.colLayer1
            DisplaysConfig {
                id: page
                anchors.fill: parent
            }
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

    function all(root, type) {
        const found = [];
        probe.walk(root, x => { if (String(x).startsWith(type) && x.visible && x.width > 0) found.push(x); });
        return found;
    }

    function verdict(ok, text) { console.log((ok ? "PASS " : "FAIL ") + text); }

    function same(a, b) { return JSON.stringify(a) === JSON.stringify(b); }

    function shot(name) {
        if (probe.shots !== "") backdrop.grabToImage(r => r.saveToFile(`${probe.shots}/${name}.png`));
    }

    function block(name) {
        let found = null;
        probe.walk(page, item => { if (item.screenInfo !== undefined && item.screenInfo.name === name) found = item; });
        return found;
    }

    function mirrorRow() { return probe.find(page, "DisplaysMirrorRow"); }

    function resolutionRow(name) { return probe.find(probe.block(name), "DisplaysResolutionRow"); }

    function rotationRow(name) { return probe.find(probe.block(name), "DisplaysRotationRow"); }

    function pill(row, text) { return probe.all(row, "SelectionGroupButton").find(x => x.buttonText === text); }

    function toggled(row) { return probe.all(row, "SelectionGroupButton").filter(x => x.toggled).map(x => x.buttonText).join(","); }

    function radios(row) { return probe.all(row, "StyledRadioButton"); }

    function bars() { return probe.all(page, "NoticeBox"); }

    function barIn(row) { return probe.bars().length === 1 && probe.find(row, "NoticeBox") === probe.bars()[0]; }

    function shows(text) {
        let seen = false;
        probe.walk(page, x => { if (x.text === text && x.visible && x.width > 0) seen = true; });
        return seen;
    }

    function details(name) {
        let text = "";
        probe.walk(probe.block(name), x => { if (typeof x.text === "string" && /^\d+x\d+@[\d.]+Hz/.test(x.text)) text = x.text; });
        return text;
    }

    function settled() { return page.pending === null && page.busy === 0; }

    function loaded() {
        return page.hyprMonitors["Virtual-1"] !== undefined && Config.ready && probe.ticks > 24 && probe.resolutionRow("Virtual-1") !== null;
    }

    function checkPage() {
        const mirror = probe.mirrorRow();
        probe.verdict(mirror.visible && probe.toggled(mirror) === "Extend", "two displays on: Extend or Mirror shows, Extend picked, got " + probe.toggled(mirror));
        probe.verdict(mirror.mapToItem(page, 0, 0).y < probe.block("Virtual-0").mapToItem(page, 0, 0).y, "the choice is at the top of the page, above the displays");
        probe.verdict(probe.shows("Mirror shows Virtual-0 on the others"), "it says which display Mirror shows");
        const res = probe.resolutionRow("Virtual-1");
        probe.verdict(res.visible && probe.same(res.choices.map(c => c.size), ["1920x1080", "1366x768", "1280x720"]),
            "the HDMI display offers its own size and the two of its shape at least 1024 wide: " + JSON.stringify(res.choices.map(c => c.size)));
        probe.verdict(probe.same(res.choices.map(c => c.best), [true, false, false]) && probe.shows("Best for this display"), "its own size is marked Best for this display");
        probe.verdict(probe.radios(res).filter(x => x.checked).map(x => x.description).join() === "1920x1080", "1920x1080, the size it runs at, is picked");
        probe.verdict(!probe.resolutionRow("Virtual-0").visible, "the laptop lists one size and shows no Resolution row");
        const turn = probe.rotationRow("Virtual-1");
        probe.verdict(turn.visible && probe.same(probe.all(turn, "SelectionGroupButton").map(x => x.buttonText), ["Standard", "90°", "180°", "270°"]),
            "the external display offers Standard, 90°, 180° and 270°");
        probe.verdict(probe.toggled(turn) === "Standard", "Standard is picked");
        probe.verdict(probe.bars().length === 0, "nothing asks to keep anything yet");
        probe.shot("two-displays");
        probe.radios(res).find(x => x.description === "1280x720").clicked();
    }

    function checkModeBar() {
        const res = probe.resolutionRow("Virtual-1");
        const bar = probe.bars()[0];
        probe.verdict(probe.barIn(res), "one bar on the page, under Resolution");
        probe.verdict(bar.text.includes(Translation.tr("Keep this resolution?")) && bar.text.includes("1280x720 now") && bar.text.includes("back to 1920x1080"),
            "it asks Keep this resolution? and names the new and the old size: " + JSON.stringify(bar.text));
        probe.verdict(probe.radios(res).filter(x => x.checked).map(x => x.description).join() === "1280x720", "1280x720 is picked while it waits");
        probe.pill(probe.rotationRow("Virtual-1"), "90°").clicked();
        probe.pill(probe.mirrorRow(), "Mirror").clicked();
        probe.verdict(page.busy === 0, "a rotation or Mirror while it waits starts no tool call");
        probe.shot("resolution-waiting");
        probe.find(bar, "RippleButtonWithIcon", x => x.mainText === Translation.tr("Revert")).clicked();
    }

    function checkReverted() {
        probe.verdict(probe.details("Virtual-1").startsWith("1920x1080@"), "Revert puts 1920x1080 back, got " + probe.details("Virtual-1"));
        probe.pill(probe.rotationRow("Virtual-1"), "90°").clicked();
    }

    function checkRotateBar() {
        const bar = probe.bars()[0];
        probe.verdict(probe.barIn(probe.rotationRow("Virtual-1")), "the bar moves under Rotation");
        probe.verdict(bar.text.includes(Translation.tr("Keep this rotation?")) && bar.text.includes("90° now") && bar.text.includes("back to Standard"),
            "it asks Keep this rotation? and names 90° and Standard: " + JSON.stringify(bar.text));
        probe.verdict(probe.toggled(probe.rotationRow("Virtual-1")) === "90°", "90° is picked while it waits");
        probe.find(bar, "RippleButtonWithIcon", x => x.mainText === Translation.tr("Revert")).clicked();
    }

    function checkMirrorBar() {
        const bar = probe.bars()[0];
        probe.verdict(probe.barIn(probe.mirrorRow()), "Mirror's bar is under the choice at the top");
        probe.verdict(bar.text.includes(Translation.tr("Keep Mirror?")) && bar.text.includes("Mirror now") && bar.text.includes("back to Extend"),
            "it asks Keep Mirror? and says Extend comes back: " + JSON.stringify(bar.text));
        probe.verdict(probe.toggled(probe.mirrorRow()) === "Mirror", "Mirror is picked while it waits");
        probe.find(bar, "RippleButtonWithIcon", x => x.mainText === Translation.tr("Keep")).clicked();
    }

    function mirrored() { return probe.settled() && page.hyprMonitors["Virtual-1"]?.mirrorOf === "0"; }

    function checkMirrored() {
        probe.verdict(probe.toggled(probe.mirrorRow()) === "Mirror", "after Keep, Mirror stays picked");
        probe.verdict(!probe.resolutionRow("Virtual-1").visible && !probe.rotationRow("Virtual-1").visible,
            "the mirror's card hides what would not show on it");
        probe.verdict(probe.details("Virtual-1").includes("Mirrors Virtual-0"), "its line says it mirrors Virtual-0, got " + probe.details("Virtual-1"));
        probe.shot("mirrored");
        probe.pill(probe.mirrorRow(), "Extend").clicked();
    }

    function checkExtendBar() {
        const bar = probe.bars()[0];
        probe.verdict(probe.barIn(probe.mirrorRow()) && bar.text.includes(Translation.tr("Keep Extend?")) && bar.text.includes("back to Mirror"),
            "Extend asks Keep Extend? under the choice: " + JSON.stringify(bar.text));
        probe.find(bar, "RippleButtonWithIcon", x => x.mainText === Translation.tr("Keep")).clicked();
    }

    function extended() { return probe.settled() && page.hyprMonitors["Virtual-1"]?.mirrorOf === "none"; }

    function checkExtended() {
        probe.verdict(probe.toggled(probe.mirrorRow()) === "Extend" && probe.resolutionRow("Virtual-1").visible, "Extend is back and the card shows its rows");
        const one = {};
        one["Virtual-0"] = page.hyprMonitors["Virtual-0"];
        page.hyprMonitors = one;
    }

    function checkOne() {
        probe.verdict(!probe.mirrorRow().visible, "with one display on, there is no Extend or Mirror");
        probe.shot("one-display");
    }

    function delayed(ticks) { return () => probe.ticks - probe.stepStarted >= ticks; }

    function waiting(kind) { return () => page.pending?.kind === kind && probe.bars().length === 1; }

    readonly property var steps: [
        { until: () => probe.loaded(), run: () => probe.checkPage() },
        { until: probe.waiting("mode"), run: () => probe.checkModeBar() },
        { until: () => probe.settled() && page.hyprMonitors["Virtual-1"]?.width === 1920, run: () => probe.checkReverted() },
        { until: probe.waiting("rotate"), run: () => probe.checkRotateBar() },
        { until: () => probe.settled() && page.hyprMonitors["Virtual-1"]?.transform === 0, run: () => probe.pill(probe.mirrorRow(), "Mirror").clicked() },
        { until: probe.waiting("mirror"), run: () => probe.checkMirrorBar() },
        { until: () => probe.mirrored(), run: () => {} },
        { until: probe.delayed(6), run: () => probe.checkMirrored() },
        { until: probe.waiting("extend"), run: () => probe.checkExtendBar() },
        { until: () => probe.extended(), run: () => {} },
        { until: probe.delayed(6), run: () => probe.checkExtended() },
        { until: probe.delayed(4), run: () => probe.checkOne() },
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
qs -p "$WORK/shell/modes_probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" HOME="$WORK/home" QT_NO_XDG_DESKTOP_PORTAL=1 KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland \
    XDG_RUNTIME_DIR="$WORK/run" XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" \
    XDG_CACHE_HOME="$WORK/xdg/cache" XDG_DATA_HOME="$WORK/xdg/data" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/run/no-system-bus" \
    HYPRCTL_STATE="$WORK/state.json" HYPRCTL_EVAL_LOG="$WORK/eval.log" PROBE_DIR="$WORK" KOOMPI_DISPLAYS_CONFIRM_SECONDS=8 \
    ${DISPLAYS_SHOTS:+DISPLAYS_SHOTS="$DISPLAYS_SHOTS"} \
    timeout 180 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --output-count 2 \
        --width 1920 --height 1200 --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
grep -q 'PROBE DONE' <<< "$out" || fail "the probe never finished"
grep -q '^ DEBUG qml: FAIL' <<< "$out" && fail "the Displays page does not match the contract above"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not installed|is not defined' <<< "$out" | head -5)"
[[ -z "$errors" ]] || fail "the page logged QML errors: $errors"

saved=$'hl.monitor({\n    output = "desc:BOE 0x0CE0",\n    mode = "1920x1200@60",\n    position = "0x0",\n    scale = 1,\n    transform = 0\n})\nhl.monitor({\n    output = "desc:WAM HDMI 18250023",\n    mode = "1920x1080@60",\n    position = "1920x0",\n    scale = 1.25,\n    transform = 0\n})'
[[ "$(tail -n +3 "$WORK/xdg/config/hypr/monitors.lua" 2> /dev/null)" == "$saved" ]] \
    || fail "after Mirror and then Extend were kept, monitors.lua is not the extended layout: $(cat "$WORK/xdg/config/hypr/monitors.lua" 2> /dev/null)"
calls=$'mode Virtual-1 1280x720\nrevert\nrotate Virtual-1 90\nrevert\nmirror all Virtual-0\nkeep\nextend\nkeep'
[[ "$(cat "$WORK/tool.log" 2> /dev/null)" == "$calls" ]] || fail "the page ran other tool calls than these, in this order: $(tr '\n' '|' < "$WORK/tool.log" 2> /dev/null)"

if (( failed )); then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    exit 1
fi
echo "ok   displays page: Extend or Mirror at the top, Resolution with the best size marked, Rotation for an external display, one bar naming the change"
