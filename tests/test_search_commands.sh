#!/usr/bin/env bash
# J48: everything the desktop can do to itself is one flat index of leaves in
# services/CommandTree.qml, reachable by typing three letters. Groups are
# headings, not levels: there is no drilling and no back key. The static half
# reads the sources; the probe half loads the real singleton with `qs -p` in a
# headless KWin on a private bus, shimming koompi-hw-fingerprint and
# XDG_STATE_HOME so the two conditions that are not already held by a service
# can be driven both ways.
set -uo pipefail
# extglob so the ANSI escapes qs colours its log with can be stripped by a bash
# replacement instead of a sed round trip.
shopt -s extglob

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
TREE="$SHELL_ROOT/services/CommandTree.qml"
ENTRIES="$SHELL_ROOT/services/commandTree/Entries.qml"
CONDITIONS="$SHELL_ROOT/services/commandTree/Conditions.qml"
RESULT="$SHELL_ROOT/services/commandTree/CommandResult.qml"
BASE="$SHELL_ROOT/modules/common/models/LauncherSearchResult.qml"
LAUNCHER="$SHELL_ROOT/services/LauncherSearch.qml"
# the apps column draws the list now: a row, the list and the keys that drive it
ITEM="$SHELL_ROOT/modules/koompi/launchpad/LaunchpadRow.qml"
WIDGET="$SHELL_ROOT/modules/koompi/launchpad/LaunchpadResults.qml"
KEYS="$SHELL_ROOT/modules/koompi/launchpad/LaunchpadKeys.qml"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for f in "$TREE" "$ENTRIES" "$CONDITIONS" "$RESULT" "$BASE" "$LAUNCHER" "$ITEM" "$WIDGET" "$KEYS"; do
    [[ -f "$f" ]] || fail "missing $f"
done

# LauncherSearch was split under the cap (J23); the leaves reach it through two calls.
allow="$(awk -F'\t' '$1 == "dots/.config/quickshell/koompi/services/LauncherSearch.qml" { print $2 }' "$REPO_ROOT/tests/file-length-allow.txt")"
[[ -z "$allow" ]] || fail "LauncherSearch.qml is still allow-listed at '$allow'; it is under the cap now"
lines="$(wc -l < "$LAUNCHER")"
(( lines <= 400 )) || fail "LauncherSearch.qml is $lines lines, cap is 400"
grep -q 'CommandTree.results(root.query)' "$LAUNCHER" || fail "LauncherSearch.qml does not call CommandTree.results for the / scope"
grep -q 'CommandTree.blended(query)' "$LAUNCHER" || fail "LauncherSearch.qml does not blend the command tree into a plain query"
(( $(grep -c 'CommandTree' "$LAUNCHER") == 2 )) || fail "the CommandTree wiring in LauncherSearch.qml is more than its two calls"
grep -q 'return root.apps.recent();' "$LAUNCHER" || fail "the empty unprefixed query no longer answers with recents"
echo "ok   static: LauncherSearch.qml is $lines lines, wired to the command tree in two calls, still answers an empty query with recents"

for f in "$TREE" "$ENTRIES" "$CONDITIONS" "$RESULT" "$ITEM" "$WIDGET" "$KEYS"; do
    lines="$(wc -l < "$f")"
    (( lines <= 400 )) || fail "$(basename -- "$f") is $lines lines, cap is 400"
done
echo "ok   static: every new or touched QML file outside the allow-list is under 400 lines"

# No timer and no per-keystroke process: conditions read what a service already keeps.
grep -q 'Timer' "$ENTRIES" && fail "Entries.qml introduces a Timer"
grep -q 'Timer' "$CONDITIONS" && fail "Conditions.qml introduces a Timer"
grep -q 'Timer' "$TREE" && fail "CommandTree.qml introduces a Timer"
grep -q 'Process' "$ENTRIES" && fail "Entries.qml spawns a process outside execute()"
(( $(grep -c 'Process {' "$CONDITIONS") == 1 )) || fail "Conditions.qml runs more than the one startup probe"
grep -q 'running: true' "$CONDITIONS" || fail "the fingerprint probe does not run once at load"
echo "ok   static: no timer anywhere, one one-shot probe, nothing spawned per keystroke"

# The row type is a LauncherSearchResult, so the panel treats a leaf like any
# other result and the keyboard handling is untouched.
grep -q '^LauncherSearchResult {' "$RESULT" || fail "CommandResult.qml is not a LauncherSearchResult"
for prop in group stateText; do
    grep -q "property string $prop" "$RESULT" || fail "CommandResult.qml has no $prop"
    grep -q "command?.$prop" "$ITEM" || fail "LaunchpadRow.qml does not read $prop"
