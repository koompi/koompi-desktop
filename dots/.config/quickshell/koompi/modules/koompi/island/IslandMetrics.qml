pragma Singleton
import QtQuick
import Quickshell
import qs.modules.common

// what only the island uses; Appearance.qml is at its length cap
Singleton {
    // written numbers, never ladder steps: reduce motion zeroes the ladder, and a pointer still has to rest
    readonly property int hoverDwell: 250
    readonly property int leaveGrace: 300

    // one icon and one line of text
    readonly property real peekHeight: 36
    readonly property real peekMinWidth: Appearance.sizes.osdWidth
    // a peek is a glance: past two OSD widths the line elides
    readonly property real peekMaxWidth: Appearance.sizes.osdWidth * 2
    readonly property real peekBarWidth: Appearance.sizes.osdWidth / 2

    readonly property real fillet: Appearance.rounding.small
    readonly property real padding: Appearance.spacing.normal

    // the dot is drawn small; its button is a pointer-sized target
    readonly property real dot: 6
    readonly property real dotBar: 16
    readonly property real dotTarget: 20

    // the theme's colours, for a part whose window has no scheme
    readonly property IslandScheme theme: IslandScheme {}
}
