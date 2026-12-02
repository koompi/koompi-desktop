#!/usr/bin/env bash
# The assistant's window hosts the full chat (docs/design/sidebars-2026-12.md 4.2-4.4). The real Intelligence
# window runs in a probe shell, Hyprland nested in a headless KWin on a private bus and its own runtime dir, real
# keys through wtype. Nothing reaches the network: the model is a loopback fixture that speaks the OpenAI stream.
# It checks:
#   - Hyprland, with the shipped keybinds.lua, registers Super+A as the assistant and reports no config errors; a
#     key typed through wtype never reaches a compositor bind, so Super+A's dispatcher, the one the static check pins,
#     is run the way the cheatsheet runs a row: it opens the window with the cursor in the composer, and closes it
#   - /help lists the commands; PageUp scrolls the transcript; F1 shows the keys sheet, Escape closes it and the
#     window stays, Escape again closes the window
#   - /model opens the picker, Escape closes it and the composer has the cursor again
#   - Ctrl+PageDown, Ctrl+PageUp and Ctrl+Tab change pane; back on Chat the composer has the cursor and the
#     transcript is where it was left
#   - the island's hand-over, with the window on another pane, lands on Chat at the newest message with the cursor
#     in the composer
#   - a pending command draws its approval card inside the chat's own messages, and Reject answers it: the card
#     goes and the turn goes on to the model
# and, statically, that the window's Chat pane is AiChat.qml, its own small chat and model chip are gone, nothing
# outside the waffle family names the old sidebar, Super+A and the bar's star open the window, the waffle family
# keeps Super+A for its action center, and the island's Ask hands over to the window.
set -uo pipefail

REPO_ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
SHELL_ROOT="$REPO_ROOT/dots/.config/quickshell/koompi"
HYPR="$REPO_ROOT/dots/.config/hypr"
WINDOW="$SHELL_ROOT/modules/koompi/intelligence"

failed=0
bad() { printf 'FAIL: %s\n' "$1" >&2; failed=1; }
fail() { printf 'FAIL: %s\n' "$1" >&2; exit 1; }

[[ -f "$SHELL_ROOT/modules/koompi/aiChat/AiChat.qml" ]] || bad "modules/koompi/aiChat/AiChat.qml does not exist"
grep -q '^    AiChat {' "$WINDOW/ChatPane.qml" || bad "the window's Chat pane does not host AiChat"
grep -q 'StyledTextArea' "$WINDOW/ChatPane.qml" && bad "the window's Chat pane still has its own text area"
[[ -e "$WINDOW/ModelChip.qml" ]] && bad "intelligence/ModelChip.qml still exists"
grep -q 'ModelChip' "$WINDOW/IntelligenceContent.qml" && bad "the window's title bar still has a model chip"
grep -q 'Ai.refreshLitertLmModels()' "$WINDOW/Intelligence.qml" || bad "opening the window does not refresh the local models"
[[ -e "$SHELL_ROOT/modules/koompi/sidebarLeft" ]] && bad "modules/koompi/sidebarLeft still exists"
hits="$(grep -rlE 'sidebarLeft|SidebarLeft' "$SHELL_ROOT" | grep -vE '/modules/waffle/|/GlobalStates\.qml$')" \
    && bad "outside the waffle family, still naming the left sidebar: $hits"
binds="$(grep -rhE 'hl\.bind\("SUPER \+ A"' "$HYPR")"
[[ "$binds" == 'hl.bind("SUPER + A", hl.dsp.global("quickshell:intelligenceToggle"), { description = "Shell: Toggle the assistant" })' ]] \
    || bad "SUPER + A is not bound once to quickshell:intelligenceToggle with its description: '$binds'"
hits="$(grep -rnE 'sidebarLeft|"SUPER \+ SHIFT \+ I"|"SUPER \+ ALT \+ A"' "$HYPR")" && bad "the Hyprland config still has: $hits"
grep -q 'GlobalStates.intelligenceOpen = !GlobalStates.intelligenceOpen' "$SHELL_ROOT/modules/koompi/bar/AssistantButton.qml" \
    || bad "the bar's star does not toggle the window"
grep -A4 'name: "intelligenceToggle"' "$SHELL_ROOT/modules/waffle/actionCenter/WaffleActionCenter.qml" | grep -q 'root.toggleOpen()' \
    || bad "the waffle family has no intelligenceToggle, so Super+A opens nothing there"
