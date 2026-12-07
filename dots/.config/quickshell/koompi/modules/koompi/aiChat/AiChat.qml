import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.aiChat.composer
import QtQuick
import QtQuick.Layouts
import "focus.js" as FocusChain

// The chat tab: a transcript over a composer, with the command table, its
// completion, the context meter and the recall strip between them. The
// transcript and the composer never name each other; this file wires them.
// An empty conversation has the field in the middle, with three things to ask under it.
Item {
    id: root
    property real padding: 4
    property string commandPrefix: "/"
    readonly property ChatTranscript transcriptItem: transcript
    readonly property bool empty: transcript.shownIds.length === 0

    // 1 while the conversation is empty, 0 once it has a message: the field's lift and the
    // heading's and starters' fade ride it
    property real emptiness: root.empty ? 1 : 0
    property bool settled: false
    Behavior on emptiness {
        enabled: root.settled
        animation: Appearance.animation.elementMove.numberAnimation.createObject(this)
    }
    Component.onCompleted: Qt.callLater(() => root.settled = true)
    // The field, and whatever sits on it, rise by a transform while the conversation is empty, so the
    // heading, the field and the starters stand in the middle. The list keeps its size, so the first
    // message does not resize it under its rows while the field slides down.
    readonly property real stackTop: [contextMeter, recallStrip, undoBar, helpSheet, attachMenu, modelPicker]
        .filter(item => item.visible && item.height > 0).reduce((top, item) => Math.min(top, item.y), composer.y)
    readonly property real lift: {
        const above = heading.implicitHeight + Appearance.spacing.normal;
        const block = above + composer.y + composer.height - root.stackTop + Appearance.spacing.normal + starters.implicitHeight;
        return Math.max(0, root.stackTop - Math.max(above, (column.height - block) / 2 + above));
    }
    readonly property real rise: -root.lift * root.emptiness

    onFocusChanged: focus => {
        if (focus) {
            composer.focusInput();
        }
    }

    // Typing anywhere in the chat types into the composer. Only text moves the focus there: Shift on its way to
    // Shift+Tab, an arrow in the messages or Escape stay where they are.
    Keys.onPressed: event => {
        if (event.text.length > 0 && (event.modifiers & ~Qt.ShiftModifier) === 0 && event.text.charCodeAt(0) > 0x20) {
            composer.insertText(event.text);
            event.accepted = true;
        }
        if (event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageUp) {
                transcript.pageUp();
                event.accepted = true;
            } else if (event.key === Qt.Key_PageDown) {
                transcript.pageDown();
                event.accepted = true;
            }
        }
        if ((event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.ShiftModifier) && event.key === Qt.Key_O) {
            Ai.clearMessages();
        }
    }

    // The chat's part of the window's Tab walk (focus.js), in order: what you type, its sheet, send (Stop while an
    // answer comes) and the pill's fixes, the agent's Cancel, attach and its menu or file, the model and its picker,
    // Undo, the recalled memories, then the starters of an empty chat or the conversation, and the way to its end.
    function tabGroups(from) {
        return [composer.fieldItem, helpSheet, composer.sendItem, transcript.statusItem.fixRow, composer.activityItem,
            composer.attachItem, attachMenu, composer.fileItem, transcript.statusItem.modelButton, modelPicker, undoBar,
            recallStrip, root.empty ? starters : transcript, scrollButton];
    }

    // A slash line goes to the command table, anything else to the model.
    function submit(inputText) {
        recallStrip.reset();
        if (inputText.startsWith(root.commandPrefix)) {
            const words = inputText.split(" ");
            const command = words[0].substring(1);
            if (!commandTable.run(command, words.slice(1)))
                Ai.addMessage(Translation.tr("Unknown command:") + " " + command, Ai.interfaceRole);
        } else {
            Ai.sendUserMessage(inputText);
        }
        // Always scroll to bottom when user sends a message
        Qt.callLater(transcript.positionAtEnd);
    }

    ChatCommands {
        id: commandTable
        prefix: root.commandPrefix
        onModelPickerRequested: composer.modelPickerShown = true
    }

    CommandCompletion {
        id: completionSource
        commands: commandTable
    }

    // While the picker is open, a press anywhere else closes it and stops there,
    // the way a popup swallows the click that dismisses it.
    MouseArea {
        id: outsidePicker
        anchors.fill: parent
        z: 1
        visible: composer.modelPickerShown
        acceptedButtons: Qt.AllButtons
        onPressed: mouse => {
            const point = outsidePicker.mapToItem(modelPicker, mouse.x, mouse.y);
            if (modelPicker.contains(Qt.point(point.x, point.y))) {
                mouse.accepted = false;
                return;
            }
            modelPicker.dismissed();
        }
    }

    ColumnLayout {
        id: column
        anchors {
            fill: parent
            margins: root.padding
        }
        spacing: root.padding

        ChatTranscript {
            id: transcript
            Layout.fillWidth: true
            Layout.fillHeight: true
            padding: root.padding
            routeHost: composer.modelSlot
            tipCeiling: composer.box
            messageInputField: composer
            onModelPickerRequested: composer.modelPickerShown = true
            onKeyRequested: composer.prefill(root.commandPrefix + "key ")
            onComposerFocusRequested: composer.focusInput()
        }

        Item { // the way back to the newest message waits here, under the messages, never on one
            id: band
            objectName: "scrollBand"
            Layout.fillWidth: true
            implicitHeight: scrollButton.implicitHeight + Appearance.spacing.hairline * 2

            ScrollToBottomButton {
                id: scrollButton
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                target: transcript.listView
            }
        }

        ContextMeter {
            id: contextMeter
            Layout.fillWidth: true
            spacing: root.padding
            transform: Translate { y: root.rise }
        }

        RecallStrip {
            id: recallStrip
            Layout.fillWidth: true
            prefix: root.commandPrefix
            transform: Translate { y: root.rise }
        }

        RowLayout { // Undo-clear bar
            id: undoBar
            transform: Translate { y: root.rise }
            visible: Ai.canUndoClear
            Layout.alignment: Qt.AlignHCenter
            spacing: 5

            StyledText {
                font.pixelSize: Appearance.font.pixelSize.small
                color: Appearance.colors.colOnSurfaceVariant
                text: Translation.tr("Chat cleared")
            }
            ApiCommandButton {
                buttonText: Translation.tr("Undo")
                onClicked: Ai.undoClear()
            }
        }

        KeyboardHelpSheet {
            id: helpSheet
            transform: Translate { y: root.rise }
            Layout.fillWidth: true
            shown: composer.helpShown
            onDismissed: composer.helpShown = false
        }

        AttachMenu {
            id: attachMenu
            transform: Translate { y: root.rise }
            Layout.fillWidth: true
            visible: composer.attachMenuShown
            onVisibleChanged: if (visible) Qt.callLater(attachMenu.focusFirst)
            onInsertText: text => {
                composer.insertText(text);
                composer.attachMenuShown = false;
            }
            onAttachPath: path => {
                Ai.attachFile(path);
                composer.attachMenuShown = false;
            }
            onFilePathRequested: {
                composer.prefill(root.commandPrefix + "attach ");
                composer.attachMenuShown = false;
            }
        }

        ModelPicker {
            id: modelPicker
            transform: Translate { y: root.rise }
            Layout.fillWidth: true
            visible: composer.modelPickerShown
            onVisibleChanged: if (visible) Qt.callLater(modelPicker.focusFirst)
            models: Ai.modelList.map(id => ({
                id: id,
                name: Ai.models[id]?.name ?? id,
                description: Ai.models[id]?.description ?? "",
                auth: Ai.models[id]?.auth ?? ""
            }))
            currentId: Ai.currentModelId
            onPicked: id => {
                composer.modelPickerShown = false;
                Ai.setModel(id);
            }
            onDismissed: composer.modelPickerShown = false
            onProvidersRequested: {
                composer.modelPickerShown = false;
                SettingsPages.openNamed("ai");
            }
        }

        ChatComposer {
            id: composer
            transform: Translate { y: root.rise }
            Layout.fillWidth: true
            padding: root.padding
            inputHeightLimit: root.height * 3 / 5
            prefix: root.commandPrefix
            completion: completionSource
            onTextChanged: recallStrip.noteTyping(composer.text)
            // However the picker closed (a pick, Escape, a click outside, the
            // chip again), typing carries on in the composer; a Tab out of it keeps its place.
            onModelPickerShownChanged: {
                const at = root.Window.activeFocusItem;
                if (!composer.modelPickerShown && (!at || modelPicker.activeFocus || !FocusChain.isStop(at)))
                    composer.focusInput();
            }
            onSubmitted: text => root.submit(text)
            onPageScrollRequested: dir => {
                if (dir === "up")
                    transcript.pageUp();
                else if (dir === "down")
                    transcript.pageDown();
                else if (dir === "home")
                    transcript.positionAtBeginning();
                else
                    transcript.positionAtEnd();
            }
            onRetryRequested: {
                Ai.retryRequest();
                transcript.stallDetected = false;
            }
        }
    }

    StyledText {
        id: heading
        x: column.x
        y: column.y + root.stackTop + root.rise - Appearance.spacing.normal - heading.height
        width: column.width
        visible: root.emptiness > 0
        opacity: root.emptiness
        horizontalAlignment: Text.AlignHCenter
        text: Translation.tr("Ask about this computer")
        color: Appearance.colors.colOnLayer0
        font {
            family: Appearance.font.family.title
            pixelSize: Appearance.font.pixelSize.huge
            variableAxes: Appearance.font.variableAxes.title
        }
    }

    ChatStarters {
        id: starters
        x: column.x
        y: column.y + composer.y + composer.height + root.rise + Appearance.spacing.normal
        width: column.width
        room: column.width
        visible: root.emptiness > 0
        opacity: root.emptiness
        onChosen: text => {
            composer.text = "";
            composer.submit(text);
        }
    }
}
