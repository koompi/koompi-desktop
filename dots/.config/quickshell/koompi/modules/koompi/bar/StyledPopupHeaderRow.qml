import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.common.widgets

// StyledPopup puts the bar's scheme on its window
Row {
    id: root
    required property var icon
    required property var label
    readonly property BarScheme scheme: root.QsWindow.window?.barScheme ?? null
    spacing: Appearance.spacing.small

    MaterialSymbol {
        anchors.verticalCenter: parent.verticalCenter
        fill: 0
        font.weight: Font.DemiBold
        text: root.icon
        iconSize: Appearance.font.pixelSize.large
        color: root.scheme?.fg ?? "transparent"
    }

    StyledText {
        anchors.verticalCenter: parent.verticalCenter
        text: root.label
        font {
            weight: Font.DemiBold
            pixelSize: Appearance.font.pixelSize.normal
        }
        color: root.scheme?.fg ?? "transparent"
    }
}
