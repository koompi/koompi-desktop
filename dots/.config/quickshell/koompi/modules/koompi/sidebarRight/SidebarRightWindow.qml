import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.bar
import qs.modules.koompi.island

// The right panel's window: the apps card's mirror (launchpad/LaunchpadWindow.qml). It respects the bar's exclusive
// zone, so the compositor starts it at the bar's lower edge and the screen's right one, and it runs to the screen's
// foot. The card in it is the bar's surface grown down, as tall as what it holds and no taller than the window less a
// gap; it slides out of the screen's edge inside the window's clip, its top on the bar's edge every frame, and its
// height eases with the lower edge the only thing that moves. Under the card the window draws nothing and takes no
// pointer.
// Its screen, and everything that decides whether it shows, come from SidebarRight (`owner`) and the bar there, never
// from this window's own `screen`: quickshell 0.3.2 changes that while it is still building the window, and a
// visibility read from it crashed the shell (the island's tab, 2026-12-04).
PanelWindow {
    id: win

    required property var owner
    readonly property var target: win.owner.screen
    readonly property bool pinned: win.owner.pinned
    readonly property bool wanted: win.owner.wanted
    // 0 inside the screen's edge, 1 out
    property real reveal: 0
    // with reduce motion the card does not move: it fades, on the shortest step
    property real fade: 0
    property alias content: loader.item

    readonly property bool bottomBar: Config.options.bar.bottom && !Config.options.bar.vertical
    readonly property bool fullscreen: FullscreenCover.covers(win.target)
    readonly property bool barHere: {
        const list = Config.options.bar.screenList;
        return !list || list.length === 0 || list.includes(win.target?.name);
    }
    readonly property var bar: BarSurface.bars[win.target?.name ?? ""] ?? null
    // the bar's own surface along the screen's edge, as the apps card takes it: a floating, vertical, auto-hidden or
    // bare bar, a full screen window or no bar leave the card floating, a gap in from the corner
    readonly property bool barEdge: win.barHere && !Config.options.bar.vertical && Config.options.bar.cornerStyle !== 1
        && !Config.options.bar.autoHide.enable && Config.options.bar.showBackground && !win.fullscreen
    readonly property bool attached: GlobalStates.barOpen && win.barEdge && win.bar !== null
    // 0 attached, 1 floating: the shape and its fill go between on the reveal's role
    property real morph: win.attached ? 0 : 1
    Behavior on morph {
        enabled: win.visible
        NumberAnimation {
            duration: Appearance.animation.elementMoveEnter.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
        }
    }

    // Out and flush on a screen, said once, here: the bar it hangs from (null while it floats), whether it is out, from
    // the frame the reveal starts, and the band of that screen it covers, px from the screen's top. While it is out it
    // holds the bar's tint up to what that band asks (BarFloor): the panel's text is drawn on that tint. Pinned it is
    // out for as long as it is shown, and so is the floor.
    readonly property BarHang hang: BarHang {
        id: hang
        bar: win.attached ? win.bar : null
        out: win.wanted && revealMotion.targetValue > 0
        top: win.edge + (win.bottomBar ? win.height - win.offset - win.wantHeight : win.offset)
        bottom: hang.top + win.wantHeight
    }
    // floating, the card is cut from the bar's glass over its own band; either way it reads the bar's colours
    BarCutFill {
        id: cut
        screen: win.target
        top: win.hang.top
        bottom: win.hang.bottom
    }
    readonly property BarScheme scheme: cut.scheme
    // attached, the card is the bar's surface: what the bar draws, every frame of its fades
    readonly property color barFill: win.bar?.barSurface ?? "transparent"
    // what the card is drawn in
    readonly property color fill: shape.drawn
    // the bar's hug corner, under the card's top right (BarHungShape says how the two meet)
    readonly property real hug: Config.options.bar.cornerStyle === 0 ? Appearance.rounding.screenRounding : 0

    readonly property real gap: Appearance.sizes.hyprlandGapsOut
    readonly property real fillet: IslandMetrics.fillet
    readonly property real cardWidth: win.owner.cardWidth
    readonly property real offset: win.gap * win.morph
    // what the bar and anything else above the window keep of the screen
    readonly property real edge: win.bottomBar ? 0 : Math.max(0, (win.target?.height ?? 0) - win.height)
    // the window less a gap at the foot; attached, the foot's fillet has its room there
    readonly property real avail: Math.max(0, win.height - win.offset - Math.max(win.gap, win.fillet * (1 - win.morph)))
    // as tall as what it holds, and where that is going while the card eases there
    readonly property real wantHeight: Math.min(Math.ceil(win.content?.natural ?? 0), win.avail)
    property real cardHeight: win.wantHeight
    Behavior on cardHeight {
        // a list that unfolds eases itself, and the card keeps to it; anything else that changes what the card holds
        // is one move of its lower edge
        enabled: win.reveal > 0 && !(win.content?.settling ?? false)
        animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
    }
    // the card goes all the way in, its fillet too
    readonly property real travel: win.cardWidth + win.offset + win.fillet
    readonly property real slide: Math.round(win.offset - (1 - (Appearance.reduceMotion ? 1 : win.reveal)) * win.travel)
    readonly property real cardTop: win.bottomBar ? win.height - win.offset - win.cardHeight : win.offset
    // "x,y wxh" of the card that shows, in the window, for the tests
    readonly property string cardGeometry: `${Math.round(card.x)},${Math.round(card.y)} ${Math.round(card.width)}x${Math.round(card.height)}`

    screen: win.target
    visible: win.wanted || win.reveal > 0 || (Appearance.reduceMotion && win.fade > 0)
    color: "transparent"
    WlrLayershell.namespace: "quickshell:sidebarRight"
    // pinned it is docked beside the windows, with the bar; hanging, it is over them as the apps card is
    WlrLayershell.layer: win.pinned ? WlrLayer.Top : WlrLayer.Overlay
    // a pinned panel takes the keyboard only after a click in it
    property bool engaged: false
    WlrLayershell.keyboardFocus: GlobalStates.sidebarRightOpen && (!win.pinned || win.engaged) ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    // over a fullscreen window the bar's zone is gone; the card takes the screen's corner
    exclusionMode: win.fullscreen && !win.pinned ? ExclusionMode.Ignore : ExclusionMode.Normal
    // pinned, the card's own width is kept clear, from its inner edge to the screen's: windows tile a gap from the card
    exclusiveZone: win.pinned ? win.cardWidth + win.offset : 0
    anchors {
        top: true
        right: true
        bottom: true
    }
    // room for the fillet attached and for the gap and shadow floating, the same either way so the window holds still
    implicitWidth: win.cardWidth + Math.max(win.fillet, win.gap + Appearance.sizes.elevationMargin)
    mask: Region {
        item: card
    }

    // the window is made, or shown again, a frame or more after it is asked for: the card starts out only once the
    // window has drawn a frame at its size, or its first frames are drawn part way out or cut short
    property bool presented: false
    readonly property bool roomy: win.width >= win.implicitWidth && win.height > 0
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

    // A pinned panel is not dismissable, so clicking away leaves it alone. A grab signed up before the surface is
    // mapped is cleared at once, and that reads as a click away; so it waits for the mapped window. It stays signed up
    // while it slides back in: the apps card closes the panel as it opens, and were the panel to leave at once the
    // grab would be let go and taken again within one click, and the card would be left with none (a click on the
    // bar's window name then opened its menu over an open card).
    function updateDismissable(): void {
        if (win.backingWindowVisible && !win.pinned)
            GlobalFocusGrab.addDismissable(win);
        else
            GlobalFocusGrab.removeDismissable(win);
    }
    onPinnedChanged: {
        win.engaged = false;
        win.updateDismissable();
    }
    onWantedChanged: {
        win.updateDismissable();
        if (win.wanted)
            Qt.callLater(win.follow);
        else
            win.follow();
    }
    onRoomyChanged: win.follow()
    onBackingWindowVisibleChanged: {
        if (!win.backingWindowVisible)
            win.presented = false;
        win.updateDismissable();
    }
    Component.onCompleted: Qt.callLater(win.follow)
    Component.onDestruction: GlobalFocusGrab.removeDismissable(win)
    Connections {
        target: GlobalFocusGrab
        function onDismissed() {
            win.owner.hide();
        }
    }

    Item {
        anchors.fill: parent
        clip: true

        BarHungShape {
            id: shape
            anchors.fill: parent
            mirrored: true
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
            floatFill: cut.color
            floatBorder: win.scheme.separator
            shadow: false
            glass: true
            glassAt: Qt.point((win.target?.width ?? 0) - win.width, win.edge)
            opacity: Appearance.reduceMotion ? win.fade : 1
        }

        Item {
            id: card
            objectName: "panel-surface"
            x: win.width - shape.endX
            y: win.cardTop
            width: shape.w
            height: win.cardHeight
            clip: true
            opacity: Appearance.reduceMotion ? win.fade : 1

            // A press anywhere engages a pinned panel. PointHandler only watches: a TapHandler
            // here accepted the press and no button under it ever got a click.
            Item {
                anchors.fill: parent
                z: 100
                PointHandler {
                    onActiveChanged: if (active) win.engaged = true
                }
            }

            // a Loader sizes the content before its bindings run; bare anchors log a binding loop on implicitHeight
            Loader {
                id: loader
                width: win.cardWidth
                // laid out where the card is going, so only the card's edge moves over it
                height: win.wantHeight
                y: win.bottomBar ? card.height - loader.height : 0
                // the controls come in behind the moving edge, and go first on the way back
                opacity: Appearance.reduceMotion ? 1 : Math.max(0, Math.min(1, (win.reveal - 0.35) / 0.65))

                focus: GlobalStates.sidebarRightOpen
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape) {
                        if (loader.item?.back())
                            return;
                        win.owner.hide();
                    }
                }

                sourceComponent: SidebarRightContent {}

                onLoaded: {
                    item.drawer = win.owner.takePendingDrawer();
                    const module = win.owner.takePendingModule();
                    if (module.length > 0)
                        item.showModule(module);
                }
            }
        }
    }
}
