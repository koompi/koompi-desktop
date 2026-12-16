#!/usr/bin/env bash
# The island's Day and Timer pages (docs/design/island-2026-11.md 4.7, 4.8; docs/navigation.md Roles). A probe runs the
# real Island and two bar pomodoro chips in Hyprland nested in a headless KWin, on a private bus and its own runtime
# dir, with a seeded to-do file, a calendar served from a file:// link, weather off and a battery from a stand-in
# koompi-shelld. Keys are real, through wtype. It reads back: the to-do rows in order, a tick marking the task done
# and striking it through, Enter adding a task, a dated line read for its day, time and priority, shown before Enter
# and grouped under its day, vim's j k g i on the rows and h l on the pages, a task ticked earlier today under Done today
# and unticked there, the date as the hero with its ISO week, today's event in the week tile, pageWith day calendar and day todo placing the focus, the
# islandCalendar, islandTodo and islandTimer shortcuts opening and closing their page, weather that is
# off passed over in the key and offered in the tile chooser with what it sends, island.widgets choosing the tiles and
# passing over an unknown name, the event days dotted, Space
# starting the pomodoro on the Timer page, and a phase end raising one peek and no notification. curl is shimmed:
# a file:// link goes through, anything else is logged and refused, and the log must stay empty.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
SR="$SHELL_ROOT/modules/koompi/sidebarRight"
BINDS="$REPO_ROOT/dots/.config/hypr/hyprland/keybinds.lua"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -f "$SHELL_ROOT/modules/koompi/island/pages/DayPage.qml" ]] || fail "there is no Day page (island/pages/DayPage.qml)"
[[ -f "$SHELL_ROOT/modules/koompi/island/pages/TimerPage.qml" ]] || fail "there is no Timer page (island/pages/TimerPage.qml)"
grep -nE 'w-upnext|w-weather|w-todo|w-timer|calendarPage|todoPage|timerPage' "$SR"/SidebarRightContent.qml "$SR"/SidebarRight.qml \
    && fail "the right panel still carries its cards or the calendar, to-do and timer drawer pages"
grep -nE 'sidebarRight(Calendar|Todo|Timer)' "$SR"/SidebarRightContent.qml "$SR"/SidebarRight.qml "$BINDS" \
    && fail "a calendar, to-do or timer shortcut of the right panel is still named"
grep -nE 'showDrawer\("(calendar|todo|timer)"\)|case "(calendar|todo|timer)"' "$SR"/SidebarRightContent.qml "$SR"/SidebarRight.qml \
    && fail "the right panel still opens or dispatches a calendar, to-do or timer drawer"
while IFS='|' read -r key name description; do
    line="$(grep -F "\"SUPER + ALT + $key\"" "$BINDS")"
    [[ "$(grep -c . <<< "$line")" -eq 1 ]] || fail "SUPER + ALT + $key is bound $(grep -c . <<< "$line") times"
    grep -qE "^hl\.bind\(\"SUPER \+ ALT \+ $key\", hl\.dsp\.global\(\"quickshell:$name\"\)" <<< "$line" \
        || fail "keybinds.lua does not bind SUPER + ALT + $key to quickshell:$name: $line"
    grep -qF "description = \"$description\"" <<< "$line" || fail "SUPER + ALT + $key is not described as \"$description\": $line"
done <<'EOF'
C|islandCalendar|Shell: Island - calendar
D|islandTodo|Shell: Island - to-do list
T|islandTimer|Shell: Island - timer
EOF
echo "ok   static: Day and Timer pages exist, the right panel has no cards or moved drawers, Super+Alt+C/D/T are bound once to the island, as the cheatsheet says"

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype curl cargo; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done
# the list's one writer, as setup builds it (shell-services/todo)
TODO_TARGET="${XDG_CACHE_HOME:-$HOME/.cache}/koompi/test-build/shell-services"
(cd "$REPO_ROOT/shell-services" && cargo build --quiet --locked -p koompi-todo --target-dir "$TODO_TARGET") || fail "koompi-todo did not build"

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/hr.XXXXXX)"
trap 'rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
STATE="$HOME_DIR/.local/state/quickshell"
mkdir -p "$HOME_DIR/.config/hypr" "$HOME_DIR/.config/koompi" "$STATE/user" "$HOME_DIR/.local/share" "$HOME_DIR/.cache" \
    "$WORK/bin" "$WORK/shell"
echo greeted > "$STATE/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done

