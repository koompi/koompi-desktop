import QtQuick
import qs.modules.common
import qs.modules.common.widgets

RippleButton {
    id: root

    property string symbol
    property string tip
    property color colIcon: Appearance.colors.colOnLayer0

    implicitWidth: implicitHeight
    implicitHeight: Appearance.font.pixelSize.larger + 2 * Appearance.spacing.small
    buttonRadius: Appearance.rounding.full
    colBackgroundHover: Appearance.colors.colBarElementBackground
    colRipple: Appearance.colors.colBarElementBackgroundActive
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
