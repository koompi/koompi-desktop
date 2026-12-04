#!/usr/bin/env bash
# The assistant's window is a card over a dimmed desktop (job J). The real Intelligence window runs in a probe shell,
# Hyprland nested in a headless KWin on a private bus and its own runtime dir, real keys through wtype. Nothing
# reaches the network: the model is a loopback fixture, and the thread on screen is a stored one.
# It checks:
#   - the card: at 1920x1200 it is 1040x820, centred in the area under the bar; at 1366x768 and on a small screen it
#     fills the area under the bar with the gap and nothing is cut; on the nested output it follows the same rule
#   - the scrim covers the output, the card sits above it and takes its own clicks, and the scrim's click closes
#     (a pointer cannot be injected into the nested session, so the scrim's handler is fired)
#   - the chat is one column of 720 px or less, centred in the card
#   - the founder's thread: 16-20 px between the turns of one exchange and 28 px between exchanges, measured from
#     what is drawn; no star, avatar or "KOOMPI AI · local" line on any message; the agent's route is named once in
#     its exchange, on the call, not again on the answer
#   - the composer: "Ask anything", no "/" or "/clear" chip
#   - no tooltip covers the control it describes, a control beside it, or the composer's field
#   - an empty conversation: three starters; no dot beside the model while it answers, the error-coloured dot when
#     it needs a key; that notice does not move the centred field
#   - Threads, Memory, Activity and Context: one column of 720 px or less, centred under the header, and no
#     placeholder of their own (an empty pane says what it is for in one line)
#   - open and close: the card's fade and scale and the scrim's fade start on the same frame and land on the same
#     frame inside 200 ms; with Reduce Motion the card only fades, inside 100 ms; the dim stays under the layer's
#     0.79 blur cutoff; a close mid-open turns back from where it was, with no jump
#   - keys: the field has the keys on open; Ctrl+2, Ctrl+1, Ctrl+Tab and Ctrl+B work; Escape and Super+A's
#     dispatcher close it and the keys go back to the window that had them
# and, statically, that Hyprland gives the window no layer animation of its own (the shell fades and scales the card).
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
RULES="$REPO_ROOT/dots/.config/hypr/hyprland/rules.lua"

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

catch_all="$(grep -n 'namespace = "quickshell:\.\*" }, ignore_alpha' "$RULES" | cut -d: -f1 | head -1)"
own="$(grep -n 'namespace = "quickshell:intelligence" }' "$RULES")"
if [[ "$(grep -c . <<< "$own")" == 1 && "$own" == *"no_anim = true"* && "${own%%:*}" -gt "${catch_all:-0}" ]]; then
    echo "ok   static: one rule for quickshell:intelligence, no_anim, after the quickshell:.* catch-all"
else
    bad "rules.lua has no single no_anim rule for quickshell:intelligence after the catch-all: '${own:-none}'"
fi

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype python3 curl; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit "$failed"; }
done

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/hr.XXXXXX)"
server_pid=""
trap '[[ -n $server_pid ]] && kill "$server_pid" 2> /dev/null; rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
CHATS="$HOME_DIR/.local/state/quickshell/user/ai/chats"
mkdir -p "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" "$HOME_DIR/.local/state/quickshell/user" \
    "$HOME_DIR/.local/share" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell" "$CHATS"
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
LUA

cat > "$WORK/fake.py" <<'PY'
import http.server, json, sys
port_file, log_path = sys.argv[1:3]
log = open(log_path, "a")
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    # the model list answers, so the local model reads as reachable
    def do_GET(self):
        self.send_response(200); self.send_header("Content-Type", "application/json"); self.end_headers()
        self.wfile.write(b'{"data": []}')
    def do_POST(self):
        log.write(json.dumps({"path": self.path}) + "\n"); log.flush()
        self.send_response(500); self.end_headers()
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
open(port_file, "w").write(str(server.server_address[1]))
server.serve_forever()
PY
python3 -I "$WORK/fake.py" "$WORK/port" "$WORK/requests.jsonl" &
server_pid=$!
for _ in $(seq 1 50); do [[ -s "$WORK/port" ]] && break; sleep 0.1; done
[[ -s "$WORK/port" ]] || fail "setup: the fixture model did not start"
PORT="$(cat "$WORK/port")"

jq -n --arg port "$PORT" '{
    windows: { workspaceHelp: false },
    policies: { ai: 1 },
    ai: { tool: "functions", restoreSession: false, memory: { enable: false },
          extraModels: [{ model: "gemma4-e4b", name: "Gemma4 (E4B)", endpoint: "http://127.0.0.1:\($port)/v1/chat/completions",
                          api_format: "openai", requires_key: false },
                        { model: "keyed-fixture", name: "Keyed Fixture", endpoint: "http://127.0.0.1:\($port)/v1/chat/completions",
                          api_format: "openai", requires_key: true, key_id: "keyed-fixture" }] } }' > "$HOME_DIR/.config/koompi/config.json"

