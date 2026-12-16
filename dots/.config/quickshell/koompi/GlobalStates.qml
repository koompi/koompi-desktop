import qs.modules.common
import qs.services
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
pragma Singleton
pragma ComponentBehavior: Bound

Singleton {
    id: root
    property bool barOpen: true
    property bool cheatsheetOpen: false
    property bool dockOpen: false
    property bool intelligenceOpen: false
    property bool islandOpen: false
    property bool launchpadOpen: false
    property bool settingsOpen: false
    property bool sidebarRightOpen: false
    property bool osdVolumeOpen: false
    property bool oskOpen: false
    property bool overviewOpen: false
    property bool regionSelectorOpen: false
    property bool screenLocked: false
    property bool screenUnlockFailed: false
    property bool screensaverOpen: false
    property bool screenTranslatorOpen: false
    property bool sessionOpen: false
    property bool tourOpen: false
    property bool superDown: false
    property bool superReleaseMightTrigger: true
    property bool wallpaperSelectorOpen: false

    // A bar status icon (Wi-Fi, battery, the mic light) opens the right panel on its own list; a second click closes it.
    signal sidebarRightModuleRequested(string name)
    function toggleSidebarRightOn(name: string): void {
        if (root.sidebarRightOpen)
            root.sidebarRightOpen = false;
        else
            root.sidebarRightModuleRequested(name);
    }

    // the island (modules/koompi/island/Island.qml) answers these, so a bar widget asks without a handle on it
    signal islandPageRequested(string page, var screen)
    signal islandChipHovered(string page, var screen, bool hovered)
    signal islandPeekRequested(var spec)

    onSidebarRightOpenChanged: {
        if (sidebarRightOpen) {
            Notifications.timeoutAll();
            seenTimer.restart();
            root.launchpadOpen = false;
            root.dockOpen = false;
        } else {
            seenTimer.stop();
        }
    }

    // one surface hangs from the bar at a time: the apps card and the island or the right panel close each other; a
    // pinned panel is tiled beside the windows, not hanging, so it stays
    onLaunchpadOpenChanged: {
        if (!launchpadOpen)
            return;
        root.islandOpen = false;
        root.dockOpen = false;
        if (!Persistent.states.sidebar.pinned)
            root.sidebarRightOpen = false;
    }
    onIslandOpenChanged: {
        if (!islandOpen)
            return;
        root.launchpadOpen = false;
        root.dockOpen = false;
    }
    // the dock (modules/koompi/dock) is one of them too, and the overview closes it
    onOverviewOpenChanged: {
        if (overviewOpen)
            root.dockOpen = false;
    }
    onDockOpenChanged: {
        if (!dockOpen)
            return;
        root.islandOpen = false;
        root.launchpadOpen = false;
        root.overviewOpen = false;
        if (!Persistent.states.sidebar.pinned)
            root.sidebarRightOpen = false;
    }

    // read = panel stayed open long enough to be seen
    Timer {
        id: seenTimer
        interval: 1000
        onTriggered: Notifications.markAllRead()
    }

    GlobalShortcut {
        name: "workspaceNumber"
        description: "Hold to show workspace numbers, release to show icons"

        onPressed: {
            root.superDown = true
        }
        onReleased: {
            root.superDown = false
        }
    }
}