import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island.pages.day
import qs.modules.koompi.aiChat
import Quickshell
import qs.modules.koompi.island

// nothing on this computer: one compact row that says so, and asks online only on a press that names what is sent
ColumnLayout {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    readonly property string status: Lyrics.status
    readonly property bool asking: root.status === "needs_consent" || root.status === "searching"
    readonly property bool searching: root.status === "searching"
    readonly property bool offline: root.status === "offline"

    objectName: "lyrics-ask"
    spacing: Appearance.spacing.small

    RowLayout {
        Layout.fillWidth: true
        spacing: Appearance.spacing.small

        MaterialSymbol {
            text: "lyrics"
            iconSize: Appearance.font.pixelSize.larger
            color: root.scheme.subtext
        }
        StyledText {
            objectName: "lyrics-message"
            Layout.fillWidth: true
            elide: Text.ElideRight
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.scheme.fg
            text: root.offline ? Translation.tr("Could not reach lrclib.net") : root.status === "not_found" ? Translation.tr("No lyrics found") : Translation.tr("No lyrics on this computer")
        }
        ThinkingIndicator {
            objectName: "lyrics-searching"
            visible: root.searching
            active: visible
            dotColor: root.scheme.accent
            Accessible.name: Translation.tr("Looking up lyrics")
        }
    }

    RowLayout {
        visible: root.asking || root.offline
        spacing: Appearance.spacing.normal

        IslandPill {
            objectName: "lyrics-lookup"
            // a disabled button loses its fill, and the primary label is drawn for that fill
            primary: !root.searching
            enabled: !root.searching
            label: root.offline ? Translation.tr("Try again") : Translation.tr("Look up online")
            onClicked: Lyrics.lookup()
        }
        LyricsCheck {
            objectName: "lyrics-always"
            visible: root.asking
            checked: Config.options.island.lyrics.online
            label: Translation.tr("Always look up")
            onClicked: Config.options.island.lyrics.online = !Config.options.island.lyrics.online
        }
    }

    StyledText {
        objectName: "lyrics-sends"
        Layout.fillWidth: true
        visible: root.asking
        wrapMode: Text.Wrap
        font.pixelSize: Appearance.font.pixelSize.smaller
        color: root.scheme.subtext
        text: Translation.tr("Sends the title, artist, album and length to lrclib.net")
    }
}