# the founder's thread as it is stored: an agent's turn, its answer, a name saved by a tool, two greetings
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

printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
# every address curl is handed is logged; only the fixture answers
cat > "$WORK/bin/curl" <<SH
#!/usr/bin/env bash
for arg in "\$@"; do
    case "\$arg" in
        http://127.0.0.1:$PORT/*) printf 'asked %s\n' "\$arg" >> "$WORK/curl.log" ;;
        [A-Za-z]*://*) printf 'refused %s\n' "\$arg" >> "$WORK/curl.log"; exit 7 ;;
    esac
done
exec $(printf '%q' "$(command -v curl)") "\$@"
SH
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/card_probe.qml" <<'QML'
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

    // the window that has the keys before the assistant opens, and should have them after it closes
    FloatingWindow {
        title: "card-probe-previous"
        implicitWidth: 320
        implicitHeight: 160
        color: "#202020"
        TextInput { id: previousInput; anchors.fill: parent; focus: true; color: "white" }
    }

    function walk(item, out) {
        if (!item) return;
        out.push(item);
        for (const child of item.children ?? []) root.walk(child, out);
    }
    function items() { const out = []; root.walk(intelligence.window?.contentItem, out); return out; }
    function typeOf(item) { return String(item).split(/_QML|\(/)[0]; }
    function within(item, type) {
        for (let at = item; at; at = at.parent) if (root.typeOf(at) === type) return true;
        return false;
    }
    function named(name) { return root.items().find(i => i.objectName === name) ?? null; }
    function rect(item) { const p = item.mapToItem(null, 0, 0); return { x: p.x, y: p.y, w: item.width, h: item.height }; }
    function overlaps(a, b) { return a.x < b.x + b.w - 0.5 && b.x < a.x + a.w - 0.5 && a.y < b.y + b.h - 0.5 && b.y < a.y + a.h - 0.5; }
    function drawn(item) { for (let at = item; at; at = at.parent) if (!at.visible || at.opacity < 0.01) return false; return true; }
    function placed(item) { for (let at = item; at; at = at.parent) if (!at.visible) return false; return true; }
    function list() { return root.items().find(i => root.typeOf(i) === "StyledListView" && root.within(i, "ChatTranscript")) ?? null; }
    function isControl(item) { return !!item && typeof item.clicked === "function" && item.visible && item.width > 0 && item.height > 0; }
    function field() { return root.items().find(i => root.typeOf(i) === "StyledTextArea" && root.within(i, "ChatComposer")) ?? null; }
    // the tooltips are popups: they hang off an item's resources, not its children
    function tooltips() {
        const out = [];
        for (const item of root.items())
            for (const r of item.resources ?? []) if (root.typeOf(r) === "StyledToolTip") out.push(r);
        return out;
    }
    // what a message draws: text with something in it (its laid-out lines, not its padding) and filled shapes
    function span(item, against) {
        if (item.width <= 0 || item.height <= 0) return null;
        const p = item.mapToItem(against, 0, 0);
        if (typeof item.text === "string" && item.contentHeight !== undefined) {
            if (item.text.trim().length === 0) return null;
            const top = p.y + (item.topPadding ?? 0);
            return [top, top + Math.min(item.contentHeight, item.height)];
        }
        if (item.radius !== undefined && item.border !== undefined && item.color !== undefined && item.color.a > 0.02)
            return [p.y, p.y + item.height];
        return null;
    }
    function bounds(message) {
        let top = Infinity, bottom = -Infinity;
        const visit = item => {
            if (!item.visible || item.opacity < 0.01) return;
            const s = root.span(item, message);
            if (s) { top = Math.min(top, s[0]); bottom = Math.max(bottom, s[1]); }
            for (const child of item.children ?? []) visit(child);
        };
        visit(message);
        return [top, bottom];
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
    Timer { id: turnBack; interval: 120; onTriggered: GlobalStates.intelligenceOpen = false }
    function startSampling(of, action) {
        root.samples = [];
        root.sampleOf = of;
        root.sampleStart = Date.now();
        root.samples.push([0].concat(of()));
        sampler.running = true;
        samplerStop.restart();
        action();
    }
    function cardSampler() {
        const box = root.named("intelligenceCardBox"), scrim = root.named("intelligenceScrim");
        return () => [box?.opacity ?? -1, scrim?.opacity ?? -1, box?.scale ?? -1];
    }

    IpcHandler {
        target: "probe"
        function ready(): string { return Config.ready + " " + (Ai.models["gemma4-e4b"] !== undefined); }
        function pick(): string { Ai.setModel("gemma4-e4b", false, true); return Ai.currentModelId; }
        function load(id: string): string { Ai.loadChat(id); return String(Ai.messageIDs.length); }
        function state(): string { return GlobalStates.intelligenceOpen + " " + IntelligenceContext.currentPane; }
        function prev(): string { return previousInput.text; }
        function composer(): string { return root.items().find(i => root.typeOf(i) === "ChatComposer")?.text ?? "missing"; }
        function clearComposer(): string {
            const c = root.items().find(i => root.typeOf(i) === "ChatComposer");
            if (c) c.text = "";
            return "cleared";
        }
        // a focus scope holds activeFocus along with its child, so the deepest holder is the item typed into
        function focused(): string {
            const held = root.items().filter(i => i.activeFocus);
            if (held.length === 0) return "none";
            const deepest = held[held.length - 1];
            return root.within(deepest, "ChatComposer") ? "composer" : root.typeOf(deepest);
        }
        function rail(): string { return String(root.items().find(i => /Rail$/.test(root.typeOf(i)))?.expanded ?? "missing"); }
        function sizes(): string {
            const s = Quickshell.screens[0];
            return `${s?.width ?? 0} ${s?.height ?? 0} ${Math.round(Appearance.sizes.barHeight)} ${Math.round(Appearance.sizes.elevationMargin * 2)}`;
        }
        // the card's place in a frame of the given size, with no window behind it
        function geom(w: int, h: int): string {
            let frame = null;
            try {
                frame = Qt.createQmlObject("import qs.modules.koompi.intelligence\nIntelligenceFrame {}", root, "geom");
            } catch (e) {
                return "missing";
            }
            frame.width = w;
            frame.height = h;
            const box = frame.children.find(c => c.objectName === "intelligenceCardBox");
            const out = box ? `${Math.round(box.x)} ${Math.round(box.y)} ${Math.round(box.width)} ${Math.round(box.height)}` : "missing";
            frame.destroy();
            return out;
        }
        function live(): string {
            const win = intelligence.window?.contentItem;
            const box = root.named("intelligenceCardBox");
            if (!win || !box) return "missing";
            const p = box.mapToItem(null, 0, 0);
            return `${Math.round(win.width)} ${Math.round(win.height)} ${Math.round(p.x)} ${Math.round(p.y)} ${Math.round(box.width)} ${Math.round(box.height)}`;
        }
        function scrim(): string {
            const area = root.named("scrimArea"), card = root.named("intelligenceCard");
            const win = intelligence.window?.contentItem;
            if (!area || !card || !win) return "missing";
            const covers = Math.round(area.width) === Math.round(win.width) && Math.round(area.height) === Math.round(win.height) && area.enabled;
            // the card's own catch-all is drawn after the scrim, so a click on the card stops there
            const own = card.children.find(c => root.typeOf(c) === "QQuickMouseArea");
            const above = !!own && own.enabled && Math.round(own.width) === Math.round(card.width) && Math.round(own.height) === Math.round(card.height);
            return `${covers ? "covers" : "short"} ${above ? "above" : "under"}`;
        }
        function fireScrim(): string {
            const area = root.named("scrimArea");
            if (!area) return "missing";
            area.clicked(null);
            return "fired";
        }
        function open(): string { return String(GlobalStates.intelligenceOpen); }
        function column(): string {
            const chat = root.items().find(i => root.typeOf(i) === "AiChat");
            if (!chat || !chat.parent) return "missing";
            const c = root.rect(chat), p = root.rect(chat.parent);
            return `${Math.round(c.w)} ${Math.abs((c.x + c.w / 2) - (p.x + p.w / 2)) <= 1 ? "centred" : "offcentre"}`;
        }
        function top(): string {
            const t = root.items().find(i => root.typeOf(i) === "ChatTranscript");
            const l = root.list();
            if (!t || !l) return "missing";
            l.cacheBuffer = 4000;
            t.resumeY = 0;
            t.positionAtBeginning();
            return "top";
        }
        // "u>a:16": the gap between what one message draws and what the next draws, u for the person, a for the answer
        function spacing(): string {
            const l = root.list();
            if (!l) return "missing";
            const rows = root.items().filter(i => root.typeOf(i) === "AiMessage" && root.within(i, "ChatTranscript") && i.visible && i.height > 0)
                .sort((a, b) => a.messageIndex - b.messageIndex);
            const out = [];
            for (let i = 0; i + 1 < rows.length; i++) {
                const a = rows[i], b = rows[i + 1];
                if (b.messageIndex !== a.messageIndex + 1) continue;
                const ab = root.bounds(a), bb = root.bounds(b);
                if (!isFinite(ab[1]) || !isFinite(bb[0])) continue;
                const gap = (b.mapToItem(l.contentItem, 0, 0).y + bb[0]) - (a.mapToItem(l.contentItem, 0, 0).y + ab[1]);
                const kind = m => m.isUser ? "u" : "a";
                out.push(`${kind(a)}>${kind(b)}:${Math.round(gap)}`);
            }
            return out.join(" ") || "none";
        }
        function marks(): string {
            const texts = root.items().filter(i => root.within(i, "AiMessage") && root.drawn(i) && typeof i.text === "string");
            const stars = texts.filter(t => t.text === "auto_awesome").length;
            const avatars = texts.filter(t => t.text === "person").length
                + root.items().filter(i => root.typeOf(i) === "CustomIcon" && root.within(i, "AiMessage") && root.drawn(i)).length;
            const local = texts.filter(t => /KOOMPI AI · local/.test(t.text)).length;
            const route = texts.filter(t => /KOOMPI AI ·/.test(t.text)).length;
            return `${stars} ${avatars} ${local} ${route}`;
        }
        // the least contrast of a chip's or a badge's words on its own plate, over the founder's thread
        function chipInk(): string {
            const lin = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
            const lum = c => 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b);
            const ratio = (a, b) => (Math.max(lum(a), lum(b)) + 0.05) / (Math.min(lum(a), lum(b)) + 0.05);
            const words = root.items().filter(i => typeof i.text === "string" && i.text.trim().length > 0 && root.drawn(i)
                && (root.within(i, "MessageGroundingHeader") || root.within(i, "MessageSourceRow"))
                && i.parent?.radius !== undefined && i.parent?.border !== undefined && (i.parent?.color?.a ?? 0) > 0.5);
            if (words.length === 0) return "none";
            return `${words.length} ${Math.min(...words.map(t => ratio(t.color, t.parent.color))).toFixed(1)}`;
        }
        function composerFace(): string {
            const chips = root.items().filter(i => root.within(i, "ChatComposer") && root.drawn(i) && typeof i.text === "string"
                && (i.text === "/" || i.text === "/clear")).length;
            return `${root.field()?.placeholderText ?? "missing"} ${chips === 0 ? "nochips" : "chips" + chips}`;
        }
        function showTips(): string {
            const all = root.tooltips().filter(t => t.parent && root.placed(t.parent));
            for (const t of all) t.alternativeVisibleCondition = true;
            return String(all.length);
        }
        function hideTips(): string {
            for (const t of root.tooltips()) t.alternativeVisibleCondition = false;
            return "hidden";
        }
        // each shown tooltip against the control it describes, the controls beside it and, in the composer, the field
        function tips(): string {
            const shown = root.tooltips().filter(t => t.visible && t.alternativeVisibleCondition && t.contentItem);
            const field = root.field();
            const hits = [];
            for (const t of shown) {
                const tip = root.rect(t.contentItem);
                const control = t.parent;
                const near = [control].concat((control.parent?.children ?? []).filter(c => c !== control && root.isControl(c) && root.placed(c)));
                if (field && (root.within(control, "ChatComposer") || root.within(control, "ChatStatusBar"))) near.push(field);
                for (const n of near)
                    if (root.overlaps(tip, root.rect(n))) hits.push(`"${String(t.text).slice(0, 28)}" over ${root.typeOf(n)}`);
            }
            return hits.length === 0 ? `clear ${shown.length}` : hits.join("; ");
        }
        function pickKeyed(): string { Ai.setModel("keyed-fixture", false, true); return Ai.currentModelId; }
        // a new, empty conversation in the open window, the way "New chat" makes one
        function fresh(): string {
            Ai.newThread();
            IntelligenceContext.currentPane = 0;
            GlobalStates.intelligenceOpen = true;
            return String(Ai.messageIDs.length);
        }
        // the mark beside the model's name: "hidden yes" while the model answers, "shown error" when it cannot
        function dot(): string {
            const d = root.named("reachDot");
            const bar = root.items().find(i => root.typeOf(i) === "ChatStatusBar");
            if (!d || !bar) return "missing";
            return root.drawn(d) ? `shown ${Qt.colorEqual(d.color, Appearance.colors.colError) ? "error" : "other"}` : `hidden ${bar.reachable}`;
        }
        // where the field sits, and whether the key notice over the conversation is drawn
        function fieldY(): string {
            const f = root.field();
            if (!f) return "missing";
            const notice = root.items().some(i => root.within(i, "ChatTranscript") && root.drawn(i) && typeof i.text === "string"
                && /needs an API key/.test(i.text));
            return `${Math.round(root.rect(f).y)} ${notice ? "notice" : "quiet"}`;
        }
        function starters(): string {
            return root.items().filter(i => i.objectName === "starter" && root.drawn(i)).map(i => i.buttonText).join("|") || "none";
        }
        function pane(index: int): string { IntelligenceContext.currentPane = index; return String(index); }
        // the pane's column against the area under the header, and any big placeholder still drawn in it
        function paneFit(): string {
            const loader = root.named("paneLoader");
            if (!loader || !loader.parent) return "missing";
            const l = root.rect(loader), p = root.rect(loader.parent);
            const old = root.items().filter(i => root.typeOf(i) === "PagePlaceholder" && root.drawn(i)).length;
            return `${Math.round(l.w)} ${Math.abs((l.x + l.w / 2) - (p.x + p.w / 2)) <= 1 ? "centred" : "offcentre"} ${old}`;
        }
        function reduce(on: string): string { Config.options.appearance.reduceMotion = on === "on"; return String(Appearance.reduceMotion); }
        function sampleOpen(): string {
            GlobalStates.intelligenceOpen = false;
            root.startSampling(root.cardSampler(), () => { GlobalStates.intelligenceOpen = true; });
            return "sampling";
        }
        function sampleClose(): string {
            root.startSampling(root.cardSampler(), () => { GlobalStates.intelligenceOpen = false; });
            return "sampling";
        }
        // the card's fade, the scrim's fade and the card's scale: which frame each leaves its start and lands on its end
        function motion(): string {
            const s = root.samples;
            if (s.length < 2) return "none";
            const starts = [], lands = [];
            let moved = 0;
            for (let v = 1; v < s[0].length; v++) {
                const first = s[0][v], last = s[s.length - 1][v];
                // a value counts as moved, or as landed, at 1% of its own travel: the scale travels 0.04, the fades 1
                const tol = Math.max(1e-6, 0.01 * Math.abs(last - first));
                let start = -1, land = -1;
                for (let i = 1; i < s.length; i++) if (start < 0 && Math.abs(s[i][v] - first) > tol) start = i;
                if (start < 0) continue;
                for (let i = s.length - 1; i >= 1; i--) { if (Math.abs(s[i][v] - last) > tol) break; land = i; }
                starts.push(start);
                lands.push(land);
                moved++;
            }
            if (moved === 0) return "still";
            const between = lands[0] - starts[0];
            // from the last frame before anything moved to the frame it landed on: the move itself, not the
            // content built on the way in, which happens before the first frame and is reported apart
            const span = s[lands[0]][0] - s[starts[0] - 1][0];
            return `${starts.every(x => x === starts[0]) ? "together" : "apart"} ${lands.every(x => x === lands[0]) ? "together" : "apart"} ${Math.round(span)} ${between} ${starts.join(",")}/${lands.join(",")} moved${moved} still${Math.round(s[starts[0] - 1][0])}`;
        }
        // the dim's own alpha at its darkest frame, against the layer's 0.79 blur cutoff, and where the card ends
        function alpha(): string {
            const s = root.samples;
            if (s.length < 2) return "none";
            const dim = Math.max(...s.map(x => x[2])) * Appearance.colors.colScrim.a;
            return `dim ${dim.toFixed(2)} card ${Math.round(s[s.length - 1][1] * 100) / 100}`;
        }
        function scaleRange(): string {
            const s = root.samples;
            if (s.length < 2) return "none";
            const scales = s.map(x => x[3]);
            return `${+Math.min(...scales).toFixed(3)} ${+Math.max(...scales).toFixed(3)}`;
        }
        // opened, then closed 120 ms in: the progress rises, turns at its peak and falls, the window up until it is gone
        function sampleTurn(): string {
            const panel = intelligence.window;
            root.startSampling(() => [panel.progress, panel.visible ? 1 : 0], () => {
                GlobalStates.intelligenceOpen = true;
                turnBack.restart();
            });
            return "sampling";
        }
        function turn(): string {
            const s = root.samples;
            if (s.length < 3 || s.some(x => typeof x[1] !== "number" || isNaN(x[1]))) return "none";
            let peak = 0, peakAt = 0;
            s.forEach((x, i) => { if (x[1] > peak) { peak = x[1]; peakAt = i; } });
            // up to the peak, then down, and the first step down is small: the way out starts from where the card
            // was, it does not snap. A late big step is the exit curve speeding up, not a jump.
            let smooth = peakAt + 1 < s.length && peak - s[peakAt + 1][1] < 0.25;
            for (let i = 1; i < s.length; i++) {
                const d = s[i][1] - s[i - 1][1];
                if (i <= peakAt ? d < -1e-6 : d > 1e-6) smooth = false;
            }
            const shown = s.every(x => x[1] <= 0 || x[2] === 1) && s[s.length - 1][1] === 0;
            return `turned ${peak.toFixed(2)} ${smooth ? "smooth" : "jumpy"} ${shown ? "shown" : "cut"}`;
        }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p card_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p card_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
keys() { wtype -k Shift_R "$@"; sleep 0.8; }
toggle() { hyprctl dispatch 'hl.dsp.global("quickshell:intelligenceToggle")' > /dev/null 2>&1; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == "true true" ]] && break; sleep 0.5; done
note model "$(call probe pick)"
sleep 1.5

note geom_1920 "$(call probe geom 1920 1200)"
note geom_1366 "$(call probe geom 1366 768)"
note geom_small "$(call probe geom 1024 640)"
note sizes "$(call probe sizes)"

# the keys start in the window that had them
keys ab
note prev_before "$(call probe prev)"

note loaded "$(call probe load founder)"
sleep 1
toggle
sleep 1.5
note live "$(call probe live)"
keys hi
note open_keys "$(call probe state) $(call probe composer)"
call probe clearComposer > /dev/null
note column "$(call probe column)"
call probe top > /dev/null
sleep 1.2
note spacing "$(call probe spacing)"
note marks "$(call probe marks)"
note chip_ink "$(call probe chipInk)"
note composer_face "$(call probe composerFace)"
call probe showTips > /dev/null
sleep 0.8
note tips "$(call probe tips)"
call probe hideTips > /dev/null
note scrim "$(call probe scrim)"

keys -M ctrl -k 2 -m ctrl
note ctrl2 "$(call probe state)"
keys -M ctrl -k 1 -m ctrl
note ctrl1 "$(call probe state)"
keys -M ctrl -k Tab -m ctrl
note ctrltab "$(call probe state)"
keys -M ctrl -k 1 -m ctrl
keys -M ctrl -k b -m ctrl
note ctrlb "$(call probe rail)"
keys -M ctrl -k b -m ctrl
note ctrlb_back "$(call probe rail)"
keys -k Escape
sleep 0.5
note escape "$(call probe state)"
keys cd
note prev_after_escape "$(call probe prev)"

toggle
sleep 1.5
note reopen "$(call probe state) $(call probe focused)"
toggle
sleep 1
note super_a "$(call probe state)"
keys ef
note prev_after_super_a "$(call probe prev)"

toggle
sleep 1.5
note fired "$(call probe fireScrim)"
sleep 0.8
note click "$(call probe open)"

call probe sampleOpen > /dev/null; sleep 1; note motion_open "$(call probe motion)"; note alpha_open "$(call probe alpha)"
call probe sampleClose > /dev/null; sleep 1; note motion_close "$(call probe motion)"; note alpha_close "$(call probe alpha)"
call probe reduce on > /dev/null
call probe sampleOpen > /dev/null; sleep 1; note motion_reduced_open "$(call probe motion)"; note scale_reduced_open "$(call probe scaleRange)"
call probe sampleClose > /dev/null; sleep 1; note motion_reduced_close "$(call probe motion)"; note scale_reduced_close "$(call probe scaleRange)"
call probe reduce off > /dev/null
call probe sampleTurn > /dev/null; sleep 1; note turn "$(call probe turn)"

call probe fresh > /dev/null
sleep 1.5
note dot_local "$(call probe dot)"
note field_local "$(call probe fieldY)"
note starters "$(call probe starters)"
call probe pickKeyed > /dev/null
sleep 1
note dot_keyed "$(call probe dot)"
note field_keyed "$(call probe fieldY)"
call probe pick > /dev/null
for p in 1 2 3 4; do call probe pane "$p" > /dev/null; sleep 0.8; note "pane_$p" "$(call probe paneFit)"; done

kill "$qs_pid" 2> /dev/null
hyprctl -j clients 2> /dev/null | jq -r '.[] | select(.pid > 0) | .pid' | xargs -r kill -TERM 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    DBUS_SYSTEM_BUS_ADDRESS="unix:path=$WORK/no-system-bus" PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" \
    QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25 >&2; }
expect() { # $1: reading, $2: wanted, $3: what it proves
    if [[ "$(reading "$1")" == "$2" ]]; then echo "ok   $3"; else bad "$3: got '$(reading "$1")', wanted '$2'"; fi
}
expect_match() { # $1: reading, $2: extended regex, $3: what it proves
    if [[ "$(reading "$1")" =~ $2 ]]; then echo "ok   $3"; else bad "$3: got '$(reading "$1")', wanted /$2/"; fi
}

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }
[[ "$(reading model)" == gemma4-e4b ]] || { dump; fail "setup: the fixture model is not the assistant's model: '$(reading model)'"; }
echo "ok   setup: the fixture model is the assistant's model"

