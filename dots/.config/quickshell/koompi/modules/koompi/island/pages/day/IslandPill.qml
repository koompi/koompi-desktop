import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// kept with the day parts; the timer page imports it too. The primary is the denser plate and the heavier word,
// never the accent: a full accent plate shouts over the bar it hangs from
RippleButton {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string label
    property bool primary: false

    implicitHeight: verb.implicitHeight + 2 * Appearance.spacing.small
    implicitWidth: verb.implicitWidth + 2 * Appearance.spacing.normal
    buttonRadius: Appearance.rounding.full
    colBackground: root.primary ? root.scheme.target.elementActive : root.scheme.target.element
    colBackgroundHover: root.primary ? root.scheme.target.pressed : root.scheme.target.elementActive
    colRipple: root.scheme.target.pressed
    Accessible.name: root.label

    contentItem: StyledText {
        id: verb
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Appearance.font.pixelSize.smaller
        font.weight: root.primary ? Font.DemiBold : Font.Normal
        // the variable font's own weight axis outranks font.weight
        font.variableAxes: root.primary ? Appearance.font.variableAxes.title : Appearance.font.variableAxes.main
        color: root.scheme.fg
        text: root.label
    }
}
