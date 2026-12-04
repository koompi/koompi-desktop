import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar
import qs.modules.koompi.island.peek

// One window under the bar's centre. It respects the bar's exclusive zone, so the compositor starts it at the
// bar's lower edge; the island comes out from beneath that edge inside the clip, as the right panel does.
PanelWindow {
    id: win

    required property var island
    // 0 tucked under the bar, 1 fully out
    property real reveal: 0
    readonly property bool wanted: win.island.state !== "rest"
    property string face: "open"
    readonly property int keyboardFocus: WlrLayershell.keyboardFocus
    readonly property bool takesInput: inputRegion.item !== null

    readonly property bool bottomBar: Config.options.bar.bottom && !Config.options.bar.vertical
    readonly property bool fullscreen: Hyprland.monitorFor(win.island.screen)?.activeWorkspace?.toplevels.values.some(w => w.wayland?.fullscreen) ?? false
    readonly property bool barHere: {
        const list = Config.options.bar.screenList;
        return !list || list.length === 0 || list.includes(win.island.screen?.name);
    }
    readonly property bool attached: GlobalStates.barOpen && win.barHere && !Config.options.bar.vertical && Config.options.bar.cornerStyle !== 1
        && !Config.options.bar.autoHide.enable && Config.options.bar.showBackground && !win.fullscreen
    readonly property real gap: Appearance.sizes.hyprlandGapsOut
    readonly property real side: win.attached ? IslandMetrics.fillet : Appearance.sizes.elevationMargin
    // room for the fillets attached and the shadow detached, the same through the morph so the window holds still
    readonly property real margin: Math.max(IslandMetrics.fillet, Appearance.sizes.elevationMargin)
    readonly property real offset: win.gap * win.morph
    readonly property real pad: IslandMetrics.padding
    readonly property real maxBodyWidth: (win.screen?.width ?? 0) - 2 * win.gap - 2 * win.side
    readonly property real maxBodyHeight: (win.screen?.height ?? 0) - Appearance.sizes.barHeight - 2 * win.gap - Appearance.sizes.elevationMargin
    // the page row and the step between it and the page
    readonly property real dotsHeight: dots.visible ? dots.implicitHeight + Appearance.spacing.small : 0
    // what a tip points out of
    readonly property Item tipSurface: card

    readonly property var bar: BarSurface.bars[win.island.screen?.name ?? ""] ?? null
    // 0 attached, 1 detached: the shape, its fill and the colours go between on the reveal's role
    property real morph: win.attached ? 0 : 1
    Behavior on morph {
        enabled: win.visible
        NumberAnimation {
            duration: Appearance.animation.elementMoveEnter.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
        }
    }
    readonly property IslandScheme scheme: IslandScheme {
        bar: win.bar?.barScheme ?? null
        detached: !win.attached
        detach: win.morph
    }
    // at rest and attached the island is its tab; it grows out of it and back into it with the reveal
    readonly property bool tabbed: Config.options.island.tab && win.island.allowed && win.bar !== null && win.attached
    readonly property bool resting: win.tabbed && !win.wanted && win.reveal <= 0

    readonly property real targetWidth: win.face === "peek"
        ? Math.min(Math.max(peekRow.implicitWidth, IslandMetrics.peekMinWidth), IslandMetrics.peekMaxWidth, win.maxBodyWidth)
        : Math.max(stack.implicitWidth, dots.implicitWidth) + 2 * win.pad
    readonly property real targetHeight: win.face === "peek" ? IslandMetrics.peekHeight : stack.implicitHeight + win.dotsHeight + 2 * win.pad
    readonly property real faceRadius: win.face === "peek" ? Appearance.rounding.normal : Appearance.rounding.large
    // the island holds its size until it is out, then follows the page
    readonly property bool settled: win.visible && win.reveal > 0
    readonly property IslandResize resize: IslandResize {
        targetWidth: win.targetWidth
        targetHeight: win.targetHeight
        page: win.island.page
        pages: stack.rows.map(r => r.id)
        live: win.settled
        hasRoom: () => win.roomy
        holdWidth: win.face === "open" ? Math.max(stack.widest, dots.implicitWidth) + 2 * win.pad : 0
        holdHeight: win.face === "open" ? stack.tallest + win.dotsHeight + 2 * win.pad : 0
    }
    readonly property real bodyWidth: win.resize.width
    readonly property real bodyHeight: win.resize.height
    readonly property real drawnWidth: win.tabbed ? IslandMetrics.tabWidth + (win.bodyWidth - IslandMetrics.tabWidth) * win.reveal : win.bodyWidth
    readonly property real drawnHeight: win.tabbed ? IslandMetrics.tabHeight + (win.bodyHeight - IslandMetrics.tabHeight) * win.reveal : win.bodyHeight
    readonly property real drawnRadius: win.tabbed ? IslandMetrics.tabRadius + (win.faceRadius - IslandMetrics.tabRadius) * win.reveal : win.faceRadius

    // the wallpaper under where the island is going, never a frame of its resize: the tint moves once per page,
    // from the frame the card starts to move
    BarCutFill {
        id: cut
        readonly property real band: win.tabbed && !win.wanted ? IslandMetrics.tabHeight : win.resize.goalHeight
        readonly property real edge: win.bottomBar ? (win.screen?.height ?? 0) - Appearance.sizes.barHeight : Appearance.sizes.barHeight
        screen: win.screen
        top: win.bottomBar ? cut.edge - cut.band : cut.edge
        bottom: win.bottomBar ? cut.edge : cut.edge + cut.band
    }

    function pageAvailable(id: string): bool {
        return stack.isAvailable(id);
    }

    function availablePages(): var {
        return stack.available.map(r => r.id);
    }

    function typing(): bool {
        const item = keys.Window.activeFocusItem;
        return !!item && "cursorPosition" in item && "selectByMouse" in item;
    }

    function handleKey(event: var): void {
        const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
        const back = event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) !== 0;
        if (event.key === Qt.Key_Escape)
            win.island.close();
        else if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab))
            win.island.nextPage(back ? -1 : 1);
        else if ((event.key === Qt.Key_Left || event.key === Qt.Key_Right) && !win.typing())
            win.island.nextPage(event.key === Qt.Key_Left ? -1 : 1);
        else
            return;
        event.accepted = true;
    }

    // A grab signed up before the surface is mapped is cleared at once, and that reads as a click away:
    // the island's first open, building its window, closed itself. So wait for the mapped window.
    function updateDismissable(): void {
        if (win.backingWindowVisible && win.island.held && GlobalStates.islandOpen)
            GlobalFocusGrab.addDismissable(win);
        else
            GlobalFocusGrab.removeDismissable(win);
    }

    screen: win.island.screen
    visible: win.wanted || win.reveal > 0 || win.tabbed
    color: "transparent"
    WlrLayershell.namespace: "quickshell:island"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: win.island.held && GlobalStates.islandOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // over a fullscreen window the bar's zone is gone; the island takes the screen's edge
    exclusionMode: win.fullscreen ? ExclusionMode.Ignore : ExclusionMode.Normal
    anchors {
        top: !win.bottomBar
        bottom: win.bottomBar
    }
    implicitWidth: (win.resting ? IslandMetrics.tabWidth : Math.ceil(win.resize.roomWidth)) + 2 * win.margin
    implicitHeight: (win.resting ? IslandMetrics.tabHeight : Math.ceil(win.resize.roomHeight)) + win.gap + Appearance.sizes.elevationMargin
    mask: Region {
        id: inputRegion
        // a peek lets the pointer through, but a notice, which a click opens
        item: win.island.state === "peek" && !win.island.peekSpec?.open ? null : win.tabbed && !win.wanted ? shape.body : card
    }

    // tabbed the window grows from the tab's size, and the compositor gives it the room a frame or more later:
    // the reveal waits for it, or its first frames are cut by the window's edge
    readonly property bool roomy: win.width >= win.implicitWidth && win.height >= win.implicitHeight
    function follow(): void {
        const to = !win.wanted ? 0 : win.roomy || !win.tabbed ? 1 : -1;
        if (to >= 0 && to !== revealMotion.targetValue)
            win.reveal = to;
    }
    onWantedChanged: {
        if (win.wanted)
            Qt.callLater(win.follow);
        else
            win.follow();
    }
    onRoomyChanged: {
        win.follow();
        win.resize.go();
    }
    onRevealChanged: {
        if (win.reveal <= 0)
            win.island.followFocus();
    }
    Component.onCompleted: {
        if (win.island.state !== "rest")
            win.face = win.island.state;
        Qt.callLater(win.follow);
    }
    Component.onDestruction: GlobalFocusGrab.removeDismissable(win)
    Behavior on reveal {
        id: revealMotion
        // keyed to where the reveal goes: onWantedChanged writes it before a binding on wanted has updated
        NumberAnimation {
            duration: revealMotion.targetValue > 0 ? Appearance.animation.elementMoveEnter.duration : Appearance.animation.elementMoveExit.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: revealMotion.targetValue > 0 ? Appearance.animationCurves.emphasizedDecel : Appearance.animationCurves.emphasizedAccel
        }
    }

    onVisibleChanged: win.updateDismissable()
    onBackingWindowVisibleChanged: win.updateDismissable()
    Connections {
        target: win.island
        function onStateChanged() {
            if (win.island.state !== "rest")
                win.face = win.island.state;
        }
        function onHeldChanged() {
            win.updateDismissable();
        }
    }
    Connections {
        target: GlobalStates
        function onIslandOpenChanged() {
            win.updateDismissable();
        }
    }
    Connections {
        target: GlobalFocusGrab
        function onDismissed() {
            if (win.island.held)
                win.island.close();
        }
    }

    Item {
        anchors.fill: parent
        clip: true

        Item {
            id: card
            // tabbed it grows from the tab in place; otherwise it comes out from under the bar
            readonly property real travel: win.tabbed ? 0 : card.height + win.offset

            width: shape.implicitWidth
            height: win.drawnHeight
            x: Math.round((win.width - card.width) / 2)
            y: Math.round(win.bottomBar ? win.height - win.offset - card.height + (1 - win.reveal) * card.travel : win.offset - (1 - win.reveal) * card.travel)

            // on the card, not on the layer over it: a hover watcher on top takes the hover from every control under
            // it, so no button lit and no tip came up; on the card it is hovered whenever anything in it is
            HoverHandler {
                onHoveredChanged: win.island.windowHovered = hovered
            }

            // on top, so it sees every press; PointHandler only watches, so the press still lands on the page
            Item {
                anchors.fill: parent
                z: 100
                PointHandler {
                    onActiveChanged: {
                        if (active)
                            win.island.hold();
                    }
                }
            }

            IslandShape {
                id: shape
                anchors.fill: parent
                bodyWidth: win.drawnWidth
                bodyHeight: win.drawnHeight
                fillet: IslandMetrics.fillet
                detach: win.morph
                flipped: win.bottomBar
                radius: win.drawnRadius
                fill: cut.color
            }

            Item {
                id: body
                x: shape.f
                width: win.drawnWidth
                height: win.drawnHeight
                clip: true

                IslandTab {
                    id: tab
                    island: win.island
                    visible: win.tabbed
                    flipped: win.bottomBar
                    ink: win.scheme.fg
                    rest: 1 - win.reveal
                    z: 1
                    x: Math.round((body.width - tab.width) / 2)
                    y: win.bottomBar ? body.height - tab.height : 0
                    width: IslandMetrics.tabWidth
                    height: IslandMetrics.tabHeight
                }

                // laid out at the island's size and uncovered as the tab grows, so nothing reflows on the way
                Item {
                    id: content
                    objectName: "islandContent"
                    width: win.bodyWidth
                    height: win.bodyHeight
                    x: Math.round((body.width - content.width) / 2)
                    y: win.bottomBar ? body.height - content.height : 0
                    opacity: win.tabbed ? win.reveal : 1

                    PeekRow {
                        id: peekRow
                        anchors.fill: parent
                        icon: win.island.peekSpec?.icon ?? ""
                        text: win.island.peekSpec?.text ?? ""
                        progress: win.island.peekSpec?.progress ?? -1
                        opacity: win.face === "peek" ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                    }

                    FocusScope {
                        id: keys
                        anchors.fill: parent
                        focus: true
                        opacity: win.face === "open" ? 1 : 0
                        visible: opacity > 0
                        Behavior on opacity {
                            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
                        }
                        Keys.onPressed: event => win.handleKey(event)

                        // the card is laid out from the edge it hangs from: the pages there, the row riding the far
                        // edge, and a page cut where the row begins, never under it
                        IslandPageStack {
                            id: stack
                            island: win.island
                            motion: win.resize
                            focus: true
                            clip: true
                            width: content.width
                            height: dots.visible ? dots.y : content.height
                            // the window's centre line, so a page and the row stay put while the card moves past them
                            middle: win.width / 2 - card.x - body.x - content.x
                            inset: win.bottomBar && dots.visible ? Appearance.spacing.small : win.pad
                            fromFoot: win.bottomBar
                            maxWidth: win.maxBodyWidth - 2 * win.pad
                            maxHeight: win.maxBodyHeight - win.dotsHeight - 2 * win.pad
                        }

                        IslandPageDots {
                            id: dots
                            island: win.island
                            motion: win.resize
                            rows: stack.available
                            x: Math.round(stack.middle - dots.width / 2)
                            y: content.height - win.pad - dots.height
                        }
                    }
                }
            }
        }
    }
}
