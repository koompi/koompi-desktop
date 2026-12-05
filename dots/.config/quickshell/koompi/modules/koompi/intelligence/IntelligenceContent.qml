pragma ComponentBehavior: Bound

import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.intelligence
import qs.modules.koompi.aiChat
import qs.services
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../aiChat/focus.js" as FocusChain

/**
 * The card's inside: a rail of icons, one header row and the pane, which
 * cross-fades. Built when the window opens and destroyed when it closes, so
 * nothing here costs anything while the assistant is not on screen.
 */
FocusScope {
    id: root

    readonly property var panes: [
        {
            "icon": "forum",
            "name": Translation.tr("Chat")
        },
        {
            "icon": "history",
            "name": Translation.tr("Threads")
        },
        {
            "icon": "neurology",
            "name": Translation.tr("Memory")
        },
        {
            "icon": "bolt",
            "name": Translation.tr("Activity")
        },
        {
            "icon": "database",
            "name": Translation.tr("Active Context")
        },
    ]

    // Two-way, not a binding: the first write from here would break a binding and
    // the panes could no longer be driven from outside the window - which is what
    // the IPC and a pane resuming a thread both do.
    property int currentPane: 0
    onCurrentPaneChanged: IntelligenceContext.currentPane = root.currentPane

    Connections {
        target: IntelligenceContext
        function onCurrentPaneChanged() {
            root.currentPane = IntelligenceContext.currentPane;
        }
    }

    // icons only unless the user spells the panes out
    property bool railExpanded: false
    readonly property real padding: Appearance.spacing.large
    // the chat is a conversation, not a log: its title is what you are talking about
    readonly property string title: root.currentPane === 0
        ? (Ai.threadTitle && Ai.threadTitle.length > 0 ? Ai.threadTitle : Translation.tr("New conversation"))
        : root.panes[root.currentPane].name

    function goToPane(index) {
        root.currentPane = Math.max(0, Math.min(index, root.panes.length - 1));
    }

    function stepPane(delta) {
        root.goToPane((root.currentPane + delta + root.panes.length) % root.panes.length);
    }

    function newChat() {
        Ai.newThread();
        IntelligenceContext.chatScrollY = -1;
        root.goToPane(0);
    }

    Component.onCompleted: {
        root.currentPane = Math.min(IntelligenceContext.currentPane, root.panes.length - 1);
        console.log("[intelligence] content built");
    }
    Component.onDestruction: console.log("[intelligence] content destroyed")

    // Tab and Shift+Tab on Chat walk one loop: what you type, send (Stop while an answer comes), attach, the model,
    // the conversation, the rail, New chat, Close, and round to what you type (docs/navigation.md). The other panes
    // keep Qt's own order, which already runs rail, header, pane and round.
    function stepFocus(from, forward): bool {
        const chat = root.currentPane === 0 ? (paneLoader.item?.chatItem ?? null) : null;
        if (!chat)
            return false;
        const chain = [];
        for (const group of chat.tabGroups(from).concat([rail, header]))
            FocusChain.collect(group, chain, from);
        const target = FocusChain.next(chain, from, forward);
        if (!target)
            return false;
        FocusChain.focus(target, forward);
        return true;
    }

    // Qt hands Tab to the focused control, which walks Qt's order itself and keeps the key from this item's Keys; a
    // shortcut is offered the key first, so the walk is two. Text being typed keeps Tab: the composer takes a
    // suggestion with it and a code block being edited indents, and both hand the key on through FocusChain.pass.
    readonly property bool typing: !!root.focusedItem && root.focusedItem.cursorPosition !== undefined && root.focusedItem.readOnly !== true
    function tabFrom(forward) {
        const from = root.focusedItem;
        if (!root.stepFocus(from, forward))
            from?.nextItemInFocusChain(forward)?.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
    }
    Shortcut {
        sequence: "Tab"
        context: Qt.WindowShortcut
        enabled: root.currentPane === 0 && !root.typing
        onActivated: root.tabFrom(true)
        onActivatedAmbiguously: root.tabFrom(true)
    }
    Shortcut {
        sequence: "Shift+Tab"
        context: Qt.WindowShortcut
        enabled: root.currentPane === 0 && !root.typing
        onActivated: root.tabFrom(false)
        onActivatedAmbiguously: root.tabFrom(false)
    }

    // A control in the conversation that goes with the keys on it (an approval answered, a message deleted) leaves
    // them on what held it; they go to the current message instead, ringed only if they came by key.
    readonly property Item focusedItem: root.Window.activeFocusItem
    property bool keysInMessage: false
    property bool keysByMouse: false
    // where the keys rest when the control they were on went: nowhere, the list, or what held the control in its
    // message (the approval card's Loader), which is neither the message, a stop nor text
    function resting(item, list): bool {
        if (!item || item === list || item === list?.contentItem || item === root)
            return true;
        for (let at = item; at && list && at !== list; at = at.parent)
            if (at.parent === list.contentItem)
                return at !== item && !item.activeFocusOnTab && item.cursorPosition === undefined;
        return false;
    }
    onFocusedItemChanged: {
        const item = root.focusedItem;
        const list = paneLoader.item?.chatItem?.transcriptItem?.listView ?? null;
        const fell = root.keysInMessage && root.resting(item, list);
        const reason = root.keysByMouse ? Qt.MouseFocusReason : Qt.OtherFocusReason;
        let inMessage = false;
        for (let at = item; at && list && at !== list; at = at.parent)
            inMessage = inMessage || at.parent === list.contentItem;
        if (inMessage && !fell) {
            root.keysInMessage = true;
            root.keysByMouse = item.focusReason === Qt.MouseFocusReason;
            return;
        }
        root.keysInMessage = false;
        if (fell)
            Qt.callLater(() => {
                if (list && root.resting(root.focusedItem, list))
                    list.takeFocus(reason);
            });
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            GlobalStates.intelligenceOpen = false;
            event.accepted = true;
            return;
        }
        if (event.modifiers & Qt.ControlModifier) {
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_PageDown) {
                root.stepPane(1);
                event.accepted = true;
            } else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_PageUp) {
                root.stepPane(-1);
                event.accepted = true;
            } else if (event.key === Qt.Key_B) {
                root.railExpanded = !root.railExpanded;
                event.accepted = true;
            } else if (event.key === Qt.Key_N) {
                root.newChat();
                event.accepted = true;
            } else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_5) {
                // Ctrl, not Alt: Hyprland binds Alt and Super plus a number to
                // workspaces, and the compositor wins that race every time.
                root.goToPane(event.key - Qt.Key_1);
                event.accepted = true;
            }
        }
    }

    RowLayout {
        anchors {
            fill: parent
            topMargin: root.padding
            bottomMargin: root.padding
            leftMargin: Appearance.spacing.small
            rightMargin: root.padding
        }
        spacing: Appearance.spacing.normal

        IntelligenceRail {
            id: rail
            Layout.fillHeight: true
            panes: root.panes
            currentIndex: root.currentPane
            expanded: root.railExpanded
            onPicked: index => root.goToPane(index)
            onToggleRequested: root.railExpanded = !root.railExpanded
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: Appearance.spacing.large

            RowLayout { // one header row: what this is, a new chat, close
                id: header
                objectName: "intelligenceHeader"
                Layout.fillWidth: true
                Layout.preferredHeight: rail.buttonSize
                spacing: Appearance.spacing.small

                StyledText {
                    objectName: "intelligenceTitle"
                    Layout.fillWidth: true
                    Layout.leftMargin: Appearance.spacing.small
                    text: root.title
                    elide: Text.ElideRight
                    color: Appearance.colors.colOnLayer0
                    font {
                        family: Appearance.font.family.title
                        pixelSize: Appearance.font.pixelSize.larger
                        variableAxes: Appearance.font.variableAxes.title
                    }
                }

                PlateButton {
                    objectName: "newChatButton"
                    glyph: "add"
                    buttonText: Translation.tr("New chat")
                    onClicked: root.newChat()
                }

                RippleButton {
                    objectName: "closeButton"
                    implicitWidth: rail.buttonSize
                    implicitHeight: rail.buttonSize
                    buttonRadius: Appearance.rounding.full
                    colBackgroundHover: Appearance.colors.colLayer2
                    colRipple: Appearance.colors.colLayer2Active
                    onClicked: GlobalStates.intelligenceOpen = false
                    Accessible.name: Translation.tr("Close")

                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        text: "close"
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnLayer0
                    }
                }
            }

            Loader {
                id: paneLoader
                objectName: "paneLoader"
                Layout.fillWidth: true
                // every pane is one column of 720 at most under the header: past that a line is too long to read
                Layout.maximumWidth: 720
                Layout.alignment: Qt.AlignHCenter
                Layout.fillHeight: true
                opacity: 1.0
                sourceComponent: root.componentFor(root.currentPane)

                Connections {
                    target: root
                    function onCurrentPaneChanged() {
                        switchAnim.complete();
                        switchAnim.start();
                    }
                }

                SequentialAnimation {
                    id: switchAnim

                    NumberAnimation {
                        target: paneLoader
                        properties: "opacity"
                        from: 1
                        to: 0
                        duration: Appearance.animation.elementMoveExit.duration
                        easing.type: Appearance.animation.elementMoveExit.type
                        easing.bezierCurve: Appearance.animation.elementMoveExit.bezierCurve
                    }
                    PropertyAction {
                        target: paneLoader
                        property: "sourceComponent"
                        value: root.componentFor(root.currentPane)
                    }
                    NumberAnimation {
                        target: paneLoader
                        properties: "opacity"
                        from: 0
                        to: 1
                        duration: Appearance.animation.elementMoveEnter.duration
                        easing.type: Appearance.animation.elementMoveEnter.type
                        easing.bezierCurve: Appearance.animation.elementMoveEnter.bezierCurve
                    }
                }
            }
        }
    }

    function componentFor(index) {
        switch (index) {
        case 1:
            return threadsPaneComponent;
        case 2:
            return memoryPaneComponent;
        case 3:
            return activityPaneComponent;
        case 4:
            return activeContextPaneComponent;
        default:
            return chatPaneComponent;
        }
    }

    Component {
        id: chatPaneComponent
        ChatPane {}
    }
    Component {
        id: threadsPaneComponent
        ThreadsPane {}
    }
    Component {
        id: memoryPaneComponent
        MemoryPane {}
    }
    Component {
        id: activityPaneComponent
        ActivityPane {}
    }
    Component {
        id: activeContextPaneComponent
        ActiveContextPane {}
    }
}
