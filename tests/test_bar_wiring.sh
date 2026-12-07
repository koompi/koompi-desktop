#!/usr/bin/env bash
# J22: the bar's right end is in one fixed order and wired to the one right panel.
# Left to right: mode lights, update glyph, Wi-Fi, clock. The clock is the panel's
# only door on the bar (the Q cut list, cut 1) and carries the unread dot; there is
# no panel button, sliders glyph or bell. Headless: KWin's virtual backend hosts a
# nested shell; the probe forces the modes on, clicks the real buttons (QML click())
# and reads the item tree; every mode light has a click, and one on Keep awake turns
# it off. BAR_SHOT=<path> keeps the bar image with every mode lit.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
BAR="$SHELL_ROOT/modules/koompi/bar"
VBAR="$SHELL_ROOT/modules/koompi/verticalBar"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

# --- source ------------------------------------------------------------------
if grep -rn 'rightSidebarButton' "$SHELL_ROOT" --include='*.qml' >&2; then
    fail "something still names rightSidebarButton, the panel button this job removes"
fi
grep -q 'sidebarRightOpen = !GlobalStates.sidebarRightOpen' "$BAR/BarContent.qml" || fail "BarContent.qml: the clock does not toggle sidebarRightOpen"
grep -q 'controlCenterOpen' "$BAR/BarContent.qml" "$VBAR/VerticalBarContent.qml" && fail "a bar button still names controlCenterOpen; there is one panel"
grep -q 'sidebarRightOpen = !GlobalStates.sidebarRightOpen' "$VBAR/VerticalBarContent.qml" || fail "VerticalBarContent.qml: the clock does not toggle sidebarRightOpen"
for f in "$BAR/ClockWidget.qml" "$VBAR/VerticalClockWidget.qml"; do
    grep -q 'NotificationUnreadCount' "$f" || fail "${f#"$SHELL_ROOT"/} carries no unread dot"
done
grep -q 'DateTime.uptime' "$SHELL_ROOT/modules/settings/About.qml" || fail "About.qml has no uptime row"
# the probe clicks the horizontal bar's Wi-Fi; the vertical bar must draw the same NetworkIndicator, not a bare glyph
for f in "$BAR/BarContent.qml" "$VBAR/VerticalBarContent.qml"; do
    grep -q 'NetworkIndicator' "$f" || fail "${f##*/} draws its own network glyph instead of NetworkIndicator"
    grep -q 'text: Network.materialSymbol' "$f" && fail "${f##*/} has a bare network glyph with no click"
