#!/usr/bin/env bash
# The assistant window says a thing once and in plain words (job F). The founder's thread from the live screenshot
# is rebuilt as a stored thread and opened in the real Intelligence window: a probe shell in Hyprland nested in a
# headless KWin, on a private bus and its own HOME and runtime dir. No model is asked: the only server is a loopback
# fixture that answers the reachability probe, and a curl stand-in refuses every other address. It checks:
#   - the thread's drawn text: no "called ", no raw JSON, no code block headed "None", no "0.00"; the model's name
#     drawn once, on the composer's button; no pill at rest, so none over a message
#   - each tool call is one sentence, or "Details" where the message already says it; the raw call opens under it
#     on a click, and on Space and Return from the keyboard, closed by default; the agent's one-line task is a
#     quoted line, not a code block
#   - "Nothing backed this answer": not on a greeting or on any answer no lookup ran for; on an answer whose lookup
#     came back empty or with nothing scored; an answer with a scored source has the chip and no meter; an answer
#     from another model still names it
#   - the pill comes back with its action when the model is unreachable, needs a key or needs a sign-in, and the
#     list starts under it
#   - motion: the detail's height, fade and chevron move on one progress, start and land on the same frame, inside
#     200 ms, and with Reduce Motion at once; the pill and the list's top do the same
set -euo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
CHAT="$SHELL_ROOT/modules/koompi/aiChat"

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

LINE="$CHAT/ToolCallLine.qml"
if [[ -f "$LINE" ]]; then
    grep -q 'Accessible.role: Accessible.Button' "$LINE" || bad "a tool line is not announced as a button"
    grep -q 'Accessible.description: root.open' "$LINE" || bad "a tool line does not say whether it shows or hides the call"
    grep -q 'activeFocusOnTab: true' "$LINE" || bad "a tool line is not on the Tab chain"
else
    bad "aiChat/ToolCallLine.qml does not exist: a tool call has no line of its own"
fi
grep -q 'Translation.tr("called %1 %2")' "$CHAT/AiMessage.qml" && bad "AiMessage.qml still draws \"called <tool> <json>\""
(( failed )) || echo "ok   static: a tool call is a line of its own, a button on the Tab chain that says what it opens"

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype python3 curl; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit "$failed"; }
done

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/pl.XXXXXX)"
server_pid=""
trap '[[ -n $server_pid ]] && kill "$server_pid" 2> /dev/null; rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
CHATS="$HOME_DIR/.local/state/quickshell/user/ai/chats"
mkdir -p "$HOME_DIR/.config/hypr" "$HOME_DIR/.config/koompi" "$CHATS" "$HOME_DIR/.local/share" "$HOME_DIR/.cache" \
    "$WORK/bin" "$WORK/shell"
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

# answers the reachability probe; a request for an answer is logged and refused
cat > "$WORK/fixture.py" <<'PY'
import http.server, sys
port_file, log_path = sys.argv[1:3]
log = open(log_path, "a")
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_GET(self):
        log.write(f"GET {self.path}\n"); log.flush()
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers()
        self.wfile.write(b'{"data": []}')
    def do_POST(self):
        log.write(f"POST {self.path}\n"); log.flush()
        self.send_response(500); self.end_headers()
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
open(port_file, "w").write(str(server.server_address[1]))
server.serve_forever()
PY
python3 -I "$WORK/fixture.py" "$WORK/port" "$WORK/server.log" &
server_pid=$!
for _ in $(seq 1 50); do [[ -s "$WORK/port" ]] && break; sleep 0.1; done
[[ -s "$WORK/port" ]] || fail "setup: the fixture server did not start"
PORT="$(cat "$WORK/port")"

# every address curl is handed is logged; only the fixture's is let through
cat > "$WORK/bin/curl" <<SH
#!/usr/bin/env bash
verdict=allow
for arg in "\$@"; do
    case "\$arg" in
        http://127.0.0.1:$PORT/*) printf 'asked %s\n' "\$arg" >> "$WORK/curl.log" ;;
        [A-Za-z]*://*) printf 'refused %s\n' "\$arg" >> "$WORK/curl.log"; verdict=refuse ;;
    esac
