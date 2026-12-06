pragma ComponentBehavior: Bound

import qs.modules.common
import QtQuick
import "paging.js" as Paging

// The pages of the apps card, side by side on one strip that follows a swipe, a wheel and the keys.
// Not a ListView: a horizontal one drops vertical wheel events, and StrictlyEnforceRange re-snaps the instant contentX
// is written by hand.
Item {
    id: pager

    required property var scheme
    property var apps: []
    property int columns: 6
    property int rows: 4
    property real cellWidth: 104
    property real cellHeight: 112
    property real iconSize: 56
    property int selectedIndex: 0
    // the selection was moved by a key or by typing, so it wears the ring
    property bool keyed: false
    property string launchingId: ""

    readonly property int pageSize: pager.columns * pager.rows
    readonly property int pageCount: Math.max(1, Math.ceil(pager.apps.length / pager.pageSize))

    signal activated(var entry)
    signal hovered(int index)
    // a swipe carried the view to another page; the keyboard selection goes with it
    signal pageTurned(int page)

    clip: true

    // Where the strip sits, counted in pages. Fractional mid-gesture, which is what lets the dots and the page loaders
    // track a drag rather than jumping once it ends.
    readonly property real position: width > 0 ? -strip.x / width : 0
    readonly property int visiblePage: Math.max(0, Math.min(pager.pageCount - 1, Math.round(position)))
    // Where the strip has settled, or is settling.
    property int currentPage: 0

    readonly property real maxX: 0
    readonly property real minX: -(pager.pageCount - 1) * width

    // The pad gives ~7.5px per mm of finger, measured, after its own scroll_factor. At this gain a page is ~75mm of
    // travel and a page turn ~17mm. Change this if paging feels heavy or twitchy.
    readonly property real swipeGain: 3.2
    // How far past the ends a gesture can pull, and how hard it resists.
    readonly property real rubberBand: 0.32
    // A gesture that ends this far into a page carries over to it...
    readonly property real settleFraction: 0.22
    // ...and so does one still moving this fast, however short it was. Above the speed a deliberate, slow drag
    // reaches, or every drag would count as a flick and nothing could be pulled back from.
    readonly property real flickVelocity: 900

    property bool dragging: false
    property real dragStart: 0
    property real velocity: 0
    property real lastX: 0
    property double lastTime: 0

    // A resize - another screen's grid - must not leave the strip stranded between two pages.
    onWidthChanged: if (!dragging) goTo(currentPage, false)

    function goTo(page, animate) {
        settleAnim.stop();
        currentPage = Math.max(0, Math.min(pager.pageCount - 1, page));
        const dest = -currentPage * width;
        if (!animate || width <= 0) {
            strip.x = dest;
            return;
        }
        // Tie the snap to what is left to travel. Finishing the last sliver of a drag with a full-length animation is
        // the thing that reads as lag.
        const remaining = Math.abs(dest - strip.x) / width;
        settleAnim.duration = Appearance.reduceMotion ? 0 : Math.max(150, Math.min(400, 130 + remaining * 300));
        settleAnim.from = strip.x;
        settleAnim.to = dest;
        settleAnim.start();
    }

    function beginDrag() {
        settleAnim.stop();
        dragging = true;
        dragStart = position;
        velocity = 0;
        lastX = strip.x;
        lastTime = Date.now();
    }

    function dragBy(dx, fromWheel) {
        if (!dragging)
            beginDrag();
        const now = Date.now();
        const dt = Math.max(1, now - lastTime);
        strip.x = Paging.resist(strip.x + dx, minX, maxX, rubberBand);
        // Averaged, so one stuttering frame cannot decide on its own whether this counted as a flick.
        velocity = velocity * 0.6 + (-(strip.x - lastX) * 1000 / dt) * 0.4;
        lastX = strip.x;
        lastTime = now;
        if (fromWheel)
            settleTimer.restart();
    }

    function endDrag() {
        if (!dragging)
            return;
        dragging = false;
        settleTimer.stop();
        // Fingers resting on the pad still send nothing, so a gap this long means the gesture was over before it was
        // let go.
        if (Date.now() - lastTime > 120)
            velocity = 0;

        const base = Math.round(dragStart);
        const target = Paging.settleTarget(dragStart, position, velocity, pager.pageCount, {
            settleFraction: settleFraction,
            flickVelocity: flickVelocity
        });
        if (target !== base)
            pager.pageTurned(target);
        goTo(target, true);
    }

    // A wheel notch is 120. High-resolution wheels send fractions of one, so they are added up rather than counted.
    property real notchAccum: 0

    Timer {
        id: notchIdle
        interval: 300
        repeat: false
        // Left to itself a part-notch never expires, and the next nudge an hour later inherits it and turns the page
        // on its own.
        onTriggered: pager.notchAccum = 0
    }

    // Scroll phase tells a touchpad from a wheel: Wayland tags a pad's stream with one and a wheel's with none. Beats
    // checking the delta - the finger-lift event carries a phase and no delta at all.
    function handleScroll(event) {
        if (event.phase === Qt.NoScrollPhase) {
            const notch = event.angleDelta.x !== 0 ? event.angleDelta.x : event.angleDelta.y;
            notchIdle.restart();
            const [steps, rest] = Paging.notchSteps(pager.notchAccum + notch);
            pager.notchAccum = rest;
            if (steps !== 0)
                pager.goTo(pager.currentPage + steps, true);
            return;
        }
        if (event.phase === Qt.ScrollBegin) {
            pager.beginDrag();
            return;
        }
        if (event.phase === Qt.ScrollEnd) {
            pager.endDrag();
            return;
        }
        // Sideways if there is any, otherwise read an up-and-down swipe as paging too - the grid has nothing to scroll
        // vertically. Both signs are the compositor's, unaltered, so the grid follows the fingers under the natural
        // scrolling the touchpad is configured for.
        const dx = event.pixelDelta.x !== 0 ? event.pixelDelta.x : event.pixelDelta.y;
        pager.dragBy(dx * pager.swipeGain, true);
    }

    // Scoped to the grid so it cannot swallow a drag-select in the search field. A DragHandler may take a grab off a
    // tile's MouseArea past the threshold, which is how a swipe starting on an icon pages instead of launching it.
    DragHandler {
        id: swipeDrag
        target: null
        xAxis.enabled: true
        yAxis.enabled: false
        // Wider than the default, or a slightly shaky click on a tile turns the page instead of opening the app.
        dragThreshold: 16

        property real previous: 0

        onActiveChanged: {
            if (active) {
                pager.beginDrag();
                previous = centroid.position.x;
            } else {
                pager.endDrag();
            }
        }
        onCentroidChanged: {
            if (!active)
                return;
            pager.dragBy(centroid.position.x - previous, false);
            previous = centroid.position.x;
        }
    }

    Timer {
        id: settleTimer
        // Only ever reached when the scroll stream stops without a ScrollEnd phase. Short enough to feel like a
        // release, long enough not to cut a slow swipe in half.
        interval: 90
        repeat: false
        onTriggered: pager.endDrag()
    }

    NumberAnimation {
        id: settleAnim
        target: strip
        property: "x"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: Appearance.animationCurves.emphasizedDecel
    }

    Item {
        id: strip
        width: pager.width * pager.pageCount
        height: pager.height

        Repeater {
            model: pager.pageCount

            delegate: Item {
                id: page
                required property int index
                x: index * pager.width
                width: pager.width
                height: pager.height

                // Only the page in view and its neighbours are built: one page either side is all a gesture can
                // reveal, and a machine with a few hundred apps would otherwise pay for every icon at each open.
                readonly property bool near: Math.abs(index - pager.visiblePage) <= 1

                // From the top-left, so a partly filled page - the last one, or a short set of search results - keeps
                // its first row where every full page puts it.
                Grid {
                    columns: pager.columns

                    Repeater {
                        model: page.near ? pager.apps.slice(page.index * pager.pageSize, (page.index + 1) * pager.pageSize) : []

                        delegate: LaunchpadItem {
                            required property var modelData
                            required property int index
                            readonly property int at: page.index * pager.pageSize + index

                            entry: modelData
                            scheme: pager.scheme
                            width: pager.cellWidth
                            height: pager.cellHeight
                            iconSize: pager.iconSize
                            launching: pager.launchingId.length > 0 && pager.launchingId === modelData.id
                            dimmed: pager.launchingId.length > 0 && pager.launchingId !== modelData.id
                            selected: pager.selectedIndex === at
                            ringed: pager.keyed
                            still: !pager.dragging && !settleAnim.running
                            onActivated: pager.activated(modelData)
                            onHovered: pager.hovered(at)
                        }
                    }
                }
            }
        }
    }
}
