import QtQuick
import QtQuick.Layouts
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island

Item {
    id: root

    property string icon: ""
    property string text: ""
    property real progress: -1
    readonly property bool hasBar: root.progress >= 0

    implicitWidth: row.implicitWidth + 2 * Appearance.spacing.large
    implicitHeight: IslandMetrics.peekHeight

    RowLayout {
        id: row
        anchors {
            fill: parent
            leftMargin: Appearance.spacing.large
            rightMargin: Appearance.spacing.large
        }
        spacing: Appearance.spacing.normal

        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            visible: root.icon.length > 0
            text: root.icon
            fill: 1
            iconSize: Appearance.font.pixelSize.larger
            color: Appearance.colors.colOnLayer0
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            text: root.text
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: Appearance.font.pixelSize.small
            color: Appearance.colors.colOnLayer0
        }

        StyledProgressBar {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: IslandMetrics.peekBarWidth
            visible: root.hasBar
            value: Math.max(0, Math.min(1, root.progress))
            valueBarWidth: IslandMetrics.peekBarWidth
        }
    }
}
