import QtQuick
import Quickshell.Hyprland
import qs.modules.common
import qs.services

// whether a window on a shown desk of the bar's screen reaches under the bar, which takes its glass solid. The daemon's
// window list (HyprlandData) follows the compositor's events, and Hyprland sends none when a floating window is moved:
// one moved under the bar, or out from under it, left the bar as it was until some other event came. So while a
// floating window is shown and the glass is in play, the bar asks the compositor itself where the windows are, and
// takes a floating window's place from that answer.
QtObject {
    id: root

    // HyprlandData's monitor of the bar's screen, and the desk shown on it
    property var monitor: null
    property int workspaceId: 0
    // the special workspace shown over that desk, by name, "" when none (FullscreenCover.special): Hyprland 0.57 gives a
    // special workspace no id, so the daemon's specialWorkspace.id is 0 and a scratchpad's windows (Telegram's) are
    // found by their workspace's name
    property string special: ""
    // smart transparency on a bar with a background: whether anything under it matters
    property bool watching: false

    readonly property var shown: {
        const mon = root.monitor;
        if (!mon)
            return [];
        const desks = [root.workspaceId, mon.specialWorkspace?.id].filter(id => id !== undefined && id !== 0);
        const scratch = win => root.special.length > 0 && win.workspace?.name === root.special;
        return HyprlandData.windowList.filter(win => (desks.includes(win.workspace?.id) || scratch(win)) && !win.hidden && win.mapped !== false);
    }
    readonly property bool floating: root.shown.some(win => win.floating)
    // the compositor's own last answer for each window, by address
    readonly property var asked: {
        const out = {};
        for (const top of Hyprland.toplevels.values) {
            const o = top.lastIpcObject;
            if (o?.address)
                out[o.address] = o;
        }
        return out;
    }
    readonly property bool under: {
        const mon = root.monitor;
        if (!mon)
            return true;
        const height = mon.height / (mon.scale || 1);
        const bar = Appearance.sizes.barHeight;
        return root.shown.some(win => {
            const at = (win.floating ? root.asked[win.address] : null) ?? win;
            const top = (at.at?.[1] ?? 0) - mon.y;
            const bottom = top + (at.size?.[1] ?? 0);
            return Config.options.bar.bottom ? bottom > height - bar : top < bar;
        });
    }

    // half a second: a window dragged under the bar turns it solid about as it is let go
    readonly property Timer _ask: Timer {
        interval: 500
        repeat: true
        running: root.watching && root.floating
        triggeredOnStart: true
        onTriggered: Hyprland.refreshToplevels()
    }
}
