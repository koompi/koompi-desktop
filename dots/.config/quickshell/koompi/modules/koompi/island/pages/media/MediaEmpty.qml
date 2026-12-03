import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.day
import Quickshell
import qs.modules.koompi.island

// with nothing playing, the last player is one press away
RowLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property Item openButton: open

    spacing: Appearance.spacing.large

    MediaArt {}

    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: Appearance.spacing.small

        StyledText {
            objectName: "media-empty"
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.family: Appearance.font.family.title
            font.variableAxes: Appearance.font.variableAxes.title
            font.pixelSize: Appearance.font.pixelSize.larger
            color: root.scheme.fg
            text: Translation.tr("Nothing playing")
        }

        IslandPill {
            id: open
            objectName: "media-open"
            visible: !!NowPlaying.lastEntry
            primary: true
            label: Translation.tr("Open %1").arg(NowPlaying.lastEntry?.name ?? "")
            onClicked: NowPlaying.openLastPlayer()
        }
    }
}
