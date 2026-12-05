import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import QtQuick

// A desk's outline and number, over its tiles so a window that fills the desk hides neither.
Rectangle {
    id: root
    required property int deskId
    property bool isNew: false
    property bool isActive: false
    // the keys are on this desk, which has no window (OverviewWidget): the shared ring stands round it
    property bool selected: false
    property Item keys: null
    readonly property alias ring: ring

    color: "transparent"
    radius: Appearance.rounding.normal
    border.width: isActive || isNew ? 2 : 1
    border.color: isActive ? ColorUtils.transparentize(Appearance.colors.colPrimary, 0.45) : ColorUtils.transparentize(Appearance.colors.colOutline, isNew ? 0.4 : 0.7)

    FocusRing {
        id: ring
        objectName: "overviewRing"
        control: root.keys ?? root
        active: root.selected && root.keys !== null
        anchors.margins: -4
        radius: root.radius + 4
    }

    Rectangle {
        anchors {
            top: parent.top
            left: parent.left
            margins: 8
        }
        width: Math.max(height, label.implicitWidth + 14)
        height: label.implicitHeight + 6
        radius: height / 2
        // the ring says where the keys are; the label is raised one step with it, never a green plate
        color: root.selected ? Appearance.colors.colSelected : Appearance.colors.colBackgroundSurfaceContainer
        StyledText {
            id: label
            anchors.centerIn: parent
            text: root.deskId
            font.weight: Font.DemiBold
            color: root.selected ? Appearance.colors.colOnSelected : Appearance.colors.colOnLayer1
        }
    }
}
