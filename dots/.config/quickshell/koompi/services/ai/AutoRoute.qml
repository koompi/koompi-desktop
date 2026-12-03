pragma ComponentBehavior: Bound

import qs.modules.common
import qs.services
import QtQuick
import "request-errors.js" as Errors

// docs/agents/ai.md, "Automatic"
QtObject {
    id: root

    property QtObject engine
    readonly property var registry: root.engine?.modelRegistry ?? null

    readonly property bool active: (Persistent.states?.ai?.model ?? "") === "auto"
    // Network.connected is a plain-HTTP fetch, "limited" wherever port 80 is blocked
    readonly property bool online: Network.linked && !Network.captivePortal
    readonly property bool signedIn: ChatGptAccount.signedIn && ChatGptAccount.planUsage
    readonly property string localId: "local"
    // the picked slug; with none picked, the plan entry typed by hand before the list
    readonly property string planId: {
        const models = root.registry?.models ?? {};
        const chosen = `${Config.options?.ai?.planModel ?? ""}`.trim().toLowerCase();
        if (chosen.length > 0)
            return models[chosen]?.auth === "chatgpt" ? chosen : "";
        return Object.keys(models).find(id => models[id]?.auth === "chatgpt") ?? "";
    }
    readonly property bool available: root.planId.length > 0

    property double holdUntil: 0
    readonly property Timer holdTimer: Timer {
        repeat: false
        onTriggered: root.holdUntil = 0
    }

    readonly property string nextReason: !root.available ? "no model picked"
        : !root.online ? "offline"
        : !root.signedIn ? "signed out"
        : root.holdUntil > 0 ? "plan limit"
        : "none"
    readonly property string nextId: root.nextReason === "none" ? root.planId : root.localId

    // the turn in flight keeps the route it was sent on
    property string turnId: ""
    property string turnReason: ""
    property int requests: 0
    property string fallback: ""
    property int fallbackSeconds: -1

    readonly property string effectiveId: root.turnId.length > 0 ? root.turnId : root.nextId
    readonly property string reason: root.turnId.length > 0 ? root.turnReason : root.nextReason
    readonly property bool onPlan: root.active && root.reason === "none"
    readonly property string label: root.active ? root.describe(root.reason) : ""
    // the picker's row and /model's completion
    readonly property var entry: ({
            "name": Translation.tr("Automatic"),
            "description": root.describe(root.nextReason),
            "model": "",
            "endpoint": "",
            "auth": ""
        })

    function reasonText(reason: string): string {
        switch (reason) {
        case "offline":
            return Translation.tr("Offline");
        case "signed out":
            return Translation.tr("Not signed in to ChatGPT");
        case "no model picked":
            return Translation.tr("No plan model picked");
        case "plan limit":
            return Translation.tr("Plan limit reached");
        case "unreachable":
            return Translation.tr("ChatGPT can't be reached");
        }
        return "";
    }

    function describe(reason: string): string {
        if (reason === "none")
            return Translation.tr("Using ChatGPT plan");
        return `${Translation.tr("On this computer")} · ${root.reasonText(reason)}`;
    }

    function pick(feedback: bool, store: bool) {
        if (!root.available) {
            if (feedback)
                root.engine.addMessage(Translation.tr("No plan model picked"), root.engine.interfaceRole);
            return;
        }
        if (store)
            Persistent.states.ai.model = "auto";
        if (feedback)
            root.engine.addMessage(Translation.tr("Model set to %1").arg(Translation.tr("Automatic")), root.engine.interfaceRole);
    }

    function decide() {
        root.turnId = root.active ? root.nextId : "";
        root.turnReason = root.active ? root.nextReason : "";
        root.requests = 0;
        root.fallback = "";
    }

    function take() {
        root.decide();
    }

    // a request with no turn held (a retry after the turn ended) takes one too
    function begin() {
        if (root.turnId.length === 0)
            root.decide();
        root.requests++;
        Errors.takeFailure();
    }

    // true when the turn's first plan request failed before any text in a way that falls back
    function claims(message): bool {
        const failure = Errors.takeFailure();
        if (!root.active || root.turnReason !== "none" || root.requests !== 1 || root.fallback.length > 0)
            return false;
        if (!failure || failure.kind.length === 0 || `${message?.rawContent ?? ""}` !== failure.rendered)
            return false;
        root.fallback = failure.kind;
        root.fallbackSeconds = failure.seconds;
        return true;
    }

    // the request ended; true when the claimed turn is to be sent again, here
    function settle(message, continues: bool, aborted: bool): bool {
        const kind = root.fallback;
        root.fallback = "";
        if (kind.length > 0 && !aborted) {
            root.fallBack(message, kind);
            return true;
        }
        if (kind.length > 0) {
            root.engine.saveChat("lastSession");
            root.engine.responseFinished();
        }
        if (!continues)
            root.release();
        return false;
    }

    function fallBack(message, kind: string) {
        const conversation = root.engine.conversation;
        conversation.removeMessage(conversation.messageIDs.findIndex(id => conversation.messageByID[id] === message));
        if (`${message.localFilePath ?? ""}`.length > 0)
            root.engine.pendingFilePath = message.localFilePath;
        if (kind === "limit")
            root.hold(root.fallbackSeconds);
        root.turnId = root.localId;
        root.turnReason = kind === "limit" ? "plan limit" : "unreachable";
        root.engine.addMessage(kind === "limit"
            ? Translation.tr("Your ChatGPT plan's limit is used up for now. Answered on this computer.")
            : Translation.tr("Couldn't reach ChatGPT. Answered on this computer."), root.engine.interfaceRole);
    }

    // until the reset the error named, else fifteen minutes
    function hold(seconds: int) {
        const ms = 1000 * (seconds > 0 ? seconds : 15 * 60);
        root.holdUntil = Date.now() + ms;
        root.holdTimer.interval = ms;
        root.holdTimer.restart();
    }

    function release() {
        root.turnId = "";
        root.turnReason = "";
        root.requests = 0;
    }
}
