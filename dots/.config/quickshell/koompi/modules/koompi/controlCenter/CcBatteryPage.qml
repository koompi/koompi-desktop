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

    // the island's battery tile says it in the same words
    function duration(seconds: real): string {
        const minutes = Math.round(seconds / 60);
        const hours = Math.floor(minutes / 60);
        return hours > 0 ? Translation.tr("%1 h %2 min").arg(hours).arg(minutes % 60) : Translation.tr("%1 min").arg(minutes);
    }

    Rectangle {
        Layout.fillWidth: true
        implicitHeight: charge.implicitHeight + Appearance.spacing.large * 2
        radius: Appearance.rounding.normal
        color: root.scheme.element

        ColumnLayout {
            id: charge
            anchors {
                fill: parent
                margins: Appearance.spacing.large
            }
            spacing: Appearance.spacing.small
            StyledText {
                font.pixelSize: Appearance.font.pixelSize.huge
                font.weight: Font.DemiBold
                color: root.scheme.fg
                text: `${Math.round(Battery.percentage * 100)}%`
            }
            StyledText {
                objectName: "cc-batteryState"
                color: root.scheme.subtext
                text: {
                    if (Battery.isCharging)
                        return Battery.timeToFull > 0 ? Translation.tr("Charging, full in %1").arg(root.duration(Battery.timeToFull)) : Translation.tr("Charging");
                    if (Battery.isPluggedIn)
                        return Translation.tr("Plugged in");
                    return Battery.timeToEmpty > 0 ? Translation.tr("%1 left").arg(root.duration(Battery.timeToEmpty)) : Translation.tr("On battery");
                }
            }
            StyledProgressBar {
                Layout.fillWidth: true
                value: Battery.percentage
                highlightColor: root.scheme.accent
                trackColor: root.scheme.element
            }
        }
    }

    CcRow {
        objectName: "cc-chargeLimit"
        visible: ChargeLimit.supported
        icon: "battery_saver"
        title: Translation.tr("Limit charging to %1%").arg(ChargeLimit.endThreshold)
        detail: Translation.tr("Resumes below %1%").arg(ChargeLimit.startThreshold)
        toggled: ChargeLimit.enabled
        onActivated: ChargeLimit.setEnabled(!ChargeLimit.enabled)
    }

    CcLinkRow {
        buttonText: Translation.tr("More power settings")
        page: "power"
    }

    Item {
        Layout.fillHeight: true
    }
}
