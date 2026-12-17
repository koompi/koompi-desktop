import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar
import qs.modules.koompi.island

// The apps card's window, at the screen's top left. It respects the bar's exclusive zone, so the compositor starts it
// at the bar's lower edge and the screen's left one. The card slides out of the screen's edge inside the window's clip,
// on the right panel's entry and exit roles, its top on the bar's edge every frame, and goes back the same way.
// Its screen, and everything that decides whether it shows, come from LaunchpadState and the bar there, never from this
// window's own `screen`: quickshell 0.3.2 changes that while it is still building the window, and a visibility read
// from it crashed the shell (the island's tab, 2026-12-04).
PanelWindow {
    id: win

    readonly property var target: LaunchpadState.screen
    readonly property bool wanted: LaunchpadState.wanted
    // 0 inside the screen's edge, 1 out
    property real reveal: 0
    // with reduce motion the card does not move: it fades, on the shortest step
    property real fade: 0

    readonly property bool bottomBar: Config.options.bar.bottom && !Config.options.bar.vertical
    readonly property bool fullscreen: FullscreenCover.covers(win.target)
    readonly property bool barHere: {
        const list = Config.options.bar.screenList;
        return !list || list.length === 0 || list.includes(win.target?.name);
    }
    readonly property var bar: BarSurface.bars[win.target?.name ?? ""] ?? null
    // the bar's own surface along the screen's edge, as the island takes it: a floating, vertical, auto-hidden or bare
    // bar, a full screen window or no bar leave the card floating, a gap in from the corner
    readonly property bool barEdge: win.barHere && !Config.options.bar.vertical && Config.options.bar.cornerStyle !== 1
        && !Config.options.bar.autoHide.enable && Config.options.bar.showBackground && !win.fullscreen
    readonly property bool attached: GlobalStates.barOpen && win.barEdge && win.bar !== null
    // 0 attached, 1 floating: the shape, its fill and the colours go between on the reveal's role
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
    // attached, the card is the bar's surface: what the bar draws, every frame of its fades
    readonly property color barFill: win.bar?.barSurface ?? "transparent"
    // and while it is out, it holds the bar's tint up to what its band asks (BarFloor), from the frame the reveal starts
    readonly property BarHang hang: BarHang {
        id: hang
        readonly property real edge: win.bar?.exclusiveZone ?? 0
        readonly property real zone: win.fullscreen ? 0 : hang.edge
        bar: win.attached ? win.bar : null
        out: win.wanted && revealMotion.targetValue > 0
        top: win.bottomBar ? (win.target?.height ?? 0) - hang.edge - win.cardHeight : hang.edge
        bottom: hang.top + win.cardHeight
    }
    // what an app's tip points out of (LaunchpadTip)
    readonly property Item tipSurface: card
    // the bar's hug corner, under the card's top left (BarHungShape says how the two meet)
    readonly property real hug: Config.options.bar.cornerStyle === 0 ? Appearance.rounding.screenRounding : 0

    readonly property real gap: Appearance.sizes.hyprlandGapsOut
    readonly property real fillet: IslandMetrics.fillet
    readonly property real cardWidth: Math.ceil(content.implicitWidth)
    readonly property real cardHeight: Math.ceil(content.implicitHeight)
    readonly property real offset: win.gap * win.morph
    // the card goes all the way in, its fillet too
    readonly property real travel: win.cardWidth + win.offset + win.fillet
    readonly property real slide: Math.round(win.offset - (1 - (Appearance.reduceMotion ? 1 : win.reveal)) * win.travel)
    readonly property real cardTop: win.bottomBar ? win.height - win.offset - win.cardHeight : win.offset
    // "x,y wxh" of the card that shows, in the window, for the test
    readonly property string cardGeometry: `${Math.round(shape.startX)},${Math.round(win.cardTop)} ${Math.round(shape.w)}x${win.cardHeight}`
    readonly property bool searching: content.searching
    readonly property string query: content.query
    readonly property string mode: content.mode
    readonly property real listed: content.listed
    readonly property string frames: content.frames
    function keyState(): var {
        return content.keyState();
    }

    screen: win.target
    visible: win.wanted || win.reveal > 0 || (Appearance.reduceMotion && win.fade > 0)
    color: "transparent"
    WlrLayershell.namespace: "quickshell:launchpad"
    WlrLayershell.layer: WlrLayer.Overlay
    // OnDemand, not Exclusive: since Hyprland 0.49 Exclusive breaks the click outside that closes it
    WlrLayershell.keyboardFocus: win.wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // over a fullscreen window the bar's zone is gone; the card takes the screen's corner
    exclusionMode: win.fullscreen ? ExclusionMode.Ignore : ExclusionMode.Normal
    anchors {
        top: !win.bottomBar
        bottom: win.bottomBar
        left: true
    }
    // room for the fillets attached and for the gap and shadow floating, the same either way so the window holds still
    implicitWidth: win.cardWidth + Math.max(win.fillet, win.gap + Appearance.sizes.elevationMargin)
    implicitHeight: win.cardHeight + Math.max(win.fillet, win.gap + Appearance.sizes.elevationMargin)
    mask: Region {
        item: card
    }

    // the window is made, or shown again, a frame or more after it is asked for: the card starts out only once the
    // window has drawn a frame at its size, or its first frames are drawn part way out or cut short
    property bool presented: false
    readonly property bool roomy: win.width >= win.implicitWidth && win.height >= win.implicitHeight
    function follow(): void {
        const to = !win.wanted ? 0 : win.presented && win.roomy ? 1 : -1;
        if (to < 0)
            return;
        if (to !== revealMotion.targetValue)
            win.reveal = to;
        win.fade = to;
    }
    Connections {
        target: card.Window.window
        enabled: !win.presented
        function onFrameSwapped() {
            win.presented = true;
            win.follow();
        }
    }
    Behavior on reveal {
        id: revealMotion
        NumberAnimation {
            duration: revealMotion.targetValue > 0 ? Appearance.animation.elementMoveEnter.duration : Appearance.animation.elementMoveExit.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: revealMotion.targetValue > 0 ? Appearance.animationCurves.emphasizedDecel : Appearance.animationCurves.emphasizedAccel
        }
    }
    Behavior on fade {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    // A grab signed up before the surface is mapped is cleared at once, and that reads as a click away; so it waits for
    // the mapped window. The bar is in the grab already (persistent), so the logo's own click toggles, not dismisses.
    function updateDismissable(): void {
        if (win.backingWindowVisible && win.wanted)
            GlobalFocusGrab.addDismissable(win);
        else
            GlobalFocusGrab.removeDismissable(win);
    }

    onWantedChanged: {
        win.updateDismissable();
        if (win.wanted) {
            content.reset();
            Qt.callLater(win.follow);
        } else {
            win.follow();
        }
    }
    onRoomyChanged: win.follow()
    onBackingWindowVisibleChanged: {
        if (!win.backingWindowVisible)
            win.presented = false;
        win.updateDismissable();
    }
    // gone from this screen: nothing typed is kept, and if another logo asked for it meanwhile, it comes out there
    onVisibleChanged: {
        if (!win.visible) {
            content.clear();
            Qt.callLater(LaunchpadState.gone);
        }
    }
    Component.onCompleted: {
        if (win.wanted)
            content.reset();
        Qt.callLater(win.follow);
    }
    Component.onDestruction: GlobalFocusGrab.removeDismissable(win)
    Connections {
        target: GlobalFocusGrab
        function onDismissed() {
            if (win.wanted)
                LaunchpadState.close();
        }
    }

    Item {
        anchors.fill: parent
        clip: true

        BarHungShape {
            id: shape
            anchors.fill: parent
            // the foot stays on the screen's edge while attached: only the far side moves in
            startX: win.slide < 0 ? win.slide * win.morph : win.slide
            endX: win.slide + win.cardWidth
            topY: win.offset
            bodyHeight: win.cardHeight
            hug: win.hug
            fillet: win.fillet
            detach: win.morph
            flipped: win.bottomBar
            fill: win.barFill
            opacity: Appearance.reduceMotion ? win.fade : 1
            glass: true
            // the window starts under the bar's zone, gone over a full screen window
            glassAt: Qt.point(0, win.bottomBar ? (win.target?.height ?? 0) - hang.zone - win.height : hang.zone)
        }

        Item {
            id: card
            x: shape.startX
            y: win.cardTop
            width: shape.w
            height: win.cardHeight
            clip: true
            opacity: Appearance.reduceMotion ? win.fade : 1

            LaunchpadContent {
                id: content
                x: win.slide - card.x
                width: win.cardWidth
                height: win.cardHeight
                scheme: win.scheme
                active: win.wanted
                // the icons and names come in behind the moving edge, and go first on the way back
                opacity: Appearance.reduceMotion ? 1 : Math.max(0, Math.min(1, (win.reveal - 0.35) / 0.65))
            }
        }
    }
}
