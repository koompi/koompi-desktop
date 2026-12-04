import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import Quickshell

RippleButton {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }

    property bool showPing: false

    property bool aiChatEnabled: Config.options.policies.ai !== 0
    visible: aiChatEnabled

    property real buttonPadding: 5
    // Padding alone leaves a 34px target on a 40px bar; floor it at bar height.
    implicitWidth: Math.max(Appearance.sizes.baseBarHeight, distroIcon.width + buttonPadding * 2)
    implicitHeight: Math.max(Appearance.sizes.baseBarHeight, distroIcon.height + buttonPadding * 2)
    // How far the icon sits inside the button box. The bar subtracts it so the
    // glyph, not the box, lines up with the clock at the other end.
    readonly property real iconInset: (implicitWidth - distroIcon.width) / 2
    buttonRadius: Appearance.rounding.full
    // RippleButton eases its background itself: it takes where the scheme goes, not its fade;
    // opening fades the plate in from a clear one of its own ink, not from the theme's clear hover
    colBackground: ColorUtils.transparentize(root.barScheme.target.elementActive, 1)
    colBackgroundHover: root.barScheme.target.hover
    colRipple: root.barScheme.pressed
    colBackgroundToggled: root.barScheme.target.elementActive
    colBackgroundToggledHover: root.barScheme.target.pressed
    colRippleToggled: root.barScheme.pressed
    toggled: GlobalStates.intelligenceOpen

    onPressed: {
        GlobalStates.intelligenceOpen = !GlobalStates.intelligenceOpen;
    }

    Connections {
        target: Ai
        function onResponseFinished() {
            // an answer read where it was asked, in the window or the island's Ask field, is not news
            if (GlobalStates.intelligenceOpen || GlobalStates.islandOpen) return;
            root.showPing = true;
        }
    }

    Connections {
        target: GlobalStates
        function onIntelligenceOpenChanged() {
            root.showPing = false;
        }
    }

    CustomIcon {
        id: distroIcon
        anchors.centerIn: parent
        // keep even: centerIn a 40px button halves the remainder, and an odd
        // size lands the glyph on a half pixel and softens the blade gaps
        width: 26
        height: 26
        source: Config.options.bar.topLeftIcon == 'distro' ? SystemInfo.distroIcon : `${Config.options.bar.topLeftIcon}-symbolic`
        colorize: true
        color: root.barScheme.fg

        Rectangle {
            opacity: root.showPing ? 1 : 0
            visible: opacity > 0
            anchors {
                bottom: parent.bottom
                right: parent.right
                bottomMargin: -2
                rightMargin: -2
            }
            implicitWidth: 8
            implicitHeight: 8
            radius: Appearance.rounding.full
            // news is on: the accent, ringed off the glyph it sits on as the bell's dot is
            color: root.barScheme.accent
            border.width: 1
            border.color: root.barScheme.worstCase

            Behavior on opacity {
                animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
            }
        }
    }
}
