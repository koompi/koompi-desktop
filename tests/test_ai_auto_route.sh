#!/usr/bin/env bash
# Automatic (`Persistent.states.ai.model === "auto"`): the ChatGPT plan model picked in
# Settings while online and signed in, the model on this computer otherwise. The static
# half reads the wiring and runs request-errors.js under bun for which failures fall
# back. The probe half runs the real Ai singleton with `qs -p` in a headless KWin on a
# private bus, inside a user and network namespace whose only interface is loopback:
# a fake server on 127.0.0.1 plays the plan (Responses streams, a 429 limit, a dropped
# connection), the local model (chat completions) and the sign-in issuer; the real
# chatgpt_auth.py reads a stand-in credentials file under a temp XDG_STATE_HOME; the
# network is driven through ShellServices.network. It covers the table of inputs to
# effectiveId and reason, the registry answering with the effective model, the route
# decided at send, the two fallbacks and the two non-fallbacks, the hold, a three-turn
# thread across routes with a tool call (the recorded bodies are checked), the picker
# rows and the status line's fade sampled per frame. A second run is an existing user
# with no plan model: nothing changes. Every request is asserted to reach 127.0.0.1.
# AUTO_ROUTE_KEEP=<dir> keeps the recorded requests and logs there.
set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
AI_DIR="$SHELL_ROOT/services/ai"
AUTO="$AI_DIR/AutoRoute.qml"
REGISTRY="$AI_DIR/ModelRegistry.qml"
REQUESTER="$AI_DIR/Requester.qml"
FACADE="$SHELL_ROOT/services/Ai.qml"
ERRORS="$AI_DIR/request-errors.js"
ASK_DIR="$SHELL_ROOT/modules/koompi/island/pages/ask"
PORT=18080
CANARY_PORT=18081

fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -f "$AUTO" ]] || fail "missing services/ai/AutoRoute.qml: there is no Automatic route"
grep -qF 'readonly property AutoRoute autoRoute: AutoRoute { engine: root }' "$FACADE" \
    || fail "Ai.qml does not declare autoRoute, so the views cannot read the route"
grep -qF 'if (stored === "auto" && root.engine?.autoRoute) return root.engine.autoRoute.effectiveId;' "$REGISTRY" \
    || fail "ModelRegistry.currentModelId does not answer with the route's effective model"
grep -qF 'if (modelId === "auto") return root.engine.autoRoute.pick(' "$REGISTRY" \
    || fail "setModel(\"auto\") does not go through AutoRoute.pick"
for hook in 'autoRoute?.take();' 'autoRoute?.begin();' 'autoRoute?.claims(proc.message)' 'autoRoute?.settle(proc.message,'; do
    grep -qF "$hook" "$REQUESTER" || fail "Requester.qml lacks the hook $hook"
done
grep -qF 'Network.linked && !Network.captivePortal' "$AUTO" || fail "AutoRoute does not read online as linked and no captive portal"
grep -qF 'Config.options?.ai?.planModel' "$AUTO" || fail "AutoRoute does not read ai.planModel"
# Ask and the window share the Ai singleton, so "Open in window" keeps the effective model
grep -A4 'label: Translation.tr("Open in window")' "$ASK_DIR/AskView.qml" | grep -qF 'IntelligenceContext.openChat();' \
    || fail "Ask's Open in window no longer just opens the window"
