import qs.modules.common
import qs.modules.common.widgets
import qs.services
import QtQuick
import QtQuick.Layouts

StyledPopup {
    id: root

    function formatKB(kb) {
        return (kb / (1024 * 1024)).toFixed(1) + " GB";
    }

    RowLayout {
        anchors.centerIn: parent
        spacing: Appearance.spacing.large

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: Appearance.spacing.small

            StyledPopupHeaderRow {
                icon: "memory"
                label: "RAM"
            }
            StyledPopupValueRow {
                icon: "clock_loader_60"
                label: Translation.tr("Used:")
                value: root.formatKB(ResourceUsage.memoryUsed)
            }
            StyledPopupValueRow {
                icon: "check_circle"
                label: Translation.tr("Free:")
                value: root.formatKB(ResourceUsage.memoryFree)
            }
            StyledPopupValueRow {
                icon: "empty_dashboard"
                label: Translation.tr("Total:")
                value: root.formatKB(ResourceUsage.memoryTotal)
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            visible: ResourceUsage.swapTotal > 0
            spacing: Appearance.spacing.small

            StyledPopupHeaderRow {
                icon: "swap_horiz"
                label: "Swap"
            }
            StyledPopupValueRow {
                icon: "clock_loader_60"
                label: Translation.tr("Used:")
                value: root.formatKB(ResourceUsage.swapUsed)
            }
            StyledPopupValueRow {
                icon: "check_circle"
                label: Translation.tr("Free:")
                value: root.formatKB(ResourceUsage.swapFree)
            }
            StyledPopupValueRow {
                icon: "empty_dashboard"
                label: Translation.tr("Total:")
                value: root.formatKB(ResourceUsage.swapTotal)
            }
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: Appearance.spacing.small

            StyledPopupHeaderRow {
                icon: "planner_review"
                label: "CPU"
            }
            StyledPopupValueRow {
                icon: "bolt"
                label: Translation.tr("Load:")
                value: `${Math.round(ResourceUsage.cpuUsage * 100)}%`
            }
        }
    }
}
