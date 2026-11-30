import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.day

// play or pause is the one filled control so it reads first; previous and next sit either side, quieter
Row {
    id: root

    required property MprisPlayer player
    readonly property Item playButton: play

    spacing: Appearance.spacing.large

    IslandIconButton {
        objectName: "media-previous"
        anchors.verticalCenter: parent.verticalCenter
        symbol: "skip_previous"
        tip: Translation.tr("Previous")
        focusPolicy: Qt.TabFocus
        enabled: root.player?.canGoPrevious ?? false
        onClicked: root.player.previous()
    }

    RippleButton {
        id: play
        objectName: "media-play"
        readonly property bool playing: root.player?.isPlaying ?? false

        implicitWidth: implicitHeight
        implicitHeight: Appearance.font.pixelSize.huge + 2 * Appearance.spacing.normal
        buttonRadius: Appearance.rounding.full
        colBackground: Appearance.colors.colPrimary
        colBackgroundHover: Appearance.colors.colPrimaryHover
        colRipple: Appearance.colors.colPrimaryActive
        enabled: root.player?.canTogglePlaying ?? false
        Accessible.name: play.playing ? Translation.tr("Pause") : Translation.tr("Play")
        onClicked: root.player.togglePlaying()

        contentItem: MaterialSymbol {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            fill: 1
            iconSize: Appearance.font.pixelSize.huge
            color: Appearance.colors.colOnPrimary
            text: play.playing ? "pause" : "play_arrow"
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -Appearance.spacing.small
            visible: play.visualFocus
            radius: Appearance.rounding.full
            color: "transparent"
            border.width: Appearance.spacing.hairline
            border.color: Appearance.colors.colPrimary
        }
    }

    IslandIconButton {
        objectName: "media-next"
        anchors.verticalCenter: parent.verticalCenter
        symbol: "skip_next"
        tip: Translation.tr("Next")
        focusPolicy: Qt.TabFocus
        enabled: root.player?.canGoNext ?? false
        onClicked: root.player.next()
    }
}
