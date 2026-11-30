import QtQuick
import qs.modules.common
import qs.modules.common.widgets

// a labelled action on the island's own surface: a veil on hover, a denser one when it is the face's main action
RippleButton {
    id: root

    property string symbol: ""
    property string label: ""
    property bool trailingIcon: false
    property bool strong: false

    implicitHeight: row.implicitHeight + 2 * Appearance.spacing.small
    implicitWidth: row.implicitWidth + 2 * Appearance.spacing.normal
    buttonRadius: Appearance.rounding.full
    focusPolicy: Qt.NoFocus
    colBackground: root.strong ? Appearance.colors.colBarElementBackground : "transparent"
    colBackgroundHover: root.strong ? Appearance.colors.colBarElementBackgroundActive : Appearance.colors.colBarElementBackground
    colRipple: Appearance.colors.colBarElementBackgroundActive
    Accessible.name: root.label

    Keys.onReturnPressed: root.click()
    Keys.onEnterPressed: root.click()

    contentItem: Item {
        implicitWidth: row.implicitWidth
        implicitHeight: row.implicitHeight

        Row {
            id: row
            anchors.centerIn: parent
            spacing: Appearance.spacing.small
            layoutDirection: root.trailingIcon ? Qt.RightToLeft : Qt.LeftToRight

            MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.symbol.length > 0
                text: root.symbol
                iconSize: Appearance.font.pixelSize.normal
                color: Appearance.colors.colOnLayer0
            }

            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.label.length > 0
                text: root.label
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colOnLayer0
            }
        }
    }
}