# the card rule, from the bar's height and the gap the window reads: "W H bar gap"
read -r _ _ bar gap <<< "$(reading sizes)"
card_rule() { # $1 W, $2 H, $3 reading "x y w h": the card is min(W - 2gap, 1040) by min(H - bar - 2gap, 820), centred under the bar
    local W=$1 H=$2 x y w h ew eh ex ey
    read -r x y w h <<< "$3"
    [[ -n ${h:-} && -n ${bar:-} ]] || return 1
    ew=$(( W - 2 * gap < 1040 ? W - 2 * gap : 1040 ))
    eh=$(( H - bar - 2 * gap < 820 ? H - bar - 2 * gap : 820 ))
    ex=$(( (W - ew) / 2 ))
    ey=$(( bar + gap + (H - bar - 2 * gap - eh) / 2 ))
    (( w == ew && h == eh && x - ex <= 1 && ex - x <= 1 && y - ey <= 1 && ey - y <= 1 )) && (( y >= bar + gap && y + h <= H - gap && x >= gap && x + w <= W - gap ))
}
for size in 1920x1200 1366x768 1024x640; do
    key="geom_${size%%x*}"; [[ $size == 1024x640 ]] && key=geom_small
    if card_rule "${size%%x*}" "${size##*x}" "$(reading "$key")"; then
        echo "ok   at $size the card is $(reading "$key" | awk '{print $3 "x" $4 " at " $1 "," $2}'), centred under a ${bar} px bar with a ${gap} px gap; nothing is cut"
    else
        bad "at $size the card breaks the rule (bar $bar, gap $gap): got '$(reading "$key")'"
    fi
