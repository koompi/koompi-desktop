#!/usr/bin/env bash
# The dock's rules (modules/koompi/dock/dock-apps.js), run as shipped under bun: the first fill is the ranking's top 8
# that are installed, else the defaults; after it nothing moves by itself, a newly heavy app joins at the end while
# fewer than 10 are kept, one the user took out never comes back by itself; the row is the kept apps, then the running
# ones that are not kept; a click goes to the most recent window, or on to the next while the app has the focus; the
# icons grow most under the pointer, half beside it, nothing two away. No compositor, no shell.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
DOCK="$REPO_ROOT/dots/.config/quickshell/koompi/modules/koompi/dock"
RULES="$DOCK/dock-apps.js"

[[ -f $RULES ]] || { echo "FAIL  missing $RULES" >&2; exit 1; }
command -v bun > /dev/null 2>&1 || { echo "skip: bun not installed, dock-apps.js not run"; exit 0; }

fail=0
wire() { grep -qF -- "$1" "$2" || { echo "FAIL  $3" >&2; fail=1; }; }
wire 'root.options.kept = Rules.seed(ranked, id => root.installed(id), root.defaults());' "$DOCK/DockApps.qml" \
    "the seed no longer writes the rule's fill to dock.kept"
wire 'Rules.grow(kept, Array.from(root.options.removed), root.rankedIds(), id => root.installed(id))' "$DOCK/DockApps.qml" \
    "opening the dock no longer grows the kept list by the rule"
wire 'const win = Rules.target(row.windows, root.focusedAddress);' "$DOCK/DockApps.qml" "a click no longer goes where the rule says"
if grep -nE '\.(flatMap|flat|at|replaceAll|findLast|toSorted|toReversed)\(|Object\.(hasOwn|fromEntries)' "$RULES"; then
    echo "FAIL  dock-apps.js uses a method the Quickshell JS engine lacks" >&2
    fail=1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
sed '/^\.pragma /d' "$RULES" > "$WORK/rules.mjs"
printf '\nexport { key, seed, grow, keep, remove, move, rows, target, swell, SEED, CAP };\n' >> "$WORK/rules.mjs"
cat > "$WORK/run.mjs" << 'EOF'
import * as R from "./rules.mjs";

let failed = 0;
const same = (got, want, what) => {
    const g = JSON.stringify(got), w = JSON.stringify(want);
    if (g === w) console.log(`ok   ${what}`);
    else { console.log(`FAIL ${what}: got ${g}, wanted ${w}`); failed++; }
};
const installed = list => id => list.includes(id);
const all = installed(["a", "b", "c", "d", "e", "f", "g", "h", "i", "j", "k", "l", "org.kde.dolphin", "kitty", "google-chrome"]);

same(R.seed(["c", "a", "x", "b"], all, ["kitty"]), ["c", "a", "b"], "the seed is the ranking, most used first, without what is not installed");
same(R.seed(["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"], all, []), ["a", "b", "c", "d", "e", "f", "g", "h"], "the seed takes the top 8");
same(R.seed([], all, ["org.kde.dolphin", "firefox", "kitty"]), ["org.kde.dolphin", "kitty"], "nothing ranked: the defaults that are installed");
same(R.seed(["Kitty", "kitty", "a"], installed(["Kitty", "kitty", "a"]), []), ["Kitty", "a"], "one app once, whatever its case");

same(R.grow(["c", "a"], [], ["c", "a"], all), ["c", "a"], "nothing new in the ranking: the order never changes by itself");
same(R.grow(["c", "a"], [], ["d", "c", "a"], all), ["c", "a", "d"], "a newly heavy app joins at the end, the rest stay where they are");
same(R.grow(["c", "a"], ["d"], ["d", "c", "a"], all), ["c", "a"], "one the user took out never comes back by itself");
same(R.grow(["a", "b", "c", "d", "e", "f", "g", "h", "i"], [], ["j", "k"], all), ["a", "b", "c", "d", "e", "f", "g", "h", "i", "j"], "it grows only while fewer than 10 are kept");
same(R.grow(["a"], [], ["b", "c", "d", "e", "f", "g", "h", "i", "j"], all), ["a", "b", "c", "d", "e", "f", "g", "h", "i"], "only the ranking's top 8 join: the ninth, j, does not");
same(R.grow(["a"], [], ["x"], all), ["a"], "an app not installed never joins");

same(R.remove(["c", "a", "d"], [], "a"), { kept: ["c", "d"], removed: ["a"] }, "Remove from Dock takes it out and remembers it");
same(R.keep(["c", "d"], ["a"], "a"), { kept: ["c", "d", "a"], removed: [] }, "Keep in Dock puts it at the end and forgets the removal");
same(R.keep(["c", "a"], [], "a"), { kept: ["c", "a"], removed: [] }, "keeping a kept app changes nothing");
same(R.move(["a", "b", "c", "d"], 0, 2), ["b", "c", "a", "d"], "a kept app dragged right takes its new place");
same(R.move(["a", "b", "c", "d"], 3, 0), ["d", "a", "b", "c"], "and dragged left");

const w = (address, cls, focus) => ({ address, class: cls, focusHistoryID: focus });
const wins = [w("0x1", "kitty", 2), w("0x2", "org.kde.dolphin", 0), w("0x3", "kitty", 1), w("0x4", "telegram", 3)];
const rows = R.rows(["org.kde.dolphin", "google-chrome", "gone"], installed(["org.kde.dolphin", "google-chrome"]), wins, win => R.key(win.class));
same(rows.map(r => [r.id, r.kept, r.windows.map(x => x.address)]),
    [["org.kde.dolphin", true, ["0x2"]], ["google-chrome", true, []], ["kitty", false, ["0x3", "0x1"]], ["telegram", false, ["0x4"]]],
    "the row: kept apps in order, an uninstalled one dropped, then the running ones, each with its most recent window first");

same(R.target([w("0x3", "kitty", 1), w("0x1", "kitty", 2)], "0x9")?.address, "0x3", "a running app not focused: its most recent window");
same(R.target([w("0x3", "kitty", 0), w("0x1", "kitty", 2), w("0x5", "kitty", 4)], "0x3")?.address, "0x5", "focused already: the window it used longest ago, so clicks walk them all");
same(R.target([w("0x3", "kitty", 0)], "0x3"), null, "focused with one window: nothing to go to");

same([0, 0.5, 1, 1.5, 2, 3].map(d => Math.round(R.swell(d) * 1000) / 1000), [1, 0.854, 0.5, 0.146, 0, 0], "the swell: whole under the pointer, half beside it, none two away");
same(R.swell(-1), R.swell(1), "the swell is the same either side");

process.exit(failed ? 1 : 0);
EOF
(cd "$WORK" && bun run.mjs) || fail=1
(( fail )) && exit 1
echo "ok   the dock keeps the user's apps in the user's order, grows only at the end, and goes to the right window"
