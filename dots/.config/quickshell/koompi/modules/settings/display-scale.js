.pragma library

// Hyprland 0.57 (CMonitor::applyMonitorRule) keeps a scale whose 1/120 step divides the mode into whole pixels, in doubles
// as here, and moves any other to the nearest step that does; koompi-displays refuses by the same rule
const STEPS = [1, 1.25, 1.5, 1.75, 2, 2.5, 3];
const LONG_SIDE = 1024;
const SHORT_SIDE = 640;

function n120(scale) {
    return Math.round(scale * 120);
}

function clean(info, n) {
    const scale = n / 120;
    return [info.width, info.height].every(px => px / scale === Math.round(px / scale));
}

// the compositor's search: up, then down, one step at a time, 89 each way
function snap(info, n) {
    if (clean(info, n))
        return n;
    for (let i = 1; i < 90; i++) {
        if (clean(info, n + i))
            return n + i;
        if (n - i > 0 && clean(info, n - i))
            return n - i;
    }
    return 0;
}

function logical(info, n) {
    const turned = (info.transform ?? 0) % 2 === 1;
    const width = turned ? info.height : info.width;
    const height = turned ? info.width : info.height;
    return { width: Math.round(width * 120 / n), height: Math.round(height * 120 / n) };
}

// how far a screen is usually seen from, in metres, by its height in mm: a 14-inch laptop, a 27-inch and a 32-inch monitor,
// a 40-inch, a 55-inch and a 75-inch TV; and pixels per inch times metres per unit of scale, a 27-inch 1440p monitor at 0.7 m
const DISTANCE = [[190, 0.5], [340, 0.7], [400, 0.8], [500, 1.1], [685, 1.9], [935, 2.6]];
const REFERENCE = 80;

function distance(heightMm) {
    if (heightMm <= DISTANCE[0][0])
        return DISTANCE[0][1];
    for (let i = 1; i < DISTANCE.length; i++) {
        const [lo, hi] = [DISTANCE[i - 1], DISTANCE[i]];
        if (heightMm <= hi[0])
            return lo[1] + (hi[1] - lo[1]) * (heightMm - lo[0]) / (hi[0] - lo[0]);
    }
    return DISTANCE[DISTANCE.length - 1][1];
}

// the scale a display gets when no rule names it (hypr/hyprland/display_scale.lua, `scale_n120`, the same numbers):
// text as big from where a screen that size is seen as on a 27-inch 1440p monitor, never less than CMonitor::getDefaultScale
// ("auto": 2 above 200 ppi, 1.5 above 140, else 1); a display that reports no believable size goes by its pixels alone,
// 1 or from 4K up 1.5, where "auto" divides by the size and gives 2
function recommended(info) {
    const [mmW, mmH] = [info.physicalWidth ?? 0, info.physicalHeight ?? 0];
    if (!(info.width > 0) || !(info.height > 0))
        return 0;
    const ppi = Math.min(mmW, mmH) >= 100 ? Math.hypot(info.width, info.height) / (Math.hypot(mmW, mmH) / 25.4) : 0;
    if (ppi < 20 || ppi > 600)
        return snap(info, Math.min(info.width, info.height) >= 2000 ? 180 : 120);
    const auto = ppi > 200 ? 2 : ppi > 140 ? 1.5 : 1;
    const ideal = ppi * distance(Math.min(mmW, mmH)) / REFERENCE;
    const step = STEPS.reduce((best, s) => Math.abs(s - ideal) < Math.abs(best - ideal) ? s : best, STEPS[0]);
    return snap(info, n120(Math.max(auto, step)));
}

function roomy(size) {
    return Math.max(size.width, size.height) >= LONG_SIDE && Math.min(size.width, size.height) >= SHORT_SIDE;
}

// the usual steps snapped to the mode, from 1 up to the last that leaves 1024x640; the running scale stays listed
function choices(info) {
    if (!(info?.width > 0) || !(info?.height > 0))
        return [];
    const best = recommended(info);
    const found = new Set();
    for (const step of STEPS) {
        const n = snap(info, n120(step));
        if (n > 0 && roomy(logical(info, n)))
            found.add(n);
    }
    const current = n120(info.scale ?? 0);
    if (current > 0)
        found.add(current);
    return [...found].sort((a, b) => a - b).map(n => Object.assign({ n: n, recommended: n === best }, logical(info, n)));
}

// four decimals reach the step: 1.6667 is 200/120 to the tool, as it is to Hyprland
function argument(n) {
    return String(Math.round(n / 120 * 10000) / 10000);
}

// the kernel lists a display's preferred mode first: its own size, marked best; then the other sizes of its shape, at least
// 1024 wide, largest first, five in all; the running size stays listed
function resolutions(info) {
    const sizes = [];
    for (const mode of info?.availableModes ?? []) {
        const match = /^(\d+)x(\d+)@/.exec(mode);
        const size = match ? `${match[1]}x${match[2]}` : "";
        if (size && !sizes.some(s => s.size === size))
            sizes.push({ size: size, width: Number(match[1]), height: Number(match[2]) });
    }
    if (sizes.length === 0)
        return [];
    const shape = sizes[0].width / sizes[0].height;
    const current = `${info.width}x${info.height}`;
    const kept = sizes.filter((s, i) => i === 0 || (Math.abs(s.width / s.height - shape) < 0.02 && s.width >= 1024))
        .sort((a, b) => b.width * b.height - a.width * a.height).slice(0, 5);
    const running = sizes.find(s => s.size === current);
    if (running && !kept.includes(running))
        kept.push(running);
    return kept.map(s => ({ size: s.size, best: s === sizes[0] }));
}