ASK="$SHELL_ROOT/modules/koompi/island/pages/ask/AskView.qml"
grep -q 'IntelligenceContext.openChat()' "$ASK" || bad "the island's Ask does not hand over to the window"
grep -q 'sidebarLeftOpen' "$ASK" && bad "the island's Ask still opens the left sidebar"
grep -A4 'function openChat' "$WINDOW/IntelligenceContext.qml" | grep -q 'GlobalStates.intelligenceOpen = true' \
    || bad "IntelligenceContext.openChat() does not open the window"
(( failed )) || echo "ok   static: the Chat pane is AiChat; no own text area, no model chip, no left sidebar; Super+A, the star and Ask open the window; waffle keeps Super+A"

for tool in Hyprland hyprctl kwin_wayland qs dbus-run-session jq wtype python3 curl; do
    command -v "$tool" > /dev/null 2>&1 || { echo "skip: $tool not installed, static checks only"; exit "$failed"; }
done

WORK="$(mktemp -d)"
RUN="$(mktemp -d /tmp/hr.XXXXXX)"
server_pid=""
trap '[[ -n $server_pid ]] && kill "$server_pid" 2> /dev/null; rm -rf "$WORK" "$RUN"' EXIT
chmod 700 "$RUN"
HOME_DIR="$WORK/home"
mkdir -p "$HOME_DIR/.config/hypr/hyprland" "$HOME_DIR/.config/koompi" "$HOME_DIR/.local/state/quickshell/user" \
    "$HOME_DIR/.local/share" "$HOME_DIR/.cache" "$WORK/bin" "$WORK/shell"
