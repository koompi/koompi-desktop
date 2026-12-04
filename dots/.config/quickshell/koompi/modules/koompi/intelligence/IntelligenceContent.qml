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
