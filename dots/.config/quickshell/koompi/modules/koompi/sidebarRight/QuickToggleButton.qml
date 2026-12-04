import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.koompi.controlCenter
import QtQuick
import Quickshell

GroupButton {
    id: button
    property string buttonIcon
    readonly property var scheme: button.QsWindow.window?.scheme ?? CcMetrics.theme
    // the icon goes to the accent with one eased number; the plate eases its own colour, so it takes the target
    property real lit: button.toggled ? 1 : 0
    Behavior on lit {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    baseWidth: 40
    baseHeight: 40
    clickedWidth: baseWidth + 20
    toggled: false
    buttonRadius: (altAction && toggled) ? Appearance?.rounding.normal : Math.min(baseHeight, baseWidth) / 2
    buttonRadiusPressed: Appearance?.rounding?.small
    colBackgroundHover: button.scheme.target.hover
    colBackgroundActive: button.scheme.target.pressed
    // lit, the icon sits on the group's own plate: one more plate under it takes the flipped accents under 3:1
    colBackgroundToggled: ColorUtils.transparentize(button.scheme.target.hover, 1)
    colBackgroundToggledHover: button.scheme.target.hover
    colBackgroundToggledActive: button.scheme.target.pressed
    colFocus: button.scheme.fg

    contentItem: MaterialSymbol {
        anchors.centerIn: parent
        iconSize: 22
        fill: button.lit
        color: ColorUtils.mix(button.scheme.accent, button.scheme.fg, button.lit)
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        text: buttonIcon
    }
}
