.pragma library

// The dock's rules, kept apart from QML so tests/test_dock_apps.sh runs them under bun as shipped.

// the most kept apps the dock fills itself with, and the most it grows to on its own
var SEED = 8;
var CAP = 10;

// one app across the names it goes by: a desktop id, a window class (dolphin, org.kde.dolphin, Kitty)
function key(name) {
    return String(name ?? "").toLowerCase().replace(/\.desktop$/, "").replace(/^org\.kde\./, "");
}

function unique(ids) {
    const seen = {};
    return ids.filter(id => {
        const k = key(id);
        if (!k || seen[k])
            return false;
        seen[k] = true;
        return true;
    });
}

// the first fill: the ranking's top apps that are installed, most used first; with no ranking yet, the defaults
function seed(ranked, installed, defaults) {
    const top = unique(ranked.filter(id => installed(id))).slice(0, SEED);
    return top.length > 0 ? top : unique(defaults.filter(id => installed(id))).slice(0, SEED);
}

// after the seed nothing moves by itself: an app newly in the ranking's top, never taken out by the user, joins at the
// end while fewer than CAP are kept
function grow(kept, removed, ranked, installed) {
    const out = kept.slice();
    const has = id => out.some(k => key(k) === key(id));
    const gone = id => removed.some(r => key(r) === key(id));
    for (const id of unique(ranked).slice(0, SEED)) {
        if (out.length >= CAP)
            break;
        if (installed(id) && !has(id) && !gone(id))
            out.push(id);
    }
    return out;
}

function keep(kept, removed, id) {
    return {
        "kept": kept.some(k => key(k) === key(id)) ? kept.slice() : kept.concat([id]),
        "removed": removed.filter(r => key(r) !== key(id))
    };
}

function remove(kept, removed, id) {
    return {
        "kept": kept.filter(k => key(k) !== key(id)),
        "removed": removed.some(r => key(r) === key(id)) ? removed.slice() : removed.concat([id])
    };
}

function move(list, from, to) {
    const out = list.slice();
    if (from < 0 || from >= out.length)
        return out;
    const item = out.splice(from, 1)[0];
    out.splice(Math.max(0, Math.min(to, out.length)), 0, item);
    return out;
}

// the row: the kept apps that are installed, in their order, then the running apps that are not kept, in the order
// their first window came, by their key. Each carries its windows, the most recently focused first. `keyOf` names a
// window's app as key() does, "" for none.
function rows(kept, installed, windows, keyOf) {
    const byKey = {};
    const order = [];
    for (const win of windows) {
        const k = keyOf(win);
        if (!k)
            continue;
        if (!byKey[k]) {
            byKey[k] = [];
            order.push(k);
        }
        byKey[k].push(win);
    }
    const recent = list => (list ?? []).slice().sort((a, b) => (a.focusHistoryID ?? 1e9) - (b.focusHistoryID ?? 1e9));
    const out = [];
    const taken = {};
    for (const id of unique(kept)) {
        if (!installed(id))
            continue;
        taken[key(id)] = true;
        out.push({ "id": id, "kept": true, "windows": recent(byKey[key(id)]) });
    }
    for (const k of order) {
        if (taken[k])
            continue;
        const wins = recent(byKey[k]);
        out.push({ "id": k, "kept": false, "windows": wins });
    }
    return out;
}

// the window a click goes to: the app's most recent one, or, while the app has the focus, the one it used longest ago,
// so clicking again walks all of them; null to stay
function target(windows, focusedAddress) {
    if (windows.length === 0)
        return null;
    if (windows[0].address !== focusedAddress)
        return windows[0];
    return windows.length > 1 ? windows[windows.length - 1] : null;
}

// how much an icon grows, by its distance from the pointer in slots: 1 under it, half beside it, nothing two away
function swell(distance) {
    const d = Math.abs(distance);
    return d >= 2 ? 0 : (1 + Math.cos(Math.PI * d / 2)) / 2;
}
