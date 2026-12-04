import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick

/**
 * Material 3 dialog button. See https://m3.material.io/components/dialogs/overview
 */
RippleButton {
    id: root

    property string buttonText
    // a BarScheme to paint with (the right panel): its text colour, not the accent; null keeps the theme's colours
    property var scheme: null
    padding: 14
    implicitHeight: 36
    implicitWidth: buttonTextWidget.implicitWidth + padding * 2
    buttonRadius: Appearance?.rounding.full ?? 9999

    property color colEnabled: root.scheme ? root.scheme.target.fg : Appearance?.colors.colPrimary ?? "#65558F"
    property color colDisabled: root.scheme ? root.scheme.target.inactive : Appearance?.m3colors.m3outline ?? "#8D8C96"
    colBackground: root.scheme ? "transparent" : ColorUtils.transparentize(Appearance.colors.colLayer3)
    colBackgroundHover: root.scheme ? root.scheme.target.element : Appearance.colors.colLayer3Hover
    colRipple: root.scheme ? root.scheme.target.elementActive : Appearance.colors.colLayer3Active
    property alias colText: buttonTextWidget.color

    Rectangle {
        anchors.fill: parent
        visible: !!root.scheme && root.activeFocus && root.Window.active
        radius: root.buttonEffectiveRadius
        color: "transparent"
        border.width: 2
        border.color: root.scheme?.fg ?? "transparent"
    }

    contentItem: StyledText {
        id: buttonTextWidget
        anchors.fill: parent
        anchors.leftMargin: root.padding
        anchors.rightMargin: root.padding
        text: buttonText
        horizontalAlignment: Text.AlignHCenter
        font.pixelSize: Appearance?.font.pixelSize.small ?? 12
        color: root.enabled ? root.colEnabled : root.colDisabled

        Behavior on color {
            animation: Appearance.animation.elementMoveFast.colorAnimation.createObject(this)
        }
    }

}
