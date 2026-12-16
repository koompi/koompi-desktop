import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// the bar's own faint veil, not a card colour: the attached island is already the bar's colour. A small label at the
// top and the tile's own parts at its foot, its value then its footer, so a taller tile opens one gap under the label
// and never a band between its parts
Rectangle {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string icon
    property string label
    default property alias content: body.data
    // a tile's one large value, when it is a number
    readonly property real valueSize: Appearance.font.pixelSize.normal * 2

    implicitHeight: frame.implicitHeight + 2 * Appearance.spacing.normal
    radius: IslandMetrics.cardRadius
    color: root.scheme.element

    ColumnLayout {
        id: frame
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

        Item {
            Layout.fillHeight: true
        }

        ColumnLayout {
            id: body
            Layout.fillWidth: true
            spacing: Appearance.spacing.hairline
        }
    }
}
