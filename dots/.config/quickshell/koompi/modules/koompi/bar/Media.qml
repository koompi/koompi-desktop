import qs.modules.common
import qs.modules.common.widgets
import qs.services
import qs
import qs.modules.common.functions

import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import Quickshell.Hyprland
import Quickshell

Item {
    id: root
    // the colours of the surface it is drawn on: the bar's glass may be the other tone (BarScheme)
    readonly property BarScheme barScheme: root.QsWindow.window?.barScheme ?? ownBarScheme
    BarScheme {
        id: ownBarScheme
    }
    property bool borderless: Config.options.bar.borderless
    // the page's player, so the chip and the island never name two; reading it keeps NowPlaying alive with the bar
    readonly property MprisPlayer activePlayer: NowPlaying.player
    readonly property bool hasMedia: (activePlayer?.trackTitle ?? "").length > 0
    readonly property string cleanedTitle: StringUtils.cleanMusicTitle(activePlayer?.trackTitle)
    // the title is drawn over the wave: as dense as keeps it 4.5:1 there, up to the strip's 0.55, over the
    // faintest ground the glass may settle on, a grey where the inactive text is just 4.5:1 (BarScheme.tintOver)
    readonly property real waveAlpha: {
        const s = root.barScheme, li = s.luminance(s.inactive);
        const y = Math.max(0, s.lightText ? (li + 0.05) / 4.5 - 0.05 : (li + 0.05) * 4.5 - 0.05);
        const v = y <= 0.0031308 ? y * 12.92 : 1.055 * Math.pow(y, 1 / 2.4) - 0.055;
        for (let step = 11; step > 1; step--) {
            if (s.contrast(s.fg, ColorUtils.mix(s.accent, Qt.rgba(v, v, v, 1), step / 20)) >= 4.5)
                return step / 20;
        }
        return 0.1;
    }

    Layout.fillHeight: true
    implicitWidth: rowLayout.implicitWidth + rowLayout.spacing * 2
    implicitHeight: Appearance.sizes.barHeight
    // The spectrum below is drawn to the full item and would otherwise spill
    // over the group's rounded background.
    clip: true

    // Subtle spectrum behind the transport. WaveVisualizer already fills at 0.15
    // alpha and blurs itself, so it reads as texture on the bar rather than as a
    // second widget competing with the title.
    WaveVisualizer {
        objectName: "mediaWave"
        z: -1
        points: Cava.points
        live: root.activePlayer?.isPlaying ?? false
        color: root.barScheme.accent
        // Heavier than the popup's default and barely blurred: this is a 63px
        // strip with no art beneath it, so the popup's settings vanish here.
        fillAlpha: root.waveAlpha
        blurAmount: 0.35
        // cava's ascii range is 0-1000 but ordinary listening sits well under
        // half of it, so scaling to the full range leaves the wave flat against
        // the bottom edge. Loud passages clip at the top of the strip, which for
        // a background texture is the right trade.
        maxVisualizerValue: 380
    }

    Timer {
        running: activePlayer?.playbackState == MprisPlaybackState.Playing
        interval: Config.options.resources.updateInterval
        repeat: true
        onTriggered: activePlayer.positionChanged()
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.MiddleButton | Qt.BackButton | Qt.ForwardButton | Qt.RightButton | Qt.LeftButton
        onPressed: (event) => {
            if (event.button === Qt.MiddleButton) {
                activePlayer.togglePlaying();
            } else if (event.button === Qt.BackButton) {
                activePlayer.previous();
            } else if (event.button === Qt.ForwardButton || event.button === Qt.RightButton) {
                activePlayer.next();
            } else if (event.button === Qt.LeftButton) {
                root.openPage();
            }
        }
    }

    // a click, and Enter from the bar's keys (BarKeys): the island's media page, where every control is
    function openPage(): void {
        GlobalStates.islandPageRequested("media", root.QsWindow.window?.screen ?? null);
    }

    RowLayout { // Real content
        id: rowLayout

        spacing: 4
        anchors.fill: parent

        ClippedFilledCircularProgress {
            id: mediaCircProg
            objectName: "mediaRing"
            Layout.alignment: Qt.AlignVCenter
            lineWidth: Appearance.rounding.unsharpen
            value: activePlayer?.position / activePlayer?.length
            implicitSize: 20
            colPrimary: root.barScheme.fg
            enableAnimation: false

            Item {
                anchors.centerIn: parent
                width: mediaCircProg.implicitSize
                height: mediaCircProg.implicitSize
                
                MaterialSymbol {
                    anchors.centerIn: parent
                    fill: 1
                    text: activePlayer?.isPlaying ? "pause" : "music_note"
                    iconSize: Appearance.font.pixelSize.normal
                    color: root.barScheme.fg
                }
            }
        }

        StyledText { // Trimmed track title; hidden entirely when no player (icon only)
            visible: root.hasMedia
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true // shrink + elide when the bar constrains us, instead of overrunning
            Layout.maximumWidth: 150
            Layout.rightMargin: rowLayout.spacing
            elide: Text.ElideRight
            color: root.barScheme.fg
            text: root.cleanedTitle
        }

    }

}
