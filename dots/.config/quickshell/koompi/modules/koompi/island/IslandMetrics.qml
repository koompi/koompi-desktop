pragma Singleton
import QtQuick
import Quickshell
import qs.modules.common

// what only the island uses; Appearance.qml is at its length cap
Singleton {
    id: root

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

    // a page's mark in the page row: its glyph on a pill as wide as a pointer target
    readonly property real markIcon: Appearance.font.pixelSize.normal
    readonly property real markHeight: root.markIcon + 2 * Appearance.spacing.small
    readonly property real markWidth: root.markIcon + 2 * Appearance.spacing.normal

    // the timer's two faces share one shape, a ring and a column beside it, so switching faces moves nothing
    readonly property real timerRing: Appearance.font.pixelSize.normal * 8
    readonly property real timerColumn: Appearance.font.pixelSize.normal * 12

    // the tab, the island at rest: the star whole at the smaller text step, made odd so its cross falls on a pixel
    // column and row; a quarter of it above and below, and four stars wide, so it is a pointer's width
    readonly property real tabStar: Appearance.font.pixelSize.smaller % 2 ? Appearance.font.pixelSize.smaller : Appearance.font.pixelSize.smaller - 1
    readonly property real tabHeight: root.tabStar + 2 * Math.round(root.tabStar / 4)
    readonly property real tabWidth: 4 * root.tabStar + 1
    readonly property real tabRadius: Appearance.rounding.verysmall
    // the tab's click and hover target: its width, and 24 px tall from the bar's edge, the least a pointer target is
    // (WCAG 2.5.8); the drawn tab is 17
    readonly property real tabTarget: Math.max(root.tabHeight, 24)

    // the theme's colours, for a part whose window has no scheme
    readonly property IslandScheme theme: IslandScheme {}
}