done
# heading is on every row of the list, so any section draws it the same way
grep -q 'property string heading' "$BASE" || fail "LauncherSearchResult.qml has no heading"
grep -q 'property string heading' "$RESULT" && fail "CommandResult.qml redeclares heading"
grep -q 'entry?.heading' "$ITEM" || fail "LaunchpadRow.qml does not read heading"
grep -q 'Qt.Key_Return' "$KEYS" || fail "LaunchpadKeys.qml lost its Enter handling"
grep -q 'r.run(r.currentIndex)' "$KEYS" || fail "Enter in the list does not run the current row"
echo "ok   static: a leaf is a LauncherSearchResult with group and state, heading is on the base row; Enter is unchanged"

QMLLINT=/usr/lib/qt6/bin/qmllint
if [[ -x "$QMLLINT" ]]; then
    LINT="$(mktemp -d)"
    ln -s "$SHELL_ROOT" "$LINT/qs"
    for f in "$TREE" "$ENTRIES" "$CONDITIONS" "$RESULT" "$LAUNCHER" "$ITEM" "$WIDGET" "$KEYS"; do
        out="$("$QMLLINT" -I "$LINT" -I /usr/lib/qt6/qml "$f" 2>&1)" \
            || { echo "$out" | head -20 >&2; fail "qmllint rejects $(basename -- "$f")"; }
        grep -qE '^Error' <<< "$out" && { echo "$out" | grep -A3 '^Error' >&2; fail "qmllint error in $(basename -- "$f")"; }
    done
    rm -rf "$LINT"
    echo "ok   qmllint: the eight touched files parse without errors"
else
    echo "skip: no Qt 6 qmllint at $QMLLINT"
fi

if ! command -v qs > /dev/null 2>&1; then
    echo "skip: quickshell (qs) not installed, static checks only"
    exit 0
fi
for tool in kwin_wayland dbus-run-session; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/xdg/config" "$WORK/xdg/cache" \
         "$WORK/reader/koompi/crash" "$WORK/noreader/koompi" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
# One crash report on the "reader" run, none on the other.
printf '# crash\n' > "$WORK/reader/koompi/crash/20260101-000000-probe-1.md"
# Nothing in the probe may reach the machine.
for stub in checkupdates snapper koompi-theme koompi-launch koompi-snapshot koompi-setup-fingerprint koompi-reload; do
    printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/$stub"
done
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/command_tree_probe.qml" <<'QML'
import qs.services
import Qt.labs.folderlistmodel
import Quickshell
import QtQuick

