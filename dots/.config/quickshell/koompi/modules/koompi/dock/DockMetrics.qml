pragma Singleton
import QtQuick
import Quickshell
import qs.modules.common
import qs.modules.koompi.island

// The dock's sizes, at scale 1. It is the island's material and shape at the bottom edge, so its padding, fillets and
// corners are the island's.
Singleton {
    id: root

    // the tab at rest: as wide as the founder's picture, a short bump with only the grip in it (the founder,
    // 2026-12-20: half the 28 it was), and each side one curve, the fillet on the screen's edge running into the round
    // far corner, as the island's tab
    readonly property real tabWidth: 200
    readonly property real tabHeight: 14
    readonly property real tabFillet: IslandMetrics.tabFillet
    readonly property real tabRadius: root.tabHeight - root.tabFillet
    // its click and hover target: its width, and 24 px tall from the edge, the least a pointer target is (WCAG 2.5.8),
    // as the island's tab
    readonly property real tabTarget: Math.max(root.tabHeight, 24)
    // over a window it sinks to the grip's own height and a pixel either side, inside the gap windows keep
    readonly property real sliverHeight: root.gripHeight + 2
    // the grip, a phone's home indicator: says "pull me up" and nothing else
    readonly property real gripWidth: 40
    readonly property real gripHeight: 4
    // the pointer target at rest, from the screen's edge up: the tab, or over a window the sliver, which is too thin to
    // find; at the edge the pointer cannot pass it
    readonly property real sliverTarget: root.sliverHeight + 2

    // open: one row of icons on the island's padding, the same step between them
    readonly property real icon: 48
    readonly property real pad: IslandMetrics.padding
    readonly property real gap: IslandMetrics.padding
    readonly property real cardHeight: root.icon + 2 * root.pad
    readonly property real radius: Appearance.rounding.large
    readonly property real fillet: IslandMetrics.fillet
    // the line between the kept apps and the others, and the room it takes in the row
    readonly property real dividerWidth: 1
    readonly property real dividerSlot: root.dividerWidth + root.gap
    // a running app's mark under its icon; the focused app's is longer, so it does not rest on colour alone
    readonly property real dot: 4
    readonly property real focusedDot: 12

    // the pointer's icon grows to this, its neighbours less, up out of the row: 64 px, a size the icon plates are drawn
    // at, so the grown icon is not resampled
    readonly property real magnify: 64 / 48
    // with Reduce Motion it does not grow: it lifts this far
    readonly property real lift: 4
    // the name above the icon under the pointer
    readonly property real labelHeight: 24
    readonly property real labelGap: Appearance.spacing.small
    // the room above the row the window keeps for the grown icon and its name, or for the menu
    readonly property real menuRoom: 2 * 30 + 9 + 2 * Appearance.spacing.small + root.labelGap
    readonly property real headroom: Math.max(root.icon * (root.magnify - 1) + root.labelGap + root.labelHeight, root.menuRoom) + root.labelGap
    readonly property real windowHeight: Math.ceil(root.cardHeight + root.headroom)
}
