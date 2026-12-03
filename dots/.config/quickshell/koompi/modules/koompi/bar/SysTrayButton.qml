import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.common.widgets

// the chevron points where the list opens
BarPanelButton {
    id: root
    objectName: "trayButton"
    property bool attention: false

    // the open list hangs where the tooltip would
    tooltip: root.toggled ? "" : Translation.tr("Background apps")

    contentItem: Item {
        implicitWidth: glyph.implicitWidth
        implicitHeight: glyph.implicitHeight

        MaterialSymbol {
            id: glyph
            anchors.centerIn: parent
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            text: root.vertical ? (Config.options.bar.bottom ? "chevron_left" : "chevron_right")
                : (Config.options.bar.bottom ? "expand_less" : "expand_more")
            iconSize: Appearance.font.pixelSize.larger
            color: root.colText
        }

        Rectangle {
            objectName: "trayAttentionDot"
            visible: root.attention
            anchors {
                right: glyph.right
                top: glyph.top
                rightMargin: -1
                topMargin: 1
            }
            implicitWidth: 7 // the unread dot's size (NotificationUnreadCount)
            implicitHeight: 7
            radius: Appearance.rounding.full
            color: root.barScheme.fg
            border.width: 1
            border.color: root.barScheme.worstCase
        }
    }
}