ShellRoot {
    id: probe
    property int failures: 0
    // Whether koompi-hw-fingerprint on PATH exits 0 for this run.
    readonly property bool wantReader: Quickshell.env("PROBE_READER") === "1"

    function check(label, got, want) {
        const ok = JSON.stringify(got) === JSON.stringify(want);
        console.log((ok ? "PASS " : "FAIL ") + label + "  got=" + JSON.stringify(got) + (ok ? "" : " want=" + JSON.stringify(want)));
        if (!ok) probe.failures++;
    }

    // What the panel would draw for one row.
    function render(row) {
        return [row.heading, row.name, row.stateText, row.group].join(" | ");
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        property int waited: 0
        onTriggered: {
            const conditions = CommandTree.conditions;
            const settled = !conditions.readerProbe.running && conditions.crashReports.status === FolderListModel.Ready;
            waited += interval;
            if (!settled && waited < 8000)
                return;
            running = false;
            if (!settled) {
                console.log("FAIL  conditions never settled");
                probe.failures++;
            }
            probe.run();
        }
    }

    function run() {
        const entries = CommandTree.entries.all;
        const groupIds = CommandTree.entries.groups.map(group => group.id);

        probe.check("entries: the set is 20 to 30 leaves", [entries.length >= 20, entries.length <= 30, entries.length], [true, true, 26]);
        probe.check("entries: every leaf has an id, a label, a group and something to run",
            entries.filter(e => !e.id || !e.label || !e.group || typeof e.execute !== "function").map(e => e.id ?? e.label), []);
        probe.check("entries: every group is one of the declared headings",
            entries.filter(e => !groupIds.includes(e.group)).map(e => e.id), []);
        probe.check("entries: no id collides", entries.length, new Set(entries.map(e => e.id)).size);
        probe.check("entries: every optional condition is a function",
            entries.filter(e => (e.when !== undefined && typeof e.when !== "function") || (e.state !== undefined && typeof e.state !== "function")).map(e => e.id), []);

        // `when` decides whether the row exists at all; nothing is greyed.
        const availableIds = CommandTree.available.map(e => e.id);
        probe.check("when: the fingerprint row follows the reader",
            availableIds.includes("system.fingerprint"), probe.wantReader);
        probe.check("when: the crash row follows a written report",
            availableIds.includes("system.crash-report"), probe.wantReader);
        probe.check("when: available is a subset of the entry set",
            availableIds.filter(id => !entries.some(e => e.id === id)), []);

        // Three letters, no prefix: the leaf is in the flat list with its group.
        const flat = CommandTree.results("nig");
        console.log("VIEW  flat 'nig':");
        flat.forEach(row => console.log("VIEW    " + probe.render(row)));
        probe.check("flat: 'nig' reaches night light first", flat.length > 0 ? flat[0].name : "", "Night light");
        probe.check("flat: the row carries its group as a trailing label", flat.length > 0 ? flat[0].group : "", "Toggles");
        probe.check("flat: a flat row has no heading", flat.length > 0 ? flat[0].heading : "!", "");
        probe.check("flat: the row shows the switch's state", ["on", "off"].includes(flat.length > 0 ? flat[0].stateText : ""), true);
        probe.check("flat: the leaves cannot crowd out the app list", flat.length <= CommandTree.flatLimit, true);
        probe.check("flat: an empty unprefixed query adds nothing, so recents stand", CommandTree.results(""), []);
        probe.check("flat: a query already inside another scope gets no leaves",
            [">nig", "#nig", "@nig", "~nig", ";nig", ":nig", "=nig", "$nig", "?nig"].map(q => CommandTree.results(q).length),
            [0, 0, 0, 0, 0, 0, 0, 0, 0]);

        // The action scope's empty state is the grouped view.
        const grouped = CommandTree.results("/");
        console.log("VIEW  action scope, empty:");
        grouped.forEach(row => console.log("VIEW    " + probe.render(row)));
        probe.check("grouped: every available leaf is listed", grouped.length, CommandTree.available.length);
        probe.check("grouped: the headings are the declared groups in order",
            grouped.filter(row => row.heading !== "").map(row => row.heading),
            CommandTree.entries.groups.filter(group => CommandTree.available.some(e => e.group === group.id)).map(group => group.label));
        probe.check("grouped: a heading opens its group and repeats nowhere",
            grouped.map(row => row.heading !== "").filter(Boolean).length,
            new Set(CommandTree.available.map(e => e.group)).size);
        probe.check("grouped: a headed row does not also carry the trailing label",
            grouped.filter(row => row.group !== "").length, 0);
        probe.check("grouped: the first heading is the first declared group", grouped.length > 0 ? grouped[0].heading : "", "Toggles");

        // Scoped and typed: the same flat match, uncapped, still with the label.
        const scoped = CommandTree.results("/nig");
        probe.check("scoped: '/nig' answers with the same leaf", scoped.length > 0 ? scoped[0].name : "", "Night light");
        probe.check("scoped: a typed scope row keeps its group label", scoped.length > 0 ? scoped[0].group : "", "Toggles");

        // A leaf is an ordinary Search row, so Enter runs it like any other.
        probe.check("row: a leaf is a LauncherSearchResult with a verb and an icon",
            flat.length > 0 ? [flat[0].verb, flat[0].iconName, typeof flat[0].execute] : [],
            ["Run", "bedtime", "function"]);

        console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
        Qt.quit();
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
cd "$WORK/shell" || exit 1
timeout 60 qs -p "$PROBE_QML" > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

nested_qs() {
    local probe=$1
    shift
    rm -f "$WORK/qs.log"
    env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
        HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" WORK="$WORK" PROBE_QML="$probe" PATH="$WORK/bin:$PATH" "$@" \
        timeout 120 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
            --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
    cat -- "$WORK/qs.log" 2> /dev/null
}

run_probe() { # $1: 1 when the shimmed reader is present, $2: the XDG_STATE_HOME to use
    printf '#!/usr/bin/env bash\nexit %s\n' "$(( $1 == 1 ? 0 : 1 ))" > "$WORK/bin/koompi-hw-fingerprint"
    chmod +x "$WORK/bin/koompi-hw-fingerprint"
    nested_qs command_tree_probe.qml PROBE_READER="$1" \
        XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$2" XDG_CACHE_HOME="$WORK/xdg/cache"
}

for run in 0 1; do
    if (( run == 1 )); then
        label="a reader and a crash report on the machine"; state="$WORK/reader"
    else
        label="neither a reader nor a crash report"; state="$WORK/noreader"
    fi
    out="$(run_probe "$run" "$state")"
    plain="${out//$'\e'\[*([0-9;])m/}"
    printf -- '--- %s ---\n' "$label"
    grep -E '^ DEBUG qml: (PASS|FAIL|VIEW|PROBE)' <<< "$plain" | sed 's/^ DEBUG qml: //' || true
    if ! grep -q "PROBE OK" <<< "$plain"; then
        echo "--- probe output ---" >&2
        grep -vE "qmlscanner|^\s*$" <<< "$plain" >&2
        echo "--- kwin ---" >&2
        tail -20 "$WORK/kwin.log" >&2
        fail "the CommandTree probe did not pass with $label"
    fi
done

# The empty query's recent apps: one heading above them, not a label on each.
RECENT="$WORK/recent"
mkdir -p "$RECENT/data/applications" "$RECENT/state/quickshell/user" "$RECENT/config" "$RECENT/cache"
for app in alpha bravo charlie delta; do
    printf '[Desktop Entry]\nType=Application\nName=%s\nExec=%s\n' "${app^}" "$app" > "$RECENT/data/applications/$app.desktop"
done
now_ms="$(( $(date +%s) * 1000 ))"
printf '{"counts":{"alpha":3,"bravo":2,"charlie":1},"lastUsed":{"alpha":%s,"bravo":%s,"charlie":%s}}\n' \
    "$now_ms" "$now_ms" "$now_ms" > "$RECENT/state/quickshell/user/launchpad-usage.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
chmod +x "$WORK/bin/koompi-shelld"

cat > "$WORK/shell/recent_probe.qml" <<'QML'
import qs.services
import qs.modules.common
import Quickshell
import QtQuick

ShellRoot {
    id: probe
    property int failures: 0

    function check(label, got, want) {
        const ok = JSON.stringify(got) === JSON.stringify(want);
        console.log((ok ? "PASS " : "FAIL ") + label + "  got=" + JSON.stringify(got) + (ok ? "" : " want=" + JSON.stringify(want)));
        if (!ok) probe.failures++;
    }

    Timer {
        interval: 100
        repeat: true
        running: true
        property int waited: 0
        onTriggered: {
            waited += interval;
            if (LauncherSearch.results.length < 3 && waited < 10000)
                return;
            running = false;
            probe.run();
        }
    }

    function run() {
        const rows = LauncherSearch.results;
        const recent = Translation.tr("Recent");
        console.log("VIEW  empty query:");
        rows.forEach(row => console.log("VIEW    " + [row.heading, row.name, row.type].join(" | ")));
        probe.check("recent: the three used apps, most used first, the unused one absent", rows.map(row => row.name), ["Alpha", "Bravo", "Charlie"]);
        probe.check("recent: one heading, on the first row", rows.map(row => row.heading), [recent, "", ""]);
        probe.check("recent: no row carries the Recent label itself", rows.filter(row => row.type === recent).length, 0);
        LauncherSearch.query = "alp";
        const typed = LauncherSearch.results;
        probe.check("typed: the app is found under its own App label, and the best match leads under Top Hit",
            [typed.some(row => row.name === "Alpha" && row.type === Translation.tr("App")), typed[0].name, typed[0].heading], [true, "Alpha", "Top Hit"]);
        console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
        Qt.quit();
    }
}
QML

out="$(nested_qs recent_probe.qml KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
    XDG_CONFIG_HOME="$RECENT/config" XDG_STATE_HOME="$RECENT/state" XDG_CACHE_HOME="$RECENT/cache" \
    XDG_DATA_HOME="$RECENT/data" XDG_DATA_DIRS="$RECENT/data")"
plain="${out//$'\e'\[*([0-9;])m/}"
printf -- '--- recent apps ---\n'
grep -E '^ DEBUG qml: (PASS|FAIL|VIEW|PROBE)' <<< "$plain" | sed 's/^ DEBUG qml: //' || true
if ! grep -q "PROBE OK" <<< "$plain"; then
    echo "--- probe output ---" >&2
    grep -vE "qmlscanner|^\s*$" <<< "$plain" >&2
    echo "--- kwin ---" >&2
    tail -20 "$WORK/kwin.log" >&2
    fail "the recent apps probe did not pass"
fi

echo "ok   command tree: 26 leaves load with a group and a label, no id collides, a false when removes the row, 'nig' reaches night light flat and scoped, and the action scope's empty query groups them under their headings; the empty query lists recent apps under one Recent heading, not a label per row"
