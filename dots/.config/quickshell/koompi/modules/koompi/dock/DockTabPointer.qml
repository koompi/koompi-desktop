import QtQuick
import Quickshell.Io

// The pointer on the tab, which lifts it. Once the dock had been open, Qt kept the tab hovered after the pointer left the
// surface, so while `watching` (the tab at rest) and the pointer is on it Hyprland is asked where the pointer is; a
// hover Qt then repeats at the place it was told the pointer left from is not the pointer coming back.
MouseArea {
    id: root

    // the window's top left in the layout, to place the pointer Hyprland reports
    required property point origin
    property bool watching: false
    property bool present: false
    property point gone: Qt.point(-1, -1)

    function seen(x: real, y: real): void {
        const at = root.mapToItem(null, x, y);
        if (at.x === root.gone.x && at.y === root.gone.y)
            return;
        root.gone = Qt.point(-1, -1);
        root.present = true;
    }

    function reported(text: string): void {
        const parts = text.trim().split(",").map(Number);
        if (parts.length !== 2 || parts.some(isNaN))
            return;
        const at = root.mapFromItem(null, parts[0] - root.origin.x, parts[1] - root.origin.y);
        if (root.contains(at))
            return;
        root.gone = root.mapToItem(null, root.mouseX, root.mouseY);
        root.present = false;
    }

    hoverEnabled: true
    onContainsMouseChanged: {
        if (root.containsMouse)
            root.seen(root.mouseX, root.mouseY);
        else
            root.present = false;
    }
    onPositionChanged: mouse => root.seen(mouse.x, mouse.y)

    // polled, as SnapPreview does: Hyprland sends no pointer motion, and this runs only while the pointer is on the tab
    Timer {
        running: root.watching && root.present
        interval: 400
        repeat: true
        onTriggered: {
            if (!ask.running)
                ask.running = true;
        }
    }

    Process {
        id: ask
        command: ["hyprctl", "cursorpos"]
        stdout: StdioCollector {
            id: answer
            onStreamFinished: root.reported(answer.text)
        }
    }
}
