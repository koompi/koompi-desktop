#!/usr/bin/env bash
# One notice, in one place (job O; the founder, 2026-12-04: "make sure the notifications isn't redundant. it should be
# only one and minimal"). A notification arrives as one peek from the island: the newest, and "+N" for the others
# waiting behind it; nothing stacks, and the corner toast stack is gone. Afterwards it is in the right panel's list. A
# critical one stays; a low one goes to the list alone; Do Not Disturb lets nothing but the desktop's own critical one
# and a pomodoro phase peek, an app's critical one waits too, and still marks the bell. The peek waits for a peek of the
# shell's own and for an open island. A click opens what it is about, Super+, (dismissOne) takes it down. A pomodoro
# phase is one peek and no notification. A newer notice takes the place of the shown one on one fade inside 200 ms (100
# with Reduce Motion), the card holding its width and its fill.
# A probe runs the real Island, the real Notifications on a private bus and a bar's pomodoro chip in a headless KWin;
# notify-send, koompi-notify-send and busctl send the notices.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"

failed=0
fail() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }

[[ -e "$SHELL_ROOT/modules/koompi/notificationPopup" ]] && fail "the corner toast stack (modules/koompi/notificationPopup) is still there"
grep -n 'notificationPopup\|NotificationPopup' "$SHELL_ROOT/shell.qml" && fail "shell.qml still loads the corner toasts"
grep -rn 'quickshell:notificationPopup' "$SHELL_ROOT" --include='*.qml' && fail "a shell surface is still the corner toast layer"
grep -n 'notify-send' "$SHELL_ROOT/services/TimerService.qml" && fail "a pomodoro phase still sends a notification beside its peek"
(( failed )) || echo "ok   static: no corner toast in the koompi family, and the pomodoro sends no notification"

for tool in qs kwin_wayland dbus-run-session notify-send busctl; do command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed"; exit "$failed"; }; done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SHELL_DIR="$WORK/config/quickshell/koompi"
mkdir -p "$SHELL_DIR" "$WORK/bin" "$WORK/home" "$WORK/config/koompi" "$WORK/state/quickshell/user" "$WORK/cache" "$WORK/data" "$WORK/rt" && chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do [[ "$(basename -- "$entry")" == shell.qml ]] || ln -s "$entry" "$SHELL_DIR/$(basename -- "$entry")"; done
echo greeted > "$WORK/state/quickshell/user/first_run.txt"
# a short notice time and a two-second focus lap, so the test sees both end
cat > "$WORK/config/koompi/config.json" << 'JSON'
{"windows": {"workspaceHelp": false}, "light": {"night": {"automatic": false}}, "notifications": {"timeout": 2500},
 "time": {"pomodoro": {"focus": 2, "breakTime": 60, "longBreak": 60}}}
JSON
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
# HyprlandXkb's one question; there is no Hyprland here to ask anything else
cat > "$WORK/bin/hyprctl" << 'SH'
#!/usr/bin/env bash
[[ "$*" == "-j devices" ]] || exit 1
echo '{"mice": [], "keyboards": [{"name": "probe", "main": true, "layout": "us", "variant": "", "active_keymap": "English (US)", "capsLock": false}]}'
SH
chmod +x "$WORK/bin/"*
ln -s "$REPO_ROOT/dots/.local/bin/koompi-notify-send" "$WORK/bin/koompi-notify-send"

cat > "$SHELL_DIR/shell.qml" << 'QML'
import Quickshell
import Quickshell.Io
import QtQuick
import QtTest
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar
import qs.modules.koompi.island

