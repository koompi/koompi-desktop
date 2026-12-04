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

// CMonitor::getDefaultScale, which "auto" uses: 2 above 200 ppi, 1.5 above 140, else 1; a display that reports no size gets none
function recommended(info) {
    const millimetres = Math.hypot(info.physicalWidth ?? 0, info.physicalHeight ?? 0);
    if (!(millimetres > 0))
        return 0;
    const ppi = Math.hypot(info.width, info.height) / (millimetres / 25.4);
    const scale = ppi > 200 ? 2 : ppi > 140 ? 1.5 : 1;
    return snap(info, n120(scale)) || n120(Math.round(scale));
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