done
[[ \$verdict == allow ]] || exit 7
exec $(printf '%q' "$(command -v curl)") "\$@"
SH
# the KOOMPI_CHATGPT_AUTH stand-in: signed out, and nothing that signs in
cat > "$WORK/bin/chatgpt-auth" <<SH
#!/usr/bin/env bash
printf '%s\n' "\$*" >> "$WORK/auth.log"
[[ "\${1:-}" == status ]] || exit 6
printf '{"signed_in": false}\n'
SH
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/secret-tool"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*

endpoint="http://127.0.0.1:$PORT/v1/chat/completions"
jq -n --arg e "$endpoint" --arg r "http://127.0.0.1:$PORT/v1/responses" '{
    windows: { workspaceHelp: false },
    policies: { ai: 1 },
    ai: { tool: "functions", restoreSession: false, memory: { enable: false },
          extraModels: [
            { model: "gemma4-e4b", name: "Gemma4 (E4B)", endpoint: $e, api_format: "openai", requires_key: false },
            { model: "other-fixture", name: "Other Fixture", endpoint: $e, api_format: "openai", requires_key: false },
            { model: "keyed-fixture", name: "Keyed Fixture", endpoint: $e, api_format: "openai", requires_key: true },
            { model: "plan-fixture", name: "Plan Fixture", endpoint: $r, api_format: "responses", auth: "chatgpt", requires_key: false } ] } }' \
    > "$HOME_DIR/.config/koompi/config.json"

# the founder's thread, as ToolRunner and Requester leave it: a pre-approved agent call, its hidden result, the
# answer carrying the agent as its source, a name saved, and a greeting
task="Identify the intended user or owner of this computer."
jq -n --arg task "$task" '{ version: 2, id: "founder", title: "who is this computer for?", messages: [
    { role: "user", rawContent: "who is this computer for?", timestamp: 1764838800000 },
    { role: "assistant", model: "gemma4-e4b", timestamp: 1764838801000,
      rawContent: ("\n\n**Asked the agent, you approved it before**\n\n```agent\n" + $task + "\n```"),
      toolCalls: [{ id: "call-agent", name: "ask_agent", arguments: ({ task: $task } | tojson | sub(":"; ": ")) }] },
    { role: "user", functionName: "ask_agent", toolCallId: "call-agent", visibleToUser: false, timestamp: 1764838802000,
      functionResponse: "No owner is recorded on this machine.", rawContent: "[[ Output of ask_agent ]]" },
    { role: "assistant", model: "gemma4-e4b", timestamp: 1764838803000,
      rawContent: "I do not know who this PC is for. I do not have access to that information.",
      sources: [{ type: "agent", name: "Agent", detail: $task, score: 0, url: "" }] },
    { role: "user", rawContent: "rithy?", timestamp: 1764838840000 },
    { role: "assistant", model: "gemma4-e4b", rawContent: "", timestamp: 1764838841000,
      toolCalls: [{ id: "call-name", name: "set_owner_name", arguments: "{\"name\": \"Rithy\"}" }] },
    { role: "user", functionName: "set_owner_name", toolCallId: "call-name", visibleToUser: false, timestamp: 1764838842000,
      functionResponse: "Saved. The owner is now known as Rithy.", rawContent: "[[ Output of set_owner_name ]]" },
    { role: "assistant", model: "gemma4-e4b", timestamp: 1764838843000,
      rawContent: "I have noted that you are Rithy. How can I assist you further?" },
    { role: "user", rawContent: "hello", timestamp: 1764838860000 },
    { role: "assistant", model: "gemma4-e4b", timestamp: 1764838861000, rawContent: "Hello, Rithy. How can I help you today?" } ] }' \
    > "$CHATS/founder.json"
