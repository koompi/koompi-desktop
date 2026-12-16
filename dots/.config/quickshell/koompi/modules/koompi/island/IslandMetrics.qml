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
    // dictation's level is a glance at the mic, not a value to read: half the peek's bar, so the words get the room
    readonly property real dictationLevelWidth: root.peekBarWidth / 2
    // how long a dictation's last word stays, in written ms from when it is said: the confirmation is brief, an error is
    // read
    readonly property var dictationLast: ({
            "done": 1200,
            "no_speech": 1600,
            "error": 6000
        })

    readonly property real fillet: Appearance.rounding.small
    readonly property real padding: Appearance.spacing.normal
    // a card on a page (the cover, a Day tile): the open island's corner less its padding, so the curves share a centre
    readonly property real cardRadius: Appearance.rounding.large - root.padding

    // a page's mark in the page row: its glyph on a pill as wide as a pointer target
    readonly property real markIcon: Appearance.font.pixelSize.normal
    readonly property real markHeight: root.markIcon + 2 * Appearance.spacing.small
    readonly property real markWidth: root.markIcon + 2 * Appearance.spacing.normal

    // Ask's and Translate's one line, and the most either page grows to before its text scrolls
    readonly property real fieldHeight: 48
    readonly property real textCap: 420

    // the timer's two faces share one shape, a ring and a column beside it, so switching faces moves nothing
    readonly property real timerRing: Appearance.font.pixelSize.normal * 8
    readonly property real timerColumn: Appearance.font.pixelSize.normal * 12

    // the tab, the island at rest, in the open island's shape at its own scale: the bar let down, a concave fillet
    // each side where it meets the bar (half the island's) and below it a corner as round as the height leaves, so the
    // side is one curve and the foot is round. Its unit is the smaller text step made odd, so the tab's middle falls on
    // a pixel column: a quarter of it above and below, and four wide, so it is a pointer's width
    readonly property real tabUnit: Appearance.font.pixelSize.smaller % 2 ? Appearance.font.pixelSize.smaller : Appearance.font.pixelSize.smaller - 1
    readonly property real tabHeight: root.tabUnit + 2 * Math.round(root.tabUnit / 4)
    readonly property real tabWidth: 4 * root.tabUnit + 1
    readonly property real tabFillet: Math.round(root.fillet / 2)
    readonly property real tabRadius: root.tabHeight - root.tabFillet
    // its glyph, a chevron that says it comes down, as tall as the tab less a row
    readonly property string tabIcon: "keyboard_arrow_down"
    readonly property real tabGlyph: root.tabHeight - 1
    // the tab's click and hover target: its width, and 24 px tall from the bar's edge, the least a pointer target is
    // (WCAG 2.5.8); the drawn tab is 17
    readonly property real tabTarget: Math.max(root.tabHeight, 24)

    // the theme's colours, for a part whose window has no scheme
    readonly property IslandScheme theme: IslandScheme {}
}
