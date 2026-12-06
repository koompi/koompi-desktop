.pragma library

// The desk grid: n equal cells of one aspect ratio inside w x h, as large as
// they go. The last row is centred. Pure, so bun can test it.

function grid(n, w, h, aspect, gap) {
    let best = null;
    for (let cols = 1; cols <= Math.max(1, n); cols++) {
        const rows = Math.ceil(n / cols);
        const cellW = Math.min((w - gap * (cols - 1)) / cols, (h - gap * (rows - 1)) / rows * aspect);
        if (cellW <= 0)
            continue;
        if (!best || cellW > best.cellW + 1e-6)
            best = { cols: cols, rows: rows, cellW: cellW };
    }
    if (!best)
        return { cols: 1, rows: 1, cellW: 0, cellH: 0, n: n, gap: gap };
    best.cellH = best.cellW / aspect;
    best.n = n;
    best.gap = gap;
    best.x0 = (w - (best.cols * best.cellW + gap * (best.cols - 1))) / 2;
    best.y0 = (h - (best.rows * best.cellH + gap * (best.rows - 1))) / 2;
    return best;
}

function cell(g, i) {
    const row = Math.floor(i / g.cols);
    const col = i % g.cols;
    const inRow = row === g.rows - 1 ? g.n - row * g.cols : g.cols;
    const shift = (g.cols - inRow) * (g.cellW + g.gap) / 2;
    return {
        x: g.x0 + shift + col * (g.cellW + g.gap),
        y: g.y0 + row * (g.cellH + g.gap),
        w: g.cellW,
        h: g.cellH
    };
}

// arrow keys over the desks: left and right walk the reading order, up and down
// a row; down onto a short last row lands on its last desk. A move off the grid stays put.
function step(index, key, cols, n) {
    const last = Math.floor((n - 1) / cols);
    const row = Math.floor(index / cols);
    let next = index;
    if (key === "left")
        next = index - 1;
    else if (key === "right")
        next = index + 1;
    else if (key === "up")
        next = index - cols;
    else if (key === "down")
        next = row < last ? Math.min(index + cols, n - 1) : index;
    return next < 0 || next >= n ? index : next;
}

// What the keys walk when the overview is open: every window's tile, and every desk with no tile on it, in reading
// order: desk by desk, and on a desk top to bottom, then left to right. desks: [{ id, x, y, w, h }] in the strip's
// order; tiles: [{ address, desk, x, y, w, h }]. Each target is { key, desk, frame, x, y, w, h }, its key
// "w:<address>" or "d:<desk id>", its frame the desk it is on.
function targets(desks, tiles) {
    const out = [];
    for (const d of desks) {
        const mine = tiles.filter(t => t.desk === d.id).sort((a, b) => a.y - b.y || a.x - b.x);
        if (mine.length === 0)
            out.push({ key: "d:" + d.id, desk: d.id, frame: d, x: d.x, y: d.y, w: d.w, h: d.h });
        for (const t of mine)
            out.push({ key: "w:" + t.address, desk: d.id, frame: d, x: t.x, y: t.y, w: t.w, h: t.h });
    }
    return out;
}

// An arrow from target `from`: the nearest target that starts past this one's middle that way. Distance across the
// arrow counts double, and none at all while the two overlap across it, so Down from a tile goes to the one under it,
// not to a taller one beside it; a tie goes to the first in reading order. With nothing that way it stays put.
// Another desk's target counts only when that desk starts past the middle of this one's, so Down from a desk goes
// to the row of desks under it, never to a window beside it on its own row.
function nearest(rects, from, key) {
    const a = rects[from];
    if (!a)
        return from;
    const horizontal = key === "left" || key === "right";
    const sign = key === "left" || key === "up" ? -1 : 1;
    const centre = r => horizontal ? r.x + r.w / 2 : r.y + r.h / 2;
    // the edge that faces the way back: a target's near edge
    const near = r => horizontal ? (sign > 0 ? r.x : r.x + r.w) : (sign > 0 ? r.y : r.y + r.h);
    const span = r => horizontal ? [r.y, r.y + r.h] : [r.x, r.x + r.w];
    const [a0, a1] = span(a);
    let best = from, bestScore = Infinity;
    for (let i = 0; i < rects.length; i++) {
        if (i === from || (near(rects[i]) - centre(a)) * sign < 0)
            continue;
        if (rects[i].desk !== a.desk && a.frame && rects[i].frame && (near(rects[i].frame) - centre(a.frame)) * sign < 0)
            continue;
        const along = (centre(rects[i]) - centre(a)) * sign;
        if (along <= 0.5)
            continue;
        const [b0, b1] = span(rects[i]);
        const across = Math.max(0, Math.max(a0, b0) - Math.min(a1, b1));
        const drift = Math.abs((b0 + b1) / 2 - (a0 + a1) / 2);
        const score = along + 2 * across + drift / 100;
        if (score < bestScore) {
            bestScore = score;
            best = i;
        }
    }
    return best;
}

// a tile captures live frames only when it is big enough to read
function isLive(drawnWidth, threshold) {
    return drawnWidth >= threshold;
}
