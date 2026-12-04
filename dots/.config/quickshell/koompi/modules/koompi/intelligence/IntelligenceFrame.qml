import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// Where the card sits: centred in the area the bar leaves, a gap from every edge, never bigger than a
// conversation needs. Its children are the card's content.
Item {
    id: root
    property real progress: 1
    default property alias content: card.data
    readonly property Item cardItem: card

    readonly property real maxCardWidth: 1040
    readonly property real maxCardHeight: 820
    // the card's margin from the screen's edges and from the bar
    readonly property real gap: Appearance.sizes.elevationMargin * 2
    readonly property bool barVertical: Config.options.bar.vertical
    readonly property bool barFar: Config.options.bar.bottom
    readonly property real barSize: root.barVertical ? Appearance.sizes.verticalBarWidth : Appearance.sizes.barHeight

    Item {
        id: area
        anchors {
            fill: parent
            topMargin: root.gap + (!root.barVertical && !root.barFar ? root.barSize : 0)
            bottomMargin: root.gap + (!root.barVertical && root.barFar ? root.barSize : 0)
            leftMargin: root.gap + (root.barVertical && !root.barFar ? root.barSize : 0)
            rightMargin: root.gap + (root.barVertical && root.barFar ? root.barSize : 0)
        }
    }

    Item {
        id: cardBox
        objectName: "intelligenceCardBox"
        x: area.x + (area.width - width) / 2
        y: area.y + (area.height - height) / 2
        width: Math.min(area.width, root.maxCardWidth)
        height: Math.min(area.height, root.maxCardHeight)
        opacity: root.progress
        // the card grows from 0.96 as it fades in; with Reduce Motion it only fades
        scale: Appearance.reduceMotion ? 1 : 0.96 + 0.04 * root.progress

        StyledRectangularShadow {
            target: card
        }

        Rectangle {
            id: card
            objectName: "intelligenceCard"
            anchors.fill: parent
            radius: Appearance.rounding.windowRounding
            color: Appearance.colors.colLayer0
            border.width: 1
            border.color: Appearance.colors.colLayer0Border
            clip: true

            // a click on the card that nothing in it takes stays here, not on the scrim under it
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
            }
        }
    }
}
