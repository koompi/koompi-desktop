import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.sidebarRight.bluetoothDevices
import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: root
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    spacing: Appearance.spacing.small

    Component.onCompleted: BluetoothStatus.setDiscovering(BluetoothStatus.enabled)
    Component.onDestruction: BluetoothStatus.setDiscovering(false)

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: Appearance.spacing.normal
        Layout.rightMargin: Appearance.spacing.normal
        font.pixelSize: Appearance.font.pixelSize.smaller
        font.weight: Font.DemiBold
        color: root.scheme.subtext
        text: BluetoothStatus.enabled ? Translation.tr("Devices") : Translation.tr("Bluetooth is off")
    }

    StyledIndeterminateProgressBar {
        visible: BluetoothStatus.discovering
        Layout.fillWidth: true
        barColor: root.scheme.accent
    }

    StyledListView {
        id: devices
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 0
        animateAppearance: false
        model: ScriptModel {
            values: BluetoothStatus.friendlyDeviceList
        }
        delegate: BluetoothDeviceItem {
            required property var modelData
            device: modelData
            anchors {
                left: parent?.left
                right: parent?.right
            }
        }
    }

    CcScrollTint {
        view: devices
        value: root.scheme.subtext
    }

    CcLinkRow {
        buttonText: Translation.tr("More settings…")
        page: "bluetooth"
    }
}
