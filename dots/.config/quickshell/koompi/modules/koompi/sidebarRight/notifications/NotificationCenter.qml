import qs.services
import qs.modules.common
import qs.modules.common.widgets
import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.koompi.controlCenter

// Notifications grouped by app, each group with its own clear, then Clear all, then the System group.
Item {
    id: root
    // NotificationGroup reads its swipe-to-dismiss state from the item two levels up
    property int dragIndex: -1
    property real dragDistance: 0
    readonly property var scheme: root.QsWindow.window?.scheme ?? CcMetrics.theme
    function resetDrag() {
        dragIndex = -1;
        dragDistance = 0;
    }

    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        anchors.left: parent.left
        anchors.right: parent.right
        spacing: Appearance.spacing.small

        StyledText {
            visible: Notifications.list.length === 0
            Layout.fillWidth: true
            Layout.topMargin: Appearance.spacing.normal
            Layout.bottomMargin: Appearance.spacing.normal
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.scheme.subtext
            text: Translation.tr("No notifications")
        }

        Repeater {
            model: Notifications.panelAppNameList
            delegate: NotificationGroup {
                required property int index
                required property string modelData
                objectName: "nc-group-" + modelData
                Layout.fillWidth: true
                clearable: true
                scheme: root.scheme
                notificationGroup: Notifications.panelGroupsByAppName[modelData]
            }
        }

        RippleButton {
            id: clearAll
            objectName: "nc-clear-all"
            visible: Notifications.list.length > 0
            Layout.alignment: Qt.AlignRight
            implicitHeight: 32
            horizontalPadding: Appearance.spacing.normal
            buttonRadius: Appearance.rounding.full
            colBackground: root.scheme.target.element
            colBackgroundHover: root.scheme.target.elementActive
            colRipple: root.scheme.target.elementActive
            onClicked: Notifications.discardAllNotifications()
            contentItem: StyledText {
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                color: root.scheme.fg
                text: Translation.tr("Clear all")
            }

            CcFocusRing {
                scheme: root.scheme
                radius: clearAll.buttonRadius
            }
        }

        SystemGroup {}
    }
}
