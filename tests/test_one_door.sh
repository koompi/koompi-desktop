#!/usr/bin/env bash
# One door to each thing (the Q cut list, cuts 1, 2, 3, 8 and 9).
# 1. The clock is the right panel's one door on the bar: date and time, the unread dot
#    on its shoulder, no sliders glyph and no bell beside it.
# 2. The clock and the battery have no hover popups; what they showed lives in the
#    island's Day page, the panel's Battery page and Settings, Power.
# 3. Settings shows each of the seven doubled settings once; the AI policy is three
#    answers on Privacy, so "Local only" survives a round trip.
# 8. One chord per action, and no ollama-only "AI summary" bind.
# 9. No agent usage, night-light or muted-speaker light on the bar; their state stays in the panel.
# Static checks, the shipped binds through the cheatsheet's recorder and a nested Hyprland,
# then a headless probe: KWin's virtual backend hosts the bar and the Privacy page.
# ONE_DOOR_SHOT=<path> keeps the bar image with the dot lit.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
BAR="$SHELL_ROOT/modules/koompi/bar"
VBAR="$SHELL_ROOT/modules/koompi/verticalBar"
SETTINGS="$SHELL_ROOT/modules/settings"
HYPR="$REPO_ROOT/dots/.config/hypr"

failed=0
count=0
seen=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; count=$((count + 1)); }
# a section says ok only when it added no failure
ok() { (( count == seen )) && echo "ok   $1"; seen=$count; }

# --- 1. one door -------------------------------------------------------------
[[ -e "$BAR/NotificationButton.qml" ]] && fail "bar/NotificationButton.qml still exists"
grep -rnw 'NotificationButton' "$SHELL_ROOT" --include='*.qml' >&2 && fail "something still uses the bell"
grep -nE 'objectName: "controlCenterButton"|text: "tune"|"tune"' "$BAR/BarContent.qml" "$VBAR/VerticalBarContent.qml" >&2 \
    && fail "a bar still has the sliders glyph"
for f in "$BAR/ClockWidget.qml" "$VBAR/VerticalClockWidget.qml"; do
    grep -q 'NotificationUnreadCount' "$f" || fail "${f#"$SHELL_ROOT"/} carries no unread dot"
done
grep -q 'DateTime.longDate' "$BAR/ClockWidget.qml" || fail "the bar clock shows no date"
grep -q 'showDate: false' "$BAR/BarContent.qml" && fail "BarContent.qml turns the clock's date off"
for f in "$BAR/BarContent.qml" "$VBAR/VerticalBarContent.qml"; do
    grep -q 'sidebarRightOpen = !GlobalStates.sidebarRightOpen' "$f" || fail "${f#"$SHELL_ROOT"/}: the clock does not toggle the right panel"
done
ok "one door: no bell, no sliders glyph; both clocks carry the dot and open the right panel; the clock shows the date"

# --- 2. no hover popups on the clock and the battery -------------------------
for f in ClockWidgetPopup.qml BatteryPopup.qml; do
    [[ -e "$BAR/$f" ]] && fail "bar/$f still exists"
done
for f in "$BAR/ClockWidget.qml" "$VBAR/VerticalClockWidget.qml" "$BAR/BatteryIndicator.qml" "$VBAR/BatteryIndicator.qml"; do
    grep -nE 'hoverEnabled|hoverTarget|Popup \{|Popup$' "$f" >&2 && fail "${f#"$SHELL_ROOT"/} still opens something on hover"
done
for f in "$BAR/BatteryIndicator.qml" "$VBAR/BatteryIndicator.qml"; do
    grep -q 'toggleSidebarRightOn("battery")' "$f" || fail "${f#"$SHELL_ROOT"/}: a click does not open the panel's Battery page"
done
# what the popups showed, and where it is now
grep -q '"%1 left"' "$SHELL_ROOT/modules/koompi/controlCenter/CcBatteryPage.qml" || fail "the Battery page does not say the time left"
grep -q 'Battery.cycleCount' "$SETTINGS/PowerConfig.qml" || fail "Settings, Power does not show charge cycles"
grep -q 'Battery.energyRate' "$SETTINGS/PowerConfig.qml" || fail "Settings, Power does not show the charge rate"
grep -q 'Math.round(Battery.health' "$SETTINGS/PowerConfig.qml" || fail "Settings, Power does not show battery health"
grep -q 'DateTime.fullDate' "$SHELL_ROOT/modules/koompi/island/pages/day/DayTiles.qml" || fail "the island's Day page lost the full date"
ok "no hover popups: the battery opens its panel page; time left, cycles, rate and health have a home"

