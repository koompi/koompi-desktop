import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import QtQuick

RippleButton {
    id: root
    property bool active: false
    // a BarScheme to paint with; null keeps the theme's colours
    property var scheme: null

    horizontalPadding: Appearance.rounding.large
    verticalPadding: 12

    clip: true
    pointingHandCursor: !active    
    implicitWidth: contentItem.implicitWidth + horizontalPadding * 2
    implicitHeight: contentItem.implicitHeight + verticalPadding * 2
    Behavior on implicitHeight {
        animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
    }

    colBackground: root.scheme ? "transparent" : ColorUtils.transparentize(Appearance.colors.colLayer3)
    colBackgroundHover: active ? colBackground : root.scheme ? root.scheme.target.element : Appearance.colors.colLayer3Hover
    colRipple: root.scheme ? root.scheme.target.elementActive : Appearance.colors.colLayer3Active
    buttonRadius: 0

    Rectangle {
        anchors.fill: parent
        visible: !!root.scheme && root.activeFocus && root.Window.active
        color: "transparent"
        border.width: 2
        border.color: root.scheme?.fg ?? "transparent"
    }
}