if grep -qF 'setModel' "$ASK_DIR"/*.qml "$ASK_DIR"/*.js; then fail "Ask sets the model itself"; fi
echo "ok   static: AutoRoute on the facade, the registry answers with effectiveId, four Requester hooks, Ask keeps the model"

command -v bun > /dev/null 2>&1 || { echo "skip: bun not installed, static checks only"; exit 0; }
TMP="$(mktemp -d)"
cleanup() { rm -rf "$TMP"; }
trap cleanup EXIT
cat > "$TMP/unit.mjs" <<'JS'
import { readFileSync, writeFileSync } from "node:fs";
writeFileSync("./errors.mjs", readFileSync(process.argv[2], "utf8").replace(/^\.pragma library\s*$/m, "")
    + "\nexport { explain, render, fallbackKind, takeFailure };\n");
const E = await import("./errors.mjs");
const T = { tr: s => s };
let failed = 0;
const check = (name, got, want) => {
    if (JSON.stringify(got) !== JSON.stringify(want)) { console.error(`FAIL: ${name} got=${JSON.stringify(got)} want=${JSON.stringify(want)}`); failed++; }
};
const table = [
    [{ code: "chatgpt_auth_5", auth: "chatgpt" }, "unreachable"],
    [{ code: "chatgpt_auth_4", auth: "chatgpt" }, ""],
    [{ code: "chatgpt_auth_3", auth: "chatgpt" }, ""],
    [{ code: "unreachable", status: -1, auth: "chatgpt" }, "unreachable"],
    [{ code: "unreachable", status: -1, auth: "" }, ""],
    [{ code: "usage_limit_reached", status: 429, auth: "chatgpt" }, "limit"],
    [{ code: "usage_not_included", auth: "chatgpt" }, "limit"],
    [{ code: "", status: 429, auth: "chatgpt" }, "limit"],
    [{ code: "rate_limit_exceeded", auth: "chatgpt" }, "limit"],
    [{ code: "", status: 429, auth: "key" }, ""],
    [{ code: "", status: 401, auth: "chatgpt" }, ""],
    [{ code: "", status: 500, auth: "chatgpt" }, ""],
    [{ code: "incomplete_stream", auth: "chatgpt" }, ""],
    [{ code: "context_length_exceeded", status: 400, auth: "chatgpt" }, ""],
];
for (const [err, kind] of table) check(`fallbackKind ${JSON.stringify(err)}`, E.fallbackKind(err), kind);
const explained = E.explain({ code: "usage_limit_reached", status: 429, auth: "chatgpt", resetsInSeconds: 120 }, T);
const text = E.render(explained);
const failure = E.takeFailure();
check("explain then render leaves one record", [failure?.kind, failure?.seconds, failure?.rendered === text], ["limit", 120, true]);
check("taking the record clears it", E.takeFailure(), null);
const stale = E.explain({ code: "chatgpt_auth_5" }, T);
E.explain({ code: "", status: 500, auth: "chatgpt" }, T);
E.render(stale);
check("a render of an older answer does not complete the newer record", [E.takeFailure()?.rendered], [""]);
if (failed > 0) process.exit(1);
console.log(`ok   request-errors: ${table.length} failures classified (chatgpt_auth_5 and the transport fall back, a plan limit holds, 3 and 4 never), the record taken once`);
JS
(cd "$TMP" && bun run unit.mjs "$ERRORS")

for tool in qs kwin_wayland dbus-run-session python3 ip unshare curl; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, the probe half needs it"; exit 0; }
done
unshare -rn true 2> /dev/null || { echo "skip: no unprivileged network namespace here, the probe half needs one"; exit 0; }

WORK="$TMP/work"
mkdir -p "$WORK/shell" "$WORK/bin" "$WORK/tools"
for entry in "$SHELL_ROOT"/*; do
    ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"
done
REAL_CURL="$(command -v curl)"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/ollama"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/secret-tool"
# ShellServices' daemon: alive while qs is, silent, so the probe owns ShellServices.network
printf '#!/usr/bin/env bash\nexec cat > /dev/null\n' > "$WORK/bin/koompi-shelld"
cat > "$WORK/bin/curl" <<'SH'
#!/usr/bin/env bash
verdict=ALLOW
urls=()
for arg in "$@"; do
    case "$arg" in
        "http://127.0.0.1:$AUTO_PORT/"*|"http://127.1:$AUTO_PORT/"*) urls+=("$arg") ;;
        # a URL argument, not a JSON body that mentions one
        [A-Za-z]*://*) urls+=("$arg"); verdict=REFUSE ;;
    esac
done
printf '%s %s\n' "$verdict" "${urls[*]:-}" >> "$AUTO_RUN/curl.log"
[[ "$verdict" == ALLOW ]] || exit 7
exec "$AUTO_REAL_CURL" "$@"
SH
# the KOOMPI_CHATGPT_AUTH stand-in: status from the real helper on the temp store, nothing that signs in
cat > "$WORK/bin/chatgpt-auth" <<'SH'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$AUTO_RUN/auth.log"
[[ "${1:-}" == status ]] || exit 6
exec "$AUTO_HELPER" status
SH
cat > "$WORK/bin/ctl" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
while (( $# >= 2 )); do
    case "$1" in
        phase) printf '%s\n' "$2" > "$AUTO_RUN/phase" ;;
        plan|local|issuer) tr '|' '\n' <<< "$2" > "$AUTO_RUN/$1.modes" ;;
        cred) python3 -I "$AUTO_TOOLS/cred.py" "$2" ;;
        *) echo "ctl: unknown $1" >&2; exit 2 ;;
    esac
    shift 2
done
SH
chmod +x "$WORK/bin"/*

cat > "$WORK/tools/cred.py" <<'PY'
import json, os, sys, time
store = os.path.join(os.environ["XDG_STATE_HOME"], "koompi", "ai", "chatgpt")
os.makedirs(store, mode=0o700, exist_ok=True)
kind = sys.argv[1]
now = int(time.time())
creds = {"access_token": "at-auto-1", "refresh_token": "rt-auto-1", "client_id": "probe-client",
         "expires_at": now + 3600, "scopes": ["openid", "offline_access", "chatgpt.tokens.use.direct"],
         "email": "probe@example.invalid", "sub": "probe"}
if kind in ("expired", "ended"):
    creds["expires_at"] = now - 60
if kind == "ended":
    del creds["refresh_token"]
if kind == "noplan":
    creds["scopes"] = ["openid", "offline_access"]
path = os.path.join(store, "credentials.json")
fd = os.open(path + ".tmp", os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
with os.fdopen(fd, "w") as f:
    json.dump(creds, f)
os.replace(path + ".tmp", path)
PY

cat > "$WORK/tools/server.py" <<'PY'
import json, os, sys, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

run, port, canary_port = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
lock = threading.Lock()

def pop(kind, default):
    path = os.path.join(run, kind + ".modes")
    with lock:
        try:
            with open(path) as f:
                lines = [line.rstrip("\n") for line in f if line.strip()]
        except FileNotFoundError:
            lines = []
        if not lines:
            return default
        with open(path, "w") as f:
            f.write("".join(line + "\n" for line in lines[1:]))
        return lines[0]

def phase():
    try:
        with open(os.path.join(run, "phase")) as f:
            return f.read().strip()
    except FileNotFoundError:
        return ""

def log(name, entry):
    with lock, open(os.path.join(run, name), "a") as f:
        f.write(json.dumps(entry) + "\n")

def sse(event):
    return f"event: {event['type']}\ndata: {json.dumps(event)}\n\n".encode()

def chunk(delta, finish=None):
    return b"data: " + json.dumps({"choices": [{"index": 0, "delta": delta, "finish_reason": finish}]}).encode() + b"\n\n"

class Fake(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"

    def log_message(self, *args):
        pass

    def record(self, kind, raw):
        try:
            body = json.loads(raw) if raw else None
        except ValueError:
            body = raw.decode("utf-8", "replace")
        log("requests.jsonl", {"phase": phase(), "kind": kind, "method": self.command, "path": self.path,
                               "host": self.headers.get("Host", ""), "auth": self.headers.get("Authorization", ""), "body": body})

    def start(self, status=200, ctype="text/event-stream"):
        self.send_response(status)
        self.send_header("Content-Type", ctype)
        self.end_headers()

    def write(self, data):
        self.wfile.write(data)
        self.wfile.flush()

    def do_GET(self):
        self.record("discovery" if "openid-configuration" in self.path else "get", b"")
        if self.path.endswith("/models"):
            self.start(200, "application/json")
            self.write(json.dumps({"data": [{"id": "probe-local"}]}).encode())
        else:
            self.start(404, "application/json")
            self.write(b'{"error":"not_found"}')

    def do_POST(self):
        raw = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        if self.path == "/v1/responses":
            return self.plan(raw)
        if self.path == "/v1/chat/completions":
            return self.local(raw)
        self.record("issuer" if self.path == "/api/accounts/oauth/token" else "other", raw)
        self.start(503, "application/json")
        self.write(b'{"error":"temporarily_unavailable"}')

    def plan(self, raw):
        self.record("plan", raw)
        mode, _, arg = pop("plan", "text:unplanned plan answer").partition(":")
        if mode == "drop":
            self.close_connection = True
            return
        if mode == "limit":
            err = {"type": "usage_limit_reached", "code": "usage_limit_reached", "message": "The usage limit has been reached"}
            if int(arg or 0) > 0:
                err["resets_in_seconds"] = int(arg)
            self.start(429, "application/json")
            self.write(json.dumps({"error": err}, indent=2).encode() + b"\n")
            return
        self.start()
        if mode == "tool":
            item = {"type": "function_call", "id": "fc_auto_1", "call_id": "call_auto_1", "name": "get_shell_config", "arguments": ""}
            args = json.dumps({"section": "ai"})
            self.write(sse({"type": "response.output_item.added", "output_index": 0, "item": item}))
            self.write(sse({"type": "response.function_call_arguments.done", "item_id": "fc_auto_1", "output_index": 0, "arguments": args}))
            self.write(sse({"type": "response.output_item.done", "output_index": 0, "item": dict(item, arguments=args)}))
        else:
            first, sep, rest = arg.partition(" ")
            self.write(sse({"type": "response.output_text.delta", "output_index": 0, "content_index": 0, "delta": first}))
            if mode == "slow":
                time.sleep(1.5)
            if rest:
                self.write(sse({"type": "response.output_text.delta", "output_index": 0, "content_index": 0, "delta": sep + rest}))
        self.write(sse({"type": "response.completed", "response": {"status": "completed",
                        "usage": {"input_tokens": 10, "output_tokens": 5, "total_tokens": 15}}}))

    def local(self, raw):
        self.record("local", raw)
        mode, _, arg = pop("local", "text:unplanned local answer").partition(":")
        first, sep, rest = arg.partition(" ")
        self.start()
        self.write(chunk({"role": "assistant", "content": first}))
        if mode == "slow":
            time.sleep(1.5)
        if rest:
            self.write(chunk({"content": sep + rest}))
        self.write(chunk({}, "stop"))
        self.write(b"data: [DONE]\n\n")

class Canary(BaseHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def answer(self):
        log("canary.jsonl", {"method": self.command, "path": self.path, "host": self.headers.get("Host", "")})
        self.send_response(502)
        self.end_headers()

    do_GET = do_POST = do_CONNECT = answer

canary = ThreadingHTTPServer(("127.0.0.1", canary_port), Canary)
threading.Thread(target=canary.serve_forever, daemon=True).start()
server = ThreadingHTTPServer(("127.0.0.1", port), Fake)
open(os.path.join(run, "ready"), "w").close()
server.serve_forever()
PY

# inside the namespace: loopback up, the fake server, then the compositor and the probe
cat > "$WORK/tools/session.sh" <<'SH'
#!/usr/bin/env bash
set -euo pipefail
ip link set lo up
ip -o addr show > "$AUTO_RUN/netns.txt"
python3 -I "$AUTO_TOOLS/server.py" "$AUTO_RUN" "$AUTO_PORT" "$AUTO_CANARY_PORT" 2> "$AUTO_RUN/server.err" &
server=$!
trap 'kill "$server" 2> /dev/null || true' EXIT
for _ in $(seq 100); do
    [[ -e "$AUTO_RUN/ready" ]] && break
    sleep 0.05
done
[[ -e "$AUTO_RUN/ready" ]] || { echo "the fake server did not start" >&2; exit 1; }
env -u WAYLAND_DISPLAY -u DISPLAY HOME="$AUTO_RUN/home" XDG_RUNTIME_DIR="$AUTO_RUN/rt" \
    timeout 200 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1280 --height 800 \
    --no-lockscreen --no-global-shortcuts --exit-with-session "$AUTO_TOOLS/inner.sh"
SH
cat > "$WORK/tools/inner.sh" <<'SH'
#!/usr/bin/env bash
cd "$AUTO_SHELL" && timeout 180 qs -p auto_route_probe.qml > "$AUTO_RUN/qs.log" 2>&1
SH
chmod +x "$WORK/tools"/*.sh

cat > "$WORK/shell/auto_route_probe.qml" <<'QML'
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.aiChat.composer
import Quickshell
import Quickshell.Io
import QtQuick
import "modules/koompi/island/pages/ask/ask.js" as AskJs

ShellRoot {
    id: probe
    readonly property string mode: Quickshell.env("AUTO_MODE")
    readonly property string plan: "gpt-auto-probe"
    readonly property string fellBack: "Couldn't reach ChatGPT. Answered on this computer."
    readonly property string limitLine: "Your ChatGPT plan's limit is used up for now. Answered on this computer."
    property int failures: 0
    property var steps: []
    property var waiting: null
    property double deadline: 0
    property int ctlExits: 0
    property int mark: 0
    property var samples: []
    property bool sampling: false
    property double t0: 0
    property string fromKey: ""
    property Item icon: null
    property Item name: null
    property Item label: null

    function check(what, got, want) {
        const ok = JSON.stringify(got) === JSON.stringify(want);
        console.log((ok ? "PASS " : "FAIL ") + what + "  got=" + JSON.stringify(got) + (ok ? "" : " want=" + JSON.stringify(want)));
        if (!ok)
            probe.failures++;
    }
    function wait(what, until, ms) {
        return { "what": what, "until": until, "ms": ms ?? 20000 };
    }
    function pause(ms) {
        const end = Date.now() + ms;
        return probe.wait(`a pause of ${ms} ms`, () => Date.now() >= end, ms + 5000);
    }
    function ctl(...args) {
        const before = probe.ctlExits;
        ctlProc.command = [`${Quickshell.env("AUTO_BIN")}/ctl`, ...args];
        ctlProc.running = true;
        return probe.wait("ctl " + args.join(" "), () => probe.ctlExits > before);
    }
    function net(kind) {
        const wifi = (enabled, status) => ({ "enabled": enabled, "status": status });
        ShellServices.network = ({
            "ethernet": { "ethernet": true, "wifi": wifi(false, "disabled"), "captive_portal": false },
            "wifi": { "ethernet": false, "wifi": wifi(true, "connected"), "captive_portal": false },
            "limited": { "ethernet": false, "wifi": wifi(true, "limited"), "captive_portal": false },
            "portal": { "ethernet": false, "wifi": wifi(true, "connected"), "captive_portal": true },
            "offline": { "ethernet": false, "wifi": wifi(true, "disconnected"), "captive_portal": false }
        })[kind];
    }
    function thread() {
        return Ai.messageIDs.map(id => Ai.messageByID[id]);
    }
    function last() {
        const t = probe.thread();
        return t[t.length - 1];
    }
    function shape() {
        return probe.thread().slice(probe.mark).map(m => [m.role, `${m.content ?? ""}`.trim()]);
    }
    function idle() {
        const m = probe.last();
        return !Ai.requestActive && m?.role === "assistant" && m.done && (m.toolCalls ?? []).length === 0;
    }
    // the cooldown after two failed requests is the Requester's own; each case here starts clean
    function calm() {
        Ai.requester._errorStreak = 0;
        Ai.requester._cooldownActive = false;
        Ai.requester.cooldownTimer.stop();
    }
    function sendOnly(text) {
        probe.calm();
        probe.mark = Ai.messageIDs.length;
        Ai.sendUserMessage(text);
    }
    function send(text) {
        probe.sendOnly(text);
        return probe.wait(`the answer to "${text}"`, probe.idle, 30000);
    }
    function askWhere() {
        const model = Ai.getModel();
        return AiProviders.isLocal(model?.endpoint ?? "") ? "On this computer" : AskJs.providerName(model);
    }
    function route(what, id, reason, text) {
        const onPlan = id === probe.plan;
        probe.check(`${what}: route`, {
            "effectiveId": Ai.autoRoute.effectiveId,
            "currentModelId": Ai.currentModelId,
            "model": Ai.getModel()?.model ?? "",
            "strategy": Ai.currentApiStrategy === Ai.modelRegistry.apiStrategies[onPlan ? "responses" : "openai"],
            "reason": Ai.autoRoute.reason,
            "row": Ai.models.auto?.description ?? "",
            "status": bar.routeLabel,
            "ask": probe.askWhere()
        }, {
            "effectiveId": id,
            "currentModelId": id,
            "model": onPlan ? probe.plan : "probe-local",
            "strategy": true,
            "reason": reason,
            "row": text,
            "status": text,
            "ask": onPlan ? "ChatGPT" : "On this computer"
        });
    }
    function findNamed(item, objectName) {
        if (!item)
            return null;
        if (item.objectName === objectName)
            return item;
        for (let i = 0; i < item.children.length; i++) {
            const hit = probe.findNamed(item.children[i], objectName);
            if (hit)
                return hit;
        }
        return null;
    }
    function startSampling() {
        probe.samples = [];
        probe.fromKey = bar.shownKey;
        probe.t0 = Date.now();
        probe.sampling = true;
    }
    function checkFade(what, duration) {
        probe.sampling = false;
        const s = probe.samples;
        const after = bar.routeKey;
        const dips = s.map((x, i) => x.o[0] < 1 ? i : -1).filter(i => i >= 0);
        const first = dips.length > 0 ? dips[0] : -1;
        const lastDip = dips.length > 0 ? dips[dips.length - 1] : -1;
        const lowest = s.reduce((m, x, i) => x.o[0] < s[m].o[0] ? i : m, 0);
        const swap = s.findIndex(x => x.key === after);
        const landed = lastDip >= 0 && lastDip + 1 < s.length ? s[lastDip + 1].t : -1;
        console.log(`INFO ${what}: ${s.length} frames sampled, ${dips.length} faded, lowest ${s[lowest]?.o[0].toFixed(3)} at ${s[lowest]?.t} ms, `
            + `text swapped at ${s[swap]?.t} ms, back to 1 at ${landed} ms (wall clock ${lastDip >= 0 ? s[lastDip + 1]?.wall : -1} ms); duration ${duration} ms; `
            + `frames [animation ms, wall ms, opacity] ${JSON.stringify(s.slice(0, 16).map(x => [x.t, x.wall, Math.round(x.o[0] * 1000) / 1000]))}`);
        probe.check(`${what}: the route text changed`, probe.fromKey !== after, true);
        probe.check(`${what}: icon, name and label share one opacity on every frame`, s.every(x => x.o[0] === x.o[1] && x.o[1] === x.o[2]), true);
        probe.check(`${what}: the fade starts within the first two frames`, first >= 0 && first <= 1, true);
        probe.check(`${what}: frames in between, not a cut`, dips.length >= 3, true);
        probe.check(`${what}: it dips to nearly nothing`, (s[lowest]?.o[0] ?? 1) <= 0.25, true);
        probe.check(`${what}: the old text until the dip, the new one after it`,
            swap > 0 && Math.abs(swap - lowest) <= 1 && s.slice(0, swap).every(x => x.key === probe.fromKey) && s.slice(swap).every(x => x.key === after), true);
        probe.check(`${what}: back to full within ${duration} ms and two frames`, landed > 0 && landed <= duration + 34, true);
        // from the first faded frame: Qt's animation clock jumps on an animation's first tick
        probe.check(`${what}: spread over at least half of it`, first >= 0 && landed - s[first].t >= duration / 2, true);
    }
    function openPicker() {
        picker.visible = true;
        return Array.from({ length: picker.rowCount }, (_, i) => picker.rowAt(i));
    }

    Process {
        id: ctlProc
        onExited: exitCode => {
            if (exitCode !== 0) {
                console.log("FAIL ctl exited " + exitCode);
                probe.failures++;
            }
            probe.ctlExits++;
        }
    }

    FloatingWindow {
        implicitWidth: 720
        implicitHeight: 480
        visible: true
        color: Appearance.colors.colLayer0
        ChatStatusBar {
            id: bar
            x: 20
            y: 20
            width: 680
        }
        ModelPicker {
            id: picker
            x: 20
            y: 120
            width: 420
            visible: false
            models: Ai.modelList.map(id => ({
                        "id": id,
                        "name": Ai.models[id]?.name ?? id,
                        "description": Ai.models[id]?.description ?? "",
                        "auth": Ai.models[id]?.auth ?? ""
                    }))
            currentId: Ai.currentModelId
            onPicked: id => Ai.setModel(id)
        }
    }

    // animation time, which the headless compositor's bursty frames do not stretch the way the wall clock does
    FrameAnimation {
        id: frames
        running: probe.sampling
        onTriggered: probe.samples.push({
            "t": Math.round(frames.elapsedTime * 1000),
            "wall": Date.now() - probe.t0,
            "o": [probe.icon.opacity, probe.name.opacity, probe.label.opacity],
            "key": bar.shownKey
        })
    }

    Timer {
        interval: 30
        repeat: true
        running: true
        onTriggered: probe.tick()
    }

    function tick() {
        if (probe.waiting) {
            let done = false;
            try {
                done = probe.waiting.until();
            } catch (e) {
                console.log(`FAIL waiting for ${probe.waiting.what} threw ${e}`);
                return probe.finish(true);
            }
            if (!done) {
                if (Date.now() < probe.deadline)
                    return;
                console.log(`FAIL timed out waiting for ${probe.waiting.what}`);
                return probe.finish(true);
            }
            probe.waiting = null;
        }
        if (probe.steps.length === 0)
            return probe.finish(false);
        const next = probe.steps.shift();
        try {
            const w = next();
            if (w) {
                probe.waiting = w;
                probe.deadline = Date.now() + w.ms;
            }
        } catch (e) {
            console.log(`FAIL a step threw ${e} ${e.stack ?? ""}`);
            probe.finish(true);
        }
    }

    function finish(aborted) {
        if (aborted)
            probe.failures++;
        probe.steps = [];
        probe.waiting = null;
        console.log(probe.failures === 0 ? "PROBE OK" : "PROBE FAILED " + probe.failures);
        Qt.quit();
    }

    Component.onCompleted: probe.steps = probe.mode === "auto" ? probe.autoSteps() : probe.plainSteps()

    function ready() {
        return Persistent.ready && Config.ready && ChatGptAccount.known && probe.findNamed(bar, "routeLabel") !== null;
    }
    function bind() {
        probe.icon = probe.findNamed(bar, "routeIcon");
        probe.name = probe.findNamed(bar, "routeModel");
        probe.label = probe.findNamed(bar, "routeLabel");
        probe.net("ethernet");
    }

    function plainSteps() {
        return [
            () => probe.wait("startup", probe.ready),
            () => probe.bind(),
            () => {
                probe.check("existing user: Automatic is not offered", [Ai.autoRoute.available, Ai.modelList.indexOf("auto"), "auto" in Ai.models], [false, -1, false]);
                probe.check("existing user: the picker and /model read the registry's own list and models", [Ai.models === Ai.modelRegistry.models, JSON.stringify(Ai.modelList) === JSON.stringify(Ai.modelRegistry.modelList)], [true, true]);
                probe.check("existing user: the stored model is answered as at base", [Persistent.states.ai.model, Ai.currentModelId, Ai.getModel()?.model], ["local", "local", "probe-local"]);
                probe.check("existing user: no route label on the status line", [bar.routeLabel, probe.label.visible, bar.shownKey === bar.routeKey], ["", false, true]);
                const rows = probe.openPicker();
                probe.check("existing user: the picker has no Automatic row and marks the stored model", [rows[0].modelData.id !== "auto", rows.filter(r => r.isCurrent).map(r => r.modelData.id)], [true, ["local"]]);
                picker.visible = false;
                const key = bar.routeKey;
                probe.net("offline");
                probe.check("existing user: the network changes nothing", [Ai.currentModelId, bar.routeKey === key], ["local", true]);
                Ai.setModel("auto");
                probe.check("existing user: /model auto is refused and stores nothing", [Persistent.states.ai.model, `${probe.last()?.content ?? ""}`], ["local", "No plan model picked"]);
                probe.startSampling();
                Ai.setModel("remote");
                probe.check("existing user: a hand pick swaps the status line at once", [bar.shownKey === bar.routeKey, bar.routeOpacity], [true, 1]);
                return probe.pause(300);
            },
            () => {
                probe.sampling = false;
                probe.check("existing user: and never fades", probe.samples.every(x => x.o[0] === 1), true);
                Ai.setModel("local");
            }
        ];
    }

    function autoSteps() {
        return probe.tableSteps().concat(probe.sendSteps(), probe.fallbackSteps(), probe.refusalSteps(), probe.threadSteps(), probe.fadeSteps());
    }

    function tableSteps() {
        return [
            () => probe.wait("startup", () => probe.ready() && probe.plan in Ai.modelRegistry.models),
            () => probe.bind(),
            () => {
                probe.check("startup: Automatic stored, signed in with plan usage", [Persistent.states.ai.model, ChatGptAccount.signedIn, ChatGptAccount.planUsage], ["auto", true, true]);
                probe.check("startup: Automatic is the first row", [Ai.modelList[0], Ai.models.auto?.name, Ai.autoRoute.available, Ai.autoRoute.planId], ["auto", "Automatic", true, probe.plan]);
                probe.route("ethernet", probe.plan, "none", "Using ChatGPT plan");
                probe.check("ethernet: the picker marks Automatic", probe.openPicker().filter(r => r.isCurrent).map(r => r.modelData.id), ["auto"]);
                probe.check("ethernet: Automatic's row says where the next message goes", [picker.rowAt(0).modelData.name, picker.rowAt(0).modelData.description], ["Automatic", "Using ChatGPT plan"]);
                picker.visible = false;
                probe.net("wifi");
                probe.route("wifi connected", probe.plan, "none", "Using ChatGPT plan");
                probe.net("limited");
                probe.route("wifi limited (port 80 blocked)", probe.plan, "none", "Using ChatGPT plan");
                probe.net("portal");
                probe.route("captive portal", "local", "offline", "On this computer · Offline");
                probe.net("offline");
                probe.route("offline", "local", "offline", "On this computer · Offline");
                const rows = probe.openPicker();
                probe.check("offline: the row's two lines", [rows[0].modelData.name, rows[0].modelData.description, rows[0].isCurrent], ["Automatic", "On this computer · Offline", true]);
                picker.visible = false;
                probe.net("ethernet");
                ChatGptAccount.signedIn = false;
                probe.route("signed out", "local", "signed out", "On this computer · Not signed in to ChatGPT");
                ChatGptAccount.signedIn = true;
                ChatGptAccount.planUsage = false;
                probe.route("no plan usage", "local", "signed out", "On this computer · Not signed in to ChatGPT");
                ChatGptAccount.planUsage = true;
                Config.options.ai.planModel = "gpt-missing";
                probe.check("a plan model that is not in the registry: not offered, answered here", [Ai.autoRoute.available, Ai.modelList.indexOf("auto"), Ai.currentModelId, Ai.autoRoute.reason], [false, -1, "local", "no model picked"]);
                Config.options.ai.planModel = "";
                probe.check("no plan model picked, a plan entry typed by hand: that entry", [Ai.autoRoute.available, Ai.autoRoute.planId], [true, probe.plan]);
                Config.options.ai.planModel = probe.plan;
                probe.route("plan model picked again", probe.plan, "none", "Using ChatGPT plan");
            },
            () => {
                Ai.setModel("local");
                probe.check("a hand pick of the local model leaves Automatic", [Persistent.states.ai.model, Ai.autoRoute.active, Ai.currentModelId, bar.routeLabel], ["local", false, "local", ""]);
                probe.net("offline");
                Ai.setModel(probe.plan);
                probe.check("a hand-picked plan model is not rerouted offline", [Persistent.states.ai.model, Ai.currentModelId, bar.routeLabel], [probe.plan, probe.plan, "Using ChatGPT plan"]);
                probe.net("ethernet");
                const rows = probe.openPicker();
                probe.check("the picker marks the hand pick, not Automatic", rows.filter(r => r.isCurrent).map(r => r.modelData.id), [probe.plan]);
                rows[0].clicked();
                picker.visible = false;
                probe.check("picking Automatic's row stores auto", [Persistent.states.ai.model, `${probe.last()?.content ?? ""}`], ["auto", "Model set to Automatic"]);
                Ai.clearMessages(false);
            }
        ];
    }

    function sendSteps() {
        return [
            () => probe.ctl("phase", "plan", "plan", "text:Plan answer one."),
            () => probe.send("first question"),
            () => {
                probe.check("plan: the thread", probe.shape(), [["user", "first question"], ["assistant", "Plan answer one."]]);
                probe.check("plan: answered by the plan model, the turn released", [probe.last().model, Ai.autoRoute.turnId], [probe.plan, ""]);
            },
            () => probe.ctl("phase", "decided", "plan", "slow:Slow plan answer."),
            () => {
                probe.sendOnly("second question");
                return probe.wait("the first words", () => Ai.requestActive && `${probe.last()?.content ?? ""}`.includes("Slow"));
            },
            () => {
                probe.net("offline");
                probe.check("decided: going offline mid-answer keeps the turn on the plan", [Ai.currentModelId, Ai.autoRoute.reason, bar.routeLabel], [probe.plan, "none", "Using ChatGPT plan"]);
                probe.check("decided: the picker already says where the next one goes", Ai.models.auto.description, "On this computer · Offline");
                return probe.wait("the slow answer", probe.idle, 30000);
            },
            () => {
                probe.check("decided: the answer finished on the plan", [`${probe.last().content}`.trim(), probe.last().model], ["Slow plan answer.", probe.plan]);
                probe.route("decided: after the turn", "local", "offline", "On this computer · Offline");
                probe.net("ethernet");
            }
        ];
    }

    // one fallback case: the plan fails before any text, the turn is answered here once
    function fallbackCase(phase, setup, question, line, reason) {
        return [
            () => probe.ctl("phase", phase, ...setup, "local", `slow:Local answer to ${phase}.`),
            () => {
                probe.sendOnly(question);
                return probe.wait(`the local answer to ${phase}`, () => Ai.requestActive && probe.last()?.model === "local" && `${probe.last()?.content ?? ""}`.includes("Local"));
            },
            () => {
                probe.check(`${phase}: while it answers, the status line says why`, [bar.routeLabel, Ai.currentModelId], [`On this computer · ${reason}`, "local"]);
                return probe.wait(`the end of ${phase}`, probe.idle, 30000);
            },
            () => probe.check(`${phase}: one user message, one fallback line, one local answer`, probe.shape(), [["user", question], ["interface", line], ["assistant", `Local answer to ${phase}.`]])
        ];
    }

    function fallbackSteps() {
        return probe.fallbackCase("token5", ["cred", "expired"], "third question", probe.fellBack, "ChatGPT can't be reached").concat([
            () => {
                probe.check("token5: unreachable sets no hold", Ai.autoRoute.holdUntil, 0);
                probe.route("token5: the next message tries the plan again", probe.plan, "none", "Using ChatGPT plan");
                return probe.ctl("cred", "fresh");
            }
        ], probe.fallbackCase("drop", ["plan", "drop"], "fourth question", probe.fellBack, "ChatGPT can't be reached"), [
            () => probe.check("drop: no hold either", Ai.autoRoute.holdUntil, 0)
        ], probe.fallbackCase("limit", ["plan", "limit:5"], "fifth question", probe.limitLine, "Plan limit reached"), [
            () => {
                probe.check("limit: held until the reset", [Ai.autoRoute.holdUntil > Date.now(), Ai.autoRoute.holdUntil - Date.now() <= 5000], [true, true]);
                probe.route("limit: the next message stays here", "local", "plan limit", "On this computer · Plan limit reached");
                return probe.ctl("phase", "held", "local", "text:Held answer.");
            },
            () => probe.send("sixth question"),
            () => {
                probe.check("held: answered here without trying the plan, no new line", probe.shape(), [["user", "sixth question"], ["assistant", "Held answer."]]);
                return probe.wait("the hold to end", () => Ai.autoRoute.holdUntil === 0, 10000);
            },
            () => {
                probe.route("after the hold", probe.plan, "none", "Using ChatGPT plan");
                return probe.ctl("phase", "after-hold", "plan", "text:Plan after the hold.");
            },
            () => probe.send("seventh question"),
            () => probe.check("after the hold: the plan again", [`${probe.last().content}`.trim(), probe.last().model], ["Plan after the hold.", probe.plan])
        ], probe.fallbackCase("limit-noreset", ["plan", "limit:0"], "eighth question", probe.limitLine, "Plan limit reached"), [
            () => {
                const left = Ai.autoRoute.holdUntil - Date.now();
                probe.check("limit with no reset named: held for fifteen minutes", left > 14.5 * 60000 && left <= 15 * 60000, true);
                Ai.autoRoute.holdUntil = 0;
                Ai.autoRoute.holdTimer.stop();
            }
        ]);
    }

    function refusalSteps() {
        return [
            () => {
                Ai.setModel(probe.plan, false);
                return probe.ctl("phase", "manual", "plan", "drop");
            },
            () => probe.send("ninth question"),
            () => {
                const shape = probe.shape();
                probe.check("manual: a hand-picked plan model that fails is not rerouted", [shape.length, shape[1][0], shape[1][1].includes("Can't reach the model."), probe.last().model], [2, "assistant", true, probe.plan]);
                Ai.setModel("auto", false);
                return probe.ctl("phase", "auth4", "cred", "ended");
            },
            () => probe.send("tenth question"),
            () => {
                const shape = probe.shape();
                probe.check("auth4: an ended sign-in shows the sign-in message, no fallback", [shape.length, shape[1][1].includes("Sign in again."), probe.last().model], [2, true, probe.plan]);
                return probe.ctl("phase", "auth3", "cred", "noplan");
            },
            () => probe.send("eleventh question"),
            () => {
                const shape = probe.shape();
                probe.check("auth3: a sign-in without plan usage says so, no fallback", [shape.length, shape[1][1].includes("Plan not included."), probe.last().model], [2, true, probe.plan]);
                return probe.ctl("cred", "fresh");
            }
        ];
    }

    function threadSteps() {
        return [
            () => {
                Ai.clearMessages(false);
                return probe.ctl("phase", "x1", "plan", "tool|text:Plan read the settings.");
            },
            () => probe.send("x1: what are my ai settings"),
            () => {
                const t = probe.thread().slice(probe.mark);
                probe.check("x1: a plan turn with a tool call", t.map(m => m.role), ["user", "assistant", "tool", "assistant"]);
                probe.check("x1: the call and its result pair by id, both requests on the plan", [t[1].toolCalls?.[0]?.id, t[2].toolCallId, t[1].model, t[3].model], ["call_auto_1", "call_auto_1", probe.plan, probe.plan]);
                probe.net("offline");
                return probe.ctl("phase", "x2", "local", "text:Local second turn.");
            },
            () => probe.send("x2: and now offline"),
            () => {
                probe.check("x2: answered here", [`${probe.last().content}`.trim(), probe.last().model], ["Local second turn.", "local"]);
                probe.net("ethernet");
                return probe.ctl("phase", "x3", "plan", "text:Plan third turn.");
            },
            () => probe.send("x3: back online"),
            () => probe.check("x3: the plan again", [`${probe.last().content}`.trim(), probe.last().model], ["Plan third turn.", probe.plan])
        ];
    }

    function fadeSteps() {
        return [
            () => probe.ctl("phase", "fade"),
            () => probe.pause(400),
            () => {
                probe.check("fade: settled on the plan", [bar.shownKey === bar.routeKey, bar.routeOpacity, probe.label.text], [true, 1, "Using ChatGPT plan"]);
                probe.startSampling();
                probe.net("offline");
                return probe.pause(500);
            },
            () => {
                probe.checkFade("fade", Appearance.animation.elementMoveFast.duration);
                probe.check("fade: the status line now says this computer and why", [probe.label.text, probe.name.text], ["On this computer · Offline", "Probe (Local)"]);
                Config.options.appearance.reduceMotion = true;
                return probe.pause(200);
            },
            () => {
                probe.check("reduce motion: the fade's duration", Appearance.animation.elementMoveFast.duration, 100);
                probe.startSampling();
                probe.net("ethernet");
                return probe.pause(400);
            },
            () => {
                probe.checkFade("reduce motion", 100);
                Config.options.appearance.reduceMotion = false;
                probe.startSampling();
                Ai.setModel("local", false);
                probe.check("a hand pick swaps the status line at once", [bar.shownKey === bar.routeKey, bar.routeOpacity], [true, 1]);
                return probe.pause(300);
            },
            () => {
                probe.sampling = false;
                probe.check("a hand pick never fades", probe.samples.every(x => x.o[0] === 1), true);
                Ai.setModel("auto", false);
            }
        ];
    }
}
QML

cat > "$WORK/tools/requests.py" <<'PY'
import json, sys

auto_run, plain_run, port = sys.argv[1], sys.argv[2], sys.argv[3]
hosts = {f"127.0.0.1:{port}", f"127.1:{port}"}
failed = []

def need(cond, what):
    if not cond:
        failed.append(what)

def load(run, name):
    try:
        with open(f"{run}/{name}") as f:
            return [json.loads(line) for line in f if line.strip()]
    except FileNotFoundError:
        return []

def text(m):
    c = m.get("content")
    return c if isinstance(c, str) else json.dumps(c)

for run in (auto_run, plain_run):
    for r in load(run, "requests.jsonl"):
        need(r["host"] in hosts, f"{run}: a request named the host {r['host']!r}")
    need(not load(run, "canary.jsonl"), f"{run}: something went through the proxy canary: {load(run, 'canary.jsonl')}")
    with open(f"{run}/netns.txt") as f:
        interfaces = {line.split()[1] for line in f if line.strip()}
    need(interfaces == {"lo"}, f"{run}: the namespace had the interfaces {sorted(interfaces)}")
    with open(f"{run}/curl.log") as f:
        for line in f:
            verdict, _, urls = line.strip().partition(" ")
            for url in urls.split():
                host = url.split("/")[2] if "://" in url else url
                need(host in hosts or (verdict == "REFUSE" and host.startswith("127.0.0.1:")), f"{run}: curl was asked for {url} ({verdict})")
    try:
        with open(f"{run}/auth.log") as f:
            asked = {line.split()[0] for line in f if line.strip()}
    except FileNotFoundError:
        asked = set()
    need(asked <= {"status"}, f"{run}: the sign-in stand-in was asked for {sorted(asked)}")

need(not [r for r in load(plain_run, "requests.jsonl") if r["method"] == "POST"], "the existing user's run sent a request")

posts = [r for r in load(auto_run, "requests.jsonl") if r["method"] == "POST"]
expect = {
    "startup": (0, 0, 0), "plan": (1, 0, 0), "decided": (1, 0, 0), "token5": (0, 1, 1), "drop": (1, 1, 0),
    "limit": (1, 1, 0), "held": (0, 1, 0), "after-hold": (1, 0, 0), "limit-noreset": (1, 1, 0),
    "manual": (1, 0, 0), "auth4": (0, 0, 0), "auth3": (0, 0, 0), "x1": (2, 0, 0), "x2": (0, 1, 0),
    "x3": (1, 0, 0), "fade": (0, 0, 0),
}
for phase in sorted({r["phase"] for r in posts} | set(expect)):
    got = tuple(sum(1 for r in posts if r["phase"] == phase and r["kind"] == kind) for kind in ("plan", "local", "issuer"))
    need(got == expect.get(phase, (0, 0, 0)), f"phase {phase}: (plan, local, issuer) requests {got}, want {expect.get(phase, (0, 0, 0))}")

for r in posts:
    body = r["body"]
    where = f"{r['phase']} {r['kind']}"
    if r["kind"] == "plan":
        need(r["auth"] == "Bearer at-auto-1", f"{where}: the plan request carried {r['auth']!r}")
        need(body.get("model") == "gpt-auto-probe" and isinstance(body.get("input"), list) and "messages" not in body, f"{where}: not a Responses body for the plan model")
    if r["kind"] == "local":
        need(r["auth"] == "", f"{where}: the local request carried a bearer")
        need(body.get("model") == "probe-local" and isinstance(body.get("messages"), list) and "input" not in body, f"{where}: not a chat body for the local model")
    if r["kind"] in ("plan", "local"):
        raw = json.dumps(body)
        need("Answered on this computer" not in raw and "Model set to" not in raw, f"{where}: an interface line went to the model")

def check_responses(body, where):
    calls = []
    for item in body["input"]:
        if item.get("type") == "function_call":
            calls.append(item["call_id"])
        if item.get("type") == "function_call_output":
            need(item["call_id"] in calls, f"{where}: the output for {item['call_id']} comes before its call")
    outputs = {i["call_id"] for i in body["input"] if i.get("type") == "function_call_output"}
    need(set(calls) <= outputs, f"{where}: a call with no output")

def check_chat(body, where):
    open_ids = []
    for m in body["messages"]:
        if m.get("role") == "tool":
            need(m.get("tool_call_id") in open_ids, f"{where}: a tool message for {m.get('tool_call_id')} answers no open call")
            if m.get("tool_call_id") in open_ids:
                open_ids.remove(m["tool_call_id"])
            continue
        need(not open_ids, f"{where}: a {m.get('role')} message while {open_ids} wait for results")
        if m.get("role") == "assistant" and m.get("tool_calls"):
            open_ids = [c["id"] for c in m["tool_calls"]]
    need(not open_ids, f"{where}: {open_ids} never answered")

def outline(body):
    if "input" in body:
        return ", ".join(i.get("type", "") + (f"({i['call_id']})" if "call_id" in i else f"[{i.get('role')}]") for i in body["input"])
    return ", ".join(m["role"] + (f"({','.join(c['id'] for c in m['tool_calls'])})" if m.get("tool_calls") else f"({m['tool_call_id']})" if m.get("tool_call_id") else "") for m in body["messages"])

for phase, question in (("token5", "third question"), ("drop", "fourth question"), ("limit", "fifth question"), ("limit-noreset", "eighth question")):
    for r in (r for r in posts if r["phase"] == phase and r["kind"] == "local"):
        msgs = r["body"]["messages"]
        need(sum(1 for m in msgs if m.get("role") == "user" and question in text(m)) == 1, f"{phase}: the question is not in the local body exactly once")
        need(msgs[-1].get("role") == "user" and question in text(msgs[-1]), f"{phase}: the local body does not end with the question")

thread = [r for r in posts if r["phase"] in ("x1", "x2", "x3")]
for i, r in enumerate(thread):
    where = f"thread request {i + 1} ({r['phase']}, {r['kind']})"
    (check_responses if r["kind"] == "plan" else check_chat)(r["body"], where)
    print(f"  {where}: {outline(r['body'])}")
x2 = [r["body"] for r in thread if r["phase"] == "x2"]
x3 = [r["body"] for r in thread if r["phase"] == "x3"]
if x2:
    need(any(m.get("role") == "assistant" and any(c["id"] == "call_auto_1" for c in m.get("tool_calls") or []) for m in x2[0]["messages"]), "x2: the plan's tool call is not in the local history")
    need(any(m.get("role") == "assistant" and "Plan read the settings." in text(m) for m in x2[0]["messages"]), "x2: the plan's answer is not in the local history")
if x3:
    raw = json.dumps(x3[0]["input"])
    need("Local second turn." in raw and '"call_auto_1"' in raw, "x3: the local answer or the tool round trip is missing from the plan's history")

for line in failed:
    print(f"FAIL: {line}", file=sys.stderr)
if failed:
    sys.exit(1)
print(f"ok   requests: {len(posts)} recorded, each phase sent what its route should, every host 127.0.0.1 or 127.1, nothing through the proxy canary, loopback the only interface")
PY

PLAN_ENTRY="{\"model\": \"gpt-auto-probe\", \"name\": \"Auto Probe\", \"endpoint\": \"http://127.1:$PORT/v1/responses\", \"api_format\": \"responses\", \"auth\": \"chatgpt\", \"requires_key\": false}"
BASE_AI='"tool": "functions", "restoreSession": false, "memory": {"enable": false}'
LOCAL_STATE="\"localModel\": \"probe-local\", \"localEndpoint\": \"http://127.0.0.1:$PORT/v1/chat/completions\""
QS_PATH="$WORK/bin:$(dirname -- "$(command -v qs)"):$(dirname -- "$(command -v kwin_wayland)"):/usr/bin:/bin"

# run_probe <mode> <config.json> <states.json>
run_probe() {
    local mode="$1" config="$2" states="$3"
    local run="$WORK/run-$mode"
    mkdir -p "$run/xdg/config/koompi" "$run/xdg/state/quickshell" "$run/xdg/cache" "$run/home" "$run/rt"
    chmod 700 "$run/rt"
    printf '%s\n' "$config" > "$run/xdg/config/koompi/config.json"
    printf '%s\n' "$states" > "$run/xdg/state/quickshell/states.json"
    printf 'startup\n' > "$run/phase"
    : > "$run/curl.log"
    : > "$run/requests.jsonl"
    [[ "$mode" != auto ]] || XDG_STATE_HOME="$run/xdg/state" python3 -I "$WORK/tools/cred.py" fresh
    local status=0
    env -i PATH="$QS_PATH" LANG=C.UTF-8 HOME="$run/home" XDG_RUNTIME_DIR="$run/rt" \
        XDG_CONFIG_HOME="$run/xdg/config" XDG_STATE_HOME="$run/xdg/state" XDG_CACHE_HOME="$run/xdg/cache" \
        QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
        AUTO_MODE="$mode" AUTO_RUN="$run" AUTO_TOOLS="$WORK/tools" AUTO_BIN="$WORK/bin" AUTO_SHELL="$WORK/shell" \
        AUTO_PORT="$PORT" AUTO_CANARY_PORT="$CANARY_PORT" AUTO_REAL_CURL="$REAL_CURL" \
        AUTO_HELPER="$SHELL_ROOT/scripts/ai/chatgpt_auth.py" REPO_ROOT="$REPO_ROOT" \
        KOOMPI_SHELLD="$WORK/bin/koompi-shelld" KOOMPI_CHATGPT_AUTH="$WORK/bin/chatgpt-auth" \
        KOOMPI_CHATGPT_ISSUER="http://127.0.0.1:$PORT" KOOMPI_CHATGPT_API="http://127.0.0.1:$PORT/backend-api" \
        KOOMPI_CHATGPT_BROWSER=false \
        http_proxy="http://127.0.0.1:$CANARY_PORT" https_proxy="http://127.0.0.1:$CANARY_PORT" \
        HTTP_PROXY="http://127.0.0.1:$CANARY_PORT" HTTPS_PROXY="http://127.0.0.1:$CANARY_PORT" \
        all_proxy="http://127.0.0.1:$CANARY_PORT" ALL_PROXY="http://127.0.0.1:$CANARY_PORT" \
        no_proxy=127.0.0.1,127.1,localhost NO_PROXY=127.0.0.1,127.1,localhost \
        timeout 240 unshare -rn --fork --kill-child "$WORK/tools/session.sh" > "$run/session.log" 2>&1 || status=$?
    local out
    out="$(sed 's/\x1b\[[0-9;]*m//g' "$run/qs.log" 2> /dev/null || true)"
    sed -n 's/^ *\(DEBUG\|WARN\) qml: //p' <<< "$out" | grep -E '^(PASS|FAIL|INFO|PROBE)' || true
    if [[ -n "${AUTO_ROUTE_KEEP:-}" ]]; then
        mkdir -p "$AUTO_ROUTE_KEEP/$mode"
        cp -- "$run"/*.jsonl "$run"/*.log "$run"/netns.txt "$AUTO_ROUTE_KEEP/$mode/" 2> /dev/null || true
    fi
    if grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|is not installed' <<< "$out" >&2; then
        fail "the $mode probe logged a QML error"
    fi
    if ! grep -q 'PROBE OK' <<< "$out"; then
        echo "--- qs ($mode, exit $status) ---" >&2
        grep -vE 'qmlscanner|^\s*$' <<< "$out" | tail -60 >&2
        tail -20 "$run/session.log" >&2
        fail "the $mode probe did not pass"
    fi
}

run_probe auto "{\"ai\": {$BASE_AI, \"planModel\": \"gpt-auto-probe\", \"extraModels\": [$PLAN_ENTRY]}}" \
    "{\"ai\": {\"model\": \"auto\", $LOCAL_STATE}}"
run_probe plain "{\"ai\": {$BASE_AI}}" "{\"ai\": {\"model\": \"local\", $LOCAL_STATE}}"

python3 -I "$WORK/tools/requests.py" "$WORK/run-auto" "$WORK/run-plain" "$PORT" \
    || fail "the recorded requests are not what the routes should have sent"

echo "ok   automatic: the table of inputs, the registry on the effective model, decided at send, unreachable and the limit answered here once, the hold, 3 and 4 and a hand pick never rerouted, a thread across routes with valid history, the picker rows, the status line fades; an existing user sees no change; every request went to 127.0.0.1"
