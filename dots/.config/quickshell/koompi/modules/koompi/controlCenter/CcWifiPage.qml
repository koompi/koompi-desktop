import qs
import qs.services
import qs.services.network
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.sidebarRight.wifiNetworks
import QtQuick
import QtQuick.Layouts
import Quickshell

ColumnLayout {
    id: root
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    spacing: Appearance.spacing.small

    Component.onCompleted: {
        // a prompt left open when the list was last shut has lost what was typed into
        // it, and would hold the list's order and its rows for as long as it stayed
        for (const network of Network.wifiNetworks)
            network.askingPassword = false;
        Network.rescanWifi();
    }

    StyledText {
        Layout.fillWidth: true
        Layout.leftMargin: Appearance.spacing.normal
        Layout.rightMargin: Appearance.spacing.normal
        font.pixelSize: Appearance.font.pixelSize.smaller
        font.weight: Font.DemiBold
        color: root.scheme.subtext
        text: Network.wifiEnabled ? Translation.tr("Available networks") : Translation.tr("Wi-Fi is off")
    }

    StyledIndeterminateProgressBar {
        visible: Network.wifiScanning
        Layout.fillWidth: true
        barColor: root.scheme.accent
    }

    ListView {
        Layout.fillWidth: true
        Layout.fillHeight: true
        clip: true
        spacing: 0
        model: ScriptModel {
            values: Network.friendlyWifiNetworks
        }
        delegate: WifiNetworkItem {
            required property WifiAccessPoint modelData
            wifiNetwork: modelData
            width: ListView.view.width
        }
    }

    CcLinkRow {
        buttonText: Translation.tr("More settings…")
        page: "network"
    }
}
