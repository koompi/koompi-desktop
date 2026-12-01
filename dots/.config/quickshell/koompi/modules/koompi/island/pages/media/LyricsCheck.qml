import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

// a ticked box is filled and carries a check, so the state is not told by colour alone
RippleButton {
    id: root

    property string label

    checkable: false
    implicitHeight: row.implicitHeight + 2 * Appearance.spacing.small
    implicitWidth: row.implicitWidth + 2 * Appearance.spacing.small
    buttonRadius: Appearance.rounding.small
    colBackgroundHover: Appearance.colors.colBarElementBackground
    colRipple: Appearance.colors.colBarElementBackgroundActive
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
            color: root.checked ? Appearance.colors.colPrimary : "transparent"
            border.width: root.checked ? 0 : 2
            border.color: Appearance.colors.colSubtext

            MaterialSymbol {
                anchors.centerIn: parent
                visible: root.checked
                text: "check"
                iconSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnPrimary
            }
        }
        StyledText {
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colOnLayer0
            text: root.label
        }
    }
}
