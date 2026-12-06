import qs.modules.common
import QtQuick

Item {
    default property alias content: holder.data
    // what its page asks for, padding in
    implicitHeight: (holder.children[0]?.implicitHeight ?? 0) + 2 * Appearance.spacing.normal

    Item {
        id: holder
        anchors {
            fill: parent
            margins: Appearance.spacing.normal
        }
    }
}