done
read -r lw lh lx ly lcw lch <<< "$(reading live)"
if [[ -n ${lch:-} ]] && card_rule "$lw" "$lh" "$lx $ly $lcw $lch"; then
    echo "ok   on the nested output (${lw}x${lh}) the open card follows the same rule: ${lcw}x${lch} at ${lx},${ly}"
else
    bad "on the nested output the open card breaks the rule: got '$(reading live)'"
fi
expect scrim "covers above" "the scrim covers the output; the card sits above it and takes its own clicks"
expect fired "fired" "setup: the scrim's click handler is there"
expect click "false" "the scrim's click closes the window"

expect_match column '^([0-9]+) centred$' "the chat is one column, centred in the card beside the rail"
col="$(reading column | awk '{print $1}')"
(( ${col:-9999} <= 720 )) && echo "ok   the column is ${col} px, 720 or less" || bad "the column is ${col:-?} px, wider than 720"

# "a>b:gap" per pair of shown messages, u for the person and a for the answer
spacing="$(reading spacing)"
echo "note: turn spacing, top to bottom: $spacing"
inside=0 between=0 off=""
for pair in $spacing; do
    kinds="${pair%%:*}" gap_px="${pair##*:}"
    if [[ $kinds == *">u" ]]; then
        (( gap_px >= 27 && gap_px <= 29 )) && between=$((between + 1)) || off+=" $pair"
    else
        (( gap_px >= 16 && gap_px <= 20 )) && inside=$((inside + 1)) || off+=" $pair"
    fi
