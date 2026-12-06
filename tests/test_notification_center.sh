#!/usr/bin/env bash
# J21: the right panel is the Notification Center. The real SidebarRight in a probe shell, Hyprland nested in a
# headless KWin on a private bus, notifications sent with notify-send, real keys through wtype. It reads back:
#   - two app groups (two notifications each), each with a clear button, and clearing one removes only that group
#   - one collapsed System group whose row reads "Memory shortage avoided ×6", from two senders
#   - no quick toggles or sliders in the panel, and no widget cards: calendar, to-do and timer are island pages
#   - Tab reaches a group, Enter expands it, Delete clears it, Escape closes the panel
#   - in KWin at 1920x1200 and 1366x768, with twelve tiles or more: the notifications get half the panel, or all the
#     room they ask for where the panel, as tall as what it holds, stops short of the screen; at the smaller size
#     three of them are whole in view
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
SR="$SHELL_ROOT/modules/koompi/sidebarRight"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

grep -qE 'QuickSliders|QuickPanel|sidebarRightControls|ChargeLimitRow' "$SR/SidebarRightContent.qml" "$SR/SidebarRight.qml" \
    && fail "the panel still names the quick sliders, toggles or controls page"
grep -q 'systemApps' "$SHELL_ROOT/modules/common/Config.qml" || fail "Config has no notifications.systemApps"
echo "ok   source: no controls in the panel, notifications.systemApps exists"

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype notify-send; do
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
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/nc_probe.qml" <<'QML'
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

    function walk(item, out, seen) {
        if (!item || seen.has(item)) return;
        seen.add(item);
        out.push(item);
        for (const child of item.children ?? []) walk(child, out, seen);
        if (item.contentItem) walk(item.contentItem, out, seen);
    }
    function all() {
        const out = [];
        walk(sr.content, out, new Set());
        return out;
    }
    function named(prefix) {
        return all().filter(i => (i.objectName ?? "").startsWith(prefix) && i.visible);
    }

    IpcHandler {
        target: "probe"

        function groups(): string {
            return named("nc-group-").map(g => `${g.objectName.slice(9)}:${g.notificationCount}:${named("nc-clear-" + g.objectName.slice(9)).length}`).join(",");
        }
        function system(): string {
            const g = named("nc-system")[0];
            if (!g) return "none";
            return `${named("nc-system").length} expanded=${g.expanded} rows=${named("nc-sysrow-").map(r => r.label).join("|")}`;
        }
        function controls(): string {
            const found = all().map(i => `${i}`);
            return `${found.filter(t => /QuickSliders|QuickPanel|Android\w+Toggle|Classic\w+Toggle/.test(t)).length}/${found.filter(t => t.startsWith("QuickToggleButton")).length}`;
        }
        function order(): string {
            return named("w-").sort((a, b) => a.mapToItem(sr.content, 0, 0).y - b.mapToItem(sr.content, 0, 0).y).map(w => w.objectName).join(",");
        }
        function clear(app: string): void {
            named("nc-clear-" + app)[0]?.clicked();
        }
        function focused(): string {
            const item = sr.content?.Window.window?.activeFocusItem;
            return item ? (item.objectName || `${item}`.replace(/_QMLTYPE.*/, "")) : "none";
        }
        function expanded(app: string): string {
            return `${named("nc-group-" + app)[0]?.expanded}`;
        }
        function open(): string {
            return `${GlobalStates.sidebarRightOpen}`;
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
qs -p nc_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
for _ in $(seq 1 80); do qs -p nc_probe.qml ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 4
call() { qs -p nc_probe.qml ipc call "$@" 2> /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
keys() { wtype -k Shift_R "$@"; sleep 0.8; }

for app in alpha beta; do
    notify-send -a "$app" "$app one" "first"
    notify-send -a "$app" "$app two" "second"
done
for _ in 1 2 3; do
    notify-send -a "Linux Kernel" -h string:x-kde-appname:oom_notifier "Memory shortage avoided" "The system freed memory"
    notify-send -a KOOMPI "Memory shortage avoided" "The system freed memory"
done
sleep 1.5
call sidebarRight open
sleep 2.5
note groups "$(call probe groups)"
note system "$(call probe system)"
note controls "$(call probe controls)"
note order "$(call probe order)"

call probe clear alpha
sleep 1.5
note groups_after_clear "$(call probe groups)"

notify-send -a alpha "alpha again" "back"
sleep 1
for _ in $(seq 1 60); do keys -k Tab; [[ $(call probe focused) == nc-group-* ]] && break; done
note focus_tab "$(call probe focused)"
keys -k Return
note expanded_after_enter "$(call probe expanded alpha)"
keys -k Delete
sleep 1
note groups_after_delete "$(call probe groups)"
keys -k Escape
sleep 0.8
note open_after_escape "$(call probe open)"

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
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25 >&2; }
expect() { [[ "$(reading "$1")" == "$2" ]] || { dump; fail "$3: got '$(reading "$1")', wanted '$2'"; }; }

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }

expect groups "beta:2:1,alpha:2:1" "two app groups with a clear button each, newest first"
expect system "1 expanded=false rows=Memory shortage avoided ×6" "one collapsed System group, identical rows counted"
echo "ok   probe: two app groups with a clear each; one collapsed System group reading ×6"
expect controls "0/3" "quick toggles and sliders in the panel (the header keeps its three buttons)"
expect order "" "no widget cards left in the panel"
echo "ok   probe: no quick toggles; no widget cards"
expect groups_after_clear "beta:2:1" "clearing alpha"
echo "ok   probe: clearing one group leaves the other"
expect focus_tab "nc-group-alpha" "Tab reaches a group"
expect expanded_after_enter "true" "Enter expands the focused group"
expect groups_after_delete "beta:2:1" "Delete clears the focused group"
expect open_after_escape "false" "Escape closes the panel"
echo "ok   probe: Tab, Enter, Delete and Escape work from the keyboard"

# The room the notifications get, with the founder's twelve-plus tiles, Bluetooth and Battery shown and eight
# notifications from seven apps, under a 40 px bar: at 1920x1200 at least half the panel, at 1366x768 three whole
# groups in view. Hyprland nests at 1280x720 whatever it is asked, so these run in KWin itself at each size.
cat > "$WORK/shell/room_probe.qml" <<'QML'
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.sidebarRight
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: probe
    PanelWindow {
        anchors { top: true; left: true; right: true }
        implicitHeight: Appearance.sizes.baseBarHeight
        exclusiveZone: Appearance.sizes.baseBarHeight
        color: "transparent"
    }
    SidebarRight {
        id: sr
    }
    // the notification server starts with the service; the shell's bar starts it, here nothing else would
    Component.onCompleted: {
        void Notifications.silent;
        if (Config.ready) probe.seen = probe.flat(Config.options, "", {});
    }
    // the config file is the user's: every value that changes once it is read is logged, with when
    property var seen: null
    readonly property double t0: Date.now()
    function flat(obj, path, out) {
        for (const key in obj) {
            const v = obj[key];
            if (typeof v === "function" || key === "objectName") continue;
            if (v && typeof v === "object" && "objectName" in v) flat(v, path + key + ".", out);
            else out[path + key] = JSON.stringify(v);
        }
        return out;
    }
    Connections {
        target: Config
        function onReloaded() { probe.seen = probe.flat(Config.options, "", {}); }
    }
    Connections {
        target: Config.options
        function onAdapterUpdated() {
            const now = probe.flat(Config.options, "", {}), was = probe.seen;
            const changed = Object.keys(now).filter(k => !was || now[k] !== was[k]);
            const named = was ? changed.slice(0, 12).map(k => `${k}=${String(now[k]).slice(0, 60)}`).join(" ") : `${changed.length} values, before the file was read`;
            console.log(`[room] config changed ${Math.round(Date.now() - probe.t0)} ms in: ${named || "no value"}`);
            probe.seen = now;
        }
    }
    function walk(item, out) {
        if (!item) return out;
        out.push(item);
        for (const child of item.children ?? []) walk(child, out);
        return out;
    }
    function named(name) { return walk(sr.content, []).find(i => i.objectName === name) ?? null; }

    IpcHandler {
        target: "probe"
        // Bluetooth and the battery exist on the founder's laptop and not in a headless session
        function founder(): void {
            const bt = named("cc-bluetooth");
            if ("available" in bt) bt.available = true; else bt.visible = true;
            const battery = sr.content.head.column.children.find(k => String(k).startsWith("QQuickLoader") && !k.active);
            battery.active = true;
            battery.visible = true;
        }
        // the optional tiles in the order the grid places them
        function order(): string {
            const kids = (named("cc-wifi")?.parent?.children ?? []).filter(k => /^cc-extra-/.test(k.objectName ?? "") && k.objectName !== "cc-extra-powerProfile");
            return kids.map((k, i) => [k.cell ?? i, k.objectName.slice(9)]).sort((x, y) => x[0] - y[0]).map(p => p[1]).join(",");
        }
        function room(): string {
            const c = sr.content, body = c.body, card = named("panel-card") ?? c.children.find(k => String(k).startsWith("QQuickRectangle") && k.height > 100);
            const notes = c.notes ?? body;
            const room = named("nc-room");
            const tiles = walk(c, []).filter(i => /^cc-/.test(i.objectName ?? "") && i.tile && (i.available ?? i.visible)).length;
            // the notifications' view: their own scroll, cut by the panel's
            const top = room ? Math.max(0, room.mapToItem(body, 0, 0).y) : c.head.mapToItem(body, 0, c.head.height).y + Appearance.spacing.normal;
            const height = Math.round(Math.max(0, Math.min(body.height, room ? top + room.height : body.height) - top));
            const groups = walk(c, []).filter(i => (i.objectName ?? "").startsWith("nc-group-") && i.visible);
            const whole = groups.filter(g => {
                const t = g.mapToItem(body, 0, 0).y, n = g.mapToItem(notes, 0, 0).y;
                return t >= top && t + g.height <= top + height && n >= 0 && n + g.height <= notes.height;
            }).length;
            return `tiles=${tiles} panel=${Math.round(card.height)} notes=${height} groups=${groups.length} whole=${whole}`;
        }
    }
}
QML
cat > "$WORK/room.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/shell"
qs -p room_probe.qml > "$WORK/room-qs.log" 2>&1 &
qs_pid=$!
for _ in $(seq 1 80); do qs -p room_probe.qml ipc show > /dev/null 2>&1 && break; sleep 0.5; done
sleep 4
call() { qs -p room_probe.qml ipc call "$@" 2> /dev/null; }
snap() { cp "$XDG_CONFIG_HOME/koompi/config.json" "$WORK/room-$ROOM_SIZE-$1.json"; }
notify-send -a Recorder "Recording stopped" "Stopped"
notify-send -a Recorder "Recording started" "recording_2026-12-03_10.22.11.mp4"
notify-send -a Browser "Tender run" "Action dashboard, Thursday"
notify-send -a Mail "Session paused" "Your answer is needed"
notify-send -a Launcher "PdfCraft 0.23.2 is available" "Open the launcher to update"
notify-send -a Power "Low battery" "Consider plugging in your device"
notify-send -a Chat "Toursanak webapp" "cannot reach the Mac from here"
notify-send -a Telegram "Dara" "See you at nine"
sleep 1
snap before
call sidebarRight open
sleep 2
call probe founder
sleep 2
echo "$ROOM_SIZE $(call probe room)" >> "$WORK/room"
echo "$ROOM_SIZE-order $(call probe order)" >> "$WORK/room"
snap after
kill "$qs_pid" 2> /dev/null
SH
chmod +x "$WORK/room.sh"
printf '{"windows": {"workspaceHelp": false}, "controlCenter": {"extraModules": ["screenRecord", "gameMode", "easyEffects", "cloudflareWarp", "antiFlashbang", "mic"]}}\n' \
    > "$WORK/room-config.json"
