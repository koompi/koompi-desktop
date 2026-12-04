import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// a glyph that says what it does takes a name and no tip; a tip is for a glyph that could be misread
RippleButton {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string symbol
    property string tip
    property string name: root.tip
    property color colIcon: root.scheme.fg

    // its tip and plate follow the pointer whatever the platform theme says about hover
    hoverEnabled: true
    implicitWidth: implicitHeight
    implicitHeight: Appearance.font.pixelSize.larger + 2 * Appearance.spacing.small
    buttonRadius: Appearance.rounding.full
    colBackgroundHover: root.scheme.target.element
    colRipple: root.scheme.target.elementActive
    Accessible.name: root.name

    contentItem: MaterialSymbol {
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        iconSize: Appearance.font.pixelSize.larger
        color: root.colIcon
        text: root.symbol
    }

    IslandTip {
        text: root.tip
        extraVisibleCondition: root.tip.length > 0
    }
}
