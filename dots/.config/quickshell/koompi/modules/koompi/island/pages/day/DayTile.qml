import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets

// the bar's own faint veil, not a card colour: the attached island is already the bar's colour
Rectangle {
    id: root

    property string icon
    property string label
    default property alias content: body.data

    radius: Appearance.rounding.normal
    color: Appearance.colors.colBarElementBackground

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Appearance.spacing.normal
        spacing: Appearance.spacing.hairline

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.small

            MaterialSymbol {
                text: root.icon
                iconSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colSubtext
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: Appearance.colors.colSubtext
                text: root.label
            }
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Appearance.spacing.hairline
        }
    }
}
