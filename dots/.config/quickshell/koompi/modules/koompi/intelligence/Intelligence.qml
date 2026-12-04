import qs
import qs.modules.common
import qs.modules.common.widgets
import qs.services
import qs.modules.koompi.intelligence
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// The assistant at full size, on the same thread as the island's Ask: a card over a dimmed desktop.
Scope {
    id: root
    readonly property var window: panel

    // The window outlives an open, the content does not. A window built per open
    // is slow to map and has no surface for Escape to reach while it is still
    // coming up; a content tree kept alive while closed holds five panes, a
    // transcript and a memory list for nothing.
    PanelWindow {
        id: panel
        // 0 closed, 1 open: the scrim and the card fade on it and the card scales on it
        property real progress: 0
        visible: GlobalStates.intelligenceOpen || panel.progress > 0

        // Opens where the user is looking, resolved on the way in so the surface
        // never migrates mid-session.
        property var targetScreen: Quickshell.screens[0] ?? null
        screen: targetScreen

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "quickshell:intelligence"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: GlobalStates.intelligenceOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        // while it fades out, a click goes to what is under it
        mask: Region {
            item: GlobalStates.intelligenceOpen ? scrim : null
        }

        NumberAnimation {
            id: fade
            target: panel
            property: "progress"
        }

        function animateTo(open) {
            const role = Appearance.reduceMotion ? Appearance.animation.elementMoveFast
                : open ? Appearance.animation.elementMoveEnter : Appearance.animation.elementMoveExit;
            fade.stop();
            fade.to = open ? 1 : 0;
            fade.duration = role.duration;
            fade.easing.type = role.type;
            fade.easing.bezierCurve = role.bezierCurve;
            fade.start();
        }

        Connections {
            target: GlobalStates
            function onIntelligenceOpenChanged() {
                panel.animateTo(GlobalStates.intelligenceOpen);
                if (!GlobalStates.intelligenceOpen)
                    return;
                if (panel.progress === 0)
                    panel.targetScreen = Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null;
                contentLoader.item?.forceActiveFocus();
                MemoryService.load();
                // Every open, not once: litert-lm.socket unloads the engine after
                // 5min idle, so the list and the warm both have to be re-done.
                Ai.refreshLitertLmModels();
            }
        }

        Rectangle {
            id: scrim
            objectName: "intelligenceScrim"
            anchors.fill: parent
            color: Appearance.colors.colScrim
            opacity: panel.progress

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                objectName: "scrimArea"
                onClicked: GlobalStates.intelligenceOpen = false
            }
        }

        IntelligenceFrame {
            id: frame
            anchors.fill: parent
            progress: panel.progress

            Loader {
                id: contentLoader
                anchors.fill: parent
                active: panel.visible
                sourceComponent: IntelligenceContent {}
                onLoaded: item.forceActiveFocus()
            }
        }
    }

    IpcHandler {
        target: "intelligence"

        function toggle(): void {
            GlobalStates.intelligenceOpen = !GlobalStates.intelligenceOpen;
        }
        function open(): void {
            GlobalStates.intelligenceOpen = true;
        }
        function close(): void {
            GlobalStates.intelligenceOpen = false;
        }
        function pane(name: string): void {
            const index = ["chat", "threads", "memory", "activity", "context"].indexOf(name);
            if (index < 0)
                return;
            IntelligenceContext.currentPane = index;
            GlobalStates.intelligenceOpen = true;
        }
    }

    GlobalShortcut {
        name: "intelligenceToggle"
        description: "Toggles the assistant window"

        onPressed: {
            GlobalStates.intelligenceOpen = !GlobalStates.intelligenceOpen;
        }
    }

    GlobalShortcut {
        name: "intelligenceOpen"
        description: "Opens the assistant window"

        onPressed: {
            GlobalStates.intelligenceOpen = true;
        }
    }

    GlobalShortcut {
        name: "intelligenceClose"
        description: "Closes the assistant window"

        onPressed: {
            GlobalStates.intelligenceOpen = false;
        }
    }
}