# a four-second lap, so the phase ends while the test waits
cat > "$HOME_DIR/.config/koompi/config.json" <<'JSON'
{"windows": {"workspaceHelp": false}, "bar": {"weather": {"enable": false}},
 "time": {"pomodoro": {"focus": 4, "breakTime": 3, "longBreak": 5}}}
JSON
cat > "$STATE/user/todo.json" <<'JSON'
[{"content": "Pay the electricity bill", "done": false}, {"content": "Call Dara", "done": false},
 {"content": "Old task", "done": true}, {"content": "Book the meeting room", "done": false}]
JSON
today="$(date +%Y%m%d)"
later="$(date -d '+2 days' +%Y%m%d)"
cat > "$WORK/cal.ics" <<ICS
BEGIN:VCALENDAR
VERSION:2.0
BEGIN:VEVENT
DTSTART:${today}T100000
DTEND:${today}T110000
SUMMARY:Team standup
END:VEVENT
BEGIN:VEVENT
DTSTART:${later}T140000
DTEND:${later}T150000
SUMMARY:Dentist
END:VEVENT
END:VCALENDAR
ICS
printf '{"calendar": {"icsUrl": "file://%s"}}\n' "$WORK/cal.ics" > "$STATE/states.json"

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1280x800", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

REAL_CURL="$(command -v curl)"
cat > "$WORK/bin/curl" <<'SH'
#!/usr/bin/env bash
for arg in "$@"; do
    [[ "$arg" == *://* && "$arg" != file://* ]] && { printf 'curl %s\n' "$*" >> "$WORK/net.log"; exit 1; }
done
exec "$REAL_CURL" "$@"
SH
cat > "$WORK/bin/notify-send" <<'SH'
#!/usr/bin/env bash
printf 'notify-send %s\n' "$*" >> "$WORK/notify.log"
SH
# the battery comes from this stand-in, so the host's charge never reaches the tile
cat > "$WORK/bin/koompi-shelld" <<'SH'
#!/usr/bin/env bash
printf '{"type":"hello","protocol":1}\n'
while true; do
    printf '{"type":"state","service":"power","state":{"on_battery":true,"plugged_in":false,"display":{"present":true,"state":"discharging","charging":false,"percentage":64,"time_to_empty":9000}}}\n' || exit 0
    sleep 1
done
SH
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/day_probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island
import qs.modules.koompi.bar

ShellRoot {
    id: probe
    property int peeks: 0
    property string peekText: ""

    Island { id: island }

    // two bars' chips: a phase end must raise one peek, not one per bar
    PanelWindow {
        anchors.bottom: true
        implicitWidth: 300
        implicitHeight: Appearance.sizes.barHeight
        color: "transparent"
        Row {
            Pomodoro {}
            Pomodoro {}
        }
    }

    Connections {
        target: GlobalStates
        function onIslandPeekRequested(spec) {
            if (spec.id !== "timer")
                return;
            probe.peeks++;
            probe.peekText = spec.text;
        }
    }

    function walk(item, out) {
        if (!item) return;
        out.push(item);
        for (const child of item.children ?? []) walk(child, out);
    }
    function named(name) {
        const out = [];
        walk(island.window?.contentItem, out);
        const root = island.window?.contentItem;
        return out.filter(i => i.objectName === name && i.visible).sort((a, b) => a.mapToItem(root, 0, 0).y - b.mapToItem(root, 0, 0).y || a.mapToItem(root, 0, 0).x - b.mapToItem(root, 0, 0).x);
    }
    function struck(item) {
        const out = [];
        walk(item, out);
        return out.some(i => i.font?.strikeout === true);
    }

    IpcHandler {
        target: "probe"
        function ready(): string { return String(Config.ready && Persistent.ready && Todo.smart); }
        function snap(): string { return `${island.state} ${island.opened ? island.page : "-"}`; }
        function focused(): string {
            const item = island.window?.contentItem?.Window.window?.activeFocusItem;
            return item ? (item.objectName || `${item}`.replace(/_QMLTYPE.*|\(.*/, "")) : "none";
        }
        function rows(): string { return probe.named("day-todo-row").map(r => r.content).join("|"); }
        function tick(n: int): void { probe.named("day-todo-row")[n]?.children[0].clicked(); }
        function row(n: int): string { const r = probe.named("day-todo-row")[n]; return r ? `${r.content} done=${r.done} struck=${probe.struck(r)}` : "none"; }
        function todo(): string { return Todo.list.map(t => `${t.content}:${t.done}`).join("|"); }
        function count(): string { return probe.named("day-todo-count")[0]?.text ?? "none"; }
        function last(): string { const t = Todo.list.find(t => t.content === "Pay rent") ?? {}; return `${t.content}|${t.due ?? ""}|${t.priority ?? 0}|${t.repeat ?? ""}`; }
        function preview(): string { return probe.named("day-todo-preview")[0]?.text ?? "none"; }
        function focusedRow(): string { return probe.named("day-todo-row").find(r => r.children[0].activeFocus)?.content ?? "none"; }
        function headings(): string { return probe.named("day-todo-heading").map(h => h.text).join("|"); }
        function tiles(): string {
            return ["weather", "week", "focus", "battery", "moon"].map(n => probe.named(`day-tile-${n}`)[0]).filter(t => t).sort((a, b) => a.mapToItem(null, 0, 0).y - b.mapToItem(null, 0, 0).y).map(t => t.objectName.slice(9)).join(",");
        }
        function widgets(names: string): string { Config.options.island.widgets = names.split(","); return Array.from(Config.options.island.widgets).join(","); }
        // the chooser's weather row, shown or not: whether it can be picked and what it says picking it sends
        function offer(): string {
            const out = [];
            walk(island.window?.contentItem, out);
            const row = out.find(i => i.objectName === "day-choose-weather");
            return row ? `${row.enabled} ${row.note}` : "none";
        }
        function dots(): int { return probe.named("day-calendar-dot").length; }
        function hero(): string { return ["day-hero-number", "day-hero-week"].map(n => probe.named(n)[0]?.text ?? "-").join("|"); }
        function weekItems(): string { return probe.named("day-week-item").map(i => i.text).join("|"); }
        function calendar(): string { return `${GoogleCalendar.connected} ${GoogleCalendar.events.length} ${GoogleCalendar.error || "ok"}`; }
        function running(): string { return String(TimerService.pomodoroRunning); }
        function peek(): string { return `${probe.peeks} ${probe.peekText}`; }
        function reset(): void { TimerService.resetPomodoro(); }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p day_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p day_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == true ]] && break; sleep 0.5; done
sleep 2
check() { if [[ "$2" == "$3" ]]; then echo "PASS $1"; else echo "FAIL $1: got '$2', wanted '$3'"; fi; }
keys() { wtype -k Shift_R "$@"; sleep 0.8; }

call island page day; sleep 2
check "page day opens the Day page" "$(call probe snap)" "open day"
check "the add field has the focus" "$(call probe focused)" day-todo-field
check "the unfinished tasks, in order" "$(call probe rows)" "Pay the electricity bill|Call Dara|Book the meeting room"
check "the count of done tasks" "$(call probe count)" "1 of 4 done"
call probe tick 0; sleep 0.5
check "a tick marks the first task done in Todo.list" "$(call probe todo)" "Pay the electricity bill:true|Call Dara:false|Old task:true|Book the meeting room:false"
check "and it stays, checked and struck through" "$(call probe row 0)" "Pay the electricity bill done=true struck=true"
wtype -k Shift_R; wtype "Buy rice"; sleep 0.5; keys -k Return
check "Enter adds the typed task" "$(call probe todo | awk -F'|' '{ print $NF }')" "Buy rice:false"
check "and it shows in the list" "$(call probe rows | awk -F'|' '{ print $NF }')" "Buy rice"
wtype -k Shift_R; wtype "Pay rent tomorrow 5pm !!"; sleep 0.5
check "what the line says is shown before Enter" "$(call probe preview | sed -E 's/^Tomorrow .+ · High$/day, time and priority/')" "day, time and priority"
keys -k Return
check "the line is read for its day, time and priority" "$(call probe last)" "Pay rent|$(date -d tomorrow +%Y-%m-%d)T17:00|1|"
check "a dated task goes first, under its day" "$(call probe rows | cut -d'|' -f1)" "Pay rent"
check "the list is grouped by when it is due" "$(call probe headings)" "Tomorrow|No date"
keys -k Up
check "Up from the field reaches the last task" "$(call probe focusedRow)" "Buy rice"
keys -k k
check "k moves up a task" "$(call probe focusedRow)" "Book the meeting room"
keys -k j
check "j moves down a task" "$(call probe focusedRow)" "Buy rice"
keys -k g
check "g goes to the first task" "$(call probe focusedRow)" "Pay rent"
keys -k i
check "i goes back to the add field" "$(call probe focused)" day-todo-field
keys -k Up; keys -k l
check "l steps to the next page, as Right does" "$(call probe snap)" "open timer"
keys -k h
check "h steps back" "$(call probe snap)" "open day"
call island close; sleep 0.5; call island page day; sleep 1.5
check "a task ticked earlier today waits under Done today" "$(call probe headings)" "Tomorrow|No date|Done today"
keys -k Up; keys -k space; sleep 0.5
check "and Space there unticks it" "$(call probe todo | tr '|' '\n' | grep '^Pay the electricity bill:')" "Pay the electricity bill:false"
check "weather is off: the key's weather is passed over" "$(call probe tiles)" "week,focus"
check "and the tile chooser offers to turn it on, saying what it sends" "$(call probe offer)" "true Sends your location to wttr.in"
check "the calendar was read from its file" "$(call probe calendar)" "true 2 ok"
check "today, the day with the second event and the day of the dated task are dotted" "$(call probe dots)" 3
check "the date is the hero: the day large, and today's week" "$(call probe hero)" "$(date +%-d)|Today · W$((10#$(date +%V)))"
check "the week tile lists today's first items" "$(call probe weekItems)" "Team standup"

check "island.widgets takes the names" "$(call probe widgets moon,battery)" "moon,battery"; sleep 0.5
check "island.widgets picks the tiles" "$(call probe tiles)" "moon,battery"
check "and an unknown one" "$(call probe widgets nope,moon)" "nope,moon"; sleep 0.5
check "an unknown name is passed over" "$(call probe tiles)" "moon,week"
check "weather put in the key while off" "$(call probe widgets weather,moon)" "weather,moon"; sleep 0.5
check "is passed over like an unknown name" "$(call probe tiles)" "moon,week"

call island close; sleep 0.5
call island pageWith day calendar; sleep 1
check "pageWith day calendar puts the focus in the month" "$(call probe focused)" day-calendar-grid
call island close; sleep 0.5
call island pageWith day todo; sleep 1
check "pageWith day todo puts it in the add field" "$(call probe focused)" day-todo-field
call island close; sleep 0.5

# the shortcuts Super+Alt+C, D and T dispatch, as the cheatsheet runs a row: wtype's keys never reach a bind
shortcut() { hyprctl dispatch "hl.dsp.global(\"quickshell:$1\")" > /dev/null 2>&1; sleep 1; }
shortcut islandCalendar
check "islandCalendar opens the Day page" "$(call probe snap)" "open day"
check "with the focus in the month" "$(call probe focused)" day-calendar-grid
shortcut islandCalendar
check "and again closes it" "$(call probe snap)" "rest -"
shortcut islandTodo
check "islandTodo puts the focus in the add field" "$(call probe focused)" day-todo-field
shortcut islandTodo
check "and again closes it" "$(call probe snap)" "rest -"
shortcut islandTimer
check "islandTimer opens the Timer page" "$(call probe snap)" "open timer"
shortcut islandTimer
check "and again closes it" "$(call probe snap)" "rest -"

call island page timer; sleep 1.5
check "page timer opens the Timer page" "$(call probe snap)" "open timer"
keys -k space
check "Space starts the pomodoro" "$(call probe running)" true
keys -k Escape
check "Escape closes the island" "$(call probe snap)" "rest -"
for _ in $(seq 1 20); do [[ "$(call probe peek)" != 0* ]] && break; sleep 0.5; done
sleep 1
check "a phase end raises one peek, not one per bar" "$(call probe peek)" "1 Break · 0 min"
call probe reset

kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
echo DONE
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" REAL_CURL="$REAL_CURL" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" KOOMPI_TODO_BIN="$TODO_TARGET/debug/koompi-todo" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1480 --height 1000 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep -E '^(PASS|FAIL) ' "$WORK/kwin.log"
plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
grep -qx DONE "$WORK/kwin.log" || { tail -30 "$WORK/kwin.log" >&2; grep -E 'WARN|ERROR' <<< "$plain" | tail -20 >&2; fail "the probe did not finish"; }
grep -q '^FAIL ' "$WORK/kwin.log" && { grep -E 'WARN|ERROR' <<< "$plain" | grep -v 'Signal detected' | head -40 >&2; fail "the Day and Timer pages did not behave as the design says"; }
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|island: page|nope|day/|timer/' <<< "$plain")"
[[ -z "$errors" ]] || { printf '%s\n' "$errors" >&2; fail "the pages logged errors"; }
[[ ! -s "$WORK/net.log" ]] || { cat "$WORK/net.log" >&2; fail "something reached for the network"; }
grep -q "notify-send Pomodoro" "$WORK/notify.log" 2> /dev/null && fail "the phase end still sent a notification; the peek is its one voice"
echo "ok   island day: tasks in order, tick and add, focus by argument and by shortcut, weather off, tiles by key, event days, Space starts the timer, one peek and no notification, nothing fetched"
