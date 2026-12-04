import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell

// the dot on the clock while notifications wait; the count only if bar.indicators.notifications.showUnreadCount is on
Rectangle {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    objectName: "unreadDot"
    readonly property bool showUnreadCount: Config.options.bar.indicators.notifications.showUnreadCount
    readonly property bool shown: !Notifications.silent && Notifications.unread > 0
    // the count it fades out with, not the zero that sent it away
    property int heldCount: Notifications.unread
    readonly property int unread: Notifications.unread
    onUnreadChanged: if (root.unread > 0) root.heldCount = root.unread
    // news is on: the accent, a graphic at 3:1 on the bar in both tones, ringed off the glyph it sits on
    color: root.barScheme.accent

    opacity: root.shown ? 1 : 0
    visible: root.opacity > 0
    Behavior on opacity {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    radius: Appearance.rounding.full
    implicitHeight: root.showUnreadCount ? Math.max(countText.implicitWidth, countText.implicitHeight) : 7
    implicitWidth: implicitHeight
    border.width: 1
    border.color: root.barScheme.worstCase

    StyledText {
        id: countText
        visible: root.showUnreadCount
        anchors.centerIn: parent
        font.pixelSize: Appearance.font.pixelSize.smallest
        color: root.barScheme.onAccent
        text: root.heldCount
    }
}
