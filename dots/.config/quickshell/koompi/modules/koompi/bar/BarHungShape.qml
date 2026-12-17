import QtQuick
import QtQuick.Shapes
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// The fill of a column that hangs from the bar at a screen's side edge, in its window's coordinates: the apps card and
// the right panel are both drawn by it. X runs in from the screen's edge the column hangs at: the left
// one, or the right one with `mirrored`, so one description draws both and the two are each other's mirror.
// Attached (detach 0) it is the bar's surface grown down: square on the bar and on the screen's edge, a concave fillet
// where its inner side leaves the bar and where its foot meets the edge, a round far corner. Detached (1) it is a card
// in `floatFill` with `floatBorder` and a shadow. `startX` and `endX` are the edges that show: while the column slides
// in, `startX` stays on the screen's edge, so the corner and the foot's fillet hold still and only the far side moves.
//
// Over the bar's hug corner it is square. Drawn glass (BarGlass) is opaque and the same glass the bar draws there, so a
// square corner over the hug reads as the bar itself; a round laid on the hug's round left a hairline of wallpaper
// along the shared arc (job V, 2026-12-05). Without drawn glass, in game mode, it takes only the round the hug leaves.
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
    // under a bottom bar: the same shape standing on the bar's upper edge
    property bool flipped: false
    // hanging at the screen's right edge
    property bool mirrored: false
    // the attached fill, the bar's own surface; detached it is the card's own
    property color fill: "transparent"
    property color floatFill: Appearance.colors.colLayer0
    property color floatBorder: Appearance.colors.colLayer0Border
    // detached, a shadow under the card; off for a float fill that is glass, which would show it through
    property bool shadow: true
    // drawn glass (BarGlass): the outline is its cut and the fill the wallpaper behind blurred under `drawn`; `glassAt`
    // is where this item's top left is on the screen
    property bool glass: false
    property point glassAt: Qt.point(0, 0)
    readonly property color drawn: root.detach >= 1 ? root.floatFill : root.detach <= 0 ? root.fill : root.mix(root.fill, root.floatFill, root.detach)

    readonly property real w: Math.max(0, root.endX - root.startX)
    readonly property real far: Math.min(root.radius, root.w / 2, root.bodyHeight / 2)
    readonly property real onHug: !root.glass && HyprlandModes.gameMode ? root.hug : 0
    readonly property real near: Math.min(root.mixed(root.onHug, root.radius), root.w, root.bodyHeight / 2)
    readonly property real tuck: Math.min(root.radius * root.detach, root.w / 2, root.bodyHeight / 2)
    readonly property real f: root.fillet * (1 - root.detach)
    // the foot's fillet waits for the straight run of the foot, the first frame or two of the slide
    readonly property real foot: Math.min(root.f, Math.max(0, root.w - root.far))
    readonly property real footY: root.topY + root.bodyHeight

    readonly property real seam: root.glass && root.f > 0 ? 1 : 0

    // the column's own mirror and flip about its middle, given to what is drawn in it, never to the glass: the
    // wallpaper behind is not mirrored
    readonly property matrix4x4 mirror: {
        const sx = root.mirrored ? -1 : 1, sy = root.flipped ? -1 : 1;
        return Qt.matrix4x4(sx, 0, 0, (1 - sx) * root.width / 2, 0, sy, 0, (1 - sy) * root.height / 2, 0, 0, 1, 0, 0, 0, 0, 1);
    }

    Item {
        anchors.fill: parent
        transform: Matrix4x4 {
            matrix: root.mirror
        }

        StyledRectangularShadow {
            target: shadowBox
            visible: root.shadow && root.detach > 0 && root.w > 0
            opacity: root.detach
        }
        Rectangle {
            id: shadowBox
            x: body.x
            y: body.y
            width: body.width
            height: body.height
            color: "transparent"
        }
    }

    // drawn glass, this is its cut: white and hidden
    Item {
        id: outline
        // whole pixels, so the glass's layer is drawn one texel to a pixel
        width: Math.ceil(root.width)
        height: Math.ceil(root.height)
        visible: !root.glass

        Item {
            anchors.fill: parent
            transform: Matrix4x4 {
                matrix: root.mirror
            }

            Rectangle {
                id: body
                x: root.startX
                y: root.topY
                width: root.w
                height: root.bodyHeight
                // opacity, not visible: shown again inside the hidden cut, Qt would not draw it again
                opacity: root.w > 0 && root.bodyHeight > 0 ? 1 : 0
                topLeftRadius: root.near
                topRightRadius: root.tuck
                bottomRightRadius: root.far
                bottomLeftRadius: root.tuck
                color: root.glass ? "white" : root.drawn
                border.width: 1
                // attached the ring is the fill, so the edge on the bar has no line
                border.color: root.glass ? "white" : root.detach >= 1 ? root.floatBorder : root.detach <= 0 ? root.drawn : root.mix(root.drawn, root.floatBorder, root.detach)
            }

            Shape {
                anchors.fill: parent
                opacity: root.f > 0 && root.w > 0 && root.bodyHeight > 0 ? 1 : 0
                preferredRendererType: Shape.CurveRenderer

                // where the far side leaves the bar; drawn as the glass's cut, both fillets run a pixel into the body,
                // so no seam of half coverage shows where they meet it
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: root.glass ? "white" : root.drawn
                    PathSvg {
                        path: `M ${root.endX + root.f} ${root.topY} A ${root.f} ${root.f} 0 0 0 ${root.endX} ${root.topY + root.f} L ${root.endX - root.seam} ${root.topY + root.f} L ${root.endX - root.seam} ${root.topY} Z`
                    }
                }
                // where the foot meets the screen's edge
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: root.glass ? "white" : root.drawn
                    PathSvg {
                        path: `M ${root.startX} ${root.footY - root.seam} L ${root.startX + root.foot} ${root.footY - root.seam} L ${root.startX + root.foot} ${root.footY} A ${root.foot} ${root.foot} 0 0 0 ${root.startX} ${root.footY + root.foot} Z`
                    }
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

        // detached, the card's ring over the tint, a pixel past the cut so only the cut makes its outer edge
        Item {
            anchors.fill: parent
            transform: Matrix4x4 {
                matrix: root.mirror
            }
            visible: root.detach > 0

            Rectangle {
                opacity: Math.min(1, root.detach)
                x: body.x - 1
                y: body.y - 1
                width: body.width + 2
                height: body.height + 2
                topLeftRadius: body.topLeftRadius > 0 ? body.topLeftRadius + 1 : 0
                topRightRadius: body.topRightRadius > 0 ? body.topRightRadius + 1 : 0
                bottomRightRadius: body.bottomRightRadius > 0 ? body.bottomRightRadius + 1 : 0
                bottomLeftRadius: body.bottomLeftRadius > 0 ? body.bottomLeftRadius + 1 : 0
                color: "transparent"
                border.width: 2
                border.color: root.floatBorder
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
