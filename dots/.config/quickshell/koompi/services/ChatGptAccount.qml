pragma Singleton
pragma ComponentBehavior: Bound

import qs.modules.common
import qs.modules.common.functions
import Quickshell
import Quickshell.Io
import QtQuick

/**
 * The ChatGPT plan sign-in as the shell sees it, through scripts/ai/chatgpt_auth.py:
 * `status` for who is signed in, `login` (opens the browser and waits on the
 * loopback), `logout`, and `models`, the plan's models to pick from. A singleton so
 * a sign-in survives leaving Settings > AI and the sidebar can offer one too. No
 * token ever reaches QML: neither `status` nor `models` prints one.
 * KOOMPI_CHATGPT_AUTH names another helper, for tests.
 */
Singleton {
    id: root

    property bool known: false // a status has been read
    property bool signedIn: false
    property string email: ""
    property bool planUsage: false
    readonly property bool signingIn: login.running
    readonly property bool signingOut: logout.running
    // the page the browser was sent to, for "Open the page again"
    property string signInUrl: ""
    // what went wrong with the last sign-in or sign-out, in plain words; "" when nothing
    property string problem: ""

    // the plan's models for this account, [{slug, name}] in OpenAI's order, so the pick matches its list
    property var models: []
    property bool modelsKnown: false // a list was read for this account
    property string modelsProblem: "" // why the last read failed, in plain words
    readonly property bool modelsLoading: root._modelsBusy

    // developers.openai.com/siwc/ui-ux-guidelines: Manage usage opens ChatGPT's usage settings
    readonly property string manageUsageUrl: "https://chatgpt.com/settings/usage"

    // a sign-in with plan usage succeeded and the first-sign-in note is still to be shown
    property bool noteDue: false

    readonly property string helper: {
        const override = Quickshell.env("KOOMPI_CHATGPT_AUTH") ?? "";
        return override.length > 0 ? override : FileUtils.trimFileProtocol(`${Directories.scriptPath}/ai/chatgpt_auth.py`);
    }

    property string _account: "" // whom `models` is for: the email, while signed in with plan usage
    property bool _statusBusy: false
    property bool _statusAgain: false // asked for while one ran, which may predate what changed
    property bool _modelsBusy: false
    property bool _modelsWanted: false
    property bool _signedInNow: false // the last sign-in succeeded and no status has read it yet
    property bool _cancelled: false

    function refresh() {
        if (root._statusBusy) {
            root._statusAgain = true;
            return;
        }
        root._statusBusy = true;
        status.running = true;
    }

    function refreshModels() {
        if (root._modelsBusy) return;
        root._modelsWanted = true;
        root._fetchModels();
    }

    function signIn() {
        if (login.running) return;
        root.problem = "";
        root.signInUrl = "";
        root._cancelled = false;
        login.running = true;
    }

    function cancelSignIn() {
        if (!login.running) return;
        root._cancelled = true;
        login.running = false;
    }

    function signOut() {
        if (logout.running) return;
        root.problem = "";
        logout.running = true;
    }

    function reopenSignInPage() {
        if (root.signInUrl.length > 0) Qt.openUrlExternally(root.signInUrl);
    }

    function dismissNote() {
        root.noteDue = false;
    }

    // chatgpt_auth.py's exits: 1 failed, 3 no plan scope, 4 sign in again, 5 network
    function problemFor(exitCode: int): string {
        if (exitCode === 5) return Translation.tr("Couldn't reach OpenAI. Check your connection and try again.");
        if (exitCode === 3) return Translation.tr("This account's sign-in doesn't include plan usage.");
        return Translation.tr("Sign-in didn't finish. Try again.");
    }

    function modelsProblemFor(exitCode: int): string {
        if (exitCode === 3 || exitCode === 5) return root.problemFor(exitCode);
        if (exitCode === 4) return Translation.tr("ChatGPT asks you to sign in again.");
        return Translation.tr("Couldn't read your plan's models. Try again.");
    }

    function _fetchModels() {
        if (!root._modelsWanted || root._statusBusy || root._modelsBusy) return;
        root._modelsWanted = false;
        if (root._account.length === 0) return;
        root.modelsProblem = "";
        root._modelsBusy = true;
        modelsProc.account = root._account;
        modelsProc.running = true;
    }

    function _clearModels() {
        root.models = [];
        root.modelsKnown = false;
        root.modelsProblem = "";
    }

    function _statusRead(text: string) {
        const first = !root.known;
        try {
            const state = JSON.parse(text);
            root.signedIn = state.signed_in === true;
            root.email = root.signedIn ? `${state.email ?? ""}` : "";
            root.planUsage = root.signedIn && state.plan_usage === true;
            root.known = true;
        } catch (e) {
            console.warn("[ChatGptAccount] status gave no JSON");
        }
        // another account's models never show for this one; the first read at start-up asks for none
        const account = root.signedIn && root.planUsage ? (root.email.length > 0 ? root.email : "?") : "";
        if (account !== root._account) {
            root._clearModels();
            if (!first && account.length > 0) root._modelsWanted = true;
        }
        root._account = account;
        if (account.length === 0) root.noteDue = false;
        else if (root._signedInNow) {
            root._modelsWanted = true;
            if (!(Persistent.states?.ai?.planNoteShown ?? false)) root.noteDue = true;
        }
        root._signedInNow = false;
        root._fetchModels();
    }

    function _modelsRead(exitCode: int, text: string, account: string) {
        root._modelsBusy = false;
        if (account === root._account) {
            const list = exitCode === 0 ? root._parseModels(text) : null;
            if (list === null) {
                root._clearModels();
                root.modelsProblem = root.modelsProblemFor(exitCode === 0 ? 1 : exitCode);
                if (exitCode === 4) root.refresh();
            } else {
                root.models = list;
                root.modelsKnown = true;
            }
        }
        root._fetchModels();
    }

    // the helper's [{slug, name}], or null when it is not that
    function _parseModels(text: string): var {
        try {
            const parsed = JSON.parse(text);
            if (!Array.isArray(parsed)) return null;
            return parsed.filter(m => typeof m?.slug === "string" && m.slug.length > 0)
                .map(m => ({ "slug": m.slug, "name": typeof m.name === "string" && m.name.length > 0 ? m.name : m.slug }));
        } catch (e) {
            console.warn("[ChatGptAccount] models gave no JSON");
            return null;
        }
    }

    readonly property Process status: Process {
        command: [root.helper, "status"]
        stdout: StdioCollector {
            id: statusOut
        }
        onExited: (exitCode, exitStatus) => {
            const text = statusOut.text;
            Qt.callLater(() => {
                root._statusBusy = false;
                if (root._statusAgain) {
                    // this one may have started before the change it was asked about
                    root._statusAgain = false;
                    root.refresh();
                    return;
                }
                root._statusRead(text);
            });
        }
    }

    readonly property Process login: Process {
        command: [root.helper, "login"]
        stdout: SplitParser {
            onRead: line => {
                const url = line.trim();
                if (/^https?:\/\//.test(url)) root.signInUrl = url;
            }
        }
        // stderr carries the helper's own wording; it goes to the journal, not the page
        stderr: SplitParser {
            onRead: line => console.warn(`[ChatGptAccount] ${line}`)
        }
        onExited: (exitCode, exitStatus) => {
            root.signInUrl = "";
            // a cancel is a choice, not a failure; exitStatus 0 is a normal exit, not a signal
            if (exitCode !== 0 && exitStatus === 0 && !root._cancelled) root.problem = root.problemFor(exitCode);
            root._signedInNow = exitCode === 0 && exitStatus === 0 && !root._cancelled;
            root.refresh();
        }
    }

    readonly property Process logout: Process {
        command: [root.helper, "logout"]
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0) root.problem = Translation.tr("Sign-out didn't finish. Try again.");
            root.refresh();
        }
    }

    // `account` is whom the list was asked for; an answer for someone else is dropped
    readonly property Process modelsProc: Process {
        property string account: ""
        command: [root.helper, "models"]
        stdout: StdioCollector {
            id: modelsOut
        }
        stderr: SplitParser {
            onRead: line => console.warn(`[ChatGptAccount] ${line}`)
        }
        onExited: (exitCode, exitStatus) => {
            const text = modelsOut.text;
            const account = root.modelsProc.account;
            Qt.callLater(() => root._modelsRead(exitStatus === 0 ? exitCode : 1, text, account));
        }
    }

    Component.onCompleted: root.refresh()
}
