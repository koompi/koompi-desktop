import qs
import qs.services
import qs.modules.common
import QtQuick
import Quickshell.Io
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.modules.koompi.bar

Scope {
    id: root
    readonly property bool built: surface.item !== null
    // the card, flush against the screen's right edge: as wide as the apps card on the left (4 cells of 104 px and its
    // padding), so the two columns are a pair; its controls had 405 px inside the old floating card
    readonly property real cardWidth: 436

    readonly property bool pinned: Persistent.states.sidebar.pinned
    // the screen the panel is on, or was last on: the focused one when it is asked for, held while it is out, so
    // focus moving elsewhere leaves it where it is. Set before `wanted`, so the window is never built on one screen
    // and moved to another.
    property var screen: null
    property bool wanted: false

    function focusedScreen(): var {
        return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null;
    }
    function sync(): void {
        const want = GlobalStates.sidebarRightOpen || root.pinned;
        if (want && !root.wanted || !Quickshell.screens.includes(root.screen))
            root.screen = root.focusedScreen();
        root.wanted = want;
    }
    Component.onCompleted: root.sync()

    // a drawer asked for before the content exists; the content takes it as it is built
    property string pendingDrawer: ""
    property string pendingModule: ""
    readonly property var content: surface.item?.content ?? null
    readonly property var panel: surface.item

    function takePendingDrawer(): string {
        const page = root.pendingDrawer;
        root.pendingDrawer = "";
        return page;
    }
    function takePendingModule(): string {
        const name = root.pendingModule;
        root.pendingModule = "";
        return name;
    }

    function hide(): void {
        if (root.pinned)
            return;
        GlobalStates.sidebarRightOpen = false;
    }

    function showModule(name: string): void {
        if (["wifi", "bluetooth", "sound", "power", "display", "battery", "edit"].indexOf(name) < 0)
            return;
        if (root.content)
            root.content.showModule(name);
        else
            root.pendingModule = name;
        GlobalStates.sidebarRightOpen = true;
    }

    function showDrawer(page: string): void {
        const content = root.content;
        if (content && content.drawer === page) {
            content.drawer = "";
            root.hide();
            return;
        }
        if (content)
            content.drawer = page;
        else
            root.pendingDrawer = page;
        GlobalStates.sidebarRightOpen = true;
    }

    Connections {
        target: GlobalStates
        function onSidebarRightModuleRequested(name: string) {
            root.showModule(name);
        }
        // one surface hangs from the bar at a time: the panel and the island close each other, as the apps card and
        // either do (GlobalStates.qml). Pinned, the panel is docked beside the windows, not hanging, and stays.
        function onSidebarRightOpenChanged() {
            root.sync();
            if (GlobalStates.sidebarRightOpen && !root.pinned)
                GlobalStates.islandOpen = false;
        }
        function onIslandOpenChanged() {
            if (GlobalStates.islandOpen && !root.pinned)
                GlobalStates.sidebarRightOpen = false;
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            root.sync();
        }
    }

    onPinnedChanged: {
        if (root.pinned)
            GlobalStates.sidebarRightOpen = true;
        root.sync();
    }

    LazySurface {
        id: surface
        open: root.wanted || Config?.options.sidebar.keepRightSidebarLoaded

        component: SidebarRightWindow {
            owner: root
        }
    }

    IpcHandler {
        target: "sidebarRight"

        // read by tests/test_right_panel_flush.sh
        readonly property bool opened: GlobalStates.sidebarRightOpen
        readonly property bool pinned: root.pinned
        readonly property string screen: root.screen?.name ?? ""
        readonly property bool attached: surface.item?.attached ?? false
        readonly property real reveal: surface.item?.reveal ?? 0
        readonly property string card: surface.item?.cardGeometry ?? ""
        // what the card holds asks for, and what the window can give
        readonly property string heights: `${Math.ceil(root.content?.natural ?? 0)}/${Math.round(surface.item?.avail ?? 0)}`

        function toggle(): void {
            GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
        }

        function close(): void {
            GlobalStates.sidebarRightOpen = false;
        }

        function open(): void {
            GlobalStates.sidebarRightOpen = true;
        }

        // calendar, to-do and timer are island pages now; asking for one opens nothing and says where it went
        function drawer(page: string): string {
            const moved = {
                "calendar": "island pageWith day calendar",
                "todo": "island pageWith day todo",
                "timer": "island page timer"
            };
            if (page in moved)
                return `${page} is on the island now: qs ipc call ${moved[page]}`;
            root.showDrawer(page);
            return "";
        }
    }

    IpcHandler {
        target: "controlCenter"

        function toggle(): void {
            GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
        }

        function open(): void {
            GlobalStates.sidebarRightOpen = true;
        }

        function close(): void {
            GlobalStates.sidebarRightOpen = false;
        }

        // the player moved to the island; a script that still asks for it lands on it
        function module(name: string): void {
            if (name === "nowPlaying")
                GlobalStates.islandPageRequested("media", null);
            else
                root.showModule(name);
        }
    }

    GlobalShortcut {
        name: "controlCenterToggle"
        description: "Toggles the right panel on press (the old Control Center name)"

        onPressed: GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen
    }

    GlobalShortcut {
        name: "sidebarRightToggle"
        description: "Toggles right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = !GlobalStates.sidebarRightOpen;
        }
    }
    GlobalShortcut {
        name: "sidebarRightOpen"
        description: "Opens right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = true;
        }
    }
    GlobalShortcut {
        name: "sidebarRightClose"
        description: "Closes right sidebar on press"

        onPressed: {
            GlobalStates.sidebarRightOpen = false;
        }
    }

}
