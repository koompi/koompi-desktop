import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import Quickshell
import qs.modules.koompi.island

// the lines, and under them where they came from
ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property bool seekable: false

    signal seek(int ms)

    objectName: "lyrics-column"
    spacing: Appearance.spacing.normal

    LyricsLines {
        id: synced
        Layout.fillWidth: true
        visible: Lyrics.synced
        lines: Lyrics.lines
        index: Lyrics.index
        seekable: root.seekable
        onSeek: ms => root.seek(ms)
    }

    LyricsPlain {
        Layout.fillWidth: true
        Layout.preferredHeight: synced.fullHeight
        visible: !Lyrics.synced
        lines: Lyrics.lines
    }

    // where they came from, one quiet line centred under them
    RowLayout {
        Layout.alignment: Qt.AlignHCenter
        Layout.maximumWidth: root.width
        spacing: Appearance.spacing.normal

        StyledText {
            objectName: "lyrics-source"
            Layout.fillWidth: true
            Layout.maximumWidth: implicitWidth
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.subtext
            text: Lyrics.source === "sidecar" ? Translation.tr("From a file beside the song") : Lyrics.source === "cache" ? Translation.tr("Saved on this computer") : Translation.tr("From lrclib.net")
        }
        StyledText {
            objectName: "lyrics-untimed"
            visible: !Lyrics.synced
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.subtext
            text: Translation.tr("Not timed")
        }
    }
}
