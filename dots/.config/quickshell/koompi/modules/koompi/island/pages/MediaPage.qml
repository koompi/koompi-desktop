import QtQuick
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.mediaControls

// the media controls' player card for the active player, until N06 builds Now Playing
Item {
    id: root

    property real maxWidth: Appearance.sizes.mediaControlsWidth
    property real maxHeight: Appearance.sizes.mediaControlsHeight
    readonly property bool available: true
    readonly property real cardMargin: Appearance.sizes.elevationMargin

    implicitWidth: MprisController.hasActiveMedia ? Appearance.sizes.mediaControlsWidth - 2 * root.cardMargin : emptyText.implicitWidth + 2 * Appearance.spacing.large
    implicitHeight: MprisController.hasActiveMedia ? Appearance.sizes.mediaControlsHeight - 2 * root.cardMargin : emptyText.implicitHeight + 2 * Appearance.spacing.large

    Loader {
        // the card keeps an elevationMargin of shadow room inside itself; the island's padding already holds it
        anchors {
            fill: parent
            margins: -root.cardMargin
        }
        active: MprisController.hasActiveMedia
        sourceComponent: PlayerControl {
            player: MprisController.activePlayer
            visualizerPoints: Cava.points
            radius: Appearance.rounding.normal
        }
    }

    StyledText {
        id: emptyText
        anchors.fill: parent
        visible: !MprisController.hasActiveMedia
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        color: Appearance.colors.colSubtext
        text: Translation.tr("Nothing playing")
    }
}
