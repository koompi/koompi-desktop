.pragma library

// The assistant window's Tab order (docs/navigation.md, "The assistant window"). Qt walks the item tree, which puts the
// rail first and the composer last, and every message's controls in a row; the window walks what you type first, then
// its buttons, the conversation (one stop: the current message, its controls after it), the rail, New chat and Close.
// IntelligenceContent.stepFocus builds the walk from groups with these helpers.

// a control Tab may stop on: shown, enabled, taking Tab focus, and no read-only text (an answer is read, not edited)
function isStop(item) {
    return !!item && item.visible && item.enabled && item.activeFocusOnTab === true && item.width > 0 && item.height > 0
        && item.readOnly !== true;
}

// every shown item under root, in the order Qt builds them, each marked when Tab may stop on it; a part that orders
// its own walk (the transcript) hands it over through tabChain(from)
function collect(root, chain, from) {
    if (!root || !root.visible)
        return chain;
    if (typeof root.tabChain === "function") {
        for (const entry of root.tabChain(from))
            chain.push(entry);
        return chain;
    }
    chain.push({ "item": root, "stop": isStop(root) });
    for (const child of root.children)
        collect(child, chain, from);
    return chain;
}

// where from sits in the walk: itself, or the nearest of its ancestors that is in it
function place(chain, from) {
    for (let item = from; item; item = item.parent) {
        const at = chain.findIndex(entry => entry.item === item);
        if (at >= 0)
            return at;
    }
    return -1;
}

// the stop after (or before) from, round the loop; with from outside the walk, the first (or the last) one
function next(chain, from, forward) {
    const stops = chain.filter(entry => entry.stop);
    if (stops.length === 0)
        return null;
    const at = place(chain, from);
    if (at < 0)
        return forward ? stops[0].item : stops[stops.length - 1].item;
    const count = chain.length;
    for (let step = 1; step <= count; step++) {
        const entry = chain[((at + (forward ? step : -step)) % count + count) % count];
        if (entry.stop && entry.item !== chain[at].item)
            return entry.item;
    }
    return null;
}

// a stop that places the focus itself (the transcript picks its message) does so through takeFocus
function focus(item, forward) {
    const reason = forward ? Qt.TabFocusReason : Qt.BacktabFocusReason;
    if (typeof item.takeFocus === "function")
        item.takeFocus(reason);
    else
        item.forceActiveFocus(reason);
}

// A text area types a tab for Tab, so one that should move on hands the key here: it reaches the nearest ancestor that
// orders the window's stops, or Qt's own chain where none does.
function pass(item, forward) {
    for (let at = item ? item.parent : null; at; at = at.parent) {
        if (typeof at.stepFocus === "function" && at.stepFocus(item, forward))
            return true;
    }
    const target = item ? item.nextItemInFocusChain(forward) : null;
    if (target)
        target.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
    return !!target;
}

// which way a Tab key goes: true for Tab, false for Shift+Tab (Backtab); null for any other key, and for Ctrl+Tab,
// which steps the panes
function direction(event) {
    if (event.key !== Qt.Key_Tab && event.key !== Qt.Key_Backtab)
        return null;
    if ((event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) !== 0)
        return null;
    return event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier) === 0;
}
