import QtQuick
import QtQuick.Shapes
import qs.modules.common
import qs.modules.common.widgets

// One shape for both: at detach 0 the bar growing down, a square edge on the bar, a concave fillet each side and
// round far corners; at 1 the theme's card, its border and shadow in. Every value between is a frame of the morph.
Item {
    id: root

    property real bodyWidth: 0
    property real bodyHeight: 0
    property real radius: Appearance.rounding.large
    property real fillet: 0
    property real detach: 0
    property bool flipped: false
    // the attached fill, the bar's cut; detached it is the card's own
    property color fill: "transparent"
    readonly property color drawn: root.detach >= 1 ? Appearance.colors.colLayer0 : root.mix(root.fill, Appearance.colors.colLayer0, root.detach)
    readonly property Item body: card

    readonly property real f: root.fillet * (1 - root.detach)
    readonly property real near: root.radius * root.detach
    // a Rectangle holds a corner to half its shorter side, and the tab's is rounder than half its height: attached, the
    // rectangle is drawn that much taller, out past the edge it hangs from, where the window cuts it
    readonly property real lift: root.detach > 0 ? 0 : Math.max(0, 2 * root.radius - root.bodyHeight)

    implicitWidth: root.bodyWidth + 2 * root.f
    implicitHeight: root.bodyHeight

    StyledRectangularShadow {
        target: card
        visible: root.detach > 0
        opacity: root.detach
    }

    Rectangle {
        id: card
        x: root.f
        y: root.flipped ? 0 : -root.lift
        width: root.bodyWidth
        height: root.bodyHeight + root.lift
        radius: root.radius
        // detached it is today's card exactly: one radius, no corner of its own
        topLeftRadius: root.detach >= 1 ? undefined : root.flipped ? root.radius : root.near
        topRightRadius: root.detach >= 1 ? undefined : root.flipped ? root.radius : root.near
        bottomLeftRadius: root.detach >= 1 ? undefined : root.flipped ? root.near : root.radius
        bottomRightRadius: root.detach >= 1 ? undefined : root.flipped ? root.near : root.radius
        color: root.drawn
        border.width: 1
        // attached the ring is the fill, so the edge on the bar has no line
        border.color: root.detach >= 1 ? Appearance.colors.colLayer0Border : root.mix(root.drawn, Appearance.colors.colLayer0Border, root.detach)
    }

    Shape {
        anchors.fill: parent
        visible: root.f > 0
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.y: root.height / 2
            yScale: root.flipped ? -1 : 1
        }

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.drawn
            PathSvg {
                path: `M 0 0 A ${root.f} ${root.f} 0 0 1 ${root.f} ${root.f} L ${root.f} 0 Z`
            }
        }
        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: root.drawn
            PathSvg {
                path: `M ${root.width} 0 A ${root.f} ${root.f} 0 0 0 ${root.width - root.f} ${root.f} L ${root.width - root.f} 0 Z`
            }
        }
    }

    // mixed here, not by ColorUtils.mix, which rounds both ends to 8 bits and steps on the first frame
    function mix(from: color, to: color, p: real): color {
        const at = (a, b) => a + (b - a) * p;
        return Qt.rgba(at(from.r, to.r), at(from.g, to.g), at(from.b, to.b), at(from.a, to.a));
    }
}
