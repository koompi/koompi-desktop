import QtQuick
import QtQuick.Shapes
import qs.modules.common
import qs.modules.common.widgets

// Attached: a square top joined to the bar, a concave fillet each side, round lower corners. Detached: a
// card. The size is the body's; attached, the fillets reach `fillet` past each side.
Item {
    id: root

    property real bodyWidth: 0
    property real bodyHeight: 0
    property real radius: Appearance.rounding.large
    property real fillet: 0
    property bool attached: true
    property bool flipped: false

    readonly property real r: Math.max(0, Math.min(root.radius, root.bodyWidth / 2, root.bodyHeight - root.fillet))
    readonly property real f: root.fillet
    readonly property real w: root.bodyWidth
    readonly property real h: root.bodyHeight
    // the outline less its top edge, which is the bar's
    readonly property string edge: `M 0 0 A ${f} ${f} 0 0 1 ${f} ${f} L ${f} ${h - r} A ${r} ${r} 0 0 0 ${f + r} ${h}`
        + ` L ${f + w - r} ${h} A ${r} ${r} 0 0 0 ${f + w} ${h - r} L ${f + w} ${f} A ${f} ${f} 0 0 1 ${2 * f + w} 0`

    implicitWidth: root.attached ? root.bodyWidth + 2 * root.fillet : root.bodyWidth
    implicitHeight: root.bodyHeight

    Shape {
        anchors.fill: parent
        visible: root.attached
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            origin.y: root.height / 2
            yScale: root.flipped ? -1 : 1
        }

        ShapePath {
            strokeWidth: 0
            strokeColor: "transparent"
            fillColor: Appearance.colors.colLayer0
            PathSvg {
                path: `${root.edge} Z`
            }
        }
        ShapePath {
            strokeWidth: 1
            strokeColor: Appearance.colors.colLayer0Border
            fillColor: "transparent"
            PathSvg {
                path: root.edge
            }
        }
    }

    StyledRectangularShadow {
        target: card
        visible: !root.attached
    }

    Rectangle {
        id: card
        anchors.fill: parent
        visible: !root.attached
        radius: root.radius
        color: Appearance.colors.colLayer0
        border.width: 1
        border.color: Appearance.colors.colLayer0Border
    }
}
