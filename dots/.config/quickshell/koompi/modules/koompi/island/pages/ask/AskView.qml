pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.services
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.koompi.aiChat
import qs.modules.koompi.intelligence
import "ask.js" as AskJs
import qs.modules.koompi.island

// One line to the assistant's current thread and model. The answer grows under it.
FocusScope {
    id: root

    readonly property IslandScheme scheme: root.QsWindow.window?.scheme ?? IslandMetrics.theme
    required property real fieldHeight
    required property real capHeight
    signal translateRequested

    readonly property var model: Ai.getModel()
    readonly property string modelName: `${root.model?.name ?? ""}`.length > 0 ? root.model.name : `${root.model?.model ?? ""}`
    readonly property bool local: AiProviders.isLocal(root.model?.endpoint ?? "")
    readonly property string where: root.local ? Translation.tr("On this computer") : AskJs.providerName(root.model)
    readonly property IslandFade route: IslandFade {
        value: [root.local ? "computer" : "cloud", root.where]
    }
    readonly property IslandFade footerRoute: IslandFade {
        value: `${root.modelName} · ${root.where}`
    }
    readonly property string trouble: {
        if (!root.model || `${root.model.model ?? ""}`.length === 0)
            return Translation.tr("No model is set up");
        if (`${root.model.auth ?? ""}` === "chatgpt")
            return ChatGptAccount.known && !ChatGptAccount.signedIn ? Translation.tr("Sign in to ChatGPT to use %1").arg(root.modelName) : "";
        if ((root.model.requires_key ?? false) && Ai.apiKeysLoaded && !Ai.currentModelHasApiKey)
            return Translation.tr("%1 needs an API key").arg(root.modelName);
        return "";
    }

    property string askId: ""
    property string question: ""
    property int reread: 0
    readonly property var exchange: {
        root.reread;
        return root.askId.length > 0 ? AskJs.exchange(Ai.messageIDs, Ai.messageByID, root.askId, root.question, Ai.interfaceRole) : null;
    }
    readonly property bool asked: root.exchange !== null
    readonly property var replies: root.exchange?.replies ?? []
    readonly property string answer: root.replies.map(m => AskJs.visibleText(m.content)).filter(t => t.length > 0).join("\n\n")
    readonly property bool needsApproval: root.replies.some(m => m.functionPending)
    readonly property bool busy: root.asked && root.exchange.last && Ai.requestActive
    readonly property Item focusTarget: root.trouble.length > 0 ? settingsButton : field
    readonly property real fixedHeight: root.fieldHeight + 2 * Appearance.spacing.normal + footer.implicitHeight

    implicitHeight: root.asked ? root.fixedHeight + body.height : root.fieldHeight

    function ask(): void {
        const text = field.text.trim();
        if (text.length === 0 || root.trouble.length > 0)
            return;
        const before = Ai.messageIDs.length;
        Ai.sendUserMessage(text);
        const ids = Ai.messageIDs;
        root.question = text;
        root.askId = ids.length > before ? ids[before] : "";
        field.text = "";
    }

    function cancel(): bool {
        if (!root.busy)
            return false;
        Ai.cancelRequest();
        return true;
    }

    function newChat(): void {
        root.cancel();
        Ai.newThread();
        root.askId = "";
        root.question = "";
        field.forceActiveFocus();
    }

    // an id is listed before its message is mapped, so read the thread again once both are there
    Connections {
        target: Ai
        function onMessageIDsChanged() {
            Qt.callLater(() => root.reread++);
        }
    }

    RowLayout {
        id: fieldRow
        width: root.width
        height: root.fieldHeight
        spacing: Appearance.spacing.normal

        MaterialSymbol {
            Layout.leftMargin: Appearance.spacing.small
            text: "chat_bubble"
            iconSize: Appearance.font.pixelSize.larger
            color: root.scheme.subtext
        }

        StyledTextInput {
            id: field
            objectName: "askField"
            Layout.fillWidth: true
            visible: root.trouble.length === 0
            focus: true
            clip: true
            selectByMouse: true
            color: root.scheme.fg
            font.pixelSize: Appearance.font.pixelSize.normal
            selectionColor: root.scheme.accent
            selectedTextColor: root.scheme.onAccent
            onAccepted: root.ask()

            StyledText {
                anchors.fill: parent
                visible: field.text.length === 0
                text: Translation.tr("Ask anything")
                color: root.scheme.subtext
                font.pixelSize: Appearance.font.pixelSize.normal
                elide: Text.ElideRight
            }
        }

        StyledText {
            objectName: "askTrouble"
            Layout.fillWidth: true
            visible: root.trouble.length > 0
            text: root.trouble
            color: root.scheme.fg
            font.pixelSize: Appearance.font.pixelSize.normal
            elide: Text.ElideRight
        }

        AskButton {
            id: settingsButton
            visible: root.trouble.length > 0
            strong: true
            symbol: "settings"
            label: Translation.tr("Open Settings")
            onClicked: {
                GlobalStates.islandOpen = false;
                SettingsPages.openNamed("ai");
            }
        }

        Row {
            visible: root.trouble.length === 0 && !root.asked
            spacing: Appearance.spacing.small
            opacity: root.route.opacity

            MaterialSymbol {
                anchors.verticalCenter: parent.verticalCenter
                text: root.route.shown?.[0] ?? ""
                iconSize: Appearance.font.pixelSize.normal
                color: root.scheme.subtext
            }
            StyledText {
                anchors.verticalCenter: parent.verticalCenter
                text: root.route.shown?.[1] ?? ""
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.scheme.subtext
            }
        }

        AskButton {
            objectName: "askToTranslate"
            symbol: "translate"
            label: Translation.tr("Translate")
            onClicked: root.translateRequested()
        }
    }

    StyledFlickable {
        id: body
        visible: root.asked
        y: root.fieldHeight + Appearance.spacing.normal
        width: root.width
        height: Math.min(content.implicitHeight, Math.max(0, root.capHeight - root.fixedHeight))
        contentHeight: content.implicitHeight
        clip: true

        Column {
            id: content
            x: Appearance.spacing.small
            width: body.width - Appearance.spacing.small - Appearance.spacing.normal
            spacing: Appearance.spacing.small

            StyledText {
                width: parent.width
                text: root.question
                color: root.scheme.subtext
                font.pixelSize: Appearance.font.pixelSize.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            StyledText {
                objectName: "askAnswer"
                width: parent.width
                visible: root.answer.length > 0
                text: root.answer
                textFormat: Text.MarkdownText
                color: root.scheme.fg
                font.pixelSize: Appearance.font.pixelSize.normal
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                onLinkActivated: link => Qt.openUrlExternally(link)
            }

            ThinkingIndicator {
                visible: root.busy && root.answer.length === 0
                active: visible
                dotColor: root.scheme.accent
            }

            StyledText {
                width: parent.width
                visible: root.needsApproval
                text: Translation.tr("The assistant wants to do something that needs your approval")
                color: root.scheme.accent
                font.pixelSize: Appearance.font.pixelSize.small
                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
            }
        }

        IslandScrollTint {
            view: body
            value: root.scheme.subtext
        }
    }

    RowLayout {
        id: footer
        visible: root.asked
        y: body.y + body.height + Appearance.spacing.normal
        width: root.width
        spacing: Appearance.spacing.small

        StyledText {
            objectName: "askWhere"
            Layout.fillWidth: true
            Layout.leftMargin: Appearance.spacing.small
            text: root.footerRoute.shown ?? ""
            opacity: root.footerRoute.opacity
            color: root.scheme.subtext
            font.pixelSize: Appearance.font.pixelSize.smaller
            elide: Text.ElideRight
        }
        AskButton {
            symbol: "content_copy"
            label: Translation.tr("Copy")
            enabled: root.answer.length > 0
            onClicked: Quickshell.clipboardText = root.answer
        }
        AskButton {
            symbol: "add_comment"
            label: Translation.tr("New chat")
            onClicked: root.newChat()
        }
        AskButton {
            symbol: "open_in_full"
            label: Translation.tr("Open in window")
            strong: root.needsApproval
            onClicked: {
                IntelligenceContext.openChat();
                GlobalStates.islandOpen = false;
            }
        }
    }
}
