import QtQuick
import Quickshell
import Quickshell.Wayland
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.koompi.bar
import "../island/vim-keys.js" as Vim

// One screen's dock: a strip along the bottom edge, clear and taking input only where something is drawn. At rest the
// tab rises from the edge, the island's shape upside down, the same over a window as on an empty desk. Called up, the one shape grows from the tab into the row on the island's motion and shrinks back into it.
PanelWindow {
    id: win

    required property var dock
    required property var modelData

    readonly property bool here: win.dock.screen?.name === win.modelData?.name
    readonly property bool wanted: GlobalStates.dockOpen && win.here
    // the island's rule over a fullscreen window, and one surface at a time: not under the apps column or the overview
    readonly property bool hidden: FullscreenCover.covers(win.modelData) || GlobalStates.launchpadOpen || GlobalStates.overviewOpen
    readonly property bool still: Appearance.reduceMotion

    // 0 the tab, 1 the row: the island's reveal and its roles
    property real reveal: 0
    Behavior on reveal {
        id: revealMotion
        NumberAnimation {
            duration: revealMotion.targetValue > 0 ? Appearance.animation.elementMoveEnter.duration : Appearance.animation.elementMoveExit.duration
            easing.type: Easing.BezierSpline
            easing.bezierCurve: revealMotion.targetValue > 0 ? Appearance.animationCurves.emphasizedDecel : Appearance.animationCurves.emphasizedAccel
        }
    }
    readonly property bool resting: !win.wanted && win.reveal <= 0
    // with Reduce Motion the shape changes at once and the row and the grip fade, as the island's page does
    property real fadeIn: win.wanted && win.reveal >= 1 ? 1 : 0
    Behavior on fadeIn {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    readonly property real bloom: win.still ? win.fadeIn : win.reveal
    property real shown: win.hidden ? 0 : 1
    Behavior on shown {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }

    // the bar's glass at the tint the band under the open row asks, never under the bar's own; its colours
    readonly property BarCutFill cut: BarCutFill {
        screen: win.modelData
        top: (win.modelData?.height ?? 0) - DockMetrics.cardHeight
        bottom: win.modelData?.height ?? 0
    }
    readonly property BarScheme scheme: win.cut.scheme
    // the tab at rest holds only its grip, so it is the wallpaper's own colour: the glass at the least tint that keeps
    // the glass drawn (BarGlass fades it in below 0.2) and the grip seen, 3:1 as a graphic; the tint rises to the row's
    // as it opens
    readonly property BarCutFill restCut: BarCutFill {
        screen: win.modelData
        top: (win.modelData?.height ?? 0) - DockMetrics.hoverHeight
        bottom: win.modelData?.height ?? 0
        floor: 0.2
        inks: [win.scheme.subtext]
        ratio: 3
    }
    // the window's top on the screen: it stands on the bottom edge
    readonly property real top: (win.modelData?.height ?? 0) - win.height

    readonly property var row: rowLoader.item
    readonly property real openWidth: win.row?.width ?? DockMetrics.tabWidth
    // the pointer on the tab at rest
    readonly property bool lifted: win.resting && tabHit.hovered
    // 0 at rest, 1 lifted: the tab rises and its grip grows; with Reduce Motion only the grip brightens
    property real lift: win.lifted && !win.still ? 1 : 0
    Behavior on lift {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    property real glow: win.lifted ? 1 : 0
    Behavior on glow {
        animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
    }
    readonly property real restHeight: DockMetrics.tabHeight + (DockMetrics.hoverHeight - DockMetrics.tabHeight) * win.lift
    readonly property real drawnWidth: DockMetrics.tabWidth + (win.openWidth - DockMetrics.tabWidth) * win.reveal
    readonly property real drawnHeight: win.restHeight + (DockMetrics.cardHeight - win.restHeight) * win.reveal
    // the tab's side stays one curve as it rises: its corner is its height less the fillet
    readonly property real restRadius: win.restHeight - DockMetrics.tabFillet
    readonly property real drawnRadius: win.restRadius + (DockMetrics.radius - win.restRadius) * win.reveal
    readonly property real restFillet: DockMetrics.tabFillet
    readonly property real drawnFillet: win.restFillet + (DockMetrics.fillet - win.restFillet) * win.reveal

    // the keys: which icon wears the ring, and whether a key put it there
    property int keyIndex: 0
    property bool keyed: false
    property var menuRow: null
    property int menuIndex: -1

    function putAway(): void {
        win.menuRow = null;
        win.dock.close();
    }

    function act(index: int): void {
        const row = DockApps.rows[index];
        win.putAway();
        if (row)
            DockApps.activate(row);
    }

    function newWindow(index: int): void {
        const row = DockApps.rows[index];
        win.putAway();
        DockApps.launch(row?.entry ?? null);
    }

    function openMenu(index: int): void {
        win.menuIndex = index;
        win.menuRow = DockApps.rows[index] ?? null;
    }

    function chosen(id: string): void {
        const row = win.menuRow;
        win.menuRow = null;
        if (!row)
            return;
        if (id === "new")
            win.newWindow(win.menuIndex);
        else if (id === "keep")
            DockApps.keep(row.entry.id);
        else if (id === "remove")
            DockApps.remove(row.id);
    }

    // the icon the keys start on: the focused app's, else the first
    function home(): int {
        return Math.max(0, DockApps.rows.findIndex(r => r.focused));
    }

    function handleKey(event: var): void {
        const arrow = Vim.arrow(event);
        const count = DockApps.rows.length;
        const menu = win.menuRow !== null;
        if (event.key === Qt.Key_Escape) {
            if (menu)
                win.menuRow = null;
            else
                win.putAway();
        } else if (menu && (arrow === Qt.Key_Up || arrow === Qt.Key_Down || event.key === Qt.Key_Tab)) {
            menuCard.step(arrow === Qt.Key_Up ? -1 : 1);
        } else if (menu && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            menuCard.take();
        } else if (!menu && (arrow === Qt.Key_Left || arrow === Qt.Key_Right || event.key === Qt.Key_Home || event.key === Qt.Key_End)) {
            const to = event.key === Qt.Key_Home ? 0 : event.key === Qt.Key_End ? count - 1 : win.keyIndex + (arrow === Qt.Key_Left ? -1 : 1);
            win.keyIndex = win.keyed ? Math.max(0, Math.min(count - 1, to)) : win.keyIndex;
            win.keyed = true;
        } else if (!menu && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
            win.act(win.keyIndex);
        } else if (!menu && (event.key === Qt.Key_Menu || (event.key === Qt.Key_F10 && (event.modifiers & Qt.ShiftModifier)))) {
            win.keyed = true;
            win.openMenu(win.keyIndex);
            menuCard.step(1);
        } else {
            return;
        }
        event.accepted = true;
    }

    // a grab signed up for a window not yet mapped is cleared at once, which reads as a click away (Island's rule)
    function updateDismissable(): void {
        if (win.backingWindowVisible && win.wanted)
            GlobalFocusGrab.addDismissable(win);
        else
            GlobalFocusGrab.removeDismissable(win);
    }

    onWantedChanged: {
        if (win.wanted) {
            win.keyIndex = win.home();
            win.keyed = win.dock.keyed;
            keys.forceActiveFocus();
        } else {
            win.menuRow = null;
        }
        win.reveal = win.wanted ? 1 : 0;
        win.updateDismissable();
    }
    onBackingWindowVisibleChanged: win.updateDismissable()
    onHiddenChanged: {
        if (win.hidden && win.wanted)
            win.putAway();
    }
    Component.onDestruction: GlobalFocusGrab.removeDismissable(win)
    Connections {
        target: GlobalFocusGrab
        function onDismissed() {
            if (win.wanted)
                win.putAway();
        }
    }

    screen: win.modelData
    color: "transparent"
    WlrLayershell.namespace: "quickshell:dock"
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.keyboardFocus: win.wanted ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors {
        bottom: true
        left: true
        right: true
    }
    implicitHeight: DockMetrics.windowHeight
    mask: Region {
        item: win.hidden ? null : win.resting ? tabHit : hit
    }

    // the pointer over the open row, measured from the row's place at rest, so the grown icons do not move it; under
    // everything, where it takes the hover from no control
    MouseArea {
        id: pointer
        readonly property real restLeft: (win.width - (win.row?.restWidth ?? 0)) / 2
        readonly property bool onRow: pointer.containsMouse && pointer.mouseY >= win.height - DockMetrics.cardHeight - DockMetrics.icon * (DockMetrics.magnify - 1)
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.NoButton
    }

    // at rest: the tab, as the pointer's target
    Item {
        id: tabHit
        objectName: "dockTabHit"
        readonly property bool hovered: tabPointer.present
        width: DockMetrics.tabWidth
        height: DockMetrics.tabTarget
        x: Math.round((win.width - width) / 2)
        y: win.height - height
        DockTabPointer {
            id: tabPointer
            anchors.fill: parent
            enabled: win.resting
            origin: Qt.point(win.modelData.x, win.modelData.y + win.modelData.height - win.height)
            watching: win.resting
            onClicked: win.dock.toggle(win.modelData, false)
        }
    }

    // open: the card, the room above it the grown icons take, and the menu
    Item {
        id: hit
        readonly property real hitTop: Math.min(card.y - DockMetrics.icon * (DockMetrics.magnify - 1), menuCard.shown ? menuCard.y : win.height)
        readonly property real hitLeft: menuCard.shown ? Math.min(card.x, menuCard.x) : card.x
        readonly property real hitRight: menuCard.shown ? Math.max(card.x + card.width, menuCard.x + menuCard.width) : card.x + card.width
        x: hit.hitLeft
        y: hit.hitTop
        width: hit.hitRight - hit.hitLeft
        height: win.height - hit.hitTop
        TapHandler {
            // a click on the card beside the icons puts a menu away
            enabled: !win.resting
            onTapped: win.menuRow = null
        }
    }

    Item {
        id: card
        objectName: "dockCard"
        width: shape.implicitWidth
        height: win.drawnHeight
        x: Math.round((win.width - card.width) / 2)
        y: win.height - card.height
        opacity: win.shown
        visible: opacity > 0

        BarDropShape {
            id: shape
            anchors.fill: parent
            bodyWidth: win.drawnWidth
            bodyHeight: win.drawnHeight
            fillet: win.drawnFillet
            radius: win.drawnRadius
            flipped: true
            fill: ColorUtils.mix(win.cut.color, win.restCut.color, win.reveal)
            glass: true
            glassAt: Qt.point(card.x, win.top + card.y)
            // at rest the wallpaper's own colours, the glass's boost coming in as it opens
            glassSaturation: 0.4 * win.reveal
        }

        Item {
            id: body
            x: shape.f
            width: win.drawnWidth
            height: win.drawnHeight
            // the row is uncovered as the shape grows; open, a grown icon rises out of it
            clip: win.reveal < 1

            DockGrip {
                ink: ColorUtils.mix(win.scheme.fg, win.scheme.subtext, win.glow)
                width: DockMetrics.gripWidth + (DockMetrics.hoverGripWidth - DockMetrics.gripWidth) * win.lift
                opacity: 1 - win.bloom
                visible: opacity > 0
                x: Math.round((body.width - width) / 2)
                y: Math.round((body.height - height) / 2)
            }

            FocusScope {
                id: keys
                width: rowLoader.width
                height: DockMetrics.cardHeight
                x: Math.round((body.width - width) / 2)
                y: body.height - DockMetrics.cardHeight
                focus: true
                opacity: win.bloom
                Keys.onPressed: event => win.handleKey(event)

                Loader {
                    id: rowLoader
                    active: win.wanted || win.reveal > 0
                    sourceComponent: DockRow {
                        scheme: win.scheme
                        rows: DockApps.rows
                        keptCount: DockApps.keptCount
                        pointerX: pointer.mouseX - pointer.restLeft
                        weight: hoverWeight.value
                        keyIndex: win.keyIndex
                        keyed: win.keyed
                        onActivated: index => win.act(index)
                        onNewWindow: index => win.newWindow(index)
                        onMenuAsked: index => win.openMenu(index)
                    }
                }
            }
        }
    }

    // the pointer on the row eases the icons up and down, never a jump on the way in or out
    Item {
        id: hoverWeight
        visible: false
        property real value: win.wanted && pointer.onRow && win.menuRow === null && win.reveal >= 1 ? 1 : 0
        Behavior on value {
            animation: Appearance.animation.elementMoveSmall.numberAnimation.createObject(this)
        }
    }

    DockLabel {
        id: label
        row: win.row
        scheme: win.scheme
        fill: win.cut.color
        moving: win.reveal
        opacity: win.bloom
        glassAt: Qt.point(label.x, win.top + label.y)
        hidden: win.menuRow !== null
    }

    DockMenu {
        id: menuCard
        scheme: win.scheme
        fill: win.cut.color
        row: win.menuRow
        glassAt: Qt.point(menuCard.x, win.top + menuCard.y)
        readonly property point at: win.menuRow && win.row ? win.row.centreOf(win.menuIndex) : Qt.point(0, 0)
        x: Math.round(Math.max(0, Math.min(win.width - width, menuCard.at.x - width / 2)))
        y: Math.round(card.y - DockMetrics.labelGap - height)
        onChosen: id => win.chosen(id)
    }
}
