import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// a ticked box is filled and carries a check, so the state is not told by colour alone
RippleButton {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string label

    checkable: false
    implicitHeight: row.implicitHeight + 2 * Appearance.spacing.small
    implicitWidth: row.implicitWidth + 2 * Appearance.spacing.small
    buttonRadius: Appearance.rounding.small
    colBackgroundHover: root.scheme.target.element
    colRipple: root.scheme.target.elementActive
    Accessible.role: Accessible.CheckBox
    Accessible.checkable: true
    Accessible.checked: root.checked
    Accessible.name: root.label

    contentItem: RowLayout {
        id: row
        spacing: Appearance.spacing.small

        Rectangle {
            implicitWidth: Appearance.font.pixelSize.normal
            implicitHeight: implicitWidth
            radius: Appearance.rounding.unsharpen
            color: root.checked ? root.scheme.accent : "transparent"
            border.width: root.checked ? 0 : 2
            border.color: root.scheme.subtext

            MaterialSymbol {
                anchors.centerIn: parent
                visible: root.checked
                text: "check"
                iconSize: Appearance.font.pixelSize.small
                color: root.scheme.onAccent
            }
        }
        StyledText {
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.fg
            text: root.label
        }
    }
}