printf '#!/usr/bin/env bash\necho "Status update: Disconnected"\nexit 0\n' > "$WORK/bin/warp-cli"
chmod +x "$WORK/bin/warp-cli"
for size in 1920x1200 1366x768; do
    rm -rf "$WORK/room-home" "$RUN/room"
    mkdir -p "$WORK/room-home/.config/koompi" "$WORK/room-home/.local/state/quickshell/user" "$WORK/room-home/.local/share" "$WORK/room-home/.cache" "$RUN/room"
    chmod 700 "$RUN/room"
    cp "$WORK/room-config.json" "$WORK/room-home/.config/koompi/config.json"
    echo greeted > "$WORK/room-home/.local/state/quickshell/user/first_run.txt"
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" ROOM_SIZE="$size" \
        HOME="$WORK/room-home" XDG_RUNTIME_DIR="$RUN/room" XDG_CONFIG_HOME="$WORK/room-home/.config" \
        XDG_STATE_HOME="$WORK/room-home/.local/state" XDG_CACHE_HOME="$WORK/room-home/.cache" XDG_DATA_HOME="$WORK/room-home/.local/share" \
        PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
        timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width "${size%x*}" --height "${size#*x}" \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/room.sh" > "$WORK/room-kwin.log" 2>&1
    # the shell's start and the panel are told apart: the file before the panel opens, and after it is read
    snaps="$WORK/room-$size"
    cmp -s "$WORK/room-config.json" "$snaps-before.json" && start=same || start=rewritten
    cmp -s "$snaps-before.json" "$snaps-after.json" && panel=same || panel=rewritten
    lost="$(jq -rn --slurpfile a "$WORK/room-config.json" --slurpfile b "$WORK/room-home/.config/koompi/config.json" \
        '$a[0] | [paths(type != "object") as $p | select(($b[0] | getpath($p)) != getpath($p)) | $p | map(tostring) | join(".")] | join(",")')" \
        || lost=unreadable
    echo "$size-config start=$start panel=$panel lost=${lost:-none}" >> "$WORK/room"
    grep -ho '\[room\] config changed.*' "$WORK/room-qs.log" | sed "s/^/$size /" >> "$WORK/room-writes"
