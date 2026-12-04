import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

// a named slider in the panel's colours
ColumnLayout {
    id: root

    property alias text: label.text
    property alias from: slider.from
    property alias to: slider.to
    property alias value: slider.value
    property alias tooltipContent: slider.tooltipContent
    property alias stopIndicatorValues: slider.stopIndicatorValues
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme

    signal moved

    spacing: 0

    StyledText {
        id: label
        Layout.fillWidth: true
        Layout.leftMargin: Appearance.spacing.small
        elide: Text.ElideRight
        color: root.scheme.subtext
    }
    StyledSlider {
        id: slider
        Layout.fillWidth: true
        configuration: StyledSlider.Configuration.S
        highlightColor: root.scheme.accent
        handleColor: root.scheme.accent
        trackColor: root.scheme.element
        // the dots ease between their two colours themselves, so they take where the scheme is going
        dotColor: root.scheme.target.fg
        dotColorHighlighted: root.scheme.target.textOnAccent
        onMoved: root.moved()

        CcFocusRing {
            scheme: root.scheme
            radius: Appearance.rounding.small
        }
    }
}
