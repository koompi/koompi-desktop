#!/usr/bin/env bash
# Whether a notice peeks (services/notice-rules.js), run as shipped. Over a fullscreen window on the focused screen and
# under Do Not Disturb a notice waits in the list, an app's critical one too; the desktop's own alarm, sent critical by
# the shell (-a Shell, the battery) or a System sender (KOOMPI, the kernel's memory notices), peeks through both. One on
# screen when either comes on leaves for the list. The timer's end is a peek of the shell's own, not a notice, and
# nothing holds it.
#
# notice-rules.js and notification-system.js are loaded under bun with their `.pragma library` lines dropped, and fed
# as the Notif in Notifications.qml feeds them, with the default notifications.systemApps read out of Config.qml; the
# wiring that makes that true is pinned first. No compositor, no shell.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
SERVICES="$SHELL_ROOT/services"
RULES="$SERVICES/notice-rules.js"
SYSTEM="$SERVICES/notification-system.js"
NOTIFS="$SERVICES/Notifications.qml"
CONFIG="$SHELL_ROOT/modules/common/Config.qml"
ISLAND="$SHELL_ROOT/modules/koompi/island"

for f in "$RULES" "$SYSTEM" "$NOTIFS" "$CONFIG" "$ISLAND/Island.qml" "$ISLAND/peek/PeekHost.qml"; do
    [[ -f $f ]] || { echo "missing $f" >&2; exit 1; }
done

fail=0
wire() { grep -qF -- "$1" "$2" || { echo "FAIL  $3" >&2; fail=1; }; }
wire 'Rules.peeks(newNotifObject.level, newNotifObject.urgent, root.silent, panelOpen, root.fullscreen)' "$NOTIFS" \
    "an arrival no longer asks the rule with Do Not Disturb, the panel and the fullscreen check"
wire 'readonly property bool urgent: Rules.urgent(appName, isSystem, notification?.urgency.toString() ?? "", NotificationUrgency.Critical.toString())' "$NOTIFS" \
    "a notice's urgent is no longer the rule's, from the urgency its sender sent"
wire 'readonly property bool fullscreen: FullscreenCover.covers(Quickshell.screens.find((s) => s.name === Hyprland.focusedMonitor?.name) ?? null)' "$NOTIFS" \
    "Notifications no longer asks the one fullscreen check for the focused screen"
wire 'Rules.held(notif.urgent, root.silent, root.fullscreen)' "$NOTIFS" "what is on screen is no longer held by the same rule"
wire 'onSilentChanged: root.holdBack()' "$NOTIFS" "Do Not Disturb coming on no longer takes down what it holds"
wire 'onFullscreenChanged: root.holdBack()' "$NOTIFS" "the screen going fullscreen no longer takes down what it holds"
wire 'GlobalStates.islandPeekRequested(PomodoroLog.peekSpec())' "$ISLAND/peek/PeekHost.qml" "the timer's end is no longer the shell's own peek"
# the timer's end goes through the island's peek and the pomodoro's hook, and neither asks Do Not Disturb or the screen
python3 -I - "$ISLAND/Island.qml" "$ISLAND/peek/PeekHost.qml" << 'PY' || fail=1
import sys
for path, head, end in ((sys.argv[1], "function peek(spec: var): void {", "\n    }"),
                        (sys.argv[2], "function onPomodoroBreakChanged() {", "\n        }")):
    src = open(path).read()
    at = src.find(head)
    if at < 0:
        sys.exit(f"FAIL  {path} has no {head}")
    body = src[at:src.find(end, at)]
    held = [w for w in ("silent", "fullscreen", "FullscreenCover", "Rules.") if w in body]
    if held:
        sys.exit(f"FAIL  the timer's end is held: {head} reads {', '.join(held)}")
PY
(( fail )) || echo "PASS  wiring: Notifications feeds the rule its urgent, Do Not Disturb, the panel and the one fullscreen check; the timer's end asks neither"

command -v bun > /dev/null || { echo "skip: bun not installed"; exit "$fail"; }
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
cd "$tmp" || exit 1

python3 -I - "$CONFIG" > "$tmp/apps.json" << 'PY' || exit 1
import json, re, sys
m = re.search(r"property list<string> systemApps: (\[.*?\])", open(sys.argv[1]).read())
if not m:
    sys.exit("Config.qml no longer declares notifications.systemApps")
print(json.dumps(json.loads(m.group(1))))
PY

cat > "$tmp/run.mjs" << 'EOF'
import { readFileSync, writeFileSync } from "node:fs";

const [rulesPath, systemPath, appsPath] = process.argv.slice(2);
const lib = (path, names) => {
    const source = readFileSync(path, "utf8");
    if (!/^\.pragma library$/m.test(source)) throw new Error(`${path} is not a .pragma library file`);
    const list = names.map((n) => `${n}: typeof ${n} === "function" ? ${n} : null`).join(", ");
    return `${source.replace(/^\.pragma library$/m, "")}\nexport const api = { ${list} };\n`;
};
writeFileSync("./rules.mjs", lib(rulesPath, ["level", "urgent", "held", "peeks", "timeout"]));
writeFileSync("./system.mjs", lib(systemPath, ["isSender", "heldUrgency"]));
const R = (await import("./rules.mjs")).api;
const S = (await import("./system.mjs")).api;
const systemApps = JSON.parse(readFileSync(appsPath, "utf8"));

