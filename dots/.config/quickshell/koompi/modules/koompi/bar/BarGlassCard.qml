import QtQuick

// A card of the bar's glass, drawn by the shell (BarGlass): a rounded rectangle of the wallpaper behind it, blurred,
// under `color`, with a hairline ring of `border.color`, read and set as a Rectangle's. What is put in it is drawn on
// the glass. It sits on whole pixels; `at` is where its top left is on the screen.
Item {
    id: root

    component Ring: QtObject {
        property color color: "transparent"
    }

    property real radius: 0
    property real topLeftRadius: root.radius
    property real topRightRadius: root.radius
    property real bottomLeftRadius: root.radius
    property real bottomRightRadius: root.radius
    property color color: "transparent"
    readonly property Ring border: Ring {}
    property point at: Qt.point(0, 0)

    Rectangle {
        id: cut
        anchors.fill: parent
        topLeftRadius: root.topLeftRadius
        topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius
        bottomRightRadius: root.bottomRightRadius
        visible: false
    }

    BarGlass {
        anchors.fill: parent
        mask: cut
        at: root.at
        tint: root.color

        // a pixel past the cut, so only the cut makes the ring's outer edge
        Rectangle {
            x: -1
            y: -1
            width: parent.width + 2
            height: parent.height + 2
            topLeftRadius: root.topLeftRadius > 0 ? root.topLeftRadius + 1 : 0
            topRightRadius: root.topRightRadius > 0 ? root.topRightRadius + 1 : 0
            bottomLeftRadius: root.bottomLeftRadius > 0 ? root.bottomLeftRadius + 1 : 0
            bottomRightRadius: root.bottomRightRadius > 0 ? root.bottomRightRadius + 1 : 0
            color: "transparent"
            border.width: 2
            border.color: root.border.color
        }
    }
}
