import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island

Item {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    property string icon: ""
    property string text: ""
    property real progress: -1
    // the window binds icon, text and progress; the rest comes off the island's spec
    readonly property var spec: root.QsWindow.window?.island?.peekSpec ?? null
    // "error" for a warning
    property string tone: root.spec?.tone ?? ""
    readonly property bool hasBar: root.progress >= 0
    readonly property bool warning: root.tone === "error"
    readonly property color ink: root.warning ? root.scheme.onError : root.scheme.fg
    readonly property bool isNotice: root.spec?.id === "notice"
    readonly property bool isDictation: root.spec?.id === "dictation"

    // a notice keeps one width, so a newer one changes only the words; dictation asks for its own, and a second line
    // for an error's fix
    implicitWidth: root.isNotice ? IslandMetrics.peekMaxWidth : root.isDictation ? dictation.implicitWidth : row.implicitWidth + 2 * Appearance.spacing.large
    implicitHeight: root.isDictation ? dictation.implicitHeight : IslandMetrics.peekHeight

    NoticeRow {
        id: notice
        objectName: "noticeRow"
        anchors.fill: parent
        visible: root.isNotice
        scheme: root.scheme
        notice: root.spec?.notice ?? null
    }

    DictationRow {
        id: dictation
        objectName: "dictationRow"
        anchors.fill: parent
        visible: root.isDictation
        scheme: root.scheme
    }

    TapHandler {
        enabled: root.isNotice && !!root.spec?.open
        onTapped: root.spec.open()
    }

    HoverHandler {
        enabled: root.isNotice && !!root.spec?.open
        cursorShape: Qt.PointingHandCursor
    }

    Rectangle {
        anchors {
            fill: parent
            margins: Appearance.spacing.small
        }
        visible: root.warning
        radius: Appearance.rounding.full
        color: root.scheme.error
    }

    RowLayout {
        id: row
        visible: !root.isNotice && !root.isDictation
        // centred, so a short line sits in the middle of a pill held at its minimum width
        anchors.centerIn: parent
        width: Math.min(root.width - 2 * Appearance.spacing.large, row.implicitWidth)
        spacing: Appearance.spacing.normal

        MaterialSymbol {
            Layout.alignment: Qt.AlignVCenter
            visible: root.icon.length > 0
            text: root.icon
            fill: 1
            iconSize: Appearance.font.pixelSize.larger
            color: root.ink
        }

        StyledText {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            text: root.text
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.ink
        }

        StyledText {
            id: value
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: widest.advanceWidth
            visible: root.hasBar
            horizontalAlignment: Text.AlignRight
            text: Math.round(root.progress * 100)
            font.pixelSize: Appearance.font.pixelSize.small
            color: root.ink

            // as wide as "100", so the bar holds still while the number changes
            TextMetrics {
                id: widest
                font: value.font
                text: "100"
            }
        }

        StyledProgressBar {
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: IslandMetrics.peekBarWidth
            visible: root.hasBar
            value: Math.max(0, Math.min(1, root.progress))
            valueBarWidth: IslandMetrics.peekBarWidth
            highlightColor: root.warning ? root.scheme.onError : root.scheme.accent
            trackColor: root.scheme.elementActive
        }
    }
}