let failed = 0;
const check = (name, cond, extra = "") => {
    console.log(`${cond ? "PASS" : "FAIL"}  ${name}${cond ? "" : " " + extra}`);
    if (!cond) failed++;
};
for (const name of ["level", "urgent", "held", "peeks", "timeout"])
    check(`notice-rules.js has ${name}()`, R[name] !== null);
if (failed) process.exit(1);

// NotificationUrgency's values, as Notifications.qml passes them on
const LOW = "0", NORMAL = "1", CRITICAL = "2";
// a Notif's level and urgent, bound as Notifications.qml binds them
const notice = (appName, sent, hint = "") => {
    const isSystem = S.isSender(systemApps, appName, hint);
    const urgency = S.heldUrgency(isSystem, sent, CRITICAL, NORMAL);
    return { appName, level: R.level(urgency, LOW, CRITICAL), urgent: R.urgent(appName, isSystem, sent, CRITICAL) };
};
const desk = { plain: {}, fullscreen: { fullscreen: true }, dnd: { silent: true }, both: { silent: true, fullscreen: true },
               panel: { panelOpen: true } };
const peeks = (n, d) => R.peeks(n.level, n.urgent, !!d.silent, !!d.panelOpen, !!d.fullscreen);

const app = notice("Mail", NORMAL), appCritical = notice("Mail", CRITICAL), appLow = notice("Mail", LOW);
const keybind = notice("Hyprland keybind", CRITICAL);
const battery = notice("Shell", CRITICAL), shellNote = notice("Shell", NORMAL);
const update = notice("KOOMPI", CRITICAL), stacking = notice("KOOMPI", NORMAL);
const kernel = notice("Linux Kernel", CRITICAL, "oom_notifier");

check("the desktop's own: the shell's critical (battery), KOOMPI's and the kernel's are urgent",
      battery.urgent && update.urgent && kernel.urgent);
check("  an app's critical is not, nor the desktop's own normal ones",
      !appCritical.urgent && !keybind.urgent && !shellNote.urgent && !stacking.urgent && !app.urgent);

const table = [
    // [notice, desk, peeks?, why]
    [app, "plain", true, "nothing on: an app's notice peeks"],
    [appCritical, "plain", true, "  an app's critical one too"],
    [appLow, "plain", false, "  a low one never"],
    [battery, "plain", true, "  the battery running out"],
    [app, "fullscreen", false, "a fullscreen screen holds an app's notice"],
    [appCritical, "fullscreen", false, "  and an app's critical one"],
    [keybind, "fullscreen", false, "  and any sender that calls itself critical"],
    [shellNote, "fullscreen", false, "  and the shell's own normal one"],
    [stacking, "fullscreen", false, "  and a System sender's normal one"],
    [battery, "fullscreen", true, "  it lets the desktop's own critical through: the battery"],
    [update, "fullscreen", true, "  a pending update (KOOMPI, held to normal on screen)"],
    [kernel, "fullscreen", true, "  the kernel's memory notice, named by its hint"],
    [app, "dnd", false, "Do Not Disturb holds an app's notice"],
    [appCritical, "dnd", false, "  and an app's critical one"],
    [stacking, "dnd", false, "  and the desktop's own normal one"],
    [battery, "dnd", true, "  it lets the battery running out through"],
    [update, "dnd", true, "  and a pending update"],
    [appCritical, "both", false, "both on: an app's critical one waits"],
    [battery, "both", true, "  the battery peeks"],
    [battery, "panel", false, "the right panel open: nothing peeks, the list is on screen"],
    [appCritical, "panel", false, "  an app's critical one neither"],
    [appLow, "dnd", false, "a low one under Do Not Disturb stays in the list"],
];
for (const [n, d, want, why] of table)
    check(why, peeks(n, desk[d]) === want, `(${n.appName}, ${d}: got ${!want})`);

// on screen already when Do Not Disturb comes on or the screen goes fullscreen
check("held once on: an app's critical one on screen leaves", R.held(appCritical.urgent, true, false) && R.held(appCritical.urgent, false, true));
check("  the battery stays", !R.held(battery.urgent, true, false) && !R.held(battery.urgent, false, true));
check("  nothing is held with both off", !R.held(app.urgent, false, false) && !R.held(appCritical.urgent, false, false));

// how long the desktop's own alarm stays: the System group holds KOOMPI's to normal, the shell's stays
check("a pending update peeks for the setting's time", R.timeout(update.level, -1, 7000) === 7000);
check("  the battery stays until dismissed", R.timeout(battery.level, -1, 7000) === 0);

console.log(failed ? `${failed} failed` : "all passed");
process.exit(failed ? 1 : 0);
EOF

bun run "$tmp/run.mjs" "$RULES" "$SYSTEM" "$tmp/apps.json" || fail=1
(( fail )) || echo "ok   notice rules: a fullscreen screen and Do Not Disturb hold every app's notice, critical too; the desktop's own alarm and the timer's end come through"
exit "$fail"
