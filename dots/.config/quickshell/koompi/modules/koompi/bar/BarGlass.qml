import QtQuick
import Qt5Compat.GraphicalEffects
import Quickshell
import qs.services
import qs.modules.common

// Glass the shell draws itself: the wallpaper behind this item, blurred (BarGlassBackdrop), under `tint`, cut to `mask`
// by its antialiased coverage, so an edge pixel is that much glass over whatever is behind and a round edge ramps.
// Hyprland blurs none of these layers (rules.lua): it put its blur under a pixel or not, a whole pixel at a time from
// a cutoff, and a round edge's pixels lit up into a bright, stepped rim over a dark window.
// `mask` is drawn in any opaque colour, this item's size and in its place, and may be hidden; `at` is where this item's
// top left is on its window's screen. What is put in it (a card's ring) is drawn over the tint, inside the cut.
Item {
    id: root
    objectName: "barGlass"

    property Item mask: null
    property var screen: root.QsWindow.window?.screen ?? null
    property point at: Qt.point(0, 0)
    property color tint: "transparent"
    // the backdrop's boost (BarGlassBackdrop)
    property real saturation: 0.4
    // where no picture can be drawn: the tint made opaque, the tone's solid glass (BarScheme.glass) on its own fade
    readonly property color fallback: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 1)
    default property alias content: over.data

    // a tint that fades from nothing (a bar with no background) brings the glass in with it
    opacity: Math.min(1, root.tint.a / 0.2)
    layer.enabled: root.visible && root.mask !== null
    layer.effect: OpacityMask {
        maskSource: root.mask
    }

    BarGlassBackdrop {
        screen: root.screen
        fallback: root.fallback
        saturation: root.saturation
        x: -root.at.x
        y: -root.at.y
        // an opaque tint hides it all
        visible: root.tint.a < 1
    }

    Rectangle {
        anchors.fill: parent
        color: root.tint
    }

    Item {
        id: over
        anchors.fill: parent
    }
}
