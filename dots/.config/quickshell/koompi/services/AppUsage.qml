pragma Singleton
pragma ComponentBehavior: Bound

import qs
import qs.services
import QtQuick
import Quickshell
import Quickshell.Wayland

// How long each app had focus, from shelld's usage service (PROTOCOL.md `usage`). shelld counts the focused window's
// class; the shell tells it when the session is idle or locked, which it cannot see. It runs for as long as the shell
// does: shell.qml starts it. With no shelld nothing is recorded, `ready` stays false and every list is empty.
Singleton {
    id: root

    readonly property var state: ShellServices.usage
    readonly property bool ready: root.state !== null
    // classes merged into apps, most first: {key, cls, name, icon, seconds}
    readonly property var today: root.apps(root.state?.today ?? [])
    readonly property int todaySeconds: root.today.reduce((sum, app) => sum + app.seconds, 0)
    // the last 7 days' totals, oldest first, ending with today: {day: "yyyy-mm-dd", seconds}
    readonly property var days: root.state?.days ?? []
    readonly property var week: root.apps(root.state?.week ?? [])
    // window classes, most used first, today weighing most
    readonly property var ranking: root.state?.ranking ?? []
    readonly property bool idle: idleMonitor.isIdle
    readonly property bool locked: GlobalStates.screenLocked
    // shelld starts each subscription counting and keeps nothing of what it was told
    property bool _told: false

    function load(): void {
        ShellServices.subscribe("usage");
    }

    // the bar's own mapping: the desktop entry the class names, one key across an app's classes
    function app(cls: string): var {
        const entry = TaskbarApps.entriesLoaded && cls ? DesktopEntries.heuristicLookup(cls) : null;
        return {
            key: TaskbarApps.appKey(cls),
            name: entry?.name || cls,
            icon: entry?.icon || AppSearch.guessIcon(cls)
        };
    }

    function apps(list: var): var {
        const byKey = {};
        const out = [];
        for (const item of list) {
            const known = root.app(item.class);
            if (byKey[known.key]) {
                byKey[known.key].seconds += item.seconds;
                continue;
            }
            byKey[known.key] = Object.assign({
                cls: item.class,
                seconds: item.seconds
            }, known);
            out.push(byKey[known.key]);
        }
        return out.sort((a, b) => b.seconds - a.seconds);
    }

    function tell(): void {
        root._told = true;
        ShellServices.command("usage", "presence", {
            idle: root.idle,
            locked: root.locked
        });
    }

    onIdleChanged: {
        if (root.ready)
            root.tell();
    }
    onLockedChanged: {
        if (root.ready)
            root.tell();
    }

    Connections {
        target: ShellServices
        function onUsageChanged() {
            if (!ShellServices.usage)
                root._told = false;
            else if (!root._told)
                root.tell();
        }
    }

    // two minutes without input is away; a video that holds off the screensaver is still being watched
    IdleMonitor {
        id: idleMonitor
        timeout: 120
        respectInhibitors: true
    }
}
