import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.common
import qs.modules.common.widgets

RowLayout {
    id: root
    required property string icon
    required property string label
    required property string value
    readonly property BarScheme scheme: root.QsWindow.window?.barScheme ?? null
    Layout.fillWidth: true
    spacing: Appearance.spacing.small

    MaterialSymbol {
        text: root.icon
        color: root.scheme?.subtext ?? "transparent"
        iconSize: Appearance.font.pixelSize.large
    }
    StyledText {
        text: root.label
        color: root.scheme?.subtext ?? "transparent"
    }
    StyledText {
        Layout.fillWidth: true
        // with the row's spacing, a value keeps the card's padding clear of its label
        Layout.leftMargin: Appearance.spacing.small
        horizontalAlignment: Text.AlignRight
        visible: root.value !== ""
        color: root.scheme?.fg ?? "transparent"
        font.features: ({ "tnum": 1 })
        text: root.value
    }
}
