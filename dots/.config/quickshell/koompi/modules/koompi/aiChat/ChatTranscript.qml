import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.aiChat.composer
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell

// The message list with its status pill and the stall watchdog. It never
// touches the composer: focus and text go out as signals.
Item {
    id: root
    property real padding: 4
    // Forwarded to every AiMessage; the composer this transcript pairs with.
    property var messageInputField: null
    property bool stallDetected: false
    // A rebuilt transcript holds this place while its messages lay out, until the
    // user moves it or a message arrives; -1 follows the newest message.
    property real resumeY: -1
    // where the status line's first row sits: the composer's model button
    property Item routeHost: null
    // the composer's box: the status line's tooltips open above it, not on its field
    property Item tipCeiling: null
    readonly property real place: messageListView.following ? -1 : messageListView.contentY
    readonly property ListView listView: messageListView
    readonly property var shownIds: Ai.messageIDs.filter(id => Ai.messageByID[id]?.visibleToUser ?? true)

    signal modelPickerRequested()
    signal keyRequested()
    signal composerFocusRequested()

    // True when the transcript took focus; false when there is nothing to focus.
    function focusTranscript() {
        if (messageListView.count === 0)
            return false;
        messageListView.currentIndex = messageListView.count - 1;
        messageListView.positionViewAtEnd();
        messageListView.forceActiveFocus(Qt.TabFocusReason);
        return true;
    }

    // a person's own message starts an exchange; a tool's result is carried as one but is not
    function opensExchange(id) {
        const m = Ai.messageByID[id];
        return !!m && m.role === "user" && (m.toolCallId ?? "").length === 0 && (m.functionResponse ?? "").length === 0;
    }

    function positionAtEnd() {
        messageListView.positionViewAtEnd();
    }

    function positionAtBeginning() {
        messageListView.positionViewAtBeginning();
    }

    // Once per burst of list changes (Qt.callLater folds repeats), after the burst:
    // an empty list counts as at its end, so following the end from inside the
    // burst lands after the resume and undoes it.
    function settle() {
        if (root.resumeY < 0) {
            messageListView.following = true;
            messageListView.positionViewAtEnd();
            return;
        }
        messageListView.following = false;
        messageListView.holding = true;
        messageListView.contentY = root.resumeY;
    }

    // Queued from a change inside the list, so it runs after the move that caused it: by then a
    // reader's scroll has cleared following, and a list already at its end is left alone.
    function follow() {
        if (root.resumeY < 0 && messageListView.following && !messageListView.atYEnd)
            messageListView.positionViewAtEnd();
    }

    function pageUp() {
        messageListView.contentY = Math.max(0, messageListView.contentY - messageListView.height / 2);
    }

    function pageDown() {
        messageListView.contentY = Math.min(messageListView.contentHeight - messageListView.height / 2, messageListView.contentY + messageListView.height / 2);
    }

    Timer {
        id: stallWatchdog
        interval: 60000
        repeat: false
        onTriggered: { if (Ai.requestActive) root.stallDetected = true }
    }

    Connections {
        target: Ai
        function onTokenStreamed() { stallWatchdog.restart(); root.stallDetected = false }
        function onResponseFinished() { stallWatchdog.stop(); root.stallDetected = false }
        function onRequestActiveChanged() {
            if (Ai.requestActive) { stallWatchdog.restart() }
            else { stallWatchdog.stop(); root.stallDetected = false }
        }
    }

    layer.enabled: true
    layer.effect: OpacityMask {
        maskSource: Rectangle {
            width: root.width
            height: root.height
            radius: Appearance.rounding.small
        }
    }

    // The pill is for trouble only, and the list starts under it, so it never covers
    // a message. Its fade and the list's move are one progress.
    Rectangle {
        id: statusBg
        z: 2
        property real shown: statusBar.trouble.length > 0 ? 1 : 0
        Behavior on shown {
            animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
        }
        anchors {
            horizontalCenter: parent.horizontalCenter
            top: parent.top
            topMargin: 4
        }
        opacity: statusBg.shown
        visible: statusBg.shown > 0
        implicitWidth: Math.min(parent.width - 8, statusBar.implicitWidth + 10 * 2)
        implicitHeight: Math.max(statusBar.implicitHeight + 6 * 2, 38)
        radius: Appearance.rounding.normal - root.padding
        color: Appearance.colors.colLayer2

        ChatStatusBar {
            id: statusBar
            anchors.centerIn: parent
            width: parent.width - 10 * 2
            routeHost: root.routeHost
            tipCeiling: root.tipCeiling
            stalled: root.stallDetected
            active: root.visible
            onStopRequested: {
                Ai.cancelRequest();
                root.stallDetected = false;
            }
            onRetryRequested: {
                Ai.retryRequest();
                root.stallDetected = false;
            }
            onModelPickerRequested: root.modelPickerRequested()
            onKeyRequested: root.keyRequested()
        }
    }

    ScrollEdgeFade {
        z: 1
        target: messageListView
        vertical: true
        // the list sits on the card, so its edges fade into the card's colour, not a band of layer 1
        color: Appearance.colors.colLayer0
    }

    StyledListView { // Message list
        id: messageListView
        z: 0
        anchors.fill: parent
        anchors.topMargin: (statusBg.implicitHeight + statusBg.anchors.topMargin * 2) * statusBg.shown
        // a row scrolled past the top stops there, not beside or under the pill
        clip: true
        // each message keeps its own gap below, which depends on what follows it
        spacing: 0
        popin: false
        scrollAnimation: false
        activeFocusOnTab: true

        touchpadScrollFactor: Config.options.interactions.scrolling.touchpadScrollFactor * 1.4
        mouseScrollFactor: Config.options.interactions.scrolling.mouseScrollFactor * 1.4

        property int lastResponseLength: 0
        property bool holding: false
        property int filledCount: 0
        property real lastHeight: 0
        // at the newest message, by the last move of the view: rows growing under it do not change that
        property bool following: true
        // A new message (user or AI) always jumps the view to the newest one,
        // so the user never has to scroll down to see the latest chat. The first
        // fill of a rebuilt transcript is not a new message, and the model repeats
        // the signal at the same count while it fills.
        onCountChanged: {
            if (messageListView.filledCount > 0 && messageListView.count !== messageListView.filledCount)
                root.resumeY = -1;
            messageListView.filledCount = messageListView.count;
            Qt.callLater(root.settle);
        }
        // While a response streams in, keep the bottom pinned — but only if the
        // user is already at the bottom, so scrolling up to read isn't yanked back.
        onContentHeightChanged: {
            if (root.resumeY >= 0)
                Qt.callLater(root.settle);
            else
                Qt.callLater(root.follow);
        }
        // The wheel sets contentY without a movement signal, so the place is let go
        // here. A Connections block: an onContentYChanged here would replace StyledListView's.
        Connections {
            target: messageListView
            function onContentYChanged() {
                if (messageListView.holding && Math.abs(messageListView.contentY - root.resumeY) > 1) {
                    messageListView.holding = false;
                    root.resumeY = -1;
                }
                messageListView.following = messageListView.atYEnd;
            }
            // a row above the view measured after the first settle moves where the list starts and ends
            function onOriginYChanged() {
                Qt.callLater(root.follow);
            }
            // The pill coming or going moves the list's top; a reader who was at the
            // newest message stays there.
            function onHeightChanged() {
                const gap = messageListView.originY + messageListView.contentHeight - messageListView.contentY - messageListView.lastHeight;
                messageListView.lastHeight = messageListView.height;
                if (gap <= 1)
                    root.settle();
            }
        }

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape || event.key === Qt.Key_Backtab) {
                root.composerFocusRequested();
                event.accepted = true;
            }
        }

        add: null // Prevent function calls from being janky

        model: ScriptModel {
            values: root.shownIds
        }
        delegate: AiMessage {
            required property var modelData
            required property int index
            messageIndex: index
            messageData: Ai.messageByID[modelData]
            messageInputField: root.messageInputField
            endsExchange: index + 1 >= root.shownIds.length || root.opensExchange(root.shownIds[index + 1])
        }
    }
}
