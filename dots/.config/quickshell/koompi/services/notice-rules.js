.pragma library

// "low", "normal" or "critical", from the urgency as Notifications keeps it
function level(urgency, low, critical) {
    return urgency === critical ? "critical" : urgency === low ? "low" : "normal";
}

// whether a notice peeks when it arrives. Never with the right panel open: the list is on screen. Never a low one:
// it only needs finding later. Under Do Not Disturb only a critical one.
function peeks(level, silent, panelOpen) {
    if (panelOpen || level === "low")
        return false;
    return !silent || level === "critical";
}

// how long it peeks, in ms: 0 stays until acted on or dismissed, as the freedesktop spec asks of a critical one, even
// one whose sender names a time, and of a sender that asks for no timeout; else the sender's time, else the setting
function timeout(level, expireTimeout, setting) {
    if (level === "critical" || expireTimeout === 0)
        return 0;
    return expireTimeout > 0 ? expireTimeout : setting;
}
