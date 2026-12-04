import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

// The window's button: a neutral plate, its words in the foreground. The accent is not for buttons here.
RippleButton {
    id: root
    property string glyph: ""

    implicitHeight: 36
    implicitWidth: row.implicitWidth + Appearance.spacing.large * 2
    buttonRadius: Appearance.rounding.full
    colBackground: Appearance.colors.colLayer2
    colBackgroundHover: Appearance.colors.colLayer2Hover
    colRipple: Appearance.colors.colLayer2Active
    Accessible.name: root.buttonText

    contentItem: Item {
        RowLayout {
            id: row
            anchors.centerIn: parent
            width: Math.min(row.implicitWidth, parent.width)
            spacing: Appearance.spacing.small

            MaterialSymbol {
                visible: root.glyph.length > 0
                text: root.glyph
                iconSize: Appearance.font.pixelSize.larger
                color: Appearance.colors.colOnLayer2
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.buttonText
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnLayer2
            }
        }
    }
}
