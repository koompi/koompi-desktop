import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar
import qs.modules.koompi.island.peek
import "vim-keys.js" as Vim

// One window across the screen from the bar's lower edge, on the focused screen at rest. With a bar it stays shown at
// rest, empty and taking no input, and the island comes out from under the edge inside the clip, as the right panel
// does. With island.tab on, attached, at rest the island is its tab, a strip of the bar let down under its centre with
// a chevron in it, and it grows out of the tab and back into it, one shape. The window spans the screen, so a change of
// its size never moves what is drawn in it.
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
    readonly property bool fullscreen: win.island.fullscreen
    readonly property bool attached: win.island.attached && win.bar !== null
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

    readonly property var bar: win.island.bar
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
    readonly property real targetWidth: win.face === "peek"
        ? Math.min(Math.max(peekRow.implicitWidth, IslandMetrics.peekMinWidth), IslandMetrics.peekMaxWidth, win.maxBodyWidth)
        : Math.max(stack.implicitWidth, dots.implicitWidth) + 2 * win.pad
    readonly property real targetHeight: win.face === "peek" ? peekRow.implicitHeight : stack.implicitHeight + win.dotsHeight + 2 * win.pad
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

    // at rest and attached the island is its tab: the shape goes from the tab to the face on the reveal and back
    readonly property bool tabbed: win.island.tabShown
    readonly property bool resting: !win.wanted && win.reveal <= 0
    readonly property real drawnWidth: win.tabbed ? IslandMetrics.tabWidth + (win.bodyWidth - IslandMetrics.tabWidth) * win.reveal : win.bodyWidth
    readonly property real drawnHeight: win.tabbed ? IslandMetrics.tabHeight + (win.bodyHeight - IslandMetrics.tabHeight) * win.reveal : win.bodyHeight
    readonly property real drawnRadius: win.tabbed ? IslandMetrics.tabRadius + (win.faceRadius - IslandMetrics.tabRadius) * win.reveal : win.faceRadius
    readonly property real drawnFillet: win.tabbed ? IslandMetrics.tabFillet + (IslandMetrics.fillet - IslandMetrics.tabFillet) * win.reveal : IslandMetrics.fillet
    // the page against the tab's glyph, one weight: it rides the grow, or with Reduce Motion, where the shape does not
    // grow, a fade of its own on the effects role
    readonly property bool still: Appearance.animation.elementMoveEnter.duration <= 0
    property real fadeIn: win.wanted && win.reveal >= 1 ? 1 : 0
    Behavior on fadeIn {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    readonly property real bloom: win.still ? win.fadeIn : win.reveal
    // the height the window asks for: at rest the tab's pointer target, else the island's room. It keeps the
    // most it has asked on this screen: hyprland draws a resized layer's old frame once, squashed into a smaller window
    // and its last row smeared down a taller one, and that frame would show the tab torn
    readonly property real asked: win.resting ? Math.max(IslandMetrics.tabHeight + 1, IslandMetrics.tabTarget) : Math.ceil(win.resize.roomHeight) + win.gap + Appearance.sizes.elevationMargin
    property real kept: 0
    onAskedChanged: win.kept = Math.max(win.kept, win.asked)

    // attached, the island is the bar's own surface grown down: what the bar draws, every frame of its fades, never a
    // tint of its own, so where the two meet there is no edge
    readonly property color barFill: win.bar?.barSurface ?? "transparent"
    // and while it is out, it holds the bar's tint up to what its band asks (BarFloor), from the frame the reveal starts
    readonly property BarHang hang: BarHang {
        bar: win.attached ? win.bar : null
        out: win.wanted && revealMotion.targetValue > 0
        top: win.bottomBar ? (win.screen?.height ?? 0) - win.island.edge - win.bodyHeight : win.island.edge
        bottom: win.bottomBar ? (win.screen?.height ?? 0) - win.island.edge : win.island.edge + win.bodyHeight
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
        const arrow = Vim.arrow(event);
        const digit = ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_9 ? win.availablePages()[event.key - Qt.Key_1] ?? "" : "";
        if (event.key === Qt.Key_Escape) {
            win.island.close();
        } else if (ctrl && (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)) {
            win.island.hold();
            win.island.nextPage(back ? -1 : 1);
        } else if ((arrow === Qt.Key_Left || arrow === Qt.Key_Right) && !win.typing()) {
            win.island.hold();
            win.island.nextPage(arrow === Qt.Key_Left ? -1 : 1);
        } else if (digit.length > 0) {
            // Ctrl and a digit: the page row's marks by position (1 to 5 today), as the row's tips say; it works while typing
            win.island.hold();
            win.island.switchTo(digit);
        } else {
            return;
        }
        event.accepted = true;
    }

    // A grab signed up before the surface is mapped is cleared at once, and that reads as a click away:
    // the island's first open, building its window, closed itself. So wait for the mapped window.
    function updateDismissable(): void {
        if (win.backingWindowVisible && GlobalStates.islandOpen)
            GlobalFocusGrab.addDismissable(win);
        else
            GlobalFocusGrab.removeDismissable(win);
    }

    // both from the island's screen, never this window's own (see Island.qml)
    screen: win.island.screen
    visible: win.wanted || win.reveal > 0 || win.island.restMapped
    color: "transparent"
    WlrLayershell.namespace: "quickshell:island"
    WlrLayershell.layer: WlrLayer.Overlay
    // open however it was opened, by hover too, the shell's grab brings it the keyboard and a click away ends it
    WlrLayershell.keyboardFocus: GlobalStates.islandOpen ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // no zone of its own, and none it waits on: it starts where the island says the edge is, windows keep theirs
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: !win.bottomBar
        bottom: win.bottomBar
        left: true
        right: true
    }
    margins {
        top: win.bottomBar ? 0 : win.island.edge
        bottom: win.bottomBar ? win.island.edge : 0
    }
    // the width asked for is only the room the reveal waits on; the window spans the screen
    implicitWidth: Math.ceil(win.resize.roomWidth) + 2 * win.margin
    implicitHeight: Math.max(win.kept, win.asked)
    mask: Region {
        id: inputRegion
        // at rest the tab alone; a peek lets the pointer through, but a notice, which a click opens
        item: win.resting ? (win.tabbed ? tab.hit : null) : win.island.state === "peek" && !win.island.peekSpec?.open ? null : card
    }

    // a window made for an open is drawn a frame or more later, and one that grows from the tab gets its room a frame
    // or more later: the card moves from the first frame that has both, or its first frames are cut by the edge
    property bool presented: false
    readonly property bool roomy: win.width >= win.implicitWidth && win.height >= win.implicitHeight
    function follow(): void {
        const to = !win.wanted ? 0 : win.presented && win.roomy ? 1 : -1;
        if (to >= 0 && to !== revealMotion.targetValue)
            win.reveal = to;
    }
    Connections {
        target: card.Window.window
        enabled: !win.presented
        function onFrameSwapped() {
            win.presented = true;
            win.follow();
        }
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
    onBackingWindowVisibleChanged: {
        if (!win.backingWindowVisible)
            win.presented = false;
        win.updateDismissable();
    }
    Connections {
        target: win.island
        // a new screen is a new surface, with no old frame to draw
        function onScreenChanged() {
            win.kept = 0;
        }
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
            // tabbed it grows out of the tab in place; otherwise it comes out from under the bar, whole, and goes back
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

            BarDropShape {
                id: shape
                anchors.fill: parent
                bodyWidth: win.drawnWidth
                bodyHeight: win.drawnHeight
                fillet: win.drawnFillet
                detach: win.morph
                flipped: win.bottomBar
                radius: win.drawnRadius
                fill: win.barFill
                glass: true
                glassAt: Qt.point(card.x, (win.bottomBar ? (win.screen?.height ?? 0) - win.island.edge - win.height : win.island.edge) + card.y)
            }

            Item {
                id: body
                x: shape.f
                width: win.drawnWidth
                height: win.drawnHeight
                // at rest the tab's target reaches past it, and a clip would keep the pointer from it there
                clip: !win.resting

                IslandTab {
                    id: tab
                    island: win.island
                    visible: win.tabbed
                    flipped: win.bottomBar
                    ink: win.scheme.fg
                    rest: 1 - win.bloom
                    // open, only the padding where the tab was, so the page keeps every click of its own
                    hitHeight: win.resting ? IslandMetrics.tabTarget : win.pad
                    z: 1
                    x: Math.round((body.width - tab.width) / 2)
                    y: win.bottomBar ? body.height - tab.height : 0
                }

                // laid out at the island's size and uncovered as the tab grows, so nothing reflows on the way
                Item {
                    id: content
                    objectName: "islandContent"
                    width: win.bodyWidth
                    height: win.bodyHeight
                    x: Math.round((body.width - content.width) / 2)
                    y: win.bottomBar ? body.height - content.height : 0
                    opacity: win.tabbed ? win.bloom : 1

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
