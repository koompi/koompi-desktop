import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import Quickshell
import qs.modules.koompi.island

ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property MprisPlayer player
    property bool shown: false
    readonly property Item playButton: transport.playButton
    readonly property Item seekBar: seek
    readonly property string bus: root.player?.dbusName ?? ""
    readonly property real lengthMs: Math.max(0, (root.player?.length ?? 0) * 1000)
    property int tick: 0
    readonly property real positionMs: {
        root.tick;
        return Math.max(0, MediaClock.positionMs(root.bus));
    }

    spacing: Appearance.spacing.normal

    function time(ms: real): string {
        return StringUtils.friendlyTimeForSeconds(Math.floor(ms / 1000));
    }

    Timer {
        // a repaint, not a motion: the times turn once a second and the bar moves a pixel or less a tick
        interval: 250
        repeat: true
        running: root.shown && root.visible && MediaClock.advancing(root.bus)
        onTriggered: root.tick++
    }

    PlayerSwitcher {
        visible: NowPlaying.players.length > 1
        Layout.fillWidth: true
    }

    // wide and short: the cover, the words beside it, the transport at the row's end
    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.large

        Item {
            implicitWidth: art.implicitWidth
            implicitHeight: art.implicitHeight

            MediaArt {
                id: art
                anchors.fill: parent
                url: root.player?.trackArtUrl ?? ""
            }
            // which app plays, on the cover's corner
            AppIconPlate {
                objectName: "media-badge"
                anchors.right: art.right
                anchors.bottom: art.bottom
                anchors.margins: Appearance.spacing.small
                visible: !!root.player
                size: 32 // a plate size (app-icon-plate.js): one texel to a pixel
                iconName: AppSearch.guessIcon(root.player?.desktopEntry || root.player?.identity || "")
                label: root.player?.identity ?? ""
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: Appearance.spacing.hairline

            StyledText {
                objectName: "media-title"
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.family: Appearance.font.family.title
                font.variableAxes: Appearance.font.variableAxes.title
                font.pixelSize: Appearance.font.pixelSize.huge
                color: root.scheme.fg
                text: StringUtils.cleanMusicTitle(root.player?.trackTitle) || root.player?.trackTitle || Translation.tr("Unknown Title")
            }
            StyledText {
                objectName: "media-artist"
                Layout.fillWidth: true
                visible: text.length > 0
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.scheme.subtext
                text: root.player?.trackArtist ?? ""
            }
            StyledText {
                objectName: "media-album"
                Layout.fillWidth: true
                visible: text.length > 0
                elide: Text.ElideRight
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: root.player?.trackAlbum ?? ""
            }
        }

        // before the transport, so its coming and going never moves play
        LyricsToggle {
            Layout.alignment: Qt.AlignVCenter
            player: root.player
        }

        MediaTransport {
            id: transport
            Layout.alignment: Qt.AlignVCenter
            player: root.player
        }
    }

    // the bar spans the page, each time under its own end
    ColumnLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.hairline

        SeekBar {
            id: seek
            objectName: "media-seek"
            Layout.fillWidth: true
            readonly property real positionMs: root.positionMs
            seekable: (root.player?.canSeek ?? false) && root.lengthMs > 0
            value: root.lengthMs > 0 ? root.positionMs / root.lengthMs : 0
            onSeekTo: fraction => root.player.position = fraction * root.lengthMs / 1000
            onStep: seconds => root.player.seek(seconds)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Appearance.spacing.normal

            StyledText {
                objectName: "media-elapsed"
                Layout.fillWidth: true
                font.family: Appearance.font.family.numbers
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: root.time(Math.min(root.positionMs, root.lengthMs || root.positionMs))
            }
            StyledText {
                objectName: "media-remaining"
                horizontalAlignment: Text.AlignRight
                font.family: Appearance.font.family.numbers
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
                text: root.lengthMs > 0 ? `−${root.time(Math.max(0, root.lengthMs - root.positionMs))}` : ""
            }
        }
    }
}
