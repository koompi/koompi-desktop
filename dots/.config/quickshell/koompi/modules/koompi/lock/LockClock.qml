pragma ComponentBehavior: Bound

import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts

/**
 * The lock screen's clock: the time, the date under it, and the lock indicator.
 * One face, no options; the bar has the clock the rest of the time.
 */
Item {
    id: root

    // Contrast colour for anything drawn straight onto the scrimmed wallpaper.
    required property color colText

    implicitWidth: contentColumn.implicitWidth
    implicitHeight: contentColumn.implicitHeight

    ColumnLayout {
        id: contentColumn
        anchors.centerIn: parent
        spacing: 0

        StyledText {
            id: timeText
            Layout.alignment: Qt.AlignHCenter
            text: DateTime.time
            animateChange: true
            color: root.colText
            horizontalAlignment: Text.AlignHCenter
            style: Text.Raised
            styleColor: Appearance.colors.colShadow
            font {
                family: Appearance.font.family.main
                // the size and weight the lock's digital face shipped with
                pixelSize: 90
                weight: 350
            }
        }

        StyledText {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: -Appearance.spacing.large
            text: DateTime.longDate
            color: root.colText
            horizontalAlignment: Text.AlignHCenter
            style: Text.Raised
            styleColor: Appearance.colors.colShadow
            font.pixelSize: Appearance.font.pixelSize.larger
        }

        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: Appearance.spacing.normal
            visible: Config.options.lock.showLockedText
            spacing: Appearance.spacing.small

            MaterialSymbol {
                Layout.alignment: Qt.AlignVCenter
                text: "lock"
                fill: 1
                iconSize: Appearance.font.pixelSize.huge
                color: root.colText
                style: Text.Raised
                styleColor: Appearance.colors.colShadow
            }
            StyledText {
                Layout.alignment: Qt.AlignVCenter
                text: Translation.tr("Locked")
                color: root.colText
                font.pixelSize: Appearance.font.pixelSize.large
                style: Text.Raised
                styleColor: Appearance.colors.colShadow
            }
        }
    }
}
