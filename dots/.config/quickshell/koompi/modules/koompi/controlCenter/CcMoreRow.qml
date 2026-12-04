import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

// the tiles past the grid's last row, one press away: folded, it shows their icons, the lit ones in the accent
Item {
    id: root

    property var spare: []
    property bool open: false
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    property real hot: area.containsMouse ? 1 : 0
    Behavior on hot {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    signal toggled

    Layout.fillWidth: true
    implicitHeight: CcMetrics.moreHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: label.text

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            root.toggled();
            event.accepted = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Appearance.rounding.normal
        color: root.scheme.element
        opacity: root.hot
    }
    CcFocusRing {
        scheme: root.scheme
        radius: Appearance.rounding.normal
    }

    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }

    RowLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.small

        Repeater {
            model: root.open ? [] : root.spare
            delegate: MaterialSymbol {
                required property var modelData
                iconSize: Appearance.font.pixelSize.normal
                fill: modelData.toggled ? 1 : 0
                color: modelData.toggled ? root.scheme.accent : root.scheme.subtext
                text: modelData.icon
            }
        }
        StyledText {
            id: label
            objectName: "more-label"
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.scheme.fg
            text: root.open ? Translation.tr("Show less") : Translation.tr("%1 more").arg(root.spare.length)
        }
        MaterialSymbol {
            iconSize: 20
            color: root.scheme.subtext
            text: root.open ? "expand_less" : "expand_more"
        }
    }
}
