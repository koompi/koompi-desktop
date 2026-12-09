.pragma library

// the name the shell sends its own notices under (Battery, Weather, the welcome): notify-send -a Shell
const shellSender = "Shell";

// "low", "normal" or "critical", from the urgency as Notifications keeps it
function level(urgency, low, critical) {
    return urgency === critical ? "critical" : urgency === low ? "low" : "normal";
}

// the desktop's own alarm: sent critical by the shell or a System sender (a battery running out, a pending update, a
// fingerprint to enrol), even where the System group holds it to normal on screen. An app's critical notice is not one
function urgent(appName, isSystem, sentUrgency, critical) {
    return (isSystem || appName === shellSender) && sentUrgency === critical;
}

// whether it waits in the list for now: under Do Not Disturb or over a fullscreen window, everything but the desktop's
// own alarms
function held(urgent, silent, fullscreen) {
    return !urgent && (silent || fullscreen);
}

// whether a notice peeks when it arrives. Never with the right panel open: the list is on screen. Never a low one:
// it only needs finding later. Never one held
function peeks(level, urgent, silent, panelOpen, fullscreen) {
    if (panelOpen || level === "low")
        return false;
    return !held(urgent, silent, fullscreen);
}

// how long it peeks, in ms: 0 stays until acted on or dismissed, as the freedesktop spec asks of a critical one, even
// one whose sender names a time, and of a sender that asks for no timeout; else the sender's time, else the setting
function timeout(level, expireTimeout, setting) {
    if (level === "critical" || expireTimeout === 0)
        return 0;
    return expireTimeout > 0 ? expireTimeout : setting;
}
