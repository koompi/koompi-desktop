#!/usr/bin/env bash
# Settings > AI > Providers, driven in a headless KWin on a private bus with `qs -p`:
# ProvidersSection loaded in a window as the page loads it, a stand-in secret-tool
# backed by a file in the work dir and a throwaway config.json and state dir.
# The ChatGPT sign-in is a stand-in (KOOMPI_CHATGPT_AUTH) that writes a fake
# credential into the private state dir; `status` and `models` run the real
# chatgpt_auth.py against that store and a fake /v1/models on 127.0.0.1, which
# lists three models for display and one hidden, answers 500 once, and is down once.
# The probe signs in (a failure first, then a success), sees the first-sign-in note
# once, picks a plan model, picks another, reopens the page, watches the list fail
# and the typed id stand in, samples the fade every frame (Reduce Motion off and
# on), signs out and in again, opens Manage usage, saves, replaces and removes API
# keys and adds a custom endpoint. The chat's model list is the real ExtraModels
# fed by the same config. Then the shell side reads what reached the keyring file,
# config.json, states.json, the opener, the fake server and a proxy canary.
# Nothing here reaches OpenAI, a real keyring, the user's config or a browser.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
SETTINGS="$SHELL_ROOT/modules/settings/ai"
REAL_AUTH="$SHELL_ROOT/scripts/ai/chatgpt_auth.py"

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

for f in ProvidersSection.qml ChatGptProvider.qml ApiKeyProviders.qml ApiKeyRow.qml CustomEndpoints.qml EndpointForm.qml ProviderRow.qml qmldir; do
    [[ -f "$SETTINGS/$f" ]] || fail "missing $SETTINGS/$f"
done
grep -q 'ProvidersSection {}' "$SHELL_ROOT/modules/settings/AiConfig.qml" || fail "AiConfig.qml does not show ProvidersSection"
grep -q 'readonly property string helper' "$SHELL_ROOT/services/ChatGptAccount.qml" || fail "ChatGptAccount has no helper path"
# no key is ever logged, held for display, or put in a file from QML
grep -nE 'console\.(log|warn|error)\([^)]*(keyField|value|key\b)' "$SETTINGS"/ApiKeyRow.qml "$SHELL_ROOT/services/ai/KeyGate.qml" \
    && fail "a key reaches a log line"
# the plan's models come from the plan; no model id is written into the page, the account or the form
grep -nE "[\"'\`](gpt|o[134]|chatgpt)-[a-z0-9]" "$SETTINGS/ChatGptProvider.qml" "$SETTINGS/endpoint-form.js" "$SHELL_ROOT/services/ChatGptAccount.qml" \
    && fail "a model id is hard-coded"
echo "ok   static: the page shows Providers; keys are not logged; no model id is hard-coded"

