#!/usr/bin/env bash
# J53: the quick settings head the one right panel. The real SidebarRight in a probe shell, Hyprland nested in a
# headless KWin on a private bus (1366x768), real keys through wtype. It reads back, over IPC:
#   - the Control Center rows and the notification groups in one panel, in that order, and no quickshell:controlCenter layer
#   - the first notification group on screen without scrolling at 1366x768
#   - on a short screen the grid keeps three rows and folds the rest behind More, which the keys and a click open;
#     every tile then answers the keyboard and the pointer, and closing the panel folds More again
#   - `controlCenter module wifi` opens the panel with the Wi-Fi list expanded
#   - a click or Enter on a row with choices expands its list and does not flip it; its switch flips it
#   - one list open at a time; Escape folds the open list, a second Escape closes the panel
#   - a bar glyph's request (toggleSidebarRightOn) opens the panel on battery, sound or wifi, and again closes it
#   - `sidebarRight drawer calendar`, `todo` and `timer` open nothing and answer with the island call
#   - Space on Do Not Disturb flips Notifications.silent and the row reads On
#   - the Edit page adds an optional module to the list, and it is stored in controlCenter.extraModules
#   - no Now Playing row or page: the player is the island's (tests/test_island_media.sh)
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
CC="$SHELL_ROOT/modules/koompi/controlCenter"
SR="$SHELL_ROOT/modules/koompi/sidebarRight"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -e "$CC/ControlCenter.qml" ]] && fail "the standalone Control Center window still exists"
grep -rqF 'quickshell:controlCenter' "$SHELL_ROOT" "$REPO_ROOT/dots/.config/hypr" && fail "something still names the quickshell:controlCenter layer"
grep -rq 'controlCenterOpen' "$SHELL_ROOT" && fail "controlCenterOpen still exists; nothing may open a second panel"
grep -q 'ControlCenter {}' "$SHELL_ROOT/panelFamilies/KoompiFamily.qml" && fail "KoompiFamily still loads a Control Center"
grep -q 'target: "controlCenter"' "$SR/SidebarRight.qml" || fail "the controlCenter IPC alias is gone"
grep -q 'name: "controlCenterToggle"' "$SR/SidebarRight.qml" || fail "the controlCenterToggle shortcut alias is gone"
grep -qF 'SUPER + ALT + N' "$REPO_ROOT/dots/.config/hypr/hyprland/keybinds.lua" && fail "Super+Alt+N is still bound"
grep -q 'controlCenterToggle' "$REPO_ROOT/dots/.config/hypr/hyprland/keybinds.lua" && fail "keybinds.lua still dispatches controlCenterToggle; it is only an alias"
grep -rq 'sidebarRightControls' "$SHELL_ROOT" "$REPO_ROOT/dots/.config/hypr" && fail "sidebarRightControls is still named somewhere"
grep -rqE 'cc-nowPlaying|nowPlayingPage|NowPlayingPage' "$CC" "$SR" && fail "the right panel still has a Now Playing row or page; the player is the island's"
# a page showModule lets through that is not an expandable list must be dispatched by name, or it opens an empty drawer
lists="$(grep -oE 'readonly property var lists: \[[^]]*\]' "$SR/SidebarRightContent.qml" | grep -oE '"[A-Za-z]+"' | tr -d '"')"
[[ -n "$lists" ]] || fail "SidebarRightContent no longer names its expandable lists"
modules="$(grep -A1 'function showModule' "$SR/SidebarRight.qml" | grep -oE '\[[^]]*\]\.indexOf\(name\)' | grep -oE '"[A-Za-z]+"' | tr -d '"')"
[[ -n "$modules" ]] || fail "SidebarRight.showModule no longer lists the pages it accepts"
pages=0
while read -r page; do
    grep -qx "$page" <<< "$lists" && continue
    grep -qE "case \"$page\":" "$SR/SidebarRightContent.qml" \
        || fail "showModule accepts '$page' but SidebarRightContent never dispatches it, so it opens an empty drawer"
    pages=$((pages + 1))