ShellRoot {
    id: probe
    property int timerPeeks: 0
    property bool sampling: false
    property var frames: []

    Island { id: island }
    // the server starts with the shell, as at login, so nothing sent early is lost on either side of the change
    Component.onCompleted: void Notifications.list
    TestEvent { id: events }

    // a bar's pomodoro chip beside the island: the island alone raises the phase's peek, and one must show
    PanelWindow {
        anchors.bottom: true
        implicitWidth: 200
        implicitHeight: Appearance.sizes.barHeight
        color: "transparent"
        Pomodoro {}
    }

    Connections {
        target: GlobalStates
        function onIslandPeekRequested(spec) {
            if (spec.id === "timer")
                probe.timerPeeks++;
        }
    }

    function find(item, test) {
        if (!item)
            return null;
        if (test(item))
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const hit = probe.find(item.children[i], test);
            if (hit)
                return hit;
        }
        return null;
    }
    function row() { return probe.find(island.window?.contentItem, i => i.objectName === "noticeRow"); }
    function shape() { return probe.find(island.window?.contentItem, i => i.drawn !== undefined && i.fillet !== undefined); }
    // notices drawn in this frame: the island's, while it is out and its row shows one
    function onScreen() {
        const w = island.window, r = probe.row();
        return w && w.visible && w.reveal > 0 && r && r.visible && r.shown && r.fadeOpacity > 0 ? 1 : 0;
    }

    FrameAnimation {
        running: probe.sampling
        onTriggered: {
            const r = probe.row(), s = probe.shape();
            probe.frames.push({ "t": Date.now(), "n": probe.onScreen(), "o": r ? r.fadeOpacity : -1, "more": r?.shown?.more ?? -1,
                                "text": r?.shown?.text ?? "", "bw": island.window?.bodyWidth ?? -1, "fill": s ? s.drawn.a : -1 });
        }
    }

    // one notice replaced by a newer one: the row's fade is the one value that moves, and the words change only
    // while it is out; the card holds its width and its fill
    function motion(budget: int): string {
        const f = probe.frames.filter(x => x.o >= 0);
        const start = f.findIndex(x => x.o < 0.999);
        if (start < 1)
            return "no fade in " + f.length + " frames";
        const back = f.findIndex((x, i) => i > start && f.slice(i).every(y => y.o >= 0.999));
        if (back < 0)
            return "the fade did not land";
        const took = f[back].t - f[start - 1].t;
        const gaps = f.slice(1).map((x, i) => x.t - f[i].t).sort((a, b) => a - b), frame = gaps[Math.floor(gaps.length / 2)];
        // the words change at opacity 0 (IslandFade's ScriptAction) and the way back in starts in the same tick, so
        // the first frame with the new words is already rising, steeply in Reduce Motion's short half: the swap is
        // placed by the lower of that frame and the one before it
        const swaps = f.map((x, i) => i > 0 && x.text !== f[i - 1].text ? { "o": Math.min(x.o, f[i - 1].o) } : null).filter(x => x);
        const widths = f.map(x => x.bw), fills = f.map(x => x.fill), low = Math.min(...f.map(x => x.o));
        const out = [];
        if (took > budget + frame)
            out.push("the fade took " + took + " ms, budget " + budget);
        if (low > 0.05)
            out.push("the old words never went out, lowest " + low.toFixed(2));
        if (swaps.length !== 1 || swaps[0].o > 0.5)
            out.push("the words changed " + swaps.length + " times" + (swaps.length ? ", at opacity " + swaps[0].o.toFixed(2) : ""));
        if (Math.max(...widths) - Math.min(...widths) > 0.5)
            out.push("the card moved " + Math.min(...widths) + " to " + Math.max(...widths));
        if (Math.min(...fills) < 0.2)
            out.push("the fill fell to " + Math.min(...fills).toFixed(2));
        return out.length ? out.join("; ") : `ok ${took} ms`;
    }

    IpcHandler {
        target: "probe"
        function ready(): string { return String(Config.ready && Persistent.ready); }
        // state|id|line|more|takes input|waiting
        function snap(): string {
            const s = island.peekSpec, w = island.window;
            return [island.state, s?.id ?? "-", s?.notice?.text ?? "-", s?.notice?.more ?? "-", w ? w.takesInput : "-",
                    Notifications.popupList.length].join("|");
        }
        function list(): string { return Notifications.list.map(n => n.summary).join(","); }
        function unread(): int { return Notifications.unread; }
        function expire(): string { return String(Notifications.list[Notifications.list.length - 1]?.notification?.expireTimeout); }
        function watch(): void { probe.frames = []; probe.sampling = true; }
        function most(): int { probe.sampling = false; return Math.max(0, ...probe.frames.map(f => f.n)); }
        function mores(): string { return [...new Set(probe.frames.filter(f => f.n > 0).map(f => f.more))].join(" "); }
        function move(budget: int): string { probe.sampling = false; return probe.motion(budget); }
        function reduce(on: bool): void { Config.options.appearance.reduceMotion = on; }
        function fast(): int { return Appearance.animation.elementMoveFast.duration; }
        function click(): void {
            const r = probe.row();
            events.mouseClick(r, r.width / 2, r.height / 2, Qt.LeftButton, Qt.NoModifier, -1);
        }
        function panel(): bool { return GlobalStates.sidebarRightOpen; }
        function closePanel(): void { GlobalStates.sidebarRightOpen = false; }
        function pomodoro(): void { TimerService.togglePomodoro(); }
        function stopPomodoro(): void { TimerService.resetPomodoro(); }
        function timerPeeks(): int { return probe.timerPeeks; }
        function enable(on: bool): void { Config.options.island.enable = on; }
        // where the card hangs: its middle against the window's, and the edge the window holds to
        function card(): string {
            const w = island.window, r = probe.row();
            const mid = r.mapToItem(w.contentItem, r.width / 2, 0).x;
            return `${Math.abs(mid - w.width / 2) <= 1 ? "middle" : "off " + (mid - w.width / 2)} ${w.anchors.top ? "top" : "bottom"}`;
        }
    }
}
QML

