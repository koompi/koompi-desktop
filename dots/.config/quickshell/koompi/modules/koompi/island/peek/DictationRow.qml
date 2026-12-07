import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.island

// Kiri's dictation in the peek, from the peek's own parts: a mic glyph, the live level as the peek's bar in the bar's
// text colour, and the words heard so far on one line, the newest kept in view. Finishing says so, done shows what was
// typed beside a check, and an error says what happened in plain words with the fix on a line under it. No plate: while
// the mic is live its glyph takes the bar's recording-light colour, as the bar's own dictation light did.
Item {
    id: root

    required property IslandScheme scheme
    readonly property string phase: Dictation.state
    readonly property bool listening: root.phase === "listening"
    readonly property bool failed: root.phase === "error"
    readonly property var says: root.failed ? root.problem() : root.status()
    // the words take the peek's whole width from the first one on, so a new word moves nothing but the line
    readonly property bool wide: root.listening && Dictation.words.length > 0
    readonly property real natural: root.wide ? IslandMetrics.peekMaxWidth : row.implicitWidth + 2 * Appearance.spacing.large
    // a session's peek grows when it must and never narrows until the session ends
    property real held: 0
    onNaturalChanged: root.held = Math.max(root.held, root.natural)

    implicitWidth: Math.max(root.held, root.natural)
    implicitHeight: Math.max(IslandMetrics.peekHeight, row.implicitHeight + 2 * Appearance.spacing.normal)

    Connections {
        target: Dictation
        function onSerialChanged() {
            root.held = 0;
        }
    }

    // [glyph, line, detail] for the session's state
    function status(): var {
        switch (root.phase) {
        case "listening":
            return ["mic", Dictation.words || Translation.tr("Listening"), ""];
        case "transcribing":
        case "typing":
            return ["mic", Translation.tr("Transcribing"), ""];
        case "done":
            return ["check", Dictation.text, ""];
        case "no_speech":
            return ["mic_off", Translation.tr("Didn't hear anything"), ""];
        case "cancelled":
            // the peek is taken down on this state; nothing is said
            return ["mic_off", "", ""];
        default:
            return ["mic", Translation.tr("Starting"), ""];
        }
    }

    // an error in plain words, with what fixes it; Kiri's own words for a reason this shell does not know
    function problem(): var {
        const log = "~/.local/share/kiri/voice.log";
        switch (Dictation.reason) {
        case "no_model":
            if (Dictation.lang === "km")
                return ["error", Translation.tr("Khmer dictation isn't available yet"), Translation.tr("There's no Khmer speech model on this computer")];
            return ["error", Translation.tr("No English speech model"), Dictation.fix ? Translation.tr("In a terminal, run %1").arg(Dictation.fix) : ""];
        case "model_failed":
            return ["error", Translation.tr("The speech model didn't load"), Translation.tr("Details are in %1").arg(log)];
        case "mic":
            return ["mic_off", Translation.tr("Can't open the microphone"), Translation.tr("Another app may be using it")];
        case "mic_busy":
            return ["mic_off", Translation.tr("Microphone busy, trying again"), ""];
        case "paste_failed":
            return ["content_paste", Translation.tr("Couldn't type the text"), Translation.tr("It's on the clipboard: press Ctrl+V")];
        case "crashed":
            return ["error", Translation.tr("Dictation stopped"), Translation.tr("Details are in %1").arg(log)];
        default:
            return ["error", Dictation.message || Translation.tr("Dictation stopped"), Dictation.hint];
        }
    }

    RowLayout {
        id: row
        anchors {
            left: parent.left
            right: parent.right
            verticalCenter: parent.verticalCenter
            leftMargin: Appearance.spacing.large
            rightMargin: Appearance.spacing.large
        }
        spacing: Appearance.spacing.normal

        MaterialSymbol {
            objectName: "dictationGlyph"
            Layout.alignment: Qt.AlignVCenter
            text: root.says[0]
            fill: 1
            iconSize: Appearance.font.pixelSize.larger
            color: root.listening || root.failed ? root.scheme.error : root.scheme.fg
        }

        StyledProgressBar {
            objectName: "dictationLevel"
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: IslandMetrics.dictationLevelWidth
            visible: root.listening
            value: Dictation.level
            valueBarWidth: IslandMetrics.dictationLevelWidth
            highlightColor: root.scheme.fg
            trackColor: root.scheme.elementActive
        }

        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            Layout.fillWidth: true
            spacing: 0

            StyledText {
                objectName: "dictationLine"
                Layout.fillWidth: true
                text: root.says[1]
                textFormat: Text.PlainText
                // the newest words stay in view; anything else keeps its start
                elide: root.wide ? Text.ElideLeft : Text.ElideRight
                maximumLineCount: 1
                font.pixelSize: Appearance.font.pixelSize.small
                color: root.scheme.fg
            }

            // the fix is read whole: a command too long for the peek's width goes on to a second line, never cut
            StyledText {
                objectName: "dictationDetail"
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.says[2]
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                maximumLineCount: 2
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
            }
        }
    }
}
