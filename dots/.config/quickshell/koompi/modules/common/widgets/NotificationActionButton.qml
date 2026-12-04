import qs.modules.common
import qs.services
import QtQuick
import Quickshell.Services.Notifications

RippleButton {
    id: button
    property string buttonText
    property string urgency
    // a BarScheme to paint with; null keeps the theme's colours
    property var scheme: null
    readonly property bool critical: button.urgency == NotificationUrgency.Critical

    implicitHeight: 34
    leftPadding: 15
    rightPadding: 15
    buttonRadius: Appearance.rounding.small
    colBackground: button.scheme ? (button.critical ? button.scheme.target.elementActive : button.scheme.target.element)
        : button.critical ? Appearance.colors.colSecondaryContainer : Appearance.colors.colLayer4
    colBackgroundHover: button.scheme ? button.scheme.target.elementActive
        : button.critical ? Appearance.colors.colSecondaryContainerHover : Appearance.colors.colLayer4Hover
    colRipple: button.scheme ? button.scheme.target.elementActive
        : button.critical ? Appearance.colors.colSecondaryContainerActive : Appearance.colors.colLayer4Active
    // the colour of what the button holds, its text or its glyph
    readonly property color colContent: button.scheme ? button.scheme.fg
        : button.critical ? Appearance.m3colors.m3onSurfaceVariant : Appearance.m3colors.m3onSurface

    Rectangle {
        anchors.fill: parent
        visible: !!button.scheme && button.activeFocus && button.Window.active
        radius: button.buttonRadius
        color: "transparent"
        border.width: 2
        border.color: button.scheme?.fg ?? "transparent"
    }

    contentItem: StyledText {
        horizontalAlignment: Text.AlignHCenter
        text: buttonText
        color: button.colContent
    }
}