done <<< "$modules"
((pages >= 1)) || fail "no drawer pages left to check"
echo "ok   source: no standalone layer, no controlCenterOpen, IPC and shortcut kept as aliases of the one panel, no Super+Alt+N, no Now Playing row, $pages drawer pages dispatched"

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/hr.XXXXXX)"
trap 'rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
mkdir -p "$HOME_DIR/.config/hypr" "$HOME_DIR/.config/koompi" "$HOME_DIR/.local/state/quickshell/user" \
    "$HOME_DIR/.local/share" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell"
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
printf '{"windows": {"workspaceHelp": false}}\n' > "$HOME_DIR/.config/koompi/config.json"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/cc_probe.qml" <<'QML'
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.sidebarRight
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    SidebarRight {
        id: sr
    }
    Component.onCompleted: void Notifications.silent

    property int wifiFlips: 0

    function walk(item, out, seen) {
        if (!item || seen.has(item)) return;
        seen.add(item);
        out.push(item);
        for (const child of item.children ?? []) walk(child, out, seen);
        if (item.contentItem) walk(item.contentItem, out, seen);
    }
    // the topmost mouse area under a point, the way a press goes: higher z first, then later children, clipped parents cut
    function grabber(item, x, y) {
        const inside = x >= 0 && y >= 0 && x < item.width && y < item.height;
        if (!item.visible || !item.enabled || (item.clip && !inside))
            return null;
        const kids = Array.from(item.children).map((c, i) => [c, i]).sort((a, b) => (b[0].z - a[0].z) || (b[1] - a[1]));
        for (const [c] of kids) {
            const q = item.mapToItem(c, x, y);
            const g = grabber(c, q.x, q.y);
            if (g)
                return g;
        }
        return inside && String(item).startsWith("QQuickMouseArea") && (item.acceptedButtons & Qt.LeftButton) ? item : null;
    }
    function all() {
        const out = [];
        walk(sr.content, out, new Set());
        return out;
    }
    function named(name) {
        return all().find(i => i.objectName === name) ?? null;
    }
    // the brightness row, its slider and its percent
    function slider() {
        const row = named("cc-brightness"), inner = [];
        walk(row, inner, new Set());
        return { row: row, bar: inner.find(i => i.highlightColor !== undefined && typeof i.increase === "function"), percent: inner.find(i => i.objectName === "percent") };
    }
    function rows() {
        return all().filter(i => /^cc-(extra-)?[A-Za-z]+$/.test(i.objectName ?? "") && !/^cc-(output|input)$/.test(i.objectName) && i.visible)
            .sort((a, b) => {
                const pa = a.mapToItem(sr.content, 0, 0), pb = b.mapToItem(sr.content, 0, 0);
                return Math.round(pa.y) - Math.round(pb.y) || pa.x - pb.x;
            });
    }
    function y(item) {
        return item ? Math.round(item.mapToItem(sr.content.body.contentItem, 0, 0).y) : -1;
    }

    IpcHandler {
        target: "probe"

        function modules(): string {
            return rows().map(r => r.objectName).join(",");
        }
        function words(): string {
            return rows().filter(r => r.hasToggle && !r.hasSwitch).map(r => `${r.objectName}=${r.stateWord}`).join(",");
        }
        function order(): string {
            const first = all().find(i => (i.objectName ?? "").startsWith("nc-group-") && i.visible);
            return `wifi<group:${y(named("cc-wifi")) < y(first)} edit<group:${y(named("cc-edit")) < y(first)}`;
        }
        function grid(): string {
            const p = n => named(n);
            const same = (a, b) => y(p(a)) === y(p(b));
            return `dnd|keep:${same("cc-dnd", "cc-keepAwake") && p("cc-dnd").x < p("cc-keepAwake").x} night|dark:${same("cc-nightLight", "cc-darkMode") && p("cc-nightLight").x < p("cc-darkMode").x} dnd<night:${y(p("cc-dnd")) < y(p("cc-nightLight"))} sound<dnd:${y(p("cc-sound")) < y(p("cc-dnd"))} sliders<:${y(p("cc-nightLight")) < y(p("cc-brightness")) && y(p("cc-brightness")) < y(p("cc-volume"))}`;
        }
        function wifiList(): string {
            const list = named("cc-list-wifi");
            const wifi = named("cc-wifi");
            const head = sr.content.head;
            return `fullWidth=${list.width >= head.width - 1} below=${y(list) >= y(wifi) + wifi.height - 1} pushes=${y(named("cc-sound")) >= y(list) + list.height - 1}`;
        }
        function firstGroup(): string {
            const g = all().find(i => (i.objectName ?? "").startsWith("nc-group-") && i.visible);
            if (!g) return "none";
            const body = sr.content.body, notes = sr.content.notes;
            // the group's place in the panel's view and in the notifications' own
            const top = Math.round(g.mapToItem(body, 0, 0).y), inNotes = Math.round(g.mapToItem(notes, 0, 0).y);
            const bottom = top + g.height;
            const fits = top >= 0 && bottom <= body.height && inNotes >= 0 && inNotes + g.height <= notes.height;
            return `scrolled=${Math.round(body.contentY + notes.contentY)} bottomGap=${Math.round(body.height - bottom)} fits=${fits}`;
        }
        // More: open or folded, and how many tiles wait behind it
        function more(): string {
            const head = sr.content.head;
            return `open=${head.more} spare=${head.spare.length}`;
        }
        // every tile shown takes the pointer at its middle: the mouse area that gets a press there is the tile's
        function hits(): string {
            const top = sr.content.Window.window.contentItem;
            const missed = rows().filter(r => r.tile !== undefined || r.objectName === "cc-more").filter(r => {
                const p = r.mapToItem(top, r.width / 2, r.height / 2);
                for (let i = grabber(top, p.x, p.y); i; i = i.parent)
                    if (i === r) return false;
                return true;
            }).map(r => r.objectName);
            return missed.length ? "missed " + missed.join(",") : "all";
        }
        function focused(): string {
            const item = sr.content?.Window.window?.activeFocusItem;
            return item ? (item.objectName || `${item}`.replace(/_QMLTYPE.*/, "")) : "none";
        }
        function expanded(): string {
            return `[${sr.content?.head.expanded}] open=${GlobalStates.sidebarRightOpen} drawer=[${sr.content?.drawer}]`;
        }
        function watch(): void {
            named("cc-wifi").activated.connect(() => wifiFlips++);
        }
        function word(name: string): string {
            return named(name)?.stateWord ?? "missing";
        }
        function flips(): string {
            return `${wifiFlips}`;
        }
        // what a bar glyph's click calls (NetworkIndicator, BatteryIndicator)
        function request(name: string): void {
            GlobalStates.toggleSidebarRightOn(name);
        }
        function click(name: string): void {
            const item = named(name);
            if (item.activate) item.activate(); else if (item.opened) item.opened(); else if (typeof item.toggled === "function") item.toggled(); else item.clicked();
        }
        function flags(): string {
            return `sidebar=${GlobalStates.sidebarRightOpen} silent=${Notifications.silent}`;
        }
        function extras(): string {
            return Config.options.controlCenter.extraModules.join(",");
        }
        // the stand-in for the device: the row's own value, which the page binds to the backlight (none here); the write
        // replaces that binding, so nothing headless can set it back
        function sliderDevice(value: real): void {
            slider().row.value = value;
        }
        // a step the slider takes by itself, as a drag does, with no answer from the device
        function sliderStep(): void {
            slider().bar.increase();
        }
        // "device:fill/text", the device as the row holds it
        function sliderRead(): string {
            const s = slider();
            return `${Math.round(s.row.value * 100)}:${Math.round(s.bar.value * 100)}%/${s.percent.text}`;
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p cc_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
for _ in $(seq 1 80); do qs -p cc_probe.qml ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 4
call() { qs -p cc_probe.qml ipc call "$@" 2> /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
# wtype's first keysym takes Escape's keycode, so a throwaway Shift goes first
keys() { wtype -k Shift_R "$@"; sleep 0.8; }

for app in alpha beta alpha gamma; do
    notify-send -a "$app" "$app note" "body"
done
sleep 1.5
call sidebarRight open
sleep 2.5
note modules "$(call probe modules)"
note words "$(call probe words)"
note order "$(call probe order)"
note hits_folded "$(call probe hits)"
note group_fit "$(call probe firstGroup)"
note layers "$(hyprctl layers -j | jq -r '[.. | .namespace? // empty] | sort | join(",")')"
note focus_open "$(call probe focused)"

call probe watch
keys -k Down
note focus_down "$(call probe focused)"
keys -k Down
note focus_down2 "$(call probe focused)"
keys -k space
note dnd_after_space "$(call probe word cc-dnd) $(call probe flags)"
keys -k space
note dnd_after_second_space "$(call probe flags)"
keys -k Right
note focus_right "$(call probe focused)"
keys -k Down
note focus_more "$(call probe focused) $(call probe more)"
keys -k space
note more_open "$(call probe more) $(call probe focused)"
note words_more "$(call probe words)"
note modules_more "$(call probe modules)"
note grid "$(call probe grid)"
note hits "$(call probe hits)"
keys -k Up
keys -k Left
note focus_left "$(call probe focused)"
keys -k Right
note focus_grid_right "$(call probe focused)"
keys -k Left
keys -k Up
keys -k Up
keys -k Up
note focus_up "$(call probe focused)"

keys -k Return
note wifi_enter "$(call probe expanded) flips=$(call probe flips)"
keys -k Tab
note wifi_tab "$(call probe focused)"
keys -k space
note wifi_space "flips=$(call probe flips)"
keys -k Escape
note wifi_escape "$(call probe expanded)"
keys -k Escape
sleep 0.5
note panel_escape "$(call probe expanded)"

call controlCenter module wifi
sleep 1.5
note more_after_close "$(call probe more)"
note module_wifi "$(call probe expanded)"
note wifi_list "$(call probe wifiList)"
call probe click cc-sound
sleep 0.8
note one_at_a_time "$(call probe expanded)"
keys -k Escape
sleep 0.5
note sound_escape "$(call probe expanded)"
keys -k Escape
sleep 0.5

for page in battery sound wifi; do
    call probe request "$page"
    sleep 1.2
    note "request_$page" "$(call probe expanded)"
    call probe request "$page"
    sleep 0.8
    note "request_${page}_again" "$(call probe expanded)"
done
for page in calendar todo timer; do
    note "drawer_$page" "$(call sidebarRight drawer "$page") / $(call probe expanded)"
done

call controlCenter open
sleep 1.5
call probe click cc-edit
sleep 1.2
note edit_focus "$(call probe focused) $(call probe expanded)"
keys -k Down -k Space
sleep 1
note edit_stored "$(call probe extras)"
keys -k Escape
sleep 1
note modules_after_edit "$(call probe modules)"
note more_after_edit "$(call probe more)"
call probe click cc-more
sleep 0.8
note modules_after_more "$(call probe modules)"
# the slider eases to a new device value (Behavior on value), so a reading waits up to 3 s for the one it wants
settle() { local r; for _ in $(seq 1 15); do r="$(call probe sliderRead)"; [[ $r == "$1" ]] && break; sleep 0.2; done; echo "$r"; }
call probe sliderDevice 0.3
agree="$(settle "30:30%/30%")"
call probe sliderStep
agree="$agree $(settle "30:40%/40%")"
call probe sliderDevice 0.25
note sliders_agree "$agree $(settle "25:25%/25%")"
call controlCenter close

cp "$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/hyprland.log" "$WORK/hyprland-run.log" 2> /dev/null
kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25 >&2; }
expect() { # $1: reading, $2: wanted, $3: what it proves
    [[ "$(reading "$1")" == "$2" ]] || { dump; fail "$3: got '$(reading "$1")', wanted '$2'"; }
}

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }

expect modules "cc-edit,cc-wifi,cc-sound,cc-extra-powerProfile,cc-dnd,cc-keepAwake,cc-more,cc-brightness,cc-volume" \
    "the rows, in order, with Bluetooth and Battery absent and the grid's fourth row behind More on a short screen"
expect words "cc-extra-powerProfile=,cc-dnd=Off,cc-keepAwake=Off" "every plain toggle states On or Off in words"
expect hits_folded "all" "every tile shown takes the pointer"
echo "ok   probe: the Control Center rows lead the one panel, three rows of tiles then More, toggles read On or Off in words"
expect order "wifi<group:true edit<group:true" "rows, then notification groups"
expect layers "quickshell:sidebarRight" "the layers: the panel is one, and no controlCenter layer"
echo "ok   probe: rows, then groups, on one layer; no quickshell:controlCenter"
group_fit="$(reading group_fit)"
[[ "$group_fit" == *"scrolled=0"*"fits=true" ]] || { dump; fail "the first notification group is not on screen unscrolled at 1366x768: '$group_fit'"; }
echo "ok   probe: the first notification group is on screen without scrolling at 1366x768 ($group_fit)"
expect focus_open "cc-wifi" "the first row takes the keyboard when the panel opens"
expect focus_down "cc-sound" "Down moves to the tile below"
expect focus_down2 "cc-dnd" "Down again"
expect focus_right "cc-keepAwake" "Right moves across the pair"
expect focus_more "cc-more open=false spare=2" "Down from the last row reaches More, two tiles behind it"
expect more_open "open=true spare=2 cc-more" "Space on More shows the folded tiles and keeps the keys on it"
expect words_more "cc-extra-powerProfile=,cc-dnd=Off,cc-keepAwake=Off,cc-nightLight=Off,cc-darkMode=On" \
    "with More open, every plain toggle states On or Off in words, the folded ones too"
expect modules_more "cc-edit,cc-wifi,cc-sound,cc-extra-powerProfile,cc-dnd,cc-keepAwake,cc-nightLight,cc-darkMode,cc-more,cc-brightness,cc-volume" \
    "More open: every tile, in the stored order, then More"
expect grid "dnd|keep:true night|dark:true dnd<night:true sound<dnd:true sliders<:true" "tiles in pairs, then the sliders"
expect hits "all" "every tile takes the pointer with More open"
expect focus_left "cc-nightLight" "Up from More and Left land on Night Light"
expect focus_grid_right "cc-darkMode" "Right moves across the pair"
echo "ok   probe: Do Not Disturb | Keep awake and Night Light | Dark mode in pairs, Sound above them, the sliders below; More by the keys"
expect dnd_after_space "On sidebar=true silent=true" "Space on Do Not Disturb"
expect dnd_after_second_space "sidebar=true silent=false" "Space on Do Not Disturb again"
expect focus_up "cc-wifi" "Up goes back to Wi-Fi"
echo "ok   probe: opens on Wi-Fi, Down lands on Do Not Disturb, Space flips it"
expect wifi_enter "[wifi] open=true drawer=[] flips=0" "Enter on the Wi-Fi row expands its list and does not flip Wi-Fi"
expect wifi_tab "cc-wifi-switch" "Tab from the row reaches its switch"
expect wifi_space "flips=1" "Space on the switch flips Wi-Fi"
expect wifi_escape "[] open=true drawer=[]" "Escape folds the open list first"
expect panel_escape "[] open=false drawer=[]" "a second Escape closes the panel"
expect more_after_close "open=false spare=2" "closing the panel folds More; it reads folded when the panel opens again"
echo "ok   probe: Enter expands, Tab reaches the switch, Space flips only there; Escape folds, Escape closes"
expect module_wifi "[wifi] open=true drawer=[]" "controlCenter module wifi"
expect wifi_list "fullWidth=true below=true pushes=true" "the Wi-Fi list is full width under its row and pushes the rows below down"
expect one_at_a_time "[sound] open=true drawer=[]" "opening Sound folds Wi-Fi"
expect sound_escape "[] open=true drawer=[]" "Escape folds the Sound list"
echo "ok   probe: module wifi opens the panel on the Wi-Fi list; one list open at a time"
expect request_battery "[] open=true drawer=[battery]" "a glyph's request for battery opens the panel on the battery page"
expect request_sound "[sound] open=true drawer=[]" "a request for sound opens the panel with the sound list expanded"
expect request_wifi "[wifi] open=true drawer=[]" "a request for wifi opens the panel with the Wi-Fi list expanded"
for page in battery sound wifi; do
    expect "request_${page}_again" "[] open=false drawer=[]" "a second $page request closes the panel"
done
expect drawer_calendar "calendar is on the island now: qs ipc call island pageWith day calendar / [] open=false drawer=[]" \
    "sidebarRight drawer calendar names the island call and opens nothing"
expect drawer_todo "todo is on the island now: qs ipc call island pageWith day todo / [] open=false drawer=[]" \
    "sidebarRight drawer todo names the island call and opens nothing"
expect drawer_timer "timer is on the island now: qs ipc call island page timer / [] open=false drawer=[]" \
    "sidebarRight drawer timer names the island call and opens nothing"
echo "ok   probe: a glyph's request opens the panel on its page and a second closes it; the moved drawers answer with the island call"
expect edit_focus "drawer-back [] open=true drawer=[edit]" "the Edit page opens over the panel"
expect edit_stored "screenRecord" "a checked module is stored in controlCenter.extraModules"
expect modules_after_edit "cc-edit,cc-wifi,cc-sound,cc-extra-powerProfile,cc-dnd,cc-keepAwake,cc-more,cc-brightness,cc-volume" "the module chosen in Edit waits behind More"
expect more_after_edit "open=false spare=3" "the module chosen in Edit is the third behind More"
expect modules_after_more "cc-edit,cc-wifi,cc-sound,cc-extra-powerProfile,cc-dnd,cc-keepAwake,cc-nightLight,cc-darkMode,cc-extra-screenRecord,cc-more,cc-brightness,cc-volume" "a click on More shows it, after the fixed tiles"
echo "ok   probe: Edit lists the optional modules, Space shows one, and it joins the tiles behind More"
expect sliders_agree "30:30%/30% 30:40%/40% 25:25%/25%" \
    "as device:fill/text, a slider's percent and its fill read one value: the device's, a step the device has not answered, the device's again"
echo "ok   probe: a slider's percent says where its fill is, before and after the device answers ($(reading sliders_agree))"
