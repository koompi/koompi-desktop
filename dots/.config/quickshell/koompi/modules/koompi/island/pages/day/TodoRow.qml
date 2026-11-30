import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets

Item {
    id: root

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
        colBackgroundHover: Appearance.colors.colBarElementBackground
        colRipple: Appearance.colors.colBarElementBackgroundActive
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
                color: root.done ? Appearance.colors.colPrimary : "transparent"
                border.width: root.done ? 0 : 2
                border.color: Appearance.colors.colSubtext

                MaterialSymbol {
                    anchors.centerIn: parent
                    visible: root.done
                    text: "check"
                    iconSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnPrimary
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
                color: root.done ? Appearance.colors.colSubtext : Appearance.colors.colOnLayer0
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
        tip: Translation.tr("Delete")
        colIcon: Appearance.colors.colSubtext
        onClicked: root.deleteRequested()
    }
}
