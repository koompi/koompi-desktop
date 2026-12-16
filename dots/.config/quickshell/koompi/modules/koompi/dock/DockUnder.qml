import QtQuick
import Quickshell.Hyprland
import qs.services

// whether a window on what the dock's screen shows lies under the tab: its desk, or a scratchpad shown over it. The
// daemon's list hears of no floating window being moved (bar/BarUnder.qml), so while one is shown the dock asks the
// compositor itself, as the bar does.
QtObject {
    id: root

    property var screen: null
    // the tab's band, in px of the screen: left edge and width, and how tall from the bottom edge
    property real left: 0
    property real width: 0
    property real height: 0
    property bool watching: true

    readonly property var monitor: HyprlandData.monitors.find(m => m.name === root.screen?.name) ?? null
    readonly property var shown: {
        const mon = root.monitor;
        if (!mon)
            return [];
        const desk = mon.activeWorkspace?.id ?? 0;
        const special = FullscreenCover.special(root.screen);
        return HyprlandData.windowList.filter(w => (w.workspace?.id === desk || (special.length > 0 && w.workspace?.name === special)) && !w.hidden && w.mapped !== false);
    }
    readonly property var asked: {
        const out = {};
        for (const top of Hyprland.toplevels.values) {
            const o = top.lastIpcObject;
            if (o?.address)
                out[o.address] = o;
        }
        return out;
    }
    readonly property bool covered: {
        const mon = root.monitor;
        if (!mon)
            return false;
        const scale = mon.scale || 1;
        const x0 = mon.x + root.left, x1 = x0 + root.width;
        const y1 = mon.y + mon.height / scale, y0 = y1 - root.height;
        return root.shown.some(w => {
            const at = (w.floating ? root.asked[w.address] : null) ?? w;
            const x = at.at?.[0] ?? 0, y = at.at?.[1] ?? 0;
            return x < x1 && x + (at.size?.[0] ?? 0) > x0 && y < y1 && y + (at.size?.[1] ?? 0) > y0;
        });
    }

    readonly property Timer _ask: Timer {
        interval: 500
        repeat: true
        running: root.watching && root.shown.some(w => w.floating)
        triggeredOnStart: true
        onTriggered: Hyprland.refreshToplevels()
    }
}
