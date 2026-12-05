import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.koompi.launchpad
import Quickshell

// The logo at the bar's left end: it opens the apps card under itself, on its own screen, and closes it. Always there,
// whatever the AI policy; the assistant has Super+A and the island's Ask.
RippleButton {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    // the bar's own screen, read from the bar: the card opens there
    readonly property var barScreen: root.QsWindow.window?.screen ?? null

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
    toggled: GlobalStates.launchpadOpen && LaunchpadState.screen?.name === root.barScreen?.name

    onPressed: root.activate()
    // a click, and Enter or Down from the bar's keys (BarKeys)
    function activate(): void {
        LaunchpadState.toggle(root.barScreen);
    }

    BarKeyRing {
        z: 1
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
    }
}
