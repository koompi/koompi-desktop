pragma ComponentBehavior: Bound

import qs.modules.common
import qs.services
import QtQuick
import QtQuick.Layouts

// Three things to ask a new conversation, each sent as it reads.
ColumnLayout {
    id: root
    // the width a starter may take, handed in: bound to this layout's own width it folds the layout to nothing
    property real room: 0
    signal chosen(string text)

    spacing: Appearance.spacing.small

    Repeater {
        // each must finish on the local model with no network; a turn's words pick its tools, and
        // "How full is my disk?" alone was offered the agent, which leaves the machine: df gets the shell
        model: [
            Translation.tr("What can you do on this computer?"),
            Translation.tr("Run df -h and tell me how full my disk is"),
            Translation.tr("Which apps are open?")
        ]

        PlateButton {
            id: starter
            required property string modelData
            objectName: "starter"
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: root.room
            buttonText: starter.modelData
            onClicked: root.chosen(starter.modelData)
        }
    }
}
