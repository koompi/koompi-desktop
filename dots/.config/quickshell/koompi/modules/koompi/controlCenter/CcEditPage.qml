import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: root
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    spacing: Appearance.spacing.small

    StyledText {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.subtext
        text: Translation.tr("Shown modules appear as tiles after Dark mode. Wi-Fi, Bluetooth, Sound, Do Not Disturb, Keep awake, Night Light, Dark mode and the sliders are always there.")
    }

    Repeater {
        model: CcExtras.types
        delegate: CcExtraRow {
            required property string modelData
            type: modelData
            editing: true
        }
    }

    Item {
        Layout.fillHeight: true
    }
}
