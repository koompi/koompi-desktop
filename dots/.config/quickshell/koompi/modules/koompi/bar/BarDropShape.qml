import QtQuick
import QtQuick.Shapes
import qs.modules.common
import qs.modules.common.widgets

// What drops from the bar: at detach 0 the bar growing down, a square edge on the bar, a concave fillet each side and
// round far corners; at 1 a card in `floatFill` with `floatBorder` and a shadow. Every value between is a frame of the
// morph. The island, the global menu and the dock are all drawn by it.
// With `glass` it is drawn glass (BarGlass): the outline below is drawn white and hidden, the glass's cut, and the fill
// is the wallpaper behind it blurred under `drawn`; `glassAt` says where its top left is on the screen.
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
    property color floatFill: Appearance.colors.colLayer0
    property color floatBorder: Appearance.colors.colLayer0Border
    // detached, a shadow under the card; off for a float fill that is glass, which would show it through
    property bool shadow: true
    readonly property color drawn: root.detach >= 1 ? root.floatFill : root.mix(root.fill, root.floatFill, root.detach)
    readonly property Item body: card
    property bool glass: false
    property point glassAt: Qt.point(0, 0)
    property real glassSaturation: 0.4
    readonly property color ring: root.detach >= 1 ? root.floatBorder : root.mix(root.drawn, root.floatBorder, root.detach)

    readonly property real f: root.fillet * (1 - root.detach)
    readonly property real seam: root.glass && root.f > 0 ? 1 : 0
    readonly property real near: root.radius * root.detach
    // a Rectangle holds a corner to half its shorter side, and the tab's is rounder than half its height: attached, the
    // rectangle is drawn that much taller, out past the edge it hangs from, where the window cuts it
    readonly property real lift: root.detach > 0 ? 0 : Math.max(0, 2 * root.radius - root.bodyHeight)

    implicitWidth: root.bodyWidth + 2 * root.f
    implicitHeight: root.bodyHeight

    StyledRectangularShadow {
        target: bodyProxy
        visible: root.shadow && root.detach > 0
        opacity: root.detach
    }

    // the card's twin beside the shadow, which takes only a sibling: the card is in the outline, drawn or not
    Rectangle {
        id: bodyProxy
        x: card.x
        y: card.y
        width: card.width
        height: card.height
        radius: card.radius
        topLeftRadius: card.topLeftRadius
        topRightRadius: card.topRightRadius
        bottomLeftRadius: card.bottomLeftRadius
        bottomRightRadius: card.bottomRightRadius
        color: "transparent"
    }

    Item {
        id: outline
        // whole pixels, so the glass's layer is drawn one texel to a pixel
        width: Math.ceil(root.width)
        height: Math.ceil(root.height)
        visible: !root.glass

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
            color: root.glass ? "white" : root.drawn
            border.width: 1
            // attached the ring is the fill, so the edge on the bar has no line
            border.color: root.glass ? "white" : root.ring
        }

        Shape {
            anchors.fill: parent
            // opacity, not visible: shown again inside the hidden cut, Qt would not draw it again
            opacity: root.f > 0 ? 1 : 0
            preferredRendererType: Shape.CurveRenderer
            transform: Scale {
                origin.y: root.height / 2
                yScale: root.flipped ? -1 : 1
            }

            // drawn as the glass's cut they run a pixel into the card, so no seam of half coverage shows where they meet
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: root.glass ? "white" : root.drawn
                PathSvg {
                    path: `M 0 0 A ${root.f} ${root.f} 0 0 1 ${root.f} ${root.f} L ${root.f + root.seam} ${root.f} L ${root.f + root.seam} 0 Z`
                }
            }
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: root.glass ? "white" : root.drawn
                PathSvg {
                    path: `M ${root.width} 0 A ${root.f} ${root.f} 0 0 0 ${root.width - root.f} ${root.f} L ${root.width - root.f - root.seam} ${root.f} L ${root.width - root.f - root.seam} 0 Z`
                }
            }
        }
    }

    BarGlass {
        visible: root.glass
        width: outline.width
        height: outline.height
        mask: outline
        at: root.glassAt
        tint: root.drawn
        saturation: root.glassSaturation

        // detached, the card's ring over the tint, a pixel past the cut so only the cut makes its outer edge
        Rectangle {
            visible: root.detach > 0
            opacity: Math.min(1, root.detach)
            x: card.x - 1
            y: card.y - 1
            width: card.width + 2
            height: card.height + 2
            topLeftRadius: (root.flipped ? root.radius : root.near) + 1
            topRightRadius: (root.flipped ? root.radius : root.near) + 1
            bottomLeftRadius: (root.flipped ? root.near : root.radius) + 1
            bottomRightRadius: (root.flipped ? root.near : root.radius) + 1
            color: "transparent"
            border.width: 2
            border.color: root.floatBorder
        }
    }

    // mixed here, not by ColorUtils.mix, which rounds both ends to 8 bits and steps on the first frame
    function mix(from: color, to: color, p: real): color {
        const at = (a, b) => a + (b - a) * p;
        return Qt.rgba(at(from.r, to.r), at(from.g, to.g), at(from.b, to.b), at(from.a, to.a));
    }
}
