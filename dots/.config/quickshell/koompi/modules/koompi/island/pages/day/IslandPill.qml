import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// kept with the day parts; the timer page imports it too
RippleButton {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string label
    property bool primary: false

    implicitHeight: verb.implicitHeight + 2 * Appearance.spacing.small
    implicitWidth: verb.implicitWidth + 2 * Appearance.spacing.normal
    buttonRadius: Appearance.rounding.full
    colBackground: root.primary ? root.scheme.target.accent : root.scheme.target.element
    colBackgroundHover: root.primary ? root.scheme.target.accentHover : root.scheme.target.elementActive
    colRipple: root.primary ? root.scheme.target.accentActive : root.scheme.target.elementActive
    Accessible.name: root.label

    contentItem: StyledText {
        id: verb
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.primary ? root.scheme.onAccent : root.scheme.fg
        text: root.label
    }
}
