import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs
import qs.services
import qs.modules.common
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
    readonly property bool fullscreen: Hyprland.monitorFor(win.screen)?.activeWorkspace?.toplevels.values.some(w => w.wayland?.fullscreen) ?? false
    readonly property bool barHere: {
        const list = Config.options.bar.screenList;
        return !list || list.length === 0 || list.includes(win.screen?.name);
    }
    readonly property bool attached: GlobalStates.barOpen && win.barHere && !Config.options.bar.vertical && Config.options.bar.cornerStyle !== 1
        && !Config.options.bar.autoHide.enable && Config.options.bar.showBackground && !win.fullscreen
    readonly property real gap: Appearance.sizes.hyprlandGapsOut
    readonly property real fillet: win.attached ? IslandMetrics.fillet : 0
    readonly property real side: win.attached ? win.fillet : Appearance.sizes.elevationMargin
    readonly property real offset: win.attached ? 0 : win.gap
    readonly property real pad: IslandMetrics.padding
    readonly property real maxBodyWidth: (win.screen?.width ?? 0) - 2 * win.gap - 2 * win.side
    readonly property real maxBodyHeight: (win.screen?.height ?? 0) - Appearance.sizes.barHeight - 2 * win.gap - Appearance.sizes.elevationMargin
    readonly property real dotsHeight: dots.visible ? dots.implicitHeight : 0

    readonly property real targetWidth: win.face === "peek"
        ? Math.min(Math.max(peekRow.implicitWidth, IslandMetrics.peekMinWidth), IslandMetrics.peekMaxWidth, win.maxBodyWidth)
        : Math.max(stack.implicitWidth, dots.implicitWidth) + 2 * win.pad
    readonly property real targetHeight: win.face === "peek" ? IslandMetrics.peekHeight : stack.implicitHeight + win.dotsHeight + 2 * win.pad
    // the island holds its size until it is out, then follows the page
    readonly property bool settled: win.visible && win.reveal > 0
    property real bodyWidth: win.targetWidth
    property real bodyHeight: win.targetHeight
    Behavior on bodyWidth {
        enabled: win.settled
        animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
    }
    Behavior on bodyHeight {
        enabled: win.settled
        animation: Appearance.animation.elementResize.numberAnimation.createObject(this)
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
    visible: win.wanted || win.reveal > 0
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
    implicitWidth: Math.ceil(Math.max(win.targetWidth, win.bodyWidth)) + 2 * win.side
    implicitHeight: Math.ceil(Math.max(win.targetHeight, win.bodyHeight)) + win.offset + (win.attached ? 0 : Appearance.sizes.elevationMargin)
    mask: Region {
        id: inputRegion
        item: win.island.state === "peek" ? null : card
    }

    onWantedChanged: win.reveal = win.wanted ? 1 : 0
    Component.onCompleted: {
        if (win.island.state !== "rest")
            win.face = win.island.state;
        Qt.callLater(() => win.reveal = win.wanted ? 1 : 0);
    }
    Component.onDestruction: GlobalFocusGrab.removeDismissable(win)
    Behavior on reveal {
        NumberAnimation {
            duration: win.wanted ? Appearance.animation.elementMoveEnter.duration : Appearance.animation.elementMoveExit.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: win.wanted ? Appearance.animationCurves.emphasizedDecel : Appearance.animationCurves.emphasizedAccel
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
            readonly property real travel: card.height + win.offset

            width: shape.implicitWidth
            height: win.bodyHeight
            x: Math.round((win.width - card.width) / 2)
            y: Math.round(win.bottomBar ? win.height - win.offset - card.height + (1 - win.reveal) * card.travel : win.offset - (1 - win.reveal) * card.travel)

            // on top, so it sees every press; PointHandler only watches, so the press still lands on the page
            Item {
                anchors.fill: parent
                z: 100
                HoverHandler {
                    onHoveredChanged: win.island.windowHovered = hovered
                }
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
                bodyWidth: win.bodyWidth
                bodyHeight: win.bodyHeight
                fillet: win.fillet
                attached: win.attached
                flipped: win.bottomBar
                radius: win.face === "peek" ? Appearance.rounding.normal : Appearance.rounding.large
            }

            Item {
                id: body
                x: win.fillet
                width: win.bodyWidth
                height: win.bodyHeight
                clip: true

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

                    IslandPageStack {
                        id: stack
                        island: win.island
                        focus: true
                        x: Math.round((body.width - stack.width) / 2)
                        y: win.pad
                        width: stack.implicitWidth
                        height: stack.implicitHeight
                        maxWidth: win.maxBodyWidth - 2 * win.pad
                        maxHeight: win.maxBodyHeight - win.dotsHeight - 2 * win.pad
                    }

                    IslandPageDots {
                        id: dots
                        island: win.island
                        rows: stack.available
                        x: Math.round((body.width - dots.width) / 2)
                        y: stack.y + stack.height
                    }
                }
            }
        }
    }
}
