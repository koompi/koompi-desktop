import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import "endpoint-form.js" as Form

/**
 * The ChatGPT plan: "Continue with ChatGPT" while signed out; who is signed in,
 * Manage usage and Sign out while signed in; and the model the chat uses through
 * the plan, picked from the plan's own list (ChatGptAccount.models). A pick is
 * `ai.planModel` (the slug) and the one `ai.extraModels` entry with
 * `auth: "chatgpt"`; a model id typed by hand is the fallback when the list can't
 * be read. The sign-in itself is ChatGptAccount, which runs scripts/ai/chatgpt_auth.py.
 */
ColumnLayout {
    id: root

    readonly property var entries: Config.options.ai.extraModels ?? []
    readonly property var planModels: root.entries
        .map((entry, index) => ({ "entry": entry, "index": index }))
        .filter(row => Form.isPlan(row.entry))
    // the slug picked, lower-cased; until one is, the plan entry typed by hand before the list
    readonly property string picked: {
        const chosen = `${Config.options.ai.planModel ?? ""}`.trim();
        if (chosen.length > 0) return chosen.toLowerCase();
        return root.planModels.length > 0 ? Form.idOf(root.planModels[0].entry) : "";
    }
    property string addProblem: ""

    readonly property string state: ChatGptAccount.signingIn ? "signing-in"
        : !ChatGptAccount.known ? "unknown"
        : ChatGptAccount.signedIn ? "signed-in" : "signed-out"
    // the model part: "" nothing to pick from, "loading", "list", or "failed" (the typed id then)
    readonly property string listState: root.state !== "signed-in" || !ChatGptAccount.planUsage ? ""
        : ChatGptAccount.models.length > 0 ? "list"
        : ChatGptAccount.modelsKnown || ChatGptAccount.modelsProblem.length > 0 ? "failed"
        : "loading"
    readonly property var offered: ChatGptAccount.models.map(model => Form.idOf({ "model": model.slug }))
    // the plan entries the list on screen does not hold, each with Remove
    readonly property var otherPlanModels: root.planModels
        .filter(row => root.listState !== "list" || root.offered.indexOf(Form.idOf(row.entry)) < 0)
    readonly property bool windowShown: root.Window.visibility !== Window.Hidden
    readonly property bool noteOnScreen: note.visible && root.windowShown
    readonly property bool automatic: (Persistent.states?.ai?.model ?? "") === "auto"

    Layout.fillWidth: true
    spacing: 6

    // the chat's plan model becomes `slug`: one plan entry, every other entry as it was
    function pick(slug: string, name: string): bool {
        const id = slug.trim();
        const key = id.toLowerCase();
        if (key.length === 0) return false;
        if (key === "remote" || key === "local" || key === "auto" || root.entries.some(entry => !Form.isPlan(entry) && Form.idOf(entry) === key)) {
            root.addProblem = Translation.tr("That model is already in the list.");
            return false;
        }
        const first = root.picked.length === 0;
        root.addProblem = "";
        Config.options.ai.planModel = id;
        Config.options.ai.extraModels = Form.withPlanModel(root.entries, id, name);
        // the first plan model picked turns Automatic on (design 7.3, open for the founder)
        if (first) Persistent.states.ai.model = "auto";
        return true;
    }

    function removePlanModel(index: int) {
        if (Form.idOf(root.entries[index]) === `${Config.options.ai.planModel ?? ""}`.trim().toLowerCase())
            Config.options.ai.planModel = "";
        Config.options.ai.extraModels = Form.removed(root.entries, index);
    }

    onListStateChanged: modelFade.restart()
    onWindowShownChanged: if (root.windowShown) ChatGptAccount.refreshModels()
    onNoteOnScreenChanged: if (root.noteOnScreen) Persistent.states.ai.planNoteShown = true
    Component.onCompleted: {
        ChatGptAccount.refreshModels();
        if (root.noteOnScreen) Persistent.states.ai.planNoteShown = true;
    }

    // a new state fades in as one; the note leaves on its own fade
    NumberAnimation {
        id: modelFade
        target: modelArea
        property: "opacity"
        from: 0
        to: 1
        duration: Appearance.animation.elementMoveFast.duration
        easing.type: Appearance.animation.elementMoveFast.type
        easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
    }
    SequentialAnimation {
        id: noteLeave
        NumberAnimation {
            target: note
            property: "opacity"
            to: 0
            duration: Appearance.animation.elementMoveFast.duration
            easing.type: Appearance.animation.elementMoveFast.type
            easing.bezierCurve: Appearance.animation.elementMoveFast.bezierCurve
        }
        ScriptAction {
            script: {
                ChatGptAccount.dismissNote();
                note.opacity = 1;
            }
        }
    }

    ProviderRow {
        logo: "openai-symbolic.svg"
        title: Translation.tr("ChatGPT plan")
        subtitleIsProblem: ChatGptAccount.problem.length > 0 || (root.state === "signed-in" && !ChatGptAccount.planUsage)
        subtitle: ChatGptAccount.problem.length > 0 ? ChatGptAccount.problem
            : root.state === "signing-in" ? Translation.tr("Finish signing in in your browser.")
            : root.state === "unknown" ? Translation.tr("Checking…")
            : root.state === "signed-out" ? Translation.tr("Use your ChatGPT plan instead of an API key.")
            : !ChatGptAccount.planUsage ? Translation.tr("Signed in as %1, but this sign-in doesn't include plan usage.").arg(ChatGptAccount.email)
            : Translation.tr("Signed in as %1").arg(ChatGptAccount.email)

        RippleButton {
            id: continueButton
            objectName: "continueWithChatGpt"
            visible: root.state === "signed-out"
            implicitHeight: 36
            horizontalPadding: 14
            buttonRadius: Appearance.rounding.full
            colBackground: Appearance.m3colors.m3onSurface
            colBackgroundHover: ColorUtils.mix(Appearance.m3colors.m3onSurface, Appearance.m3colors.m3surface, 0.85)
            colRipple: ColorUtils.mix(Appearance.m3colors.m3onSurface, Appearance.m3colors.m3surface, 0.7)
            Accessible.name: continueLabel.text
            onClicked: ChatGptAccount.signIn()
            contentItem: RowLayout {
                spacing: 8
                CustomIcon {
                    implicitWidth: 18
                    implicitHeight: 18
                    width: 18
                    height: 18
                    source: "openai-symbolic.svg"
                    colorize: true
                    color: Appearance.m3colors.m3surface
                }
                StyledText {
                    id: continueLabel
                    text: Translation.tr("Continue with ChatGPT")
                    font.pixelSize: Appearance.font.pixelSize.small
                    font.weight: Font.Medium
                    color: Appearance.m3colors.m3surface
                }
            }
        }
        RippleButtonWithIcon {
            visible: root.state === "signing-in" && ChatGptAccount.signInUrl.length > 0
            materialIcon: "open_in_new"
            mainText: Translation.tr("Open the page again")
            onClicked: ChatGptAccount.reopenSignInPage()
        }
        RippleButtonWithIcon {
            objectName: "cancelSignIn"
            visible: root.state === "signing-in"
            materialIcon: "close"
            mainText: Translation.tr("Cancel")
            onClicked: ChatGptAccount.cancelSignIn()
        }
        RippleButtonWithIcon {
            objectName: "manageUsage"
            visible: root.state === "signed-in"
            materialIcon: "data_usage"
            mainText: Translation.tr("Manage usage")
            onClicked: Qt.openUrlExternally(ChatGptAccount.manageUsageUrl)
        }
        RippleButtonWithIcon {
            objectName: "signOut"
            visible: root.state === "signed-in"
            enabled: !ChatGptAccount.signingOut
            materialIcon: "logout"
            mainText: Translation.tr("Sign out")
            onClicked: ChatGptAccount.signOut()
        }
    }

    // the model the chat uses with the plan; picking it in the chat says "Using ChatGPT plan"
    ColumnLayout {
        id: modelArea
        objectName: "planModelArea"
        Layout.fillWidth: true
        Layout.leftMargin: 34
        visible: root.listState !== "" || root.planModels.length > 0
        spacing: 2

        // developers.openai.com/siwc/ui-ux-guidelines: the first sign-in only, one action
        NoticeBox {
            id: note
            objectName: "planNote"
            Layout.fillWidth: true
            Layout.bottomMargin: 4
            visible: root.listState !== "" && ChatGptAccount.noteDue
            text: `<b>${Translation.tr("You're using your ChatGPT plan")}</b><br>`
                + Translation.tr("Questions you send with a ChatGPT model use your plan and go to OpenAI. That is between you and OpenAI, separate from KOOMPI.")
            RippleButtonWithIcon {
                objectName: "planNoteOk"
                enabled: !noteLeave.running
                materialIcon: "check"
                mainText: Translation.tr("Got it")
                onClicked: noteLeave.restart()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.listState !== ""
            StyledText {
                objectName: "planModelLine"
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.pixelSize: Appearance.font.pixelSize.smaller
                color: root.listState === "failed" ? Appearance.colors.colError : Appearance.colors.colSubtext
                text: root.listState === "loading" ? Translation.tr("Reading your plan's models…")
                    : root.listState === "list" ? Translation.tr("Pick the model the chat uses with your plan.")
                    : ChatGptAccount.modelsProblem.length > 0 ? ChatGptAccount.modelsProblem
                    : Translation.tr("Your plan lists no models to pick from.")
            }
            RippleButtonWithIcon {
                objectName: "planModelsRetry"
                visible: root.listState === "failed"
                enabled: !ChatGptAccount.modelsLoading
                materialIcon: "refresh"
                mainText: Translation.tr("Try again")
                onClicked: ChatGptAccount.refreshModels()
            }
        }

        Repeater {
            model: root.listState === "list" ? ChatGptAccount.models : []
            delegate: StyledRadioButton {
                id: option
                required property var modelData
                objectName: `planModel:${option.modelData.slug}`
                Layout.fillWidth: true
                // the binding below says which is picked; a click asks, it does not toggle
                checkable: false
                checked: Form.idOf({ "model": option.modelData.slug }) === root.picked
                description: option.modelData.name
                Accessible.name: option.modelData.name
                onClicked: root.pick(option.modelData.slug, option.modelData.name)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: root.listState === "failed"
            MaterialTextField {
                id: planModelField
                objectName: "planModelField"
                Layout.fillWidth: true
                placeholderText: Translation.tr("Model id")
                onAccepted: if (root.pick(text, "")) text = ""
                onTextChanged: root.addProblem = ""
            }
            RippleButtonWithIcon {
                objectName: "planModelUse"
                enabled: planModelField.text.trim().length > 0
                materialIcon: "check"
                mainText: Translation.tr("Use")
                onClicked: if (root.pick(planModelField.text, "")) planModelField.text = ""
            }
        }
        StyledText {
            Layout.fillWidth: true
            visible: root.addProblem.length > 0
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colError
            text: root.addProblem
        }

        RippleButton {
            id: autoRow
            objectName: "autoSwitch"
            Layout.fillWidth: true
            Layout.topMargin: 4
            visible: root.picked.length > 0
            implicitHeight: autoContent.implicitHeight + 8 * 2 // ConfigSwitch's row
            Accessible.role: Accessible.CheckBox
            Accessible.checkable: true
            Accessible.checked: root.automatic
            Accessible.name: autoLabel.text
            onClicked: Persistent.states.ai.model = root.automatic ? "local" : "auto"
            contentItem: RowLayout {
                id: autoContent
                spacing: 10
                StyledText {
                    id: autoLabel
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.pixelSize: Appearance.font.pixelSize.small
                    color: Appearance.colors.colOnSecondaryContainer
                    text: Translation.tr("Use ChatGPT when online")
                }
                StyledSwitch {
                    // the state is Persistent's; a click asks, it does not toggle
                    checkable: false
                    checked: root.automatic
                    down: autoRow.down
                    onClicked: autoRow.clicked()
                }
            }
        }
        StyledText {
            objectName: "autoNote"
            Layout.fillWidth: true
            visible: root.picked.length > 0
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            text: Translation.tr("Questions, and the memory sent with them, go to OpenAI when you're online.")
        }

        StyledText {
            Layout.fillWidth: true
            Layout.topMargin: root.listState === "" ? 0 : 6
            visible: root.otherPlanModels.length > 0
            wrapMode: Text.Wrap
            font.pixelSize: Appearance.font.pixelSize.smaller
            color: Appearance.colors.colSubtext
            text: root.listState === "list" ? Translation.tr("Not in your plan's list now:") : Translation.tr("Models in the chat's model list:")
        }
        Repeater {
            model: root.otherPlanModels
            delegate: RowLayout {
                id: planRow
                required property var modelData
                Layout.fillWidth: true
                StyledText {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    font.family: Appearance.font.family.monospace
                    text: `${planRow.modelData.entry.model}`
                }
                RippleButtonWithIcon {
                    objectName: `removePlanModel:${planRow.modelData.entry.model}`
                    materialIcon: "delete"
                    mainText: Translation.tr("Remove")
                    onClicked: root.removePlanModel(planRow.modelData.index)
                }
            }
        }
    }
}
