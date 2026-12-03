import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// the bar's own faint veil, not a card colour: the attached island is already the bar's colour
Rectangle {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string icon
    property string label
    default property alias content: body.data

    radius: Appearance.rounding.normal
    color: root.scheme.element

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
                color: root.scheme.subtext
            }
            StyledText {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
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
