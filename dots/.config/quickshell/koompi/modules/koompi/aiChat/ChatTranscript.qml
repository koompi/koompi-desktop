import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.aiChat.composer
import QtQuick
import QtQuick.Layouts
import Qt5Compat.GraphicalEffects
import Quickshell
import "focus.js" as FocusChain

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
    // the status pill: its fixes (Stop, Retry, Set key) and the model's name in the composer
    readonly property Item statusItem: statusBar
    readonly property var shownIds: Ai.messageIDs.filter(id => Ai.messageByID[id]?.visibleToUser ?? true)

    signal modelPickerRequested()
    signal keyRequested()
    signal composerFocusRequested()

    // The conversation is one Tab stop: the current message, wearing the ring, then that message's own controls (a
    // code block's Copy, an approval's Reject and Allow, Copy and Delete under an answer). Up and Down move between
    // messages. A message clicked into becomes the current one.
    function tabChain(from) {
        const chain = [{ "item": messageListView, "stop": messageListView.count > 0 }];
        for (let at = from; at; at = at.parent) {
            if (at.parent === messageListView.contentItem && at.messageIndex !== undefined) {
                messageListView.currentIndex = at.messageIndex;
                break;
            }
        }
        const current = messageListView.currentItem;
        for (const child of current?.children ?? [])
            FocusChain.collect(child, chain, from);
        return chain;
    }

    // the message at index i becomes the current one, in view, with the keys
    function focusMessage(i, reason) {
        if (messageListView.count === 0)
            return false;
        const index = Math.max(0, Math.min(i, messageListView.count - 1));
        messageListView.currentIndex = index;
        const item = messageListView.currentItem;
        // a message taller than the list shows its start; another one only moves the list as far as it must
        messageListView.positionViewAtIndex(index, item && item.height > messageListView.height ? ListView.Beginning : ListView.Contain);
        messageListView.forceActiveFocus(reason);
        messageListView.currentItem?.forceActiveFocus(reason);
        root.keyCount = messageListView.count;
        return true;
    }

    // how many messages there were when the keys were last here
    property int keyCount: -1

    // the message the reader is looking at: the newest once a message has come since the keys were last here, else
    // the current one while it is in view, else the lowest one in view
    function messageInView() {
        if (messageListView.count !== root.keyCount)
            return messageListView.count - 1;
        const item = messageListView.currentItem;
        const top = messageListView.contentY, bottom = top + messageListView.height;
        if (item && item.y < bottom && item.y + item.height > top)
            return messageListView.currentIndex;
        const below = messageListView.indexAt(0, bottom - 1);
        return below >= 0 ? below : messageListView.count - 1;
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

        // Tab lands here through the window's walk (focus.js)
        function takeFocus(reason) {
            root.focusMessage(root.messageInView(), reason);
        }
        // a control in the current message went with the keys on it (an approval answered): they stay on that message
        function keepFocus(reason) {
            root.focusMessage(messageListView.currentIndex >= 0 ? messageListView.currentIndex : root.messageInView(), reason);
        }
        // after a message is deleted by key: the one now in its place, or the composer once none is left
        function takeMessageFocus(index) {
            if (!root.focusMessage(index, Qt.OtherFocusReason))
                root.composerFocusRequested();
        }

        // Up and Down move between messages, from a message or from one of its controls; Escape goes back to the
        // composer. Tab and Shift+Tab are the window's walk.
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.composerFocusRequested();
                event.accepted = true;
            } else if ((event.key === Qt.Key_Up || event.key === Qt.Key_Down) && event.modifiers === Qt.NoModifier) {
                const from = messageListView.currentIndex < 0 ? root.messageInView() : messageListView.currentIndex;
                root.focusMessage(from + (event.key === Qt.Key_Up ? -1 : 1), Qt.OtherFocusReason);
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
