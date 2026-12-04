import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.services
import qs.modules.koompi.controlCenter
import QtQuick
import QtQuick.Layouts
import Quickshell

DialogListItem {
    id: root
    required property var device
    scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    property bool expanded: false
    pointingHandCursor: !expanded

    onClicked: expanded = !expanded
    altAction: () => expanded = !expanded
    
    // a plate in the panel's text colour, not the accent: the accent marks only what is on
    component ActionButton: DialogButton {
        id: action
        scheme: action.QsWindow.window?.scheme ?? CcMetrics.theme
        colBackground: action.scheme.target.element
        colBackgroundHover: action.scheme.target.elementActive
        colRipple: action.scheme.target.pressed
    }

    contentItem: ColumnLayout {
        anchors {
            fill: parent
            topMargin: root.verticalPadding
            leftMargin: root.horizontalPadding
            rightMargin: root.horizontalPadding
        }
        spacing: 0

        RowLayout {
            // Name
            spacing: Appearance.spacing.normal

            MaterialSymbol {
                iconSize: Appearance.font.pixelSize.larger
                text: Icons.getBluetoothDeviceMaterialSymbol(root.device?.icon || "")
                color: root.device?.connected ? root.scheme.accent : root.scheme.subtext
            }

            ColumnLayout {
                spacing: Appearance.spacing.hairline
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    color: root.scheme.subtext
                    elide: Text.ElideRight
                    text: root.device?.alias || Translation.tr("Unknown device")
                    textFormat: Text.PlainText
                }
                StyledText {
                    visible: (root.device?.connected || root.device?.paired) ?? false
                    Layout.fillWidth: true
                    font.pixelSize: Appearance.font.pixelSize.smaller
                    color: root.scheme.subtext
                    elide: Text.ElideRight
                    text: {
                        if (!root.device?.paired) return "";
                        let statusText = root.device?.connected ? Translation.tr("Connected") : Translation.tr("Paired");
                        if (root.device?.battery == null) return statusText;
                        statusText += ` • ${root.device.battery}%`;
                        return statusText;
                    }
                }
            }

            MaterialSymbol {
                text: "keyboard_arrow_down"
                iconSize: Appearance.font.pixelSize.larger
                color: root.scheme.fg
                rotation: root.expanded ? 180 : 0
                Behavior on rotation {
                    animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                }
            }
        }

        RowLayout {
            visible: root.expanded
            Layout.topMargin: Appearance.spacing.normal
            Item {
                Layout.fillWidth: true
            }
            ActionButton {
                id: pairing
                readonly property bool p: root.device?.paired ?? false
                // forgetting is the error pair; pairing is a plain word
                colBackground: pairing.p ? pairing.scheme.target.error : "transparent"
                colBackgroundHover: pairing.p ? pairing.scheme.target.error : pairing.scheme.target.element
                colRipple: pairing.p ? pairing.scheme.target.pressed : pairing.scheme.target.elementActive
                colText: pairing.p ? pairing.scheme.target.textOnError : pairing.scheme.target.fg

                buttonText: p ? Translation.tr("Forget") : Translation.tr("Always connect")
                onClicked: {
                    if (root.device?.paired) {
                        BluetoothStatus.forget(root.device);
                    } else {
                        BluetoothStatus.pair(root.device);
                    }
                }
            }
            ActionButton {
                buttonText: root.device?.connected ? Translation.tr("Disconnect") : Translation.tr("Connect")

                onClicked: {
                    if (root.device?.connected) {
                        BluetoothStatus.disconnectDevice(root.device);
                    } else {
                        BluetoothStatus.connectDevice(root.device);
                    }
                }
            }
        }
        Item {
            Layout.fillHeight: true
        }
    }
}