# a web lookup that came back empty, then an answer from another model
jq -n '{ version: 2, id: "lookup", title: "when was koompi founded?", messages: [
    { role: "user", rawContent: "when was koompi founded?", timestamp: 1764838900000 },
    { role: "assistant", model: "gemma4-e4b", rawContent: "", timestamp: 1764838901000,
      toolCalls: [{ id: "call-web", name: "search_web", arguments: "{\"query\": \"KOOMPI founded year\"}" }] },
    { role: "user", functionName: "search_web", toolCallId: "call-web", visibleToUser: false, timestamp: 1764838902000,
      functionResponse: "The lookup returned nothing.", rawContent: "[[ Output of search_web ]]" },
    { role: "assistant", model: "gemma4-e4b", timestamp: 1764838903000, sources: [],
      rawContent: "I could not find when KOOMPI was founded." },
    { role: "user", rawContent: "and the other model?", timestamp: 1764838920000 },
    { role: "assistant", model: "other-fixture", timestamp: 1764838921000, rawContent: "Another model wrote this answer.",
      sources: [{ type: "web", name: "koompi.com", detail: "About KOOMPI", score: 0.82, url: "https://koompi.com" }] } ] }' \
    > "$CHATS/lookup.json"

cat > "$WORK/shell/plain_lines_probe.qml" <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.koompi.intelligence

