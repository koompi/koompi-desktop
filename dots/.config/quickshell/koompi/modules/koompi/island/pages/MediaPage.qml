import QtQuick
import qs.services
import qs.modules.common
import qs.modules.koompi.island.pages.media

// play or pause is the primary action, so it takes the focus; shelld's clock runs only while the page shows
FocusScope {
    id: root

    property real maxWidth: 0
    property real maxHeight: 0
    readonly property bool available: true
    readonly property bool live: NowPlaying.live
    readonly property Item initialFocusItem: root.live ? track.playButton : empty.openButton.visible ? empty.openButton : root
    property bool shown: false

    // the design's 440 less the island's padding, in ems so it follows the text size
    implicitWidth: Math.min(Appearance.font.pixelSize.normal * 26, root.maxWidth > 0 ? root.maxWidth : Infinity)
    implicitHeight: root.live ? track.implicitHeight : empty.implicitHeight

    function opened(arg: var): void {
        root.shown = true;
        MediaClock.hold("page", true);
    }

    function closed(): void {
        root.shown = false;
        MediaClock.hold("page", false);
    }

    Component.onDestruction: MediaClock.hold("page", false)

    // the control that had the focus may just have gone
    onLiveChanged: {
        if (root.shown)
            root.initialFocusItem.forceActiveFocus();
    }

    Keys.onPressed: event => {
        const player = NowPlaying.player;
        if (event.modifiers !== Qt.NoModifier || !root.live)
            return;
        if (event.key === Qt.Key_Space && player.canTogglePlaying)
            player.togglePlaying();
        else if (event.key === Qt.Key_N && player.canGoNext)
            player.next();
        else if (event.key === Qt.Key_P && player.canGoPrevious)
            player.previous();
        else
            return;
        event.accepted = true;
    }

    MediaTrack {
        id: track
        anchors.fill: parent
        visible: root.live
        player: NowPlaying.player
        shown: root.shown
    }

    MediaEmpty {
        id: empty
        anchors.fill: parent
        visible: !root.live
    }
}
