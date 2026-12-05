import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions
import qs.modules.koompi.aiChat.activity
import qs.modules.koompi.aiChat.composer
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import "focus.js" as FocusChain

// The input area: one box with the field, attach, the model and send; above it the
// command palette and the agent activity panel. What it needs from the transcript
// goes out as signals; it never reaches for an id.
ColumnLayout {
    id: root
    property real padding: 4
    property real inputHeightLimit: 0
    property string prefix: "/"
    property CommandCompletion completion: null
    readonly property var suggestionList: root.completion?.entries ?? []
    property alias text: messageInputField.text
    property bool helpShown: false
    property bool attachMenuShown: false
    property bool modelPickerShown: false
    property alias modelSlot: modelSlotRow
    property alias box: inputWrapper
    readonly property bool suggestionsVisible: suggestions.visible
    // the window's Tab walk (focus.js) takes these in its own order: what you type, send, attach
    readonly property Item fieldItem: messageInputField
    readonly property Item sendItem: sendButton
    readonly property Item attachItem: attachButton
    readonly property Item fileItem: attachedFileIndicator
    readonly property Item activityItem: agentPanel

    signal submitted(string text)
    signal pageScrollRequested(string dir) // "up", "down", "home" or "end"
    signal retryRequested()

    property var inputHistory: []
    property int historyCursor: -1
    property string historyDraft: ""

    function prefill(cmd) {
        messageInputField.text = cmd;
        messageInputField.cursorPosition = messageInputField.text.length;
        messageInputField.forceActiveFocus();
    }

    function insertText(text) {
        messageInputField.insert(messageInputField.cursorPosition, text);
        messageInputField.forceActiveFocus();
    }

    function focusInput() {
        messageInputField.forceActiveFocus();
    }

    // Send what is typed, or stop the answer that is coming: the button's click, its key, the pointer
    function sendOrStop() {
        if (Ai.requestActive) {
            Ai.cancelRequest();
            return;
        }
        const inputText = messageInputField.text;
        root.submit(inputText);
        messageInputField.clear();
    }

    function recallHistory(step) {
        if (root.inputHistory.length === 0)
            return;
        if (root.historyCursor === -1)
            root.historyDraft = messageInputField.text;
        const next = Math.min(root.inputHistory.length - 1, Math.max(-1, root.historyCursor + step));
        root.historyCursor = next;
        messageInputField.text = next === -1 ? root.historyDraft : root.inputHistory[root.inputHistory.length - 1 - next];
        messageInputField.cursorPosition = messageInputField.text.length;
    }

    // Records the line in the history, then hands it out as `submitted`.
    function submit(inputText) {
        root.historyCursor = -1;
        root.historyDraft = "";
        if (inputText.trim().length > 0 && root.inputHistory[root.inputHistory.length - 1] !== inputText) {
            root.inputHistory = root.inputHistory.concat([inputText]).slice(-50);
        }
        root.submitted(inputText);
    }

    Process {
        id: decodeImageAndAttachProc
        property string imageDecodePath: Directories.cliphistDecode
        property string imageDecodeFileName: "image"
        property string imageDecodeFilePath: `${imageDecodePath}/${imageDecodeFileName}`
        function handleEntry(entry: string) {
            imageDecodeFileName = parseInt(entry.match(/^(\d+)\t/)[1]);
            decodeImageAndAttachProc.exec(["bash", "-c", `[ -f ${imageDecodeFilePath} ] || echo '${StringUtils.shellSingleQuoteEscape(entry)}' | ${Cliphist.cliphistBinary} decode > '${imageDecodeFilePath}'`]);
        }
        onExited: exitCode => {
            if (exitCode === 0) Ai.attachFile(imageDecodeFilePath);
            else console.error("[AiChat] Failed to decode image in clipboard content");
        }
    }

    DescriptionBox {
        text: root.suggestionList[suggestions.selectedIndex]?.description ?? ""
        showArrows: root.suggestionList.length > 1
    }

    CommandPalette { // Suggestions
        id: suggestions
        visible: root.suggestionList.length > 0 && messageInputField.text.length > 0
        Layout.fillWidth: true
        entries: root.suggestionList
        onAccepted: value => suggestions.acceptSuggestion(value)

        onEntriesChanged: suggestions.selectedIndex = 0

        // The suggestion replaces the word being typed and the caret follows it.
        function acceptSuggestion(word) {
            const words = messageInputField.text.trim().split(/\s+/);
            words[Math.max(0, words.length - 1)] = word;
            root.prefill(words.join(" ") + " ");
        }

        function acceptSelectedWord() {
            if (suggestions.selectedIndex >= 0 && suggestions.selectedIndex < root.suggestionList.length)
                suggestions.acceptSuggestion(root.suggestionList[suggestions.selectedIndex].value);
        }
    }

    AgentActivityPanel { // the agent while it works, above the input
        id: agentPanel
        Layout.fillWidth: true
    }

    component BoxButton: RippleButton {
        implicitWidth: 32
        implicitHeight: 32
        buttonRadius: Appearance.rounding.full
        colBackground: "transparent"
        colBackgroundHover: Appearance.colors.colLayer2Hover
        colBackgroundToggled: Appearance.colors.colLayer2
        colBackgroundToggledHover: Appearance.colors.colLayer2Hover
        colRipple: Appearance.colors.colLayer2Active
        colRippleToggled: Appearance.colors.colLayer2Active
    }

    Rectangle { // the box: what you type, and under it attach, the model and send
        id: inputWrapper
        Layout.fillWidth: true
        radius: Appearance.rounding.large
        color: Appearance.colors.colLayer1
        border.width: 1
        border.color: Appearance.colors.colLayer0Border
        implicitHeight: boxColumn.implicitHeight + Appearance.spacing.small * 2
        clip: true

        Behavior on implicitHeight {
            animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
        }

        ColumnLayout {
            id: boxColumn
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                margins: Appearance.spacing.small
            }
            spacing: 0

            AttachedFileIndicator {
                id: attachedFileIndicator
                Layout.fillWidth: true
                Layout.bottomMargin: Appearance.spacing.small
                filePath: Ai.pendingFilePath
                onRemove: Ai.attachFile("")
            }

            ScrollView {
                id: inputScrollView
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(root.inputHeightLimit, messageInputField.height)
                clip: true
                ScrollBar.vertical.policy: ScrollBar.AsNeeded

                StyledTextArea { // The actual TextArea (inside ScrollView to enable scrolling)
                    id: messageInputField
                    anchors.fill: parent
                    wrapMode: TextArea.Wrap
                    padding: Appearance.spacing.normal
                    color: Appearance.colors.colOnLayer1
                    placeholderText: Ai.toolStatusLabel.length > 0 ? Ai.toolStatusLabel : Translation.tr("Ask anything")

                    background: null

                    onTextChanged: root.completion?.updateSuggestions(messageInputField.text)

                    Keys.onPressed: event => {
                        const tab = FocusChain.direction(event);
                        if (tab === true && suggestions.visible) {
                            suggestions.acceptSelectedWord();
                            event.accepted = true;
                        } else if (tab !== null) {
                            // A TextArea types a tab for Tab and for Shift+Tab, so the window's
                            // walk is taken by hand, both ways, or the composer is a trap.
                            FocusChain.pass(messageInputField, tab);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_F1) {
                            root.helpShown = !root.helpShown;
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K) {
                            root.prefill(root.prefix);
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_R) {
                            root.retryRequested();
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_End && messageInputField.text.length === 0) {
                            // Only with nothing typed: in a text field Ctrl+End is
                            // the caret's, and taking it would be a papercut.
                            root.pageScrollRequested("end");
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Home && messageInputField.text.length === 0) {
                            root.pageScrollRequested("home");
                            event.accepted = true;
                        } else if ((event.key === Qt.Key_PageUp || event.key === Qt.Key_PageDown) && event.modifiers === Qt.NoModifier) {
                            root.pageScrollRequested(event.key === Qt.Key_PageUp ? "up" : "down");
                            event.accepted = true;
                        } else if ((event.modifiers & Qt.AltModifier) && (event.key === Qt.Key_Up || event.key === Qt.Key_Down)) {
                            root.recallHistory(event.key === Qt.Key_Up ? 1 : -1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up && suggestions.visible) {
                            suggestions.selectedIndex = Math.max(0, suggestions.selectedIndex - 1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down && suggestions.visible) {
                            suggestions.selectedIndex = Math.min(root.suggestionList.length - 1, suggestions.selectedIndex + 1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Up && (messageInputField.text.length === 0 || root.historyCursor >= 0)) {
                            root.recallHistory(1);
                            event.accepted = true;
                        } else if (event.key === Qt.Key_Down && root.historyCursor >= 0) {
                            root.recallHistory(-1);
                            event.accepted = true;
                        } else if ((event.key === Qt.Key_Enter || event.key === Qt.Key_Return)) {
                            if (event.modifiers & Qt.ShiftModifier) {
                                messageInputField.insert(messageInputField.cursorPosition, "\n");
                                event.accepted = true;
                            } else {
                                const inputText = messageInputField.text;
                                messageInputField.clear();
                                root.submit(inputText);
                                event.accepted = true;
                            }
                        } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                            // Intercept Ctrl+V to handle image/file pasting
                            if (event.modifiers & Qt.ShiftModifier) {
                                // Let Shift+Ctrl+V = plain paste
                                messageInputField.text += Quickshell.clipboardText;
                                event.accepted = true;
                                return;
                            }
                            const currentClipboardEntry = Cliphist.entries[0];
                            const cleanCliphistEntry = StringUtils.cleanCliphistEntry(currentClipboardEntry);
                            if (/^\d+\t\[\[.*binary data.*\d+x\d+.*\]\]$/.test(currentClipboardEntry)) { // an image
                                decodeImageAndAttachProc.handleEntry(currentClipboardEntry);
                                event.accepted = true;
                                return;
                            } else if (cleanCliphistEntry.startsWith("file://")) {
                                const fileName = decodeURIComponent(cleanCliphistEntry);
                                Ai.attachFile(fileName);
                                event.accepted = true;
                                return;
                            }
                            event.accepted = false; // No image, let text pasting proceed
                        } else if (event.key === Qt.Key_Escape) {
                            // Esc: close a sheet > cancel request > detach file > propagate (close the window)
                            if (root.helpShown || root.attachMenuShown || root.modelPickerShown) {
                                root.helpShown = false;
                                root.attachMenuShown = false;
                                root.modelPickerShown = false;
                                event.accepted = true;
                            } else if (Ai.requestActive) {
                                Ai.cancelRequest();
                                event.accepted = true;
                            } else if (Ai.pendingFilePath.length > 0) {
                                Ai.attachFile("");
                                event.accepted = true;
                            } else {
                                event.accepted = false;
                            }
                        }
                    }
                }
            }
            RowLayout {
                id: commandButtonsRow
                Layout.fillWidth: true
                spacing: Appearance.spacing.small

                BoxButton {
                    id: attachButton
                    toggled: root.attachMenuShown
                    onClicked: root.attachMenuShown = !root.attachMenuShown
                    Accessible.name: Translation.tr("Attach")
                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        iconSize: Appearance.font.pixelSize.larger
                        color: Appearance.colors.colOnLayer1
                        text: "attach_file"
                    }

                    StyledToolTip {
                        id: attachTip
                        // above the box, clear of the field and of the buttons beside it
                        y: attachTip.visible ? attachButton.mapFromItem(inputWrapper, 0, 0).y - attachTip.implicitHeight - Appearance.spacing.small : 0
                        text: Translation.tr("A screenshot, the selection, this window, or a file")
                    }
                }

                RowLayout {
                    // The model button: the status line's first row, with its dot, the
                    // model's name and where it runs, lands here. A click on the name picks.
                    id: modelSlotRow
                    spacing: 0
                }

                Item {
                    Layout.fillWidth: true
                }

                BoxButton {
                    id: sendButton
                    enabled: Ai.requestActive || messageInputField.text.length > 0
                    // the accent is for one thing in the window: sending what you typed. It is the
                    // glyph that turns green, on a plate raised one step, never a green plate
                    toggled: !Ai.requestActive && sendButton.enabled
                    colBackground: Appearance.colors.colLayer2
                    colBackgroundToggled: Appearance.colors.colSelected
                    colBackgroundToggledHover: Appearance.colors.colSelectedHover
                    colRippleToggled: Appearance.colors.colSelectedActive
                    Accessible.name: Ai.requestActive ? Translation.tr("Stop response") : Translation.tr("Send message")

                    // Enter and Space on the focused button (PressOnEnter, the Button's own Space)
                    onClicked: root.sendOrStop()

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: sendButton.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.sendOrStop()
                    }

                    contentItem: MaterialSymbol {
                        anchors.centerIn: parent
                        horizontalAlignment: Text.AlignHCenter
                        iconSize: Appearance.font.pixelSize.larger
                        color: sendButton.toggled ? Appearance.colors.colSelectedAccent : Appearance.colors.colOnLayer2
                        text: Ai.requestActive ? "stop" : "arrow_upward"
                    }
                }
            }
        }
    }
}
