import QtQuick
import qs.services
import qs.modules.common
import qs.modules.koompi.island.pages.media

// play or pause is the primary action, so it takes the focus; shelld's clock and lyrics run only while the page shows
FocusScope {
    id: root

    property real maxWidth: 0
    property real maxHeight: 0
    readonly property bool available: true
    readonly property bool live: NowPlaying.live
    readonly property Item initialFocusItem: root.live ? track.playButton : empty.openButton.visible ? empty.openButton : root
    property bool shown: false

    readonly property real cap: root.maxWidth > 0 ? root.maxWidth : Infinity
    // the design's 440 less the island's padding, in ems so it follows the text size
    readonly property real narrow: Appearance.font.pixelSize.normal * 26
    // and its 660 with the lyrics beside the player
    readonly property real wide: Appearance.font.pixelSize.normal * 40
    readonly property real gap: Appearance.spacing.large
    // "lines", "ask" or nothing, for the player this page shows
    readonly property string lyrics: root.live && !Lyrics.hidden ? Lyrics.shown(NowPlaying.player) : ""
    readonly property bool beside: root.lyrics === "lines" && root.cap >= root.wide
    readonly property Item below: root.beside ? null : root.lyrics === "lines" ? column : root.lyrics === "ask" ? ask : null

    objectName: "media-page"
    implicitWidth: Math.min(root.beside ? root.wide : root.narrow, root.cap)
    implicitHeight: {
        if (!root.live)
            return empty.implicitHeight;
        if (root.beside)
            return Math.max(track.implicitHeight, column.implicitHeight);
        return track.implicitHeight + (root.below ? root.gap + root.below.implicitHeight : 0);
    }

    function opened(arg: var): void {
        root.shown = true;
        MediaClock.hold("page", true);
        Lyrics.hold("page", true);
    }

    function closed(): void {
        root.shown = false;
        MediaClock.hold("page", false);
        Lyrics.hold("page", false);
    }

    Component.onDestruction: {
        MediaClock.hold("page", false);
        Lyrics.hold("page", false);
    }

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
        // Y, not L: l is vim's right, which steps the island's pages
        else if (event.key === Qt.Key_Y && Lyrics.shown(player) !== "")
            Lyrics.hidden = !Lyrics.hidden;
        else
            return;
        event.accepted = true;
    }

    MediaTrack {
        id: track
        width: root.beside ? root.narrow : root.width
        height: track.implicitHeight
        visible: root.live
        player: NowPlaying.player
        shown: root.shown
    }

    LyricsColumn {
        id: column
        x: root.beside ? root.narrow + root.gap : 0
        y: root.beside ? 0 : track.height + root.gap
        width: root.width - column.x
        height: root.beside ? root.height : column.implicitHeight
        opacity: root.lyrics === "lines" ? 1 : 0
        visible: column.opacity > 0
        seekable: (NowPlaying.player?.canSeek ?? false) && Lyrics.matches(NowPlaying.player)
        onSeek: ms => NowPlaying.player.position = ms / 1000
        Behavior on opacity {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
    }

    LyricsAsk {
        id: ask
        y: track.height + root.gap
        width: root.width
        opacity: root.lyrics === "ask" ? 1 : 0
        visible: ask.opacity > 0
        Behavior on opacity {
            animation: Appearance.animation.elementMoveFast.numberAnimation.createObject(this)
        }
    }

    MediaEmpty {
        id: empty
        anchors.fill: parent
        visible: !root.live
    }
}
