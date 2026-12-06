import qs.modules.common
import QtQuick
import QtQuick.Layouts
import Quickshell

// the drop-down under a row: folded it takes no room, and its page is not built
Rectangle {
    id: root

    property bool open: false
    property alias sourceComponent: body.sourceComponent
    // a negative height asks the page how tall it wants to be
    property real bodyHeight: -1
    readonly property real wanted: root.bodyHeight >= 0 ? root.bodyHeight : (body.item?.implicitHeight ?? 0)
    readonly property real pad: Appearance.spacing.small

    Layout.fillWidth: true
    Layout.preferredHeight: root.open ? root.wanted + root.pad * 2 : 0
    visible: Layout.preferredHeight > 0
    clip: true
    radius: Appearance.rounding.normal
    color: (root.QsWindow.window?.scheme ?? CcMetrics.theme).element

    // while its height is on the way
    readonly property bool moving: root.motion.running
    readonly property NumberAnimation motion: Appearance.animation.elementMove.numberAnimation.createObject(root)

    Behavior on Layout.preferredHeight {
        enabled: !Appearance.reduceMotion
        animation: root.motion
    }

    Loader {
        id: body
        anchors {
            fill: parent
            margins: root.pad
        }
        active: root.visible
    }
}