done
[[ -z $off && $inside -ge 4 && $between -ge 2 ]] \
    && echo "ok   16-20 px between the turns of one exchange ($inside gaps), 28 px between exchanges ($between gaps)" \
    || bad "turn spacing off the rule:${off:- too few pairs measured ($inside inside, $between between)}"
expect marks "0 0 0 1" "no star, no avatar and no \"KOOMPI AI · local\" line on any message; the agent's route is named once, on the call"
read -r inked ink <<< "$(reading chip_ink)"
[[ ${inked:-0} -ge 2 ]] && awk -v r="${ink:-0}" 'BEGIN { exit !(r >= 4.5) }' \
    && echo "ok   the words on the grounding chip and the source badge read at ${ink}:1 or better on their plates" \
    || bad "a chip's or badge's words are too faint on their plate: '$(reading chip_ink)'"
expect composer_face "Ask anything nochips" "the composer says \"Ask anything\" and shows no / or /clear chip"
expect_match tips '^clear [1-9][0-9]*$' "no tooltip covers its control, a control beside it, or the composer's field"

expect prev_before "ab" "setup: the keys start in the window that had them"
expect open_keys "true 0 hi" "opened, the window is on Chat and the field has the keys"
expect ctrl2 "true 1" "Ctrl+2 goes to the second pane"
expect ctrl1 "true 0" "Ctrl+1 comes back to Chat"
expect ctrltab "true 1" "Ctrl+Tab steps to the next pane"
expect ctrlb "true" "Ctrl+B spells out the rail"
expect ctrlb_back "false" "Ctrl+B again folds it back to icons"
expect escape "false 0" "Escape closes the window"
expect prev_after_escape "abcd" "after Escape the keys go back to the window that had them"
expect reopen "true 0 composer" "Super+A's dispatcher opens it again with the cursor in the field"
expect super_a "false 0" "Super+A's dispatcher closes it"
expect prev_after_super_a "abcdef" "after Super+A the keys go back to the window that had them"