QMLLINT=/usr/lib/qt6/bin/qmllint
if [[ -x "$QMLLINT" ]]; then
    LINT="$(mktemp -d)"
    ln -s "$SHELL_ROOT" "$LINT/qs"
    for f in "$SETTINGS"/*.qml "$SHELL_ROOT/services/ChatGptAccount.qml" "$SHELL_ROOT/services/AiProviders.qml" "$SHELL_ROOT/modules/settings/AiConfig.qml"; do
        out="$("$QMLLINT" -I "$LINT" -I /usr/lib/qt6/qml "$f" 2>&1)"
        grep -qE '^Error' <<< "$out" && { echo "$out" | grep -A3 '^Error' >&2; rm -rf "$LINT"; fail "qmllint error in $(basename -- "$f")"; }
    done
    rm -rf "$LINT"
    echo "ok   qmllint: no errors in the Providers files"
else
    echo "skip: no Qt 6 qmllint at $QMLLINT"
fi

if ! command -v qs > /dev/null 2>&1; then
    echo "skip: quickshell (qs) not installed, static checks only"
    exit 0
fi
for tool in kwin_wayland dbus-run-session python3; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit 0; }
done

WORK="$(mktemp -d)"
server_pid=""
canary_pid=""
cleanup() {
    [[ -n "$server_pid" ]] && kill "$server_pid" 2> /dev/null
    [[ -n "$canary_pid" ]] && kill "$canary_pid" 2> /dev/null
    [[ -n ${KEEP_WORK:-} ]] && echo "work: $WORK" || rm -rf "$WORK"
}
trap cleanup EXIT
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/auth" "$WORK/xdg/config/koompi" "$WORK/xdg/state" "$WORK/xdg/cache" "$WORK/home" "$WORK/rt"
chmod 700 "$WORK/rt"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done

# the keyring: one JSON item in a file; a gemini key is already there
printf '{"apiKeys": {"gemini": "gm-existing-key"}}' > "$WORK/keyring.json"
cat > "$WORK/bin/secret-tool" << SH
#!/usr/bin/env bash
case "\$1" in
    lookup) cat "$WORK/keyring.json" 2> /dev/null ;;
    store) cat > "$WORK/keyring.json" ;;
    *) exit 1 ;;
esac
SH
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/ollama"
# Manage usage opens a page: every opener Qt may pick writes to a log instead
for opener in xdg-open kde-open kde-open5 kde-open6 gio gnome-open; do
    printf '#!/usr/bin/env bash\nprintf "%%s\\n" "$*" >> "%s"\n' "$WORK/opened" > "$WORK/bin/$opener"
done

# the canary: a request that tries to leave through a proxy lands here and is logged
cat > "$WORK/canary.py" << 'PY'
import socket, sys
s = socket.socket()
s.bind(("127.0.0.1", 0))
s.listen()
with open(sys.argv[1], "w") as f: f.write(str(s.getsockname()[1]))
while True:
    c, _ = s.accept()
    with open(sys.argv[2], "a") as f: f.write(repr(c.recv(200)) + "\n")
    c.close()
PY
# the plan's model list: three for display, one hidden; server.mode makes it answer 500
cat > "$WORK/server.py" << 'PY'
import http.server, json, os, sys
work = sys.argv[1]
MODELS = {"models": [
    {"slug": "gpt-probe-pro", "display_name": "Probe Pro", "visibility": "list"},
    {"slug": "gpt-probe-hidden", "display_name": "Probe Hidden", "visibility": "hide"},
    {"slug": "gpt-probe-mini", "display_name": "Probe Mini", "visibility": "list"},
    {"slug": "gpt-probe-raw", "visibility": "list"},
]}
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_GET(self):
        with open(os.path.join(work, "server.log"), "a") as f:
            f.write(json.dumps({"path": self.path, "authorization": self.headers.get("Authorization", "")}) + "\n")
        try:
            mode = open(os.path.join(work, "server.mode")).read().strip()
        except OSError:
            mode = "ok"
        body, status = (json.dumps(MODELS), 200) if self.path == "/v1/models" and mode == "ok" else ('{"error": "boom"}', 500)
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body.encode())
server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
with open(os.path.join(work, "server.port"), "w") as f: f.write(str(server.server_address[1]))
server.serve_forever()
PY
touch "$WORK/canary.log" "$WORK/server.log" "$WORK/opened"
python3 -I "$WORK/canary.py" "$WORK/canary.port" "$WORK/canary.log" &
canary_pid=$!
python3 -I "$WORK/server.py" "$WORK" &
server_pid=$!
for _ in $(seq 50); do [[ -s "$WORK/canary.port" && -s "$WORK/server.port" ]] && break; sleep 0.1; done
[[ -s "$WORK/canary.port" && -s "$WORK/server.port" ]] || fail "the fake server or the canary did not start"
canary="http://127.0.0.1:$(cat "$WORK/canary.port")"
api="http://127.0.0.1:$(cat "$WORK/server.port")/v1"
closed="http://127.0.0.1:$(python3 -I -c 'import socket; s=socket.socket(); s.bind(("127.0.0.1",0)); print(s.getsockname()[1])')/v1"
store="$WORK/xdg/state/koompi/ai/chatgpt"

# the models calls in order: after the sign-in, two page openings (the second gets a
# 500), Try again while the server is down, Try again, the second sign-in
printf '%s\n' ok ok 500 down ok ok > "$WORK/auth/models_plan"

# chatgpt_auth.py's CLI: login writes a fake credential; status and models are the real
# helper on the private store, their output kept to look for a token in
cat > "$WORK/auth/chatgpt_auth" << SH
#!/usr/bin/env bash
set -o pipefail
echo "\$1" >> "$WORK/auth/calls"
real() {
    env XDG_STATE_HOME="$WORK/xdg/state" HOME="$WORK/home" KOOMPI_CHATGPT_ISSUER="http://127.0.0.1:9" \\
        python3 -I "$REAL_AUTH" "\$@" | tee -a "$WORK/auth/printed"
}
case "\$1" in
    status) real status ;;
    login)
        printf 'Sign in to ChatGPT in your browser. If it did not open, visit:\nhttp://127.0.0.1:9/oauth/authorize?probe=1\n'
        sleep 1
        if [[ -f "$WORK/auth/fail_next" ]]; then
            rm -f "$WORK/auth/fail_next"
            echo "Couldn't reach OpenAI." >&2
            exit 5
        fi
        mkdir -p -m 700 "$store"
        python3 -I -c 'import json, sys, time; json.dump({"client_id": "probe-client", "access_token": "at-probe-1", "refresh_token": "rt-probe-1",
            "expires_at": int(time.time()) + 3600, "email": "probe@example.com", "sub": "probe",
            "scopes": ["openid", "profile", "email", "offline_access", "resource.invoke", "chatgpt.tokens.use.direct"]}, open(sys.argv[1], "w"))' "$store/credentials.json" ;;
    logout) rm -f "$store/credentials.json" ;;
    models)
        sleep 0.5
        mode="\$(sed -n "\$(grep -c '^models\$' "$WORK/auth/calls")p" "$WORK/auth/models_plan")"
        echo "\${mode:-ok}" > "$WORK/server.mode"
        [[ "\$mode" == down ]] && target="$closed" || target="$api"
        KOOMPI_CHATGPT_API="\$target" real models ;;
esac
SH
touch "$WORK/auth/fail_next"
chmod +x "$WORK/bin"/* "$WORK/auth/chatgpt_auth"

# an existing user: a plan model typed by id before the list (the old entry's shape),
# no ai.planModel, and an endpoint of their own that nothing here may touch
cat > "$WORK/xdg/config/koompi/config.json" << 'JSON'
{"configVersion": 1, "ai": {"extraModels": [
    {"model": "GPT-Probe-Mini", "name": "GPT-Probe-Mini", "endpoint": "https://api.openai.com/v1/responses", "api_format": "responses",
     "auth": "chatgpt", "requires_key": false, "icon": "openai-symbolic"},
    {"model": "home-box", "name": "Home box", "endpoint": "http://127.0.0.1:9/v1/chat/completions", "api_format": "openai", "requires_key": false}
]}}
JSON

cat > "$WORK/shell/providers_probe.qml" << 'QML'
import qs.modules.settings.ai
import qs.modules.koompi.aiChat.composer
import qs.modules.common
import qs.services
import qs.services.ai
import Quickshell
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: probe
    property int failures: 0
    property int step: 0
    property int ticks: 0
    property int fetches: 0 // models reads started
    property var switches: [] // the page's list states, in order
    property var chatgpt: null // the ChatGptProvider on the page
    readonly property var homeBox: ({ "model": "home-box", "name": "Home box", "endpoint": "http://127.0.0.1:9/v1/chat/completions", "api_format": "openai", "requires_key": false })

    function check(label, got, want) {
        const ok = JSON.stringify(got) === JSON.stringify(want);
        console.log((ok ? "PASS " : "FAIL ") + label + "  got=" + JSON.stringify(got) + (ok ? "" : " want=" + JSON.stringify(want)));
        if (!ok) probe.failures++;
    }
    function walk(item, visit) {
        if (!item) return;
        visit(item);
        const kids = item.children ?? [];
        for (let i = 0; i < kids.length; i++) probe.walk(kids[i], visit);
    }
    function find(item, pred) {
        let hit = null;
        probe.walk(item, it => { if (!hit && pred(it)) hit = it; });
        return hit;
    }
    function named(name, within) { return probe.find(within ?? page, item => item.objectName === name); }
    function keyRow(keyId) { return probe.find(page, item => item.keyId === keyId && item.saved !== undefined); }
    function shown(item) {
        for (let it = item; it; it = it.parent) if (!it.visible) return false;
        return item !== null;
    }
    function shownText(text, within) { return probe.shown(probe.find(within ?? page, item => item.text === text && probe.shown(item))); }
    function models() { return JSON.parse(JSON.stringify(Config.options.ai.extraModels)); }
    // an entry with its keys in order: config.json keeps them sorted
    function canon(entry) { return Object.keys(entry).sort().reduce((out, key) => Object.assign(out, { [key]: entry[key] }), {}); }
    function planEntries() { return probe.models().filter(entry => entry.auth === "chatgpt"); }
    function radios() {
        const out = [];
        probe.walk(page, item => { if (`${item.objectName}`.startsWith("planModel:") && probe.shown(item)) out.push(item); });
        return out;
    }
    function pickerRow(id) {
        const index = picker.models.findIndex(model => model.id === id);
        return index < 0 ? null : picker.rowAt(index);
    }

    // every frame from a switch to its landing: the area's opacity, and the least
    // opacity of the rows under it (1 when they all ride the area's one value); timed
    // on the animation clock the fade runs on, the wall clock printed beside it
    FrameAnimation {
        id: sampler
        property bool armed: false
        property bool done: false
        property real t0: 0
        property var samples: []
        onTriggered: {
            const area = probe.named("planModelArea");
            let own = 1;
            for (const child of area.children) if (child.visible && child.objectName !== "planNote") own = Math.min(own, child.opacity);
            sampler.samples = sampler.samples.concat([{ "t": Math.round(sampler.elapsedTime * 1000), "wall": Date.now() - sampler.t0, "opacity": area.opacity, "own": own }]);
            if (area.opacity >= 0.999 || sampler.samples.length >= 60) {
                sampler.stop();
                sampler.done = true;
            }
        }
    }
    function arm() {
        sampler.done = false;
        sampler.samples = [];
        sampler.armed = true;
    }
    function checkFade(label, budget) {
        const samples = sampler.samples;
        const landed = samples.find(s => s.opacity >= 0.999);
        const between = samples.filter(s => s.opacity > 0.001 && s.opacity < 0.999).length;
        const gaps = samples.slice(1).map((s, i) => s.t - samples[i].t).sort((a, b) => a - b);
        console.log(`MOTION ${label}: ${samples.map(s => `${s.t}ms=${s.opacity.toFixed(3)}`).join(" ")} (animation clock; median frame ${gaps[Math.floor(gaps.length / 2)] ?? "?"} ms; wall clock ${samples.map(s => s.wall).join(",")} ms)`);
        probe.check(`${label}: the first frame after the switch is not the end (it fades, no snap)`, samples.length > 0 && samples[0].opacity < 0.999, true);
        probe.check(`${label}: frames in between`, between > 0, true);
        probe.check(`${label}: lands within ${budget} ms and a frame (landed at ${landed?.t} ms)`, landed !== undefined && landed.t <= budget + 34, true);
        probe.check(`${label}: every row rides the one value, frame by frame`, samples.every(s => s.own === 1), true);
    }

    Connections {
        target: probe.chatgpt
        function onListStateChanged() {
            probe.switches = probe.switches.concat([probe.chatgpt.listState]);
            if (!sampler.armed) return;
            sampler.armed = false;
            sampler.t0 = Date.now();
            sampler.start();
        }
    }
    Connections {
        target: ChatGptAccount
        function onModelsLoadingChanged() { if (ChatGptAccount.modelsLoading) probe.fetches++; }
    }

    // the chat's model list: the real ExtraModels on a registry with nothing else in it,
    // mapped for the picker as AiChat.qml maps Ai.modelList
    QtObject {
        id: registry
        property var models: ({})
        property var modelList: []
        property Component aiModelComponent: AiModel {}
        property QtObject remoteModelObj: QtObject {}
        function guessModelName(model) { return model; }
        function guessModelLogo(model) { return ""; }
        function inferKeyIdForModel(model) { return "custom"; }
    }
    ExtraModels { registry: registry }

    FloatingWindow {
        id: win
        visible: true
        implicitWidth: 1280
        implicitHeight: 760
        color: Appearance.m3colors.m3background
        ColumnLayout {
            id: page
            width: 900
            ProvidersSection {}
        }
        ModelPicker {
            id: picker
            x: 940
            width: 320
            models: registry.modelList.map(id => ({
                id: id,
                name: registry.models[id]?.name ?? id,
                description: registry.models[id]?.description ?? "",
                auth: registry.models[id]?.auth ?? ""
            }))
            currentId: ""
        }
    }

    // each step waits for its condition, then acts; 30 s each at most
    readonly property var steps: [
        { why: "config, keyring and sign-in status read", until: () => Config.ready && KeyringStorage.loaded && ChatGptAccount.known
                && probe.find(page, item => item.listState !== undefined) !== null && probe.pickerRow("gpt-probe-mini") !== null, act: () => {
            probe.chatgpt = probe.find(page, item => item.listState !== undefined);
            probe.check("signed out: Continue with ChatGPT is shown", probe.shown(probe.named("continueWithChatGpt")), true);
            probe.check("signed out: no Sign out, no Manage usage", [probe.shown(probe.named("signOut")), probe.shown(probe.named("manageUsage"))], [false, false]);
            probe.check("signed out: no list, no note, no models read", [probe.chatgpt.listState, probe.shown(probe.named("planNote")), probe.fetches], ["", false, 0]);
            probe.check("an existing user's typed plan model is listed with Remove",
                [probe.shownText("Models in the chat's model list:"), probe.shownText("GPT-Probe-Mini"), probe.shown(probe.named("removePlanModel:GPT-Probe-Mini"))], [true, true, true]);
            probe.check("and the chat offers it on the plan", probe.pickerRow("gpt-probe-mini").usesPlan, true);
            probe.check("the saved gemini key reads as saved", probe.keyRow("gemini").saved, true);
            probe.check("openai has no key", probe.keyRow("openai").saved, false);
            probe.check("no endpoints yet: Add endpoint is shown", probe.shown(probe.named("addEndpoint")), true);
            probe.named("continueWithChatGpt").clicked();
        } },
        { why: "the sign-in page URL", until: () => ChatGptAccount.signInUrl.length > 0, act: () => {
            probe.check("signing in: the page's URL is kept for Open the page again", ChatGptAccount.signInUrl, "http://127.0.0.1:9/oauth/authorize?probe=1");
            probe.check("signing in: Cancel is shown", probe.shown(probe.named("cancelSignIn")), true);
            probe.check("signing in: Continue is hidden", probe.shown(probe.named("continueWithChatGpt")), false);
        } },
        { why: "the failed sign-in to finish", until: () => !ChatGptAccount.signingIn && ChatGptAccount.problem.length > 0 && !ChatGptAccount.signingOut, act: () => {
            probe.check("exit 5 says so in plain words", ChatGptAccount.problem, "Couldn't reach OpenAI. Check your connection and try again.");
            probe.check("still signed out, no note", [ChatGptAccount.signedIn, ChatGptAccount.noteDue], [false, false]);
            ChatGptAccount.signIn();
            probe.check("a new attempt clears the problem", ChatGptAccount.problem, "");
        } },
        { why: "the plan's models after the second sign-in", until: () => probe.chatgpt.listState === "list", act: () => {
            probe.check("signed in as the account status names", ChatGptAccount.email, "probe@example.com");
            probe.check("signed in: Sign out and Manage usage are shown", [probe.shown(probe.named("signOut")), probe.shown(probe.named("manageUsage"))], [true, true]);
            probe.check("the list says what to do", probe.named("planModelLine").text, "Pick the model the chat uses with your plan.");
            probe.check("the plan's listed models by name, in the server's order", probe.radios().map(r => r.description), ["Probe Pro", "Probe Mini", "gpt-probe-raw"]);
            probe.check("a model the server does not list for display is absent", probe.named("planModel:gpt-probe-hidden"), null);
            probe.check("the existing user's typed model shows as the one picked", probe.radios().map(r => r.checked), [false, true, false]);
            probe.check("and nothing was written for it", [Config.options.ai.planModel, probe.models().length], ["", 2]);
            probe.check("the first sign-in shows the note, and it is kept as shown",
                [probe.shown(probe.named("planNote")), Persistent.states.ai.planNoteShown], [true, true]);
            probe.check("the note says where questions go", probe.shownText(`<b>You're using your ChatGPT plan</b><br>Questions you send with a ChatGPT model use your plan and go to OpenAI. That is between you and OpenAI, separate from KOOMPI.`), true);
            probe.check("one read of the list", probe.fetches, 1);
            probe.named("manageUsage").clicked();
            probe.named("planNoteOk").clicked();
        } },
        { why: "the note to fade and leave", until: () => !probe.shown(probe.named("planNote")), act: () => {
            probe.check("Got it ends the note", ChatGptAccount.noteDue, false);
            probe.named("planModel:gpt-probe-pro").clicked();
        } },
        { why: "the pick in config", until: () => Config.options.ai.planModel === "gpt-probe-pro", act: () => {
            probe.check("one plan entry: the pick, by its display name, on the plan", probe.planEntries().map(probe.canon), [probe.canon({ "model": "gpt-probe-pro", "name": "Probe Pro",
                "endpoint": "https://api.openai.com/v1/responses", "api_format": "responses", "auth": "chatgpt", "requires_key": false, "icon": "openai-symbolic" })]);
            probe.check("where the typed one was, and the user's own endpoint untouched", probe.models().map(m => m.model), ["gpt-probe-pro", "home-box"]);
            probe.check("the user's own endpoint is as it was", probe.canon(probe.models()[1]), probe.canon(probe.homeBox));
            probe.check("the pick shows as picked", probe.radios().map(r => r.checked), [true, false, false]);
        } },
        { why: "the chat's model list to offer the pick", until: () => probe.pickerRow("gpt-probe-pro") !== null && probe.pickerRow("gpt-probe-mini") === null, act: () => {
            const row = probe.pickerRow("gpt-probe-pro");
            probe.check("/model offers the pick by name, with Using ChatGPT plan",
                [row.usesPlan, row.modelData.name, probe.shownText("Using ChatGPT plan", row)], [true, "Probe Pro", true]);
            probe.check("and the user's own endpoint without it", probe.pickerRow("home-box").usesPlan, false);
            probe.named("planModel:gpt-probe-raw").clicked();
        } },
        { why: "the second pick in config", until: () => Config.options.ai.planModel === "gpt-probe-raw", act: () => {
            probe.check("still one plan entry, the new one, named by its slug when it has no name",
                probe.planEntries().map(e => [e.model, e.name]), [["gpt-probe-raw", "gpt-probe-raw"]]);
            probe.check("the user's own endpoint is still as it was", probe.canon(probe.models()[1]), probe.canon(probe.homeBox));
            win.visible = false;
        } },
        { why: "the window to close", until: () => !probe.chatgpt.windowShown, act: () => {
            probe.switches = [];
            win.visible = true;
        } },
        { why: "the list read again as the page opens", until: () => probe.fetches === 2 && !ChatGptAccount.modelsLoading, act: () => {
            probe.check("the list stays on screen while it is read again", [probe.switches, probe.chatgpt.listState], [[], "list"]);
            win.visible = false;
        } },
        { why: "the window to close again", until: () => !probe.chatgpt.windowShown, act: () => {
            probe.arm();
            win.visible = true;
        } },
        { why: "the list to fail (the server answers 500)", until: () => probe.chatgpt.listState === "failed" && sampler.done, act: () => {
            probe.checkFade("list to failed", 200);
            probe.check("the page says why", probe.named("planModelLine").text, "Couldn't read your plan's models. Try again.");
            probe.check("Try again and the typed id are offered, the list is gone",
                [probe.shown(probe.named("planModelsRetry")), probe.shown(probe.named("planModelField")), probe.radios().length], [true, true, 0]);
            probe.check("the picked plan model is still listed", [probe.shownText("Models in the chat's model list:"), probe.shownText("gpt-probe-raw")], [true, true]);
            probe.arm();
            probe.named("planModelsRetry").clicked();
        } },
        { why: "the fade into loading", until: () => sampler.done, act: () => {
            probe.checkFade("failed to loading, Reduce Motion off", 200);
            probe.check("loading says so", probe.named("planModelLine").text, "Reading your plan's models…");
        } },
        { why: "the list to fail (the server is down)", until: () => probe.chatgpt.listState === "failed" && !ChatGptAccount.modelsLoading, act: () => {
            probe.check("the page says why", probe.named("planModelLine").text, "Couldn't reach OpenAI. Check your connection and try again.");
            const field = probe.named("planModelField");
            field.text = "home-box";
            field.accepted();
            probe.check("a typed id another model has is refused", [probe.chatgpt.addProblem, Config.options.ai.planModel], ["That model is already in the list.", "gpt-probe-raw"]);
            field.text = "gpt-typed-1";
            probe.named("planModelUse").clicked();
        } },
        { why: "the typed model in config", until: () => Config.options.ai.planModel === "gpt-typed-1", act: () => {
            probe.check("the typed id is the one plan entry", probe.planEntries().map(e => [e.model, e.name]), [["gpt-typed-1", "gpt-typed-1"]]);
            probe.check("the user's own endpoint is still as it was", probe.canon(probe.models()[1]), probe.canon(probe.homeBox));
            Config.options.appearance.reduceMotion = true;
        } },
        { why: "Reduce Motion to apply", until: () => Appearance.animation.elementMoveFast.duration === 100, act: () => {
            probe.arm();
            probe.named("planModelsRetry").clicked();
        } },
        { why: "the fade into loading with Reduce Motion", until: () => sampler.done, act: () => {
            probe.checkFade("failed to loading, Reduce Motion on", 100);
            Config.options.appearance.reduceMotion = false;
        } },
        { why: "the list back", until: () => probe.chatgpt.listState === "list" && !ChatGptAccount.modelsLoading, act: () => {
            probe.check("the typed model is listed apart, as not in the plan's list",
                [probe.shownText("Not in your plan's list now:"), probe.shownText("gpt-typed-1"), probe.radios().map(r => r.checked)],
                [true, true, [false, false, false]]);
            probe.named("planModel:gpt-probe-mini").clicked();
        } },
        { why: "the pick from the list again", until: () => Config.options.ai.planModel === "gpt-probe-mini", act: () => {
            probe.check("one plan entry, the pick", probe.planEntries().map(e => [e.model, e.name]), [["gpt-probe-mini", "Probe Mini"]]);
            probe.check("nothing is listed apart any more", probe.shownText("Not in your plan's list now:"), false);
            probe.named("signOut").clicked();
        } },
        { why: "signed out", until: () => ChatGptAccount.known && !ChatGptAccount.signedIn && !ChatGptAccount.signingOut && probe.chatgpt.listState === "", act: () => {
            probe.check("signed out: Continue is back, Manage usage gone", [probe.shown(probe.named("continueWithChatGpt")), probe.shown(probe.named("manageUsage"))], [true, false]);
            probe.check("the list is gone", [ChatGptAccount.models, ChatGptAccount.modelsKnown, probe.radios().length], [[], false, 0]);
            probe.check("the pick and its entry stay", [Config.options.ai.planModel, probe.planEntries().map(e => e.model)], ["gpt-probe-mini", ["gpt-probe-mini"]]);
            probe.check("and the page lists it", probe.shownText("gpt-probe-mini"), true);
            probe.named("continueWithChatGpt").clicked();
        } },
        { why: "the list after signing in again", until: () => !ChatGptAccount.signingIn && probe.chatgpt.listState === "list", act: () => {
            probe.check("no note the second time", [probe.shown(probe.named("planNote")), ChatGptAccount.noteDue], [false, false]);
            probe.check("the pick is still picked, nothing to do again", [probe.radios().map(r => r.checked), Config.options.ai.planModel], [[false, true, false], "gpt-probe-mini"]);
            probe.check("six reads of the list in all", probe.fetches, 6);

            const openai = probe.keyRow("openai");
            probe.named("setKey", openai).clicked();
            probe.check("Add key opens the field", probe.shown(probe.named("keyField", openai)), true);
            probe.check("Save waits for a key", probe.named("saveKey", openai).enabled, false);
            probe.named("keyField", openai).text = "  sk-probe-openai-1  ";
            probe.named("saveKey", openai).clicked();
            probe.check("the key is stored trimmed", KeyringStorage.keyringData.apiKeys.openai, "sk-probe-openai-1");
            probe.check("the other key is kept", KeyringStorage.keyringData.apiKeys.gemini, "gm-existing-key");
            probe.check("the row reads Key saved, the field is closed and empty", [openai.saved, openai.mode, probe.named("keyField", openai).text], [true, "", ""]);

            probe.named("setKey", openai).clicked();
            probe.named("keyField", openai).text = "sk-probe-openai-2";
            probe.named("saveKey", openai).clicked();
            probe.check("Replace overwrites it", KeyringStorage.keyringData.apiKeys.openai, "sk-probe-openai-2");

            const gemini = probe.keyRow("gemini");
            probe.named("removeKey", gemini).clicked();
            probe.check("Remove asks first", [gemini.mode, KeyringStorage.keyringData.apiKeys.gemini], ["removing", "gm-existing-key"]);
            probe.named("confirmRemove", gemini).clicked();
            probe.check("confirmed, the key is gone and the other stays",
                [KeyringStorage.keyringData.apiKeys.gemini === undefined, KeyringStorage.keyringData.apiKeys.openai], [true, "sk-probe-openai-2"]);

            probe.named("addEndpoint").clicked();
        } },
        { why: "the endpoint form", until: () => probe.named("newEndpointForm") !== null, act: () => {
            const form = probe.named("newEndpointForm");
            probe.named("endpointBase", form).text = "ftp://box";
            probe.named("endpointSave", form).clicked();
            probe.check("a bad form says what is wrong beside each field and keeps the typing",
                [(form.problems.model ?? "").length > 0, (form.problems.baseUrl ?? "").length > 0, probe.named("endpointBase", form).text], [true, true, "ftp://box"]);
            probe.check("nothing was written", probe.models().length, 2);
            probe.named("endpointName", form).text = "Lab box";
            probe.named("endpointBase", form).text = "https://llm.example.invalid/v1";
            probe.named("endpointModel", form).text = "qwen3-32b";
            form.format = "responses";
            probe.named("endpointSave", form).clicked();
        } },
        { why: "the endpoint in config", until: () => probe.models().length === 3, act: () => {
            const entry = probe.models()[2];
            probe.check("the endpoint entry", [entry.model, entry.name, entry.endpoint, entry.api_format, entry.requires_key, entry.key_id],
                ["qwen3-32b", "Lab box", "https://llm.example.invalid/v1/responses", "responses", true, "custom:llm.example.invalid"]);
            probe.check("the form closed", probe.named("newEndpointForm"), null);
            const keyRow = probe.keyRow("custom:llm.example.invalid");
            probe.check("the endpoint has its own key row", probe.shown(keyRow), true);
            probe.named("setKey", keyRow).clicked();
            probe.named("keyField", keyRow).text = "sk-probe-endpoint";
            probe.named("saveKey", keyRow).clicked();
            probe.check("its key is stored under its key id", KeyringStorage.keyringData.apiKeys["custom:llm.example.invalid"], "sk-probe-endpoint");
        } },
        { why: "config, state and keyring writes to land", until: () => probe.ticks > 8, act: () => {} },
    ]

    Timer {
        interval: 100; running: true; repeat: true
        property int waited: 0
        onTriggered: {
            const current = probe.steps[probe.step];
            if (!current) {
                console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
                Qt.quit();
                return;
            }
            if (probe.step === probe.steps.length - 1) probe.ticks++;
            if (current.until()) {
                waited = 0;
                current.act();
                probe.step++;
            } else if (++waited > 300) {
                console.log("FAIL timed out waiting for " + current.why);
                probe.failures++;
                probe.step = probe.steps.length;
            }
        }
    }
}
QML

cat > "$WORK/inner.sh" << SH
#!/usr/bin/env bash
cd "$WORK/shell" || exit 1
timeout 150 qs -p providers_probe.qml > "$WORK/qs.log" 2>&1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    HOME="$WORK/home" XDG_RUNTIME_DIR="$WORK/rt" PATH="$WORK/bin:$PATH" KOOMPI_CHATGPT_AUTH="$WORK/auth/chatgpt_auth" \
    XDG_CONFIG_HOME="$WORK/xdg/config" XDG_STATE_HOME="$WORK/xdg/state" XDG_CACHE_HOME="$WORK/xdg/cache" QT_NO_XDG_DESKTOP_PORTAL=1 \
    http_proxy="$canary" https_proxy="$canary" HTTP_PROXY="$canary" HTTPS_PROXY="$canary" all_proxy="$canary" ALL_PROXY="$canary" \
    no_proxy=127.0.0.1 NO_PROXY=127.0.0.1 \
    timeout 200 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1
out="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
echo "$out" | sed -n 's/^ DEBUG qml: //p' | grep -E '^(PASS|FAIL|PROBE|MOTION)' || true
if ! grep -q "PROBE OK" <<< "$out"; then
    echo "--- probe output ---" >&2
    echo "$out" | grep -vE "qmlscanner|^\s*$" | tail -40 >&2
    echo "--- kwin ---" >&2
    tail -20 "$WORK/kwin.log" >&2
    fail "the Providers probe did not pass"
fi

# what reached the outside: the keyring file, config.json, states.json, the opener,
# the helper's calls, the fake server and the canary
keyring="$(cat "$WORK/keyring.json")"
python3 -I - "$WORK/keyring.json" << 'PY' || fail "the keyring item is not what the page wrote: $keyring"
import json, sys
keys = json.load(open(sys.argv[1]))["apiKeys"]
assert keys == {"openai": "sk-probe-openai-2", "custom:llm.example.invalid": "sk-probe-endpoint"}, keys
PY
python3 -I - "$WORK/xdg/config/koompi/config.json" << 'PY' || fail "config.json does not hold the pick and the two endpoints"
import json, sys
ai = json.load(open(sys.argv[1]))["ai"]
assert ai["planModel"] == "gpt-probe-mini", ai.get("planModel")
assert [(m["model"], m.get("auth", "")) for m in ai["extraModels"]] == [("gpt-probe-mini", "chatgpt"), ("home-box", ""), ("qwen3-32b", "")], ai["extraModels"]
PY
grep -rqE '"planNoteShown": *true' "$WORK/xdg/state" || fail "states.json does not keep that the note was shown"
opened="$(cat "$WORK/opened")"
[[ "$opened" == "https://chatgpt.com/settings/usage" ]] || fail "Manage usage opened '${opened:-nothing}', not ChatGPT's usage page once"
for secret in sk-probe-openai-1 sk-probe-openai-2 sk-probe-endpoint gm-existing-key; do
    grep -rqF -- "$secret" "$WORK/xdg" && fail "a key ($secret) is in a config or state file"
    # the probe's own PASS/FAIL lines print what they compared; anything else is the shell
    grep -vE '(PASS|FAIL) ' "$WORK/qs.log" | grep -qF -- "$secret" && fail "a key ($secret) is in the shell's log"
done
[[ -s "$WORK/auth/printed" ]] || fail "status and models printed nothing to look at"
for token in at-probe-1 rt-probe-1; do
    grep -qF -- "$token" "$WORK/auth/printed" && fail "status or models printed a token ($token)"
    grep -qF -- "$token" "$WORK/qs.log" && fail "a token ($token) is in the shell's log"
    grep -rlF -- "$token" "$WORK/xdg" | grep -vqxF "$store/credentials.json" && fail "a token ($token) is outside the sign-in's own store"
done
calls="$(sort "$WORK/auth/calls" | uniq -c | awk '{print $2"="$1}' | tr '\n' ' ')"
grep -q 'login=3 ' <<< "$calls" && grep -q 'logout=1 ' <<< "$calls" && grep -q 'models=6 ' <<< "$calls" \
    || fail "the helper was not called as expected: $calls"
python3 -I - "$WORK/server.log" << 'PY' || fail "the fake server saw something else: $(cat "$WORK/server.log")"
import json, sys
seen = [json.loads(line) for line in open(sys.argv[1])]
assert seen == [{"path": "/v1/models", "authorization": "Bearer at-probe-1"}] * 5, seen
PY
[[ ! -s "$WORK/canary.log" ]] || fail "a request tried to leave the machine through a proxy: $(cat "$WORK/canary.log")"
echo "ok   providers: sign-in failure then success, the note once, the plan's list picked twice, the list failing (500, down) to Try again and a typed id, the fade with Reduce Motion off and on, sign-out keeps the pick, Manage usage, keys, a custom endpoint; no token printed, nothing but 127.0.0.1 (helper calls: $calls)"
