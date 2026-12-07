import QtQuick
import Quickshell
import qs
import qs.services
import qs.modules.koompi.island

// Kiri's dictation in the peek (docs/design/bar-surfaces-2026-12.md 6.1). Held for the whole session, not on the
// display's clock; DictationRow draws it from Dictation's live values. When the session ends its last word stays a
// moment (the confirmation, "Didn't hear anything", an error); a cancel or a Kiri that has gone takes it down at once.
// It waits while the island is open, when the bar's light shows the session, gives the display its moment and comes
// back after it, and outranks a notice, which waits behind it.
Scope {
    id: root

    required property var island
    required property var host
    readonly property bool showing: root.host.spec?.id === "dictation"
    // the session's state, taken after its last word's time is set, so the peek never reads one without the other
    property string phase: Dictation.state
    // the last word (done, nothing heard, an error) stays its own time from when it is said, connected or not
    readonly property bool saidLast: IslandMetrics.dictationLast[root.phase] !== undefined
    // a session this shell said it draws: live, or saying its last word
    readonly property bool wanted: Dictation.drawing && (root.saidLast ? last.running : Dictation.live && root.phase !== "cancelled")

    function sync(): void {
        if (!root.wanted) {
            if (root.showing)
                root.host.cancel();
            return;
        }
        if (root.showing || (root.host.active && root.host.spec?.id !== "notice"))
            return;
        root.island.peek(PeekSpecs.dictation());
    }

    onWantedChanged: root.sync()
    // the island's own peek is how this shell draws dictation, so it says so to Kiri
    Component.onCompleted: Dictation.drawn = true
    Component.onDestruction: Dictation.drawn = false

    Binding {
        target: Dictation
        property: "shown"
        value: root.showing
    }

    Connections {
        target: Dictation
        function onSerialChanged() {
            last.stop();
            root.sync();
        }
        function onStateChanged() {
            const hold = IslandMetrics.dictationLast[Dictation.state] ?? 0;
            if (hold > 0) {
                last.interval = hold;
                last.restart();
            } else {
                last.stop();
            }
            root.phase = Dictation.state;
        }
    }

    Timer {
        id: last
    }

    Connections {
        target: root.host
        function onSpecChanged() {
            if (!root.host.spec)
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

    Connections {
        target: root.island
        function onPeekAllowedChanged() {
            Qt.callLater(root.sync);
        }
    }
}
