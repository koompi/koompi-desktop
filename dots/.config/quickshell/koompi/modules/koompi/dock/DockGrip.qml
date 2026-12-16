import QtQuick

// What the tab holds at rest: a short dim line, a phone's home indicator, that says the dock comes up from here. The
// one place to change what the tab shows.
Item {
    id: root

    property color ink: "transparent"

    implicitWidth: DockMetrics.gripWidth
    implicitHeight: DockMetrics.gripHeight

    Rectangle {
        objectName: "dockGrip"
        anchors.fill: parent
        radius: height / 2
        color: root.ink
    }
}
