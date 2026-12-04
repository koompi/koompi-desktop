import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

Item {
    id: root

    property string title
    property bool current: false
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    property real hot: area.containsMouse || root.activeFocus ? 1 : 0
    Behavior on hot {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    signal picked

    Layout.fillWidth: true
    implicitHeight: 38
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: root.title
    Accessible.checked: root.current

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.picked();
            event.accepted = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Appearance.rounding.small
        color: root.scheme.element
        opacity: root.hot
    }
    CcFocusRing {
        scheme: root.scheme
        radius: Appearance.rounding.small
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.picked()
    }

    RowLayout {
        anchors {
            fill: parent
            leftMargin: Appearance.spacing.normal
            rightMargin: Appearance.spacing.normal
        }
        spacing: Appearance.spacing.normal

        MaterialSymbol {
            iconSize: 20
            color: root.current ? root.scheme.accent : root.scheme.subtext
            text: root.current ? "radio_button_checked" : "radio_button_unchecked"
        }
        StyledText {
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.small
            font.weight: root.current ? Font.DemiBold : Font.Normal
            color: root.scheme.fg
            text: root.title
        }
    }
}