done
# the input source shows only with two Hyprland layouts, which the probe's KWin has none of
grep -q 'switchxkblayout' "$BAR/HyprlandXkbIndicator.qml" || fail "the input source does not switch layout on a click"
for f in "$BAR"/*.qml "$VBAR"/*.qml; do
    n="$(wc -l < "$f")"
    (( n <= 400 )) || fail "${f#"$REPO_ROOT"/} is $n lines, cap is 400"
done
echo "ok   source: no rightSidebarButton, the clock toggles the right panel in both bars and carries the dot, both bars draw NetworkIndicator, the input source switches, uptime in About"

# --- headless ----------------------------------------------------------------
if ! command -v qs >/dev/null 2>&1 || ! command -v kwin_wayland >/dev/null 2>&1; then
    echo "skip: needs qs and kwin_wayland for the headless bar probe"
    exit $failed
fi

WORK="$(mktemp -d)" || { fail "mktemp -d failed"; exit 1; }
trap '(( failed )) && echo "kept $WORK" >&2 || rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/xdg/config" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/xdg/data" "$WORK/bin" "$WORK/out" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
ln -s "$(command -v sleep)" "$WORK/bin/wf-recorder"
chmod +x "$WORK/bin"/koompi-shelld

cat > "$WORK/shell/wiring_probe.qml" <<'QML'
import Quickshell
import QtQuick
import qs
import qs.services
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property string out: Quickshell.env("PROBE_OUT")
    property int ticks: 0
    property int stage: 0
    property int mark: 0

    Bar { id: bar }
    BatteryIndicator { id: battery }

    function findNamed(obj, name) {
        if (obj.objectName === name) return obj;
        const list = obj.data;
        for (let i = 0; list && i < list.length; i++) {
            const found = probe.findNamed(list[i], name);
            if (found) return found;
        }
        return null;
    }

    function verdict(ok, text) { console.log((ok ? "PASS " : "FAIL ") + text); }

    function span(win, name) {
        const item = probe.findNamed(win.contentItem, name);
        if (!item) return null;
        const p = item.mapToItem(null, 0, 0);
        return { item: item, left: p.x, right: p.x + item.width, shown: item.visible && item.width > 0 };
    }

    function checkOrder(win) {
        const names = ["modeRecording", "modeKeepAwake", "modeDoNotDisturb", "modeDictation",
                       "updateBadge", "networkIndicator", "clockButton"];
        let prev = null;
        let ok = true;
        let line = "";
        for (const name of names) {
            const s = probe.span(win, name);
            if (!s || !s.shown) { probe.verdict(false, name + " is not on the bar: found=" + !!s + (s ? " visible=" + s.item.visible + " w=" + s.item.width : "")); ok = false; continue; }
            line += name + " " + Math.round(s.left) + ".." + Math.round(s.right) + "  ";
            if (prev && s.left < prev.right - 0.5) { probe.verdict(false, name + " starts at " + s.left + " before " + prev.name + " ends at " + prev.right); ok = false; }
            prev = { name: name, right: s.right };
        }
        probe.verdict(ok, "order and no overlap, left to right: " + line);
        probe.verdict(probe.findNamed(win.contentItem, "rightSidebarButton") === null, "no panel button on the bar");
        const clock = probe.span(win, "clockButton");
        probe.verdict(clock && clock.item.width >= 24 && clock.item.height >= 24,
            "the clock is a hit area of 24px or more: " + (clock ? clock.item.width + "x" + clock.item.height : "none"));
    }

    function checkClicks(win) {
        const clock = probe.findNamed(win.contentItem, "clockButton");
        GlobalStates.sidebarRightOpen = false;
        clock.click();
        probe.verdict(GlobalStates.sidebarRightOpen, "clock click opens the one panel");
        probe.verdict(clock.toggled, "the clock is drawn toggled while it is open");
        clock.click();
        probe.verdict(!GlobalStates.sidebarRightOpen && !clock.toggled, "a second clock click closes it");

        // the Wi-Fi glyph asks the panel for its network list; the panel itself is not in this probe
        const net = probe.findNamed(win.contentItem, "networkIndicator");
        let asked = "";
        const take = name => asked = name;
        GlobalStates.sidebarRightModuleRequested.connect(take);
        const area = net ? Array.from(net.data).find(o => o.cursorShape === Qt.PointingHandCursor) : null;
        if (area) area.clicked(null);
        GlobalStates.sidebarRightModuleRequested.disconnect(take);
        probe.verdict(asked === "wifi", "a Wi-Fi glyph click asks for the network list: '" + asked + "'");
    }

    function pointerArea(obj) {
        if (obj.cursorShape === Qt.PointingHandCursor && obj.clicked) return obj;
        const list = obj.data;
        for (let i = 0; list && i < list.length; i++) {
            const found = probe.pointerArea(list[i]);
            if (found) return found;
        }
        return null;
    }

    // every light answers a click (lit or not, its toggle is set), and a real click on Keep awake turns it off
    function checkModes(win) {
        const first = probe.findNamed(win.contentItem, "modeRecording");
        const lights = first ? Array.from(first.parent.children).filter(c => c.tooltip !== undefined) : [];
        const dead = lights.filter(c => typeof c.toggle !== "function").map(c => c.objectName);
        probe.verdict(lights.length > 1 && dead.length === 0,
            "every mode light has a click: " + lights.length + " lights" + (dead.length ? ", none on " + dead.join(",") : ""));
        const keep = probe.findNamed(win.contentItem, "modeKeepAwake");
        const area = keep ? probe.pointerArea(keep) : null;
        Idle.inhibit = true;
        if (area) area.clicked(null);
        probe.verdict(area !== null && !Idle.inhibit, "a click on the Keep awake light turns it off: inhibit=" + Idle.inhibit);
    }

    // whether the dot is called for; its fade is measured in test_one_door.sh
    function checkDot(win) {
        const clock = probe.findNamed(win.contentItem, "clockButton");
        const dot = clock ? probe.findNamed(clock, "unreadDot") : null;
        probe.verdict(dot !== null, "the unread dot is on the clock");
        if (!dot) return;
        Notifications.silent = false;
        Notifications.unread = 0;
        const clockWidth = clock.width;
        probe.verdict(!dot.shown && !dot.visible, "no dot with nothing unread");
        Notifications.unread = 3;
        probe.verdict(dot.shown && dot.width <= 8, "unread notifications call for a small dot, " + dot.width + "px, no count");
        const d = dot.mapToItem(clock, 0, 0);
        probe.verdict(clock.width === clockWidth && d.x >= 0 && d.x + dot.width <= clock.width + 1 && d.y >= -1,
            "the dot sits on the clock without moving it: clock " + clockWidth + "->" + clock.width + "px, dot at " + Math.round(d.x) + "," + Math.round(d.y));
        Notifications.silent = true;
        probe.verdict(!dot.shown, "Do Not Disturb hides the dot");
        Notifications.silent = false;
        Notifications.unread = 0;
        Notifications.silent = true;
    }

    function checkBattery() {
        const text = probe.findNamed(battery, "batteryPercent");
        probe.verdict(text && /^[0-9]+%$/.test(text.text), "battery shows a percent beside its glyph: '" + (text ? text.text : "none") + "'");
    }

    Timer {
        interval: 500; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 120) {
                console.log("FAIL probe timed out in stage " + probe.stage);
                Qt.quit();
                return;
            }
            const win = bar.focusedBarWindow();
            if (!win) return;
            if (probe.stage === 0) {
                Idle.inhibit = true;
                Hyprsunset.temperatureActive = true;
                Notifications.silent = true;
                probe.stage = 1;
                probe.mark = probe.ticks;
            } else if (probe.stage === 1) {
                if (probe.ticks - probe.mark < 8) return;
                probe.stage = 99;
                probe.checkOrder(win);
                probe.checkBattery();
                probe.checkClicks(win);
                probe.checkDot(win);
                const item = win.contentItem.children[0];
                item.grabToImage(result => {
                    console.log((result.saveToFile(probe.out + "/bar.png") ? "PASS " : "FAIL ") + "saved bar.png");
                    // after the shot, which keeps every mode lit
                    probe.checkModes(win);
                    console.log("PROBE DONE");
                    Qt.quit();
                });
            }
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
wf-recorder 120 &
rec=\$!
# a Kiri dictation: a session connected to the shell's dictation socket, as kiri voice keeps one (services/Dictation.qml)
python3 -I "$REPO_ROOT/tests/kiri-standin.py" --state listening --hold < /dev/null > "$WORK/kiri.log" 2>&1 &
kiri=\$!
probe="$WORK/shell/wiring_probe.qml"
qs -p "\$probe" > "$WORK/qs.log" 2>&1 &
wait \$!
kill "\$rec" "\$kiri" 2>/dev/null
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_UPDATES_FORCE=3 KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_OUT="$WORK/out" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 90 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1600 --height 400 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    fail "headless wiring probe did not pass"
fi
if loops="$(grep -E 'Binding loop|TypeError|ReferenceError' <<< "$out")"; then
    echo "$loops" >&2
    fail "the bar logged a binding loop or a script error"
fi
[[ -n "${BAR_SHOT:-}" && -s "$WORK/out/bar.png" ]] && cp "$WORK/out/bar.png" "$BAR_SHOT"
(( failed )) || echo "ok   headless: modes, update glyph, Wi-Fi, clock in order; clicks wired, every mode light's too; dot on the clock, no count; battery percent"
exit $failed