ShellRoot {
    id: root
    Intelligence { id: intelligence }

    function walk(item, out) {
        if (!item) return;
        out.push(item);
        for (const child of item.children ?? []) walk(child, out);
    }
    function items() {
        const out = [];
        root.walk(intelligence.window?.contentItem, out);
        return out;
    }
    function typeOf(item) { return String(item).split(/_QML|\(/)[0]; }
    function within(item, type) {
        for (let at = item; at; at = at.parent) if (root.typeOf(at) === type) return true;
        return false;
    }
    // drawn: visible, with a size, and not faded out anywhere up its parents
    function drawn(item) {
        if (!item.visible || item.width <= 0 || item.height <= 0) return false;
        for (let at = item; at; at = at.parent) if (at.opacity <= 0.01) return false;
        return true;
    }
    function texts(scope) {
        return root.items().filter(i => typeof i.text === "string" && i.text.trim().length > 0
            && root.typeOf(i) !== "MaterialSymbol" && root.drawn(i) && (!scope || root.within(i, scope)));
    }
    function count(needle) { return root.texts().filter(i => i.text.toLowerCase().includes(needle.toLowerCase())).length; }
    function bar() { return root.items().find(i => root.typeOf(i) === "ChatStatusBar") ?? null; }
    function list() { return root.items().find(i => root.typeOf(i) === "StyledListView" && root.within(i, "ChatTranscript")) ?? null; }
    function madeRows() {
        const made = root.items().filter(i => root.typeOf(i) === "AiMessage").map(i => i.messageIndex).sort((a, b) => a - b);
        return `${made.length}/${root.list()?.count} ${made.join(",")}`;
    }
    function pill() { return root.bar()?.parent ?? null; }
    // in reading order: a delegate made later sits later among its siblings
    function lines() {
        return root.items().filter(i => root.typeOf(i) === "ToolCallLine" && root.drawn(i))
            .sort((a, b) => a.mapToItem(null, 0, 0).y - b.mapToItem(null, 0, 0).y);
    }
    function named(item, name) { return root.walkFind(item, i => i.objectName === name); }
    function walkFind(item, test) {
        const out = [];
        root.walk(item, out);
        return out.find(test) ?? null;
    }
    function under(item, top) {
        for (let at = item; at; at = at.parent) if (at === top) return true;
        return false;
    }
    // drives the state the pill reads; reachability is the bar's own reading, so it is set back for the others
    function setTrouble(kind) {
        const bar = root.bar();
        // the bar re-probes its model every 15 s and would put its own reading back mid-sample
        bar.active = false;
        bar.reachable = kind === "unreachable" ? "no" : "yes";
        if (kind === "nokey") Ai.setModel("keyed-fixture", false, true);
        else if (kind === "signin") { Ai.setModel("plan-fixture", false, true); ChatGptAccount.refresh(); }
        else Ai.setModel("gemma4-e4b", false, true);
        return bar.trouble;
    }
    function rect(item) {
        const p = item.mapToItem(null, 0, 0);
        return { x: p.x, y: p.y, w: item.width, h: item.height };
    }

    property var samples: []
    property var sampleOf: null
    property double sampleStart: 0
    FrameAnimation {
        id: sampler
        running: false
        onTriggered: root.samples.push([Date.now() - root.sampleStart].concat(root.sampleOf()))
    }
    Timer { id: samplerStop; interval: 700; onTriggered: sampler.running = false }
    function startSampling(of, action) {
        root.samples = [];
        root.sampleOf = of;
        root.sampleStart = Date.now();
        root.samples.push([0].concat(of()));
        sampler.running = true;
        samplerStop.restart();
        action();
    }
    // per value: the first sample that moved off the start, and the first that sits on the end for good
    function motion(): string {
        const s = root.samples;
        if (s.length < 2) return "none";
        const n = s[0].length - 1;
        const starts = [], lands = [];
        for (let v = 1; v <= n; v++) {
            const first = s[0][v], last = s[s.length - 1][v];
            // a value counts as moved, or as landed, at 1% of its travel: a frame's rounding is not motion
            const tol = Math.max(0.001, 0.01 * Math.abs(last - first));
            let start = -1, land = -1;
            for (let i = 1; i < s.length; i++) if (start < 0 && Math.abs(s[i][v] - first) > tol) start = i;
            for (let i = s.length - 1; i >= 1; i--) { if (Math.abs(s[i][v] - last) > tol) break; land = i; }
            starts.push(start);
            lands.push(land);
        }
        if (starts.some(x => x < 0)) return `still ${starts.join(",")}/${lands.join(",")}`;
        const between = lands[0] - starts[0];
        return `${starts.every(x => x === starts[0]) ? "together" : "apart"} ${lands.every(x => x === lands[0]) ? "together" : "apart"} ${Math.round(s[lands[0]][0])} ${between} ${starts.join(",")}/${lands.join(",")}`;
    }

    IpcHandler {
        target: "probe"
        function ready(): string { return Config.ready + " " + (Ai.models["gemma4-e4b"] !== undefined); }
        function pick(id: string): string { Ai.setModel(id, false, true); return Ai.currentModelId; }
        function load(id: string): string { Ai.loadChat(id); return String(Ai.messageIDs.length); }
        // In this nested session a row the list asks for ahead of the view, asynchronously, is never made,
        // on base too: the agent turn just above the fold never appeared, and scrolling to it then waits on
        // that request for good. So before a thread loads the list asks for nothing ahead, and the probe
        // scrolls a row into view, where it is made at once, as a reader scrolling up would see it.
        function hold(): string {
            const list = root.list();
            if (!list) return "missing";
            list.cacheBuffer = 0;
            return "held";
        }
        function scrollTo(index: int): string {
            const list = root.list();
            if (!list) return "missing";
            try { list.positionViewAtIndex(index, ListView.Beginning); } catch (e) { return "error " + e; }
            return root.madeRows();
        }
        // how many rows are made, of how many the list holds, and which
        function made(): string { return root.madeRows(); }
        function count(needle: string): string { return String(root.count(needle)); }
        // the made answers that carry "Nothing backed this answer", by their first sentence
        function marked(): string {
            const texts = root.texts();
            return root.items().filter(i => root.typeOf(i) === "AiMessage" && root.drawn(i))
                .filter(row => texts.some(t => root.under(t, row) && t.text === "Nothing backed this answer"))
                .map(row => (row.messageData?.content ?? "").split(".")[0]).join(" | ");
        }
        // answer headers that draw anything under their one row, such as a meter
        function meters(): string {
            return String(root.items().filter(i => root.typeOf(i) === "MessageGroundingHeader" && root.drawn(i))
                .filter(h => h.children.filter(c => root.drawn(c)).length > 1).length);
        }
        // how a stored source list reads back on its message
        function sourcesShape(): string {
            const m = Ai.messageIDs.map(id => Ai.messageByID[id]).find(m => (m?.sources?.length ?? 0) > 0);
            return m ? `${Array.isArray(m.sources)} ${m.sources.length}` : "none";
        }
        function rows(): string {
            const texts = root.texts();
            return root.items().filter(i => root.typeOf(i) === "AiMessage" && root.drawn(i))
                .map(row => texts.filter(t => root.under(t, row)).map(t => t.text.replace(/\s+/g, " ").trim()).join(" | ")).join("\n");
        }
        // what should not be drawn: a raw call, raw JSON, a header named None, a zero score
        function noise(): string {
            const hits = root.texts().filter(t => /\bcalled \w+/.test(t.text) || t.text.includes('{"') || t.text.trim() === "None" || t.text.includes("0.00"));
            return hits.length === 0 ? "none" : hits.map(t => t.text.replace(/\s+/g, " ").slice(0, 60)).join(" | ");
        }
        // where the model's name is drawn, by the component that draws it
        function names(): string {
            const hits = root.texts().filter(t => /gemma4/i.test(t.text));
            return hits.length + " " + hits.map(t => root.within(t, "ChatComposer") ? "composer" : root.within(t, "AiMessage") ? "message"
                : root.within(t, "ChatStatusBar") ? "pill" : root.typeOf(t)).join(",");
        }
        function quotes(): string {
            const blocks = root.items().filter(i => root.typeOf(i) === "MessageCodeBlock" && root.drawn(i));
            return blocks.map(b => (b.quoted ? "quoted" : "code") + ":" + String(b.segmentContent).trim()).join(" | ") || "none";
        }
        function lines(): string { return root.lines().map(l => l.sentence).join(" | ") || "none"; }
        // a line's detail: whether it is open, and the raw call it draws when it is
        function detail(index: int): string {
            const line = root.lines()[index];
            if (!line) return "missing";
            const raw = root.named(line, "callDetail");
            return `${line.open} ${raw && root.drawn(raw) ? raw.text : "hidden"}`;
        }
        function click(index: int): string {
            const button = root.named(root.lines()[index], "callButton");
            if (!button) return "missing";
            // what the button's own MouseArea calls on a left release
            button.click();
            return "clicked";
        }
        function focus(index: int): string {
            const button = root.named(root.lines()[index], "callButton");
            if (!button) return "missing";
            button.forceActiveFocus(Qt.TabFocusReason);
            return `${button.activeFocus} ${button.activeFocusOnTab}`;
        }
        // the line's own tab stop, reached by walking the focus chain from its message
        function tabbable(index: int): string {
            const line = root.lines()[index];
            const button = root.named(line, "callButton");
            let at = line;
            while (at && root.typeOf(at) !== "AiMessage") at = at.parent;
            if (!at || !button) return "missing";
            let next = at;
            for (let i = 0; i < 40; i++) {
                next = next.nextItemInFocusChain(true);
                if (next === button) return "reached";
                if (!next) break;
            }
            return "unreached";
        }
        function settle(): string { return String(root.lines().every(l => Math.abs(l.progress - (l.open ? 1 : 0)) < 0.001)); }
        // is a drawn message under the drawn pill; a row scrolled past the list's top is drawn
        // there too unless the list clips it
        function overlap(): string {
            const pill = root.pill();
            if (!pill || !root.drawn(pill)) return "nopill";
            const p = root.rect(pill);
            const list = root.list();
            const l = list.clip ? root.rect(list) : { y: -1e6, h: 2e6 };
            const hit = root.items().filter(i => root.typeOf(i) === "AiMessage" && root.drawn(i)).some(m => {
                const r = root.rect(m);
                const top = Math.max(r.y, l.y), bottom = Math.min(r.y + r.h, l.y + l.h);
                return bottom > top && top < p.y + p.h && bottom > p.y;
            });
            return hit ? "overlap" : "clear";
        }
        function trouble(kind: string): string { return root.setTrouble(kind); }
        // the newest message, as a reader following the thread has it
        function toEnd(): string {
            const t = root.items().find(i => root.typeOf(i) === "ChatTranscript");
            t.resumeY = -1;
            t.positionAtEnd();
            return String(root.list().atYEnd);
        }
        function atEnd(): string { return String(root.list().atYEnd); }
        function pillState(): string {
            const pill = root.pill();
            if (!pill || !root.drawn(pill)) return "hidden";
            return root.texts().filter(t => root.under(t, pill)).map(t => t.text).join(" | ");
        }
        function known(): string { return String(ChatGptAccount.known) + " " + ChatGptAccount.signedIn; }
        function reduce(on: string): string { Config.options.appearance.reduceMotion = on === "on"; return String(Appearance.reduceMotion); }
        function sampleLine(index: int): string {
            const line = root.lines()[index];
            if (!line) return "missing";
            const body = root.named(line, "callBody"), chevron = root.named(line, "callChevron");
            // the height the layout gives the body this frame, its fade and the chevron's turn
            root.startSampling(() => [body.implicitHeight, body.opacity, chevron.rotation], () => { line.open = !line.open; });
            return "sampling";
        }
        function samplePill(kind: string): string {
            const pill = root.pill();
            const list = root.items().find(i => root.typeOf(i) === "StyledListView" && root.within(i, "ChatTranscript"));
            if (!pill || !list) return "missing";
            root.startSampling(() => [pill.opacity, list.y], () => root.setTrouble(kind));
            return "sampling";
        }
        function motion(): string { return root.motion(); }
        // the frames themselves, for a reading that needs explaining
        function samples(): string { return root.samples.map(s => s.map(v => Math.round(v * 100) / 100).join(":")).join(" "); }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p plain_lines_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p plain_lines_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
block() { printf '=== %s\n%s\n' "$1" "$2" >> "$WORK/blocks"; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == "true true" ]] && break; sleep 0.5; done
note model "$(call probe pick gemma4-e4b)"
call intelligence open
sleep 1
call probe hold > /dev/null
note loaded "$(call probe load founder)"
sleep 2.5

# at the newest message, as the thread opens
block founder "$(call probe rows)"
note sources_shape "$(call probe sourcesShape)"
note noise_end "$(call probe noise)"
note names "$(call probe names)"
note nothing_backed_end "$(call probe marked)"
note pill_rest "$(call probe pillState)"
note overlap_rest "$(call probe overlap)"
# scrolled up to the agent's turn: it, the name's line and the answers between are in view
note shown "$(call probe scrollTo 1)"
sleep 1
block founder_up "$(call probe rows)"
note noise "$(call probe noise)"
note nothing_backed "$(call probe marked)"
note grounding_up "$(call probe count 'Grounding')"
note quotes "$(call probe quotes)"
note lines "$(call probe lines)"
note detail_closed "$(call probe detail 1)"
note tabbable "$(call probe tabbable 1)"
note click "$(call probe click 1)"
sleep 0.6
note detail_click "$(call probe detail 1)"
call probe click 1 > /dev/null
sleep 0.6
note detail_click_again "$(call probe detail 1)"
note focus "$(call probe focus 1)"
# wtype's first keysym takes Escape's keycode, so a throwaway Shift goes first
wtype -k Shift_R -k space
sleep 0.8
note detail_space "$(call probe detail 1)"
wtype -k Shift_R -k Return
sleep 0.8
note detail_return "$(call probe detail 1)"

call probe sampleLine 1 > /dev/null
sleep 1.2
note motion_open "$(call probe motion)"
call probe sampleLine 1 > /dev/null
sleep 1.2
note motion_close "$(call probe motion)"
note reduce_on "$(call probe reduce on)"
call probe sampleLine 1 > /dev/null
sleep 1.2
note motion_reduced "$(call probe motion)"
call probe sampleLine 1 > /dev/null
sleep 1.2
note motion_reduced_close "$(call probe motion)"
call probe samplePill unreachable > /dev/null
sleep 1.2
note motion_pill_reduced "$(call probe motion)"
note samples_pill_reduced "$(call probe samples)"
call probe trouble none > /dev/null
sleep 0.6
note reduce_off "$(call probe reduce off)"

call probe samplePill unreachable > /dev/null
sleep 1.2
note motion_pill "$(call probe motion)"
note pill_unreachable "$(call probe pillState)"
note overlap_unreachable "$(call probe overlap)"
note trouble_nokey "$(call probe trouble nokey)"
sleep 0.6
note pill_nokey "$(call probe pillState)"
note trouble_signin "$(call probe trouble signin)"
for _ in $(seq 1 20); do [[ "$(call probe known)" == "true false" ]] && break; sleep 0.25; done
sleep 0.6
note pill_signin "$(call probe pillState)"
note trouble_none "$(call probe trouble none)"
sleep 0.6
note pill_back "$(call probe pillState)"
# at the newest message, the pill coming and going leaves it in view
note at_end "$(call probe toEnd)"
sleep 0.6
call probe trouble unreachable > /dev/null
sleep 0.8
note pinned_in "$(call probe atEnd)"
note overlap_end "$(call probe overlap)"
call probe trouble none > /dev/null
sleep 0.8
note pinned_out "$(call probe atEnd)"

call probe hold > /dev/null
note loaded_lookup "$(call probe load lookup)"
sleep 2.5
note made_lookup "$(call probe made)"
block lookup "$(call probe rows)"
note lookup_backed "$(call probe count 'Nothing backed this answer')"
note lookup_grounding "$(call probe count 'Grounding')"
note lookup_meters "$(call probe meters)"
note lookup_other "$(call probe count 'Other Fixture')"
note lookup_names "$(call probe names)"
note lookup_lines "$(call probe lines)"

kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" KOOMPI_CHATGPT_AUTH="$WORK/bin/chatgpt-auth" \
    KOOMPI_CHATGPT_ISSUER="http://127.0.0.1:$PORT" KOOMPI_CHATGPT_API="http://127.0.0.1:$PORT/backend-api" KOOMPI_CHATGPT_BROWSER=false \
    QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1 || true

reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() {
    echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null || true
    echo "--- rows ---" >&2; cat -- "$WORK/blocks" >&2 2> /dev/null || true
    echo "--- qs.log ---" >&2; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25 >&2 || true
}
expect() { # $1: reading, $2: wanted, $3: what it proves
    if [[ "$(reading "$1")" == "$2" ]]; then echo "ok   $3"; else bad "$3: got '$(reading "$1")', wanted '$2'"; fi
}
expect_match() { # $1: reading, $2: extended regex, $3: what it proves
    if [[ "$(reading "$1")" =~ $2 ]]; then echo "ok   $3"; else bad "$3: got '$(reading "$1")', wanted /$2/"; fi
}

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }
[[ "$(reading model)" == gemma4-e4b && "$(reading loaded)" == 10 ]] \
    || { dump; fail "setup: the founder's thread is not open on its model: '$(reading model)' '$(reading loaded)'"; }
echo "ok   setup: the founder's thread is open on Gemma4 (E4B)"
expect_match shown '^[0-9]+/8 0,1,2,3,4' "setup: scrolled up, the agent's turn and the rows to the name's line are made"
echo "note: the stored source list reads back as Array.isArray, length: $(reading sources_shape)"
expect noise_end "none" "at the newest message: no raw call, no raw JSON, no code block headed None and no 0.00 is drawn"
expect noise "none" "scrolled up to the agent's turn, the same"
expect names "1 composer" "the model's name is drawn once, on the composer's button"
expect pill_rest "hidden" "at rest there is no status pill"
expect overlap_rest "nopill" "so no pill is drawn over a message"
expect quotes "quoted:$task" "the agent's one-line task is a quoted line, not a code block"
expect lines "Details | Saved your name: Rithy" \
    "each tool call is one sentence, its value said once; where the message above already says it, the line says Details"
# at the end the agent's answer may be made just above the view, so it may or may not be among the rows
expect_match nothing_backed_end '^(I do not know who this PC is for)?$' \
    "no answer carries \"Nothing backed this answer\" when no lookup ran for it, the greeting included"
expect nothing_backed "I do not know who this PC is for" \
    "scrolled up, the agent's answer, whose one source carries no score, has the grey mark, and no other row has it"
expect grounding_up "0" "and no grounding chip is drawn for an unscored source"
expect detail_closed "false hidden" "the raw call is closed by default"
expect tabbable "reached" "Tab reaches the line from its message"
expect detail_click "true set_owner_name {\"name\": \"Rithy\"}" "a click opens the raw call: its name and arguments"
expect detail_click_again "false hidden" "a second click closes it"
expect focus "true true" "setup: the line holds the keyboard focus"
expect detail_space "true set_owner_name {\"name\": \"Rithy\"}" "Space opens the raw call"
expect detail_return "false hidden" "Return closes it"
# start and land on the same frame, inside 200 ms, with frames in between: one progress, a fade not a cut
expect_match motion_open '^together together ([0-9]|[0-9][0-9]|1[0-9][0-9]|2[0-3][0-9]) ([2-9]|[1-9][0-9]) ' \
    "opening, the detail's height, fade and chevron share one progress and land inside 200 ms"
expect_match motion_close '^together together ([0-9]|[0-9][0-9]|1[0-9][0-9]|2[0-3][0-9]) ([2-9]|[1-9][0-9]) ' \
    "closing, the same"
expect reduce_on "true" "setup: Reduce Motion is on"
expect_match motion_reduced '^together together ([0-9]|[0-9][0-9]) [0-1] ' "with Reduce Motion the detail opens at once"
expect_match motion_reduced_close '^together together ([0-9]|[0-9][0-9]) [0-1] ' "with Reduce Motion it closes at once"
expect_match motion_pill_reduced '^together together ([0-9]|[0-9][0-9]) [0-1] ' "with Reduce Motion the pill and the list's top move at once"
expect_match motion_pill '^together together ([0-9]|[0-9][0-9]|1[0-9][0-9]|2[0-3][0-9]) ([2-9]|[1-9][0-9]) ' \
    "the pill's fade and the list's top share one progress and land inside 200 ms"
expect_match pill_unreachable '^Nothing is listening on 127\.0\.0\.1:[0-9]+ \| Restart it$' "unreachable: the pill says so, with its action"
expect overlap_unreachable "clear" "the list starts under the pill and clips there, so it covers no message"
expect trouble_nokey "nokey" "setup: the model needs a key"
expect pill_nokey "Keyed Fixture needs an API key | Set key" "no key: the pill says so by the model's readable name, with its action"
expect trouble_signin "signin" "setup: the plan model needs a sign-in"
expect pill_signin "Sign in to ChatGPT to use Plan Fixture | Continue with ChatGPT" "signed out: the pill says so, with its action"
expect pill_back "hidden" "once nothing needs doing the pill goes"
expect at_end "true" "setup: the thread is at its newest message"
expect pinned_in "true" "the pill coming in keeps the newest message in view"
expect overlap_end "clear" "and the rows it pushes up are cut at the list's top, not drawn beside the pill"
expect pinned_out "true" "the pill going keeps the newest message in view"
expect loaded_lookup "6" "setup: the lookup thread is open"
expect made_lookup "5/5 0,1,2,3,4" "setup: every row of the lookup thread is made"
expect lookup_backed "1" "an answer whose web lookup came back empty still carries \"Nothing backed this answer\""
expect lookup_grounding "1" "an answer with a scored source keeps its grounding chip"
expect lookup_meters "0" "and no answer's header draws a meter under its row"
expect lookup_other "1" "an answer from another model still names it"
expect lookup_names "1 composer" "the current model's name stays on the composer alone"
expect lookup_lines "Searched the web for: KOOMPI founded year" "the web lookup is one sentence with its query"

asked="$(grep -c '' "$WORK/curl.log" 2> /dev/null || true)"
outside="$(grep -vE '^(asked|refused) https?://127\.0\.0\.1[:/]' "$WORK/curl.log" 2> /dev/null || true)"
[[ -z "$outside" ]] && echo "ok   network: curl was handed ${asked:-0} address(es), every one on 127.0.0.1" \
    || bad "curl was handed an address off this machine: $outside"
grep -q '^POST' "$WORK/server.log" 2> /dev/null && bad "a request for an answer reached the fixture: $(grep '^POST' "$WORK/server.log" | head -3)"
[[ "$(sort -u "$WORK/auth.log" 2> /dev/null | tr '\n' ' ')" =~ ^(status )?$ ]] || bad "the ChatGPT stand-in was asked more than its status: $(sort -u "$WORK/auth.log" | tr '\n' ' ')"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null || true)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed' <<< "$plain" || true)"
[[ -z "$errors" ]] || bad "the shell logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   plain lines: the name once, tool calls in words with the raw call on demand, marks only where they mean something"
