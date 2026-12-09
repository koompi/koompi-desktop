pragma ComponentBehavior: Bound

import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick

// the clipboard scope's foot, where the emoji scope names its emoji: what Enter and Shift+Enter do
Item {
    id: root

    required property var scheme
    readonly property var keys: [
        {
            "caps": ["Enter"],
            "word": Translation.tr("Paste")
        },
        {
            "caps": ["Shift", "Enter"],
            "word": Translation.tr("Copy")
        }
    ]
    readonly property string said: root.keys.map(pair => `${pair.caps.join("+")} ${pair.word}`).join(", ")

    implicitHeight: line.implicitHeight + Appearance.spacing.normal

    Row {
        id: line
        anchors.centerIn: parent
        spacing: Appearance.spacing.large

        Repeater {
            model: root.keys

            delegate: Row {
                id: pair
                required property var modelData
                spacing: Appearance.spacing.small

                Repeater {
                    model: pair.modelData.caps

                    delegate: KeyboardKey {
                        required property string modelData
                        anchors.verticalCenter: parent?.verticalCenter
                        key: modelData
                        pixelSize: Appearance.font.pixelSize.smaller
                        borderColor: root.scheme.subtext
                        // the element tint is see-through, and the border under it drowns the word
                        keyColor: root.scheme.worstCase
                        textColor: root.scheme.fg
                    }
                }
                StyledText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: pair.modelData.word
                    color: root.scheme.subtext
                    font.pixelSize: Appearance.font.pixelSize.smaller
                }
            }
        }
    }
}
