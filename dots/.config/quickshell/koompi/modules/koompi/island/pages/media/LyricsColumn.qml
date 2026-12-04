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
        Layout.fillHeight: true
        Layout.preferredHeight: synced.fullHeight
        visible: !Lyrics.synced
        lines: Lyrics.lines
    }

    // timed lines keep their own height and the source line takes what is left, its words at the top, so they sit
    // one step under the lines and not at the column's foot; the words fill too, or the row could grow no taller
    // than them and the layout would hand the rest out between the lines and the row
    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: Lyrics.synced
        spacing: Appearance.spacing.small

        StyledText {
            objectName: "lyrics-source"
            Layout.fillWidth: true
            Layout.fillHeight: true
            verticalAlignment: Text.AlignTop
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.subtext
            text: Lyrics.source === "sidecar" ? Translation.tr("From a file beside the song") : Lyrics.source === "cache" ? Translation.tr("Saved on this computer") : Translation.tr("From lrclib.net")
        }
        StyledText {
            objectName: "lyrics-untimed"
            Layout.alignment: Qt.AlignTop
            visible: !Lyrics.synced
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: root.scheme.subtext
            text: Translation.tr("Not timed")
        }
    }
}
