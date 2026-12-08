import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.island.peek

// The island (docs/design/island-2026-11.md): chips in the bar at rest, a peek under the bar, one page when open.
// Open, it has the keyboard however it was opened. Hover opens it until the pointer leaves; a key it takes, IPC or a
// click holds it until Escape or a click away.
Scope {
    id: root

    readonly property bool allowed: Config.options.island.enable && !GlobalStates.screenLocked
    // a peek is the on-screen display, so it outlives island.enable; only the lock hides it
    readonly property bool peekAllowed: !GlobalStates.screenLocked
    readonly property bool opened: GlobalStates.islandOpen
    readonly property string state: root.opened ? "open" : peekHost.active ? "peek" : "rest"
    readonly property bool built: surface.item !== null
    readonly property var window: surface.item
    readonly property var peekSpec: peekHost.spec
    readonly property IslandPages pages: IslandPages {}
    // a fullscreen window over the bar on the screen the island is on, as its window reads it: never the window's own
    // screen, which quickshell 0.3.2 changes while it is still building the window there (a visibility read from it
    // crashed the shell)
    readonly property bool fullscreen: FullscreenCover.covers(root.screen)
    readonly property bool barHere: {
        const list = Config.options.bar.screenList;
        return !list || list.length === 0 || list.includes(root.screen?.name);
    }
    readonly property var bar: BarSurface.bars[root.screen?.name ?? ""] ?? null
    // the bar's own surface along the screen's edge, as it is set up: the island hangs from it
    readonly property bool barEdge: root.barHere && !Config.options.bar.vertical && Config.options.bar.cornerStyle !== 1
        && !Config.options.bar.autoHide.enable && Config.options.bar.showBackground && !root.fullscreen
    readonly property bool attached: GlobalStates.barOpen && root.barEdge
    // where the window starts: the bar's lower edge, as far down as the bar keeps windows, or the screen's edge. The
    // window keeps to no zone of its own: quickshell 0.3.2 drops a change of zone made while it rebuilds the window
    // on another screen, and the window rebuilt that way stayed at the old edge
    readonly property real edge: root.fullscreen || !root.bar ? 0 : (root.bar.exclusiveZone ?? Appearance.sizes.barHeight)
    // with a bar the window stays built and shown at rest, empty and taking no input, so an open or a peek maps no
    // layer: one mapped or unmapped while another surface holds the shell's grab (the right panel) ended that grab, and
    // a window mapped for an open starts it a frame or more late. The pages are built only while they are wanted
    readonly property bool restWanted: root.allowed && root.bar !== null
    // with island.tab on, at rest and attached the island is its tab, under the bar's centre
    readonly property bool tabShown: root.restWanted && Config.options.island.tab && root.attached
    // the window stays up while the bar is only hidden, so the bar coming back makes no window in the middle of the
    // morph; it goes over a fullscreen window
    readonly property bool restMapped: root.restWanted && root.barEdge
    readonly property bool pagesLive: surface.open || surface._held

    property string page: "media"
    property var pageArg: ""
    property int showSerial: 0
    property bool held: false
    property var screen: null
    property bool chipHovered: false
    property bool windowHovered: false
    property bool priming: false
    property bool _showing: false
    property string _hoverPage: ""
    property var _hoverScreen: null
    property bool _peekWhileOff: false

    function focusedScreen(): var {
        return Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0] ?? null;
    }

    // at rest the tab sits on the focused screen's bar; an island on its way in or out stays where it is
    function followFocus(): void {
        if (root.state === "rest" && (root.window?.reveal ?? 0) <= 0)
            root.screen = root.focusedScreen();
    }

    // the page instances live in the window, so asking about one builds the window, unmapped
    function available(id: string): bool {
        if (!root.allowed || !root.pages.component(id))
            return false;
        root.priming = true;
        const ok = surface.item?.pageAvailable(id) ?? false;
        root.priming = false;
        return ok;
    }

    // Now Playing while something plays, else the first other page there is
    function defaultPage(): string {
        if (MprisController.hasActiveMedia && root.available("media"))
            return "media";
        return root.pages.rows.find(r => r.id !== "media" && root.available(r.id))?.id ?? "media";
    }

    function show(id: string, arg: var, screen: var, hover: bool): bool {
        if (!root.allowed || !root.pages.row(id))
            return false;
        root.screen = screen ?? (root.opened ? root.screen : root.focusedScreen());
        if (!root.available(id))
            return false;
        dwell.stop();
        root.page = id;
        root.pageArg = arg ?? "";
        root.held = !hover || (root.opened && root.held);
        root.showSerial++;
        root._showing = true;
        GlobalStates.islandOpen = true;
        root._showing = false;
        return true;
    }

    function open(): void {
        root.show(root.defaultPage(), "", null, false);
    }

    function close(): void {
        GlobalStates.islandOpen = false;
    }

    function toggle(): void {
        if (root.opened)
            root.close();
        else
            root.open();
    }

    // a page key: the same page, held open with the same aim, closes; anything else shows it
    function togglePage(id: string, arg: var, screen: var): void {
        if (root.opened && root.held && root.page === id && String(root.pageArg) === String(arg ?? ""))
            root.close();
        else
            root.show(id, arg, screen, false);
    }

    function switchTo(id: string): void {
        if (root.opened && id !== root.page)
            root.show(id, "", root.screen, !root.held);
    }

    function nextPage(step: int): void {
        const ids = surface.item?.availablePages() ?? [];
        if (ids.length < 2)
            return;
        const at = Math.max(0, ids.indexOf(root.page));
        root.switchTo(ids[(at + step + ids.length) % ids.length]);
    }

    function hold(): void {
        if (root.opened && !root.held)
            root.held = true;
    }

    function peek(spec: var): void {
        if (root.opened || !root.peekAllowed)
            return;
        if (!peekHost.active)
            root.screen = root.focusedScreen();
        if (!root.allowed)
            root._peekWhileOff = true;
        peekHost.show(spec);
    }

    function chipHover(id: string, screen: var, hovered: bool): void {
        root.chipHovered = hovered;
        if (!hovered) {
            dwell.stop();
            root.leaveSoon();
            return;
        }
        grace.stop();
        if (!Config.options.island.hoverOpen || (root.opened && (root.held || root.page === id)))
            return;
        root._hoverPage = id;
        root._hoverScreen = screen;
        dwell.restart();
    }

    function leaveSoon(): void {
        if (root.opened && !root.held && !root.chipHovered && !root.windowHovered)
            grace.restart();
    }

    onWindowHoveredChanged: {
        if (root.windowHovered)
            grace.stop();
        else
            root.leaveSoon();
    }

    onAllowedChanged: {
        root._peekWhileOff = peekHost.active;
        if (!root.allowed)
            root.close();
    }

    onPeekAllowedChanged: {
        if (!root.peekAllowed)
            peekHost.cancel();
    }

    Component.onCompleted: root.followFocus()
    Connections {
        target: Hyprland
        function onFocusedMonitorChanged() {
            root.followFocus();
        }
    }
    Connections {
        target: GlobalStates

        function onIslandOpenChanged() {
            if (!GlobalStates.islandOpen) {
                root.held = false;
                dwell.stop();
                grace.stop();
                return;
            }
            if (!root._showing && !root.show(root.defaultPage(), "", null, false)) {
                GlobalStates.islandOpen = false;
                return;
            }
            Notifications.timeoutAll();
            peekHost.cancel();
        }
        function onIslandPageRequested(page: string, screen: var) {
            root.togglePage(page, "", screen);
        }
        function onIslandChipHovered(page: string, screen: var, hovered: bool) {
            root.chipHover(page, screen, hovered);
        }
        function onIslandPeekRequested(spec: var) {
            root.peek(spec);
        }
    }

    Timer {
        id: dwell
        interval: IslandMetrics.hoverDwell
        onTriggered: root.show(root._hoverPage, "", root._hoverScreen, true)
    }

    Timer {
        id: grace
        interval: IslandMetrics.leaveGrace
        onTriggered: {
            if (root.opened && !root.held && !root.chipHovered && !root.windowHovered)
                root.close();
        }
    }

    PeekHost {
        id: peekHost
        island: root
    }

    LazySurface {
        id: surface
        open: root.state !== "rest" || root.priming
        // locked, or turned off with no peek since, drops a warm window too
        active: (open || _held || root.restWanted) && root.peekAllowed && (root.allowed || root._peekWhileOff)
        component: IslandWindow {
            island: root
        }
    }

    IpcHandler {
        target: "island"

        readonly property string state: root.state
        readonly property string current: root.opened ? root.page : ""
        readonly property bool built: root.built

        function toggle(): void {
            root.toggle();
        }
        function open(): void {
            root.open();
        }
        function close(): void {
            root.close();
        }
        function page(id: string): void {
            root.show(id, "", null, false);
        }
        function pageWith(id: string, arg: string): void {
            root.show(id, arg, null, false);
        }
        // progress 0 to 100, below 0 for no bar; ms 0 or less for osd.timeout
        function peek(icon: string, text: string, progress: int, ms: int): void {
            root.peek({
                "id": "ipc",
                "icon": icon,
                "text": text,
                "progress": progress < 0 ? -1 : Math.min(progress, 100) / 100,
                "duration": ms
            });
        }
    }

    GlobalShortcut {
        name: "islandToggle"
        description: "Toggles the island: Now Playing while something plays, else the first other page"
        onPressed: root.toggle()
    }
    GlobalShortcut {
        name: "islandMedia"
        description: "Opens the island on Now Playing; again closes it"
        onPressed: root.togglePage("media", "", null)
    }
    GlobalShortcut {
        name: "islandCalendar"
        description: "Opens the island's Day page on the calendar; again closes it"
        onPressed: root.togglePage("day", "calendar", null)
    }
    GlobalShortcut {
        name: "islandTodo"
        description: "Opens the island's Day page on the to-do field; again closes it"
        onPressed: root.togglePage("day", "todo", null)
    }
    GlobalShortcut {
        name: "islandTimer"
        description: "Opens the island on the timer; again closes it"
        onPressed: root.togglePage("timer", "", null)
    }
    GlobalShortcut {
        name: "islandAsk"
        description: "Opens the island on Ask; again closes it"
        onPressed: root.togglePage("ask", "", null)
    }
}
