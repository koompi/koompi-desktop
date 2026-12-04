import qs.modules.common
import qs.modules.common.functions
import QtQuick
import Quickshell

Item {
    id: root

    property bool checked: false
    property string label
    // arrows walk the rows; the switch is reached by Tab
    readonly property bool tabOnly: true
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    // the track's colour and the knob's go with one eased number
    property real level: root.checked ? 1 : 0
    Behavior on level {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    signal flipped

    implicitWidth: 40
    implicitHeight: 24
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: root.label
    Accessible.checked: root.checked

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.flipped();
            event.accepted = true;
        }
    }

    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        color: root.scheme.blend(root.scheme.elementActive, root.scheme.accent, root.level)

        Rectangle {
            width: parent.height - 8
            height: width
            radius: width / 2
            anchors.verticalCenter: parent.verticalCenter
            x: root.checked ? parent.width - width - 4 : 4
            color: ColorUtils.mix(root.scheme.onAccent, root.scheme.fg, root.level)

            Behavior on x {
                enabled: !Appearance.reduceMotion
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }
    }
    CcFocusRing {
        scheme: root.scheme
        radius: track.radius
    }

    MouseArea {
        anchors {
            fill: parent
            margins: -4
        }
        cursorShape: Qt.PointingHandCursor
        onClicked: root.flipped()
    }
}
