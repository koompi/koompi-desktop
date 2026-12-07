pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import "translate.js" as TranslateJs
import qs.modules.koompi.island
// the island's labelled button, Ask's and Translate's
import qs.modules.koompi.island.pages.ask

// Source left, result right, each under its language. Online, and only on Enter.
FocusScope {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property real fieldHeight
    required property real capHeight
    property bool stacked: false
    signal askRequested

    readonly property var settings: Config.options.language.translator
    property var languages: []
    property string picking: ""
    readonly property bool panesShown: root.picking.length === 0
    readonly property string localeCode: Qt.locale().name.split("_")[0]
    readonly property Item focusTarget: root.picking.length > 0 ? picker : source
    readonly property string engineName: {
        const e = `${root.settings.engine ?? ""}`;
        return e.length === 0 || e === "auto" ? "Google" : e.charAt(0).toUpperCase() + e.slice(1);
    }

    readonly property real gutter: Appearance.spacing.large
    readonly property real gap: Appearance.spacing.small
    readonly property real paneWidth: root.stacked ? root.width : (root.width - root.gutter) / 2
    readonly property real underHeight: copyButton.implicitHeight
    readonly property real chrome: root.stacked ? 2 * (root.fieldHeight + root.underHeight) + 6 * root.gap + footer.implicitHeight : root.fieldHeight + root.underHeight + 3 * root.gap + footer.implicitHeight
    readonly property real paneMax: Math.max(0, (root.capHeight - root.chrome) / (root.stacked ? 2 : 1))
    // about four lines, so an empty pane still reads as a place to type
    readonly property real paneMin: Math.min(root.paneMax, 6 * Appearance.font.pixelSize.normal)
    readonly property real paneHeight: Math.max(root.paneMin, Math.min(root.paneMax, Math.max(source.implicitHeight, result.implicitHeight)))

    implicitHeight: root.chrome + root.paneHeight * (root.stacked ? 2 : 1)

    function loadLanguages(): void {
        if (root.languages.length === 0 && !listProc.running)
            listProc.running = true;
    }

    function labelFor(value: string, isSource: bool): string {
        if (value.length === 0 || value === "auto")
            return isSource ? Translation.tr("Detect language") : (TranslateJs.findLanguage(root.languages, root.localeCode)?.name ?? Qt.locale().nativeLanguageName);
        return TranslateJs.findLanguage(root.languages, value)?.name ?? value;
    }

    function translate(): void {
        const text = source.text.trim();
        if (text.length > 0)
            runner.run(text, `${root.settings.engine}`, `${root.settings.sourceLanguage}`, `${root.settings.targetLanguage}`);
    }

    function swap(): void {
        const from = `${root.settings.sourceLanguage}`;
        const to = `${root.settings.targetLanguage}`;
        if (from === "auto")
            return;
        root.settings.sourceLanguage = to === "auto" ? root.localeCode : to;
        root.settings.targetLanguage = from;
        if (runner.result.length > 0) {
            source.text = runner.result;
            runner.clear();
        }
    }

    function pick(which: string): void {
        root.loadLanguages();
        root.picking = which;
        picker.current = which === "source" ? `${root.settings.sourceLanguage}` : `${root.settings.targetLanguage}`;
        picker.begin();
    }

    function back(): bool {
        if (root.picking.length === 0)
            return false;
        root.picking = "";
        source.forceActiveFocus();
        return true;
    }

    onVisibleChanged: {
        if (root.visible)
            root.loadLanguages();
    }

    TranslateRunner {
        id: runner
    }

    Process {
        id: listProc
        command: ["trans", "-no-ansi", "-list-all"]
        stdout: StdioCollector {
            id: listOut
            onStreamFinished: root.languages = TranslateJs.parseLanguages(listOut.text)
        }
    }

    GridLayout {
        id: grid
        width: root.width
        columns: root.stacked ? 1 : 2
        columnSpacing: root.gutter
        rowSpacing: root.gap

        RowLayout {
            Layout.row: 0
            Layout.column: 0
            Layout.preferredWidth: root.paneWidth
            Layout.preferredHeight: root.fieldHeight
            spacing: Appearance.spacing.normal

            MaterialSymbol {
                Layout.leftMargin: Appearance.spacing.small
                text: "translate"
                iconSize: Appearance.font.pixelSize.larger
                color: root.scheme.subtext
            }
            AskButton {
                objectName: "sourceLanguage"
                symbol: "expand_more"
                trailingIcon: true
                label: root.labelFor(`${root.settings.sourceLanguage}`, true)
                onClicked: root.pick("source")
            }
            Item {
                Layout.fillWidth: true
            }
        }

        RowLayout {
            Layout.row: root.stacked ? 3 : 0
            Layout.column: root.stacked ? 0 : 1
            Layout.preferredWidth: root.paneWidth
            Layout.preferredHeight: root.fieldHeight
            spacing: Appearance.spacing.small

            AskButton {
                symbol: "swap_horiz"
                enabled: `${root.settings.sourceLanguage}` !== "auto"
                Accessible.name: Translation.tr("Swap languages")
                onClicked: root.swap()
            }
            AskButton {
                objectName: "targetLanguage"
                symbol: "expand_more"
                trailingIcon: true
                label: root.labelFor(`${root.settings.targetLanguage}`, false)
                onClicked: root.pick("target")
            }
            Item {
                Layout.fillWidth: true
            }
            AskButton {
                objectName: "translateToAsk"
                symbol: "chat_bubble"
                label: Translation.tr("Ask")
                onClicked: root.askRequested()
            }
        }

        StyledFlickable {
            id: sourcePane
            Layout.row: 1
            Layout.column: 0
            Layout.preferredWidth: root.paneWidth
            Layout.preferredHeight: root.paneHeight
            opacity: root.panesShown ? 1 : 0
            enabled: root.panesShown
            contentHeight: source.implicitHeight
            clip: true

            TextArea.flickable: StyledTextArea {
                id: source
                objectName: "translateSource"
                focus: true
                background: null
                padding: 0
                leftPadding: Appearance.spacing.small
                rightPadding: Appearance.spacing.small
                wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
                selectByMouse: true
                placeholderText: Translation.tr("Text to translate")
                placeholderTextColor: root.scheme.subtext
                color: root.scheme.fg
                selectionColor: root.scheme.accent
                selectedTextColor: root.scheme.onAccent
                font.pixelSize: Appearance.font.pixelSize.normal
                Keys.onPressed: event => {
                    const ctrl = (event.modifiers & Qt.ControlModifier) !== 0;
                    if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && !(event.modifiers & Qt.ShiftModifier)) {
                        root.translate();
                        event.accepted = true;
                    } else if ((event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) && !ctrl) {
                        root.askRequested();
                        event.accepted = true;
                    }
                }
            }

            IslandScrollTint {
                view: sourcePane
                value: root.scheme.subtext
            }
        }

        StyledFlickable {
            id: resultPane
            Layout.row: root.stacked ? 4 : 1
            Layout.column: root.stacked ? 0 : 1
            Layout.preferredWidth: root.paneWidth
            Layout.preferredHeight: root.paneHeight
            opacity: root.panesShown ? 1 : 0
            enabled: root.panesShown
            contentHeight: result.implicitHeight
            clip: true

            StyledText {
                id: result
                objectName: "translateResult"
                width: resultPane.width - Appearance.spacing.normal
                leftPadding: Appearance.spacing.small
                verticalAlignment: Text.AlignTop
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                font.pixelSize: Appearance.font.pixelSize.normal
                text: runner.running ? Translation.tr("Translating...")
                    : runner.failed ? Translation.tr("Could not translate. Check the connection.")
                    : runner.result.length > 0 ? runner.result : Translation.tr("Translation")
                color: runner.failed ? root.scheme.error : runner.result.length > 0 && !runner.running ? root.scheme.fg : root.scheme.subtext
            }

            IslandScrollTint {
                view: resultPane
                value: root.scheme.subtext
            }
        }

        StyledText {
            Layout.row: 2
            Layout.column: 0
            Layout.preferredWidth: root.paneWidth
            Layout.preferredHeight: root.underHeight
            leftPadding: Appearance.spacing.small
            opacity: root.panesShown ? 1 : 0
            text: Translation.tr("%1 characters").arg(source.length)
            color: root.scheme.subtext
            font.pixelSize: Appearance.font.pixelSize.smaller
        }

        RowLayout {
            Layout.row: root.stacked ? 5 : 2
            Layout.column: root.stacked ? 0 : 1
            Layout.preferredWidth: root.paneWidth
            Layout.preferredHeight: root.underHeight
            opacity: root.panesShown ? 1 : 0
            enabled: root.panesShown

            Item {
                Layout.fillWidth: true
            }
            AskButton {
                id: copyButton
                objectName: "translateCopy"
                symbol: "content_copy"
                label: Translation.tr("Copy")
                enabled: runner.result.length > 0 && !runner.running
                onClicked: Quickshell.clipboardText = runner.result
            }
        }
    }

    Rectangle {
        // a hairline between the panes, not a card around them
        visible: !root.stacked && root.panesShown
        x: root.paneWidth + (root.gutter - width) / 2
        y: root.fieldHeight + root.gap
        width: 1
        height: root.paneHeight + root.gap + root.underHeight
        color: root.scheme.elementActive
    }

    LanguagePicker {
        id: picker
        visible: !root.panesShown
        y: root.stacked && root.picking === "target" ? 2 * root.fieldHeight + root.paneHeight + root.underHeight + 4 * root.gap : root.fieldHeight + root.gap
        width: root.width
        height: root.paneHeight + root.underHeight + root.gap
        languages: root.languages
        withDetect: root.picking === "source"
        onChosen: code => {
            if (root.picking === "source")
                root.settings.sourceLanguage = code;
            else
                root.settings.targetLanguage = code;
            root.back();
        }
        onDismissed: root.back()
    }

    RowLayout {
        id: footer
        y: root.implicitHeight - footer.implicitHeight
        width: root.width
        spacing: Appearance.spacing.small

        MaterialSymbol {
            Layout.leftMargin: Appearance.spacing.small
            text: "cloud"
            iconSize: Appearance.font.pixelSize.normal
            color: root.scheme.subtext
        }
        StyledText {
            objectName: "translateOnline"
            Layout.fillWidth: true
            text: Translation.tr("Online: %1").arg(root.engineName)
            color: root.scheme.subtext
            font.pixelSize: Appearance.font.pixelSize.smaller
            elide: Text.ElideRight
        }
        AskButton {
            strong: true
            symbol: "translate"
            label: Translation.tr("Translate")
            enabled: source.text.trim().length > 0
            onClicked: root.translate()
        }
    }
}
