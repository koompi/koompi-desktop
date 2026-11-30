import QtQuick
import Quickshell
import qs

// A bar widget that is the resting face of an island page: the pointer resting on it opens the page. The
// widget keeps its own clicks; a passive handler here would see the press the widget takes and toggle twice.
Item {
    id: root

    required property string page
    default property alias content: slot.data

    implicitWidth: root.visible ? slot.childrenRect.width : 0
    implicitHeight: slot.childrenRect.height

    Item {
        id: slot
        anchors.fill: parent
    }

    HoverHandler {
        onHoveredChanged: GlobalStates.islandChipHovered(root.page, root.QsWindow.window?.screen ?? null, hovered)
    }
}