cat > "$WORK/inner.sh" << 'SH'
#!/usr/bin/env bash
unset HYPRLAND_INSTANCE_SIGNATURE
cd "$WORK/config/quickshell/koompi" || exit 1
qs -c koompi >> "$WORK/qs.log" 2>&1 & QS=$!
trap 'kill $QS 2> /dev/null; wait $QS 2> /dev/null' EXIT
call() { qs -c koompi ipc call -- "$@" 2> /dev/null < /dev/null; }
prop() { qs -c koompi ipc prop get island "$1" 2> /dev/null < /dev/null; }
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
note() { notify-send -a "$1" "$2" "${3:-}" "${@:4}"; }
settle() { for _ in $(seq 1 40); do [[ "$(call probe snap | cut -d'|' -f1,6)" == "rest|0" ]] && return; sleep 0.2; done; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
for _ in $(seq 1 50); do busctl --user status org.freedesktop.Notifications > /dev/null 2>&1 && break; sleep 0.2; done
sleep 1

note Mail "First" "one"; note Chat "Second" "two"; sleep 0.6
check "two at once: one peek, the newer one, +1, and a click reaches it" "$(call probe snap)" "peek|notice|Second|1|true|2"
sleep 3
check "  they leave together after its time, into the list" "$(call probe snap | cut -d'|' -f1,6) $(call probe list)" "rest|0 First,Second"
echo "INFO expireTimeout for notify-send -t 4000, read as ms: $(notify-send -t 4000 -u low probe expire; sleep 0.3; call probe expire)"

call probe watch
for i in 1 2 3 4 5; do note "App $i" "Note $i" "body $i"; sleep 0.4; done
check "five in two seconds: one peek, the last, +4" "$(call probe snap | cut -d'|' -f1-4)" "peek|notice|Note 5|4"
check "  never more than one notice on screen in any frame" "$(call probe most)" 1
check "  the count only rises" "$(call probe mores)" "0 1 2 3 4"
check "  all five in the list, in order" "$(call probe list)" "First,Second,probe,Note 1,Note 2,Note 3,Note 4,Note 5"
check "  each marks the bell" "$(call probe unread)" 8
settle

note Mail "Lunch" "" -u low; sleep 0.6
check "a low one goes to the list alone" "$(call probe snap | cut -d'|' -f1,6) $(call probe list | tr ',' '\n' | tail -1)" "rest|0 Lunch"

note Power "Battery" "five percent" -u critical -t 1500; sleep 3.5
check "a critical one stays past the time, its sender's own too" "$(call probe snap | cut -d'|' -f1-4)" "peek|notice|Battery|0"
note Chat "Hello" ""; sleep 0.6
check "  a newer one shows over it, +1" "$(call probe snap | cut -d'|' -f2-4)" "notice|Hello|1"
sleep 3
check "  and it comes back when that one leaves" "$(call probe snap | cut -d'|' -f1-4)" "peek|notice|Battery|0"
check "Super+, (dismissOne) takes it down, into the list" "$(call notifications dismissOne) $(sleep 0.4; call probe snap | cut -d'|' -f1,6)" "ok rest|0"

call notifications silent on > /dev/null
call probe watch
for i in 1 2 3 4 5; do note Chat "Quiet $i" ""; done; sleep 1
check "Do Not Disturb: five arrive, nothing peeks" "$(call probe most) $(call probe snap | cut -d'|' -f1)" "0 rest"
check "  all five in the list, and the bell marked for later" "$(call probe list | tr ',' '\n' | grep -c '^Quiet') $(call probe unread)" "5 16"
note Power "Overheating" "" -u critical; sleep 0.6
check "  an app's critical one waits in the list too" "$(call probe snap | cut -d'|' -f1,6) $(call probe list | tr ',' '\n' | tail -1)" "rest|0 Overheating"
note Shell "Critically low battery" "" -u critical; sleep 0.6
check "  the desktop's own critical one peeks: the battery" "$(call probe snap | cut -d'|' -f1-3)" "peek|notice|Critically low battery"
call notifications dismissOne > /dev/null; sleep 0.4
koompi-notify-send -a KOOMPI -u critical "Desktop update pending" "run it"; sleep 0.6
check "  a pending update" "$(call probe snap | cut -d'|' -f1-3)" "peek|notice|Desktop update pending"
call notifications dismissOne > /dev/null
call notifications silent off > /dev/null; settle

koompi-notify-send -a probe "Saved" "click to open" --exec sh -c 'echo clicked > "$0"' "$WORK/clicked"; sleep 0.6
call probe click; sleep 0.5
check "a click runs what the notice is about, and it is done" "$(cat "$WORK/clicked" 2> /dev/null) $(call probe snap | cut -d'|' -f1) $(call probe list | grep -c Saved)" "clicked rest 0"
notify-send -a probe -A default=Open "Invite" "from Dara" > "$WORK/action" & sleep 0.6
call probe click; sleep 0.5
check "  its default action, over the bus" "$(cat "$WORK/action")" default
busctl --user call org.freedesktop.Notifications /org/freedesktop/Notifications org.freedesktop.Notifications Notify \
    "susssasa{sv}i" -- probe 0 "" "Two ways" "pick" 4 a A b B 0 -1 > /dev/null; sleep 0.6
call probe click; sleep 0.4
check "  two actions: the click opens the list, where they are" "$(call probe panel) $(call probe snap | cut -d'|' -f1)" "true rest"
call probe closePanel; settle

call island page media; sleep 0.4
note Chat "While open" ""; sleep 0.6
check "the island open: the notice waits" "$(prop state) $(call probe snap | cut -d'|' -f2)" "open -"
call island close; sleep 0.8
check "  and shows once it closes" "$(call probe snap | cut -d'|' -f1-3)" "peek|notice|While open"
call notifications dismissOne > /dev/null; settle
call osd show check Saved -1 1500 > /dev/null; sleep 0.2
note Chat "Behind" ""; sleep 0.5
check "a peek of the shell's own is not cut short" "$(call probe snap | cut -d'|' -f2)" message
sleep 1.4
check "  the notice follows it" "$(call probe snap | cut -d'|' -f2,3)" "notice|Behind"
call notifications dismissOne > /dev/null; settle

call notifications silent on > /dev/null
call probe pomodoro
timer=""
for _ in $(seq 1 40); do [[ "$(call probe snap | cut -d'|' -f2)" == timer ]] && { timer=yes; break; }; sleep 0.1; done
sleep 1
check "a pomodoro phase under Do Not Disturb: one peek, with a chip on the bar too" "$timer $(call probe timerPeeks)" "yes 1"
check "  and no notification beside it" "$(call probe list | tr ',' '\n' | grep -c -i -E 'pomodoro|break|focus')" 0
call probe stopPomodoro; call osd hide > /dev/null; call notifications silent off > /dev/null; settle

for reduce in false true; do
    call probe reduce "$reduce"; sleep 0.3
    note A "Older" ""; sleep 1
    call probe watch
    note B "Newer" ""; sleep 0.8
    moved="$(call probe move "$(call probe fast)")"
    echo "INFO fade with Reduce Motion $reduce, budget $(call probe fast) ms: $moved"
    check "a newer one takes the shown one's place on one fade (Reduce Motion $reduce)" "${moved%% *}" ok
    call notifications dismissOne > /dev/null; settle
done
call probe reduce false

call probe enable false; sleep 0.3
note Chat "No island" ""; sleep 0.8
check "island off: the same notice, one card, top centre" "$(call probe snap | cut -d'|' -f1-3) $(prop built) $(call probe card)" "peek|notice|No island true middle top"
call notifications dismissOne > /dev/null; call probe enable true
echo DONE
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" \
    XDG_CONFIG_HOME="$WORK/config" XDG_STATE_HOME="$WORK/state" XDG_CACHE_HOME="$WORK/cache" XDG_DATA_HOME="$WORK/data" KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 300 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep -E '^(PASS|FAIL|INFO) ' "$WORK/kwin.log"
grep -qx DONE "$WORK/kwin.log" || { tail -30 "$WORK/qs.log" >&2; fail "the probe did not finish"; }
plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log")"
grep -q '^FAIL ' "$WORK/kwin.log" && { grep -E 'WARN|ERROR' <<< "$plain" | grep -v 'Signal detected' | head -40 >&2; fail "the notices did not behave as job O says"; }
errors="$(grep -E 'TypeError|ReferenceError|SyntaxError|Binding loop|Cannot assign|is not a type' <<< "$plain")"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" >&2; fail "the notices logged errors"; }
(( failed )) || echo "ok   one notice: one peek with +N, never two on screen, the list in order, critical stays, low and Do Not Disturb to the list, a click opens it, Super+, takes it down, it waits for the island and the shell's own peeks, one voice for a pomodoro phase, one fade, island off a card at the top"

# the real shell, its whole koompi family, in Hyprland: which layers are up while five notifications arrive
for tool in Hyprland hyprctl jq; do command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, no layer check"; exit "$failed"; }; done
REAL_PIDOF="$(command -v pidof)"
RUN="$(mktemp -d /tmp/hr.XXXXXX)" && chmod 700 "$RUN"
trap 'rm -rf "$WORK" "$RUN"' EXIT
H="$WORK/h"
mkdir -p "$H/home/.config/hypr" "$H/home/.config/koompi" "$H/home/.local/state/quickshell/user" "$H/home/.cache" "$H/bin"
echo greeted > "$H/home/.local/state/quickshell/user/first_run.txt"
echo '{"windows": {"workspaceHelp": false}, "light": {"night": {"automatic": false}}}' > "$H/home/.config/koompi/config.json"
cat > "$H/home/.config/hypr/hyprland.lua" << 'LUA'
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA
cp "$WORK/bin/koompi-shelld" "$WORK/bin/easyeffects" "$H/bin/"
# a notification daemon on the host is not one in here
printf '#!/usr/bin/env bash\nfor name in "$@"; do case $name in kded6|mako|dunst|swaync) exit 1 ;; esac; done\nexec %q "$@"\n' "$REAL_PIDOF" > "$H/bin/pidof"
chmod +x "$H/bin/pidof"
cat > "$H/inner.sh" << 'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$H/hyprland.log" || exit 1
qs -p "$SHELL_ROOT" > "$H/qs.log" 2>&1 & qs_pid=$!
for _ in $(seq 1 100); do qs -p "$SHELL_ROOT" ipc show > /dev/null 2>&1 && break; sleep 0.5; done
for _ in $(seq 1 50); do busctl --user status org.freedesktop.Notifications > /dev/null 2>&1 && break; sleep 0.2; done
sleep 4
for _ in $(seq 1 40); do hyprctl -j layers | jq -r '[.. | .namespace? // empty] | join(" ")'; sleep 0.1; done > "$H/layers" &
sampler=$!
for i in 1 2 3 4 5; do notify-send -a "App $i" "Note $i" "body"; sleep 0.4; done
echo "STATE $(qs -p "$SHELL_ROOT" ipc prop get island state 2> /dev/null)" >> "$H/out"
wait "$sampler"
kill "$qs_pid"; wait "$qs_pid" 2> /dev/null
nested_hyprland_stop "$hypr_pid" "$HYPRLAND_INSTANCE_SIGNATURE"
echo DONE >> "$H/out"
SH
chmod +x "$H/inner.sh"
env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY H="$H" REPO_ROOT="$REPO_ROOT" SHELL_ROOT="$SHELL_ROOT" \
    HOME="$H/home" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$H/home/.config" XDG_STATE_HOME="$H/home/.local/state" XDG_CACHE_HOME="$H/home/.cache" \
    XDG_DATA_HOME="$H/home/.local/share" PATH="$H/bin:$PATH" KOOMPI_SHELLD="$H/bin/koompi-shelld" DBUS_SYSTEM_BUS_ADDRESS="unix:path=$RUN/no-system-bus" \
    QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$H/inner.sh" > "$H/kwin.log" 2>&1
grep -qx DONE "$H/out" 2> /dev/null || { tail -20 "$H/kwin.log" >&2; tail -20 "$H/qs.log" >&2; fail "the real shell's run did not finish"; }
samples="$(grep -c . "$H/layers")"
toasts="$(grep -c 'quickshell:notificationPopup' "$H/layers")"
island="$(grep -c 'quickshell:island' "$H/layers")"
echo "INFO the real shell, $samples samples of its layers while five arrive: the corner toasts in $toasts, the island in $island; $(grep STATE "$H/out")"
(( samples >= 20 && island >= samples / 2 )) || fail "the real shell's layers were not read ($samples samples, the island in $island)"
(( toasts == 0 )) || fail "the real shell put up the corner toast layer in $toasts of $samples samples"
grep -qx 'STATE peek' "$H/out" || fail "the real shell's island does not peek the notices"
(( failed )) || echo "ok   the real shell: five notifications, the island peeks, no corner toast layer in any sample"
exit "$failed"
