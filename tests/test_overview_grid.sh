#!/usr/bin/env bash
# The overview draws one cell per desk, as large as the area allows. OverviewGrid.js
# lays the cells out; run under bun, no shell needed.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
JS="$REPO_ROOT/dots/.config/quickshell/koompi/modules/koompi/overview/OverviewGrid.js"

[[ -f "$JS" ]] || { echo "FAIL: missing $JS" >&2; exit 1; }
command -v bun > /dev/null || { echo "bun not installed; skipping" >&2; exit 0; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
sed '/^\.pragma /d' "$JS" > "$tmp/grid.js"
printf '\nexport { grid, cell, step, isLive, targets, nearest };\n' >> "$tmp/grid.js"

cat > "$tmp/check.js" <<'JS'
import { grid, cell, step, isLive, targets, nearest } from "./grid.js";
let bad = 0;
const fail = msg => { console.error(`FAIL: ${msg}`); bad = 1; };
const areas = [[1800, 1000, 1.6], [1300, 640, 16 / 9], [900, 1400, 1.25], [1200, 1200, 2]];
const gap = 16;
for (const [w, h, aspect] of areas) {
    for (let n = 1; n <= 12; n++) {
        const g = grid(n, w, h, aspect, gap);
        const rects = Array.from({ length: n }, (_, i) => cell(g, i));
        const tag = `n=${n} ${w}x${h}`;
        rects.forEach((r, i) => {
            if (r.x < -0.01 || r.y < -0.01 || r.x + r.w > w + 0.01 || r.y + r.h > h + 0.01) fail(`${tag}: cell ${i} leaves the area`);
            if (Math.abs(r.w / r.h - aspect) / aspect > 0.01) fail(`${tag}: cell ${i} lost its aspect`);
            for (let j = 0; j < i; j++) {
                const o = rects[j];
                if (r.x < o.x + o.w - 0.01 && o.x < r.x + r.w - 0.01 && r.y < o.y + o.h - 0.01 && o.y < r.y + r.h - 0.01) fail(`${tag}: cells ${i} and ${j} overlap`);
            }
        });
        for (let cols = 1; cols <= n; cols++) {
            const rows = Math.ceil(n / cols);
            const alt = Math.min((w - gap * (cols - 1)) / cols, (h - gap * (rows - 1)) / rows * aspect);
            if (alt > g.cellW + 0.01) fail(`${tag}: ${cols} columns would draw larger cells`);
        }
        if (n === 1 && g.cellW < 0.6 * w && g.cellH < 0.6 * h) fail(`${tag}: one desk should fill most of the area`);
    }
}
const g5 = grid(5, 1800, 1000, 1.6, gap);
if (g5.cols === 3 && !(cell(g5, 4).x > cell(g5, 0).x)) fail("the short last row is not centred");

const eq = (name, got, want) => { if (got !== want) fail(`${name}: got ${got}, want ${want}`); };
eq("right", step(0, "right", 3, 5), 1);
eq("right walks on to the next row", step(2, "right", 3, 5), 3);
eq("right stops at the last desk", step(4, "right", 3, 5), 4);
eq("left walks back to the row above", step(3, "left", 3, 5), 2);
eq("left stops at the first desk", step(0, "left", 3, 5), 0);
eq("down", step(1, "down", 3, 5), 4);
eq("down onto a short last row lands on its last desk", step(2, "down", 3, 5), 4);
eq("down from the last row stays", step(4, "down", 3, 5), 4);
eq("up from the first row stays", step(1, "up", 3, 5), 1);
eq("up", step(4, "up", 3, 5), 1);
eq("unknown key stays", step(1, "home", 3, 5), 1);
eq("a big tile is live", isLive(320, 320), true);
eq("a small tile is not", isLive(319.9, 320), false);

// the keys' targets: desk 1 with a tile on the left half and two stacked on the right, desk 2 empty, desk 3 with one
const desks = [{ id: 1, x: 0, y: 0, w: 400, h: 250 }, { id: 2, x: 420, y: 0, w: 400, h: 250 }, { id: 3, x: 840, y: 0, w: 400, h: 250 }];
const tiles = [
    { address: "c", desk: 1, x: 200, y: 125, w: 200, h: 125 },
    { address: "a", desk: 1, x: 0, y: 0, w: 200, h: 250 },
    { address: "b", desk: 1, x: 200, y: 0, w: 200, h: 125 },
    { address: "d", desk: 3, x: 840, y: 0, w: 400, h: 250 }
];
const all = targets(desks, tiles);
eq("reading order: desk by desk, a desk's tiles top to bottom then left to right, an empty desk itself",
    all.map(t => t.key).join(" "), "w:a w:b w:c d:2 w:d");
eq("a tile's target carries its desk", all[4].desk, 3);
const at = key => all.findIndex(t => t.key === key);
const go = (from, key) => all[nearest(all, at(from), key)].key;
eq("right from the tall left tile: the first of the two beside it, in reading order", go("w:a", "right"), "w:b");
eq("down from the top right tile goes under it, not to the taller one beside it", go("w:b", "down"), "w:c");
eq("left from the lower right tile", go("w:c", "left"), "w:a");
eq("right from a desk's right edge reaches the empty desk", go("w:c", "right"), "d:2");
eq("right again reaches the next desk's window", go("d:2", "right"), "w:d");
eq("left from it comes back", go("w:d", "left"), "d:2");
eq("up from the top row stays put", go("w:b", "up"), "w:b");
eq("right from the last desk stays put", go("w:d", "right"), "w:d");
eq("a second row is below the first", (() => {
    const two = targets([{ id: 1, x: 0, y: 0, w: 100, h: 60 }, { id: 2, x: 120, y: 0, w: 100, h: 60 }, { id: 3, x: 60, y: 80, w: 100, h: 60 }], []);
    return two[nearest(two, 0, "down")].key;
})(), "d:3");
eq("down from an empty desk goes to the desk under it, not to a window beside it on its row", (() => {
    const rows = targets([{ id: 1, x: 0, y: 0, w: 100, h: 60 }, { id: 2, x: 120, y: 0, w: 100, h: 60 }, { id: 3, x: 60, y: 80, w: 100, h: 60 }],
        [{ address: "a", desk: 1, x: 0, y: 0, w: 50, h: 60 }, { address: "b", desk: 1, x: 50, y: 0, w: 50, h: 30 },
            { address: "c", desk: 1, x: 50, y: 30, w: 50, h: 30 }, { address: "d", desk: 3, x: 60, y: 80, w: 100, h: 60 }]);
    return rows[nearest(rows, rows.findIndex(t => t.key === "d:2"), "down")].key;
})(), "w:d");
if (!bad) console.log("ok   overview grid: 1 to 12 desks fit, keep aspect, never overlap; arrows, the keys' targets in reading order and by direction, and the live rule");
process.exit(bad);
JS
cd "$tmp" && bun check.js
