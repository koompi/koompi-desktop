import QtQuick
import Quickshell.Services.Mpris
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.day
import Quickshell
import qs.modules.koompi.island

// play or pause is the one filled control so it reads first, a dense plate and never the accent; previous and next
// sit either side, quieter
Row {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property MprisPlayer player
    readonly property Item playButton: play

    spacing: Appearance.spacing.large

    IslandIconButton {
        objectName: "media-previous"
        anchors.verticalCenter: parent.verticalCenter
        symbol: "skip_previous"
        name: Translation.tr("Previous")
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
        colBackground: root.scheme.target.elementActive
        colBackgroundHover: root.scheme.target.pressed
        colRipple: root.scheme.target.pressed
        enabled: root.player?.canTogglePlaying ?? false
        Accessible.name: play.playing ? Translation.tr("Pause") : Translation.tr("Play")
        onClicked: root.player.togglePlaying()

        contentItem: MaterialSymbol {
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            fill: 1
            iconSize: Appearance.font.pixelSize.huge
            color: root.scheme.fg
            text: play.playing ? "pause" : "play_arrow"
        }

        Rectangle {
            anchors.fill: parent
            anchors.margins: -Appearance.spacing.small
            visible: play.visualFocus
            radius: Appearance.rounding.full
            color: "transparent"
            border.width: Appearance.spacing.hairline
            border.color: root.scheme.accent
        }
    }

    IslandIconButton {
        objectName: "media-next"
        anchors.verticalCenter: parent.verticalCenter
        symbol: "skip_next"
        name: Translation.tr("Next")
        focusPolicy: Qt.TabFocus
        enabled: root.player?.canGoNext ?? false
        onClicked: root.player.next()
    }
}
