import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

Item {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property var modelData
    readonly property string content: root.modelData.content
    readonly property bool done: root.modelData.done

    signal toggled
    signal deleteRequested

    objectName: "day-todo-row"
    implicitHeight: Math.max(label.contentHeight, remove.implicitHeight) + Appearance.spacing.hairline

    RippleButton {
        id: tick
        anchors.fill: parent
        buttonRadius: Appearance.rounding.small
        colBackgroundHover: root.scheme.target.element
        colRipple: root.scheme.target.elementActive
        Accessible.role: Accessible.CheckBox
        Accessible.checkable: true
        Accessible.checked: root.done
        Accessible.name: root.content
        onClicked: root.toggled()

        contentItem: RowLayout {
            spacing: Appearance.spacing.small

            Rectangle {
                Layout.alignment: Qt.AlignTop
                // centred on the first line, so a wrapped task keeps its box beside its start
                Layout.topMargin: (label.contentHeight / Math.max(1, label.lineCount) - implicitHeight) / 2
                Layout.leftMargin: Appearance.spacing.small
                implicitWidth: Appearance.font.pixelSize.normal
                implicitHeight: implicitWidth
                radius: Appearance.rounding.unsharpen
                color: root.done ? root.scheme.accent : "transparent"
                border.width: root.done ? 0 : 2
                border.color: root.scheme.subtext

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: root.done
                    text: "check"
                    iconSize: Appearance.font.pixelSize.small
                    color: root.scheme.onAccent
                }
            }
            StyledText {
                id: label
                Layout.fillWidth: true
                Layout.rightMargin: remove.width
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                font.strikeout: root.done
                color: root.done ? root.scheme.subtext : root.scheme.fg
                text: root.content
            }
        }
    }

    IslandIconButton {
        id: remove
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        opacity: tick.hovered || remove.hovered || tick.activeFocus || remove.activeFocus ? 1 : 0
        symbol: "delete"
        name: Translation.tr("Delete")
        colIcon: root.scheme.subtext
        onClicked: root.deleteRequested()
    }
}
