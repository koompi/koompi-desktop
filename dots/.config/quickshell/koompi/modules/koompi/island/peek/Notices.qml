import QtQuick
import Quickshell
import qs
import qs.services

// The notifications' one peek. It shows the newest waiting notice, and "+N" for the others waiting behind it; they
// keep no clock of their own and leave with it, into the right panel's list. It never cuts a peek of the shell's own
// short and waits while the island is open. A critical one has no clock: it comes back when a newer one leaves.
Scope {
    id: root

    required property var island
    required property var host
    // the newest waiting notice, shown or not
    property var head: null
    readonly property bool showing: root.host.spec?.id === "notice"

    function sync(): void {
        const waiting = Notifications.popupList;
        const top = waiting.length > 0 ? waiting[waiting.length - 1] : null;
        for (const notif of waiting) {
            if (notif !== top)
                notif.timer?.destroy();
        }
        const fresh = top !== root.head;
        root.head = top;
        if (!top) {
            if (root.showing)
                root.host.cancel();
            return;
        }
        if (root.host.active && !root.showing)
            return;
        const was = root.showing;
        const id = top.notificationId;
        root.island.peek(PeekSpecs.notice(top, waiting.length - 1, () => root.open(id)));
        // its time is counted on screen
        if (root.showing && (fresh || !was))
            top.timer?.restart();
    }

    // the head went: everything that came before it goes with it, but a critical one
    function leave(id: int): void {
        if (id === (root.head?.notificationId ?? -1))
            root.endBefore(id + 1);
        Qt.callLater(root.sync);
    }

    function endBefore(id: real): void {
        for (const notif of Notifications.popupList.slice()) {
            if (notif.notificationId >= id || notif.level === "critical")
                continue;
            if (notif.isTransient)
                Notifications.discardNotification(notif.notificationId);
            else
                Notifications.timeoutNotification(notif.notificationId);
        }
    }

    // the default action, or the only one; else the sender's command; else the list, where the actions are
    function open(id: int): void {
        const notif = Notifications.list.find(n => n.notificationId === id);
        if (!notif)
            return;
        const action = notif.actions.find(a => a.identifier === "default") ?? (notif.actions.length === 1 ? notif.actions[0] : null);
        if (action)
            Notifications.attemptInvokeAction(id, action.identifier);
        else if (notif.actions.length > 0 || !Notifications.invokeExec(id))
            GlobalStates.sidebarRightOpen = true;
    }

    Connections {
        target: Notifications
        function onNotify(notif) {
            if (notif.popup)
                Qt.callLater(root.sync);
        }
        function onTimeout(id) {
            root.leave(id);
        }
        function onDiscard(id) {
            root.leave(id);
        }
        function onDiscardAll() {
            Qt.callLater(root.sync);
        }
        function onSilentChanged() {
            if (Notifications.silent) {
                root.endBefore(Infinity);
                Qt.callLater(root.sync);
            }
        }
    }

    Connections {
        target: root.host
        function onSpecChanged() {
            if (!root.host.spec)
                Qt.callLater(root.sync);
        }
    }

    Connections {
        target: root.island
        // the pointer on it holds it, so it can be clicked
        function onWindowHoveredChanged() {
            const clock = root.showing ? root.head?.timer : null;
            if (clock && root.island.windowHovered)
                clock.stop();
            else if (clock)
                clock.restart();
        }
        function onPeekAllowedChanged() {
            Qt.callLater(root.sync);
        }
    }

    Connections {
        target: GlobalStates
        function onIslandOpenChanged() {
            if (!GlobalStates.islandOpen)
                Qt.callLater(root.sync);
        }
    }
}
