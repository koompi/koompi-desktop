import QtQuick
import QtQuick.Shapes
import qs.modules.common
import qs.modules.common.widgets

// The card's fill, in its window's coordinates. Attached (detach 0) it is the bar's surface grown down at the screen's
// left edge: square on the bar and on the edge, a concave fillet where its right side meets the bar and where its foot
// meets the edge, a round far corner. Over the bar's hug corner it takes only the round the hug leaves, so bar and card
// read as one square corner and no pixel there is drawn twice. Detached (1) it is the theme's card, border and shadow
// in. `startX` and `endX` are the edges that show: while the card slides in, `startX` stays on the screen's edge, so the
// round and the foot's fillet hold still and only the far side moves. The pieces are drawn opaque and made see-through
// together, so where they meet nothing is drawn twice or left out.
Item {
    id: root

    property real startX: 0
    property real endX: 0
    property real topY: 0
    property real bodyHeight: 0
    property real radius: Appearance.rounding.large
    // the bar's hug corner, 0 with square corners
    property real hug: 0
    property real fillet: 0
    property real detach: 0
    property bool flipped: false
    // the attached fill, the bar's own surface; detached it is the card's own
    property color fill: "transparent"
    readonly property color drawn: root.detach >= 1 ? Appearance.colors.colLayer0 : root.mix(root.fill, Appearance.colors.colLayer0, root.detach)
    readonly property color solid: Qt.rgba(root.drawn.r, root.drawn.g, root.drawn.b, 1)

    readonly property real w: Math.max(0, root.endX - root.startX)
    readonly property real far: Math.min(root.radius, root.w / 2, root.bodyHeight / 2)
    readonly property real near: Math.min(root.mixed(root.hug, root.radius), root.w, root.bodyHeight / 2)
    readonly property real tuck: Math.min(root.radius * root.detach, root.w / 2)
    readonly property real f: root.fillet * (1 - root.detach)
    // the foot's fillet waits for the straight run of the card's foot, the first frame or two of the slide
    readonly property real foot: Math.min(root.f, Math.max(0, root.w - root.far))
    readonly property real footY: root.topY + root.bodyHeight
    // The bar's hug and the card's round are one arc, and two soft edges laid on one arc let a hairline of the wallpaper
    // through: both are see-through and each covers about half of the arc's pixels. So the card reaches past the arc by
    // what makes the two add up to the bar's own cover at the arc's middle, 0.37 px for the solid bar's 0.85 and 0.1 for
    // a glass tint of 0.35. The hug is Bar.qml's, drawn whatever lies over it.
    readonly property real seal: root.near > 1 && root.w >= 2 * root.near
        ? 0.25 * root.drawn.a / (1 - 0.5 * root.drawn.a) * (1 - root.detach) : 0
    readonly property real sealX: root.startX + root.near
    readonly property real sealY: root.topY + root.near
    readonly property real sealOut: root.near + root.seal
    readonly property real sealRun: Math.sqrt(Math.max(0, root.sealOut * root.sealOut - root.near * root.near))

    transform: Scale {
        origin.y: root.height / 2
        yScale: root.flipped ? -1 : 1
    }

    Item {
        id: paint
        anchors.fill: parent
        opacity: root.drawn.a
        layer.enabled: root.drawn.a < 1

        StyledRectangularShadow {
            target: body
            visible: root.detach > 0 && root.w > 0
            opacity: root.detach
        }

        Rectangle {
            id: body
            x: root.startX
            y: root.topY
            width: root.w
            height: root.bodyHeight
            visible: root.w > 0
            topLeftRadius: root.near
            topRightRadius: root.tuck
            bottomRightRadius: root.far
            bottomLeftRadius: root.tuck
            color: root.solid
            border.width: 1
            // attached the ring is the fill, so the edge on the bar has no line
            border.color: root.detach >= 1 ? Appearance.colors.colLayer0Border : root.mix(root.solid, Appearance.colors.colLayer0Border, root.detach)
        }

        Shape {
            anchors.fill: parent
            visible: root.w > 0 && (root.f > 0 || root.seal > 0)
            preferredRendererType: Shape.CurveRenderer

            // where the far side meets the bar
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: root.f > 0 ? root.solid : "transparent"
                PathSvg {
                    path: `M ${root.endX + root.f} ${root.topY} A ${root.f} ${root.f} 0 0 0 ${root.endX} ${root.topY + root.f} L ${root.endX} ${root.topY} Z`
                }
            }
            // where the foot meets the screen's edge
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: root.f > 0 ? root.solid : "transparent"
                PathSvg {
                    path: `M ${root.startX} ${root.footY} L ${root.startX + root.foot} ${root.footY} A ${root.foot} ${root.foot} 0 0 0 ${root.startX} ${root.footY + root.foot} Z`
                }
            }
            // the round's ring over the bar's hug, from a pixel inside the arc to `seal` past it
            ShapePath {
                strokeWidth: 0
                strokeColor: "transparent"
                fillColor: root.seal > 0 ? root.solid : "transparent"
                PathSvg {
                    path: `M ${root.startX + 1} ${root.sealY} A ${root.near - 1} ${root.near - 1} 0 0 1 ${root.sealX} ${root.topY + 1} L ${root.sealX} ${root.topY} L ${root.sealX - root.sealRun} ${root.topY} A ${root.sealOut} ${root.sealOut} 0 0 0 ${root.startX} ${root.sealY - root.sealRun} L ${root.startX} ${root.sealY} Z`
                }
            }
        }
    }

    function mixed(a: real, b: real): real {
        return a + (b - a) * root.detach;
    }

    // mixed here, not by ColorUtils.mix, which rounds both ends to 8 bits and steps on the first frame
    function mix(from: color, to: color, p: real): color {
        const at = (a, b) => a + (b - a) * p;
        return Qt.rgba(at(from.r, to.r), at(from.g, to.g), at(from.b, to.b), at(from.a, to.a));
    }
}