# --- 3. Settings says each thing once -----------------------------------------
writers() { grep -rlE "Config\.options\.$1 *= " "$SETTINGS" --include='*.qml' | sed "s|$SETTINGS/||" | sort | tr '\n' ' '; }
while read -r key want; do
    got="$(writers "$key")"
    [[ "$got" == "$want " ]] || fail "Settings writes ${key//\\/} from: ${got:-nothing}, wanted $want only"
done <<'KEYS'
battery\.low PowerConfig.qml
battery\.critical PowerConfig.qml
battery\.full PowerConfig.qml
battery\.suspend PowerConfig.qml
battery\.automaticSuspend PowerConfig.qml
audio\.protection\.enable SoundConfig.qml
audio\.protection\.maxAllowed SoundConfig.qml
bar\.bottom BarConfig.qml
bar\.cornerStyle BarConfig.qml
policies\.ai PrivacyConfig.qml
KEYS
prompt="$(grep -rlE 'ai\.systemPrompt|composedSystemPrompt' "$SETTINGS" --include='*.qml' | sed "s|$SETTINGS/||" | sort | tr '\n' ' ')"
[[ "$prompt" == "AiConfig.qml " ]] || fail "the system prompt is edited from: $prompt, wanted AiConfig.qml only"
grep -rn 'showOnlyWhenLocked' "$SHELL_ROOT" --include='*.qml' | grep -v '/modules/common/Config.qml:' >&2 \
    && fail "something still reads the desktop clock's second switch"
grep -q 'showOnlyWhenLocked: false' "$SHELL_ROOT/modules/common/Config.qml" \
    || fail "Config.qml dropped showOnlyWhenLocked before its migration can read a user's value"