echo greeted > "$HOME_DIR/.local/state/quickshell/user/first_run.txt"
for entry in "$SHELL_ROOT"/*; do ln -s "$entry" "$WORK/shell/$(basename -- "$entry")"; done
for entry in lib variables.lua keybinds.lua; do ln -s "$HYPR/hyprland/$entry" "$HOME_DIR/.config/hypr/hyprland/$entry"; done

cat > "$HOME_DIR/.config/hypr/hyprland.lua" <<'LUA'
hl.monitor({ output = "", mode = "1366x768", position = "auto", scale = 1 })
hl.config({ misc = { disable_watchdog_warning = true }, ecosystem = { no_update_news = true, no_donation_nag = true } })
require("hyprland.keybinds")
LUA

cat > "$WORK/fake.py" <<'PY'
import http.server, json, sys
port_file, log_path = sys.argv[1:3]
log = open(log_path, "a")
class Handler(http.server.BaseHTTPRequestHandler):
    def log_message(self, *args): pass
    def do_GET(self):
        self.send_response(404); self.end_headers()
    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length", 0)))
        log.write(json.dumps({"path": self.path, "messages": len(json.loads(body or b"{}").get("messages", []))}) + "\n"); log.flush()
        self.send_response(200)
        self.send_header("Content-Type", "text/event-stream"); self.end_headers()
        chunks = [{"choices": [{"index": 0, "finish_reason": None, "delta": {"content": "FIXTURE-ANSWER-42"}}]},
                  {"choices": [{"index": 0, "delta": {}, "finish_reason": "stop"}]}, "[DONE]"]
        for chunk in chunks:
            self.wfile.write(f"data: {chunk if isinstance(chunk, str) else json.dumps(chunk)}\n\n".encode())
server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
open(port_file, "w").write(str(server.server_address[1]))
server.serve_forever()
PY
python3 -I "$WORK/fake.py" "$WORK/port" "$WORK/requests.jsonl" &
server_pid=$!
for _ in $(seq 1 50); do [[ -s "$WORK/port" ]] && break; sleep 0.1; done
[[ -s "$WORK/port" ]] || fail "setup: the fixture model did not start"

jq -n --arg port "$(cat "$WORK/port")" '{
    windows: { workspaceHelp: false },
    policies: { ai: 1 },
    ai: { tool: "none", restoreSession: false, memory: { enable: false },
          extraModels: [{ model: "fixture-llm", name: "Fixture Model", endpoint: "http://127.0.0.1:\($port)/v1/chat/completions",
                          api_format: "openai", requires_key: false }] } }' > "$HOME_DIR/.config/koompi/config.json"
printf '#!/usr/bin/env bash\nexit 1\n' > "$WORK/bin/koompi-shelld"
# the window's open asks 127.0.0.1:9379 for local models, which would wake this machine's own server; only the
# fixture answers
printf '#!/usr/bin/env bash\n[[ " $* " == *" http://127.0.0.1:%s/"* ]] || exit 7\nexec %q "$@"\n' "$(cat "$WORK/port")" "$(command -v curl)" > "$WORK/bin/curl"
printf '#!/usr/bin/env bash\nexit 0\n' > "$WORK/bin/easyeffects"
chmod +x "$WORK/bin"/*

cat > "$WORK/shell/assistant_probe.qml" <<'QML'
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

    property var pendingMessage: null
    function walk(item, out) {
        if (!item) return;
        out.push(item);
        for (const child of item.children ?? []) walk(child, out);
    }
    function items() {
        const out = [];
        walk(intelligence.window?.contentItem, out);
        return out;
    }
    function typeOf(item) { return String(item).split(/_QML|\(/)[0]; }
    function within(item, type) {
        for (let at = item; at; at = at.parent) if (root.typeOf(at) === type) return true;
        return false;
    }
    function visibleOf(type) { return root.items().filter(i => root.typeOf(i) === type && i.visible && i.height > 0); }
    function listView() { return root.items().find(i => root.typeOf(i) === "StyledListView" && root.within(i, "ChatTranscript")) ?? null; }

    IpcHandler {
        target: "probe"
        function ready(): string { return Config.ready + " " + (Ai.models["fixture-llm"] !== undefined); }
        function pick(): string { Ai.setModel("fixture-llm", false, true); return Ai.currentModelId; }
        // a focus scope holds activeFocus along with its child, so the deepest holder is the item typed into
        function focused(): string {
            const held = root.items().filter(i => i.activeFocus);
            if (held.length === 0) return "none";
            const deepest = held[held.length - 1];
            return root.within(deepest, "ChatComposer") ? "composer" : root.typeOf(deepest);
        }
        function shown(type: string): string { return String(root.visibleOf(type).length > 0); }
        function state(): string { return GlobalStates.intelligenceOpen + " " + IntelligenceContext.currentPane; }
        function lastHas(text: string): string {
            const ids = Ai.messageIDs;
            return String((Ai.messageByID[ids[ids.length - 1]]?.content ?? "").indexOf(text) >= 0);
        }
        function y(): int { return Math.round(root.listView()?.contentY ?? -9999); }
        // what ToolRunner.askFirst leaves on a message that waits for a decision
        function pend(): string {
            Ai.addMessage("Checking the load.\n\n**Run a command**\n\n```command\nuptime\n```", "assistant");
            const ids = Ai.messageIDs;
            root.pendingMessage = Ai.messageByID[ids[ids.length - 1]];
            root.pendingMessage.functionCall = { "name": "run_shell_command", "args": { "command": "uptime" }, "id": "probe-call", "summary": "uptime" };
            root.pendingMessage.functionPending = true;
            return String(root.pendingMessage.functionPending);
        }
        function cards(): string {
            const cards = root.visibleOf("ApprovalCard");
            return cards.length + " " + cards.filter(card => root.within(card, "AiMessage") && root.within(card, "ChatPane")).length;
        }
        function reject(): string {
            const button = root.items().find(i => i.buttonText === "Reject" && i.visible && root.within(i, "ApprovalCard"));
            if (!button) return "missing";
            button.clicked();
            return "clicked";
        }
        function pending(): string { return String(root.pendingMessage?.functionPending ?? "none"); }
        function handover(): void { IntelligenceContext.openChat(); }
        function end(): string { return String(root.listView()?.atYEnd ?? "none"); }
    }
}
QML

cat > "$WORK/inner.sh" <<'SH'
#!/usr/bin/env bash
set -uo pipefail
source "$REPO_ROOT/tests/nested-hyprland.sh"
nested_hyprland_start "$HOME/.config/hypr/hyprland.lua" "$WORK/hyprland.log" || exit 1

cd "$WORK/shell"
qs -p assistant_probe.qml > "$WORK/qs.log" 2>&1 &
qs_pid=$!
call() { qs -p assistant_probe.qml ipc call "$@" 2> /dev/null < /dev/null; }
note() { printf '%s %s\n' "$1" "$2" >> "$WORK/readings"; }
# wtype's first keysym takes Escape's keycode, so a throwaway Shift goes first
keys() { wtype -k Shift_R "$@"; sleep 0.8; }
lines() { wc -l < "$1" 2> /dev/null || echo 0; }
for _ in $(seq 1 80); do [[ "$(call probe ready)" == "true true" ]] && break; sleep 0.5; done
model="$(call probe pick)"
note model "$model"
if [[ "$model" != fixture-llm ]]; then
    kill "$qs_pid" 2> /dev/null; hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1; sleep 1; exit 0
fi
sleep 1

hyprctl binds -j | jq -e 'any(.[]; .description == "Shell: Toggle the assistant" and .modmask == 64 and (.key | ascii_downcase) == "a")' \
    > /dev/null && note chord registered || note chord missing
note configerrors "$(hyprctl configerrors 2> /dev/null | grep -c .)"
wtype -k Shift_R -M logo -k a -m logo
sleep 1.5
note wtype_super_a "$(call probe state)"
call intelligence close
sleep 1
hyprctl dispatch 'hl.dsp.global("quickshell:intelligenceToggle")' > /dev/null 2>&1
sleep 1.5
note open "$(call probe state) $(call probe focused)"

keys /help -k Return
sleep 1
note help "$(call probe lastHas 'F1')"
# two more lists, so the places read below sit well inside the transcript, not at an end
keys /help -k Return
keys /help -k Return
sleep 1
before="$(call probe y)"
keys -k Page_Up
after="$(call probe y)"
(( after < before )) && note page_up scrolled || note page_up "$before $after"
keys -M ctrl -k Page_Down -m ctrl
note ctrl_page_down "$(call probe state)"
keys -M ctrl -k Page_Up -m ctrl
sleep 0.5
note back "$(call probe state) $(call probe focused)"
back="$(call probe y)"
(( back - after <= 2 && after - back <= 2 )) && note kept place || note kept "$after $back"
keys -M ctrl -k Tab -m ctrl
note ctrl_tab "$(call probe state)"
call intelligence pane chat
sleep 0.8

keys -k F1
note f1 "$(call probe shown KeyboardHelpSheet)"
keys -k Escape
note escape_sheet "$(call probe shown KeyboardHelpSheet) $(call probe state)"
keys -k Escape
note escape_window "$(call probe state)"

call intelligence open
sleep 1.5
note reopen "$(call probe focused) $(call probe end)"
# each wtype adds a keyboard and the window loses focus for that moment, which the picker counts as a click
# outside; one wtype types both, and the blip reading shows a bare second wtype doing it
wtype -k Shift_R /model -k Return -s 2000 -k Escape &
typer=$!
sleep 1.2
note model_picker "$(call probe shown ModelPicker)"
wait "$typer"
sleep 0.8
note picker_escape "$(call probe shown ModelPicker) $(call probe focused) $(call probe state)"
keys /model -k Return
wtype -k Shift_R
sleep 0.8
note picker_blip "$(call probe shown ModelPicker) $(call probe state)"
call intelligence open
sleep 0.5
call intelligence pane memory
sleep 1
note away "$(call probe state)"
call probe handover
sleep 1
note handover "$(call probe state) $(call probe focused) $(call probe end)"

note pend "$(call probe pend)"
sleep 1.5
note card "$(call probe cards)"
note reject "$(call probe reject)"
for _ in $(seq 1 40); do [[ "$(lines "$WORK/requests.jsonl")" -ge 1 ]] && break; sleep 0.25; done
sleep 1
note answered "$(call probe pending) $(lines "$WORK/requests.jsonl") $(call probe cards)"
hyprctl dispatch 'hl.dsp.global("quickshell:intelligenceToggle")' > /dev/null 2>&1
sleep 1
note super_a_close "$(call probe state)"

kill "$qs_pid" 2> /dev/null
hyprctl dispatch 'hl.dsp.exit()' > /dev/null 2>&1
sleep 1
SH
chmod +x "$WORK/inner.sh"

env -u HYPRLAND_INSTANCE_SIGNATURE -u WAYLAND_DISPLAY -u DISPLAY WORK="$WORK" REPO_ROOT="$REPO_ROOT" \
    HOME="$HOME_DIR" XDG_RUNTIME_DIR="$RUN" XDG_CONFIG_HOME="$HOME_DIR/.config" \
    XDG_STATE_HOME="$HOME_DIR/.local/state" XDG_CACHE_HOME="$HOME_DIR/.cache" XDG_DATA_HOME="$HOME_DIR/.local/share" \
    PATH="$WORK/bin:$PATH" KOOMPI_SHELLD="$WORK/bin/koompi-shelld" QT_QPA_PLATFORM=wayland KWIN_WAYLAND_NO_PERMISSION_CHECKS=1 \
    timeout 240 dbus-run-session --config-file="$REPO_ROOT/tests/private-bus.conf" -- kwin_wayland --virtual --width 1366 --height 768 \
        --no-lockscreen --no-global-shortcuts --exit-with-session "$WORK/inner.sh" > "$WORK/kwin.log" 2>&1

grep '^nested Hyprland:' "$WORK/kwin.log" | sed 's/^/note: /'
reading() { awk -v k="$1" '$1 == k { $1 = ""; sub(/^ /, ""); print }' "$WORK/readings" 2> /dev/null; }
dump() { echo "--- readings ---" >&2; cat -- "$WORK/readings" >&2 2> /dev/null; echo "--- qs.log ---" >&2; grep -vE 'qmlscanner|^\s*$' "$WORK/qs.log" 2> /dev/null | tail -25 >&2; }
expect() { # $1: reading, $2: wanted, $3: what it proves
    if [[ "$(reading "$1")" == "$2" ]]; then echo "ok   $3"; else bad "$3: got '$(reading "$1")', wanted '$2'"; fi
}

[[ -s "$WORK/readings" ]] || { dump; fail "setup: the probe recorded nothing"; }
[[ "$(reading model)" == fixture-llm ]] || { dump; fail "setup: the fixture model is not the assistant's model: '$(reading model)'"; }
echo "ok   setup: the fixture model is the assistant's model"
expect chord "registered" "Hyprland registers Super+A as \"Shell: Toggle the assistant\""
expect configerrors "0" "the nested Hyprland with keybinds.lua loaded reports no config errors"
echo "note: Super+A typed through wtype left the window at '$(reading wtype_super_a)'"
expect open "true 0 composer" "Super+A's dispatcher opens the window on Chat with the cursor in the composer"
expect help "true" "/help and Enter list the commands in the transcript"
expect page_up "scrolled" "PageUp scrolls the transcript"
expect ctrl_page_down "true 1" "Ctrl+PageDown still changes pane"
expect back "true 0 composer" "Ctrl+PageUp back to Chat: the composer has the cursor"
expect kept "place" "back on Chat, the transcript is where it was left"
expect ctrl_tab "true 1" "Ctrl+Tab in the composer changes pane"
expect f1 "true" "F1 shows the keys sheet"
expect escape_sheet "false true 0" "Escape closes the sheet and the window stays"
expect escape_window "false 0" "Escape again closes the window"
expect reopen "composer false" "reopened, the composer has the cursor and the transcript is where it was left"
expect model_picker "true" "/model alone opens the picker"
expect picker_escape "false composer true 0" "Escape closes the picker and the composer has the cursor again"
echo "note: a second wtype keyboard while the picker was open left picker and window at '$(reading picker_blip)'"
expect away "true 2" "setup: the window is on the Memory pane"
expect handover "true 0 composer true" "the island's hand-over lands on Chat at the newest message, the cursor in the composer"
expect pend "true" "setup: a message waits for a decision"
expect card "1 1" "the approval card is drawn once, inside the chat's own messages"
expect reject "clicked" "the card's Reject button is there"
expect answered "false 1 0 0" "Reject answers the card: it goes and the turn goes on to the model"
expect super_a_close "false 0" "Super+A's dispatcher closes the window again"

plain="$(sed 's/\x1b\[[0-9;]*m//g' "$WORK/qs.log" 2> /dev/null)"
errors="$(grep -E 'TypeError|ReferenceError|Binding loop|Cannot assign|is not a type|module .* is not installed' <<< "$plain")"
[[ -z "$errors" ]] || bad "the shell logged errors: $errors"
(( failed )) && { dump; exit 1; }
echo "ok   assistant window: the full chat, its keys and its approval card, without the network"
