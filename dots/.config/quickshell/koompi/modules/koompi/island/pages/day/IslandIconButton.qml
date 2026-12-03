import QtQuick
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

RippleButton {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string symbol
    property string tip
    property color colIcon: root.scheme.fg

    implicitWidth: implicitHeight
    implicitHeight: Appearance.font.pixelSize.larger + 2 * Appearance.spacing.small
    buttonRadius: Appearance.rounding.full
    colBackgroundHover: root.scheme.target.element
    colRipple: root.scheme.target.elementActive
    Accessible.name: root.tip

    contentItem: MaterialSymbol {
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        iconSize: Appearance.font.pixelSize.larger
        color: root.colIcon
        text: root.symbol
    }

    StyledToolTip {
        text: root.tip
        extraVisibleCondition: root.tip.length > 0
    }
}