# "start land span-ms frames-between starts/lands movedN stillMS" for the card's opacity, its scale and the scrim's
# opacity; the span runs from the last still frame to the landing one, so it reads up to 39 ms past the role's length
echo "note: open $(reading motion_open); close $(reading motion_close); reduced open $(reading motion_reduced_open); reduced close $(reading motion_reduced_close)"
expect_match motion_open '^together together ([0-9]|[0-9][0-9]|1[0-9][0-9]|2[0-3][0-9]) ([2-9]|[1-9][0-9]) .* moved3 still[0-9]+$' \
    "opening, the card's fade and scale and the scrim's fade start on one frame and land on one frame inside 200 ms"
expect_match motion_close '^together together ([0-9]|[0-9][0-9]|1[0-9][0-9]|2[0-3][0-9]) ([1-9]|[1-9][0-9]) .* moved3 still[0-9]+$' \
    "closing, the same"
expect_match motion_reduced_open '^together together ([0-9]|[0-9][0-9]|1[0-3][0-9]) [0-9]+ .* moved2 still[0-9]+$' \
    "with Reduce Motion, opening only fades, and inside 100 ms"
expect_match motion_reduced_close '^together together ([0-9]|[0-9][0-9]|1[0-3][0-9]) [0-9]+ .* moved2 still[0-9]+$' \
    "with Reduce Motion, closing only fades, and inside 100 ms"
