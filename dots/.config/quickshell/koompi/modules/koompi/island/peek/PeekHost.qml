import QtQuick
import Quickshell
import qs.modules.common

// one peek at a time; built with the island's Scope, so the sources that raise peeks can live in here
Scope {
    id: root

    required property var island
    property var spec: null
    readonly property bool active: root.spec !== null

    function show(next: var): void {
        root.spec = {
            "id": next?.id ?? "",
            "icon": next?.icon ?? "",
            "text": next?.text ?? "",
            "progress": next?.progress ?? -1,
            "duration": next?.duration ?? 0
        };
        hold.interval = root.spec.duration > 0 ? root.spec.duration : Config.options.osd.timeout;
        hold.restart();
    }

    function cancel(): void {
        hold.stop();
        root.spec = null;
    }

    Timer {
        id: hold
        onTriggered: root.spec = null
    }
}