grep -nE 'policies\.ai = .*\? *1 *: *0' "$SETTINGS"/*.qml >&2 && fail "a switch still writes the AI policy as 1 or 0"
grep -q 'value: "auto"' "$SETTINGS/AiConfig.qml" || fail "the AI page offers no Automatic, so it reads Remote while Automatic is on"
ok "Settings: battery, volume protection, bar position, AI policy and the system prompt each written from one page; one desktop clock switch"

# --- 8. one chord per action -------------------------------------------------
# modmask, key, and what it was; modmask is Shift 1, Ctrl 4, Alt 8, Super 64
gone=(
    "64 backslash Super+\\ (the second task manager)"
    "72 R Super+Alt+R (record region again)"
    "12 T Ctrl+Alt+T (terminal again)"
    "73 mouse:273 Super+Shift+Alt+right click (AI summary, ollama only)"
    "72 W Super+Alt+W (random wallpaper again)"
    "68 Page_Up Ctrl+Super+PgUp" "68 Page_Down Ctrl+Super+PgDn"
    "68 mouse_up Ctrl+Super+wheel up" "68 mouse_down Ctrl+Super+wheel down"
    "68 BracketLeft Ctrl+Super+[" "68 BracketRight Ctrl+Super+]"
)
for n in 1 2 3 4 5 6 7 8 9; do gone+=("68 $n Ctrl+Super+$n (bar popup)"); done
if command -v lua > /dev/null 2>&1 && command -v jq > /dev/null 2>&1; then
    binds="$(lua "$SHELL_ROOT/services/hyprlandKeybinds/recorder.lua" "$HYPR" hyprland.keybinds hyprland.keybinds_shell_extra \
        hyprland.keybinds_island hyprland.keybinds_groups custom.keybinds 2>&1)" || { echo "$binds" | tail -5 >&2; fail "the recorder could not replay the shipped binds"; binds='[]'; }
    # the release interrupt every bind carries does not count
    bound() { jq -e --argjson m "$1" --arg k "$2" 'any(.[]; .modmask == $m and .key == $k
        and ((.expr // "") | test("searchToggleReleaseInterrupt") | not))' <<< "$binds" > /dev/null; }
    for entry in "${gone[@]}"; do
        read -r m k label <<< "$entry"
        bound "$m" "$k" && fail "still bound: $label"
    done
    kept=(
        "65 R regionRecord Super+Shift+R records a region"
        "64 Return terminal Super+Enter opens the terminal"
        "76 T wallpaperSelectorRandom Ctrl+Super+Alt+T re-rolls the wallpaper"
        "5 Escape taskManager Ctrl+Shift+Esc opens the task manager"
        "64 N sidebarRightToggle Super+N opens the right panel"
    )
    for entry in "${kept[@]}"; do
        read -r m k what label <<< "$entry"
        jq -e --argjson m "$m" --arg k "$k" --arg w "$what" 'any(.[]; .modmask == $m and .key == $k and ((.expr // "") | contains($w)))' <<< "$binds" > /dev/null \
            || fail "not bound as it should be: $label"
    done
    for entry in "68 Left Ctrl+Super+Left" "68 Right Ctrl+Super+Right" "64 mouse_up Super+wheel up" "64 mouse_down Super+wheel down" \
                 "68 Up Ctrl+Super+Up (jump 5)" "68 Down Ctrl+Super+Down (jump 5)"; do
        read -r m k label <<< "$entry"
        bound "$m" "$k" || jq -e --argjson m "$m" --arg k "$k" 'any(.[]; .modmask == $m and .key == $k and .description != "")' <<< "$binds" > /dev/null \
            || fail "desk chord lost: $label"
    done
    summary="$(jq -r '[.[] | select(.description | test("summary|sysmon|system monitor|bar popup"; "i")) | .description] | join("; ")' <<< "$binds")"
    [[ -z "$summary" ]] || fail "the cheatsheet still lists: $summary"
    ok "chords: ${#gone[@]} doubles and the AI summary unbound, the first of each kept"
else
    echo "skip: no lua or jq, the shipped binds are not replayed"
fi
for f in "$HYPR/hyprland/scripts/ai" "$HYPR/hyprland/scripts/launch_sysmon.sh"; do
    [[ -e "$f" ]] && fail "${f#"$REPO_ROOT"/} still ships with nothing to call it"
done
grep -rn 'sysmon' "$HYPR/hyprland" "$SHELL_ROOT/modules" --include='*.lua' --include='*.qml' >&2 && fail "something still names the sysmon scratchpad"
ok "scripts: the AI summary and sysmon scripts are gone with their binds"

# Hyprland itself, on the repo's config: what the recorder says is what is bound
live="$("$REPO_ROOT/tests/with-nested-hyprland.sh" hyprctl binds -j)"
status=$?
if [[ $status == 77 ]]; then
    echo "skip: no Hyprland or kwin_wayland, hyprctl binds not checked"
elif [[ $status != 0 ]] || ! jq -e 'length > 50' <<< "$live" > /dev/null 2>&1; then
    fail "hyprctl binds from the nested config failed (status $status): $(head -c 300 <<< "$live")"
else
    has() { jq -e --argjson m "$1" --arg k "$2" 'any(.[]; .modmask == $m and (.key | ascii_downcase) == ($k | ascii_downcase))' <<< "$live" > /dev/null; }
    for entry in "${gone[@]}"; do
        read -r m k label <<< "$entry"
        has "$m" "$k" && fail "nested Hyprland still binds $label"
    done
    for entry in "65 R" "64 Return" "76 T" "5 Escape" "64 N" "68 Left" "68 Right" "64 mouse_up" "64 mouse_down"; do
        read -r m k <<< "$entry"
        has "$m" "$k" || fail "nested Hyprland does not bind modmask $m + $k"
    done
    ok "hyprctl binds: the nested config binds none of the doubles and every kept chord"
fi

# --- 9. lights that leave the bar ---------------------------------------------
grep -nE 'modeVolumeMuted|modeNightLight' "$BAR/ModeIndicators.qml" >&2 && fail "the bar still has a muted-speaker or night-light light"
for f in "$BAR/AgentUsageIndicator.qml" "$BAR/AgentUsagePopup.qml" "$SHELL_ROOT/services/AgentUsage.qml"; do
    [[ -e "$f" ]] && fail "${f#"$SHELL_ROOT"/} still exists"
done
grep -rnw 'AgentUsage\|AgentUsageIndicator' "$SHELL_ROOT" --include='*.qml' >&2 && fail "something still shows agent usage on the bar"
grep -q 'toggled: Hyprsunset.temperatureActive' "$SHELL_ROOT/modules/koompi/controlCenter/CcMainPage.qml" || fail "the panel lost its Night Light tile"
grep -q 'Audio.sink?.audio?.muted ? "volume_off"' "$SHELL_ROOT/modules/koompi/controlCenter/CcMainPage.qml" || fail "the panel no longer shows a muted speaker"
ok "lights: no agent usage, night-light or muted-speaker light; the panel keeps Night Light and the mute"

# --- headless ----------------------------------------------------------------
if ! command -v qs >/dev/null 2>&1 || ! command -v kwin_wayland >/dev/null 2>&1; then
    echo "skip: needs qs and kwin_wayland for the headless probe"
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
chmod +x "$WORK/bin/koompi-shelld"

cat > "$WORK/shell/one_door_probe.qml" <<'QML'
import Quickshell
import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar
import qs.modules.settings

ShellRoot {
    id: probe
    property string out: Quickshell.env("PROBE_OUT")
    property int ticks: 0
    property int stage: 0
    property int mark: 0
    property var win: null
    property Item dot: null
    property real clockWidth: 0
    property var frames: []
    property var trigger: null
    property var finish: null
    property real t0: 0
    property string asked: ""

    Bar { id: bar }
    BatteryIndicator { id: battery }

    FloatingWindow {
        id: settingsWindow
        visible: true
        implicitWidth: 900
        implicitHeight: 700
        color: Appearance.m3colors.m3background
        Loader {
            id: privacy
            anchors.fill: parent
            active: false
            sourceComponent: PrivacyConfig {}
        }
    }

    function verdict(ok, text) { console.log((ok ? "PASS " : "FAIL ") + text); }
    function findNamed(obj, name) {
        if (!obj) return null;
        if (obj.objectName === name) return obj;
        const list = obj.data;
        for (let i = 0; list && i < list.length; i++) {
            const found = probe.findNamed(list[i], name);
            if (found) return found;
        }
        return null;
    }
    function findAll(obj, test, into) {
        if (!obj) return into;
        if (test(obj)) into.push(obj);
        const list = obj.data;
        for (let i = 0; list && i < list.length; i++) probe.findAll(list[i], test, into);
        return into;
    }
    function hoverPopups(root) { return probe.findAll(root, o => o.hoverTarget !== undefined, []); }
    function option(text) {
        const group = probe.findNamed(privacy.item, "aiPolicy");
        return group ? probe.findAll(group, o => o.buttonText === text, [])[0] ?? null : null;
    }

    // the dot's opacity every frame, from the change that starts its fade
    FrameAnimation {
        id: sampler
        running: false
        onTriggered: {
            probe.frames.push({ t: Date.now(), o: probe.dot ? probe.dot.opacity : -1 });
            if (probe.trigger) {
                const go = probe.trigger;
                probe.trigger = null;
                probe.t0 = Date.now();
                go();
            } else if (Date.now() - probe.t0 > 700) {
                sampler.running = false;
                const done = probe.finish;
                probe.finish = null;
                done();
            }
        }
    }
    function fade(go, then) {
        probe.frames = [];
        probe.trigger = go;
        probe.finish = then;
        sampler.running = true;
    }
    function fadeVerdict(label, budget, target) {
        const after = probe.frames.slice(1);
        const gaps = after.slice(1).map((f, i) => f.t - after[i].t).sort((a, b) => a - b);
        const gap = gaps.length ? gaps[Math.floor(gaps.length / 2)] : 17;
        const end = after.find(f => Math.abs(f.o - target) < 0.001);
        const took = end ? end.t - probe.t0 : -1;
        const between = after.filter(f => f.o > 0.001 && f.o < 0.999).length;
        // animations step once a frame, so a stalled frame stretches the clock time but not the frames;
        // a fade that is really too long also takes too many frames (200 ms is 11, 100 ms is 5)
        const fits = Math.floor(budget / gap);
        let steady = true;
        for (let i = 1; i < after.length; i++)
            if ((target > 0.5 && after[i].o < after[i - 1].o - 0.001) || (target < 0.5 && after[i].o > after[i - 1].o + 0.001)) steady = false;
        probe.verdict(end !== undefined && (took <= budget + 2 * gap || between <= fits),
            label + ": opacity reaches " + target + " in " + took + " ms over " + between + " frames, budget " + budget
            + " ms (two frames of " + gap + " ms over it, or " + fits + " frames)");
        probe.verdict(between >= 2 && steady, label + ": fades through " + between + " frames, one way, not a jump");
    }

    Timer {
        interval: 250; running: true; repeat: true
        onTriggered: {
            probe.ticks++;
            if (probe.ticks > 240) {
                console.log("FAIL probe timed out in stage " + probe.stage);
                Qt.quit();
                return;
            }
            if (probe.stage === 0) {
                probe.win = bar.focusedBarWindow();
                if (!probe.win || !Config.ready) return;
                Config.options.appearance.reduceMotion = false;
                Idle.inhibit = true;
                Hyprsunset.temperatureActive = true;
                Notifications.silent = false;
                Notifications.unread = 0;
                probe.stage = 1;
                probe.mark = probe.ticks;
            } else if (probe.stage === 1) {
                if (probe.ticks - probe.mark < 12) return;
                probe.stage = 99;
                const root = probe.win.contentItem;
                const clock = probe.findNamed(root, "clockButton");
                probe.verdict(probe.findNamed(root, "notificationButton") === null, "no bell on the bar");
                probe.verdict(probe.findNamed(root, "controlCenterButton") === null
                    && probe.findAll(root, o => o.visible && o.text === "tune", []).length === 0, "no sliders glyph on the bar");
                if (!clock) { probe.verdict(false, "the clock is on the bar"); Qt.quit(); return; }
                const date = probe.findNamed(clock, "clockDate");
                const time = probe.findNamed(clock, "clockTime");
                probe.verdict(date && date.visible && date.text.length > 0 && time && time.visible && time.text.length > 0,
                    "the clock shows the date and the time: '" + (date ? date.text : "no date") + "' '" + (time ? time.text : "no time") + "'");
                probe.verdict(clock.width >= 24 && clock.height >= 24, "the clock is a target of " + clock.width + "x" + clock.height);
                GlobalStates.sidebarRightOpen = false;
                clock.click();
                probe.verdict(GlobalStates.sidebarRightOpen && clock.toggled, "a click on the clock opens the right panel, the clock drawn pressed");
                clock.click();
                probe.verdict(!GlobalStates.sidebarRightOpen && !clock.toggled, "a second click closes it");

                probe.verdict(probe.hoverPopups(clock).length === 0, "the clock has no hover popup: " + probe.hoverPopups(clock).length);
                probe.verdict(probe.hoverPopups(battery).length === 0 && !battery.hoverEnabled,
                    "the battery has no hover popup: " + probe.hoverPopups(battery).length + ", hoverEnabled " + battery.hoverEnabled);
                const take = name => probe.asked = name;
                GlobalStates.sidebarRightModuleRequested.connect(take);
                battery.clicked(null);
                GlobalStates.sidebarRightModuleRequested.disconnect(take);
                probe.verdict(probe.asked === "battery", "a click on the battery asks the panel for its Battery page: '" + probe.asked + "'");

                const awake = probe.findNamed(root, "modeKeepAwake");
                probe.verdict(awake && awake.visible && awake.width > 0, "Keep awake still lights, so the lights are on the bar to look for");
                probe.verdict(probe.findNamed(root, "modeNightLight") === null, "Night light on: no light on the bar");
                probe.verdict(probe.findNamed(root, "modeVolumeMuted") === null, "no muted-speaker light on the bar");

                probe.dot = probe.findNamed(clock, "unreadDot");
                probe.verdict(probe.dot !== null, "the unread dot is on the clock");
                if (!probe.dot) { Qt.quit(); return; }
                probe.verdict(!probe.dot.visible, "no dot with nothing unread");
                probe.clockWidth = clock.width;
                probe.fade(() => { Notifications.unread = 3; }, () => {
                    probe.fadeVerdict("unread arrives", 200, 1);
                    const d = probe.dot.mapToItem(clock, 0, 0);
                    const t = time.mapToItem(clock, 0, 0);
                    probe.verdict(probe.dot.visible && probe.dot.width <= 8, "unread shows a small dot, " + probe.dot.width + " px, no count");
                    probe.verdict(clock.width === probe.clockWidth, "the dot moves nothing: clock " + probe.clockWidth + " -> " + clock.width + " px");
                    const middle = Math.abs((d.y + probe.dot.height / 2) - (t.y + time.height / 2));
                    probe.verdict(d.x >= t.x + time.width + 2 && d.x + probe.dot.width <= clock.width && middle <= 2,
                        "the dot sits after the time, apart from it and centred on it, inside the clock's target: dot at " + Math.round(d.x) + ","
                        + Math.round(d.y) + ", time ends at " + Math.round(t.x + time.width) + ", " + middle.toFixed(1) + " px off centre, clock "
                        + clock.width + " wide");
                    probe.verdict(Qt.colorEqual(probe.dot.color, probe.win.barScheme.accent), "the dot is the bar's accent: " + probe.dot.color + " vs " + probe.win.barScheme.accent);
                    probe.stage = 2;
                });
            } else if (probe.stage === 2) {
                probe.stage = 99;
                probe.win.contentItem.children[0].grabToImage(result => {
                    probe.verdict(result.saveToFile(probe.out + "/bar.png"), "saved bar.png with the dot lit");
                    probe.fade(() => { Notifications.silent = true; }, () => {
                        probe.fadeVerdict("Do Not Disturb hides the dot", 200, 0);
                        probe.verdict(!probe.dot.visible, "with Do Not Disturb on there is no dot");
                        Config.options.appearance.reduceMotion = true;
                        probe.stage = 6;
                        probe.mark = probe.ticks;
                    });
                });
            } else if (probe.stage === 6) {
                // the switch rewrites the config file on a short delay; a fade measured across that write stalls
                if (probe.ticks - probe.mark < 8) return;
                probe.stage = 99;
                probe.fade(() => { Notifications.silent = false; }, () => {
                    probe.fadeVerdict("Reduce Motion: unread arrives", 100, 1);
                    Notifications.unread = 0;
                    Config.options.appearance.reduceMotion = false;
                    Config.options.policies.ai = 2;
                    privacy.active = true;
                    probe.stage = 3;
                    probe.mark = probe.ticks;
                });
            } else if (probe.stage === 3) {
                if (!probe.option("Local only")) return;
                probe.stage = 99;
                const group = probe.findNamed(privacy.item, "aiPolicy");
                probe.verdict(group.currentValue === 2 && probe.option("Local only").toggled && !probe.option("Yes").toggled,
                    "Privacy opens on Local only: value " + group.currentValue);
                probe.option("No").click();
                probe.verdict(Config.options.policies.ai === 0 && probe.option("No").toggled, "No writes 0: " + Config.options.policies.ai);
                probe.option("Local only").click();
                probe.verdict(Config.options.policies.ai === 2, "Local only writes 2 again, not 1: " + Config.options.policies.ai);
                privacy.active = false;
                privacy.active = true;
                probe.stage = 4;
                probe.mark = probe.ticks;
            } else if (probe.stage === 4) {
                if (!probe.option("Local only")) return;
                probe.stage = 99;
                probe.verdict(probe.option("Local only").toggled && Config.options.policies.ai === 2, "the page made again still reads Local only");
                probe.stage = 5;
                probe.mark = probe.ticks;
            } else if (probe.stage === 5) {
                // the config file is written on a short delay
                if (probe.ticks - probe.mark < 8) return;
                console.log("PROBE DONE");
                Qt.quit();
            }
        }
    }
}
QML

cat > "$WORK/inner.sh" <<SH
#!/usr/bin/env bash
cd "$WORK/shell"
unset HYPRLAND_INSTANCE_SIGNATURE
qs -p "$WORK/shell/one_door_probe.qml" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

# pinned to wayland: a probe on xcb gets no layershell and the bar never maps
env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" PROBE_OUT="$WORK/out" \
    QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" XDG_DATA_HOME="$WORK/xdg/data" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" \
    timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1920 --height 1080 --no-lockscreen --no-global-shortcuts \
        --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -E '^ DEBUG qml: (PASS|FAIL|PROBE)' <<< "$out" | sed 's/^ DEBUG qml: //'
if ! grep -q "PROBE DONE" <<< "$out" || grep -q '^ DEBUG qml: FAIL' <<< "$out"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|GlobalShortcut|global_shortcuts|MESA|^\s*$" <<< "$out" | tail -40 >&2
    fail "headless one-door probe did not pass"
fi
if loops="$(grep -E 'Binding loop|TypeError|ReferenceError' <<< "$out")"; then
    echo "$loops" >&2
    fail "the bar or the Privacy page logged a binding loop or a script error"
fi
stored="$(jq -r '.policies.ai' "$WORK/xdg/config/koompi/config.json" 2>&1)"
[[ "$stored" == 2 ]] || fail "config.json holds policies.ai '$stored' after the round trip, wanted 2"
[[ -n "${ONE_DOOR_SHOT:-}" && -s "$WORK/out/bar.png" ]] && cp "$WORK/out/bar.png" "$ONE_DOOR_SHOT"
(( failed )) || echo "ok   headless: one door, the dot on the clock and its fades, no hover popups, no night light, Local only kept on disk"
exit $failed