expect scale_reduced_open "1 1" "with Reduce Motion the card does not scale on the way in"
expect scale_reduced_close "1 1" "with Reduce Motion the card does not scale on the way out"
expect_match alpha_open '^dim 0\.[0-7][0-9]* card 1$' "the dim stays under the layer's 0.79 blur cutoff the whole way, and the card lands opaque"
expect_match alpha_close '^dim 0\.[0-7][0-9]* card 0$' "closing, the dim stays under the cutoff and the card goes to nothing"
expect_match turn '^turned 0\.(0[1-9]|[1-9][0-9]) smooth shown$' \
    "a close mid-open turns back from where the card was, with no jump, and the window stays up until it is gone"

expect starters "What can you do on this computer?|Run df -h and tell me how full my disk is|Which apps are open?" "an empty conversation offers three starters"
expect dot_local "hidden yes" "no dot beside the model while it answers"
expect dot_keyed "shown error" "the error-coloured dot when the model needs a key"
read -r y_local n_local <<< "$(reading field_local)"
read -r y_keyed n_keyed <<< "$(reading field_keyed)"
[[ $n_local == quiet && $n_keyed == notice && -n $y_local && $y_local == "$y_keyed" ]] \
    && echo "ok   the key notice appears over the empty conversation and the centred field stays at y $y_local" \
    || bad "the key notice moved the field, or did not show: '$(reading field_local)' then '$(reading field_keyed)'"
for p in 1 2 3 4; do
    read -r pw pc pold <<< "$(reading "pane_$p")"
    [[ $pc == centred && $pold == 0 && ${pw:-9999} -le 720 ]] \
        && echo "ok   pane $p is one column of $pw px under the header, with no placeholder of its own" \
        || bad "pane $p does not sit in the column: '$(reading "pane_$p")'"
done

asked="$(grep -c '' "$WORK/curl.log" 2> /dev/null || true)"
outside="$(grep -vE '^(asked|refused) https?://127\.0\.0\.1[:/]' "$WORK/curl.log" 2> /dev/null || true)"
[[ -z "$outside" ]] && echo "ok   network: curl was handed ${asked:-0} address(es), every one on 127.0.0.1" \
    || bad "curl was handed an address off this machine: $outside"
[[ -s "$WORK/requests.jsonl" ]] && bad "a request for an answer reached the fixture: $(head -3 "$WORK/requests.jsonl")"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed' <<< "$plain")"
[[ -z "$errors" ]] || bad "the shell logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   assistant window card: a centred card over a dim, a column that reads as a conversation, its keys and its motion"