done
room() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/room" 2> /dev/null; }
roomdump() { echo "--- room ---" >&2; cat -- "$WORK/room" "$WORK/room-writes" >&2 2> /dev/null; grep -vE 'qmlscanner|^\s*$' "$WORK/room-qs.log" 2> /dev/null | tail -20 >&2; }
big="$(room 1920x1200)"
[[ $big =~ tiles=([0-9]+)\ panel=([0-9]+)\ notes=([0-9]+)\ groups=([0-9]+)\ whole=([0-9]+) ]] || { roomdump; fail "the room at 1920x1200: no reading"; }
# the panel is as tall as what it holds: where it stops short of the screen the notifications have all they ask for,
# every group whole in view and nothing to scroll; where it is cut to the screen they keep half of it
(( BASH_REMATCH[1] >= 12 && (BASH_REMATCH[3] * 2 >= BASH_REMATCH[2] || (BASH_REMATCH[4] > 0 && BASH_REMATCH[5] == BASH_REMATCH[4])) )) \
    || { roomdump; fail "at 1920x1200 with twelve tiles or more the notifications get half the panel or more, or every group whole in view: $big"; }
echo "ok   room: at 1920x1200 the notifications get half the panel or more, or every group whole in view ($big)"
small="$(room 1366x768)"
[[ $small =~ whole=([0-9]+) ]] || { roomdump; fail "the room at 1366x768: no reading"; }
(( BASH_REMATCH[1] >= 3 )) || { roomdump; fail "at 1366x768 three notifications are whole in view: $small"; }
echo "ok   room: at 1366x768 three notifications or more are whole in view ($small)"
stored="$(jq -r '.controlCenter.extraModules | map(select(. != "powerProfile")) | join(",")' "$WORK/room-config.json")"
for size in 1920x1200 1366x768; do
    [[ $(room "$size-order") == "$stored" ]] || { roomdump; fail "at $size the optional tiles keep the stored order $stored: got '$(room "$size-order")'"; }
    [[ $(room "$size-config") =~ panel=same\ lost=none$ ]] \
        || { roomdump; fail "at $size opening the panel leaves the user's config as it was, and every value they stored is still in it: $(room "$size-config")"; }
    [[ $(room "$size-config") == start=same* ]] || echo "INFO at $size the file was rewritten before the panel opened, by the shell's start"
done
sed 's/^/INFO /' "$WORK/room-writes" 2> /dev/null
echo "ok   room: the optional tiles in the stored order ($stored) at both sizes; opening the panel wrote nothing to the config, and every value the user stored is in it as stored"
