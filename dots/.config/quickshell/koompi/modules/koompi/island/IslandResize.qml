import QtQuick
import qs.modules.common

// The card's size, every page's fade and the page row's marks on one progress. When the page or the size the card is
// asked for changes, it goes from what is drawn to the new size on the resize role while each page fades from its
// drawn weight to its own end, and it starts only once the window has the room. With Reduce Motion nothing moves: a
// growing side takes its size before the fades and a shrinking one after them, so no page is ever cut, and the
// fades take the effects role.
QtObject {
    id: move

    property real targetWidth: 0
    property real targetHeight: 0
    property string page: ""
    property var pages: []
    // a page fades and the card moves only while it is out; otherwise everything is where it ends
    property bool live: false
    // asked, not bound: a binding to the window's room is read while the window is being sized, and loops
    property var hasRoom: () => true

    property real progress: 1
    property bool waiting: false
    property real fromWidth: 0
    property real fromHeight: 0
    property real toWidth: 0
    property real toHeight: 0
    // page id: [weight drawn when this move began, weight it ends on]
    property var ends: ({})

    readonly property bool still: Appearance.animation.elementResize.duration <= 0
    readonly property QtObject role: move.still ? Appearance.animation.elementMoveFast : Appearance.animation.elementResize
    readonly property real width: move.live ? move.along(move.fromWidth, move.toWidth) : move.targetWidth
    readonly property real height: move.live ? move.along(move.fromHeight, move.toHeight) : move.targetHeight
    // where the card is going once it moves; before that, where it is
    readonly property real goalHeight: move.live && move.waiting ? move.fromHeight : move.live ? move.toHeight : move.targetHeight
    // room the window keeps whatever the page, so a switch need not wait for the compositor to give it
    property real holdWidth: 0
    property real holdHeight: 0
    // the room the window keeps: it grows before a move and shrinks after it, so the card is never cut by it. It does
    // not read live: the window's size is read while the window is being made, before it is visible
    readonly property real roomWidth: Math.max(move.fromWidth, move.toWidth, move.targetWidth, move.holdWidth)
    readonly property real roomHeight: Math.max(move.fromHeight, move.toHeight, move.targetHeight, move.holdHeight)

    function along(from: real, to: real): real {
        if (!move.still)
            return from + (to - from) * move.progress;
        const at = to > from ? !move.waiting : move.progress >= 1;
        return at ? to : from;
    }

    // how much a page is shown: 1 the page in place, 0 gone
    function weight(id: string): real {
        const e = move.ends[id];
        if (!e)
            return id === move.page ? 1 : 0;
        return e[0] + (e[1] - e[0]) * move.progress;
    }

    // from what is drawn, never from the new target: the drawn values come from what this move stored
    function restart(): void {
        const w = move.width, h = move.height;
        const ends = {};
        for (const id of move.pages)
            ends[id] = [move.live ? move.weight(id) : (id === move.page ? 1 : 0), id === move.page ? 1 : 0];
        run.stop();
        move.fromWidth = move.live ? w : move.targetWidth;
        move.fromHeight = move.live ? h : move.targetHeight;
        move.toWidth = move.targetWidth;
        move.toHeight = move.targetHeight;
        move.ends = ends;
        const same = move.fromWidth === move.toWidth && move.fromHeight === move.toHeight && Object.values(ends).every(e => e[0] === e[1]);
        move.progress = move.live && !same ? 0 : 1;
        move.waiting = move.progress < 1;
        move.go();
    }

    function go(): void {
        if (move.waiting && move.hasRoom()) {
            move.waiting = false;
            run.restart();
        }
    }

    function ask(): void {
        Qt.callLater(move.restart);
    }

    onTargetWidthChanged: move.ask()
    onTargetHeightChanged: move.ask()
    onPageChanged: move.ask()
    onLiveChanged: move.restart()
    Component.onCompleted: move.restart()

    readonly property NumberAnimation _run: NumberAnimation {
        id: run
        target: move
        property: "progress"
        from: 0
        to: 1
        duration: move.role.duration
        easing.type: move.role.type
        easing.bezierCurve: move.role.bezierCurve
        onFinished: {
            move.fromWidth = move.toWidth;
            move.fromHeight = move.toHeight;
        }
    }
}
